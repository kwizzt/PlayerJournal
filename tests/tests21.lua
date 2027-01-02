-- Asking a mage for water and food: the button beside the target, the box, the page. Run by run.py.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local function has(s, t, what) n = n + 1 if not (s or ""):find(t, 1, true) then error(("FAIL %s: %q not in %q"):format(what, t, tostring(s)), 2) end end
local function Boot() W.events, W.timers = {}, {} PlayerJournalAskButton = nil Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", false, true) Advance(3) end
local function Link(id, name) return "|cnIQ1:|Hitem:" .. id .. "::::::::24:::::|h[" .. name .. "]|h|r" end
local WATER, BREAD, CLOTH, VENDOR = Link(2136, "Conjured Purified Water"), Link(1113, "Conjured Bread"), Link(2589, "Linen Cloth"), Link(159, "Refreshing Spring Water")
local function Unit(name, class, level, side) local f, s = name:match("(%S+) (%S+)") return {f, s, "Player-1-" .. f, class, "Human", side or "Alliance", level} end
local MIRA, ODO, ROLAND = Unit("Mira Dawn", "MAGE", 25), Unit("Odo Pike", "MAGE", 28), Unit("Roland Ironvale", "WARRIOR", 24)
local function Me(class, level) W.units.player = {"Hero", "Bright", "Player-1-ME", class, "Human", "Alliance", level or 26} end
local function Target(u) W.units.target = u Fire("PLAYER_TARGET_CHANGED") end
local function Bags(...) W.bags = {...} Fire("BAG_UPDATE_DELAYED") end
local function B() return PlayerJournalAskButton end
local function Shown() return B() ~= nil and B():IsShown() end
local function Look() return B().icon.__atlas:match("ask(%a+)%.tga") end
local function Click(b, mouse) b.__scripts.OnClick(b, mouse or "LeftButton") end
local function Sent() local s = table.concat(W.sent, "\n") W.sent = {} return s end
local function Plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Tip() B().__scripts.OnEnter(B()) return Plain(table.concat(GameTooltip.lines, "\n")) end
local function Wait() Advance(301) end
Me("PRIEST") Boot()

-- When it shows, and what it says.
Target(ROLAND) eq(Shown(), false, "no mage") eq(B(), nil, "not even made") Target(MIRA) eq(Shown(), true, "a mage") eq(Look(), "both", "both to start with")
eq(B().__points.LEFT[2], TargetFrame, "beside the target") has(Tip(), "Whisper: Hi Mira! Could I get 2 stacks of water and 1 stack of food when you have a moment?", "the whisper") has(Tip(), "You have no water and no food", "what you have")
Bags({WATER, 6}, {CLOTH, 20}, {VENDOR, 20}) has(Tip(), "2 stacks of water and 1 stack of food", "the rest in full stacks") has(Tip(), "You have 6 water and no food", "only what is conjured")
Bags({WATER, 20}, {WATER, 5}) has(Tip(), "get 1 stack of water and 1 stack of food when", "one stack is enough") Bags({WATER, 20}, {WATER, 20}) has(Tip(), "get 1 stack of food when", "leaves out what there is enough of") eq(Look(), "both", "the look is the mode")
Bags({WATER, 20}, {WATER, 20}, {BREAD, 20}) eq(Shown(), false, "enough of both") Bags() eq(Shown(), true, "short again")
Target(nil) eq(Shown(), false, "no target") Target(Unit("Zed Grim", "MAGE", 25, "Horde")) eq(Shown(), false, "the other side") Target(Unit("Hero Bright", "MAGE", 25)) eq(Shown(), false, "yourself")
Target(Unit("Low Ly", "MAGE", 15)) eq(Shown(), false, "11 below") Target(Unit("Low Er", "MAGE", 16)) eq(Shown(), true, "10 below") local dead = Unit("De Ad", "MAGE", 25) dead.dead = true Target(dead) eq(Shown(), false, "a dead mage")
Target(MIRA) W.dead = true Fire("PLAYER_DEAD") eq(Shown(), false, "you are dead") W.dead = false Fire("PLAYER_UNGHOST") eq(Shown(), true, "alive") Target(Unit("Unk Nown", "MAGE", -1)) eq(Shown(), true, "level not known")
Target(MIRA) Fire("PLAYER_REGEN_DISABLED") eq(Shown(), false, "a fight starts") W.combat = true Target(ODO) Bags({CLOTH, 1}) eq(Shown(), false, "during it") W.combat = false Fire("PLAYER_REGEN_ENABLED") eq(Shown(), true, "after it")
W.units.target = Secret and {npc = true} Fire("PLAYER_TARGET_CHANGED") eq(Shown(), false, "a creature")
Me("PRIEST", 8) Target(Unit("Be Ginner", "MAGE", 5)) has(Tip(), "get 2 stacks of water when", "no food below level 6") Target(Unit("New Bie", "MAGE", 3)) eq(Shown(), false, "nothing below level 4") Me("PRIEST")

-- The three modes, from the menu.
Target(MIRA) Bags({WATER, 20}, {WATER, 20}) Click(B(), "RightButton") eq(W.context.on, "Both", "marked in the menu") W.context["Water only"]() eq(NS.AskMode(), "water", "water only") eq(Shown(), false, "enough water, food is not looked at")
Bags({BREAD, 3}) eq(Shown(), true, "short of water") eq(Look(), "water", "its look") has(Tip(), "get 2 stacks of water when", "asks for water") eq(Tip():find("food"), nil, "no word of food")
Click(B(), "RightButton") eq(W.context.on, "Water only", "marked") W.context["Food only"]() eq(Look(), "food", "the look changes at once") has(Tip(), "get 1 stack of food when", "asks for food") has(Tip(), "You have 3 food", "and has") Bags({BREAD, 20}) eq(Shown(), false, "enough food, water is not looked at") Bags()
eq(Sent(), "", "nothing sent so far")

-- A click sends it, once.
Click(B()) eq(Sent(), "WHISPER Mira Dawn: Hi Mira! Could I get 1 stack of food when you have a moment?", "sent") eq(Look(), "done", "a check") eq(Tip(), "You asked Mira Dawn", "says so") Click(B()) eq(Sent(), "", "not twice")
Target(ODO) eq(Look(), "food", "another mage meanwhile") has(Tip(), "Ask Odo Pike", "asks that one") Target(MIRA) eq(Look(), "done", "still") Advance(4) eq(Shown(), false, "gone") Target(nil) Target(MIRA) eq(Shown(), false, "for this mage") Target(ODO) eq(Shown(), true, "not for others") Target(MIRA) Wait() eq(Shown(), true, "after five minutes")
-- Where addons may not send: into the chat box.
W.locked = true has(Tip(), "then press Enter", "says so") Click(B()) Advance(1) eq(Sent(), "", "the addon sends nothing") eq(W.chatBox:GetText(), "/w Mira Dawn Hi Mira! Could I get 1 stack of food when you have a moment?", "in the chat box") eq(Shown(), false, "gone without a check") W.locked = false Wait()

-- Moving it.
B().__scripts.OnDragStart(B()) B().__scripts.OnDragStop(B()) eq(B().__points.CENTER[4], 500, "stays where you put it") eq(B().__points.LEFT, nil, "and not beside the target") Boot() Target(MIRA) eq(B().__points.CENTER[4], 500, "also after a reload") eq(NS.AskMode(), "food", "so does the mode")
NS.ResetAskPlace() eq(B().__points.LEFT[2], TargetFrame, "back") ElvUF_Target = CreateFrame("Frame") Boot() Target(MIRA) eq(B().__points.LEFT[2], ElvUF_Target, "ElvUI's target frame") ElvUF_Target = nil

-- Each character its own; warriors and rogues start with food, and a mage is not offered any.
W.units.player = {"Brute", "Bright", "Player-1-ME2", "WARRIOR", "Human", "Alliance", 26} Boot() eq(NS.AskMode(), "food", "a warrior") NS.SetAskMode("both") Me("PRIEST") Boot() NS.SetAskMode("both") Me("MAGE") Target(MIRA) eq(Shown(), false, "you are a mage") Me("PRIEST")

-- The box.
Target(nil) Boot() SlashCmdList.PLAYERJOURNAL("water") local box = NS.askBox eq(box:IsShown(), true, "opens") has(box.title:GetText(), "No mage in your group", "nobody") eq(box.ask:IsEnabled(), false, "cannot ask") Target(MIRA) has(Plain(box.title:GetText()), "Ask Mira Dawn for water and food", "fills in") eq(box.ask:IsEnabled(), true, "can ask") eq(box.other:IsShown(), false, "only one")
Target(nil) W.group, W.members, W.units.party1, W.units.party2, W.units.party3 = true, 4, ROLAND, MIRA, ODO NS.GetPlayer("Odo Pike", ODO[3], "trade") NS.db.players[NS.FindPlayer("Odo Pike")].water = 60 Fire("GROUP_ROSTER_UPDATE")
has(box.title:GetText(), "Odo Pike", "who gave most") has(box.about:GetText(), "Gave you 60 water before", "how much") eq(box.other.text:GetText(), "Other mage (1)", "one more") Click(box.other) has(box.title:GetText(), "Mira Dawn", "the other") Click(box.other) has(box.title:GetText(), "Odo Pike", "and back")
Click(box.modes.water) has(Plain(box.title:GetText()), "for water", "the mode in the title") has(box.says:GetText(), "get 2 stacks of water when", "and the whisper") Bags({WATER, 20}, {WATER, 20}) eq(Plain(box.ask.text:GetText()), "Ask anyway", "enough") has(box.have:GetText(), "You have 40 water, which is enough", "says so") has(box.says:GetText(), "get 2 stacks of water when", "the full amount") Bags()
W.locked = true Click(box.modes.both) eq(Plain(box.ask.text:GetText()), "Write it in chat", "blocked") W.locked = false Click(box.modes.both) Click(box.ask) eq(Sent(), "WHISPER Odo Pike: Hi Odo! Could I get 2 stacks of water and 1 stack of food when you have a moment?", "asked") eq(box:IsShown(), false, "closes") Target(ODO) eq(Shown(), false, "the button knows") PlayerJournal_AskForWater() eq(box:IsShown(), true, "the key") PlayerJournal_AskForWater() eq(box:IsShown(), false, "closes it too")
ODO.offline = true PlayerJournal_AskForWater() has(box.title:GetText(), "Mira Dawn", "not one who is offline") box:Hide() ODO.offline = nil
-- The menu of a unit.
local function Entry(unit) for _, i in ipairs(W.menus.MENU_UNIT_PARTY({unit = unit})) do if i[1]:find("Ask for", 1, true) then return i end end end
eq(Entry("party1"), nil, "a warrior has no entry") has(Entry("party2")[1], "Ask for water and food", "a mage has") NS.SetAskMode("food") has(Entry("party2")[1], "Ask for food", "as the mode says") Target(ODO) Entry("party2")[2]() has(box.title:GetText(), "Mira Dawn", "asks the one clicked") Target(MIRA) Target(ODO) has(box.title:GetText(), "Odo Pike", "until you target another") box:Hide() NS.SetAskMode("both")
W.group, W.members, W.units.party1, W.units.party2, W.units.party3 = false, 0 Fire("GROUP_ROSTER_UPDATE") Advance(5)

-- The page.
Wait() Target(MIRA) NS.OpenAskOptions() local options = NS.ui.options local ask, switch = options.ask, options.rows.askButton local page = {amounts = ask.askAmounts, words = ask.askWords, example = ask.askExample} eq(page.amounts:IsVisible() and page.words:IsVisible() and page.example:IsVisible() and switch:IsVisible(), true, "all on one page") local water, food = page.amounts.boxes.water, page.amounts.boxes.food eq(water:GetText(), "2", "amounts") eq(water.unit:GetText(), "stacks", "in stacks") eq(food.unit:GetText(), "stack", "one") has(page.example.text:GetText(), "To [Mira Dawn]: Hi Mira! Could I get 2 stacks of water", "how it looks")
local function Type(b, text) b:SetFocus() b.__text = text b.__scripts.OnTextChanged(b, true) end
Type(water, "5") has(page.example.text:GetText(), "get 5 stacks of water and 1 stack of food", "another amount") has(Tip(), "get 5 stacks of water", "the button too") Type(water, "") eq(water:GetText(), "", "empty while you type") has(page.example.text:GetText(), "get 1 stack of food", "none") water:ClearFocus() eq(water:GetText(), "0", "then 0") Type(food, "0") has(page.example.text:GetText(), "Nothing is asked for", "nothing at all") eq(Shown(), false, "no button") PlayerJournal_AskForWater() eq(box.ask:IsEnabled(), false, "nothing to ask") has(box.have:GetText(), "Nothing to ask for", "says why") box:Hide()
Type(food, "1") food:ClearFocus() Type(water, "2") water:ClearFocus() eq(page.words.box:GetText(), NS.ASK_TEXT, "the usual words") eq(NS.db.askText, "", "not saved") page.words.box:SetFocus() page.words.box:SetText("") eq(page.words.box:GetText(), "", "cleared") page.words.box:ClearFocus() eq(page.words.box:GetText(), NS.ASK_TEXT, "and back") page.words.box:SetText("{NAME}, {what} pls {x}") has(Tip(), "Whisper: Mira, 2 stacks of water and 1 stack of food pls {x}", "your words") page.words.box:SetText("  ") has(Tip(), "Hi Mira! Could I", "the usual ones when empty") page.words.box:SetText("{what}?")
-- Its test button.
Click(page.words.test) has(Plain(W.prints[#W.prints]), "Test, not sent: To [Mira Dawn]: 2 stacks of water and 1 stack of food?", "in your chat") eq(Sent(), "", "nobody gets it") eq(Shown(), true, "the mage can still be asked") Type(water, "0") Type(food, "0") Click(page.words.test) has(W.prints[#W.prints], "Nothing is asked for", "nothing to show") Type(water, "2") Type(food, "1") water:ClearFocus() food:ClearFocus()
eq(switch.button:IsShown(), false, "nothing to put back") B().__scripts.OnDragStop(B()) eq(switch.button:IsShown(), true, "after moving it") Click(switch.button) eq(NS.db.askPlace, nil, "put back") Click(switch) eq(Shown(), false, "switched off") eq(switch.box:GetChecked(), false, "unchecked") Target(ODO) Target(MIRA) eq(Shown(), false, "stays off") Click(switch) eq(Shown(), true, "on again")
for mode, b in pairs(page.amounts.modes) do Click(b) eq(NS.AskMode(), mode, "the choice") end NS.SetAskMode("both") eq(options.sections[5].used <= 515, true, "fits") Click(options.back) eq(options:IsShown(), false, "back to the journal")

-- The size of a stack is the game's.
W.stackSize = 10 Bags({WATER, 10}, {WATER, 4}) NS.db.askText = "" Target(ODO) Target(MIRA) has(Tip(), "get 1 stack of water and 1 stack of food", "stacks of ten") Bags({WATER, 20}, {BREAD, 10}) eq(Shown(), false, "two of them are enough") W.stackSize = nil Bags() NS.db.askText = "{what}?"

-- After the trade: the thank-you box.
W.got, W.gave, W.money = {{WATER, 20}, {WATER, 20}, {BREAD, 20}}, {}, 0 GetTradeTargetItemInfo = function(i) local s = W.got[i] if s then return "x", 1, s[2], 1, true end end GetTradeTargetItemLink = function(i) return W.got[i] and W.got[i][1] end
local function Trade(u) W.units.npc = u Fire("TRADE_SHOW") Fire("TRADE_ACCEPT_UPDATE", 1, 1) Fire("UI_INFO_MESSAGE", 1, "Trade complete.") W.units.npc = nil end
Trade(MIRA) local thanks = NS.thanksBox eq(thanks:IsShown(), true, "offers thanks") has(Plain(thanks.title:GetText()), "Mira Dawn gave you water and food", "for what") has(thanks.text:GetText(), "40 water and 20 food", "how much") Advance(40)
W.got = {{CLOTH, 5}} Trade(ODO) eq(thanks:IsShown(), false, "not for cloth") NS.db.settings.thanks = false W.got = {{WATER, 5}} Trade(ODO) eq(thanks:IsShown(), false, "not when switched off")

-- A backup brings the words, the mode and the amounts to a new installation.
NS.SetAskMode("water") NS.SetAskAmount("water", 3) local parts = NS.MakeBackup() PlayerJournalDB = nil W.asks = true Boot() NS.db.ask = true local found = NS.ReadParts(parts[1]) NS.ImportBackup((NS.OpenBackup(found)))
eq(NS.db.askText, "{what}?", "the words") eq(NS.AskMode(), "water", "the mode") eq(NS.AskAmount("water"), 3, "the amount") eq(NS.AskAmount("food"), 1, "the usual")
-- Amounts from before they were in stacks: in the journal, and in a backup of that time.
local function Old(water, food) local c = NS.char c.askWaterStacks, c.askFoodStacks, c.askWater, c.askFood = nil, nil, water, food end
for _, v in ipairs{{40, 20, 2, 1}, {50, 1, 3, 1}, {0, 999, 0, 50}, {nil, 60, 2, 3}, {nil, nil, 2, 1}} do Old(v[1], v[2]) Boot() eq(NS.AskAmount("water"), v[3], "water") eq(NS.AskAmount("food"), v[4], "food") eq(NS.char.askWater or NS.char.askFood, nil, "the old ones are gone") Boot() eq(NS.AskAmount("water"), v[3], "only once") end
Old(100, 0) local parts = NS.MakeBackup() PlayerJournalDB = nil Boot() NS.ImportBackup((NS.OpenBackup(NS.ReadParts(parts[1])))) eq(NS.AskAmount("water"), 5, "from an old backup") eq(NS.AskAmount("food"), 0, "none stays none") eq(NS.char.askWater, nil, "nothing old comes along")
print(n .. " checks passed (asking for water and food)")
