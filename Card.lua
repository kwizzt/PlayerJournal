-- Small parts for changing what you noted about a player: a row of labels, a
-- one-line note, and the card that opens for picking labels.
local _, ns = ...
local Look = ns.Look
local Icon = Look.Icon

-- Notes -------------------------------------------------------------------------

local writing -- the box a note is being written in

-- Makes a text box hold a note. What is in it is saved when you leave the box, for the
-- player whose id `who()` returns.
function ns.SetUpNote(edit, width, who)
	edit:SetWidth(width)
	edit:SetFontObject("GameFontHighlight")
	edit:SetMaxLetters(4000)
	edit:HookScript("OnEditFocusGained", function() writing = edit end)
	edit:HookScript("OnEditFocusLost", function()
		if writing == edit then writing = nil end
		local id = who()
		local p = id and ns.db.players[id]
		if p then
			local text = strtrim(edit:GetText())
			p.note = text ~= "" and text or nil
		end
	end)
end

ns.On("PLAYER_LOGOUT", function()
	if writing then writing:ClearFocus() end
end)

-- Shows one line, but keeps the line breaks of a longer note. Enter finishes.
function ns.CreateNoteBox(parent, width, height)
	local box = CreateFrame("ScrollFrame", nil, parent, "InputScrollFrameTemplate")
	box:SetSize(width, height)
	box.CharCount:Hide()
	local edit = box.EditBox
	if height < 30 then
		if box.ScrollBar then box.ScrollBar:SetAlpha(0) end -- no room for one; the wheel still works
		box.more = Look.Text(box, "GameFontNormal")
		box.more:SetPoint("RIGHT", -2, 0)
		box.more:SetText("...")
		box.ruler = Look.Text(box, "GameFontHighlight", true) -- unseen, to tell whether the note has a second line
		box.ruler:SetPoint("TOPLEFT")
		box.ruler:SetWidth(width - 20)
		box.ruler:SetAlpha(0)
		edit:HookScript("OnEnter", function()
			if not box.more:IsShown() then return end
			GameTooltip:SetOwner(box, "ANCHOR_TOPLEFT")
			GameTooltip:AddLine(edit:GetText(), 1, 1, 1, true)
			GameTooltip:Show()
		end)
		edit:HookScript("OnLeave", function() GameTooltip:Hide() end)
		edit:HookScript("OnTextChanged", function()
			box.ruler:SetText(edit:GetText())
			box.more:SetShown(box.ruler:GetStringHeight() > height + 1)
		end)
	end
	edit.Instructions:SetText("Write a note")
	edit:SetScript("OnEnterPressed", function() edit:ClearFocus() end)
	ns.SetUpNote(edit, width - 20, function() return box.id end)
	edit:HookScript("OnEditFocusLost", function() box:SetVerticalScroll(0) end)
	function box:SetPerson(id)
		edit:ClearFocus() -- files what was typed under the person it is about
		self.id = id
		local p = id and ns.db.players[id]
		edit:SetText(p and p.note or "")
		edit:SetCursorPosition(0)
	end
	return box
end

-- Marks and labels ----------------------------------------------------------------

-- Shows whether a player has the mark that button `b` is for.
function ns.PaintMarkButton(b, id, mark)
	local on = ns.HasMark(id, mark)
	b.text:SetText(Icon(mark == "fav" and not on and "favOff" or mark, 15))
	b.text:SetAlpha(on and 1 or mark == "fav" and 0.45 or 0.8)
	b:SetOn(on, nil, Look.MARK[mark].hex)
end

-- The labels of one player, each with an x, and a button that opens the card. Labels
-- there is no room for are counted on the button.
function ns.CreateLabelRow(parent, width, addText)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(width, 20)
	row.pills = {}
	row.add = Look.Button(row, 60, 20, "", function() ns.OpenCard(row.id, row.add) end)

	Look.Tip(row.add, "Add or remove labels")

	local function Remove(pill)
		ns.SetLabel(row.id, pill.label, false)
		ns.PersonChanged()
	end
	local function SetAddText(text)
		row.add.text:SetText(text)
		return math.ceil(row.add.text:GetStringWidth()) + 18
	end

	function row:SetPerson(id)
		self.id = id
		local names = ns.LabelsOf(id)
		local addWidth = SetAddText(addText)
		local x, shown = 0, 0
		for i, name in ipairs(names) do
			local pill = self.pills[i] or Look.Pill(self, Remove)
			self.pills[i] = pill
			pill.label = name
			local w = pill:SetPill("label", name, Look.LABEL.hex, Look.LABEL.dark) + 6
			if x + w + addWidth + 40 > width then break end
			pill:SetPoint("LEFT", x, 0)
			x, shown = x + w, i
		end
		for i, pill in ipairs(self.pills) do pill:SetShown(i <= shown) end
		if shown < #names then addWidth = SetAddText("+" .. #names - shown .. " more") end
		self.add:SetWidth(addWidth)
		self.add:SetPoint("LEFT", x, 0)
	end
	return row
end

-- The card --------------------------------------------------------------------------

local WIDTH, ROW_H, MAX_ROWS = 236, 24, 8
local card

local function AskName(old)
	StaticPopup_Show("PLAYERJOURNAL_RENAME", old, nil, old)
end

local function Rename(old, edit)
	local new = ns.CleanLabel(edit:GetText())
	if new and new ~= old then ns.LabelChanged(old, ns.ChangeLabel(old, new)) end
end

ns.AddPopup("PLAYERJOURNAL_RENAME", {
	text = "New name for the label \"%s\":",
	button1 = ACCEPT, button2 = CANCEL,
	hasEditBox = true, maxLetters = ns.LABEL_MAX,
	OnShow = function(dialog, old)
		local edit = dialog:GetEditBox()
		edit:SetText(old)
		edit:HighlightText()
		edit:SetFocus()
	end,
	OnAccept = function(dialog, old) Rename(old, dialog:GetEditBox()) end,
	EditBoxOnEnterPressed = function(edit, old)
		Rename(old, edit)
		edit:GetParent():Hide()
	end,
	EditBoxOnEscapePressed = function(edit) edit:GetParent():Hide() end,
})

ns.AddPopup("PLAYERJOURNAL_DELETE_LABEL", {
	text = "Delete the label \"%s\"?\nIt is taken off everyone who has it.",
	button1 = DELETE, button2 = CANCEL,
	OnAccept = function(_, name)
		ns.ChangeLabel(name)
		ns.LabelChanged(name)
	end,
})

local function Build()
	card = CreateFrame("Frame", nil, ns.ui.frame)
	ns.card = card
	card:SetWidth(WIDTH)
	card:SetFrameStrata("DIALOG")
	card:SetClampedToScreen(true)
	card:EnableMouse(true)
	card:Hide()
	Look.Fill(card, "191714", 0.98)
	Look.Border(card, 0, 2):Paint("8a6a3a")
	card.title = Look.Text(card, "GameFontNormalSmall")
	card.title:SetPoint("TOPLEFT", 12, -11)
	card.title:SetPoint("TOPRIGHT", -30, -11)
	local close = Look.Button(card, 18, 18, "x", function() ns.CloseCard() end)
	close:SetPoint("TOPRIGHT", -6, -6)

	card.marks = {}
	for i, mark in ipairs({ "fav", "friend", "avoid", "kos" }) do
		local b = Look.Button(card, 49, 25, "", function() ns.ToggleMark(card.id, mark) end)
		b:SetPoint("TOPLEFT", 12 + (i - 1) * 54, -32)
		Look.Tip(b, Look.MARK[mark].label)
		card.marks[mark] = b
	end

	card.list = ns.CreateScrollList(card, ROW_H, function(row)
		row.box = CreateFrame("Frame", nil, row)
		row.box:SetSize(15, 15)
		row.box:SetPoint("LEFT", 6, 0)
		Look.Border(row.box, 0, 1):Paint("9a8a65")
		row.check = row.box:CreateTexture(nil, "ARTWORK")
		row.check:SetPoint("CENTER")
		row.check:SetSize(22, 22)
		Look.SetIcon(row.check, "check")
		row.name = Look.Text(row, "GameFontHighlight")
		row.name:SetPoint("LEFT", 30, 0)
		row.name:SetPoint("RIGHT", -4, 0)
	end, function(row, d)
		local p = ns.db.players[card.id]
		row.check:SetShown(p and p.labels and p.labels[d.name] or false)
		row.name:SetText(d.name)
	end, function(d, button)
		if button == "RightButton" then
			MenuUtil.CreateContextMenu(card, function(_, root)
				root:CreateTitle(d.name)
				root:CreateButton("Rename", function() AskName(d.name) end)
				root:CreateButton("Delete", function() StaticPopup_Show("PLAYERJOURNAL_DELETE_LABEL", d.name, nil, d.name) end)
			end)
			return
		end
		local p = ns.db.players[card.id]
		ns.SetLabel(card.id, d.name, not (p.labels and p.labels[d.name]))
		ns.PersonChanged()
	end)

	card.new = CreateFrame("EditBox", nil, card, "InputBoxTemplate")
	card.new:SetSize(140, 22)
	card.new:SetAutoFocus(false)
	card.new:SetMaxLetters(ns.LABEL_MAX)
	card.hint = Look.Text(card.new, "GameFontDisableSmall")
	card.hint:SetPoint("LEFT", 4, 0)
	card.hint:SetText("New label")
	card.new:HookScript("OnTextChanged", function(self) card.hint:SetShown(self:GetText() == "") end)
	local function Add()
		local name = ns.AddLabel(card.new:GetText())
		card.new:SetText("")
		if name then
			ns.SetLabel(card.id, name, true)
			ns.PersonChanged()
		end
	end
	card.new:SetScript("OnEnterPressed", Add)
	card.add = Look.Button(card, 60, 22, "Add", Add)
	card.add:SetPoint("LEFT", card.new, "RIGHT", 6, 0)
	card.help = Look.Text(card, "GameFontDisableSmall", true)
	card.help:SetPoint("TOPLEFT", card.new, "BOTTOMLEFT", -6, -6)
	card.help:SetWidth(WIDTH - 24)
	card.help:SetText("Right-click a label to rename or delete it.")
	card.note = ns.CreateNoteBox(card, WIDTH - 36, 41) -- three lines
	card.note:SetPoint("TOPLEFT", card.help, "BOTTOMLEFT", 5, -14)

	-- A click elsewhere in the journal closes it. Menus and questions that belong
	-- to the card are drawn over the journal, so those clicks do not count.
	card:RegisterEvent("GLOBAL_MOUSE_DOWN")
	card:SetScript("OnEvent", function()
		if not card:IsShown() or card:IsMouseOver() or not ns.ui.frame:IsMouseOver() then return end
		if card.anchor:IsVisible() and card.anchor:IsMouseOver() then return end
		if Menu.GetManager():GetOpenMenu() then return end
		if StaticPopup_Visible("PLAYERJOURNAL_RENAME") or StaticPopup_Visible("PLAYERJOURNAL_DELETE_LABEL") then return end
		ns.CloseCard()
	end)
end

function ns.CloseCard()
	if not card or not card:IsShown() then return end
	card.note:SetPerson(nil)
	card.new:ClearFocus()
	card:Hide()
end

function ns.RefreshCard()
	if not card or not card:IsShown() then return end
	if not ns.db.players[card.id] then return ns.CloseCard() end
	for mark, b in pairs(card.marks) do
		b:SetShown(card.full)
		ns.PaintMarkButton(b, card.id, mark)
	end
	local items = {}
	for i, name in ipairs(ns.db.labels) do items[i] = { name = name } end
	local rows = math.max(1, math.min(#items, MAX_ROWS))
	local top = card.full and 64 or 32
	card.list:ClearAllPoints()
	card.list:SetPoint("TOPLEFT", 8, -top)
	card.list:SetSize(WIDTH - 34, rows * ROW_H)
	card.list:Fill(items, true)
	card.new:SetPoint("TOPLEFT", 18, -top - rows * ROW_H - 8)
	card:SetHeight(top + rows * ROW_H + 8 + 22 + 6 + 14 + (card.full and 14 + 48 + 14 or 8))
end

-- Opens the card next to `anchor`, or closes it when it is open there. `full` adds
-- the marks and the note, for places that do not show those themselves.
function ns.OpenCard(id, anchor, full)
	if not card then Build() end
	local again = card:IsShown() and card.id == id and card.anchor == anchor
	ns.CloseCard()
	if again then return end
	card.id, card.anchor, card.full = id, anchor, full or false
	card.title:SetText((full and "" or "Labels for ") .. ns.ColorName(id))
	card:ClearAllPoints()
	card:SetPoint(full and "TOPRIGHT" or "TOPLEFT", anchor, full and "BOTTOMRIGHT" or "BOTTOMLEFT", 0, -4)
	card:Show()
	card.note:SetShown(card.full)
	card.note:SetPerson(full and id or nil)
	ns.RefreshCard()
end
