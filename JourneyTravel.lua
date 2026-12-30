-- How you got from one place to the next on the Journey tab, other than on foot: by
-- hearthstone, teleport, portal or summoning, by flight path, boat, zeppelin or the
-- Deeprun Tram.
--
-- Path.lua saves how each stretch began, and which were on a boat or a zeppelin. What it
-- could not know is found here, from where the stretches end and begin.
local _, ns = ...
local Journey = ns.Journey

local LEAP = 300         -- yards: less far on one continent is no travel
local SOON = 120         -- seconds between two stretches with a teleport between them
local PASSAGE = 900      -- and with a boat
local AT_DOCK = 200      -- yards from a dock

-- Where boats and zeppelins land, and the two ends of the tram:
-- { kind, continent, x, y, continent, x, y }, in yards as UnitPosition gives them.
local ROUTES = {
	{ "boat", 1, -1006, -3842, 0, -14278, 583 },   -- Ratchet, Booty Bay
	{ "boat", 0, -3905, -586, 1, -4016, -4741 },   -- Menethil Harbor, Theramore
	{ "boat", 1, 8532, 1024, 1, 6594, 760 },       -- Rut'theran, Auberdine
	{ "boat", 1, -4197, 3287, 1, -4348, 2444 },    -- Feathermoon, the coast of Feralas
	{ "boat", 0, -3710, -575, 0, -1103, -555 },    -- Menethil Harbor, Southshore
	{ "boat", 0, -1103, -555, 1, 6406, 823 },      -- Southshore, Auberdine
	{ "boat", 1, 6406, 823, 0, -3710, -575 },      -- Auberdine, Menethil Harbor
	{ "boat", 1, -6933, -4951, 0, -8232, -5801 },  -- Steamwheedle Port, Powderfuse Port
	{ "boat", 1, 6548, 942, 0, -8655, 1344 },      -- Auberdine, Stormwind
	{ "zeppelin", 0, -12464, 232, 1, 1361, -4631 }, -- Grom'gol, Orgrimmar
	{ "zeppelin", 0, -12407, 212, 0, 2063, 235 },  -- Grom'gol, Undercity
	{ "zeppelin", 1, 1318, -4658, 0, 2062, 293 },  -- Orgrimmar, Undercity
	{ "zeppelin", 0, 545, 424, 2991, 1848, 569 },  -- Alterac Mountains, Zephras Isle
	{ "zeppelin", 1, -802, 367, 2991, 1953, 1019 }, -- Mulgore, Zephras Isle
	{ "tram", 0, -4838, -1318, 0, -8349, 517 },    -- Ironforge, Stormwind
}

local MAGIC = { H = "hearth", T = "teleport", P = "portal", S = "summon" }

local NAMES = {
	hearth = "Hearthstone", teleport = "Teleport", portal = "Portal", summon = "Summoned", leap = "Portal or teleport",
	flight = "Flight path", boat = "Boat", zeppelin = "Zeppelin", tram = "Deeprun Tram",
}
Journey.TRAVEL_NAMES = NAMES
Journey.VESSELS = { flight = true, boat = true, zeppelin = true, tram = true }

local function Yards(place, continent, x, y)
	if place.continent ~= continent then return math.huge end
	return math.sqrt((place.x - x) ^ 2 + (place.y - y) ^ 2)
end

-- What goes from one place to the other, or nil.
local function Passage(from, to)
	for _, r in ipairs(ROUTES) do
		local there = math.max(Yards(from, r[2], r[3], r[4]), Yards(to, r[5], r[6], r[7]))
		local back = math.max(Yards(from, r[5], r[6], r[7]), Yards(to, r[2], r[3], r[4]))
		if math.min(there, back) < AT_DOCK then return r[1] end
	end
end

-- What lands closest to a place: a boat or a zeppelin.
local function VesselAt(place)
	local vessel, best = "boat", math.huge
	for _, r in ipairs(ROUTES) do
		local yards = math.min(Yards(place, r[2], r[3], r[4]), Yards(place, r[5], r[6], r[7]))
		if r[1] ~= "tram" and yards < best then vessel, best = r[1], yards end
	end
	return vessel
end

-- How you came from the end of one stretch to the begin of the next, or nil when that was
-- nothing to show: you went on, logged in, died, or came out of a dungeon.
local function KindOfLeap(before, s)
	if s.kind == "g" or before.kind == "g" then return nil end
	if MAGIC[s.how] then return MAGIC[s.how] end
	if before.kind == "s" then return nil end
	if s.how ~= "J" and s.how ~= "B" then return nil end
	local from, to, gap = before.last, s.first, s.t - before.stop
	if gap > PASSAGE or Yards(from, to.continent, to.x, to.y) < LEAP then return nil end
	return Passage(from, to) or s.how == "B" and VesselAt(from) or gap <= SOON and "leap" or nil
end

-- Notes how you traveled on your stretches: `s.came` when you came to its begin by other
-- means, and `s.boards` when it is the begin of a ride: { kind, from, to }, both stretches.
-- `s.vessel` is what a stretch of a ride is on.
function Journey.FindTravels(stretches)
	for i, s in ipairs(stretches) do
		local before = stretches[i - 1]
		if s.kind == "s" or s.kind == "f" then
			if before and before.kind == s.kind and (s.how == "C" or s.how == "B") then
				s.vessel = before.vessel
			else
				local ashore = i
				while stretches[ashore + 1] and stretches[ashore].kind == s.kind do ashore = ashore + 1 end
				s.vessel = s.kind == "f" and "flight" or VesselAt(s.first)
				s.boards = { kind = s.vessel, from = s, to = stretches[ashore] }
			end
		end
		local kind = before and s.kind ~= "s" and KindOfLeap(before, s)
		if kind then s.came = { kind = kind, from = before, to = s } end
	end
end

local function ZoneAt(land, x, y)
	local info = C_Map.GetMapInfoAtPosition(land.map, x / Journey.WIDTH, y / land.height)
	return info and info.name or "somewhere"
end

-- "from Westfall to Elwynn Forest"
function Journey.TravelText(travel)
	local from, to = travel.from, travel.to
	local i, k = from == to and 1 or from.vessel and 1 or from.n, to.vessel and to.n or 1
	return "from " .. ZoneAt(from.land, from.x[i], from.y[i]) .. " to " .. ZoneAt(to.land, to.x[k], to.y[k])
end
