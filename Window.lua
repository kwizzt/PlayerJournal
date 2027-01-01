-- The journal's window, and the commands and keys that open it.
local _, ns = ...
local Look, ui = ns.Look, ns.ui

local WIDTH, HEIGHT = 940, 600

-- `refresh` brings a page up to date when it is opened, `marked` after a mark or label
-- of someone changed while it is open. A page that `stays` is left as it was behind the options.
local TABS = {
	[ns.TAB.people] = { label = "People", build = ns.BuildPeople, refresh = ns.ShowPeople, marked = ns.RefreshPeople },
	[ns.TAB.search] = { label = "Search", build = ns.BuildSearch, refresh = ns.RefreshSearch, stays = true },
	[ns.TAB.runs] = { label = "Shared runs", build = ns.BuildRuns, refresh = ns.RefreshRuns, marked = function() ui.runs.who:Refresh() end },
	[ns.TAB.guilds] = { label = "Guilds", build = ns.BuildGuilds, refresh = ns.ShowGuilds, marked = ns.RefreshGuilds },
	[ns.TAB.journey] = { label = "Journey", build = ns.BuildJourney, refresh = ns.RefreshJourney },
	[ns.TAB.stats] = { label = "Stats", build = ns.BuildStats, refresh = ns.RefreshStats },
}

local startTab -- the added tab that stands first and that the journal opens on, if any

-- Adds a tab of another addon. Its errors must not keep the journal from opening.
function ns.AddTab(label, build, refresh, isStart)
	assert(not ui.frame, "Player Journal: add tabs before the journal is first opened")
	TABS[#TABS + 1] = {
		label = label,
		build = function(page) securecallfunction(build, page) end,
		refresh = function() if refresh then securecallfunction(refresh) end end,
	}
	if isStart then startTab = #TABS end
end

-- Files a note that is still being written under Shared runs, and closes the card.
local function LeavePage()
	ns.CloseCard()
	ui.runs.who:Leave()
end

-- Also leaves the options, which cover the tab that is open.
local function ShowTab(n)
	if ui.tab == n and not ui.options:IsShown() then return end
	local back = ui.tab == n
	ui.tab = n
	ui.options:Hide()
	ui.gear.lit:Hide()
	PanelTemplates_SetTab(ui.frame, n)
	LeavePage()
	for i, page in ipairs(ui.pages) do page:SetShown(i == n) end
	if not (back and TABS[n].stays) then TABS[n].refresh() end
end

local function CloseOptions() ShowTab(ui.tab) end

local function ToggleOptions()
	if ui.options:IsShown() then return CloseOptions() end
	LeavePage()
	ui.pages[ui.tab]:Hide()
	PanelTemplates_SetTab(ui.frame, 0) -- none, so that every tab can be clicked
	ui.options.back.text:SetText("Back to " .. TABS[ui.tab].label)
	ui.options:Show()
	ui.gear.lit:Show()
	ui.options:Refresh()
end

-- Called after a mark or label changed, from any page.
function ns.PersonChanged()
	if not ui.frame then return end
	local marked = TABS[ui.tab].marked
	if marked then marked() end
	ns.RefreshCard()
end

-- Called after an import, which can change any page.
function ns.JournalChanged()
	if not ui.frame then return end
	ns.CloseCard()
	TABS[ui.tab].refresh()
	if ui.options:IsShown() then ui.options:Refresh() end
end

local debugButton -- opens the debug panel; made when that is first turned on

local function ShowDebugButton()
	local on = ns.db.settings.debug
	if on and not debugButton then
		debugButton = Look.Button(ui.frame.TitleContainer, 52, 17, "Debug", ns.ToggleDebug)
		debugButton:SetPoint("RIGHT", ui.version, "LEFT", -8, 0)
		ui.debugButton = debugButton
	end
	if debugButton then debugButton:SetShown(on) end
end

function ns.SwitchDebug()
	local on = not ns.db.settings.debug
	if not on then ns.CloseDebug() end
	ns.SetDebug(on)
	if on then ns.OpenDebug() end
	ShowDebugButton()
end

local function BuildGear(f)
	local gear = CreateFrame("Button", nil, f.TitleContainer)
	gear:SetSize(20, 20)
	gear:SetPoint("RIGHT", -7, 0)
	Look.SetIcon(Look.Picture(gear, 16, "CENTER"), "gear")
	Look.Highlight(gear, 0.15)
	gear.lit = Look.Fill(gear, "5c4a1c") -- while the options are open
	gear.lit:Hide()
	gear:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		GameTooltip:Hide() -- its words are for the click that was
		ToggleOptions()
	end)
	Look.Tip(gear, function() return ui.options:IsShown() and ui.options.back.text:GetText() or "Options" end)
	ui.gear = gear
end

local function CreatePage(f)
	local page = CreateFrame("Frame", nil, f)
	page:SetPoint("TOPLEFT", 16, -33)
	page:SetPoint("BOTTOMRIGHT", -12, 10)
	page:Hide()
	return page
end

local function BuildTab(f, i)
	ui.pages[i] = CreatePage(f)
	local tab = CreateFrame("Button", "PlayerJournalFrameTab" .. i, f, "PanelTabButtonTemplate")
	tab:SetID(i)
	tab:SetText(TABS[i].label)
	tab:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
		ShowTab(i)
	end)
end

local function PlaceTabs(f)
	local order = {}
	for i in ipairs(TABS) do
		if i ~= startTab then order[#order + 1] = i end
	end
	if startTab then table.insert(order, 1, startTab) end
	for n, i in ipairs(order) do
		local tab = f.Tabs[i]
		tab:ClearAllPoints()
		if n == 1 then
			tab:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 12, 2)
		else
			tab:SetPoint("TOPLEFT", f.Tabs[order[n - 1]], "TOPRIGHT", 3, 0)
		end
	end
end

local function Build()
	local f = CreateFrame("Frame", "PlayerJournalFrame", UIParent, "PortraitFrameTemplate")
	ui.frame, ui.pages = f, {}
	f:SetSize(WIDTH, HEIGHT)
	f:SetPoint("CENTER")
	f:SetTitle("Player Journal")
	-- On the title's own frame: the window's border would cover it on the window itself.
	local version = f.TitleContainer:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	version:SetPoint("RIGHT", -32, 0)
	version:SetText("v" .. ns.VERSION)
	ui.version = version
	f:SetPortraitToAsset("Interface\\AddOns\\PlayerJournal\\corner.tga")
	Look.MakeWindow(f)
	table.insert(UISpecialFrames, "PlayerJournalFrame") -- closes with Escape

	BuildGear(f)
	ns.BuildOptions(CreatePage(f), CloseOptions)
	ShowDebugButton()
	for i in ipairs(TABS) do BuildTab(f, i) end
	PanelTemplates_SetNumTabs(f, #TABS)
	PlaceTabs(f)
	for i, tab in ipairs(TABS) do tab.build(ui.pages[i]) end

	f:SetScript("OnShow", function()
		local n = ui.tab or startTab or ns.TAB.people
		ui.tab = nil
		ShowTab(n)
	end)
	f:SetScript("OnHide", LeavePage)
end

-- Opening ------------------------------------------------------------------------

local function IsOpen() return ui.frame ~= nil and ui.frame:IsShown() end

function PlayerJournal_Toggle()
	if not ui.frame then Build() end
	ui.frame:SetShown(not ui.frame:IsShown())
	if IsOpen() then ns.AskChoice() end
end

-- Opens the window on a tab; see ns.TAB.
function ns.OpenTab(n)
	if not IsOpen() then PlayerJournal_Toggle() end
	ShowTab(n)
end

-- Opens the window on the options, in front of any other.
function ns.OpenOptions()
	if not IsOpen() then PlayerJournal_Toggle() end
	if not ui.options:IsShown() then ToggleOptions() end
	ui.frame:Raise()
end

-- The entry of the player you target, or point at. Again on the same one closes it.
function PlayerJournal_OpenTarget()
	local id = ns.Snapshot("target", "target") or ns.Snapshot("mouseover", "target")
	local onPeople = IsOpen() and ui.tab == ns.TAB.people and not ui.options:IsShown()
	if IsOpen() and (not id or onPeople and ui.personId == id) then
		ui.frame:Hide()
	elseif id then
		ns.OpenPerson(id)
	else
		ns.OpenTab(ns.TAB.people)
	end
end

-- Names for the game's Key Bindings screen; the keys are in Bindings.xml.
BINDING_NAME_PLAYERJOURNAL_TARGET = "Open your target's entry"
BINDING_NAME_PLAYERJOURNAL_TOGGLE = "Open the journal"
BINDING_NAME_PLAYERJOURNAL_WATER = "Ask a mage for water and food"

-- Commands -----------------------------------------------------------------------

local function TurnMeterOn()
	C_CVar.SetCVar("damageMeterEnabled", "1")
	ns.Print(ns.MeterOn() and "The game's damage meter is on. Players who attack you will now be saved."
		or "The game did not allow turning its damage meter on.")
end

local function Help()
	ns.Print("/pj opens the journal, /pj Name opens someone's profile, /pj target that of your target.")
	ns.Print("/pj status tells how the journal is doing, /pj meter turns on the game's damage meter, to save who attacks you.")
	ns.Print("/pj water asks a mage for water and food.")
	ns.Print("/pj backup copies your journal out, or brings one back.")
end

local COMMANDS = {
	[""] = PlayerJournal_Toggle, status = ns.PrintStatus, target = PlayerJournal_OpenTarget, meter = TurnMeterOn,
	debug = ns.ToggleDebug, backup = ns.ShowBackup, water = function() PlayerJournal_AskForWater() end, food = function() PlayerJournal_AskForWater() end,
	help = Help, ["?"] = Help,
}

SLASH_PLAYERJOURNAL1 = "/pj"
SLASH_PLAYERJOURNAL2 = "/playerjournal"
-- "/pj Name" opens that person, or lists the matches.
SlashCmdList.PLAYERJOURNAL = function(text)
	text = strtrim(text)
	local command = COMMANDS[text:lower()]
	if command then command() else ns.LookUp(text) end
end
