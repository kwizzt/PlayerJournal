-- Hello lines: in chat, how you know someone who joins your guild, and what you did with
-- a friend or favorite who logs in. Each stands below the game's own line.
local _, ns = ...
local isSecret, Look = ns.isSecret, ns.Look
local Color = Look.Color

local SHARE = 300 -- seconds after a hello in which the next ones share a line
local FIRST_READ, TRIES = 10, 6 -- seconds after the login, and how often to try

-- Whether someone had their hello today. If not, this counts as it.
local function Told(id)
	local today, hello = ns.Day(time()), ns.db.hello
	if not hello or hello.day ~= today then
		hello = { day = today, ids = {} }
		ns.db.hello = hello
	end
	if hello.ids[id] then return true end
	hello.ids[id] = true
	return false
end

-- "[Show them]" of each line that stands for several people, until you log out.
local crowds = {}

function ns.ShowHello(n) ns.OpenPeople(crowds[n] or {}) end

local function CrowdLine(ids, what)
	local set = {}
	for _, id in ipairs(ids) do set[id] = true end
	crowds[#crowds + 1] = set
	return what .. " |Haddon:PlayerJournal:hello:" .. #crowds .. "|h" .. Color("78d8ff", "[Show them]") .. "|h"
end

-- Logging in ---------------------------------------------------------------------

local function IsClose(id) return ns.db.players[id].fav or ns.TagOf(id) == "friend" end

local function LastRun(id)
	local last = ns.LastRuns({ [id] = true })[id]
	return last and not last.foe and last.run or nil
end

local function LoginLine(id)
	local p, run = ns.db.players[id], LastRun(id)
	local last
	if run and time() - p.last < ns.NOT_SEEN_LONG then
		last = "Last: " .. (run.name or "a group") .. ", " .. ns.LongAgo(run.stop) .. "."
	else
		last = (p.far and "You last heard from them " or "You last saw each other ") .. ns.LongAgo(p.last) .. "."
	end
	return ns.PersonLink(id) .. Look.Marks(id, 13) .. " and you: " .. (ns.Together(id, true) or "never grouped") .. ". " .. last
end

local sharing = false -- whether a hello was said in the last minutes
local waiting = {} -- who came online since

local function SayWaiting()
	-- No news in a dungeon or battleground.
	if IsInInstance() then
		C_Timer.After(60, SayWaiting)
		return
	end
	local ids = {}
	for _, id in ipairs(waiting) do
		if ns.db.players[id] then ids[#ids + 1] = id end -- not deleted since
	end
	waiting, sharing = {}, #ids > 0
	if #ids == 0 then return end
	ns.Print(#ids == 1 and LoginLine(ids[1]) or CrowdLine(ids, #ids .. " more friends and favorites from your guild came online."))
	C_Timer.After(SHARE, SayWaiting)
end

local function CameOnline(id)
	if not IsClose(id) or ns.InMyGroup(id) or not ns.IsGuildmate(id) or Told(id) then return end
	if sharing then
		waiting[#waiting + 1] = id
		return
	end
	sharing = true
	-- A moment later, so that it comes below the game's line.
	C_Timer.After(0.2, function() ns.Print(LoginLine(id)) end)
	C_Timer.After(SHARE, SayWaiting)
end

-- Those who were online before you: the game has no line for them.
local function SayWhoIsOn(try)
	if not ns.db.settings.hello then return end
	local roster = not IsInInstance() and ns.Roster(true)
	if not roster then
		ns.RequestRoster()
		if try < TRIES then C_Timer.After(FIRST_READ, function() SayWhoIsOn(try + 1) end) end
		return
	end
	local ids = {}
	for _, m in ipairs(roster.members) do
		if m.online and m.id and IsClose(m.id) and not ns.InMyGroup(m.id) and not Told(m.id) then ids[#ids + 1] = m.id end
	end
	if #ids == 1 then
		ns.Print("Online in your guild: " .. LoginLine(ids[1]))
	elseif #ids > 1 then
		ns.Print(CrowdLine(ids, #ids .. " friends and favorites from your guild are online."))
	end
end

ns.On("PLAYER_ENTERING_WORLD", function(_, isLogin)
	if not isLogin then return end
	ns.RequestRoster()
	C_Timer.After(FIRST_READ, function() SayWhoIsOn(1) end)
end)

-- Joining ------------------------------------------------------------------------

local function RunMemory(run)
	local ago = ns.LongAgo(run.stop) .. "."
	if run.kind == "group" then return "you were in a group together " .. ago end
	return "you " .. (ns.IsPvPRun(run) and "were in " or "ran ") .. run.name .. " together " .. ago
end

-- For people you grouped with, tagged, labelled or wrote a note about; nil for others.
-- A warning or a note says more than the last run.
local function JoinLine(id)
	local p, tag = ns.db.players[id], ns.TagOf(id)
	local parts = {}
	if p.ganker then parts[1] = ns.MarkText("ganker", 13) end
	if tag then parts[#parts + 1] = ns.MarkText(tag, 13) end
	if p.fav then parts[#parts + 1] = ns.MarkText("fav", 13) end
	if p.labels then parts[#parts + 1] = ns.LabelText(id) end
	local note, run = ns.ShortNote(p, 80), LastRun(id)
	if note then
		parts[#parts + 1] = Color(Look.NOTE, note)
	elseif run and tag ~= "avoid" and tag ~= "kos" and time() - run.stop > ns.SAME_VISIT then
		parts[#parts + 1] = RunMemory(run)
	end
	return #parts > 0 and "You know " .. ns.PersonLink(id) .. ": " .. table.concat(parts, " ") or nil
end

local function Joined(id)
	local line = JoinLine(id)
	if line and not Told(id) then C_Timer.After(0.2, function() ns.Print(line) end) end
end

-- The game's lines -----------------------------------------------------------------

local LINES = {
	{ patterns = ns.Patterns(ERR_FRIEND_ONLINE_SS), say = CameOnline }, -- also for friends outside the guild
	{ patterns = ns.Patterns(ERR_GUILD_JOIN_S), say = Joined },
}

ns.On("CHAT_MSG_SYSTEM", function(_, text)
	if isSecret(text) or not text or not ns.db.settings.hello or IsInInstance() then return end
	for _, line in ipairs(LINES) do
		for _, pattern in ipairs(line.patterns) do
			local id = ns.FindPlayer(ns.CanonName((text:match(pattern.pat))))
			if id then return line.say(id) end
		end
	end
end)
