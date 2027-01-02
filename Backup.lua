-- The journal as a text to copy, and back again.
--
-- The text is the saved data in a plain format of our own, compressed and written in
-- letters and digits. Reading it never runs anything: Read below only knows texts, numbers,
-- yes, no and tables, and Check then keeps only what a journal can hold.
--
-- An import adds. Nothing that is in the journal is deleted or replaced, and importing the
-- same backup twice changes nothing. The journal from before stays for a week, to undo it.
local _, ns = ...

local FORMAT = 1
local PART = 500000      -- letters in one part; a larger journal has more parts
local KEEP = 7 * 86400   -- seconds an import can be undone
local NOTE_MAX = 4000    -- letters the box of a note takes
local HIGHEST = 2 ^ 33   -- no id or time is higher

-- Values as text ---------------------------------------------------------------------

-- Texts are written with their length before them, so nothing in them can be mistaken
-- for the end of one.
local function Write(value, out)
	local kind = type(value)
	if kind == "string" then
		out[#out + 1] = #value .. ":"
		out[#out + 1] = value
	elseif kind == "number" then
		out[#out + 1] = ("n%.14g;"):format(value)
	elseif kind == "boolean" then
		out[#out + 1] = value and "t" or "f"
	else
		out[#out + 1] = "{"
		for k, v in pairs(value) do
			Write(k, out)
			Write(v, out)
		end
		out[#out + 1] = "}"
	end
	return out
end

-- Returns the value that starts at `at`, and where the next one does. Raises an error
-- when there is none.
local function Read(text, at, depth)
	local c = text:sub(at, at)
	if c == "t" or c == "f" then return c == "t", at + 1 end
	if c == "n" then
		local number, after = text:match("^n([%d%.e+-]+);()", at)
		number = tonumber(number)
		assert(number and number - number == 0)
		return number, after
	end
	if c == "{" then
		assert(depth < 12)
		local out = {}
		at = at + 1
		while text:sub(at, at) ~= "}" do
			local key, value
			key, at = Read(text, at, depth + 1)
			assert(type(key) ~= "table")
			value, at = Read(text, at, depth + 1)
			out[key] = value
		end
		return out, at + 1
	end
	local length, from = text:match("^(%d+):()", at)
	length = tonumber(length)
	assert(length and from + length - 1 <= #text)
	return text:sub(from, from + length - 1), from + length
end

local function Pack(data)
	local text = table.concat(Write(data, {}))
	return C_EncodingUtil.EncodeBase64(C_EncodingUtil.CompressString(text, Enum.CompressionMethod.Zlib))
end

-- Raises an error when the text is not what Pack made. Zlib has a checksum of its own.
local function Unpack(packed)
	local data = C_EncodingUtil.DecompressString(C_EncodingUtil.DecodeBase64(packed), Enum.CompressionMethod.Zlib)
	return (Read(data, 1, 0))
end

-- Making a backup -------------------------------------------------------------------------

-- What is only about this moment or this computer stays out, and so do BattleTags, which
-- are your friends' own. Backups from before 0.10.0-test15 still have them.
local LEAVE = { debug = true, pending = true, before = true, undo = true, ask = true, bnet = true }

-- The texts to copy, each a part of the backup.
function ns.MakeBackup()
	local db = {}
	for key, value in pairs(ns.db) do
		if not LEAVE[key] then db[key] = value end
	end
	db.paths = ns.AllPaths()
	local packed = Pack({ what = "Player Journal", format = FORMAT, time = time(), by = ns.me, db = db })
	local parts, id = {}, time()
	local count = math.ceil(#packed / PART)
	for i = 1, count do
		local data = packed:sub((i - 1) * PART + 1, i * PART)
		parts[i] = ("!PJ%d!%d!%d!%d!%d!%s!end!"):format(FORMAT, id, i, count, #data, data)
	end
	return parts
end

-- Reading what was pasted --------------------------------------------------------------

local OTHER = "This isn't a Player Journal backup. Copy the whole text, from !PJ at the start to !end! at the end."
local CUT = "The end of this text is missing. Copy it again, down to the last !end!, and paste it once more."
local DAMAGED = "This text was changed or is damaged. Copy it again from where you saved it, and paste it once more."
local NEWER = "This backup was made by a newer version of Player Journal. Update the addon first."

-- Adds the parts in a pasted text to `have`, which holds those pasted before. Returns
-- them, or nil and what is wrong with the text; then those from before are still good.
function ns.ReadParts(text, have)
	text = text:gsub("%s+", "")
	local found = { parts = {}, n = 0 }
	if have then
		found.id, found.count, found.n = have.id, have.count, have.n
		for i, data in pairs(have.parts) do found.parts[i] = data end
	end
	local at, any = 1, false
	while true do
		local from, format, id, i, count, length, start = text:match("()!PJ(%d+)!(%d+)!(%d+)!(%d+)!(%d+)!()", at)
		if not from then break end
		any = true
		if tonumber(format) > FORMAT then return nil, NEWER end
		i, count, length = tonumber(i), tonumber(count), tonumber(length)
		local data = text:sub(start, start + length - 1)
		if text:sub(start + length, start + length + 4) ~= "!end!" then
			return nil, text:find("!end!", start, true) and DAMAGED or CUT
		end
		if i < 1 or i > count or count > 1000 or data:find("[^%w+/=]") then return nil, DAMAGED end
		if found.id ~= id or found.count ~= count then found = { id = id, count = count, parts = {}, n = 0 } end
		if not found.parts[i] then found.n = found.n + 1 end
		found.parts[i] = data
		at = start + length + 5
	end
	if not any then return nil, text:find("^!PJ%d*[!%d]*$") and CUT or OTHER end
	return found
end

-- "part 2", "parts 2 and 3": those still to paste, or nil when all are there.
function ns.MissingParts(found)
	local missing = {}
	for i = 1, found.count do
		if not found.parts[i] then missing[#missing + 1] = i end
	end
	if #missing == 0 then return nil end
	if #missing == 1 then return "part " .. missing[1] end
	local last = table.remove(missing)
	return "parts " .. table.concat(missing, ", ") .. " and " .. last
end

-- Checking -----------------------------------------------------------------------------

-- Each takes a value from a backup and returns it, or nil when it can't be right.
local Is = {}

function Is.number(v) return type(v) == "number" and v == math.floor(v) and v >= 0 and v < HIGHEST and v or nil end
function Is.yes(v) return v == true or nil end
function Is.text(v) return type(v) == "string" and v ~= "" and #v < 20000 and v or nil end
-- One line without codes of the game for colors, pictures and links.
function Is.name(v) return Is.text(v) and #v <= 200 and not v:find("[|%c]") and v or nil end
function Is.word(v) return type(v) == "string" and #v <= 40 and v:find("^%a+$") and v or nil end
function Is.guid(v) return ns.IsPlayerGUID(v) and #v < 60 and v:find("^[%w%-]+$") and v or nil end
function Is.askMode(v) return (v == "water" or v == "food" or v == "both") and v or nil end
function Is.amount(v) return Is.number(v) and v <= 999 and v or nil end
function Is.side(v) return (v == "Alliance" or v == "Horde") and v or nil end
function Is.gender(v) return (v == "male" or v == "female") and v or nil end
function Is.tag(v) return (v == "friend" or v == "avoid" or v == "kos" or v == "none") and v or nil end
function Is.result(v) return (v == "Won" or v == "Lost" or v == "Draw") and v or nil end
function Is.runKind(v) return type(v) == "string" and ns.RUN_KIND[v] and v or nil end

-- The mail of someone you deleted goes by their name.
function Is.sender(v) return Is.number(v) or Is.name(v) end

function Is.label(v) return Is.name(v) and ns.CleanLabel(v) end
function Is.labels(v)
	if type(v) ~= "table" then return nil end
	local out = {}
	for name, on in pairs(v) do
		if on == true and Is.label(name) then out[name] = true end
	end
	return next(out) and out or nil
end

-- A list of values that `is` accepts; the others are left out.
local function List(v, is)
	local out = {}
	for _, value in ipairs(type(v) == "table" and v or {}) do
		value = is(value)
		if value then out[#out + 1] = value end
	end
	return out
end

-- { time, level, time, level, ... }
function Is.levels(v)
	v = List(v, Is.number)
	return #v > 0 and #v % 2 == 0 and v or nil
end

-- What a profile holds. Totals are counted again after an import.
local PLAYER = {
	name = Is.name, guid = Is.guid, class = Is.word, race = Is.name, raceKey = Is.word, gender = Is.gender,
	faction = Is.side, guild = Is.name, level = Is.number, high = Is.yes, levels = Is.levels, formerly = Is.name,
	note = Is.text, labels = Is.labels, fav = Is.yes, tag = Is.tag, why = Is.word,
	ganker = Is.yes, ganks = Is.number, gapMin = Is.number, gapMax = Is.number, gapHigh = Is.yes,
	first = Is.number, last = Is.number, prev = Is.number, firstPlace = Is.number, lastPlace = Is.number, prevPlace = Is.number,
	far = Is.yes, prevFar = Is.yes, talk = Is.number, near = Is.number, met = Is.number, metAt = Is.number, visits = Is.number,
}
local RUN = {
	kind = Is.runKind, name = Is.name, diff = Is.name, inst = Is.number, char = Is.number, place = Is.number,
	start = Is.number, stop = Is.number, result = Is.result,
}
local PLACE = { zone = Is.name, sub = Is.name, map = Is.number }
local CHARACTER = { name = Is.name, guid = Is.guid, askMode = Is.askMode, askWaterStacks = Is.amount, askFoodStacks = Is.amount,
	askWater = Is.amount, askFood = Is.amount } -- of older backups
local MAIL = { p = Is.sender, s = Is.text, h = Is.number, x = Is.number, r = Is.text, b = Is.yes }

local function Fields(from, spec)
	local out = {}
	for key, is in pairs(spec) do out[key] = is(from[key]) end
	return out
end

-- The tables of `list` with an id for a key that have all of `needs`.
local function Records(list, spec, ...)
	local out = {}
	for id, from in pairs(type(list) == "table" and list or {}) do
		local record = Is.number(id) and type(from) == "table" and Fields(from, spec)
		for i = 1, select("#", ...) do
			if record and record[select(i, ...)] == nil then record = nil end
		end
		if record then out[id] = record end
	end
	return out
end

-- The kinds of entry README.txt lists.
local function IsKind(kind) return kind:find("^[syeEwWpricghmMtdlxkKvVabuBLD]$") or kind == "B+" or kind == "B-" or kind:find("^c/") end

-- Whether a line has a number no journal has, before its text.
local HUGE = ("%d"):rep(12)
local function IsHuge(line) return line:find(HUGE) ~= nil end

local function CheckRows(data, out)
	local function Row(row)
		local t, id, kind = ns.ParseRow(row)
		if t and t < HIGHEST and (id == 0 or out.players[id]) and IsKind(kind) and not IsHuge(row:match("^.-;.-;.-;.-;.-;.-;.-;.-;")) and not row:find("\n") then
			out.rows[#out.rows + 1] = row
		else
			out.unreadable = out.unreadable + 1
		end
	end
	local function Text(v) return type(v) == "string" and v or nil end
	for _, chunk in ipairs(List(data.chunks, Text)) do
		for row in chunk:gmatch("[^\n]+") do Row(row) end
	end
	for _, row in ipairs(List(data.tail, Text)) do Row(row) end
end

local function CheckPaths(paths, out)
	for owner, stretches in pairs(type(paths) == "table" and paths or {}) do
		if type(owner) == "string" and owner:find("^[cp]%d+$") then
			out.paths[owner] = List(stretches, function(line)
				return type(line) == "string" and line:find("^%d+;%l;%u;%d+;%-?%d+;%-?%d+;[%d, -]*$") and not IsHuge(line) and line or nil
			end)
		end
	end
end

-- The settings of the backup that this version has, with a value of the same kind.
local function CheckSettings(settings)
	local out = {}
	for key, value in pairs(type(settings) == "table" and settings or {}) do
		if type(value) == "boolean" and type(ns.db.settings[key]) == "boolean" then out[key] = value end
	end
	out.debug = nil
	return out
end

-- Your thank-you message, see Thanks.lua.
local function CheckThankYou(v)
	local from, out = type(v) == "table" and v or {}, { lines = {} }
	out.text, out.byWho = Is.name(from.text) or "", from.byWho == true
	out.how = type(from.how) == "string" and ns.THANK_BY[from.how] and from.how or "whisper"
	for _, line in ipairs(type(from.lines) == "table" and from.lines or {}) do
		if type(line) == "table" then
			out.lines[#out.lines + 1] = { class = Is.word(line.class), race = Is.word(line.race), gender = Is.gender(line.gender), text = Is.name(line.text) or "" }
		end
	end
	return out
end

-- Takes over what a journal can hold, and nothing else.
local function Check(data)
	local db = data.db
	local out = {
		time = Is.number(data.time) or 0, by = Is.name(data.by) or "?", rows = {}, paths = {}, mail = {}, unreadable = 0,
		players = Records(db.players, PLAYER, "name", "first", "last"),
		places = Records(db.places, PLACE, "zone"),
		runs = Records(db.runs, RUN, "kind", "start", "stop"),
		chars = Records(db.chars, CHARACTER, "name", "guid"),
		labels = List(db.labels, Is.label), settings = CheckSettings(db.settings), thankYou = CheckThankYou(db.thankYou),
		askText = Is.name(db.askText) or "", bnet = {}, longBuffs = {},
	}
	ns.AskInStacks(out.chars)
	for _, p in pairs(out.players) do
		if not p.ganks then p.ganker = nil end
		if not (p.gapMin and p.gapMax) then p.gapMin, p.gapMax = nil, nil end
	end
	for id, run in pairs(out.runs) do
		local function Known(p) return out.players[p] and p or nil end
		run.players, run.foes = List(db.runs[id].players, Known), List(db.runs[id].foes, Known)
		run.bosses = List(db.runs[id].bosses, Is.name)
		run.name = run.name or "?"
	end
	for id, tag in pairs(type(db.bnet) == "table" and db.bnet or {}) do
		if out.players[id] then out.bnet[id] = Is.name(tag) end
	end
	for spell, on in pairs(type(db.longBuffs) == "table" and db.longBuffs or {}) do
		if Is.number(spell) and on == true then out.longBuffs[spell] = true end
	end
	for char, mails in pairs(type(db.mail) == "table" and db.mail or {}) do
		if out.chars[char] then
			out.mail[char] = Records(mails, MAIL, "p", "x")
			for i, m in pairs(out.mail[char]) do
				if not (m.h or m.s) then out.mail[char][i] = nil end
			end
		end
	end
	CheckRows(db, out)
	CheckPaths(db.paths, out)
	return out
end

-- The backup in all its parts, or nil and what is wrong with it.
function ns.OpenBackup(found)
	local ok, data = pcall(Unpack, table.concat(found.parts))
	if not ok or type(data) ~= "table" or data.what ~= "Player Journal" or type(data.db) ~= "table" then return nil, DAMAGED end
	if not Is.number(data.format) or data.format > FORMAT or not Is.number(data.db.schema) or data.db.schema > ns.db.schema then return nil, NEWER end
	local checked, backup = pcall(Check, data)
	if not checked then return nil, DAMAGED end
	return backup
end

-- Importing ------------------------------------------------------------------------------

-- The profile here of someone in a backup, or nil.
local function Known(p)
	local id = p.guid and ns.FindPlayer(nil, p.guid)
	if id then return id end
	id = ns.FindPlayer(p.name)
	local mine = id and ns.db.players[id]
	-- The same name can have been given up and taken by someone else.
	return mine and not (p.guid and mine.guid) and id or nil
end

-- How many people of a backup are new here, how many are not, and whether one of its
-- characters is yours.
function ns.CompareBackup(backup)
	local new, known, yours = 0, 0, false
	for _, p in pairs(backup.players) do
		if Known(p) then known = known + 1 else new = new + 1 end
	end
	for _, c in pairs(backup.chars) do yours = yours or ns.IsMine(nil, c.guid) end
	return new, known, yours
end

-- The levels of both, in the order they were seen.
local function JoinLevels(a, b)
	local at, times = {}, {}
	for _, list in ipairs({ b or {}, a or {} }) do
		for i = 1, #list, 2 do
			if not at[list[i]] then times[#times + 1] = list[i] end
			at[list[i]] = list[i + 1]
		end
	end
	table.sort(times)
	local out = {}
	for _, t in ipairs(times) do
		if at[t] ~= out[#out] then
			out[#out + 1] = t
			out[#out + 1] = at[t]
		end
	end
	return #out > 0 and out or nil
end

-- Both notes in one, unless one has the other in it already.
local function JoinNotes(p, theirs, backup, result)
	local mine = p.note or ""
	if not theirs or mine:find(theirs, 1, true) then return end
	if mine == "" or theirs:find(mine, 1, true) then
		p.note = theirs
		return
	end
	local both = mine .. "\n\nFrom the backup of " .. ns.Day(backup.time) .. ":\n" .. theirs
	if #both > NOTE_MAX then
		result.notesLeft[#result.notesLeft + 1] = p.name
	else
		p.note = both
		result.notesJoined = result.notesJoined + 1
	end
end

-- What was seen last wins, the marks you set here stay.
local SEEN = { "class", "race", "raceKey", "gender", "faction", "guild", "level" }
local LATEST = { "last", "lastPlace", "far", "prev", "prevPlace", "prevFar", "high" }

local function JoinPlayer(id, b, backup, result)
	local p = ns.db.players[id]
	-- Two journals that never overlapped each counted meetings of their own.
	local apart = b.first > p.last or p.first > b.last
	for _, field in ipairs({ "visits", "met", "ganks" }) do
		local mine, theirs = p[field] or 0, b[field] or 0
		local n = apart and mine + theirs or math.max(mine, theirs)
		p[field] = n > 0 and n or nil
	end
	local newer = b.last > p.last
	for _, field in ipairs(SEEN) do
		if p[field] == nil or newer and b[field] ~= nil then p[field] = b[field] end
	end
	if newer then
		for _, field in ipairs(LATEST) do p[field] = b[field] end
	end
	if b.first < p.first then p.first, p.firstPlace, p.why = b.first, b.firstPlace, b.why or p.why end
	for _, field in ipairs({ "talk", "near", "metAt" }) do
		if b[field] then p[field] = math.max(p[field] or 0, b[field]) end
	end
	p.levels = JoinLevels(p.levels, b.levels)
	if b.guid and not p.guid then ns.SetGUID(id, b.guid) end
	p.formerly = p.formerly or b.formerly
	if b.name ~= p.name then
		if newer then ns.Rename(id, b.name) else p.formerly = p.formerly or b.name end
	end
	p.fav, p.tag = p.fav or b.fav, p.tag or b.tag
	if not p.gapMin and not p.gapHigh then p.ganker = p.ganker or b.ganker end -- else you may have taken it off
	p.gapHigh = p.gapHigh or b.gapHigh
	if b.gapMin then p.gapMin = math.min(p.gapMin or b.gapMin, b.gapMin) end
	if b.gapMax then p.gapMax = math.max(p.gapMax or b.gapMax, b.gapMax) end
	for label in pairs(b.labels or {}) do ns.SetLabel(id, label, true) end
	JoinNotes(p, b.note, backup, result)
end

-- Joins two lists without repeating what is in both.
local function Union(mine, theirs)
	local has = {}
	for _, v in ipairs(mine) do has[v] = true end
	for _, v in ipairs(theirs) do
		if not has[v] then mine[#mine + 1] = v end
		has[v] = true
	end
end

local function AddCharacters(backup, map)
	local chars = ns.db.chars
	for id, c in pairs(backup.chars) do
		for i, mine in ipairs(chars) do
			if mine.guid == c.guid then
				map.chars[id] = i
				for _, field in ipairs({ "askMode", "askWaterStacks", "askFoodStacks" }) do mine[field] = mine[field] or c[field] end
			end
		end
		if not map.chars[id] then
			chars[#chars + 1] = c
			map.chars[id] = #chars
		end
	end
end

local function AddPlayers(backup, map, result)
	for id, p in pairs(backup.players) do
		for _, field in ipairs({ "firstPlace", "lastPlace", "prevPlace" }) do p[field] = map.places[p[field] or 0] end
		local labels = {}
		for label in pairs(p.labels or {}) do labels[ns.AddLabel(label)] = true end -- one you have in other capitals stays as it is
		p.labels = next(labels) and labels or nil
		local mine = Known(p)
		if mine then
			JoinPlayer(mine, p, backup, result)
		else
			mine = ns.AddProfile(p)
			result.people = result.people + 1
		end
		map.players[id] = mine
		local bnet = ns.db.bnet
		bnet[mine] = bnet[mine] or backup.bnet[id]
	end
	for _, label in ipairs(backup.labels) do ns.AddLabel(label) end
end

local function AddRuns(backup, map, result)
	local db, have = ns.db, {}
	local function Key(run) return run.kind .. "|" .. run.start .. "|" .. (run.char or "") .. "|" .. (run.inst or "") end
	for id, run in pairs(db.runs) do have[Key(run)] = id end
	local function Mapped(list)
		local out = {}
		for i, id in ipairs(list) do out[i] = map.players[id] end
		return out
	end
	for id, run in pairs(backup.runs) do
		run.char, run.place = map.chars[run.char or 0], map.places[run.place or 0]
		run.players, run.foes = Mapped(run.players), Mapped(run.foes)
		local mine = have[Key(run)]
		if mine then
			local old = db.runs[mine]
			Union(old.players, run.players)
			Union(old.foes, run.foes)
			if #run.bosses > #old.bosses then old.bosses = run.bosses end
			old.stop, old.result = math.max(old.stop, run.stop), old.result or run.result
		else
			mine = db.nextRun
			db.nextRun = mine + 1
			db.runs[mine] = run
			result.runs = result.runs + 1
		end
		map.runs[id] = mine
	end
	ns.ForgetRunSets()
end

-- What tells an entry from others. A buff you gave and a mail are rewritten later, with
-- the answer and the text, so of those only the start counts.
local function KeyOf(row, kind)
	if kind:sub(1, 1) == "B" then return row:match("^%d+;p%d+;") .. "B" end
	if kind == "m" then return row:match("^(.-)\\n") or row end
	return row
end

local function AddRows(backup, map, result)
	local rows, at, seen = ns.AllRows(), {}, {} -- at[key] = the places of such entries in rows
	for i, row in ipairs(rows) do
		local key = KeyOf(row, row:match("^%d+;p%d+;([^;]*)"))
		at[key] = at[key] or {}
		table.insert(at[key], i)
	end
	map.row = function(row)
		local t, id, kind, level, z, r, c, xy, text = ns.ParseRow(row)
		return table.concat({ t, "p" .. (id == 0 and 0 or map.players[id]), kind, level or "", "z" .. (map.places[z or 0] or ""),
			"r" .. (map.runs[r or 0] or ""), "c" .. (map.chars[c or 0] or ""), xy, text }, ";"), kind
	end
	for _, theirs in ipairs(backup.rows) do
		local row, kind = map.row(theirs)
		local key = KeyOf(row, kind)
		seen[key] = (seen[key] or 0) + 1
		local mine = at[key] and at[key][seen[key]]
		if not mine then
			rows[#rows + 1] = row
			result.entries = result.entries + 1
		elseif #row > #rows[mine] then
			rows[mine] = row
		end
	end
	local order = {}
	for i, row in ipairs(rows) do order[i] = { tonumber(row:match("^%d+")), i, row } end
	table.sort(order, function(a, b)
		if a[1] ~= b[1] then return a[1] < b[1] end
		return a[2] < b[2]
	end)
	for i, o in ipairs(order) do rows[i] = o[3] end
	ns.ReplaceLog(rows)
end

-- A stretch that was still being made when it was copied is a shorter form of the one saved later.
local function AddPaths(backup, map)
	local paths = ns.db.paths
	for owner, stretches in pairs(backup.paths) do
		local kind, id = owner:match("^(.)(%d+)$")
		id = (kind == "c" and map.chars or map.players)[tonumber(id)]
		if id then
			local mine, at = paths[kind .. id] or {}, {}
			local function Head(line) return line:match("^(.*;)") end
			for i, line in ipairs(mine) do at[Head(line)] = i end
			for _, line in ipairs(stretches) do
				local i = at[Head(line)] or #mine + 1
				if not mine[i] or #line > #mine[i] then mine[i] = line end
				at[Head(line)] = i
			end
			table.sort(mine, function(a, b) return tonumber(a:match("^%d+")) < tonumber(b:match("^%d+")) end)
			paths[kind .. id] = mine
		end
	end
end

-- Mail that may still be in a mailbox, so that it is not saved again.
local function AddMail(backup, map)
	for char, mails in pairs(backup.mail) do
		local id = map.chars[char]
		local mine = ns.db.mail[id] or {}
		ns.db.mail[id] = mine
		for _, m in pairs(mails) do
			local p, have = type(m.p) == "string" and m.p or map.players[m.p], false
			for _, old in ipairs(mine) do have = have or old.p == p and ns.MailKey(old) == ns.MailKey(m) and math.abs(old.x - m.x) < 600 end
			local _, known = ns.ParseRow(m.r or "")
			if p and not have and (not m.r or p == m.p or known and map.players[known]) then
				mine[#mine + 1] = { p = p, h = ns.MailKey(m), x = m.x, r = known and map.players[known] and map.row(m.r) or nil, b = m.b }
			end
		end
	end
end

local function Add(backup, result)
	local db = ns.db
	local map = { places = {}, chars = {}, players = {}, runs = {} } -- ids in the backup -> ids here
	for id, place in pairs(backup.places) do map.places[id] = ns.PlaceId(place.zone, place.sub, place.map) end
	AddCharacters(backup, map)
	AddPlayers(backup, map, result)
	AddRuns(backup, map, result)
	AddRows(backup, map, result)
	AddPaths(backup, map)
	AddMail(backup, map)
	for spell in pairs(backup.longBuffs) do db.longBuffs[spell] = true end
	for _, row in ipairs(backup.rows) do result.words = result.words or ns.IsWords(select(3, ns.ParseRow(row))) end
	-- On a new installation your options come along. Only you turn on the saving of words.
	if db.ask then
		backup.settings.words = backup.settings.words and db.settings.words
		for key, value in pairs(backup.settings) do db.settings[key] = value end
		db.thankYou, db.askText = backup.thankYou, backup.askText
		ns.UpdateThanks()
		ns.Chosen()
		ns.ShowMinimapButton()
		result.options = true
	end
	ns.CountAll()
end

-- Adds a backup to the journal and returns what that did. Should it fail halfway, the
-- journal from before comes back with the next /reload; then it returns nil. Not to be called
-- while an undo waits for that, which would lose the journal from before.
function ns.ImportBackup(backup)
	local db = ns.db
	assert(not db.undo)
	local now = {}
	for key, value in pairs(db) do
		if key ~= "before" and key ~= "debug" then now[key] = value end
	end
	db.before = { time = time(), data = Pack(now) }
	local result = { people = 0, entries = 0, runs = 0, notesJoined = 0, notesLeft = {}, unreadable = backup.unreadable }
	local ok, problem = pcall(Add, backup, result)
	if not ok then
		db.undo, db.before.failed = true, true
		ns.Debug("Error", "Import failed: %s", tostring(problem))
		return nil
	end
	return result
end

-- Undoing --------------------------------------------------------------------------------

-- The addon holds on to its data while it runs, so the journal from before is put back
-- when it is next loaded. Called with the saved data; returns what to use instead, or nil.
function ns.UndoneImport(db)
	local before = db and db.before
	if not before then return nil end
	if db.undo then
		db.undo = nil
		local ok, old = pcall(Unpack, before.data)
		if ok and type(old) == "table" and type(old.players) == "table" then
			old.debug = db.debug
			-- Only you turn on the saving of words, also when you turned it off since.
			if type(old.settings) == "table" and db.settings and db.settings.words == false then old.settings.words = false end
			C_Timer.After(5, function() ns.Print("The import was undone. Your journal is as it was before.") end)
			return old
		end
		C_Timer.After(5, function() ns.Print("The import could not be undone. Your journal is as it was after it.") end)
	elseif time() - before.time > KEEP then
		db.before = nil
	end
end
