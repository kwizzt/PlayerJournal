-- The page behind the gear in the title bar: every option, in groups by what it is for.
local _, ns = ...
local Look, ui = ns.Look, ns.ui
local Color = Look.Color

local WIDTH, GAP = 450, 12 -- of a group, and between two of them
local TOP = 42 -- where the groups start, below the heading
local HEAD = 32 -- the height of a group's title
local PAD = 7 -- above and below the text of a row
local INDENT = 26 -- of an option that only matters with the one above it

-- `needs` is the option that this one does nothing without; `off` replaces its `text`
-- while that one is off. `set` turns it on or off where more has to happen.
local SAVED = {
	title = "What gets saved",
	{ key = "targets", label = "Strangers you target", text = "They get a profile as soon as you target them." },
	{ key = "nearby", label = "Everyone nearby",
		text = "Every player you point at or whose nameplate appears gets a profile. A busy city fills your journal with people you never dealt with." },
	{ key = "general", label = "General chat", text = "Also LocalDefense, community and custom channels. Only from people already in your journal." },
	{ key = "guild", label = "Guild chat", text = "Only from people already in your journal." },
	{ key = "lootAll", label = "Grey and white loot", text = "What you and your group pick up. Green and better is always saved." },
	{ key = "buffs", label = "Buffs and revives", text = "Between you and people outside your group, and whether yours were answered." },
	{ key = "paths", label = "Where you go",
		text = "Your path and those of your party or raid, in the open world. The Journey tab plays them back. An hour takes about 2 KB, or 56 KB with 40 people." },
}
local SHOWN = {
	title = "What you see about people",
	{ key = "hover", label = "Your history when you point at someone", text = "In the tooltip of a player, and of a name in chat." },
	{ key = "chatIcon", label = "A journal icon in chat", text = "Before the names of people you have a history with." },
	{ key = "finder", label = "People you know in the group finder", text = "An icon before their groups, and your history when you point at one." },
	{ key = "autoTag", label = "Automatic tags",
		text = "Friend from your friends lists, Kill on Sight from the Spy addon. The group warning goes by these too." },
}
local TOLD = {
	title = "Messages and pop-ups",
	{ key = "warn", label = "Warning about people in your group", text = "A box and a line in chat when someone tagged Avoid or Kill on Sight is with you." },
	{ key = "warnSound", needs = "warn", label = "With a sound", text = "Played once, when the box appears.", off = "Only plays with the warning, which is off." },
	{ key = "notices", label = "When you meet someone again", text = "A line in chat when they join your group or whisper you." },
	{ key = "recap", label = "Who was there, after a run", text = "A small box after a dungeon, raid or battleground. It goes away after a minute." },
	{ key = "thanks", label = "Say thanks", text = "A small box when a stranger buffs or revives you. Its button makes you /thank them." },
}
local BUGS = {
	title = "For finding bugs in Player Journal", quiet = true,
	{ key = "debug", label = "Debug panel", text = "You don't need this to play. It opens a window with a log and a report to copy. Turning it off deletes the log.",
		set = function() ns.SwitchDebug() end },
}

local function CreateRow(group, option)
	local settings = ns.db.settings
	local row = CreateFrame("Button", nil, group)
	Look.Highlight(row, 0.06)
	local left = option.needs and INDENT or 0
	-- The whole row takes the click; the box only shows the state.
	row.box = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.box:SetSize(26, 26)
	row.box:SetPoint("TOPLEFT", 6 + left, -1)
	row.box:EnableMouse(false)
	row.label = Look.Text(row, "GameFontHighlight")
	row.label:SetPoint("TOPLEFT", 38 + left, -PAD)
	row.text = Look.Text(row, "GameFontHighlightSmall", true)
	row.text:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -4)
	row.text:SetWidth(WIDTH - 50 - left)
	row.text:SetSpacing(2)

	function row:Refresh()
		local usable = not option.needs or settings[option.needs]
		self.box:SetChecked(settings[option.key])
		self.box:SetEnabled(usable)
		self:SetEnabled(usable)
		self.label:SetText(usable and option.label or Color("8f887a", option.label))
		self.text:SetText(Color(usable and Look.GRAY or "8f887a", not usable and option.off or option.text))
	end

	row:SetScript("OnClick", function()
		if option.set then option.set() else settings[option.key] = not settings[option.key] end
		PlaySound(settings[option.key] and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		ui.options:Refresh()
	end)
	return row
end

local function CreateGroup(page, options)
	local group = CreateFrame("Frame", nil, page)
	group:SetWidth(WIDTH)
	Look.Fill(group, "000000", 0.25)
	Look.Border(group, 0, 1):Paint("6d6554")
	local title = Look.Text(group, "GameFontNormal")
	title:SetPoint("TOPLEFT", 12, -11)
	title:SetText(options.quiet and Color(Look.GRAY, options.title) or options.title)
	for _, option in ipairs(options) do page.rows[option.key] = CreateRow(group, option) end

	-- Places the rows below each other, by how many lines their text takes.
	function group:Place()
		local y = HEAD
		for _, option in ipairs(options) do
			local row = page.rows[option.key]
			local height = PAD + math.ceil(row.label:GetStringHeight()) + 4 + math.ceil(row.text:GetStringHeight()) + PAD
			row:SetPoint("TOPLEFT", 1, -y)
			row:SetPoint("TOPRIGHT", -1, -y)
			row:SetHeight(height)
			y = y + height
		end
		self:SetHeight(y + 5)
	end
	return group
end

-- `goBack` leaves the page for the tab it was opened from.
function ns.BuildOptions(page, goBack)
	ui.options, page.rows = page, {}
	local title = Look.Text(page, "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", ns.INDENT, -3)
	title:SetText("Options")
	local about = Look.Text(page, "GameFontHighlightSmall")
	about:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 14, 1)
	about:SetText(Color(Look.GRAY, "The same for all your characters. Turning something off keeps the people and messages you have."))
	page.back = Look.Button(page, 150, 25, "", goBack)
	page.back:SetPoint("TOPRIGHT")

	local groups = {}
	for i, options in ipairs({ SAVED, BUGS, SHOWN, TOLD }) do groups[i] = CreateGroup(page, options) end
	local saved, bugs, shown, told = groups[1], groups[2], groups[3], groups[4]
	saved:SetPoint("TOPLEFT", 0, -TOP)
	bugs:SetPoint("TOPLEFT", saved, "BOTTOMLEFT", 0, -GAP)
	shown:SetPoint("TOPLEFT", WIDTH + GAP, -TOP)
	told:SetPoint("TOPLEFT", shown, "BOTTOMLEFT", 0, -GAP)

	function page:Refresh()
		for _, row in pairs(self.rows) do row:Refresh() end
		for _, group in ipairs(groups) do group:Place() end
	end
end
