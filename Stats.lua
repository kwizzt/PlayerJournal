-- The Stats page: totals and top lists over everything the journal holds, for all
-- your characters or the one you are playing.
local _, ns = ...
local Look, ui, Number = ns.Look, ns.ui, ns.Number
local Color = Look.Color

local WEEKS, TOP, SHOWN_MILESTONES = 8, 5, 4
local SAND, TEAL, BLUE = "c9a24a", "3fa79c", "6f9fe0"

-- Counting -------------------------------------------------------------------------

local FIRST_STEPS = { 10, 25, 50, 100 }

-- The next milestone above n: 10, 25, 50, 100, then every 100, and from 1,000 on every 500.
local function NextStep(n)
	for _, s in ipairs(FIRST_STEPS) do
		if n < s then return s end
	end
	local by = n < 1000 and 100 or 500
	return (math.floor(n / by) + 1) * by
end

-- What one of your characters had with people, which only the log and the runs can tell:
-- { [id] = { first, firstPlace, messages, kills, deaths, answered, unanswered } }, as in the profiles.
local function PeopleOf(char, done)
	local people = {}
	local function Met(id, t, place)
		if not ns.db.players[id] then return nil end
		local s = people[id]
		if not s then
			s = { first = t, firstPlace = place }
			people[id] = s
		elseif t < s.first then
			s.first, s.firstPlace = t, place
		end
		return s
	end
	for _, run in pairs(ns.db.runs) do
		if run.char == char then
			for _, id in ipairs(run.players) do Met(id, run.start, run.place) end
			for _, id in ipairs(run.foes) do Met(id, run.start, run.place) end
		end
	end
	ns.ReadLog("stats", function(t, id, kind, place, c)
		local s = c == char and Met(id, t, place)
		local total = s and ns.TotalOf(kind)
		if total then s[total] = (s[total] or 0) + 1 end
	end, function() done(people) end)
end

-- The largest `TOP` of { [key] = number }, without the zeros. Equal ones go by name.
local function Largest(numbers, name)
	local out = {}
	for key, n in pairs(numbers) do
		if n > 0 then
			-- Put in its place among the best so far, which are never more than a few.
			local at = #out + 1
			while at > 1 and (n > out[at - 1].n or n == out[at - 1].n and name(key) < name(out[at - 1].key)) do at = at - 1 end
			if at <= TOP then
				table.insert(out, at, { key = key, n = n })
				out[TOP + 1] = nil
			end
		end
	end
	return out
end

local function PlayerName(id) return ns.db.players[id].name end
local function Same(name) return name end

-- Midnight on the Monday of the week `t` is in.
local function WeekStart(t)
	local d = date("*t", t)
	local noon = date("*t", time({ year = d.year, month = d.month, day = d.day, hour = 12 }) - (d.wday + 5) % 7 * 86400)
	return time({ year = noon.year, month = noon.month, day = noon.day, hour = 0 })
end

-- How many of the times in `met` are in each of the last weeks.
local function Weeks(met)
	local weeks = {}
	local start = WeekStart(time())
	for i = WEEKS, 1, -1 do
		weeks[i] = { t = start, n = 0 }
		start = WeekStart(start - 3 * 86400)
	end
	for _, t in ipairs(met) do
		for i = WEEKS, 1, -1 do
			if t >= weeks[i].t then weeks[i].n = weeks[i].n + 1 break end
		end
	end
	return weeks
end

local FIRSTS = { dungeon = "First dungeon", raid = "First raid", bg = "First battleground", arena = "First arena match" }

-- Newest first. `met` has a time for each person, `together` the times with each.
local function Milestones(met, runs, together)
	local all = {}
	local function Steps(times, text)
		local step = NextStep(0)
		while step <= #times do
			all[#all + 1] = { t = times[step], text = Number(step) .. text }
			step = NextStep(step)
		end
	end
	Steps(met, "th person met")
	local starts, first = {}, {}
	for i, run in ipairs(runs) do
		starts[i] = run.start
		if not first[run.kind] and FIRSTS[run.kind] then
			first[run.kind] = true
			all[#all + 1] = { t = run.start, text = FIRSTS[run.kind] }
		end
	end
	Steps(starts, "th shared run")
	for id, times in pairs(together) do
		Steps(times, "th run with " .. PlayerName(id))
	end
	table.sort(all, function(a, b)
		if a.t ~= b.t then return a.t > b.t end
		return a.text < b.text
	end)
	return all
end

local function Add(numbers, key) numbers[key] = (numbers[key] or 0) + 1 end

-- `people` is every profile, or what PeopleOf found.
local function Summarize(people, char)
	local players = ns.db.players
	local s = { messages = 0, kills = 0, deaths = 0, gave = 0, unanswered = 0 }
	local messages, zones, guilds, fights, met = {}, {}, {}, {}, {}
	for id, c in pairs(people) do
		local p = players[id]
		if p then -- not deleted while counting
			local kills, deaths = c.kills or 0, c.deaths or 0
			messages[id] = c.messages or 0
			fights[id] = kills + deaths
			met[#met + 1] = c.first
			s.messages = s.messages + messages[id]
			s.kills, s.deaths = s.kills + kills, s.deaths + deaths
			s.gave, s.unanswered = s.gave + ns.Gave(c), s.unanswered + (c.unanswered or 0)
			local place = ns.db.places[c.firstPlace or 0]
			if place and not ns.MetFar(p) then Add(zones, place.zone) end
			if p.guild then Add(guilds, p.guild) end
		end
	end
	table.sort(met)
	local runs = {}
	for _, run in pairs(ns.db.runs) do
		if (not char or run.char == char) and ns.RunSize(run) > 0 then runs[#runs + 1] = run end
	end
	table.sort(runs, function(a, b) return a.start < b.start end)
	local together, times = ns.TogetherTimes(nil, char), {}
	for id, list in pairs(together) do times[id] = #list end

	s.people, s.since, s.runs = #met, met[1], #runs
	s.nextPeople = NextStep(s.people)
	s.ran = Largest(times, PlayerName)
	s.talked = Largest(messages, PlayerName)
	s.places = Largest(zones, Same)
	s.guilds = Largest(guilds, Same)
	s.opponents = Largest(fights, PlayerName)
	for _, o in ipairs(s.opponents) do o.you, o.they = people[o.key].kills or 0, people[o.key].deaths or 0 end
	s.weeks = Weeks(met)
	s.milestones = Milestones(met, runs, together)
	return s
end

-- Calls done(stats). `char` nil means all your characters.
function ns.CountStats(char, done)
	if not char then return done(Summarize(ns.db.players)) end
	PeopleOf(char, function(people) done(Summarize(people, char)) end)
end

-- Page -------------------------------------------------------------------------------

local function Panel(parent, x, y, w, h, title, sub)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(w, h)
	f:SetPoint("TOPLEFT", x, -y)
	Look.Fill(f, "000000", 0.25)
	Look.Border(f, 0, 1):Paint("6d6554")
	if title then
		local a = Look.Text(f, "GameFontNormal")
		a:SetPoint("TOPLEFT", 12, -11)
		a:SetText(title)
		local b = Look.Text(f, "GameFontHighlightSmall")
		b:SetPoint("TOPRIGHT", -12, -12)
		b:SetText(Color(Look.GRAY, sub or ""))
		f.empty = ns.CreateHint(f, f, "Nothing yet", w - 40)
	end
	return f
end

-- A row of a list. `idle`: there is nothing to open with it.
local function Row(panel, y, h, idle)
	local b = CreateFrame("Button", nil, panel)
	b:SetPoint("TOPLEFT", 6, -y)
	b:SetPoint("TOPRIGHT", -6, -y)
	b:SetHeight(h)
	if not idle then Look.Highlight(b, 0.08) end
	b:SetScript("OnEnter", function(self) Look.ShowCut(self, self.name) end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnClick", function(self) if self.open then self.open() end end)
	return b
end

local function PersonRow(b, id)
	Look.SetClassIcon(b.icon, ns.db.players[id])
	b.name:SetText(ns.ColorName(id))
	b.open = function() ns.OpenPerson(id) end
end

-- A list of names with a bar and a number each. `kind` is "person", "guild" or "place".
local function BarPanel(parent, x, y, w, h, title, sub, hue, kind)
	local f = Panel(parent, x, y, w, h, title, sub)
	local left = kind == "person" and 31 or 6
	local nameWidth = kind == "person" and 116 or 98
	local start = left + nameWidth + 6
	local room = w - 12 - start - 42
	f.rows = {}
	for i = 1, TOP do
		local b = Row(f, 36 + (i - 1) * 31, 30, kind == "place")
		b.icon = Look.Picture(b, 18, "LEFT", 6, 0)
		b.icon:SetShown(kind == "person")
		b.name = Look.Text(b, "GameFontHighlight")
		b.name:SetPoint("LEFT", left, 0)
		b.name:SetWidth(nameWidth)
		b.bar = b:CreateTexture(nil, "ARTWORK")
		b.bar:SetPoint("LEFT", start, 0)
		b.bar:SetHeight(12)
		Look.Paint(b.bar, hue)
		b.value = Look.Text(b, "GameFontHighlight")
		b.value:SetPoint("LEFT", b.bar, "RIGHT", 6, 0)
		f.rows[i] = b
	end
	function f:Fill(items)
		self.empty:SetShown(#items == 0)
		for i, b in ipairs(self.rows) do
			local item = items[i]
			b:SetShown(item ~= nil)
			if item then
				if kind == "person" then
					PersonRow(b, item.key)
				elseif kind == "guild" then
					b.name:SetText(Color(Look.GOLD, item.key))
					b.open = function() ns.OpenGuild(item.key) end
				else
					b.name:SetText(Color(Look.TEXT, item.key))
				end
				b.bar:SetWidth(math.max(2, item.n / items[1].n * room))
				b.value:SetText(Number(item.n))
			end
		end
	end
	return f
end

local function WeekPanel(parent, x, y, w, h)
	local f = Panel(parent, x, y, w, h, "New people each week", "week starting")
	local step, floor, room = (w - 24) / WEEKS, 30, h - 30 - 36 - 16
	local line = f:CreateTexture(nil, "ARTWORK")
	line:SetPoint("BOTTOMLEFT", 12, floor)
	line:SetPoint("BOTTOMRIGHT", -12, floor)
	line:SetHeight(1)
	Look.Paint(line, "8b8272")
	f.columns = {}
	for i = 1, WEEKS do
		local c = { bar = f:CreateTexture(nil, "ARTWORK") }
		local mid = 12 + (i - 0.5) * step
		c.bar:SetPoint("BOTTOMLEFT", mid - 10, floor + 1)
		c.bar:SetWidth(20)
		Look.Paint(c.bar, BLUE)
		c.value = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		c.value:SetPoint("BOTTOM", c.bar, "TOP", 0, 3)
		c.day = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		c.day:SetPoint("TOP", c.bar, "BOTTOM", 0, -6)
		f.columns[i] = c
	end
	function f:Fill(weeks)
		local most = 1
		for _, week in ipairs(weeks) do most = math.max(most, week.n) end
		self.empty:Hide()
		for i, c in ipairs(self.columns) do
			c.bar:SetHeight(math.max(1, weeks[i].n / most * room))
			c.bar:SetAlpha(weeks[i].n > 0 and 1 or 0)
			c.value:SetText(Number(weeks[i].n))
			-- Every second week is named, ending with this one.
			c.day:SetText((WEEKS - i) % 2 == 0 and Color(Look.GRAY, date("%m-%d", weeks[i].t)) or "")
		end
	end
	return f
end

local function OpponentPanel(parent, x, y, w, h)
	local f = Panel(parent, x, y, w, h, "Opponents", "kills")
	for text, right in pairs({ you = -44, they = -12 }) do
		local fs = Look.Text(f, "GameFontHighlightSmall")
		fs:SetPoint("TOPRIGHT", right, -31)
		fs:SetText(Color(Look.GRAY, text))
	end
	f.rows = {}
	for i = 1, TOP do
		local b = Row(f, 47 + (i - 1) * 30, 29)
		b.icon = Look.Picture(b, 18, "LEFT", 6, 0)
		b.name = Look.Text(b, "GameFontHighlight")
		b.name:SetPoint("LEFT", 31, 0)
		b.name:SetWidth(w - 12 - 31 - 66)
		b.you = Look.Text(b, "GameFontHighlight")
		b.you:SetPoint("RIGHT", -38, 0)
		b.they = Look.Text(b, "GameFontHighlight")
		b.they:SetPoint("RIGHT", -6, 0)
		f.rows[i] = b
	end
	function f:Fill(items)
		self.empty:SetShown(#items == 0)
		for i, b in ipairs(self.rows) do
			local item = items[i]
			b:SetShown(item ~= nil)
			if item then
				PersonRow(b, item.key)
				b.you:SetText(Look.DimZero(item.you, Number(item.you)))
				b.they:SetText(Look.DimZero(item.they, Number(item.they)))
			end
		end
	end
	return f
end

local function MilestonePanel(parent, x, y, w, h)
	local f = Panel(parent, x, y, w, h, "Milestones")
	f.rows = {}
	for i = 1, SHOWN_MILESTONES do
		local r = { text = Look.Text(f, "GameFontHighlight"), day = Look.Text(f, "GameFontHighlightSmall") }
		r.text:SetPoint("TOPLEFT", 12, -36 - (i - 1) * 34)
		r.text:SetWidth(w - 24)
		r.day:SetPoint("TOPLEFT", 12, -51 - (i - 1) * 34)
		f.rows[i] = r
	end
	local line = f:CreateTexture(nil, "ARTWORK")
	line:SetPoint("BOTTOMLEFT", 12, 32)
	line:SetPoint("BOTTOMRIGHT", -12, 32)
	line:SetHeight(1)
	Look.Paint(line, "6d6554")
	f.next = Look.Text(f, "GameFontNormalSmall")
	f.next:SetPoint("BOTTOMLEFT", 12, 13)
	function f:Fill(s)
		self.empty:SetShown(#s.milestones == 0)
		for i, r in ipairs(self.rows) do
			local m = s.milestones[i]
			r.text:SetText(m and m.text or "")
			r.day:SetText(m and Color(Look.GRAY, ns.Day(m.t)) or "")
		end
		self.next:SetText("Next: " .. Number(s.nextPeople) .. " people, " .. Number(s.nextPeople - s.people) .. " to go")
	end
	return f
end

local TILES = {
	{ "people", "people met" }, { "messages", "messages kept" }, { "runs", "shared runs" },
	{ "kills", "times you killed players" }, { "deaths", "times killed by players" },
	{ "unanswered", "buffs unanswered" },
}

-- The page's parts by the name of the numbers they show, see Summarize.
local PANELS = { "ran", "talked", "weeks", "places", "guilds", "opponents" }

function ns.BuildStats(parent)
	local page = { tiles = {} }
	ui.stats = page
	page.all = Look.Button(parent, 146, 27, "All characters", function() page:Show(nil) end)
	page.all:SetPoint("TOPLEFT", ns.INDENT - 4, 0)
	page.mine = Look.Button(parent, 146, 27, "", function() page:Show(ns.charId) end)
	page.mine:SetPoint("LEFT", page.all, "RIGHT", 4, 0)
	page.since = Look.Text(parent, "GameFontHighlightSmall")
	page.since:SetPoint("TOPRIGHT", 0, -8)
	for i, t in ipairs(TILES) do
		local f = Panel(parent, (i - 1) * 153, 38, 147, 54)
		f.value = Look.Text(f, "GameFontHighlightLarge")
		f.value:SetPoint("TOPLEFT", 12, -10)
		local text = Look.Text(f, "GameFontHighlightSmall")
		text:SetPoint("BOTTOMLEFT", 12, 9)
		text:SetText(Color(Look.GRAY, t[2]))
		f.text = text
		page.tiles[t[1]] = f
	end
	page.ran = BarPanel(parent, 0, 110, 296, 202, "You ran with most", "shared runs", SAND, "person")
	page.talked = BarPanel(parent, 308, 110, 296, 202, "You talked with most", "messages", SAND, "person")
	page.weeks = WeekPanel(parent, 616, 110, 296, 202)
	page.places = BarPanel(parent, 0, 330, 219, 210, "Busiest places", "people met", TEAL, "place")
	page.guilds = BarPanel(parent, 231, 330, 219, 210, "Guilds you know", "members met", SAND, "guild")
	page.opponents = OpponentPanel(parent, 462, 330, 219, 210)
	page.milestones = MilestonePanel(parent, 693, 330, 219, 210)

	function page:Refresh()
		-- With one character there is nothing to switch.
		local several = #ns.db.chars > 1
		if not several then self.char = nil end
		self.all:SetShown(several)
		self.mine:SetShown(several)
		self.mine.text:SetText(ns.me)
		self.all:SetOn(self.char == nil)
		self.mine:SetOn(self.char ~= nil)
		self.since:SetText(Color(Look.GRAY, "Counting..."))
		local char = self.char
		ns.CountStats(char, function(s)
			if char ~= self.char then return end -- the other button was pressed meanwhile
			self.stats = s
			self.since:SetText(Color(Look.GRAY, (char and not ns.db.settings.words and "Without people you only talked or mailed with. " or "") .. (s.since and "Counted from " .. ns.Day(s.since) .. " to today" or "Nothing recorded yet")))
			for key, f in pairs(self.tiles) do f.value:SetText(Number(s[key])) end
			if s.gave > 0 then self.tiles.unanswered.value:SetText(Number(s.unanswered) .. " of " .. Number(s.gave)) end
			for _, key in ipairs(PANELS) do self[key]:Fill(s[key]) end
			self.talked.empty:SetText(ns.WithoutWords("Nothing yet"))
			self.milestones:Fill(s)
		end)
	end

	function page:Show(char)
		self.char = char
		self:Refresh()
	end
end

function ns.RefreshStats() ui.stats:Refresh() end
