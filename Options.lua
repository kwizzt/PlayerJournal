-- The page behind the gear in the title bar: every option, in groups by what it is for.
local _, ns = ...
local Look, ui = ns.Look, ns.ui
local Color = Look.Color

local WIDTH, GAP = 450, 12 -- of a group, and between two of them
local TOP = 42 -- where the groups start, below the heading
local HEAD = 32 -- the height of a group's title
local PAD = 6 -- above and below the text of a row
local ROOM = 515 -- the height there is for the groups
local INDENT = 26 -- of an option that only matters with the one above it

-- `needs` is the option that this one does nothing without; `off` replaces its `text`
-- while that one is off. `set` turns it on or off where more has to happen. `button` is for
-- what else there is to choose; `open` shows that. `layouts` is the key of a second
-- setting, for which of two layouts is used. The options of a group with `beside` stand
-- next to each other.
local NO_WORDS = "Needs \"What people say\", which is off."
local SAVED = {
	title = "Who gets a profile, and what is saved", choices = true,
	{ key = "talk", who = true, label = "Strangers who talk near you", text = "Anyone you see say, yell or emote something." },
	{ key = "targets", who = true, label = "Strangers you target", text = "They get a profile as soon as you target them." },
	{ key = "nearby", who = true, label = "Everyone nearby", text = "Also anyone you point at or see a nameplate of. In a city that is a lot of people." },
	{ key = "words", who = true, label = "What people say", text = "New whispers, chat, emotes and mail, and your own." },
	{ key = "general", needs = "words", label = "General chat", text = "Also LocalDefense and custom channels. Only from people with a profile.", off = NO_WORDS },
	{ key = "guild", needs = "words", label = "Guild chat", text = "Also officer chat. Only from people with a profile.", off = NO_WORDS },
	{ key = "lootAll", label = "Grey and white loot", text = "From your group, dungeon or raid. Green and better items are saved either way." },
	{ key = "buffs", label = "Buffs and revives", text = "Revives and long buffs with people outside your group. They get a profile." },
	{ key = "paths", label = "Where you go",
		text = "Your path and your group's in the open world. The Journey tab plays it back." },
}
local SHOWN = {
	title = "What you see about people",
	{ key = "hover", label = "Your history when you point at someone", text = "In the tooltip of a player, and of a name in chat.",
		layouts = "roomyHover" },
	{ key = "chatIcon", label = "A journal icon in chat", text = "Before the names of people you have a history with." },
	{ key = "finder", label = "People you know in the group finder", text = "An icon before their groups, and your history when you point at one." },
	{ key = "autoTag", label = "Automatic tags",
		text = "Your friends become Friend, and players on the Spy addon's list Kill on Sight, which also sets off the group warning." },
}
local TOLD = {
	title = "Messages and pop-ups",
	{ key = "warn", label = "Warning about people in your group", text = "A pop-up and a line in chat for anyone tagged Avoid or Kill on Sight." },
	{ key = "warnSound", needs = "warn", label = "With a sound", text = "Played once, when the pop-up appears.", off = "Only plays with the warning, which is off." },
	{ key = "notices", label = "When you meet someone again", text = "A line in chat when they join your group or whisper you." },
	{ key = "hello", label = "Hello lines for your guild", text = "A line in chat when someone you know joins, or a friend or favorite logs in. At most one a day for each person." },
	{ key = "recap", label = "Pop-up after a run", text = "Offers to show who was there in a dungeon, raid or PvP match." },
	{ key = "thanks", label = "Offer to say thanks", text = "A pop-up with a button that thanks a mage for water or food, or a stranger who revives you or gives you a long buff. Strangers get a profile.",
		button = "Your message", open = function() ui.options:ShowPart(ui.options.thankYou) end },
}
local ITSELF = {
	title = "The journal itself", beside = true,
	{ key = "minimapButton", label = "Minimap button", text = "Opens and closes the journal.",
		set = function()
			ns.db.settings.minimapButton = not ns.db.settings.minimapButton
			ns.ShowMinimapButton()
		end },
	{ key = "debug", label = "Debug panel", text = "For finding bugs. Off deletes its log.",
		set = function() ns.SwitchDebug() end },
}

local LAYOUTS = {
	{ value = true, label = "Roomy", tip = "In groups with space between them. Of a place you see only the zone." },
	{ value = false, label = "Compact", tip = "Close together, with the full name of a place." },
}

local function CreateRow(group, option, width)
	local settings = ns.db.settings
	local row = CreateFrame("Button", nil, group)
	Look.Highlight(row, 0.06)
	local left = option.needs and INDENT or 0
	-- The whole row takes the click; the box only shows the state.
	row.box = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.box:SetSize(26, 26)
	row.box:SetPoint("TOPLEFT", 6 + left, 1)
	row.box:EnableMouse(false)
	row.label = Look.Text(row, "GameFontHighlight", true)
	row.label:SetPoint("TOPLEFT", 38 + left, -PAD)
	-- Up to the buttons at the right, if there are any.
	row.label:SetWidth(width - 50 - left - (option.button and 116 or option.layouts and #LAYOUTS * 66 or 0))
	if option.button then
		row.button = Look.Button(row, 110, 19, option.button, option.open)
		row.button:SetPoint("TOPRIGHT", -12, 0)
	end
	row.layouts = {}
	for i, layout in ipairs(option.layouts and LAYOUTS or {}) do
		local b = Look.Button(row, 62, 19, layout.label, function()
			settings[option.layouts] = layout.value
			row:Refresh()
		end)
		b:SetPoint("TOPRIGHT", -12 - (#LAYOUTS - i) * 66, -3)
		Look.Tip(b, layout.tip)
		row.layouts[layout.value] = b
	end
	row.text = Look.Text(row, "GameFontHighlightSmall", true)
	row.text:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -4)
	row.text:SetWidth(width - 50 - left)
	row.text:SetSpacing(2)

	function row:Refresh()
		local usable = not option.needs or settings[option.needs]
		for value, b in pairs(self.layouts) do b:SetOn(settings[option.layouts] == value) end
		self.box:SetChecked(settings[option.key])
		self.box:SetEnabled(usable)
		self:SetEnabled(usable)
		self.label:SetText(usable and option.label or Color("8f887a", option.label))
		self.text:SetText(Color(usable and Look.GRAY or "8f887a", not usable and option.off or option.text))
	end

	row:SetScript("OnClick", function()
		if option.set then option.set() else settings[option.key] = not settings[option.key] end
		PlaySound(settings[option.key] and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		if option.who then ns.Chosen() end
		ui.options:Refresh()
	end)
	return row
end

local function CreateGroup(page, holder, options)
	local group = CreateFrame("Frame", nil, holder)
	group:SetWidth(WIDTH)
	Look.Fill(group, "000000", 0.25)
	Look.Border(group, 0, 1):Paint("6d6554")
	local title = Look.Text(group, "GameFontNormal")
	title:SetPoint("TOPLEFT", 12, -11)
	title:SetText(options.title)
	local note
	if options.choices then
		page.choices = {}
		for i, choice in ipairs(ns.CHOICES) do
			local b = Look.Button(group, (WIDTH - 32) / 2, 25, choice.label, function()
				ns.SetChoice(choice.key)
				ns.Chosen()
				page:Refresh()
			end)
			b:SetPoint("TOPLEFT", 12 + (i - 1) * ((WIDTH - 32) / 2 + 8), -HEAD)
			page.choices[choice.key] = b
		end
		note = Look.Text(group, "GameFontHighlightSmall", true)
		note:SetPoint("TOPLEFT", 12, -HEAD - 32)
		note:SetWidth(WIDTH - 24)
		note:SetSpacing(2)
		page.note = note
	end
	local width = options.beside and WIDTH / #options or WIDTH
	for _, option in ipairs(options) do page.rows[option.key] = CreateRow(group, option, width) end

	-- Places the rows below each other, by how many lines their text takes.
	function group:Place()
		local y = HEAD + (note and 32 + math.ceil(note:GetStringHeight()) + 8 or 0)
		local tallest = 0
		for i, option in ipairs(options) do
			local row = page.rows[option.key]
			local height = PAD + math.ceil(row.label:GetStringHeight()) + 4 + math.ceil(row.text:GetStringHeight()) + PAD
			row:SetPoint("TOPLEFT", 1 + (options.beside and (i - 1) * width or 0), -y)
			row:SetSize(width - 2, height)
			if options.beside then tallest = math.max(tallest, height) else y = y + height end
		end
		y = y + tallest
		self:SetHeight(y + 5)
		return y + 5
	end
	return group
end

-- Once more when the game has drawn the page, and when its window or UI scale changes.
local FitSoon = ns.Throttle(0, function()
	if ui.options and ui.options.main:IsVisible() then ui.options:Fit() end
end)
ns.On("UI_SCALE_CHANGED", FitSoon)
ns.On("DISPLAY_SIZE_CHANGED", FitSoon)

-- `goBack` leaves the page for the tab it was opened from.
function ns.BuildOptions(page, goBack)
	ui.options, page.rows = page, {}
	-- The options themselves, and two pages that take their place: your thank-you message,
	-- and asking for water and food.
	local parts = {}
	for i, name in ipairs({ "main", "thankYou", "ask" }) do
		parts[i] = CreateFrame("Frame", nil, page)
		parts[i]:SetAllPoints()
		page[name] = parts[i]
	end
	local main = page.main
	function page:ShowPart(shown)
		for _, part in ipairs(parts) do part:SetShown(part == shown) end
		page.thankYou.person = nil -- starts with the newest
		if shown ~= main then shown:Refresh() end
	end
	local function ShowMain() page:ShowPart(main) end
	ns.BuildThankYou(page.thankYou, ShowMain)
	ns.BuildAskPage(page.ask, goBack)
	ShowMain()
	page:HookScript("OnHide", ShowMain)
	local title = Look.Text(main, "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", ns.INDENT, -3)
	title:SetText("Options")
	local about = Look.Text(main, "GameFontHighlightSmall")
	about:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 14, 1)
	about:SetText(Color(Look.GRAY, "The same for all your characters. Turning an option off deletes nothing saved about people."))
	page.back = Look.Button(main, 150, 25, "", goBack)
	page.back:SetPoint("TOPRIGHT")
	page.backup = Look.Button(main, 150, 25, "Back up or import", ns.ShowBackup)
	page.backup:SetPoint("RIGHT", page.back, "LEFT", -8, 0)

	local holder = CreateFrame("Frame", nil, main)
	holder:SetPoint("TOPLEFT", 0, -TOP)
	holder:SetSize(2 * WIDTH + GAP, ROOM)
	local groups = {}
	for i, options in ipairs({ SAVED, ITSELF, SHOWN, TOLD }) do groups[i] = CreateGroup(page, holder, options) end
	local saved, itself, shown, told = groups[1], groups[2], groups[3], groups[4]
	saved:SetPoint("TOPLEFT")
	itself:SetPoint("TOPLEFT", saved, "BOTTOMLEFT", 0, -GAP)
	shown:SetPoint("TOPLEFT", WIDTH + GAP, 0)
	told:SetPoint("TOPLEFT", shown, "BOTTOMLEFT", 0, -GAP)

	-- With a wide font the texts take more lines; then everything gets a little smaller.
	-- Letters are drawn in whole pixels, so at another size a text can break into more
	-- lines: the rows are placed again at each size, until they fit at the one they have.
	function page:Fit()
		local scale, room = 1, 1
		repeat
			scale = room
			holder:SetScale(scale)
			local tallest = GAP + math.max(saved:Place() + itself:Place(), shown:Place() + told:Place())
			room = math.min(1, ROOM / tallest)
		until room >= scale
	end

	function page:Refresh()
		for key, b in pairs(self.choices) do b:SetOn(ns.Choice() == key) end
		self.note:SetText(Color(Look.TEXT, ns.ChoiceNote()))
		for _, row in pairs(self.rows) do row:Refresh() end
		self:Fit()
		FitSoon()
	end
end
