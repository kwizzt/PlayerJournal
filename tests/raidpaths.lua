-- An open world raid of 40 for HOURS hours: file size, and the work of one look.
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 20}
W.at.player = {5000, 5000, 0}
Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false)
W.raid, W.group, W.members = true, true, 40
for i = 1, 40 do W.units["raid" .. i] = {"Raider" .. i, "Vale", "Player-1-W" .. i, "WARRIOR", "Human", "Alliance", 22} NS.GetPlayer("Raider" .. i .. " Vale", "Player-1-W" .. i, "group") W.at["raid" .. i] = {5000, 5000, 0} end
math.randomseed(5) local rnd, togo, wait, dir, x, y = math.random, 0, 0, 0, 5000, 5000
local spot = {} for i = 1, 40 do spot[i] = {0, 0} end
local total, worst, looks, garbage = 0, 0, 0, 0
for step = 1, HOURS * 1800 do
	if togo > 0 then dir = dir + (rnd() - 0.5) * 0.2 x, y, togo = x + math.cos(dir) * 14, y + math.sin(dir) * 14, togo - 14
	elseif wait > 0 then wait = wait - 2 else togo, wait, dir = rnd(100, 900), rnd(20, 240), math.atan2(5000 - y, 5000 - x) + rnd() * 3 - 1.5 end
	local me = {x, y}
	local to = {} for i = 1, 40 do local s = spot[i] -- in a fight they move about, on the way they follow
		if rnd() < 0.15 then s[1], s[2] = rnd(-30, 30), rnd(-30, 30) end
		local a = W.at["raid" .. i] local dx, dy = x + s[1] - a[1], y + s[2] - a[2] local d = math.sqrt(dx * dx + dy * dy) local k = math.min(1, 16 / math.max(d, 0.1)) to[i] = {a[1] + dx * k, a[2] + dy * k} end
	for half = 1, 2 do -- second by second
		local function Go(a, b) a[1], a[2] = a[1] + (b[1] - a[1]) * half / 2, a[2] + (b[2] - a[2]) * half / 2 end
		Go(W.at.player, me) for i = 1, 40 do Go(W.at["raid" .. i], to[i]) end
		W.now, W.clock = W.now + 1, W.clock + 1
		local due = {} for i = #W.timers, 1, -1 do if W.timers[i].at <= W.clock then due[#due + 1] = table.remove(W.timers, i) end end
		local a = os.clock() for _, t in ipairs(due) do t.f() end a = (os.clock() - a) * 1000 total, looks, worst = total + a, looks + 1, math.max(worst, a)
	end
end
Fire("PLAYER_LEAVING_WORLD") local mine, others = NS.PathStatus()
print(("raid of 40, %d hours: others %.0f KB an hour (%.1f KB each), you %.1f KB; one look %.2f ms, worst %.1f ms"):format(HOURS, others / 1024 / HOURS, others / 1024 / HOURS / 40, mine / 1024 / HOURS, total / looks, worst))
