-- What the journal tells you outside its own window: lines in the tooltip of a
-- player you hover over, and a warning when a marked player is in your group.
local _, ns = ...
local Plain, Look = ns.Plain, ns.Look
local Color, Icon = Look.Color, Look.Icon

local NOTE_CHARS = 120 -- about two lines

-- The note on one line, cut after a whole character.
local function ShortNote(p, limit)
	if not p.note then return nil end
	local s = p.note:gsub("%s+", " ")
	if #s > limit then
		s = s:sub(1, limit):gsub("[\128-\191]*$", ""):gsub("[\192-\255|]+$", "") .. "..."
	end
	return "\"" .. s .. "\""
end

-- Hovering over or grouping with someone already counts as seeing them, so this
-- is about the time before.
local function LastSeen(p)
	local t, place = p.last, p.lastPlace
	if time() - t < ns.SAME_VISIT then t, place = p.prev, p.prevPlace end
	if not t then return "First met " .. ns.Ago(p.first) end
	place = ns.PlaceText(place)
	return "Last seen " .. ns.Ago(t) .. (place and " in " .. place or "")
end

-- Tooltip ----------------------------------------------------------------------

local shown = {} -- the last player's lines; the game redraws a tooltip several times a second

local function Lines(id)
	local p = ns.db.players[id]
	local out = {}
	local tag = ns.TagOf(id)
	local marks = {}
	for _, mark in ipairs({ tag or false, p.fav and "fav" or false }) do
		if mark then marks[#marks + 1] = Icon(mark, 14) .. " " .. Color(Look.MARK[mark].hex, Look.MARK[mark].label) end
	end
	out[1] = #marks > 0 and table.concat(marks, "   ") or "In your journal since " .. date("%Y-%m-%d", p.first)
	local note = ShortNote(p, NOTE_CHARS)
	if note then out[#out + 1] = Color("ffe9a8", note) end
	local together = ns.Together(id, true)
	if together then out[#out + 1] = "Together: " .. together end
	local pvp = ns.PvPText(p)
	if pvp then out[#out + 1] = (pvp:gsub("^%l", string.upper)) end
	out[#out + 1] = LastSeen(p)
	return out
end

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
	if tooltip ~= GameTooltip or not ns.ready or not ns.db.settings.hover then return end
	local guid = data and Plain(data.guid)
	if not guid or not guid:find("^Player%-") then return end
	local unit = Plain(UnitTokenFromGUID(guid))
	local id = ns.FindPlayer(unit and ns.CanonName(UnitName(unit)), guid)
	if not id then return end
	if shown.id ~= id or GetTime() - shown.at > 1 then
		shown = { id = id, at = GetTime(), lines = Lines(id) }
	end
	tooltip:AddLine(" ")
	for _, line in ipairs(shown.lines) do tooltip:AddLine(line, 0.79, 0.77, 0.72, true) end
end)

-- Group warning ------------------------------------------------------------------

local WARN = {
	kos = { title = "A Kill on Sight player is in your group", fill = "1c0806" },
	avoid = { title = "Someone you avoid is in your group", fill = "211705" },
}

local box
local queue = {}    -- player ids still to be shown; the first one is on screen
local members = {}  -- who is in the group now

local ShowNext

local function Build()
	box = CreateFrame("Frame", "PlayerJournalWarning", UIParent)
	ns.warning = box
	box:SetSize(420, 200)
	box:SetPoint("TOP", 0, -110)
	box:SetFrameStrata("HIGH")
	box:SetMovable(true)
	box:SetClampedToScreen(true)
	box:EnableMouse(true)
	box:RegisterForDrag("LeftButton")
	box:SetScript("OnDragStart", box.StartMoving)
	box:SetScript("OnDragStop", box.StopMovingOrSizing)
	box:Hide()
	box.fill = box:CreateTexture(nil, "BACKGROUND")
	box.fill:SetAllPoints()
	box.border = Look.Border(box, 0, 2)
	box.bar = box:CreateTexture(nil, "BORDER")
	box.bar:SetPoint("TOPLEFT")
	box.bar:SetPoint("TOPRIGHT")
	box.bar:SetHeight(32)
	box.title = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	box.title:SetPoint("TOPLEFT", 12, -10)
	box.icon = box:CreateTexture(nil, "ARTWORK")
	box.icon:SetSize(44, 44)
	box.icon:SetPoint("TOPLEFT", 12, -42)
	box.name = box:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	box.name:SetPoint("TOPLEFT", 68, -45)
	box.who = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	box.who:SetPoint("TOPLEFT", 68, -68)
	box.text = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	box.text:SetPoint("TOPLEFT", 12, -96)
	box.text:SetWidth(396)
	box.text:SetJustifyH("LEFT")
	box.text:SetSpacing(4)
	local function Next()
		table.remove(queue, 1)
		ShowNext()
	end
	box.open = Look.Button(box, 110, 25, "Open profile", function()
		local id = queue[1]
		Next()
		ns.OpenPerson(id)
	end)
	box.open:SetPoint("BOTTOMLEFT", 12, 12)
	box.close = Look.Button(box, 20, 20, "x", Next)
	box.close:SetPoint("TOPRIGHT", -6, -6)
	box.ok = Look.Button(box, 110, 25, "OK", Next)
	box.ok:SetPoint("LEFT", box.open, "RIGHT", 8, 0)
end

function ShowNext()
	while queue[1] and not (ns.db.players[queue[1]] and WARN[ns.TagOf(queue[1])]) do table.remove(queue, 1) end
	local id = queue[1]
	if not id then
		if box then box:Hide() end
		return
	end
	if not box then Build() end
	local p, tag = ns.db.players[id], ns.TagOf(id)
	local mark, warn = Look.MARK[tag], WARN[tag]
	Look.Paint(box.fill, warn.fill, 0.95)
	Look.Paint(box.bar, mark.hex, 0.18)
	box.border:Paint(mark.hex)
	box.title:SetText(Icon(tag, 16) .. " " .. Color(mark.hex, warn.title))
	Look.SetIcon(box.icon, p.class or "unknown")
	box.name:SetText(ns.ColorName(id))
	box.who:SetText(ns.WhoText(p) .. (p.guild and "  " .. Color(Look.GOLD, "<" .. p.guild .. ">") or ""))
	local lines = {}
	local note = ShortNote(p, NOTE_CHARS)
	if note then lines[1] = Color("ffe9a8", note) end
	local together, pvp = ns.Together(id, true), ns.PvPText(p)
	if together then lines[#lines + 1] = Color("c9c4b8", "Together: " .. together) end
	if pvp then lines[#lines + 1] = Color("c9c4b8", (pvp:gsub("^%l", string.upper))) end
	lines[#lines + 1] = Color("c9c4b8", LastSeen(p))
	box.text:SetText(table.concat(lines, "\n"))
	box.ok.text:SetText(#queue > 1 and "Next (" .. #queue - 1 .. " more)" or "OK")
	box:SetHeight(96 + math.ceil(box.text:GetStringHeight()) + 12 + 25 + 12)
	box:Show()
end

-- Called with everyone in your group whenever it changes. `complete` is false
-- while the game does not know every name yet.
function ns.CheckGroup(present, complete)
	members = present
	local warned = ns.char.warned or {}
	ns.char.warned = warned -- saved, so a reload does not warn again
	if complete then
		for id in pairs(warned) do
			if not present[id] then warned[id] = nil end
		end
		local first = queue[1]
		for i = #queue, 1, -1 do
			if not present[queue[i]] then table.remove(queue, i) end
		end
		if first and queue[1] ~= first then ShowNext() end
	end
	if not ns.db.settings.warn then return end
	local new = false
	for id in pairs(present) do
		local tag = ns.TagOf(id)
		if WARN[tag] and not warned[id] then
			warned[id], new = true, true
			queue[#queue + 1] = id
			local p = ns.db.players[id]
			local note = ShortNote(p, 60)
			ns.Print("|Haddon:PlayerJournal:" .. id .. "|h[" .. ns.ColorName(id) .. "]|h is in your group. "
				.. Color(Look.MARK[tag].hex, Look.MARK[tag].label) .. (note and ": " .. note or "."))
		end
	end
	if new then
		ShowNext()
		if ns.db.settings.warnSound then PlaySound(SOUNDKIT.RAID_WARNING) end
	end
end

-- You need no warning about someone you mark while already in a group with them.
function ns.MarkedByHand(id)
	if members[id] then ns.char.warned[id] = true end
end

-- The name in the chat line opens the profile.
EventRegistry:RegisterCallback("SetItemRef", function(_, link)
	local id = Plain(link) and tonumber(link:match("^addon:PlayerJournal:(%d+)$"))
	if id then ns.OpenPerson(id) end
end, "PlayerJournal")
