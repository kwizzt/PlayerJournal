-- The page for your own thank-you message, opened from Options. What is sent to whom is
-- decided in Thanks.lua.
local _, ns = ...
local Look = ns.Look
local Color = Look.Color

local WIDTH, GAP = 912, 12 -- of a group, and between two of them
local TOP, ROW = 42, 31    -- where the groups start; the height of a line for some people
local ROOM = 6             -- lines you see without scrolling
local MOST = 10            -- people to try it on

local WAYS = {
	{ key = "whisper", note = "Only they see it, and it reaches them even after they have run off." },
	{ key = "say", note = "Everyone close to you sees it." },
	{ key = "emote", note = "Everyone close to you sees it, with your own name in front." },
}
local RACES = { -- as the game calls them, and in words
	{ "Human", "Human" }, { "Dwarf", "Dwarf" }, { "NightElf", "Night Elf" }, { "Gnome", "Gnome" }, { "Orc", "Orc" },
	{ "Scourge", "Undead" }, { "Tauren", "Tauren" }, { "Troll", "Troll" }, { "Skyborne", "Skyborne" },
}
local GENDERS = { { "female", "Female" }, { "male", "Male" } }

-- For who never was buffed by anyone.
local EXAMPLE = { name = "Anna Lake", class = "PRIEST", raceKey = "Gnome", race = "Gnome", gender = "female" }

local function Classes()
	local out = {}
	for i, class in ipairs(CLASS_SORT_ORDER) do out[i] = { class, LOCALIZED_CLASS_NAMES_MALE[class] } end
	return out
end

-- Who was last to buff or revive you, newest first.
local function Helpers()
	local out = {}
	for _, p in pairs(ns.db.players) do
		if ns.Helped(p) > 0 then out[#out + 1] = p end
	end
	table.sort(out, function(a, b) return a.last > b.last end)
	for i = #out, MOST + 1, -1 do out[i] = nil end
	if not out[1] then out[1] = EXAMPLE end
	return out
end

-- "Female Gnome Priest", with what is known.
local function Describe(p)
	local words = {}
	if p.gender then words[1] = p.gender == "female" and "Female" or "Male" end
	words[#words + 1] = p.race
	words[#words + 1] = p.class and LOCALIZED_CLASS_NAMES_MALE[p.class]
	return #words > 0 and table.concat(words, " ") or "Class, race and gender not known yet"
end

-- Someone a line is for, to test it on: the one on the page, the last to help you, or made up.
local function SomeoneFor(line, person)
	if ns.IsLineFor(line, person) then return person end
	for _, p in ipairs(Helpers()) do
		if ns.IsLineFor(line, p) then return p end
	end
	return EXAMPLE
end

local function TestLine(text, p)
	return ns.TestLine(ns.InChat(ns.FillThankYou(text, p), ns.db.thankYou.how, p.name))
end

local function FitText(from, fitting)
	if not from then return "None of your lines fits, so they get the message for everyone else." end
	return fitting == 1 and "One of your lines fits." or ns.Number(fitting) .. " of your lines fit; the highest is sent."
end

local function BuildMessage(page)
	local group = ns.CreateOptionGroup(page)
	group:SetPoint("TOPLEFT", 0, -TOP)
	group:SetHeight(130)
	group.title = ns.AddText(group, "GameFontNormal", 12, 11)
	group.box = ns.CreateMessageBox(group, 674, function(text)
		ns.db.thankYou.text = text
		page:ShowExample()
	end)
	group.box:SetPoint("TOPLEFT", 17, -34)
	group.name = Look.Button(group, 138, 24, "Add their name", function()
		group.box:SetFocus()
		group.box:Insert("{name}")
	end)
	group.name:SetPoint("TOPRIGHT", -80, -34)
	group.test = ns.CreateTestButton(group, function() return TestLine(ns.db.thankYou.text, page.person) end)
	group.test:SetPoint("TOPRIGHT", -12, -34)
	ns.AddText(group, "GameFontHighlightSmall", 12, 65):SetText(Color(Look.GRAY,
		"{name} becomes their first name. Leave the message empty to send the game's own /thank emote."))
	ns.AddText(group, "GameFontHighlight", 12, 99):SetText("Send it as")
	group.ways = {}
	for i, way in ipairs(WAYS) do
		local b = Look.Button(group, 90, 25, ns.THANK_BY[way.key].label, function()
			ns.db.thankYou.how = way.key
			page:Refresh()
		end)
		b:SetPoint("TOPLEFT", 90 + (i - 1) * 98, -93)
		group.ways[way.key] = b
	end
	group.note = ns.AddText(group, "GameFontHighlightSmall", 396, 100)
	return group
end

-- The menus and the message of one line.
local function BuildLine(page, row)
	local function Menu(x, field, any, choices)
		local menu = ns.CreateDropdown(row, 110, function(root)
			local function Get() return row.data and row.data[field] end
			local function Set(value)
				row.data[field] = value
				ns.SortThankYou()
				page:Refresh()
			end
			ns.AddChoice(root, any, nil, Get, Set)
			for _, choice in ipairs(choices) do ns.AddChoice(root, choice[2], choice[1], Get, Set) end
		end)
		menu:SetPoint("LEFT", x, 0)
		return menu
	end
	row.menus = { Menu(11, "class", "Any class", Classes()), Menu(127, "race", "Any race", RACES), Menu(243, "gender", "Any gender", GENDERS) }
	row.box = ns.CreateMessageBox(row, 422, function(text)
		if not row.data then return end
		row.data.text = text
		page:ShowExample()
	end)
	row.box:SetPoint("LEFT", 366, 0)
	row.test = ns.CreateTestButton(row, function()
		return ns.LineLacks(row.data) or TestLine(row.data.text, SomeoneFor(row.data, page.person))
	end)
	row.test:SetPoint("RIGHT", -43, 0)
	row.remove = Look.Button(row, 24, 24, "x", function()
		tDeleteItem(ns.db.thankYou.lines, row.data)
		page:Refresh()
	end)
	row.remove:SetPoint("RIGHT", -11, 0)
	Look.Tip(row.remove, "Remove this line")
end

local function BuildLines(page)
	local group = ns.CreateOptionGroup(page)
	group:SetPoint("TOPLEFT", page.message, "BOTTOMLEFT", 0, -GAP)
	local switch = ns.CreateSwitch(group, "Different messages by class, race or gender", "Everyone who fits none of them gets the message above.")
	group.switch = switch

	local function Add()
		local lines = ns.db.thankYou.lines
		local line = { text = "" }
		lines[#lines + 1] = line
		page:Refresh()
		group.list:ScrollToElementDataByPredicate(function(data) return data == line end)
	end
	switch:SetScript("OnClick", function()
		local own = ns.db.thankYou
		own.byWho = not own.byWho
		PlaySound(own.byWho and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		if own.byWho and not own.lines[1] then Add() else page:Refresh() end
	end)

	group.list = ns.CreateScrollList(group, ROW, function(row) BuildLine(page, row) end, function(row, line)
		row.box:ClearFocus()
		row.box:SetText(line.text)
		row.box:SetCursorPosition(0)
		for _, menu in ipairs(row.menus) do menu:GenerateMenu() end
		Look.PaintRow(row, nil, nil, line == page.from)
	end)
	group.list:SetPoint("TOPLEFT", 1, -50)
	group.list:SetWidth(WIDTH - 18) -- its bar stands beside it
	group.add = Look.Button(group, 130, 25, "Add a line", Add)
	group.add:SetPoint("BOTTOMLEFT", 12, 12)
	group.rule = Look.Text(group, "GameFontHighlightSmall", true)
	group.rule:SetPoint("LEFT", group.add, "RIGHT", 14, 0)
	group.rule:SetWidth(744)
	group.rule:SetText(Color(Look.GRAY,
		"If several fit someone, the highest one is sent. The list sorts itself: a line that asks for more stands higher, then class before race before gender."))
	return group
end

local function BuildExample(page)
	local group = ns.CreateOptionGroup(page)
	group:SetPoint("TOPLEFT", page.lines, "BOTTOMLEFT", 0, -GAP)
	group:SetHeight(74)
	ns.AddText(group, "GameFontNormal", 12, 11):SetText("How it looks")
	group.when = ns.AddText(group, "GameFontHighlightSmall", 104, 13)
	group.when:SetText(Color(Look.GRAY, "when this person buffs you:"))
	group.who = ns.CreateDropdown(group, 150, function(root)
		for _, p in ipairs(Helpers()) do
			ns.AddChoice(root, p.name, p, function() return page.person end, function(chosen)
				page.person = chosen
				page:ShowExample()
			end)
		end
	end)
	group.who:SetPoint("TOPLEFT", 252, -6)
	group.about = ns.AddText(group, "GameFontHighlightSmall", 414, 13)
	group.text = ns.AddText(group, "GameFontHighlight", 12, 44)
	group.text:SetWidth(WIDTH - 24)
	return group
end

-- `goBack` leaves the page for the options.
function ns.BuildThankYou(page, goBack)
	local title = Look.Text(page, "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", ns.INDENT, -3)
	title:SetText("Your thank-you")
	local about = Look.Text(page, "GameFontHighlightSmall")
	about:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 14, 1)
	about:SetText(Color(Look.GRAY, "What the \"Say thanks\" button sends. The same for all your characters."))
	page.back = Look.Button(page, 150, 25, "Back to Options", goBack)
	page.back:SetPoint("TOPRIGHT")
	page.message = BuildMessage(page)
	page.lines = BuildLines(page)
	page.example = BuildExample(page)

	-- What the person you try it on would get, and which line that is. Runs after every change.
	function page:ShowExample()
		local own, p, example = ns.db.thankYou, self.person, self.example
		if not p then return end -- while the page is first filled
		ns.UpdateThanks()
		local message, from, fitting = ns.ThankYouFor(p)
		self.from = from
		example.text:SetText(ns.InChat(message, own.how, p.name))
		example.about:SetText(Color(Look.GRAY, Describe(p) .. ". " .. FitText(from, fitting)))
		self.lines.list:ForEachFrame(function(row) Look.PaintRow(row, nil, nil, row.data == from) end)
	end

	function page:Refresh()
		local own = ns.db.thankYou
		self.person = self.person or Helpers()[1]
		self.message.title:SetText(own.byWho and "Message for everyone else" or "Message for everyone")
		if self.message.box:GetText() ~= own.text then self.message.box:SetText(own.text) end
		for _, way in ipairs(WAYS) do
			self.message.ways[way.key]:SetOn(own.how == way.key)
			if own.how == way.key then self.message.note:SetText(Color(Look.GRAY, way.note)) end
		end
		local lines, example = self.lines, self.example
		lines.switch.box:SetChecked(own.byWho)
		for _, part in ipairs({ lines.list, lines.add, lines.rule, example.when, example.who, example.about }) do part:SetShown(own.byWho) end
		local height = math.min(#own.lines, ROOM) * ROW
		lines.list:SetHeight(math.max(1, height))
		lines:SetHeight(own.byWho and 50 + height + 50 or 50)
		if own.byWho then
			lines.list:Fill(own.lines, true)
			example.who:GenerateMenu()
		end
		self:ShowExample()
	end
end
