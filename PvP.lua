-- PvP history: who you and your group killed, who killed you, who attacked you.
--
-- Addons cannot read the combat log. These are the sources that remain:
--   PARTY_KILL                  killing blows by you, your pet and your group
--   CHAT_MSG_COMBAT_HONOR_GAIN  honorable kills, without who landed the blow
--   C_DeathRecap                what hit you, or a group member, before the death
--   C_DamageMeter               who damaged you in a fight and which group members
--                               died in it, once it is over
local _, ns = ...
local Plain, isSecret = ns.Plain, ns.isSecret

local SAME_KILL = 10   -- seconds within which two reports of one victim are one kill
local AFTER_FIGHT = 5  -- wait after combat, so a death is filed before its attackers

local function IsPlayerGUID(guid)
	return type(guid) == "string" and guid:find("^Player%-") ~= nil
end

local function GroupUnits()
	local raid = IsInRaid()
	local n = GetNumGroupMembers()
	return raid and "raid" or "party", raid and n or n - 1
end

-- The group member a killing blow belongs to, and whether it was their pet's.
local function GroupAttacker(guid)
	local prefix, n = GroupUnits()
	for i = 1, n do
		local unit = prefix .. i
		if Plain(UnitGUID(unit)) == guid then return unit, false end
		if Plain(UnitGUID(prefix .. "pet" .. i)) == guid then return unit, true end
	end
end

local function IsAlly(id)
	for _, runId in ipairs({ ns.groupRun or 0, ns.instanceRun or 0 }) do
		local run = ns.db.runs[runId]
		for _, pid in ipairs(run and run.players or {}) do
			if pid == id then return true end
		end
	end
	return false
end

-- Finds or creates the profile for a name that came without an id. The game may
-- give the first name only, so opponents in this battleground are tried too.
local function PlayerByName(said)
	local name = ns.CanonName(said)
	if not name or name == UNKNOWN or name == UNKNOWNOBJECT or name == COMBATLOG_UNKNOWN_UNIT then return nil end
	local id = ns.FindPlayer(name)
	if id then return id end
	local run = ns.instanceRun and ns.db.runs[ns.instanceRun]
	for _, pid in ipairs(run and run.foes or {}) do
		local p = ns.db.players[pid]
		if p and ns.SameName(said, p.name) then return pid end
	end
	return (ns.GetPlayer(name, nil, "pvp"))
end

-- Kills ----------------------------------------------------------------------

local killedAt = {} -- player id -> when their last death was recorded
local died = {}     -- the last few players seen dying: { guid, t }

local function LogKill(kind, id, text, ctx)
	killedAt[id] = GetTime()
	ns.Log(kind, id, text, ctx)
end

local function JustKilled(id)
	return killedAt[id] and GetTime() - killedAt[id] < SAME_KILL
end

ns.On("PARTY_KILL", function(_, attacker, victim)
	if not ns.ready or isSecret(attacker) or isSecret(victim) or not IsPlayerGUID(victim) then return end
	local mine, pet = attacker == ns.myGUID, false
	if not mine and attacker == Plain(UnitGUID("pet")) then mine, pet = true, true end
	local unit
	if not mine then
		unit, pet = GroupAttacker(attacker)
		if not unit then return end
	end
	local _, _, _, _, _, name, surname = GetPlayerInfoByGUID(victim)
	name = ns.CanonName(name, surname)
	if not name then
		local token = Plain(UnitTokenFromGUID(victim))
		name = token and ns.CanonName(UnitName(token))
	end
	local id = ns.GetPlayer(name, victim, "pvp")
	if not id or JustKilled(id) then return end
	ns.RefreshPlayer(id, victim)
	if mine then
		LogKill("k", id, pet and "Killing blow by your pet" or "Killing blow")
	else
		local who = ns.CanonName(UnitName(unit)) or "a group member"
		LogKill("K", id, "Killing blow by " .. who .. (pet and "'s pet" or ""))
	end
end)

local GroupMemberDied

ns.On("UNIT_DIED", function(_, guid)
	if isSecret(guid) or not IsPlayerGUID(guid) then return end
	table.insert(died, 1, { guid = guid, t = GetTime() })
	died[11] = nil
	if ns.ready and guid ~= ns.myGUID then GroupMemberDied(guid) end
end)

-- "Name dies, honorable kill Rank: ..." is cut off after its first fixed words,
-- because what follows differs between ranks and languages.
local honorPatterns = {}

local function HonorPattern(global)
	if type(global) ~= "string" then return end
	local before, after = global:match("^([^%%]*)%%1?%$?s([^%%]+)")
	if not before then return end
	local function Escape(s) return (s:gsub("(%p)", "%%%1")) end
	honorPatterns[#honorPatterns + 1] = "^" .. Escape(before) .. "(.-)" .. Escape(after)
end

local function HonorVictim(text)
	for _, pattern in ipairs(honorPatterns) do
		local said = text:match(pattern)
		if said and said ~= "" then
			-- A first name alone is matched to someone just seen dying.
			for _, d in ipairs(died) do
				local id = GetTime() - d.t < SAME_KILL and ns.FindPlayer(nil, d.guid)
				if id and ns.SameName(said, ns.db.players[id].name) then return id end
			end
			return PlayerByName(said)
		end
	end
end

ns.On("CHAT_MSG_COMBAT_HONOR_GAIN", function(_, text)
	if not ns.ready or isSecret(text) or not text then return end
	local ctx = ns.Context()
	-- The killing blow is reported separately, in either order. It says more, so
	-- this line only counts when that report does not come.
	C_Timer.After(2, function()
		local id = HonorVictim(text)
		if id and not JustKilled(id) then
			LogKill("K", id, "Honorable kill with your group", ctx)
		end
	end)
end)

-- Deaths ---------------------------------------------------------------------

local hurtAt = {}  -- player id -> when they were last recorded killing or attacking you
local lastDeath    -- time stamp of the last death that was read

local function MeterOn()
	return C_DamageMeter and Plain(C_DamageMeter.IsDamageMeterAvailable()) and C_CVar.GetCVarBool("damageMeterEnabled") or false
end
ns.MeterOn = MeterOn

local function Hit(e)
	local spell = Plain(e.spellName)
	local amount = Plain(e.amount)
	return (spell or "Melee") .. (amount and " for " .. amount or "")
end

-- Compares a killer with the player who died, for the log and the Ganker label.
-- Returns "" when either level is not known.
local function Compare(id, guid, victimLevel, count)
	local p = ns.db.players[id]
	local seen = guid and ns.LevelSeen(guid)
	if seen then ns.Update(id, { level = seen }) end
	if not victimLevel or victimLevel <= 0 or not p.high and not p.level then return "" end
	local gap = not p.high and p.level - victimLevel or nil
	if count and (not gap or gap >= ns.GANK_GAP) then ns.AddGank(id, gap) end
	return " (level " .. (gap and p.level or "??") .. " against " .. victimLevel .. ")"
end

local function ReadDeath(ctx, myLevel, try)
	local events = C_DeathRecap.HasRecapEvents() and C_DeathRecap.GetRecapEvents()
	local last = events and events[1]
	local stamp = last and Plain(last.timestamp)
	-- The recap can arrive a moment after the death; until then it is empty or
	-- still shows the previous one.
	if not last or (stamp and stamp == lastDeath) then
		if try < 3 then C_Timer.After(1, function() ReadDeath(ctx, myLevel, try + 1) end) end
		return
	end
	lastDeath = stamp

	local players, seen = {}, {}
	for i, e in ipairs(events) do
		local guid = Plain(e.sourceGUID)
		if IsPlayerGUID(guid) and guid ~= ns.myGUID and not seen[guid] then
			seen[guid] = true
			local id = ns.GetPlayer(ns.CanonName(e.sourceName), guid, "pvp")
			if id then
				ns.RefreshPlayer(id, guid)
				players[#players + 1] = { id = id, guid = guid, e = e, killer = i == 1 }
			end
		end
	end
	-- A pet's owner is not named. With a single opponent there is no doubt.
	local lastGUID = Plain(last.sourceGUID)
	local byPet = type(lastGUID) == "string" and lastGUID:find("^Pet%-") and #players == 1
	for _, p in ipairs(players) do
		if p.killer or byPet then
			hurtAt[p.id] = GetTime()
			local levels = Compare(p.id, p.guid, myLevel, not ns.Dueled(p.id, math.max(0, GetTime() - 15)))
			ns.Log("v", p.id, (byPet and "Killing blow by their pet" or "Killing blow: " .. Hit(p.e)) .. levels, ctx)
		elseif not MeterOn() then
			-- With the damage meter on, it reports these more fully after the fight.
			hurtAt[p.id] = GetTime()
			ns.Log("a", p.id, "Hit you before you died: " .. Hit(p.e), ctx)
		end
	end
end

ns.On("PLAYER_DEAD", function()
	if not ns.ready or not C_DeathRecap then return end
	local ctx, myLevel = ns.Context(), Plain(UnitLevel("player"))
	C_Timer.After(0.5, function() ReadDeath(ctx, myLevel, 1) end)
end)

-- Deaths in your group -------------------------------------------------------

-- The game tells who died at once, but who did it only through the damage meter,
-- after the fight. So a death is noted here and completed later.

local sessions = {}  -- damage meter fights that may hold deaths not read yet
local waiting = {}   -- { guid, id, level, ctx, tries }, oldest first
local MAX_TRIES = 4

local function MemberByGUID(guid)
	local prefix, n = GroupUnits()
	for i = 1, n do
		if Plain(UnitGUID(prefix .. i)) == guid then return prefix .. i end
	end
end

-- Remembered with the character, because the meter keeps its fights over a reload.
local function ReadBefore(key)
	local done = ns.char.deathsRead or {}
	ns.char.deathsRead = done
	for _, k in ipairs(done) do
		if k == key then return true end
	end
	table.insert(done, 1, key)
	done[41] = nil
	return false
end

-- Files one death. Returns false while the game does not show it yet.
local function ReadMemberDeath(guid, name, recapID)
	if not Plain(C_DeathRecap.HasRecapEvents(recapID)) then return false end
	local events = C_DeathRecap.GetRecapEvents(recapID)
	local last = not isSecret(events) and events and events[1]
	if not last or isSecret(last) or isSecret(last.sourceGUID) then return false end
	local stamp = Plain(last.timestamp)
	if ReadBefore(guid .. "/" .. (stamp or recapID)) then return true end

	local noted
	for i, d in ipairs(waiting) do
		if d.guid == guid then noted = table.remove(waiting, i) break end
	end
	local stats = ns.db.stats
	stats.groupRead = stats.groupRead + 1

	local killer, byPet = Plain(last.sourceGUID), false
	if type(killer) == "string" and killer:find("^Pet%-") then
		-- A pet's owner is not named. With a single opponent there is no doubt.
		killer, byPet = nil, true
		for _, e in ipairs(events) do
			local g = Plain(e.sourceGUID)
			if IsPlayerGUID(g) and g ~= guid then
				if killer and killer ~= g then return true end
				killer = g
				last = e
			end
		end
	end
	if not IsPlayerGUID(killer) or killer == guid or killer == ns.myGUID then return true end
	local id = ns.GetPlayer(ns.CanonName(last.sourceName), killer, "pvp")
	if not id or IsAlly(id) then return true end
	ns.RefreshPlayer(id, killer)
	local victim = noted and noted.id or ns.FindPlayer(name, guid)
	local v = victim and ns.db.players[victim]
	-- Someone of the victim's own side can only have killed them in a duel.
	local p = ns.db.players[id]
	local enemy = not (v and v.faction and v.faction == p.faction)
	local levels = Compare(id, killer, noted and noted.level or v and v.level, enemy)
	local how = byPet and ", by their pet" or ", with " .. Hit(last):gsub("^Melee", "melee")
	ns.Log("V", id, (v and v.name or name or "A group member") .. how .. levels, noted and noted.ctx)
	return true
end

local ReadGroupDeathsSoon

local function ReadGroupDeaths()
	if InCombatLockdown() or not C_DamageMeter or not C_DeathRecap then return end -- called again when combat ends
	for session in pairs(sessions) do
		-- pcall: the meter may have dropped an old fight by now.
		local ok, s = pcall(C_DamageMeter.GetCombatSessionFromID, session, Enum.DamageMeterType.Deaths)
		local list = ok and not isSecret(s) and s and s.combatSources
		if list and not isSecret(list) then
			local complete = true
			for _, source in ipairs(list) do
				local recapID, guid = Plain(source.deathRecapID), Plain(source.sourceGUID)
				if IsPlayerGUID(guid) and guid ~= ns.myGUID and recapID and recapID ~= 0 then
					complete = ReadMemberDeath(guid, ns.CanonName(source.name), recapID) and complete
				end
			end
			if complete and #waiting == 0 then sessions[session] = nil end
		end
	end
	for i = #waiting, 1, -1 do
		local d = waiting[i]
		d.tries = d.tries + 1
		if d.tries >= MAX_TRIES then
			table.remove(waiting, i)
			ns.db.stats.groupMissed = ns.db.stats.groupMissed + 1
		end
	end
	if #waiting > 0 then ReadGroupDeathsSoon() else sessions = {} end
end
ReadGroupDeathsSoon = ns.Throttle(AFTER_FIGHT, ReadGroupDeaths)

function GroupMemberDied(guid)
	local unit = MemberByGUID(guid)
	if not unit or UnitIsFeignDeath and Plain(UnitIsFeignDeath(unit)) then return end
	waiting[#waiting + 1] = {
		guid = guid, id = ns.Snapshot(unit, "group"), level = Plain(UnitLevel(unit)), ctx = ns.Context(), tries = 0,
	}
	ReadGroupDeathsSoon()
end

-- Attackers ------------------------------------------------------------------

local fights = {} -- damage meter session -> { ctx, t, done = { [player id] = true } }

ns.On("DAMAGE_METER_COMBAT_SESSION_UPDATED", function(_, kind, session)
	if not ns.ready or isSecret(kind) or isSecret(session) then return end
	-- Session 0 is the running total of every fight.
	if not session or session == 0 then return end
	sessions[session] = true
	if kind ~= Enum.DamageMeterType.DamageTaken then return end
	if not InCombatLockdown() then return end
	local fight = fights[session]
	if not fight then
		fights[session] = { ctx = ns.Context(), t = GetTime(), done = {} }
	elseif fight.read then -- back in a fight that the rest of the group kept going
		fight.ctx, fight.t, fight.read = ns.Context(), GetTime(), nil
	end
end)

ns.On("DAMAGE_METER_RESET", function() fights, sessions = {}, {} end)

local function ReadFight(session, fight)
	local source = C_DamageMeter.GetCombatSessionSourceFromID(session, Enum.DamageMeterType.DamageTaken, ns.myGUID)
	if isSecret(source) then return false end
	local spells = source and source.combatSpells
	if isSecret(spells) then return false end
	local order, by = {}, {}
	for _, s in ipairs(spells or {}) do
		local d = s.combatSpellDetails
		if isSecret(d) or isSecret(d.unitName) or isSecret(d.isMob) then return false end
		-- Only players carry a class here; falling, fire and the like have no name.
		local class, name = Plain(d.unitClassFilename), Plain(d.unitName)
		local barePet = Plain(d.isPet) and not Plain(s.creatureName)
		if name and class and not d.isMob and not barePet then
			local a = by[name]
			if not a then
				a = { name = name, class = class, amount = 0, spells = {} }
				by[name] = a
				order[#order + 1] = a
			end
			a.amount = a.amount + (Plain(s.totalAmount) or 0)
			local spell = Plain(s.spellID) and Plain(C_Spell.GetSpellName(s.spellID))
			if spell and #a.spells < 4 then a.spells[#a.spells + 1] = spell end
		end
	end
	for _, a in ipairs(order) do
		local id = PlayerByName(a.name)
		if id and not fight.done[id] and not IsAlly(id) and not ns.Dueled(id, fight.t) then
			fight.done[id] = true
			if (hurtAt[id] or -1) < fight.t then
				ns.Touch(id, { class = a.class })
				ns.Log("a", id, "Hit you for " .. a.amount .. (#a.spells > 0 and ": " .. table.concat(a.spells, ", ") or ""), fight.ctx)
			end
			hurtAt[id] = GetTime()
		end
	end
	return true
end

local function ReadFights()
	if InCombatLockdown() then return end -- hidden until combat ends; that ends with another call
	for session, fight in pairs(fights) do
		if not fight.read then fight.read = ReadFight(session, fight) end
	end
	ReadGroupDeaths()
end
ns.On("PLAYER_REGEN_ENABLED", ns.Throttle(AFTER_FIGHT, ReadFights))

-- Start-up -------------------------------------------------------------------

ns.On("PLAYER_LOGIN", function()
	HonorPattern(COMBATLOG_HONORGAIN)
	HonorPattern(COMBATLOG_HONORGAIN_NO_RANK)
	local s = ns.db.settings
	if C_DamageMeter and not MeterOn() and not s.meterHint then
		s.meterHint = true
		C_Timer.After(8, function()
			ns.Print("Players who attack you and don't kill you can only be saved while the game's own damage meter is on. "
				.. "Type |cffffd100/pj meter|r to turn it on.")
		end)
	end
end)
