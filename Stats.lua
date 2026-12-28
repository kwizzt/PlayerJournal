-- The Stats page: totals and top lists over everything the journal holds, for all
-- your characters or the one you are playing.
local _, ns = ...
local Look = ns.Look
local Color = Look.Color

local WEEKS, TOP, SHOWN_MILESTONES = 8, 5, 4
local SAND, TEAL, BLUE = "c9a24a", "3fa79c", "6f9fe0"
local TEXT = "e6e1d6"

-- Counting -------------------------------------------------------------------------

-- 1234567 to "1,234,567".
local function Number(n)
	local s = tostring(n)
	local left = #s % 3
	local out = s:sub(left + 1):gsub("(%d%d%d)", ",%1")
	return s:sub(1, left) .. (left == 0 and out:sub(2) or out)
end
ns.Number = Number

-- 10, 25, 50, 100, then every 100, and from 1,000 on every 500.
local function NextStep(n)
	for _, s in ipairs({ 10, 25, 50, 100 }) do
		if n < s then return s end
	end
	local by = n < 1000 and 100 or 500
	return (math.floor(n / by) + 1) * by
end

-- Everyone in the journal: { [id] = { first, place, messages, kills, deaths } }.
local function AllPeople()
	local people = {}
	for id, p in pairs(ns.db.players) do
		people[id] = { first = p.first, place = p.firstPlace, messages = p.messages, kills = p.kills, deaths = p.deaths }
	end
	return people
end

-- The same for one of your characters, which only the log and the runs can tell.
local function PeopleOf(char, done)
	local people = {}
	local function Met(id, t, place)
		if not ns.db.players[id] then return nil end
		local s = people[id]
		if not s then
			s = { first = t, place = place }
			people[id] = s
		elseif t < s.first then
			s.first, s.place = t, place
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

-- The largest `TOP` of { [key] = number }.
local function Largest(numbers, name)
	local keys = {}
	for k, v in pairs(numbers) do
		if v > 0 then keys[#keys + 1] = k end
	end
	table.sort(keys, function(a, b)
		if numbers[a] ~= numbers[b] then return numbers[a] > numbers[b] end
		return name(a) < name(b)
	end)
	local out = {}
	for i = 1, math.min(TOP, #keys) do out[i] = { key = keys[i], n = numbers[keys[i]] } end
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

local function Weeks(people)
	local weeks = {}
	local start = WeekStart(time())
	for i = WEEKS, 1, -1 do
		weeks[i] = { t = start, n = 0 }
		start = WeekStart(start - 3 * 86400)
	end
	for _, s in pairs(people) do
		for i = WEEKS, 1, -1 do
			if s.first >= weeks[i].t then weeks[i].n = weeks[i].n + 1 break end
		end
	end
	return weeks
end

local FIRSTS = { dungeon = "First dungeon", raid = "First raid", bg = "First battleground", arena = "First arena match" }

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
		if ns.db.players[id] then Steps(times, "th run with " .. PlayerName(id)) end
	end
	table.sort(all, function(a, b)
		if a.t ~= b.t then return a.t > b.t end
		return a.text < b.text
	end)
	return all
end

-- Calls done(stats). `char` nil means all your characters.
function ns.CountStats(char, done)
	local function Count(people)
		local s = { people = 0, messages = 0, kills = 0, deaths = 0 }
		local messages, zones, guilds, fights, met = {}, {}, {}, {}, {}
		for id, c in pairs(people) do
			local p = ns.db.players[id]
			if p then
				s.people = s.people + 1
				s.messages = s.messages + (c.messages or 0)
				s.kills = s.kills + (c.kills or 0)
				s.deaths = s.deaths + (c.deaths or 0)
				messages[id] = c.messages or 0
				fights[id] = (c.kills or 0) + (c.deaths or 0)
				met[#met + 1] = c.first
				local place = c.place and ns.db.places[c.place]
				if place then zones[place.zone] = (zones[place.zone] or 0) + 1 end
				if p.guild then guilds[p.guild] = (guilds[p.guild] or 0) + 1 end
			end
		end
		table.sort(met)
		local runs = {}
		for _, run in pairs(ns.db.runs) do
			if (not char or run.char == char) and #run.players + #run.foes > 0 then runs[#runs + 1] = run end
		end
		table.sort(runs, function(a, b) return a.start < b.start end)
		local together, times = ns.TogetherTimes(nil, char), {}
		for id, list in pairs(together) do
			if ns.db.players[id] then times[id] = #list end
		end
		s.runs = #runs
		s.since = met[1]
		s.ran = Largest(times, PlayerName)
		s.talked = Largest(messages, PlayerName)
		s.places = Largest(zones, Same)
		s.guilds = Largest(guilds, Same)
		s.opponents = Largest(fights, PlayerName)
		for _, o in ipairs(s.opponents) do o.you, o.they = people[o.key].kills or 0, people[o.key].deaths or 0 end
		s.weeks = Weeks(people)
		s.milestones = Milestones(met, runs, together)
		s.nextPeople = NextStep(s.people)
		done(s)
	end
	if char then PeopleOf(char, Count) else Count(AllPeople()) end
end

-- Page -------------------------------------------------------------------------------

local function Panel(parent, x, y, w, h, title, sub)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(w, h)
	f:SetPoint("TOPLEFT", x, -y)
	local fill = f:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	fill:SetColorTexture(0, 0, 0, 0.25)
	Look.Border(f, 0, 1):Paint("6d6554")
	if title then
		local a = ns.RowText(f, "GameFontNormal")
		a:SetPoint("TOPLEFT", 12, -11)
		a:SetText(title)
		local b = ns.RowText(f, "GameFontHighlightSmall")
		b:SetPoint("TOPRIGHT", -12, -12)
		b:SetText(Color(Look.GRAY, sub or ""))
		f.empty = f:CreateFontString(nil, "ARTWORK", "GameFontDisable")
		f.empty:SetPoint("CENTER")
		f.empty:SetText("Nothing yet")
	end
	return f
end

local function Row(panel, y, h)
	local b = CreateFrame("Button", nil, panel)
	b:SetPoint("TOPLEFT", 6, -y)
	b:SetPoint("TOPRIGHT", -6, -y)
	b:SetHeight(h)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	b:SetScript("OnClick", function(self) if self.open then self.open() end end)
	return b
end

local function PersonRow(b, id)
	Look.SetIcon(b.icon, ns.db.players[id].class or "unknown")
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
		local b = Row(f, 36 + (i - 1) * 31, 30)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetSize(18, 18)
		b.icon:SetPoint("LEFT", 6, 0)
		b.icon:SetShown(kind == "person")
		b.name = ns.RowText(b, "GameFontHighlight")
		b.name:SetPoint("LEFT", left, 0)
		b.name:SetWidth(nameWidth)
		b.bar = b:CreateTexture(nil, "ARTWORK")
		b.bar:SetPoint("LEFT", start, 0)
		b.bar:SetHeight(12)
		Look.Paint(b.bar, hue)
		b.value = ns.RowText(b, "GameFontHighlight")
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
					b.name:SetText(Color(TEXT, item.key))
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
		local fs = ns.RowText(f, "GameFontHighlightSmall")
		fs:SetPoint("TOPRIGHT", right, -31)
		fs:SetText(Color(Look.GRAY, text))
	end
	f.rows = {}
	for i = 1, TOP do
		local b = Row(f, 47 + (i - 1) * 30, 29)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetSize(18, 18)
		b.icon:SetPoint("LEFT", 6, 0)
		b.name = ns.RowText(b, "GameFontHighlight")
		b.name:SetPoint("LEFT", 31, 0)
		b.name:SetWidth(w - 12 - 31 - 66)
		b.you = ns.RowText(b, "GameFontHighlight")
		b.you:SetPoint("RIGHT", -38, 0)
		b.they = ns.RowText(b, "GameFontHighlight")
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
				b.you:SetText(Color(item.you > 0 and "ffffff" or "8f887a", Number(item.you)))
				b.they:SetText(Color(item.they > 0 and "ffffff" or "8f887a", Number(item.they)))
			end
		end
	end
	return f
end

local function MilestonePanel(parent, x, y, w, h)
	local f = Panel(parent, x, y, w, h, "Milestones")
	f.rows = {}
	for i = 1, SHOWN_MILESTONES do
		local r = { text = ns.RowText(f, "GameFontHighlight"), day = ns.RowText(f, "GameFontHighlightSmall") }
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
	f.next = ns.RowText(f, "GameFontNormalSmall")
	f.next:SetPoint("BOTTOMLEFT", 12, 13)
	function f:Fill(s)
		self.empty:SetShown(#s.milestones == 0)
		for i, r in ipairs(self.rows) do
			local m = s.milestones[i]
			r.text:SetText(m and m.text or "")
			r.day:SetText(m and Color(Look.GRAY, date("%Y-%m-%d", m.t)) or "")
		end
		self.next:SetText("Next: " .. Number(s.nextPeople) .. " people, " .. Number(s.nextPeople - s.people) .. " to go")
	end
	return f
end

local TILES = {
	{ "people", "people met" }, { "messages", "messages kept" }, { "runs", "shared runs" },
	{ "kills", "players you killed" }, { "deaths", "times killed by players" },
}

function ns.CreateStats(parent)
	local page = { tiles = {} }
	page.all = Look.Button(parent, 146, 27, "All characters", function() page:Show(nil) end)
	page.all:SetPoint("TOPLEFT", ns.INDENT - 4, 0)
	page.mine = Look.Button(parent, 146, 27, "", function() page:Show(ns.charId) end)
	page.mine:SetPoint("LEFT", page.all, "RIGHT", 4, 0)
	page.since = ns.RowText(parent, "GameFontHighlightSmall")
	page.since:SetPoint("TOPRIGHT", 0, -8)
	for i, t in ipairs(TILES) do
		local f = Panel(parent, (i - 1) * 184, 38, 176, 54)
		f.value = ns.RowText(f, "GameFontHighlightLarge")
		f.value:SetPoint("TOPLEFT", 12, -10)
		local text = ns.RowText(f, "GameFontHighlightSmall")
		text:SetPoint("BOTTOMLEFT", 12, 9)
		text:SetText(Color(Look.GRAY, t[2]))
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
		self.mine:SetShown(several)
		self.mine.text:SetText(ns.me)
		self.all:SetOn(self.char == nil, "5c4a1c", Look.GOLD)
		self.mine:SetOn(self.char ~= nil, "5c4a1c", Look.GOLD)
		self.since:SetText(Color(Look.GRAY, "Counting..."))
		local char = self.char
		ns.CountStats(char, function(s)
			if char ~= self.char then return end -- the other button was pressed meanwhile
			self.stats = s
			self.since:SetText(Color(Look.GRAY, s.since and "Counted from " .. date("%Y-%m-%d", s.since) .. " to today" or "Nothing recorded yet"))
			for key, f in pairs(self.tiles) do f.value:SetText(Number(s[key])) end
			for _, key in ipairs({ "ran", "talked", "weeks", "places", "guilds", "opponents" }) do self[key]:Fill(s[key]) end
			self.milestones:Fill(s)
		end)
	end

	function page:Show(char)
		self.char = char
		self:Refresh()
	end
	return page
end
