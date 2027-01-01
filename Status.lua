-- How the journal is doing, in lines of text: for /pj status and the debug panel.
local _, ns = ...
local Look, Plain = ns.Look, ns.Plain

local function Good(text) return Look.Color("60ff60", text) end
local function Bad(text) return Look.Color("ff6060", text) end

local function People(target, hideName)
	local people, gendered = 0, 0
	for _, p in pairs(ns.db.players) do
		people = people + 1
		if p.gender then gendered = gendered + 1 end
	end
	local p = ns.db.players[target]
	return ns.Count(people, "person", "people") .. ", " .. ns.Count(ns.CountEntries(), "entry", "entries") .. ".",
		"Gender known for " .. ns.Number(gendered) .. " of " .. ns.Count(people, "person", "people")
			.. (p and ". Your target" .. (hideName and "" or " " .. p.name) .. ": " .. (p.gender or "not known") or "") .. "."
end

local function Chat()
	local db = ns.db
	return "Chat right now: " .. (ns.ChatLocked() and Bad("hidden by the game") or Good("readable"))
		.. ". Waiting to be read: " .. #db.pending
		.. ". Recovered so far: " .. db.stats.recovered .. ". Lost: " .. db.stats.lost .. "."
		.. (db.settings.words and "" or " What people say is not saved. You can turn it on under Options.")
end

local function Attackers()
	return "Attackers you survive: " .. (ns.MeterOn() and Good("saved")
		or Bad("not saved") .. ", because the game's damage meter is off. Type /pj meter to turn it on") .. "."
end

local function Killers()
	local read, deaths = ns.db.stats.groupRead, ns.db.stats.groupRead + ns.db.stats.groupMissed
	return "Who killed your group members: "
		.. (deaths == 0 and "no death seen yet" or "read for " .. read .. " of " .. deaths .. " deaths") .. "."
end

local function Finder()
	local leaders, known, short = ns.FinderCounts()
	return "Group finder: " .. (leaders == 0 and "no leader's name read yet" or "read " .. ns.Count(leaders, "leader") .. ", " .. known .. " in your journal"
		.. (short > 0 and ", " .. short .. " without a surname" or "")) .. "."
end

local function Thanks()
	local stats = ns.db.stats
	local tried = stats.thanksSent + stats.thanksFailed
	return "Thank-you button: " .. (tried == 0 and "not used yet" or "worked " .. stats.thanksSent .. " of " .. ns.Count(tried, "time"))
		.. ". Buffs you gave to someone the game did not name: " .. stats.buffsHidden .. "."
end

local BY = { UnitPosition = "coordinates", map = "the map" }

local function Paths()
	local mine, others, group, seen, me = ns.PathStatus()
	return ("Paths saved: %d KB of yours, %d KB of others. Your position right now: "):format(math.ceil(mine / 1024), math.ceil(others / 1024))
		.. (me and Good("readable") .. " (by " .. BY[me] .. ")" or Bad("not given by the game")) .. ". Others in your group: " .. group .. ", placed by coordinates: " .. seen.UnitPosition .. ", by the map: " .. seen.map .. "."
end

local function Places()
	local function Told(places) return "told " .. places.told .. " of " .. ns.Count(places.asked, "time") .. ", late " .. places.late end
	local calm, fight = ns.placesTold.calm, ns.placesTold.fight
	return "Places of others in your group since you logged in: " .. (calm.asked + fight.asked == 0 and "none asked for yet"
		or Told(calm) .. "; in your fights " .. Told(fight)) .. "."
end

local function LastMove()
	local move = ns.lastMove
	return "Last teleport or loading screen: " .. (move and "saved as " .. move.how .. " (" .. move.means .. "), after the spell " .. (move.spell or "none") or "none since you logged in") .. "."
end

local function Spy()
	local spy = ns.SpyCount()
	return "Spy's Kill on Sight list: " .. (spy and ns.Count(spy, "player") or "not found, Spy is not running") .. "."
end

local function Guild()
	if not ns.OwnGuild() then return "Your guild: you are in none." end
	local roster = ns.Roster()
	return "Your guild: " .. (roster and Good("read " .. ns.Count(#roster.members + 1, "member")) .. " by " .. roster.by or Bad("the game gives no members"))
		.. ". The game's login messages for guild members: " .. (C_CVar.GetCVarBool("guildMemberNotify") and Good("on") or Bad("off") .. ", so there are no hello lines for logins") .. "."
end

-- A list of lines. It changes nothing in the journal: your target gets no profile by this.
-- With `hideName` the target is not named.
function ns.StatusLines(hideName)
	local people, gender = People(ns.FindPlayer(nil, Plain(UnitGUID("target"))), hideName)
	return { people, gender, Chat(), Attackers(), Killers(), Finder(), Thanks(), Paths(), Places(), LastMove(), Spy(), Guild() }
end

function ns.PrintStatus()
	ns.Snapshot("target")
	for _, line in ipairs(ns.StatusLines()) do ns.Print(line) end
end
