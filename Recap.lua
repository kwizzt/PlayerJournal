-- After a dungeon, raid or battleground: a small box that offers to show who was
-- there, and the page behind it, where you tag, label and note them all at once.
local _, ns = ...
local Look = ns.Look
local Color = Look.Color

local TALL, SHORT = 101, 37

local function PvPRun(run) return run.kind == "bg" or run.kind == "arena" end

-- Who was there ------------------------------------------------------------------

local function Facts(p)
	local bits = {}
	bits[1] = ns.LevelText(p)
	bits[#bits + 1] = ns.ClassName(p)
	return table.concat(bits, " ")
end

local function BuildBase(row, size, left, top)
	row.stripe = row:CreateTexture(nil, "ARTWORK")
	row.stripe:SetPoint("TOPLEFT")
	row.stripe:SetPoint("BOTTOMLEFT")
	row.stripe:SetWidth(5)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(size, size)
	row.icon:SetPoint("TOPLEFT", left, top)
end

local function InitBase(row, p)
	ns.FillIn(row.data.id)
	Look.Paint(row.stripe, Look.Faction(p).edge)
	Look.SetIcon(row.icon, p.class or "unknown")
	local tint = Look.Tint(row.data.id)
	if tint then Look.Paint(row.fill, tint, 0.3) end
	row.fill:SetShown(tint ~= nil)
end

local function BuildTall(row)
	BuildBase(row, 40, 15, -10)
	row.marks = {}
	local last
	for _, mark in ipairs({ "kos", "avoid", "friend", "fav" }) do
		local b = Look.Button(row, 27, 24, "", function() ns.ToggleMark(row.data.id, mark) end)
		if last then b:SetPoint("RIGHT", last, "LEFT", -4, 0) else b:SetPoint("TOPRIGHT", -10, -8) end
		Look.Tip(b, Look.MARK[mark].label)
		row.marks[mark], last = b, b
	end
	row.name = ns.RowText(row, "GameFontNormalLarge")
	row.name:SetPoint("TOPLEFT", 68, -11)
	row.sub = ns.RowText(row, "GameFontHighlightSmall")
	row.sub:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
	row.guild = ns.CreateGuildLink(row)
	row.guild:SetPoint("LEFT", row.sub, "RIGHT", 6, 0)
	row.labels = ns.CreateLabelRow(row, 400, "+ Label")
	row.labels:SetPoint("TOPLEFT", 68, -37)
	row.times = ns.RowText(row, "GameFontHighlightSmall")
	row.times:SetPoint("TOPRIGHT", -10, -41)
	row.note = ns.CreateNoteBox(row, 514, 15)
	row.note:SetPoint("TOPLEFT", 73, -71)
end

local function InitTall(row, d)
	local p = ns.db.players[d.id]
	if not p then return end
	InitBase(row, p)
	row.name:SetText(ns.ColorName(d.id))
	row.sub:SetText(Facts(p))
	row.guild:SetGuild(p.guild, 535 - 68 - 14 - row.name:GetStringWidth() - row.sub:GetStringWidth())
	for mark, b in pairs(row.marks) do ns.PaintMarkButton(b, d.id, mark) end
	row.labels:SetPerson(d.id)
	d.times = d.times or ns.TimesTogether(d.id)
	row.times:SetText(Color(Look.GRAY, d.times > 1 and "Together: " .. d.times .. " times" or "First time together"))
	row.note:SetPerson(d.id)
end

local function BuildShort(row)
	BuildBase(row, 26, 11, -5)
	row.more = Look.Button(row, 25, 23, "+", function() ns.OpenCard(row.data.id, row.more, true) end)
	row.more:SetPoint("RIGHT", -5, 0)
	Look.Tip(row.more, "Tag, label or write a note")
	row.fav = Look.Button(row, 25, 23, "", function() ns.ToggleMark(row.data.id, "fav") end)
	row.fav:SetPoint("RIGHT", row.more, "LEFT", -4, 0)
	Look.Tip(row.fav, "Favorite")
	row.name = ns.RowText(row, "GameFontHighlight")
	row.name:SetPoint("TOPLEFT", 44, -5)
	row.name:SetPoint("TOPRIGHT", row.fav, "TOPLEFT", -5, 2)
	row.sub = ns.RowText(row, "GameFontHighlightSmall")
	row.sub:SetPoint("BOTTOMLEFT", 44, 5)
	row.sub:SetPoint("BOTTOMRIGHT", row.fav, "BOTTOMLEFT", -5, -2)
end

-- What stands out most between you and someone in a battleground.
local function History(id, p)
	if p.deaths then return "killed you " .. p.deaths end
	if p.groupDeaths then return "killed your group " .. p.groupDeaths end
	if p.kills then return "killed by you " .. p.kills end
	if p.groupKills then return "group killed " .. p.groupKills end
	local met = #ns.RunsWith(id)
	return met > 1 and "met " .. met .. " times" or "new"
end

local function InitShort(row, d)
	local p = ns.db.players[d.id]
	if not p then return end
	InitBase(row, p)
	row.name:SetText(ns.ColorName(d.id) .. Look.Marks(d.id, 13))
	local facts = Facts(p)
	d.history = d.history or History(d.id, p)
	row.sub:SetText((facts ~= "" and facts .. Color(Look.GRAY, ", ") or "") .. Color(Look.GRAY, d.history))
	ns.PaintMarkButton(row.fav, d.id, "fav")
end

-- People you know best come first.
local function Items(ids)
	local items = {}
	for _, id in ipairs(ids) do
		local p = ns.db.players[id]
		if p then items[#items + 1] = { id = id, known = (p.shared or 0) + (p.groups or 0), name = p.name } end
	end
	table.sort(items, function(a, b)
		if a.known ~= b.known then return a.known > b.known end
		return a.name < b.name
	end)
	return items
end

local function CreateSide(who, x, title, side)
	local s = CreateFrame("Frame", nil, who)
	s:SetPoint("TOPLEFT", x, 0)
	s:SetPoint("BOTTOMLEFT", x, 4)
	s:SetWidth(308)
	local bar = CreateFrame("Frame", nil, s)
	bar:SetPoint("TOPLEFT")
	bar:SetPoint("TOPRIGHT")
	bar:SetHeight(26)
	local fill = bar:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	local line = bar:CreateTexture(nil, "BORDER")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	line:SetHeight(2)
	local name = ns.RowText(bar, "GameFontHighlight")
	name:SetPoint("LEFT", 10, 0)
	local count = ns.RowText(bar, "GameFontHighlightSmall")
	count:SetPoint("RIGHT", -10, 0)
	s.list = ns.CreateScrollList(s, SHORT, BuildShort, InitShort, function(d) ns.OpenPerson(d.id) end)
	s.list:SetPoint("TOPLEFT", 0, -26)
	s.list:SetPoint("BOTTOMRIGHT", -20, 0)
	function s:SetPeople(ids)
		Look.Paint(fill, side.fill)
		Look.Paint(line, side.edge)
		name:SetText(Color(side.ink, title))
		count:SetText(Color(side.ink, #ids))
		self.list:Fill(Items(ids))
	end
	return s
end

function ns.CreateWho(parent)
	local who = CreateFrame("Frame", nil, parent)
	who.all = ns.CreateScrollList(who, TALL, BuildTall, InitTall, function(d) ns.OpenPerson(d.id) end)
	who.all:SetPoint("TOPLEFT")
	who.all:SetPoint("BOTTOMRIGHT", -22, 4)
	who.mine = CreateSide(who, 0, "Your team", { fill = "14284f", edge = "3f7de0", ink = "a9c8ff" })
	who.foes = CreateSide(who, 320, "Enemies", { fill = "541513", edge = "d8382c", ink = "ffb3a8" })

	who.hint = ns.RowText(who, "GameFontHighlightSmall")
	who.hint:SetPoint("BOTTOMRIGHT", who, "TOPRIGHT", 0, 14)
	who.hint:SetText(Color(Look.GRAY, "Press + to tag, label or write a note"))

	function who:SetRun(run)
		local pvp = PvPRun(run)
		self.pvp = pvp
		self:Leave()
		self.all:SetShown(not pvp)
		self.mine:SetShown(pvp)
		self.foes:SetShown(pvp)
		self.hint:SetShown(pvp)
		if pvp then
			self.mine:SetPeople(run.players)
			self.foes:SetPeople(run.foes)
		else
			self.all:Fill(Items(run.players))
		end
	end

	-- Shows changed marks, labels and notes without moving the lists.
	function who:Refresh()
		if not self:IsShown() then return end
		self.all:ForEachFrame(function(row) InitTall(row, row.data) end)
		self.mine.list:ForEachFrame(function(row) InitShort(row, row.data) end)
		self.foes.list:ForEachFrame(function(row) InitShort(row, row.data) end)
	end

	-- Files a note that is still being written.
	function who:Leave()
		self.all:ForEachFrame(function(row) row.note.EditBox:ClearFocus() end)
	end
	return who
end

-- The box ---------------------------------------------------------------------------

local STAYS = 60 -- seconds
local box
local waiting    -- the run whose box is about to appear
local offered = {}

local function BuildBox()
	box = CreateFrame("Frame", "PlayerJournalRecap", UIParent)
	ns.recap = box
	box:SetSize(400, 78)
	box:SetPoint("TOP", 0, -190)
	box:SetFrameStrata("HIGH")
	box:SetMovable(true)
	box:SetClampedToScreen(true)
	box:EnableMouse(true)
	box:RegisterForDrag("LeftButton")
	box:SetScript("OnDragStart", box.StartMoving)
	box:SetScript("OnDragStop", box.StopMovingOrSizing)
	box:Hide()
	local fill = box:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	Look.Paint(fill, Look.PLACE.fill, 0.96)
	Look.Border(box, 0, 2):Paint(Look.PLACE.edge)
	box.title = ns.RowText(box, "GameFontHighlight")
	box.title:SetPoint("TOPLEFT", 12, -13)
	box.title:SetPoint("TOPRIGHT", -34, -13)
	local close = Look.Button(box, 20, 20, "x", function() box:Hide() end)
	close:SetPoint("TOPRIGHT", -8, -8)
	box.open = Look.Button(box, 136, 25, Color(Look.GOLD, "See who was there"), function()
		box:Hide()
		ns.OpenRun(box.runId)
	end)
	box.open:SetOn(true, "7c1a10", "b0813a")
	box.open:SetPoint("BOTTOMLEFT", 12, 12)
	local hint = ns.RowText(box, "GameFontHighlightSmall")
	hint:SetPoint("LEFT", box.open, "RIGHT", 12, 0)
	hint:SetText(Color(Look.PLACE.sub, "Goes away after a minute"))
end

local function ShowBox(runId)
	local run = ns.db.runs[runId]
	if not run then return end
	if not box then BuildBox() end
	offered[runId] = true
	box.runId = runId
	local n = #run.players + #run.foes
	box.title:SetText(Color(Look.PLACE.ink, run.name .. (run.result and " (" .. run.result .. ")" or ""))
		.. "  " .. Color(Look.PLACE.sub, ns.Duration(run) .. ", " .. n .. (n == 1 and " other" or " others")))
	box:Show()
	local shown = {}
	box.shown = shown
	C_Timer.After(STAYS, function()
		if box.shown == shown then box:Hide() end
	end)
end

-- Called when a match ends, and when you leave any instance.
function ns.RunLeft(runId)
	local run = ns.db.runs[runId]
	if not ns.db.settings.recap or #run.players + #run.foes == 0 then return end
	local pvp = PvPRun(run)
	if pvp and offered[runId] or not pvp and run.stop - run.start < 60 then return end
	local token = {}
	waiting = token
	local function Try()
		if waiting ~= token then return end
		-- After a death you are outside too, but usually on the way back in.
		if UnitIsDeadOrGhost("player") or InCombatLockdown() then
			C_Timer.After(5, Try)
			return
		end
		waiting = nil
		ShowBox(runId)
	end
	C_Timer.After(3, Try)
end

-- Back inside, or on to the next one: the box can wait until that is over.
function ns.RunEntered(runId)
	if ns.db.runs[runId].result then return end -- this match has just ended
	waiting = nil
	if box then box:Hide() end
end
