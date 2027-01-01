-- The journal's part of the game's tooltip when you point at a player, and of the one
-- the roleplaying addon Total RP 3 shows in its place.
local _, ns = ...
local Plain, Look = ns.Plain, ns.Look
local Color, Icon = Look.Color, Look.Icon

-- "(clock) 2 days ago  Goldshire, Elwynn Forest". The icon stands for the label, which is
-- there in words only when the icon would say too little.
local function TimeLine(icon, label, when, place, inTouch)
	local rest = not place and label:lower() or inTouch and label:lower() .. ", " .. place:lower() or place
	return Icon(icon, 14) .. " " .. Color("ffffff", when) .. "  " .. Color(Look.GRAY, rest)
end

-- When you saw them before, and when you met, a line each.
local function AddTimes(p, out)
	local t, place, far = ns.SeenBefore(p)
	if t then out[#out + 1] = TimeLine("clock", ns.LastSeenParts(t, place, far)) end
	out[#out + 1] = TimeLine("flag", ns.FirstMetParts(p))
end

-- Who someone is to you: marks, labels and your note, a line each.
local function WhoLines(id)
	local p, tag = ns.db.players[id], ns.TagOf(id)
	local marks, out = {}, {}
	if p.ganker then marks[1] = ns.MarkText("ganker", 14) end
	if tag then marks[#marks + 1] = ns.MarkText(tag, 14) end
	if p.fav then marks[#marks + 1] = ns.MarkText("fav", 14) end
	if #marks > 0 then out[1] = table.concat(marks, "   ") end
	if p.labels then out[#out + 1] = ns.LabelText(id) end
	local note = ns.ShortNote(p, ns.NOTE_CHARS)
	if note then out[#out + 1] = Color(Look.NOTE, note) end
	return out
end

-- What the journal says about someone, a line each.
function ns.JournalLines(id)
	local p, out = ns.db.players[id], WhoLines(id)
	for _, line in ipairs(ns.HistoryLines(id)) do out[#out + 1] = line end
	AddTimes(p, out)
	return out
end

-- The same in groups, for the roomy layout: who they are to you, when you met, and what you
-- did together. A line with two parts has the second at the right edge. Groups with nothing
-- in them are left out.
local PILLS = {} -- stands for the line with the pills

local function JournalGroups(id)
	local p, times, history = ns.db.players[id], {}, {}
	local function AddTime(icon, label, when, place)
		times[#times + 1] = { Icon(icon, 14) .. " " .. Color("ffffff", when), Color(Look.GRAY, place or label) }
	end
	local t, place, far = ns.SeenBefore(p)
	if t then AddTime("clock", ns.LastSeenParts(t, place, far, true)) end
	AddTime("flag", ns.FirstMetParts(p, true))
	for i, line in ipairs(ns.HistoryLines(id, true)) do history[i] = Color(Look.GRAY, line) end
	if ns.CountsText(p) then history[#history + 1] = PILLS end
	local who, groups = WhoLines(id), {}
	who.airy = true
	for _, group in ipairs({ who, times, history }) do
		if #group > 0 then groups[#groups + 1] = group end
	end
	return groups
end

-- The heading --------------------------------------------------------------------

local HEADING = Icon("journal", 16) .. " " .. Color(Look.GOLD, "Player Journal")

-- Measures the title. In a fight the game can hide text in the tooltip, and then also
-- the size of all that hangs on it, so this one hangs on nothing.
local ruler = UIParent:CreateFontString(nil, "ARTWORK", "GameTooltipText")
ruler:SetText(HEADING)
ruler:Hide()

-- A line that fades out on one side.
local function Rule(frame, from, fromPoint, to, toPoint, gap, fadeLeft)
	local rule = frame:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("LEFT", from, fromPoint, fadeLeft and 0 or gap, 0)
	rule:SetPoint("RIGHT", to, toPoint, fadeLeft and -gap or 0, 0)
	rule:SetColorTexture(1, 1, 1)
	local r, g, b = Look.RGB("c9a24a")
	local clear, full = CreateColor(r, g, b, 0), CreateColor(r, g, b, 1)
	rule:SetGradient("HORIZONTAL", fadeLeft and clear or full, fadeLeft and full or clear)
	return rule
end

-- One pixel high on every screen, so this has to be set when they are shown.
local function ThinRules(rules)
	for _, rule in ipairs(rules) do PixelUtil.SetHeight(rule, 1, 1) end
end
ns.ThinRules = ThinRules

-- The title between two gold lines, over `row`. Returns the title and the lines.
function ns.CreateHeading(frame, row)
	local title = frame:CreateFontString(nil, "ARTWORK", "GameTooltipText")
	title:SetPoint("CENTER", row)
	title:SetText(HEADING)
	return title, {
		Rule(frame, row, "LEFT", title, "LEFT", 9, true),
		Rule(frame, title, "RIGHT", row, "RIGHT", 9, false),
	}
end

-- In a tooltip -------------------------------------------------------------------

-- Our part starts with the title between two gold lines and ends with a third, because
-- other addons write in the same tooltip. They are drawn on the tooltip itself, over
-- rows without text.

-- Rows lower than a line of text, for the space above and below. The font makes the
-- height, so the row gets its own font back when the tooltip is emptied.
local small = {
	above = CreateFont("PlayerJournalSpaceAbove"), below = CreateFont("PlayerJournalSpaceBelow"),
	line = CreateFont("PlayerJournalSpaceLine"), group = CreateFont("PlayerJournalSpaceGroup"),
}
local HEIGHT = { above = 0.4, below = 0.8, line = 0.3, group = 0.7 } -- of the text

-- An unseen region as wide as the text, placed over a row of the tooltip.
local function Row(tooltip)
	local row = tooltip:CreateTexture(nil, "ARTWORK")
	row:SetColorTexture(0, 0, 0, 0)
	row:SetPoint("LEFT", 10, 0)
	row:SetPoint("RIGHT", -10, 0)
	return row
end

local function Over(row, line)
	row:SetPoint("TOP", line)
	row:SetPoint("BOTTOM", line)
end

local function ShowArt(art, shown)
	for _, region in ipairs(art.regions) do region:SetShown(shown) end
	art.buffs:Hide() -- only for those you buffed
	art.fed:Hide() -- only for those who gave you water or food
	art.shown = shown
end

local arts = {} -- tooltip -> what we draw on it

local function ArtOf(tooltip)
	local art = arts[tooltip]
	if art then return art end
	art = { head = Row(tooltip), foot = Row(tooltip), changed = {} }
	art.title, art.rules = ns.CreateHeading(tooltip, art.head)
	table.insert(art.rules, Rule(tooltip, art.foot, "LEFT", art.foot, "CENTER", 0, true))
	table.insert(art.rules, Rule(tooltip, art.foot, "CENTER", art.foot, "RIGHT", 0, false))
	art.buffs, art.fed = Look.CountPill(tooltip, Look.BUFFS_GIVEN), Look.CountPill(tooltip, Look.WATER_AND_FOOD)
	art.regions = { art.head, art.foot, art.title, unpack(art.rules) }
	ShowArt(art, false)
	tooltip:HookScript("OnTooltipCleared", function()
		ShowArt(art, false)
		for line, font in pairs(art.changed) do line:SetFontObject(font) end
		wipe(art.changed)
	end)
	arts[tooltip] = art
	return art
end

local function LastLine(tooltip) return tooltip:GetLeftLine(tooltip:NumLines()) end

local function AddSpace(tooltip, art, where)
	local _, size = GameTooltipText:GetFont()
	small[where]:SetFont(STANDARD_TEXT_FONT, math.max(4, math.floor((size or 12) * HEIGHT[where] + 0.5)), "")
	tooltip:AddLine(" ")
	local line = LastLine(tooltip)
	art.changed[line] = line:GetFontObject() or GameTooltipText
	line:SetFontObject(small[where])
	return line
end

-- Adds the row with the pills, over an empty picture of their size. `add` adds a line.
local function AddPills(art, p, add)
	local hasBuffs, hasFed = ns.Gave(p) > 0, ns.Fed(p) > 0
	local at = hasBuffs and art.buffs:SetCounts(p) + (hasFed and 6 or 0) or 0
	local row = add("|TInterface\\Common\\spacer:18:" .. at + (hasFed and art.fed:SetCounts(p) or 0) .. "|t")
	art.buffs:SetPoint("LEFT", row)
	art.fed:SetPoint("LEFT", row, at, 0)
	art.buffs:SetShown(hasBuffs)
	art.fed:SetShown(hasFed)
end

-- Returns what adds a line to a tooltip: add(text), or add(left, right). `reset`: the rows
-- keep the sizes another addon gave them, so ours get the normal one.
local function Adder(tooltip, reset)
	return function(text, right)
		if right then
			tooltip:AddDoubleLine(text, right, 1, 1, 1, 1, 1, 1)
			if reset then tooltip:GetRightLine(tooltip:NumLines()):SetFontObject(GameTooltipText) end
		else
			tooltip:AddLine(text, 0.79, 0.77, 0.72, true)
		end
		local line = LastLine(tooltip)
		if reset then line:SetFontObject(GameTooltipText) end
		return line
	end
end

-- The roomy layout: space between the groups, and a little between the lines of an airy one.
local function AddGroups(tooltip, art, id, groups, add)
	for i, group in ipairs(groups) do
		if i > 1 then AddSpace(tooltip, art, "group") end
		for j, line in ipairs(group) do
			if j > 1 and (group.airy or line == PILLS) then AddSpace(tooltip, art, "line") end
			if line == PILLS then
				AddPills(art, ns.db.players[id], add)
			elseif type(line) == "table" then
				add(line[1], line[2])
			else
				add(line)
			end
		end
	end
end

local shown = {} -- the last player's lines; the game redraws a tooltip several times a second

-- Adds our part about a player to a tooltip. `hasSpace`: there is an empty row above.
-- `reset`: see Adder.
function ns.AddJournal(tooltip, id, hasSpace, reset)
	local roomy = ns.db.settings.roomyHover
	if shown.id ~= id or shown.roomy ~= roomy or GetTime() - shown.at > 1 then
		shown = { id = id, roomy = roomy, at = GetTime() }
		if roomy then
			shown.groups = JournalGroups(id)
		else
			shown.lines, shown.counts = ns.JournalLines(id), ns.CountsText(ns.db.players[id])
		end
	end
	local art, add = ArtOf(tooltip), Adder(tooltip, reset)
	local above = Plain(LastLine(tooltip):GetText())
	if not hasSpace and not (above and above:find("^%s*$")) then AddSpace(tooltip, art, "above") end
	-- An empty picture as high as the title's icon, and wide enough for some of the lines.
	local line = add("|TInterface\\Common\\spacer:16:" .. math.ceil(ruler:GetStringWidth()) + 60 .. "|t")
	local font = line:GetFontObject() or GameTooltipText
	art.title:SetFontObject(font)
	ruler:SetFontObject(font) -- for the next time; the tooltip is redrawn all the while
	Over(art.head, line)
	ShowArt(art, true)
	if roomy then
		AddSpace(tooltip, art, "line")
		AddGroups(tooltip, art, id, shown.groups, add)
		AddSpace(tooltip, art, "line")
	else
		for _, text in ipairs(shown.lines) do
			if text == shown.counts then AddPills(art, ns.db.players[id], add) else add(text) end
		end
	end
	Over(art.foot, AddSpace(tooltip, art, "below"))
	ThinRules(art.rules)
end

-- The same without the title and the gold lines, for a tooltip of our own.
function ns.AddHistory(tooltip, id)
	local add = Adder(tooltip)
	if ns.db.settings.roomyHover then return AddGroups(tooltip, ArtOf(tooltip), id, JournalGroups(id), add) end
	for _, line in ipairs(ns.JournalLines(id)) do add(line) end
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

-- Total RP 3 ---------------------------------------------------------------------

-- It fills a tooltip of its own and then, unless its options say otherwise, hides the
-- game's, and ours with it. At that moment our part moves over. While the game's stays
-- in view, our part is there already.
ns.On("PLAYER_LOGIN", function()
	local theirs = TRP3_CharacterTooltip
	if not theirs then return end
	hooksecurefunc(GameTooltip, "Hide", function()
		if not ns.db.settings.hover or not theirs:IsShown() or theirs.isFading then return end
		if arts[theirs] and arts[theirs].shown then return end
		if theirs.targetMode ~= AddOn_TotalRP3.Enums.UNIT_TYPE.CHARACTER then return end
		if not TRP3_API.ui.tooltip.shouldHideGameTooltip() then return end
		-- Nobody any more when the game's tooltip closes because you point elsewhere.
		local name, guid = ns.WhoIs(theirs.targetType)
		local id = ns.FindPlayer(name, guid)
		if not id then return end
		ns.AddJournal(theirs, id, false, true)
		theirs:Show() -- makes it as large as its new text
	end)
end)
