-- The Journey tab with HOURS hours of play and a raid of 40 at the end: the time to make the film,
-- the longest wait in one frame, and the work of a frame while it plays.
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 60}
Load("", FILES, SRC) Fire("PLAYER_LOGIN")
local db, rnd = NS.db, math.random math.randomseed(7)
local function r(n) return math.floor(n + 0.5) end
local function Person(i) local id = NS.GetPlayer("Raider" .. i .. " Vale", "Player-1-W" .. i, "group") db.players[id].class = "WARRIOR" return id end
-- One stretch of `points` points, about as many an hour as paths.lua finds: 110.
local function Stretch(t, kind, how, x, y, points, step)
	local out, dir = {}, rnd() * 6.28
	for i = 1, points do dir = dir + (rnd() - 0.5) if x < -4000 or x > 4000 or y < -9000 or y > 9000 then dir = math.atan2(-y, -x) end
		local far = rnd() < 0.3 and 0 or rnd(20, step) local dx, dy, dt = r(math.cos(dir) * far), r(math.sin(dir) * far), far == 0 and rnd(10, 60) or r(far / 7) x, y, t = x + dx, y + dy, t + dt out[i] = dx .. "," .. dy .. "," .. dt end
	return table.concat(out, " "), x, y, t
end
local t, x, y = W.now - HOURS * 5 * 3600, 0, 0
local friends = {} for i = 1, 60 do friends[i] = Person(i) db.players[friends[i]].shared = i end
for h = 1, HOURS do
	local head = ("%d;w;%s;0;%d;%d;"):format(t, h % 3 == 1 and "L" or "C", x, y) local steps, x2, y2, t2 = Stretch(t, "w", "C", x, y, 110, 300)
	db.paths.c1 = db.paths.c1 or {} table.insert(db.paths.c1, head .. steps)
	if h % 3 == 0 then for _ = 1, 2 do local o = "p" .. friends[rnd(60)] db.paths[o] = db.paths[o] or {} table.insert(db.paths[o], ("%d;w;J;0;%d;%d;"):format(t, x + 20, y + 20) .. steps) end end
	if h % 4 == 0 then W.now, W.placeholder = t2, nil NS.Log("D", 0, "Killed by Wolf: Bite") table.insert(db.paths.c1, ("%d;g;J;0;%d;%d;%d,%d,%d"):format(t2 + 20, x2 + 600, y2, -600, 0, 90)) t2 = t2 + 110 end
	if h % 5 == 0 then local id = NS.NewRun("dungeon", "Dungeon " .. h % 12) local run = db.runs[id] run.start, run.stop, run.players = t2 + 30, t2 + 3000, {friends[1], friends[2]} t2 = t2 + 3100 end
	x, y, t = x2, y2, t2 + (h % 3 == 0 and 40000 or 10)
end
-- Three hours in a raid.
local raid = {} for i = 1, 39 do raid[i] = Person(100 + i) end
for h = 1, 3 do local head = ("%d;w;C;0;%d;%d;"):format(t, x, y) local steps, x2, y2, t2 = Stretch(t, "w", "C", x, y, 200, 200) table.insert(db.paths.c1, head .. steps)
	for i, id in ipairs(raid) do local o = "p" .. id db.paths[o] = db.paths[o] or {} table.insert(db.paths[o], ("%d;w;%s;0;%d;%d;"):format(t, h == 1 and "J" or "C", x + i * 5, y + i % 7 * 10) .. steps) end x, y, t = x2, y2, t2 end
W.now = t + 100
local size = 0 for _, l in pairs(db.paths) do for _, s in ipairs(l) do size = size + #s end end
local worst, total, real, frames = 0, 0, C_Timer.After, 0
C_Timer.After = function(d, f) return real(d, function() local a = os.clock() f() local ms = (os.clock() - a) * 1000 worst, total, frames = math.max(worst, ms), total + ms, frames + 1 end) end
collectgarbage() local before = collectgarbage("count")
PlayerJournal_Toggle() local a = os.clock() NS.OpenTab(NS.TAB.journey) local first = (os.clock() - a) * 1000 Advance(60)
local page = NS.ui.journey local film = page.film collectgarbage()
print(("%d hours, %.1f MB of paths: made in %.0f ms over %d frames, the longest %.0f ms; %.0f MB of memory"):format(HOURS, size / 2^20, total + first, frames, math.max(worst, first), (collectgarbage("count") - before) / 1024))
print(("film of %.0f s, %d signs, lines %d to %d"):format(film.length, #film.signs, film.mine[1].n, film.mine[3].n))
local update = NS.ui.pages[NS.TAB.journey].__scripts.OnUpdate
local function Frames(what, from, n, speed) page.Seek(from) page.SetPlaying(true) local list = {} for i = 1, n do local a = os.clock() update(nil, 1 / 60) list[i] = (os.clock() - a) * 1000 end table.sort(list) local sum = 0 for _, ms in ipairs(list) do sum = sum + ms end
	print(("%-22s average %.1f ms, 1 in 20 over %.1f, longest %.1f"):format(what, sum / n, list[math.ceil(n * 0.95)], list[n])) end
Frames("early", film.length * 0.2, 300) Frames("late", film.length * 0.7, 300) Frames("in the raid", NS.Journey.MomentOf(film, t - 5000), 100) Frames("the end", film.walked - 0.5, 180)
local seek, longest = 0, 0 for i = 1, 60 do page.Seek(film.length * (i * 37 % 60) / 60) local a = os.clock() update(nil, 1 / 60) local ms = (os.clock() - a) * 1000 seek, longest = seek + ms, math.max(longest, ms) end print(("dragging the slider   average %.1f ms, longest %.1f"):format(seek / 60, longest))
