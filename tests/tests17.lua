-- Your own thank-you message: what is sent to whom, how it is seen again, its page, and backups.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local function has(text, part, what) n = n + 1 if not tostring(text):find(part, 1, true) then error(("FAIL %s: no %q in: %s"):format(what, part, tostring(text)), 2) end end
local function Boot() W.events, W.timers = {}, {} Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false) Advance(100) end
local function Click(b) b.__scripts.OnClick(b, "LeftButton") end
W.units.player = {"Hero", "Bright", "Player-1-ME", "WARRIOR", "Human", "Alliance", 24}
Boot()
local own = NS.db.thankYou
eq(own.text, "", "no message at first") eq(own.how, "whisper", "a whisper once there is") eq(own.byWho, false, "one for everyone")

local ANNA = {"Anna", "Lake", "Player-1-L", "PRIEST", "Gnome", "Alliance", 19, sex = 3}
local BRAM = {"Bram", "Oak", "Player-1-B", "MAGE", "NightElf", "Alliance", 20, sex = 2}
local function Id(u) return (NS.FindPlayer(u[1] .. " " .. u[2])) end
local function P(u) return NS.db.players[Id(u)] end
for _, u in ipairs({ANNA, BRAM}) do W.units.target = u Fire("PLAYER_TARGET_CHANGED") Advance(5) end W.units.target = nil
local function Offer(u) Advance(700) NS.OfferThanks(Id(u), "b", "Fortitude", GetTime()) return NS.thanksBox end
local function Press() NS.thanksBox.thank.__scripts.PostClick() end
local function Last() return W.sent[#W.sent] end
local stats = NS.db.stats

-- Without a message: the emote, as before.
local box = Offer(ANNA) eq(box.thank.__attr.type, "macro", "the emote") eq(box.thank.__attr.macrotext, "/thank Anna Lake", "its command") eq(box.says:GetText(), "", "nothing to read") eq(box.__h, 84, "its size") Press() eq(#W.sent, 0, "nothing in chat")
Chat("TEXT_EMOTE", "You thank Anna.", "Hero Bright", "Player-1-ME") eq(stats.thanksSent, 1, "seen")

-- A whisper, which needs no word of thanks to count.
own.text = "  Nice one, {name}! "
box = Offer(ANNA) eq(box.thank.__attr.type, nil, "no emote then") has(box.says:GetText(), "Whisper: Nice one, Anna!", "shown before") eq(box.__h > 84, true, "with room for it")
own.text = "Changed" Press() eq(Last(), "WHISPER Anna Lake: Nice one, Anna!", "what was shown is sent") eq(box:IsShown(), false, "the box goes")
Chat("WHISPER_INFORM", "Nice one, Anna!", "Anna Lake", "Player-1-L") eq(stats.thanksSent, 2, "seen") Advance(4) eq(stats.thanksFailed, 0, "no failure")
Chat("WHISPER_INFORM", "see you", "Anna Lake", "Player-1-L") eq(stats.thanksSent, 2, "other whispers are not")
Offer(ANNA) Press() Chat("WHISPER_INFORM", "hello", "Bram Oak", "Player-1-B") eq(stats.thanksSent, 2, "nor to someone else") Advance(4) eq(stats.thanksFailed, 1, "then it failed") has(W.prints[#W.prints], "offline", "and why")
-- Say and emote.
own.how = "say" Offer(ANNA) has(box.says:GetText(), "Say: Changed", "says how") Press() eq(Last(), "SAY: Changed", "said") Chat("SAY", "Changed", "Hero Bright", "Player-1-ME") eq(stats.thanksSent, 3, "seen") has(NS.db.tail[#NS.db.tail], ";s;", "saved as said")
own.how = "emote" Offer(ANNA) Press() eq(Last(), "EMOTE: Changed", "emoted") Chat("EMOTE", "Changed", "Hero Bright", "Player-1-ME") eq(stats.thanksSent, 4, "seen") has(NS.db.tail[#NS.db.tail], ";p" .. Id(ANNA) .. ";E;", "saved with them")
-- With words not saved it counts too.
NS.db.settings.words = false own.how = "whisper" Offer(ANNA) Press() Chat("WHISPER_INFORM", "Changed", "Anna Lake", "Player-1-L") eq(stats.thanksSent, 5, "without words") NS.db.settings.words = true
-- Someone deleted while the box is up, or right after the click.
W.units.target = {"Gone", "Soon", "Player-1-G", "MAGE", "Human", "Alliance", 5} Fire("PLAYER_TARGET_CHANGED") W.units.target = nil local gone = NS.FindPlayer("Gone Soon") Advance(700) NS.OfferThanks(gone, "b", "x", GetTime()) NS.DeletePlayer(gone) Press() Chat("SAY", "hm", "Hero Bright", "Player-1-ME") Advance(4)

-- By class, race and gender.
own.text = "All"
own.lines = {{gender = "female", text = "G"}, {race = "Gnome", text = "R"}, {class = "PRIEST", text = "C"}, {race = "Gnome", gender = "female", text = "RG"}, {class = "MAGE", text = "M {NAME}"}, {text = "nobody"}, {class = "PRIEST", gender = "female", text = " "}}
NS.SortThankYou()
local order = "" for _, l in ipairs(own.lines) do order = order .. l.text .. "|" end eq(order, " |RG|C|M {NAME}|R|G|nobody|", "the order")
eq(NS.ThankYouFor(P(ANNA)), "All", "off: the one for everyone") own.byWho = true
local text, from, fitting = NS.ThankYouFor(P(ANNA)) eq(text, "RG", "two beat one; no text, no fit") eq(from, own.lines[2], "that line") eq(fitting, 5, "how many, with the one for everyone")
eq(NS.ThankYouFor(P(BRAM)), "M Bram", "class")
eq(NS.ThankYouFor({name = "New Face"}), "nobody", "nothing known: the line for everyone") table.remove(own.lines) eq(NS.ThankYouFor({name = "New Face"}), "All", "without it, the message for everyone else") eq(NS.ThankYouFor({name = "New Face", class = "PRIEST"}), "C", "only the class")
table.remove(own.lines, 2) eq(NS.ThankYouFor(P(ANNA)), "C", "class first") table.remove(own.lines, 2) eq(NS.ThankYouFor(P(ANNA)), "R", "then race") own.text = "" eq(NS.ThankYouFor({name = "New Face"}), nil, "no message for the others: the emote")

-- The page.
own.text, own.byWho, own.lines, own.how = "", false, {}, "whisper" P(ANNA).buffs = 2
PlayerJournal_Toggle() local ui = NS.ui Click(ui.gear) local o = ui.options local page = o.thankYou
eq(page:IsShown(), false, "closed") Click(o.rows.thanks.button) eq(page:IsShown(), true, "opens") eq(o.main:IsShown(), false, "in place of the options") eq(NS.db.settings.thanks, true, "without switching the option")
has(page.example.text:GetText(), "You thank Anna.", "the emote") page.message.box:SetText("Hi ") Click(page.message.name) eq(own.text, "Hi {name}", "typed is kept") has(page.example.text:GetText(), "To [Anna Lake]: Hi Anna", "seen at once")
Click(page.message.ways.say) eq(own.how, "say", "say") has(page.example.text:GetText(), "[Hero Bright] says: Hi Anna", "looks so") Click(page.message.ways.emote) has(page.example.text:GetText(), "Hero Bright Hi Anna", "emote") has(page.message.note:GetText(), "in front", "its note") Click(page.message.ways.whisper)
eq(page.lines.list:IsShown(), false, "no lines") Click(page.lines.switch) eq(own.byWho, true, "on") eq(#own.lines, 1, "with a first line") eq(page.lines.list:IsShown(), true, "shown") has(page.message.title:GetText(), "everyone else", "the other is for the rest")
local function Row(i) return page.lines.list.__rows[i] end
local function Pick(menu, label) for _, item in ipairs(menu:Menu()) do if item[1] == label then return end end error("no " .. label) end
local function Choose(menu, label) Pick(menu, label) local set menu.__menu(menu, {CreateRadio = function(_, t, _, f) if t == label then set = f end end}) set() end
Row(1).box:SetText("Mage!") Choose(Row(1).menus[1], "Mage") eq(own.lines[1].class, "MAGE", "class chosen") has(page.example.about:GetText(), "Female Gnome Priest. None", "nobody fits")
Click(page.lines.add) Row(2).box:SetText("Small one") Choose(Row(2).menus[2], "Undead") eq(own.lines[2].race, "Scourge", "the game's name") Choose(Row(2).menus[2], "Gnome") has(page.example.text:GetText(), "Small one", "fits") eq(Row(2).fill:IsShown(), true, "lit") eq(Row(1).fill:IsShown(), false, "only that one")
Choose(Row(2).menus[3], "Female") eq(own.lines[1].text, "Small one", "moves up") eq(Row(1).box:GetText(), "Small one", "on the page too") Choose(Row(1).menus[3], "Any gender") eq(own.lines[2].text, "Small one", "and down")
for _, label in ipairs({"Warrior", "Paladin", "Priest", "Shaman", "Druid", "Rogue", "Mage", "Warlock", "Hunter"}) do Pick(Row(1).menus[1], label) n = n + 1 end
-- The test buttons: in your chat only.
local sent = #W.sent local function Test(b) Click(b) return (W.prints[#W.prints]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
has(Test(page.message.test), "Test, not sent: To [Anna Lake]: Hi Anna", "the one for everyone, though a line fits her") Click(page.message.ways.say) has(Test(page.message.test), "[Hero Bright] says: Hi Anna", "said") Click(page.message.ways.whisper)
own.text = " " has(Test(page.message.test), "You thank Anna.", "without a message") own.text = "Hi {name}"
has(Test(Row(2).test), "To [Anna Lake]: Small one", "a line") has(Test(Row(1).test), "To [Anna Lake]: Mage!", "no mage has helped yet") P(BRAM).buffs = 1 has(Test(Row(1).test), "To [Bram Oak]: Mage!", "someone it is for") P(BRAM).buffs = nil
Row(2).box:SetText(" ") has(Test(Row(2).test), "no message yet", "no text") Row(2).box:SetText("Small one") Click(page.lines.add) has(Test(Row(3).test), "no message yet", "a new line") Row(3).box:SetText("Hey") has(Test(Row(3).test), "To [Anna Lake]: Hey", "nothing chosen: for everyone") Click(Row(3).remove) eq(#W.sent, sent, "nothing is sent")
Click(Row(1).remove) eq(#own.lines, 1, "removed") eq(own.lines[1].text, "Small one", "the right one") for _ = 1, 20 do Click(page.lines.add) end eq(page.lines.list.__h, 6 * 31, "a long list scrolls") eq(page.lines.list.__scrolled, 21, "to the new line")
Click(page.back) eq(o.main:IsShown(), true, "back") eq(page:IsShown(), false, "closed") Click(o.rows.thanks.button) Click(ui.gear) Click(ui.gear) eq(o.main:IsShown(), true, "the gear opens the options") Click(o.rows.thanks.button) Click(ui.frame.Tabs[2]) eq(o:IsShown(), false, "a tab leaves it")
for id in pairs(NS.db.players) do NS.db.players[id].buffs = nil end Click(ui.gear) Click(o.rows.thanks.button) has(page.example.about:GetText(), "Female Gnome Priest", "an example for who never was buffed")

-- A box on screen follows every change of the message.
own.text, own.how, own.byWho, own.lines = "Old", "whisper", false, {} box = Offer(ANNA) local showing = box.showing
page.message.box:SetText("New {name}") has(box.says:GetText(), "Whisper: New Anna", "typed") Click(page.message.ways.say) has(box.says:GetText(), "Say: New Anna", "how") eq(box.showing, showing, "its time goes on")
Click(page.lines.switch) Row(1).box:SetText("For all") has(box.says:GetText(), "Say: For all", "a line with nothing chosen") Choose(Row(1).menus[1], "Mage") has(box.says:GetText(), "New Anna", "no longer for her") Choose(Row(1).menus[1], "Priest") Press() eq(Last(), "SAY: For all", "sent as shown") Chat("SAY", "For all", "Hero Bright", "Player-1-ME")
Click(Row(1).remove) Offer(ANNA) page.message.box:SetText("") eq(box.thank.__attr.type, "macro", "emptied: the emote") eq(box.says:GetText(), "", "nothing to read") eq(box.__h, 84, "small again") page.message.box:SetText("Back") eq(box.thank.__attr.type, nil, "and back") NS.Thanked(Id(ANNA)) eq(box:IsShown(), false, "closed") page.message.box:SetText("Later") eq(box:IsShown(), false, "stays closed")
-- The game tells the class of someone a moment after their buff.
own.byWho, own.how, own.lines = true, "whisper", {{class = "MAGE", text = "Mage!"}} local mia = NS.GetPlayer("Mia Dale", "Player-1-M", "buff") NS.RefreshPlayer(mia, "Player-1-M") NS.OfferThanks(mia, "b", "Intellect", GetTime()) has(box.says:GetText(), "Later", "class not known yet")
W.known = {["Player-1-M"] = {"Mia", "Dale", "Player-1-M", "MAGE", "Gnome", "Alliance", 20}} Advance(4) eq(NS.db.players[mia].class, "MAGE", "told") has(box.says:GetText(), "Mage!", "the line for mages") Press() eq(Last(), "WHISPER Mia Dale: Mage!", "is sent") W.known = nil

-- A new journal takes it over from a backup; rubbish stays out.
own.text, own.how, own.lines = "Hey {name}", "say", {{class = "MAGE", gender = "male", text = "Yo"}, {class = "x y", race = 5, gender = "no", text = "|cffff0000|"}, "junk"}
local part = NS.MakeBackup()[1] PlayerJournalDB = nil W.asks = true Boot() eq(NS.db.thankYou.text, "", "a new one") eq(NS.db.ask, true, "asks")
local backup = NS.OpenBackup(NS.ReadParts(part)) NS.ImportBackup(backup) own = NS.db.thankYou eq(own.text, "Hey {name}", "the message") eq(own.how, "say", "how") eq(own.byWho, true, "advanced") eq(#own.lines, 2, "the lines") eq(own.lines[1].class .. own.lines[1].gender .. own.lines[1].text, "MAGEmaleYo", "whole") eq(own.lines[2].class or own.lines[2].race or own.lines[2].gender, nil, "only right values") eq(own.lines[2].text, "", "no codes")
own.text = "Mine" NS.ImportBackup(NS.OpenBackup(NS.ReadParts(part))) eq(NS.db.thankYou.text, "Mine", "a journal of its own keeps its message")
print(n .. " checks passed (your thank-you)")
