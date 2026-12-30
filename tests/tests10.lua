-- The debug panel: off until asked for, its log, and a report without names.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local function has(text, part, what) n = n + 1 if not text:find(part, 1, true) then error(("FAIL %s: no %q in: %s"):format(what, part, text), 2) end end
local function lacks(text, part, what) n = n + 1 if text:find(part, 1, true) then error(("FAIL %s: %q is in: %s"):format(what, part, text), 2) end end
local function Listeners() local all = 0 for _, l in pairs(W.events) do all = all + #l end return all end
local function Boot(login) W.events = {} Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", login, not login) Advance(3) end
local function Click(b) b.__scripts.OnClick(b) end
local function Log() local out = {} for i, d in ipairs(NS.DebugLog()) do out[i] = d.kind .. ": " .. d.text end return table.concat(out, "\n") end
local OPTION = "Debug panel, for finding bugs in Player Journal"
local MINE = "Interface/AddOns/PlayerJournal/Path.lua:12: attempt to index a nil value"
W.units.player = {"Hero", "Bright", "Player-1-ME", "PRIEST", "Human", "Alliance", 24}
W.at.player = {1000, 1000, 0}

-- A fresh install: off, and nothing of it is there.
Boot(true) local quiet, hook = Listeners(), ScriptErrorsFrame.DisplayMessageInternal
eq(NS.db.settings.debug, false, "off by default") eq(NS.db.debug, nil, "no log")
local function Nothing(what)
	Fire("PLAYER_LEAVING_WORLD") Fire("PLAYER_ENTERING_WORLD", false, false) Fire("ZONE_CHANGED_NEW_AREA") Advance(60) LuaError(MINE, "") NS.Debug("Travel", "%d", 1)
	eq(NS.db.debug, nil, what .. ": nothing kept") eq(W["BugGrabber.BugGrabbed"], nil, what .. ": not listening") eq(PlayerJournalDebug == nil or not PlayerJournalDebug:IsShown(), true, what .. ": no panel")
end
Nothing("fresh") eq(PlayerJournalDebug, nil, "never made") eq(ScriptErrorsFrame.DisplayMessageInternal, hook, "the game's error window untouched")
PlayerJournal_Toggle() eq(NS.ui.debugButton, nil, "no button") PlayerJournal_Toggle()
W.prints = {} SlashCmdList.PLAYERJOURNAL("debug") has(W.prints[1], "off", "/pj debug says it is off") eq(PlayerJournalDebug, nil, "and opens nothing")
-- An update from a version without it.
NS.db.settings.debug = nil Boot(false) eq(NS.db.settings.debug, false, "off after an update") Nothing("updated") eq(Listeners(), quiet, "as many listeners as before")

-- Turned on.
PlayerJournal_Toggle() local gear = NS.ui.frame.TitleContainer.__kids[2] local timers = #W.timers
gear:Menu()[OPTION]() eq(NS.db.settings.debug, true, "on") eq(PlayerJournalDebug:IsShown(), true, "opens at once") eq(NS.ui.debugButton:IsShown(), true, "a button")
local panel = NS.debugPanel W.prints = {} SlashCmdList.PLAYERJOURNAL("status") local said = {} for i, p in ipairs(W.prints) do said[i] = p:gsub("^.-|r ", "") end
eq(panel.live.status.__text, table.concat(said, "\n"), "the same as /pj status") eq(#said, 10, "all ten lines")
W.locked = true Advance(6) has(panel.live.status.__text, "hidden by the game", "updates by itself") has(Log(), "State: Chat is hidden", "and is logged") W.locked = false Advance(6)
Click(NS.ui.debugButton) eq(panel:IsShown(), false, "the button closes it") Click(NS.ui.debugButton) eq(panel:IsShown(), true, "and opens it") SlashCmdList.PLAYERJOURNAL("debug") eq(panel:IsShown(), false, "so does the command") SlashCmdList.PLAYERJOURNAL("debug")

-- Travel: a hearthstone, a boat, a loading screen.
local function Walk(dx, looks) for _ = 1, looks do W.at.player[1] = W.at.player[1] + dx Advance(2) end end
Walk(14, 5) Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 8690) W.at.player[1] = 9000 Walk(14, 5) has(Log(), "Travel: Cast the spell 8690, which counts as H", "the cast") has(Log(), "saved as H (hearthstone), last spell 8690", "the leap") has(Log(), "Path: Saved your way: on foot or riding", "the path")
Walk(60, 5) has(Log(), "Something carries you", "a boat") Walk(1, 3) has(Log(), "Nothing carries you", "off it")
Fire("PLAYER_LEAVING_WORLD") Fire("PLAYER_ENTERING_WORLD", false, false) has(Log(), "Session: Loading screen over, in Elwynn Forest, Goldshire", "loading screen") 
-- Errors: ours are kept with their stack, counted when they come again; those of others are not.
LuaError("Interface/AddOns/Other/Other.lua:1: oops", "[Interface/AddOns/Other/Other.lua]:1: in main") LuaError("Interface/AddOns/PlayerJournal_TheInn/Inn.lua:1: oops", "x") eq(#NS.db.debug.errors, 0, "errors of others")
local before = W.shownErrors for _ = 1, 3 do LuaError(MINE, "[Interface/AddOns/PlayerJournal/Path.lua]:12: in function 'Look'") end
eq(#NS.db.debug.errors, 1, "one error") eq(NS.db.debug.errors[1].count, 3, "three times") has(NS.db.debug.errors[1].stack, "in function 'Look'", "with its stack") eq(W.shownErrors, before + 3, "the game shows them as before")
LuaError("Interface/AddOns/Blizzard_X/X.lua:5: bad", "[Interface/AddOns/Blizzard_X/X.lua]:5: in f\n[Interface/AddOns/PlayerJournal/Card.lua]:9: in g") eq(#NS.db.debug.errors, 2, "one in the game's code that we called")
LuaError(Secret(), Secret()) LuaError(nil, nil) LuaError("PlayerJournal/ hidden stack", Secret()) eq(#NS.db.debug.errors, 2, "hidden ones are left alone")
BugGrabber = {GetErrorByID = function(_, id) return id == "table: 1" and {message = MINE .. " two", stack = "s"} or nil end, GetDB = function() return {{message = MINE .. " now", session = 2}, {message = MINE .. " long ago", session = 1}} end, GetSessionId = function() return 2 end} W["BugGrabber.BugGrabbed"]("table: 1") W["BugGrabber.BugGrabbed"]("table: 2") eq(#NS.db.debug.errors, 3, "from BugGrabber")
LuaError("[ADDON_ACTION_BLOCKED] AddOn 'PlayerJournal'", "[/PlayerJournal/X.lua]") Fire("ADDON_ACTION_BLOCKED", "PlayerJournal", "UseAction()") Fire("ADDON_ACTION_FORBIDDEN", "Other", "Jump()") eq(#NS.db.debug.errors, 4, "blocked actions, only ours")
LuaError(MINE .. ("é"):rep(3000), "a\1b") local long = NS.db.debug.errors[5].text eq(#long <= 2003, true, "long ones are cut") eq(long:find("[\194-\244]%.%.%.$"), nil, "not inside a letter") eq(NS.db.debug.errors[5].stack, "a b", "no control characters")
for i = 1, 30 do LuaError(MINE .. i, "s") end eq(#NS.db.debug.errors, 20, "at most 20") for i = 1, 400 do NS.Debug("Travel", "line %d", i) end eq(#NS.db.debug.lines, 300, "at most 300 lines") has(NS.DebugLog()[1].text, "line 400", "newest first")
Advance(1) local row = panel.live.list.__rows[1] row.__scripts.OnEnter(row) has(GameTooltip.lines[1], "2025-12-", "when") has(table.concat(GameTooltip.lines, " "), "line 400", "all of it when pointed at") row.__scripts.OnLeave(row)

-- The report: complete, and without names, ids or chat.
local anna = NS.GetPlayer("Anna Lake", "Player-1-ANNA", "say") NS.GetPlayer("Bjørn Élan", "Player-1-B", "say") W.units.target = {"Anna", "Lake", "Player-1-ANNA", "MAGE", "Gnome", "Alliance", 20}
W.group, W.members, W.units.party1 = true, 2, {"Newly", "Joined", "Player-1-NEW", "MAGE", "Gnome", "Alliance", 20}
Chat("SAY", "my secret words", "Anna Lake", "Player-1-ANNA") Advance(6) has(panel.live.status.__text, "Anna Lake", "the panel names your target")
NS.ClearDebug() eq(#NS.db.debug.errors + #NS.db.debug.lines, 0, "cleared") LuaError(MINE .. " for Anna Lake, 'Bjørn Élan', Anna-Lake's, Newly Joined and Hero Bright Player-1234-0ABCDEF1 |cffff0000red|r |Kq1|k a|b", "stack of Anna Lake")
Click(panel.live.make) local r = panel.report local text = r.box.EditBox:GetText() eq(panel.live:IsShown(), false, "in place of the log")
for _, part in ipairs({"Player Journal " .. NS.VERSION, "Game 1.60.1 (71619), interface 16001, enUS", "Place: Elwynn Forest, Goldshire", "in a party of 2", "debug", "Last teleport", MINE, "(1 time since", "stack of [player]", "What happened: (not filled in)", "red", "a/b"}) do has(text, part, "in the report") end
for _, part in ipairs({"Anna", "Lake", "Bj", "lan'", "Newly", "Joined", "Hero", "Bright", "0ABCDEF1", "secret words", "|"}) do lacks(text, part, "not in the report") end has(text, "'[player]', [player]'s, [player] and [you] [player id]", "each one replaced")
r.doing:SetText("I took the boat with Anna Lake") Advance(1) text = r.box.EditBox:GetText() has(text, "What happened: I took the boat with [player]\n", "what you wrote")
for typed, want in pairs({["Anna died, then Hero did"] = "[player] died, then [you] did", ["anna lake / ANNA  LAKE"] = "[player] / [player]", ["with Newly's pet"] = "with [player]'s pet", ["|Hplayer:x|h[Anna Lake]|h said|nBjørn"] = "[[player]] said [player]", ["the lake is fine"] = "the lake is fine", ["We met Joined."] = "We met [player]."}) do r.doing:SetText(typed) Advance(1) has(r.box.EditBox:GetText(), "What happened: " .. want .. "\n", typed) end
r.doing:SetText("boat broke") Advance(1) Click(r.back) Click(panel.live.make) eq(r.doing:GetText(), "boat broke", "kept after a look at the log") text = r.box.EditBox:GetText() has(text, "Path.lua:12", "file names stay")
r.doing:SetText("and later") Click(r.copy) text = r.box.EditBox:GetText() has(text, "and later", "written just before copying") eq(r.box.EditBox:HasFocus(), true, "ready to copy") has(r.hint.__text, "Ctrl+C", "says how")
Advance(1) has(r.hint.__text, "Ctrl+C", "still selected") r.doing:SetText("more") Advance(1) eq(r.hint.__text, "", "typed on: not selected anymore") Click(r.copy) text = r.box.EditBox:GetText() r.box.EditBox.__text = "typed over" r.box.EditBox.__scripts.OnTextChanged(r.box.EditBox, true) eq(r.box.EditBox:GetText(), text, "typing does not change it")
for i = 1, 200 do NS.Debug("Zone", "line %d", i) end Click(r.back) eq(panel.live:IsShown(), true, "back") Click(panel.live.make) eq(r.doing:GetText(), "", "a new report after a copied one") text = r.box.EditBox:GetText() has(text, "older lines", "says what it left out") has(text, "line 200", "the newest") lacks(text, "Zone: line 50\n", "not the oldest") Click(r.back)
W.units.target, W.units.party1, W.group, W.members = nil, nil, nil, nil
-- Looking makes nobody a profile.
W.units.target = {"Some", "Stranger", "Player-1-STR", "MAGE", "Gnome", "Alliance", 20} local people = #PlayerJournalAPI.GetPeople() Advance(10) eq(#PlayerJournalAPI.GetPeople(), people, "the panel changes nothing") W.units.target = nil

-- The list waits while you point at it, and someone going in and out of reach is not told each time.
NS.ClearDebug() Advance(1) W.over = {[panel.live.list] = true} NS.Debug("Travel", "new") Advance(2) eq(#panel.live.list.__data, 0, "waits") W.over = nil Advance(1) eq(#panel.live.list.__data, 1, "then shows it")
W.members, W.units.party1, W.at.party1 = 2, {"Newly", "Joined", "Player-1-NEW", "MAGE", "Gnome", "Alliance", 20}, {1, 1, 0} W.group = true for i = 1, 60 do W.at.party1 = i % 2 == 0 and {1, 1, 0} or "hidden" Advance(5) end local told = select(2, Log():gsub("the place of", "")) eq(told <= 6, true, "not every time: " .. told) W.group, W.members, W.units.party1, W.at.party1 = nil, nil, nil, nil

-- A /reload keeps the log and the open panel; a closed one stays closed.
local lines, stale = #NS.db.debug.lines, W.timers W.timers = {} Boot(false) eq(#NS.db.debug.lines >= lines, true, "the log is still there") has(Log(), "Session: Reloaded", "and goes on") eq(NS.debugPanel:IsShown(), true, "open again")
W.timers = {} ScriptErrorsFrame.errorData = {{message = "Interface/AddOns/PlayerJournal/Tooltip.lua:1: while loading", stack = "in main chunk"}, {message = Secret(), stack = Secret()}} Boot(false) has(Log(), "while loading", "an error from before the log was on") has(Log(), "nil value now", "from BugGrabber too") lacks(Log(), "long ago", "not an old one") ScriptErrorsFrame.errorData = {}
NS.CloseDebug() W.timers = {} Boot(false) eq(NS.debugPanel, nil, "closed stays closed")

-- Turned off again: everything is gone, also after a /reload.
PlayerJournal_Toggle() gear = NS.ui.frame.TitleContainer.__kids[2] eq(NS.ui.debugButton:IsShown(), true, "the button is there from the start") Click(NS.ui.debugButton) eq(NS.debugPanel:IsShown(), true, "open")
gear:Menu()[OPTION]() eq(NS.debugPanel:IsShown(), false, "closed") eq(NS.ui.debugButton:IsShown(), false, "no button") Nothing("turned off") eq(Listeners(), quiet, "no listener left")
gear:Menu()[OPTION]() gear:Menu()[OPTION]() Nothing("on and off again") W.timers = {} Boot(false) Nothing("after a reload") eq(NS.debugPanel, nil, "never made")
print(n .. " checks passed (debug panel)")
