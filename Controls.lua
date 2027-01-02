-- Parts that several pages of the journal's window share.
local _, ns = ...
local Look = ns.Look

-- The parts of the window, filled when it is first opened. `ui.frame` is the window.
ns.ui = {}

ns.LEFT = 250 -- width of the list on the left of a page
-- The round picture in the window's corner reaches this far into the first row of a page.
ns.INDENT = 46

-- The tabs of the window, by number.
ns.TAB = { people = 1, search = 2, runs = 3, guilds = 4, journey = 5, stats = 6 }

-- A question of the game's own kind, see StaticPopup_Show.
function ns.AddPopup(name, popup)
	popup.timeout, popup.whileDead, popup.hideOnEscape, popup.preferredIndex = 0, true, true, 3
	StaticPopupDialogs[name] = popup
end

function ns.CreateSearchBox(parent, hint, width, changed)
	local box = CreateFrame("EditBox", nil, parent, "SearchBoxTemplate")
	box:SetSize(width, 22)
	box.Instructions:SetText(hint)
	local known = "" -- the text the page shows the results of
	box:HookScript("OnTextChanged", ns.Throttle(0.25, function()
		if box:GetText() == known then return end
		known = box:GetText()
		changed()
	end))
	-- Changes the text without a search, for when the page is about to be filled anyway.
	function box:SetQuietly(text)
		known = text
		self:SetText(text)
	end
	return box
end

function ns.CreateDropdown(parent, width, build)
	local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	dropdown:SetWidth(width)
	dropdown:SetupMenu(function(_, root) build(root) end)
	return dropdown
end

-- Adds one of several choices to a menu. `get` returns the value chosen now.
function ns.AddChoice(root, label, value, get, set)
	root:CreateRadio(label, function() return get() == value end, function() set(value) end)
end

-- A menu for an order that is kept in the settings; see ns.ChosenSort.
function ns.SortMenu(sorts, setting, changed)
	local function Get() return ns.ChosenSort(sorts, setting).id end
	local function Set(id)
		ns.db.settings[setting] = id
		changed()
	end
	return function(root)
		for _, s in ipairs(sorts) do ns.AddChoice(root, s.label, s.id, Get, Set) end
	end
end

-- A menu for the kinds of entry to show, kept in `state.category`.
function ns.CategoryMenu(state, changed)
	local function Get() return state.category end
	local function Set(key)
		state.category = key
		changed()
	end
	return function(root)
		ns.AddChoice(root, "Everything", nil, Get, Set)
		for _, c in ipairs(ns.CATEGORIES) do ns.AddChoice(root, c.label, c.key, Get, Set) end
	end
end

-- Newest or oldest first, remembered per page.
function ns.CreateOrderButton(parent, page, changed)
	local b
	local function Show()
		local oldest = ns.db.settings.oldest[page]
		b.text:SetText(oldest and "Oldest first" or "Newest first")
		b.arrow:SetTexCoord(0, 1, oldest and 1 or 0, oldest and 0 or 1)
	end
	b = Look.Button(parent, 136, 24, "", function()
		ns.db.settings.oldest[page] = not ns.db.settings.oldest[page]
		Show()
		changed()
	end)
	b:SetOn(true, "4a3b17", "b79a5a")
	b.arrow = b:CreateTexture(nil, "ARTWORK")
	b.arrow:SetSize(9, 9)
	b.arrow:SetPoint("RIGHT", b.text, "LEFT", -4, 0)
	b.arrow:SetAtlas("auctionhouse-ui-sortarrow")
	Show()
	return b
end

-- Buttons next to each other for the views of a page: { { view, label }, ... }. Returns
-- them by view.
function ns.CreateViewButtons(bar, width, views, choose)
	local buttons = {}
	for i, v in ipairs(views) do
		local b = Look.Button(bar, width, 25, v[2], function() choose(v[1]) end)
		b:SetPoint("TOPLEFT", (i - 1) * (width + 4), 0)
		buttons[v[1]] = b
	end
	return buttons
end

-- The small gray line below a list, for how many it holds.
function ns.CreateCount(page)
	local count = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	count:SetPoint("BOTTOMLEFT", 6, 2)
	return count
end

-- A gray text in the middle of `over`, for when there is nothing to show. `width` is
-- where it wraps.
function ns.CreateHint(parent, over, text, width)
	-- On a frame of its own, or the shade of a list would lie over it.
	local top = CreateFrame("Frame", nil, parent)
	top:SetAllPoints(over)
	top:SetFrameLevel(over:GetFrameLevel() + 5)
	local hint = top:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	hint:SetPoint("CENTER", over)
	if width then hint:SetWidth(width) end
	hint:SetJustifyH("CENTER")
	hint:SetSpacing(4)
	hint:SetText(text or "")
	return hint
end

-- `text`, and that words are not saved, if so. `category`: what was looked for, see ns.CATEGORIES.
function ns.WithoutWords(text, category)
	local kinds = ns.KindsOf(category)
	if ns.db.settings.words or kinds and not ns.IsWords(kinds) then return text end
	return text .. "\nTo save new messages, turn on \"What people say\" under Options, Saving."
end

-- What a list of entries says when it is empty. `filtered`: something was searched for.
function ns.NothingText(filtered, category)
	return ns.WithoutWords(filtered and "Nothing found. Try another word or filter." or "Nothing recorded here yet", category)
end

-- Parts of the pages behind Options ------------------------------------------------

local LONGEST = 200 -- bytes of a message; the game sends 255, and names can be longer than {name}

-- A frame for options that belong together, as wide as the page without a `width`.
function ns.CreateOptionGroup(page, width)
	local group = CreateFrame("Frame", nil, page)
	group:SetWidth(width or 912)
	Look.Fill(group, "000000", 0.25)
	Look.Border(group, 0, 1):Paint("6d6554")
	return group
end

function ns.AddText(frame, font, x, y)
	local text = Look.Text(frame, font)
	text:SetPoint("TOPLEFT", x, -y)
	return text
end

-- One of several answers, with a dot that shows which one is picked.
function ns.CreateCard(parent, width, height, label, choose)
	local card = Look.Button(parent, width, height, "", choose)
	card.dot = CreateFrame("CheckButton", nil, card, "UIRadioButtonTemplate")
	card.dot:SetSize(16, 16)
	card.dot:SetPoint("TOPLEFT", 11, -9)
	card.dot:EnableMouse(false) -- the whole card takes the click
	card.label = ns.AddText(card, "GameFontNormal", 32, 11)
	card.label:SetText(label)
	function card:SetPicked(picked)
		self:SetOn(picked)
		self.dot:SetChecked(picked)
	end
	return card
end

-- `changed(text)` is called with what you type.
function ns.CreateMessageBox(parent, width, changed)
	local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	box:SetSize(width - 5, 24) -- the template's left edge stands out by 5
	box:SetAutoFocus(false)
	box:SetMaxBytes(LONGEST + 1)
	box:SetScript("OnEnterPressed", box.ClearFocus)
	box:HookScript("OnTextChanged", function(self) changed(self:GetText()) end)
	return box
end

-- The button beside a message you wrote. `test` returns the line for your chat, which nobody else gets.
function ns.CreateTestButton(parent, test)
	local b = Look.Button(parent, 60, 24, "Test", function() ns.Print(test()) end)
	Look.Tip(b, "Shows the message in your chat. Only you see it, and nothing is sent.")
	return b
end

-- What such a button shows for a finished message.
function ns.TestLine(line) return "Test, not sent: " .. line end

-- A row at the top of a group that turns something on or off. Its `box` shows the state.
function ns.CreateSwitch(group, label, text)
	local switch = CreateFrame("Button", nil, group)
	switch:SetPoint("TOPLEFT", 1, -1)
	switch:SetPoint("TOPRIGHT", -1, -1)
	switch:SetHeight(48)
	Look.Highlight(switch, 0.06)
	switch.box = CreateFrame("CheckButton", nil, switch, "UICheckButtonTemplate")
	switch.box:SetSize(26, 26)
	switch.box:SetPoint("TOPLEFT", 6, -5)
	switch.box:EnableMouse(false)
	ns.AddText(switch, "GameFontHighlight", 38, 12):SetText(label)
	ns.AddText(switch, "GameFontHighlightSmall", 38, 29):SetText(Look.Color(Look.GRAY, text))
	return switch
end
