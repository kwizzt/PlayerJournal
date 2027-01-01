-- Water and food from mages: counted from trades, and shown. Run by run.py.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local function Boot() W.events, W.timers = {}, {} Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", false, true) Advance(3) end
local function Link(id, name) return "|cnIQ1:|Hitem:" .. id .. "::::::::24:::::|h[" .. name .. "]|h|r" end
local WATER, SPRING, BREAD, CLOTH = Link(2136, "Conjured Purified Water"), Link(3772, "Conjured Spring Water"), Link(1113, "Conjured Bread"), Link(2589, "Linen Cloth")
local MIRA = {"Mira", "Dawn", "Player-1-Mira", "MAGE", "Human", "Alliance", 32}
local ROLAND = {"Roland", "Ironvale", "Player-1-A", "WARRIOR", "Human", "Alliance", 24}
W.units.player = {"Hero", "Bright", "Player-1-ME", "PRIEST", "Human", "Alliance", 26} W.money = 0
GetTradeTargetItemInfo = function(i) local s = W.got[i] if s then return "x", 1, s[2], 1, true, nil end end GetTradeTargetItemLink = function(i) return W.got[i] and W.got[i][1] end
-- `got` and `gave` are { { link, count }, ... }. `stop`: it is cancelled.
local function Trade(who, got, gave, stop)
 W.units.npc, W.got, W.gave = who, got, {} for i, s in ipairs(gave or {}) do W.gave[i] = s[1] end
 Fire("TRADE_SHOW") Fire("TRADE_ACCEPT_UPDATE", 0, 1) Fire("TRADE_ACCEPT_UPDATE", 1, 1) W.got, W.gave = {}, {} Fire("TRADE_ACCEPT_UPDATE", 0, 0)
 if not stop then Fire("UI_INFO_MESSAGE", 1, "Trade complete.") end W.units.npc = nil Advance(60) end
local function P(name) return NS.db.players[NS.FindPlayer(name)] end
local function Has(name, water, food, what) local p = P(name) eq(p.water, water, what .. ": water") eq(p.food, food, what .. ": food") end
Boot()

Trade(MIRA, {{WATER, 20}}) Has("Mira Dawn", 20, nil, "one stack") eq(NS.FedText(P("Mira Dawn")), "Gave you 20 water", "water alone")
Trade(MIRA, {{WATER, 20}, {WATER, 20}, {BREAD, 20}, {WATER, 4}}) Has("Mira Dawn", 64, 20, "several stacks, and a second trade")
Trade(MIRA, {{SPRING, 1}, {CLOTH, 13}}) Has("Mira Dawn", 65, 20, "a single one, another rank, and cloth")
Trade(MIRA, {{WATER, 20}}, nil, true) Has("Mira Dawn", 65, 20, "a trade that was cancelled")
Trade(MIRA, {}, {{WATER, 5}, {BREAD, 5}}) Has("Mira Dawn", 65, 20, "what you give back")
W.money = 500 Trade(MIRA, {{BREAD, 2}}, {{CLOTH, 5}}) W.money = 0 Has("Mira Dawn", 65, 22, "with money and something from you")
Trade(MIRA, {{Link(999001, "Conjured Moonlit Water"), 10}, {Link(999002, "Conjured Star Cake"), 3}}) Has("Mira Dawn", 75, 25, "ranks not known here")
Trade(MIRA, {{Link(8079, "Herbeigezaubertes Kristallwasser"), 20}, {Link(22895, "Herbeigezauberte Zimtschnecke"), 20}}) Has("Mira Dawn", 95, 45, "another language")
Trade(MIRA, {{Link(159, "Refreshing Spring Water"), 5}, {Link(4540, "Tough Hunk of Bread"), 5}}) Has("Mira Dawn", 95, 45, "from a vendor")
Trade(ROLAND, {{WATER, 20}}) Has("Roland Ironvale", nil, nil, "passed on by a warrior")
Trade(MIRA, {{WATER, 1000}}) eq(NS.FedText(P("Mira Dawn")), "Gave you 1,095 water and 45 food", "in words")

-- Where it shows.
local id = NS.FindPlayer("Mira Dawn") local p = P("Mira Dawn")
-- The numbers and the icons a pill shows, in order.
local function Shown(pill)
 local out, icons = {}, {} for _, r in ipairs(pill.__kids) do if r:IsShown() then
  if r.__kind == "FontString" then out[#out + 1] = r:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "" else icons[#icons + 1] = (r.__atlas or ""):match("\\(water)%.tga") or (r.__atlas or ""):match("\\(food)%.tga") end end end
 return table.concat(out, "/") .. " " .. table.concat(icons, "+") end
NS.OpenPerson(id) Advance(1) local b = NS.ui.banner
eq(b.fed:IsShown(), true, "in the profile") eq(Shown(b.fed), "1,095/45 water+food", "both numbers") eq(b.buffs:IsShown(), false, "no buffs given") eq(b.fed.__points.LEFT[2], b.who, "after the class")
b.fed.__scripts.OnEnter(b.fed) eq(GameTooltip.lines[1], "Gave you 1,095 water and 45 food", "the words when you point at it") eq(NS.ui.personFacts:GetText():find("water", 1, true), nil, "and not twice")
local wide = b.fed.__w p.food = nil NS.OpenPerson(id) eq(Shown(b.fed), "1,095 water", "only water") eq(b.fed.__w < wide, true, "a smaller pill") p.food, p.water = 45, nil NS.OpenPerson(id) eq(Shown(b.fed), "45 food", "only food")
p.water, p.answered = 1095, 2 NS.OpenPerson(id) eq(b.buffs:IsShown(), true, "buffs too") eq(b.fed.__points.LEFT[2], b.buffs, "beside that pill")
-- The hover info: both pills on one row as wide as the two.
local function Hover() W.units.mouseover = MIRA GameTooltip:SetOwner(UIParent) GameTooltip:AddLine("Mira Dawn") W.tooltip(GameTooltip, {guid = MIRA[3]}) W.units.mouseover = nil local out = {} for _, k in ipairs(GameTooltip.__kids) do if k.__kind == "Frame" and k.__h == 18 and k:IsShown() then out[#out + 1] = k end end return out end
local function Row(width) for _, l in ipairs(GameTooltip.lines) do if l:find("spacer:18:" .. width .. "|t", 1, true) then return true end end return false end
Advance(5) local pills = Hover() eq(#pills, 2, "two pills") eq(Shown(pills[2]), "1,095/45 water+food", "the second is the food") eq(pills[2].__points.LEFT[4], pills[1].__w + 6, "next to the first") eq(Row(pills[1].__w + 6 + pills[2].__w), true, "over a row of their size")
p.answered = nil Advance(5) pills = Hover() eq(#pills, 1, "one pill") eq(pills[1].__points.LEFT[4], 0, "at the start") eq(Row(pills[1].__w), true, "over a row of its size") GameTooltip:SetOwner(UIParent) eq(pills[1]:IsShown(), false, "gone with the tooltip")
NS.OpenPerson(NS.FindPlayer("Roland Ironvale")) eq(b.fed:IsShown(), false, "none for others") NS.OpenPerson(id)
local text = NS.CountsText(p) eq(text:find("water.tga.-1,095.-food.tga.-45") ~= nil, true, "as text where there is no pill") eq(NS.CountsText(P("Roland Ironvale")), nil, "nothing for others")
Trade({"Odo", "Pike", "Player-1-Odo", "MAGE", "Gnome", "Alliance", 30}, {{BREAD, 20}}) NS.db.settings.sort = "fed"
local list = NS.ListPlayers("") eq(list[1], id, "the most first") eq(NS.db.players[list[2]].name, "Odo Pike", "then the next") eq(NS.CurrentSort().show(P("Odo Pike")), 20, "the number in the list") eq(NS.CurrentSort().show(P("Roland Ironvale")), 0, "nothing")

-- Trades from before this was counted, also those in a chunk; once only.
local function Forget() for _, p in pairs(NS.db.players) do p.water, p.food = nil, nil end end
for i = 1, NS.CHUNK do NS.Log("s", id, "line " .. i) end eq(#NS.db.chunks, 1, "a chunk") Trade(MIRA, {{WATER, 5}})
Forget() NS.db.schema = 4 local messages = P("Mira Dawn").messages Boot() Has("Mira Dawn", 1100, 45, "past trades") Has("Odo Pike", nil, 20, "everyone's") eq(NS.db.schema, 5, "upgraded") eq(P("Mira Dawn").messages, messages, "other totals stay")
Boot() Has("Mira Dawn", 1100, 45, "not counted twice") NS.db.schema = 2 Boot() Has("Mira Dawn", 1100, 45, "from a much older version")

-- A backup brings the trades along, and importing it twice adds nothing.
local parts = NS.MakeBackup() PlayerJournalDB = nil Boot()
local function Import() local found = NS.ReadParts(parts[1]) return NS.ImportBackup((NS.OpenBackup(found))) end
Import() Has("Mira Dawn", 1100, 45, "imported") Import() Has("Mira Dawn", 1100, 45, "imported twice")
print(n .. " checks passed (water and food)")
