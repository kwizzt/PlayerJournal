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
function Scene(n)
 if n == 1 then SlashCmdList.PLAYERJOURNAL("roland") elseif n == 2 then SlashCmdList.PLAYERJOURNAL("grom")
 elseif n == 3 then SlashCmdList.PLAYERJOURNAL("roland") Advance(1) NS.ui.note:SetFocus()
 elseif n == 4 then NS.ui.frame.Tabs[2].__scripts.OnClick()
 elseif n == 5 then NS.ui.frame.Tabs[3].__scripts.OnClick() Advance(1) for _, r in ipairs(NS.ui.runs.list.__rows) do if NS.db.runs[r.data.id].kind == "dungeon" then r.__scripts.OnClick(r) end end
 elseif n == 6 then SlashCmdList.PLAYERJOURNAL("tilda")
 elseif n == 7 then local b = id("Pip Quickfoot") NS.ToggleTag(b, "avoid") NS.db.players[b].note = "Took the hammer in Deadmines without rolling, then left. Do not group again." NS.db.players[b].guild = "Night Shift" NS.OpenPerson(b) end
 if n == 8 then W.group, W.members = true, 3 W.units.party1, W.units.party2 = P[4], P[3] Fire("GROUP_ROSTER_UPDATE") Advance(3) return end
 Advance(1) if NS.ui.peopleSearch.__text ~= "" then NS.ui.peopleSearch:SetText("") Advance(1) end end
