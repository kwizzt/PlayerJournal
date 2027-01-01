-- Paths, level-ups and deaths to monsters.
local n = 0
local function eq(a, b, what)
	n = n + 1
	if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end
end
W.units.player = {"Hero", "Bright", "Player-1-ME", "PRIEST", "Human", "Alliance", 24}
W.at.player = {1000, 1000, 0}
Load("", FILES, SRC)
Fire("PLAYER_LOGIN")
Fire("PLAYER_ENTERING_WORLD", true, false)
local function Enter() Fire("PLAYER_LEAVING_WORLD") Fire("PLAYER_ENTERING_WORLD", false, false) end
local function Walk(unit, dx, dy, looks) for _ = 1, looks * 2 do local a = W.at[unit] a[1], a[2] = a[1] + dx / 2, a[2] + dy / 2 Advance(1) end end
local mine = function() return NS.db.paths.c1 or {} end
-- Where a stretch ends, and how it began.
local function Read(s)
	local t, kind, how, continent, x, y, steps = s:match("^(%d+);(%l);(%u);(%d+);(%-?%d+);(%-?%d+);(.*)$")
	local r = {t = tonumber(t), kind = kind, how = how, continent = tonumber(continent), x = tonumber(x), y = tonumber(y), points = 0}
	r.fromX, r.fromY = r.x, r.y
	for dx, dy, dt in steps:gmatch("(%-?%d+),(%-?%d+),(%d+)") do r.x, r.y, r.t, r.points = r.x + dx, r.y + dy, r.t + dt, r.points + 1 end
	return r
end
local function Last() return Read(mine()[#mine()]) end

-- An L-shaped walk with a long stand at the corner.
Advance(2) Walk("player", 14, 0, 20) Advance(600) Walk("player", 0, 14, 20) Enter()
local r = Last()
eq(#mine(), 1, "one stretch") eq(r.how, "L", "began by logging in") eq(r.kind, "w", "on foot")
eq(r.x, 1280, "ends at the right x") eq(r.y, 1280, "and y") eq(r.points <= 5, true, "with few points, " .. r.points)
eq(math.abs(W.now - r.t) <= 3, true, "and the right time")
-- Standing still for an hour.
Advance(3600) Enter()
eq(Last().points, 1, "an hour of standing is one step") eq(Last().how, "J", "after a loading screen")
-- Nothing left out is further off than allowed.
math.randomseed(3) local true_, dir = {}, 0
for _ = 1, 300 do dir = dir + (math.random() - 0.5) Walk("player", math.cos(dir) * 14, math.sin(dir) * 14, 1) true_[#true_ + 1] = {W.now, W.at.player[1], W.at.player[2]} end
Enter()
local s, points = mine()[#mine()], {}
do local h = Read(s) local t, x, y = tonumber(s:match("^%d+")), h.fromX, h.fromY points[1] = {t, x, y}
	for dx, dy, dt in s:match("[^;]*$"):gmatch("(%-?%d+),(%-?%d+),(%d+)") do t, x, y = t + dt, x + dx, y + dy points[#points + 1] = {t, x, y} end end
local far = 0
for _, p in ipairs(true_) do for i = 2, #points do local a, b = points[i - 1], points[i] if p[1] >= a[1] and p[1] <= b[1] then
	local k = (p[1] - a[1]) / math.max(1, b[1] - a[1]) far = math.max(far, math.sqrt((a[2] + (b[2] - a[2]) * k - p[2]) ^ 2 + (a[3] + (b[3] - a[3]) * k - p[3]) ^ 2)) break end end end
eq(far < 22, true, "a winding way stays close, off by " .. far) -- 6 yards, and whole seconds at 7 yards each
eq(#points < 200, true, "with fewer points than looks: " .. #points)
-- Flight, continues on both ends.
Walk("player", 14, 0, 3) W.taxi.player = true Walk("player", 60, 0, 20) W.taxi.player = false Walk("player", 14, 0, 3) Enter()
eq(Read(mine()[#mine() - 1]).kind, "f", "a flight is its own stretch") eq(Read(mine()[#mine() - 1]).how, "C", "that goes on from the walk") eq(Last().how, "C", "as does the walk after it")
-- Death and the way back.
Walk("player", 14, 0, 5) local bodyX = W.at.player[1] W.dead = true Advance(20)
W.at.player[1] = bodyX + 900 W.ghost.player = true Advance(2) Walk("player", -20, 0, 44) W.ghost.player, W.dead = false, false Walk("player", 14, 0, 4) Enter()
local before, ghost = Read(mine()[#mine() - 2]), Read(mine()[#mine() - 1])
eq(before.x, math.floor(bodyX + 0.5), "the walk ends where you died") eq(ghost.kind, "g", "then a ghost") eq(ghost.how, "J", "after the jump to the graveyard")
eq(ghost.fromX, math.floor(bodyX + 900.5), "from the graveyard") eq(ghost.x, math.floor(bodyX + 20.5), "to the body") eq(Last().how, "C", "where the walk goes on")
-- Hearthstone, with and without a loading screen.
Walk("player", 14, 0, 3) Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 8690) W.at.player[1] = 9000 Walk("player", 14, 0, 3) Enter()
eq(Last().how, "H", "hearthstone nearby")
Walk("player", 14, 0, 3) Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 8690) W.at.player = {200, 200, 1} Enter() Walk("player", 14, 0, 3) Enter()
eq(Last().how, "H", "and far away") eq(Last().continent, 1, "on another continent")
-- A dungeon.
Advance(60) Walk("player", 14, 0, 3) W.inst = {"The Deadmines", "party", 1, "Normal", 5, 0, false, 36} local count = #mine() Enter() eq(#mine(), count + 1, "the way to the entrance is saved")
Advance(600) eq(#mine(), count + 1, "nothing inside") W.inst = {"Elwynn Forest", "none", 0, "", 0, 0, false, 0} Enter() Walk("player", 14, 0, 3) Enter()
eq(Last().how, "D", "and you come out")
-- Teleports and the like.
W.spells[8690], W.spells[3561], W.spells[3565], W.spells[10059], W.spells[17334], W.spells[116] = "Hearthstone", "Teleport: Stormwind", "Teleport: Darnassus", "Portal: Stormwind", "Portal Effect: Stormwind", "Frostbolt"
local function Cast(spell, land) Walk("player", 14, 0, 4) if spell then Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", spell) end Fire("PLAYER_LEAVING_WORLD") W.at.player = {2000 + math.random(5000), 2000, land} Fire("PLAYER_ENTERING_WORLD", false, false) Walk("player", 14, 0, 4) Enter() return Last().how end
eq(Cast(3565, 0), "T", "a teleport") eq(Cast(17334, 1), "P", "a portal") eq(Cast(556, 0), "H", "Astral Recall goes home") eq(Cast(116, 1), "J", "any other spell explains nothing") eq(Cast(nil, 0), "J", "as does none")
Walk("player", 14, 0, 3) C_SummonInfo.ConfirmSummon() Advance(4) W.at.player = {9000, 9000, 0} Walk("player", 14, 0, 3) Enter() eq(Last().how, "S", "a summoning")
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 3561) Enter() Walk("player", 14, 0, 3) W.at.player[1] = W.at.player[1] + 4000 Walk("player", 14, 0, 3) Enter() eq(Last().how, "J", "a spell explains one leap only")
W.at.player = "hidden" Advance(60) W.at.player = {300, 300, 1} Walk("player", 14, 0, 3) Enter() eq(Last().how, "J", "hidden since a loading screen")
Walk("player", 14, 0, 3) W.at.player = "hidden" Advance(60) W.at.player = {9300, 300, 1} Walk("player", 14, 0, 3) Enter() eq(Last().how, "N", "a position that comes back is no teleport")
-- A boat to another continent: you stand on it, walk about on it, and land.
W.at.player = {-3905, -586, 0} W.speed = 0 Enter() Advance(60) count = #mine() Walk("player", 0, 60, 10) W.speed = 7 Walk("player", 10, 60, 5) W.speed = 0 Walk("player", 0, 60, 10)
Fire("PLAYER_LEAVING_WORLD") W.at.player = {-4301, -5732, 1} Fire("PLAYER_ENTERING_WORLD", false, false) Walk("player", 0, 60, 16) W.speed = 14 Walk("player", 14, 0, 10) Enter()
local ride = {} for i = count + 1, #mine() do local s = Read(mine()[i]) ride[#ride + 1] = s.kind .. s.how end eq(table.concat(ride, " "), "wJ sC sB wC", "a boat is told from walking")
-- Speed changes and leaps are no boat.
count = #mine() W.speed = 14 Walk("player", 28, 0, 3) W.speed = 0 Walk("player", 26, 0, 1) W.speed = 14 Walk("player", 28, 0, 3) W.speed = 0 Walk("player", 25, 0, 1) Advance(10) W.speed = 14 Enter() eq(#mine(), count + 1, "one stretch") eq(Last().kind, "w", "on foot")
W.speed = Secret() Walk("player", 28, 0, 8) Enter() eq(Last().kind, "w", "or when the speed is hidden") W.speed = 14
-- A hidden position.
count = #mine() W.at.player = "hidden" Advance(120) W.at.player = {300, 300, 1} eq(#mine(), count, "a hidden position does no harm")
-- The party.
W.units.party1 = {"Roland", "Vale", "Player-1-R", "WARRIOR", "Human", "Alliance", 22} W.at.party1 = {500, 500, 1} W.group, W.members = true, 2 Fire("GROUP_ROSTER_UPDATE") Advance(4)
Walk("party1", 14, 0, 10) local id = NS.FindPlayer("Roland Vale") local _, _, group, seen, me = NS.PathStatus() eq(group, 1, "status counts the member") eq(seen.UnitPosition, 1, "and sees where they are") eq(me, "UnitPosition", "and you")
W.noPosition = true _, _, group, seen, me = NS.PathStatus() eq(seen.map, 1, "or by the map") eq(me, "map", "both of you") Advance(4) W.noPosition = false
W.units.party1, W.group, W.members = nil, false, 0 Fire("GROUP_ROSTER_UPDATE") Advance(40)
eq(#NS.db.paths["p" .. id], 1, "a companion's path is saved once they left") eq(Read(NS.db.paths["p" .. id][1]).x, 640, "to where they were")
eq(math.abs(Read(NS.db.paths["p" .. id][1]).t - (W.now - 40)) <= 4, true, "and when")
NS.DeletePlayer(id) eq(NS.db.paths["p" .. id], nil, "and goes with their profile")
-- An open world raid of 40, you among them.
W.raid, W.group, W.members = true, true, 40
for i = 1, 39 do W.units["raid" .. i] = {"Raider" .. i, "Vale", "Player-1-W" .. i, "WARRIOR", "Human", "Alliance", 22} W.at["raid" .. i] = {500 + i * 10, 500, 1} end W.units.raid40, W.at.raid40 = W.units.player, W.at.player
Fire("GROUP_ROSTER_UPDATE") Advance(4) for _ = 1, 10 do for i = 1, 39 do W.at["raid" .. i][2] = W.at["raid" .. i][2] + 14 end Advance(2) end
W.at.raid7[2] = W.at.raid7[2] + 300 Advance(4) -- far away, told late
_, _, group, seen = NS.PathStatus() eq(group, 39, "a raid without you") eq(seen.UnitPosition, 39, "all of it is placed")
Enter() local saved = 0 for i = 1, 39 do if NS.db.paths["p" .. NS.FindPlayer("Raider" .. i .. " Vale")] then saved = saved + 1 end end eq(saved, 39, "and saved")
eq(#NS.db.paths["p" .. NS.FindPlayer("Raider7 Vale")], 1, "a late answer is no break") eq(Read(NS.db.paths["p" .. NS.FindPlayer("Raider7 Vale")][1]).y, 940, "and ends in the right place")
W.inst = {"Onyxia's Lair", "raid", 1, "Normal", 40, 0, false, 249} Enter() Advance(60) W.inst = {"Elwynn Forest", "none", 0, "", 0, 0, false, 0} Enter()
eq(#NS.db.paths["p" .. NS.FindPlayer("Raider1 Vale")], 1, "nothing inside a raid instance")
for i = 1, 40 do W.units["raid" .. i], W.at["raid" .. i] = nil, nil end W.raid, W.group, W.members = false, false, 0 Fire("GROUP_ROSTER_UPDATE") Advance(40)
-- A long stretch is cut.
Enter() count = #mine() for i = 1, 500 do Walk("player", i % 2 == 0 and 14 or -14, 14, 1) end Enter()
eq(#mine() > count + 1, true, "a long stretch goes on in the next") eq(Last().how, "C", "without a break")
-- The option.
NS.db.settings.paths = false count = #mine() Advance(40) Walk("player", 14, 0, 30) Enter() eq(#mine(), count, "the option turns it off")
-- Level-ups and deaths.
local function LastRow() local _, p, k, _, _, _, _, _, text = NS.ParseRow(NS.db.tail[#NS.db.tail]) return p .. k .. text end
Fire("PLAYER_LEVEL_UP", 25) eq(LastRow(), "0LReached level 25", "a level-up")
local function Die(e) e.timestamp = W.clock W.recap = {e} Fire("PLAYER_DEAD") Advance(10) return LastRow() end
eq(Die({sourceGUID = "Creature-0-1", sourceName = "Hogger", spellName = "Rushing Charge", amount = 40}), "0DKilled by Hogger: Rushing Charge for 40", "a monster")
ACTION_ENVIRONMENTAL_DAMAGE_FALLING = "Falling" eq(Die({environmentalType = "Falling", amount = 99}), "0DFalling for 99", "a fall")
eq(Die({sourceGUID = "Player-1-H", sourceName = "Grom Skull", spellName = "Ambush", amount = 5}):sub(-26), "Killing blow: Ambush for 5", "a player is saved as before")
W.recap = nil Fire("PLAYER_DEAD") Advance(10) eq(LastRow(), "0DThe game did not tell how", "or it is not known")
SlashCmdList.PLAYERJOURNAL("status") NS.OpenTab(NS.TAB.search) Advance(1)
-- Your group is looked at every second, others in a raid every two. /pj status counts how often the game told a place, and was late with it.
NS.db.settings.paths, W.combat = true, false W.raid, W.group, W.members = false, true, 2 W.units.party1, W.at.party1 = {"Roland", "Vale", "Player-1-R", "WARRIOR", "Human", "Alliance", 22}, {5000, 5000, 0} NS.GetPlayer("Roland Vale", "Player-1-R", "group") Fire("GROUP_ROSTER_UPDATE")
local calm, fight = NS.placesTold.calm, NS.placesTold.fight local asked, told, late = calm.asked, calm.told, calm.late
Advance(10) eq(calm.asked - asked, 10, "asked every second") eq(calm.told - told, 10, "and told") eq(calm.late - late, 0, "in time")
W.at.party1 = {5060, 5000, 0} Advance(1) eq(calm.late - late, 1, "60 yards in a second: it was late") W.combat, W.at.party1 = true, nil local before, known = fight.asked, fight.told Advance(5) eq(fight.asked - before, 5, "asked in a fight") eq(fight.told - known, 0, "and told nothing") W.combat = false
print(n .. " checks passed (paths, level-ups, deaths)")
