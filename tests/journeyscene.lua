-- A made-up journey for the pictures of the Journey tab, on the map of the drawings.
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 34}
for c, hex in pairs({PRIEST = "ffffffff", ROGUE = "fffff468", HUNTER = "ffaad372", PALADIN = "fff48cba", DRUID = "ffff7c0a", WARLOCK = "ff8788ee"}) do RAID_CLASS_COLORS[c] = {colorStr = hex} LOCALIZED_CLASS_NAMES_MALE[c] = c:sub(1, 1) .. c:sub(2):lower() end
W.zones = {{1010, "Elwynn Forest", 0.2, 0.68, 0.05, 0.5}, {1011, "Westfall", 0.06, 0.38, 0.38, 0.8}, {1012, "Duskwood", 0.42, 0.86, 0.47, 0.76}, {1013, "Stranglethorn Vale", 0.38, 0.74, 0.74, 1}, {1014, "Redridge Mountains", 0.66, 0.98, 0.04, 0.34}}
C_MapExplorationInfo.GetExploredMapTextures = function(m) if m == 1014 then return {} end local ids = {} for i = 1, 12 do ids[i] = m * 100 + i end return {{textureWidth = 1002, textureHeight = 668, offsetX = 0, offsetY = 0, fileDataIDs = ids}} end
Load("", FILES, SRC) Fire("PLAYER_LOGIN")
local db = NS.db
local function yards(mx, my) return W.north - my / 490 * W.high, W.west - mx / 912 * W.wide end
math.randomseed(4)
-- Points on a smooth way through the places given, in map units, about 25 yards apart, with some wandering.
local function Way(places, wild)
	local out, dir = {}, 0
	local x, y = yards(places[1], places[2]) out[1] = {x, y}
	for i = 3, #places, 2 do local tx, ty = yards(places[i], places[i + 1])
		while (tx - x) ^ 2 + (ty - y) ^ 2 > 45 ^ 2 do local want = math.atan2(ty - y, tx - x) local turn = (want - dir + math.pi) % (2 * math.pi) - math.pi dir = dir + turn * 0.35 + (math.random() - 0.5) * (wild or 0.7) x, y = x + math.cos(dir) * 30, y + math.sin(dir) * 30 out[#out + 1] = {x, y} end end
	return out
end
local function Save(owner, t, kind, how, points, dt, ox, oy)
	local list = db.paths[owner] or {} db.paths[owner] = list
	local r = function(n) return math.floor(n + 0.5) end
	local x, y, steps = r(points[1][1] + (ox or 0)), r(points[1][2] + (oy or 0)), {}
	local line = table.concat({t, kind, how, 0, x, y}, ";") .. ";"
	for i = 2, #points do local nx, ny = r(points[i][1] + (ox or 0) + (ox and math.sin(i / 5) * 25 or 0)), r(points[i][2] + (oy or 0) + (oy and math.cos(i / 7) * 25 or 0)) steps[#steps + 1] = nx - x .. "," .. ny - y .. "," .. dt x, y = nx, ny end
	list[#list + 1] = line .. table.concat(steps, " ") return t + (#points - 1) * dt
end
local function Person(name, class, level, race, t, extra) local a, b = name:match("(%S+) (%S+)") local id = NS.GetPlayer(name, "Player-1-" .. a, "say") local p = db.players[id] p.class, p.level, p.race, p.faction, p.first, p.last, p.talk = class, level, race, "Alliance", t, t, true for k, v in pairs(extra or {}) do p[k] = v end return id end
DAY = 86400
if SCENE == "party" then
	local T = os.time({year = 2026, month = 1, day = 3, hour = 18})
	local t = Save("c1", T, "w", "L", Way({352, 95, 340, 130, 372, 190, 420, 120, 470, 90, 500, 170, 440, 210, 360, 190}, 1.1), 14)
	local anna = Person("Anna Lakewood", "PRIEST", 19, "Human", T + 900, {shared = 3, groups = 2}) NS.Log("s", anna, "hi")
	local t2 = T + 7 * DAY
	local pip = Person("Pip Copperwick", "HUNTER", 21, "Dwarf", t2 + 1500, {shared = 6, groups = 3}) NS.ToggleTag(pip, "friend")
	t = Save("c1", t2, "w", "L", Way({360, 190, 300, 270, 262, 318, 215, 330}, 0.5), 14)
	local w = Way({215, 330, 150, 290, 110, 330, 150, 400, 215, 372, 188, 420}, 0.6)
	Save("p" .. pip, t, "w", "J", w, 16, 60, 50) Save("p" .. anna, t, "w", "J", w, 16, -70, -40) t = Save("c1", t, "w", "C", w, 16)
	W.now = t + 60 local group = NS.NewRun("group") local dm = NS.NewRun("dungeon", "The Deadmines")
	db.runs[group].start, db.runs[dm].start, db.runs[dm].bosses = t - 3000, t + 60, {"Rhahk'Zor", "Edwin VanCleef"}
	for _, id in ipairs({pip, anna}) do NS.AddToRun(group, id) NS.AddToRun(dm, id) end db.runs[dm].stop = t + 5100 db.runs[group].stop = t + 5200
	local back = Way({188, 420, 240, 350, 300, 270, 380, 200, 470, 205, 540, 230}, 0.5) Save("p" .. pip, t + 5160, "w", "D", back, 14, 40, 60) t = Save("c1", t + 5160, "w", "D", back, 14)
	local vexa = Person("Vexa Gravewhisper", "ROGUE", 34, "Undead", T + 21 * DAY, {}) db.players[vexa].faction = "Horde"
	local t3 = T + 21 * DAY t = Save("c1", t3, "w", "L", Way({540, 230, 640, 250, 655, 215, 560, 260, 500, 240, 440, 232, 385, 262}, 0.6), 14)
	W.now = t + 2 NS.Log("v", vexa, "Ambush: 512") db.players[vexa].deaths = 1
	t = Save("c1", t + 30, "g", "J", Way({640, 262, 560, 245, 470, 250, 387, 262}, 0.35), 5)
	t = Save("c1", t, "w", "C", Way({385, 262, 470, 280, 500, 330, 470, 400, 520, 440, 560, 400, 500, 390, 430, 430, 480, 462}, 0.8), 15)
	W.now = t NS.Log("L", 0, "Reached level 34") NS.Log("k", vexa, "") db.players[vexa].kills = 1
	local edda = Person("Edda Thornfield", "PALADIN", 33, "Human", t + 5, {shared = 1})
	local more = Way({480, 462, 540, 430, 590, 420, 560, 380, 510, 340}, 0.9) Save("p" .. edda, t, "w", "J", more, 14, 60, -40) t = Save("c1", t, "w", "C", more, 14)
	W.now = t + 600 IDS = {pip = pip, anna = anna, vexa = vexa}
else
	local T = os.time({year = 2026, month = 2, day = 14, hour = 20, min = 30})
	local w = Way({360, 190, 440, 210, 520, 240, 600, 262, 640, 300, 590, 330, 540, 300, 600, 280, 660, 300}, 0.5)
	local group = NS.NewRun("group") db.runs[group].start = T local stop = Save("c1", T, "w", "L", w, 5) db.runs[group].stop = stop
	local C = {"WARRIOR", "PRIEST", "ROGUE", "HUNTER", "MAGE", "PALADIN", "DRUID", "WARLOCK"}
	for i = 1, 39 do local id = Person("Raider" .. string.char(64 + (i - 1) % 26 + 1) .. string.char(96 + math.ceil(i / 2)) .. " Vale", C[i % 8 + 1], 60, "Human", T, {}) db.players[id].talk = nil if i <= 3 then NS.ToggleTag(id, "friend") db.players[id].name = ({"Pip Copperwick", "Anna Lakewood", "Edda Thornfield"})[i] end table.insert(db.runs[group].players, id)
		local a, far = i * 2.4, 40 + (i * 37) % 190 Save("p" .. id, T + i, i == 9 and "g" or "w", "J", w, 5, math.cos(a) * far, math.sin(a) * far) RAIDER = id end
	W.now = stop + 600
end
PlayerJournal_Toggle() NS.OpenTab(NS.TAB.journey) Advance(1)
local page = NS.ui.journey local update = NS.ui.pages[NS.TAB.journey].__scripts.OnUpdate
function Play(s) for _ = 1, math.floor(s * 30) do update(nil, 1 / 30) Advance(0.0001) end end
-- Goes to a moment as it looks while playing.
function Show(f, before) page.Seek(math.max(0, f - (before or 3))) page.SetPlaying(true) Play(before or 3) end
function EventAt(kind) for _, e in ipairs(page.film.events) do if e.kind == kind then return e.f end end end
