-- Guild pages and the Stats page.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local function has(s, t, what) n = n + 1 if not (s or ""):find(t, 1, true) then error(("FAIL %s: %q not in %q"):format(what, t, tostring(s)), 2) end end
local function P(name) local id = NS.FindPlayer(name) return id, id and NS.db.players[id] end
local function Click(b, k) b.__scripts.OnClick(b, k) Advance(1) end
local OH = {SendMail, StartDuel, InboxFrame_OnClick}
local function Boot() SendMail, StartDuel, InboxFrame_OnClick = OH[1], OH[2], OH[3] W.timers = {} W.events = {} Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false) Advance(5) end
local function Unit(first, guild, side) return {first, "Test", "Player-1-" .. first, "MAGE", side == "Horde" and "Orc" or "Human", side or "Alliance", 20, guild} end
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 26}
W.now = os.time({year = 2026, month = 12, day = 2, hour = 12}) Boot() -- a Wednesday
local function See(u) W.units.target = u Fire("PLAYER_TARGET_CHANGED") Advance(10) W.units.target = nil end
local function Say(u, t) Chat("SAY", t or "hi", u[1] .. " Test", u[3]) Advance(10) end
-- an empty journal
NS.ui = nil PlayerJournal_Toggle() Advance(1) local ui = NS.ui Click(ui.frame.Tabs[4]) eq(ui.stats.stats.people, 0, "nobody yet") eq(ui.stats.ran.empty:IsShown(), true, "says so") has(ui.stats.since.__text, "Nothing recorded yet", "no date") eq(ui.stats.mine:IsShown(), false, "one character, no switch") ui.frame:Hide()
local grom, zul, nev, ally, mate = Unit("Grom", "Bloodied Axe", "Horde"), Unit("Zul", "Bloodied Axe", "Horde"), Unit("Never", "Bloodied Axe", "Horde"), Unit("Ally", "Knights"), Unit("Mate", "Knights")
W.zone = "Westfall" Fire("ZONE_CHANGED_NEW_AREA") Advance(3) for _, u in ipairs{grom, zul, nev} do See(u) end W.zone = "Duskwood" Fire("ZONE_CHANGED_NEW_AREA") Advance(3) See(ally) See(mate) for i = 1, 3 do Say(ally) end Say(mate) Say(grom, "FEEL MY HAMMER")
for i = 1, 2 do Fire("PARTY_KILL", "Player-1-ME", "Player-1-Grom") Advance(20) end W.recap = {{timestamp = 1, sourceGUID = "Player-1-Zul", sourceName = "Zul Test", spellName = "Bolt", amount = 5}} Fire("PLAYER_DEAD") Advance(5)
local function Group(...) local k = 0 for i = 1, 4 do W.units["party" .. i] = nil end for i, u in ipairs{...} do W.units["party" .. i] = u k = i end W.group, W.members = k > 0, k > 0 and k + 1 or 0 Fire("GROUP_ROSTER_UPDATE") Advance(3) end
local function Enter(name, kind, id) W.inst = {name, kind, 1, "Normal", 5, 0, false, id} Fire("PLAYER_ENTERING_WORLD", false, false) Advance(3) end local function Out() W.inst = {"x", "none", 0, "", 0, 0, false, 0} Fire("PLAYER_ENTERING_WORLD", false, false) Advance(6) end
Group(ally, mate) Enter("The Deadmines", "party", 36) Advance(600) Out() Group() Advance(8000) Group(ally) Advance(100) Group() Advance(8000)
W.scores = {{name = "Ally Test", guid = "Player-1-Ally", faction = 1}, {name = "Grom Test", guid = "Player-1-Grom", faction = 0}, {name = "Zul Test", guid = "Player-1-Zul", faction = 0}} Enter("Warsong Gulch", "pvp", 489) Advance(600) Out() Advance(100)

-- guild page
local gid = P("Grom Test") NS.OpenPerson(gid) Advance(1) ui = NS.ui eq(ui.banner.guild.guild, "Bloodied Axe", "link on the profile") Click(ui.banner.guild) local g = ui.guild eq(g:IsShown(), true, "guild page") eq(ui.person:IsShown(), false, "profile gone") eq(#ui.peopleList.__data, 3, "members in the list") has(ui.peopleCount.__text, "3 people from this guild", "count")
eq(#g.pvp.list.__data, 2, "only those you fought") eq(g.pvp.list.__data[1].id, gid, "most fights first") has(g.pvp.totals[1].__text, "|cffffffff2|r", "you killed") has(g.pvp.totals[3].__text, "|cffffffff1|r", "killed you") has(g.pvp.totals[4].__text, "|cff8f887a0|r", "zero in grey")
local kinds, bg = {}, nil for _, e in ipairs(g.list.__data) do if not e.head then kinds[e.k] = (kinds[e.k] or 0) + 1 if e.k == "R" then bg = e end end end eq(kinds.k, 2, "kills") eq(kinds.v, 1, "death") eq(kinds.s, 1, "what they said") eq(kinds.R, 1, "the battleground once") eq(bg.members, 2, "two of them") eq(bg.foe, true, "as enemies")
g.category:Menu()["Say and yell"]() Advance(1) local c = 0 for _, e in ipairs(g.list.__data) do if not e.head then c = c + 1 eq(e.k, "s", "filter") end end eq(c, 1, "one line") g.category:Menu()["Everything"]() for _, r in ipairs(g.list.__rows) do r.__scripts.OnEnter(r) end
Click(g.order) local last for _, e in ipairs(g.list.__data) do if not e.head then eq(last == nil or e.t >= last, true, "oldest first") last = e.t end end Click(g.order)
for _, r in ipairs(g.list.__rows) do if r.data and r.data.k == "R" then Click(r) end end eq(ui.tab, 3, "a run opens") eq(ui.runs.view, "who", "with who was there") Click(ui.frame.Tabs[1]) eq(g:IsShown(), true, "still there") eq(ui.peopleList.__rows[1].guild.guild, "Bloodied Axe", "link in the list") Click(ui.peopleList.__rows[1]) eq(g:IsShown(), false, "a member opens") eq(ui.person:IsShown(), true, "their profile") eq(#ui.peopleList.__data, 3, "list stays on the guild") ui.peopleSearch:SetText("") Advance(1) eq(#ui.peopleList.__data, 5, "cleared")
NS.OpenGuild("Knights") Advance(1) eq(g.pvp:IsShown(), false, "no fights, no table") eq(g.set[gid], nil, "own members only") ui.frame:Hide() PlayerJournal_Toggle() Advance(1) eq(g:IsShown(), true, "after reopening") NS.OpenGuild("Nobody's") Advance(1) eq(#ui.peopleList.__data, 0, "unknown guild")
NS.OpenRun(1) for i, r in pairs(NS.db.runs) do if r.kind == "dungeon" then NS.OpenRun(i) end end Advance(1) Click(ui.runs.who.all.__rows[1].guild) eq(g.guild, "Knights", "from the recap") eq(ui.tab, 1, "on the People tab")

-- stats
Click(ui.frame.Tabs[4]) local s = ui.stats.stats eq(s.people, 5, "people") eq(s.messages, 5, "messages") eq(s.runs, 4, "runs") eq(s.kills, 2, "kills") eq(s.deaths, 1, "deaths")
eq(NS.db.players[s.ran[1].key].name, "Ally Test", "ran with most") eq(s.ran[1].n, 3, "group and dungeon once") eq(s.ran[1].n, NS.TimesTogether(P("Ally Test")), "same as the recap says") eq(#s.ran, 2, "no opponents") eq(s.talked[1].n, 3, "talked most") eq(s.places[1].key, "Westfall", "place") eq(s.places[1].n, 3, "met there") eq(s.guilds[1].key, "Bloodied Axe", "guild") eq(s.opponents[1].you .. "/" .. s.opponents[1].they, "2/0", "opponent")
eq(s.weeks[8].n, 5, "this week") eq(date("%m-%d %H", s.weeks[8].t), "11-30 00", "from Monday") eq(date("%m-%d %H", s.weeks[1].t), "10-12 00", "eight weeks, across the clock change") eq(s.nextPeople, 10, "next") eq(s.milestones[1].text, "First battleground", "latest first") eq(s.milestones[2].text, "First dungeon", "then this")
Click(ui.stats.guilds.rows[1]) eq(g.guild, "Bloodied Axe", "guild row opens it") Click(ui.frame.Tabs[4]) Click(ui.stats.ran.rows[1]) eq(NS.db.players[ui.personId].name, "Ally Test", "person row opens it")
-- a second character
W.now = W.now + 9 * 86400 W.units.player = {"Alt", "Bright", "Player-1-ALT", "MAGE", "Human", "Alliance", 10} Boot() W.zone = "Loch Modan" Fire("ZONE_CHANGED_NEW_AREA") Advance(3) Say(ally, "you again") See(Unit("Fresh", "Knights")) PlayerJournal_Toggle() Advance(1) ui = NS.ui Click(ui.frame.Tabs[4])
eq(ui.stats.mine:IsShown(), true, "switch") eq(ui.stats.stats.people, 6, "all") eq(ui.stats.stats.weeks[7].n + ui.stats.stats.weeks[8].n, 6, "weeks add up") Click(ui.stats.mine) s = ui.stats.stats eq(s.people, 2, "this one") eq(s.messages, 1, "its messages") eq(s.runs, 0, "no runs") eq(s.kills, 0, "no kills") eq(s.places[1].key, "Loch Modan", "place") eq(s.places[1].n, 2, "met there by this one") Click(ui.stats.all) eq(ui.stats.stats.people, 6, "back")
-- adding up the characters one by one gives the whole
local sum = {messages = 0, kills = 0, deaths = 0, runs = 0} for c = 1, 2 do NS.CountStats(c, function(x) for k in pairs(sum) do sum[k] = sum[k] + x[k] end end) Advance(1) end NS.CountStats(nil, function(x) for k in pairs(sum) do eq(sum[k], x[k], "sum of " .. k) end end)
-- milestones, with many people
for i = 1, 230 do W.now = W.now + 60 NS.GetPlayer("Crowd" .. i .. " Test", nil, "chat") end NS.CountStats(nil, function(x) s = x end) eq(s.people, 236, "crowd") eq(s.milestones[1].text, "200th person met", "200th") eq(s.nextPeople, 300, "300 next") eq(#s.ran <= 5, true, "five at most")
for _, x in ipairs{{0, "0"}, {999, "999"}, {1000, "1,000"}, {12345, "12,345"}, {1234567, "1,234,567"}} do eq(NS.Number(x[1]), x[2], "number") end
Click(ui.frame.Tabs[4]) NS.DeletePlayer(P("Ally Test")) Click(ui.frame.Tabs[1]) Click(ui.frame.Tabs[4]) eq(ui.stats.stats.people, 235, "after deleting someone")
print(n .. " checks passed (guilds and stats)")
