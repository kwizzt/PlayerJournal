-- The People tab: the list of everyone in the journal, and the profile of the chosen one.
local _, ns = ...
local Look, ui = ns.Look, ns.ui
local Color, Icon = Look.Color, Look.Icon
local LEFT, INDENT = ns.LEFT, ns.INDENT

local PERSON_H = 42
local CARDS_Y, CARD_W, CARD_H = 92, 250, 56 -- when you last saw and first met them, below the banner
local FACTS_Y = CARDS_Y + CARD_H + 9 -- where the facts below the cards start
local NOTE_H, NOTE_BIG_H = 27, 170 -- two lines, and room to write

-- Lists of people --------------------------------------------------------------

-- The parts of a row with a colored strip, a picture and two lines of text. `top` is the
-- text of the first line, if it is not a plain one.
function ns.BuildTwoLines(row, size, left, top)
	row.stripe = Look.Stripe(row)
	row.icon = Look.Picture(row, size, "LEFT", left, 0)
	row.right = Look.Text(row, "GameFontHighlightSmall")
	row.right:SetPoint("TOPRIGHT", -7, -7)
	row.top = top or Look.Text(row, "GameFontHighlight")
	row.top:SetPoint("TOPLEFT", 46, -6)
	row.bottom = Look.Text(row, "GameFontHighlightSmall")
	row.bottom:SetPoint("BOTTOMLEFT", 46, 7)
end

local function BuildPersonRow(row)
	ns.BuildTwoLines(row, 28, 11, Look.NameText(row, "GameFontHighlight"))
	row.guild = ns.CreateGuildLink(row)
	row.guild:SetPoint("LEFT", row.bottom, "RIGHT", 7, 0)
end

-- A list, `width` wide, of { id = player } items. `note(item, player)` is the text at the right end of
-- a row, and `isOpen(id)` tells which one is chosen.
function ns.CreatePeopleList(parent, width, note, isOpen, onClick)
	local list
	local function Paint(row)
		local id = row.data.id
		local known = ns.db.players[id] ~= nil
		Look.PaintRow(row, known and Look.Tint(id) or nil, 0.4, known and isOpen(id))
	end
	local function Init(row, item)
		local p = ns.db.players[item.id]
		Paint(row)
		row.icon:SetShown(p ~= nil)
		row.stripe:SetShown(p ~= nil)
		if not p then -- deleted since
			row.top:SetPerson(nil, width)
			row.bottom:SetText("")
			row.right:SetText("")
			row.guild:SetGuild(nil)
			return
		end
		ns.FillIn(item.id)
		Look.Paint(row.stripe, Look.Faction(p).edge)
		Look.SetClassIcon(row.icon, p)
		row.right:SetText(note(item, p))
		row.top:SetPerson(item.id, width - 58 - row.right:GetStringWidth())
		row.bottom:SetText(ns.LevelAndClass(p) or Color(Look.GRAY, "Level unknown"))
		row.guild:SetGuild(p.guild, width - 60 - row.bottom:GetStringWidth())
	end
	list = ns.CreateScrollList(parent, PERSON_H, BuildPersonRow, Init, onClick, function(row) Look.ShowCut(row, row.top, row.guild.text) end)
	-- Shows which one is chosen now, without filling the list again.
	function list:Repaint() self:ForEachFrame(Paint) end
	return list
end

local function IsFiltered()
	return ui.onlyThese ~= nil or ui.only ~= nil or ui.label ~= nil or ui.peopleSearch:GetText() ~= ""
end

local function RefreshList(keep)
	local items = {}
	for i, id in ipairs(ns.ListPlayers(ui.peopleSearch:GetText(), ui.only, ui.label, ui.onlyThese)) do items[i] = { id = id } end
	ui.people = items
	ui.peopleList:Fill(items, keep)
	local filtered = IsFiltered()
	ui.peopleEmpty:SetShown(#items == 0 and filtered)
	ui.peopleCount:SetText(ns.Count(#items, "person", "people")
		.. (ui.onlyThese and " you met before" or ui.label and " with this label" or "")
		.. (ui.only and " marked " .. Look.MARK[ui.only].label or ""))
	ui.peopleAll:SetShown(filtered)
	for mark, b in pairs(ui.onlyButtons) do b:SetOn(ui.only == mark) end
end

-- Shows everyone again.
local function ClearFilters()
	ui.onlyThese, ui.only, ui.label = nil, nil, nil
	ui.peopleLabel:GenerateMenu()
	ui.peopleSearch:SetQuietly("")
end

local function InList(id)
	for _, item in ipairs(ui.people) do
		if item.id == id then return true end
	end
	return false
end

-- The profile ------------------------------------------------------------------

local function RefreshTimeline()
	local id = ui.personId
	if not id or not ns.db.players[id] then return end
	local text, category = ui.personSearch:GetText(), ui.personFilter.category
	local oldest = ns.db.settings.oldest.person
	ns.Search({ playerId = id, text = text, kinds = ns.KindsOf(category), oldest = oldest }, "person", function(rows, more)
		if not category and text == "" then ns.MixInRuns(rows, more, oldest, ns.RunsWith(id)) end
		ui.timeline:FillFor(strjoin("/", tostringall(id, text, category, oldest)), ns.WithHeadings(rows, false, more, oldest))
		ui.timelineEmpty:SetShown(#rows == 0)
		ui.timelineEmpty:SetText(ns.NothingText(category or text ~= "", category))
	end)
end

local function PersonFacts(id, p)
	local lines = { p.formerly and "Formerly " .. p.formerly }
	-- Runs are on one line, because there is room for five. Gankers are on
	-- the other side and cannot buff you.
	local together, against = ns.Together(id)
	local pvp, runs = ns.PvPText(p), {}
	if together then runs[1] = "Together: " .. together end
	if against then runs[#runs + 1] = "Against you: " .. against end
	if #runs > 0 then
		lines[#lines + 1] = table.concat(runs, "   ")
	elseif not pvp then
		lines[#lines + 1] = "No shared runs yet"
	end
	if pvp then lines[#lines + 1] = "PvP: " .. pvp end
	local helped = ns.HelpText(p)
	if helped then lines[#lines + 1] = ns.Capital(helped) end
	local gank = ns.GankText(p)
	if gank then lines[#lines + 1] = Color(Look.MARK.ganker.hex, "Ganker: " .. gank) end
	return table.concat(lines, "\n")
end

local function RefreshBanner()
	local id = ui.personId
	local p, b = ns.db.players[id], ui.banner
	local side, tag = Look.Faction(p), ns.TagOf(id)
	Look.Paint(b.fill, tag == "kos" and side.dark or side.fill)
	b.border:Paint(side.edge)
	b.ring:SetShown(tag == "friend" or tag == "avoid")
	if tag then b.ring:Paint(Look.MARK[tag].hex) end
	b.halo:SetShown(tag == "friend")
	b.corners:SetShown(tag == "kos")
	Look.SetClassIcon(b.icon, p)
	b.frame:Paint(p.fav and Look.GOLD or p.class and ns.ClassColor(p) or side.edge)
	Look.SetIcon(b.star.icon, p.fav and "fav" or "favOff")
	b.star.icon:SetDesaturated(not p.fav)
	b.name:SetWidth(0) -- no limit, to measure it
	b.name:SetText(ns.ColorName(id))
	b.name:SetWidth(math.min(math.ceil(b.name:GetStringWidth()) + 1, tag and 270 or 370))
	
	-- Next to the name there is room for one of them; two go on the guild's line.
	local both = tag ~= nil and p.ganker == true
	b.guild:SetGuild(p.guild, both and 190 or 380)
	b.ganker:ClearAllPoints()
	b.tag:ClearAllPoints()
	if both then
		b.ganker:SetPoint("LEFT", b.guild, "RIGHT", p.guild and 10 or 0, 0)
		b.tag:SetPoint("LEFT", b.ganker, "RIGHT", 8, 0)
	else
		b.ganker:SetPoint("LEFT", b.star, "RIGHT", 8, 0)
		b.tag:SetPoint("LEFT", b.star, "RIGHT", 8, 0)
	end
	b.ganker:SetShown(p.ganker == true)
	b.ganker:SetMark("ganker")
	b.tag:SetShown(tag ~= nil)
	if tag then b.tag:SetMark(tag) end
	b.who:SetPoint("TOPLEFT", 84, (p.guild or both) and -57 or -40)
	b.who:SetText(ns.WhoText(p))
	b.buffs:SetShown(ns.Gave(p) > 0)
	b.buffs:SetCounts(p)
	b.fed:SetShown(ns.Fed(p) > 0)
	b.fed:SetCounts(p)
	b.fed:SetPoint("LEFT", b.buffs:IsShown() and b.buffs or b.who, "RIGHT", b.buffs:IsShown() and 6 or 9, 0)

	b.side:SetText(p.faction and Look.FactionText(p.faction) or "")
	b.crest:SetShown(p.faction ~= nil)
	if p.faction then Look.SetIcon(b.crest, p.faction) end
	for t, button in pairs(ui.tagButtons) do button:SetOn(tag == t, Look.MARK[t].on, Look.MARK[t].hex) end
	ui.labelRow:SetPerson(id)
end

-- The profile as it is now. A note being written is left alone.
local function RefreshPerson()
	local p = ui.personId and ns.db.players[ui.personId]
	if not p then return end
	RefreshBanner()
	ui.lastCard:SetTime(p.last, ns.LastSeenParts(p.last, p.lastPlace, p.far))
	ui.firstCard:SetTime(p.first, ns.FirstMetParts(p))
	ui.firstCard.level:SetText(p.levels and p.levels[2] ~= p.level and "at level " .. p.levels[2] or "")
	ui.personFacts:SetText(PersonFacts(ui.personId, p))
	-- What is below moves down when there is more to tell than usual.
	ui.personBelow:SetPoint("TOPLEFT", 0, -math.max(164, FACTS_Y + math.ceil(ui.personFacts:GetStringHeight()) + 8))
	if not ui.note:HasFocus() then ui.note:SetText(p.note or "") end
end

-- The note shows its first lines until it is opened for writing. The button is gold when there is more.
local function SetNoteOpen(open)
	ui.noteOpen = open
	local p = ns.db.players[ui.personId]
	ui.noteRuler:SetText(p and p.note or "")
	local more = not open and ui.noteRuler:GetStringHeight() > NOTE_H + 1
	ui.noteBox:SetHeight(open and NOTE_BIG_H or NOTE_H)
	ui.noteToggle.text:SetText(open and "Collapse" or more and Color(Look.GOLD, "Read all") or "Expand")
	if not open then ui.noteBox:SetVerticalScroll(0) end
end

local NOBODY = "Your journal is empty.\nPeople appear here when %s. Then you can write notes about them and see what you did together."
local WHEN = {
	play = "they whisper you, join your group, or trade, duel or fight with you",
	everyone = "they talk near you, whisper you, join your group or trade with you, and when you target them",
}

-- In place of a profile, when none is open.
local function ShowNobody()
	ui.personNone:SetText(next(ns.db.players) and "Choose someone on the left" or NOBODY:format(WHEN[ns.Choice() or "play"]))
	ui.personNone:Show()
end

-- The page as it is now, after a change here or elsewhere.
function ns.RefreshPeople()
	RefreshList(true)
	RefreshPerson()
end

local function ShowPerson(id)
	ui.note:ClearFocus() -- files the note under the person it was written for
	ns.CloseCard()
	ns.FillIn(id)
	if ui.personId ~= id then
		ui.personSearch:SetQuietly("")
		ui.personFilter.category = nil
		ui.personDropdown:GenerateMenu()
	end
	ui.personId = id
	ui.personNone:Hide()
	ui.person:Show()
	RefreshPerson()
	ui.note:SetCursorPosition(0)
	SetNoteOpen(false)
	ui.peopleList:Repaint()
	RefreshTimeline()
end

-- Opens someone's profile and brings them into view in the list.
function ns.OpenPerson(id)
	if not ns.db.players[id] then return end
	ns.OpenTab(ns.TAB.people)
	if not InList(id) then
		ClearFilters()
		RefreshList()
	end
	ShowPerson(id)
	ui.peopleList:ScrollToElementDataByPredicate(function(item) return item.id == id end)
end

-- The tab as it is now, when it is opened. The first time, the one on top is shown.
function ns.ShowPeople()
	RefreshList(true)
	local id = ui.personId or ui.people[1] and ui.people[1].id
	if id then
		ShowPerson(id)
	else
		ShowNobody()
	end
end

-- Shows only the people in `set`, until "Show all" is pressed.
function ns.OpenPeople(set)
	ns.OpenTab(ns.TAB.people)
	ClearFilters()
	ui.onlyThese = set
	RefreshList()
	if ui.people[1] then ShowPerson(ui.people[1].id) end
end

-- Shows the people `text` is found for, and opens the one whose name starts with it.
function ns.LookUp(text)
	ns.OpenTab(ns.TAB.people)
	ClearFilters()
	ui.peopleSearch:SetQuietly(text)
	RefreshList()
	local found = ns.ListPlayers(text)
	local pick = found[1]
	for _, id in ipairs(found) do
		if ns.db.players[id].name:lower():sub(1, #text) == text:lower() then pick = id break end
	end
	if pick then ns.OpenPerson(pick) else ns.Print("Nobody in your journal matches \"" .. text .. "\".") end
end

-- Keeps the list's filter on a label that was renamed, or drops it with the label.
function ns.LabelChanged(old, new)
	if ui.label == old then ui.label = new end
	ui.peopleLabel:GenerateMenu()
	ns.PersonChanged()
end

ns.AddPopup("PLAYERJOURNAL_DELETE", {
	text = "Delete the profile of %s, with every message and note?\nThis cannot be undone.",
	button1 = DELETE, button2 = CANCEL,
	OnAccept = function(_, id)
		ns.DeletePlayer(id)
		if ui.personId == id then
			ui.personId = nil
			ui.person:Hide()
			ShowNobody()
		end
		RefreshList(true)
		ns.RefillRun()
		if ui.journey and ui.pages[ns.TAB.journey]:IsVisible() then ns.RefreshJourney() end -- the film shows them
	end,
})

-- Building -----------------------------------------------------------------------

local function CreateBanner(parent)
	local b = CreateFrame("Frame", nil, parent)
	b:SetPoint("TOPLEFT")
	b:SetPoint("TOPRIGHT")
	b:SetHeight(84)
	b.fill = Look.Fill(b)
	b.border = Look.Border(b, 0, 2)
	b.ring = Look.Border(b, 3, 3)
	b.halo = Look.Border(b, 6, 3)
	b.halo:Paint(Look.MARK.friend.hex, 0.3)
	b.corners = Look.Corners(b, 5, 22, 4, Look.MARK.kos.hex)

	local slot = CreateFrame("Frame", nil, b)
	slot:SetSize(56, 56)
	slot:SetPoint("LEFT", 14, 0)
	b.icon = slot:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.frame = Look.Border(slot, 3, 3)

	b.name = Look.Text(b, "GameFontNormalHuge")
	b.name:SetPoint("TOPLEFT", 84, -9)
	b.star = CreateFrame("Button", nil, b)
	b.star:SetSize(22, 22)
	b.star:SetPoint("LEFT", b.name, "RIGHT", 8, 0)
	b.star.icon = b.star:CreateTexture(nil, "ARTWORK")
	b.star.icon:SetAllPoints()
	b.star:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		ns.ToggleMark(ui.personId, "fav")
	end)
	Look.Tip(b.star, "Favorite")

	b.ganker = Look.Pill(b, function()
		ns.ClearGanker(ui.personId)
		ns.PersonChanged()
	end)
	Look.Tip(b.ganker, "Killed you or your group from " .. ns.GANK_GAP .. " or more levels above. "
		.. "Remove it, and it stays off until they do it again.")
	b.tag = Look.Pill(b)
	Look.Tip(b.tag, function()
		local _, reason = ns.TagOf(ui.personId)
		return reason
	end)
	b.guild = ns.CreateGuildLink(b, "GameFontNormalLarge") -- there without a guild too, because the tags line up with it
	b.guild:SetPoint("TOPLEFT", 84, -33)
	b.who = b:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	b.buffs = Look.CountPill(b, Look.BUFFS_GIVEN)
	b.buffs:SetPoint("LEFT", b.who, "RIGHT", 9, 0)
	b.buffs:EnableMouse(true)
	Look.Tip(b.buffs, function() return ns.GaveText(ns.db.players[ui.personId]) end)
	b.fed = Look.CountPill(b, Look.WATER_AND_FOOD)
	b.fed:EnableMouse(true)
	Look.Tip(b.fed, function() return ns.FedText(ns.db.players[ui.personId]) end)
	b.crest = Look.Picture(b, 38, "RIGHT", -12, 0)
	b.side = b:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	b.side:SetPoint("RIGHT", b.crest, "LEFT", -6, 0)
	return b
end

-- A time on the profile: an icon and a label, the time in large, and the place.
local function CreateTimeCard(person, icon, x)
	local card = CreateFrame("Frame", nil, person)
	card:SetSize(CARD_W, CARD_H)
	card:SetPoint("TOPLEFT", x, -CARDS_Y)
	Look.Fill(card, "2a241b")
	Look.Border(card, 0, 1):Paint("5d5138")
	Look.SetIcon(Look.Picture(card, 14, "TOPLEFT", 9, -6), icon)
	card.label = Look.Text(card, "GameFontNormalSmall")
	card.label:SetPoint("TOPLEFT", 27, -8)
	card.level = Look.Text(card, "GameFontHighlightSmall")
	card.level:SetPoint("TOPRIGHT", -9, -8)
	card.level:SetTextColor(Look.RGB(Look.GRAY))
	card.time = Look.Text(card, "GameFontHighlightLarge")
	card.time:SetPoint("TOPLEFT", 9, -22)
	card.place = Look.Text(card, "GameFontHighlightSmall")
	card.place:SetPoint("TOPLEFT", 9, -41)
	card.place:SetWidth(CARD_W - 18)
	card.place:SetTextColor(Look.RGB(Look.GRAY))
	card:EnableMouse(true)
	Look.Tip(card, function() return ns.Date(card.t) .. date(" at %H:%M", card.t) .. "\n" .. card.place:GetText() end)
	function card:SetTime(t, label, when, place)
		self.t = t
		self.label:SetText(label)
		self.time:SetText(when)
		self.place:SetText(place or "Place not known")
	end
	return card
end

local function BuildNote(person)
	local label = person:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	label:SetPoint("TOPLEFT", ui.personBelow, "TOPLEFT", 0, -28)
	label:SetText("Your note")
	ui.noteToggle = Look.Button(person, 58, 17, "", function()
		if ui.noteOpen then ui.note:ClearFocus() end
		SetNoteOpen(not ui.noteOpen)
	end)
	ui.noteToggle:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -5)

	local box = CreateFrame("ScrollFrame", nil, person, "InputScrollFrameTemplate")
	box:SetPoint("TOPLEFT", ui.personBelow, "TOPLEFT", 73, -31)
	box:SetSize(548, NOTE_H)
	box.CharCount:Hide()
	ui.noteBox, ui.note = box, box.EditBox
	ui.note.Instructions:SetText("Write a note")
	ui.noteRuler = Look.Text(person, "GameFontHighlight", true) -- unseen, to tell how high a note is
	ui.noteRuler:SetPoint("TOPLEFT")
	ui.noteRuler:SetWidth(526)
	ui.noteRuler:SetAlpha(0)
	ns.SetUpNote(ui.note, 526, function() return ui.personId end)
	ui.note:HookScript("OnEditFocusGained", function() SetNoteOpen(true) end)
end

local function BuildList(page)
	ui.peopleSearch = ns.CreateSearchBox(page, "Name, guild, class, label, note", LEFT - INDENT - 2, function() RefreshList() end)
	ui.peopleSearch:SetPoint("TOPLEFT", INDENT, 0)
	ui.peopleSort = ns.CreateDropdown(page, 122, ns.SortMenu(ns.SORTS, "sort", function() RefreshList() end))
	ui.peopleSort:SetPoint("TOPLEFT", 2, -27)
	ui.peopleLabel = ns.CreateDropdown(page, 122, function(root)
		local function Get() return ui.label end
		local function Set(name)
			ui.label = name
			RefreshList()
		end
		root:SetScrollMode(400)
		ns.AddChoice(root, "Any label", nil, Get, Set)
		for _, name in ipairs(ns.db.labels) do ns.AddChoice(root, name, name, Get, Set) end
	end)
	ui.peopleLabel:SetPoint("TOPLEFT", 128, -27)
	ui.onlyButtons = {}
	for i, mark in ipairs(Look.MARKS) do
		local b = Look.Button(page, 46, 25, Icon(mark, 15), function()
			ui.only = ui.only ~= mark and mark or nil
			RefreshList()
		end)
		b:SetPoint("TOPLEFT", 2 + (i - 1) * 50.5, -56)
		Look.Tip(b, "Show only: " .. Look.MARK[mark].label)
		ui.onlyButtons[mark] = b
	end
	ui.peopleList = ns.CreatePeopleList(page, LEFT, function(_, p)
		local show = ns.CurrentSort().show
		return show and Color(Look.GOLD, show(p)) or Color(Look.GRAY, ns.Ago(p.last))
	end, function(id) return ui.personId == id end, function(item)
		if ns.db.players[item.id] then ShowPerson(item.id) end
	end)
	ui.peopleList:SetPoint("TOPLEFT", 0, -88)
	ui.peopleList:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", LEFT, 20)
	ui.peopleEmpty = ns.CreateHint(page, ui.peopleList, "Nobody found", LEFT - 40)
	ui.peopleCount = ns.CreateCount(page)
	ui.peopleAll = Look.Button(page, 70, 17, "Show all", function()
		ClearFilters()
		RefreshList()
	end)
	ui.peopleAll:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", LEFT, 0)
end

local function BuildProfile(page)
	local person = CreateFrame("Frame", nil, page)
	person:SetPoint("TOPLEFT", LEFT + 34, 0)
	person:SetPoint("BOTTOMRIGHT")
	person:Hide()
	ui.person = person
	ui.personNone = ns.CreateHint(page, person, nil, 420)
	ui.banner = CreateBanner(person)
	ui.lastCard = CreateTimeCard(person, "clock", 0)
	ui.firstCard = CreateTimeCard(person, "flag", CARD_W + 6)
	ui.personFacts = person:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	ui.personFacts:SetPoint("TOPLEFT", 0, -FACTS_Y)
	ui.personFacts:SetWidth(506)
	ui.personFacts:SetJustifyH("LEFT")
	ui.personFacts:SetSpacing(4)

	ui.tagButtons = {}
	for i, tag in ipairs(Look.TAGS) do
		local b = Look.Button(person, 114, 20, Icon(tag, 13) .. " " .. Look.MARK[tag].label, function()
			ns.ToggleMark(ui.personId, tag)
		end)
		b:SetPoint("TOPRIGHT", 0, -70 - i * 22)
		ui.tagButtons[tag] = b
	end
	local delete = CreateFrame("Button", nil, person, "UIPanelButtonTemplate")
	delete:SetSize(114, 20)
	delete:SetPoint("TOPRIGHT", 0, -158)
	delete:SetText("Delete profile")
	delete:SetScript("OnClick", function()
		StaticPopup_Show("PLAYERJOURNAL_DELETE", ns.db.players[ui.personId].name, nil, ui.personId)
	end)
	ui.personBelow = CreateFrame("Frame", nil, person)
	ui.personBelow:SetSize(512, 20)
	local labels = person:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	labels:SetPoint("LEFT", ui.personBelow)
	labels:SetText("Labels")
	ui.labelRow = ns.CreateLabelRow(person, 444, "+ Add label")
	ui.labelRow:SetPoint("LEFT", ui.personBelow, "LEFT", 68, 0)
	BuildNote(person)

	-- Everything below the note hangs from it, so it moves when the note grows.
	ui.personFilter = {}
	ui.personSearch = ns.CreateSearchBox(person, "Search their messages", 236, RefreshTimeline)
	ui.personSearch:SetPoint("TOPLEFT", ui.noteBox, "BOTTOMLEFT", -67, -12)
	ui.personDropdown = ns.CreateDropdown(person, 190, ns.CategoryMenu(ui.personFilter, RefreshTimeline))
	ui.personDropdown:SetPoint("LEFT", ui.personSearch, "RIGHT", 12, 0)
	ui.personOrder = ns.CreateOrderButton(person, "person", RefreshTimeline)
	ui.personOrder:SetPoint("TOPRIGHT", ui.noteBox, "BOTTOMRIGHT", 7, -11)

	ui.timeline = ns.CreateEntryList(person, "person", function(e)
		if e.runId then ns.OpenRun(e.runId, "log") elseif e.k == "R" then ns.OpenRun(e.r, "who") end
	end)
	ui.timeline:SetPoint("TOPLEFT", ui.noteBox, "BOTTOMLEFT", -73, -42)
	ui.timeline:SetPoint("BOTTOMRIGHT", person, "BOTTOMRIGHT", -22, 4)
	ui.timelineEmpty = ns.CreateHint(person, ui.timeline)
	ui.timelineEmpty:Hide()
end

function ns.BuildPeople(page)
	BuildList(page)
	BuildProfile(page)
end
