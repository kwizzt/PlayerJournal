-- Saved data: players, places, and the log of entries. Shared runs are in Runs.lua.
--
-- The log is kept as text rather than as one Lua table per message. Entries are
-- joined 500 at a time into one string ("chunk"), which keeps memory low, keeps
-- the saved file loadable, and lets search skip whole chunks at once.
-- README.txt documents the format for outside tools.
local ADDON, ns = ...
local Plain = ns.Plain

ns.CHUNK = 500 -- entries
ns.SAME_VISIT = 1800 -- seconds without seeing someone before it counts as a new visit

local db
local byName, byGUID, placeByKey = {}, {}, {}

local DEFAULTS = {
	schema = 5,
	nextPlayer = 1, nextPlace = 1, nextRun = 1,
	players = {}, places = {}, runs = {}, chars = {},
	chunks = {}, chunkFrom = {}, chunkTo = {}, tail = {},
	mail = {}, pending = {}, bnet = {}, paths = {},
	stats = { recovered = 0, lost = 0, groupRead = 0, groupMissed = 0, thanksSent = 0, thanksFailed = 0, buffsHidden = 0 },
	longBuffs = {}, -- spell id -> true, for buffs that last at least five minutes
	thankYou = { text = "", how = "whisper", byWho = false, lines = {} }, -- see Thanks.lua
	askText = "", -- what you whisper to a mage, when not the usual; see Ask.lua
	minimap = {}, -- where its button is; see MinimapButton.lua
	settings = {
		words = true, talk = true, targets = true, nearby = false, general = true, guild = true, lootAll = false, -- what is saved
		autoTag = true, hover = true, roomyHover = true, warn = true, warnSound = true, notices = true, chatIcon = true, recap = true,
		finder = true, buffs = true, thanks = true, hello = true, paths = true, minimapButton = true, askButton = true, debug = false,
		sort = "recent", guildSort = "members", ownSort = "online", ownLongSort = "seen",
		oldest = { person = false, search = false, run = false, guild = false },
	},
}

local function Fill(target, defaults)
	for k, v in pairs(defaults) do
		if type(v) == "table" then
			if type(target[k]) ~= "table" then target[k] = {} end
			Fill(target[k], v)
		elseif target[k] == nil then
			target[k] = v
		end
	end
end

-- Totals per player, kept up to date as entries are added, so that sorting the
-- People list never has to read the log.
local NOT_MESSAGE = { t = true, d = true, x = true }
local PVP_TOTAL = { k = "kills", K = "groupKills", v = "deaths", V = "groupDeaths", a = "attacks" }
-- Buffs and revives outside groups. A buff you gave is B until it is known whether they
-- gave something back, and counts from then on.
local HELP_TOTAL = { b = "buffs", u = "revives", ["B+"] = "answered", ["B-"] = "unanswered" }
local PERSONAL = { w = true, W = true, m = true, M = true, t = true, d = true }

function ns.Bump(id, field)
	local p = db.players[id]
	if p then p[field] = (p[field] or 0) + 1 end
end
local Bump = ns.Bump

-- The total an entry of this kind adds to.
function ns.TotalOf(kind)
	-- What someone picked up is not an interaction.
	if kind == "l" or kind == "B" then return nil end
	return PVP_TOTAL[kind] or HELP_TOTAL[kind] or NOT_MESSAGE[kind] and "meetings" or "messages"
end

-- What mages conjure to drink and to eat. Other languages have other names for it, so these
-- go by item; one that is not here, such as a new rank, goes by its English name.
local CONJURED = {
	[5350] = "water", [2288] = "water", [2136] = "water", [3772] = "water", [8077] = "water", [8078] = "water",
	[8079] = "water", [30703] = "water",
	[5349] = "food", [1113] = "food", [1114] = "food", [1487] = "food", [8075] = "food", [8076] = "food", [22895] = "food",
}

-- "water" or "food" for the link of an item that is one, or nil.
function ns.Conjured(link)
	local item, name = link:match("|Hitem:(%d+).-|h%[(.-)%]")
	return item and (CONJURED[tonumber(item)] or name:find("^Conjured ") and (name:find("Water") and "water" or "food")) or nil
end

-- Adds what a mage gave you in a trade, from the text of its entry: "...; received [item] x20,
-- [item] x20, 5s". Trade.lua writes it, each stack on its own.
local function CountConjured(id, text)
	local p = db.players[id]
	local got = p and (not p.class or p.class == "MAGE") and text:match("[Rr]eceived (.*)$")
	for stack in (got or ""):gmatch("[^,]+") do
		local what = ns.Conjured(stack)
		if what then p[what] = (p[what] or 0) + (tonumber(stack:match(" x(%d+)$")) or 1) end
	end
end

local function CountEntry(id, kind, text)
	local total = ns.TotalOf(kind)
	if total then Bump(id, total) end
	if kind == "t" then CountConjured(id, text) end
end

-- When you two last dealt with each other directly, not counting runs.
local function CountContact(id, kind, t)
	local p = PERSONAL[kind] and db.players[id]
	if p and t > (p.talk or 0) then p.talk = t end
end

-- What people say, and what you say to them: chat, emotes and mail.
function ns.IsWords(kind) return kind:find("^[syeEwWprigcmM]") ~= nil end

function ns.CountRun(id, run)
	Bump(id, run.kind == "group" and "groups" or "shared")
end

function ns.Fights(p)
	return (p.kills or 0) + (p.groupKills or 0) + (p.deaths or 0) + (p.groupDeaths or 0) + (p.attacks or 0)
end

-- How often they buffed or revived you, and how often you buffed them.
function ns.Helped(p) return (p.buffs or 0) + (p.revives or 0) end
function ns.Gave(p) return (p.answered or 0) + (p.unanswered or 0) end
-- How much water and food they gave you.
function ns.Fed(p) return (p.water or 0) + (p.food or 0) end

-- Everything between you: messages, trades, duels, meetings, runs, buffs and fights.
function ns.Interactions(p)
	return (p.messages or 0) + (p.meetings or 0) + (p.shared or 0) + (p.groups or 0) + ns.Helped(p) + ns.Gave(p) + ns.Fights(p)
end

-- Counts the totals anew: once for data from an older version that lacks some, and after an import.
local function CountAll()
	for _, p in pairs(db.players) do
		p.messages, p.meetings, p.shared, p.groups, p.water, p.food = nil, nil, nil, nil, nil, nil
		for _, field in pairs(PVP_TOTAL) do p[field] = nil end
		for _, field in pairs(HELP_TOTAL) do p[field] = nil end
	end
	local function Row(row)
		local t, id, kind, _, _, _, _, _, text = ns.ParseRow(row)
		if id then
			CountEntry(id, kind, text)
			CountContact(id, kind, t)
		end
	end
	for _, chunk in ipairs(db.chunks) do
		for row in chunk:gmatch("[^\n]+") do Row(row) end
	end
	for _, row in ipairs(db.tail) do Row(row) end
	for _, run in pairs(db.runs) do
		for _, id in ipairs(run.players) do ns.CountRun(id, run) end
		for _, id in ipairs(run.foes) do ns.CountRun(id, run) end
	end
end

ns.CountAll = CountAll

-- Counts a meeting, unless it is still the one from before: everything until you
-- were apart for half an hour is one. `near` is when they were last around.
function ns.CountMeeting(id)
	local p, now = db.players[id], time()
	if now - (p.near or 0) > ns.SAME_VISIT then p.visits = (p.visits or 0) + 1 end
	p.near = now
end

-- The meetings from before they were counted, from "crossed paths" entries and runs.
-- Someone who stayed around got such an entry every half hour or a bit later, so
-- here it takes an hour without one to make it a new meeting.
local function CountPastMeetings()
	local spans = {} -- player id -> { { from, to }, ... }
	local function Add(id, from, to)
		if not db.players[id] then return end
		spans[id] = spans[id] or {}
		table.insert(spans[id], { from, to })
	end
	local function Read(text)
		for t, id in ("\n" .. text):gmatch("\n(%d+);p(%d+);x;") do Add(tonumber(id), tonumber(t), tonumber(t)) end
	end
	for _, chunk in ipairs(db.chunks) do Read(chunk) end
	Read(table.concat(db.tail, "\n"))
	for _, run in pairs(db.runs) do
		for _, id in ipairs(run.players) do Add(id, run.start, run.stop) end
	end
	for id, list in pairs(spans) do
		table.sort(list, function(a, b) return a[1] < b[1] end)
		local visits, near = 0, 0
		for _, span in ipairs(list) do
			if span[1] - near > 2 * ns.SAME_VISIT then visits = visits + 1 end
			near = math.max(near, span[2])
		end
		local p = db.players[id]
		p.visits, p.near = visits, near
	end
end

-- The water and food from trades before they were counted.
local function CountPastConjured()
	local function Read(text)
		for id, rest in ("\n" .. text):gmatch("\n%d+;p(%d+);t;([^\n]*)") do CountConjured(tonumber(id), rest) end
	end
	for _, chunk in ipairs(db.chunks) do Read(chunk) end
	Read(table.concat(db.tail, "\n"))
end

-- Up to 0.12.0 a character asked mages for a number of items, in full stacks of 20.
function ns.AskInStacks(chars)
	for _, c in pairs(chars) do
		if c.askWater then c.askWaterStacks = math.ceil(c.askWater / 20) end
		if c.askFood then c.askFoodStacks = math.ceil(c.askFood / 20) end
		c.askWater, c.askFood = nil, nil
	end
end

local function LoadStore()
	local isNew = PlayerJournalDB == nil
	PlayerJournalDB = ns.UndoneImport(PlayerJournalDB) or PlayerJournalDB or {}
	db = PlayerJournalDB
	local from = db.schema or DEFAULTS.schema
	Fill(db, DEFAULTS)
	ns.db = db
	if isNew then
		db.ask = true -- what to save; until you answer, only the people you play with, without their words
		ns.SetChoice("play")
		db.settings.words = false
	end
	-- Not part of the defaults, which would bring back the ones you delete.
	db.labels = db.labels or { "crafter", "good healer", "good tank", "ninja looter" }
	if from < 3 then CountAll() elseif from < 5 then CountPastConjured() end
	if from < 4 then CountPastMeetings() end
	ns.AskInStacks(db.chars)
	db.schema = DEFAULTS.schema
	for id, p in pairs(db.players) do
		-- Of two characters who had the same name, the one seen last has it now.
		local other = db.players[byName[p.name] or 0]
		if not other or p.last > other.last or p.last == other.last and id > byName[p.name] then byName[p.name] = id end
		if p.guid then byGUID[p.guid] = id end
	end
	for id, pl in pairs(db.places) do
		placeByKey[(pl.map or 0) .. "|" .. pl.zone .. "|" .. (pl.sub or "")] = id
	end
end

-- Your own characters ------------------------------------------------------

local function LoadCharacter()
	ns.myGUID = UnitGUID("player")
	ns.me = ns.CanonName(UnitName("player")) or "?"
	for i, c in ipairs(db.chars) do
		if c.guid == ns.myGUID then ns.charId = i end
	end
	if not ns.charId then
		db.chars[#db.chars + 1] = { guid = ns.myGUID }
		ns.charId = #db.chars
	end
	ns.char = db.chars[ns.charId]
	ns.char.name = ns.me
end

function ns.IsMine(name, guid)
	for _, c in ipairs(db.chars) do
		if (guid and c.guid == guid) or (name and c.name == name) then return true end
	end
	return false
end

ns.On("ADDON_LOADED", function(_, name)
	if name == ADDON then LoadStore() end
end)

ns.On("PLAYER_LOGIN", function()
	LoadCharacter()
	ns.ready = true
	ns.UpdatePlace()
end)

-- Players ------------------------------------------------------------------

local MANY = 30000

function ns.FindPlayer(name, guid)
	return guid and byGUID[guid] or name and byName[name] or nil
end

-- For names the user typed (mail), where capitals may differ.
function ns.FindPlayerTyped(name)
	if byName[name] then return byName[name] end
	local low = name:lower()
	for n, id in pairs(byName) do
		if n:lower() == low then return id end
	end
end

-- Someone is seen under another name.
function ns.Rename(id, name)
	local p = db.players[id]
	-- A bare first name is not a rename, just a shorter form of the same name.
	if p.name:sub(1, #name + 1) == name .. " " then return end
	local longer = name:sub(1, #p.name + 1) == p.name .. " "
	if not longer then p.formerly = p.name end
	if byName[p.name] == id then byName[p.name] = nil end
	p.name = name
	byName[name] = id
end

-- Finds a player, or creates a profile when `why` is given. Never returns your
-- own characters.
function ns.GetPlayer(name, guid, why)
	guid = Plain(guid)
	if not name and not guid then return nil end
	if ns.IsMine(name, guid) then return nil end
	local id = guid and byGUID[guid]
	if not id and name then
		id = byName[name]
		-- Same name but a different character: the name was given up and reused.
		if id and guid and db.players[id].guid and db.players[id].guid ~= guid then id = nil end
	end
	if not id then
		if not why or not name then return nil end
		local now = time()
		id = db.nextPlayer
		db.nextPlayer = id + 1
		db.players[id] = { name = name, first = now, last = now, firstPlace = ns.placeId, why = why }
		byName[name] = id
		if db.nextPlayer == MANY then
			ns.Print("30,000 profiles saved. The game may struggle to load a much larger file. "
				.. "Consider saving only the people you play with, under Options.")
		end
	end
	local p = db.players[id]
	if guid and not p.guid then
		p.guid = guid
		byGUID[guid] = id
	end
	if name and name ~= p.name then ns.Rename(id, name) end
	return id, p
end

-- Adds a finished profile, from an import.
function ns.AddProfile(p)
	local id = db.nextPlayer
	db.nextPlayer = id + 1
	db.players[id] = p
	byName[p.name] = byName[p.name] or id
	if p.guid then byGUID[p.guid] = id end
	return id
end

-- The character id of a profile that had none.
function ns.SetGUID(id, guid)
	db.players[id].guid = guid
	byGUID[guid] = byGUID[guid] or id
end

-- Updates what is known about a player. Every field is optional. `far`: you heard from
-- them without seeing them, so where they are is not known.
function ns.Touch(id, info, far)
	local p = db.players[id]
	local now = time()
	local again = now - p.last > ns.SAME_VISIT
	-- The time before is kept, to say when you last saw someone you are with now.
	if again then p.prev, p.prevPlace, p.prevFar = p.last, p.lastPlace, p.far end
	p.last = now
	if not far then
		p.lastPlace, p.far = ns.placeId, nil
	elseif again or not p.lastPlace then
		p.lastPlace, p.far = nil, true
	end
	if info then ns.Update(id, info) end
end

-- The same without counting as having seen them.
function ns.Update(id, info)
	local p = db.players[id]
	local now = time()
	if info.class then p.class = info.class end
	if info.race then p.race = info.race end
	if info.raceKey then p.raceKey = info.raceKey end
	if info.gender then p.gender = info.gender end
	if info.faction then p.faction = info.faction end
	if info.guildKnown then p.guild = info.guild end
	local lvl = info.level
	-- The game gives -1 for an enemy too high to tell, which it shows as "??".
	if lvl and lvl ~= 0 then p.high = lvl < 0 or nil end
	if lvl and lvl > 0 and lvl ~= p.level then
		p.level = lvl
		p.levels = p.levels or {}
		p.levels[#p.levels + 1] = now
		p.levels[#p.levels + 1] = lvl
	end
	ns.UpdateThanks(id)
end

-- Places -------------------------------------------------------------------

local mapId

-- The id of a place, which is new if you were never there.
function ns.PlaceId(zone, sub, map)
	local key = (map or 0) .. "|" .. zone .. "|" .. (sub or "")
	local id = placeByKey[key]
	if not id then
		id = db.nextPlace
		db.nextPlace = id + 1
		db.places[id] = { zone = zone, sub = sub, map = map }
		placeByKey[key] = id
	end
	return id
end

function ns.UpdatePlace()
	local zone = Plain(GetRealZoneText()) or Plain(GetZoneText())
	if not zone then return end
	local sub = Plain(GetSubZoneText())
	if sub == zone then sub = nil end
	local map = Plain(C_Map.GetBestMapForUnit("player"))
	ns.placeId, mapId = ns.PlaceId(zone, sub, map), map
end

-- "x:y" in tenths of a percent, or "" where the game gives no position.
local function Position()
	if not mapId or IsInInstance() then return "" end
	local pos = C_Map.GetPlayerMapPosition(mapId, "player")
	if not pos then return "" end
	local x, y = pos:GetXY()
	if ns.isSecret(x) or not x then return "" end
	return math.floor(x * 1000 + 0.5) .. ":" .. math.floor(y * 1000 + 0.5)
end

-- Log ----------------------------------------------------------------------

local function Seal()
	local tail = db.tail
	local from, to = math.huge, 0
	for i = 1, #tail do
		local t = tonumber(tail[i]:match("^%d+"))
		if t < from then from = t end
		if t > to then to = t end
	end
	local n = #db.chunks + 1
	db.chunks[n] = table.concat(tail, "\n")
	db.chunkFrom[n], db.chunkTo[n] = from, to
	db.tail = {}
end

-- Every entry, one after the other.
function ns.AllRows()
	local rows = {}
	for _, chunk in ipairs(db.chunks) do
		for row in chunk:gmatch("[^\n]+") do rows[#rows + 1] = row end
	end
	for _, row in ipairs(db.tail) do rows[#rows + 1] = row end
	return rows
end

-- Puts these entries in place of the whole log.
function ns.ReplaceLog(rows)
	db.chunks, db.chunkFrom, db.chunkTo, db.tail = {}, {}, {}, {}
	for _, row in ipairs(rows) do
		db.tail[#db.tail + 1] = row
		if #db.tail >= ns.CHUNK then Seal() end
	end
end

-- Text as it is kept in the log, on one line.
function ns.Escape(text)
	return (text:gsub("\\", "/"):gsub("\r?\n", "\\n"))
end

-- Something happened in a run, so it was not over yet.
local function StillIn(ctx)
	local run = ctx.r and db.runs[ctx.r]
	if run and ctx.t > run.stop then run.stop = ctx.t end
end

-- `ctx` overrides where and when, for messages recovered later.
function ns.Log(kind, player, text, ctx)
	ctx = ctx or ns.Context()
	local p = db.players[player]
	local row = table.concat({
		ctx.t, "p" .. player, kind, ctx.level or (p and p.level) or "",
		"z" .. (ctx.z or ""), "r" .. (ctx.r or ""), "c" .. (ctx.c or ""), ctx.xy or "", ns.Escape(text),
	}, ";")
	local tail = db.tail
	tail[#tail + 1] = row
	CountEntry(player, kind, text)
	CountContact(player, kind, ctx.t)
	if #tail >= ns.CHUNK then Seal() end
	StillIn(ctx)
	return row
end

-- The same for something that was said. Unless words are saved, only that you were in touch
-- is. `ctx.quiet`: they were not saved yet when it was said.
function ns.LogWords(kind, player, text, ctx)
	ctx = ctx or ns.Context()
	if db.settings.words and not ctx.quiet then return ns.Log(kind, player, text, ctx) end
	CountContact(player, kind, ctx.t)
	StillIn(ctx)
end

function ns.Context()
	return { t = time(), z = ns.placeId, r = ns.runId, c = ns.charId, xy = Position() }
end

-- The same for something a moment ago. `at` is on the clock of GetTime.
function ns.ContextAt(at)
	local ctx = ns.Context()
	ctx.t = ctx.t - math.floor(GetTime() - at)
	return ctx
end

function ns.ParseRow(row)
	local t, p, k, l, z, r, c, xy, text =
		row:match("^(%d+);p(%d+);([^;]*);(%d*);z(%d*);r(%d*);c(%d*);([^;]*);(.*)$")
	if not t then return nil end
	return tonumber(t), tonumber(p), k, tonumber(l), tonumber(z), tonumber(r), tonumber(c), xy, text
end

-- Where an entry is in a chunk. It can also be the start of a longer one, so only a
-- place between two line breaks counts.
local function FindRow(chunk, row)
	local s, e = chunk:find(row, 1, true)
	while s do
		local before, after = chunk:sub(s - 1, s - 1), chunk:sub(e + 1, e + 1)
		if (s == 1 or before == "\n") and (after == "" or after == "\n") then return s, e end
		s, e = chunk:find(row, e + 1, true)
	end
end

-- Swaps one stored entry for another (used when a mail's body is read later).
function ns.ReplaceRow(old, new)
	local tail = db.tail
	for i = #tail, 1, -1 do
		if tail[i] == old then tail[i] = new return true end
	end
	for i = #db.chunks, 1, -1 do
		local chunk = db.chunks[i]
		local s, e = FindRow(chunk, old)
		if s then
			db.chunks[i] = chunk:sub(1, s - 1) .. new .. chunk:sub(e + 1)
			return true
		end
	end
	return false
end

-- Removes a player and everything recorded about them.
function ns.DeletePlayer(id)
	local p = db.players[id]
	if not p then return end
	local tag = ";p" .. id .. ";"
	local function Keep(row)
		local _, rp = ns.ParseRow(row)
		return rp ~= id
	end
	for i, chunk in ipairs(db.chunks) do
		if chunk:find(tag, 1, true) then
			local out = {}
			for row in chunk:gmatch("[^\n]+") do
				if Keep(row) then out[#out + 1] = row end
			end
			db.chunks[i] = table.concat(out, "\n")
		end
	end
	local out = {}
	for _, row in ipairs(db.tail) do
		if Keep(row) then out[#out + 1] = row end
	end
	db.tail = out
	ns.RemoveFromRuns(id)
	ns.ForgetPath(id)
	for _, mails in pairs(db.mail) do
		for i = #mails, 1, -1 do
			local m = mails[i]
			if m.p == id then m.p, m.h, m.s, m.r = p.name, ns.MailKey(m), nil, nil end -- so that it is not saved again
		end
	end
	if byName[p.name] == id then byName[p.name] = nil end
	if p.guid then byGUID[p.guid] = nil end
	db.players[id] = nil
	db.bnet[id] = nil
end

local counted = {} -- chunk -> its entries, because the debug panel asks every two seconds
function ns.HasEntries() return #db.tail > 0 or #db.chunks > 0 end

function ns.CountEntries()
	local n, now = #db.tail, {}
	for _, chunk in ipairs(db.chunks) do
		if chunk ~= "" then
			now[chunk] = counted[chunk] or 1 + select(2, chunk:gsub("\n", ""))
			n = n + now[chunk]
		end
	end
	counted = now
	return n
end
