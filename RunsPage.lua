-- The Shared runs tab: a list of the runs, and who was in the chosen one or what was said.
local _, ns = ...
local Look, ui = ns.Look, ns.ui
local Color = Look.Color
local LEFT, INDENT = ns.LEFT, ns.INDENT

local RUN_H = 38

local FILTERS = {
	{ "All shared runs" },
	{ "Dungeons and raids", { dungeon = true, raid = true, scenario = true } },
	{ "Battlegrounds and arenas", { bg = true, arena = true } },
	{ "Groups", { group = true } },
}

local function RefreshList(keep)
	local items = {}
	for i, id in ipairs(ns.ListRuns(ui.runs.kinds)) do items[i] = { id = id } end
	ui.runs.items = items
	ui.runs.list:Fill(items, keep)
	ui.runs.count:SetText(ns.Count(#items, "run"))
	ui.runs.nothing:SetShown(#items == 0 and ui.runs.id ~= nil)
	ui.runs.none:SetShown(#items == 0 and ui.runs.id == nil)
end

local function RefreshLog()
	local r = ui.runs
	if not r.id then return end
	local oldest = ns.db.settings.oldest.run
	ns.Search({ runId = r.id, kinds = ns.KindsOf(r.state.category), oldest = oldest }, "run", function(rows, more)
		r.log:FillFor(strjoin("/", tostringall(r.id, r.state.category, oldest)), ns.WithHeadings(rows, true, more, oldest))
		r.empty:SetShown(r.view == "log" and #rows == 0)
		r.empty:SetText(r.state.category and ns.NothingText(true, r.state.category) or ns.WithoutWords("No messages were saved from this run"))
	end)
end

-- "who" lists the people with their marks, labels and notes; "log" is what was said.
local function SetView(view)
	local r = ui.runs
	r.view = view
	ns.CloseCard()
	r.who:Leave()
	for v, b in pairs(r.views) do b:SetOn(v == view) end
	for _, part in ipairs({ r.people, r.log, r.order, r.category }) do part:SetShown(view == "log") end
	r.who:SetShown(view == "who")
	r.empty:Hide()
	if view == "who" then r.who:SetRun(ns.db.runs[r.id]) else RefreshLog() end
end

local function ShowPeople(run, view)
	local people = ns.BestKnown(run, run.players)
	for _, foe in ipairs(ns.BestKnown(run, run.foes)) do
		foe.foe = true
		people[#people + 1] = foe
	end
	ui.runs.people:FillFor(run.start, people)
	SetView(view)
end

local function PaintRow(row) Look.PaintRow(row, nil, nil, ui.runs.id == row.data.id) end

local function ShowRun(id, view)
	local run, r = ns.db.runs[id], ui.runs
	r.id = id
	r.detail:Show()
	r.name:SetText(ns.RunTitle(run))
	local mine = ns.db.chars[run.char]
	local place = run.kind == "group" and ns.PlaceText(run.place)
	local diff = run.diff ~= PLAYER_DIFFICULTY1 and run.diff -- "Normal" goes without saying
	r.facts:SetText(ns.RUN_KIND[run.kind] .. (diff and ", " .. diff or "") .. ", " .. ns.When(run.start)
		.. (place and " in " .. place or "") .. ", " .. ns.Duration(run) .. (mine and ", on " .. mine.name or ""))
	r.bosses:SetText(#run.bosses > 0 and "Defeated: " .. table.concat(run.bosses, ", ") or "")
	r.bar:SetPoint("TOPLEFT", 0, #run.bosses > 0 and -88 or -66)
	r.list:ForEachFrame(PaintRow)
	ShowPeople(run, view or r.view)
end

local function InList(id)
	for _, item in ipairs(ui.runs.items) do
		if item.id == id then return true end
	end
	return false
end

-- `view` is "who" or "log", or nil for the one that was open last. The run is also
-- brought into view in the list.
function ns.OpenRun(id, view)
	ns.OpenTab(ns.TAB.runs)
	local r = ui.runs
	if not InList(id) then
		r.kinds = nil
		r.filter:GenerateMenu()
		RefreshList()
	end
	ShowRun(id, view)
	r.list:ScrollToElementDataByPredicate(function(item) return item.id == id end)
end

-- The list and the open run as they are now. The first time, the latest one is open.
function ns.RefreshRuns()
	RefreshList(true)
	local r = ui.runs
	local id = r.id or r.items[1] and r.items[1].id
	if id then ShowRun(id) end
end

-- Called after a profile was deleted, which takes the player out of the open run too.
function ns.RefillRun()
	local r = ui.runs
	if r.id then ShowPeople(ns.db.runs[r.id], r.view) end
end

local function BuildList(page)
	local r = ui.runs
	r.filter = ns.CreateDropdown(page, LEFT - INDENT + 2, function(root)
		local function Get() return r.kinds end
		local function Set(kinds)
			r.kinds = kinds
			RefreshList()
		end
		for _, f in ipairs(FILTERS) do ns.AddChoice(root, f[1], f[2], Get, Set) end
	end)
	r.filter:SetPoint("TOPLEFT", INDENT - 4, 0)
	r.list = ns.CreateScrollList(page, RUN_H, function(row)
		row.top = Look.Text(row, "GameFontHighlight")
		row.top:SetPoint("TOPLEFT", 10, -5)
		row.top:SetPoint("TOPRIGHT", -8, -5)
		row.bottom = Look.Text(row, "GameFontHighlightSmall")
		row.bottom:SetPoint("BOTTOMLEFT", 10, 5)
		row.bottom:SetPoint("BOTTOMRIGHT", -6, 5)
	end, function(row, item)
		local run = ns.db.runs[item.id]
		row.top:SetText(ns.RunTitle(run))
		row.bottom:SetText(Color(Look.GRAY, ns.When(run.start) .. " · " .. ns.Count(ns.RunSize(run), "other")))
		PaintRow(row)
	end, function(item) ShowRun(item.id) end, function(row) Look.ShowCut(row, row.top) end)
	r.list:SetPoint("TOPLEFT", 0, -30)
	r.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", LEFT, 20)
	r.count = ns.CreateCount(page)
	r.nothing = ns.CreateHint(page, r.list, "No runs of this kind yet", LEFT - 40)
end

local function BuildDetail(page)
	local r = ui.runs
	local detail = CreateFrame("Frame", nil, page)
	detail:SetPoint("TOPLEFT", LEFT + 34, 0)
	detail:SetPoint("BOTTOMRIGHT")
	detail:Hide()
	r.detail = detail
	r.none = ns.CreateHint(page, r.detail, "No shared runs yet.\nDungeons, raids, battlegrounds and groups are listed here once you have been in one with other players.", 420)
	local head = CreateFrame("Frame", nil, detail)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(58)
	Look.Fill(head, Look.PLACE.fill)
	Look.Border(head, 0, 2):Paint(Look.PLACE.edge)
	r.name = Look.Text(head, "GameFontNormalLarge")
	r.name:SetPoint("TOPLEFT", 14, -11)
	r.name:SetPoint("TOPRIGHT", -14, -11)
	r.facts = head:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	r.facts:SetPoint("BOTTOMLEFT", 14, 11)
	r.bosses = Look.Text(detail, "GameFontHighlightSmall")
	r.bosses:SetPoint("TOPLEFT", 0, -68)
	r.bosses:SetPoint("TOPRIGHT", -4, -68)
	r.bosses:SetScript("OnEnter", function(self) Look.ShowCut(self, self) end) -- a whole raid is too long for a line
	r.bosses:SetScript("OnLeave", function() GameTooltip:Hide() end)

	r.bar = CreateFrame("Frame", nil, detail)
	r.bar:SetPoint("TOPLEFT", 0, -66)
	r.bar:SetSize(628, 26)
	r.views = ns.CreateViewButtons(r.bar, 128, { { "who", "Who was there" }, { "log", "Messages" } }, SetView)
	r.who = ns.CreateWho(detail)
	r.who:SetPoint("TOPLEFT", r.bar, "BOTTOMLEFT", 0, -7)
	r.who:SetPoint("BOTTOMRIGHT")
	r.order = ns.CreateOrderButton(detail, "run", RefreshLog)
	r.order:SetPoint("RIGHT", r.bar, "RIGHT", 0, 0)
	r.category = ns.CreateDropdown(detail, 190, ns.CategoryMenu(r.state, RefreshLog))
	r.category:SetPoint("RIGHT", r.order, "LEFT", -8, 0)
	r.people = ns.CreatePeopleList(detail, 206, function(item) return item.foe and Color(Look.AGAINST, "enemy") or "" end,
		function() return false end, function(item) ns.OpenPerson(item.id) end)
	r.people:SetPoint("TOPLEFT", r.bar, "BOTTOMLEFT", 0, -7)
	r.people:SetPoint("BOTTOMRIGHT", detail, "BOTTOMLEFT", 206, 4)
	r.log = ns.CreateEntryList(detail, "run", function(e)
		if not e.head and e.p ~= 0 then ns.OpenPerson(e.p) end
	end)
	r.log:SetPoint("TOPLEFT", r.bar, "BOTTOMLEFT", 230, -7)
	r.log:SetPoint("BOTTOMRIGHT", -22, 4)
	r.empty = ns.CreateHint(detail, r.log, nil, 340)
end

function ns.BuildRuns(page)
	ui.runs = { state = {}, view = "who" }
	BuildList(page)
	BuildDetail(page)
end
