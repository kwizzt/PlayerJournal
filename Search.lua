-- Search over the log, spread across frames so the game never stutters.
local _, ns = ...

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
	{ key = "help", label = "Buffs and revives", kinds = "bBu" },
	{ key = "loot", label = "Loot", kinds = "l" },
	{ key = "pvp", label = "PvP: everything", kinds = "kKvVa" },
	{ key = "kill", label = "PvP: you killed", kinds = "k" },
	{ key = "groupkill", label = "PvP: your group killed", kinds = "K" },
	{ key = "death", label = "PvP: killed you", kinds = "v" },
	{ key = "groupdeath", label = "PvP: killed your group", kinds = "V" },
	{ key = "attack", label = "PvP: attacked you", kinds = "a" },
	{ key = "self", label = "Your level-ups and deaths", kinds = "LD" },
	{ key = "met", label = "Crossed paths", kinds = "x" },
	{ key = "hidden", label = "Hidden messages", kinds = "h" },
}

-- The kinds of entry a category stands for, or nil for all of them.
function ns.KindsOf(category)
	for _, c in ipairs(ns.CATEGORIES) do
		if c.key == category then return c.kinds end
	end
end

local SLICE_MS = 5 -- of work per frame
ns.MOST_FOUND = 1000 -- entries in one result

local function Newest(a, b)
	if a.t ~= b.t then return a.t > b.t end
	return a.n > b.n
end

local function Oldest(a, b) return Newest(b, a) end
ns.Newest, ns.Oldest = Newest, Oldest

-- Turns the query's names into sets of ids, so each entry is a table lookup. `tag` is a
-- piece of text that every match has in it: finding that is much faster than taking an
-- entry apart, and lets whole chunks be skipped. Returns nil when nothing can match.
local function Prepare(q)
	local db = ns.db
	local f = { from = q.from, to = q.to }
	if q.text and q.text ~= "" then 
		f.text = ns.Lower(q.text)
		-- Texts are compared the fast way unless the word needs more.
		f.lower = f.text:find("[\128-\255]") and ns.Lower or string.lower
	end
	if q.kinds then
		f.kinds = {}
		for c in q.kinds:gmatch(".") do f.kinds[c] = true end
	end
	if q.players then
		if not next(q.players) then return nil end
		f.players = q.players
	elseif q.playerId then
		f.players = { [q.playerId] = true }
		f.tag = ";p" .. q.playerId .. ";"
	elseif q.player and q.player ~= "" then
		local low = ns.Lower(q.player)
		f.players = {}
		local only
		for id, p in pairs(db.players) do
			if ns.Lower(p.name):find(low, 1, true) then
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
		f.tag = f.tag or ";r" .. q.runId .. ";"
	elseif q.runName then
		f.runs = {}
		for id, run in pairs(db.runs) do
			if run.name == q.runName and run.kind ~= "group" then f.runs[id] = true end
		end
	end
	return f
end

-- A saved line as you read it: links and colors have codes in them, which "item" would match.
local function Readable(text)
	return (text:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", ""))
end

local function HasWord(f, text)
	return f.lower(text):find(f.text, 1, true) and (not text:find("|", 1, true) or f.lower(Readable(text)):find(f.text, 1, true))
end

local function Test(f, row, n)
	if f.tag and not row:find(f.tag, 1, true) then return nil end
	if f.players and not f.players[tonumber(row:match("^%d+;p(%d+)"))] then return nil end
	local t, p, k, l, z, r, c, xy, text = ns.ParseRow(row)
	if not t then return nil end
	if f.kinds and not f.kinds[k:sub(1, 1)] then return nil end
	if f.from and t < f.from then return nil end
	if f.to and t >= f.to then return nil end
	if f.places and not f.places[z] then return nil end
	if f.runs and not f.runs[r] then return nil end
	if f.text and not HasWord(f, text) then return nil end
	return { t = t, p = p, k = k, l = l, z = z, r = r, c = c, xy = xy, text = text, n = n }
end

local current = {}

-- Calls done(results, more) once, newest first unless q.oldest is set. A newer search
-- with the same `slot` cancels it.
function ns.Search(q, slot, done)
	local token = {}
	current[slot] = token
	local f = Prepare(q)
	if not f then return done({}, false) end
	local db, out = ns.db, {}
	local limit = q.limit or ns.MOST_FOUND
	local function Add(row, n)
		local hit = Test(f, row, n)
		if hit then out[#out + 1] = hit end
	end
	local tail = db.tail
	local function Tail()
		for i = 1, #tail do Add(tail[i], 1e9 + i) end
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
				or (f.text and not f.lower(chunk):find(f.text, 1, true))
			if not skip then
				local n = i * ns.CHUNK
				for row in chunk:gmatch("[^\n]+") do
					n = n + 1
					Add(row, n)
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

-- Reads the whole log a little per frame: each(time, player, kind, place, character,
-- entry), with the entry as it is saved.
-- Calls done() at the end, unless a newer call with the same `slot` came between.
function ns.ReadLog(slot, each, done)
	local token = {}
	current[slot] = token
	local db, i = ns.db, 1
	local function Row(row)
		local t, p, k, z, c = row:match("^(%d+);p(%d+);([^;]*);%d*;z(%d*);r%d*;c(%d*)")
		if t then each(tonumber(t), tonumber(p), k, tonumber(z), tonumber(c), row) end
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

local function Total(field)
	return function(p) return p[field] or 0 end
end
local function FirstMet(p) return date("%Y-%m-%d", p.first) end

-- Orders for the People list. `key` gives the number to sort by, largest first;
-- players without one go last. `show` is the value printed next to each name.
ns.SORTS = {
	{ id = "recent", label = "Recently seen", key = function(p) return p.last end },
	{ id = "most", label = "Most interactions", key = ns.Interactions, show = ns.Interactions },
	{ id = "messages", label = "Most messages", key = Total("messages"), show = Total("messages") },
	{ id = "shared", label = "Most dungeons and battlegrounds", key = Total("shared"), show = Total("shared") },
	{ id = "help", label = "Buffed or revived you most", key = ns.Helped, show = ns.Helped },
	{ id = "fed", label = "Most water and food", key = ns.Fed, show = ns.Fed },
	{ id = "gave", label = "Buffed by you most", key = ns.Gave, show = ns.Gave },
	{ id = "killed", label = "Killed by you most", key = Total("kills"), show = Total("kills") },
	{ id = "killer", label = "Killed you most", key = Total("deaths"), show = Total("deaths") },
	{ id = "fights", label = "Most PvP fights", key = ns.Fights, show = ns.Fights },
	{ id = "levelHigh", label = "Highest level", key = function(p) return p.high and 1000 or p.level end },
	{ id = "levelLow", label = "Lowest level", key = function(p) return p.high and -1000 or p.level and -p.level end },
	{ id = "metNew", label = "Newest acquaintances", key = function(p) return p.first end, show = FirstMet },
	{ id = "metOld", label = "Oldest acquaintances", key = function(p) return -p.first end, show = FirstMet },
	{ id = "name", label = "Name, A to Z" },
}

-- The one of `sorts` that is saved under `setting`, or the first.
function ns.ChosenSort(sorts, setting)
	for _, s in ipairs(sorts) do
		if s.id == ns.db.settings[setting] then return s end
	end
	return sorts[1]
end

function ns.CurrentSort() return ns.ChosenSort(ns.SORTS, "sort") end

local function Has(value, text) return value ~= nil and ns.Lower(value):find(text, 1, true) ~= nil end

-- Whether `text`, in small letters, is in someone's name, note, guild, class or labels.
local function Matches(p, text)
	if Has(p.name, text) or Has(p.note, text) or Has(p.guild, text) or Has(p.class, text)
		or Has(LOCALIZED_CLASS_NAMES_MALE[p.class or ""], text) then return true end
	if p.labels then
		for label in pairs(p.labels) do
			if Has(label, text) then return true end
		end
	end
	return false
end

-- Player ids in the chosen order. `text` is searched for, `mark` keeps only players with
-- that mark, `label` only those with that label, and `only` only the ids in that set.
function ns.ListPlayers(text, mark, label, only)
	local players = ns.db.players
	local out, value = {}, {}
	local key = ns.CurrentSort().key
	text = text and text ~= "" and ns.Lower(text) or nil
	for id, p in pairs(players) do
		if (not mark or ns.HasMark(id, mark)) and (not label or p.labels and p.labels[label])
			and (not only or only[id]) and (not text or Matches(p, text)) then
			out[#out + 1] = id
			value[id] = key and (key(p) or -math.huge) or p.name:lower()
		end
	end
	table.sort(out, function(a, b)
		local va, vb = value[a], value[b]
		if va ~= vb then
			if key then return va > vb end
			return va < vb
		end
		-- Ties: whoever was seen last comes first.
		local la, lb = players[a].last, players[b].last
		if la ~= lb then return la > lb end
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
