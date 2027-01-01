-- What the journal tells you about people you are with: a warning when a marked player
-- is in your group, and a line in chat when you meet someone again.
local _, ns = ...
local Plain, Look = ns.Plain, ns.Look
local Color, Icon = Look.Color, Look.Icon

ns.NOTE_CHARS = 120 -- about two lines
local WARN_CHARS = 300 -- in the warning, which is the place to know all of it

-- The note on one line, cut after a whole word, or a whole character of a long one.
local function ShortNote(p, limit)
	if not p.note then return nil end
	local s = p.note:gsub("%s+", " ")
	if #s > limit then
		local cut = s:sub(1, limit + 1)
		local space = cut:find(" %S*$")
		if space and space > limit - 24 then
			s = cut:sub(1, space - 1) .. "..."
		else
			s = cut:sub(1, limit):gsub("[\128-\191]*$", ""):gsub("[\192-\255|]+$", "") .. "..."
		end
	end
	return "\"" .. s .. "\""
end
ns.ShortNote = ShortNote

local function LabelText(id)
	return Icon("label", 13) .. " " .. Color(Look.LABEL.hex, table.concat(ns.LabelsOf(id), ", "))
end
ns.LabelText = LabelText

local function MarkText(mark, size)
	return Icon(mark, size) .. " " .. Color(Look.MARK[mark].hex, Look.MARK[mark].label)
end
ns.MarkText = MarkText

local function Link(id) return "|Haddon:PlayerJournal:" .. id .. "|h[" .. ns.ColorName(id) .. "]|h" end
ns.PersonLink = Link

-- Hovering over or grouping with someone already counts as seeing them, so this
-- is about the time before: when, where, and whether you only heard from them.
-- Nothing on the first visit.
function ns.SeenBefore(p)
	if time() - p.last < ns.SAME_VISIT then return p.prev, p.prevPlace, p.prevFar end
	return p.last, p.lastPlace, p.far
end

local function LastSeen(p)
	local t, place, far = ns.SeenBefore(p)
	if not t then return ns.FirstText(p, ns.Ago(p.first)) end
	return ns.FirstText(p, ns.Day(p.first)) .. ", " .. ns.LastText(t, place, far)
end

-- What there was between you before now, a line each: runs, fights and help.
-- `bare`: without the word before the runs, and without the counts.
local function HistoryLines(id, bare)
	local p, out = ns.db.players[id], {}
	local together, against = ns.Together(id, true)
	if together then out[1] = (bare and "" or "Together: ") .. together end
	if against then out[#out + 1] = "Against you: " .. against end
	local pvp = ns.PvPText(p)
	if pvp then out[#out + 1] = ns.Capital(pvp) end
	local helped, counts = ns.HelpText(p), ns.CountsText(p)
	if helped then out[#out + 1] = ns.Capital(helped) end
	if counts and not bare then out[#out + 1] = counts end
	return out
end
ns.HistoryLines = HistoryLines

-- Group warning ------------------------------------------------------------------

local WARN = {
	kos = { title = "A Kill on Sight player is in your group", fill = "1c0806" },
	avoid = { title = "Someone you avoid is in your group", fill = "211705" },
}

local box
local queue = {}    -- player ids still to be shown; the first one is on screen
local members = {}  -- who is in the group now

function ns.InMyGroup(id) return members[id] == true end

local ShowNext

local function Build()
	box = Look.CreateBox("PlayerJournalWarning", 420, 200, -110)
	ns.warning = box
	box.fill = Look.Fill(box)
	box.border = Look.Border(box, 0, 2)
	box.bar = box:CreateTexture(nil, "BORDER")
	box.bar:SetPoint("TOPLEFT")
	box.bar:SetPoint("TOPRIGHT")
	box.bar:SetHeight(32)
	box.title = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	box.title:SetPoint("TOPLEFT", 12, -10)
	box.icon = Look.Picture(box, 44, "TOPLEFT", 12, -42)
	box.name = box:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	box.name:SetPoint("TOPLEFT", 68, -45)
	box.who = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	box.who:SetPoint("TOPLEFT", 68, -68)
	box.text = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	box.text:SetPoint("TOPLEFT", 12, -96)
	box.text:SetWidth(396)
	box.text:SetJustifyH("LEFT")
	box.text:SetSpacing(4)
	local function Next()
		table.remove(queue, 1)
		ShowNext()
	end
	box.open = Look.Button(box, 110, 25, "Open profile", function()
		local id = queue[1]
		Next()
		ns.OpenPerson(id)
	end)
	box.open:SetPoint("BOTTOMLEFT", 12, 12)
	box.close = Look.Button(box, 20, 20, "x", Next)
	box.close:SetPoint("TOPRIGHT", -6, -6)
	box.ok = Look.Button(box, 110, 25, "OK", Next)
	box.ok:SetPoint("LEFT", box.open, "RIGHT", 8, 0)
end

function ShowNext()
	while queue[1] and not (ns.db.players[queue[1]] and WARN[ns.TagOf(queue[1])]) do table.remove(queue, 1) end
	local id = queue[1]
	if not id then
		if box then box:Hide() end
		return
	end
	if not box then Build() end
	local p, tag = ns.db.players[id], ns.TagOf(id)
	local mark, warn = Look.MARK[tag], WARN[tag]
	Look.Paint(box.fill, warn.fill, 0.95)
	Look.Paint(box.bar, mark.hex, 0.18)
	box.border:Paint(mark.hex)
	box.title:SetText(Icon(tag, 16) .. " " .. Color(mark.hex, warn.title))
	Look.SetClassIcon(box.icon, p)
	box.name:SetText(ns.ColorName(id))
	box.who:SetText(ns.WhoText(p) .. (p.guild and "  " .. Color(Look.GOLD, "<" .. p.guild .. ">") or ""))
	local lines = {}
	if p.labels then lines[1] = LabelText(id) end
	local note = ShortNote(p, WARN_CHARS)
	if note then lines[#lines + 1] = Color(Look.NOTE, note) end
	for _, line in ipairs(HistoryLines(id)) do lines[#lines + 1] = Color("c9c4b8", line) end
	lines[#lines + 1] = Color("c9c4b8", LastSeen(p))
	box.text:SetText(table.concat(lines, "\n"))
	box.ok.text:SetText(#queue > 1 and "Next (" .. #queue - 1 .. " more)" or "OK")
	box:SetHeight(96 + math.ceil(box.text:GetStringHeight()) + 12 + 25 + 12)
	box:Show()
end

-- Met before -----------------------------------------------------------------------

local function IsOld(t) return time() - t > ns.SAME_VISIT end

local function RunMemory(id, last)
	local run, ago = last.run, ns.LongAgo(last.run.stop)
	if run.kind == "group" then return "You were in a group with " .. Link(id) .. " " .. ago .. "." end
	if last.foe then return "You fought against " .. Link(id) .. " in " .. run.name .. " " .. ago .. "." end
	if ns.IsPvPRun(run) then return "You were in " .. run.name .. " with " .. Link(id) .. " " .. ago .. "." end
	return "You ran " .. run.name .. " with " .. Link(id) .. " " .. ago .. "."
end

-- What to say about someone, or nil for people you only passed by. `last` is the
-- latest run with them before now.
local function Memory(id, last)
	local p = ns.db.players[id]
	local text
	if last then
		text = IsOld(last.run.stop) and RunMemory(id, last)
	elseif p.talk and IsOld(p.talk) then
		text = "You were last in touch with " .. Link(id) .. " " .. ns.LongAgo(p.talk) .. "."
	elseif not p.talk and ns.Fights(p) > 0 and IsOld(p.first) then
		text = "You have fought " .. Link(id) .. " before: " .. ns.PvPText(p) .. "."
	elseif not p.talk and ns.HelpText(p) and IsOld(p.first) then
		text = Link(id) .. " has " .. ns.HelpText(p) .. " before."
	elseif p.note or p.labels or p.fav or p.tag and p.tag ~= "none" then
		text = Link(id) .. " is in your journal."
	end
	if not text then return nil end
	local tag = ns.TagOf(id)
	if WARN[tag] then text = text .. " " .. MarkText(tag, 13) end
	if p.labels then text = text .. " " .. LabelText(id) end
	local note = ShortNote(p, 80)
	if note then text = text .. " " .. Color(Look.NOTE, note) end
	return text
end

local function Size(set)
	local n = 0
	for _ in pairs(set) do n = n + 1 end
	return n
end

-- In a raid or battleground one line stands for everyone, with a link that shows them.
local function GreetCrowd(new, last)
	local crowd = ns.char.crowd or {}
	ns.char.crowd = crowd
	local first = not next(crowd)
	for id in pairs(new) do
		if Memory(id, last[id]) then crowd[id] = true end
	end
	if not first or not next(crowd) then return end
	-- A raid fills up over a few seconds, so the count waits for it.
	C_Timer.After(10, function()
		ns.Print("You've met " .. Size(crowd) .. " of these players before. |Haddon:PlayerJournal:met|h"
			.. Color("78d8ff", "[Show them]") .. "|h")
	end)
end

-- `told` remembers whom this was looked up for already in this group.
local function Greet(present, told)
	local new = {}
	for id in pairs(present) do
		if not told[id] then told[id], new[id] = true, true end
	end
	if not next(new) or not ns.db.settings.notices then return end
	local last = ns.LastRuns(new)
	if IsInRaid() then return GreetCrowd(new, last) end
	for id in pairs(new) do
		-- The warning has said more already.
		local text = not ns.char.warned[id] and Memory(id, last[id])
		if text then ns.Print(text) end
	end
end

-- Called before a whisper from someone is saved. In a conversation it stays quiet.
function ns.CheckWhisper(id)
	if not ns.db.settings.notices or members[id] then return end
	local p = ns.db.players[id]
	if p.talk and not IsOld(p.talk) then return end
	local text = Memory(id, ns.LastRuns({ [id] = true })[id])
	-- A moment later, so that it comes below the whisper.
	if text then C_Timer.After(0.2, function() ns.Print(text) end) end
end

-- Called with everyone in your group whenever it changes. `complete` is false
-- while the game does not know every name yet.
function ns.CheckGroup(present, complete)
	members = present
	local warned, told = ns.char.warned or {}, ns.char.told or {}
	ns.char.warned, ns.char.told = warned, told -- saved, so a reload does not repeat them
	if complete then
		-- The next raid or battleground gets a line of its own. The link of this one still works.
		if ns.char.crowd and not (next(present) and IsInRaid()) then ns.char.lastCrowd, ns.char.crowd = ns.char.crowd, nil end
		for _, set in ipairs({ told, warned }) do
			for id in pairs(set) do
				if not present[id] then set[id] = nil end
			end
		end
		local first = queue[1]
		for i = #queue, 1, -1 do
			if not present[queue[i]] then table.remove(queue, i) end
		end
		if first and queue[1] ~= first then ShowNext() end
	end
	local new = false
	for id in pairs(ns.db.settings.warn and present or {}) do
		local tag = ns.TagOf(id)
		if WARN[tag] and not warned[id] then
			warned[id], new = true, true
			queue[#queue + 1] = id
			local note = ShortNote(ns.db.players[id], 60)
			ns.Print(Link(id) .. " is in your group. "
				.. Color(Look.MARK[tag].hex, Look.MARK[tag].label) .. (note and ": " .. note or "."))
		end
	end
	if new then
		ShowNext()
		if ns.db.settings.warnSound then PlaySound(SOUNDKIT.RAID_WARNING) end
	end
	Greet(present, told)
end

-- You need no warning about someone you mark while already in a group with them.
function ns.MarkedByHand(id)
	if members[id] then ns.char.warned[id] = true end
end

-- The player a link of ours is about.
function ns.LinkedPlayer(link)
	local id = tonumber(link:match("^addon:PlayerJournal:(%d+)$"))
	return id and ns.db.players[id] and id
end

-- The name in the chat line opens the profile.
EventRegistry:RegisterCallback("SetItemRef", function(_, link)
	link = Plain(link)
	if not link then return end
	if link == "addon:PlayerJournal:met" then return ns.OpenPeople(ns.char.crowd or ns.char.lastCrowd or {}) end
	local hello = tonumber(link:match("^addon:PlayerJournal:hello:(%d+)$"))
	if hello then return ns.ShowHello(hello) end
	local id = ns.LinkedPlayer(link)
	if id then ns.OpenPerson(id) end
end, "PlayerJournal")
