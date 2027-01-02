-- A journal like the mock-up's, for the pictures.
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 24}
RAID_CLASS_COLORS.PRIEST = {colorStr = "ffffffff"} RAID_CLASS_COLORS.ROGUE = {colorStr = "fffff468"} RAID_CLASS_COLORS.HUNTER = {colorStr = "ffaad372"}
LOCALIZED_CLASS_NAMES_MALE.PRIEST = "Priest" LOCALIZED_CLASS_NAMES_MALE.ROGUE = "Rogue" LOCALIZED_CLASS_NAMES_MALE.HUNTER = "Hunter"
Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false) Advance(5)
local P = {
 {"Roland", "Ironvale", "Player-1-A", "WARRIOR", "Human", "Alliance", 23, "Knights of the Vale"}, {"Anna", "Lake", "Player-1-L", "PRIEST", "Gnome", "Alliance", 19, "Lakeside"},
 {"Grom", "Skullsplitter", "Player-1-H", "ROGUE", "Orc", "Horde", 27, "Blood Pact"}, {"Pip", "Quickfoot", "Player-1-Q", "HUNTER", "Dwarf", "Alliance", 21}}
local function See(i) W.units.target = P[i] Fire("PLAYER_TARGET_CHANGED") Advance(60) end
local function Say(i, k, t) W.units.target = P[i] Chat(k, t, P[i][1] .. " " .. P[i][2], P[i][3]) Advance(70) end
for i = 1, 4 do See(i) end
Say(1, "SAY", "Need a hand with Hogger?") Say(1, "SAY", "I can tank him if you keep the adds off me. Last time we wiped because three gnolls came from the river and nobody noticed until it was far too late to run.") Say(2, "SAY", "I can heal!") Say(4, "YELL", "Hogger is up again!") Say(1, "WHISPER", "Thanks for the bags!")
W.sub = "Moonbrook" W.zone = "Westfall" Fire("ZONE_CHANGED_NEW_AREA") Advance(3)
W.group, W.members = true, 3 W.units.party1, W.units.party2 = P[1], P[2] Fire("GROUP_ROSTER_UPDATE") Advance(5)
W.inst = {"The Deadmines", "party", 1, "Normal", 5, 0, false, 36} W.sub = "Ironclad Cove" Fire("PLAYER_ENTERING_WORLD", false, false) Advance(20)
Say(1, "PARTY", "Marking skull first, then cross") Say(2, "PARTY", "ok, mana after this pull") Say(1, "PARTY", "Cannon is ready")
Fire("CHAT_MSG_LOOT", "Roland Ironvale receives loot: |cff0070dd|Hitem:5191::::::::20:::::|h[Cruel Barb]|h|r.", "", "", "", "", "", 0, 0, "", 0, 999, "Player-1-A") Advance(1900)
W.inst = {"Elwynn Forest", "none", 0, "", 0, 0, false, 0} W.zone, W.sub = "Duskwood", "Darkshire" W.group, W.members = false, 0 W.units.party1, W.units.party2 = nil, nil Fire("PLAYER_ENTERING_WORLD", false, false) Fire("GROUP_ROSTER_UPDATE") Advance(4000)
See(3) Say(3, "SAY", "kek") Fire("PARTY_KILL", "Player-1-ME", "Player-1-H") Advance(100) See(1) Say(1, "SAY", "gg") Chat("YELL", "lf port to Stormwind", "Tilda Crumbwell", "Player-1-FE") Advance(5)
W.units.target = nil
local function id(n) return (NS.FindPlayer(n)) end
NS.ToggleFavorite(id("Roland Ironvale")) NS.ToggleTag(id("Roland Ironvale"), "friend") NS.ToggleTag(id("Grom Skullsplitter"), "kos")
NS.db.players[id("Roland Ironvale")].note = "Good tank, knows Deadmines well.\nOwes me 20 silver from the auction.\nPlays evenings, ask for Sunken Temple later."
NS.db.settings.sort = "most"
-- a ganker, labels and a battleground
local function Sees(u) W.units.nameplate1 = u Fire("NAME_PLATE_UNIT_ADDED", "nameplate1") W.units.nameplate1 = nil end
local V, M = {"Vexa", "Gravewhisper", "Player-1-V", "ROGUE", "Undead", "Horde", 34, "Night Harvest"}, {"Morgrath", "Duskbane", "Player-1-M", "MAGE", "Undead", "Horde", -1, "Night Harvest"}
local function E(guid, name, spell, amount) return {timestamp = W.clock, sourceGUID = guid, sourceName = name, spellName = spell, amount = amount} end
local function Die(u, spell, amount) W.units.target = u Fire("PLAYER_TARGET_CHANGED") W.recap = {E(u[3], u[1] .. " " .. u[2], spell, amount)} Fire("PLAYER_DEAD") Advance(200) W.units.target = nil end
W.cvar, W.group, W.members, W.units.party1 = true, true, 2, P[2] Fire("GROUP_ROSTER_UPDATE") Advance(5) W.sub = "Raven Hill" Fire("ZONE_CHANGED") Die(M, "Fireball", 377) Die(V, "Ambush", 512)
W.recaps[1] = {E("Player-1-V", "Vexa Gravewhisper", "Eviscerate", 604)} W.deaths[1] = {{sourceGUID = "Player-1-L", name = "Anna Lake", deathRecapID = 1}} W.combat = true Fire("UNIT_DIED", "Player-1-L") Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 9, 1) W.combat = false Fire("PLAYER_REGEN_ENABLED") Advance(10)
W.group, W.members, W.units.party1 = false, 0, nil Fire("GROUP_ROSTER_UPDATE") Advance(4000)
NS.SetLabel(id("Roland Ironvale"), "good tank", true) NS.SetLabel(id("Roland Ironvale"), "crafter", true) NS.SetLabel(id("Anna Lake"), "good healer", true) NS.db.players[id("Vexa Gravewhisper")].note = "Waits near the Raven Hill graveyard."
W.sub, W.zone = "", "Warsong Gulch" W.inst = {"Warsong Gulch", "pvp", 0, "", 10, 0, false, 489} Fire("PLAYER_ENTERING_WORLD", false, false) for i, p in ipairs({P[1], P[2], P[4], P[3], V}) do W.scores[i] = {name = p[1] .. " " .. p[2], guid = p[3], faction = p[6] == "Horde" and 0 or 1, classToken = p[4], raceName = p[5]} end
for i, x in ipairs({"Hollis Marrow", "Isolde Fairweather", "Dunmor Coalhand", "Urzog Bonebreak", "Sivara Ashveil", "Tharok Mistcaller"}) do W.scores[#W.scores + 1] = {name = x, guid = "Player-1-X" .. i, faction = i > 3 and 0 or 1, classToken = ({"MAGE", "PRIEST", "HUNTER"})[i % 3 + 1], raceName = i > 3 and "Orc" or "Human"} end
Advance(1300) Fire("PVP_MATCH_COMPLETE", 0, 60) Advance(5) W.sub, W.zone = "Raven Hill", "Duskwood" W.inst = {"Elwynn Forest", "none", 0, "", 0, 0, false, 0} Fire("PLAYER_ENTERING_WORLD", false, false) Advance(3000)
local function Run(kind) for i, r in pairs(NS.db.runs) do if r.kind == kind then return i end end end
-- The tooltip as the game lays it out: rows below each other, 2 apart. TipTac empties
-- the faction row after us, which leaves about 6 of its height, and adds rows below.
local function Tooltip(who, tiptac)
 local g, p = GameTooltip, P[who] g:SetOwner() W.addons = {TipTac = tiptac} W.units.mouseover = p
 for _, f in ipairs(g.fonts) do f:Hide() end g.lines = {p[1] .. " " .. p[2], "Level " .. p[7] .. " " .. p[5], p[6]} for i = 1, 3 do g:GetLeftLine(i) end W.tooltip(g, {guid = p[3]}) W.units.mouseover = nil
 if tiptac then g.lines[2] = g.lines[2] .. "\n" .. p[6] g.lines[3] = "" g:GetLeftLine(3):SetFontObject({size = 6}) for _, t in ipairs{"|cffffd100Specialization:|r Arms (12/0/0)", "|cffffd100Item Level:|r 14  GS: 103", "|cffffd100Targeting:|r <<YOU>>"} do g:AddLine(t) end end
 local w, h = 0, 18 for i = 1, #g.lines do local f = g:GetLeftLine(i) w = math.max(w, math.min(300, MEASURE_W(f) + (g.rights[i] and 30 + MEASURE_W(g:GetRightLine(i)) or 0))) end
 for i = 1, #g.lines do local f = g:GetLeftLine(i) f:Show() f:SetWidth(w) h = h + MEASURE_H(f) + 2 end g.__points = nil g:SetPoint("TOPLEFT", 20, -20) g:SetSize(w + 20, h) end
-- More guilds, for their tab.
local function Guilds()
 local C, R = {"WARRIOR", "PRIEST", "ROGUE", "HUNTER", "MAGE"}, {Alliance = {"Human", "Dwarf", "Gnome", "Night Elf"}, Horde = {"Orc", "Undead", "Troll", "Tauren"}}
 local names = {
  {"Knights of the Vale", "Alliance", {"Edda Thornfield", "Bram Oakhollow", "Lysa Merrin", "Corin Ashdown", "Wilmot Greaves"}}, {"Night Harvest", "Horde", {"Sethrik Palebrook", "Nazra Hollowbone"}},
  {"Blood Pact", "Horde", {"Karg Ironmaw", "Zulka Redtusk"}}, {"Lakeside", "Alliance", {"Fenna Reed"}}, {"Silver Vigil", "Alliance", {"Mira Dawn", "Joss Hartwell", "Petra Lane"}},
  {"Stonebridge Trading Co", "Alliance", {"Odo Copperpot", "Nell Tanner"}}, {"Thunder Kin", "Horde", {"Mahto Greyhoof"}}, {"Last Lantern", "Alliance", {"Sable Winters"}}, {"Ashen Oath", "Horde", {"Rukh Emberfall"}}, {"The Wandering Cook", "Alliance", {"Berta Mills"}}}
 local n = 0
 for gi, g in ipairs(names) do for i, who in ipairs(g[3]) do n = n + 1 local a, b = who:match("(%S+) (%S+)") W.units.target = {a, b, "Player-1-G" .. n, C[(n * 3) % 5 + 1], R[g[2]][n % 4 + 1], g[2], 17 + (n * 7) % 13, g[1]} Fire("PLAYER_TARGET_CHANGED") Advance(60)
  local p = NS.db.players[id(who)] p.last = W.now - (gi * 5 + i * 11) * 3000 end end W.units.target = nil
 local z = NS.db.players z[id("Nazra Hollowbone")].kills = 2 z[id("Karg Ironmaw")].deaths = 1 z[id("Rukh Emberfall")].groupKills = 1 z[id("Edda Thornfield")].labels = {crafter = true} NS.ToggleTag(id("Lysa Merrin"), "friend")
end
-- Buffs, revives and what came back, as they end up in the journal.
local function Buffs()
 P[5] = P[5] or {"Tobin", "Harrow", "Player-1-T", "WARRIOR", "Night Elf", "Alliance", 21} See(5)
 local z = NS.db.players local tobin, anna, pip, roland = id("Tobin Harrow"), id("Anna Lake"), id("Pip Quickfoot"), id("Roland Ironvale")
 z[tobin].first = W.now - 86400 * 9 z[tobin].groups = 2 z[tobin].shared = 2
 local function Log(k, who, t) Advance(400) NS.Log(k, who, t) end
 Log("b", anna, "Power Word: Fortitude") Log("B+", anna, "Arcane Intellect (buffed you back)") Log("B-", pip, "Arcane Intellect (no emote or thanks back)") Log("B+", anna, "Arcane Intellect (said thanks)") Log("s", anna, "ty!!") Log("B-", anna, "Arcane Intellect (no buff, emote or thanks back)") Log("u", anna, "Brought you back to life") Log("E", anna, "You thank Anna.") Log("B+", roland, "Arcane Intellect (answered with an emote)")
 return tobin, anna end
local function Label(f, font, text, x, y) local t = f:CreateFontString(nil, "ARTWORK", font) t:SetPoint("TOPLEFT", x, -y) t:SetText(text) return t end
local function Finder()
 local tobin, anna = Buffs() NS.ToggleTag(id("Pip Quickfoot"), "avoid")
 for i, name in ipairs({"The Deadmines", "Wailing Caverns"}) do NS.db.runs[900 + i] = {kind = "dungeon", name = name, char = 1, start = W.now - 86400 * 9 + i * 9000, stop = W.now - 86400 * 9 + i * 9000 + 3000, players = {tobin}, foes = {}, bosses = {}} end
 local p = NS.db.players[tobin] p.groups, p.shared, p.prev, p.prevPlace, p.last = nil, 2, W.now - 86400 * 2, p.lastPlace, W.now
 NS.db.players[id("Roland Ironvale")].note = nil
 local tip, L = OpenFinder(), NS.Look PICTURE = CreateFrame("Frame") PICTURE:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -20) PICTURE:SetSize(660, 330)
 local panel = CreateFrame("Frame", nil, PICTURE) panel:SetPoint("TOPLEFT", 0, 0) panel:SetSize(330, 322) L.Fill(panel, "1b1712") L.Border(panel, 0, 1):Paint("6b6253") Label(panel, "GameFontNormal", "Group Finder", 124, 10)
 local C = {WARRIOR = {0.78, 0.61, 0.43}, PRIEST = {1, 1, 1}, HUNTER = {0.67, 0.83, 0.45}, MAGE = {0.25, 0.78, 0.92}, ROGUE = {1, 0.96, 0.41}}
 W.listings = {}
 for i, l in ipairs({{"Tobin Harrow", 3, "WARRIOR", "The Deadmines", {"Tobin Harrow", "Anna Lake", "Garrick Stone"}}, {"Hilda Brewer", 1, "ROGUE", "Wailing Caverns", {"Hilda Brewer"}}, {"Pip Quickfoot", 1, "HUNTER", "2 activities", {"Pip Quickfoot"}}, {"Oswin Pike", 4, "MAGE", "Shadowfang Keep", {"Oswin Pike"}}, {"Merla Finch", 2, "PRIEST", "The Deadmines", {"Merla Finch"}}}) do
  W.listings[i] = {l[1], l[2], members = l[5]} local e = FinderEntry(i) e.__parent = panel table.insert(panel.__kids, e) e:SetPoint("TOPLEFT", 10, 18 - i * 56) e:SetSize(310, 50) L.Fill(e, i == 1 and "3a3020" or "26211a")
  e.Name.__font, e.Name.__wrap = "GameFontNormal", false e.Name:SetPoint("TOPLEFT", 12, -9) LFGBrowseSearchEntry_Update(e) e.Name:SetTextColor(unpack(C[l[3]])) e.Name:SetWidth(200)
  Label(e, "GameFontDisable", l[4], 12, 29) Label(e, "GameFontHighlightSmall", l[2] == 1 and "alone" or l[2] .. " players", 240, 10) end
 tip.__parent = PICTURE table.insert(PICTURE.__kids, tip) tip:SetPoint("TOPLEFT", 342, -26) L.Fill(tip, "111111", 0.97) L.Border(tip, 0, 2):Paint("8d6e52")
 for i, m in ipairs({{"Tobin Harrow", "WARRIOR", 21}, {"Anna Lake", "PRIEST", 19}, {"Garrick Stone", "ROGUE", 20}}) do Label(tip, "GameFontNormal", m[1], 12, 12 + (i - 1) * 17):SetTextColor(unpack(C[m[2]])) Label(tip, "GameFontHighlightSmall", "Lvl " .. m[3], 130, 13 + (i - 1) * 17) end
 tip.SetHeight = function(t, h) t.__h = h == 100 and 116 or h end
 Label(tip, "GameFontNormal", "Members: 3 (0/1/2)", 12, 70) Label(tip, "GameFontHighlight", "The Deadmines", 12, 90)
 LFGBrowseSearchEntryTooltip_UpdateAndShow(tip, 1) end
-- Total RP 3's tooltip in its own words, and our part below.
local function Roleplay()
 AddTRP3() local g, p = TRP3_CharacterTooltip, P[2] local _, who = Buffs()
 local lines = {"|cffffffffSister Anna Lake|r", "|cffff8000< Healer of Lakeside >|r", "|cffffffffGnome Priest (Level 19)|r", "|cff00ff00Lakeside|r", "|cffffd100Currently:|r |cffffbf80Gathering herbs by the lake|r"}
 g:SetOwner(UIParent) for i, t in ipairs(lines) do g:AddLine(t) g:GetLeftLine(i) end NS.AddJournal(g, who, false, true)
 local w, h = 0, 18 for i = 1, #g.lines do w = math.max(w, math.min(330, MEASURE_W(g:GetLeftLine(i)) + (g.rights[i] and 30 + MEASURE_W(g:GetRightLine(i)) or 0))) end
 for i = 1, #g.lines do local f = g:GetLeftLine(i) f:SetWidth(w) h = h + MEASURE_H(f) + 2 end g:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -20) g:SetSize(w + 20, h) g.__shown = true PICTURE = g end
-- The debug panel (30) and its report (31).
local function Debugging(n)
 ANCHOR = nil W.at.player = {1000, 1000, 0} W.group, W.members, W.units.party1 = true, 2, P[2] W.at.party1 = {1010, 1000, 0} W.addons = {OpenMap = true, Spy = true}
 PlayerJournal_Toggle() NS.SwitchDebug()
 local function Walk(dx, looks) for _ = 1, looks do W.at.player[1] = W.at.player[1] + dx W.at.party1[1] = W.at.player[1] + 10 Advance(2) end end
 Walk(14, 12) Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 8690) W.at.player[1] = 9000 Walk(14, 9) Walk(60, 8) Fire("PLAYER_LEAVING_WORLD") W.at.player[3] = 1 W.zone, W.sub = "Durotar", "Zeppelin tower" Fire("PLAYER_ENTERING_WORLD", false, false) Fire("ZONE_CHANGED_NEW_AREA") Walk(14, 6)
 for _ = 1, 3 do LuaError("Interface/AddOns/PlayerJournal/JourneyPage.lua:412: attempt to index field 'stretch' (a nil value)", "[Interface/AddOns/PlayerJournal/JourneyPage.lua]:412: in function 'Seek'\n[Interface/AddOns/PlayerJournal/JourneyPage.lua]:988: in function <Interface/AddOns/PlayerJournal/JourneyPage.lua:982>") end Walk(14, 3)
 local f = NS.debugPanel f:ClearAllPoints() f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -20) PICTURE = f
 if n == 31 then f.live.make.__scripts.OnClick() f.report.doing:SetText("Took the zeppelin to Durotar and opened the Journey tab.") Advance(1) f.report.copy.__scripts.OnClick() REPORT = f.report.box.EditBox:GetText() end end
-- The options: each section (32, 51 to 55), and that with the warning while it is off (33).
local function Options(n) if n == 33 then NS.db.settings.warn = false NS.db.settings.nearby = true end NS.OpenOptions() Advance(1) NS.ui.options:Refresh() local entry = NS.ui.options.entries[n == 33 and 4 or n > 50 and n - 49 or 1] entry.__scripts.OnClick(entry) end
-- A sketch of the game's own Options with our entry in its AddOns list (34).
local function GameOptions() local L, p, page = NS.Look, CreateFrame("Frame", nil, UIParent), NS.gameOptions PICTURE = p p:SetPoint("TOPLEFT", 30, -30) p:SetSize(920, 600) L.Fill(p, "14110d") L.Border(p, 0, 2):Paint("6b6253") Label(p, "GameFontNormal", "Options", 436, 8)
 Label(p, "GameFontHighlight", "Game", 40, 40) Label(p, "GameFontNormal", "AddOns", 110, 40) local side = CreateFrame("Frame", nil, p) side:SetPoint("TOPLEFT", 20, -66) side:SetSize(200, 510) L.Fill(side, "000000", 0.35)
 for i, name in ipairs({"Chattynator", "OpenMap", "Player Journal", "Spy"}) do local r = CreateFrame("Frame", nil, side) r:SetPoint("TOPLEFT", 0, -10 - (i - 1) * 26) r:SetSize(200, 24) if name == "Player Journal" then L.Fill(r, "5c4a1c") end Label(r, name == "Player Journal" and "GameFontHighlight" or "GameFontNormal", name, 18, 6) end
 local at = CreateFrame("Frame", nil, p) at:SetPoint("TOPLEFT", 236, -66) at:SetSize(664, 510) L.Fill(at, "000000", 0.35) page:SetParent(at) page:SetAllPoints(at) page:Show() end
-- The question of a new journal (35), and the backup window: start, copy, preview, done, undo, a text cut off (36 to 41), and one that is not from here (42).
local function Backup(n)
 if n == 35 then NS.db.ask = true NS.SetChoice("play") NS.db.settings.words = false NS.AskChoice() PICTURE = NS.choiceBox else NS.ShowBackup() local p = NS.backupPanel PICTURE = p
  if n == 37 then p.pages.start.copy.__scripts.OnClick() Advance(1) elseif n > 37 then local parts = NS.MakeBackup() NS.DeletePlayer(id("Anna Lake")) NS.DeletePlayer(id("Tilda Crumbwell")) p.pages.start.import.__scripts.OnClick() Paste(p.pages.paste.box.EditBox, parts[1]) if n >= 39 then p.pages.paste.add.__scripts.OnClick() Advance(1) end if n == 42 then local b = "Bartholomew Stormwhisper" local own = NS.db.chars[1].guid NS.me, NS.db.chars[1].guid = b, "Player-1-FAR" local t = NS.MakeBackup() NS.db.chars[1].guid = own p.pages.done.back.__scripts.OnClick() p.pages.start.import.__scripts.OnClick() Paste(p.pages.paste.box.EditBox, t[1]) end if n == 40 then p.pages.done.back.__scripts.OnClick() end if n == 41 then p.pages.done.back.__scripts.OnClick() p.pages.start.import.__scripts.OnClick() Paste(p.pages.paste.box.EditBox, parts[1]:sub(1, 900)) end
  end end
 PICTURE:ClearAllPoints() PICTURE:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -20) end
-- Your thank-you: one message (43), by class, race and gender (44), and the box with it (45).
local function ThankYou(n)
 local own, _, anna = NS.db.thankYou, Buffs() own.text = "Thank you, {name}! Safe travels."
 NS.db.players[anna].gender, NS.db.players[anna].last = "female", W.now
 if n > 43 then own.byWho = true for i, l in ipairs({{"PRIEST", nil, "female", "Light bless you, sister {name}!"}, {"PRIEST", nil, nil, "Light bless you, {name}!"}, {"MAGE", nil, nil, "Thank you, {name}! I feel smarter already."}, {nil, "NightElf", nil, "Elune-adore, {name}, and thank you!"}, {nil, nil, "female", "My thanks, lady {name}!"}}) do own.lines[i] = {class = l[1], race = l[2], gender = l[3], text = l[4]} end end
 if n == 45 then Advance(700) NS.OfferThanks(anna, "b", "Power Word: Fortitude, Shadow Protection", GetTime()) PICTURE = NS.thanksBox return end
 Options(n) NS.ui.options.rows.thanks.button.__scripts.OnClick() end
-- Met a while ago: the cards while one is pointed at (46), with a whisper and a long place (47), and the hover info, roomy (48), compact (49) and short (50).
local function Times(n) TIP = nil
 local who = id("Roland Ironvale") local p = NS.db.players[who] p.first, p.levels = W.now - 86400 * 95, {W.now - 86400 * 95, 12} p.last, p.lastPlace, p.prev = W.now - 3700, p.firstPlace, nil
 if n == 47 then p.last, p.lastPlace, p.far = W.now - 86400 * 3, nil, true NS.db.places[900] = {sub = "Ruins of the Bloodsail Buccaneers Camp", zone = "Stranglethorn Vale"} p.firstPlace = 900 end
 if n == 49 then NS.db.settings.roomyHover = false end
 if n == 48 or n == 49 then p.note = "Good tank, knows Deadmines well." p.answered, p.unanswered, p.water = 3, 1, 40 return Tooltip(1) end
 if n == 50 then NS.DeletePlayer(who) See(1) NS.db.players[id("Roland Ironvale")].first = W.now - 86400 * 20 NS.db.players[id("Roland Ironvale")].prev = W.now - 7200 NS.db.players[id("Roland Ironvale")].prevPlace = 1 return Tooltip(1) end
 NS.OpenPerson(who) Advance(1) if n == 46 then local c = NS.ui.firstCard c.__scripts.OnEnter(c) TIP = {c, GameTooltip.lines} end end
-- What the test buttons write in chat (56): a whisper to a mage, a thank-you for everyone and one for a mage.
local function TestButtons() local L, first = NS.Look, #W.prints local function Press(b) b.__scripts.OnClick(b) end
 ThankYou(44) local page = NS.ui.options.thankYou Press(page.message.test) Press(page.lines.list.__rows[3].test) NS.OpenAskOptions() Press(NS.ui.options.ask.askWords.test)
 local p = CreateFrame("Frame", nil, UIParent) PICTURE = p p:SetPoint("TOPLEFT", 20, -20) p:SetSize(820, 84) L.Fill(p, "000000", 0.6)
 for i = 1, #W.prints - first do Label(p, "GameFontHighlight", W.prints[first + i], 10, 10 + (i - 1) * 22) end end
function Scene(n)
 if n == 56 then return TestButtons() end
 if n >= 51 then return Options(n) end if n >= 46 then return Times(n) end
 if n >= 43 then return ThankYou(n) end
 if n >= 35 then return Backup(n) end
 if n == 34 then return GameOptions() end if n >= 32 then return Options(n) end if n >= 30 then return Debugging(n) end
 if n == 29 then Buffs() return Tooltip(2) elseif n == 24 then return Finder() elseif n == 26 then return Roleplay() elseif n == 25 then local _, anna = Buffs() Advance(700) NS.OfferThanks(anna, "b", "Power Word: Fortitude, Shadow Protection", GetTime()) PICTURE = NS.thanksBox return
 elseif n == 27 then local _, anna = Buffs() NS.OpenPerson(anna) return Advance(1) elseif n == 28 then Buffs() NS.OpenTab(NS.TAB.stats) return Advance(1) end
 if n == 22 then Guilds() NS.OpenGuild("Knights of the Vale") return Advance(1) elseif n == 23 then NS.OpenGuild("Night Harvest") NS.ui.guilds.page.views.log.__scripts.OnClick() return Advance(1) end
 if n > 17 then P[5] = P[5] or {"Tobin", "Harrow", "Player-1-T", "WARRIOR", "Night Elf", "Alliance", 21} if n < 20 then See(5) end if n == 20 then NS.db.players[id("Roland Ironvale")].note = nil end return Tooltip(({[18] = 5, [19] = 5, [20] = 1, [21] = 2})[n] or 1, n ~= 18) end
 if n == 9 then NS.OpenPerson(id("Vexa Gravewhisper")) NS.ToggleTag(id("Vexa Gravewhisper"), "kos") NS.PersonChanged() elseif n == 10 then NS.OpenPerson(id("Roland Ironvale")) Advance(1) NS.ui.labelRow.add.__scripts.OnClick()
 elseif n == 11 then NS.OpenRun(Run("dungeon"), "who") elseif n == 12 then NS.OpenRun(Run("bg"), "who") elseif n == 13 then local w = NS.ui.runs.who.foes.list.__rows[1] w.more.__scripts.OnClick()
 elseif n == 15 then NS.OpenGuild("Night Harvest") elseif n == 16 then NS.OpenGuild("Knights of the Vale") elseif n == 17 then NS.db.chars[2] = {name = "Alt Bright", guid = "x"} NS.ui.frame.Tabs[6].__scripts.OnClick()
 elseif n == 14 then NS.RunLeft(Run("dungeon")) Advance(4) return end
 if n == 1 then SlashCmdList.PLAYERJOURNAL("roland") elseif n == 2 then SlashCmdList.PLAYERJOURNAL("grom")
 elseif n == 3 then SlashCmdList.PLAYERJOURNAL("roland") Advance(1) NS.ui.note:SetFocus()
 elseif n == 4 then NS.ui.frame.Tabs[2].__scripts.OnClick()
 elseif n == 5 then NS.ui.frame.Tabs[3].__scripts.OnClick() Advance(1) for _, r in ipairs(NS.ui.runs.list.__rows) do if NS.db.runs[r.data.id].kind == "dungeon" then r.__scripts.OnClick(r) end end NS.ui.runs.views.log.__scripts.OnClick()
 elseif n == 6 then SlashCmdList.PLAYERJOURNAL("tilda")
 elseif n == 7 then local b = id("Pip Quickfoot") NS.ToggleTag(b, "avoid") NS.db.players[b].note = "Took the hammer in Deadmines without rolling, then left. Do not group again." NS.db.players[b].guild = "Night Shift" NS.OpenPerson(b) end
 if n == 8 then W.group, W.members = true, 3 W.units.party1, W.units.party2 = P[4], P[3] Fire("GROUP_ROSTER_UPDATE") Advance(3) return end
 Advance(1) if NS.ui.peopleSearch.__text ~= "" and n ~= 15 and n ~= 16 then NS.ui.peopleSearch:SetText("") Advance(1) end end
