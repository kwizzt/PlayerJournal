-- The minimap button: our own, and the one LibDBIcon makes. Run by run.py.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local function Boot() W.events, W.timers = {}, {} PlayerJournalMinimapButton = nil Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", false, true) Advance(3) end
local function At(b) local p = b.__points.CENTER return math.floor(p[4] + 0.5), math.floor(p[5] + 0.5) end
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 26}
-- What both must do.
local function Works(click, describe)
 click("LeftButton") eq(NS.ui.frame:IsShown(), true, "opens") click("LeftButton") eq(NS.ui.frame:IsShown(), false, "closes")
 click("RightButton") eq(NS.ui.options:IsShown(), true, "the options") eq(NS.ui.frame:IsShown(), true, "in the journal") describe() eq(GameTooltip.lines[1], "Player Journal", "its name") eq(#GameTooltip.lines, 4, "and what it does") end
local function Switch() local r = NS.ui.options.rows.minimapButton r.__scripts.OnClick(r, "LeftButton") end

Boot() local b = PlayerJournalMinimapButton local s = b.__scripts
eq(b:IsShown(), true, "there by itself") local x, y = At(b) eq(x, -53, "bottom left") eq(y, -53, "on the edge")
Works(function(m) s.OnClick(b, m) end, function() s.OnEnter(b) end)
s.OnDragStart(b) W.cursor = {700, -300} s.OnUpdate(b) x, y = At(b) eq(x, 75, "follows the mouse to the right") eq(y, 0, "level") W.cursor = {500, -100} s.OnUpdate(b) x, y = At(b) eq(x, 0, "down") eq(y, -75, "below") s.OnDragStop(b) eq(s.OnUpdate, nil, "let go")
Switch() eq(b:IsShown(), false, "switched off") Boot() eq(PlayerJournalMinimapButton, nil, "and not made again") PlayerJournal_Toggle() NS.OpenOptions() Switch() b = PlayerJournalMinimapButton eq(b:IsShown(), true, "switched on") x, y = At(b) eq(y, -75, "where it was")
GetMinimapShape = function() return "SQUARE" end NS.db.minimap.minimapPos = 45 Boot() x, y = At(PlayerJournalMinimapButton) eq(x, 75, "the corner of a square one") eq(y, 75, "both ways") GetMinimapShape = nil

-- With the library: one button, made by it. Only a stand-in here; the real library is not in this repository.
local objects, made = {}, {}
local icons = {Register = function(_, name, object, db) assert(object.icon and not made[name]) made[name] = {dataObject = object, db = db, shown = not db.hide} end, Refresh = function(_, name) made[name].shown = not made[name].db.hide end}
local libs = {["LibDBIcon-1.0"] = icons, ["LibDataBroker-1.1"] = {NewDataObject = function(_, name, o) objects[name] = o return o end}}
LibStub = function(name) return libs[name] end
Boot() eq(PlayerJournalMinimapButton, nil, "no second one") local m = made.PlayerJournal eq(m.shown, true, "shown") eq(m.dataObject.label, "Player Journal", "its name in lists") eq(m.db, NS.db.minimap, "its place is saved") eq(objects.PlayerJournal, m.dataObject, "for other displays too")
Works(function(k) m.dataObject.OnClick(nil, k) end, function() GameTooltip:SetOwner() m.dataObject.OnTooltipShow(GameTooltip) end)
Switch() eq(m.shown, false, "switched off") made = {} Boot() eq(made.PlayerJournal.shown, false, "still listed, still off") PlayerJournal_Toggle() NS.OpenOptions() Switch() eq(made.PlayerJournal.shown, true, "on again")
-- LibStub alone is not enough.
libs = {} Boot() eq(PlayerJournalMinimapButton:IsShown(), true, "our own again") LibStub = nil
print(n .. " checks passed (minimap button)")
