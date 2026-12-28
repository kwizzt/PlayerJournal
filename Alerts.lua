-- What the journal tells you outside its own window: lines in the tooltip of a
-- player you hover over, a warning when a marked player is in your group, and a
-- line in chat when you meet someone again.
local _, ns = ...
local Plain, Look = ns.Plain, ns.Look
local Color, Icon = Look.Color, Look.Icon

local NOTE_CHARS = 120 -- about two lines

-- The note on one line, cut after a whole character.
local function ShortNote(p, limit)
	if not p.note then return nil end
	local s = p.note:gsub("%s+", " ")
	if #s > limit then
		s = s:sub(1, limit):gsub("[\128-\191]*$", ""):gsub("[\192-\255|]+$", "") .. "..."
	end
	return "\"" .. s .. "\""
end

local function LabelText(id)
	return Icon("label", 13) .. " " .. Color(Look.LABEL.hex, table.concat(ns.LabelsOf(id), ", "))
end

local function MarkText(mark, size)
	return Icon(mark, size) .. " " .. Color(Look.MARK[mark].hex, Look.MARK[mark].label)
end

local function Link(id) return "|Haddon:PlayerJournal:" .. id .. "|h[" .. ns.ColorName(id) .. "]|h" end

-- Hovering over or grouping with someone already counts as seeing them, so this
-- is about the time before.
local function LastSeen(p)
	local t, place = p.last, p.lastPlace
	if time() - t < ns.SAME_VISIT then t, place = p.prev, p.prevPlace end
	if not t then return "First met " .. ns.Ago(p.first) end
	place = ns.PlaceText(place)
	return "First met " .. ns.Day(p.first) .. ", last seen " .. ns.Ago(t) .. (place and " in " .. place or "")
end

-- What there was between you before now, a line each: runs, fights, and when you met.
local function HistoryLines(id)
	local p, out = ns.db.players[id], {}
	local together, against = ns.Together(id, true)
	if together then out[1] = "Together: " .. together end
	if against then out[#out + 1] = "Against you: " .. against end
	local pvp = ns.PvPText(p)
	if pvp then out[#out + 1] = ns.Capital(pvp) end
	out[#out + 1] = LastSeen(p)
	return out
end

-- Tooltip ----------------------------------------------------------------------

local shown = {} -- the last player's lines; the game redraws a tooltip several times a second

local function Lines(id)
	local p, tag = ns.db.players[id], ns.TagOf(id)
	local marks, out = {}, {}
	if p.ganker then marks[1] = MarkText("ganker", 14) end
	if tag then marks[#marks + 1] = MarkText(tag, 14) end
	if p.fav then marks[#marks + 1] = MarkText("fav", 14) end
	if #marks > 0 then out[1] = table.concat(marks, "   ") end
	if p.labels then out[#out + 1] = LabelText(id) end
	local note = ShortNote(p, NOTE_CHARS)
	if note then out[#out + 1] = Color(Look.NOTE, note) end
	for _, line in ipairs(HistoryLines(id)) do out[#out + 1] = line end
	return out
end

local HEADING = Icon("journal", 16) .. " " .. Color(Look.GOLD, "Player Journal")

-- Our part of the tooltip starts with a title between two gold lines and ends with
-- a third, because other addons write in the same tooltip. The title and the lines
-- are drawn on the tooltip itself, over rows without text.
local art, rules = {}, {}

local function Art(kind, ...)
	local region = GameTooltip["Create" .. kind](GameTooltip, nil, "ARTWORK", ...)
	art[#art + 1] = region
	return region
end

-- An unseen region as wide as the text, placed over a row of the tooltip.
local function Row()
	local row = Art("Texture")
	row:SetColorTexture(0, 0, 0, 0)
	row:SetPoint("LEFT", 10, 0)
	row:SetPoint("RIGHT", -10, 0)
	return row
end

local function Over(row, line)
	row:SetPoint("TOP", line)
	row:SetPoint("BOTTOM", line)
end

-- A line that fades out on one side.
local function Rule(from, fromPoint, to, toPoint, gap, fadeLeft)
	local rule = Art("Texture")
	rule:SetPoint("LEFT", from, fromPoint, fadeLeft and 0 or gap, 0)
	rule:SetPoint("RIGHT", to, toPoint, fadeLeft and -gap or 0, 0)
	rule:SetColorTexture(1, 1, 1)
	local r, g, b = Look.RGB("c9a24a")
	local clear, full = CreateColor(r, g, b, 0), CreateColor(r, g, b, 1)
	rule:SetGradient("HORIZONTAL", fadeLeft and clear or full, fadeLeft and full or clear)
	rules[#rules + 1] = rule
end

local head, foot = Row(), Row()
local title = Art("FontString", "GameTooltipText")
title:SetPoint("CENTER", head)
title:SetText(HEADING)
-- Measures the title. In a fight the game can hide text in the tooltip, and then also
-- the size of all that hangs on it, so this one hangs on nothing.
local ruler = UIParent:CreateFontString(nil, "ARTWORK", "GameTooltipText")
ruler:SetText(HEADING)
ruler:Hide()
Rule(head, "LEFT", title, "LEFT", 9, true)
Rule(title, "RIGHT", head, "RIGHT", 9, false)
Rule(foot, "LEFT", foot, "CENTER", 0, true)
Rule(foot, "CENTER", foot, "RIGHT", 0, false)

local function ShowArt(shown)
	for _, region in ipairs(art) do region:SetShown(shown) end
end
ShowArt(false)

-- Rows lower than a line of text, for the space above and below. The font makes the
-- height, so the row gets its own font back when the tooltip is emptied.
local small = { above = CreateFont("PlayerJournalSpaceAbove"), below = CreateFont("PlayerJournalSpaceBelow") }
local HEIGHT = { above = 0.4, below = 0.8 } -- of the text
local changed = {}

local function AddSpace(tooltip, where)
	local _, size = GameTooltipText:GetFont()
	small[where]:SetFont(STANDARD_TEXT_FONT, math.max(4, math.floor((size or 12) * HEIGHT[where] + 0.5)), "")
	tooltip:AddLine(" ")
	local line = tooltip:GetLeftLine(tooltip:NumLines())
	changed[line] = line:GetFontObject() or GameTooltipText
	line:SetFontObject(small[where])
	return line
end

GameTooltip:HookScript("OnTooltipCleared", function()
	ShowArt(false)
	for line, font in pairs(changed) do line:SetFontObject(font) end
	wipe(changed)
end)

-- Adds our part about a player to a tooltip. `roomy`: there is an empty row above.
function ns.AddJournal(tooltip, id, roomy)
	if shown.id ~= id or GetTime() - shown.at > 1 then
		shown = { id = id, at = GetTime(), lines = Lines(id) }
	end
	local above = Plain(tooltip:GetLeftLine(tooltip:NumLines()):GetText())
	if not roomy and not (above and above:find("^%s*$")) then AddSpace(tooltip, "above") end
	-- An empty picture as high as the title's icon, and wide enough for some of the lines.
	tooltip:AddLine("|TInterface\\Common\\spacer:16:" .. math.ceil(ruler:GetStringWidth()) + 60 .. "|t")
	local line = tooltip:GetLeftLine(tooltip:NumLines())
	local font = line:GetFontObject() or GameTooltipText
	title:SetFontObject(font)
	ruler:SetFontObject(font) -- for the next time; the tooltip is redrawn all the while
	Over(head, line)
	for _, text in ipairs(shown.lines) do tooltip:AddLine(text, 0.79, 0.77, 0.72, true) end
	Over(foot, AddSpace(tooltip, "below"))
	for _, rule in ipairs(rules) do PixelUtil.SetHeight(rule, 1, 1) end
	ShowArt(true)
end

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
	if tooltip ~= GameTooltip or not ns.ready or not ns.db.settings.hover then return end
	local guid = data and Plain(data.guid)
	if not ns.IsPlayerGUID(guid) then return end
	local unit = Plain(UnitTokenFromGUID(guid))
	local id = ns.FindPlayer(unit and ns.CanonName(UnitName(unit)), guid)
	-- TipTac empties the last row of the game's own text after this.
	if id then ns.AddJournal(tooltip, id, C_AddOns.IsAddOnLoaded("TipTac")) end
end)

-- Group warning ------------------------------------------------------------------

local WARN = {
	kos = { title = "A Kill on Sight player is in your group", fill = "1c0806" },
	avoid = { title = "Someone you avoid is in your group", fill = "211705" },
}

local box
local queue = {}    -- player ids still to be shown; the first one is on screen
local members = {}  -- who is in the group now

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
	local note = ShortNote(p, NOTE_CHARS)
	if note then lines[1] = Color(Look.NOTE, note) end
	for _, line in ipairs(HistoryLines(id)) do lines[#lines + 1] = Color("c9c4b8", line) end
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
		if not next(present) then ns.char.crowd = nil end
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
	if link == "addon:PlayerJournal:met" then return ns.OpenPeople(ns.char.crowd or {}) end
	local id = ns.LinkedPlayer(link)
	if id then ns.OpenPerson(id) end
end, "PlayerJournal")
