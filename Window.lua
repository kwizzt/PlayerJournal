-- The journal's window, its options, and the commands and keys that open it.
local _, ns = ...
local Look, ui = ns.Look, ns.ui

local WIDTH, HEIGHT = 940, 600

local OPTIONS = {
	{ "targets", "Save strangers I target" },
	{ "nearby", "Save everyone nearby (makes many profiles)" },
	{ "general", "Keep General chat from people I already met" },
	{ "guild", "Keep guild chat from people I already met" },
	{ "lootAll", "Also keep grey and white loot" },
	{ "autoTag", "Tag friends and Spy's Kill on Sight list automatically" },
	{ "hover", "Show journal info when I hover over a player or a name in chat" },
	{ "warn", "Warn me about marked players in my group" },
	{ "warnSound", "Play a sound with the warning" },
	{ "notices", "Tell me in chat when I meet someone again" },
	{ "chatIcon", "Show a journal icon in chat before people I have a history with" },
	{ "recap", "Offer who was there after a dungeon or battleground" },
	{ "finder", "Show people I know in the group finder" },
	{ "buffs", "Count buffs and revives between me and people outside my group" },
	{ "thanks", "Offer to thank strangers who buff or revive me" },
	{ "paths", "Save where I go, and where my party or raid goes" },
	{ "debug", "Debug panel, for finding bugs in Player Journal" },
}

-- `refresh` brings a page up to date when it is opened, `marked` after a mark or label
-- of someone changed while it is open.
local TABS = {
	[ns.TAB.people] = { label = "People", build = ns.BuildPeople, refresh = ns.RefreshPeople, marked = ns.RefreshPeople },
	[ns.TAB.search] = { label = "Search", build = ns.BuildSearch, refresh = ns.RefreshSearch },
	[ns.TAB.runs] = { label = "Shared runs", build = ns.BuildRuns, refresh = ns.RefreshRuns, marked = function() ui.runs.who:Refresh() end },
	[ns.TAB.guilds] = { label = "Guilds", build = ns.BuildGuilds, refresh = ns.RefreshGuilds, marked = ns.RefreshGuilds },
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

local function ShowTab(n)
	if ui.tab == n then return end
	ui.tab = n
	PanelTemplates_SetTab(ui.frame, n)
	LeavePage()
	for i, page in ipairs(ui.pages) do page:SetShown(i == n) end
	TABS[n].refresh()
end

-- Called after a mark or label changed, from any page.
function ns.PersonChanged()
	if not ui.frame then return end
	local marked = TABS[ui.tab].marked
	if marked then marked() end
	ns.RefreshCard()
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

local function SwitchDebug()
	local on = not ns.db.settings.debug
	if not on then ns.CloseDebug() end
	ns.SetDebug(on)
	if on then ns.OpenDebug() end
	ShowDebugButton()
end

local function BuildOptions(f)
	local options = CreateFrame("DropdownButton", nil, f.TitleContainer, "UIPanelIconDropdownButtonTemplate") -- a gear
	options:SetupMenu(function(_, root)
		for _, option in ipairs(OPTIONS) do
			local key = option[1]
			root:CreateCheckbox(option[2], function() return ns.db.settings[key] end, function()
				if key == "debug" then return SwitchDebug() end
				ns.db.settings[key] = not ns.db.settings[key]
				if key == "autoTag" then ns.RefreshPeople() end
			end)
		end
	end)
	options:SetPoint("RIGHT", -9, 0)
	Look.Tip(options, "Options")
end

local function BuildTab(f, i)
	local page = CreateFrame("Frame", nil, f)
	page:SetPoint("TOPLEFT", 16, -33)
	page:SetPoint("BOTTOMRIGHT", -12, 10)
	page:Hide()
	ui.pages[i] = page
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

	BuildOptions(f)
	ShowDebugButton()
	for i in ipairs(TABS) do BuildTab(f, i) end
	PanelTemplates_SetNumTabs(f, #TABS)
	PlaceTabs(f)
	for i, tab in ipairs(TABS) do tab.build(ui.pages[i]) end

	f:SetScript("OnShow", function()
		local n = ui.tab or startTab or ns.TAB.people
		ui.tab = nil
		ShowTab(n)
		if n == ns.TAB.people and ui.personId then ns.OpenPerson(ui.personId) end
	end)
	f:SetScript("OnHide", LeavePage)
end

-- Opening ------------------------------------------------------------------------

local function IsOpen() return ui.frame ~= nil and ui.frame:IsShown() end

function PlayerJournal_Toggle()
	if not ui.frame then Build() end
	ui.frame:SetShown(not ui.frame:IsShown())
end

-- Opens the window on a tab; see ns.TAB.
function ns.OpenTab(n)
	if not IsOpen() then PlayerJournal_Toggle() end
	ShowTab(n)
end

-- The entry of the player you target, or point at. Again on the same one closes it.
function PlayerJournal_OpenTarget()
	local id = ns.Snapshot("target", "target") or ns.Snapshot("mouseover", "target")
	if IsOpen() and (not id or ui.tab == ns.TAB.people and ui.personId == id) then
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

-- Commands -----------------------------------------------------------------------

local function TurnMeterOn()
	C_CVar.SetCVar("damageMeterEnabled", "1")
	ns.Print(ns.MeterOn() and "The game's damage meter is on. Players who attack you will now be saved."
		or "The game did not allow turning its damage meter on.")
end

local COMMANDS = {
	[""] = PlayerJournal_Toggle, status = ns.PrintStatus, target = PlayerJournal_OpenTarget, meter = TurnMeterOn,
	debug = ns.ToggleDebug,
}

SLASH_PLAYERJOURNAL1 = "/pj"
SLASH_PLAYERJOURNAL2 = "/playerjournal"
-- "/pj Name" opens that person, or lists the matches.
SlashCmdList.PLAYERJOURNAL = function(text)
	text = strtrim(text)
	local command = COMMANDS[text]
	if command then command() else ns.LookUp(text) end
end
