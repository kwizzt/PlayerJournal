-- The debug panel: the lines of /pj status, the log of Debug.lua, and a report to copy.
local ADDON, ns = ...
local Look, Plain = ns.Look, ns.Plain
local Color = Look.Color

local WIDTH, HEIGHT = 600, 560
local EVERY = 2          -- seconds between two updates of the status
local REPORT_LINES = 150 -- the newest of the log that go into a report
local KIND = { Error = "ff6060", Travel = "86eadb", Path = "ffd100", State = "a9c8ff", Zone = "9ff0b0", Session = "b9b2a3" }

local panel

-- The report -------------------------------------------------------------------------

-- Addons whose behavior the journal depends on, by the name of their folder.
local ADDONS = { "!BugGrabber", "BugSack", "Chattynator", "OpenMap", "Spy", "TipTac", "totalRP3" }

local function Addons()
	local out = {}
	for _, name in ipairs(ADDONS) do
		if C_AddOns.IsAddOnLoaded(name) then
			out[#out + 1] = name .. " " .. (C_AddOns.GetAddOnMetadata(name, "Version") or "")
		end
	end
	local loaded = 0
	for i = 1, C_AddOns.GetNumAddOns() do
		if C_AddOns.IsAddOnLoaded(i) then loaded = loaded + 1 end
	end
	return (#out > 0 and table.concat(out, ", ") or "none the journal works with") .. " (" .. loaded .. " addons loaded in all)"
end

local function Options()
	local on, off = {}, {}
	for key, value in pairs(ns.db.settings) do
		if type(value) == "boolean" then table.insert(value and on or off, key) end
	end
	table.sort(on)
	table.sort(off)
	return "on: " .. table.concat(on, ", ") .. "; off: " .. table.concat(off, ", ")
end

local function You()
	local out = { GetNumGroupMembers() == 0 and "alone" or (IsInRaid() and "in a raid of " or "in a party of ") .. GetNumGroupMembers() }
	local inside, kind = IsInInstance()
	if inside then out[#out + 1] = "in an instance (" .. kind .. ")" end
	if InCombatLockdown() then out[#out + 1] = "in a fight" end
	if Plain(UnitIsGhost("player")) then out[#out + 1] = "a ghost" end
	if Plain(UnitOnTaxi("player")) then out[#out + 1] = "on a flight path" end
	return table.concat(out, ", ")
end

local function Clock(t) return date("%m-%d %H:%M:%S", t) end

-- Everything but what the user writes, as it is now.
local function Facts()
	local version, build, _, interface = GetBuildInfo()
	UpdateAddOnMemoryUsage()
	local out = {
		"Player Journal " .. ns.VERSION .. ", " .. math.floor(GetAddOnMemoryUsage(ADDON)) .. " KB of memory",
		"Game " .. version .. " (" .. build .. "), interface " .. interface .. ", " .. GetLocale(),
		"Time: " .. date("%Y-%m-%d %H:%M:%S"),
		"Place: " .. ns.PlaceNow() .. ", map " .. (Plain(C_Map.GetBestMapForUnit("player")) or "unknown"),
		"You: " .. You(),
		"Other addons: " .. Addons(),
		"Options " .. Options(),
		"", "STATUS",
	}
	for _, line in ipairs(ns.StatusLines(true)) do out[#out + 1] = line end

	local errors = ns.db.debug.errors
	out[#out + 1] = "\nERRORS" .. (#errors == 0 and "\nnone" or "")
	for i = #errors, 1, -1 do
		local e = errors[i]
		out[#out + 1] = Clock(e.t) .. " (" .. ns.Count(e.count, "time") .. " since " .. Clock(e.first) .. ") " .. e.text
		if e.stack then out[#out + 1] = strtrim(e.stack) end
	end

	local lines = ns.db.debug.lines
	local from = math.max(1, #lines - REPORT_LINES + 1)
	out[#out + 1] = "\nLOG, oldest first" .. (from > 1 and ", without " .. ns.Count(from - 1, "older line") or "")
	for i = from, #lines do out[#out + 1] = Clock(lines[i].t) .. " " .. lines[i].kind .. ": " .. lines[i].text end
	return table.concat(out, "\n")
end

-- The names to leave out, in small letters: whole ones, with what stands in their place,
-- and first names and surnames alone. `close` has only the single names of you and your
-- group, for texts of the game, where a word like Path is seldom a person.
local function Names()
	local names = { whole = {}, single = {}, close = {} }
	local function Add(name, as, isClose)
		names.whole[name:lower():gsub("%-", " ")] = as
		for word in name:gmatch("[^ %-]+") do
			names.single[word] = as
			if isClose then names.close[word] = as end
		end
	end
	for _, p in pairs(ns.db.players) do Add(p.name, "[player]") end
	for unit in ns.GroupUnits() do
		local name = ns.CanonName(UnitName(unit))
		if name then Add(name, "[player]", true) end
	end
	for _, c in pairs(ns.db.chars) do Add(c.name, "[you]", true) end
	return names
end

-- Letters, digits and everything outside plain English, with where it begins and ends.
local WORD = "()([%w\128-\255]+)()"

-- Takes out colors, icons and links, ids of characters, and names. A single name counts
-- with its capital, and not in the path of a file.
local function Clean(text, names, single)
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|[TA].-|[ta]", ""):gsub("|H.-|h", ""):gsub("|h", "")
		:gsub("|n", " "):gsub("|[Kk]%w*", ""):gsub("|", "/"):gsub("\\n(%u)", " %1")
	text = text:gsub("Player%-%d+%-%x+", "[player id]")
	local words = {}
	for from, word, after in text:gmatch(WORD) do words[#words + 1] = { from, word, after } end
	local out, at, i = {}, 1, 1
	while i <= #words do
		local a, b = words[i], words[i + 1]
		local as, after
		if b and text:sub(a[3], b[1] - 1):find("^[%s_%-]+$") then
			as, after = names.whole[a[2]:lower() .. " " .. b[2]:lower()], b[3]
		end
		if as then
			i = i + 1
		elseif not text:sub(a[1] - 1, a[1] - 1):find("[/\\._]") and not text:sub(a[3]):find("^[/\\_]") and not text:sub(a[3]):find("^%.%a") then
			as, after = single[a[2]], a[3]
		end
		if as then
			out[#out + 1] = text:sub(at, a[1] - 1) .. as
			at = after
		end
		i = i + 1
	end
	return table.concat(out) .. text:sub(at)
end

-- The window ------------------------------------------------------------------------

local function Small(parent, text)
	local label = Look.Text(parent, "GameFontHighlightSmall", true)
	label:SetText(Color(Look.GRAY, text))
	return label
end

local function RowText(d)
	local text = d.text:gsub("\n", " "):gsub("^Interface/AddOns/", "")
	return d.count and d.count > 1 and d.count .. " times: " .. text or text
end

local function BuildLive()
	local live = CreateFrame("Frame", nil, panel)
	live:SetPoint("TOPLEFT", 12, -38)
	live:SetPoint("BOTTOMRIGHT", -12, 12)
	live.status = Look.Text(live, "GameFontHighlightSmall", true)
	live.status:SetPoint("TOPLEFT")
	live.status:SetPoint("TOPRIGHT")
	live.status:SetSpacing(3)
	local title = Look.Text(live, "GameFontNormal")
	title:SetPoint("TOPLEFT", live.status, "BOTTOMLEFT", 0, -10)
	title:SetText("Log, newest first")

	live.list = ns.CreateScrollList(live, 17, function(row)
		row.time = Look.Text(row, "GameFontDisableSmall")
		row.time:SetPoint("LEFT", 6, 0)
		row.kind = Look.Text(row, "GameFontHighlightSmall")
		row.kind:SetPoint("LEFT", 62, 0)
		row.text = Look.Text(row, "GameFontHighlightSmall")
		row.text:SetPoint("LEFT", 116, 0)
		row.text:SetPoint("RIGHT", -4, 0)
	end, function(row, d)
		row.time:SetText(date("%H:%M:%S", d.t))
		row.kind:SetText(Color(KIND[d.kind], d.kind))
		row.text:SetText(RowText(d))
	end, nil, function(row, d)
		GameTooltip:SetOwner(row, "ANCHOR_BOTTOMLEFT")
		GameTooltip:AddLine(date("%Y-%m-%d %H:%M:%S", d.t), 0.7, 0.7, 0.7)
		GameTooltip:AddLine(d.text, 1, 1, 1, true)
		if d.stack then GameTooltip:AddLine(d.stack, 0.7, 0.7, 0.7, true) end
		GameTooltip:Show()
	end)
	live.list:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
	live.list:SetPoint("BOTTOMRIGHT", -16, 34)

	live.make = Look.Button(live, 130, 25, Color(Look.GOLD, "Make a report"), function() panel.ShowReport() end)
	live.make:SetOn(true, "7c1a10", "b0813a")
	live.make:SetPoint("BOTTOMLEFT")
	live.clear = Look.Button(live, 100, 25, "Clear the log", ns.ClearDebug)
	live.clear:SetPoint("LEFT", live.make, "RIGHT", 8, 0)
	return live
end

local function BuildReport()
	local report = CreateFrame("Frame", nil, panel)
	report:SetPoint("TOPLEFT", 12, -38)
	report:SetPoint("BOTTOMRIGHT", -12, 12)
	report:Hide()
	local ask = Small(report, "What were you doing, and what went wrong? You can leave this empty.")
	ask:SetPoint("TOPLEFT")
	ask:SetPoint("TOPRIGHT")
	local doing = CreateFrame("EditBox", nil, report, "InputBoxTemplate")
	report.doing = doing
	doing:SetSize(WIDTH - 34, 22)
	doing:SetPoint("TOPLEFT", 6, -18)
	doing:SetAutoFocus(false)
	doing:SetMaxLetters(1000)
	doing:SetScript("OnEnterPressed", doing.ClearFocus)
	local note = Small(report, "This is the whole report. Chat and the names the journal knows are left out, yours too. An error or your own words can still hold a name, so read it before you share it.")
	note:SetPoint("TOPLEFT", 0, -48)
	note:SetPoint("TOPRIGHT", 0, -48)

	local box = CreateFrame("ScrollFrame", nil, report, "InputScrollFrameTemplate")
	report.box = box
	box:SetPoint("TOPLEFT", 6, -84)
	box:SetSize(WIDTH - 36, HEIGHT - 50 - 84 - 42)
	box.CharCount:Hide()
	local edit = box.EditBox
	edit:SetWidth(WIDTH - 56)
	edit:SetFontObject("GameFontHighlightSmall")
	edit:SetMaxLetters(0)

	local text, typed, copied = "", "", false
	local function Select()
		edit:SetFocus()
		edit:HighlightText()
	end
	local function Update()
		typed = doing:GetText()
		local said = strtrim(typed)
		text = "What happened: " .. (said ~= "" and Clean(said, report.names, report.names.single) or "(not filled in)") .. "\n\n" .. report.facts
		report.hint:SetText("") -- nothing is selected anymore
		edit:SetText(text)
		edit:SetCursorPosition(0)
	end
	-- The text is for reading and copying: what is typed into it does not stay.
	edit:HookScript("OnTextChanged", function(_, byUser)
		if not byUser then return end
		edit:SetText(text)
		edit:HighlightText()
	end)
	doing:HookScript("OnTextChanged", ns.Throttle(0.3, function()
		if report:IsShown() and doing:GetText() ~= typed then Update() end
	end))

	report.copy = Look.Button(report, 130, 25, Color(Look.GOLD, "Copy the report"), function()
		Update()
		Select()
		copied = true
		report.hint:SetText(Color(Look.ANSWERED.ink, "The whole report is selected. Press " .. (IsMacClient() and "Cmd+C" or "Ctrl+C") .. ", then Escape."))
	end)
	report.copy:SetOn(true, "7c1a10", "b0813a")
	report.copy:SetPoint("BOTTOMLEFT")
	report.back = Look.Button(report, 80, 25, "Back", function() panel.ShowLive() end)
	report.back:SetPoint("LEFT", report.copy, "RIGHT", 8, 0)
	report.hint = Look.Text(report, "GameFontHighlightSmall")
	report.hint:SetPoint("LEFT", report.back, "RIGHT", 12, 0)

	function report:Fill()
		self.names = Names()
		self.facts = Clean(Facts(), self.names, self.names.close)
		if copied then doing:SetText("") end -- a new report; else you only had a look at the log
		copied = false
		Update()
	end
	return report
end

local function Build()
	panel = Look.CreateBox("PlayerJournalDebug", WIDTH, HEIGHT, -60)
	ns.debugPanel = panel
	Look.Fill(panel, "191714", 0.96)
	Look.Border(panel, 0, 2):Paint("8a6a3a")
	local title = Look.Text(panel, "GameFontNormal")
	title:SetPoint("TOPLEFT", 12, -13)
	title:SetText("Player Journal debug  " .. Color(Look.GRAY, "v" .. ns.VERSION))
	local close = Look.Button(panel, 20, 20, "x", ns.CloseDebug)
	close:SetPoint("TOPRIGHT", -8, -8)
	local live = BuildLive()
	local report = BuildReport()
	panel.live, panel.report = live, report

	local function UpdateStatus()
		if panel:IsShown() and live:IsShown() then live.status:SetText(table.concat(ns.StatusLines(), "\n")) end
	end
	local function UpdateLog()
		if not ns.db.debug or not panel:IsShown() or not live:IsShown() then return end
		if live.list:IsMouseOver() then return ns.DebugChanged() end -- later, or it takes away what you read
		live.list:Fill(ns.DebugLog(), true)
	end
	ns.DebugChanged = ns.Throttle(0.2, UpdateLog)

	function panel.ShowLive()
		report:Hide()
		live:Show()
		UpdateStatus()
		UpdateLog()
	end
	function panel.ShowReport()
		live:Hide()
		report:Show()
		report:Fill()
	end
	local ticker
	panel:SetScript("OnShow", function() ticker = C_Timer.NewTicker(EVERY, UpdateStatus) end)
	panel:SetScript("OnHide", function() ticker:Cancel() end)
end

-- Opening ----------------------------------------------------------------------------

-- Whether it was open is kept, so that it is there again after a /reload.
function ns.OpenDebug()
	if not panel then Build() end
	ns.db.debug.open = true
	panel:Show()
	panel:Raise() -- in front of the journal, where it is turned on
	panel.ShowLive()
end

function ns.CloseDebug()
	if ns.db.debug then ns.db.debug.open = nil end
	if panel then panel:Hide() end
end

-- For /pj debug and the button in the journal.
function ns.ToggleDebug()
	if not ns.db.settings.debug then
		ns.Print("The debug panel is off. Turn it on under Options, the gear at the top right of the journal.")
	elseif panel and panel:IsShown() then
		ns.CloseDebug()
	else
		ns.OpenDebug()
	end
end

ns.On("PLAYER_LOGIN", function()
	if ns.db.debug and ns.db.debug.open then ns.OpenDebug() end
end)
