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
W.inst = {"Warsong Gulch", "pvp", 0, "", 10, 0, false, 489} Fire("PLAYER_ENTERING_WORLD", false, false) for i, p in ipairs({P[1], P[2], P[4], P[3], V}) do W.scores[i] = {name = p[1] .. " " .. p[2], guid = p[3], faction = p[6] == "Horde" and 0 or 1, classToken = p[4], raceName = p[5]} end
for i, x in ipairs({"Hollis Marrow", "Isolde Fairweather", "Dunmor Coalhand", "Urzog Bonebreak", "Sivara Ashveil", "Tharok Mistcaller"}) do W.scores[#W.scores + 1] = {name = x, guid = "Player-1-X" .. i, faction = i > 3 and 0 or 1, classToken = ({"MAGE", "PRIEST", "HUNTER"})[i % 3 + 1], raceName = i > 3 and "Orc" or "Human"} end
Advance(1300) Fire("PVP_MATCH_COMPLETE", 0, 60) Advance(5) W.inst = {"Elwynn Forest", "none", 0, "", 0, 0, false, 0} Fire("PLAYER_ENTERING_WORLD", false, false) Advance(3000)
local function Run(kind) for i, r in pairs(NS.db.runs) do if r.kind == kind then return i end end end
-- The tooltip as the game lays it out: rows below each other, 2 apart. TipTac empties
-- the faction row after us, which leaves about 6 of its height, and adds rows below.
local function Tooltip(who, tiptac)
 local g, p = GameTooltip, P[who] g:SetOwner() W.addons = {TipTac = tiptac} W.units.mouseover = p
 for _, f in ipairs(g.fonts) do f:Hide() end g.lines = {p[1] .. " " .. p[2], "Level " .. p[7] .. " " .. p[5], p[6]} for i = 1, 3 do g:GetLeftLine(i) end W.tooltip(g, {guid = p[3]}) W.units.mouseover = nil
 if tiptac then g.lines[2] = g.lines[2] .. "\n" .. p[6] g.lines[3] = "" g:GetLeftLine(3):SetFontObject({size = 6}) for _, t in ipairs{"|cffffd100Specialization:|r Arms (12/0/0)", "|cffffd100Item Level:|r 14  GS: 103", "|cffffd100Targeting:|r <<YOU>>"} do g:AddLine(t) end end
 local w, h = 0, 18 for i = 1, #g.lines do local f = g:GetLeftLine(i) w = math.max(w, math.min(300, MEASURE_W(f))) end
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
function Scene(n)
 if n == 22 then Guilds() NS.OpenGuild("Knights of the Vale") return Advance(1) elseif n == 23 then NS.OpenGuild("Night Harvest") NS.ui.guilds.page.views.log.__scripts.OnClick() return Advance(1) end
 if n > 17 then P[5] = P[5] or {"Tobin", "Harrow", "Player-1-T", "WARRIOR", "Night Elf", "Alliance", 21} if n < 20 then See(5) end if n == 20 then NS.db.players[id("Roland Ironvale")].note = nil end return Tooltip(({[18] = 5, [19] = 5, [20] = 1, [21] = 2})[n] or 1, n ~= 18) end
 if n == 9 then NS.OpenPerson(id("Vexa Gravewhisper")) NS.ToggleTag(id("Vexa Gravewhisper"), "kos") NS.PersonChanged() elseif n == 10 then NS.OpenPerson(id("Roland Ironvale")) Advance(1) NS.ui.labelRow.add.__scripts.OnClick()
 elseif n == 11 then NS.OpenRun(Run("dungeon"), "who") elseif n == 12 then NS.OpenRun(Run("bg"), "who") elseif n == 13 then local w = NS.ui.runs.who.foes.list.__rows[1] w.more.__scripts.OnClick()
 elseif n == 15 then NS.OpenGuild("Night Harvest") elseif n == 16 then NS.OpenGuild("Knights of the Vale") elseif n == 17 then NS.db.chars[2] = {name = "Alt Bright", guid = "x"} NS.ui.frame.Tabs[5].__scripts.OnClick()
 elseif n == 14 then NS.RunLeft(Run("dungeon")) Advance(4) return end
 if n == 1 then SlashCmdList.PLAYERJOURNAL("roland") elseif n == 2 then SlashCmdList.PLAYERJOURNAL("grom")
 elseif n == 3 then SlashCmdList.PLAYERJOURNAL("roland") Advance(1) NS.ui.note:SetFocus()
 elseif n == 4 then NS.ui.frame.Tabs[2].__scripts.OnClick()
 elseif n == 5 then NS.ui.frame.Tabs[3].__scripts.OnClick() Advance(1) for _, r in ipairs(NS.ui.runs.list.__rows) do if NS.db.runs[r.data.id].kind == "dungeon" then r.__scripts.OnClick(r) end end NS.ui.runs.views.log.__scripts.OnClick()
 elseif n == 6 then SlashCmdList.PLAYERJOURNAL("tilda")
 elseif n == 7 then local b = id("Pip Quickfoot") NS.ToggleTag(b, "avoid") NS.db.players[b].note = "Took the hammer in Deadmines without rolling, then left. Do not group again." NS.db.players[b].guild = "Night Shift" NS.OpenPerson(b) end
 if n == 8 then W.group, W.members = true, 3 W.units.party1, W.units.party2 = P[4], P[3] Fire("GROUP_ROSTER_UPDATE") Advance(3) return end
 Advance(1) if NS.ui.peopleSearch.__text ~= "" and n ~= 15 and n ~= 16 then NS.ui.peopleSearch:SetText("") Advance(1) end end
