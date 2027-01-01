-- How large paths get: a made-up day of questing, with a party member for a third of it.
-- Runs of HOURS hours, played second by second.
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 20}
Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false)
W.units.party1 = {"Roland", "Vale", "Player-1-R", "WARRIOR", "Human", "Alliance", 22}
NS.GetPlayer("Roland Vale", "Player-1-R", "group")
math.randomseed(7)
local rnd = math.random
local x, y, dir, togo, speed, wait = 5000, 5000, 0, 0, 7, 0
W.at.player, W.at.party1 = {x, y, 0}, {x, y, 0}
local mates = {x, y}
local worst, looks = 0, 0
for step = 1, HOURS * 1800 do
	if wait > 0 then wait = wait - 2
	elseif togo > 0 then
		dir = dir + (rnd() - 0.5) * 0.35 -- nobody walks quite straight
		x, y, togo = x + math.cos(dir) * speed * 2, y + math.sin(dir) * speed * 2, togo - speed * 2
		if x < 500 or x > 9500 or y < 500 or y > 9500 then dir = math.atan2(5000 - y, 5000 - x) end
	else
		local r = rnd()
		if r < 0.6 then togo, speed, wait, dir = rnd(15, 60), 7, rnd(8, 30), rnd() * 6.28 -- the next monster
		elseif r < 0.93 then togo, speed, wait, dir = rnd(100, 700), rnd() < 0.5 and 7 or 11, rnd(3, 60), rnd() * 6.28 -- the next place
		else wait = rnd(120, 600) end -- a town or a break
	end
	mates[1], mates[2] = mates[1] + (x - mates[1]) * 0.3 + (rnd() - 0.5) * (wait > 0 and 0 or 4), mates[2] + (y - mates[2]) * 0.3
	W.group, W.members = step % 5400 < 1800, step % 5400 < 1800 and 2 or 1
	for half = 1, 2 do -- second by second
		for unit, to in pairs({player = {x, y}, party1 = mates}) do local a = W.at[unit] a[1], a[2] = a[1] + (to[1] - a[1]) * half / 2, a[2] + (to[2] - a[2]) * half / 2 end
		W.now, W.clock = W.now + 1, W.clock + 1
		for _, t in ipairs(W.timers) do if t.at <= W.clock then t.at = math.huge t.f() end end
		for i = #W.timers, 1, -1 do if W.timers[i].at == math.huge then table.remove(W.timers, i) end end
	end
	if step % 5400 == 0 then Fire("PLAYER_ENTERING_WORLD", true, false) end -- three hours a day
end
Fire("PLAYER_LEAVING_WORLD")
local mine, others = NS.PathStatus()
local function Points(owner) local n = 0 for _, s in ipairs(NS.db.paths[owner] or {}) do n = n + select(2, s:gsub(" ", " ")) + 2 end return n end
print(("%d hours: yours %.2f MB (%.1f KB and %d points an hour, %d stretches), party member %.2f MB (%.1f KB an hour together)"):format(HOURS, mine / 2^20, mine / 1024 / HOURS, Points("c1") / HOURS, #NS.db.paths.c1, others / 2^20, others / 1024 / (HOURS / 3)))
-- The file as the game writes it, and the time to read it again.
local out = {"PlayerJournalDB = {\n[\"paths\"] = {\n"}
for owner, list in pairs(NS.db.paths) do out[#out + 1] = ("[%q] = {\n"):format(owner) for _, s in ipairs(list) do out[#out + 1] = ("%q,\n"):format(s) end out[#out + 1] = "},\n" end
out[#out + 1] = "},\n}\n" local text = table.concat(out)
local a = os.clock() local f = assert(loadstring(text)) local g = {} setfenv(f, g) f()
print(("file %.2f MB, read in %.0f ms"):format(#text / 2^20, (os.clock() - a) * 1000))
a = os.clock() NS.PathStatus() print(("counting for /pj status %.2f ms"):format((os.clock() - a) * 1000))
print(NS.db.paths.c1[1]:sub(1, 160))
