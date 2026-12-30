-- Keeps track of the run you are in: your group, dungeon, raid, battleground or arena
-- match, and who is there with you.
local _, ns = ...
local Plain = ns.Plain

-- The same run goes on when you walk back in, or are back in a group after a relog,
-- within this many seconds.
local DUNGEON_RESUME, GROUP_RESUME = 60 * 60, 60 * 60

local INSTANCE_KIND = {
	party = "dungeon", raid = "raid", pvp = "bg", arena = "arena", scenario = "scenario",
}

local function CurrentInstance() return ns.instanceRun and ns.db.runs[ns.instanceRun] end

local function SetCurrentRun()
	ns.runId = ns.instanceRun or ns.groupRun
end

-- The run of the group you formed yourself.
local function GroupRun()
	local last = ns.char.group and ns.db.runs[ns.char.group]
	if not last or time() - last.stop >= GROUP_RESUME then
		ns.char.group = ns.NewRun("group", "Group")
	end
	return ns.char.group
end

local function ScanRoster()
	-- A group formed by the game for a dungeon or battleground belongs to that
	-- run; only groups you formed yourself count as a "group".
	local home = IsInGroup(LE_PARTY_CATEGORY_HOME)
	local instanceGroup = IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
	if not home then
		if ns.groupRun then ns.db.runs[ns.groupRun].stop = time() end
		ns.groupRun, ns.char.group = nil, nil
	end
	local present, complete = {}, true
	for unit in ns.GroupUnits() do
		local id = ns.Snapshot(unit, "group")
		if id then
			present[id] = true
			if ns.instanceRun then ns.AddToRun(ns.instanceRun, id) end
			if home and not instanceGroup then
				ns.groupRun = ns.groupRun or GroupRun()
				ns.AddToRun(ns.groupRun, id)
			end
		elseif not Plain(UnitExists(unit)) or Plain(UnitIsPlayer(unit)) and not Plain(UnitIsUnit(unit, "player")) then
			complete = false -- a member the game cannot name yet
		end
	end
	SetCurrentRun()
	ns.CheckGroup(present, complete)
end

-- A group can go on for hours without a change, and that is still one meeting and one run.
ns.On("PLAYER_LOGIN", function()
	C_Timer.NewTicker(5 * 60, function()
		local group, instance = ns.db.runs[ns.groupRun or 0], CurrentInstance()
		if group then group.stop = time() end
		if instance and not instance.result then instance.stop = time() end
		for unit in ns.GroupUnits() do
			local id = ns.Snapshot(unit) -- also "last seen"
			if id then ns.CountMeeting(id) end
		end
	end)
end)

local rosterSoon = ns.Throttle(1, ScanRoster)
ns.On("GROUP_ROSTER_UPDATE", rosterSoon)
ns.On("UNIT_LEVEL", function(_, unit)
	unit = Plain(unit)
	if unit and unit:find("^party%d") then ns.Snapshot(unit) end
end)

local function ScanScoreboard()
	local run = CurrentInstance()
	if not run or not ns.IsPvPRun(run) then return end
	local mine = Plain(GetBattlefieldArenaFaction())
	for i = 1, GetNumBattlefieldScores() do
		local s = C_PvP.GetScoreInfo(i)
		-- The name stays readable during a match; the rest opens up at the end.
		local name = s and ns.CanonName(s.name)
		if name then
			local side = Plain(s.faction)
			local id = ns.GetPlayer(name, s.guid, "bg")
			if id then
				local faction
				if Plain(C_PvP.IsMatchFactional()) then
					faction = side == 0 and "Horde" or side == 1 and "Alliance" or nil
				end
				ns.Touch(id, { class = Plain(s.classToken), race = Plain(s.raceName), faction = faction })
				ns.FillIn(id)
				-- While the sides are hidden, your own are known from the group; the rest wait.
				if mine and side then ns.AddToRun(ns.instanceRun, id, side ~= mine) end
			end
		end
	end
end
ns.On("UPDATE_BATTLEFIELD_SCORE", ns.Throttle(2, ScanScoreboard))

local scoreTicker
local function WatchScoreboard(on)
	if on and not scoreTicker then
		RequestBattlefieldScoreData()
		scoreTicker = C_Timer.NewTicker(30, function() RequestBattlefieldScoreData() end)
	elseif not on and scoreTicker then
		scoreTicker:Cancel()
		scoreTicker = nil
	end
end

local function CheckInstance()
	ns.UpdatePlace()
	local name, itype, _, diff, _, _, _, inst = GetInstanceInfo()
	local kind = INSTANCE_KIND[itype]
	local saved = ns.char.instance
	local run = saved and ns.db.runs[saved]
	local pvp = kind == "bg" or kind == "arena"
	if kind then
		if not (run and run.inst == inst and run.kind == kind) or time() - run.stop > DUNGEON_RESUME then
			saved = ns.NewRun(kind, Plain(name) or "?", inst, not pvp and Plain(diff) or nil)
			ns.char.instance = saved
		end
		ns.instanceRun = saved
		ns.RunEntered(saved)
	else
		if ns.instanceRun then
			ns.db.runs[ns.instanceRun].stop = time()
			ns.RunLeft(ns.instanceRun)
		end
		-- Dungeons can be walked back into. A battleground that was left is over.
		if run and ns.IsPvPRun(run) then ns.char.instance = nil end
		ns.instanceRun = nil
	end
	SetCurrentRun()
	WatchScoreboard(pvp)
	rosterSoon()
end
local instanceSoon = ns.Throttle(1, CheckInstance)
-- Checked at once so the first messages get the right tags, then again shortly
-- after, when the zone name has settled.
ns.On("PLAYER_ENTERING_WORLD", function()
	CheckInstance()
	instanceSoon()
end)
ns.On("ZONE_CHANGED_NEW_AREA", instanceSoon)

ns.On("ZONE_CHANGED", ns.UpdatePlace)
ns.On("ZONE_CHANGED_INDOORS", ns.UpdatePlace)

ns.On("ENCOUNTER_END", function(_, _, boss, _, _, success)
	local run = CurrentInstance()
	boss = Plain(boss)
	if not run or not boss or Plain(success) ~= 1 then return end
	for _, b in ipairs(run.bosses) do
		if b == boss then -- already dead in this run, so this is a fresh one
			ns.char.instance = nil
			CheckInstance()
			run = ns.db.runs[ns.instanceRun]
			break
		end
	end
	run.bosses[#run.bosses + 1] = boss
end)

ns.On("PVP_MATCH_COMPLETE", function(_, winner)
	local run = CurrentInstance()
	if not run then return end
	local mine = Plain(GetBattlefieldArenaFaction())
	winner = Plain(winner)
	if winner == 0 or winner == 1 then
		run.result = mine and (winner == mine and "Won" or "Lost") -- unknown without your side
	elseif winner then
		run.result = "Draw"
	end
	RequestBattlefieldScoreData()
	ns.RunLeft(ns.instanceRun)
end)
