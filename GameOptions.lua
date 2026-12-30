-- "Player Journal" in the AddOns list of the game's own Options, with a button that opens
-- the journal's Options page. The game sizes and places the page.
local _, ns = ...
local Look = ns.Look

-- Closing the game's window later would close the journal too, so it goes first. It stays open
-- behind the journal in a fight, when addons may not close it, and while it has changes to apply.
local function Open()
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	if not InCombatLockdown() and not SettingsPanel:HasUnappliedSettings() then HideUIPanel(SettingsPanel) end
	ns.OpenOptions()
end

local function Text(page, font, x, y, text)
	local line = Look.Text(page, font, true)
	line:SetPoint("TOPLEFT", x, y)
	line:SetWidth(480)
	line:SetSpacing(4)
	line:SetText(text)
end

ns.On("PLAYER_LOGIN", function()
	local page = CreateFrame("Frame")
	page:Hide()
	Look.SetIcon(Look.Picture(page, 48, "TOPLEFT", 16, -16), "journal")
	Text(page, "GameFontNormalLarge", 76, -20, "Player Journal")
	Text(page, "GameFontHighlight", 76, -44, "The options are in the journal itself.")
	page.open = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
	page.open:SetSize(180, 26)
	page.open:SetPoint("TOPLEFT", 76, -72)
	page.open:SetText("Open the options")
	page.open:SetScript("OnClick", Open)
	Text(page, "GameFontHighlightSmall", 76, -112,
		Look.Color(Look.GRAY, "Or type /pj to open the journal, and click the gear at its top right."))
	ns.gameOptions = page
	Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(page, "Player Journal"))
end)
