-- Saved data: players, places, shared runs, and the log of entries.
--
-- The log is kept as text rather than as one Lua table per message. Entries are
-- joined 500 at a time into one string ("chunk"), which keeps memory low, keeps
-- the saved file loadable, and lets search skip whole chunks at once.
-- README.txt documents the format for outside tools.
local _, ns = ...
local Plain = ns.Plain

local CHUNK = 500
ns.CHUNK = CHUNK
ns.SAME_VISIT = 1800 -- seconds without seeing someone before it counts as a new visit

local db
local byName, byGUID, placeByKey = {}, {}, {}

local DEFAULTS = {
	schema = 3,
	nextPlayer = 1, nextPlace = 1, nextRun = 1,
	players = {}, places = {}, runs = {}, chars = {},
	chunks = {}, chunkFrom = {}, chunkTo = {}, tail = {},
	mail = {}, pending = {}, bnet = {},
	stats = { recovered = 0, lost = 0, groupRead = 0, groupMissed = 0 },
	settings = { targets = true, nearby = false, general = true, guild = true, sort = "recent", guildSort = "members", lootAll = false,
		autoTag = true, hover = true, warn = true, warnSound = true, notices = true, chatIcon = true, recap = true, oldest = { person = false, search = false, run = false, guild = false } },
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
local PERSONAL = { w = true, W = true, m = true, M = true, t = true, d = true }

local function Bump(id, field)
	local p = db.players[id]
	if p then p[field] = (p[field] or 0) + 1 end
end

-- The total an entry of this kind adds to.
function ns.TotalOf(kind)
	if kind == "l" then return nil end -- what someone picked up is not an interaction
	return PVP_TOTAL[kind] or NOT_MESSAGE[kind] and "meetings" or "messages"
end

local function CountEntry(id, kind)
	local total = ns.TotalOf(kind)
	if total then Bump(id, total) end
end

-- When you two last dealt with each other directly, not counting runs.
local function CountContact(id, kind, t)
	local p = PERSONAL[kind] and db.players[id]
	if p and t > (p.talk or 0) then p.talk = t end
end

local function CountRun(id, run)
	Bump(id, run.kind == "group" and "groups" or "shared")
end

function ns.Fights(p)
	return (p.kills or 0) + (p.groupKills or 0) + (p.deaths or 0) + (p.groupDeaths or 0) + (p.attacks or 0)
end

-- Everything between you: messages, trades, duels, meetings, runs and fights.
function ns.Interactions(p)
	return (p.messages or 0) + (p.meetings or 0) + (p.shared or 0) + (p.groups or 0) + ns.Fights(p)
end

-- Data from an older version lacks some of the totals, so they are counted once.
local function CountAll()
	for _, p in pairs(db.players) do
		p.messages, p.meetings, p.shared, p.groups = nil, nil, nil, nil
		for _, field in pairs(PVP_TOTAL) do p[field] = nil end
	end
	local function Row(row)
		local t, id, kind = ns.ParseRow(row)
		if id then
			CountEntry(id, kind)
			CountContact(id, kind, t)
		end
	end
	for _, chunk in ipairs(db.chunks) do
		for row in chunk:gmatch("[^\n]+") do Row(row) end
	end
	for _, row in ipairs(db.tail) do Row(row) end
	for _, run in pairs(db.runs) do
		for _, id in ipairs(run.players) do CountRun(id, run) end
		for _, id in ipairs(run.foes) do CountRun(id, run) end
	end
end

function ns.LoadStore()
	PlayerJournalDB = PlayerJournalDB or {}
	db = PlayerJournalDB
	local upgrade = db.schema and db.schema < DEFAULTS.schema
	Fill(db, DEFAULTS)
	ns.db = db
	-- Not part of the defaults, which would bring back the ones you delete.
	db.labels = db.labels or { "crafter", "good healer", "good tank", "ninja looter" }
	if upgrade then
		CountAll()
		db.schema = DEFAULTS.schema
	end
	for id, p in pairs(db.players) do
		byName[p.name] = id
		if p.guid then byGUID[p.guid] = id end
	end
	for id, pl in pairs(db.places) do
		placeByKey[(pl.map or 0) .. "|" .. pl.zone .. "|" .. (pl.sub or "")] = id
	end
end

-- Your own characters ------------------------------------------------------

function ns.LoadCharacter()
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

-- Players ------------------------------------------------------------------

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
		if ns.CheckSize then ns.CheckSize() end
	end
	local p = db.players[id]
	if guid and not p.guid then
		p.guid = guid
		byGUID[guid] = id
	end
	if name and name ~= p.name then
		-- A bare first name is not a rename, just a shorter form of the same name.
		local short = p.name:sub(1, #name + 1) == name .. " "
		if not short then
			local longer = name:sub(1, #p.name + 1) == p.name .. " "
			if not longer then p.formerly = p.name end
			if byName[p.name] == id then byName[p.name] = nil end
			p.name = name
			byName[name] = id
		end
	end
	return id, p
end

-- Updates what is known about a player. Every field is optional.
function ns.Touch(id, info)
	local p = db.players[id]
	local now = time()
	-- The time before is kept, to say when you last saw someone you are with now.
	if now - p.last > ns.SAME_VISIT then p.prev, p.prevPlace = p.last, p.lastPlace end
	p.last = now
	p.lastPlace = ns.placeId
	if info then ns.Update(id, info) end
end

-- The same without counting as having seen them.
function ns.Update(id, info)
	local p = db.players[id]
	local now = time()
	if info.class then p.class = info.class end
	if info.race then p.race = info.race end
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
end

-- Places -------------------------------------------------------------------

function ns.UpdatePlace()
	local zone = Plain(GetRealZoneText()) or Plain(GetZoneText())
	if not zone then return end
	local sub = Plain(GetSubZoneText())
	if sub == zone then sub = nil end
	local map = Plain(C_Map.GetBestMapForUnit("player"))
	local key = (map or 0) .. "|" .. zone .. "|" .. (sub or "")
	local id = placeByKey[key]
	if not id then
		id = db.nextPlace
		db.nextPlace = id + 1
		db.places[id] = { zone = zone, sub = sub, map = map }
		placeByKey[key] = id
	end
	ns.placeId, ns.mapId = id, map
end

-- "x:y" in tenths of a percent, or "" where the game gives no position.
function ns.Position()
	if not ns.mapId or IsInInstance() then return "" end
	local pos = C_Map.GetPlayerMapPosition(ns.mapId, "player")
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

-- `ctx` overrides where and when, for messages recovered later.
function ns.Log(kind, player, text, ctx)
	ctx = ctx or ns.Context()
	local p = db.players[player]
	text = (text or ""):gsub("\\", "/"):gsub("\r?\n", "\\n")
	local row = table.concat({
		ctx.t, "p" .. player, kind, ctx.level or (p and p.level) or "",
		"z" .. (ctx.z or ""), "r" .. (ctx.r or ""), "c" .. (ctx.c or ""), ctx.xy or "", text,
	}, ";")
	local tail = db.tail
	tail[#tail + 1] = row
	CountEntry(player, kind)
	CountContact(player, kind, ctx.t)
	if #tail >= CHUNK then Seal() end
	local run = ctx.r and db.runs[ctx.r]
	if run and ctx.t > run.stop then run.stop = ctx.t end
	return row
end

function ns.Context()
	return { t = time(), z = ns.placeId, r = ns.runId, c = ns.charId, xy = ns.Position() }
end

function ns.ParseRow(row)
	local t, p, k, l, z, r, c, xy, text =
		row:match("^(%d+);p(%d+);([^;]*);(%d*);z(%d*);r(%d*);c(%d*);([^;]*);(.*)$")
	if not t then return nil end
	return tonumber(t), tonumber(p), k, tonumber(l), tonumber(z), tonumber(r), tonumber(c), xy, text
end

-- Swaps one stored entry for another (used when a mail's body is read later).
function ns.ReplaceRow(old, new)
	local tail = db.tail
	for i = #tail, 1, -1 do
		if tail[i] == old then tail[i] = new return true end
	end
	for i = #db.chunks, 1, -1 do
		local chunk = db.chunks[i]
		local s, e = chunk:find(old, 1, true)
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
	for _, run in pairs(db.runs) do
		for _, list in ipairs({ run.players, run.foes }) do
			for i = #list, 1, -1 do
				if list[i] == id then table.remove(list, i) end
			end
		end
	end
	for _, mails in pairs(db.mail) do
		for i = #mails, 1, -1 do
			if mails[i].p == id then mails[i].r = nil end
		end
	end
	if byName[p.name] == id then byName[p.name] = nil end
	if p.guid then byGUID[p.guid] = nil end
	db.players[id] = nil
	db.bnet[id] = nil
	ns.runSets = {}
end

-- Shared runs (dungeon, raid, battleground, arena, scenario, group) ---------

ns.runSets = {}

function ns.NewRun(kind, name, inst, diff)
	local id = db.nextRun
	db.nextRun = id + 1
	db.runs[id] = {
		kind = kind, name = name, inst = inst, diff = diff, char = ns.charId, place = ns.placeId,
		start = time(), stop = time(), players = {}, foes = {}, bosses = {},
	}
	return id
end

function ns.AddToRun(runId, id, isFoe)
	local run = db.runs[runId]
	if not run then return end
	local set = ns.runSets[runId]
	if not set then
		set = {}
		for _, v in ipairs(run.players) do set[v] = true end
		for _, v in ipairs(run.foes) do set[v] = true end
		ns.runSets[runId] = set
	end
	run.stop = time()
	if set[id] then return end
	set[id] = true
	local list = isFoe and run.foes or run.players
	list[#list + 1] = id
	CountRun(id, run)
end

function ns.InRun(runId, id)
	local set = runId and ns.runSets[runId]
	return set and set[id] or false
end

-- Runs shared with a player, newest first.
function ns.RunsWith(id)
	local out = {}
	for runId, run in pairs(db.runs) do
		for _, list in ipairs({ run.players, run.foes }) do
			for i = 1, #list do
				if list[i] == id then
					out[#out + 1] = { id = runId, run = run, foe = list == run.foes }
					break
				end
			end
		end
	end
	table.sort(out, function(a, b) return a.run.start > b.run.start end)
	return out
end

-- The latest run with each player of `set`, leaving out what you are doing now.
-- A group and the dungeon it went to are one evening, so the dungeon is named.
function ns.LastRuns(set)
	local best, group = {}, {}
	for runId, run in pairs(db.runs) do
		if runId ~= ns.groupRun and runId ~= ns.instanceRun then
			local into = run.kind == "group" and group or best
			for _, list in ipairs({ run.players, run.foes }) do
				for i = 1, #list do
					local id = list[i]
					if set[id] and (not into[id] or run.stop > into[id].run.stop) then
						into[id] = { run = run, foe = list == run.foes }
					end
				end
			end
		end
	end
	for id, r in pairs(group) do
		if not best[id] or best[id].run.stop < r.run.start - 60 then best[id] = r end
	end
	return best
end

-- When you were together with each player, oldest first: { [id] = { time, ... } }.
-- A group and the runs it did count once. `only` limits it to one player, `char`
-- to one of your characters.
function ns.TogetherTimes(only, char)
	local solid, groups, out = {}, {}, {}
	for _, run in pairs(db.runs) do
		if not char or run.char == char then
			local into = run.kind == "group" and groups or solid
			for _, id in ipairs(run.players) do
				if not only or id == only then
					into[id] = into[id] or {}
					table.insert(into[id], run)
				end
			end
		end
	end
	for id, list in pairs(solid) do
		out[id] = {}
		for i, run in ipairs(list) do out[id][i] = run.start end
	end
	for id, list in pairs(groups) do
		out[id] = out[id] or {}
		for _, g in ipairs(list) do
			local apart = true
			for _, run in ipairs(solid[id] or {}) do
				if run.start <= g.stop and run.stop >= g.start then apart = false break end
			end
			if apart then table.insert(out[id], g.start) end
		end
	end
	for _, times in pairs(out) do table.sort(times) end
	return out
end

function ns.TimesTogether(id)
	local times = ns.TogetherTimes(id)[id]
	return times and #times or 0
end

function ns.CountEntries()
	local n = #db.tail
	for _, chunk in ipairs(db.chunks) do
		if chunk ~= "" then
			n = n + 1 + select(2, chunk:gsub("\n", ""))
		end
	end
	return n
end
