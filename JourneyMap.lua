-- The map of the Journey tab: the game's own map of the continent, sharp where you have
-- explored (or everywhere with the addon OpenMap), and the glowing lines on it.
--
-- Places are in map units, see Journey.lua. The map and the lines are on `canvas`, which
-- is scaled as a whole when the view comes closer; everything that keeps its size on the
-- screen is on `over`, see JourneyPage.lua.
local _, ns = ...
local Journey, Look = ns.Journey, ns.Look
local Find = Journey.Find

local FILES = "Interface\\AddOns\\PlayerJournal\\journey\\"
Journey.FILES = FILES

local SHARP, SHARPER = 1.35, 1.75 -- closer than the second the maps of the zones appear, further than the first they go; between the two it stays as it is
local CLOSEST = 2600     -- yards across the view at least
local BLEND = 0.5        -- seconds that takes
local FADES = 3.2        -- seconds in which a line loses most of its glow
local YOUNG = 9          -- and after which it has none left
local OLD = 0.12         -- the light that stays
local FRESH = 4          -- seconds before a way begins to fade away itself
local TRACE = 0.22       -- to what stays of it
local FEW = 12          -- your lines that are bright at once; more fade also in a short time
local FAR = 0.22         -- at the end: in so many lines, for each map unit across a crowded area, they become faint
local BRIGHT, SPARSE, CROWDED = 0.75, 0.33, 0.2 -- what the oldest way has at the end, on a short journey, a long one and when lines fill the area; the newest has all
local LONG = 70          -- lines that make a journey a long one
local STUB = 24          -- pixels: a shorter piece between ways walked again is left out
local MINE, THEIRS = 1200, 700 -- lines drawn at once, the newest first
local MANY = 700         -- after so many new ones all are drawn anew, without those walked again
local BRIEF = 700        -- of yours while the slider is dragged
local CELL = 7           -- pixels: a way walked again this close to a newer one is not drawn twice
local BESIDE = 8         -- but so many lines in a row are, or a bend would have gaps
local GLOW = 5           -- how much wider than its line the glow is
local GLOWS = 500        -- so many lines glow, the newest; at the end all do
local TURNS, SLOW = 4, 24 -- the glow of a line is brought up to date every so many frames, and how far it faded
local MARGIN = 0.6       -- lines are drawn this far around the view, in views
local DOTTED, DOT_GAP = 60, 5.5 -- walks from the graveyard and rides on boats drawn at once, pixels between two dots
local DOTS = { g = { 0.62, 0.82, 1 }, s = { 1, 0.9, 0.62 } }
local GOLD = "ffd45e"
local DOT, TOMB = 9, 18  -- pixels

local function Mix(a, b, part) return a + (b - a) * part end

local inks = {} -- "rrggbb" -> { r, g, b }
local function Ink(hex)
	inks[hex] = inks[hex] or { Look.RGB(hex) }
	return inks[hex]
end
Journey.Ink = Ink

-- Hands out things made by `make`, and takes them all back at once.
local function Pool(make)
	local pool = { all = {}, used = 0 }
	function pool:Take()
		self.used = self.used + 1
		local thing = self.all[self.used]
		if not thing then
			thing = make()
			self.all[self.used] = thing
		end
		thing:Show()
		return thing
	end
	function pool:Clear()
		for i = 1, self.used do self.all[i]:Hide() end
		self.used = 0
	end
	-- Makes the things those for `list`, in its order. Each keeps the one it had.
	function pool:Assign(list, key)
		local had, spare, all = {}, {}, {}
		for i, thing in ipairs(self.all) do
			if i <= self.used then had[thing[key]] = thing else spare[#spare + 1] = thing end
		end
		for i, item in ipairs(list) do all[i], had[item] = had[item] or false, nil end
		for _, thing in pairs(had) do
			thing:Hide()
			spare[#spare + 1] = thing
		end
		for i in ipairs(list) do
			all[i] = all[i] or table.remove(spare) or make()
			all[i]:Show()
		end
		for _, thing in ipairs(spare) do all[#all + 1] = thing end
		self.all, self.used = all, #list
	end
	return pool
end
Journey.Pool = Pool

-- Art of the map ----------------------------------------------------------------------

-- Fills `frame` with the pieces of a picture that the game keeps cut up.
local function Tiles(frame, files, width, height, tileWidth, tileHeight, x, y, all)
	local columns = math.ceil(width / tileWidth)
	for i, file in ipairs(files) do
		local column, row = (i - 1) % columns, math.floor((i - 1) / columns)
		local w, h = math.min(tileWidth, width - column * tileWidth), math.min(tileHeight, height - row * tileHeight)
		-- The file of a smaller piece at the end is a power of two large.
		local fileWidth, fileHeight = tileWidth, tileHeight
		if all.cut then fileWidth, fileHeight = 16, 16 while fileWidth < w do fileWidth = fileWidth * 2 end while fileHeight < h do fileHeight = fileHeight * 2 end end
		local tile = frame:CreateTexture(nil, "BACKGROUND")
		tile:SetTexture(file, nil, nil, "TRILINEAR")
		tile:SetTexCoord(0, w / fileWidth, 0, h / fileHeight)
		tile:SetSize(w, h)
		tile:SetPoint("TOPLEFT", x + column * tileWidth, -(y + row * tileHeight))
		all[#all + 1] = tile
	end
end

-- The zones of a continent: { map, name, x, y, width, height } in map units.
local function ZonesOf(land)
	local zones = {}
	for _, info in ipairs(C_Map.GetMapChildrenInfo(land.map, Enum.UIMapType.Zone, true) or {}) do
		local left, right, top, bottom = C_Map.GetMapRectOnMap(info.mapID, land.map)
		if left and right > left then
			zones[#zones + 1] = {
				map = info.mapID, name = info.name, x = left * Journey.WIDTH, y = top * land.height,
				width = (right - left) * Journey.WIDTH, height = (bottom - top) * land.height,
			}
		end
	end
	return zones
end

-- The parts of a zone you have explored. They have see-through edges, so those of
-- neighbors fit together.
local function DrawZone(parent, zone)
	local frame = CreateFrame("Frame", nil, parent)
	local layers = C_Map.GetMapArtLayers(zone.map)
	local parts = C_MapExplorationInfo.GetExploredMapTextures(zone.map)
	local tiles = { cut = true }
	if layers and layers[1] and parts then
		local layer = layers[1]
		local scale = zone.width / layer.layerWidth
		frame:SetScale(scale)
		frame:SetSize(layer.layerWidth, layer.layerHeight)
		frame:SetPoint("TOPLEFT", zone.x / scale, -zone.y / scale)
		for _, part in ipairs(parts) do
			if not part.isShownByMouseOver then
				Tiles(frame, part.fileDataIDs, part.textureWidth, part.textureHeight, layer.tileWidth, layer.tileHeight, part.offsetX, part.offsetY, tiles)
			end
		end
	end
	frame.tiles, frame.explored = tiles, parts and #parts or 0
	return frame
end

-- Drops the drawing of the zones where you have explored more since.
local function Renew(zones)
	for _, zone in ipairs(zones) do
		local parts = zone.drawn and C_MapExplorationInfo.GetExploredMapTextures(zone.map)
		if parts and #parts ~= zone.drawn.explored then
			zone.drawn:Hide()
			zone.drawn = nil
		end
	end
end

-- The addon OpenMap has all zones of the world sewn together, as squares of one large
-- picture. Which squares there are: { row, first column, last column }.
local OPENMAP = "Interface\\AddOns\\OpenMap\\Media\\Textures\\Forever\\"
local UNKNOWN = 0.55     -- how dark the unexplored land gets
local WAVES = 40        -- map units after which the drawing on the sea repeats
local SEA = { 0.76, 0.91, 1 } -- turns its olive sea into the blue-green of the coasts
local WHITE = { 1, 1, 1 }
local WORLD = 947
local SQUARE, EDGE = 510 / 16, 1 / 512 -- of the world map's own units, and the rim that repeats the neighbor
local SQUARES = {
	{ 2, 3, 6 }, { 2, 25, 28 }, { 3, 3, 6 }, { 3, 24, 28 }, { 4, 3, 10 }, { 4, 20, 28 },
	{ 5, 4, 10 }, { 5, 20, 27 }, { 6, 4, 11 }, { 6, 20, 27 }, { 7, 4, 11 }, { 7, 20, 26 },
	{ 8, 3, 11 }, { 8, 20, 26 }, { 9, 4, 10 }, { 9, 21, 26 }, { 10, 3, 10 }, { 10, 21, 26 },
	{ 11, 3, 10 }, { 11, 21, 27 }, { 12, 3, 10 }, { 12, 21, 27 }, { 13, 2, 10 }, { 13, 21, 27 },
	{ 14, 2, 10 }, { 14, 21, 26 }, { 15, 3, 10 }, { 15, 21, 26 }, { 16, 3, 10 }, { 16, 21, 25 },
	{ 17, 3, 9 }, { 17, 21, 23 }, { 18, 4, 5 },
}

-- OpenMap's squares on a continent as { file, x, y, width, height } in map units, or nil
-- without OpenMap. The names on them are English.
local function OpenMapOf(land)
	if not C_AddOns.IsAddOnLoaded("OpenMap") or GetLocale():sub(1, 2) ~= "en" then return nil end
	local left, right, top, bottom = C_Map.GetMapRectOnMap(land.map, WORLD)
	if not left or right <= left then return nil end -- an island that is not on the world map
	local world = C_Map.GetMapArtLayers(WORLD)[1]
	local across, down = Journey.WIDTH / (right - left), land.height / (bottom - top)
	local width, height = SQUARE / world.layerWidth, SQUARE / world.layerHeight
	local squares = {}
	for _, row in ipairs(SQUARES) do
		for column = row[2], row[3] do
			squares[#squares + 1] = {
				file = OPENMAP .. "MapZones\\" .. column .. "_" .. row[1],
				x = (column * width - left) * across, y = (row[1] * height - top) * down,
				width = width * across, height = height * down,
			}
		end
	end
	return squares
end

local function DrawSquare(parent, square)
	local tile = parent:CreateTexture(nil, "BACKGROUND")
	-- Another version of OpenMap may keep its pictures elsewhere.
	if tile:SetTexture(square.file, nil, nil, "TRILINEAR") == false then
		tile:Hide()
		return nil
	end
	tile:SetTexCoord(EDGE, 1 - EDGE, EDGE, 1 - EDGE)
	tile:SetSize(square.width, square.height)
	tile:SetPoint("TOPLEFT", square.x, -square.y)
	return { tiles = { tile } }
end

-- The sea around OpenMap's squares: its color on this continent, with light and dark
-- strokes. It hides the game's map, which is a blur from this close.
local function DrawSea(parent, land)
	local sea = {}
	local function Layer(sub, file, across, down, tint)
		local layer = parent:CreateTexture(nil, "BACKGROUND", nil, sub)
		if layer:SetTexture(OPENMAP .. file, "REPEAT", "REPEAT") == false then return layer:Hide() end
		layer:SetTexCoord(0, across, 0, down)
		layer:SetAllPoints()
		layer.tint, sea[#sea + 1] = tint, layer
	end
	Layer(-8, "MapSeaField\\" .. land.map, 1, 1, SEA)
	Layer(-7, "MapSeaDark", Journey.WIDTH / WAVES, land.height / WAVES)
	Layer(-6, "MapSeaLight", Journey.WIDTH / WAVES, land.height / WAVES)
	return sea
end

local function DrawLand(canvas, land)
	local art = CreateFrame("Frame", nil, canvas)
	art:SetAllPoints()
	local base = CreateFrame("Frame", nil, art)
	local layer = land.art
	base:SetScale(Journey.WIDTH / layer.layerWidth)
	base:SetSize(layer.layerWidth, layer.layerHeight)
	base:SetPoint("TOPLEFT")
	art.tiles = {}
	Tiles(base, C_Map.GetMapArtLayerTextures(land.map, land.layer), layer.layerWidth, layer.layerHeight, layer.tileWidth, layer.tileHeight, 0, 0, art.tiles)
	art.base = base
	art.sharp = CreateFrame("Frame", nil, art)
	art.sharp:SetAllPoints()
	art.sharp:SetFrameLevel(base:GetFrameLevel() + 1)
	art.zones = ZonesOf(land)
	art.parts = OpenMapOf(land)
	art.sea = art.parts and DrawSea(art.sharp, land) or {}
	for _, layer in ipairs(art.sea) do art.tiles[#art.tiles + 1] = layer end
	art.parts = art.parts or art.zones
	return art
end

-- The map ------------------------------------------------------------------------------------

-- As near to n as the edges of the map allow, or its middle when all of it is in view.
local function Within(n, least, most)
	if least > most then return (least + most) / 2 end
	return math.max(least, math.min(most, n))
end

function Journey.CreateMap(parent, width, height)
	local view = CreateFrame("Frame", nil, parent)
	view:SetSize(width, height)
	view:SetClipsChildren(true)
	Look.Fill(view, "10171a")
	local canvas = CreateFrame("Frame", nil, view)
	local lines = CreateFrame("Frame", nil, canvas)
	lines:SetAllPoints()
	local dim = CreateFrame("Frame", nil, view)
	dim:SetAllPoints()
	Look.Fill(dim, "08060a", 0.3)
	local under = CreateFrame("Frame", nil, view) -- the names of the zones
	under:SetAllPoints()
	local front = CreateFrame("Frame", nil, canvas) -- the way of the person you point at
	front:SetAllPoints()
	local over = CreateFrame("Frame", nil, view)
	over:SetAllPoints()
	-- From below: the map, the shade on it, the names of the zones, the lines, and what is on the lines.
	local level = view:GetFrameLevel()
	canvas:SetFrameLevel(level + 1)
	dim:SetFrameLevel(level + 10)
	under:SetFrameLevel(level + 11)
	lines:SetFrameLevel(level + 12)
	front:SetFrameLevel(level + 13)
	over:SetFrameLevel(level + 20)

	local map = { view = view, over = over, under = under, x = 0, y = 0, zoom = 1, spirit = 0, lit = 0, dimmed = 1 }
	local arts, art = {}, nil
	local film, land
	local level_, window, now = 1, nil, 0

	-- Camera --------------------------------------------------------------

	-- The zoom at which the whole continent is in view, and at which it fills the view.
	function map:Least() return math.min(width / Journey.WIDTH, height / land.height) end
	function map:Filled() return math.max(width / Journey.WIDTH, height / land.height) end
	function map:Most() return math.max(self:Filled(), width / (CLOSEST * land.perYard)) end

	function map:ToScreen(x, y) return (x - self.x) * self.zoom + width / 2, (y - self.y) * self.zoom + height / 2 end
	function map:FromScreen(x, y) return (x - width / 2) / self.zoom + self.x, (y - height / 2) / self.zoom + self.y end

	local function ShowSharp()
		local near = map.zoom / map:Filled()
		-- While the film goes on the map keeps one look.
		art.close = map.playing or near > (art.close and SHARP or SHARPER)
		if not art.close then return end
		local left, top = map:FromScreen(0, 0)
		local right, bottom = map:FromScreen(width, height)
		for _, part in ipairs(art.parts) do
			if not part.drawn and part.x < right and part.x + part.width > left and part.y < bottom and part.y + part.height > top then
				local Draw = part.file and DrawSquare or DrawZone
				part.drawn = Draw(art.sharp, part)
				if not part.drawn then
					art.parts = art.zones
					for _, layer in ipairs(art.sea) do layer:Hide() end
					return ShowSharp()
				end
				for _, tile in ipairs(part.drawn.tiles) do art.tiles[#art.tiles + 1] = tile end
				map:PaintSpirit(true)
			end
		end
	end

	-- Lets the maps of the zones appear or go.
	function map:Blend(elapsed, snap)
		local to = art.close and 1 or 0
		local part = art.part or to
		part = snap and to or part < to and math.min(to, part + elapsed / BLEND) or math.max(to, part - elapsed / BLEND)
		if part == art.part then return end
		art.part = part
		art.sharp:SetShown(part > 0)
		art.sharp:SetAlpha(part)
		-- What you have not explored is a blur from this close, and goes dark.
		art.base:SetAlpha(art.parts == art.zones and 1 - UNKNOWN * part or 1)
	end

	-- Points the view at a place, as far as the map reaches.
	function map:Look(x, y, zoom)
		zoom = math.max(self:Least(), math.min(self:Most(), zoom))
		local halfWidth, halfHeight = width / 2 / zoom, height / 2 / zoom
		self.x = Within(x, halfWidth, Journey.WIDTH - halfWidth)
		self.y = Within(y, halfHeight, land.height - halfHeight)
		self.zoom = zoom
		canvas:SetScale(zoom)
		canvas:ClearAllPoints()
		canvas:SetPoint("TOPLEFT", width / 2 / zoom - self.x, self.y - height / 2 / zoom)
		ShowSharp()
	end

	function map:SetLand(to)
		if land == to then return end
		if art then art:Hide() end
		land = to
		canvas:SetSize(Journey.WIDTH, land.height)
		art = arts[land]
		if not art then
			art = DrawLand(canvas, land)
			arts[land] = art
		end
		art:Show()
		window = nil
		self:PaintSpirit(true)
	end
	function map:Land() return land end
	function map:Zones() return art.zones end

	-- The world of the dead: gray and blue, by `spirit` from 0 to 1.
	local painted = 0
	function map:PaintSpirit(again)
		if not again and math.abs(painted - self.spirit) < 0.02 then return end
		painted = self.spirit
		local s = painted
		for _, tile in ipairs(art.tiles) do
			tile:SetDesaturation(s)
			local tint = tile.tint or WHITE
			tile:SetVertexColor((1 - 0.42 * s) * tint[1], (1 - 0.32 * s) * tint[2], (1 - 0.14 * s) * tint[3])
		end
	end

	-- Lines ---------------------------------------------------------------

	local function Strokes(file, sub, blend, on)
		return Pool(function()
			local line = (on or lines):CreateLine(nil, "ARTWORK", nil, sub)
			line:SetTexture(FILES .. file)
			line:SetBlendMode(blend)
			return line
		end)
	end
	local edges, glows = Strokes("line.tga", 0, "BLEND"), Strokes("soft.tga", 1, "ADD")
	local cores, hots = Strokes("line.tga", 2, "BLEND"), Strokes("line.tga", 3, "BLEND")
	-- What moves is drawn anew in every frame: the ends of the lines, and the tails of dots.
	local moving, movingGlow = Strokes("line.tga", 4, "BLEND"), Strokes("soft.tga", 1, "ADD")
	local dots = Pool(function()
		local dot = lines:CreateTexture(nil, "ARTWORK", nil, 5)
		dot:SetTexture(FILES .. "glow.tga")
		dot:SetBlendMode("ADD")
		return dot
	end)
	local tombs = Pool(function()
		local tomb = lines:CreateTexture(nil, "ARTWORK", nil, 6)
		tomb:SetTexture(FILES .. "tomb.tga")
		return tomb
	end)
	local pointed, pointedGlow = Strokes("line.tga", 1, "BLEND", front), Strokes("soft.tga", 0, "ADD", front)

	-- A line a little longer than it is, so that there is no gap in a bend.
	local function Place(line, x1, y1, x2, y2, size, grow)
		local dx, dy = x2 - x1, y2 - y1
		local length = math.sqrt(dx * dx + dy * dy)
		if length < 0.001 then line:Hide() return end
		local more = (grow or 0) / map.zoom / length
		line:SetStartPoint("TOPLEFT", canvas, x1 - dx * more, dy * more - y1)
		line:SetEndPoint("TOPLEFT", canvas, x2 + dx * more, -y2 - dy * more)
		line:SetThickness(size / map.zoom)
	end

	local pieces, young = {}, {} -- the lines drawn, and those of them that still lose light

	local mineAt, theirsAt = 0, 0 -- the last lines drawn
	local theirLevel = 1

	-- How many lines you had walked at a moment, as seen from far away: the same for any zoom.
	local function Lines(f)
		local mine = film.mine[1]
		return Find(mine.f, f, mine.n)
	end
	local lines_ = 0 -- so many now

	-- How much there is to see of what was at a moment, from 1 down to TRACE: less after some
	-- time, and also after you drew many new lines. At the end it depends on when in your
	-- time on this continent it was. `at` is Lines(f), if known.
	function map:Fresh(f, at)
		local newer = lines_ - (at or Lines(f))
		local past = math.max((now - f - FRESH) / film.fades, (newer - FEW) / FEW)
		local fresh = past > 0 and Mix(TRACE, 1, math.exp(-past)) or 1
		if self.lit == 0 then return fresh end
		-- The more crowded the area is with lines, the fainter the old ones, and the sooner.
		local bounds = film.bounds[land]
		if not bounds.last then
			bounds.last = Lines(bounds.to)
			local all = bounds.last - Lines(bounds.from)
			bounds.far = math.max(1, Mix(all / 6, math.min(all / 6, bounds.size * FAR), bounds.crowd))
			bounds.first = Mix(Mix(BRIGHT, SPARSE, math.min(1, all / LONG)), CROWDED, bounds.crowd)
		end
		return Mix(fresh, Mix(bounds.first, 1, math.exp(-math.max(0, bounds.last - (at or Lines(f))) / bounds.far)), self.lit)
	end

	-- The same for signs, which fade less, and not at the end.
	function map:FreshSign(f) return Mix(Mix(0.4, 1, self:Fresh(f)), 1, self.lit) end

	local function PaintPiece(p, light)
		local ink, dark, fresh = p.ink, Mix(0.62, 1, light), map:Fresh(p.f, p.at) * p.part
		if p.id then fresh = fresh ^ (1 + 0.7 * map.lit) end -- at the end the old ways of others are fainter than yours
		light = light * fresh * fresh * Mix(0.45, 1, math.min(1, map.zoom / 3)) -- from far off lines are close together
		p.core:SetVertexColor(ink[1] * dark, ink[2] * dark, ink[3] * dark, (p.flight and 0.55 or 1) * fresh)
		-- What you can see through must not lie over the next piece.
		if fresh < 0.8 and not p.cut then
			p.cut = true
			Place(p.core, p.x1, p.y1, p.x2, p.y2, p.size)
		end
		if p.edge and p.fresh ~= fresh then p.edge:SetVertexColor(0.08, 0.05, 0.01, 0.55 * fresh) end
		p.fresh = fresh
		if p.glow then
			p.glow:SetVertexColor(ink[1], ink[2], ink[3], 0.5 * light)
			p.hot:SetVertexColor(1, 0.98, 0.88, 0.85 * light)
		end
	end

	local function LightOf(p)
		return math.max(OLD + (1 - OLD) * math.exp(-math.max(0, now - p.f) / FADES), 0.62 * map.lit)
	end

	local function AddPiece(set, i, ink, size, glowing, part)
		local s = set.from[i]
		local p = { id = s.id, at = Lines(set.f[i]), part = part or 1, f = set.f[i], ink = ink, flight = s.kind == "f", x1 = set.x1[i], y1 = set.y1[i], x2 = set.x2[i], y2 = set.y2[i] }
		p.size = p.flight and 1.4 or size
		p.core = cores:Take()
		if not p.flight then p.edge = edges:Take() end
		if glowing and not p.flight and (now - p.f < YOUNG or map.lit > 0) then p.glow, p.hot = glows:Take(), hots:Take() end
		pieces[#pieces + 1] = p
		return p
	end

	local function PlacePiece(p)
		Place(p.core, p.x1, p.y1, p.x2, p.y2, p.size, 1)
		if p.edge then
			Place(p.edge, p.x1, p.y1, p.x2, p.y2, p.size + 2.6)
		end
		if p.glow then
			Place(p.glow, p.x1, p.y1, p.x2, p.y2, p.size * GLOW, 0.3)
			Place(p.hot, p.x1, p.y1, p.x2, p.y2, p.size * 0.42, 0.3)
		end
		PaintPiece(p, LightOf(p))
		if p.glow then young[#young + 1] = p end
	end

	local function InWindow(set, i)
		local w = window
		local x1, y1, x2, y2 = set.x1[i], set.y1[i], set.x2[i], set.y2[i]
		return math.max(x1, x2) > w.left and math.min(x1, x2) < w.right and math.max(y1, y2) > w.top and math.min(y1, y2) < w.bottom
	end

	-- Whether any of a stretch can be in the window.
	local function Reaches(s)
		local w = window
		return s.land == land and s.right > w.left and s.left < w.right and s.bottom > w.top and s.top < w.bottom
	end

	local ends = {} -- player id -> the last point drawn of their line: { stretch, x, y }

	-- Whether newer lines went all of the way of this one already. `ways` has the cells of
	-- the screen that lines go through, with the newest line in each, and `n` for how many
	-- lines there were; this one is added.
	local function Walked(ways, x1, y1, x2, y2)
		local cell, walked = map.zoom / CELL, true
		local x, y = x1 * cell, y1 * cell
		local dx, dy = x2 * cell - x, y2 * cell - y
		ways.n = ways.n + 1
		local steps = math.ceil(math.max(math.abs(dx), math.abs(dy), 1))
		for k = 0, steps do
			local at = math.floor(x + dx * k / steps) * 65536 + math.floor(y + dy * k / steps)
			if not ways[at] or ways.n - ways[at] < BESIDE then
				walked, ways[at] = false, ways[at] or ways.n
			end
		end
		return walked
	end

	-- Draws the lines from the newest back, at most `most`; the last of them fade to nothing.
	local function DrawBack(set, last, most, size, mine)
		local drawn, reaches = 0, {}
		local walks, flights = {}, {} -- of each person, and yours at 0
		for i = last, 1, -1 do
			local s = set.from[i]
			if not mine and not ends[s.id] then ends[s.id] = { s, set.x2[i], set.y2[i] } end
			if reaches[s] == nil then reaches[s] = Reaches(s) end
			if reaches[s] and InWindow(set, i) then
				local ways, id = s.kind == "f" and flights or walks, s.id or 0
				ways[id] = ways[id] or { n = 0, run = {}, length = STUB }
				ways = ways[id]
				if Walked(ways, set.x1[i], set.y1[i], set.x2[i], set.y2[i]) then
					ways.run, ways.length = {}, 0
				else
					ways.run[#ways.run + 1] = i
					ways.length = ways.length + map.zoom * math.sqrt((set.x2[i] - set.x1[i]) ^ 2 + (set.y2[i] - set.y1[i]) ^ 2)
				end
				if ways.length >= STUB then
					for _, k in ipairs(ways.run) do
						PlacePiece(AddPiece(set, k, mine and Ink(GOLD) or Ink(ns.ClassColor(ns.db.players[s.id])), size, map.lit > 0 or drawn < GLOWS, math.max(0, math.min(1, (most - drawn) / most * 3))))
						drawn = drawn + 1
					end
					ways.run = {}
					if drawn >= most then return end
				end
			end
		end
	end

	local marks, markAt = {}, 0 -- the dots of those ways, and tombs, by moment
	local planned, plannedFor = 0, 1 -- up to this moment, and for this zoom

	local function PlanDots()
		dots:Clear()
		tombs:Clear()
		marks, markAt, planned, plannedFor = {}, 0, now + 30, map.zoom
		local n = 0
		-- Walks over each other are drawn once.
		local gap, taken = DOT_GAP / map.zoom, {}
		local function Mark(mark)
			local cell = math.floor(mark.x / gap) * 65536 + math.floor(mark.y / gap)
			if taken[cell] then return end
			if mark.f <= now then taken[cell] = true end
			marks[#marks + 1] = mark
		end
		for i = #film.stretches, 1, -1 do
			local s = film.stretches[i]
			if Journey.Dotted(s) and s.land == land and s.f <= planned and n < DOTTED then
				if s.f <= now then n = n + 1 end
				if s.kind == "g" and s.how ~= "C" then Mark({ x = s.x[1], y = s.y[1], f = s.f, tomb = true }) end
				local left = 0
				for k = 2, s.n do
					local dx, dy = s.x[k] - s.x[k - 1], s.y[k] - s.y[k - 1]
					local length = math.sqrt(dx * dx + dy * dy)
					while left < length do
						local part = left / length
						Mark({ ink = DOTS[s.kind], x = s.x[k - 1] + dx * part, y = s.y[k - 1] + dy * part, f = Journey.MomentOf(film, Mix(s.at[k - 1], s.at[k], part)) })
						left = left + gap
					end
					left = left - length
				end
			end
		end
		table.sort(marks, function(a, b) return a.f < b.f end)
	end

	local function PaintMark(g) g.drawn:SetAlpha(g.tomb and map:FreshSign(g.f) or map:Fresh(g.f)) end

	local function DrawDots()
		while marks[markAt + 1] and marks[markAt + 1].f <= now do
			markAt = markAt + 1
			local g = marks[markAt]
			local mark = (g.tomb and tombs or dots):Take()
			local size = (g.tomb and TOMB or DOT) / map.zoom
			mark:SetSize(size, size)
			if g.ink then mark:SetVertexColor(g.ink[1], g.ink[2], g.ink[3]) end
			g.drawn = mark
			PaintMark(g)
			mark:SetPoint("CENTER", canvas, "TOPLEFT", g.x, -g.y)
		end
	end

	local sizedFor, drawnAll = 1, 0

	-- The lines of the others, with less detail where those that are to be seen would be too
	-- many: at the end all of them, and before that the ones that have not faded yet.
	local function Theirs()
		local seen = map.lit > 0 and 0 or film.mine[1].f[lines_ - 5 * FEW] or 0
		theirLevel = level_ + 1
		repeat
			theirLevel = theirLevel - 1
			local theirs = film.theirs[theirLevel]
		until theirLevel == 1 or Find(theirs.f, now, theirs.n) - Find(theirs.f, seen, theirs.n) < THEIRS * (map.lit > 0 and 3 or 1)
		return film.theirs[theirLevel]
	end

	local function DrawAll()
		level_ = Journey.LevelFor(map.zoom)
		local reach = MARGIN + 0.5
		window = {
			left = map.x - width / map.zoom * reach, right = map.x + width / map.zoom * reach,
			top = map.y - height / map.zoom * reach, bottom = map.y + height / map.zoom * reach,
		}
		for _, pool in ipairs({ edges, glows, cores, hots }) do pool:Clear() end
		pieces, young, ends = {}, {}, {}
		local mine, theirs = film.mine[level_], Theirs()
		mineAt, theirsAt = Find(mine.f, now, mine.n), Find(theirs.f, now, theirs.n)
		DrawBack(theirs, theirsAt, THEIRS, 2.5, false)
		DrawBack(mine, mineAt, map.brief and BRIEF or MINE, 3.9, true)
		PlanDots()
		DrawDots()
		sizedFor, drawnAll = map.zoom, #pieces
	end

	-- Draws what came since the last frame.
	local function DrawNew(set, at, size, mine)
		while at < set.n and set.f[at + 1] <= now do
			at = at + 1
			local s = set.from[at]
			if not mine then ends[s.id] = { s, set.x2[at], set.y2[at] } end
			if Reaches(s) and InWindow(set, at) then PlacePiece(AddPiece(set, at, mine and Ink(GOLD) or Ink(ns.ClassColor(ns.db.players[s.id])), size, true)) end
		end
		return at
	end

	local function Outside()
		local w = window
		return map.x - width / 2 / map.zoom < w.left or map.x + width / 2 / map.zoom > w.right
			or map.y - height / 2 / map.zoom < w.top or map.y + height / 2 / map.zoom > w.bottom
	end

	local function Resize()
		if math.abs(map.zoom / sizedFor - 1) < 0.04 then return end
		sizedFor = map.zoom
		for _, p in ipairs(pieces) do
			local size = p.size / map.zoom
			p.core:SetThickness(size)
			if p.edge then p.edge:SetThickness((p.size + 2.6) / map.zoom) end
			if p.glow then
				p.glow:SetThickness(size * GLOW)
				p.hot:SetThickness(size * 0.42)
			end
		end
		for i = 1, dots.used do dots.all[i]:SetSize(DOT / map.zoom, DOT / map.zoom) end
		for i = 1, tombs.used do tombs.all[i]:SetSize(TOMB / map.zoom, TOMB / map.zoom) end
	end

	-- Draws the lines up to a moment. `again` draws everything anew.
	local litAt, turn, slow = 0, 0, 0
	function map:DrawLines(f, again)
		local back = f < now
		now, lines_ = f, Lines(f)
		local mine = film.mine[level_]
		local leap = mine.f[mineAt + 150] and mine.f[mineAt + 150] <= f
		-- Lines drawn before the end get their glow back for the finale.
		local lights = self.lit > 0 and litAt == 0 or self.lit == 0 and litAt > 0
		if again or back or leap or lights or #pieces > MANY + drawnAll or not window or f > planned or Journey.LevelFor(self.zoom) ~= level_ or Outside() then
			DrawAll()
		else
			mineAt = DrawNew(mine, mineAt, 3.9, true)
			theirsAt = DrawNew(film.theirs[theirLevel], theirsAt, 2.5, false)
			-- The gaps between the dots stay the same on the screen.
			if math.abs(math.log(self.zoom / plannedFor)) > 0.2 then PlanDots() end
			DrawDots()
			Resize()
			turn = turn % TURNS + 1
			local kept = {}
			for i, p in ipairs(young) do
				if now - p.f < YOUNG or self.lit > 0 then
					if i % TURNS + 1 == turn then PaintPiece(p, LightOf(p)) end
					kept[#kept + 1] = p
				else
					p.glow:Hide()
					p.hot:Hide()
					p.glow, p.hot = nil, nil
					PaintPiece(p, OLD)
				end
			end
			young = kept
			slow = slow % SLOW + 1
			for i = slow, #pieces, SLOW do
				local p = pieces[i]
				if self.lit > 0 or not p.faint and not p.glow then PaintPiece(p, LightOf(p)) end
				p.faint = p.fresh < TRACE + 0.01 -- it fades no further
			end
			for i = slow, markAt, SLOW do PaintMark(marks[i]) end
		end
		litAt = self.lit
		lines:SetAlpha((1 - 0.35 * self.spirit) * self.dimmed)
		moving:Clear()
		movingGlow:Clear()
	end

	-- The tombs you can see, as places with x and y.
	function map:Tombs()
		local out = {}
		for i = 1, markAt do if marks[i].tomb then out[#out + 1] = marks[i] end end
		return out
	end

	-- Where lines are drawn: a grid of cells of `size` map units. `more` are places to add.
	function map:Traffic(size, more)
		local grid = {}
		for _, p in ipairs(pieces) do
			local steps = math.ceil(math.max(math.abs(p.x2 - p.x1), math.abs(p.y2 - p.y1)) / size)
			for k = 0, steps do
				local part = k / math.max(1, steps)
				grid[math.floor(Mix(p.x1, p.x2, part) / size) * 65536 + math.floor(Mix(p.y1, p.y2, part) / size)] = true
			end
		end
		for i = 1, markAt do grid[math.floor(marks[i].x / size) * 65536 + math.floor(marks[i].y / size)] = true end
		for _, at in ipairs(more) do grid[math.floor(at[1] / size) * 65536 + math.floor(at[2] / size)] = true end
		return grid
	end

	-- The end of a line, from the last point drawn to where someone is now.
	function map:DrawEnd(s, x, y, ink, size)
		local fromX, fromY = s.x[1], s.y[1]
		if s.id then
			local last = ends[s.id]
			if last and last[1].t == s.t then fromX, fromY = last[2], last[3] end
		else
			local mine = film.mine[level_]
			if mineAt > 0 and mine.from[mineAt] == s then fromX, fromY = mine.x2[mineAt], mine.y2[mineAt] end
		end
		if s.kind == "f" then size = 1.4 end
		local glow, core, hot = movingGlow:Take(), moving:Take(), moving:Take()
		Place(core, fromX, fromY, x, y, size, 1)
		core:SetVertexColor(ink[1], ink[2], ink[3], 1)
		Place(glow, fromX, fromY, x, y, size * GLOW, 1.2)
		glow:SetVertexColor(ink[1], ink[2], ink[3], 0.5)
		Place(hot, fromX, fromY, x, y, size * 0.42, 1)
		hot:SetVertexColor(1, 0.98, 0.88, 0.85)
	end

	-- A part of the tail behind a dot.
	function map:DrawTail(x1, y1, x2, y2, ink, light)
		local line = movingGlow:Take()
		Place(line, x1, y1, x2, y2, 3 + 5 * light)
		line:SetVertexColor(ink[1], ink[2], ink[3], light)
	end

	-- The full way of the person you point at, brightest where they were last: a list of
	-- stretches, or nil for nobody.
	function map:DrawPointed(ways, t, ink)
		pointed:Clear()
		pointedGlow:Clear()
		self.dimmed = ways and 0.55 or 1
		if not ways then return end
		local walks = { n = 0 }
		for k = #ways, 1, -1 do
			local s = ways[k]
			local x, y = Journey.PlaceAt(s, t)
			for i = Find(s.at, t, s.n), 1, -1 do
				local toX, toY = s.x[i], s.y[i]
				local dx, dy = toX - x, toY - y
				if (dx * dx + dy * dy) * self.zoom * self.zoom > 64 or i == 1 then
					if not Walked(walks, x, y, toX, toY) then
						local light = Mix(0.18, 1, math.exp(-pointed.used / 40))
						local line, glow = pointed:Take(), pointedGlow:Take()
						Place(line, x, y, toX, toY, 3.4, 1)
						line:SetVertexColor(Mix(ink[1], 1, 0.35), Mix(ink[2], 1, 0.35), Mix(ink[3], 1, 0.35), light)
						Place(glow, x, y, toX, toY, 18)
						glow:SetVertexColor(ink[1], ink[2], ink[3], 0.6 * light * light)
						if pointed.used == 600 then return end
					end
					x, y = toX, toY
				end
			end
		end
	end

	function map:SetFilm(to)
		film, window, now = to, nil, 0
		for _, one in pairs(arts) do Renew(one.zones) end
	end

	return map
end
