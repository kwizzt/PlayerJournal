-- The page for asking mages for water and food: how much, in which words, and whether the
-- button beside the target shows. What is asked is decided in Ask.lua.
local _, ns = ...
local Look, ui = ns.Look, ns.ui
local Color = Look.Color

local GAP = 12 -- between two groups

local function BuildAmounts(page)
	local group = ns.CreateOptionGroup(page)
	group:SetPoint("TOPLEFT", 0, -42)
	group:SetHeight(112)
	ns.AddText(group, "GameFontNormal", 12, 11):SetText("What you want to have")
	ns.AddText(group, "GameFontHighlight", 12, 43):SetText("Ask for")
	group.modes = {}
	for i, mode in ipairs(ns.ASK_MODES) do
		local b = Look.Button(group, 90, 25, mode.label, function() ns.SetAskMode(mode.key) end)
		b:SetPoint("TOPLEFT", 90 + (i - 1) * 98, -37)
		group.modes[mode.key] = b
	end
	group.boxes = {}
	for i, what in ipairs({ "water", "food" }) do
		local x = i == 1 and 12 or 200
		ns.AddText(group, "GameFontHighlight", x, 79):SetText(ns.Capital(what))
		local box = CreateFrame("EditBox", nil, group, "InputBoxTemplate")
		box:SetSize(50, 24)
		box:SetPoint("TOPLEFT", x + 83, -73)
		box:SetAutoFocus(false)
		box:SetNumeric(true)
		box:SetMaxLetters(3)
		box:SetScript("OnEnterPressed", box.ClearFocus)
		box:HookScript("OnTextChanged", function(self, typed)
			local amount = tonumber(self:GetText()) or 0
			if typed and amount ~= ns.AskAmount(what) then ns.SetAskAmount(what, amount) end
		end)
		box:HookScript("OnEditFocusLost", function() page:Refresh() end)
		group.boxes[what] = box
	end
	ns.AddText(group, "GameFontHighlightSmall", 360, 80):SetText(Color(Look.GRAY,
		"With less than this in your bags, you ask for the rest in full stacks of 20. 0 never asks."))
	return group
end

local function BuildWords(page)
	local group = ns.CreateOptionGroup(page)
	group:SetPoint("TOPLEFT", page.amounts, "BOTTOMLEFT", 0, -GAP)
	group:SetHeight(92)
	ns.AddText(group, "GameFontNormal", 12, 11):SetText("What you whisper")
	group.box = ns.CreateMessageBox(group, 596, function(text)
		ns.db.askText = text ~= ns.ASK_TEXT and text or ""
		ns.AskChanged()
	end)
	group.box:SetPoint("TOPLEFT", 17, -34)
	group.box:HookScript("OnEditFocusLost", function() page:Refresh() end)
	for i, add in ipairs({ { "Add the amounts", "{what}" }, { "Add their name", "{name}" } }) do
		local b = Look.Button(group, 138, 24, add[1], function()
			group.box:SetFocus()
			group.box:Insert(add[2])
		end)
		b:SetPoint("TOPRIGHT", -12 - (i - 1) * 146, -34)
	end
	ns.AddText(group, "GameFontHighlightSmall", 12, 66):SetText(Color(Look.GRAY,
		"{name} becomes their first name, {what} what you are short of, such as \"40 water and 20 food\". Clear it for the usual words."))
	return group
end

local function BuildExample(page)
	local group = ns.CreateOptionGroup(page)
	group:SetPoint("TOPLEFT", page.words, "BOTTOMLEFT", 0, -GAP)
	group:SetHeight(74)
	ns.AddText(group, "GameFontNormal", 12, 11):SetText("How it looks")
	group.about = ns.AddText(group, "GameFontHighlightSmall", 104, 13)
	group.text = ns.AddText(group, "GameFontHighlight", 12, 44)
	group.text:SetWidth(888)
	return group
end

local function BuildSwitch(page)
	local group = ns.CreateOptionGroup(page)
	group:SetPoint("TOPLEFT", page.example, "BOTTOMLEFT", 0, -GAP)
	group:SetHeight(50)
	local switch = ns.CreateSwitch(group, "A button beside a mage you target",
		"Shows when your bags are short of what you ask for. Without it: right-click a mage, /pj water, or a key you choose.")
	switch:SetScript("OnClick", function()
		local settings = ns.db.settings
		settings.askButton = not settings.askButton
		PlaySound(settings.askButton and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		ns.AskChanged()
	end)
	group.switch = switch
	group.reset = Look.Button(switch, 170, 24, "Put it back beside the target", ns.ResetAskPlace)
	group.reset:SetPoint("RIGHT", -11, 0)
	return group
end

-- `showOptions` goes back to the options, `goBack` leaves them for the tab they were opened from.
function ns.BuildAskPage(page, showOptions, goBack)
	local title = Look.Text(page, "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", ns.INDENT, -3)
	title:SetText("Asking for water and food")
	local about = Look.Text(page, "GameFontHighlightSmall")
	about:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 14, 1)
	about:SetText(Color(Look.GRAY, "Each of your characters has its own choice and amounts. The rest is the same for all."))
	page.back = Look.Button(page, 150, 25, "", function()
		if page.direct then goBack() else showOptions() end
	end)
	page.back:SetPoint("TOPRIGHT")
	page.amounts = BuildAmounts(page)
	page.words = BuildWords(page)
	page.example = BuildExample(page)
	page.button = BuildSwitch(page)

	function page:ShowExample()
		local mage = ns.AskExample()
		local message, have, enough = ns.AskPreview(mage)
		self.example.text:SetText(message and Color(ns.THANK_BY.whisper.color, "To [" .. mage.name .. "]: " .. message)
			or Color(Look.GRAY, "Nothing is asked for, because the amount is 0."))
		self.example.about:SetText(Color(Look.GRAY, have .. (enough and message and ", which is enough. This asks for the full amount." or ".")))
	end

	function page:Refresh()
		self.back.text:SetText(self.direct and "Back to the journal" or "Back to Options")
		for key, b in pairs(self.amounts.modes) do b:SetOn(ns.AskMode() == key) end
		for what, box in pairs(self.amounts.boxes) do
			-- While you type, an empty box stays empty.
			if not box:HasFocus() then box:SetText(tostring(ns.AskAmount(what))) end
		end
		local own, words = ns.db.askText, self.words.box
		local shown = own ~= "" and own or words:HasFocus() and "" or ns.ASK_TEXT
		if words:GetText() ~= shown then words:SetText(shown) end
		self.button.switch.box:SetChecked(ns.db.settings.askButton)
		self.button.reset:SetShown(ns.db.askPlace ~= nil)
		self:ShowExample()
	end
end

-- From outside the options, so that is where its button goes back to.
function ns.OpenAskPage()
	ns.OpenOptions()
	ui.options:ShowPart(ui.options.ask)
	ui.options.ask.direct = true
	ui.options.ask:Refresh()
end
