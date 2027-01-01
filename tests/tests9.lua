-- The Journey tab: the film made from the paths, and the page that plays it.
local n = 0
local function eq(a, b, what)
	n = n + 1
	if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end
end
local function near(a, b, off, what) n = n + 1 if not a or math.abs(a - b) > off then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local function has(text, part, what) n = n + 1 if not tostring(text):find(part, 1, true) then error(("FAIL %s: %q not in %q"):format(what, part, tostring(text)), 2) end end
local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|[AT].-|[at]", "*")) end
W.units.player = {"Hero", "Bright", "Player-1-ME", "PRIEST", "Human", "Alliance", 24}
W.at.player = {0, 0, 0}
Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false)
local function Enter() Fire("PLAYER_LEAVING_WORLD") Fire("PLAYER_ENTERING_WORLD", false, false) end
local function Walk(dx, dy, looks, who) for _ = 1, looks do for _, u in ipairs(who or {"player"}) do local a = W.at[u] a[1], a[2] = a[1] + dx, a[2] + dy end Advance(2) end end
local function Click(b) b.__scripts.OnClick(b) end
local J = NS.Journey

-- Nothing walked yet.
PlayerJournal_Toggle() NS.OpenTab(NS.TAB.journey) Advance(1)
local page = NS.ui.journey
has(page.hint.__text, "Your journey starts here", "says what to do") eq(page.map:IsShown(), false, "no map") eq(page.controls:IsShown(), false, "no slider")
local update = NS.ui.pages[NS.TAB.journey].__scripts.OnUpdate
local function Play(seconds) for _ = 1, seconds * 20 do update(nil, 0.05) Advance(0.0001) end end
NS.ui.frame:Hide()

-- A walk, a meeting, a party, a dungeon twice, a death with the walk back, a kill.
local start = W.now
Walk(14, 0, 60)
W.units.target = {"Roland", "Ironvale", "Player-1-A", "WARRIOR", "Human", "Alliance", 23} Chat("SAY", "Need a hand?", "Roland Ironvale", "Player-1-A") W.units.target = nil
local roland = NS.FindPlayer("Roland Ironvale") local met = NS.db.players[roland].first
Walk(0, -14, 30)
W.units.party1, W.at.party1 = {"Roland", "Ironvale", "Player-1-A", "WARRIOR", "Human", "Alliance", 23}, {W.at.player[1] + 20, W.at.player[2], 0}
W.group, W.members = true, 2 Fire("GROUP_ROSTER_UPDATE") Walk(14, 0, 60, {"player", "party1"}) Fire("PLAYER_LEVEL_UP", 25)
local function Dungeon() local door = {W.at.player[1], W.at.player[2]}
	Fire("PLAYER_LEAVING_WORLD") W.inst = {"The Deadmines", "party", 1, "Normal", 5, 0, false, 36} Fire("PLAYER_ENTERING_WORLD", false, false) Fire("GROUP_ROSTER_UPDATE") Advance(1800)
	Fire("PLAYER_LEAVING_WORLD") W.inst = {"Westfall", "none", 0, "", 0, 0, false, 0} Fire("PLAYER_ENTERING_WORLD", false, false) Advance(4) return door end
local door = Dungeon() Advance(7200) Walk(14, 0, 20, {"player", "party1"}) Walk(-14, 0, 20, {"player", "party1"}) Dungeon()
W.group, W.members, W.units.party1 = false, 0, nil Fire("GROUP_ROSTER_UPDATE") Walk(0, 14, 60)
local grave = {W.at.player[1], W.at.player[2]}
W.cvar, W.recap = true, {{timestamp = W.clock, sourceGUID = "Player-1-V", sourceName = "Vexa Gravewhisper", spellName = "Ambush", amount = 500}}
W.units.target = {"Vexa", "Gravewhisper", "Player-1-V", "ROGUE", "Undead", "Horde", 27} Fire("PLAYER_TARGET_CHANGED") W.dead = true Fire("PLAYER_DEAD") Advance(20) W.units.target = nil
W.at.player[1] = W.at.player[1] + 900 W.ghost.player = true Advance(2) Walk(-20, 0, 44) W.ghost.player, W.dead = false, false Walk(14, 14, 60)
Fire("PARTY_KILL", "Player-1-ME", "Player-1-V") Walk(14, 0, 30) Enter()
local vexa = NS.FindPlayer("Vexa Gravewhisper")

-- The film.
local film J.Make(1, 0, function(f) film = f end) Advance(1)
assert(film, "made")
local kinds, by = {}, {} for _, e in ipairs(film.events) do kinds[#kinds + 1] = e.kind by[e.kind] = by[e.kind] or e end
eq(table.concat(kinds, " "), "met run run v k", "what happened, in order")
eq(#film.signs, 5, "the dungeon is one sign, and there is the badge of your level") eq(#by.run.visits, 2, "with two visits")
local x, y, t = J.At(film, 0) near(x, 456, 0.1, "starts in the middle") near(y, 5400 / (20000 * 490 / 912) * 490, 0.7, "of the map") near(t, start, 3, "at the time")
near(by.met.x, 456, 0.5, "met there") near(by.met.y, (5400 - 840) / 20000 * 912, 1.5, "after 840 yards") near(by.met.t, met, 1, "then")
near(by.run.x, (10000 - door[2]) / 20000 * 912, 1, "the dungeon is at its door") near(by.run.y, (5400 - door[1]) / 20000 * 912, 1, "exactly")
near(by.v.x, (10000 - grave[2]) / 20000 * 912, 1, "killed where the body was") near(by.v.y, (5400 - grave[1]) / 20000 * 912, 1, "and not at the graveyard")
local last = 0 for i, f in ipairs(film.way.f) do assert(f >= last, "moments never go back") last = f assert(i == 1 or film.way.t[i] >= film.way.t[i - 1], "nor times") end
for _, e in ipairs(film.events) do local a = {J.At(film, e.f + 0.01)} near(a[1], e.x, 0.6, e.kind .. " stops there") local b = {J.At(film, e.f + film.hold - 0.01)} near(b[1], a[1], 0.01, "and holds") end
local ghost for _, s in ipairs(film.stretches) do if s.kind == "g" then ghost = s end end
near(ghost.fEnd - ghost.f, 2.4, 0.1, "the walk back can be watched") eq(ghost.f >= by.v.f + film.hold - 0.001, true, "after the death")
for _, level in ipairs(film.mine) do for i = 1, level.n do assert(level.from[i].kind == "w", "no solid line for a ghost") assert(i == 1 or level.f[i] >= level.f[i - 1]) end end
for _, level in ipairs(film.mine) do for i = 1, level.n do local x, y, _, s = J.At(film, level.f[i]) if s == level.from[i] then near(x, level.x2[i], 0.3, "each piece is there when you are") end end end
eq(film.mine[1].n <= film.mine[3].n, true, "fewer lines from far")
local list = film.others[roland] eq(#list >= 1, true, "Roland's way") eq(list[1].full, true, "as a line") eq(J.CountAt(film, list[1].t + 5), 1, "one companion") eq(J.CountAt(film, start + 10), 0, "none before")
eq(film.levels[1].level, 25, "level") eq(J.LevelAt(film, start), 24, "before it") eq(J.LevelAt(film, film.levels[1].t + 1), 25, "and after")
eq(J.PartyAt(film, by.run.run.start + 60).name, "The Deadmines", "who was in the dungeon")
J.Make(1, W.now + 5, function(f) film = f end) Advance(1) eq(film, nil, "nothing in the future")
J.Make(1, by.v.t - 5, function(f) film = f end) Advance(1) eq(film.events[1].kind == "met" or film.events[1].kind == "v", true, "a shorter time begins later")

-- The page.
PlayerJournal_Toggle() Advance(1) film = page.film eq(page.map:IsShown(), true, "map") eq(page.playing, true, "plays by itself")
Play(0.1) has(page.day.__text, "level 24", "level in the title") has(page.day.__text, date("%B", start), "and the day") eq(plain(page.people.__text), "", "alone")
-- `signs` are the buttons on the map that are shown.
local function Signs() local out = {} for _, f in ipairs(W.frames) do if rawget(f, "event") and f.__kind == "Button" and f.__shown and f.__parent ~= page.bar then out[#out + 1] = f end end return out end
eq(#Signs(), 0, "no sign yet")
page.Seek(by.met.f - 0.1) Play(0.2) eq(#Signs(), 1, "a sign where you met") eq(plain(page.card.title.__text), "You met Roland Ironvale", "and a card") eq(page.card:IsShown(), true, "shown")
Play(film.hold + 0.8) eq(page.card:IsShown(), false, "and gone")
page.Seek(J.MomentOf(film, list[1].t + 40)) Play(0.05) eq(plain(page.people.__text), "With you\nRoland Ironvale *", "with you") eq(#page.here, 1, "his dot")
page.Seek(by.run.f - 0.05) Play(0.3) has(plain(page.title.__text), "The Deadmines", "in the dungeon") has(plain(page.card.sub.__text), "30 min, with Roland Ironvale", "how long and who") has(plain(page.people.__text), "Roland", "he is inside too")
page.Seek(ghost.f + 1) Play(0.05) has(plain(page.day.__text), "Walking back from the graveyard", "ghost") local tombs = 0 for _, f in ipairs(W.frames) do if tostring(rawget(f, "__atlas")):find("tomb") and f.__shown then tombs = tombs + 1 end end eq(tombs, 1, "grave") eq(page.you.dot.__alpha, 0, "a light, not the dot")
page.Seek(film.length - 0.3) page.SetPlaying(true) Play(1) eq(page.playing, false, "stops at the end") eq(page.f, film.length, "exactly")
local run for _, s in ipairs(Signs()) do if s.event.kind == "run" then run = s end end
eq(run.count.__text, "x2", "two visits") eq(plain(run.name.__text), "The Deadmines", "and its name, where there is room") for _, s in ipairs(Signs()) do if s.event.kind == "met" then eq(plain(s.name.__text), "Roland", "others are named at the end") end end run.__scripts.OnEnter(run)
has(plain(table.concat(GameTooltip.lines, "\n")), "2 visits, the latest first", "tooltip") has(plain(table.concat(GameTooltip.lines, "\n")), "Click for who was there", "what a click does")
page.Seek(film.length / 2) page.SetPlaying(true) W.cursor = {457, 245} Play(0.05) local at = page.f Play(1) eq(page.f, at, "the film waits while you point at a sign") run.__scripts.OnLeave(run) Play(0.5) eq(page.f > at, true, "and goes on") run.__scripts.OnEnter(run) Play(1) eq(page.f > at + 1, true, "but not for one that comes under a resting mouse") run.__scripts.OnLeave(run) page.SetPlaying(false)
local jump = page.bar.icons.all[page.bar.icons.used] page.SetPlaying(false) page.Seek(0) Play(0.1) W.cursor = {460, 240} jump.__scripts.OnEnter(jump) Click(jump) Play(0.05) local you = page.you.dot.__points.CENTER near(you[4], 456, 300, "a click on the slider's sign takes the view there") near(-you[5], 245, 200, "at once") jump.__scripts.OnLeave(jump)
-- Zoom, pan and back.
local view for _, f in ipairs(W.frames) do if f.__scripts.OnMouseWheel then view = f end end
W.cursor = {456, 245} view.__scripts.OnMouseWheel(view, 1) Play(0.05) eq(page.followButton:IsShown(), true, "the view is free") Click(page.followButton) Play(0.05) eq(page.followButton:IsShown(), false, "and follows again")
view.__scripts.OnMouseDown(view) W.cursor = {400, 200} Play(0.05) view.__scripts.OnMouseUp(view) eq(page.follow, false, "dragged") Click(page.followButton)
-- The slider, the signs on it, speed.
page.bar.__scripts.OnMouseDown(page.bar) W.cursor = {280, 0} Play(0.05) page.bar.__scripts.OnMouseUp(page.bar) near(page.f, film.length / 2, 0.01, "slid to the middle")
local icon = page.bar.icons.all[1] Click(icon) near(page.f, icon.event.f, 0.001, "to a sign") Click(page.speedButton) eq(page.speedButton.text.__text, "2x", "faster")
Click(page.play) eq(page.playing, true, "plays") Click(page.play) eq(page.playing, false, "and stops")
-- Pointing at a companion.
page.Seek(J.MomentOf(film, list[1].t + 80)) Play(0.05) W.over = {[view] = true} W.cursor = {page.here[1].x + 2, page.here[1].y} Play(0.05) page.SetPlaying(true)
eq(page.hovered, roland, "points at Roland") has(plain(table.concat(GameTooltip.lines, "\n")), "Roland Ironvale", "says so") local f = page.f Play(0.5) eq(page.f, f, "and the film waits")
local spot = W.cursor W.cursor = {5, 5} Play(0.05) eq(page.hovered, nil, "points at nobody") local dot = page.here[1] page.SetPlaying(false) W.cursor = {dot.x, dot.y + 100} Play(1) page.here[1].x, page.here[1].y = W.cursor[1], W.cursor[2] eq(page.hovered, nil, "a mouse that lies still does not stop the film") W.cursor = {dot.x + 1, dot.y} Play(0.05) eq(page.hovered, roland, "one that moves does")
view.__scripts.OnMouseDown(view) view.__scripts.OnMouseUp(view) eq(NS.ui.tab, NS.TAB.people, "a click opens the entry") eq(NS.ui.personId, roland, "his") W.over = nil
NS.OpenTab(NS.TAB.journey) Advance(1) Play(0.05) near(page.f, f, 0.2, "comes back where it was")
-- Other times, and a deleted person.
page.menu:Menu()["Last day played"]() Advance(1) eq(page.map:IsShown(), true, "today") page.menu:Menu()["Whole journey"]() Advance(1)
NS.OpenTab(NS.TAB.people) NS.DeletePlayer(roland) NS.OpenTab(NS.TAB.journey) Advance(1) page.Seek(0) page.SetPlaying(true) Play(page.film.length + 1) eq(page.film.others[roland], nil, "his way is gone") eq(page.playing, false, "and it still plays through")
-- Travel: a boat with a loading screen, a hearthstone, a portal, a teleport the game did not explain, and things that are none.
local at = W.now - 9000 local function Way(kind, how, land, x, y, dx, dy, seconds, gap) at = at + (gap or 0) table.insert(NS.db.paths.c2, table.concat({at, kind, how, land, x, y, dx .. "," .. dy .. "," .. seconds}, ";")) at = at + seconds end
NS.db.paths.c2 = {} Way("w", "L", 0, -3905, -986, 0, 400, 60) Way("s", "C", 0, -3905, -586, 100, 300, 20) Way("s", "B", 1, -4301, -5732, 285, 991, 40, 15) Way("w", "C", 1, -4016, -4741, 500, 0, 80)
Way("w", "H", 0, 1000, 0, 500, 0, 80, 12) Way("w", "P", 1, 0, 0, 100, 0, 20, 10) Way("w", "H", 0, 1010, 0, 200, 0, 80, 12) Way("w", "J", 0, 4000, 500, 200, 0, 80, 12) Way("w", "J", 0, 4300, 500, 200, 0, 80, 12) Way("w", "D", 0, 100, 500, 200, 0, 80, 1800)
Way("w", "J", 0, 545, 424, 200, 0, 20, 4000) Way("w", "L", 1, 6594, 860, 0, -100, 20, 40000) Way("w", "J", 1, 8532, 1024, 0, 100, 20, 200)
local trip J.Make(2, 0, function(f) trip = f end) Advance(1) local went = {} for _, e in ipairs(trip.events) do went[#went + 1] = e.kind end
eq(table.concat(went, " "), "boat hearth portal hearth leap boat", "how you traveled") eq(#trip.leaves, 4, "leaving in a swirl each time but for boats") eq(#trip.signs, 5, "two hearthstones to one inn are one sign")
eq(trip.events[1].land == trip.stretches[1].land, true, "the boat's sign is where it left") eq(trip.stretches[2].vessel, "boat", "a boat") near(trip.events[2].x, 456, 0.1, "the hearthstone's where you arrived")
for i, f in ipairs(trip.way.f) do assert(i == 1 or f >= trip.way.f[i - 1], "moments never go back") end for _, l in ipairs(trip.mine) do for i = 1, l.n do assert(l.from[i].kind == "w", "no line on a boat") end end
has(J.TravelText(trip.events[2].travel), "from Kalimdor to ", "from where to where")
NS.db.chars[2] = NS.db.chars[2] or {name = "Other"} NS.db.paths.c1 = NS.db.paths.c2 PlayerJournal_Toggle() PlayerJournal_Toggle() NS.OpenTab(NS.TAB.journey) Advance(1) film = page.film
page.Seek(film.stretches[2].f + 0.01) Play(0.05) has(page.day.__text, "on a boat", "said in the title") eq(page.you.vessel.__shown, true, "a boat in place of the dot") eq(page.you.dot.__alpha, 0, "which is gone")
page.Seek(film.leaves[1].f - 0.1) page.speed = 2 page.SetPlaying(true) Play(0.3) local swirls = 0 for _, pop in ipairs(page.pops) do if pop.age and pop.turn == -1 then swirls = swirls + 1 end end eq(swirls, 1, "a swirl where you leave") Play(0.4) local words = {} for _, pop in ipairs(page.pops) do if pop.age then words[#words + 1] = plain(pop.text.__text) end end has(table.concat(words, " "), "Hearthstone", "and a word where you arrive")
page.Seek(film.stretches[8].f + 0.6) Play(0.05) local inn for _, s in ipairs(Signs()) do if s.event.kind == "hearth" then inn = s end end eq(inn.count.__text, "x2", "used twice") inn.__scripts.OnEnter(inn) inn.__scripts.OnLeave(inn) has(plain(table.concat(GameTooltip.lines, "\n")), "2 times, the latest first", "in the tooltip") Click(inn) eq(NS.ui.tab, NS.TAB.journey, "a click does nothing")
-- The end shows one continent after the other, and opening the page again comes back to it.
eq(#film.lands, 2, "two continents") page.Seek(film.walked + 1) Play(0.05) eq(page.map:IsShown() and page.title.__text, "Kalimdor", "first where you were before") eq(page.you.dot.__shown, false, "you are not there") eq(page.people.__text, "", "and nobody is named")
page.Seek(film.length - 0.1) page.SetPlaying(true) Play(0.5) eq(page.title.__text, "Eastern Kingdoms", "last where you are") eq(page.you.dot.__shown, true, "with your dot") has(page.day.__text, " to ", "and all the days")
PlayerJournal_Toggle() PlayerJournal_Toggle() NS.OpenTab(NS.TAB.journey) Advance(1) Play(0.05) eq(page.f, page.film.length, "still at the end") eq(page.title.__text, "Eastern Kingdoms", "all lit up")
-- A flight has a sign where it began, and one in place of the dot. Its name is said a few times only.
NS.db.paths.c1, NS.db.paths.c2, at = {}, {}, W.now - 5000 for i = 1, 5 do Way("w", i == 1 and "L" or "C", 0, 0, i * 1000, 0, 300, 60) Way("f", "C", 0, 0, i * 1000 + 300, 0, 700, 30) end NS.db.paths.c1 = NS.db.paths.c2
page.menu:Menu()["Whole journey"]() Advance(1) film = page.film local said, flights = 0, 0 for _, e in ipairs(film.events) do if e.kind == "flight" then flights = flights + 1 if e.said then said = said + 1 end end end eq(flights, 5, "five flights") eq(said, 3, "three times in words")
page.Seek(film.stretches[2].f + 0.01) Play(0.05) has(page.day.__text, "on a flight path", "in the title") has(page.you.vessel.__atlas, "flight", "a bird in place of the dot")
-- An evening goes on after midnight; a day before is another.
local day = date("*t", W.now) local midnight = time({year = day.year, month = day.month, day = day.day, hour = 0}) NS.db.paths.c1 = {} NS.db.paths.c2 = NS.db.paths.c1 at = midnight - 26 * 3600 Way("w", "L", 0, 0, 0, 300, 0, 60) at = midnight - 3000 Way("w", "L", 0, 0, 0, 300, 0, 60) at = midnight + 600 Way("w", "L", 0, 300, 0, 300, 0, 60)
page.menu:Menu()["Last day played"]() Advance(1) eq(#page.film.stretches, 3, "both parts of the evening, and the way being made now")
-- Many deaths: every walk back has its dots and tomb, also the first.
NS.db.paths.c1 = {} NS.db.paths.c2 = NS.db.paths.c1 at = W.now - 90000 for i = 1, 40 do Way("w", i == 1 and "L" or "C", 0, 0, 0, 0, 200, 40) Way("g", "J", 0, 300, 0, -300, 200, 60, 10) end
page.char = 2 page.menu:Menu()["Whole journey"]() Advance(1) film = page.film
for _, i in ipairs({2, 40, 80}) do page.Seek(film.stretches[i].f + 0.05) page.SetPlaying(true) Play(0.3) local tombs = 0 for _, f in ipairs(W.frames) do if tostring(rawget(f, "__atlas")):find("tomb") and f.__shown then tombs = tombs + 1 end end eq(tombs > 0, true, "a tomb at walk " .. i / 2) end
-- Someone who was with another of your characters is not in this one's film.
local friend = NS.FindPlayer("Roland Ironvale") or next(NS.db.players) NS.db.paths["p" .. friend] = {film.stretches[1].t .. ";w;J;0;0;0;0,200,40", film.stretches[1].t - 5000 .. ";w;J;0;0;0;0,200,40"} table.sort(NS.db.paths["p" .. friend])
page.menu:Menu()["Whole journey"]() Advance(1) eq(#page.film.others[friend], 1, "only the time with this character")
-- After a look around, another choice or playing again follows the way.
W.cursor = {456, 245} view.__scripts.OnMouseWheel(view, 1) eq(page.follow, false, "a look around") page.menu:Menu()["Whole journey"]() Advance(1) eq(page.follow, true, "another film") view.__scripts.OnMouseWheel(view, 1) page.Seek(page.film.length) page.SetPlaying(false) Click(page.play) eq(page.follow, true, "played again") eq(page.followButton:IsShown(), false, "no button for it")
-- Paused, the camera still comes to rest, and then nothing is drawn again.
page.SetPlaying(false) page.Seek(1) Play(4) local settled = page.map and page.follow view.__scripts.OnMouseWheel(view, -1) Click(page.followButton) Play(4) local away = page.you.dot.__points.CENTER near(away[4], 456, 200, "your dot is in view again") local drawn = 0 local old = page.you.dot.SetAlpha page.you.dot.SetAlpha = function(...) drawn = drawn + 1 return old(...) end Play(1) eq(drawn, 0, "a still picture") page.SetPlaying(true) Play(0.2) eq(drawn > 0, true, "and goes on") page.you.dot.SetAlpha = nil
-- Friends of another character get no sign in this one's film.
local first = NS.db.players[friend].first NS.db.players[friend].first = page.film.stretches[1].t - 5000 NS.ToggleTag(friend, "friend") page.menu:Menu()["Whole journey"]() Advance(1) local met = 0 for _, e in ipairs(page.film.events) do if e.kind == "met" then met = met + 1 end end eq(met, 0, "met by another") NS.db.players[friend].first = first
-- A hearthstone used on a boat, and a long one: your dot stays in view all the while.
NS.db.paths.c1 = {} NS.db.paths.c2 = NS.db.paths.c1 at = W.now - 90000 Way("w", "L", 0, 0, 0, 200, 0, 60) Way("s", "C", 0, 200, 0, 900, 0, 60) Way("w", "H", 0, -2500, 2000, 300, 0, 60, 12) Way("w", "C", 0, -2200, 2000, 300, 100, 60)
page.menu:Menu()["Whole journey"]() Advance(1) film = page.film local kinds = {} for _, e in ipairs(film.events) do if e.travel then kinds[#kinds + 1] = e.kind end end eq(table.concat(kinds, " "), "zeppelin hearth", "both are shown")
page.Seek(0) page.SetPlaying(true) local furthest = 0 for _ = 1, film.walked * 20 do Play(0.05) local a = page.you.dot.__points.CENTER furthest = math.max(furthest, math.abs(a[4] - 456) / 456, math.abs(-a[5] - 245) / 245) end eq(furthest < 1, true, "in view: " .. furthest)
-- A group with many dungeons is found behind them.
local evening = {parties = {}, partyTimes = {}, partyEnds = {}} for i = 0, 7 do evening.parties[i + 1] = {start = i * 100, stop = i == 0 and 5000 or i * 100 + 50} evening.partyTimes[i + 1] = i * 100 evening.partyEnds[i + 1] = 5000 end eq(J.PartyAt(evening, 780), evening.parties[1], "the group") eq(J.PartyAt(evening, 720), evening.parties[8], "or its dungeon") eq(J.PartyAt(evening, 6000), nil, "or nobody")
-- The sign of what the card tells is there, also where a more important one has the place. People met in one place share a sign.
NS.db.paths.c1 = {} NS.db.paths.c2 = NS.db.paths.c1 at = W.now - 90000 Way("w", "L", 0, 0, 0, 200, 0, 600) NS.ReadLog, page.old = function(_, row, done) done() end, NS.ReadLog
local crowd = {} for i = 1, 3 do local id = 900 + i crowd[i] = id NS.db.players[id] = {name = "Extra" .. i .. " Lake", class = "MAGE", level = 9, first = W.now - 89700, last = W.now - 89000, talk = true, groups = 3 + i, marks = {}} end NS.db.runs[901] = {kind = "dungeon", name = "Uldaman", char = 2, start = W.now - 89640, stop = W.now - 89640 + 1200, players = {}, foes = {}, bosses = {}}
page.menu:Menu()["Whole journey"]() Advance(1) local dungeon, last for _, e in ipairs(page.film.events) do if e.run then dungeon = e else last = e end end
page.Seek(dungeon.f + 0.1) page.SetPlaying(true) Play(0.1) local kinds = {} for _, s in ipairs(Signs()) do kinds[s.event.kind] = true end eq(kinds.run, true, "the dungeon's sign") page.Seek(last.f + 0.2) Play(0.1) local together for _, s in ipairs(Signs()) do if s.event.kind == "met" then together = s end end eq(together and together.count.__text, "+2", "three met here") together.__scripts.OnEnter(together) has(plain(table.concat(GameTooltip.lines, "\n")), "Also met here: Extra", "and who") together.__scripts.OnLeave(together)
NS.ReadLog = page.old for _, id in ipairs(crowd) do NS.db.players[id] = nil end NS.db.runs[901] = nil
-- A short walk is shown from closer than a long one, and ends with the name of its zone.
NS.db.paths.c1 = {} NS.db.paths.c2 = NS.db.paths.c1 at = W.now - 90000 Way("w", "L", 0, 0, 0, 20, 0, 60) page.menu:Menu()["Whole journey"]() Advance(1) eq(page.film.closest, 1, "as close as can be") page.Seek(page.film.length) Play(0.1) eq(page.title.__text, C_Map.GetMapInfoAtPosition(1000, page.film.way.x[1] / 912, page.film.way.y[1] / page.film.way.from[1].land.height).name, "one zone")
Way("w", "C", 0, 200, 0, 5000, 0, 600) page.menu:Menu()["Whole journey"]() Advance(1) eq(page.film.closest < 0.7, true, "from further off")
-- People met at one time share a stop, and its card tells how many. A stretch that goes on begins where the one before ended.
do local two, t = {}, page.film.stretches[1].t for i, name in ipairs({"Olga Early", "Udo Early"}) do two[i] = NS.GetPlayer(name, "Player-1-E" .. i, "say") local p = NS.db.players[two[i]] p.first, p.shared, p.talk = t + 5 + i, 30, true end
page.menu:Menu()["Whole journey"]() Advance(1) local stop, stops = nil, 0 for _, e in ipairs(page.film.events) do if e.kind == "met" and e.stops then stop, stops = e, stops + 1 end end
eq(stops, 1, "one stop for both") eq(#stop.with, 1, "with the other") for _, id in ipairs(two) do NS.db.players[id] = nil end
local st = page.film.stretches local a, b = st[#st - 1], st[#st] eq(b.how, "C", "it goes on") if b.t - a.stop <= 10 then eq(b.x[1], a.x[a.n], "from there") else eq(true, false, "too far apart") end
page.menu:Menu()["Whole journey"]() Advance(1) end
-- What is long ago fades to a trace, a sign less, and at the end signs have all their light.
do local map, film = page.canvas, page.film page.Seek(film.walked) Play(0.1) local old, new = map:Fresh(0), map:Fresh(film.walked) eq(new, 1, "the newest is all there") eq(old < new and old > 0.1, true, "the oldest is faint") eq(map:FreshSign(0) > old, true, "its sign less")
page.Seek(film.length) Play(0.1) eq(map:FreshSign(0), 1, "signs at the end") eq(map:Fresh(0) < map:Fresh(film.walked), true, "the oldest is faintest") end
-- Pointing at someone who stood still first.
do local s = page.film.stretches[1] page.canvas:DrawPointed({{n = 3, x = {s.x[1], s.x[1], s.x[1] + 9}, y = {s.y[1], s.y[1], s.y[1]}, at = {1, 2, 3}}}, 3, {1, 1, 1}) page.canvas:DrawPointed(nil) end
-- The end picture has its names also when you jump there or come back.
page.Seek(0) page.SetPlaying(true) Play(0.5) page.Seek(page.film.length) Play(1) eq(page.zones.used > 0, true, "zones are named") NS.OpenTab(NS.TAB.people) NS.OpenTab(NS.TAB.journey) Advance(1) Play(1) eq(page.zones.used > 0, true, "also after coming back")
-- A time without a walk leaves the choice of another.
NS.db.paths.c1 = {} NS.db.paths.c2 = NS.db.paths.c1 at = W.now - 20 * 86400 Way("w", "L", 0, 0, 0, 300, 0, 60) page.char = 2 page.menu:Menu()["Last 7 days"]() Advance(1) has(page.hint.__text, "did not walk anywhere", "says so") eq(page.controls:IsShown(), false, "no slider") eq(page.menu.__parent ~= page.controls, true, "but the menu stays")
-- Someone who died, or used a portal, did not leave you.
local back = {others = {[7] = {{t = 0, stop = 100}, {t = 102, stop = 200}, {t = 900, stop = 950}}}} eq(J.BackSoon(back, 7, 100, 180), true, "back after a death") eq(J.BackSoon(back, 7, 200, 180), false, "gone")
NS.db.settings.paths = false
-- With OpenMap, its picture is laid over the map instead of the explored parts of the zones.
local function Pictures(name) local out = {} for _, f in ipairs(W.frames) do if f.__kind == "Texture" and f.__shown and tostring(rawget(f, "__atlas")):find(name) then out[#out + 1] = f end end return out end
local land = {map = 1000, layer = 1, height = 490, perYard = 912 / W.wide, perYardDown = 490 / W.high, art = C_Map.GetMapArtLayers(1000)[1]}
local function Close() local before = #W.frames local map = J.CreateMap(UIParent, 912, 490) map:SetLand(land) map:Look(456, 400, 1) local far = #Pictures("OpenMap") map:Look(456, 400, 3) return far, map, before end
eq(Close(), 0, "without OpenMap") eq(#Pictures("OpenMap"), 0, "none of its pictures")
W.addons = {OpenMap = true} local far, map = Close() eq(far, 3, "from afar the game's map, with the sea ready") local squares = Pictures("MapZones") eq(#squares > 0 and #squares < 40, true, "close, only the squares in view: " .. #squares)
for _, s in ipairs(squares) do local column, row = s.__atlas:match("MapZones\\(%d+)_(%d+)$") local at = s.__points.TOPLEFT near(at[4], (column * 510 / 16 / 1002 - 0.35) / 0.825 * 912, 0.01, "column " .. column) near(-at[5], (row * 510 / 16 / 668 - 0.064) / 0.826 * 490, 0.01, "row " .. row) near(s.__w, 510 / 16 / 1002 / 0.825 * 912, 0.01, "as wide as the next is far") end
for _, s in ipairs(Pictures("OpenMap")) do s:Hide() end W.missing = "OpenMap" Close() eq(#Pictures("OpenMap"), 0, "pictures not found: the game's map")
W.missing = nil local rect = C_Map.GetMapRectOnMap C_Map.GetMapRectOnMap = function(m, on) if on ~= 947 then return rect(m, on) end end for _, s in ipairs(Pictures("OpenMap")) do s:Hide() end Close() eq(#Pictures("OpenMap"), 0, "an island that is not on the world map") C_Map.GetMapRectOnMap = rect
GetLocale = function() return "deDE" end Close() eq(#Pictures("OpenMap"), 0, "not in other languages") W.addons = nil
-- Lines are curves through every saved point, and swing out nowhere.
W.addons = nil GetLocale = function() return "enUS" end PlayerJournal_Toggle() if not NS.ui.frame:IsShown() then PlayerJournal_Toggle() end NS.OpenTab(NS.TAB.journey)
local t0 = W.now - 80000
local function Saved(t, kind, how, x, y, steps) return table.concat({t, kind, how, 0, x, y, steps}, ";") end
local function Film(mine, theirs) NS.db.paths = {c1 = mine, c2 = mine, ["p" .. friend] = theirs} NS.db.players[friend].marks = NS.db.players[friend].marks or {} local out J.Make(1, 0, function(f) out = f end) Advance(1) return out end
film = Film({Saved(t0, "w", "L", 0, 0, "200,0,20 0,200,20 -200,0,20 10,0,1 0,0,60 300,300,30")})
local s = film.stretches[1] local scale = s.land.perYard
local way, corner = {{0, 0}, {200, 0}, {200, 200}, {0, 200}, {10, 200}, {10, 200}, {310, 500}}, 1
for i = 1, s.n do local a = way[corner] if a and math.abs(s.x[i] - s.x[1] + a[2] * scale) < 0.001 and math.abs(s.y[i] - s.y[1] + a[1] * s.land.perYardDown) < 0.001 then corner = corner + 1 end end eq(corner, #way + 1, "the curve goes through all saved points, in order")
eq(s.n > #way, true, "with more in between") for i = 2, s.n do assert(s.at[i] >= s.at[i - 1], "time goes on") end
local off = 0 for i = 1, s.n do local x, y = (s.y[1] - s.y[i]) / s.land.perYardDown, (s.x[1] - s.x[i]) / scale local best = math.huge for k = 2, #way do local a, b = way[k - 1], way[k] local dx, dy = b[1] - a[1], b[2] - a[2] local long = dx * dx + dy * dy local part = long > 0 and math.max(0, math.min(1, ((x - a[1]) * dx + (y - a[2]) * dy) / long)) or 0 best = math.min(best, math.sqrt((a[1] + dx * part - x) ^ 2 + (a[2] + dy * part - y) ^ 2)) end off = math.max(off, best) end eq(off > 2 and off < 25, true, "never far from the straight way: " .. off)
-- The film does not hurry through your fight while someone runs on, and their dot does not leap.
local stand = Saved(t0, "w", "L", 0, 0, "300,0,30 0,0,60 300,0,30")
local alone, both = Film({stand}), Film({stand}, {Saved(t0, "w", "J", 0, 20, "300,0,30 0,700,50 0,-10,10 300,0,30")})
eq(both.walked > alone.walked + 0.5, true, "more time for the fight") eq(Film({stand}, {Saved(t0, "w", "J", 0, 20, "300,0,30 0,0,60 300,0,30")}).walked < alone.walked + 0.3, true, "but not when they stand there too")
-- A short time without their place is a dotted way, a long one or a leap is none.
local walk = Saved(t0, "w", "L", 0, 0, "1400,0,200 1400,0,200")
local function Theirs(gap, x) film = Film({walk}, {Saved(t0, "w", "J", 0, 20, "700,0,100"), Saved(t0 + 100 + gap, "w", "J", x, 20, "300,0,40")}) return film.others[friend] end
local list = Theirs(60, 1100) eq(#list, 3, "two ways and the gap") local gap = J.OtherAt(film, friend, t0 + 130) eq(gap.kind, "b", "is bridged") near(select(2, J.PlaceAt(gap, t0 + 130)), (gap.y[1] + gap.y[2]) / 2, 0.01, "half way after half of it")
local dashes = 0 for i = 1, film.theirs[2].n do if film.theirs[2].from[i] == gap then dashes = dashes + 1 end end eq(dashes > 1, true, "in dashes")
list = Theirs(60, 5000) eq(#list, 2, "nobody walks that far") eq(list[1].leaps and list[2].leapt, true, "they fade out and in") eq(#Theirs(200, 1100), 2, "too long") eq(film.others[friend][1].leaps, false, "they just go")
-- Places that came late: someone seems to stand, then to leap.
list = Film({walk}, {Saved(t0, "w", "J", 0, 20, "0,0,9 126,0,1 0,0,9 126,0,1 0,0,9 126,0,1")}).others[friend] film = Film({walk}, {list[1].line}) s = J.OtherAt(film, friend, t0 + 5) local most = 0 for t = t0, t0 + 29 do local _, a = J.PlaceAt(s, t) local _, b = J.PlaceAt(s, t + 1) most = math.max(most, math.abs(b - a) / s.land.perYardDown) end eq(most < 20, true, "they run all the time: " .. most)
-- A level-up has a badge with its number on the map and on the slider, and a click on it opens nothing.
NS.db.paths = {c1 = {walk}, c2 = {walk}} NS.ReadLog, page.old = function(_, row, done) row(t0 + 100, 0, "L", nil, 1, "x|Reached level 25") row(t0 + 100, 0, "L", nil, 2, "x|Reached level 25") done() end, NS.ReadLog
page.menu:Menu()["Whole journey"]() Advance(1) film = page.film page.Seek(film.levels[1].f - 0.1) page.SetPlaying(true) Play(0.5) local badge for _, s in ipairs(Signs()) do if s.event.kind == "level" then badge = s end end
eq(badge.number.__text, 25, "the number") eq(badge.face.__shown, true, "in a ring") badge.__scripts.OnEnter(badge) has(plain(table.concat(GameTooltip.lines, "\n")), "You reached level 25", "said when you point at it") badge.__scripts.OnLeave(badge) NS.OpenTab(NS.TAB.journey) Click(badge) eq(NS.ui.tab, NS.TAB.journey, "nothing to open")
local onBar = 0 for i = 1, page.bar.icons.used do if page.bar.icons.all[i].event.kind == "level" then onBar = onBar + 1 end end eq(onBar, 1, "on the slider too") NS.ReadLog = page.old
print(n .. " checks passed (journey)")
