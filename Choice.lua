-- Who gets a profile: the choice between the people you play with and everyone you meet.
-- A new journal asks at the first login. Options has the same choice, and each part of it.
local _, ns = ...
local Look = ns.Look
local Color = Look.Color

local WIDTH, CARD_H = 470, 74

-- `note` is for the Options page, `text` for the question.
ns.CHOICES = {
	{ key = "play", label = "People you play with",
		text = "Anyone you whisper, mail, fight, duel, group or trade with, and all in your battlegrounds. Also strangers who buff or revive you, or whom you buff.",
		note = "Those you whisper, mail, fight, duel, group, trade or share battlegrounds with." },
	{ key = "everyone", label = "Everyone you meet",
		text = "All of those, and strangers: anyone who talks near you or whom you target. Also what people you know say in General chat.",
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

local box

-- No longer asks, because you chose here or under Options.
function ns.Chosen()
	ns.db.ask = nil
	if box then box:Hide() end
end

local function CreateCard(choice, y)
	local card = Look.Button(box, WIDTH - 24, CARD_H, "", function()
		ns.SetChoice(choice.key)
		ns.Chosen()
		ns.Print("Saved: " .. choice.label:lower() .. ". You can change this under Options, the gear in the journal.")
		if ns.ui.frame and ns.ui.options:IsShown() then ns.ui.options:Refresh() end
	end)
	card:SetPoint("TOPLEFT", 12, y)
	local label = Look.Text(card, "GameFontNormal")
	label:SetPoint("TOPLEFT", 12, -11)
	label:SetText(choice.label)
	local text = Look.Text(card, "GameFontHighlightSmall", true)
	text:SetPoint("TOPLEFT", 12, -31)
	text:SetWidth(WIDTH - 48)
	text:SetSpacing(3)
	text:SetText(choice.text)
	return card
end

local function Build()
	box = Look.CreateBox("PlayerJournalChoice", WIDTH, 268, -170)
	ns.choiceBox = box
	Look.Fill(box, "191714", 0.97)
	Look.Border(box, 0, 2):Paint("8a6a3a")
	Look.SetIcon(Look.Picture(box, 26, "TOPLEFT", 12, -10), "journal")
	local title = Look.Text(box, "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 46, -15)
	title:SetText("Who should your journal remember?")
	local close = Look.Button(box, 20, 20, "x", function() box:Hide() end)
	close:SetPoint("TOPRIGHT", -8, -8)
	Look.Tip(close, "Ask me later. Until then only people you play with are saved.")
	box.cards = {}
	for i, choice in ipairs(ns.CHOICES) do box.cards[choice.key] = CreateCard(choice, -46 - (i - 1) * (CARD_H + 8)) end
	local foot = Look.Text(box, "GameFontHighlightSmall", true)
	foot:SetPoint("TOPLEFT", 12, -46 - 2 * (CARD_H + 8) - 6)
	foot:SetWidth(WIDTH - 24)
	foot:SetSpacing(3)
	foot:SetText(Color(Look.GRAY, "Either way it also saves where you and your group go, for the Journey tab. All of it stays on your computer, and you can change both under Options, the gear in the journal."))
end

-- Asks, unless you have answered.
function ns.AskChoice()
	if not ns.db.ask then return end
	if not box then Build() end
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
