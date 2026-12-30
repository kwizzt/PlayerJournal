-- The scrolling lists of the window: any kind of row, and entries of the journal.
local _, ns = ...
local Look = ns.Look
local Color, Icon = Look.Color, Look.Icon

-- Scrolling ------------------------------------------------------------------

-- `extent` is the height of a row, or a function that gives it for an item. `build(row)`
-- adds the parts to a new row, `init(row, item)` fills them. Only the rows you can see
-- are created; scrolling reuses them.
function ns.CreateScrollList(parent, extent, build, init, onClick, onEnter)
	local box = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
	local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 6, -2)
	bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 6, 2)
	-- The bar is beside the list, not in it, so it has to be hidden along with it.
	box:HookScript("OnShow", function() bar:Show() end)
	box:HookScript("OnHide", function() bar:Hide() end)
	Look.Fill(box, "000000", 0.25)

	local function Create(row)
		row.fill = Look.Fill(row)
		row.light = Look.Highlight(row, 0.08)
		Look.BottomLine(row, 1):SetColorTexture(1, 1, 1, 0.07)
		build(row)
		row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		row:SetScript("OnClick", function(self, button) if onClick then onClick(self.data, button) end end)
		row:SetScript("OnEnter", function(self) if onEnter then onEnter(self, self.data) end end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end

	local view = CreateScrollBoxListLinearView()
	if type(extent) == "function" then
		view:SetElementExtentCalculator(function(_, data) return extent(data) end)
	else
		view:SetElementExtent(extent)
	end
	view:SetElementInitializer("Button", function(row, data)
		if not row.fill then Create(row) end
		row.data = data
		init(row, data)
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)

	-- `keep` leaves the list where you scrolled it.
	function box:Fill(items, keep)
		self:SetDataProvider(CreateDataProvider(items), keep and ScrollBoxConstants.RetainScrollPosition or nil)
	end
	-- What a search or a choice called `key` found. The same again leaves the list where it was.
	function box:FillFor(key, items)
		self:Fill(items, key == self.key)
		self.key = key
	end
	return box
end

-- Entries --------------------------------------------------------------------

local KIND = {
	s = { "Say", "ffffff" }, y = { "Yell", "ff4040" }, e = { "Emote", "ff8040" }, E = { "Your emote", "ff8040" },
	w = { "Whisper from", "ff80ff" }, W = { "Whisper to", "ff80ff" },
	p = { "Party", "aaaaff" }, r = { "Raid", "ff7f00" }, i = { "Instance", "ff7f00" }, g = { "Guild", "40ff40" },
	c = { "Channel", "ffc0c0" }, m = { "Mail from", "ffd100" }, M = { "Mail to", "ffd100" },
	t = { "Trade", "80d0ff" }, d = { "Duel", "ff6060" }, l = { "Loot", "e6cc80" }, x = { "Crossed paths", "999999" },
	k = { "You killed", "60ff60" }, K = { "Your group killed", "a0e0a0" }, v = { "Killed you", "ff3030" },
	V = { "Killed your group", "ff5050" }, a = { "Attacked you", "ff9060" }, h = { "Hidden", "888888" },
	L = { "Level up", "ffd100" }, D = { "You died", "ff3030" },
	b = { "Buffed you", "9be28a" }, B = { "You buffed", "8fd0e8" }, u = { "Revived you", "9be28a" },
}

-- Where each part of an entry goes, per page. `name` is the width of the name
-- column, `text` where the message starts; stacked entries put it on a second line.
local COLUMNS = {
	person = { width = 606, label = 48, labelWidth = 104, text = 158 },
	search = { width = 890, name = 48, nameWidth = 186, label = 240, labelWidth = 92, text = 338 },
	guild = { width = 606, name = 48, nameWidth = 176, label = 230, labelWidth = 90, text = 324 },
	run = { width = 376, name = 48, nameWidth = 210, label = 262, labelWidth = 106, text = 8, stacked = true },
}

local HEAD_H, MAX_LINES, LINE_H = 25, 6, 14

local function Heading(e, run, day)
	local head = { head = true, day = day }
	if run then
		head.runId, head.name = e.r, run.name
		head.rest = " · " .. ns.RUN_KIND[run.kind] .. (run.result and ", " .. run.result:lower() or "") .. ", " .. ns.Duration(run)
	else
		local place = ns.db.places[e.z or 0]
		head.name = place and (place.sub or place.zone) or "Unknown place"
		head.rest = place and place.sub and ", " .. place.zone or ""
	end
	return head
end

local function CutNote(oldest)
	return { note = "Only the " .. (oldest and "oldest " or "newest ") .. ns.Number(ns.MOST_FOUND) .. " are shown. Search or filter to see the others." }
end

-- Turns entries into list items: a heading for each place and day, with the
-- entries from there below it. Inside one shared run (`inRun`) the headings are
-- the parts of the dungeon; elsewhere a dungeon or battleground is one place.
-- With `more`, from a search that stopped early, a line at the end says so.
function ns.WithHeadings(entries, inRun, more, oldest)
	local items, last = {}, nil
	for _, e in ipairs(entries) do
		local run = not inRun and ns.db.runs[e.r or 0] or nil
		if run and run.kind == "group" then run = nil end
		local day = ns.Day(e.t)
		local key = (run and "r" .. e.r or "z" .. (e.z or 0)) .. "/" .. day
		if key ~= last then
			last = key
			items[#items + 1] = Heading(e, run, day)
		end
		items[#items + 1] = e
	end
	if more then items[#items + 1] = CutNote(oldest) end
	return items
end

-- Adds shared runs, as { id, run, foe, members }, to the entries a search found. `more`
-- tells that the search stopped early; runs beyond that point are left out.
function ns.MixInRuns(rows, more, oldest, runs)
	local edge = more and rows[#rows].t
	for _, r in ipairs(runs) do
		local t = r.run.start
		if not edge or oldest and t <= edge or not oldest and t >= edge then
			rows[#rows + 1] = { k = "R", t = t, n = 0, r = r.id, z = r.run.place, run = r.run, foe = r.foe, members = r.members }
		end
	end
	table.sort(rows, oldest and ns.Oldest or ns.Newest)
end

local function Label(e)
	if e.k == "R" then return Color("80ffb0", ns.RUN_KIND[e.run.kind]) end
	-- A channel's name comes after its kind: "c/General".
	local kind = KIND[e.k:sub(1, 1)]
	local channel = e.k:sub(3)
	return Color(kind[2], channel ~= "" and channel or kind[1])
end

local function RunEntryText(e)
	local text
	if e.members then
		text = ns.Count(e.members, "member") .. (e.foe and " against you" or " with you")
	elseif e.foe then
		text = "You were opponents"
	else
		text = e.run.kind == "group" and "You grouped up" or "You were in this together"
	end
	return Color(Look.GRAY, text .. ", " .. ns.Duration(e.run))
end

-- The levels at the end of a death, in the Ganker color when they were far apart.
local function LevelsText(all, killer, victim)
	local far = killer == "??" or (tonumber(killer) or 0) - (tonumber(victim) or 0) >= ns.GANK_GAP
	return "  " .. Color(far and Look.MARK.ganker.hex or Look.GRAY, all)
end

local function EntryText(e)
	if e.k == "R" then return RunEntryText(e) end
	if e.k == "x" then return Color(Look.GRAY, "You saw each other here") end
	if e.k == "h" then return Color(Look.GRAY, e.text) end
	local text = e.text:gsub("\\n", " ")
	if e.k == "v" or e.k == "V" then text = text:gsub(" %((level (%S+) against (%d+))%)$", LevelsText) end
	return text
end

local ruler -- an unseen text, to measure with

-- Long messages wrap, so each entry has its own height. Only texts that might
-- not fit on one line are measured.
local function EntryHeight(e, col)
	if e.head or e.note then return HEAD_H end
	if e.h then return e.h end
	local text, width = EntryText(e), col.width - col.text - 8
	local h, fits = LINE_H, width / 9 -- characters
	if #text > fits and #text:gsub("|H.-|h", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|[rh]", "") > fits then
		ruler:SetWidth(width)
		ruler:SetText(text)
		h = math.max(LINE_H, math.min(math.ceil(ruler:GetStringHeight()), MAX_LINES * LINE_H))
	end
	e.h = h + (col.stacked and 28 or 12)
	return e.h
end

local function AddGray(text) GameTooltip:AddLine(text, 0.8, 0.8, 0.8) end

local function RunTooltip(run)
	GameTooltip:AddLine(ns.RunText(run))
	AddGray(ns.When(run.start) .. ", " .. ns.Duration(run))
	if #run.bosses > 0 then GameTooltip:AddLine("Defeated: " .. table.concat(run.bosses, ", "), 1, 1, 1, true) end
	GameTooltip:AddLine("Click to open this run", 0.5, 0.8, 1)
end

local function MessageTooltip(e)
	local item = e.k == "l" and e.text:match("|H(item:.-)|h")
	if item then
		GameTooltip:SetHyperlink(item)
		GameTooltip:AddLine(" ")
	else
		GameTooltip:AddLine((e.text ~= "" and e.text or "You saw each other here"):gsub("\\n", "\n"), 1, 1, 1, true)
	end
	AddGray(ns.When(e.t) .. (e.l and e.p ~= 0 and ", at level " .. e.l or ""))
	local where = ns.PlaceText(e.z)
	local x, y = e.xy:match("^(%d+):(%d+)$")
	if where then AddGray(where .. (x and string.format(" (%.1f, %.1f)", x / 10, y / 10) or "")) end
	local run = ns.db.runs[e.r or 0]
	if run then AddGray(ns.RUN_KIND[run.kind] .. ": " .. ns.RunText(run)) end
	local mine = ns.db.chars[e.c or 0]
	if mine and #ns.db.chars > 1 then AddGray("On " .. mine.name) end
end

local function EntryTooltip(row, e)
	if e.head or e.note then return end
	GameTooltip:SetOwner(row, "ANCHOR_TOPLEFT")
	if e.k == "R" then RunTooltip(e.run) else MessageTooltip(e) end
	if row.name and row.name:IsTruncated() then GameTooltip:AddLine(row.name:GetText()) end
	GameTooltip:Show()
end

-- Who an entry is about. Runs and hidden messages are about nobody in particular.
local function ShowName(name, e, room)
	if e.k == "h" or e.k == "R" then return name:SetPerson(nil, room) end
	local p = ns.db.players[e.p]
	name:SetPerson(e.p, room, p and Icon(p.class or "unknown", 15) .. " ")
end

-- A list of what ns.WithHeadings returns. `page` is one of COLUMNS.
function ns.CreateEntryList(parent, page, onClick)
	local col = COLUMNS[page]
	if not ruler then
		ruler = ns.ui.frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		ruler:SetWordWrap(true)
		ruler:SetPoint("TOPLEFT")
		ruler:SetAlpha(0)
	end

	local function Build(row)
		local edge = row:CreateTexture(nil, "BORDER")
		edge:SetPoint("TOPLEFT")
		edge:SetPoint("TOPRIGHT")
		edge:SetHeight(1)
		Look.Paint(edge, Look.PLACE.edge)
		row.day = Look.Text(row, "GameFontHighlightSmall")
		row.day:SetPoint("RIGHT", -10, 0)
		row.place = Look.Text(row, "GameFontHighlight")
		row.place:SetPoint("LEFT", 8, 0)
		row.place:SetPoint("RIGHT", row.day, "LEFT", -8, 0)
		row.headParts = { row.fill, edge, row.day, row.place }

		row.time = Look.Text(row, "GameFontHighlightSmall")
		row.time:SetPoint("TOPLEFT", 8, -7)
		row.label = Look.Text(row, "GameFontHighlightSmall")
		row.label:SetPoint("TOPLEFT", col.label, -7)
		row.label:SetWidth(col.labelWidth)
		row.text = Look.Text(row, "GameFontHighlight", true)
		row.text:SetPoint("TOPLEFT", col.text, col.stacked and -23 or -6)
		row.text:SetWidth(col.width - col.text - 8)
		row.text:SetMaxLines(MAX_LINES)
		row.entryParts = { row.time, row.label, row.text }
		if col.name then
			row.name = Look.NameText(row, "GameFontHighlight")
			row.name:SetPoint("TOPLEFT", col.name, -6)
			table.insert(row.entryParts, row.name)
			table.insert(row.entryParts, row.name.marks)
		end
	end

	local function Init(row, e)
		for _, part in ipairs(row.headParts) do part:SetShown(e.head == true) end
		for _, part in ipairs(row.entryParts) do part:SetShown(not e.head and not e.note) end
		row.light:SetShown(e.k ~= nil or e.runId ~= nil) -- the others have nothing to open or to tell
		row.place:SetShown(e.head or e.note ~= nil)
		if e.head then
			Look.Paint(row.fill, Look.PLACE.fill)
			row.place:SetText(Icon("pin", 14) .. " " .. Color(Look.PLACE.ink, e.name) .. Color(Look.PLACE.sub, e.rest))
			row.day:SetText(Color(Look.PLACE.sub, e.day))
		elseif e.note then
			row.day:SetText("")
			row.place:SetText(Color(Look.GRAY, e.note))
		else
			row.time:SetText(Color(Look.GRAY, date("%H:%M", e.t)))
			row.label:SetText(Label(e))
			row.text:SetText(EntryText(e))
			if row.name then ShowName(row.name, e, col.nameWidth) end
		end
	end

	return ns.CreateScrollList(parent, function(e) return EntryHeight(e, col) end, Build, Init, function(e)
		if not e.note then onClick(e) end
	end, EntryTooltip)
end
