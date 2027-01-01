-- The film of your journey: what the Journey tab plays, made from the saved paths, the
-- log and the shared runs. JourneyMap.lua draws the map and the lines, JourneyPage.lua
-- the tab.
--
-- Everything has a moment in the film, in seconds from its start. The film leaves out the
-- time you were away and shortens the time you stood still, so a moment says little about
-- how long ago something was; `t` is always the real time.
local _, ns = ...

local Journey = {}
ns.Journey = Journey

local LENGTH, LONGEST = 70, 150 -- seconds the walking takes at most: after a few hours of it, and after FULL
local FULL = 100 * 3600
local SLOWEST = 60       -- seconds of play in one of the film, at least
local STAND = 3          -- seconds that count of a longer stand
local WATCH = 120        -- and at most, when someone with you ran on meanwhile
local HOLD, HOLDS = 1.1, 30    -- a stop for something that happened, and all of them together
local GHOST, GHOSTS = 2.4, 25  -- a walk back from the graveyard takes at least this, less in a fast film, and all of them
local RIDE, RIDES = 1.6, 15     -- a stretch on a boat too, and all of them
local FLY, FLIGHTS = 1.3, 30    -- and a flight
local TRAVEL, TRAVELS = 0.9, 12 -- leaving and arriving by a teleport or the like, and all of them
local FINALE = 3.2       -- when all of a continent lights up at the end
local SHOWN = 40         -- so many of the things that happened stop the film
local STOPS = 4          -- if they matter this much: someone met needs three times together
local TOGETHER = 300     -- seconds between people met at one time
local PEOPLE = 80        -- so many people get a sign where you met them
local PARTY = 4          -- with more companions than this it is a raid
local OFTEN = 3          -- times together that make someone a person you know
local NEAR = 120         -- seconds from a path that still belong to its end
local LOOKS = 10         -- seconds between two looks at where you are, at most
local GAP = 180          -- seconds without someone's place that are drawn as a dotted way
local MOUNTED = 14       -- yards a second: nobody is much faster on the ground
local ROUND = 60         -- yards before and after a point in which a way bends, at most
local BESIDE = 10        -- yards between points that say nothing about where someone went
local FLAT = 3           -- yards a bend must be off the straight way to be drawn as one
local SAME_DOOR = 4      -- map units between two entrances that are one
local SLICE_MS = 6

Journey.WIDTH = 912      -- of a continent's map, in map units

-- The work is spread over frames: Rest() goes on in the next one when this one had enough.
local began
local function Rest()
	if debugprofilestop() - began > SLICE_MS then coroutine.yield() end
end

-- Saved stretches ------------------------------------------------------------------

-- The parts of a saved line; README.txt has the format.
local function Head(line)
	local t, kind, how, continent, x, y, steps = line:match("^(%d+);(%l);(%u);(%d+);(%-?%d+);(%-?%d+);(.*)$")
	return tonumber(t), kind, how, tonumber(continent), tonumber(x), tonumber(y), steps
end

-- The points of a saved line: lists of x and y in yards and of the times.
local function PointsOf(line)
	local t, kind, how, continent, x, y, steps = Head(line)
	local p = { kind = kind, how = how, continent = continent, x = { x }, y = { y }, t = { t } }
	local n = 1
	for dx, dy, dt in steps:gmatch("(%-?%d+),(%-?%d+),(%d+)") do
		n, x, y, t = n + 1, x + dx, y + dy, t + dt
		p.x[n], p.y[n], p.t[n] = x, y, t
	end
	p.last = { continent = continent, x = x, y = y, stop = t }
	return p
end

-- When a line ends, and where.
local function EndOf(line)
	local t, _, _, _, x, y, steps = Head(line)
	for dx, dy, dt in steps:gmatch("(%-?%d+),(%-?%d+),(%d+)") do x, y, t = x + dx, y + dy, t + dt end
	return t, x, y
end

Journey.EndOf = EndOf

-- From one point to the next: how far it is, and the two parts of it.
local function StepOf(p, i)
	local dx, dy = p.x[i + 1] - p.x[i], p.y[i + 1] - p.y[i]
	return math.sqrt(dx * dx + dy * dy), dx, dy
end

-- The game tells the place of someone far away only now and then. They seem to stand and
-- then to leap further than anyone can go; really they left earlier.
local function Even(p)
	for i = #p.t - 1, 2, -1 do
		p.t[i] = math.min(p.t[i], math.max(p.t[i - 1] + StepOf(p, i - 1) / MOUNTED, p.t[i + 1] - StepOf(p, i) / MOUNTED))
	end
end

-- How far it is from a point to the next that is not right beside it, and the two parts of
-- it. `by` is 1 for the points after it and -1 for those before.
local function Further(p, i, by)
	local k = i
	repeat
		k = k + by
		if not p.x[k] then return 0 end
		local dx, dy = (p.x[k] - p.x[i]) * by, (p.y[k] - p.y[i]) * by
		local length = math.sqrt(dx * dx + dy * dy)
		if length > BESIDE then return length, dx, dy end
	until false
end

-- Which way someone goes through a point, and for how many yards the way bends before and
-- after it. The sharper the turn and the nearer the next point, the less it bends, so that
-- it never swings out far to where nobody was. Steps about in a fight do not count.
local function Through(p, i)
	local before, ax, ay = Further(p, i, -1)
	local after, bx, by = Further(p, i, 1)
	if before == 0 or after == 0 then return 0, 0 end
	local size = math.min(before * 0.4, after * 0.4, ROUND) / (before + after)
	return (ax / before * after + bx / after * before) * size, (ay / before * after + by / after * before) * size
end

-- Turns the straight steps into a curve through all of the points.
local function Curve(p)
	local out = { x = { p.x[1] }, y = { p.y[1] }, t = { p.t[1] } }
	local outX, outY, outT = out.x, out.y, out.t
	local n = 1
	local inX, inY = 0, 0
	for i = 1, #p.x - 1 do
		local x1, y1, x2, y2, t1, t2 = p.x[i], p.y[i], p.x[i + 1], p.y[i + 1], p.t[i], p.t[i + 1]
		local length, dx, dy = StepOf(p, i)
		local toX, toY = Through(p, i + 1)
		local off = length > 0 and math.max(math.abs(inX * dy - inY * dx), math.abs(toX * dy - toY * dx)) / length or 0
		-- A slow step is a stand.
		if off > FLAT and length > 0.5 * (t2 - t1) then
			local parts = math.min(6, math.ceil(1.2 * math.sqrt(off)))
			local first, way, x, y = n, 0, x1, y1
			for k = 1, parts do
				local b = k / parts
				local a = 1 - b
				local one, two, three, four = a * a * a, 3 * a * a * b, 3 * a * b * b, b * b * b
				local nextX = one * x1 + two * (x1 + inX) + three * (x2 - toX) + four * x2
				local nextY = one * y1 + two * (y1 + inY) + three * (y2 - toY) + four * y2
				way = way + math.sqrt((nextX - x) ^ 2 + (nextY - y) ^ 2)
				x, y, n = nextX, nextY, n + 1
				outX[n], outY[n], outT[n] = x, y, way
			end
			for k = first + 1, n do outT[k] = t1 + (t2 - t1) * outT[k] / way end -- at one speed
		else
			n = n + 1
		end
		outX[n], outY[n], outT[n] = x2, y2, t2
		inX, inY = toX, toY
	end
	p.x, p.y, p.t = outX, outY, outT
end

-- Continents -------------------------------------------------------------------------

local lands = {} -- continent -> its map and where the map's edges are

-- The map of the continent that has the place x, y.
local function FindMap(continent, x, y)
	local id = C_Map.GetMapPosFromWorldPos(continent, CreateVector2D(x, y))
	local info = id and C_Map.GetMapInfo(id)
	while info and info.mapType > Enum.UIMapType.Continent do info = C_Map.GetMapInfo(info.parentMapID) end
	return info and info.mapType == Enum.UIMapType.Continent and info.mapID
end

local function LandOf(continent, x, y)
	if lands[continent] then return lands[continent] end
	local map = FindMap(continent, x, y)
	if not map then return nil end -- asked again for the next stretch
	local _, first = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(0, 0))
	local _, last = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(1, 1))
	if not first or not last then return nil end
	local layers = C_Map.GetMapArtLayers(map)
	local layer = layers[#layers]
	-- The first number of a place in the world grows to the north, the second to the west.
	local top, left = first:GetXY()
	local bottom, right = last:GetXY()
	lands[continent] = {
		map = map, layer = #layers, art = layer, top = top, left = left,
		height = Journey.WIDTH * layer.layerHeight / layer.layerWidth,
		perYard = Journey.WIDTH / (left - right), perYardDown = Journey.WIDTH * layer.layerHeight / layer.layerWidth / (top - bottom),
	}
	return lands[continent]
end

local function OnMap(land, x, y) return (land.left - y) * land.perYard, (land.top - x) * land.perYardDown end

-- A stretch from its points: { t, stop, kind, how, land, n, x = {}, y = {}, at = {} } with
-- places in map units and the edges of all of them, or nil where the game has no map.
-- `first` and `last` are its ends in yards.
local function StretchFrom(p)
	local land = LandOf(p.continent, p.x[1], p.y[1])
	if not land then return nil end
	local n = #p.x
	local s = { t = p.t[1], stop = p.t[n], kind = p.kind, how = p.how, land = land, n = n, x = {}, y = {}, at = p.t, first = p.first, last = p.last }
	s.left, s.right, s.top, s.bottom = math.huge, -math.huge, math.huge, -math.huge
	for i = 1, n do
		local x, y = OnMap(land, p.x[i], p.y[i])
		s.x[i], s.y[i] = x, y
		s.left, s.right = math.min(s.left, x), math.max(s.right, x)
		s.top, s.bottom = math.min(s.top, y), math.max(s.bottom, y)
	end
	return s
end

-- Reads a stretch. One that goes on from the stretch before begins where that ended, at
-- `before`; it was saved from the next look at you on. `other` is for someone else, and
-- `straight` for someone without a line.
local function Read(line, before, other, straight)
	local p = PointsOf(line)
	p.first = { continent = p.continent, x = p.x[1], y = p.y[1] }
	if p.how == "C" and before and before.continent == p.continent and p.t[1] - before.stop <= LOOKS then
		table.insert(p.x, 1, before.x)
		table.insert(p.y, 1, before.y)
		table.insert(p.t, 1, before.stop)
	end
	if other and p.kind ~= "f" then Even(p) end
	if not straight then Curve(p) end
	return StretchFrom(p)
end

-- The last place in a rising list that is not above `value`, or 0.
local function Find(list, value, n)
	local low, high = 0, n or #list
	while low < high do
		local mid = math.ceil((low + high) / 2)
		if list[mid] <= value then low = mid else high = mid - 1 end
	end
	return low
end
Journey.Find = Find

-- The way back from the graveyard and the way on a boat are dots, not a line, and so is a
-- way the game did not tell: kind b.
function Journey.Dotted(s) return s.kind == "g" or s.kind == "s" or s.kind == "b" end
local Dotted = Journey.Dotted

local function Between(a, b, part) return a + (b - a) * part end

-- Where a stretch is at a time in it.
local function PlaceAt(s, t)
	local i = math.max(1, Find(s.at, t, s.n))
	if i >= s.n then return s.x[s.n], s.y[s.n] end
	local part = (t - s.at[i]) / math.max(1, s.at[i + 1] - s.at[i])
	part = math.max(0, math.min(1, part))
	return Between(s.x[i], s.x[i + 1], part), Between(s.y[i], s.y[i + 1], part)
end
Journey.PlaceAt = PlaceAt

-- Returns a function that tells whether you were on one of the stretches between two times.
local function Presence(stretches)
	local begins = {}
	for i, s in ipairs(stretches) do begins[i] = s.t end
	return function(t, stop)
		local i = Find(begins, stop)
		return i > 0 and stretches[i].stop >= t
	end
end

-- What happened ------------------------------------------------------------------------

local function Marked(id) return ns.HasMark(id, "fav") or ns.HasMark(id, "friend") end

-- How much someone matters for a sign on the map, or nil for a passer-by or one of the
-- many in a raid.
local function Weight(id, p)
	local together = (p.shared or 0) + (p.groups or 0)
	if Marked(id) then return 100 + together end
	if ns.HasMark(id, "kos") or ns.HasMark(id, "ganker") then return 50 end
	return (p.talk or together > 1) and together + 1 or nil
end

-- The people you met since `from` who got more than a glance, most important first. It may
-- have been another of your characters who met them.
local function Meetings(stretches, from)
	local out, WithYou = {}, Presence(stretches)
	for id, p in pairs(ns.db.players) do
		local weight = p.first >= from and WithYou(p.first - NEAR, p.first + NEAR) and Weight(id, p)
		if weight then out[#out + 1] = { kind = "met", t = p.first, id = id, weight = weight, place = p.firstPlace } end
	end
	table.sort(out, function(a, b)
		if a.weight ~= b.weight then return a.weight > b.weight end
		return a.id < b.id
	end)
	for i = #out, PEOPLE + 1, -1 do out[i] = nil end
	return out
end

local FATE = { v = 200, k = 150, D = 20 } -- deaths and kills, and how much they matter

-- The one of these meetings that was at about a time, or nil.
local function MetAt(meetings, t)
	for _, e in ipairs(meetings) do if math.abs(e.t - t) < TOGETHER then return e end end
end

-- Everything for the map, oldest first, and your level-ups. Calls done(events, levels).
local function ReadEvents(char, stretches, from, done)
	local events, levels = Meetings(stretches, from), {}
	for id, run in pairs(ns.db.runs) do
		if run.char == char and run.kind ~= "group" and run.start >= from then
			events[#events + 1] = { kind = "run", t = run.start, run = run, runId = id, weight = 60, place = run.place }
		end
	end
	ns.ReadLog("journey", function(t, id, kind, place, c, row)
		if c ~= char or t < from then return end
		if FATE[kind] then
			local text = kind == "D" and select(9, ns.ParseRow(row)) or nil
			events[#events + 1] = { kind = kind, t = t, id = id, weight = FATE[kind], place = place, text = text }
		elseif kind == "L" then
			levels[#levels + 1] = { kind = "level", t = t, level = tonumber(row:match("%d+$")), weight = 15, place = place }
		end
	end, function()
		table.sort(events, function(a, b) return a.weight > b.weight end)
		-- People you met at one time, as in a raid, share a stop.
		local shown, first = 0, {}
		for _, e in ipairs(events) do
			if shown == SHOWN or e.weight < STOPS then break end
			local other = e.kind == "met" and MetAt(first, e.t)
			if other then
				table.insert(other.with, e.id)
			else
				shown, e.stops = shown + 1, true
				if e.kind == "met" then
					e.with = {}
					first[#first + 1] = e
				end
			end
		end
		local function Older(a, b) return a.t < b.t end
		table.sort(events, Older)
		table.sort(levels, Older)
		done(events, levels)
	end)
end

-- Your way ---------------------------------------------------------------------------------

local function YardsOf(s, i)
	local dx, dy = (s.x[i] - s.x[i - 1]) / s.land.perYard, (s.y[i] - s.y[i - 1]) / s.land.perYardDown
	return math.sqrt(dx * dx + dy * dy)
end

-- Whether you stood still in a step, for longer than counts.
local function Stood(s, i)
	local dt = s.at[i] - s.at[i - 1]
	return s.kind ~= "f" and s.kind ~= "s" and dt > STAND and YardsOf(s, i) < dt * 0.5
end

-- Seconds of a step that count. The film hurries through a stand, as in a fight, but not so
-- much that someone who ran on meanwhile would leap: s.ran[i] is how many yards they did.
local function Counted(s, i)
	local dt = s.at[i] - s.at[i - 1]
	if s.kind == "f" or s.kind == "s" then return dt / 4 end
	if not Stood(s, i) then return dt end
	return math.min(dt, math.max(STAND, math.min(WATCH, (s.ran[i] or 0) / MOUNTED)))
end

-- The continents you were on, the one where you are now last.
local function LandsOf(stretches)
	local out, last, seen = {}, stretches[#stretches].land, {}
	for _, s in ipairs(stretches) do
		if s.land ~= last and not seen[s.land] then
			seen[s.land] = true
			out[#out + 1] = s.land
		end
	end
	out[#out + 1] = last
	return out
end

-- Lays your stretches one after the other in the film, with a stop where something
-- happened. Fills `way`: lists of x, y, time and moment, and the stretch each is from.
local function LayOut(film, stretches, events)
	local total, ghosts, rides, flights, travels = 0, 0, 0, 0, 0
	for _, s in ipairs(stretches) do
		s.counted = 0
		for i = 2, s.n do s.counted = s.counted + Counted(s, i) end
		if s.kind == "g" then ghosts = ghosts + 1 else total = total + s.counted end
		if s.kind == "s" then rides = rides + 1 end
		if s.kind == "f" then flights = flights + 1 end
		if s.came then travels = travels + 1 end
		Rest()
	end
	-- A long journey gets more time for everything.
	local length = Between(LENGTH, LONGEST, math.min(1, total / FULL))
	local rate, more = math.max(SLOWEST, total / length), length / LENGTH
	local stops = 0
	for _, e in ipairs(events) do if e.stops then stops = stops + 1 end end
	local hold, ghost = math.min(HOLD, more * HOLDS / math.max(1, stops)), math.min(GHOST * (SLOWEST / rate) ^ 0.2, more * GHOSTS / math.max(1, ghosts))
	local ride, fly = math.min(RIDE, more * RIDES / math.max(1, rides)), math.min(FLY, more * FLIGHTS / math.max(1, flights))
	local pause = math.min(TRAVEL, more * TRAVELS / math.max(1, travels)) / 2
	local least = { g = ghost, s = ride, f = fly }
	film.hold, film.leaves = hold, {}

	local way, f, next_ = { x = {}, y = {}, t = {}, f = {}, from = {} }, 0, 1
	local function Point(s, x, y, t)
		local n = #way.x + 1
		way.x[n], way.y[n], way.t[n], way.f[n], way.from[n] = x, y, t, f, s
	end
	-- Puts an event at a place of the stretch, or drops it when that is too far off.
	local function Happen(s, e, x, y, t)
		e.x, e.y, e.land, e.f, e.stretch = x, y, s.land, f, s
		film.events[#film.events + 1] = e
		if e.stops then
			f = f + hold
			Point(s, x, y, t)
		end
	end
	local function Travel(travel, s, i)
		film.events[#film.events + 1] = { kind = travel.kind, travel = travel, t = s.at[i], weight = 1, x = s.x[i], y = s.y[i], land = s.land, f = f }
	end
	-- You go up in a swirl of light here and come out of one there. The sign of a boat is
	-- where you left, any other where you arrived.
	local function Leap(travel, s)
		local before = travel.from
		local vessel, x, y = Journey.VESSELS[travel.kind], before.x[before.n], before.y[before.n]
		if vessel then
			Travel(travel, before, before.n)
		else
			film.leaves[#film.leaves + 1] = { kind = travel.kind, x = x, y = y, land = before.land, f = f }
		end
		f = f + pause
		Point(before, x, y, before.stop)
		if not vessel then Travel(travel, s, 1) end
	end
	local leg = 1 -- goes up with every leap
	for n, s in ipairs(stretches) do
		if s.came then
			leg = leg + 1
			Leap(s.came, s)
		end
		s.leg = leg
		-- The game may name the killer only when you are a ghost already.
		local after = stretches[n + 1]
		local late = after and after.kind == "g" and after.t + 20 or s.stop
		while events[next_] and events[next_].t < s.t - NEAR do next_ = next_ + 1 end
		s.f = f
		if s.boards then Travel(s.boards, s, 1) end
		Point(s, s.x[1], s.y[1], s.t)
		if s.came then
			f = f + pause
			Point(s, s.x[1], s.y[1], s.t)
		end
		local speed = math.max(1 / rate, (least[s.kind] or 0) / math.max(1, s.counted))
		for i = 2, s.n do
			local step, from, t0 = Counted(s, i) * speed, f, s.at[i - 1]
			local held = 0
			while events[next_] and events[next_].t <= s.at[i] do
				local e = events[next_]
				next_ = next_ + 1
				local part = math.max(0, (e.t - t0) / math.max(1, s.at[i] - t0))
				f = from + held + step * part
				local x, y = PlaceAt(s, e.t)
				local before = f
				Point(s, x, y, math.max(e.t, t0))
				Happen(s, e, x, y, math.max(e.t, t0))
				held = held + f - before
			end
			f = from + held + step
			Point(s, s.x[i], s.y[i], s.at[i])
		end
		-- What happened before the next stretch begins: you died, or went into a dungeon.
		while events[next_] do
			local e = events[next_]
			local here = e.kind == "run" or e.t <= s.stop + NEAR
			if FATE[e.kind] then here = e.t <= math.max(late, s.stop + 20) end
			if after and e.t >= after.t - (here and 0 or NEAR) and not (FATE[e.kind] and here) then break end
			next_ = next_ + 1
			if here then Happen(s, e, s.x[s.n], s.y[s.n], s.stop) end
		end
		s.fEnd = f
		Rest()
	end
	film.way, film.walked, film.rate = way, f, rate
	film.lands = LandsOf(stretches)
	film.length = f + FINALE * #film.lands
end

-- The continent to show at a moment: where you are, or at the end one after the other.
function Journey.LandAt(film, f, s)
	if f <= film.walked then return s.land end
	return film.lands[math.min(#film.lands, 1 + math.floor((f - film.walked) / FINALE))]
end

-- The moment of the film at a real time; between stretches it is the end of the one before.
local function MomentOf(film, t)
	local way = film.way
	local i = Find(way.t, t)
	if i == 0 then return 0 end
	if i == #way.t then return way.f[i] end
	if way.from[i] ~= way.from[i + 1] then return way.f[i] end
	return Between(way.f[i], way.f[i + 1], (t - way.t[i]) / math.max(1, way.t[i + 1] - way.t[i]))
end

-- Where you are at a moment: x, y, the real time, the stretch, and the place in the lists.
function Journey.At(film, f)
	local way = film.way
	local i = math.max(1, Find(way.f, f))
	local s = way.from[i]
	if i == #way.f or way.from[i + 1] ~= s then return way.x[i], way.y[i], way.t[i], s, i end
	local part = (f - way.f[i]) / math.max(0.001, way.f[i + 1] - way.f[i])
	return Between(way.x[i], way.x[i + 1], part), Between(way.y[i], way.y[i + 1], part), Between(way.t[i], way.t[i + 1], part), s, i
end

-- Who was with you ------------------------------------------------------------------------------

-- The way from the end of a stretch to the begin of the next when the game did not tell
-- someone's place in between, or nil when that was too long or they can't have walked it.
local function Bridge(last, t, kind, continent, x, y)
	local dt, dx, dy = t - last.stop, x - last.x, y - last.y
	if kind == "g" or last.kind == "g" or continent ~= last.continent or dt <= 0 or dt > GAP then return nil end
	if dx * dx + dy * dy > (50 + MOUNTED * dt) ^ 2 then return nil end
	return StretchFrom({ kind = "b", how = "J", continent = continent, x = { last.x, x }, y = { last.y, y }, t = { last.stop, t } })
end

-- How many companions the game told the place of at a time.
local function CountAt(film, t)
	local i = Find(film.counts.t, t)
	return i > 0 and film.counts.n[i] or 0
end

-- Whether you know someone well enough for a line of their own in a raid.
local function Known()
	local times = ns.TogetherTimes()
	return function(id) return Marked(id) or #(times[id] or {}) >= OFTEN end
end

-- Finds when each companion was there: film.others[id] is a list of { line, t, stop }, and
-- `counts` how many there were, from each time on. `before` is where the line before ended.
-- A gap is in the list too, with a `stretch` and no line. `leaps` and `leapt`: they are
-- soon somewhere else, or just were.
local function ReadOthers(film, stretches, from)
	-- Someone may have been with another of your characters.
	local ends, others, WithYou = {}, {}, Presence(stretches)
	for owner, lines in pairs(ns.AllPaths()) do
		local id = tonumber(owner:match("^p(%d+)"))
		if id and ns.db.players[id] then
			local list, last = {}, nil
			local function Add(o)
				if not WithYou(o.t, o.stop) then return end
				o.id, list[#list + 1] = id, o
				ends[#ends + 1] = { t = o.t, by = 1 }
				ends[#ends + 1] = { t = o.stop, by = -1 }
				return o
			end
			local o -- the line before
			for _, line in ipairs(lines) do
				local t, kind, how, continent, x, y = Head(line)
				if t >= from then
					local soon = last and t - last.stop <= GAP
					local goesOn = soon and how == "C"
					local bridge = soon and not goesOn and Bridge(last, t, kind, continent, x, y)
					if bridge then Add({ t = last.stop, stop = t, stretch = bridge }) end
					-- A stretch that goes on in the next ends where that begins.
					if goesOn and o then o.stop = t end
					local leapt = soon and not goesOn and not bridge
					if o then o.leaps = leapt end
					local stop, endX, endY = EndOf(line)
					o = Add({ line = line, t = t, stop = stop, before = last, leapt = leapt })
					last = { stop = stop, kind = kind, continent = continent, x = endX, y = endY }
				end
				Rest()
			end
			if #list > 0 then others[id] = list end
		end
	end
	table.sort(ends, function(a, b)
		if a.t ~= b.t then return a.t < b.t end
		return a.by < b.by
	end)
	local counts, n = { t = {}, n = {} }, 0
	for i, e in ipairs(ends) do
		n = n + e.by
		counts.t[i], counts.n[i] = e.t, n
	end
	film.others, film.counts = others, counts
	local Knows = Known()
	for id, list in pairs(others) do
		local known = Knows(id)
		for _, o in ipairs(list) do o.full = known or CountAt(film, o.t + 20) <= PARTY end
	end
end

-- Notes how far the others ran while you stood still, see Counted.
local function ReadRans(film, stretches)
	local stands, ends = {}, {}
	for _, s in ipairs(stretches) do
		s.ran = {}
		for i = 2, s.n do
			if Stood(s, i) then stands[#stands + 1], ends[#ends + 1] = { s = s, i = i, t = s.at[i - 1], stop = s.at[i] }, s.at[i] end
		end
		Rest()
	end
	for _, list in pairs(film.others) do
		for _, o in ipairs(list) do
			local k = Find(ends, o.t) + 1
			local s = o.full and stands[k] and stands[k].t < o.stop and (o.stretch or Read(o.line, o.before, true, true))
			local i, yards = 2, 0
			while s and i <= s.n and stands[k] do
				local stand, from, to = stands[k], s.at[i - 1], s.at[i]
				local both = math.min(to, stand.stop) - math.max(from, stand.t) -- seconds
				if both > 0 then
					yards = yards + YardsOf(s, i) * both / (to - from)
					stand.s.ran[stand.i] = math.max(stand.s.ran[stand.i] or 0, yards)
				end
				if stand.stop <= to then k, yards = k + 1, 0 else i = i + 1 end
			end
			Rest()
		end
	end
end

-- The runs of the character by when they began.
local function ReadParties(film)
	local parties = {}
	for _, run in pairs(ns.db.runs) do
		if run.char == film.char and #run.players > 0 then parties[#parties + 1] = run end
	end
	table.sort(parties, function(a, b) return a.start < b.start end)
	-- partyEnds: when the last of all up to there ended.
	film.parties, film.partyTimes, film.partyEnds = parties, {}, {}
	for i, run in ipairs(parties) do
		film.partyTimes[i] = run.start
		film.partyEnds[i] = math.max(run.stop, film.partyEnds[i - 1] or 0)
	end
end

-- The run you were in at a time, or nil. A dungeon comes before the group that went there.
function Journey.PartyAt(film, t)
	local i = Find(film.partyTimes, t)
	for k = i, 1, -1 do
		if film.partyEnds[k] < t then return nil end
		if film.parties[k].stop >= t then return film.parties[k] end
	end
end

-- Lines ----------------------------------------------------------------------------------------

-- From how close the lines are looked at: a level is for three times the zoom of the one
-- before. A line is about BEND pixels long, and shorter in a curve, so that no point is
-- left out that is more than OFF pixels from it. DASH is for the dotted way over a gap.
local LEVELS, CLOSER, BEND, OFF, DASH = 3, 3, 5, 0.4, 4

-- The level for a zoom.
function Journey.LevelFor(zoom)
	return math.max(1, math.min(LEVELS, math.floor(math.log(zoom) / math.log(CLOSER) + 1.5)))
end

local STRIDE = 5

local function NewLines()
	local levels = {}
	for i = 1, LEVELS do levels[i] = { x1 = {}, y1 = {}, x2 = {}, y2 = {}, f = {}, from = {}, n = 0 } end
	return levels
end

local function AddLine(out, x1, y1, x2, y2, f, s)
	local n = out.n + 1
	out.x1[n], out.y1[n], out.x2[n], out.y2[n], out.f[n], out.from[n], out.n = x1, y1, x2, y2, f, s, n
end

-- Adds a stretch to the lines, with moment(i) for the time of each point.
local function AddLines(levels, s, moment)
	for level = 1, LEVELS do
		local out, closer = levels[level], CLOSER ^ (level - 1)
		local bend, off = (BEND / closer) ^ 2, (OFF / closer) ^ 2
		local x, y = s.x[1], s.y[1]
		for i = 2, s.n do
			local dx, dy = s.x[i] - x, s.y[i] - y
			local long = dx * dx + dy * dy
			local curved
			if s.x[i + 1] and long * 16 > bend then -- would this point be missed in a line to the next?
				local nextX, nextY = s.x[i + 1] - x, s.y[i + 1] - y
				curved = (dx * nextY - dy * nextX) ^ 2 > off * (nextX * nextX + nextY * nextY)
			end
			if long > bend or curved or i == s.n and long > 0 then
				AddLine(out, x, y, s.x[i], s.y[i], moment(i), s)
				x, y = s.x[i], s.y[i]
			end
		end
	end
end

-- Notes the moments at which you had walked another STRIDE pixels, as seen from far away.
-- They tell how much you walked since something.
local function AddStrides(strides, s, moments)
	local x, y = s.x[1], s.y[1]
	for i = 2, s.n do
		if (s.x[i] - x) ^ 2 + (s.y[i] - y) ^ 2 > STRIDE ^ 2 or i == s.n then
			strides[#strides + 1], x, y = moments[i], s.x[i], s.y[i]
		end
	end
end

-- Adds the way over a gap, in dashes.
local function AddDashes(levels, s, moment)
	for level = 1, LEVELS do
		local dx, dy = s.x[2] - s.x[1], s.y[2] - s.y[1]
		local dashes = math.floor(math.sqrt(dx * dx + dy * dy) * CLOSER ^ (level - 1) / (2 * DASH) + 0.5)
		for k = 1, dashes do
			local from, to = (k - 0.75) / dashes, (k - 0.25) / dashes
			AddLine(levels[level], s.x[1] + dx * from, s.y[1] + dy * from, s.x[1] + dx * to, s.y[1] + dy * to, moment(to), s)
		end
	end
end

-- Lines of several people are put in the order of the film. That is done one second of it
-- after the other, because sorting can't rest halfway.
local function SortLines(levels, length)
	for _, l in ipairs(levels) do
		local seconds, order = {}, {}
		for i = 1, l.n do
			local second = math.floor(l.f[i])
			seconds[second] = seconds[second] or {}
			table.insert(seconds[second], i)
		end
		Rest()
		local function Earlier(a, b)
			if l.f[a] ~= l.f[b] then return l.f[a] < l.f[b] end
			return a < b
		end
		for second = 0, math.floor(length) do
			local list = seconds[second] or {}
			table.sort(list, Earlier)
			for _, i in ipairs(list) do order[#order + 1] = i end
			Rest()
		end
		for _, key in ipairs({ "x1", "y1", "x2", "y2", "f", "from" }) do
			local sorted = {}
			for i, from in ipairs(order) do sorted[i] = l[key][from] end
			l[key] = sorted
			Rest()
		end
	end
end

local function BuildLines(film, stretches)
	film.mine, film.theirs, film.strides = NewLines(), NewLines(), {}
	for _, s in ipairs(stretches) do
		if not Dotted(s) then
			-- The points of the stretch are in the film in the same order, with stops between.
			local way, place, moments = film.way, Find(film.way.f, s.f), {}
			for i = 1, s.n do
				while way.t[place] < s.at[i] do place = place + 1 end
				moments[i] = way.f[place]
			end
			AddLines(film.mine, s, function(i) return moments[i] end)
			AddStrides(film.strides, s, moments)
		end
		Rest()
	end
	for id, list in pairs(film.others) do
		for _, o in ipairs(list) do
			if o.full then
				local s = o.stretch or Read(o.line, o.before, true)
				if s then s.id = id end
				if s and o.stretch then
					AddDashes(film.theirs, s, function(part) return MomentOf(film, Between(s.t, s.stop, part)) end)
				elseif s and not Dotted(s) then
					AddLines(film.theirs, s, function(i) return MomentOf(film, s.at[i]) end)
				end
			end
			Rest()
		end
	end
	SortLines(film.theirs, film.length)
end

-- Signs --------------------------------------------------------------------------------------

-- Several visits to one dungeon are one sign, with all of them in `visits`. So are several
-- uses of one boat, or of the hearthstone to one inn.
local function JoinVisits(film)
	local signs, doors = {}, {}
	local function DoorOf(e, list)
		for _, door in ipairs(list) do
			if door.land == e.land and math.abs(door.x - e.x) < SAME_DOOR and math.abs(door.y - e.y) < SAME_DOOR then return door end
		end
	end
	for _, e in ipairs(film.events) do
		local key = e.travel and e.kind or e.run and e.run.name
		local list = key and (doors[key] or {})
		local door = list and DoorOf(e, list)
		if door then
			table.insert(door.visits, e)
			e.sign = door
		else
			signs[#signs + 1] = e
			if list then
				e.visits = { e }
				list[#list + 1] = e
				doors[key] = list
			end
		end
	end
	film.signs = signs
end

local function PlaceLevels(film, levels)
	film.levels = levels
	for _, l in ipairs(levels) do
		l.f = MomentOf(film, l.t)
		local s
		l.x, l.y, _, s = Journey.At(film, l.f)
		l.land = s.land
		table.insert(film.signs, l)
	end
end

-- Your level at a time.
function Journey.LevelAt(film, t)
	local level
	for _, l in ipairs(film.levels) do
		if l.t > t then return level or l.level - 1 end
		level = l.level
	end
	return level or ns.charId == film.char and UnitLevel("player") or nil
end

-- Making it --------------------------------------------------------------------------------

local making -- the latest film asked for; an older one that is still being made stops

-- Makes the film of a character's way since `from`, and calls done(film), with nil when
-- there is nothing to show.
function Journey.Make(char, from, done)
	local token = {}
	making = token
	-- Does the work, a part in each frame.
	local function Run(work)
		local thread = coroutine.create(work)
		local function Step()
			if making ~= token then return end
			began = debugprofilestop()
			assert(coroutine.resume(thread))
			if coroutine.status(thread) ~= "dead" then C_Timer.After(0, Step) end
		end
		Step()
	end
	local film, stretches = { char = char, events = {} }, {}
	local function Assemble(events, levels)
		Journey.FindTravels(stretches)
		ReadOthers(film, stretches, from)
		ReadRans(film, stretches)
		LayOut(film, stretches, events)
		ReadParties(film)
		BuildLines(film, stretches)
		JoinVisits(film)
		PlaceLevels(film, levels)
		film.stretches = stretches
		done(film)
	end
	Run(function()
		for _, line in ipairs(ns.AllPaths()["c" .. char] or {}) do
			if tonumber(line:match("^%d+")) >= from then
				local before = stretches[#stretches]
				stretches[#stretches + 1] = Read(line, before and before.last)
			end
			Rest()
		end
		if #stretches == 0 then return done(nil) end
		ReadEvents(char, stretches, from, function(events, levels)
			Run(function() Assemble(events, levels) end)
		end)
	end)
end

-- Stops the film that is being made, if any.
function Journey.StopMaking() making = nil end

-- For the companions at a time: ------------------------------------------------------------

local function StretchOf(o)
	if o.stretch == nil then
		o.stretch = Read(o.line, o.before, true, not o.full) or false
		if o.stretch then o.stretch.id = o.id end
	end
	return o.stretch or nil
end

-- The stretch someone is on at a time, and the one before, read when it is first needed, or nil.
function Journey.OtherAt(film, id, t)
	local list = film.others[id]
	local low, high = 0, #list
	while low < high do
		local mid = math.ceil((low + high) / 2)
		if list[mid].t <= t then low = mid else high = mid - 1 end
	end
	local o = list[low]
	if not o or o.stop < t then return nil end
	return StretchOf(o), o, list[low - 1] and StretchOf(list[low - 1])
end

-- Whether someone is with you again within `seconds`, after a death or a teleport.
function Journey.BackSoon(film, id, t, seconds)
	for _, o in ipairs(film.others[id]) do
		if o.stop > t and o.t <= t + seconds then return true end
	end
	return false
end

-- All of one person's way on a continent from `from` to `t`, for when you point at them.
function Journey.WayOf(film, id, from, t, land)
	local out = {}
	for _, o in ipairs(film.others[id]) do
		if o.stop >= from and o.t <= t then
			local s = o.line and Read(o.line, o.before, true)
			if s and s.kind ~= "g" and s.land == land then out[#out + 1] = s end
		end
	end
	return out
end

Journey.CountAt, Journey.MomentOf, Journey.PARTY = CountAt, MomentOf, PARTY
