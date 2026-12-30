-- Gankers, the shortcut, labels, "met before" lines and the after-run recap.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local function has(s, t, what) n = n + 1 if not (s or ""):find(t, 1, true) then error(("FAIL %s: %q not in %q"):format(what, t, tostring(s)), 2) end end
local function rows(q) local r NS.Search(q, "t", function(x) r = x end) Advance(1) return r end
local function P(name) local id = NS.FindPlayer(name) return id, id and NS.db.players[id] end
local function Click(b, k) b.__scripts.OnClick(b, k) Advance(1) end
local OH = {SendMail, StartDuel, InboxFrame_OnClick}
local function Boot(login) SendMail, StartDuel, InboxFrame_OnClick = OH[1], OH[2], OH[3] W.timers = {} W.events = {} Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", login, not login) Advance(5) end
local function Unit(first, sur, level, side, class) return {first, sur, "Player-1-" .. first, class or "ROGUE", side == "Horde" and "Orc" or "Human", side or "Alliance", level} end
RAID_CLASS_COLORS.ROGUE = {colorStr = "fffff468"} LOCALIZED_CLASS_NAMES_MALE.ROGUE = "Rogue"
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 26}
Boot(true)
local function E(t, guid, name, spell) return {timestamp = t, sourceGUID = guid, sourceName = name, spellName = spell, amount = 512} end
local stamp = 0
local function DieTo(first, sur, spell) stamp = stamp + 1 W.recap = {E(stamp, "Player-1-" .. first, first .. " " .. sur, spell or "Ambush")} Fire("PLAYER_DEAD") Advance(3) end
local function Sees(u) W.units.nameplate1 = u Fire("NAME_PLATE_UNIT_ADDED", "nameplate1") W.units.nameplate1 = nil end

-- killed by someone far above, not targeted before
Sees(Unit("Vexa", "Grave", 34, "Horde")) eq(P("Vexa Grave"), nil, "a passer-by gets no profile")
DieTo("Vexa", "Grave") local vid, vexa = P("Vexa Grave") eq(vexa.ganker, true, "ganker") eq(vexa.ganks, 1, "one kill") eq(vexa.level, 34, "level from the name plate") eq(NS.HasMark(vid, "ganker"), true, "mark")
eq(rows{kinds = "v"}[1].text, "Killing blow: Ambush for 512 (level 34 against 26)", "levels saved") eq(NS.GankText(vexa), "1 kill, 8 levels above the player who died", "one kill text")
-- exactly six counts, five does not, unknown does not, the tag stays free
Sees(Unit("Sixer", "Up", 32, "Horde")) DieTo("Sixer", "Up") eq(select(2, P("Sixer Up")).ganker, true, "six levels") Sees(Unit("Fiver", "Up", 31, "Horde")) DieTo("Fiver", "Up") eq(select(2, P("Fiver Up")).ganker, nil, "five levels")
DieTo("Nolevel", "Man") local _, nl = P("Nolevel Man") eq(nl.ganker, nil, "level never seen") eq(nl.deaths, 1, "still saved") eq(rows{kinds = "v", player = "nolevel"}[1].text, "Killing blow: Ambush for 512", "no levels")
eq(NS.TagOf(vid), nil, "no tag") NS.ToggleTag(vid, "kos") eq(NS.TagOf(vid), "kos", "both") eq(vexa.ganker, true, "both 2") NS.ToggleTag(vid, "kos")
-- ?? counts, and shows as such
Sees(Unit("Morg", "Bane", -1, "Horde")) DieTo("Morg", "Bane") local mid, morg = P("Morg Bane") eq(morg.ganker, true, "??") eq(morg.level, nil, "no number") has(NS.WhoText(morg), "Level ??", "shown") eq(NS.GankText(morg), "1 kill, too high for the game to show a level", "?? text") has(rows{kinds = "v", playerId = mid}[1].text, "(level ?? against 26)", "?? row")
Sees(Unit("Morg", "Bane", 40, "Horde")) eq(morg.level, 40, "a known player's level from a name plate") eq(morg.high, nil, "seen after all") DieTo("Morg", "Bane") eq(NS.GankText(morg), "2 kills, 14 or more levels above the player who died", "mixed")
-- taken off by hand, back with the next kill
NS.ClearGanker(vid) eq(NS.HasMark(vid, "ganker"), false, "off") eq(NS.GankText(vexa), nil, "no line") Boot(false) vid, vexa = P("Vexa Grave") eq(vexa.ganker, nil, "stays off") eq(vexa.ganks, 1, "count kept")
Sees(Unit("Vexa", "Grave", 37, "Horde")) DieTo("Vexa", "Grave") eq(vexa.ganker, true, "again") eq(NS.GankText(vexa), "2 kills, 8 to 11 levels above the player who died", "range")
-- being hit is not enough, nor is a duel
W.fights[1] = {combatSpells = {{spellID = 1, totalAmount = 9, creatureName = "", combatSpellDetails = {unitName = "Hitter Only", unitClassFilename = "MAGE", isMob = false, isPet = false}}}}
Sees(Unit("Hitter", "Only", 60, "Horde")) W.cvar = true W.combat = true Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 7, 1) W.combat = false Fire("PLAYER_REGEN_ENABLED") Advance(8) local _, hit = P("Hitter Only") eq(hit.attacks, 1, "attacked") eq(hit.ganker, nil, "only hit you")
W.units.target = Unit("Duel", "Ist", 50) StartDuel("target") DieTo("Duel", "Ist") local _, du = P("Duel Ist") eq(du.deaths, 1, "duel to the death saved") eq(du.ganker, nil, "no ganker for a duel") W.units.target = nil

-- a group member dies, read after the fight
local anna = Unit("Anna", "Lake", 23, nil, "PRIEST") W.units.party1 = anna W.group, W.members = true, 2 Fire("GROUP_ROSTER_UPDATE") Advance(2) W.prints = {}
local function MemberDies(session, recap, events, list) W.combat = true Fire("UNIT_DIED", "Player-1-Anna") Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 9, session) W.recaps[recap] = events W.deaths[session] = list or {{sourceGUID = "Player-1-Anna", name = "Anna Lake", deathRecapID = recap, isLocalPlayer = false}} Advance(20) end
local function FightEnds() W.combat = false Fire("PLAYER_REGEN_ENABLED") Advance(8) end
local died = W.now MemberDies(5, 71, {E(900, "Player-1-Vexa", "Vexa Grave", "Eviscerate"), E(899, "Creature-0-1", "Boar")}) eq(vexa.groupDeaths, nil, "not during combat") FightEnds() eq(vexa.groupDeaths, 1, "killed a group member")
local r = rows{kinds = "V"}[1] eq(r.text, "Anna Lake, with Eviscerate for 512 (level 37 against 23)", "row") eq(r.t, died, "time of the death") eq(r.p, vid, "filed under the killer") eq(vexa.ganks, 3, "counts") eq(NS.GankText(vexa), "3 kills, 8 to 14 levels above the player who died", "range with the group") has(NS.PvPText(vexa), "they killed you 2 times, they killed your group 1 time", "PvP line")
FightEnds() Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 9, 5) FightEnds() eq(vexa.groupDeaths, 1, "once") Boot(false) vid, vexa = P("Vexa Grave") Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 9, 5) FightEnds() eq(vexa.groupDeaths, 1, "not again after a reload")
eq(NS.db.stats.groupRead, 1, "status count") W.prints = {} SlashCmdList.PLAYERJOURNAL("status") has(table.concat(W.prints, "\n"), "read for 1 of 1 deaths", "status")
-- to a monster: read, nothing saved. Hidden or missing: counted as missed.
MemberDies(6, 72, {E(950, "Creature-0-1", "Boar")}) FightEnds() eq(NS.db.stats.groupRead, 2, "a monster's kill was readable") eq(#rows{kinds = "V"}, 1, "nothing filed")
MemberDies(7, 73, {E(960, Secret(), Secret(), Secret())}) FightEnds() Advance(60) eq(NS.db.stats.groupMissed, 1, "hidden") MemberDies(8, 0, nil, {}) FightEnds() Advance(60) eq(NS.db.stats.groupMissed, 2, "not listed") W.deaths[9] = nil
MemberDies(10, 74, {E(970, "Pet-0-1", "Wolfie"), E(969, "Player-1-Vexa", "Vexa Grave")}) FightEnds() has(rows{kinds = "V"}[1].text, "Anna Lake, by their pet", "pet") MemberDies(11, 75, {E(980, "Player-1-Traitor", "Traitor Joe", "Smite")}) W.known = {["Player-1-Traitor"] = {"Traitor", "Joe", "Player-1-Traitor", "PRIEST", "Human", "Alliance", 60}} FightEnds() eq(select(2, P("Traitor Joe")).ganker, nil, "own side is a duel")
W.cvar = false MemberDies(12, 76, nil, {}) W.combat = false Fire("PLAYER_REGEN_ENABLED") Advance(60) eq(NS.db.stats.groupMissed, 3, "meter off") W.cvar = true

-- shortcut
W.units.target = Unit("Shorty", "Cut", 20) PlayerJournal_OpenTarget() Advance(1) local ui = NS.ui eq(NS.db.players[ui.personId].name, "Shorty Cut", "opens and creates") PlayerJournal_OpenTarget() eq(ui.frame:IsShown(), false, "again closes")
W.units.target = {"Boar", nil, "Creature-1", npc = true} PlayerJournal_OpenTarget() Advance(1) eq(ui.frame:IsShown(), true, "a monster opens the list") PlayerJournal_OpenTarget() eq(ui.frame:IsShown(), false, "and closes")
W.units.mouseover = Unit("Vexa", "Grave", 37, "Horde") SlashCmdList.PLAYERJOURNAL("target") Advance(1) eq(ui.personId, vid, "mouseover") W.units.target = Unit("Shorty", "Cut", 20) SlashCmdList.PLAYERJOURNAL("target") Advance(1) eq(NS.db.players[ui.personId].name, "Shorty Cut", "another target switches") W.units.target, W.units.mouseover = nil, nil
W.units.target = W.units.player ui.frame:Hide() PlayerJournal_OpenTarget() Advance(1) eq(ui.frame:IsShown(), true, "yourself opens the list") W.units.target = nil

-- the profile of a ganker
NS.OpenPerson(vid) Advance(1) eq(ui.banner.ganker:IsShown(), true, "pill") has(ui.personFacts.__text, "Ganker: 4 kills", "line") Click(ui.tagButtons.kos) eq(ui.banner.tag:IsShown(), true, "two pills") eq(ui.banner.tag.__points.LEFT[2], ui.banner.ganker, "side by side") Click(ui.tagButtons.kos)
Click(ui.onlyButtons.ganker) for _, d in ipairs(ui.peopleList.__data) do eq(NS.HasMark(d.id, "ganker"), true, "ganker filter") end Click(ui.banner.ganker.x) eq(vexa.ganker, nil, "x takes it off") Click(ui.onlyButtons.ganker) eq(ui.banner.ganker:IsShown(), false, "pill gone")
local seen for _, row in ipairs(ui.timeline.__rows) do seen = seen or row.text.__text:find("|cffd9a0fflevel 37 against 26|r", 1, true) end eq(seen ~= nil, true, "levels in color")
for _, s in ipairs(NS.SORTS) do NS.db.settings.sort = s.id NS.ListPlayers("") end NS.db.settings.sort = "recent"
local function Hover(guid) GameTooltip:SetOwner() GameTooltip.lines = {"Name"} Advance(2) W.tooltip(GameTooltip, {guid = guid}) return table.concat(GameTooltip.lines, "\n") end has(Hover("Player-1-Morg"), "Ganker", "hover")

-- labels
eq(table.concat(NS.db.labels, ","), "crafter,good healer,good tank,ninja looter", "starters") local aid, an = P("Anna Lake") NS.OpenPerson(aid) Advance(1)
Click(ui.labelRow.add) local card = NS.card eq(card:IsShown(), true, "card") eq(#card.list.__data, 4, "four labels") eq(card.marks.fav:IsShown(), false, "labels only")
local function Row(name) for _, x in ipairs(card.list.__rows) do if x.data.name == name then return x end end end
Click(Row("good healer")) eq(NS.LabelsOf(aid)[1], "good healer", "ticked") eq(Row("good healer").check:IsShown(), true, "check") eq(ui.labelRow.pills[1]:IsShown(), true, "pill") card.new:SetText("  brings |cffoo  food ") Click(card.add) eq(NS.LabelsOf(aid)[1], "brings cffoo food", "new label, cleaned") eq(#NS.db.labels, 5, "in the list") card.new:SetText("CRAFTER") Click(card.add) eq(an.labels.crafter, true, "no double in other capitals") eq(#NS.db.labels, 5, "same list") card.new:SetText("   ") Click(card.add) eq(#NS.db.labels, 5, "empty")
Click(ui.labelRow.pills[1].x) eq(an.labels["brings cffoo food"], nil, "x on a pill")
Click(Row("crafter"), "RightButton") W.typed = "smith" W.context.Rename() eq(an.labels.smith, true, "renamed") eq(an.labels.crafter, nil, "old name gone") NS.SetLabel(vid, "good tank", true) Click(Row("good tank"), "RightButton") W.typed = "Good Healer" W.context.Rename() eq(NS.LabelsOf(vid)[1], "good healer", "joined") eq(#NS.db.labels, 4, "one less")
ui.peopleLabel:Menu()["good healer"]() Advance(1) eq(#ui.peopleList.__data, 2, "label filter") has(ui.peopleCount.__text, "2 people with this label", "count") Click(Row("good healer"), "RightButton") W.typed = "healer" W.context.Rename() Advance(1) eq(#ui.peopleList.__data, 2, "filter follows a rename") Click(Row("healer"), "RightButton") W.context.Delete() Advance(1) eq(vexa.labels, nil, "deleted from everyone") eq(#ui.peopleList.__data > 2, true, "filter dropped")
has(Hover("Player-1-Anna"), "smith", "labels on hover") eq(NS.ListPlayers("smith")[1], aid, "found by label") Boot(false) eq(#NS.db.labels, 3, "deleted ones stay deleted") aid, an = P("Anna Lake") eq(an.labels.smith, true, "kept") NS.OpenPerson(aid) Advance(1) ui = NS.ui
Click(ui.labelRow.add) card = NS.card W.over = {[ui.frame] = true, [card] = true} Fire("GLOBAL_MOUSE_DOWN") eq(card:IsShown(), true, "click inside") W.over[card] = nil W.menu = {} Fire("GLOBAL_MOUSE_DOWN") eq(card:IsShown(), true, "click in its menu") W.menu = nil Fire("GLOBAL_MOUSE_DOWN") eq(card:IsShown(), false, "click elsewhere") W.over = nil
for i = 1, 12 do NS.SetLabel(aid, NS.AddLabel("label number " .. i), true) end NS.PersonChanged() has(ui.labelRow.add.text.__text, "more", "too many for the row") for i = 1, 12 do NS.ChangeLabel("label number " .. i) end NS.PersonChanged() eq(ui.labelRow.add.text.__text, "+ Add label", "fits")

-- met before
local function Leave() W.group, W.members, W.raid = false, 0, false for i = 1, 40 do W.units["party" .. i], W.units["raid" .. i] = nil end Fire("GROUP_ROSTER_UPDATE") Advance(3) end
local function Join(...) local u = {...} for i, x in ipairs(u) do W.units[(W.raid and "raid" or "party") .. i] = x end W.group, W.members = true, #u + (W.raid and 0 or 1) W.prints = {} Fire("GROUP_ROSTER_UPDATE") Advance(3) return table.concat(W.prints, "\n") end
local function Enter(name, kind, id) W.inst = {name, kind, 1, "Normal", 5, 0, false, id} Fire("PLAYER_ENTERING_WORLD", false, false) Advance(3) end
local function Out() W.inst = {"Elwynn Forest", "none", 0, "", 0, 0, false, 0} Fire("PLAYER_ENTERING_WORLD", false, false) Advance(6) end
Leave() local os = Unit("Osric", "Fen", 22, nil, "MAGE") W.units.target = os Chat("SAY", "hi", "Osric Fen", "Player-1-Osric") W.units.target = nil Advance(7200) eq(Join(os), "", "only heard in /say") Enter("The Deadmines", "party", 36) Advance(3100) Out() local box = NS.recap eq(box:IsShown(), true, "recap box") has(box.title.__text, "The Deadmines", "names the run") has(box.title.__text, "52 min, 1 other", "says how long") Leave()
Advance(6 * 86400) local oid, osr = P("Osric Fen") osr.note = "Good mage" local s = Join(os) has(s, "You ran The Deadmines with |Haddon:PlayerJournal:" .. oid .. "|h[", "met before") has(s, "6 days ago. |cffffe9a8\"Good mage\"|r", "when and note") eq(Join(os), "", "once") Boot(false) eq(Join(os), "", "not after a reload") Leave() eq(Join(os), "", "back within the half hour") Leave()
Advance(20 * 86400) NS.db.settings.notices = false eq(Join(os), "", "switched off") NS.db.settings.notices = true Leave() Advance(4000) has(Join(os), "You were in a group with", "last time was only a group") Leave() Advance(4000)
NS.ToggleTag(oid, "avoid") s = Join(os) has(s, "is in your group", "warning") eq(#W.prints, 1, "and no second line") Click(NS.warning.ok) Leave() Advance(4000)
W.prints = {} Chat("WHISPER", "hey", "Osric Fen", "Player-1-Osric") Advance(1) s = table.concat(W.prints, "\n") has(s, "You were in a group with", "whisper") has(s, "Avoid", "tag in the line") W.prints = {} Chat("WHISPER", "u there", "Osric Fen", "Player-1-Osric") Advance(1) eq(#W.prints, 0, "once per conversation") Chat("WHISPER", "hi", "New Whisperer", "Player-1-NW") Advance(1) eq(#W.prints, 0, "new people are not known")
Advance(3 * 86400) W.prints = {} Chat("WHISPER", "hi again", "New Whisperer", "Player-1-NW") Advance(1) has(W.prints[1], "You were last in touch with", "whispered before") has(W.prints[1], "3 days ago", "when") NS.ToggleTag(oid, "avoid")
-- a raid gets one line
local raid = {W.units.player, os, anna, Unit("Stran", "Ger", 30), Unit("Oth", "Er", 30)} W.raid = true eq(Join(unpack(raid)), "", "waits for the raid to fill") Advance(10) eq(#W.prints, 1, "one line") has(W.prints[1], "You've met 2 of these players before", "counted") raid[6] = Unit("New", "Whisperer", 5) raid[6][3] = "Player-1-NW" Join(unpack(raid)) Advance(12) eq(#W.prints, 0, "no second line")
W.link("addon:PlayerJournal:met") Advance(1) ui = NS.ui eq(#ui.peopleList.__data, 2, "shows them") eq(ui.peopleAll:IsShown(), true, "show all") Click(ui.peopleAll) eq(#ui.peopleList.__data > 2, true, "all again") Leave() eq(NS.char.crowd, nil, "forgotten")

-- recap: who was there
ui.frame:Hide() Join(os, anna) Enter("Wailing Caverns", "party", 43) Advance(1500) W.dead = true Out() Advance(30) eq(NS.recap == nil or not NS.recap:IsShown(), true, "not while running back") W.dead = false Enter("Wailing Caverns", "party", 43) Advance(20) eq(NS.recap == nil, true, "back inside, no box") Fire("ENCOUNTER_END", 1, "Lord Cobrahn", 1, 5, 1) Out() box = NS.recap eq(box:IsShown(), true, "at the end") Click(box.open) eq(box:IsShown(), false, "box closes") ui = NS.ui
local who = ui.runs.who eq(ui.tab, 3, "runs page") eq(ui.runs.view, "who", "who was there") eq(#who.all.__data, 2, "both") local one = who.all.__rows[1] has(one.times.__text, "Together: ", "times") Click(one.marks.friend) eq(NS.TagOf(one.data.id), "friend", "tag from the row") Click(one.marks.fav) eq(NS.db.players[one.data.id].fav, true, "favorite from the row")
one.note.EditBox:SetFocus() one.note.EditBox:SetText("wrote this\nhere") Click(ui.runs.views.log) eq(NS.db.players[one.data.id].note, "wrote this\nhere", "note filed when you leave the page") Click(ui.runs.views.who) one = who.all.__rows[1] eq(one.note.EditBox.__text, "wrote this\nhere", "lines kept") one.note.EditBox:SetFocus() one.note.EditBox:SetText("next") ui.frame.Tabs[1].__scripts.OnClick() Advance(1) eq(NS.db.players[one.data.id].note, "next", "note filed on another tab")
NS.OpenPerson(one.data.id) eq(ui.note.__text, "next", "and shown there") ui.frame.Tabs[3].__scripts.OnClick() one = who.all.__rows[1] one.note.EditBox:SetFocus() one.note.EditBox:SetText("third") ui.frame.Tabs[1].__scripts.OnClick() eq(ui.note.__text, "third", "profile follows") ui.note:SetFocus() ui.note:ClearFocus() eq(NS.db.players[one.data.id].note, "third", "and does not put the old one back")
ui.frame.Tabs[3].__scripts.OnClick() Click(who.all.__rows[1].labels.add) eq(NS.card:IsShown(), true, "labels from the row") Click(NS.card.list.__rows[1]) eq(#NS.LabelsOf(NS.card.id), 1, "set") ui.frame:Hide() eq(NS.card:IsShown(), false, "closes with the window")
eq((NS.TimesTogether(P("Osric Fen"))), 8, "group and dungeon count once") Leave()
Join(os) Enter("Ragefire Chasm", "party", 389) Advance(1000) NS.recap:Hide() Out() eq(NS.recap:IsShown(), true, "shown") Advance(61) eq(NS.recap:IsShown(), false, "gone after a minute") Enter("Ragefire Chasm", "party", 389) Advance(10) Out() eq(#NS.ListRuns({dungeon = true}), 3, "same run") eq(NS.recap:IsShown(), true, "offered again at the end") Leave() NS.recap:Hide()
Enter("The Stockade", "party", 34) Advance(1000) Out() eq(NS.recap:IsShown(), false, "alone") NS.db.settings.recap = false Join(os) Enter("The Stockade", "party", 34) Advance(1000) Out() eq(NS.recap:IsShown(), false, "switched off") NS.db.settings.recap = true Leave()
-- battleground: at the final score, once
for i, x in ipairs{{"Osric Fen", 1}, {"Anna Lake", 1}, {"Vexa Grave", 0}, {"Fresh Foe", 0}} do W.scores[i] = {name = x[1], guid = x[1] == "Fresh Foe" and "Player-1-FF" or "Player-1-" .. x[1]:match("%a+"), faction = x[2], classToken = "MAGE", raceName = x[2] == 0 and "Orc" or "Human"} end
Enter("Warsong Gulch", "pvp", 489) Advance(700) Fire("PVP_MATCH_COMPLETE", 1, 60) Advance(4) eq(NS.recap:IsShown(), true, "at the end of the match") has(NS.recap.title.__text, "Warsong Gulch (Won)", "result") Fire("ZONE_CHANGED_NEW_AREA") Advance(3) eq(NS.recap:IsShown(), true, "stays") NS.recap:Hide() Out() eq(NS.recap:IsShown(), false, "not again on leaving")
NS.OpenRun(NS.recap.runId) Advance(1) eq(#who.mine.list.__data, 2, "your team") eq(#who.foes.list.__data, 2, "enemies") local foe for _, x in ipairs(who.foes.list.__rows) do if x.data.id == vid or NS.db.players[x.data.id].name == "Vexa Grave" then foe = x else has(x.sub.__text, "new", "new") end end has(foe.sub.__text, "killed you 2", "history") Click(foe.more) eq(NS.card.marks.kos:IsShown(), true, "full card") Click(NS.card.marks.kos) eq(NS.TagOf(foe.data.id), "kos", "tag from the card") NS.card.note.EditBox:SetFocus() NS.card.note.EditBox:SetText("graveyard") Click(foe.more) eq(NS.card:IsShown(), false, "closes") eq(NS.db.players[foe.data.id].note, "graveyard", "note from the card") Click(foe.fav) eq(NS.db.players[foe.data.id].fav, true, "fav from the row")
-- upgrade: last contact is worked out from the old log
local talk = {} for id, p in pairs(NS.db.players) do talk[id] = p.talk or 0 p.talk = nil end NS.db.schema = 2 Boot(false) for id, p in pairs(NS.db.players) do eq(p.talk or 0, talk[id], "last contact") end eq(NS.db.schema, 4, "schema")
print(n .. " checks passed (new features)")
