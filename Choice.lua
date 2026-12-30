-- What the journal saves: who gets a profile, the people you play with or everyone you meet,
-- and whether what they say is kept. A new journal asks both at the first login. Options has
-- the same choices.
local _, ns = ...
local Look = ns.Look
local Color = Look.Color

local WIDTH = 470

-- `note` is for the Options page, `text` for the question.
ns.CHOICES = {
	{ key = "play", label = "People you play with",
		text = "Anyone in a whisper, mail, fight, duel, trade, group or battleground with you. Also strangers who buff or revive you, or whom you buff.",
		note = "Anyone in a whisper, mail, fight, duel, trade, group or battleground with you." },
	{ key = "everyone", label = "Everyone you meet",
		text = "All of those, and strangers: anyone who talks near you or whom you target.",
		note = "The people you play with, and anyone who talks near you or whom you target." },
}
local MIXED = "The people you play with, and the strangers you tick here."

-- "play", "everyone", or nil for a mix of your own.
function ns.Choice()
	local s = ns.db.settings
	if s.talk and s.targets then return "everyone" end
	return not (s.talk or s.targets or s.nearby) and "play" or nil
end

function ns.ChoiceNote()
	for _, choice in ipairs(ns.CHOICES) do
		if choice.key == ns.Choice() then return choice.note end
	end
	return MIXED
end

-- Sets the options that belong to a choice. It deletes nothing.
function ns.SetChoice(key)
	local s, everyone = ns.db.settings, key == "everyone"
	s.talk, s.targets, s.general = everyone, everyone, everyone
	if not everyone then s.nearby = false end
end

-- The question ---------------------------------------------------------------------

local WORDS = {
	{ key = false, label = "Don't save it",
		text = "You still see who you met, when and where, and what you did together. Notes and tags work too." },
	{ key = true, label = "Save it",
		text = "Whispers, chat, emotes and mail, yours too, to read and search later." },
}

local box
local picked = {} -- who, words: what is chosen in the box

-- No longer asks, because you chose here or under Options.
function ns.Chosen()
	ns.db.ask = nil
	if box then box:Hide() end
end

local function Paint()
	for name, cards in pairs(box.cards) do
		for key, card in pairs(cards) do
			card:SetOn(picked[name] == key)
			card.dot:SetChecked(picked[name] == key)
		end
	end
end

-- One answer to the question `name`.
local function CreateCard(name, choice, x, y, width, height)
	local card = Look.Button(box, width, height, "", function()
		picked[name] = choice.key
		Paint()
	end)
	card:SetPoint("TOPLEFT", x, y)
	card.dot = CreateFrame("CheckButton", nil, card, "UIRadioButtonTemplate")
	card.dot:SetSize(16, 16)
	card.dot:SetPoint("TOPLEFT", 11, -9)
	card.dot:EnableMouse(false) -- the whole card takes the click
	local label = Look.Text(card, "GameFontNormal")
	label:SetPoint("TOPLEFT", 32, -11)
	label:SetText(choice.label)
	local text = Look.Text(card, "GameFontHighlightSmall", true)
	text:SetPoint("TOPLEFT", 12, -31)
	text:SetWidth(width - 24)
	text:SetSpacing(3)
	text:SetText(choice.text)
	box.cards[name][choice.key] = card
end

local function Question(y, text)
	local line = Look.Text(box, "GameFontHighlight")
	line:SetPoint("TOPLEFT", 12, y)
	line:SetText(text)
end

local function Start()
	ns.SetChoice(picked.who)
	ns.db.settings.words = picked.words
	ns.Chosen()
	ns.Print("Your journal has started. You can change what it saves under Options, the gear in the journal.")
	if ns.ui.frame and ns.ui.options:IsShown() then ns.ui.options:Refresh() end
end

local function Build()
	box = Look.CreateBox("PlayerJournalChoice", WIDTH, 400, -110)
	ns.choiceBox = box
	Look.Fill(box, "191714", 0.97)
	Look.Border(box, 0, 2):Paint("8a6a3a")
	Look.SetIcon(Look.Picture(box, 26, "TOPLEFT", 12, -10), "journal")
	local title = Look.Text(box, "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 46, -15)
	title:SetText("What should your journal save?")
	local close = Look.Button(box, 20, 20, "x", function() box:Hide() end)
	close:SetPoint("TOPRIGHT", -8, -8)
	Look.Tip(close, "Ask me later. Until then it saves only people you play with, and not what they say.")

	box.cards = { who = {}, words = {} }
	Question(-48, "Who should it remember?")
	CreateCard("who", ns.CHOICES[1], 12, -68, WIDTH - 24, 68)
	CreateCard("who", ns.CHOICES[2], 12, -142, WIDTH - 24, 54)
	Question(-212, "Should it also save what people say?")
	local half = (WIDTH - 32) / 2
	for i, choice in ipairs(WORDS) do CreateCard("words", choice, 12 + (i - 1) * (half + 8), -232, half, 82) end

	local foot = Look.Text(box, "GameFontHighlightSmall", true)
	foot:SetPoint("TOPLEFT", 12, -324)
	foot:SetWidth(WIDTH - 24)
	foot:SetSpacing(3)
	foot:SetText(Color(Look.GRAY, "It also saves where you and your group go, for the Journey tab. Everything stays on your computer, and you can change all of this under Options."))
	box.start = Look.Button(box, 150, 25, Color(Look.GOLD, "Start my journal"), Start)
	box.start:SetOn(true, "7c1a10", "b0813a")
	box.start:SetPoint("BOTTOMLEFT", 12, 12)
end

-- Asks, unless you have answered.
function ns.AskChoice()
	if not ns.db.ask then return end
	if not box then Build() end
	if not box:IsShown() then
		picked.who, picked.words = ns.Choice() or "play", ns.db.settings.words
		Paint()
	end
	box:Show()
end

ns.On("PLAYER_LOGIN", function()
	if not ns.db.ask then return end
	local function Ask()
		if InCombatLockdown() then
			C_Timer.After(5, Ask)
		else
			ns.AskChoice()
		end
	end
	C_Timer.After(4, Ask)
end)
