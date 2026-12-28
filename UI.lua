-- The journal window: People, Search, and Shared runs.
local _, ns = ...
local Look = ns.Look
local Color, Icon = Look.Color, Look.Icon

local WIDTH, HEIGHT = 940, 600
local LEFT = 250
-- The round picture in the window's corner reaches this far into the first row of a page.
local INDENT = 46
ns.INDENT = INDENT
local PERSON_H, RUN_H, HEAD_H = 42, 38, 25
local NOTE_H, NOTE_BIG_H = 34, 170

local ui -- created the first time the window opens

-- Text helpers ---------------------------------------------------------------

local KIND_COLOR = {
	w = "ffff80ff", W = "ffff80ff", s = "ffffffff", y = "ffff4040", e = "ffff8040", E = "ffff8040",
	p = "ffaaaaff", r = "ffff7f00", i = "ffff7f00", g = "ff40ff40", c = "ffffc0c0",
	m = "ffffd100", M = "ffffd100", t = "ff80d0ff", d = "ffff6060", l = "ffe6cc80", x = "ff999999", h = "ff888888",
	k = "ff60ff60", K = "ffa0e0a0", v = "ffff3030", V = "ffff5050", a = "ffff9060",
	R = "ff80ffb0",
}

-- "Level and class", as short as a list needs it.
local function LevelText(p) return p.high and "??" or p.level end
ns.LevelText = LevelText

local function ClassColor(p)
	local color = p.class and RAID_CLASS_COLORS[p.class]
	return color and color.colorStr or "ffffffff"
end

local function ColorName(id)
	if id == 0 then return "|cffd6d0c3You|r" end
	local p = ns.db.players[id]
	if not p then return "|cff888888(deleted)|r" end
	return "|c" .. ClassColor(p) .. p.name .. "|r"
end
ns.ColorName = ColorName

local function ClassName(p)
	return p.class and "|c" .. ClassColor(p) .. (LOCALIZED_CLASS_NAMES_MALE[p.class] or p.class) .. "|r"
end
ns.ClassColor, ns.ClassName = ClassColor, ClassName

local function PlaceText(id)
	local pl = id and ns.db.places[id]
	if not pl then return nil end
	return pl.sub and (pl.sub .. ", " .. pl.zone) or pl.zone
end
ns.PlaceText = PlaceText

local function RunText(run)
	local name = run.kind == "group" and "Group" or run.name
	if run.result then name = name .. " (" .. run.result .. ")" end
	return name
end

local function When(t) return date("%Y-%m-%d %H:%M", t) end

local function Ago(t)
	local s = time() - t
	if s < 60 then return "just now" end
	if s < 3600 then return math.floor(s / 60) .. " min ago" end
	if s < 86400 then return math.floor(s / 3600) .. " h ago" end
	if s < 86400 * 60 then return math.floor(s / 86400) .. " d ago" end
	return date("%Y-%m-%d", t)
end
ns.Ago = Ago

local function Duration(run)
	local m = math.max(1, math.floor((run.stop - run.start) / 60 + 0.5))
	return m < 60 and (m .. " min") or string.format("%d h %02d min", math.floor(m / 60), m % 60)
end
ns.Duration = Duration

-- Entry lists ----------------------------------------------------------------

-- Turns entries into list items: a heading for each place and day, with the
-- entries from there below it. Inside one shared run (`inRun`) the headings are
-- the parts of the dungeon; elsewhere a dungeon or battleground is one place.
local function WithHeadings(entries, inRun)
	local items, last = {}, nil
	for _, e in ipairs(entries) do
		local run = e.r and ns.db.runs[e.r]
		if inRun or run and run.kind == "group" then run = nil end
		local day = date("%Y-%m-%d", e.t)
		local key = (run and "r" .. e.r or "z" .. (e.z or 0)) .. "/" .. day
		if key ~= last then
			last = key
			local head = { head = true, day = day }
			if run then
				head.runId, head.name = e.r, run.name
				head.rest = " · " .. ns.RUN_KIND[run.kind] .. (run.result and ", " .. run.result:lower() or "") .. ", " .. Duration(run)
			else
				local pl = e.z and ns.db.places[e.z]
				head.name = pl and (pl.sub or pl.zone) or "Unknown place"
				head.rest = pl and pl.sub and ", " .. pl.zone or ""
			end
			items[#items + 1] = head
		end
		items[#items + 1] = e
	end
	return items
end

local function Label(e)
	if e.k == "R" then return Color("80ffb0", ns.RUN_KIND[e.run.kind]) end
	local base, channel = e.k:match("^(.)/?(.*)$")
	return "|c" .. (KIND_COLOR[base] or "ffffffff") .. (channel ~= "" and channel or ns.KIND[base] or base) .. "|r"
end

local function EntryText(e)
	if e.k == "R" then
		if e.members then
			return Color(Look.GRAY, e.members .. (e.members == 1 and " member" or " members") .. (e.foe and " against you" or " with you") .. ", " .. Duration(e.run))
		end
		return Color(Look.GRAY, (e.foe and "You were opponents" or e.run.kind == "group" and "You grouped up" or "You were in this together")
			.. ", " .. Duration(e.run))
	end
	if e.k == "x" then return Color(Look.GRAY, "You saw each other here") end
	if e.k == "h" then return Color(Look.GRAY, e.text) end
	local text = e.text:gsub("\\n", " ")
	if e.k == "v" or e.k == "V" then
		text = text:gsub(" %((level (%S+) against (%d+))%)$", function(all, killer, victim)
			local far = killer == "??" or tonumber(killer) - tonumber(victim) >= ns.GANK_GAP
			return "  " .. Color(far and Look.MARK.ganker.hex or Look.GRAY, all)
		end)
	end
	return text
end

-- Where each part of an entry goes, per page. `name` is the width of the name
-- column, `text` where the message starts; stacked entries put it on a second line.
local COLUMNS = {
	person = { width = 606, label = 48, labelWidth = 104, text = 158 },
	search = { width = 890, name = 48, nameWidth = 186, label = 240, labelWidth = 92, text = 338 },
	guild = { width = 606, name = 48, nameWidth = 176, label = 230, labelWidth = 90, text = 324 },
	run = { width = 376, name = 48, nameWidth = 210, label = 262, labelWidth = 106, text = 8, stacked = true },
}

local MAX_LINES, LINE_H = 6, 14
local ruler

-- Long messages wrap, so each entry has its own height. Only texts that might
-- not fit on one line are measured.
local function EntryHeight(e, col)
	if e.head then return HEAD_H end
	if e.h then return e.h end
	local text, width = EntryText(e), col.width - col.text - 8
	local h = LINE_H
	local plain = text:gsub("|H.-|h", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|[rh]", "")
	if #plain > width / 9 then
		ruler:SetWidth(width)
		ruler:SetText(text)
		h = math.max(LINE_H, math.min(math.ceil(ruler:GetStringHeight()), MAX_LINES * LINE_H))
	end
	e.h = h + (col.stacked and 28 or 12)
	return e.h
end

local function CreateScrollList(parent, extent, build, init, onClick, onEnter)
	local box = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
	local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 6, -2)
	bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 6, 2)
	-- The bar is beside the list, not in it, so it has to be hidden along with it.
	box:HookScript("OnShow", function() bar:Show() end)
	box:HookScript("OnHide", function() bar:Hide() end)
	local back = box:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0, 0, 0, 0.25)
	local view = CreateScrollBoxListLinearView()
	if type(extent) == "function" then
		view:SetElementExtentCalculator(function(_, data) return extent(data) end)
	else
		view:SetElementExtent(extent)
	end
	-- Only the rows you can see are created; scrolling reuses them.
	view:SetElementInitializer("Button", function(row, data)
		if not row.made then
			row.made = true
			row.fill = row:CreateTexture(nil, "BACKGROUND")
			row.fill:SetAllPoints()
			local hl = row:CreateTexture(nil, "HIGHLIGHT")
			hl:SetAllPoints()
			hl:SetColorTexture(1, 1, 1, 0.08)
			local line = row:CreateTexture(nil, "BORDER")
			line:SetPoint("BOTTOMLEFT")
			line:SetPoint("BOTTOMRIGHT")
			line:SetHeight(1)
			line:SetColorTexture(1, 1, 1, 0.07)
			build(row)
			row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			row:SetScript("OnClick", function(self, button) if onClick then onClick(self.data, button) end end)
			row:SetScript("OnEnter", function(self) if onEnter then onEnter(self, self.data) end end)
			row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		end
		row.data = data
		init(row, data)
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
	function box:Fill(items, keep)
		self:SetDataProvider(CreateDataProvider(items), keep and ScrollBoxConstants.RetainScrollPosition or nil)
	end
	return box
end
ns.CreateScrollList = CreateScrollList

local function RowText(row, font, wrap)
	local fs = row:CreateFontString(nil, "ARTWORK", font)
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(wrap or false)
	return fs
end
ns.RowText = RowText

local function EntryTooltip(row, e)
	if e.head then return end
	GameTooltip:SetOwner(row, "ANCHOR_TOPLEFT")
	if e.k == "R" then
		GameTooltip:AddLine(RunText(e.run))
		GameTooltip:AddLine(When(e.run.start) .. ", " .. Duration(e.run), 0.8, 0.8, 0.8)
		if #e.run.bosses > 0 then
			GameTooltip:AddLine("Defeated: " .. table.concat(e.run.bosses, ", "), 1, 1, 1, true)
		end
		GameTooltip:AddLine("Click to open this run", 0.5, 0.8, 1)
	else
		local item = e.k == "l" and e.text:match("|H(item:.-)|h")
		if item then
			GameTooltip:SetHyperlink(item)
			GameTooltip:AddLine(" ")
		else
			GameTooltip:AddLine((e.text ~= "" and e.text or "You saw each other here"):gsub("\\n", "\n"), 1, 1, 1, true)
		end
		GameTooltip:AddLine(When(e.t) .. (e.l and e.p ~= 0 and ", at level " .. e.l or ""), 0.8, 0.8, 0.8)
		local where = PlaceText(e.z)
		local x, y = e.xy:match("^(%d+):(%d+)$")
		if where then
			GameTooltip:AddLine(where .. (x and string.format(" (%.1f, %.1f)", x / 10, y / 10) or ""), 0.8, 0.8, 0.8)
		end
		local run = e.r and ns.db.runs[e.r]
		if run then GameTooltip:AddLine(ns.RUN_KIND[run.kind] .. ": " .. RunText(run), 0.8, 0.8, 0.8) end
		local mine = e.c and ns.db.chars[e.c]
		if mine and #ns.db.chars > 1 then GameTooltip:AddLine("On " .. mine.name, 0.8, 0.8, 0.8) end
	end
	GameTooltip:Show()
end

local function CreateEntryList(parent, page, onClick)
	local col = COLUMNS[page]
	local function Build(row)
		row.edge = row:CreateTexture(nil, "BORDER")
		row.edge:SetPoint("TOPLEFT")
		row.edge:SetPoint("TOPRIGHT")
		row.edge:SetHeight(1)
		Look.Paint(row.edge, Look.PLACE.edge)
		row.day = RowText(row, "GameFontHighlightSmall")
		row.day:SetPoint("RIGHT", -10, 0)
		row.place = RowText(row, "GameFontHighlight")
		row.place:SetPoint("LEFT", 8, 0)
		row.place:SetPoint("RIGHT", row.day, "LEFT", -8, 0)
		row.time = RowText(row, "GameFontHighlightSmall")
		row.time:SetPoint("TOPLEFT", 8, -7)
		row.label = RowText(row, "GameFontHighlightSmall")
		row.label:SetPoint("TOPLEFT", col.label, -7)
		row.label:SetWidth(col.labelWidth)
		row.name = RowText(row, "GameFontHighlight")
		row.name:SetPoint("TOPLEFT", col.name or 0, -6)
		row.name:SetWidth(col.nameWidth or 1)
		row.text = RowText(row, "GameFontHighlight", true)
		row.text:SetPoint("TOPLEFT", col.text, col.stacked and -23 or -6)
		row.text:SetWidth(col.width - col.text - 8)
		row.text:SetMaxLines(MAX_LINES)
	end
	local function Init(row, e)
		local head = e.head == true
		if head then
			Look.Paint(row.fill, Look.PLACE.fill)
			row.place:SetText(Icon("pin", 14) .. " " .. Color(Look.PLACE.ink, e.name) .. Color(Look.PLACE.sub, e.rest))
			row.day:SetText(Color(Look.PLACE.sub, e.day))
		else
			row.time:SetText(Color(Look.GRAY, date("%H:%M", e.t)))
			row.label:SetText(Label(e))
			row.text:SetText(EntryText(e))
			if col.name then
				local p = ns.db.players[e.p]
				row.name:SetText((e.k == "h" or e.k == "R") and "" or (p and Icon(p.class or "unknown", 15) .. " " or "")
					.. ColorName(e.p) .. (p and Look.Marks(e.p, 13) or ""))
			end
		end
		row.fill:SetShown(head)
		row.edge:SetShown(head)
		row.place:SetShown(head)
		row.day:SetShown(head)
		row.time:SetShown(not head)
		row.label:SetShown(not head)
		row.text:SetShown(not head)
		row.name:SetShown(not head and col.name ~= nil)
	end
	return CreateScrollList(parent, function(e) return EntryHeight(e, col) end, Build, Init, onClick, EntryTooltip)
end

-- People lists -----------------------------------------------------------------

local function BuildPerson(row)
	row.stripe = row:CreateTexture(nil, "ARTWORK")
	row.stripe:SetPoint("TOPLEFT")
	row.stripe:SetPoint("BOTTOMLEFT")
	row.stripe:SetWidth(5)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(28, 28)
	row.icon:SetPoint("LEFT", 11, 0)
	row.right = RowText(row, "GameFontHighlightSmall")
	row.right:SetPoint("TOPRIGHT", -7, -7)
	row.top = RowText(row, "GameFontHighlight")
	row.top:SetPoint("TOPLEFT", 46, -6)
	row.top:SetPoint("TOPRIGHT", row.right, "TOPLEFT", -5, 1)
	row.bottom = RowText(row, "GameFontHighlightSmall")
	row.bottom:SetPoint("BOTTOMLEFT", 46, 7)
	row.guild = ns.CreateGuildLink(row)
	row.guild:SetPoint("LEFT", row.bottom, "RIGHT", 7, 0)
end

local function PaintPerson(row)
	local d = row.data
	if not ns.db.players[d.id] then return row.fill:Hide() end
	local tint = Look.Tint(d.id)
	if d.main and ui.personId == d.id then
		Look.Paint(row.fill, "6a5a2e", 0.5)
	elseif tint then
		Look.Paint(row.fill, tint, 0.4)
	end
	row.fill:SetShown(tint ~= nil or d.main and ui.personId == d.id or false)
end

local function InitPerson(row, d)
	local p = ns.db.players[d.id]
	PaintPerson(row)
	row.icon:SetShown(p ~= nil)
	row.stripe:SetShown(p ~= nil)
	if not p then
		row.top:SetText("") row.bottom:SetText("") row.right:SetText("") row.guild:SetGuild(nil)
		return
	end
	ns.FillIn(d.id)
	Look.Paint(row.stripe, Look.Faction(p).edge)
	Look.SetIcon(row.icon, p.class or "unknown")
	row.top:SetText(ColorName(d.id) .. Look.Marks(d.id, 13))
	local right = ""
	if d.foe then
		right = Color("ff8a80", "opponent")
	elseif d.main then
		local show = ns.CurrentSort().show
		right = show and Color(Look.GOLD, show(p)) or Color(Look.GRAY, Ago(p.last))
	end
	row.right:SetText(right)
	local bits = {}
	bits[1] = LevelText(p)
	bits[#bits + 1] = ClassName(p)
	if #bits == 0 then bits[1] = Color(Look.GRAY, "Level and class not known yet") end
	row.bottom:SetText(table.concat(bits, " "))
	row.guild:SetGuild(p.guild, LEFT - 60 - row.bottom:GetStringWidth())
end

local function CreatePeopleList(parent, onClick)
	return CreateScrollList(parent, PERSON_H, BuildPerson, InitPerson, onClick)
end

-- Controls --------------------------------------------------------------------

local function CreateSearch(parent, hint, width, changed)
	local box = CreateFrame("EditBox", nil, parent, "SearchBoxTemplate")
	box:SetSize(width, 22)
	box.Instructions:SetText(hint)
	local run = ns.Throttle(0.25, changed)
	box:HookScript("OnTextChanged", function() run() end)
	return box
end

local function CreateDropdown(parent, width, build)
	local dd = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	dd:SetWidth(width)
	dd:SetupMenu(function(_, root) build(root) end)
	return dd
end

local function CategoryMenu(state, changed)
	return function(root)
		local function Is(key) return state.category == key end
		local function Set(key) state.category = key changed() end
		root:CreateRadio("Everything", function() return state.category == nil end, function() Set(nil) end)
		for _, c in ipairs(ns.CATEGORIES) do root:CreateRadio(c.label, Is, Set, c.key) end
	end
end

local function KindsOf(category)
	for _, c in ipairs(ns.CATEGORIES) do
		if c.key == category then return c.kinds end
	end
end

local TIMES = {
	{ "Any time" }, { "Today", 0 }, { "Last 7 days", 7 }, { "Last 30 days", 30 }, { "Last 12 months", 365 },
}

local function TimeFrom(days)
	if not days then return nil end
	local d = date("*t")
	return time({ year = d.year, month = d.month, day = d.day, hour = 0 }) - days * 86400
end

-- Newest or oldest first, remembered per page.
local function CreateOrderButton(parent, page, changed)
	local b
	local function Show()
		b.text:SetText(ns.db.settings.oldest[page] and "Oldest first" or "Newest first")
		if ns.db.settings.oldest[page] then
			b.arrow:SetTexCoord(0, 1, 1, 0)
		else
			b.arrow:SetTexCoord(0, 1, 0, 1)
		end
	end
	b = Look.Button(parent, 136, 24, "", function()
		ns.db.settings.oldest[page] = not ns.db.settings.oldest[page]
		Show()
		changed()
	end)
	b:SetOn(true, "4a3b17", "b79a5a")
	b.arrow = b:CreateTexture(nil, "ARTWORK")
	b.arrow:SetSize(9, 9)
	b.arrow:SetPoint("RIGHT", b.text, "LEFT", -4, 0)
	b.arrow:SetAtlas("auctionhouse-ui-sortarrow")
	Show()
	return b
end

-- People ------------------------------------------------------------------------

local ShowTab, ShowPerson, ShowRun, Open

-- For the pages in other files.
ns.Parts = {
	EntryList = CreateEntryList, Search = CreateSearch, Dropdown = CreateDropdown, CategoryMenu = CategoryMenu, KindsOf = KindsOf,
	OrderButton = CreateOrderButton, WithHeadings = WithHeadings,
	ShowRun = function(...) ShowRun(...) end,
}

local function RefreshPeople(keep)
	local items = {}
	for i, id in ipairs(ns.ListPlayers(ui.peopleSearch:GetText(), ui.only, ui.label, ui.onlyThese)) do items[i] = { id = id, main = true } end
	ui.peopleList:Fill(items, keep)
	ui.peopleCount:SetText(#items .. (#items == 1 and " person" or " people")
		.. (ui.onlyThese and " you met before" or ui.label and " with this label" or ""))
	ui.peopleAll:SetShown(ui.onlyThese ~= nil)
	for mark, b in pairs(ui.onlyButtons) do b:SetOn(ui.only == mark, "5c4a1c", Look.GOLD) end
end

local function RefreshTimeline()
	local id = ui.personId
	if not id or not ns.db.players[id] then return end
	local text = ui.personSearch:GetText()
	local oldest = ns.db.settings.oldest.person
	ns.Search({ playerId = id, text = text, kinds = KindsOf(ui.personFilter.category), oldest = oldest }, "person", function(rows, more)
		if not ui.personFilter.category and text == "" then
			-- Runs outside the part of the history that is shown are left out.
			local edge = more and rows[#rows].t
			for _, r in ipairs(ns.RunsWith(id)) do
				local t = r.run.start
				if not edge or oldest and t <= edge or not oldest and t >= edge then
					rows[#rows + 1] = { k = "R", t = t, n = 0, run = r.run, r = r.id, z = r.run.place, foe = r.foe, p = id }
				end
			end
			table.sort(rows, oldest and ns.Oldest or ns.Newest)
		end
		ui.timeline:Fill(WithHeadings(rows))
		ui.timelineEmpty:SetShown(#rows == 0)
	end)
end

-- "3 dungeons, 1 group" or nil for the runs on the same side, and the same for those
-- against each other. `before` leaves out what you are doing now.
function ns.Together(id, before)
	local with, against = {}, {}
	for _, r in ipairs(ns.RunsWith(id)) do
		if not before or r.id ~= ns.groupRun and r.id ~= ns.instanceRun then
			local n = r.foe and against or with
			n[r.run.kind] = (n[r.run.kind] or 0) + 1
		end
	end
	return ns.RunsText(with), ns.RunsText(against)
end

-- "2 dungeons, 1 group" from times per kind of run, or nil.
function ns.RunsText(n)
	local out = {}
	for _, c in ipairs({
		{ "dungeon", "dungeon", "dungeons" }, { "raid", "raid", "raids" },
		{ "bg", "battleground", "battlegrounds" }, { "arena", "arena match", "arena matches" },
		{ "group", "group", "groups" },
	}) do
		local v = n[c[1]]
		if v then out[#out + 1] = v .. " " .. (v == 1 and c[2] or c[3]) end
	end
	return #out > 0 and table.concat(out, ", ") or nil
end

-- "killed by you 2, attacked you 1", or nil.
function ns.PvPText(p)
	local out = {}
	for _, c in ipairs({
		{ p.kills, "killed by you " }, { p.groupKills, "by your group " },
		{ p.deaths, "killed you " }, { p.groupDeaths, "killed your group " }, { p.attacks, "attacked you " },
	}) do
		if c[1] then out[#out + 1] = c[2] .. c[1] end
	end
	return #out > 0 and table.concat(out, ", ") or nil
end

-- "Level 23 Human Warrior".
function ns.WhoText(p)
	local who = {}
	if LevelText(p) then who[1] = "Level " .. LevelText(p) end
	who[#who + 1] = p.race
	who[#who + 1] = ClassName(p)
	return #who > 0 and table.concat(who, " ") or Color(Look.GRAY, "Level and class not known yet")
end

local function PersonFacts(id, p)
	local first = "First met " .. When(p.first)
	if PlaceText(p.firstPlace) then first = first .. " in " .. PlaceText(p.firstPlace) end
	if p.levels and p.levels[2] and p.levels[2] ~= p.level then first = first .. " at level " .. p.levels[2] end
	if p.formerly then first = first .. "  (formerly " .. p.formerly .. ")" end
	local last = "Last seen " .. Ago(p.last)
	if PlaceText(p.lastPlace) then last = last .. " in " .. PlaceText(p.lastPlace) end
	local pvp, together, against = ns.PvPText(p), ns.Together(id)
	local lines = { first, last }
	-- On one line, because there is room for five.
	local runs = {}
	if together then runs[1] = "Shared: " .. together end
	if against then runs[#runs + 1] = "Against you: " .. against end
	if #runs > 0 or not pvp then lines[3] = #runs > 0 and table.concat(runs, "   ") or "No shared runs yet" end
	if pvp then lines[#lines + 1] = "PvP: " .. pvp end
	local gank = ns.GankText(p)
	if gank then lines[#lines + 1] = Color(Look.MARK.ganker.hex, "Ganker: " .. gank) end
	return table.concat(lines, "\n")
end

local function RefreshBanner()
	local id = ui.personId
	local p, b = ns.db.players[id], ui.banner
	local side, tag = Look.Faction(p), ns.TagOf(id)
	Look.Paint(b.fill, tag == "kos" and side.dark or side.fill)
	b.border:Paint(side.edge)
	b.ring:SetShown(tag == "friend" or tag == "avoid")
	if tag then b.ring:Paint(Look.MARK[tag].hex) end
	b.halo:SetShown(tag == "friend")
	b.corners:SetShown(tag == "kos")
	Look.SetIcon(b.icon, p.class or "unknown")
	b.frame:Paint(p.fav and Look.GOLD or p.class and ClassColor(p):sub(3) or side.edge)
	Look.SetIcon(b.star.icon, p.fav and "fav" or "favOff")
	b.star.icon:SetDesaturated(not p.fav)
	b.name:SetText(ColorName(id))
	b.guild:SetGuild(p.guild)
	-- Next to the name there is room for one of them; two go on the guild's line.
	local both = tag ~= nil and p.ganker == true
	local first = p.ganker and b.ganker or b.tag
	first:ClearAllPoints()
	if both then
		first:SetPoint("LEFT", b.guild, "RIGHT", p.guild and 10 or 0, 0)
		b.tag:ClearAllPoints()
		b.tag:SetPoint("LEFT", b.ganker, "RIGHT", 8, 0)
	else
		first:SetPoint("LEFT", b.star, "RIGHT", 8, 0)
	end
	b.who:SetPoint("TOPLEFT", 84, (p.guild or both) and -57 or -40)
	b.who:SetText(ns.WhoText(p))
	b.ganker:SetShown(p.ganker == true)
	b.ganker:SetPill("ganker", Look.MARK.ganker.label:upper(), Look.MARK.ganker.hex, Look.MARK.ganker.dark)
	b.tag:SetShown(tag ~= nil)
	if tag then b.tag:SetPill(tag, Look.MARK[tag].label:upper(), Look.MARK[tag].hex, Look.MARK[tag].dark) end
	b.side:SetText(p.faction and Color(side.ink, (p.faction == "Horde" and FACTION_HORDE or FACTION_ALLIANCE or p.faction):upper()) or "")
	b.crest:SetShown(p.faction ~= nil)
	if p.faction then Look.SetIcon(b.crest, p.faction) end
	for _, t in ipairs(Look.TAGS) do
		ui.tagButtons[t]:SetOn(tag == t, Look.MARK[t].on, Look.MARK[t].hex)
	end
	ui.labelRow:SetPerson(id)
end

-- Keeps the list's filter on a label that was renamed, or drops it with the label.
function ns.LabelChanged(old, new)
	if ui.label == old then ui.label = new end
	ui.peopleLabel:GenerateMenu()
	ns.PersonChanged()
end

-- The profile as it is now. A note being written is left alone.
local function RefreshPerson()
	local p = ui.personId and ns.db.players[ui.personId]
	if not p then return end
	RefreshBanner()
	ui.personFacts:SetText(PersonFacts(ui.personId, p))
	if not ui.note:HasFocus() then ui.note:SetText(p.note or "") end
end

-- Called after a mark or label changed, from any page.
function ns.PersonChanged()
	if not ui then return end
	if ui.tab == 1 then
		RefreshPerson()
		RefreshPeople(true)
	elseif ui.tab == 3 then
		ui.runs.who:Refresh()
	elseif ui.tab == 4 then
		ui.guilds:Refresh()
	end
	ns.RefreshCard()
end

-- The note shows its first lines until it is opened for writing.
local function SetNoteOpen(open)
	ui.noteOpen = open
	ui.noteBox:SetHeight(open and NOTE_BIG_H or NOTE_H)
	ui.noteToggle.text:SetText(open and "Collapse" or "Expand")
	if not open then ui.noteBox:SetVerticalScroll(0) end
end

function ShowPerson(id)
	local p = ns.db.players[id]
	if not p then return end
	ShowTab(1)
	-- Leaving the note box first files the note under the person it was written for.
	ui.note:ClearFocus()
	ns.CloseCard()
	ns.FillIn(id)
	ui.personId = id
	ui.person:Show()
	RefreshPerson()
	ui.note:SetCursorPosition(0)
	SetNoteOpen(false)
	ui.peopleList:ForEachFrame(PaintPerson)
	RefreshTimeline()
end

StaticPopupDialogs["PLAYERJOURNAL_DELETE"] = {
	text = "Delete the profile of %s, with every message and note?\nThis cannot be undone.",
	button1 = DELETE, button2 = CANCEL,
	OnAccept = function(_, id)
		ns.DeletePlayer(id)
		if ui.personId == id then
			ui.personId = nil
			ui.person:Hide()
		end
		RefreshPeople(true)
	end,
	timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

local function BuildBanner(parent)
	local b = CreateFrame("Frame", nil, parent)
	ui.banner = b
	b:SetPoint("TOPLEFT")
	b:SetPoint("TOPRIGHT")
	b:SetHeight(84)
	b.fill = b:CreateTexture(nil, "BACKGROUND")
	b.fill:SetAllPoints()
	b.border = Look.Border(b, 0, 2)
	b.ring = Look.Border(b, 3, 3)
	b.halo = Look.Border(b, 6, 3)
	b.halo:Paint(Look.MARK.friend.hex, 0.3)
	b.corners = Look.Corners(b, 5, 22, 4, Look.MARK.kos.hex)

	local slot = CreateFrame("Frame", nil, b)
	slot:SetSize(56, 56)
	slot:SetPoint("LEFT", 14, 0)
	b.icon = slot:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.frame = Look.Border(slot, 3, 3)

	b.name = b:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
	b.name:SetPoint("TOPLEFT", 84, -9)
	b.star = CreateFrame("Button", nil, b)
	b.star:SetSize(22, 22)
	b.star:SetPoint("LEFT", b.name, "RIGHT", 8, 0)
	b.star.icon = b.star:CreateTexture(nil, "ARTWORK")
	b.star.icon:SetAllPoints()
	b.star:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		ns.ToggleFavorite(ui.personId)
		ns.PersonChanged()
	end)
	Look.Tip(b.star, "Favorite")
	b.ganker = Look.Pill(b, function()
		ns.ClearGanker(ui.personId)
		ns.PersonChanged()
	end)
	Look.Tip(b.ganker, "Killed you or your group from " .. ns.GANK_GAP .. " or more levels above. "
		.. "Remove it, and it stays off until they do it again.")
	b.tag = Look.Pill(b)
	Look.Tip(b.tag, function() return (select(2, ns.TagOf(ui.personId))) end)
	b.guild = ns.CreateGuildLink(b, "GameFontNormalLarge") -- there without a guild too, because the tags line up with it
	b.guild:SetPoint("TOPLEFT", 84, -33)
	b.who = b:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	b.crest = b:CreateTexture(nil, "ARTWORK")
	b.crest:SetSize(38, 38)
	b.crest:SetPoint("RIGHT", -12, 0)
	b.side = b:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	b.side:SetPoint("RIGHT", b.crest, "LEFT", -6, 0)
end

local function BuildNote(person)
	local label = person:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	label:SetPoint("TOPLEFT", 0, -194)
	label:SetText("Your note")
	ui.noteToggle = Look.Button(person, 58, 17, "", function()
		if ui.noteOpen then ui.note:ClearFocus() end
		SetNoteOpen(not ui.noteOpen)
	end)
	ui.noteToggle:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -5)

	local box = CreateFrame("ScrollFrame", nil, person, "InputScrollFrameTemplate")
	ui.noteBox = box
	box:SetPoint("TOPLEFT", 73, -195)
	box:SetSize(548, NOTE_H)
	box.CharCount:Hide()
	local note = box.EditBox
	ui.note = note
	note:SetWidth(526)
	note:SetFontObject("GameFontHighlight")
	note:SetMaxLetters(4000)
	note:HookScript("OnEditFocusGained", function() SetNoteOpen(true) end)
	note:HookScript("OnEditFocusLost", function(self)
		local p = ui.personId and ns.db.players[ui.personId]
		if p then
			local text = strtrim(self:GetText())
			p.note = text ~= "" and text or nil
		end
	end)
	ns.On("PLAYER_LOGOUT", function() note:ClearFocus() end)
end

local function BuildPeople(page)
	ui.peopleSearch = CreateSearch(page, "Name, guild, class or note", LEFT - INDENT - 2, function() RefreshPeople() end)
	ui.peopleSearch:SetPoint("TOPLEFT", INDENT, 0)
	ui.peopleSort = CreateDropdown(page, 122, function(root)
		for _, s in ipairs(ns.SORTS) do
			root:CreateRadio(s.label, function() return ns.CurrentSort() == s end, function()
				ns.db.settings.sort = s.id
				RefreshPeople()
			end)
		end
	end)
	ui.peopleSort:SetPoint("TOPLEFT", 2, -27)
	ui.peopleLabel = CreateDropdown(page, 122, function(root)
		local function Pick(name)
			ui.label = name
			RefreshPeople()
		end
		root:SetScrollMode(400)
		root:CreateRadio("Any label", function() return ui.label == nil end, function() Pick(nil) end)
		for _, name in ipairs(ns.db.labels) do
			root:CreateRadio(name, function() return ui.label == name end, function() Pick(name) end)
		end
	end)
	ui.peopleLabel:SetPoint("TOPLEFT", 128, -27)
	ui.onlyButtons = {}
	for i, mark in ipairs(Look.MARKS) do
		local b = Look.Button(page, 46, 25, Icon(mark, 15), function()
			ui.only = ui.only ~= mark and mark or nil
			RefreshPeople()
		end)
		b:SetPoint("TOPLEFT", 2 + (i - 1) * 50.5, -56)
		Look.Tip(b, "Show only: " .. Look.MARK[mark].label)
		ui.onlyButtons[mark] = b
	end
	ui.peopleList = CreatePeopleList(page, function(d) ShowPerson(d.id) end)
	ui.peopleList:SetPoint("TOPLEFT", 0, -88)
	ui.peopleList:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", LEFT, 20)
	ui.peopleCount = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	ui.peopleCount:SetPoint("BOTTOMLEFT", 6, 2)
	ui.peopleAll = Look.Button(page, 70, 17, "Show all", function()
		ui.onlyThese = nil
		RefreshPeople()
	end)
	ui.peopleAll:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", LEFT, 0)

	local person = CreateFrame("Frame", nil, page)
	person:SetPoint("TOPLEFT", LEFT + 34, 0)
	person:SetPoint("BOTTOMRIGHT")
	person:Hide()
	ui.person = person
	BuildBanner(person)
	ui.personFacts = person:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	ui.personFacts:SetPoint("TOPLEFT", 0, -95)
	ui.personFacts:SetPoint("TOPRIGHT", -122, -95)
	ui.personFacts:SetJustifyH("LEFT")
	ui.personFacts:SetSpacing(4)

	ui.tagButtons = {}
	for i, tag in ipairs(Look.TAGS) do
		local b = Look.Button(person, 114, 20, Icon(tag, 13) .. " " .. Look.MARK[tag].label, function()
			ns.ToggleTag(ui.personId, tag)
			ns.PersonChanged()
		end)
		b:SetPoint("TOPRIGHT", 0, -70 - i * 22)
		ui.tagButtons[tag] = b
	end
	local del = CreateFrame("Button", nil, person, "UIPanelButtonTemplate")
	del:SetSize(114, 20)
	del:SetPoint("TOPRIGHT", 0, -158)
	del:SetText("Delete profile")
	del:SetScript("OnClick", function()
		StaticPopup_Show("PLAYERJOURNAL_DELETE", ns.db.players[ui.personId].name, nil, ui.personId)
	end)
	local labels = person:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	labels:SetPoint("TOPLEFT", 0, -169)
	labels:SetText("Labels")
	ui.labelRow = ns.CreateLabelRow(person, 444, "+ Add label")
	ui.labelRow:SetPoint("TOPLEFT", 68, -164)
	BuildNote(person)

	-- Everything below the note hangs from it, so it moves when the note grows.
	ui.personFilter = {}
	ui.personSearch = CreateSearch(person, "Search their messages", 236, RefreshTimeline)
	ui.personSearch:SetPoint("TOPLEFT", ui.noteBox, "BOTTOMLEFT", -67, -12)
	ui.personDropdown = CreateDropdown(person, 190, CategoryMenu(ui.personFilter, RefreshTimeline))
	ui.personDropdown:SetPoint("LEFT", ui.personSearch, "RIGHT", 12, 0)
	ui.personOrder = CreateOrderButton(person, "person", RefreshTimeline)
	ui.personOrder:SetPoint("TOPRIGHT", ui.noteBox, "BOTTOMRIGHT", 7, -11)

	ui.timeline = CreateEntryList(person, "person", function(e)
		if e.runId then ShowRun(e.runId, "log") elseif e.k == "R" then ShowRun(e.r, "who") end
	end)
	ui.timeline:SetPoint("TOPLEFT", ui.noteBox, "BOTTOMLEFT", -73, -42)
	ui.timeline:SetPoint("BOTTOMRIGHT", person, "BOTTOMRIGHT", -22, 4)
	ui.timelineEmpty = person:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	ui.timelineEmpty:SetPoint("CENTER", ui.timeline)
	ui.timelineEmpty:SetText("Nothing recorded here yet")
end

-- The page of a guild, on the Guilds tab.
function ns.OpenGuild(name)
	if not ns.ready then return end
	Open()
	ShowTab(4)
	ui.guilds:Open(name)
end

-- Search -----------------------------------------------------------------------

local function RefreshSearch()
	local s = ui.search
	local oldest = ns.db.settings.oldest.search
	s.count:SetText("Searching...")
	ns.Search({
		text = s.text:GetText(), player = s.player:GetText(), kinds = KindsOf(s.state.category),
		zone = s.state.zone, runName = s.state.runName, from = TimeFrom(s.state.days), oldest = oldest,
	}, "search", function(rows, more)
		s.list:Fill(WithHeadings(rows))
		s.count:SetText(more and ((oldest and "Oldest " or "Newest ") .. #rows .. " shown. Narrow the search to see the rest.")
			or (#rows .. (#rows == 1 and " entry" or " entries")))
	end)
end

local function PlaceMenu(root)
	local state = ui.search.state
	local function Pick(zone, runName)
		state.zone, state.runName = zone, runName
		RefreshSearch()
	end
	root:SetScrollMode(400)
	root:CreateRadio("Everywhere", function() return not state.zone and not state.runName end, function() Pick() end)
	local zones, instances = ns.PlaceNames()
	if #instances > 0 then root:CreateTitle("Dungeons and battlegrounds") end
	for _, name in ipairs(instances) do
		root:CreateRadio(name, function() return state.runName == name end, function() Pick(nil, name) end)
	end
	if #zones > 0 then root:CreateTitle("Zones") end
	for _, name in ipairs(zones) do
		root:CreateRadio(name, function() return state.zone == name end, function() Pick(name) end)
	end
end

local function BuildSearch(page)
	local s = { state = {} }
	ui.search = s
	s.text = CreateSearch(page, "Words in a message", 172, RefreshSearch)
	s.text:SetPoint("TOPLEFT", INDENT, 0)
	s.player = CreateSearch(page, "Player name", 120, RefreshSearch)
	s.player:SetPoint("LEFT", s.text, "RIGHT", 14, 0)
	s.category = CreateDropdown(page, 154, CategoryMenu(s.state, RefreshSearch))
	s.category:SetPoint("LEFT", s.player, "RIGHT", 8, 0)
	s.place = CreateDropdown(page, 130, PlaceMenu)
	s.place:SetPoint("LEFT", s.category, "RIGHT", 6, 0)
	s.time = CreateDropdown(page, 112, function(root)
		for _, t in ipairs(TIMES) do
			root:CreateRadio(t[1], function() return s.state.days == t[2] end, function()
				s.state.days = t[2]
				RefreshSearch()
			end)
		end
	end)
	s.time:SetPoint("LEFT", s.place, "RIGHT", 6, 0)
	s.order = CreateOrderButton(page, "search", RefreshSearch)
	s.order:SetPoint("TOPRIGHT", 0, 1)
	s.list = CreateEntryList(page, "search", function(e)
		if e.head then
			if e.runId then ShowRun(e.runId, "log") end
		elseif e.p ~= 0 then
			ShowPerson(e.p)
		elseif e.r then
			ShowRun(e.r, "log")
		end
	end)
	s.list:SetPoint("TOPLEFT", 0, -34)
	s.list:SetPoint("BOTTOMRIGHT", -22, 20)
	s.count = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	s.count:SetPoint("BOTTOMLEFT", 6, 2)
end

-- Shared runs --------------------------------------------------------------------

local RUN_FILTERS = {
	{ "All shared runs" },
	{ "Dungeons and raids", { dungeon = true, raid = true, scenario = true } },
	{ "Battlegrounds and arenas", { bg = true, arena = true } },
	{ "Groups", { group = true } },
}

local function RefreshRuns(keep)
	local items = {}
	for i, id in ipairs(ns.ListRuns(ui.runs.kinds)) do items[i] = { id = id } end
	ui.runs.list:Fill(items, keep)
	ui.runs.count:SetText(#items .. (#items == 1 and " run" or " runs"))
end

local function RefreshRunLog()
	local r = ui.runs
	if not r.id then return end
	ns.Search({ runId = r.id, kinds = KindsOf(r.state.category), oldest = ns.db.settings.oldest.run }, "run", function(rows)
		r.log:Fill(WithHeadings(rows, true))
	end)
end

-- "who" lists the people with their marks, labels and notes; "log" is what was said.
local function SetRunView(view)
	local r = ui.runs
	r.view = view
	ns.CloseCard()
	r.who:Leave()
	for v, b in pairs(r.views) do b:SetOn(v == view, "5c4a1c", Look.GOLD) end
	for _, part in ipairs({ r.people, r.log, r.order, r.category }) do part:SetShown(view == "log") end
	r.who:SetShown(view == "who")
	if view == "who" then r.who:SetRun(ns.db.runs[r.id]) else RefreshRunLog() end
end

local function PaintRun(row)
	Look.Paint(row.fill, "6a5a2e", 0.5)
	row.fill:SetShown(ui.runs.id == row.data.id)
end

function ShowRun(id, view)
	local run = ns.db.runs[id]
	if not run then return end
	ShowTab(3)
	local r = ui.runs
	r.id = id
	r.detail:Show()
	r.name:SetText(Color(run.kind == "group" and "e6e1d6" or Look.PLACE.ink, RunText(run)))
	local mine = ns.db.chars[run.char]
	r.facts:SetText(ns.RUN_KIND[run.kind] .. (run.diff and ", " .. run.diff or "") .. ", " .. When(run.start) .. ", " .. Duration(run)
		.. (mine and ", on " .. mine.name or ""))
	r.bosses:SetText(#run.bosses > 0 and "Defeated: " .. table.concat(run.bosses, ", ") or "")
	local people = {}
	for _, pid in ipairs(run.players) do people[#people + 1] = { id = pid } end
	for _, pid in ipairs(run.foes) do people[#people + 1] = { id = pid, foe = true } end
	r.people:Fill(people)
	r.bar:SetPoint("TOPLEFT", 0, #run.bosses > 0 and -88 or -66)
	r.list:ForEachFrame(PaintRun)
	SetRunView(view or r.view)
end

local function BuildRuns(page)
	local r = { state = {}, view = "who" }
	ui.runs = r
	r.filter = CreateDropdown(page, LEFT - INDENT + 2, function(root)
		for _, f in ipairs(RUN_FILTERS) do
			root:CreateRadio(f[1], function() return r.kinds == f[2] end, function()
				r.kinds = f[2]
				RefreshRuns()
			end)
		end
	end)
	r.filter:SetPoint("TOPLEFT", INDENT - 4, 0)
	r.list = CreateScrollList(page, RUN_H, function(row)
		row.top = RowText(row, "GameFontHighlight")
		row.top:SetPoint("TOPLEFT", 10, -5)
		row.top:SetPoint("TOPRIGHT", -6, -5)
		row.bottom = RowText(row, "GameFontHighlightSmall")
		row.bottom:SetPoint("BOTTOMLEFT", 10, 5)
		row.bottom:SetPoint("BOTTOMRIGHT", -6, 5)
	end, function(row, d)
		local run = ns.db.runs[d.id]
		local n = #run.players + #run.foes
		row.top:SetText(Color(run.kind == "group" and "e6e1d6" or Look.PLACE.ink, RunText(run)))
		row.bottom:SetText(Color(Look.GRAY, When(run.start) .. " · " .. n .. (n == 1 and " other" or " others")))
		PaintRun(row)
	end, function(d) ShowRun(d.id) end)
	r.list:SetPoint("TOPLEFT", 0, -30)
	r.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", LEFT, 20)
	r.count = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	r.count:SetPoint("BOTTOMLEFT", 6, 2)

	local d = CreateFrame("Frame", nil, page)
	d:SetPoint("TOPLEFT", LEFT + 34, 0)
	d:SetPoint("BOTTOMRIGHT")
	d:Hide()
	r.detail = d
	local head = CreateFrame("Frame", nil, d)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(58)
	local fill = head:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	Look.Paint(fill, Look.PLACE.fill)
	Look.Border(head, 0, 2):Paint(Look.PLACE.edge)
	r.name = head:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	r.name:SetPoint("TOPLEFT", 14, -11)
	r.facts = head:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	r.facts:SetPoint("BOTTOMLEFT", 14, 11)
	r.bosses = d:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	r.bosses:SetPoint("TOPLEFT", 0, -68)
	r.bosses:SetPoint("TOPRIGHT", -4, -68)
	r.bosses:SetJustifyH("LEFT")
	r.bosses:SetWordWrap(false)
	r.bar = CreateFrame("Frame", nil, d)
	r.bar:SetPoint("TOPLEFT", 0, -66)
	r.bar:SetSize(628, 26)
	r.views = {}
	for i, v in ipairs({ { "who", "Who was there" }, { "log", "Messages" } }) do
		r.views[v[1]] = Look.Button(r.bar, 128, 25, v[2], function() SetRunView(v[1]) end)
		r.views[v[1]]:SetPoint("TOPLEFT", (i - 1) * 132, 0)
	end
	r.who = ns.CreateWho(d)
	r.who:SetPoint("TOPLEFT", r.bar, "BOTTOMLEFT", 0, -7)
	r.who:SetPoint("BOTTOMRIGHT")
	r.order = CreateOrderButton(d, "run", RefreshRunLog)
	r.order:SetPoint("RIGHT", r.bar, "RIGHT", 0, 0)
	r.category = CreateDropdown(d, 190, CategoryMenu(r.state, RefreshRunLog))
	r.category:SetPoint("RIGHT", r.order, "LEFT", -8, 0)
	r.people = CreatePeopleList(d, function(p) ShowPerson(p.id) end)
	r.people:SetPoint("TOPLEFT", r.bar, "BOTTOMLEFT", 0, -7)
	r.people:SetPoint("BOTTOMRIGHT", d, "BOTTOMLEFT", 206, 4)
	r.log = CreateEntryList(d, "run", function(e) if not e.head and e.p ~= 0 then ShowPerson(e.p) end end)
	r.log:SetPoint("TOPLEFT", r.bar, "BOTTOMLEFT", 230, -7)
	r.log:SetPoint("BOTTOMRIGHT", -22, 4)
end

-- Window ------------------------------------------------------------------------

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
}

local TABS = { "People", "Search", "Shared runs", "Guilds", "Stats" }

function ShowTab(n)
	if ui.tab == n then return end
	ui.tab = n
	PanelTemplates_SetTab(ui.frame, n)
	ns.CloseCard()
	ui.runs.who:Leave()
	for i, page in ipairs(ui.pages) do page:SetShown(i == n) end
	if n == 1 then
		RefreshPeople(true)
		RefreshPerson() -- the note or marks may have changed on the Shared runs page
	elseif n == 2 then
		RefreshSearch()
	elseif n == 4 then
		ui.guilds:Refresh()
	elseif n == 5 then
		ui.stats:Refresh()
	else
		RefreshRuns(true)
		if ui.runs.id and ui.runs.view == "who" then ui.runs.who:Refresh() end
	end
end

local function Build()
	ui = { pages = {} }
	local f = CreateFrame("Frame", "PlayerJournalFrame", UIParent, "PortraitFrameTemplate")
	ruler = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	ruler:SetWordWrap(true)
	ruler:SetPoint("TOPLEFT")
	ruler:SetAlpha(0)
	ui.frame = f
	f:SetSize(WIDTH, HEIGHT)
	f:SetPoint("CENTER")
	f:SetFrameStrata("HIGH")
	f:SetTitle("Player Journal")
	-- On the title's own frame: the window's border would cover it on the window itself.
	local version = f.TitleContainer:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	version:SetPoint("RIGHT", -32, 0)
	version:SetText("v" .. ns.VERSION)
	f:SetPortraitToAsset("Interface\\AddOns\\PlayerJournal\\corner.tga")
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:Hide()
	table.insert(UISpecialFrames, "PlayerJournalFrame") -- closes with Escape

	local options = CreateFrame("DropdownButton", nil, f.TitleContainer, "UIPanelIconDropdownButtonTemplate") -- a gear
	options:SetupMenu(function(_, root)
		for _, o in ipairs(OPTIONS) do
			root:CreateCheckbox(o[2], function() return ns.db.settings[o[1]] end, function()
				ns.db.settings[o[1]] = not ns.db.settings[o[1]]
				if o[1] == "autoTag" then
					RefreshPeople(true)
					if ui.personId then RefreshBanner() end
				end
			end)
		end
	end)
	options:SetPoint("RIGHT", -9, 0)
	Look.Tip(options, "Options")

	for i, name in ipairs(TABS) do
		local page = CreateFrame("Frame", nil, f)
		page:SetPoint("TOPLEFT", 16, -33)
		page:SetPoint("BOTTOMRIGHT", -12, 10)
		page:Hide()
		ui.pages[i] = page
		local tab = CreateFrame("Button", "PlayerJournalFrameTab" .. i, f, "PanelTabButtonTemplate")
		tab:SetID(i)
		tab:SetText(name)
		tab:SetScript("OnClick", function()
			PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
			ShowTab(i)
		end)
		if i == 1 then tab:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 12, 2) end
	end
	PanelTemplates_SetNumTabs(f, #TABS)
	BuildPeople(ui.pages[1])
	BuildSearch(ui.pages[2])
	BuildRuns(ui.pages[3])
	ui.guilds = ns.CreateGuilds(ui.pages[4], LEFT)
	ui.stats = ns.CreateStats(ui.pages[5])
	f:SetScript("OnShow", function()
		local n = ui.tab or 1
		ui.tab = nil
		ShowTab(n)
		if n == 1 and ui.personId then ShowPerson(ui.personId) end
	end)
	f:SetScript("OnHide", function()
		ns.CloseCard()
		ui.runs.who:Leave()
	end)
	ns.ui = ui
end

function PlayerJournal_Toggle()
	if not ns.ready then return end
	if not ui then Build() end
	ui.frame:SetShown(not ui.frame:IsShown())
end

-- Commands -----------------------------------------------------------------------

local function Status()
	local db = ns.db
	local people = 0
	for _ in pairs(db.players) do people = people + 1 end
	ns.Print(people .. " people, " .. ns.CountEntries() .. " entries.")
	ns.Print("Chat right now: " .. (ns.ChatLocked() and "|cffff6060hidden by the game|r" or "|cff60ff60readable|r")
		.. ". Waiting to be read: " .. #db.pending
		.. ". Recovered so far: " .. db.stats.recovered .. ". Lost: " .. db.stats.lost .. ".")
	ns.Print("Attackers you survive: " .. (ns.MeterOn() and "|cff60ff60saved|r"
		or "|cffff6060not saved|r, because the game's damage meter is off. Type /pj meter to turn it on") .. ".")
	local read, missed = db.stats.groupRead, db.stats.groupMissed
	ns.Print("Who killed your group members: " .. (read + missed == 0 and "no death seen yet"
		or "read for " .. read .. " of " .. read + missed .. " deaths") .. ".")
	local spy = ns.SpyCount()
	ns.Print("Spy's Kill on Sight list: " .. (spy and spy .. (spy == 1 and " player" or " players") or "not found, Spy is not running") .. ".")
end

-- For links, keys and buttons outside the window.
function Open()
	if not ui or not ui.frame:IsShown() then PlayerJournal_Toggle() end
end

function ns.OpenPerson(id)
	if not ns.ready or not ns.db.players[id] then return end
	Open()
	ShowPerson(id)
end

function ns.OpenRun(id)
	if not ns.ready or not ns.db.runs[id] then return end
	Open()
	ShowRun(id, "who")
end

-- Shows only these people, until "Show all" is pressed.
function ns.OpenPeople(set)
	if not ns.ready then return end
	Open()
	ShowTab(1)
	ui.onlyThese, ui.only, ui.label = set, nil, nil
	ui.peopleLabel:GenerateMenu()
	ui.peopleSearch:SetText("")
	RefreshPeople()
end

-- The entry of the player you target, or point at. Again on the same one closes it.
function PlayerJournal_OpenTarget()
	if not ns.ready then return end
	local id = ns.Snapshot("target", "target") or ns.Snapshot("mouseover", "target")
	if ui and ui.frame:IsShown() and (not id or ui.tab == 1 and ui.personId == id) then
		ui.frame:Hide()
	elseif id then
		ns.OpenPerson(id)
	else
		Open()
		ShowTab(1)
	end
end

-- Names for the game's Key Bindings screen; the keys are in Bindings.xml.
BINDING_NAME_PLAYERJOURNAL_TARGET = "Open your target's entry"
BINDING_NAME_PLAYERJOURNAL_TOGGLE = "Open the journal"

SLASH_PLAYERJOURNAL1 = "/pj"
SLASH_PLAYERJOURNAL2 = "/playerjournal"
SlashCmdList.PLAYERJOURNAL = function(msg)
	if not ns.ready then return end
	msg = strtrim(msg or "")
	if msg == "status" then
		Status()
	elseif msg == "target" then
		PlayerJournal_OpenTarget()
	elseif msg == "meter" then
		C_CVar.SetCVar("damageMeterEnabled", "1")
		ns.Print(ns.MeterOn() and "The game's damage meter is on. Players who attack you will now be saved."
			or "The game did not allow turning its damage meter on.")
	elseif msg == "" then
		PlayerJournal_Toggle()
	else
		-- "/pj Name" opens that person, or lists the matches.
		local found = ns.ListPlayers(msg)
		Open()
		ShowTab(1)
		ui.onlyThese = nil
		ui.peopleSearch:SetText(msg)
		local pick = found[1]
		for _, id in ipairs(found) do
			if ns.db.players[id].name:lower():sub(1, #msg) == msg:lower() then pick = id break end
		end
		if pick then ShowPerson(pick) end
	end
end
