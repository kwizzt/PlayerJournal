-- Players, places and times in words.
local _, ns = ...
local Look = ns.Look
local Color = Look.Color

-- Players --------------------------------------------------------------------

local function LevelText(p) return p.high and "??" or p.level end

local function ClassColor(p)
	local color = p.class and RAID_CLASS_COLORS[p.class]
	return color and color.colorStr:sub(3) or "ffffff"
end
ns.ClassColor = ClassColor

local function ClassName(p)
	return p.class and Color(ClassColor(p), LOCALIZED_CLASS_NAMES_MALE[p.class] or p.class)
end

function ns.ColorName(id)
	if id == 0 then return Color("d6d0c3", "You") end
	local p = ns.db.players[id]
	if not p then return Color("888888", "(deleted)") end
	return Color(ClassColor(p), p.name)
end

ns.UNKNOWN_PERSON = Color(Look.GRAY, "Level and class not known yet")

-- "23 Warrior", or nil.
function ns.LevelAndClass(p)
	local level, class = LevelText(p), ClassName(p)
	if level and class then return level .. " " .. class end
	return level or class
end

-- "Level 23 Human Warrior".
function ns.WhoText(p)
	local who, level = {}, LevelText(p)
	if level then who[1] = "Level " .. level end
	who[#who + 1] = p.race
	who[#who + 1] = ClassName(p)
	return #who > 0 and table.concat(who, " ") or ns.UNKNOWN_PERSON
end

local FIGHTS = {
	{ "kills", "you killed them" }, { "deaths", "they killed you" },
	{ "groupKills", "your group killed them" }, { "groupDeaths", "they killed your group" }, { "attacks", "they attacked you" },
}

-- "you killed them 2 times, they attacked you once", or nil.
function ns.PvPText(p)
	local out = {}
	for _, fight in ipairs(FIGHTS) do
		local n = p[fight[1]]
		if n then out[#out + 1] = fight[2] .. " " .. ns.Times(n) end
	end
	return #out > 0 and table.concat(out, ", ") or nil
end

-- Buffs ------------------------------------------------------------------------

-- "buffed you 4 times, revived you once", or nil.
function ns.HelpText(p)
	local out = {}
	if p.buffs then out[1] = "buffed you " .. ns.Times(p.buffs) end
	if p.revives then out[#out + 1] = "revived you " .. ns.Times(p.revives) end
	return #out > 0 and table.concat(out, ", ") or nil
end

-- Classes with a long buff for others. That of a mage only helps those with mana.
local BUFFERS = { PRIEST = true, DRUID = true, PALADIN = true }
local NO_MANA = { WARRIOR = true, ROGUE = true }

-- What did not come back for a buff. A buff is named only for those who have one for you.
function ns.NothingBack(p)
	local _, mine = UnitClass("player")
	local canBuff = BUFFERS[p.class] or p.class == "MAGE" and not NO_MANA[mine]
	return canBuff and "no buff, emote or thanks back" or "no emote or thanks back"
end

-- "You buffed them 5 times, 2 with no emote or thanks back", or nil. Only buffs count
-- of which it is known.
function ns.GaveText(p)
	local n = ns.Gave(p)
	if n == 0 then return nil end
	return "You buffed them " .. ns.Times(n) .. (p.unanswered and ", " .. p.unanswered .. " with " .. ns.NothingBack(p) or "")
end

-- "80 water and 30 food", or nil without either.
function ns.AmountsText(amounts)
	local out = {}
	if amounts.water then out[1] = ns.Number(amounts.water) .. " water" end
	if amounts.food then out[#out + 1] = ns.Number(amounts.food) .. " food" end
	return #out > 0 and table.concat(out, " and ") or nil
end

-- "Gave you 80 water and 30 food", or nil.
function ns.FedText(p)
	local text = ns.AmountsText(p)
	return text and "Gave you " .. text
end

-- The numbers alone, for lines of text. Buffs you gave: answered and not.
local function GaveCounts(p)
	if ns.Gave(p) == 0 then return nil end
	return Look.Icon("sparkle", 11) .. " " .. Color(Look.ANSWERED.ink, p.answered or 0) .. Color("c9a24a", " | ")
		.. Color(Look.UNANSWERED.ink, p.unanswered or 0)
end

local function FedCounts(p)
	local out = {}
	if p.water then out[1] = Look.Icon("water", 11) .. " " .. Color(Look.WATER.ink, ns.Number(p.water)) end
	if p.food then out[#out + 1] = Look.Icon("food", 11) .. " " .. Color(Look.FOOD.ink, ns.Number(p.food)) end
	return #out > 0 and table.concat(out, Color("c9a24a", " | ")) or nil
end

-- What the pills in a tooltip show, as a line of text, or nil.
function ns.CountsText(p)
	local gave, fed = GaveCounts(p), FedCounts(p)
	return gave and fed and gave .. "   " .. fed or gave or fed
end

-- Places and runs --------------------------------------------------------------

-- "Goldshire, Elwynn Forest", or nil.
function ns.PlaceText(id)
	local place = id and ns.db.places[id]
	if not place then return nil end
	return place.sub and place.sub .. ", " .. place.zone or place.zone
end

function ns.RunText(run)
	local name = run.kind == "group" and "Group" or run.name
	return run.result and name .. " (" .. run.result .. ")" or name
end

local MOST_NAMES = 6

-- The same, but a group goes by who was in it: "Group with Anna, Roland".
local function RunHeading(run)
	if run.kind ~= "group" then return ns.RunText(run) end
	local names = {}
	for i, id in ipairs(run.players) do
		if i > MOST_NAMES then names[i] = "..." break end
		names[i] = ns.db.players[id].name:match("^[^ %-]+")
	end
	return #names > 0 and "Group with " .. table.concat(names, ", ") or "Group"
end

-- That in the color of the kind of run.
function ns.RunTitle(run)
	return Color(run.kind == "group" and Look.TEXT or Look.PLACE.ink, RunHeading(run))
end

-- Times ------------------------------------------------------------------------

function ns.Day(t) return date("%Y-%m-%d", t) end
function ns.When(t) return date("%Y-%m-%d %H:%M", t) end

function ns.Ago(t)
	local s = time() - t
	if s < 60 then return "just now" end
	if s < 3600 then return math.floor(s / 60) .. " min ago" end
	if s < 86400 then return math.floor(s / 3600) .. " h ago" end
	if s < 86400 * 60 then return math.floor(s / 86400) .. " d ago" end
	return ns.Day(t)
end

-- "Dec 27, 2026".
function ns.Date(t) return date("%b ", t) .. tonumber(date("%d", t)) .. date(", %Y", t) end

-- The same as Ago in whole words, where there is room: "5 minutes ago".
function ns.AgoInWords(t)
	local s = time() - t
	if s < 60 then return "Just now" end
	if s < 3600 then return ns.Count(math.floor(s / 60), "minute") .. " ago" end
	if s < 86400 then return ns.Count(math.floor(s / 3600), "hour") .. " ago" end
	if s < 86400 * 60 then return ns.Count(math.floor(s / 86400), "day") .. " ago" end
	return ns.Date(t)
end

-- From how many seconds on a unit is used, how long it is, and its name.
local UNITS = {
	{ 86400 * 60, 86400 * 30, "month" }, { 86400 * 14, 86400 * 7, "week" }, { 86400, 86400, "day" }, { 3600, 3600, "hour" },
}

-- Whether you first heard from someone by whisper or mail, wherever they were.
function ns.MetFar(p) return p.why == "whisper" or p.why == "mail" end

local function InPlace(id)
	local place = ns.PlaceText(id)
	return place and " in " .. place or ""
end

-- "First met 2026-01-05"; `when` is the time in words.
function ns.FirstText(p, when)
	if ns.MetFar(p) then return "First contact " .. when .. (p.why == "mail" and ", by mail" or ", by whisper") end
	return "First met " .. when
end

-- "last seen 2 h ago", or "last heard from 2 h ago".
function ns.LastAgo(t, far) return (far and "last heard from " or "last seen ") .. ns.Ago(t) end

-- The same with the place: "last seen 2 h ago in Goldshire, Elwynn Forest".
function ns.LastText(t, place, far)
	return ns.LastAgo(t, far) .. InPlace(place)
end

-- The last time and the first, for the cards on a profile and the hover info: a label, the
-- time, and the place if it is known. Without a meeting it is how you were in touch, and then
-- the last value is true. With `brief` the place is only the zone.
local function Where(id, brief)
	local place = brief and ns.db.places[id or 0]
	return place and place.zone or ns.PlaceText(id)
end

function ns.LastSeenParts(t, place, far, brief)
	return far and "Last heard from" or "Last seen", ns.AgoInWords(t), far and "In chat or by mail" or Where(place, brief), far
end

function ns.FirstMetParts(p, brief)
	local when = time() - p.first < 86400 and ns.AgoInWords(p.first) or ns.Date(p.first)
	if ns.MetFar(p) then return "First contact", when, p.why == "mail" and "By mail" or "By whisper", true end
	return "First met", when, Where(p.firstPlace, brief)
end

-- "6 days ago", for sentences.
function ns.LongAgo(t)
	local s = time() - t
	for _, unit in ipairs(UNITS) do
		if s >= unit[1] then return ns.Count(math.floor(s / unit[2]), unit[3]) .. " ago" end
	end
	return "less than an hour ago"
end

-- How long a run took.
function ns.Duration(run)
	local m = math.max(1, math.floor((run.stop - run.start) / 60 + 0.5))
	return m < 60 and m .. " min" or string.format("%d h %02d min", math.floor(m / 60), m % 60)
end
