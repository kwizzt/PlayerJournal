-- Parts of the section Mages under Options: how much water and food you ask for, and in
-- which words. What is asked is decided in Ask.lua.
local _, ns = ...
local Look, ui = ns.Look, ns.ui
local Color = Look.Color

local EDGE = 16 -- left and right

-- A part with a title, and a gray text beside it.
local function CreatePart(body, title)
	local part = CreateFrame("Frame", nil, body)
	local head = ns.AddText(part, "GameFontNormal", EDGE, 9)
	head:SetText(title)
	part.about = Look.Text(part, "GameFontHighlight")
	part.about:SetPoint("LEFT", head, "RIGHT", 12, 0)
	return part
end

local NOTHING = "Nothing is asked for, because the amount is 0."

-- A gray text below the rest, which starts `y` below the top. It decides the height.
local function AddNote(part, y, width, text)
	local note = Look.Text(part, "GameFontHighlight", true)
	note:SetPoint("TOPLEFT", EDGE, -y)
	note:SetWidth(width - 2 * EDGE)
	note:SetSpacing(2)
	note:SetText(Color(Look.GRAY, text))
	function part:Place() return y + math.ceil(note:GetStringHeight()) + 9 end
end

function ns.CreateAskAmounts(page, body, width)
	local part = CreatePart(body, "What you ask for")
	part.about:SetText(Color(Look.GRAY, "Each of your characters has its own choice and amounts."))
	part.modes = {}
	for i, mode in ipairs(ns.ASK_MODES) do
		local b = Look.Button(part, 100, 25, mode.label, function() ns.SetAskMode(mode.key) end)
		b:SetPoint("TOPLEFT", EDGE + (i - 1) * 108, -34)
		part.modes[mode.key] = b
	end
	part.boxes = {}
	for i, what in ipairs({ "water", "food" }) do
		local x = 366 + (i - 1) * 178
		ns.AddText(part, "GameFontHighlight", x, 41):SetText(ns.Capital(what))
		local box = CreateFrame("EditBox", nil, part, "InputBoxTemplate")
		box:SetSize(36, 24)
		box:SetPoint("TOPLEFT", x + 50, -35)
		box.unit = ns.AddText(part, "GameFontHighlight", x + 95, 41)
		box:SetAutoFocus(false)
		box:SetNumeric(true)
		box:SetMaxLetters(2)
		box:SetScript("OnEnterPressed", box.ClearFocus)
		box:HookScript("OnTextChanged", function(self, typed)
			local amount = tonumber(self:GetText()) or 0
			if typed and amount ~= ns.AskAmount(what) then ns.SetAskAmount(what, amount) end
		end)
		box:HookScript("OnEditFocusLost", function() page:Refresh() end)
		part.boxes[what] = box
	end
	AddNote(part, 70, width, "With fewer stacks than this in your bags, you ask for the ones you are short of. 0 never asks.")

	function part:Refresh()
		for key, b in pairs(self.modes) do b:SetOn(ns.AskMode() == key) end
		for what, box in pairs(self.boxes) do
			-- While you type, an empty box stays empty.
			if not box:HasFocus() then box:SetText(tostring(ns.AskAmount(what))) end
			box.unit:SetText(ns.AskAmount(what) == 1 and "stack" or "stacks")
		end
	end
	return part
end

function ns.CreateAskWords(page, body, width)
	local part = CreatePart(body, "What you whisper")
	part.box = ns.CreateMessageBox(part, width - 2 * EDGE - 344, function(text)
		ns.db.askText = text ~= ns.ASK_TEXT and text or ""
		ns.AskChanged()
	end)
	part.box:SetPoint("TOPLEFT", EDGE + 5, -34)
	part.box:HookScript("OnEditFocusLost", function() page:Refresh() end)
	for i, add in ipairs({ { "Add the amounts", "{what}" }, { "Add their name", "{name}" } }) do
		local b = Look.Button(part, 130, 24, add[1], function()
			part.box:SetFocus()
			part.box:Insert(add[2])
		end)
		b:SetPoint("TOPRIGHT", -EDGE - 68 - (i - 1) * 138, -34)
	end
	part.test = ns.CreateTestButton(part, function()
		local mage = ns.AskExample()
		local message = ns.AskPreview(mage)
		return message and ns.TestLine(ns.InChat(message, "whisper", mage.name)) or NOTHING
	end)
	part.test:SetPoint("TOPRIGHT", -EDGE, -34)
	AddNote(part, 68, width, "{name} becomes their first name, {what} what you are short of, such as \"2 stacks of water and 1 stack of food\". Clear it to get the usual words back.")

	function part:Refresh()
		local own, box = ns.db.askText, self.box
		local shown = own ~= "" and own or box:HasFocus() and "" or ns.ASK_TEXT
		if box:GetText() ~= shown then box:SetText(shown) end
	end
	return part
end

function ns.CreateAskExample(_, body, width)
	local part = CreatePart(body, "How it looks")
	part.text = Look.Text(part, "GameFontHighlight", true)
	part.text:SetPoint("TOPLEFT", EDGE, -32)
	part.text:SetWidth(width - 2 * EDGE)
	part.text:SetSpacing(2)

	function part:Refresh()
		local mage = ns.AskExample()
		local message, have, enough = ns.AskPreview(mage)
		self.text:SetText(message and ns.InChat(message, "whisper", mage.name) or Color(Look.GRAY, NOTHING))
		self.about:SetText(Color(Look.GRAY, have .. (enough and message and ", which is enough. This asks for the full amount." or ".")))
	end
	function part:Place() return 32 + math.ceil(self.text:GetStringHeight()) + 9 end
	return part
end

-- From the button's menu and the box.
function ns.OpenAskOptions()
	ns.OpenOptions()
	ui.options:ShowPart(ui.options.main)
	ui.options:ShowSection("Mages")
end
