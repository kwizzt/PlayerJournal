-- The Guilds tab: a list of every guild you met someone from, and the page of the
-- chosen one with the members you know, your PvP record against them, and
-- everything that happened with them.
local _, ns = ...
local Look = ns.Look
local Color = Look.Color

-- A guild's name that opens its page when clicked.
function ns.CreateGuildLink(parent, font)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(1, 20)
	b.text = ns.RowText(b, font or "GameFontHighlightSmall")
	b.text:SetPoint("LEFT")
	b:SetScript("OnClick", function(self) if self.guild then ns.OpenGuild(self.guild) end end)
	b:SetScript("OnEnter", function(self) self.text:SetAlpha(0.7) end)
	b:SetScript("OnLeave", function(self) self.text:SetAlpha(1) end)
	-- `width` is the room there is; a longer name is cut off.
	function b:SetGuild(guild, width)
		self.guild = guild
		self.text:SetWidth(0) -- no limit, to measure it
		self.text:SetText(guild and Color(Look.GOLD, "<" .. guild .. ">") or "")
		local w = math.max(1, math.ceil(self.text:GetStringWidth()))
		if width then w = math.max(1, math.min(w, width)) end
		self.text:SetWidth(w + 1)
		self:SetWidth(w)
		self:EnableMouse(guild ~= nil)
	end
	return b
end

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
			if not g.last or p.last > g.last then g.last, g.lastPlace = p.last, p.lastPlace end
			for _, k in ipairs({ "kills", "groupKills", "deaths", "groupDeaths" }) do g[k] = g[k] + (p[k] or 0) end
		end
	end
	return all
end

function ns.GuildInfo(name) return Collect(name)[name] or NewInfo(name) end

local function Fights(g) return g.kills + g.groupKills + g.deaths + g.groupDeaths end

local SORTS = {
	{ id = "members", label = "Most members met", key = function(g) return #g.ids end },
	{ id = "recent", label = "Last seen", key = function(g) return g.last end },
	{ id = "fights", label = "Most fights", key = Fights },
	{ id = "name", label = "A to Z" },
}

local function CurrentSort()
	for _, s in ipairs(SORTS) do if s.id == ns.db.settings.guildSort then return s end end
	return SORTS[1]
end

-- Guilds in the chosen order. `text` is part of the name, `faction` keeps one side.
function ns.ListGuilds(text, faction)
	text = text and text:lower() or ""
	local out, key = {}, CurrentSort().key
	for name, g in pairs(Collect()) do
		if (not faction or g.faction == faction) and name:lower():find(text, 1, true) then out[#out + 1] = g end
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
	return out
end

-- How often each player in `set` was in a run: id -> kind of run -> times. `side` is
-- "players" for those on your side, "foes" for those against you.
local function TimesIn(set, side)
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

-- Runs with any of the players in `set`: { run, id, members, foe }.
local function GuildRuns(set)
	local out = {}
	for runId, run in pairs(ns.db.runs) do
		local with, against = 0, 0
		for _, id in ipairs(run.players) do if set[id] then with = with + 1 end end
		for _, id in ipairs(run.foes) do if set[id] then against = against + 1 end end
		if with + against > 0 then
			out[#out + 1] = { run = run, id = runId, members = math.max(with, against), foe = against > with }
		end
	end
	return out
end

local COLUMNS = { { "kills", "you killed" }, { "groupKills", "group killed" }, { "deaths", "killed you" }, { "groupDeaths", "killed group" } }
local COL_W, ROW_H, MAX_ROWS = 92, 26, 6
local TOP = 114 -- where the page goes on below its header and the two buttons

local function Numbers(parent, font)
	local cells = {}
	for i = 1, #COLUMNS do
		local fs = ns.RowText(parent, font)
		fs:SetPoint("RIGHT", -12 - (#COLUMNS - i) * COL_W, 0)
		cells[i] = fs
	end
	return cells
end

local function Fill(cells, from)
	for i, c in ipairs(COLUMNS) do
		local v = from[c[1]] or 0
		cells[i]:SetText(Color(v > 0 and "ffffff" or "8f887a", v))
	end
end

-- What there was between you and a member, in a few words.
local function Between(p, with, against)
	local pvp = ns.PvPText(p)
	if pvp then return Color("ff8a80", (pvp:gsub("^%l", string.upper))) end
	if with then return Color("9fdcb4", "Together: " .. ns.RunsText(with)) end
	if against then return Color("ff8a80", "Against you: " .. ns.RunsText(against)) end
	local n = p.messages
	return Color(Look.GRAY, n and n .. (n == 1 and " message" or " messages") or "Crossed paths")
end

local function CreateMembers(parent)
	local list
	list = ns.CreateScrollList(parent, 30, function(row)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(20, 20)
		row.icon:SetPoint("LEFT", 8, 0)
		row.name = ns.RowText(row, "GameFontHighlight")
		row.name:SetPoint("LEFT", 36, 0)
		row.name:SetWidth(184)
		row.who = ns.RowText(row, "GameFontHighlightSmall")
		row.who:SetPoint("LEFT", 224, 0)
		row.who:SetWidth(84)
		row.seen = ns.RowText(row, "GameFontHighlightSmall")
		row.seen:SetPoint("RIGHT", -8, 0)
		row.between = ns.RowText(row, "GameFontHighlightSmall")
		row.between:SetPoint("LEFT", 312, 0)
		row.between:SetWidth(212)
	end, function(row, d)
		local p = ns.db.players[d.id]
		local tint = p and Look.Tint(d.id)
		if tint then Look.Paint(row.fill, tint, 0.4) end
		row.fill:SetShown(tint ~= nil)
		if not p then return end
		ns.FillIn(d.id)
		Look.SetIcon(row.icon, p.class or "unknown")
		row.name:SetText(ns.ColorName(d.id) .. Look.Marks(d.id, 13))
		row.who:SetText((ns.LevelText(p) or "") .. " " .. (ns.ClassName(p) or ""))
		row.between:SetText(Between(p, list.with[d.id], list.against[d.id]))
		row.seen:SetText(Color(Look.GRAY, ns.Ago(p.last)))
	end, function(d) ns.OpenPerson(d.id) end)
	return list
end

local function CreateGuildPage(parent)
	local Parts = ns.Parts
	local page = CreateFrame("Frame", nil, parent)
	page.view = "members"

	local head = CreateFrame("Frame", nil, page)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(70)
	local fill = head:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	local border = Look.Border(head, 0, 2)
	local title = ns.RowText(head, "GameFontNormalHuge")
	title:SetPoint("TOPLEFT", 16, -11)
	local facts = ns.RowText(head, "GameFontHighlight")
	facts:SetPoint("BOTTOMLEFT", 16, 12)
	local crest = head:CreateTexture(nil, "ARTWORK")
	crest:SetSize(38, 38)
	crest:SetPoint("RIGHT", -12, 0)
	local side = ns.RowText(head, "GameFontNormalLarge")
	side:SetPoint("RIGHT", crest, "LEFT", -6, 0)

	-- PvP record
	local pvp = CreateFrame("Frame", nil, page)
	pvp:SetPoint("TOPLEFT", 0, -TOP)
	pvp:SetPoint("TOPRIGHT", 0, -TOP)
	page.pvp = pvp
	local top = CreateFrame("Frame", nil, pvp)
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT", -22, 0)
	top:SetHeight(ROW_H)
	local record = ns.RowText(top, "GameFontNormal")
	record:SetPoint("LEFT", 10, 0)
	record:SetText("PvP record")
	for i, cell in ipairs(Numbers(top, "GameFontHighlightSmall")) do cell:SetText(Color(Look.GRAY, COLUMNS[i][2])) end
	pvp.list = ns.CreateScrollList(pvp, ROW_H, function(row)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(18, 18)
		row.icon:SetPoint("LEFT", 10, 0)
		row.name = ns.RowText(row, "GameFontHighlight")
		row.name:SetPoint("LEFT", 35, 0)
		row.name:SetWidth(200)
		row.cells = Numbers(row, "GameFontHighlight")
	end, function(row, d)
		local p = ns.db.players[d.id]
		if not p then return end
		row.fill:Hide()
		Look.SetIcon(row.icon, p.class or "unknown")
		row.name:SetText(ns.ColorName(d.id) .. Look.Marks(d.id, 13))
		Fill(row.cells, p)
	end, function(d) ns.OpenPerson(d.id) end)
	pvp.list:SetPoint("TOPLEFT", 0, -ROW_H)
	pvp.list:SetPoint("BOTTOMRIGHT", -22, ROW_H)
	local bottom = CreateFrame("Frame", nil, pvp)
	bottom:SetPoint("BOTTOMLEFT")
	bottom:SetPoint("BOTTOMRIGHT", -22, 0)
	bottom:SetHeight(ROW_H)
	local shade = bottom:CreateTexture(nil, "BACKGROUND")
	shade:SetAllPoints()
	shade:SetColorTexture(1, 1, 1, 0.05)
	local total = ns.RowText(bottom, "GameFontNormal")
	total:SetPoint("LEFT", 10, 0)
	total:SetText("Total")
	pvp.totals = Numbers(bottom, "GameFontHighlight")

	-- The two views
	local bar = CreateFrame("Frame", nil, page)
	bar:SetSize(628, 26)
	bar:SetPoint("TOPLEFT", 0, -80)
	page.views = {}
	for i, v in ipairs({ { "members", "Members" }, { "log", "History" } }) do
		local b = Look.Button(bar, 118, 25, v[2], function()
			page.view = v[1]
			page:Refresh()
		end)
		b:SetPoint("TOPLEFT", (i - 1) * 122, 0)
		page.views[v[1]] = b
	end
	page.members = CreateMembers(page)
	page.members:SetPoint("TOPLEFT", 0, -TOP)
	page.members:SetPoint("BOTTOMRIGHT", -22, 4)
	local filter = {}

	local function RefreshHistory()
		local set, oldest = page.set, ns.db.settings.oldest.guild
		ns.Search({ players = set, kinds = Parts.KindsOf(filter.category), oldest = oldest }, "guild", function(rows, more)
			if not filter.category then
				local edge = more and rows[#rows].t
				for _, r in ipairs(GuildRuns(set)) do
					local t = r.run.start
					if not edge or oldest and t <= edge or not oldest and t >= edge then
						rows[#rows + 1] = { k = "R", t = t, n = 0, run = r.run, r = r.id, z = r.run.place, foe = r.foe, members = r.members }
					end
				end
				table.sort(rows, oldest and ns.Oldest or ns.Newest)
			end
			page.list:Fill(Parts.WithHeadings(rows))
			page.empty:SetShown(page.view == "log" and #rows == 0)
		end)
	end
	page.order = Parts.OrderButton(bar, "guild", RefreshHistory)
	page.order:SetPoint("RIGHT")
	page.category = Parts.Dropdown(bar, 190, Parts.CategoryMenu(filter, RefreshHistory))
	page.category:SetPoint("RIGHT", page.order, "LEFT", -10, 0)
	page.list = Parts.EntryList(page, "guild", function(e)
		if e.head then
			if e.runId then Parts.ShowRun(e.runId, "log") end
		elseif e.k == "R" then
			Parts.ShowRun(e.r, "who")
		else
			ns.OpenPerson(e.p)
		end
	end)
	page.list:SetPoint("BOTTOMRIGHT", -22, 4)
	page.empty = page:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	page.empty:SetPoint("CENTER", page.list)
	page.empty:SetText("Nothing recorded here yet")

	local function ShowMembers(g, keep)
		local players, items = ns.db.players, {}
		for i, id in ipairs(g.ids) do items[i] = { id = id } end
		table.sort(items, function(a, b)
			local la, lb = players[a.id].last, players[b.id].last
			if la ~= lb then return la > lb end
			return a.id < b.id
		end)
		page.members.with, page.members.against = TimesIn(g.set, "players"), TimesIn(g.set, "foes")
		page.members:Fill(items, keep)
	end

	local function ShowHistory(g)
		-- Members you never fought are left out of the table, and guilds you never
		-- fought have none.
		local items, fights = {}, {}
		for _, id in ipairs(g.ids) do
			local p = ns.db.players[id]
			local v = ns.Fights(p) - (p.attacks or 0)
			if v > 0 then
				fights[id] = v
				items[#items + 1] = { id = id }
			end
		end
		table.sort(items, function(a, b)
			if fights[a.id] ~= fights[b.id] then return fights[a.id] > fights[b.id] end
			return a.id < b.id
		end)
		local rows = math.min(#items, MAX_ROWS)
		pvp:SetShown(rows > 0)
		pvp:SetHeight((rows + 2) * ROW_H)
		pvp.list:Fill(items, true)
		Fill(pvp.totals, g)
		page.list:SetPoint("TOPLEFT", 0, rows > 0 and -TOP - (rows + 2) * ROW_H - 10 or -TOP)
		RefreshHistory()
	end

	-- `keep` leaves the list where you scrolled it.
	function page:Refresh(keep)
		local g = ns.GuildInfo(self.guild)
		self.set = g.set
		local look = Look.Faction(g)
		Look.Paint(fill, look.fill)
		border:Paint(look.edge)
		title:SetText(Color(Look.GOLD, "<" .. self.guild .. ">"))
		local n, place = #g.ids, g.lastPlace and ns.db.places[g.lastPlace]
		facts:SetText(n == 0 and "You have not met anyone from this guild" or n .. (n == 1 and " member" or " members") .. " met since "
			.. date("%Y-%m-%d", g.first) .. ", last seen " .. ns.Ago(g.last) .. (place and " in " .. place.zone or ""))
		facts:SetWidth(430)
		crest:SetShown(g.faction ~= nil)
		if g.faction then Look.SetIcon(crest, g.faction) end
		side:SetText(g.faction and Color(look.ink, (g.faction == "Horde" and FACTION_HORDE or FACTION_ALLIANCE or g.faction):upper()) or "")

		local log = self.view == "log"
		for name, b in pairs(self.views) do b:SetOn(name == self.view, "5c4a1c", Look.GOLD) end
		self.members:SetShown(not log)
		self.list:SetShown(log)
		self.order:SetShown(log)
		self.category:SetShown(log)
		if log then
			ShowHistory(g)
		else
			pvp:Hide()
			self.empty:Hide()
			ShowMembers(g, keep)
		end
	end

	return page
end

-- The tab: the list on the left, the page of the chosen guild on the right.
function ns.CreateGuilds(page, left)
	local Parts, G = ns.Parts, {}
	local faction -- show only this side

	local function Paint(row)
		local on = G.page.guild == row.data.name
		if on then Look.Paint(row.fill, "6a5a2e", 0.5) end
		row.fill:SetShown(on)
	end

	G.search = Parts.Search(page, "Guild name", left - ns.INDENT - 2, function() G:RefreshList() end)
	G.search:SetPoint("TOPLEFT", ns.INDENT, 0)
	G.sort = Parts.Dropdown(page, 140, function(root)
		for _, s in ipairs(SORTS) do
			root:CreateRadio(s.label, function() return CurrentSort() == s end, function()
				ns.db.settings.guildSort = s.id
				G:RefreshList()
			end)
		end
	end)
	G.sort:SetPoint("TOPLEFT", 2, -27)
	G.side = Parts.Dropdown(page, 104, function(root)
		for _, s in ipairs({ { "Both sides" }, { FACTION_ALLIANCE, "Alliance" }, { FACTION_HORDE, "Horde" } }) do
			root:CreateRadio(s[1], function() return faction == s[2] end, function()
				faction = s[2]
				G:RefreshList()
			end)
		end
	end)
	G.side:SetPoint("TOPLEFT", 146, -27)

	G.list = ns.CreateScrollList(page, 42, function(row)
		row.stripe = row:CreateTexture(nil, "ARTWORK")
		row.stripe:SetPoint("TOPLEFT")
		row.stripe:SetPoint("BOTTOMLEFT")
		row.stripe:SetWidth(5)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(26, 26)
		row.icon:SetPoint("LEFT", 12, 0)
		row.right = ns.RowText(row, "GameFontHighlightSmall")
		row.right:SetPoint("TOPRIGHT", -7, -7)
		row.top = ns.RowText(row, "GameFontHighlight")
		row.top:SetPoint("TOPLEFT", 46, -6)
		row.top:SetPoint("TOPRIGHT", row.right, "TOPLEFT", -5, 1)
		row.bottom = ns.RowText(row, "GameFontHighlightSmall")
		row.bottom:SetPoint("BOTTOMLEFT", 46, 7)
	end, function(row, g)
		Paint(row)
		Look.Paint(row.stripe, Look.Faction(g).edge)
		row.icon:SetShown(g.faction ~= nil)
		if g.faction then Look.SetIcon(row.icon, g.faction) end
		row.top:SetText(Color(Look.GOLD, g.name))
		row.right:SetText(Color(Look.GOLD, #g.ids) .. Color(Look.GRAY, " met"))
		local n = Fights(g)
		row.bottom:SetText(Color(Look.GRAY, "Seen " .. ns.Ago(g.last))
			.. (n > 0 and "  " .. Color("ff8a80", n .. (n == 1 and " fight" or " fights")) or ""))
	end, function(g) G:Show(g.name) end)
	G.list:SetPoint("TOPLEFT", 0, -58)
	G.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", left, 20)
	G.count = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	G.count:SetPoint("BOTTOMLEFT", 6, 2)

	G.page = CreateGuildPage(page)
	G.page:SetPoint("TOPLEFT", left + 34, 0)
	G.page:SetPoint("BOTTOMRIGHT")
	G.none = page:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	G.none:SetPoint("CENTER", G.page)
	G.none:SetText("You have not met anyone from a guild yet")

	function G:RefreshList(keep)
		local items = ns.ListGuilds(self.search:GetText(), faction)
		-- The first time, the guild on top is open.
		if not self.page.guild and items[1] then self.page.guild = items[1].name end
		self.list:Fill(items, keep)
		self.count:SetText(#items .. (#items == 1 and " guild" or " guilds"))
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
		self.search:SetText("")
		self.page.view = "members"
		self:RefreshList()
		self:Show(name)
		self.list:ScrollToElementDataByPredicate(function(g) return g.name == name end)
	end
	return G
end
