-- After a dungeon, raid or battleground: a small box that offers to show who was
-- there, and the page behind it, where you tag, label and note them all at once.
local _, ns = ...
local Look = ns.Look
local Color = Look.Color

local TALL, SHORT = 101, 37
local SIDE_W = 308 -- a side of a battleground
local NAME_W = SIDE_W - 20 - 44 - 64 -- the name in it, next to the scroll bar, the icon and the buttons

-- Who was there ------------------------------------------------------------------

local function BuildBase(row, size, left, top)
	row.stripe = Look.Stripe(row)
	row.icon = Look.Picture(row, size, "TOPLEFT", left, top)
end

local function InitBase(row, p)
	ns.FillIn(row.data.id)
	Look.Paint(row.stripe, Look.Faction(p).edge)
	Look.SetClassIcon(row.icon, p)
	Look.PaintRow(row, Look.Tint(row.data.id), 0.3)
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
	row.name = Look.Text(row, "GameFontNormalLarge")
	row.name:SetPoint("TOPLEFT", 68, -11)
	row.sub = Look.Text(row, "GameFontHighlightSmall")
	row.sub:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
	row.guild = ns.CreateGuildLink(row)
	row.guild:SetPoint("LEFT", row.sub, "RIGHT", 6, 0)
	row.labels = ns.CreateLabelRow(row, 400, "+ Label")
	row.labels:SetPoint("TOPLEFT", 68, -37)
	row.times = Look.Text(row, "GameFontHighlightSmall")
	row.times:SetPoint("TOPRIGHT", -10, -41)
	row.note = ns.CreateNoteBox(row, 514, 15)
	row.note:SetPoint("TOPLEFT", 73, -71)
end

local function InitTall(row, d)
	local p = ns.db.players[d.id]
	if not p then return end -- deleted since
	InitBase(row, p)
	row.name:SetText(ns.ColorName(d.id))
	row.sub:SetText(ns.LevelAndClass(p) or "")
	row.guild:SetGuild(p.guild, 470 - 68 - 14 - row.name:GetStringWidth() - row.sub:GetStringWidth())
	for mark, b in pairs(row.marks) do ns.PaintMarkButton(b, d.id, mark) end
	row.labels:SetPerson(d.id)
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
	row.name = Look.NameText(row, "GameFontHighlight")
	row.name:SetPoint("TOPLEFT", 44, -5)
	row.sub = Look.Text(row, "GameFontHighlightSmall")
	row.sub:SetPoint("BOTTOMLEFT", 44, 5)
	row.sub:SetPoint("BOTTOMRIGHT", row.fav, "BOTTOMLEFT", -5, -2)
end

-- What stands out most between you and someone in a battleground.
local function History(p, d)
	if p.deaths then return "killed you " .. ns.Times(p.deaths) end
	if p.groupDeaths then return "killed group " .. ns.Times(p.groupDeaths) end
	if p.kills then return "you killed them " .. ns.Times(p.kills) end
	if p.groupKills then return "group killed them " .. ns.Times(p.groupKills) end
	if d.times > 1 then return "together " .. d.times .. " times" end
	if d.against > 1 then return "against you " .. d.against .. " times" end
	return d.new and "new" or "met before"
end

local function InitShort(row, d)
	local p = ns.db.players[d.id]
	if not p then return end -- deleted since
	InitBase(row, p)
	row.name:SetPerson(d.id, NAME_W)
	local facts = ns.LevelAndClass(p)
	row.sub:SetText((facts and facts .. Color(Look.GRAY, ", ") or "") .. Color(Look.GRAY, History(p, d)))
	ns.PaintMarkButton(row.fav, d.id, "fav")
end

-- The people of a run, or its enemies. Those you know best come first.
local function Items(run, ids)
	local items = {}
	local with, against = ns.AllTimes()
	for _, id in ipairs(ids) do
		local p = ns.db.players[id]
		if p then items[#items + 1] = { id = id, times = with[id] or 0, against = against[id] or 0,
			known = (with[id] or 0) + (against[id] or 0), new = p.first >= run.start, name = p.name } end
	end
	table.sort(items, function(a, b)
		if a.known ~= b.known then return a.known > b.known end
		return a.name < b.name
	end)
	return items
end
ns.BestKnown = Items

-- One side of a battleground; `look` has its colors.
local function CreateSide(who, x, title, look)
	local s = CreateFrame("Frame", nil, who)
	s:SetPoint("TOPLEFT", x, 0)
	s:SetPoint("BOTTOMLEFT", x, 4)
	s:SetWidth(SIDE_W)
	local bar = CreateFrame("Frame", nil, s)
	bar:SetPoint("TOPLEFT")
	bar:SetPoint("TOPRIGHT")
	bar:SetHeight(26)
	Look.Fill(bar, look.fill)
	Look.Paint(Look.BottomLine(bar, 2), look.edge)
	local name = Look.Text(bar, "GameFontHighlight")
	name:SetPoint("LEFT", 10, 0)
	name:SetText(Color(look.ink, title))
	local count = Look.Text(bar, "GameFontHighlightSmall")
	count:SetPoint("RIGHT", -10, 0)
	s.list = ns.CreateScrollList(s, SHORT, BuildShort, InitShort, function(d) ns.OpenPerson(d.id) end,
		function(row) Look.ShowCut(row, row.name, row.sub) end)
	s.list:SetPoint("TOPLEFT", 0, -26)
	s.list:SetPoint("BOTTOMRIGHT", -20, 0)
	function s:SetPeople(run, ids)
		count:SetText(Color(look.ink, #ids))
		self.list:FillFor(run.start, Items(run, ids))
	end
	return s
end

-- Who was in a run: everyone with marks, labels and note, or for battlegrounds two
-- shorter lists, one per side.
function ns.CreateWho(parent)
	local who = CreateFrame("Frame", nil, parent)
	who.all = ns.CreateScrollList(who, TALL, BuildTall, InitTall, function(d) ns.OpenPerson(d.id) end)
	who.all:SetPoint("TOPLEFT")
	who.all:SetPoint("BOTTOMRIGHT", -22, 4)
	-- Blue and red here mean friend and enemy, whichever side you are on.
	who.mine = CreateSide(who, 0, "Your team", Look.FACTION.Alliance)
	who.foes = CreateSide(who, 320, "Enemies", Look.FACTION.Horde)

	who.hint = Look.Text(who, "GameFontHighlightSmall")
	who.hint:SetPoint("BOTTOMRIGHT", who, "TOPRIGHT", 0, 14)
	who.hint:SetText(Color(Look.GRAY, "Counts are for all time. Press + for tags, labels and a note"))

	function who:SetRun(run)
		local pvp = ns.IsPvPRun(run)
		self:Leave()
		self.all:SetShown(not pvp)
		self.mine:SetShown(pvp)
		self.foes:SetShown(pvp)
		self.hint:SetShown(pvp)
		if pvp then
			self.mine:SetPeople(run, run.players)
			self.foes:SetPeople(run, run.foes)
		else
			self.all:FillFor(run.start, Items(run, run.players))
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
	box = Look.CreateBox("PlayerJournalRecap", 400, 78, -190)
	ns.recap = box
	Look.Fill(box, Look.PLACE.fill, 0.96)
	Look.Border(box, 0, 2):Paint(Look.PLACE.edge)
	box.title = Look.Text(box, "GameFontHighlight")
	box.title:SetPoint("TOPLEFT", 12, -13)
	box.title:SetPoint("TOPRIGHT", -34, -13)
	local close = Look.Button(box, 20, 20, "x", function() box:Hide() end)
	close:SetPoint("TOPRIGHT", -8, -8)
	box.open = Look.Button(box, 136, 25, Color(Look.GOLD, "See who was there"), function()
		box:Hide()
		ns.OpenRun(box.runId, "who")
	end)
	box.open:SetOn(true, "7c1a10", "b0813a")
	box.open:SetPoint("BOTTOMLEFT", 12, 12)
	local hint = Look.Text(box, "GameFontHighlightSmall")
	hint:SetPoint("LEFT", box.open, "RIGHT", 12, 0)
	hint:SetText(Color(Look.PLACE.sub, "Goes away after a minute"))
end

local function ShowBox(runId)
	local run = ns.db.runs[runId]
	if not box then BuildBox() end
	offered[runId] = true
	box.runId = runId
	box.title:SetText(ns.RunTitle(run) .. "  "
		.. Color(Look.PLACE.sub, ns.Duration(run) .. ", " .. ns.Count(ns.RunSize(run), "other")))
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
	if not ns.db.settings.recap or ns.RunSize(run) == 0 then return end
	local pvp = ns.IsPvPRun(run)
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
