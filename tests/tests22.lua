-- When you last saw and first met someone: the cards on the profile and the lines in the hover info. Run by run.py.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
W.units.player = {"Hero", "Bright", "Player-1-ME", "PRIEST", "Human", "Alliance", 24} Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", false, true) Advance(3)
local function Id(name) return (NS.FindPlayer(name)) end
local function See(name) local f, s = name:match("(%S+) (%S+)") W.units.target = {f, s, "Player-1-" .. f, "MAGE", "Human", "Alliance", 20} Fire("PLAYER_TARGET_CHANGED") W.units.target = nil Advance(3) return Id(name) end
local function Plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-(%a+)%.tga:14|t", "(%1)")) end
local function Lines(id) local all, out = NS.JournalLines(id), {} for _, l in ipairs(all) do l = Plain(l) if l:find("^%(clock%)") or l:find("^%(flag%)") then out[#out + 1] = l end end return table.concat(out, "; ") end
local function Card(c) return table.concat({c.label.__text, c.time.__text, c.place.__text}, "; ") end
local HOUR, DAY = 3600, 86400
-- the words
local function Ago(s) return NS.AgoInWords(W.now - s) end
eq(Ago(0), "Just now", "now") eq(Ago(60), "1 minute ago", "one") eq(Ago(59 * 60), "59 minutes ago", "minutes") eq(Ago(HOUR), "1 hour ago", "an hour") eq(Ago(DAY), "1 day ago", "a day") eq(Ago(59 * DAY), "59 days ago", "days")
local dec = os.time({year = 2025, month = 12, day = 7, hour = 9, min = 5}) eq(NS.Date(dec), "Dec 7, 2025", "a date") eq(Ago(60 * DAY), NS.Date(W.now - 60 * DAY), "long ago is a date")
-- just met
W.zone, W.sub = "Elwynn Forest", "Goldshire" Fire("ZONE_CHANGED_NEW_AREA") Advance(3)
local anna = See("Anna Test") local p = NS.db.players[anna] PlayerJournal_Toggle() NS.OpenPerson(anna) Advance(1) local ui = NS.ui
eq(Card(ui.lastCard), "Last seen; Just now; Goldshire, Elwynn Forest", "last seen") eq(Card(ui.firstCard), "First met; Just now; Goldshire, Elwynn Forest", "first met")
eq(Lines(anna), "(flag) Just now  Goldshire, Elwynn Forest", "one line on the first visit")
-- met long ago, seen before this visit
p.first, p.prev, p.prevPlace, p.levels = dec, W.now - 2 * HOUR, p.lastPlace, {dec, 12} NS.OpenPerson(anna) Advance(1)
eq(Card(ui.firstCard), "First met; Dec 7, 2025; Goldshire, Elwynn Forest", "a date") eq(ui.firstCard.level.__text, "at level 12", "the level then")
eq(Lines(anna), "(clock) 2 hours ago  Goldshire, Elwynn Forest; (flag) Dec 7, 2025  Goldshire, Elwynn Forest", "both lines")
ui.firstCard.__scripts.OnEnter(ui.firstCard) eq(GameTooltip.lines[1], "Dec 7, 2025 at 09:05\nGoldshire, Elwynn Forest", "the exact time")
-- heard from since
p.prev, p.prevPlace, p.prevFar = W.now - 2 * DAY, nil, true p.lastPlace, p.far = nil, true NS.OpenPerson(anna) Advance(1)
eq(Card(ui.lastCard), "Last heard from; Just now; In chat or by mail", "heard from") eq(Lines(anna):match("^[^;]+"), "(clock) 2 days ago  last heard from, in chat or by mail", "in words")
-- never met
Chat("WHISPER", "hi", "Berta Test", "Player-1-Berta") Advance(5) local berta = Id("Berta Test") NS.OpenPerson(berta) Advance(1)
eq(Card(ui.firstCard), "First contact; Just now; By whisper", "first contact") eq(ui.firstCard.level.__text, "", "the level of the one before is gone") eq(Lines(berta), "(flag) Just now  first contact, by whisper", "in words")
NS.db.players[berta].why = "mail" eq(Lines(berta), "(flag) Just now  first contact, by mail", "by mail")
-- no place known, a name from before
p.firstPlace, p.lastPlace, p.far, p.prevFar, p.formerly = nil, nil, nil, nil, "Anna Old" NS.OpenPerson(anna) Advance(1)
eq(Card(ui.firstCard), "First met; Dec 7, 2025; Place not known", "no place") eq(Card(ui.lastCard), "Last seen; Just now; Place not known", "nor here") eq(Lines(anna), "(clock) 2 days ago  last seen; (flag) Dec 7, 2025  first met", "the label instead")
eq(ui.personFacts.__text, "Formerly Anna Old\nNo shared runs yet", "the facts below")
-- The hover info in its two layouts: every row with its height, "~" for a space.
local g = GameTooltip
local function Hover(id, before) local p = NS.db.players[id] g:SetOwner() g.lines = before or {"Name", "Alliance"} W.tooltip(g, {guid = p.guid})
 local out = {} for i = 3, #g.lines do local l = g.lines[i] out[#out + 1] = l == " " and "~" .. g:GetLeftLine(i):GetFontObject().size or l:find("spacer:16") and "TITLE" or l:find("spacer:18") and "PILLS" or Plain(l) .. (g.rights[i] and " > " .. Plain(g.rights[i]) or "") end return table.concat(out, "; ") end
local function Pills() local c = 0 for _, k in ipairs(g.__kids) do if k.__kind == "Frame" and k:IsShown() then c = c + 1 end end return c end
local cara = See("Cara Test") local c = NS.db.players[cara]
eq(NS.db.settings.roomyHover, true, "starts roomy")
eq(Hover(cara), "~5; TITLE; ~4; (flag) Just now > Elwynn Forest; ~4; ~10", "just met: one group, no empty space for the others") eq(Pills(), 0, "no pills")
c.first, c.prev, c.prevPlace, c.note, c.kills, c.answered, c.water = dec, W.now - 2 * HOUR, c.lastPlace, "Nice.", 2, 3, 40 NS.ToggleTag(cara, "friend") NS.SetLabel(cara, "crafter", true) Advance(2)
local full = Hover(cara) eq(full:gsub("|A.-|a", "*"), "~5; TITLE; ~4; * Friend; ~4; |TInterface\\AddOns\\PlayerJournal\\label.tga:13|t crafter; ~4; \"Nice.\"; ~8; (clock) 2 hours ago > Elwynn Forest; (flag) Dec 7, 2025 > Elwynn Forest; ~8; You killed them 2 times; ~4; PILLS; ~4; ~10", "three groups") eq(Pills(), 2, "both pills")
g:SetOwner() eq(Pills(), 0, "gone with the tooltip")
c.kills = nil Advance(2) assert(Hover(cara):find("Elwynn Forest; ~8; PILLS; ~4; ~10", 1, true), "pills alone are the third group")
c.prevPlace, c.prevFar, c.why, c.firstPlace = nil, true, "whisper", nil Advance(2) full = Hover(cara) assert(full:find("2 hours ago > In chat or by mail", 1, true) and full:find("2025 > By whisper", 1, true), full)
c.prevFar, c.why = nil, "target" Advance(2) full = Hover(cara) assert(full:find("2 hours ago > Last seen", 1, true) and full:find("2025 > First met", 1, true), full)
for _, rows in ipairs{{"Name", Secret()}, {Secret(), Secret()}} do assert(Hover(cara, rows):find("~10$"), "with hidden text") end
NS.db.settings.roomyHover = false full = Hover(cara) eq(full:find("> ", 1, true), nil, "the other layout at once") assert(full:find("PILLS; (clock) 2 hours ago", 1, true), full) eq(Pills(), 2, "pills there too") NS.db.settings.roomyHover = true
-- the choice in the options
NS.ui.gear.__scripts.OnClick() local page = NS.ui.options Click = function(b) b.__scripts.OnClick(b, "LeftButton") end Click(page.entries[3]) local roomy, compact = page.layouts[true], page.layouts[false] local GOLD_EDGE = {NS.Look.RGB(NS.Look.GOLD)}
local function On(b) return math.abs(b.border[1].__color[2] - GOLD_EDGE[2]) < 0.01 and b.border[1].__color[1] == 1 end
eq(On(roomy), true, "roomy is lit") eq(On(compact), false, "the other is not") compact.__scripts.OnClick(compact) eq(NS.db.settings.roomyHover, false, "chosen") eq(On(compact), true, "lit") eq(On(roomy), false, "one at a time") eq(NS.db.settings.hover, true, "the option itself stays") roomy.__scripts.OnClick(roomy) eq(NS.db.settings.roomyHover, true, "and back")
print(n .. " checks passed (last seen and first met)")
