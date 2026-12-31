-- The members on the page of your own guild: everyone in it, with what you did together.
local _, ns = ...
local Look = ns.Look
local Color = Look.Color

local LONG = 21 * 86400 -- not seen for this long stands out
ns.NOT_SEEN_LONG = LONG

local FILTERS = { -- with the width of the button
	{ "all", "Everyone", 118 }, { "yes", "Grouped with", 148 }, { "never", "Never grouped", 148 }, { "long", "Not seen in 3 weeks", 180 },
}
local NAME, TOGETHER, SEEN, ONLINE = 36, 246, 418, 528 -- where the columns start
local TITLES = { { NAME, "Name" }, { TOGETHER, "Together" }, { SEEN, "Last seen by you" }, { ONLINE, "Last online" } }

local FAR = math.huge
local function Away(m) return m.online and -1 or m.hours or FAR end
local function LastSeen(m) return m.p and m.p.last or FAR end

-- A smaller key comes first.
local SORTS = {
	{ id = "online", label = "Online first", key = function(m) return m.online and 0 or 1 end },
	{ id = "together", label = "Most together", key = function(m) return -m.times end },
	{ id = "seen", label = "Longest not seen", key = LastSeen },
	{ id = "away", label = "Last online", key = Away },
	{ id = "rank", label = "Rank", key = function(m) return m.order or FAR end },
	{ id = "name", label = "A to Z", key = function() return 0 end, byName = true },
}

local function Sort(members, sort)
	table.sort(members, function(a, b)
		local ka, kb = sort.key(a), sort.key(b)
		if ka ~= kb then return ka < kb end
		if not sort.byName then
			if a.times ~= b.times then return a.times > b.times end
			if (a.p ~= nil) ~= (b.p ~= nil) then return a.p ~= nil end
			ka, kb = Away(a), Away(b)
			if ka ~= kb then return ka < kb end
		end
		return a.name < b.name
	end)
end

-- Looks up what you did with each member. Returns those the filter keeps, and how many
-- every filter would.
local function Pick(members, filter)
	local with = ns.TimesIn(ns.Roster().has, "players")
	local out, count = {}, { all = 0, yes = 0, never = 0, long = 0 }
	for _, m in ipairs(members) do
		m.p, m.runs, m.times = ns.db.players[m.id or 0], with[m.id or 0], 0
		for _, n in pairs(m.runs or {}) do m.times = m.times + n end
		local is = { all = true, yes = m.times > 0, never = m.times == 0, long = m.p ~= nil and time() - m.p.last >= LONG }
		for key, yes in pairs(is) do
			if yes then count[key] = count[key] + 1 end
		end
		if is[filter] then out[#out + 1] = m end
	end
	return out, count
end

-- The two kinds of run that say most, and the rest as a number.
local function ShortRuns(m)
	local first, shown, n = {}, 0, 0
	for _, kind in ipairs({ "raid", "dungeon", "bg", "arena", "group" }) do
		if m.runs[kind] and n < 2 then
			first[kind], n, shown = m.runs[kind], n + 1, shown + m.runs[kind]
		end
	end
	return (ns.RunsText(first) or "") .. (m.times > shown and ", +" .. m.times - shown or "")
end

local function OnlineText(m)
	if m.online then return Color("4fe08a", "Online") end
	local h = m.hours
	return Color(Look.GRAY, not h and "Offline" or h < 1 and "under 1 h ago" or h < 24 and h .. " h ago"
		or ns.Number(math.floor(h / 24)) .. " d ago")
end

local function SeenText(p)
	if not p then return Color("8f887a", "Not met yet") end
	return Color(time() - p.last >= LONG and "ffb84d" or Look.GRAY, (p.far and "heard " or "") .. ns.Ago(p.last))
end

local function MemberName(m)
	local class = RAID_CLASS_COLORS[m.class or ""]
	return class and "|c" .. class.colorStr .. m.name .. "|r" or m.name
end

local function ShowMember(row, m)
	local tip = GameTooltip
	tip:SetOwner(row, "ANCHOR_TOPLEFT")
	tip:AddLine(MemberName(m))
	local who = ns.LevelAndClass(m)
	tip:AddLine((who and "Level " .. who .. ", " or "") .. (m.rank or "Member"), 1, 1, 1)
	if m.zone then tip:AddLine(Color(Look.GRAY, (m.online and "In " or "Last in ") .. m.zone)) end
	if m.note then tip:AddLine(Color("40ff40", "Guild note: " .. m.note), 1, 1, 1, true) end
	tip:AddLine(" ")
	if ns.db.players[m.id or 0] then
		for _, line in ipairs(ns.JournalLines(m.id)) do tip:AddLine(line, 0.79, 0.77, 0.72, true) end
	else
		tip:AddLine(Color(Look.GRAY, "Not in your journal yet"))
	end
	tip:Show()
end

local function BuildRow(row)
	row.icon = Look.Picture(row, 20, "LEFT", 8, 0)
	row.name = Look.NameText(row, "GameFontHighlight")
	row.name:SetPoint("LEFT", NAME, 0)
	row.level = Look.Text(row, "GameFontHighlightSmall")
	row.level:SetPoint("RIGHT", row, "LEFT", TOGETHER - 10, 0)
	local function Column(x, width)
		local text = Look.Text(row, "GameFontHighlightSmall")
		text:SetPoint("LEFT", x, 0)
		text:SetWidth(width)
		return text
	end
	row.together = Column(TOGETHER, SEEN - TOGETHER - 6)
	row.seen = Column(SEEN, ONLINE - SEEN - 6)
	row.online = Column(ONLINE, 76)
end

local function FillRow(row, m)
	local p = ns.db.players[m.id or 0] -- may be deleted since
	Look.PaintRow(row, p and Look.Tint(m.id), 0.4)
	Look.SetClassIcon(row.icon, m)
	row.name:SetPerson(p and m.id, 176)
	if not p then
		row.name:SetWidth(176)
		row.name:SetText(MemberName(m))
	end
	row.level:SetText(Color(Look.GRAY, m.level or ""))
	row.together:SetText(m.times > 0 and Color("9fdcb4", ShortRuns(m)) or Color(Look.GRAY, "Never grouped"))
	row.seen:SetText(SeenText(p))
	row.online:SetText(OnlineText(m))
end

-- The filters, the titles and the list, below the page's header. `sort` is the menu for
-- the order. Refresh(keep) fills it and returns how many you grouped with.
function ns.CreateOwnMembers(page, bar)
	local own = CreateFrame("Frame", nil, page)
	own:SetPoint("TOPLEFT", 0, -114)
	own:SetPoint("BOTTOMRIGHT")
	local filter = "all"

	-- The order you pick is kept, but "Not seen in 3 weeks" starts with the longest.
	local function Setting() return filter == "long" and "ownLongSort" or "ownSort" end
	own.sort = ns.CreateDropdown(bar, 150, function(root)
		for _, s in ipairs(SORTS) do
			ns.AddChoice(root, s.label, s.id, function() return ns.ChosenSort(SORTS, Setting()).id end, function(id)
				ns.db.settings[Setting()] = id
				own:Refresh()
			end)
		end
	end)
	own.sort:SetPoint("RIGHT", -22, 0)

	own.filters = {}
	local x = 0
	for _, f in ipairs(FILTERS) do
		local b = Look.Button(own, f[3], 24, "", function()
			filter = f[1]
			own.sort:GenerateMenu()
			own:Refresh()
		end)
		b:SetPoint("TOPLEFT", x, 0)
		x = x + f[3] + 4
		own.filters[f[1]] = b
	end
	for _, t in ipairs(TITLES) do
		local text = Look.Text(own, "GameFontHighlightSmall")
		text:SetPoint("TOPLEFT", t[1], -33)
		text:SetText(Color(Look.GRAY, t[2]))
	end

	own.list = ns.CreateScrollList(own, 30, BuildRow, FillRow, function(m)
		if ns.db.players[m.id or 0] then ns.OpenPerson(m.id) end
	end, ShowMember)
	own.list:SetPoint("TOPLEFT", 0, -50)
	own.list:SetPoint("BOTTOMRIGHT", -22, 4)
	own.empty = ns.CreateHint(own, own.list, "Nobody here")

	function own:Refresh(keep)
		local items, count = Pick(ns.Roster().members, filter)
		Sort(items, ns.ChosenSort(SORTS, Setting()))
		for _, f in ipairs(FILTERS) do
			local b, on = self.filters[f[1]], filter == f[1]
			b.text:SetText(f[2] .. "  " .. Color(on and "ffffff" or Look.GOLD, ns.Number(count[f[1]])))
			b:SetOn(on)
		end
		self.list:Fill(items, keep)
		self.empty:SetShown(#items == 0)
		return count.yes
	end
	return own
end
