-- Where you went, and where the people in your party or raid went, for the Journey tab.
--
-- A path is saved in stretches, a line of text each. README.txt has the format. Positions
-- are in yards on the continent, so a path goes on over the borders of zones. A stretch
-- ends where the path does: at a flight, a boat, a teleport, a loading screen or logging
-- out. The way back from the graveyard is a stretch of its own kind.
--
-- Only the points are kept that are needed to tell where someone was at any moment to
-- within a few yards. A straight way and a long stand take two.
local _, ns = ...
local Plain = ns.Plain

local EVERY = 1       -- seconds between two looks
local EVERY_RAID = 2  -- and at the others in a raid, which can be 39
local OFF = 6         -- yards a point left out may be off
local OFF_PARTY = 12  -- the same for the others, who are mostly where you are
local OFF_RAID = 25   -- and in a raid, which can be 39 others
local MOST = 80       -- seconds between two kept points, so that comparing the looks stays quick
local LONG = 200      -- points in one stretch; a longer one goes on in the next
local LOST = 30       -- seconds without a position that end a stretch
local HOME = { [8690] = true, [556] = true } -- Hearthstone and Astral Recall
local TELEPORT, PORTAL = 3561, 10059 -- to Stormwind; all others are named alike
local MOUNTED = 14    -- yards a second, when the game does not tell your speed
local SLIP = 12       -- yards you may be further than your speed explains, in RIDE seconds
local RIDE = 2        -- a slow boat is not told from walking in less
local ABOARD = 100    -- yards around you in which the others are on your boat

-- The letters of README.txt in words, for /pj status and the debug panel.
local KINDS = { w = "on foot or riding", g = "as a ghost", f = "on a flight path", s = "on a boat or zeppelin" }
local HOW = {
	C = "went on", L = "logged in", H = "hearthstone", T = "teleport", P = "portal", S = "summoned",
	B = "boat or zeppelin", D = "out of a dungeon", N = "position came back", J = "cause unknown",
}

local recorders = {}  -- owner -> the stretch being made; an owner is c<character> or p<player>
local begins = "L"    -- how your next stretch begins, see README.txt
local magic = { at = -math.huge } -- what may take you elsewhere: how, and when it was cast
local lastSpell       -- the last spell you cast, for /pj status

-- Finding out where someone is ---------------------------------------------------

-- The continent, the yards on it and the function that told, or nothing in dungeons and
-- wherever else the game does not tell. The first function knows all of a raid. Both use
-- the same yards.
local function WhereIs(unit)
	local x, y, _, land = UnitPosition(unit)
	if Plain(x) and Plain(y) and Plain(land) then return land, x, y, "UnitPosition" end
	local map = Plain(C_Map.GetBestMapForUnit(unit))
	local spot = map and Plain(C_Map.GetPlayerMapPosition(map, unit))
	if not spot or ns.isSecret((spot:GetXY())) then return end
	local continent, pos = C_Map.GetWorldPosFromMapPos(map, spot)
	if not Plain(continent) then return end
	x, y = pos:GetXY()
	return continent, x, y, "map"
end

-- Whether something carries you: a boat or a zeppelin. You are faster then than you move.
-- The game has no function for it.
local carried, swift = false, false
local from -- where you were RIDE seconds ago: { x, y, time, continent, your highest speed since }
local function UpdateCarried(r, continent, x, y, now)
	local speed = Plain(GetUnitSpeed("player")) or MOUNTED
	-- After a loading screen you are where you were before it, on the boat or not.
	if not r or not from or from[4] ~= continent then
		from = { x, y, now, continent, speed }
		return
	end
	from[5] = math.max(from[5], speed)
	if now - from[3] < RIDE - 0.1 then return end -- the clock of the game is not exact
	local dx, dy, reach = x - from[1], y - from[2], from[5] * (now - from[3]) + SLIP
	local fast = not Plain(UnitOnTaxi("player")) and dx * dx + dy * dy > reach * reach
	from = { x, y, now, continent, speed }
	-- Once can be a leap.
	local was = carried
	carried, swift = fast and swift, fast
	if carried ~= was then ns.Debug("Travel", carried and "Something carries you: a boat or a zeppelin" or "Nothing carries you anymore") end
end

-- w on foot or riding, g as a ghost, f on a flight path, s on a boat or a zeppelin.
local function KindOf(unit, aboard)
	return Plain(UnitIsGhost(unit)) and "g" or Plain(UnitOnTaxi(unit)) and "f" or aboard and "s" or "w"
end

-- Writing stretches -----------------------------------------------------------------

local function Round(n) return math.floor(n + 0.5) end

-- Points are { x, y, t }, with t on the clock of GetTime.
local function Keep(r, point)
	-- Rounded as a whole, so that the steps do not add up to an error.
	local x, y, t = Round(point[1]), Round(point[2]), Round(point[3] - r.startedAt)
	r.steps[#r.steps + 1] = x - r.x .. "," .. y - r.y .. "," .. t - r.t
	r.x, r.y, r.t = x, y, t
	r.kept, r.between = point, {}
end

local function Begin(owner, kind, how, continent, x, y, now)
	local mine = owner:sub(1, 1) == "c"
	local r = {
		owner = owner, kind = kind, how = how, continent = continent,
		off = mine and OFF or IsInRaid() and OFF_RAID or OFF_PARTY,
		leap = mine and 40 or 400,
		startedAt = now, x = Round(x), y = Round(y), t = 0,
		steps = {}, kept = { x, y, now }, between = {}, -- the looks since the last kept point
	}
	r.head = table.concat({ time(), kind, how, continent, r.x, r.y }, ";") .. ";"
	recorders[owner] = r
end

local function IsMine(r) return r.owner:sub(1, 1) == "c" end

local function Latest(r) return r.between[#r.between] or r.kept end

-- Returns how a stretch that goes on from here begins. A single look is nothing to draw
-- and is dropped; the next stretch then begins as that one did.
local function Finish(r)
	recorders[r.owner] = nil
	if #r.between > 0 then Keep(r, Latest(r)) end
	if #r.steps == 0 then return r.kind == "g" and "N" or r.how end
	local paths = ns.db.paths
	paths[r.owner] = paths[r.owner] or {}
	local mine, at = paths[r.owner], nil
	for i, line in ipairs(mine) do
		if line:sub(1, #r.head) == r.head then at = i end -- the start of it came back with an import
	end
	mine[at or #mine + 1] = r.head .. table.concat(r.steps, " ")
	if IsMine(r) then ns.Debug("Path", "Saved your way: %s, began as %s (%s), %d points, %d seconds", KINDS[r.kind], r.how, HOW[r.how], #r.steps + 1, r.t) end
	return "C"
end

-- Whether every look since the last kept point is close to where someone would have been
-- at that time on the straight way to this one.
local function Straight(r, x, y, now)
	local from = r.kept
	local span = now - from[3]
	for _, p in ipairs(r.between) do
		local part = (p[3] - from[3]) / span
		local dx, dy = from[1] + (x - from[1]) * part - p[1], from[2] + (y - from[2]) * part - p[2]
		if dx * dx + dy * dy > r.off * r.off then return false end
	end
	return true
end

local function Add(r, x, y, now)
	local n = #r.between
	local last, before = r.between[n], r.between[n - 1] or r.kept
	if last and last[1] == x and last[2] == y and before[1] == x and before[2] == y then
		last[3] = now -- still standing there
		return
	end
	if last and now - r.kept[3] > MOST or not Straight(r, x, y, now) then Keep(r, last) end
	table.insert(r.between, { x, y, now })
end

-- Too far for the time since the last look, even on a flight path. The game may tell the
-- place of someone far away only now and then, so others can seem to leap.
local function Jumped(r, x, y, now)
	local last = Latest(r)
	local dx, dy, reach = x - last[1], y - last[2], r.leap + 40 * (now - last[3])
	return dx * dx + dy * dy > reach * reach
end

-- How you came to be elsewhere all at once.
local function HowMoved()
	local how = GetTime() - magic.at < LOST and magic.how or carried and "B" or "J"
	magic.at = -math.huge -- it works once
	return how
end

-- For /pj status and the debug panel.
local function Moved(how)
	ns.lastMove = { how = how, means = HOW[how], spell = lastSpell }
	ns.Debug("Travel", "A leap or a loading screen, saved as %s (%s), last spell %s", how, HOW[how], lastSpell or "none")
end

-- For /pj status: how often the game was asked for the place of someone in your group and
-- told it, in your fights and outside of them, and how often they stood and then leapt
-- further than anyone can go, so that it must have been late.
ns.placesTold = { calm = { asked = 0, told = 0, late = 0 }, fight = { asked = 0, told = 0, late = 0 } }
local function Count(r, continent, x, y, now)
	local places = ns.placesTold[InCombatLockdown() and "fight" or "calm"]
	places.asked = places.asked + 1
	if not continent then return end
	places.told = places.told + 1
	if not r then return end
	local last, before = Latest(r), r.between[#r.between - 1] or r.kept
	local reach = 1.5 * MOUNTED * (now - last[3])
	if last[1] == before[1] and last[2] == before[2] and (x - last[1]) ^ 2 + (y - last[2]) ^ 2 > reach * reach then places.late = places.late + 1 end
end

local function Look(owner, unit, mine)
	local continent, x, y = WhereIs(unit)
	local now, r = GetTime(), recorders[owner]
	if not mine then Count(r, continent, x, y, now) end
	if not continent then return end
	local aboard
	if mine then
		UpdateCarried(r, continent, x, y, now)
		aboard = carried
	elseif carried then
		local you = recorders["c" .. ns.charId]
		local at = you and you.continent == continent and Latest(you)
		aboard = at and (at[1] - x) ^ 2 + (at[2] - y) ^ 2 < ABOARD * ABOARD
	end
	local kind, how = KindOf(unit, aboard), "J"
	if r then
		local jumped = r.continent ~= continent or Jumped(r, x, y, now)
		if not jumped and r.kind == kind and #r.steps < LONG then return Add(r, x, y, now) end
		local goesOn = Finish(r)
		if not jumped then
			-- The graveyard can be so near that you hardly moved.
			how = kind == "g" and "J" or goesOn
		elseif mine then
			how = HowMoved()
			Moved(how)
		end
	elseif mine then
		how, begins = begins, "N"
	end
	Begin(owner, kind, how, continent, x, y, now)
end

-- When to look ------------------------------------------------------------------------

local othersAt = -math.huge -- when it was last asked

local function LookAround()
	local now = GetTime()
	for _, r in pairs(recorders) do
		if now - Latest(r)[3] > LOST then
			if IsMine(r) then ns.Debug("Path", "The game has not told your position for %d seconds", LOST) end
			Finish(r)
		end
	end
	if not ns.db.settings.paths or IsInInstance() then return end
	Look("c" .. ns.charId, "player", true)
	if IsInRaid() and now - othersAt < EVERY_RAID - 0.1 then return end
	othersAt = now
	for unit in ns.GroupUnits() do
		local id = ns.FindPlayer(nil, Plain(UnitGUID(unit)))
		if id then Look("p" .. id, unit) end
	end
end

local function FinishAll()
	for _, r in pairs(recorders) do Finish(r) end
end

local wasInside, leaving = false, "J"

ns.On("PLAYER_ENTERING_WORLD", function(_, login, reload)
	FinishAll()
	if login then
		begins = "L"
	elseif reload then
		begins = "C"
	else
		begins = leaving == "J" and wasInside and "D" or leaving
		Moved(begins)
	end
	wasInside = IsInInstance()
	if wasInside then carried = false end
end)
ns.On("PLAYER_LEAVING_WORLD", function() -- also when you log out
	FinishAll()
	leaving = HowMoved()
end)
ns.On("PLAYER_LOGIN", function() C_Timer.NewTicker(EVERY, LookAround) end)

-- The part of a spell's name that all of its kind share: "Teleport" of "Teleport: Stormwind".
local function Family(spell) return (C_Spell.GetSpellName(spell) or ""):match("^([^:]+):") end

local function HowCasts(spell)
	if HOME[spell] then return "H" end
	local name = C_Spell.GetSpellName(spell) or ""
	local teleport, portal = Family(TELEPORT), Family(PORTAL)
	if teleport and name:find(teleport, 1, true) == 1 then return "T" end
	return portal and name:find(portal, 1, true) == 1 and "P" or nil
end

ns.OnMine("UNIT_SPELLCAST_SUCCEEDED", function(_, _, _, spell)
	spell = Plain(spell)
	if not spell then return end
	lastSpell = spell
	local how = HowCasts(spell)
	if how then
		magic = { how = how, at = GetTime() }
		ns.Debug("Travel", "Cast the spell %s, which counts as %s (%s)", spell, how, HOW[how])
	end
end)
hooksecurefunc(C_SummonInfo, "ConfirmSummon", function()
	magic = { how = "S", at = GetTime() }
	ns.Debug("Travel", "Accepted a summoning")
end)

-- For the rest of the addon ---------------------------------------------------------------

-- All paths by owner, those being made too: they are finished as if they ended now, and go on.
function ns.AllPaths()
	local all = {}
	for owner, stretches in pairs(ns.db.paths) do all[owner] = stretches end
	for owner, r in pairs(recorders) do
		local steps, last = { unpack(r.steps) }, Latest(r)
		if #r.between > 0 then
			steps[#steps + 1] = Round(last[1]) - r.x .. "," .. Round(last[2]) - r.y .. "," .. Round(last[3] - r.startedAt) - r.t
		end
		if #steps > 0 then
			local stretches = {}
			for i, stretch in ipairs(all[owner] or {}) do stretches[i] = stretch end
			stretches[#stretches + 1] = r.head .. table.concat(steps, " ")
			all[owner] = stretches
		end
	end
	return all
end

-- Forgets where a player went.
function ns.ForgetPath(id)
	recorders["p" .. id], ns.db.paths["p" .. id] = nil, nil
end

-- For /pj status: the size of the saved paths in bytes, yours and those of others, and of
-- how many of your group there are and the game tells the place now, by function.
function ns.PathStatus()
	local mine, others, group, seen = 0, 0, 0, { UnitPosition = 0, map = 0 }
	for owner, stretches in pairs(ns.db.paths) do
		local size = 0
		for _, stretch in ipairs(stretches) do size = size + #stretch end
		if owner:sub(1, 1) == "c" then mine = mine + size else others = others + size end
	end
	for unit in ns.GroupUnits() do
		if Plain(UnitGUID(unit)) ~= ns.myGUID then
			group = group + 1
			local how = select(4, WhereIs(unit))
			if how then seen[how] = seen[how] + 1 end
		end
	end
	return mine, others, group, seen, select(4, WhereIs("player"))
end

-- Your level-ups, for the same map. Deaths are in PvP.lua.
ns.On("PLAYER_LEVEL_UP", function(_, level) ns.Log("L", 0, "Reached level " .. level) end)
