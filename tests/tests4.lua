-- Player names in chat.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local function has(s, t, what) n = n + 1 if not (s or ""):find(t, 1, true) then error(("FAIL %s: %q not in %q"):format(what, t, tostring(s)), 2) end end
local function P(name) local id = NS.FindPlayer(name) return id, id and NS.db.players[id] end
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 26}
W.now = os.time({year = 2026, month = 12, day = 2, hour = 12}) Load("", FILES, SRC)
-- before the addon is ready nothing happens
W["ChatFrame.OnHyperlinkEnter"]({}, "player:Mira Dawn:1:SAY:") eq(W.senderName("Mira Dawn"), "<Mira Dawn>", "not ready") eq(#W.chatMenu({name = "Mira Dawn"}), 0, "no menu yet")
Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false) Advance(5)
local mira = {"Mira", "Dawn", "Player-1-Mira", "PALADIN", "Human", "Alliance", 22, "Silver Vigil"}
W.units.target = mira Fire("PLAYER_TARGET_CHANGED") Advance(5) W.units.target = nil local id, p = P("Mira Dawn")
local win, tip = {}, GameTooltip
local function Enter(link) tip.lines, tip.up = {}, false W["ChatFrame.OnHyperlinkEnter"](win, link, "[x]") return table.concat(tip.lines, "\n") end
-- pointing at a name
local s = Enter("player:Mira Dawn:12:WHISPER:MIRA DAWN") eq(tip.up, true, "tooltip") has(tip.lines[1], "Mira Dawn", "name first") has(s, "<Silver Vigil>", "guild") has(s, "Level 22", "level") has(s, "First met", "history") eq(tip.lines[4], " ", "room above") eq(tip.fonts[4]:GetFontObject().size, 5, "a low row")
W["ChatFrame.OnHyperlinkLeave"](win) eq(tip.up, false, "gone") Enter("player:Mira Dawn") tip.owner = "something else" W["ChatFrame.OnHyperlinkLeave"](win) eq(tip.up, true, "someone else's tooltip stays")
has(Enter("playerCommunity:Mira Dawn:1:2:3:4"), "Mira Dawn", "community chat") has(Enter("addon:PlayerJournal:" .. id), "Mira Dawn", "names the journal prints")
for _, link in ipairs{"player:Some Stranger:1:SAY:", "item:123", "addon:PlayerJournal:met", "addon:PlayerJournal:999", "addon:Other:1", "player:", Secret()} do eq(Enter(link), "", "nothing for others") eq(tip.up, false, "no tooltip") end eq(Enter(nil), "", "no link")
NS.db.settings.hover = false eq(Enter("player:Mira Dawn"), "", "switched off") NS.db.settings.hover = true
-- right-click
local m = W.chatMenu({name = "Mira Dawn"}) eq(#m, 1, "menu entry") has(m[1][1], "Open in Player Journal", "text") m[1][2]() Advance(1) eq(NS.ui.personId, id, "opens the profile") eq(#W.chatMenu({name = "Some Stranger"}), 0, "not for strangers") eq(#W.chatMenu({name = Secret()}), 0, "hidden name") eq(#W.chatMenu({}), 0, "no name")
-- right-click on a frame
local function Frame(which, unit) return W.menus["MENU_UNIT_" .. which]({unit = unit, name = "Mira"}) end
W.units.target = mira for _, which in ipairs{"PLAYER", "ENEMY_PLAYER", "PARTY", "RAID_PLAYER", "RAID", "FOCUS", "ARENAENEMY"} do NS.OpenPerson(id) NS.ui.personId = nil m = Frame(which, "target") eq(#m, 1, which) W.units.target = nil m[1][2]() Advance(1) eq(NS.ui.personId, id, which .. " opens the profile, also after the target is gone") W.units.target = mira end
local count = NS.db.nextPlayer W.units.focus = {"Brand", "New", "Player-1-New", "MAGE", "Orc", "Horde", 30} m = Frame("FOCUS", "focus") eq(#m, 1, "someone new") eq(NS.db.nextPlayer, count, "looking at the menu saves nobody") m[1][2]() Advance(1) eq(NS.ui.personId, (P("Brand New")), "choosing it does")
W.units.focus = {"Big", nil, "Creature-0-9", npc = true} eq(#Frame("FOCUS", "focus"), 0, "not a player") eq(#Frame("FOCUS", "nobody"), 0, "nobody") eq(#Frame("PARTY", "player"), 0, "not yourself") eq(#Frame("RAID", nil), 0, "no unit") eq(#Frame("RAID", Secret()), 0, "hidden unit")
W.units.focus = {Secret(), Secret(), Secret()} eq(#Frame("ENEMY_PLAYER", "focus"), 0, "all hidden") W.units.focus = {Secret(), Secret(), "Player-1-Mira"} m = Frame("ENEMY_PLAYER", "focus") eq(#m, 1, "hidden name, known character") m[1][2]() Advance(1) eq(NS.ui.personId, id, "by character") W.units.focus = {Secret(), Secret(), "Player-1-Nope"} eq(#Frame("ENEMY_PLAYER", "focus"), 0, "hidden name, nobody known") W.units.focus, W.units.target = nil, nil
-- icon
local function Icon(name) return W.senderName(name) ~= "<" .. tostring(name) .. ">" end
eq(Icon("Mira Dawn"), false, "only passed by") p.note = "hi" eq(Icon("Mira Dawn"), false, "met just now") Advance(4000) eq(Icon("Mira Dawn"), true, "with a note") has(W.senderName("Mira Dawn"), "logo.tga:0|t <Mira Dawn>", "before the name") p.note = nil eq(Icon("Mira Dawn"), false, "without")
for _, k in ipairs{"shared", "groups", "kills", "attacks", "talk"} do p[k] = 1 eq(Icon("Mira Dawn"), true, k) p[k] = nil end NS.ToggleTag(id, "friend") eq(Icon("Mira Dawn"), true, "tag") NS.db.settings.chatIcon = false eq(Icon("Mira Dawn"), false, "icon off") NS.db.settings.chatIcon = true NS.ToggleTag(id, "friend") eq(Icon("Some Stranger"), false, "stranger") eq(W.senderName(Secret()), "?", "hidden sender")
-- a whisper from someone you only fought
local function Whisper(name, guid) W.prints = {} Chat("WHISPER", "need one more?", name, guid) Advance(1) return table.concat(W.prints, "\n") end
p.deaths, p.kills = 2, 1 s = Whisper("Mira Dawn", "Player-1-Mira") has(s, "You have fought", "fought") has(s, "you killed them 1 time, they killed you 2 times", "numbers") eq(Whisper("Mira Dawn", "Player-1-Mira"), "", "once per conversation") Advance(8000) has(Whisper("Mira Dawn", "Player-1-Mira"), "last in touch", "then the talk")
local foe = {"New", "Foe", "Player-1-Foe", "ROGUE", "Orc", "Horde", 24} W.units.target = foe Fire("PLAYER_TARGET_CHANGED") Advance(5) W.units.target = nil select(2, P("New Foe")).deaths = 1 eq(Whisper("New Foe", "Player-1-Foe"), "", "a fight just now is no news")
-- Chattynator: its own windows, whose handler replaced the game's script before we log in
local parent = {} local handler = CreateFrame("ScrollingMessageFrame", nil, UIParent) handler.GetParent = function() return parent end local own = 0
handler:SetScript("OnHyperlinkEnter", function() own = own + 1 end) handler:SetScript("OnHyperlinkLeave", function() own = own + 1 end)
Chattynator = {API = {GetHyperlinkHandler = function() return handler end}} W.timers = {} W.events = {} Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false) Advance(5)
local function Point(link) tip.lines, tip.up, tip.owner = {}, false, nil handler.__scripts.OnHyperlinkEnter(handler, link) return table.concat(tip.lines, "\n") end
has(Point("player:Mira Dawn:7:YELL:"), "Mira Dawn", "works there") eq(tip.owner, parent, "owner with a size") eq(own, 1, "its own script still runs") handler.__scripts.OnHyperlinkLeave(handler) eq(tip.up, false, "and closes") eq(own, 2, "its own again")
eq(Point("item:123"), "", "leaves items to it") eq(tip.owner, nil, "untouched") eq(Point(Secret()), "", "hidden link") has(Enter("player:Mira Dawn"), "Mira Dawn", "the game's windows too")
Chattynator = {} W.events = {} Load("", FILES, SRC) Fire("PLAYER_LOGIN") Chattynator = nil n = n + 1 -- an older one without this function
-- someone new who yells
Chattynator = nil Fire("PLAYER_ENTERING_WORLD", true, false) Advance(5) Chat("YELL", "WTS", "Loud Voice", "Player-1-Loud") Advance(1) has(Enter("player:Loud Voice:9:YELL:"), "First met", "a yell is enough")
print(n .. " checks passed (names in chat)")
