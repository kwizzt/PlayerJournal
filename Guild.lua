-- The Guilds tab: a list of every guild you met someone from, and the page of the
-- chosen one with the members you know, your PvP record against them, and
-- everything that happened with them.
local _, ns = ...
local Look, ui = ns.Look, ns.ui
local Color = Look.Color

-- A guild's name that opens its page when clicked.
function ns.CreateGuildLink(parent, font)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(1, 20)
	b.text = Look.Text(b, font or "GameFontHighlightSmall")
	b.text:SetPoint("LEFT")
	b:SetScript("OnClick", function(self) ns.OpenGuild(self.guild) end)
	b:SetScript("OnEnter", function(self)
		self.text:SetAlpha(0.7)
		Look.ShowCut(self, self.text)
	end)
	b:SetScript("OnLeave", function(self)
		self.text:SetAlpha(1)
		GameTooltip:Hide()
	end)
	-- `width` is the room there is; a longer name is cut off. Without a guild it is empty.
	function b:SetGuild(guild, width)
		self.guild = guild
		self.text:SetWidth(0) -- no limit, to measure it
		self.text:SetText(guild and Color(Look.GOLD, "<" .. guild .. ">") or "")
		local w = math.max(1, math.min(math.ceil(self.text:GetStringWidth()), width or math.huge))
		self.text:SetWidth(w + 1)
		self:SetWidth(w)
		self:EnableMouse(guild ~= nil)
	end
	return b
end

-- What you know about guilds -----------------------------------------------------

local RECORD = {
	{ "kills", "you killed" }, { "groupKills", "group killed" }, { "deaths", "killed you" }, { "groupDeaths", "killed group" },
}

local function NewInfo(name)
	return { name = name, ids = {}, set = {}, kills = 0, groupKills = 0, deaths = 0, groupDeaths = 0 }
end

-- What you know about every guild, or only the one called `only`: name -> info.
-- Players count under the guild they were last seen in.
local function Collect(only)
	local all = {}
	for id, p in pairs(ns.db.players) do
		local name = p.guild
		if name and (not only or name == only) then
			local g = all[name]
			if not g then
				g = NewInfo(name)
				all[name] = g
			end
			g.ids[#g.ids + 1] = id
			g.set[id] = true
			g.faction = g.faction or p.faction
			g.first = math.min(g.first or p.first, p.first)
			if not g.last or p.last > g.last then g.last, g.lastPlace, g.far = p.last, p.lastPlace, p.far end
			for _, column in ipairs(RECORD) do
				local field = column[1]
				g[field] = g[field] + (p[field] or 0)
			end
		end
	end
	return all
end

function ns.GuildInfo(name) return Collect(name)[name] or NewInfo(name) end

-- Fights in the record of a guild or a player. Attacks you survived are not in it.
local function Fights(from)
	return (from.kills or 0) + (from.groupKills or 0) + (from.deaths or 0) + (from.groupDeaths or 0)
end

local SORTS = {
	{ id = "members", label = "Most members met", key = function(g) return #g.ids end },
	{ id = "recent", label = "Last seen", key = function(g) return g.last end },
	{ id = "fights", label = "Most fights", key = Fights },
	{ id = "name", label = "A to Z" },
}

-- Guilds in the chosen order, your own on top. `text` is part of the name, `faction` keeps one side.
function ns.ListGuilds(text, faction)
	text = ns.Lower(text)
	local out, key = {}, ns.ChosenSort(SORTS, "guildSort").key
	local all, own = Collect(), ns.OwnGuild()
	local mine = own and (all[own] or NewInfo(own)) -- also before you met anyone from it
	if mine then
		all[own] = nil
		mine.faction = UnitFactionGroup("player")
	end
	local function Fits(g) return (not faction or g.faction == faction) and ns.Lower(g.name):find(text, 1, true) end
	for _, g in pairs(all) do
		if Fits(g) then out[#out + 1] = g end
	end
	table.sort(out, function(a, b)
		if key then
			local va, vb = key(a), key(b)
			if va ~= vb then return va > vb end
			if a.last ~= b.last then return a.last > b.last end
		end
		local la, lb = a.name:lower(), b.name:lower()
		if la ~= lb then return la < lb end
		return a.name < b.name
	end)
	if mine and Fits(mine) then table.insert(out, 1, mine) end
	return out
end

-- How often each player in `set` was in a run: id -> kind of run -> times. `side` is
-- "players" for those on your side, "foes" for those against you.
function ns.TimesIn(set, side)
	local out = {}
	for _, run in pairs(ns.db.runs) do
		for _, id in ipairs(run[side]) do
			if set[id] then
				out[id] = out[id] or {}
				out[id][run.kind] = (out[id][run.kind] or 0) + 1
			end
		end
	end
	return out
end

local function CountIn(list, set)
	local n = 0
	for _, id in ipairs(list) do
		if set[id] then n = n + 1 end
	end
	return n
end

-- Runs with any of the players in `set`: { run, id, members, foe }.
local function GuildRuns(set)
	local out = {}
	for runId, run in pairs(ns.db.runs) do
		local with, against = CountIn(run.players, set), CountIn(run.foes, set)
		if with + against > 0 then
			out[#out + 1] = { run = run, id = runId, members = math.max(with, against), foe = against > with }
		end
	end
	return out
end

-- The page of a guild --------------------------------------------------------------

local COL_W, ROW_H, MAX_ROWS = 92, 26, 6
local TOP = 114 -- where the page goes on below its header and the two buttons

local function CreateHead(page)
	local head = CreateFrame("Frame", nil, page)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(70)
	local fill = Look.Fill(head)
	local border = Look.Border(head, 0, 2)
	local title = Look.Text(head, "GameFontNormalHuge")
	title:SetPoint("TOPLEFT", 16, -11)
	local facts = Look.Text(head, "GameFontHighlight")
	facts:SetPoint("BOTTOMLEFT", 16, 12)
	facts:SetWidth(430)
	local crest = Look.Picture(head, 38, "RIGHT", -12, 0)
	local side = Look.Text(head, "GameFontNormalLarge")
	side:SetPoint("RIGHT", crest, "LEFT", -6, 0)

	-- `roster` is given for your own guild, if the game gives its members; see ns.Roster.
	function head:SetGuild(g, mine, roster, grouped)
		local look = Look.Faction(g)
		Look.Paint(fill, look.fill)
		border:Paint(mine and Look.GOLD or look.edge)
		title:SetText(Color(Look.GOLD, "<" .. g.name .. ">"))
		if roster then
			facts:SetText("You and " .. ns.Count(#roster.members, "other") .. ", " .. roster.online .. " online. You have grouped with " .. grouped .. "."
				.. (ns.ChatLocked() and " Read " .. ns.Ago(roster.at) .. "." or ""))
		elseif mine then
			facts:SetText("The game does not give the member list here. These are the members you know.")
		elseif #g.ids == 0 then
			facts:SetText("You have not met anyone from this guild")
		else
			local place = ns.db.places[g.lastPlace or 0]
			facts:SetText(ns.Count(#g.ids, "member") .. " met since " .. ns.Day(g.first) .. ", " .. ns.LastAgo(g.last, g.far)
				.. (place and " in " .. place.zone or ""))
		end
		crest:SetShown(g.faction ~= nil)
		if g.faction then Look.SetIcon(crest, g.faction) end
		side:SetText(mine and Color(Look.GOLD, "YOUR GUILD") or g.faction and Look.FactionText(g.faction) or "")
	end
	return head
end

local function CreateCells(parent, font)
	local cells = {}
	for i = 1, #RECORD do
		cells[i] = Look.Text(parent, font)
		cells[i]:SetPoint("RIGHT", -12 - (#RECORD - i) * COL_W, 0)
	end
	return cells
end

-- `from` is a guild or a player.
local function FillCells(cells, from)
	for i, column in ipairs(RECORD) do cells[i]:SetText(Look.DimZero(from[column[1]] or 0)) end
end

-- The table of the members you fought, with a line of titles and a line of totals.
local function CreateRecord(page)
	local record = CreateFrame("Frame", nil, page)
	record:SetPoint("TOPLEFT", 0, -TOP)
	record:SetPoint("TOPRIGHT", 0, -TOP)

	local function Line(edge, text)
		local line = CreateFrame("Frame", nil, record)
		line:SetPoint(edge .. "LEFT")
		line:SetPoint(edge .. "RIGHT", -22, 0)
		line:SetHeight(ROW_H)
		local name = Look.Text(line, "GameFontNormal")
		name:SetPoint("LEFT", 10, 0)
		name:SetText(text)
		return line
	end
	for i, cell in ipairs(CreateCells(Line("TOP", "PvP record"), "GameFontHighlightSmall")) do
		cell:SetText(Color(Look.GRAY, RECORD[i][2]))
	end
	local bottom = Line("BOTTOM", "Total")
	Look.Fill(bottom, "ffffff", 0.05)
	record.totals = CreateCells(bottom, "GameFontHighlight")

	record.list = ns.CreateScrollList(record, ROW_H, function(row)
		row.fill:Hide()
		row.icon = Look.Picture(row, 18, "LEFT", 10, 0)
		row.name = Look.NameText(row, "GameFontHighlight")
		row.name:SetPoint("LEFT", 35, 0)
		row.cells = CreateCells(row, "GameFontHighlight")
	end, function(row, item)
		local p = ns.db.players[item.id]
		if not p then return end -- deleted since
		Look.SetClassIcon(row.icon, p)
		row.name:SetPerson(item.id, 200)
		FillCells(row.cells, p)
	end, function(item) ns.OpenPerson(item.id) end, function(row) Look.ShowCut(row, row.name) end)
	record.list:SetPoint("TOPLEFT", 0, -ROW_H)
	record.list:SetPoint("BOTTOMRIGHT", -22, ROW_H)

	-- Members you never fought are left out, and guilds you never fought have no table.
	-- Returns the height it takes.
	function record:SetGuild(g)
		local players, items = ns.db.players, {}
		for _, id in ipairs(g.ids) do
			local n = Fights(players[id])
			if n > 0 then items[#items + 1] = { id = id, fights = n } end
		end
		table.sort(items, function(a, b)
			if a.fights ~= b.fights then return a.fights > b.fights end
			return a.id < b.id
		end)
		self:SetShown(#items > 0)
		if #items == 0 then return 0 end
		local height = (math.min(#items, MAX_ROWS) + 2) * ROW_H
		self:SetHeight(height)
		self.list:Fill(items, true)
		FillCells(self.totals, g)
		return height
	end
	return record
end

-- What there was between you and a member, in a few words.
local function Between(p, with, against)
	local pvp = ns.PvPText(p)
	if pvp then return Color(Look.AGAINST, ns.Capital(pvp)) end
	if with then return Color("9fdcb4", "Together: " .. ns.RunsText(with)) end
	if against then return Color(Look.AGAINST, "Against you: " .. ns.RunsText(against)) end
	return Color(Look.GRAY, p.messages and ns.Count(p.messages, "message") or (p.talk or ns.MetFar(p)) and "In touch" or "Crossed paths")
end

local function CreateMembers(page)
	local list
	list = ns.CreateScrollList(page, 30, function(row)
		row.icon = Look.Picture(row, 20, "LEFT", 8, 0)
		row.name = Look.NameText(row, "GameFontHighlight")
		row.name:SetPoint("LEFT", 36, 0)
		row.who = Look.Text(row, "GameFontHighlightSmall")
		row.who:SetPoint("LEFT", 224, 0)
		row.who:SetWidth(84)
		row.seen = Look.Text(row, "GameFontHighlightSmall")
		row.seen:SetPoint("RIGHT", -8, 0)
		row.between = Look.Text(row, "GameFontHighlightSmall")
		row.between:SetPoint("LEFT", 312, 0)
		row.between:SetWidth(212)
	end, function(row, item)
		local p = ns.db.players[item.id]
		if not p then return end -- deleted since
		ns.FillIn(item.id)
		Look.PaintRow(row, Look.Tint(item.id), 0.4)
		Look.SetClassIcon(row.icon, p)
		row.name:SetPerson(item.id, 184)
		row.who:SetText(ns.LevelAndClass(p) or "")
		row.between:SetText(Between(p, list.with[item.id], list.against[item.id]))
		row.seen:SetText(Color(Look.GRAY, ns.Ago(p.last)))
	end, function(item) ns.OpenPerson(item.id) end, function(row) Look.ShowCut(row, row.name, row.between) end)
	list:SetPoint("TOPLEFT", 0, -TOP)
	list:SetPoint("BOTTOMRIGHT", -22, 4)

	function list:SetGuild(g, keep)
		local players, items = ns.db.players, {}
		for i, id in ipairs(g.ids) do items[i] = { id = id } end
		table.sort(items, function(a, b)
			local la, lb = players[a.id].last, players[b.id].last
			if la ~= lb then return la > lb end
			return a.id < b.id
		end)
		self.with, self.against = ns.TimesIn(g.set, "players"), ns.TimesIn(g.set, "foes")
		self:Fill(items, keep)
	end
	return list
end

local function CreateGuildPage(parent)
	local page = CreateFrame("Frame", nil, parent)
	page.view = "members"
	local head = CreateHead(page)
	page.pvp = CreateRecord(page)
	page.members = CreateMembers(page)

	local bar = CreateFrame("Frame", nil, page)
	bar:SetSize(628, 26)
	bar:SetPoint("TOPLEFT", 0, -80)
	page.views = ns.CreateViewButtons(bar, 118, { { "members", "Members" }, { "log", "History" } }, function(view)
		page.view = view
		page:Refresh()
	end)

	local filter = {}
	local function RefreshHistory()
		local set, oldest = page.set, ns.db.settings.oldest.guild
		ns.Search({ players = set, kinds = ns.KindsOf(filter.category), oldest = oldest }, "guild", function(rows, more)
			if not filter.category then ns.MixInRuns(rows, more, oldest, GuildRuns(set)) end
			page.list:FillFor(strjoin("/", tostringall(page.guild, filter.category, oldest)), ns.WithHeadings(rows, false, more, oldest))
			page.empty:SetShown(page.view == "log" and #rows == 0)
			page.empty:SetText(ns.NothingText(filter.category, filter.category))
		end)
	end
	page.own = ns.CreateOwnMembers(page, bar)
	page.order = ns.CreateOrderButton(bar, "guild", RefreshHistory)
	page.order:SetPoint("RIGHT")
	page.category = ns.CreateDropdown(bar, 190, ns.CategoryMenu(filter, RefreshHistory))
	page.category:SetPoint("RIGHT", page.order, "LEFT", -10, 0)
	page.list = ns.CreateEntryList(page, "guild", function(e)
		if e.head then
			if e.runId then ns.OpenRun(e.runId, "log") end
		elseif e.k == "R" then
			ns.OpenRun(e.r, "who")
		else
			ns.OpenPerson(e.p)
		end
	end)
	page.list:SetPoint("BOTTOMRIGHT", -22, 4)
	page.empty = ns.CreateHint(page, page.list)

	-- `keep` leaves the list where you scrolled it.
	function page:Refresh(keep)
		local g = ns.GuildInfo(self.guild)
		self.set = g.set
		local mine = self.guild == ns.OwnGuild()
		local roster = mine and ns.Roster()
		if mine then g.faction = UnitFactionGroup("player") end
		local log = self.view == "log"
		local grouped = roster and self.own:Refresh(keep)
		head:SetGuild(g, mine, roster, grouped)
		self.own:SetShown(roster and not log)
		self.own.sort:SetShown(roster and not log)
		for view, b in pairs(self.views) do b:SetOn(view == self.view) end
		self.members:SetShown(not log and not roster)
		for _, part in ipairs({ self.list, self.order, self.category }) do part:SetShown(log) end
		if log then
			local height = self.pvp:SetGuild(g)
			self.list:SetPoint("TOPLEFT", 0, height > 0 and -TOP - height - 10 or -TOP)
			RefreshHistory()
		else
			self.pvp:Hide()
			self.empty:Hide()
			if not roster then self.members:SetGuild(g, keep) end
		end
	end
	return page
end

-- The tab ------------------------------------------------------------------------

-- The list on the left, the page of the chosen guild on the right.
function ns.BuildGuilds(page)
	local left = ns.LEFT
	local G = {}
	ui.guilds = G
	local faction -- show only this side

	local function RefreshList() G:RefreshList() end
	G.search = ns.CreateSearchBox(page, "Guild name", left - ns.INDENT - 2, RefreshList)
	G.search:SetPoint("TOPLEFT", ns.INDENT, 0)
	G.sort = ns.CreateDropdown(page, 140, ns.SortMenu(SORTS, "guildSort", RefreshList))
	G.sort:SetPoint("TOPLEFT", 2, -27)
	G.side = ns.CreateDropdown(page, 104, function(root)
		local function Get() return faction end
		local function Set(side)
			faction = side
			G:RefreshList()
		end
		ns.AddChoice(root, "Both sides", nil, Get, Set)
		ns.AddChoice(root, FACTION_ALLIANCE, "Alliance", Get, Set)
		ns.AddChoice(root, FACTION_HORDE, "Horde", Get, Set)
	end)
	G.side:SetPoint("TOPLEFT", 146, -27)

	local function Paint(row) Look.PaintRow(row, nil, nil, G.page.guild == row.data.name) end
	G.list = ns.CreateScrollList(page, 42, function(row) 
		ns.BuildTwoLines(row, 26, 12)
		row.top:SetPoint("TOPRIGHT", row.right, "TOPLEFT", -5, 1)
	end, function(row, g)
		Paint(row)
		Look.Paint(row.stripe, Look.Faction(g).edge)
		row.icon:SetShown(g.faction ~= nil)
		if g.faction then Look.SetIcon(row.icon, g.faction) end
		row.top:SetText(Color(Look.GOLD, g.name))
		local mine = g.name == ns.OwnGuild()
		local roster = mine and ns.Roster()
		row.right:SetText(roster and Color(Look.GOLD, ns.Number(#roster.members)) .. Color(Look.GRAY, " others")
			or Color(Look.GOLD, #g.ids) .. Color(Look.GRAY, " met"))
		if mine then
			Look.Paint(row.stripe, Look.GOLD)
			row.bottom:SetText(Color(Look.GOLD, "Your guild") .. (roster and Color(Look.GRAY, ", " .. roster.online .. " online") or ""))
			return
		end
		local fights = Fights(g)
		row.bottom:SetText(Color(Look.GRAY, "Seen " .. ns.Ago(g.last))
			.. (fights > 0 and "  " .. Color(Look.AGAINST, ns.Count(fights, "fight")) or ""))
	end, function(g) G:Show(g.name) end, function(row) Look.ShowCut(row, row.top) end)
	G.list:SetPoint("TOPLEFT", 0, -58)
	G.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", left, 20)
	G.count = ns.CreateCount(page)

	G.page = CreateGuildPage(page)
	G.page:SetPoint("TOPLEFT", left + 34, 0)
	G.page:SetPoint("BOTTOMRIGHT")
	G.none = ns.CreateHint(page, G.page, "You have not met anyone from a guild yet.\nGuilds are listed here once you meet one of their members.", 420)
	G.nothing = ns.CreateHint(page, G.list, "No guild found", left - 40)

	function G:RefreshList(keep)
		local items = ns.ListGuilds(self.search:GetText(), faction)
		-- The first time, the guild on top is open.
		if not self.page.guild and items[1] then self.page.guild = items[1].name end
		self.list:Fill(items, keep)
		self.nothing:SetShown(#items == 0 and self.page.guild ~= nil)
		self.count:SetText(ns.Count(#items, "guild"))
	end

	-- The list and the page as they are now.
	function G:Refresh()
		self:RefreshList(true)
		local any = self.page.guild ~= nil
		self.page:SetShown(any)
		self.none:SetShown(not any)
		if any then self.page:Refresh(true) end
	end

	function G:Show(name)
		self.page.guild = name
		self.page:Show()
		self.none:Hide()
		self.page:Refresh()
		self.list:ForEachFrame(Paint)
	end

	-- For links from elsewhere: the guild is also brought into view in the list.
	function G:Open(name)
		faction = nil
		self.side:GenerateMenu()
		self.search:SetQuietly("")
		self.page.view = "members"
		self:RefreshList()
		self:Show(name)
		self.list:ScrollToElementDataByPredicate(function(g) return g.name == name end)
	end
end

function ns.RefreshGuilds() ui.guilds:Refresh() end

-- When the tab is opened: your guild may have changed since.
function ns.ShowGuilds()
	ns.RequestRoster()
	ns.Roster(true)
	ns.RefreshGuilds()
end

ns.On("GUILD_ROSTER_UPDATE", ns.Throttle(2, function()
	if not ui.frame or not ui.guilds.page:IsVisible() then return end
	ns.Roster(true)
	ns.RefreshGuilds()
end))

function ns.OpenGuild(name)
	ns.OpenTab(ns.TAB.guilds)
	ui.guilds:Open(name)
end
