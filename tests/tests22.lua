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
print(n .. " checks passed (last seen and first met)")
