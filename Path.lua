-- Where you went, and where the people in your party or raid went, for the Journey tab.
--
-- A path is saved in stretches, a line of text each. README.txt has the format. Positions
-- are in yards on the continent, so a path goes on over the borders of zones. A stretch
-- ends where the path does: at a flight, a teleport, a loading screen or logging out. The
-- way back from the graveyard is a stretch of its own kind.
--
-- Only the points are kept that are needed to tell where someone was at any moment to
-- within a few yards. A straight way and a long stand take two.
local _, ns = ...
local Plain = ns.Plain

local EVERY = 2       -- seconds between two looks
local OFF = 6         -- yards a point left out may be off
local OFF_PARTY = 12  -- the same for the others, who are mostly where you are
local OFF_RAID = 25   -- and in a raid, which can be 39 others
local MOST = 40       -- looks between two kept points, so that comparing them stays quick
local LONG = 200      -- points in one stretch; a longer one goes on in the next
local LOST = 30       -- seconds without a position that end a stretch
local HEARTHSTONE = 8690

local recorders = {}  -- owner -> the stretch being made; an owner is c<character> or p<player>
local begins = "L"    -- how your next stretch begins, see README.txt
local hearthAt = -math.huge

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

-- w on foot or riding, g as a ghost, f on a flight path.
local function KindOf(unit)
	return Plain(UnitIsGhost(unit)) and "g" or Plain(UnitOnTaxi(unit)) and "f" or "w"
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
		owner = owner, kind = kind, continent = continent,
		off = mine and OFF or IsInRaid() and OFF_RAID or OFF_PARTY,
		leap = mine and 40 or 400,
		startedAt = now, x = Round(x), y = Round(y), t = 0,
		steps = {}, kept = { x, y, now }, between = {}, -- the looks since the last kept point
	}
	r.head = table.concat({ time(), kind, how, continent, r.x, r.y }, ";") .. ";"
	recorders[owner] = r
end

local function Latest(r) return r.between[#r.between] or r.kept end

-- A single look is nothing to draw and is dropped.
local function Finish(r)
	recorders[r.owner] = nil
	if #r.between > 0 then Keep(r, Latest(r)) end
	if #r.steps == 0 then return end
	local paths = ns.db.paths
	paths[r.owner] = paths[r.owner] or {}
	table.insert(paths[r.owner], r.head .. table.concat(r.steps, " "))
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
	if n >= MOST or not Straight(r, x, y, now) then Keep(r, last) end
	table.insert(r.between, { x, y, now })
end

-- Too far for the time since the last look, even on a flight path. The game may tell the
-- place of someone far away only now and then, so others can seem to leap.
local function Jumped(r, x, y, now)
	local last = Latest(r)
	local dx, dy, reach = x - last[1], y - last[2], r.leap + 40 * (now - last[3])
	return dx * dx + dy * dy > reach * reach
end

local function Look(owner, unit)
	local continent, x, y = WhereIs(unit)
	if not continent then return end
	local now, kind, r = GetTime(), KindOf(unit), recorders[owner]
	local how = "J"
	if r then
		local jumped = r.continent ~= continent or Jumped(r, x, y, now)
		if not jumped and r.kind == kind and #r.steps < LONG then return Add(r, x, y, now) end
		Finish(r)
		if not jumped then how = "C" elseif unit == "player" and now - hearthAt < LOST then how = "H" end
	elseif unit == "player" then
		how = begins
	end
	Begin(owner, kind, how, continent, x, y, now)
end

-- When to look ------------------------------------------------------------------------

local function LookAround()
	local now = GetTime()
	for _, r in pairs(recorders) do
		if now - Latest(r)[3] > LOST then Finish(r) end
	end
	if not ns.db.settings.paths or IsInInstance() then return end
	Look("c" .. ns.charId, "player")
	for unit in ns.GroupUnits() do
		local id = ns.FindPlayer(nil, Plain(UnitGUID(unit)))
		if id then Look("p" .. id, unit) end
	end
end

local function FinishAll()
	for _, r in pairs(recorders) do Finish(r) end
end

local wasInside = false

ns.On("PLAYER_ENTERING_WORLD", function(_, login, reload)
	FinishAll()
	if login then
		begins = "L"
	elseif reload then
		begins = "C"
	elseif GetTime() - hearthAt < LOST then
		begins = "H"
	else
		begins = wasInside and "D" or "J"
	end
	wasInside = IsInInstance()
end)
ns.On("PLAYER_LEAVING_WORLD", FinishAll) -- also when you log out
ns.On("PLAYER_LOGIN", function() C_Timer.NewTicker(EVERY, LookAround) end)
ns.OnMine("UNIT_SPELLCAST_SUCCEEDED", function(_, _, _, spell)
	if Plain(spell) == HEARTHSTONE then hearthAt = GetTime() end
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
