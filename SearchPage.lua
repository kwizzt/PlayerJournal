-- The Search tab: messages and events of everyone, by words, player, kind, place and time.
local _, ns = ...
local ui = ns.ui

local TIMES = {
	{ "Any time" }, { "Today", 0 }, { "Last 7 days", 7 }, { "Last 30 days", 30 }, { "Last 12 months", 365 },
}

-- Midnight so many days ago, or nil for any time.
local function TimeFrom(days)
	if not days then return nil end
	local d = date("*t")
	return time({ year = d.year, month = d.month, day = d.day, hour = 0 }) - days * 86400
end

function ns.RefreshSearch()
	local s = ui.search
	local oldest = ns.db.settings.oldest.search
	s.count:SetText("Searching...")
	local text, player, state = s.text:GetText(), s.player:GetText(), s.state
	local key = strjoin("/", tostringall(text, player, state.category, state.zone, state.runName, state.days, oldest))
	ns.Search({
		text = text, player = player, kinds = ns.KindsOf(state.category),
		zone = state.zone, runName = state.runName, from = TimeFrom(state.days), oldest = oldest,
	}, "search", function(rows, more)
		s.list:FillFor(key, ns.WithHeadings(rows, false, more, oldest))
		s.empty:SetShown(#rows == 0)
		s.empty:SetText(ns.HasEntries() and ns.NothingText(true, state.category)
			or ns.WithoutWords("Nothing to search yet.\n" .. (ns.db.settings.words and "What people say to you or near you is kept here, with loot, trades, duels and fights."
				or "Loot, trades, duels and fights are kept here.")))
		s.count:SetText(more and (oldest and "Oldest " or "Newest ") .. ns.Count(#rows, "entry", "entries") .. " shown. Narrow the search to see the rest."
			or ns.Count(#rows, "entry", "entries"))
	end)
end

local function PlaceMenu(root)
	local state = ui.search.state
	local function Pick(zone, runName)
		state.zone, state.runName = zone, runName
		ns.RefreshSearch()
	end
	local function PickRun(name) Pick(nil, name) end
	root:SetScrollMode(400)
	root:CreateRadio("Everywhere", function() return not state.zone and not state.runName end, function() Pick() end)
	local zones, instances = ns.PlaceNames()
	if #instances > 0 then root:CreateTitle("Dungeons and battlegrounds") end
	for _, name in ipairs(instances) do ns.AddChoice(root, name, name, function() return state.runName end, PickRun) end
	if #zones > 0 then root:CreateTitle("Zones") end
	for _, name in ipairs(zones) do ns.AddChoice(root, name, name, function() return state.zone end, Pick) end
end

local function TimeMenu(root)
	local state = ui.search.state
	local function Get() return state.days end
	local function Set(days)
		state.days = days
		ns.RefreshSearch()
	end
	for _, t in ipairs(TIMES) do ns.AddChoice(root, t[1], t[2], Get, Set) end
end

function ns.BuildSearch(page)
	local s = { state = {} }
	ui.search = s
	s.text = ns.CreateSearchBox(page, "Words in a message", 172, ns.RefreshSearch)
	s.text:SetPoint("TOPLEFT", ns.INDENT, 0)
	s.player = ns.CreateSearchBox(page, "Player name", 120, ns.RefreshSearch)
	s.player:SetPoint("LEFT", s.text, "RIGHT", 14, 0)
	s.category = ns.CreateDropdown(page, 154, ns.CategoryMenu(s.state, ns.RefreshSearch))
	s.category:SetPoint("LEFT", s.player, "RIGHT", 8, 0)
	s.place = ns.CreateDropdown(page, 130, PlaceMenu)
	s.place:SetPoint("LEFT", s.category, "RIGHT", 6, 0)
	s.time = ns.CreateDropdown(page, 112, TimeMenu)
	s.time:SetPoint("LEFT", s.place, "RIGHT", 6, 0)
	s.order = ns.CreateOrderButton(page, "search", ns.RefreshSearch)
	s.order:SetPoint("TOPRIGHT", 0, 1)
	s.list = ns.CreateEntryList(page, "search", function(e)
		if e.head then
			if e.runId then ns.OpenRun(e.runId, "log") end
		elseif e.p ~= 0 then
			ns.OpenPerson(e.p)
		elseif e.r then
			ns.OpenRun(e.r, "log")
		end
	end)
	s.list:SetPoint("TOPLEFT", 0, -34)
	s.list:SetPoint("BOTTOMRIGHT", -22, 20)
	s.empty = ns.CreateHint(page, s.list, nil, 420)
	s.empty:Hide()
	s.count = ns.CreateCount(page)
end
