local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local function rows(q) local r NS.Search(q, "t", function(x) r = x end) Advance(1) return r end
local function Entries(list) local o = {} for _, e in ipairs(list.__data) do if not e.head then o[#o + 1] = e end end return o end
local function P(name) local id = NS.FindPlayer(name) return id, id and NS.db.players[id] end
local OH = {SendMail, StartDuel, InboxFrame_OnClick}
local function Boot(login) SendMail, StartDuel, InboxFrame_OnClick = OH[1], OH[2], OH[3] W.timers = {} W.events = {} Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", login, not login) Advance(5) end
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 20}
Boot(true)
-- chat in the world, tags
W.units.target = {"Roland", "Ironvale", "Player-1-A", "WARRIOR", "Human", "Alliance", 23, "Knights"}
Chat("SAY", "Hello; there |Hitem|h[Sword]|h", "Roland Ironvale", "Player-1-A")
local id, p = P("Roland Ironvale")
eq(p.level, 23, "level") eq(p.guild, "Knights", "guild") eq(p.class, "WARRIOR", "class")
local r = rows{text = "HELLO; there"}
eq(#r, 1, "text search") eq(r[1].text, "Hello; there |Hitem|h[Sword]|h", "text intact") eq(r[1].k, "s", "kind") eq(r[1].l, 23, "row level")
eq(NS.db.places[r[1].z].zone, "Elwynn Forest", "zone") eq(r[1].xy, "452:613", "xy")
-- general, trade, guild rules
Chat("CHANNEL", "general from known", "Roland Ironvale", "Player-1-A", 1, "General")
Chat("CHANNEL", "WTS stuff", "Roland Ironvale", "Player-1-A", 2, "Trade")
Chat("CHANNEL", "general from stranger", "Nobody Known", "Player-1-Z", 1, "General")
eq(#rows{text = "general"}, 1, "general only from known") eq(#rows{text = "WTS"}, 0, "no trade chat") eq(P("Nobody Known"), nil, "no profile from general")
-- hyphen form, first name only and guid all reach one profile
Chat("WHISPER", "psst", "Roland-Ironvale", "Player-1-A") Chat("WHISPER_INFORM", "yes?", "Roland Ironvale", "Player-1-A")
Chat("WHISPER", "short", "Roland", "Player-1-A")
eq(#rows{player = "roland", kinds = "wW"}, 3, "whispers") eq(P("Roland Ironvale"), id, "same profile") eq(p.name, "Roland Ironvale", "full name kept") eq(p.formerly, nil, "no false rename")
-- emotes
Chat("EMOTE", "dances", "Roland Ironvale", "Player-1-A") Chat("TEXT_EMOTE", "You wave at Roland.", "Hero Bright", "Player-1-ME")
local em = rows{kinds = "eE", playerId = id} eq(#em, 2, "emotes") eq(rows{text = "ironvale dances"}[1].k, "e", "custom emote")
-- opposite faction by target
W.units.target = {"Grom", "Skull", "Player-1-H", "WARRIOR", "Orc", "Horde", 25}
Fire("PLAYER_TARGET_CHANGED") Fire("PLAYER_TARGET_CHANGED")
local gid, g = P("Grom Skull") eq(g.faction, "Horde", "horde") eq(#rows{kinds = "x"}, 1, "one meeting per half hour")
Advance(2000) W.units.target[7] = 26 Fire("PLAYER_TARGET_CHANGED") eq(g.met, 2, "met again") eq(#g.levels, 4, "level history")
W.units.nameplate1 = {"Pass", "Erby", "Player-1-P", "MAGE", "Human", "Alliance", 5} Fire("NAME_PLATE_UNIT_ADDED", "nameplate1") eq(P("Pass Erby"), nil, "passers-by skipped")
W.units.target = {"Boar", nil, "Creature-1", npc = true} Fire("PLAYER_TARGET_CHANGED") eq(P("Boar"), nil, "no NPCs")
-- secrets everywhere on a unit
W.units.target = {Secret(), Secret(), Secret(), Secret(), Secret(), Secret(), Secret(), Secret()} Fire("PLAYER_TARGET_CHANGED")
-- group and dungeon with hidden chat
W.group, W.members = true, 3
W.units.party1 = {"Anna", "Lake", "Player-1-L", "MAGE", "Gnome", "Alliance", 19} W.units.party2 = {"Roland", "Ironvale", "Player-1-A", "WARRIOR", "Human", "Alliance", 24, "Knights"}
Fire("GROUP_ROSTER_UPDATE") Advance(3) eq(NS.db.runs[NS.runId].kind, "group", "group run")
W.inst = {"The Deadmines", "party", 1, "Normal", 5, 0, false, 36} Fire("PLAYER_ENTERING_WORLD", false, false) Advance(5)
local run = NS.db.runs[NS.runId] eq(run.kind, "dungeon", "dungeon run") eq(#run.players, 2, "dungeon players")
-- loot
local function Item(n, q) return "|cnIQ" .. q .. ":|Hitem:5191::::::::20:::::|h[" .. n .. "]|h|r" end
local anna, roland = P("Anna Lake"), id
Chat("LOOT", "Anna Lake receives loot: " .. Item("Cruel Barb", 3) .. ".", "Anna Lake", "Player-1-L")
Chat("LOOT", "Roland receives loot: " .. Item("Silk Cloth", 2) .. "x3.", "", "")
Chat("LOOT", "Anna Lake receives loot: " .. Item("Dirt", 0) .. ".", "Anna Lake", "Player-1-L")
Chat("LOOT", "Anna Lake won: " .. Item("Rolled Thing", 3), "Anna Lake", "Player-1-L")
Chat("LOOT", "You receive loot: " .. Item("My Sword", 2) .. ".", "Hero Bright", "Player-1-ME")
Chat("LOOT", "Passing Stranger receives loot: " .. Item("Other", 3) .. ".", "Passing Stranger", "Player-1-Q")
local l = rows{kinds = "l"} eq(#l, 3, "loot entries") eq(rows{text = "cruel barb"}[1].p, anna, "loot owner")
local silk = rows{text = "silk"}[1] eq(silk.p, roland, "first name only") eq(silk.text, Item("Silk Cloth", 2) .. " x3", "stack") eq(silk.r, NS.runId, "loot run") eq(rows{text = "my sword"}[1].p, 0, "own loot")
eq(P("Passing Stranger"), nil, "loot makes no profile")
NS.db.settings.lootAll = true Chat("LOOT", "Anna Lake receives loot: " .. Item("Dirt", 0) .. ".", "Anna Lake", "Player-1-L") eq(#rows{text = "dirt"}, 1, "all loot option") NS.db.settings.lootAll = false
W.quality = 1 Chat("LOOT", "Anna Lake receives loot: |cffffffff|Hitem:1|h[Plain]|h|r.", "Anna Lake", "Player-1-L") eq(#rows{text = "plain"}, 0, "quality from the game")
W.locked = true Chat("LOOT", "Anna Lake receives loot: " .. Item("Late Ring", 3) .. ".", "Anna Lake", "Player-1-L") W.locked = false Advance(20) eq(rows{text = "late ring"}[1].p, anna, "hidden loot recovered") NS.db.stats.recovered = 0
W.locked = true
local before = W.now
Chat("PARTY", "pull now", "Anna Lake", "Player-1-L") Advance(60) Chat("PARTY", "nice", "Hero Bright", "Player-1-ME") Chat("SAY", "gone line", "Anna Lake", "Player-1-L") W.lines[LINE] = nil
eq(#NS.db.pending, 3, "held") eq(#rows{text = "pull"}, 0, "not readable yet")
Fire("ENCOUNTER_END", 1, "Rhahk'Zor", 1, 5, 1) Advance(30)
-- a reload in the middle keeps the held lines
Boot(false) eq(#NS.db.pending, 3, "held through reload")
W.locked = false Fire("ADDON_RESTRICTION_STATE_CHANGED", 4, 0) Advance(20)
local pull = rows{text = "pull"} eq(#pull, 1, "recovered") eq(pull[1].t, before, "original time") eq(NS.db.runs[pull[1].r].name, "The Deadmines", "recovered tag")
eq(#NS.db.pending, 0, "nothing held") eq(#rows{kinds = "h"}, 1, "lost marker") eq(NS.db.stats.recovered, 2, "recovered count") eq(NS.db.stats.lost, 1, "lost count")
eq(#rows{runName = "The Deadmines", kinds = "p"}, 2, "filter by dungeon")
-- corpse run keeps the run, reset starts another
local rid = NS.runId
local dm = W.inst W.inst = {"", "none", 0, "", 0, 0, false, 0} W.zone, W.sub = "Westfall", "Moonbrook" Fire("PLAYER_ENTERING_WORLD") Advance(100) eq(NS.db.runs[NS.runId].kind, "group", "back to group")
W.inst = dm Fire("PLAYER_ENTERING_WORLD") Advance(5) eq(NS.runId, rid, "same run")
W.inst = {"", "none", 0, "", 0, 0, false, 0} Fire("PLAYER_ENTERING_WORLD") Advance(5) Fire("CHAT_MSG_SYSTEM", "The Deadmines has been reset.") W.inst = dm Fire("PLAYER_ENTERING_WORLD") Advance(5) assert(NS.runId ~= rid, "new run after reset")
W.inst = {"", "none", 0, "", 0, 0, false, 0} W.group, W.members = false, 0 Fire("GROUP_ROSTER_UPDATE") Fire("PLAYER_ENTERING_WORLD") Advance(5) eq(NS.runId, nil, "no run")
-- battleground: names readable, the rest hidden until the end
W.inst = {"Warsong Gulch", "pvp", 0, "", 10, 0, false, 489} W.locked = true
local function S(name, f, guid) return {name = name, faction = f, guid = guid, classToken = "MAGE", raceName = "Orc"} end
W.scores = {S("Hero Bright", 1, Secret()), S("Ally One", 1, Secret()), S("Grom Skull", 0, Secret())}
Fire("PLAYER_ENTERING_WORLD") Advance(40) Chat("YELL", "for the horde", "Grom Skull", "Player-1-H")
local bg = NS.db.runs[NS.runId] eq(#bg.players, 1, "ally") eq(bg.foes[1], gid, "opponent")
W.scores[2].guid = "Player-1-O" W.locked = false Fire("PVP_MATCH_COMPLETE", 1, 600) Advance(40) eq(bg.result, "Won", "result")
eq(NS.db.players[P("Ally One")].guid, "Player-1-O", "guid filled in") eq(#rows{text = "horde", playerId = gid}, 1, "enemy yell recovered")
W.inst = {"", "none", 0, "", 0, 0, false, 0} Fire("PLAYER_ENTERING_WORLD") Advance(5)
local first = #NS.RunsWith(gid) eq(first, 1, "shared BG")
-- duel, trade
W.units.target = {"Roland", "Ironvale", "Player-1-A", "WARRIOR", "Human", "Alliance", 24, "Knights"}
StartDuel("target") Fire("CHAT_MSG_SYSTEM", "Roland has fled from Hero in a duel") eq(rows{kinds = "d"}[1].text, "You won a duel (they fled)", "duel")
Fire("CHAT_MSG_SYSTEM", "Ann Bee has defeated Cy Dee in a duel") eq(#rows{kinds = "d"}, 1, "others' duels ignored")
W.units.npc = W.units.target W.gave = {"[Linen]"} Fire("TRADE_SHOW") Fire("TRADE_ACCEPT_UPDATE", 1, 1) W.gave = {} Fire("UI_INFO_MESSAGE", 1, "Trade complete.") eq(rows{kinds = "t"}[1].text, "Gave [Linen] x5; received 1g 23s 45c", "trade")
do -- the slot that is not traded
 local function Trade(gave, got, work, money) W.gave, W.got, W.work, W.money = gave, got, work, money Fire("TRADE_SHOW") Fire("TRADE_ACCEPT_UPDATE", 0, 1) Fire("TRADE_ACCEPT_UPDATE", 1, 1) W.gave, W.got = {}, {} Fire("TRADE_ACCEPT_UPDATE", 0, 0) Fire("UI_INFO_MESSAGE", 1, "Trade complete.") W.now = W.now + 60 W.work, W.money = nil, nil return rows{kinds = "t"}[1].text end
 eq(Trade({[7] = "[Boots]"}, {}, "Minor Stamina", 0), "They put Minor Stamina on your [Boots]", "enchanted by them") eq(Trade({}, {[7] = "[Boots]"}, "Minor Stamina", 100), "You put Minor Stamina on their [Boots]; received 1s", "enchanted by you, with a tip")
 eq(Trade({"[Linen]", [7] = "[Boots]"}, {}, "Minor Stamina", 0), "They put Minor Stamina on your [Boots]; gave [Linen] x5", "paid in cloth") eq(Trade({}, {[7] = "[Lockbox]"}, nil, 0), "Had their [Lockbox] in the slot for enchanting and unlocking", "nothing reported") eq(Trade({[7] = "[Boots]"}, {}, Secret(), 0), "Had your [Boots] in the slot for enchanting and unlocking", "hidden") eq(Trade({}, {}, nil, 0), "Gave nothing; received nothing", "empty trade")
end
-- mail
W.inbox = {{nil, nil, "Mail Er", "Hi", 0, 0, 29.9, 2, false, false, false, true, false, body = "Line one\nLine two"}, {nil, nil, "Auction House", "Sold", 5, 0, 29, nil, false, false, false, false, false}}
Fire("MAIL_INBOX_UPDATE") Advance(1) Fire("MAIL_INBOX_UPDATE") Advance(1) eq(#rows{kinds = "m"}, 1, "one mail") eq(P("Auction House"), nil, "no auction mail")
InboxFrame.openMailID = 1 OpenMailFrame:Show() Advance(86400) W.inbox[1][7] = 2.9 W.inbox[1][9] = true InboxFrame_OnClick() Advance(1)
eq(#rows{kinds = "m"}, 1, "still one mail") eq(rows{text = "line two"}[1].text, "Hi (2 items)\\nLine one\\nLine two", "mail body")
table.insert(W.inbox, 1, {nil, nil, "Mail Er", "Hi", 0, 0, 30, nil, false, false, false, true, false}) InboxFrame.openMailID = 0 Fire("MAIL_INBOX_UPDATE") Advance(1) eq(#rows{kinds = "m"}, 2, "second mail with the same subject")
SendMail("roland ironvale", "Thanks", "bye") Fire("MAIL_SEND_SUCCESS") eq(rows{kinds = "M"}[1].p, id, "sent mail finds the profile")
-- battle.net
Fire("CHAT_MSG_BN_WHISPER", "hey bn", "|Kq1|k", "", "", "", "", 0, 0, "", 0, 1, "", 7) assert(P("Bnet Friend"), "bnet")
-- a friend on another version of WoW, in another game, or on one the game hides gets no profile, in both directions
for what, project in pairs({Retail = WOW_PROJECT_MAINLINE, Classic = WOW_PROJECT_CLASSIC, Other = false, Hidden = Secret()}) do W.bnetGame = {characterName = what .. " Friend", playerGuid = "Player-9-" .. what, wowProjectID = project or nil}
 for _, e in ipairs({"CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM"}) do Fire(e, "bn elsewhere", "|Kq1|k", "", "", "", "", 0, 0, "", 0, 1, "", 7) end eq(P(what .. " Friend"), nil, "no profile: " .. what) end eq(#rows{text = "bn elsewhere"}, 0, "nor their words")
W.bnetGame = {characterName = "Bnet Friend", playerGuid = "Player-1-BN", wowProjectID = WOW_PROJECT_ID} Fire("CHAT_MSG_BN_WHISPER_INFORM", "bn back here", "|Kq1|k", "", "", "", "", 0, 0, "", 0, 1, "", 7) eq(#rows{text = "bn back here"}, 1, "here it is kept")
-- restart drops stale line numbers
W.locked = true Chat("SAY", "old", "Anna Lake", "Player-1-L") Boot(true) W.locked = false Advance(20) eq(#rows{text = "old"}, 0, "stale lines not misread") eq(#rows{kinds = "h"}, 2, "marked instead")
-- PvP
W.units.target = {"Roland", "Ironvale", "Player-1-A", "WARRIOR", "Human", "Alliance", 24, "Knights"}
eq(#rows{kinds = "kKva"}, 0, "no PvP yet") local anyHint for _, m in ipairs(W.prints) do anyHint = anyHint or m:find("damage meter") end Advance(10)
W.known = {["Player-1-V"] = {"Vic", "Tim", "Player-1-V", "MAGE", "Undead", "Horde", 22}} GetPlayerInfoByGUID = function(g) local x = W.known[g] if x then return x[4], x[4], x[5], x[5], 2, x[1], x[2], x[7] end end
local function Honor(t) Chat("COMBAT_HONOR_GAIN", t, "", "") end
Fire("PARTY_KILL", "Player-1-ME", "Player-1-V") Honor("Vic Tim dies, honorable kill Rank: Scout (Estimated Honor Points: 12)") Advance(5)
local vid, v = P("Vic Tim") eq(v.kills, 1, "my kill") eq(v.groupKills, nil, "honor line is the same kill") eq(v.level, 22, "victim level") eq(v.why, "pvp", "profile from a kill")
local k = rows{kinds = "k"}[1] eq(k.text, "Killing blow", "kill text") eq(k.l, 22, "kill level") eq(NS.db.places[k.z].sub, "Moonbrook", "kill place")
Fire("PARTY_KILL", "Player-1-ME", "Creature-0-1") Fire("PARTY_KILL", Secret(), Secret()) Fire("PARTY_KILL", "Player-1-ME", Secret()) Fire("PARTY_KILL", "Player-1-STRANGER", "Player-1-V") Fire("UNIT_DIED", Secret()) eq(#rows{kinds = "kK"}, 1, "only players, only us")
-- honor line first, then the killing blow
Advance(60) Honor("Vic Tim dies, honorable kill (9 Honor Points)") W.units.pet = {"Cat", nil, "Pet-0-1", npc = true} Fire("PARTY_KILL", "Pet-0-1", "Player-1-V") Advance(5) eq(v.kills, 2, "pet kill") eq(v.groupKills, nil, "still one kill") eq(rows{kinds = "k"}[1].text, "Killing blow by your pet", "pet text")
-- group kills
W.group, W.members = true, 2 W.units.party1 = {"Anna", "Lake", "Player-1-L", "MAGE", "Gnome", "Alliance", 19} W.units.party2 = nil W.units.partypet1 = {"Imp", nil, "Pet-0-2", npc = true} Fire("GROUP_ROSTER_UPDATE") Advance(60)
Fire("PARTY_KILL", "Player-1-L", "Player-1-V") Advance(60) eq(rows{kinds = "K"}[1].text, "Killing blow by Anna Lake", "group kill") Fire("PARTY_KILL", "Pet-0-2", "Player-1-V") Advance(60) eq(rows{kinds = "K"}[1].text, "Killing blow by Anna Lake's pet", "group pet kill")
Honor("Vic Tim dies, honorable kill (9 Honor Points)") Honor("You have been awarded 5 honor points.") Honor(Secret()) Advance(60) eq(v.groupKills, 3, "honorable kill alone")
Fire("UNIT_DIED", "Player-1-V") Honor("Vic dies, honorable kill (9 Honor Points)") Advance(60) eq(v.groupKills, 4, "first name matched to the one who died") eq(P("Vic"), nil, "no first-name profile")
-- killed by, with the damage meter off
local function E(t, guid, name, spell) return {timestamp = t, sourceGUID = guid, sourceName = name, spellName = spell, amount = 40} end
W.recap = {E(10, "Player-1-V", "Vic Tim", "Frostbolt"), E(9, "Creature-1", "Boar"), E(8, "Player-1-H2", "Second Foe"), E(7, "Player-1-V", "Vic Tim", "Fire Blast")}
Fire("PLAYER_DEAD") Advance(5) eq(v.deaths, 1, "killed by") eq(rows{kinds = "v"}[1].text, "Killing blow: Frostbolt for 40 (level 22 against 20)", "killer text") eq(select(2, P("Second Foe")).attacks, 1, "helped") eq(rows{kinds = "a"}[1].text, "Hit you before you died: Melee for 40", "helper text") eq(v.attacks, nil, "killer not also attacker")
Fire("PLAYER_DEAD") Advance(1) W.recap = {E(20, "Creature-1", "Boar")} Advance(5) eq(#rows{kinds = "v"}, 1, "late recap, killed by a boar")
Fire("PLAYER_DEAD") Advance(9) eq(#rows{kinds = "v"}, 1, "old recap not counted twice")
W.recap = {E(30, "Pet-0-9", "Wolfie"), E(29, "Player-1-V", "Vic Tim")} Fire("PLAYER_DEAD") Advance(5) eq(rows{kinds = "v"}[1].text, "Killing blow by their pet (level 22 against 20)", "pet killer")
W.recap = {E(Secret(), Secret(), Secret(), Secret())} Fire("PLAYER_DEAD") Advance(5) eq(v.deaths, 2, "secret recap")
-- attacked by, from the damage meter
local function D(name, class, mob, spell, amount, pet, creature) return {spellID = spell, totalAmount = amount, creatureName = creature or "", combatSpellDetails = {unitName = name, unitClassFilename = class, isMob = mob, isPet = pet or false}} end
eq(NS.MeterOn(), false, "meter off") SlashCmdList.PLAYERJOURNAL("meter") eq(NS.MeterOn(), true, "meter on") SlashCmdList.PLAYERJOURNAL("status")
W.fights[4] = {combatSpells = {D("Vic Tim", "MAGE", false, 1, 100), D("Vic Tim", "MAGE", false, 2, 50), D("Boar", "", true, 1, 9), D("", "", false, 1, 30), D("Anna Lake", "MAGE", false, 1, 5), D("New Ganker", "WARRIOR", false, 1, 70), D("Wolfie", "WARRIOR", false, 1, 5, true)}}
W.combat = true local t0 = W.now Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 7, 0) Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 0, 4) Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 7, 4) Advance(20) eq(v.attacks, nil, "not during combat")
W.combat = false Fire("PLAYER_REGEN_ENABLED") Advance(6) eq(v.attacks, 1, "attacked, survived") local a = rows{kinds = "a", playerId = vid}[1] eq(a.text, "Hit you for 150: Frostbolt, Fire Blast", "attack text") eq(a.t, t0, "attack time")
eq(select(2, P("New Ganker")).attacks, 1, "new attacker") eq(select(2, P("Anna Lake")).attacks, nil, "not my group") eq(P("Wolfie"), nil, "no pets") eq(P("Boar"), nil, "no mobs")
Fire("PLAYER_REGEN_ENABLED") Advance(6) eq(v.attacks, 1, "read once") Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 7, 4) Fire("PLAYER_REGEN_ENABLED") Advance(6) eq(v.attacks, 1, "late update out of combat")
-- killed in a fight: one death, no extra attack for the killer
W.fights[5] = {combatSpells = {D("Vic Tim", "MAGE", false, 1, 100), D("New Ganker", "WARRIOR", false, 1, 70)}} W.combat = true Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 7, 5) Advance(5)
W.recap = {E(40, "Player-1-V", "Vic Tim", "Frostbolt"), E(39, "Player-1-NG", "New Ganker")} Fire("PLAYER_DEAD") W.combat = false Fire("PLAYER_REGEN_ENABLED") Advance(8) eq(v.deaths, 3, "died in a fight") eq(v.attacks, 1, "killer once") eq(select(2, P("New Ganker")).attacks, 2, "other attacker") eq(select(2, P("New Ganker")).guid, "Player-1-NG", "guid learned")
-- duels are not attacks
W.fights[6] = {combatSpells = {D("Roland Ironvale", "WARRIOR", false, 1, 100)}} StartDuel("target") W.combat = true Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 7, 6) Advance(5) Fire("CHAT_MSG_SYSTEM", "Hero has defeated Roland in a duel") W.combat = false Fire("PLAYER_REGEN_ENABLED") Advance(8) eq(p.attacks, nil, "duel is no attack")
eq(NS.Interactions(v), 2 + 4 + 3 + 1, "fights count as interactions") W.units.pet, W.units.partypet1 = nil W.group, W.members = false, 0 Fire("GROUP_ROSTER_UPDATE") Advance(3)
-- UI
SlashCmdList.PLAYERJOURNAL("") Advance(1) local ui = NS.ui
SlashCmdList.PLAYERJOURNAL("roland") Advance(1) eq(ui.personId, id, "opened by name")
assert(#Entries(ui.timeline) > 8, "timeline") local sawRun for _, e in ipairs(Entries(ui.timeline)) do sawRun = sawRun or e.k == "R" end assert(sawRun, "runs on timeline")
ui.note:SetFocus() ui.note:SetText("good tank") ui.peopleList.__rows[1].__scripts.OnClick(ui.peopleList.__rows[1]) eq(NS.db.players[id].note, "good tank", "note saved to the right person")
for _, r in ipairs(ui.timeline.__rows) do r.__scripts.OnEnter(r) end
ui.personDropdown:Menu()["Whispers"]() Advance(1)
SlashCmdList.PLAYERJOURNAL("roland") Advance(1) eq(#Entries(ui.timeline), 3, "timeline filter")
ui.pages[2]:Show() ui.frame.Tabs[2].__scripts.OnClick() Advance(1) ui.search.place:Menu()["The Deadmines"]() Advance(1) assert(#Entries(ui.search.list) >= 2, "place filter") local _, z = ui.search.place:Menu()
ui.search.time:Menu()["Today"]() ui.search.category:Menu()["Party, raid and instance"]() Advance(1)
ui.frame.Tabs[3].__scripts.OnClick() Advance(1) assert(#ui.runs.list.__data >= 3, "runs listed") for _, r in ipairs(ui.runs.list.__rows) do r.__scripts.OnClick(r) Advance(1) end
SlashCmdList.PLAYERJOURNAL("vic") Advance(1) assert(ui.personFacts.__text:find("PvP: you killed them 2 times, they killed you 3 times, your group killed them 4 times, they attacked you once", 1, true), ui.personFacts.__text)
ui.personDropdown:Menu()["PvP: killed you"]() Advance(1) eq(#Entries(ui.timeline), 3, "killed-by filter") for _, r in ipairs(ui.timeline.__rows) do r.__scripts.OnEnter(r) end ui.personDropdown:Menu()["PvP: everything"]() Advance(1) eq(#Entries(ui.timeline), 10, "all PvP") ui.personDropdown:Menu()["Loot"]() Advance(1) eq(#Entries(ui.timeline), 0, "profile loot filter") ui.personDropdown:Menu()["Everything"]()
ui.frame.Tabs[2].__scripts.OnClick() ui.search.time:Menu()["Any time"]() ui.search.place:Menu()["Everywhere"]() ui.search.category:Menu()["PvP: you killed"]() Advance(1) eq(#Entries(ui.search.list), 2, "who I killed") ui.search.category:Menu()["Loot"]() Advance(1) for _, x in ipairs(Entries(ui.search.list)) do eq(x.k, "l", "search loot filter") end ui.frame.Tabs[3].__scripts.OnClick() Advance(1)
ui.runs.views.log.__scripts.OnClick() ui.runs.category:Menu()["Loot"]() Advance(1) for _, r in ipairs(ui.runs.list.__rows) do r.__scripts.OnClick(r) Advance(1) if #Entries(ui.runs.log) > 0 then for _, x in ipairs(Entries(ui.runs.log)) do eq(x.k, "l", "run loot filter") end for _, x in ipairs(ui.runs.log.__rows) do x.__scripts.OnEnter(x) end end end
SlashCmdList.PLAYERJOURNAL("status")
-- sorting: the running totals match a full recount, before and after an upgrade
local function Totals() local s = {} for i = 1, NS.db.nextPlayer - 1 do local p = NS.db.players[i] s[#s + 1] = p and table.concat({p.messages or 0, p.meetings or 0, p.shared or 0, p.groups or 0, p.kills or 0, p.groupKills or 0, p.deaths or 0, p.attacks or 0}, "/") or "-" end return table.concat(s, " ") end
local live = Totals()
for _, p in pairs(NS.db.players) do p.messages, p.meetings, p.shared, p.groups = nil, nil, nil, nil end
NS.db.schema, NS.db.settings.sort = 1, nil Boot(false) eq(Totals(), live, "upgrade recount") eq(NS.db.schema, 5, "schema") eq(NS.db.settings.sort, "recent", "default order")
eq(NS.db.players[id].messages, #rows{playerId = id, kinds = "syeEwWprigcmM"}, "messages total") eq(NS.db.players[id].meetings, #rows{playerId = id, kinds = "tdx"}, "other total")
SlashCmdList.PLAYERJOURNAL("") Advance(1) ui = NS.ui
for _, s in ipairs(NS.SORTS) do
 ui.peopleSort:Menu()[s.label]() Advance(1) eq(NS.db.settings.sort, s.id, "sort saved")
 local l = NS.ListPlayers("") eq(#ui.peopleList.__data, #l, "all listed: " .. s.id)
 if s.key then for i = 2, #l do assert((s.key(NS.db.players[l[i - 1]]) or -math.huge) >= (s.key(NS.db.players[l[i]]) or -math.huge), s.id) end end
end
local names = NS.ListPlayers("") assert(NS.db.players[names[1]].name < NS.db.players[names[#names]].name, "a to z")
ui.peopleSort:Menu()["Most interactions"]() Advance(1) eq(NS.ListPlayers("")[1], id, "most interactions first") assert(ui.peopleList.__rows[1].right.__text:find(NS.Interactions(NS.db.players[id]) .. "|r", 1, true), "count shown")
-- tags, favorites and the list filters
SlashCmdList.PLAYERJOURNAL("roland") Advance(1) ui = NS.ui ui.peopleSearch:SetText("") Advance(1)
local function Listed() local s = {} for _, d in ipairs(ui.peopleList.__data) do s[d.id] = true end return s, #ui.peopleList.__data end
local function Click(b) b.__scripts.OnClick(b) Advance(1) end
eq(NS.TagOf(id), nil, "no tag") Click(ui.banner.star) eq(NS.db.players[id].fav, true, "favorite") Click(ui.onlyButtons.fav) local s, c = Listed() eq(c, 1, "favorites only") eq(s[id], true, "the favorite")
Click(ui.banner.star) eq(select(2, Listed()), 0, "no favorites left") Click(ui.onlyButtons.fav) assert(select(2, Listed()) > 3, "filter off")
Click(ui.tagButtons.friend) eq(NS.TagOf(id), "friend", "friend by hand") eq(ui.banner.ring[1], ui.banner.ring[1]) Click(ui.tagButtons.kos) eq(NS.TagOf(id), "kos", "kos replaces friend") Click(ui.onlyButtons.kos) eq(select(2, Listed()), 1, "kos only") Click(ui.onlyButtons.friend) eq(select(2, Listed()), 0, "friends only") Click(ui.onlyButtons.friend)
Click(ui.tagButtons.kos) eq(NS.TagOf(id), nil, "tag off") eq(NS.db.players[id].tag, nil, "nothing kept")
W.friends = {{name = "Roland Ironvale", guid = "Player-1-A"}, {name = "Never Met", guid = "Player-1-NM"}} Fire("FRIENDLIST_UPDATE") Advance(3) eq(NS.TagOf(id), "friend", "friends list") eq(P("Never Met"), nil, "no profile from friends list")
SpyPerCharDB = {KOSData = {["Grom Skull"] = 1, ["Roland Ironvale"] = 1}} eq(NS.TagOf(gid), "kos", "Spy list") eq(select(2, NS.TagOf(gid)), "On Spy's Kill on Sight list", "says why") eq(NS.TagOf(id), "kos", "kos beats friend") eq(NS.SpyCount(), 2, "Spy count")
Click(ui.tagButtons.kos) eq(NS.TagOf(id), nil, "switched off by hand") eq(NS.db.players[id].tag, "none", "stays off") Click(ui.tagButtons.friend) eq(NS.TagOf(id), "friend", "by hand beats Spy") Click(ui.tagButtons.kos) eq(NS.db.players[id].tag, nil, "back to automatic") eq(SpyPerCharDB.KOSData["Roland Ironvale"], 1, "Spy untouched")
SpyPerCharDB = {KOSData = "odd"} eq(NS.TagOf(gid), nil, "odd Spy data") SpyPerCharDB = "odd" eq(NS.TagOf(gid), nil, "odd Spy data 2") SpyPerCharDB = nil W.friends = {} Fire("FRIENDLIST_UPDATE") Advance(3) eq(NS.TagOf(id), nil, "unfriended")
W.bnet = {{battleTag = "Rol#1", games = {{playerGuid = "Player-9-A", characterName = "Roland Ironvale", wowProjectID = WOW_PROJECT_MAINLINE}}}} Fire("BN_FRIEND_INFO_CHANGED", 1) Advance(3) eq(NS.TagOf(id), nil, "a friend's namesake on Retail") eq(NS.db.bnet[id], nil, "not linked")
W.bnet = {{battleTag = "Rol#1", games = {{playerGuid = "Player-9-A", characterName = "Else Where", wowProjectID = WOW_PROJECT_MAINLINE}, {playerGuid = "Player-1-A", characterName = "Roland Ironvale", wowProjectID = WOW_PROJECT_ID}, {characterName = "", playerGuid = nil}}}} Fire("BN_FRIEND_INFO_CHANGED", 1) Advance(3) eq(NS.TagOf(id), "friend", "Battle.net friend online")
W.bnet[1].games = {} Fire("BN_FRIEND_INFO_CHANGED", 1) Advance(3) eq(NS.TagOf(id), "friend", "Battle.net friend offline") W.bnet = {{battleTag = "Other#2", games = {}}} Fire("BN_FRIEND_LIST_SIZE_CHANGED") Advance(3) eq(NS.TagOf(id), nil, "removed Battle.net friend")
W.friends = {{name = Secret(), guid = Secret()}} W.bnet = {{battleTag = Secret(), games = {}}} Fire("FRIENDLIST_UPDATE") Advance(3) W.friends, W.bnet = {}, {} Fire("FRIENDLIST_UPDATE") Advance(3)
-- order, on every page, and with the limit
local function Order(list) local last, up, down = nil, true, true for _, e in ipairs(Entries(list)) do if last then up, down = up and e.t >= last, down and e.t <= last end last = e.t end return up, down end
for name, b in pairs({person = ui.personOrder, search = ui.search.order, run = ui.runs.order}) do
 if name == "search" then ui.search.category:Menu()["Everything"]() ui.frame.Tabs[2].__scripts.OnClick() elseif name == "run" then ui.frame.Tabs[3].__scripts.OnClick() Click(ui.runs.list.__rows[1]) Click(ui.runs.views.log) end Advance(1)
 local list = name == "person" and ui.timeline or name == "search" and ui.search.list or ui.runs.log
 eq(select(2, Order(list)), true, name .. " newest first") Click(b) eq(Order(list), true, name .. " oldest first") eq(NS.db.settings.oldest[name], true, name .. " saved") eq(b.text.__text, "Oldest first", "label") Click(b) end
-- headings: one per place and day, runs named as such, entries follow their own heading
SlashCmdList.PLAYERJOURNAL("roland") Advance(1) local head, sawDungeon for _, e in ipairs(ui.timeline.__data) do if e.head then head = e sawDungeon = sawDungeon or e.name == "The Deadmines" and e.rest:find("Dungeon", 1, true) else eq(date("%Y-%m-%d", e.t), head.day, "heading day") end end assert(sawDungeon, "dungeon heading") eq(ui.timeline.__data[1].head, true, "starts with a heading")
-- long messages get a taller row, short ones and links do not
NS.Log("s", id, ("long words "):rep(20)) NS.Log("s", id, "short") NS.Log("x", id, "") SlashCmdList.PLAYERJOURNAL("roland") Advance(1) local h = {} for i, e in ipairs(ui.timeline.__data) do if e.head then eq(ui.timeline.__heights[i], 25, "heading height") else h[e.text or ""] = ui.timeline.__heights[i] end end
eq(h.short, 26, "one line") eq(h[("long words "):rep(20)], 48, "three lines") eq(h[""], 26, "crossed paths") local crossed for _, r in ipairs(ui.timeline.__rows) do crossed = crossed or r.text.__text:find("You saw each other here", 1, true) end assert(crossed, "crossed paths has text")
-- a note with several lines, kept when it loses focus or you log out
eq(ui.noteBox.__h, 27, "note small") ui.note:SetFocus() eq(ui.noteBox.__h, 170, "note opens for writing") ui.note:SetText("line one\nline two\n\nline four  ") Click(ui.noteToggle) eq(ui.noteBox.__h, 27, "note closes") eq(NS.db.players[id].note, "line one\nline two\n\nline four", "lines kept") Click(ui.noteToggle) eq(ui.noteBox.__h, 170, "note opens by button")
ui.note:SetFocus() ui.note:SetText("bye") Fire("PLAYER_LOGOUT") eq(NS.db.players[id].note, "bye", "saved on logout") SlashCmdList.PLAYERJOURNAL("grom") Advance(1) eq(ui.noteBox.__h, 27, "closed for the next person") eq(ui.note.__text, "", "other note")
-- details that arrive late
Chat("YELL", "hi", "Late Comer", "Player-1-LC") local lid, late = P("Late Comer") eq(late.class, nil, "nothing yet") SlashCmdList.PLAYERJOURNAL("late") Advance(1) eq(ui.banner.who.__text:find("Level and class not known yet", 1, true) ~= nil, true, "says so")
W.known = {["Player-1-LC"] = {"Late", "Comer", "Player-1-LC", "WARRIOR", "Orc", "Horde", 31}} Advance(31) SlashCmdList.PLAYERJOURNAL("late") Advance(1) eq(late.class, "WARRIOR", "class later") eq(late.faction, "Horde", "faction from race") eq(late.level, 31, "level later")
Chat("YELL", "hi", "Soon Known", "Player-1-SK") W.known["Player-1-SK"] = {"Soon", "Known", "Player-1-SK", "MAGE", "Gnome", "Alliance", 12} Advance(4) eq(select(2, P("Soon Known")).class, "MAGE", "asked again on its own")
-- without the newer artwork the window still opens
W.atlas = false NS.Look.ART.fav.atlas, NS.Look.ART.Alliance.atlas = nil, nil SlashCmdList.PLAYERJOURNAL("roland") Advance(1) eq(ui.banner.crest.__atlas, "Interface\\Timer\\Alliance-Logo", "fallback crest") W.atlas = true NS.Look.ART.Alliance.atlas = nil
ui.peopleSearch:SetText("") Advance(1)
-- hover info
NS.db.bnet = {}
local function Hover(guid) GameTooltip:SetOwner() GameTooltip.lines = {"Name", "Alliance"} W.tooltip(GameTooltip, {guid = guid}) local out = {} for i = 3, #GameTooltip.lines do out[#out + 1] = GameTooltip.lines[i] end return table.concat(out, "\n") end
W.units.mouseover = {"Roland", "Ironvale", "Player-1-A", "WARRIOR", "Human", "Alliance", 24} NS.db.players[id].note = "Great tank.\n\nBrings" .. (" ünïcode"):rep(30) NS.db.players[id].fav = true NS.db.players[id].tag = "friend" Advance(2)
NS.db.settings.roomyHover = false -- the rows of the compact layout; tests22 has the other
local tip = Hover("Player-1-A") assert(tip:find("Friend", 1, true) and tip:find("Favorite", 1, true) and tip:find("Together: 2 dungeons, 1 group", 1, true), tip) assert(tip:find('"Great tank. Brings', 1, true) and tip:find('..."', 1, true), "note on one line, cut") assert(not tip:find("[\195]%.") , "no half characters")
eq(Hover("Player-1-STRANGER"), "", "strangers unchanged") eq(Hover("Creature-0-1"), "", "no NPCs") eq(Hover(Secret()), "", "hidden id") eq(Hover(nil), "", "no id") NS.db.settings.hover = false eq(Hover("Player-1-A"), "", "hover off") NS.db.settings.hover = true
GameTooltip.lines = {} W.tooltip({AddLine = error}, {guid = "Player-1-A"}) eq(#GameTooltip.lines, 0, "other tooltips unchanged")
NS.db.players[id].tag, NS.db.players[id].fav, NS.db.players[id].note = nil, nil, nil Advance(2) do local t = Hover("Player-1-A") assert(not t:find("In your journal", 1, true) and select(2, t:gsub("flag.tga", "")) == 1, t)
 local g, L, F = GameTooltip, GameTooltip.lines, GameTooltip.fonts local title for _, k in ipairs(g.__kids) do if k.__kind == "FontString" and k.__text:find("Player Journal", 1, true) then title = k end end
 local function Rows() local out = {} for i = 1, #L do out[i] = g:GetLeftLine(i):GetFontObject().size end return table.concat(out, ",") end
 eq(title:IsShown(), true, "title") eq(#L, 8, "space, title, three lines, space") eq(Rows(), "12,12,5,12,12,12,12,10", "low rows above and below") eq(title.__points.CENTER[2].__points.TOP[2], F[4], "title on its row")
 g.__scripts.OnTooltipCleared() eq(title:IsShown(), false, "gone with the tooltip") eq(Rows(), "12,12,12,12,12,12,12,12", "rows as they were")
 W.addons = {TipTac = true} Hover("Player-1-A") L = g.lines eq(Rows(), "12,12,12,12,12,12,10", "TipTac leaves room above") W.addons = nil Hover("Player-1-A") g:SetOwner() g.lines = {"Name", " "} W.tooltip(g, {guid = "Player-1-A"}) L = g.lines eq(Rows(), "12,12,12,12,12,12,10", "an empty row is room enough") end
-- last seen is about the visit before this one
-- A fight: the game hides text in the rows our title hangs on. It must not end our part for good.
do local g = GameTooltip Hover("Player-1-A") for n = 1, #g.lines do g.lines[n] = Secret() g:GetLeftLine(n) end
 for _, rows in ipairs{{"Name", "Alliance"}, {Secret(), Secret()}, {"Name"}} do g:SetOwner() g.lines = rows local before = #rows W.tooltip(g, {guid = "Player-1-A"}) assert(#g.lines > before + 2, "our part after a fight") end end
local lp = NS.db.players[id] NS.Touch(id) Advance(8000) NS.Touch(id) Advance(60) NS.Touch(id) assert(Hover("Player-1-A"):find("clock.tga:14|t |cffffffff2 hours ago|r", 1, true), Hover("Player-1-A")) lp.prev = nil Advance(2) assert(Hover("Player-1-A"):find("flag.tga", 1, true) and not Hover("Player-1-A"):find("clock.tga", 1, true), "first visit") W.units.mouseover = nil
-- group warning
local function Group(...) local n = 0 for i = 1, 4 do W.units["party" .. i] = nil end for i, u in ipairs({...}) do W.units["party" .. i] = u n = i end W.group, W.members = n > 0, n > 0 and n + 1 or 0 Fire("GROUP_ROSTER_UPDATE") Advance(2) end
local RO, BA, GO = {"Roland", "Ironvale", "Player-1-A", "WARRIOR", "Human", "Alliance", 24}, {"Bad", "Apple", "Player-1-BA", "MAGE", "Human", "Alliance", 20, "Rotten"}, {"Good", "Egg", "Player-1-GE", "MAGE", "Human", "Alliance", 20}
Group(RO, BA, GO) eq(NS.warning, nil, "nobody marked") local bad = P("Bad Apple") NS.ToggleTag(bad, "avoid") Fire("GROUP_ROSTER_UPDATE") Advance(2) eq(NS.warning, nil, "no warning about someone just marked") Group() W.alarms, W.prints = 0, {}
NS.db.players[bad].note = "Took the hammer" Group(RO, BA) local w = NS.warning eq(w:IsShown(), true, "warns") eq(W.alarms, 1, "one sound") assert(w.title.__text:find("Someone you avoid", 1, true) and w.name.__text:find("Bad Apple", 1, true) and w.text.__text:find("Took the hammer", 1, true), "says who and why") local all, before = NS.Together(bad), NS.Together(bad, true) eq(tonumber(all:match("(%d+) group")) - tonumber((before or "0 group"):match("(%d+) group")), 1, "the group just joined is not history") assert(W.prints[1]:find("|Haddon:PlayerJournal:" .. bad .. "|h", 1, true), "chat line")
Click(w.ok) eq(w:IsShown(), false, "closed") Group(RO, BA, GO) eq(w:IsShown(), false, "once per group") eq(W.alarms, 1, "no second sound") Boot(false) eq(NS.warning, nil, "not again after a reload")
Group(RO, GO) Group(RO, BA) w = NS.warning eq(w:IsShown(), true, "again when they come back") Group(RO) eq(w:IsShown(), false, "goes away when they leave") Group()
NS.ToggleTag(id, "kos") Group(RO, BA) eq(w:IsShown(), true, "two at once") local t1 = w.name.__text assert(w.ok.text.__text:find("Next (1 more)", 1, true), w.ok.text.__text) Click(w.ok) assert(w:IsShown() and w.name.__text ~= t1, "the second") eq(w.ok.text.__text, "OK", "last one") Click(w.open) eq(w:IsShown(), false, "done") eq(NS.db.players[NS.ui.personId].name, w.name.__text:match("|c%x%x%x%x%x%x%x%x(.-)|r"), "opens that profile")
Group() NS.db.settings.warnSound = false W.alarms = 0 Group(BA) eq(W.alarms, 0, "sound off") eq(w:IsShown(), true, "still warns") Group() NS.db.settings.warn = false Group(BA) eq(w:IsShown(), false, "warning off") NS.db.settings.warn, NS.db.settings.warnSound = true, true Group()
Group(BA) W.units.party1 = {Secret(), Secret(), Secret(), Secret(), Secret(), Secret(), Secret(), Secret()} Fire("GROUP_ROSTER_UPDATE") Advance(2) eq(w:IsShown(), true, "a name the game hides for a moment changes nothing") Group()
W.link("addon:PlayerJournal:" .. bad) eq(NS.ui.personId, bad, "chat link opens the profile") W.link("addon:Other:1") W.link("item:1") eq(NS.ui.banner.ring[1]:IsShown(), true, "avoid has its own ring")
ui = NS.ui NS.ToggleTag(id, "kos") ui.peopleSearch:SetText("") Click(ui.onlyButtons.avoid) eq(#ui.peopleList.__data, 1, "avoid filter") Click(ui.onlyButtons.avoid) Click(ui.tagButtons.avoid) eq(NS.TagOf(bad), nil, "avoid off by button")
-- delete
NS.ReplaceRow("nope", "x") SlashCmdList.PLAYERJOURNAL("roland") StaticPopup_Show("PLAYERJOURNAL_DELETE", "", nil, id) eq(NS.db.players[id], nil, "deleted") eq(#rows{text = "psst"}, 0, "messages deleted")
for _, x in pairs(NS.db.runs) do for _, v in ipairs(x.players) do assert(v ~= id, "still in run") end end
-- chunk boundary + every query agrees with a plain scan
for i = 1, 1700 do NS.Log("s", gid, "filler " .. i) W.now = W.now + 60 end
eq(#NS.db.chunks >= 3, true, "sealed") eq(#rows{text = "filler 7", limit = 5000}, 111 + 700 - 0 - 700 + 0, "count across chunks")
local ord = rows{text = "filler", limit = 100} eq(#ord, 100, "limit") eq(ord[1].text, "filler 1700", "newest first")
local old, more NS.Search({text = "filler", limit = 100, oldest = true}, "t", function(x, m) old, more = x, m end) Advance(1) eq(#old, 100, "oldest limit") eq(old[1].text, "filler 1", "oldest first") eq(old[100].text, "filler 100", "oldest hundred") eq(more, true, "more to see") NS.Search({text = "filler", limit = 5000, oldest = true}, "t", function(x, m) old, more = x, m end) Advance(1) eq(#old, 1700, "all, oldest first") eq(more, false, "nothing more")
eq(NS.CountEntries(), #rows{limit = 1e6}, "count entries")
do local v = NS.ui.frame.TitleContainer.__kids[1] eq(v.__text, "v" .. NS.VERSION, "version in the title bar") eq(v:IsShown(), true, "visible") end
print(n .. " checks passed")
