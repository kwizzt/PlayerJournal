-- The page of a guild: who you met from it, your PvP record against them, and
-- everything that happened with its members.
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

-- What you know about a guild. Players count under the guild they were last seen in.
function ns.GuildInfo(name)
	local g = { ids = {}, set = {}, kills = 0, groupKills = 0, deaths = 0, groupDeaths = 0 }
	for id, p in pairs(ns.db.players) do
		if p.guild == name then
			g.ids[#g.ids + 1] = id
			g.set[id] = true
			g.faction = g.faction or p.faction
			g.first = math.min(g.first or p.first, p.first)
			if not g.last or p.last > g.last then g.last, g.lastPlace = p.last, p.lastPlace end
			for _, k in ipairs({ "kills", "groupKills", "deaths", "groupDeaths" }) do g[k] = g[k] + (p[k] or 0) end
		end
	end
	return g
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

function ns.CreateGuildPage(parent)
	local Parts = ns.Parts
	local page = CreateFrame("Frame", nil, parent)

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
	pvp:SetPoint("TOPLEFT", 0, -80)
	pvp:SetPoint("TOPRIGHT", 0, -80)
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

	-- History
	local bar = CreateFrame("Frame", nil, page)
	bar:SetSize(628, 26)
	local label = ns.RowText(bar, "GameFontNormal")
	label:SetPoint("LEFT")
	label:SetText("Everything with this guild")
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
			page.empty:SetShown(#rows == 0)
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
	page.list:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -6)
	page.list:SetPoint("BOTTOMRIGHT", -22, 4)
	page.empty = page:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	page.empty:SetPoint("CENTER", page.list)
	page.empty:SetText("Nothing recorded here yet")

	function page:Refresh()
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
		bar:SetPoint("TOPLEFT", 0, rows > 0 and -80 - (rows + 2) * ROW_H - 10 or -80)
		RefreshHistory()
	end

	function page:SetGuild(name)
		self.guild = name
		self:Refresh()
	end
	return page
end
