-- The Journey tab: plays the film of your way over the map, with the signs of what
-- happened, the people with you, and the slider below. Journey.lua makes the film and
-- JourneyMap.lua draws the map and the lines.
local _, ns = ...
local Journey, Look, ui = ns.Journey, ns.Look, ns.ui
local Color, Ink = Look.Color, Journey.Ink
local FILES, PARTY = Journey.FILES, Journey.PARTY

local WIDTH, HEIGHT = Journey.WIDTH, 490
local SPEEDS = { 0.5, 1, 2, 4 }
local BAR = 560          -- width of the slider
local HILLS = 80         -- columns of the hill that shows how many were with you
local CROWDED = 27       -- pixels between two signs on the map, and SLIDER_GAP on the slider
local SLIDER_GAP = 17
local NAME_HEIGHT = 11   -- pixels of a name at a sign
local REACH = 9          -- pixels around a dot in which you point at it
local RESTING = 0.3      -- seconds after which a mouse that lies still points at nobody new
local SHORT = 1800       -- yards: the view comes closer to a journey that is not wider
local STAYS = 4          -- seconds the name of a zone stays, unless a sign needs the place
local SETTLE = 3         -- seconds the picture may still move after the film stopped
local NAMES = 6          -- names shown for a raid
local SAID = 3           -- times a way of travel is said in words; after that you know its sign
local GONE = 180         -- seconds without someone until they left you
local BREAK = 6 * 3600   -- seconds without a path between two days of play
local LINGER = 0.5       -- seconds a card stays after the film went on
local WAY_BACK = 4 * 3600 -- seconds of someone's way shown when you point at them
local TITLE = 60         -- pixels at the top that the title needs
local SPIRIT = { 0.62, 0.82, 1 }

local ICON = { v = "skull", D = "skull", k = "swords", run = "gate", leap = "teleport", level = "dot" } -- others are named like their picture
local SIZE = { v = 24, k = 26, run = 26, met = 24, D = 15, boat = 24, zeppelin = 24 }
local SMALL = 22         -- pixels, for all other signs of travel
local INKS = { flight = "ffe6a0", hearth = "7fe0ff", teleport = "dcc8ff", portal = "dcc8ff", leap = "dcc8ff", summon = "f0b8ff", boat = "ffe6a0", zeppelin = "ffe6a0", tram = "ffe6a0" }

local RANGES = {
	{ "all", "Whole journey" }, { 30, "Last 30 days" }, { 7, "Last 7 days" }, { "day", "Last day played" },
}

local journey, film, map -- the page, the film it plays and its map

local function Near(from, to, rate, elapsed) return to + (from - to) * math.exp(-rate * elapsed) end
local function Clamp(n, least, most) return math.max(least, math.min(most, n)) end

local function Picture(parent, layer, file, size, sub)
	local texture = parent:CreateTexture(nil, layer, nil, sub)
	if file then texture:SetTexture(FILES .. file .. ".tga") end
	if size then texture:SetSize(size, size) end
	return texture
end

local function UnderTitle(x, y) return y < TITLE + 14 and math.abs(x - WIDTH / 2) < 190 end

local function Place(region, x, y) region:SetPoint("CENTER", map.view, "TOPLEFT", x, -y) end

local function CursorOn(frame)
	local x, y = GetCursorPosition()
	local scale = frame:GetEffectiveScale()
	return x / scale - frame:GetLeft(), frame:GetTop() - y / scale
end

-- "5 January", for a time, with the year when that is another.
local function DayName(t)
	return (date(date("%Y", t) == date("%Y") and "%d %B" or "%d %B %Y", t):gsub("^0", ""))
end

-- Words -----------------------------------------------------------------------------------

-- "with Roland Ironvale, Anna Lake and 3 others", or nil.
local function WithText(run)
	local n = #run.players
	if n == 0 then return nil end
	local names = {}
	for i = 1, math.min(n, n == 3 and 3 or 2) do names[i] = ns.ColorName(run.players[i]) end
	local left = n - #names
	if left > 0 then return "with " .. table.concat(names, ", ") .. " and " .. ns.Count(left, "other") end
	local last = table.remove(names)
	return "with " .. (#names > 0 and table.concat(names, ", ") .. " and " .. last or last)
end

local function RunFacts(run) return table.concat({ ns.Duration(run), WithText(run) }, ", ") end

-- The two lines of a sign's card.
local function CardText(e)
	local place = ns.PlaceText(e.place)
	if e.kind == "run" then return ns.RunTitle(e.run), RunFacts(e.run) end
	if e.kind == "D" then return Color(Look.AGAINST, e.text or "You died"), place end
	if e.kind == "level" then return Color(Look.GOLD, "You reached level " .. e.level), place end
	if e.kind == "v" then return ns.ColorName(e.id) .. Color(Look.AGAINST, " killed you"), place end
	if e.kind == "k" then return Color(Look.GOLD, "You killed ") .. ns.ColorName(e.id), place end
	local n = #(e.with or {})
	if n > 0 then return Color(Look.GOLD, "You met ") .. ns.ColorName(e.id) .. " and " .. (n == 1 and ns.ColorName(e.with[1]) or ns.Count(n, "other")), place end
	return Color(Look.GOLD, "You met ") .. ns.ColorName(e.id), ns.WhoText(ns.db.players[e.id])
end

local function AddPerson(id)
	GameTooltip:AddLine(ns.ColorName(id))
	GameTooltip:AddLine(ns.WhoText(ns.db.players[id]), 1, 1, 1)
	local with = ns.Together(id)
	if with then GameTooltip:AddLine(Color(Look.GRAY, "Together: " .. with)) end
end

local function AddRun(e)
	GameTooltip:AddLine(ns.RunTitle(e.run))
	local visits = e.visits
	if #visits > 1 then GameTooltip:AddLine(ns.Count(#visits, "visit") .. ", the latest first", 1, 1, 1) end
	for i = #visits, math.max(1, #visits - 4), -1 do
		local run = visits[i].run
		GameTooltip:AddLine(Color("ffffff", ns.When(run.start) .. ", " .. RunFacts(run)))
		if #run.bosses > 0 then GameTooltip:AddLine(Color(Look.GRAY, "Defeated: " .. table.concat(run.bosses, ", ")), 1, 1, 1, true) end
	end
end

local function AddTravels(e)
	GameTooltip:AddLine(Journey.TRAVEL_NAMES[e.kind])
	local visits = e.visits
	if #visits > 1 then GameTooltip:AddLine(ns.Count(#visits, "time") .. ", the latest first", 1, 1, 1) end
	for i = #visits, math.max(1, #visits - 4), -1 do
		GameTooltip:AddLine(Color("ffffff", ns.When(visits[i].t) .. ", " .. Journey.TravelText(visits[i].travel)))
	end
end

local function ShowSign(sign)
	local e = sign.event
	GameTooltip:SetOwner(sign, "ANCHOR_RIGHT")
	if e.travel then
		AddTravels(e)
		return GameTooltip:Show()
	elseif e.kind == "run" then
		AddRun(e)
	else
		local title, sub = CardText(e)
		if e.kind == "met" then AddPerson(e.id) else GameTooltip:AddLine(title) end
		if sub and e.kind ~= "met" then GameTooltip:AddLine(sub, 1, 1, 1) end
		local place = e.kind == "met" and ns.PlaceText(e.place)
		GameTooltip:AddLine(Color(Look.GRAY, (e.kind == "met" and "First met " or "") .. ns.When(e.t) .. (place and ", " .. place or "")))
	end
	if e.more and #e.more > 0 then
		local names = {}
		for i = 1, math.min(8, #e.more) do names[i] = ns.ColorName(e.more[i]) end
		if #e.more > 8 then names[9] = ns.Count(#e.more - 8, "other") end
		GameTooltip:AddLine("Also met here: " .. table.concat(names, ", "), 1, 1, 1, true)
	end
	if e.kind ~= "D" and e.kind ~= "level" then GameTooltip:AddLine(Color(Look.GRAY, e.kind == "run" and "Click for who was there" or "Click for their entry")) end
	GameTooltip:Show()
end

local function OpenSign(sign)
	local e = sign.event
	if e.kind == "run" then
		ns.OpenRun(e.visits[#e.visits].runId, "who")
	elseif e.kind ~= "D" and e.kind ~= "level" and not e.travel then
		ns.OpenPerson(e.id)
	end
end

-- Signs on the map ---------------------------------------------------------------------------

-- A class icon is cut round; its ring is on top.
local function RoundIcon(frame, size)
	local icon = Picture(frame, "ARTWORK", nil, size)
	icon:SetPoint("CENTER")
	local mask = frame:CreateMaskTexture()
	mask:SetTexture(FILES .. "dot.tga", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(icon)
	return icon, mask
end

local function MakeSign()
	local sign = CreateFrame("Button", nil, map.over)
	sign.icon = Picture(sign, "ARTWORK")
	sign.icon:SetPoint("CENTER")
	sign.round, sign.mask = RoundIcon(sign, 19)
	sign.round:AddMaskTexture(sign.mask)
	sign.face = Picture(sign, "OVERLAY", "face")
	sign.face:SetPoint("CENTER")
	sign.count = sign:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	sign.count:SetPoint("BOTTOMLEFT", sign, "BOTTOMRIGHT", -8, -2)
	sign.name = sign:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	sign.number = sign:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	sign.number:SetPoint("CENTER")
	sign:SetScript("OnEnter", function()
		journey.onSign = sign
		ShowSign(sign)
	end)
	sign:SetScript("OnLeave", function()
		journey.onSign, journey.held = nil, false
		GameTooltip:Hide()
	end)
	sign:SetScript("OnClick", OpenSign)
	return sign
end

local function FillSign(sign, e)
	sign.event = e
	local size, met, level = SIZE[e.kind] or SMALL, e.kind == "met", e.kind == "level"
	sign:SetSize(size, size)
	sign.face:SetSize(size, size)
	sign.icon:SetSize(size, size)
	sign.icon:SetShown(not met)
	sign.round:SetShown(met)
	sign.face:SetShown(met or level)
	sign.number:SetText(level and e.level or "")
	sign.icon:SetVertexColor(level and 0.13 or 1, level and 0.09 or 1, level and 0.05 or 1)
	if met then
		Look.SetClassIcon(sign.round, ns.db.players[e.id])
	else
		sign.icon:SetTexture(FILES .. (ICON[e.kind] or e.kind) .. ".tga")
	end
end

-- What a sign is called when the whole journey is lit up.
local function SignName(e)
	if e.kind == "run" then return Color(Look.PLACE.ink, e.run.name) end
	if e.kind == "D" or e.travel or e.kind == "level" then return "" end
	return Color(ns.ClassColor(ns.db.players[e.id]), ns.db.players[e.id].name:match("^%S+"))
end

local signs -- the pool of signs, see Journey.Pool

-- Takes the place at x, y in pixels for something, or returns what is there already.
local function TakeSpot(taken, x, y, gapX, gapY, thing)
	local column, row = math.floor(x / gapX), math.floor(y / gapY)
	for i = column - 1, column + 1 do
		for k = row - 1, row + 1 do
			local other = taken[i * 1000 + k]
			if other and math.abs(other[1] - x) < gapX and math.abs(other[2] - y) < gapY then return other[3] end
		end
	end
	taken[column * 1000 + row] = { x, y, thing }
	return nil
end

-- What words must not cover: a box of pixels around x, y, and `more` to the right of it.
local function AddBox(boxes, x, y, size, more)
	boxes[#boxes + 1] = { x - size / 2, x + size / 2 + (more or 0), y - size / 2, y + size / 2 }
end

-- The box of pixels around x, y for a word, or nil when it would cover another.
local function FreeBox(boxes, x, y, width, height)
	local left, right, top, bottom = x - width / 2, x + width / 2, y - height / 2, y + height / 2
	for _, b in ipairs(boxes) do
		if left < b[2] and right > b[1] and top < b[4] and bottom > b[3] then return nil end
	end
	return { left, right, top, bottom }
end

-- Returns a function that counts how much of a box of pixels has lines, companions or the
-- way you go next in it.
local GRID = 12 -- pixels
local function Traffic()
	local zoom, more = journey.layZoom, {}
	local atX, atY = Journey.At(film, journey.f)
	for step = 1, 24 do
		local x, y, _, s = Journey.At(film, math.min(film.walked, journey.f + step * 0.25))
		if s.land == map:Land() then
			more[#more + 1] = { x, y }
			-- The others go there too.
			if step % 4 == 0 then
				for _, h in ipairs(journey.here) do more[#more + 1] = { x + h.mapX - atX, y + h.mapY - atY } end
			end
		end
	end
	for _, h in ipairs(journey.here) do more[#more + 1] = { h.mapX, h.mapY } end
	local grid = map:Traffic(GRID / zoom, more)
	return function(box)
		local n = 0
		for column = math.floor(box[1] / GRID), math.floor(box[2] / GRID) do
			for row = math.floor(box[3] / GRID), math.floor(box[4] / GRID) do
				if grid[column * 65536 + row] then n = n + 1 end
			end
		end
		return n
	end
end

-- Writes the name of a sign where there is room, and the fewest lines: left of it, right,
-- below or above.
local function NameSign(sign, boxes, Crossings, x, y)
	local name, half = sign.name, sign:GetWidth() / 2
	name:SetText(SignName(sign.event))
	local width = name:GetStringWidth()
	if width == 0 then return end
	local beside, best, fewest = half + 2 + width / 2, nil, nil
	for _, side in ipairs({
		{ -beside, 0, "RIGHT", "LEFT", -1, 0 }, { beside, 0, "LEFT", "RIGHT", 1, 0 },
		{ 0, half + 7, "TOP", "BOTTOM", 0, -1 }, { 0, -half - 7, "BOTTOM", "TOP", 0, 1 },
	}) do
		local box = FreeBox(boxes, x + side[1], y + side[2], width, NAME_HEIGHT)
		local crossings = box and (sign.event.side == side[3] and -1 or Crossings(box)) -- best where it was
		if box and (not fewest or crossings < fewest) then best, fewest, side.box = side, crossings, box end
	end
	if not best then return name:SetText("") end
	boxes[#boxes + 1], sign.event.side = best.box, best[3]
	name:ClearAllPoints()
	name:SetPoint(best[3], sign, best[4], best[5], best[6])
end

-- Finds room for the names of the zones between the signs, away from the lines, and as
-- near to the middle as they can be: zone.off is how many pixels to the right and lower,
-- or nil when there is no room.
local function PlaceZoneNames(boxes, Crossings)
	local zoom = journey.layZoom
	for _, zone in ipairs(map:Zones()) do
		local was = zone.off
		zone.off = nil
		local width, height = zone.width * zoom, zone.height * zoom
		if width > 90 and not (map.lit > 0 and zone.name == film.zone) then -- the title says that one
			journey.ruler:SetText(zone.name)
			local wide = journey.ruler:GetStringWidth()
			zone.wide = wide
			local best, fewest
			local reachX, reachY = math.max(wide * 0.4, (width - wide) / 2), math.max(20, height * 0.4)
			local function Try(offX, offY)
				local box = math.abs(offY) < reachY and FreeBox(boxes, (zone.x + zone.width / 2) * zoom + offX, (zone.y + zone.height / 2) * zoom + offY, wide, 16)
				local crossings = box and Crossings(box)
				if box and (not fewest or crossings < fewest) then best, fewest, zone.off = box, crossings, { offX, offY } end
			end
			-- It stays where it is, or fades out and then comes up in another place.
			if was then Try(was[1], was[2]) end
			if fewest and fewest > 1 and journey.clock - zone.since > STAYS then best, fewest, zone.off = nil, nil, nil end
			local moves = not best and (zone.light or 0) > 0.02
			for step = 0, 26 do
				if best and was or moves or fewest == 0 then break end
				-- Up and down in the middle, then the same further left and right.
				local row, column = math.ceil(step % 9 / 2) * (step % 2 == 0 and 1 or -1), step < 9 and 0 or step < 18 and -1 or 1
				Try(column * reachX, row * 14)
			end
			if best and not was then zone.since = journey.clock end
			-- A name with lines all over is left out.
			if best and not was and fewest * GRID > wide * (map.lit > 0 and 0.2 or 0.35) then best, zone.off = nil, nil end
			boxes[#boxes + 1] = best
		end
	end
end

-- The words that rise from a place, see Pop.
local function AddWord(boxes, pop)
	local x, y = pop.x * journey.layZoom + pop.offX, pop.y * journey.layZoom + pop.offY
	local half = pop.text:GetStringWidth() / 2
	boxes[#boxes + 1] = { x - half, x + half, y - 12, y + 6 }
end

-- Chooses the signs that have room, the most important first, and then places the names.
local function ChooseSigns(current)
	local taken, boxes, chosen, zoom = {}, {}, {}, journey.layZoom
	if map.lit > 0 and journey.signsAt and not journey.signsAt.lit then -- at the end the zones are named anew
		for _, zone in ipairs(map:Zones()) do zone.light, zone.off = 0, nil end
	end
	local function Choose(e)
		local other = TakeSpot(taken, e.x * zoom, e.y * zoom, CROWDED, CROWDED, e)
		if not other then
			chosen[#chosen + 1], e.more = e, {}
		elseif e.kind == "met" and (other.kind == "met" or other.kind == "run") then
			table.insert(other.more, e.id) -- its sign is for all you met there
		end
	end
	if current then Choose(current) end -- the one that has the card
	for _, e in ipairs(film.ranked) do
		if e ~= current and e.f <= journey.f and e.land == map:Land() then Choose(e) end
	end
	signs:Assign(chosen, "event")
	for i, e in ipairs(chosen) do
		local sign, visits = signs.all[i], 0
		e.last = e.f -- the latest visit so far
		FillSign(sign, e)
		for _, visit in ipairs(e.visits or {}) do if visit.f <= journey.f then visits, e.last = visits + 1, visit.f end end
		local count = visits > 1 and "x" .. visits or e.kind == "met" and #e.more > 0 and "+" .. #e.more or ""
		sign.count:SetText(count)
		sign.name:SetText("")
		AddBox(boxes, e.x * zoom, e.y * zoom, sign:GetWidth(), count ~= "" and 8 or 0)
	end
	for _, tomb in ipairs(map:Tombs()) do AddBox(boxes, tomb.x * zoom, tomb.y * zoom, 16) end
	for _, pop in ipairs(journey.pops) do
		if pop.age and pop.said and pop.land == map:Land() then AddWord(boxes, pop) end
	end
	journey.boxes = boxes
	local Crossings = Traffic()
	if map.lit > 0 then
		local x, y, _, s = Journey.At(film, film.length)
		if s.land == map:Land() then AddBox(boxes, x * zoom, y * zoom, 26) end -- your dot
		for i = 1, signs.used do
			local e = signs.all[i].event
			NameSign(signs.all[i], boxes, Crossings, e.x * zoom, e.y * zoom)
		end
	end
	PlaceZoneNames(boxes, Crossings)
	journey.signsAt = { current = current, clock = journey.clock, next = journey.nextEvent, zoom = zoom, land = map:Land(), lit = map.lit > 0 }
end

local function PlaceSigns(current)
	local at = journey.signsAt
	current = current and (current.sign or current)
	-- At the end everything gets its place for the zoom the view is going to.
	journey.layZoom = map.lit > 0 and journey.follow and journey.zoomTo or map.zoom
	if not at or at.current ~= current or at.next ~= journey.nextEvent or at.land ~= map:Land() or at.lit ~= (map.lit > 0) or math.abs(journey.layZoom / at.zoom - 1) > 0.05 or map.lit < 1 and journey.clock - at.clock > 1 then
		ChooseSigns(current)
	end
	for i = 1, signs.used do
		local sign = signs.all[i]
		local e = sign.event
		local x, y = map:ToScreen(e.x, e.y)
		Place(sign, x, y)
		local fresh = (e == current or sign == journey.onSign) and 1 or map:FreshSign(e.last)
		sign:SetAlpha(math.min(fresh, UnderTitle(x, y) and 0.35 or 1))
		sign.name:SetAlpha(UnderTitle(x, y) and 0 or 1)
		-- One that just appeared starts large.
		local age = journey.clock - (e.shownAt or -9)
		local size = (SIZE[e.kind] or SMALL) * (e == current and 1.25 or 1) * (1 + 0.8 * math.max(0, 1 - age / 0.35))
		sign:SetSize(size, size)
		sign.icon:SetSize(size, size)
		sign.round:SetSize(size * 0.8, size * 0.8)
		sign.face:SetSize(size, size)
	end
end

-- Rings and words that rise from a place and fade, in journey.pops ----------------------------------------------

-- Finds a place for the words of a pop, clear of signs, names and other words: below, above
-- or beside it. Without one they are left out.
local function FindRoom(pop)
	local boxes, x, y = journey.boxes, pop.x * journey.layZoom, pop.y * journey.layZoom
	local wide = pop.text:GetStringWidth()
	local beside = wide / 2 + 20
	for _, off in ipairs({ { 0, 24 }, { 0, -20 }, { beside, 0 }, { -beside, 0 }, { 0, 38 }, { 0, -34 } }) do
		if FreeBox(boxes, x + off[1], y + off[2] - 3, wide, 16) then
			pop.offX, pop.offY = off[1], off[2]
			AddWord(boxes, pop)
			return true
		end
	end
	return false
end

-- `swirl` is 1 for light that turns outward, for someone who arrives, and -1 for inward.
local function Pop(x, y, land, ink, text, swirl)
	local free
	for _, pop in ipairs(journey.pops) do if not pop.age then free = pop break end end
	if not free then
		free = { ring = Picture(map.over, "OVERLAY", "ring"), text = map.over:CreateFontString(nil, "OVERLAY", "GameFontHighlight") }
		free.ring:SetBlendMode("ADD")
		free.swirl = Picture(map.over, "OVERLAY", "swirl")
		free.swirl:SetBlendMode("ADD")
		journey.pops[#journey.pops + 1] = free
	end
	free.x, free.y, free.land, free.age, free.turn = x, y, land, 0, swirl
	free.ring:SetVertexColor(ink[1], ink[2], ink[3])
	free.swirl:SetVertexColor(ink[1], ink[2], ink[3])
	free.text:SetText(text or "")
	free.said = text and FindRoom(free) or false
	free.text:SetShown(free.said)
	if free.said then journey.signsAt = nil end -- the names make room for it
	free.ring:SetShown(not swirl)
	free.swirl:SetShown(swirl ~= nil)
end

local function HidePop(pop)
	pop.age = nil
	pop.ring:Hide()
	pop.swirl:Hide()
	pop.text:Hide()
end

local function DrawSwirl(pop, x, y)
	local part = math.min(1, pop.age / 0.9)
	local size = pop.turn > 0 and 24 + 56 * part or 80 - 62 * part
	pop.swirl:SetSize(size, size)
	pop.swirl:SetRotation(-7 * part)
	pop.swirl:SetAlpha(math.sin(math.pi * math.min(1, 0.15 + part)) * 0.95)
	Place(pop.swirl, x, y)
end

local function DrawPops(elapsed)
	for _, pop in ipairs(journey.pops) do
		if pop.age then
			pop.age = pop.age + elapsed
			if pop.age > 1.8 or pop.land ~= map:Land() then
				HidePop(pop)
			else
				local x, y = map:ToScreen(pop.x, pop.y)
				local size = 14 + 46 * math.min(1, pop.age / 0.8)
				pop.ring:SetSize(size, size)
				pop.ring:SetAlpha(math.max(0, 1 - pop.age / 0.8))
				Place(pop.ring, x, y)
				if pop.turn then DrawSwirl(pop, x, y) end
				if pop.said then
					pop.text:SetShown(not UnderTitle(x + pop.offX, y + pop.offY))
					Place(pop.text, x + pop.offX, y + pop.offY - pop.age * 6)
					pop.text:SetAlpha(math.min(1, (1.8 - pop.age) * 2))
				end
			end
		end
	end
end

local function DropPops()
	for _, pop in ipairs(journey.pops) do HidePop(pop) end
end

-- People with you --------------------------------------------------------------------------------

local function MakeDot()
	local dot = { glow = Picture(map.over, "BACKGROUND", "glow"), rim = Picture(map.over, "BORDER", "dot"), core = Picture(map.over, "ARTWORK", "dot") }
	dot.glow:SetBlendMode("ADD")
	dot.rim:SetVertexColor(0.05, 0.03, 0.02)
	function dot:SetShown(shown)
		self.glow:SetShown(shown)
		self.rim:SetShown(shown)
		self.core:SetShown(shown)
	end
	function dot:Show() self:SetShown(true) end
	function dot:Hide() self:SetShown(false) end
	return dot
end

local dots, skulls

local function DrawDot(x, y, ink, size, light, ghost)
	local dot = dots:Take()
	for part, wide in pairs({ glow = size * 4, rim = size + 3, core = size }) do
		dot[part]:SetSize(wide, wide)
		Place(dot[part], x, y)
	end
	if ghost then ink = SPIRIT end
	dot.glow:SetVertexColor(ink[1], ink[2], ink[3], 0.55 * light)
	dot.rim:SetAlpha((ghost and 0.3 or 0.9) * light)
	dot.core:SetVertexColor(ink[1], ink[2], ink[3], (ghost and 0.6 or 1) * light)
end

-- Draws everyone the game told the place of at the time, and notes them in journey.here:
-- { id, x, y (on the screen), full }.
local function DrawOthers(t)
	dots:Clear()
	skulls:Clear()
	local here = {}
	journey.here = here
	local tail, turn = math.min(20, film.rate * 0.15), film.rate * 0.25
	for id in pairs(film.others) do
		local s, o, before = Journey.OtherAt(film, id, t)
		if s and s.land == map:Land() then
			local mapX, mapY = Journey.PlaceAt(s, t)
			local x, y = map:ToScreen(mapX, mapY)
			local ink, ghost = Ink(ns.ClassColor(ns.db.players[id])), s.kind == "g"
			local light = journey.hovered and journey.hovered ~= id and 0.45 or 1
			if s.kind == "b" then light = light * 0.55 end -- where they may have been
			-- Who is soon somewhere else fades out here and comes up there.
			if o.leaps then light = light * Clamp((o.stop - t) / turn, 0, 1) end
			if o.leapt then light = light * Clamp((t - o.t) / turn, 0, 1) end
			here[#here + 1] = { id = id, x = x, y = y, full = o.full, mapX = mapX, mapY = mapY }
			if o.full and not Journey.Dotted(s) then
				map:DrawEnd(s, mapX, mapY, ink, 2.5)
			elseif not Journey.Dotted(s) then
				local toX, toY = mapX, mapY
				for k = 1, 4 do
					local fromX, fromY = Journey.PlaceAt(s, t - k * tail)
					map:DrawTail(fromX, fromY, toX, toY, ink, (0.6 - 0.13 * k) * light)
					toX, toY = fromX, fromY
				end
			end
			DrawDot(x, y, ink, (o.full or id == journey.hovered) and 7 or 5, light, ghost)
			if ghost and o.full and s.how ~= "C" and before then
				local skull = skulls:Take()
				Place(skull, map:ToScreen(before.x[before.n], before.y[before.n]))
			end
		end
	end
end

-- Says who left your party when their line ends before yours does, and does not go on soon.
local function NoteLeavers(s, t)
	local now, party = {}, Journey.PartyAt(film, t)
	for _, h in ipairs(journey.here) do if h.full then now[h.id] = h end end
	if #journey.here <= PARTY and s.stop - t > 60 and not (s.how == "L" and t - s.t < GONE) then
		for id, h in pairs(journey.was) do
			if not now[id] and not (party and tContains(party.players, id)) and not Journey.BackSoon(film, id, t, GONE) then
				Pop(h.mapX, h.mapY, map:Land(), Ink(ns.ClassColor(ns.db.players[id])), "You and " .. ns.ColorName(id) .. " part ways")
			end
		end
	end
	journey.was = now
end

-- The names at the top right.
local function ListPeople(t)
	if journey.f > film.walked then return journey.people:SetText("") end
	local ids, known = {}, {}
	for _, h in ipairs(journey.here) do
		ids[#ids + 1] = h.id
		if h.full then known[#known + 1] = h.id end
	end
	local party = Journey.PartyAt(film, t)
	-- In a dungeon, or where the game told no places, the shared run knows who was there.
	if #ids == 0 and party then ids, known = party.players, #party.players <= PARTY and party.players or {} end
	local function ByName(a, b) return ns.db.players[a].name < ns.db.players[b].name end
	known = { unpack(known) }
	table.sort(known, ByName)
	local raid = #ids > PARTY
	local out = { #ids > 0 and Color(Look.GOLD, raid and "Raid: " .. #ids + 1 .. " people" or "With you") or nil }
	for i = 1, math.min(NAMES, #known) do
		out[#out + 1] = ns.ColorName(known[i]) .. " " .. Look.Icon(ns.db.players[known[i]].class or "unknown", 14)
	end
	local others = #ids - math.min(NAMES, #known)
	if raid and #known > 0 and others > 0 then out[#out + 1] = Color(Look.GRAY, "and " .. ns.Count(others, "other")) end
	journey.people:SetText(table.concat(out, "\n"))
end

-- Pointing at a dot: the film waits, and shows who it is and the whole of their way.
local function PointAt(t)
	local found
	if map.view:IsMouseOver() and not journey.pan and #journey.here > 0 then
		local x, y = CursorOn(map.view)
		local best = REACH * REACH
		for _, h in ipairs(journey.here) do
			local dx, dy = h.x - x, h.y - y
			if dx * dx + dy * dy < best then best, found = dx * dx + dy * dy, h end
		end
	end
	local id = found and found.id
	if id ~= journey.hovered and journey.clock - journey.mouseAt > RESTING then id = nil end
	if id == journey.hovered and (not id or journey.hoveredZoom == map.zoom) then return end
	if id ~= journey.hovered then
		if id then
			GameTooltip:SetOwner(map.view, "ANCHOR_CURSOR")
			AddPerson(id)
			GameTooltip:Show()
		else
			GameTooltip:Hide()
		end
	end
	journey.hovered, journey.hoveredZoom, journey.stale = id, map.zoom, true
	map:DrawPointed(id and Journey.WayOf(film, id, t - WAY_BACK, t, map:Land()), t, id and Ink(ns.ClassColor(ns.db.players[id])))
end

-- You -----------------------------------------------------------------------------------------------

-- Whether a sign is where you are at the end.
local function OnSign(x, y)
	for i = 1, signs.used do
		local e = signs.all[i].event
		if math.abs(e.x - x) * map.zoom < 26 and math.abs(e.y - y) * map.zoom < 26 then return true end
	end
	return false
end

-- The gryphon turns to where you fly.
local function Turn(x, y, s, elapsed)
	local toX, toY, _, ahead = Journey.At(film, journey.f + 0.3)
	if ahead ~= s or toX == x and toY == y then return end
	local off = (math.atan2(x - toX, y - toY) - journey.heading + math.pi) % (2 * math.pi) - math.pi
	journey.heading = journey.heading + (journey.flying == s and Near(0, off, 6, elapsed) or off)
	journey.flying = s
end

-- While the film stops at a sign, the sign stands for you.
local function DrawYou(x, y, s, atSign, elapsed)
	local screenX, screenY = map:ToScreen(x, y)
	local spirit, clock = map.spirit, journey.clock
	local you, here = journey.you, s.land == map:Land()
	for _, part in ipairs({ you.dot, you.glow, you.light }) do part:SetShown(here) end
	you.vessel:SetShown(here and s.vessel ~= nil)
	if not here then return end
	local covers = map.lit > 0 and OnSign(x, y)
	you.dot:SetAlpha((atSign or s.vessel) and 0 or covers and 1 - map.lit or 1 - spirit)
	you.vessel:SetAlpha(atSign and 0 or 1)
	if s.vessel then
		if s.vessel == "flight" then Turn(x, y, s, elapsed) end
		you.vessel:SetTexture(FILES .. s.vessel .. ".tga")
		you.vessel:SetRotation(s.vessel == "flight" and journey.heading or 0)
		Place(you.vessel, screenX, screenY + 1.5 * math.sin(clock * 2.2))
	end
	local size = Near(34, 58, 1, spirit) + 5 * math.sin(clock * 3)
	you.glow:SetSize(size * 1.9, size * 1.9)
	you.light:SetSize(size * 0.55, size * 0.55)
	you.light:SetAlpha(spirit)
	you.glow:SetVertexColor(1 - 0.38 * spirit, 0.83 - 0.01 * spirit, 0.37 + 0.63 * spirit, 0.95)
	for _, part in ipairs({ you.dot, you.glow, you.light }) do Place(part, screenX, screenY) end
	if not Journey.Dotted(s) then map:DrawEnd(s, x, y, Ink("ffd45e"), 3.9) end
end

-- Camera ------------------------------------------------------------------------------------------------

-- What the view should show: the way a little back and ahead, or all of it at the end.
local function Aim(x, y)
	local left, right, top, bottom = x, x, y, y
	local function Include(atX, atY)
		left, right, top, bottom = math.min(left, atX), math.max(right, atX), math.min(top, atY), math.max(bottom, atY)
	end
	local land, wide, high, least, most = map:Land(), 0.62, 0.55, map:Filled(), map:Most()
	local bounds = film.bounds[land]
	if journey.f > film.walked then
		wide, high, least = 0.8, 0.86, map:Least()
		Include(bounds.left, bounds.top - TITLE / map.zoom)
		Include(bounds.right, bounds.bottom)
	else
		-- Where the view shows all of your way on the continent it can't swing.
		local all = math.min(WIDTH * wide / math.max(1, bounds.right - bounds.left), HEIGHT * high / math.max(1, bounds.bottom - bounds.top))
		most = math.min(most, math.max(most * film.closest, all))
		-- Not beyond a leap: there the view goes on when you do.
		local _, _, _, now = Journey.At(film, journey.f)
		for step = -2, 6 do
			local atX, atY, _, s = Journey.At(film, Clamp(journey.f + step * 0.5, 0, film.walked))
			if s.land == land and s.leg == now.leg then Include(atX, atY) end
		end
	end
	local zoom = math.min(WIDTH * wide / math.max(1, right - left), HEIGHT * high / math.max(1, bottom - top))
	return (left + right) / 2, (top + bottom) / 2, Clamp(zoom, least, math.max(least, most))
end

local function MoveCamera(x, y, elapsed, snap)
	-- Someone you point at stays under the mouse.
	map.playing = journey.follow and journey.f <= film.walked
	if not journey.follow or not snap and (journey.hovered or journey.held) then return map:Look(map.x, map.y, map.zoom) end
	local toX, toY, zoom = Aim(x, y)
	if not snap then
		toX, toY = Near(map.x, toX, 2.2, elapsed), Near(map.y, toY, 2.2, elapsed)
		-- Small changes are left alone, and the view comes closer slower than it draws back.
		if journey.f <= film.walked and math.abs(math.log(zoom / journey.zoomTo)) < 0.3 then zoom = journey.zoomTo end
		journey.zoomTo = zoom
		zoom = math.exp(Near(math.log(map.zoom), math.log(zoom), zoom > map.zoom and 0.7 or 1.6, elapsed))
	else
		journey.zoomTo = zoom
	end
	map:Look(toX, toY, zoom)
end

local function SetFollow(follow)
	journey.follow, journey.stale = follow, true
	journey.followButton:SetShown(not follow)
end

-- Title and names of the zones ----------------------------------------------------------------------------

local function NameZones(elapsed)
	local names = journey.zones
	names:Clear()
	for _, zone in ipairs(map:Zones()) do
		local x, y = map:ToScreen(zone.x + zone.width / 2, zone.y + zone.height / 2)
		local dark = (zone.light or 0) < 0.02
		zone.light = Near(zone.light or 0, zone.off and 1 or 0, 5, elapsed)
		if dark or not zone.at then zone.at = zone.off or { 0, 0 } end
		x, y = x + zone.at[1], y + zone.at[2]
		-- One that is cut off by the edge fades too.
		local inside = Clamp(math.min(WIDTH / 2 - math.abs(x - WIDTH / 2) - (zone.wide or 0) / 2, HEIGHT - 12 - y) / 16, 0, 1)
		if zone.light > 0.02 and inside > 0 and y > 0 and not UnderTitle(x, y) then
			local name = names:Take()
			if name.said ~= zone.name then
				name.said = zone.name
				name:SetText(zone.name)
			end
			name:SetAlpha(0.7 * zone.light * inside)
			Place(name, x, y)
		end
	end
end

-- "3 January to 30 June", or the day when it was only one.
local function DaysOf(way)
	local first, last = DayName(way.t[1]), DayName(way.t[#way.t])
	return first == last and first or first .. " to " .. last
end

local function ZoneName(land, x, y)
	local info = C_Map.GetMapInfoAtPosition(land.map, x / WIDTH, y / land.height)
	return info and info.name or ""
end

-- The zone all of the stretches are in, or nil.
local function OnlyZone(stretches)
	local name
	for _, s in ipairs(stretches) do
		for i = 1, s.n, math.max(1, s.n - 1) do
			local here = ZoneName(s.land, s.x[i], s.y[i])
			if name and here ~= name then return nil end
			name = here
		end
	end
	return name ~= "" and name or nil
end

local function WriteTitle(x, y, t, s, current)
	local land = map:Land()
	if journey.f > film.walked then
		journey.title:SetText(film.zone or C_Map.GetMapInfo(land.map).name)
		return journey.day:SetText(DaysOf(film.way))
	end
	local run = current and current.kind == "run" and current.run
	local place = run and run.name or ZoneName(land, x, y)
	local ghost = s.kind == "g"
	journey.title:SetText(ghost and Color("cfe6ff", place) or place)
	local level = Journey.LevelAt(film, t)
	journey.day:SetText(ghost and Color("a9d0ff", "Walking back from the graveyard")
		or DayName(t) .. (level and ", level " .. level or "") .. (s.vessel and not run and ", on a " .. (s.vessel == "flight" and "flight path" or s.vessel) or ""))
end

local function DrawCard(current, elapsed)
	local card = journey.card
	if current and current ~= card.event then
		card.event, card.age = current, 0
		local title, sub = CardText(current)
		card.title:SetText(title)
		card.sub:SetText(sub or "")
		card:SetSize(math.max(card.title:GetStringWidth(), card.sub:GetStringWidth()) + 22, sub and 42 or 26)
	elseif not current then
		card.event = nil
	end
	local x, y = 0, 0
	if current then x, y = map:ToScreen(current.x, current.y) end
	-- When you move the map, it goes out of view with its sign.
	local shown = current ~= nil and (journey.follow or x > 0 and x < WIDTH and y > 0 and y < HEIGHT and not UnderTitle(x, y))
	card:SetShown(shown)
	if not shown then return end
	card.age = card.age + elapsed
	card:SetAlpha(math.min(1, card.age * 6))
	local right = x + 22 + card:GetWidth() < WIDTH - 8
	card:ClearAllPoints()
	card:SetPoint(right and "LEFT" or "RIGHT", map.view, "TOPLEFT", x + (right and 22 or -22), -Clamp(y, 80, HEIGHT - 30))
end

-- Slider -----------------------------------------------------------------------------------------------------

local function SliderX(f) return f / film.length * BAR end

-- What stays the same while the film plays: dates, signs and the hill.
local function FillSlider()
	local bar = journey.bar
	bar.icons:Clear()
	local taken = {}
	for _, e in ipairs(film.ranked) do
		for _, visit in ipairs(e.visits or { e }) do
			local x = SliderX(visit.f)
			if (visit.stops or visit.kind == "level" or visit.travel and visit.kind ~= "flight") and not TakeSpot(taken, x, 0, SLIDER_GAP, 1, visit) then
				local icon = bar.icons:Take()
				icon.event = visit
				FillSign(icon, visit)
				local size = visit.kind == "level" and 20 or 15 -- room for the number
				icon:SetSize(size, size)
				icon.icon:SetSize(size, size)
				icon.round:SetSize(12, 12)
				icon.face:SetSize(size, size)
				icon:SetPoint("CENTER", bar, "LEFT", x, 19)
			end
		end
	end
	local way = film.way
	local first, latest = way.t[1], way.t[#way.t]
	local form = latest - first < 86400 and "%H:%M" or latest - first < 300 * 86400 and "%d %b" or "%b %Y"
	local last, lastX
	for i, label in ipairs(bar.labels) do
		local _, _, t = Journey.At(film, film.walked * (i - 1) / (#bar.labels - 1))
		local text = form == "%H:%M" and date(form, t) or (date(form, t):gsub("^0", ""))
		local x = SliderX(film.walked * (i - 1) / (#bar.labels - 1))
		local shown = text ~= last and (not lastX or x - lastX > 44)
		label:SetText(shown and Color(Look.GRAY, text) or "")
		label:SetPoint("CENTER", bar, "LEFT", x, -17)
		if shown then last, lastX = text, x end
	end
	for i, hill in ipairs(bar.hills) do
		local f = (i - 0.5) / HILLS * film.length
		local _, _, t, s = Journey.At(film, f)
		local n = Journey.CountAt(film, t)
		hill:SetShown(f < film.walked and (n > 0 or s.kind == "g"))
		hill:SetHeight(n > 0 and 2 + 1.6 * math.log(1 + n) or 2)
		Look.Paint(hill, s.kind == "g" and "8fc4ff" or n > PARTY and "ffb347" or "9fd873", 0.85)
	end
end

local function DrawSlider(ghost)
	local bar = journey.bar
	local x = SliderX(journey.f)
	bar.fill:SetWidth(math.max(1, x))
	bar.knob:SetPoint("CENTER", bar, "LEFT", x, 0)
	bar.knob:SetVertexColor(ghost and 0.6 or 1, ghost and 0.82 or 0.84, ghost and 1 or 0.4)
	for i = 1, bar.icons.used do
		local icon = bar.icons.all[i]
		icon:SetAlpha(icon.event.f <= journey.f and 1 or 0.45)
	end
end

-- Playing ---------------------------------------------------------------------------------------------------------

local function SetPlaying(playing)
	journey.playing = playing
	journey.play.icon:SetTexture(FILES .. (playing and "pause" or "play") .. ".tga")
end

local function Seek(f)
	journey.f = Clamp(f, 0, film.length)
	journey.nextEvent = nil
	journey.snap, journey.stale = true, true
	journey.was = {}
	DropPops()
end

-- What has begun since the last frame: a ring for each, and a word for a new level.
local function NoteEvents(events, next_, f, ring)
	while events[next_] and events[next_].f <= f do
		ring(events[next_])
		next_ = next_ + 1
	end
	return next_
end

local function RingEvent(e)
	e.shownAt = journey.clock
	if e.travel then
		local magic = not Journey.VESSELS[e.kind]
		return Pop(e.x, e.y, e.land, Ink(INKS[e.kind]), e.said and Color(INKS[e.kind], Journey.TRAVEL_NAMES[e.kind]), magic and 1 or nil)
	end
	Pop(e.x, e.y, e.land, Ink((e.kind == "v" or e.kind == "D") and "ff5a40" or e.kind == "k" and "ffffff" or e.kind == "run" and "7fb4ff" or ns.ClassColor(ns.db.players[e.id])))
end

local function RingLeave(l) Pop(l.x, l.y, l.land, Ink(INKS[l.kind]), nil, -1) end

local function RingLevel(l)
	l.shownAt = journey.clock
	Pop(l.x, l.y, l.land, Ink(Look.GOLD), Color(Look.GOLD, "Level " .. l.level))
end

local function Catch(f)
	local function Skip() end
	if journey.nextEvent then
		journey.nextEvent = NoteEvents(film.events, journey.nextEvent, f, RingEvent)
		journey.nextLevel = NoteEvents(film.levels, journey.nextLevel, f, RingLevel)
		journey.nextLeave = NoteEvents(film.leaves, journey.nextLeave, f, RingLeave)
	else -- after a leap nothing rings
		journey.nextEvent = NoteEvents(film.events, 1, f, Skip)
		journey.nextLevel = NoteEvents(film.levels, 1, f, Skip)
		journey.nextLeave = NoteEvents(film.leaves, 1, f, Skip)
	end
end

-- The event the film stops for, or just did.
local function Current(f, s)
	for i = journey.nextEvent - 1, 1, -1 do
		local e = film.events[i]
		if e.stops then return f <= math.min(film.walked, e.f + film.hold + (e.stretch == s and LINGER or 0)) and e.land == map:Land() and e or nil end
	end
end

local function Draw(elapsed)
	local snap = journey.snap
	journey.snap = false
	local f = journey.f
	local x, y, t, s = Journey.At(film, f)
	local land = Journey.LandAt(film, f, s)
	if land ~= map:Land() then
		map:SetLand(land)
		if journey.playing then journey.veiled = 1 end
		SetFollow(true) -- the place you looked at is on the other one
		snap = true
		journey.was = {}
	end
	-- A long leap on one continent looks like one to another.
	if s.leg ~= journey.leg and journey.playing and f <= film.walked and journey.follow then
		local toX, toY = map:ToScreen(x, y)
		if math.abs(toX - WIDTH / 2) > WIDTH * 0.4 or math.abs(toY - HEIGHT / 2) > HEIGHT * 0.4 then snap, journey.veiled = true, 1 end
	end
	journey.leg = s.leg
	Catch(f)
	local lit = Clamp((f - film.walked) / 1.1, 0, 1)
	map.lit = lit
	local spirit = s.kind == "g" and f < film.walked and 1 or 0
	map.spirit = snap and spirit or Near(map.spirit, spirit, 5, elapsed)
	if math.abs(map.spirit - spirit) < 0.01 then map.spirit = spirit end
	map:PaintSpirit()
	if snap then -- all signs and names find their places anew
		journey.signsAt = nil
		for _, zone in ipairs(map:Zones()) do zone.light, zone.off = 0, nil end
	end
	MoveCamera(x, y, elapsed, snap)
	map:Blend(elapsed, snap)
	map:DrawLines(f, snap)
	DrawOthers(t)
	NoteLeavers(s, t)
	local current = Current(f, s)
	journey.veiled = Near(journey.veiled, 0, 6, elapsed)
	journey.veil:SetAlpha(journey.veiled)
	DrawYou(x, y, s, current and f < current.f + film.hold, elapsed)
	PlaceSigns(current)
	DrawCard(current, elapsed)
	NameZones(snap and 9 or elapsed)
	DrawSlider(s.kind == "g" and f < film.walked)
	journey.wrote = journey.wrote + elapsed
	if snap or journey.wrote > 0.15 then
		journey.wrote = 0
		WriteTitle(x, y, t, s, current)
		ListPeople(t)
	end
	journey.t, journey.ended = t, f > film.walked
end

local function DragMap()
	local pan = journey.pan
	local x, y = CursorOn(map.view)
	if not pan.moved and math.abs(x - pan.x) + math.abs(y - pan.y) < 4 then return end
	pan.moved = true
	SetFollow(false)
	map:Look(map.x - (x - pan.x) / map.zoom, map.y - (y - pan.y) / map.zoom, map.zoom)
	pan.x, pan.y = x, y
end

local function Slide()
	local f = Clamp(CursorOn(journey.bar) / BAR * film.length, 0, film.length)
	journey.slidAt = journey.clock
	if f ~= journey.f then Seek(f) end
end

local function OnUpdate(_, elapsed)
	if not film then return end
	elapsed = math.min(elapsed, 0.1)
	journey.clock = journey.clock + elapsed
	if journey.pan then DragMap() end
	-- The film waits while you point at someone or at a sign, but does not stop for those
	-- who come under a mouse that was left there.
	local x, y = CursorOn(map.view)
	if x ~= journey.mouseX or y ~= journey.mouseY then journey.mouseX, journey.mouseY, journey.mouseAt = x, y, journey.clock end
	if journey.onSign and journey.clock - journey.mouseAt < RESTING then journey.held = true end
	if journey.sliding then
		-- All lines are drawn anew for it, so not in every frame.
		if journey.clock - journey.slidAt > 0.05 then Slide() end
	elseif journey.playing and not journey.hovered and not journey.held then
		journey.f = math.min(film.length, journey.f + elapsed * SPEEDS[journey.speed])
		if journey.f >= film.length then SetPlaying(false) end
		journey.stale = true
	end
	-- A still picture is not drawn again, once the camera and all that fades have come to rest.
	if journey.stale then journey.stale, journey.settled = false, journey.clock + SETTLE end
	if journey.clock < journey.settled then Draw(elapsed) end
	DrawPops(elapsed)
	PointAt(journey.t)
end

-- The film --------------------------------------------------------------------------------------------------------------

-- The time the chosen range begins.
local function RangeStart(paths)
	local range = journey.range
	if range == "all" then return 0 end
	if range ~= "day" then return time() - range * 86400 end
	-- An evening may go on after midnight.
	local first
	for i = #paths, 1, -1 do
		local t = tonumber(paths[i]:match("^%d+"))
		if first and first - Journey.EndOf(paths[i]) > BREAK then break end
		first = t
	end
	return first
end

-- How crowded the area you were in on a continent is with your lines, from 0 to 1: how many
-- of 100 by 100 cells have one.
local function Crowd(new, land, b)
	b.size = math.max(1, b.right - b.left, b.bottom - b.top)
	local mine, cell, seen, n = new.mine[1], b.size / 100, {}, 0
	for i = 1, mine.n do
		if mine.from[i].land == land and mine.from[i].kind ~= "f" then
			local x, y = mine.x1[i] / cell, mine.y1[i] / cell
			local dx, dy = mine.x2[i] / cell - x, mine.y2[i] / cell - y
			local steps = math.ceil(math.max(math.abs(dx), math.abs(dy), 1))
			for k = 0, steps do
				local at = math.floor(x + dx * k / steps) * 65536 + math.floor(y + dy * k / steps)
				if not seen[at] then seen[at], n = true, n + 1 end
			end
		end
	end
	b.crowd = Clamp((n / 10000 - 0.07) / 0.18, 0, 1)
end

-- What the page needs of a new film: the signs by importance, and how far the way goes on
-- each continent, and from when to when.
local function Prepare(new)
	new.ranked = {}
	for i, e in ipairs(new.signs) do new.ranked[i] = e end
	-- A friend's sign does not hide a dungeon.
	local function Rank(e) return e.run and 149 or e.kind == "met" and math.min(e.weight, 140) or e.weight end
	table.sort(new.ranked, function(a, b)
		if Rank(a) ~= Rank(b) then return Rank(a) > Rank(b) end
		return a.f > b.f
	end)
	local times = {}
	for _, e in ipairs(new.events) do
		if e.travel then
			times[e.kind] = (times[e.kind] or 0) + 1
			e.said = times[e.kind] <= SAID
		end
	end
	new.bounds = {}
	local way = new.way
	for i, s in ipairs(way.from) do
		local b = new.bounds[s.land]
		local x, y = way.x[i], way.y[i]
		if b then
			b.left, b.right, b.top, b.bottom = math.min(b.left, x), math.max(b.right, x), math.min(b.top, y), math.max(b.bottom, y)
			b.to = way.f[i]
		else
			new.bounds[s.land] = { left = x, right = x, top = y, bottom = y, from = way.f[i], to = way.f[i] }
		end
	end
	for land, b in pairs(new.bounds) do Crowd(new, land, b) end
	new.fades = Clamp(new.walked / 6, 5, 18) -- seconds in which a way loses most of what there is to see
	new.zone = OnlyZone(new.stretches)
	-- The faster the film goes, the further off the view stays, so that it does not swing.
	new.closest = math.min(1, (60 / new.rate) ^ 0.5)
	local widest = 0
	for land, b in pairs(new.bounds) do widest = math.max(widest, (b.right - b.left) / land.perYard, (b.bottom - b.top) / land.perYardDown) end
	if widest > SHORT then new.closest = new.closest * 0.62 end
end

local function ShowHint(text)
	journey.hint:SetText(text or "")
	journey.map:SetShown(text == nil)
	journey.controls:SetShown(text == nil)
end

-- Makes the film anew. It goes on at the time it was at, or at the end when that was seen,
-- or starts from the beginning.
local function Load(keep)
	local at = keep and journey.t or nil
	local playing, ended = not at or journey.playing, keep and journey.ended
	film, journey.hovered = nil, nil
	if not keep then SetFollow(true) end
	map:DrawPointed(nil)
	local paths = ns.AllPaths()["c" .. journey.char]
	if not paths then
		return ShowHint(ns.db.settings.paths and "Your journey starts here.\n\nWalk around in the open world for a while, then come back to watch it."
			or "Your ways are not being saved.\n\nTurn on \"Where you go\" under Options, Saving. The gear at the top right opens them.")
	end
	ShowHint("Loading...")
	Journey.Make(journey.char, RangeStart(paths), function(new)
		if not new then
			local last = tonumber(paths[#paths]:match("^%d+"))
			return ShowHint(last < RangeStart(paths) and "You did not walk anywhere in this time." or "The game has no map of where you were in this time.")
		end
		Prepare(new)
		film = new
		journey.film = new
		map:SetFilm(new)
		ShowHint(nil)
		FillSlider()
		Seek(ended and new.length or at and Journey.MomentOf(new, at) or 0)
		SetPlaying(playing)
	end)
end

function ns.RefreshJourney() Load(true) end

-- Building --------------------------------------------------------------------------------------------------------------------

local function RangeMenu(root)
	local function GetRange() return journey.range end
	for _, range in ipairs(RANGES) do
		ns.AddChoice(root, range[2], range[1], GetRange, function(value)
			journey.range = value
			Load()
		end)
	end
	if #ns.db.chars < 2 then return end
	for id, char in ipairs(ns.db.chars) do
		ns.AddChoice(root, char.name, id, function() return journey.char end, function(value)
			journey.char = value
			Load()
		end)
	end
end

-- Larger than the dots of the others, in the gold of your line, with a bright middle.
local function YourDot(parent)
	local dot = CreateFrame("Frame", nil, parent)
	dot:SetSize(17, 17)
	for i, part in ipairs({ { 17, 0.07, 0.04, 0.01 }, { 13, 1, 0.78, 0.25 }, { 7, 1, 0.97, 0.82 } }) do
		local round = Picture(dot, "ARTWORK", "dot", part[1], i)
		round:SetPoint("CENTER")
		round:SetVertexColor(part[2], part[3], part[4])
	end
	return dot
end

local function BuildMap(page)
	local box = CreateFrame("Frame", nil, page)
	box:SetPoint("TOPLEFT")
	box:SetSize(WIDTH, HEIGHT)
	journey.map = box
	map = Journey.CreateMap(box, WIDTH, HEIGHT)
	map.view:SetPoint("TOPLEFT")
	local shade = Picture(map.over, "BACKGROUND", "shade", nil, -8)
	shade:SetAllPoints()
	Look.Border(box, 0, 1):Paint("6d5a34")

	local view = map.view
	view:EnableMouse(true)
	view:EnableMouseWheel(true)
	view:SetScript("OnMouseWheel", function(_, delta)
		if not film then return end
		local x, y = CursorOn(view)
		local mapX, mapY = map:FromScreen(x, y)
		local zoom = Clamp(map.zoom * 1.25 ^ delta, map:Least(), map:Most())
		SetFollow(false)
		-- The place under the mouse stays where it is.
		map:Look(mapX - (x - WIDTH / 2) / zoom, mapY - (y - HEIGHT / 2) / zoom, zoom)
	end)
	view:SetScript("OnMouseDown", function()
		if not film then return end
		local x, y = CursorOn(view)
		journey.pan = { x = x, y = y }
	end)
	view:SetScript("OnMouseUp", function()
		local pan = journey.pan
		journey.pan = nil
		if pan and not pan.moved and journey.hovered then ns.OpenPerson(journey.hovered) end
	end)

	-- Another continent comes up out of the dark.
	journey.veil = Picture(map.over, "OVERLAY", nil, nil, 7)
	journey.veil:SetAllPoints()
	journey.veil:SetColorTexture(0.03, 0.02, 0.02)

	-- Words and buttons are above all signs.
	local top = CreateFrame("Frame", nil, map.view)
	top:SetAllPoints()
	top:SetFrameLevel(map.over:GetFrameLevel() + 10)
	journey.title = top:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
	journey.title:SetPoint("TOP", 0, -10)
	journey.day = top:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	journey.day:SetPoint("TOP", 0, -34)
	journey.people = top:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	journey.people:SetPoint("TOPRIGHT", -14, -12)
	journey.people:SetJustifyH("RIGHT")
	journey.people:SetSpacing(4)
	journey.followButton = Look.Button(top, 110, 24, "Follow the way", function() SetFollow(true) end)
	journey.followButton:SetPoint("BOTTOMRIGHT", -10, 10)
	journey.followButton:Hide()

	local card = CreateFrame("Frame", nil, top)
	Look.Fill(card, "0c0a0a", 0.92)
	Look.Border(card, 0, 1):Paint("a8894c")
	card.title = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	card.title:SetPoint("TOPLEFT", 11, -7)
	card.sub = card:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	card.sub:SetPoint("TOPLEFT", 11, -24)
	card:Hide()
	journey.card = card

	signs, dots = Journey.Pool(MakeSign), Journey.Pool(MakeDot)
	skulls = Journey.Pool(function() return Picture(map.over, "ARTWORK", "skull", 13) end)
	journey.zones = Journey.Pool(function()
		local name = map.under:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
		local font, size = name:GetFont()
		name:SetFont(font, size, "OUTLINE")
		name:SetTextColor(1, 0.94, 0.72)
		return name
	end)
	journey.ruler = map.over:CreateFontString(nil, "BACKGROUND", "GameFontNormalLarge") -- only measures
	journey.ruler:Hide()
	journey.pops = {}
	journey.you = {
		glow = Picture(map.over, "BORDER", "glow"), light = Picture(map.over, "ARTWORK", "glow", nil, 1), dot = YourDot(top),
		vessel = Picture(top, "ARTWORK", nil, 32),
	}
	journey.you.glow:SetBlendMode("ADD")
	journey.you.light:SetBlendMode("ADD")
end

local function BuildBar(controls)
	local bar = CreateFrame("Frame", nil, controls)
	bar:SetSize(BAR, 22)
	bar:SetPoint("LEFT", 62, -2)
	bar:EnableMouse(true)
	bar:SetScript("OnMouseDown", function() journey.sliding, map.brief = true, true end)
	bar:SetScript("OnMouseUp", function()
		if journey.sliding then Slide() end
		journey.sliding, map.brief = false, false
		journey.snap, journey.stale = true, true
	end)
	local track = CreateFrame("Frame", nil, bar)
	track:SetPoint("LEFT")
	track:SetSize(BAR, 7)
	Look.Fill(track, "15100a")
	Look.Border(track, 1, 1):Paint("8a6f3c")
	bar.fill = track:CreateTexture(nil, "ARTWORK")
	bar.fill:SetPoint("LEFT")
	bar.fill:SetHeight(7)
	bar.fill:SetColorTexture(1, 1, 1)
	bar.fill:SetGradient("HORIZONTAL", CreateColor(0.55, 0.33, 0.06, 1), CreateColor(1, 0.83, 0.37, 1))
	bar.hills = {}
	for i = 1, HILLS do
		local hill = bar:CreateTexture(nil, "BACKGROUND")
		hill:SetPoint("BOTTOMLEFT", bar, "LEFT", (i - 1) * BAR / HILLS, 5)
		hill:SetWidth(BAR / HILLS)
		bar.hills[i] = hill
	end
	bar.labels = {}
	for i = 1, 6 do
		bar.labels[i] = bar:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	end
	bar.icons = Journey.Pool(function()
		local icon = MakeSign()
		icon:SetParent(bar)
		icon:SetScript("OnEnter", ShowSign) -- without a stop of the film
		icon:SetScript("OnClick", function()
			SetFollow(true)
			Seek(icon.event.f)
		end)
		return icon
	end)
	bar.knob = Picture(track, "OVERLAY", "knob")
	bar.knob:SetSize(12, 24)
	journey.bar = bar
end

local function BuildControls(page)
	local controls = CreateFrame("Frame", nil, page)
	controls:SetPoint("TOPLEFT", 0, -HEIGHT)
	controls:SetSize(WIDTH, 66)
	journey.controls = controls
	local play = CreateFrame("Button", nil, controls)
	play:SetSize(42, 42)
	play:SetPoint("LEFT", 4, -2)
	local fill = Picture(play, "BACKGROUND", "dot")
	fill:SetPoint("CENTER")
	fill:SetSize(38, 38)
	fill:SetVertexColor(0.36, 0.06, 0.05)
	Picture(play, "BORDER", "face"):SetAllPoints()
	play.icon = Picture(play, "ARTWORK", "play", 26)
	play.icon:SetPoint("CENTER")
	play:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		if journey.f >= film.length then
			Seek(0)
			SetFollow(true)
		end
		SetPlaying(not journey.playing)
	end)
	journey.play = play
	BuildBar(controls)

	journey.speed = 2
	local speed
	speed = Look.Button(controls, 44, 25, "1x", function()
		journey.speed = journey.speed % #SPEEDS + 1
		speed.text:SetText(SPEEDS[journey.speed] .. "x")
	end)
	speed:SetPoint("LEFT", journey.bar, "RIGHT", 26, 0)
	Look.Tip(speed, "How fast it plays")
	journey.speedButton = speed
	journey.menu = ns.CreateDropdown(page, 200, RangeMenu) -- stays when there is nothing to play
	journey.menu:SetPoint("LEFT", speed, "RIGHT", 10, 0)
end

function ns.BuildJourney(page)
	journey = { range = "all", char = ns.charId, follow = true, clock = 0, wrote = 0, slidAt = 0, veiled = 0, settled = 0, zoomTo = 1, layZoom = 1, mouseAt = 0, boxes = {}, f = 0, heading = 0, here = {}, was = {} }
	ui.journey = journey
	BuildMap(page)
	BuildControls(page)
	journey.hint = ns.CreateHint(page, page, "")
	journey.Seek, journey.SetPlaying, journey.canvas = Seek, SetPlaying, map
	page:SetScript("OnUpdate", OnUpdate)
	page:SetScript("OnHide", function() -- a long film takes much memory
		film, journey.film, journey.pan, journey.sliding = nil, nil, nil, nil
		map:SetFilm(nil)
		map.brief = false
		Journey.StopMaking()
		GameTooltip:Hide()
	end)
end
