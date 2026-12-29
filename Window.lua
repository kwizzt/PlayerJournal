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

local function BuildOptions(f)
	local options = CreateFrame("DropdownButton", nil, f.TitleContainer, "UIPanelIconDropdownButtonTemplate") -- a gear
	options:SetupMenu(function(_, root)
		for _, option in ipairs(OPTIONS) do
			local key = option[1]
			root:CreateCheckbox(option[2], function() return ns.db.settings[key] end, function()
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
	f:SetPortraitToAsset("Interface\\AddOns\\PlayerJournal\\corner.tga")
	Look.MakeWindow(f)
	table.insert(UISpecialFrames, "PlayerJournalFrame") -- closes with Escape

	BuildOptions(f)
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

local function Good(text) return Look.Color("60ff60", text) end
local function Bad(text) return Look.Color("ff6060", text) end

local function PrintStatus()
	local db = ns.db
	local people, gendered = 0, 0
	for _, p in pairs(db.players) do
		people = people + 1
		if p.gender then gendered = gendered + 1 end
	end
	ns.Print(people .. " people, " .. ns.CountEntries() .. " entries.")
	local target = db.players[ns.Snapshot("target")]
	ns.Print("Gender known for " .. gendered .. " of " .. ns.Count(people, "person", "people")
		.. (target and ". Your target " .. target.name .. ": " .. (target.gender or "not known") or "") .. ".")
	ns.Print("Chat right now: " .. (ns.ChatLocked() and Bad("hidden by the game") or Good("readable"))
		.. ". Waiting to be read: " .. #db.pending
		.. ". Recovered so far: " .. db.stats.recovered .. ". Lost: " .. db.stats.lost .. ".")
	ns.Print("Attackers you survive: " .. (ns.MeterOn() and Good("saved")
		or Bad("not saved") .. ", because the game's damage meter is off. Type /pj meter to turn it on") .. ".")
	local read, deaths = db.stats.groupRead, db.stats.groupRead + db.stats.groupMissed
	ns.Print("Who killed your group members: "
		.. (deaths == 0 and "no death seen yet" or "read for " .. read .. " of " .. deaths .. " deaths") .. ".")
	local leaders, known, short = ns.FinderCounts()
	ns.Print("Group finder: " .. (leaders == 0 and "no leader's name read yet" or "read " .. ns.Count(leaders, "leader") .. ", " .. known .. " in your journal"
		.. (short > 0 and ", " .. short .. " without a surname" or "")) .. ".")
	local tried = db.stats.thanksSent + db.stats.thanksFailed
	ns.Print("Thank-you button: " .. (tried == 0 and "not used yet" or "worked " .. db.stats.thanksSent .. " of " .. ns.Count(tried, "time"))
		.. ". Buffs you gave to someone the game did not name: " .. db.stats.buffsHidden .. ".")
	local mine, others, group, seen, me = ns.PathStatus()
	ns.Print(("Paths saved: %d KB of yours, %d KB of others. Your position right now: "):format(math.ceil(mine / 1024), math.ceil(others / 1024))
		.. (me and Good("readable") .. " (" .. me .. ")" or Bad("not given by the game")) .. ". Others in your group: " .. group .. ", placed by UnitPosition: " .. seen.UnitPosition .. ", by the map: " .. seen.map .. ".")
	local move = ns.lastMove
	ns.Print("Last teleport or loading screen: " .. (move and "saved as " .. move.how .. ", after the spell " .. (move.spell or "none") or "none since you logged in") .. ".")
	local spy = ns.SpyCount()
	ns.Print("Spy's Kill on Sight list: " .. (spy and ns.Count(spy, "player") or "not found, Spy is not running") .. ".")
end

local function TurnMeterOn()
	C_CVar.SetCVar("damageMeterEnabled", "1")
	ns.Print(ns.MeterOn() and "The game's damage meter is on. Players who attack you will now be saved."
		or "The game did not allow turning its damage meter on.")
end

local COMMANDS = {
	[""] = PlayerJournal_Toggle, status = PrintStatus, target = PlayerJournal_OpenTarget, meter = TurnMeterOn,
}

SLASH_PLAYERJOURNAL1 = "/pj"
SLASH_PLAYERJOURNAL2 = "/playerjournal"
-- "/pj Name" opens that person, or lists the matches.
SlashCmdList.PLAYERJOURNAL = function(text)
	text = strtrim(text)
	local command = COMMANDS[text]
	if command then command() else ns.LookUp(text) end
end
