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

local function EndOf(line)
	local t = tonumber(line:match("^%d+"))
	for dt in line:match("[^;]*$"):gmatch("%-?%d+,%-?%d+,(%d+)") do t = t + dt end
	return t
end

Journey.EndOf = EndOf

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

-- Reads a stretch: { t, kind, how, land, n, x = {}, y = {}, at = {} } with places in map
-- units and the edges of all of them, or nil where the game has no map. `first` and `last`
-- are its ends in yards. One that goes on from the stretch before begins where that ended;
-- it was saved from the next look at you on.
local function Read(line, before)
	local t, kind, how, continent, x, y, steps = Head(line)
	local land = LandOf(continent, x, y)
	if not land then return nil end
	local s = { t = t, kind = kind, how = how, land = land, x = {}, y = {}, at = {}, first = { continent = continent, x = x, y = y } }
	local n = 1
	if how == "C" and before and before.land == land and t - before.stop <= LOOKS then
		s.t, s.x[1], s.y[1], s.at[1] = before.stop, before.x[before.n], before.y[before.n], before.stop
		n = 2
	end
	s.x[n], s.y[n] = OnMap(land, x, y)
	s.at[n] = t
	for dx, dy, dt in steps:gmatch("(%-?%d+),(%-?%d+),(%d+)") do
		n, x, y, t = n + 1, x + dx, y + dy, t + dt
		s.x[n], s.y[n] = OnMap(land, x, y)
		s.at[n] = t
	end
	s.n, s.stop, s.last = n, t, { continent = continent, x = x, y = y }
	s.left, s.right, s.top, s.bottom = math.huge, -math.huge, math.huge, -math.huge
	for i = 1, n do
		s.left, s.right = math.min(s.left, s.x[i]), math.max(s.right, s.x[i])
		s.top, s.bottom = math.min(s.top, s.y[i]), math.max(s.bottom, s.y[i])
	end
	return s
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

-- The way back from the graveyard and the way on a boat are dots, not a line.
function Journey.Dotted(s) return s.kind == "g" or s.kind == "s" end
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
			levels[#levels + 1] = { t = t, level = tonumber(row:match("%d+$")) }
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

-- Seconds of a step that count.
local function Counted(s, i)
	local dt = s.at[i] - s.at[i - 1]
	if s.kind == "f" or s.kind == "s" then return dt / 4 end
	local dx, dy = (s.x[i] - s.x[i - 1]) / s.land.perYard, (s.y[i] - s.y[i - 1]) / s.land.perYardDown
	return dx * dx + dy * dy < dt * dt * 0.25 and math.min(dt, STAND) or dt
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

-- Finds when each companion was there: film.others[id] is a list of { line, t, stop }, and
-- `counts` how many there were, from each time on.
local function ReadOthers(film, stretches, from)
	-- Someone may have been with another of your characters.
	local ends, others, WithYou = {}, {}, Presence(stretches)
	for owner, lines in pairs(ns.AllPaths()) do
		local id = tonumber(owner:match("^p(%d+)"))
		if id and ns.db.players[id] then
			local list = {}
			for i, line in ipairs(lines) do
				local t = tonumber(line:match("^%d+"))
				if t >= from then
					-- A stretch that goes on in the next ends where that begins.
					local following = lines[i + 1]
					local stop = following and following:find("^%d+;%l;C") and tonumber(following:match("^%d+")) or EndOf(line)
					if WithYou(t, stop) then
						list[#list + 1] = { line = line, t = t, stop = stop, id = id }
						ends[#ends + 1] = { t = t, by = 1 }
						ends[#ends + 1] = { t = stop, by = -1 }
					end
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
end

-- How many companions the game told the place of at a time.
local function CountAt(film, t)
	local i = Find(film.counts.t, t)
	return i > 0 and film.counts.n[i] or 0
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
-- before, and leaves out what would be less than BEND pixels.
local LEVELS, CLOSER, BEND = 3, 3, 5

-- The level for a zoom.
function Journey.LevelFor(zoom)
	return math.max(1, math.min(LEVELS, math.floor(math.log(zoom) / math.log(CLOSER) + 1.5)))
end

local function NewLines()
	local levels = {}
	for i = 1, LEVELS do levels[i] = { x1 = {}, y1 = {}, x2 = {}, y2 = {}, f = {}, from = {}, n = 0 } end
	return levels
end

-- Adds a stretch to the lines, with moment(i) for the time of each point.
local function AddLines(levels, s, moment)
	for level = 1, LEVELS do
		local out, bend = levels[level], (BEND / CLOSER ^ (level - 1)) ^ 2
		local x, y = s.x[1], s.y[1]
		for i = 2, s.n do
			local dx, dy = s.x[i] - x, s.y[i] - y
			if dx * dx + dy * dy > bend or i == s.n and (dx ~= 0 or dy ~= 0) then
				local n = out.n + 1
				out.x1[n], out.y1[n], out.x2[n], out.y2[n], out.f[n], out.from[n] = x, y, s.x[i], s.y[i], moment(i), s
				x, y, out.n = s.x[i], s.y[i], n
			end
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

-- Whether you know someone well enough for a line of their own in a raid.
local function Known()
	local times = ns.TogetherTimes()
	return function(id) return Marked(id) or #(times[id] or {}) >= OFTEN end
end

local function BuildLines(film, stretches)
	film.mine, film.theirs = NewLines(), NewLines()
	for _, s in ipairs(stretches) do
		if not Dotted(s) then
			-- The points of the stretch are in the film in the same order, with stops between.
			local way, place, moments = film.way, Find(film.way.f, s.f), {}
			for i = 1, s.n do
				while way.t[place] < s.at[i] do place = place + 1 end
				moments[i] = way.f[place]
			end
			AddLines(film.mine, s, function(i) return moments[i] end)
		end
		Rest()
	end
	local known = Known()
	for id, list in pairs(film.others) do
		local knows, before = known(id), nil
		for _, o in ipairs(list) do
			o.full = knows or CountAt(film, o.t + 20) <= PARTY
			if o.full then
				local s = Read(o.line, before)
				before = s
				if s and not Dotted(s) then
					s.id = id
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
		LayOut(film, stretches, events)
		ReadOthers(film, stretches, from)
		ReadParties(film)
		BuildLines(film, stretches)
		JoinVisits(film)
		PlaceLevels(film, levels)
		film.stretches = stretches
		done(film)
	end
	Run(function()
		for _, line in ipairs(ns.AllPaths()["c" .. char] or {}) do
			if tonumber(line:match("^%d+")) >= from then stretches[#stretches + 1] = Read(line, stretches[#stretches]) end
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
		o.stretch = Read(o.line) or false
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
			local s = Read(o.line)
			if s and s.kind ~= "g" and s.land == land then out[#out + 1] = s end
		end
	end
	return out
end

Journey.CountAt, Journey.MomentOf, Journey.PARTY = CountAt, MomentOf, PARTY
