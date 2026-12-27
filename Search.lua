-- Search over the log, spread across frames so the game never stutters.
local _, ns = ...

ns.KIND = {
	s = "Say", y = "Yell", e = "Emote", E = "Your emote",
	w = "Whisper from", W = "Whisper to",
	p = "Party", r = "Raid", i = "Instance", g = "Guild", c = "Channel",
	m = "Mail from", M = "Mail to",
	t = "Trade", d = "Duel", l = "Loot", x = "Crossed paths",
	k = "You killed", K = "Your group killed", v = "Killed by", V = "Killed group", a = "Attacked by",
	h = "Hidden", R = "Shared run",
}

-- Filter choices, in menu order.
ns.CATEGORIES = {
	{ key = "whisper", label = "Whispers", kinds = "wW" },
	{ key = "say", label = "Say and yell", kinds = "sy" },
	{ key = "emote", label = "Emotes", kinds = "eE" },
	{ key = "group", label = "Party, raid and instance", kinds = "pri" },
	{ key = "guild", label = "Guild", kinds = "g" },
	{ key = "channel", label = "General and other channels", kinds = "c" },
	{ key = "mail", label = "Mail", kinds = "mM" },
	{ key = "deal", label = "Trades and duels", kinds = "td" },
	{ key = "loot", label = "Loot", kinds = "l" },
	{ key = "pvp", label = "PvP: everything", kinds = "kKvVa" },
	{ key = "kill", label = "PvP: you killed", kinds = "k" },
	{ key = "groupkill", label = "PvP: your group killed", kinds = "K" },
	{ key = "death", label = "PvP: killed you", kinds = "v" },
	{ key = "groupdeath", label = "PvP: killed your group", kinds = "V" },
	{ key = "attack", label = "PvP: attacked you", kinds = "a" },
	{ key = "met", label = "Crossed paths", kinds = "x" },
	{ key = "hidden", label = "Hidden messages", kinds = "h" },
}

ns.RUN_KIND = {
	dungeon = "Dungeon", raid = "Raid", bg = "Battleground", arena = "Arena",
	scenario = "Scenario", group = "Group",
}

local SLICE_MS = 5
local LIMIT = 1000

local function Newest(a, b)
	if a.t ~= b.t then return a.t > b.t end
	return a.n > b.n
end

local function Oldest(a, b) return Newest(b, a) end
ns.Newest, ns.Oldest = Newest, Oldest

-- Turns the query's names into sets of ids, so each entry is a table lookup.
-- Returns nil when nothing can match.
local function Prepare(q)
	local db = ns.db
	local f = { from = q.from, to = q.to }
	if q.text and q.text ~= "" then f.text = q.text:lower() end
	if q.kinds then
		f.kinds = {}
		for c in q.kinds:gmatch(".") do f.kinds[c] = true end
	end
	if q.players then
		f.players = q.players
	elseif q.playerId then
		f.players = { [q.playerId] = true }
		f.tag = ";p" .. q.playerId .. ";"
	elseif q.player and q.player ~= "" then
		local low = q.player:lower()
		f.players = {}
		local only
		for id, p in pairs(db.players) do
			if p.name:lower():find(low, 1, true) then
				f.players[id] = true
				only = only == nil and id or false
			end
		end
		if only == nil then return nil end
		if only then f.tag = ";p" .. only .. ";" end
	end
	if q.zone then
		f.places = {}
		for id, pl in pairs(db.places) do
			if pl.zone == q.zone then f.places[id] = true end
		end
	end
	if q.runId then
		f.runs = { [q.runId] = true }
	elseif q.runName then
		f.runs = {}
		for id, run in pairs(db.runs) do
			if run.name == q.runName and run.kind ~= "group" then f.runs[id] = true end
		end
	end
	return f
end

local function Test(f, row, n)
	local t, p, k, l, z, r, c, xy, text = ns.ParseRow(row)
	if not t then return nil end
	if f.players and not f.players[p] then return nil end
	if f.kinds and not f.kinds[k:sub(1, 1)] then return nil end
	if f.from and t < f.from then return nil end
	if f.to and t >= f.to then return nil end
	if f.places and not f.places[z] then return nil end
	if f.runs and not f.runs[r] then return nil end
	if f.text and not text:lower():find(f.text, 1, true) then return nil end
	return { t = t, p = p, k = k, l = l, z = z, r = r, c = c, xy = xy, text = text, n = n }
end

local current = {}

-- Calls done(results, more) once, newest first unless q.oldest is set. A newer search with the same `slot` cancels it.
function ns.Search(q, slot, done)
	local token = {}
	current[slot] = token
	local f = Prepare(q)
	if not f then return done({}, false) end
	local db, out = ns.db, {}
	local limit = q.limit or LIMIT
	local tail = db.tail
	local function Tail()
		for i = 1, #tail do
			local hit = Test(f, tail[i], 1e9 + i)
			if hit then out[#out + 1] = hit end
		end
	end

	-- Reads from the end that is shown first, so the limit cuts off the other end.
	local oldest = q.oldest
	local first, last, step = #db.chunks, 1, -1
	if oldest then first, last, step = 1, #db.chunks, 1 else Tail() end
	local i = first
	local function Left() return (last - i) * step >= 0 end
	local function Step()
		if current[slot] ~= token then return end
		local began = debugprofilestop()
		while Left() and #out < limit do
			local chunk = db.chunks[i]
			local skip = (f.tag and not chunk:find(f.tag, 1, true))
				or (f.from and db.chunkTo[i] < f.from)
				or (f.to and db.chunkFrom[i] >= f.to)
				or (f.text and not chunk:lower():find(f.text, 1, true))
			if not skip then
				local n = i * ns.CHUNK
				for row in chunk:gmatch("[^\n]+") do
					n = n + 1
					local hit = Test(f, row, n)
					if hit then out[#out + 1] = hit end
				end
			end
			i = i + step
			if debugprofilestop() - began > SLICE_MS then
				C_Timer.After(0, Step)
				return
			end
		end
		local more = Left()
		if oldest and not more then Tail() end
		table.sort(out, oldest and Oldest or Newest)
		for j = #out, limit + 1, -1 do
			out[j] = nil
			more = true
		end
		done(out, more)
	end
	Step()
end

-- Reads the whole log a little per frame: each(time, player, kind, place, character).
-- Calls done() at the end, unless a newer call with the same `slot` came between.
function ns.ReadLog(slot, each, done)
	local token = {}
	current[slot] = token
	local db, i = ns.db, 1
	local function Row(row)
		local t, p, k, z, c = row:match("^(%d+);p(%d+);([^;]*);%d*;z(%d*);r%d*;c(%d*)")
		if t then each(tonumber(t), tonumber(p), k, tonumber(z), tonumber(c)) end
	end
	local function Step()
		if current[slot] ~= token then return end
		local began = debugprofilestop()
		while i <= #db.chunks do
			for row in db.chunks[i]:gmatch("[^\n]+") do Row(row) end
			i = i + 1
			if debugprofilestop() - began > SLICE_MS then
				C_Timer.After(0, Step)
				return
			end
		end
		for _, row in ipairs(db.tail) do Row(row) end
		done()
	end
	Step()
end

-- Orders for the People list. `key` gives the number to sort by, largest first;
-- players without one go last. `show` is the value printed next to each name.
ns.SORTS = {
	{ id = "recent", label = "Recently seen", key = function(p) return p.last end },
	{ id = "most", label = "Most interactions", key = ns.Interactions,
		show = ns.Interactions },
	{ id = "messages", label = "Most messages", key = function(p) return p.messages or 0 end,
		show = function(p) return p.messages or 0 end },
	{ id = "shared", label = "Most dungeons and battlegrounds", key = function(p) return p.shared or 0 end,
		show = function(p) return p.shared or 0 end },
	{ id = "killed", label = "Killed by you most", key = function(p) return p.kills or 0 end,
		show = function(p) return p.kills or 0 end },
	{ id = "killer", label = "Killed you most", key = function(p) return p.deaths or 0 end,
		show = function(p) return p.deaths or 0 end },
	{ id = "fights", label = "Most PvP fights", key = ns.Fights,
		show = ns.Fights },
	{ id = "levelHigh", label = "Highest level", key = function(p) return p.high and 1000 or p.level end },
	{ id = "levelLow", label = "Lowest level", key = function(p) return p.high and -1000 or p.level and -p.level end },
	{ id = "metNew", label = "Newest acquaintances", key = function(p) return p.first end,
		show = function(p) return date("%Y-%m-%d", p.first) end },
	{ id = "metOld", label = "Oldest acquaintances", key = function(p) return -p.first end,
		show = function(p) return date("%Y-%m-%d", p.first) end },
	{ id = "name", label = "Name, A to Z" },
}

function ns.CurrentSort()
	for _, s in ipairs(ns.SORTS) do
		if s.id == ns.db.settings.sort then return s end
	end
	return ns.SORTS[1]
end

local function LabelMatches(p, text)
	for name in pairs(p.labels or {}) do
		if name:lower():find(text, 1, true) then return true end
	end
end

-- "<Guild Name>" in a search box means exactly that guild.
function ns.GuildSearch(text) return text and text:match("^<(.+)>$") end

-- Player ids in the chosen order. `text` matches name, note, guild, class and labels.
-- `mark` keeps only players with that mark, `label` only those with that label, and
-- `only` only the ids in that set.
function ns.ListPlayers(text, mark, label, only)
	local players = ns.db.players
	local out, value = {}, {}
	local sort = ns.CurrentSort()
	local guild = ns.GuildSearch(text)
	text = not guild and text and text ~= "" and text:lower() or nil
	for id, p in pairs(players) do
		if mark and not ns.HasMark(id, mark) or label and not (p.labels and p.labels[label]) or only and not only[id] or guild and p.guild ~= guild then
			-- not one of these
		elseif not text or p.name:lower():find(text, 1, true)
			or (p.note and p.note:lower():find(text, 1, true))
			or (p.guild and p.guild:lower():find(text, 1, true))
			or (p.class and p.class:lower():find(text, 1, true))
			or p.labels and LabelMatches(p, text) then
			out[#out + 1] = id
			value[id] = sort.key and (sort.key(p) or -math.huge) or p.name:lower()
		end
	end
	local byName = not sort.key
	table.sort(out, function(a, b)
		local va, vb = value[a], value[b]
		if va ~= vb then
			if byName then return va < vb end
			return va > vb
		end
		-- Ties: whoever was seen last comes first.
		local la, lb = players[a].last, players[b].last
		if la ~= lb then return la > lb end
		return a > b
	end)
	return out
end

-- Runs with company, newest first. `kinds` is a set of run kinds, or nil for all.
function ns.ListRuns(kinds)
	local out = {}
	for id, run in pairs(ns.db.runs) do
		if (#run.players > 0 or #run.foes > 0) and (not kinds or kinds[run.kind]) then
			out[#out + 1] = id
		end
	end
	local runs = ns.db.runs
	table.sort(out, function(a, b)
		if runs[a].start ~= runs[b].start then return runs[a].start > runs[b].start end
		return a > b
	end)
	return out
end

-- Names for the place filter: zones, and dungeons or battlegrounds visited.
function ns.PlaceNames()
	local zones, instances, seenZ, seenI = {}, {}, {}, {}
	for _, run in pairs(ns.db.runs) do
		if run.kind ~= "group" and not seenI[run.name] then
			seenI[run.name] = true
			instances[#instances + 1] = run.name
		end
	end
	for _, pl in pairs(ns.db.places) do
		if not seenZ[pl.zone] and not seenI[pl.zone] then
			seenZ[pl.zone] = true
			zones[#zones + 1] = pl.zone
		end
	end
	table.sort(zones)
	table.sort(instances)
	return zones, instances
end
