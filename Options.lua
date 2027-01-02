-- The page behind the gear in the title bar: its sections at the left, and the options of
-- the one that is open.
local _, ns = ...
local Look, ui = ns.Look, ns.ui
local Color = Look.Color

local TOP, HEIGHT = 42, 515      -- where the list and the section start, and how high they are
local LIST, GAP = 170, 12        -- the width of the list, and the space beside it
local WIDTH = 912 - LIST - GAP   -- of a section
local ENTRY = 40                 -- the height of a name in the list
local EDGE = 16                  -- left and right of what is in a section
local PAD = 9                    -- above and below the text of a row
local TEXT = EDGE + 30           -- where the text beside a box starts
local INDENT = 28                -- of an option that only matters with the one above it
local DIM = "8f887a"

-- What is in a section, from top to bottom. An option has a `key` in the settings. `needs` is
-- the option that it does nothing without; `off` replaces its `text` while that one is off.
-- `set` turns it on or off where more has to happen. `button` is for what else there is to
-- choose, and `open` does that; `now` returns what is chosen, or nil when there is no need for
-- the button.
local NO_WORDS = "Needs \"What people say\", which is off."
local RULE = { kind = "rule" }
local SECTIONS = {
	{
		name = "Profiles", title = "Who gets a profile",
		{ kind = "choices" },
		{ kind = "heading", text = "Or pick the strangers yourself" },
		{ key = "talk", who = true, label = "Strangers who talk near you", text = "Anyone you see say, yell or emote something." },
		{ key = "targets", who = true, label = "Strangers you target", text = "They get a profile as soon as you target them." },
		{ key = "nearby", who = true, label = "Everyone nearby", text = "Also anyone you point at or see a nameplate of. In a city that is a lot of people." },
	},
	{
		name = "Saving", title = "What is saved",
		{ key = "words", who = true, label = "What people say", text = "New whispers, chat, emotes and mail, and your own." },
		{ key = "general", needs = "words", label = "General chat", text = "Also LocalDefense and custom channels. Only from people with a profile.", off = NO_WORDS },
		{ key = "guild", needs = "words", label = "Guild chat", text = "Also officer chat. Only from people with a profile.", off = NO_WORDS },
		RULE,
		{ key = "buffs", label = "Buffs and revives", text = "Revives and long buffs with people outside your group. They get a profile." },
		{ key = "lootAll", label = "Grey and white loot", text = "From your group, dungeon or raid. Green and better items are saved either way." },
		{ key = "paths", label = "Where you go", text = "Your path and your group's in the open world. The Journey tab plays it back." },
	},
	{
		name = "Display", title = "What you see about people",
		{ key = "hover", label = "Your history when you point at someone", text = "In the tooltip of a player, and of a name in chat." },
		{ kind = "layouts" },
		RULE,
		{ key = "chatIcon", label = "A journal icon in chat", text = "Before the names of people you have a history with." },
		{ key = "finder", label = "People you know in the group finder", text = "An icon before their groups, and your history when you point at one." },
		{ key = "autoTag", label = "Automatic tags",
			text = "Your friends become Friend, and players on the Spy addon's list Kill on Sight, which also sets off the group warning." },
	},
	{
		name = "Alerts", title = "Messages and pop-ups",
		{ key = "warn", label = "Warning about people in your group", text = "A pop-up and a line in chat for anyone tagged Avoid or Kill on Sight." },
		{ key = "warnSound", needs = "warn", label = "With a sound", text = "Played once, when the pop-up appears.", off = "Only plays with the warning, which is off." },
		RULE,
		{ key = "notices", label = "When you meet someone again", text = "A line in chat when they join your group or whisper you." },
		{ key = "hello", label = "Hello lines for your guild", text = "A line in chat when someone you know joins, or a friend or favorite logs in. At most one a day for each person." },
		{ key = "recap", label = "Pop-up after a run", text = "Offers to show who was there in a dungeon, raid or PvP match." },
		{ key = "thanks", label = "Offer to say thanks", text = "A pop-up with a button that thanks a mage for water or food, or a stranger who revives you or gives you a long buff. Strangers get a profile.",
			now = function() return ns.ThankYouText() end,
			button = "Your message", open = function() ui.options:ShowPart(ui.options.thankYou) end },
	},
	{
		name = "Mages", title = "Water and food from mages",
		{ key = "askButton", label = "A button beside a mage you target", text = "Shows when your bags are short of what you ask for. Without it: right-click a mage, /pj water, or a key you choose.",
			now = function() return ns.db.askPlace and "You moved the button." end,
			button = "Put it back beside the target", open = function() ns.ResetAskPlace() end,
			set = function()
				ns.db.settings.askButton = not ns.db.settings.askButton
				ns.AskChanged()
			end },
		RULE,
		{ kind = "askAmounts" },
		RULE,
		{ kind = "askWords" },
		RULE,
		{ kind = "askExample" },
	},
	{
		name = "Journal", title = "The journal itself",
		{ key = "minimapButton", label = "Minimap button", text = "Opens and closes the journal.",
			set = function()
				ns.db.settings.minimapButton = not ns.db.settings.minimapButton
				ns.ShowMinimapButton()
			end },
		RULE,
		{ kind = "backup" },
		RULE,
		{ key = "debug", label = "Debug panel", text = "For finding bugs. Off deletes its log.",
			set = function() ns.SwitchDebug() end },
	},
}

-- The parts of a section ------------------------------------------------------------

-- Each of these makes one. Its Place() lays it out and returns its height, and Refresh(),
-- if it has one, shows what is set.

-- A bit larger than the game's normal text.
local function Enlarge(text)
	local file, size, flags = GameFontHighlight:GetFont()
	text:SetFont(file, size + 2, flags)
	return text
end

local function CreateLabel(row, x, width)
	local label = Enlarge(Look.Text(row, "GameFontHighlight", true))
	label:SetPoint("TOPLEFT", x, -PAD)
	label:SetWidth(width)
	local text = Look.Text(row, "GameFontHighlight", true)
	text:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -3)
	text:SetWidth(width)
	text:SetSpacing(2)
	return label, text
end

local function LabelHeight(row)
	return PAD + math.ceil(row.label:GetStringHeight()) + 3 + math.ceil(row.text:GetStringHeight()) + PAD
end

local function CreateRow(page, body, option)
	local settings = ns.db.settings
	local row = CreateFrame("Button", nil, body)
	Look.Highlight(row, 0.06)
	local x = TEXT + (option.needs and INDENT or 0)
	-- The whole row takes the click; the box only shows the state.
	row.box = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.box:SetSize(26, 26) -- with an empty edge of 5
	row.box:SetPoint("TOPLEFT", x - 35, 5 - PAD)
	row.box:EnableMouse(false)
	row.label, row.text = CreateLabel(row, x, WIDTH - x - EDGE)
	if option.button then
		row.button = Look.Button(row, 180, 25, option.button, option.open)
		row.button:SetPoint("TOPRIGHT", row.text, "BOTTOMRIGHT", 0, -9)
		row.now = Look.Text(row, "GameFontHighlight")
		row.now:SetPoint("TOPLEFT", row.text, "BOTTOMLEFT", 0, -15)
		row.now:SetWidth(WIDTH - x - EDGE - 192)
	end

	function row:Refresh()
		local usable = not option.needs or settings[option.needs]
		self.box:SetChecked(settings[option.key])
		self.box:SetEnabled(usable)
		self:SetEnabled(usable)
		self.label:SetText(usable and option.label or Color(DIM, option.label))
		self.text:SetText(Color(usable and Look.GRAY or DIM, not usable and option.off or option.text))
		if self.button then
			local now = option.now()
			self.button:SetShown(now ~= nil)
			self.now:SetText(now and Color(Look.TEXT, now) or "")
		end
	end
	function row:Place() return LabelHeight(self) + (self.button and self.button:IsShown() and 34 or 0) end

	row:SetScript("OnClick", function()
		if option.set then option.set() else settings[option.key] = not settings[option.key] end
		PlaySound(settings[option.key] and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		if option.who then ns.Chosen() end
		page:Refresh()
	end)
	page.rows[option.key] = row
	return row
end

-- Two cards next to each other, of which one is chosen. `choices` have a `value` and a `label`,
-- `fill(card, choice)` adds the rest and returns what gives its height. Returns the cards by value.
local function CreateCards(body, left, choices, choose, chosen, fill)
	local row, cards, heights = CreateFrame("Frame", nil, body), {}, {}
	local width = (WIDTH - left - EDGE - 10) / 2
	for i, choice in ipairs(choices) do
		local card = ns.CreateCard(row, width, 1, choice.label, function() choose(choice.value) end)
		Enlarge(card.label)
		card:SetPoint("TOPLEFT", left + (i - 1) * (width + 10), -4)
		cards[choice.value], heights[card] = card, fill(card, choice, width)
	end
	function row:Refresh()
		for value, card in pairs(cards) do card:SetPicked(value == chosen()) end
	end
	function row:Place()
		local tallest = 0
		for _, height in pairs(heights) do tallest = math.max(tallest, height()) end
		for _, card in pairs(cards) do card:SetHeight(tallest) end
		return tallest + 8 -- with 4 above and below
	end
	return row, cards
end

local KINDS = {}

-- Who gets a profile.
function KINDS.choices(page, body)
	local choices = {}
	for i, choice in ipairs(ns.CHOICES) do choices[i] = { value = choice.key, label = choice.label, note = choice.note } end
	local row
	row, page.choices = CreateCards(body, EDGE, choices, function(key)
		ns.SetChoice(key)
		ns.Chosen()
		page:Refresh()
	end, ns.Choice, function(card, choice, width)
		local text = Look.Text(card, "GameFontHighlight", true)
		text:SetPoint("TOPLEFT", 12, -33)
		text:SetWidth(width - 24)
		text:SetSpacing(2)
		text:SetText(Color(Look.TEXT, choice.note))
		return function() return 33 + math.ceil(text:GetStringHeight()) + 12 end
	end)
	return row
end

-- The two layouts of the hover info.
function KINDS.layouts(page, body)
	local settings = ns.db.settings
	local choices = { { value = true, label = "Roomy" }, { value = false, label = "Compact" } }
	local row
	row, page.layouts = CreateCards(body, TEXT, choices, function(roomy)
		settings.roomyHover = roomy
		page:Refresh()
	end, function() return settings.roomyHover end, function(card, choice, width)
		local example = ns.CreateHoverExample(card, width - 16, choice.value)
		example:SetPoint("TOPLEFT", 8, -32)
		example:SetPoint("BOTTOMRIGHT", -8, 8)
		return function() return 32 + example:Place() + 8 end
	end)
	return row
end

function KINDS.heading(_, body, item)
	local row = CreateFrame("Frame", nil, body)
	ns.AddText(row, "GameFontNormal", EDGE, 20):SetText(item.text)
	function row:Place() return 38 end
	return row
end

function KINDS.rule(_, body)
	local row = CreateFrame("Frame", nil, body)
	local line = row:CreateTexture(nil, "ARTWORK")
	line:SetPoint("LEFT", EDGE, 0)
	line:SetPoint("RIGHT", -EDGE, 0)
	line:SetHeight(1)
	Look.Paint(line, "39342a")
	function row:Place() return 15 end
	return row
end

function KINDS.backup(page, body)
	local row = CreateFrame("Frame", nil, body)
	row.label, row.text = CreateLabel(row, EDGE, WIDTH - 2 * EDGE - 162)
	row.label:SetText("Your saved journal")
	row.text:SetText(Color(Look.GRAY, "Copy it out to keep it safe, or bring one back."))
	page.backup = Look.Button(row, 150, 25, "Back up or import", ns.ShowBackup)
	page.backup:SetPoint("RIGHT", -EDGE, 0)
	row.Place = LabelHeight
	return row
end

-- Asking mages for water and food, see AskOptions.lua. `page.ask` has the parts.
for kind, create in pairs({ askAmounts = ns.CreateAskAmounts, askWords = ns.CreateAskWords, askExample = ns.CreateAskExample }) do
	KINDS[kind] = function(page, body)
		page.ask[kind] = create(page, body, WIDTH)
		return page.ask[kind]
	end
end

-- The page ---------------------------------------------------------------------------

local function CreateSection(page, pane, section)
	local body = CreateFrame("Frame", nil, pane)
	body:SetPoint("TOPLEFT")
	body:SetSize(WIDTH, HEIGHT)
	ns.AddText(body, "GameFontNormalLarge", EDGE, 14):SetText(section.title)
	local parts = {}
	for i, item in ipairs(section) do
		parts[i] = item.key and CreateRow(page, body, item) or KINDS[item.kind](page, body, item)
	end

	function body:Refresh()
		for _, part in ipairs(parts) do
			if part.Refresh then part:Refresh() end
		end
	end

	-- With a wide font the texts take more lines; then everything gets a little smaller.
	-- Letters are drawn in whole pixels, so at another size a text can break into more
	-- lines: the parts are placed again at each size, until they fit at the one they have.
	function body:Fit()
		local scale, room = 1, 1
		repeat
			scale = room
			self:SetScale(scale)
			local y = 38
			for _, part in ipairs(parts) do
				local height = part:Place()
				part:SetPoint("TOPLEFT", 1, -y)
				part:SetSize(WIDTH - 2, height)
				y = y + height
			end
			self.used = y + 4
			room = math.min(1, HEIGHT / self.used)
		until room >= scale
	end
	return body
end

-- A name in the list at the left.
local function CreateEntry(page, list, i, section)
	local entry = CreateFrame("Button", nil, list)
	entry:SetPoint("TOPLEFT", 1, -1 - (i - 1) * ENTRY)
	entry:SetSize(LIST - 2, ENTRY)
	entry.fill = Look.Fill(entry)
	Look.Highlight(entry, 0.06)
	Look.Paint(Look.BottomLine(entry, 1), "39342a")
	entry.text = Enlarge(Look.Text(entry, "GameFontHighlight"))
	entry.text:SetPoint("LEFT", 14, 0)
	function entry:SetOpen(open)
		Look.PaintRow(self, nil, nil, open)
		self.text:SetText(open and Color(Look.GOLD, section.name) or section.name)
	end
	entry:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
		page:ShowSection(section.name)
	end)
	return entry
end

-- Once more when the game has drawn the page, and when its window or UI scale changes.
local FitSoon = ns.Throttle(0, function()
	if ui.options and ui.options.main:IsVisible() then ui.options:Fit() end
end)
ns.On("UI_SCALE_CHANGED", FitSoon)
ns.On("DISPLAY_SIZE_CHANGED", FitSoon)

-- `goBack` leaves the page for the tab it was opened from.
function ns.BuildOptions(page, goBack)
	ui.options, page.rows, page.ask = page, {}, {}
	-- The options themselves, and a page that takes their place: your thank-you message.
	local parts = {}
	for i, name in ipairs({ "main", "thankYou" }) do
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
	local function ShowMain()
		page:ShowPart(main)
		page:Refresh() -- what was changed on the other pages
	end
	ns.BuildThankYou(page.thankYou, ShowMain)

	local title = Look.Text(main, "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", ns.INDENT, -3)
	title:SetText("Options")
	local about = Look.Text(main, "GameFontHighlightSmall")
	about:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 14, 1)
	about:SetText(Color(Look.GRAY, "The same for all your characters, unless a section says otherwise. Turning an option off deletes nothing saved about people."))
	page.back = Look.Button(main, 150, 25, "", goBack)
	page.back:SetPoint("TOPRIGHT")

	local list, pane = ns.CreateOptionGroup(main, LIST), ns.CreateOptionGroup(main, WIDTH)
	list:SetPoint("TOPLEFT", 0, -TOP)
	list:SetHeight(HEIGHT)
	pane:SetPoint("TOPLEFT", LIST + GAP, -TOP)
	pane:SetHeight(HEIGHT)
	page.entries, page.sections = {}, {}
	for i, section in ipairs(SECTIONS) do
		page.entries[i] = CreateEntry(page, list, i, section)
		page.sections[i] = CreateSection(page, pane, section)
	end

	function page:Fit() self.sections[self.open]:Fit() end

	function page:Refresh()
		for _, section in ipairs(self.sections) do section:Refresh() end
		self:Fit()
		FitSoon()
	end

	function page:ShowSection(name)
		for i, section in ipairs(self.sections) do
			local open = SECTIONS[i].name == name
			if open then self.open = i end
			section:SetShown(open)
			self.entries[i]:SetOpen(open)
		end
		self:Refresh()
	end

	page:ShowPart(main)
	page:ShowSection(SECTIONS[1].name)
	page:HookScript("OnHide", function() page:ShowPart(main) end)
end
