-- What the improvement rounds changed: people heard from afar, empty pages, what opens, cut names and notes.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local function has(s, t, what) n = n + 1 if not (s or ""):find(t, 1, true) then error(("FAIL %s: %q not in %q"):format(what, t, tostring(s)), 2) end end
local function lacks(s, t, what) n = n + 1 if (s or ""):find(t, 1, true) then error(("FAIL %s: %q in %q"):format(what, t, tostring(s)), 2) end end
local function P(name) local id = NS.FindPlayer(name) return NS.db.players[id], id end
local function Click(b, k) b.__scripts.OnClick(b, k) Advance(1) end
local function Unit(first) return {first, "Test", "Player-1-" .. first, "MAGE", "Human", "Alliance", 20} end
local function See(u) W.units.target = u Fire("PLAYER_TARGET_CHANGED") Advance(10) W.units.target = nil end
local function Zone(z) W.zone = z Fire("ZONE_CHANGED_NEW_AREA") Advance(3) end
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 26}
Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false) Advance(5)

Advance(5) has(W.prints[1], "/pj", "a new journal says how to open it")
-- Empty pages say what they are for.
PlayerJournal_Toggle() Advance(1) local ui = NS.ui
has(ui.personNone.__text, "Your journal is empty", "People") Click(ui.frame.Tabs[3]) eq(ui.runs.none:IsShown(), true, "Shared runs") ui.frame:Hide()

-- A whisper from afar keeps the place where you last saw someone.
Zone("Westfall") See(Unit("Anna")) local anna, annaId = P("Anna Test") eq(anna.far, nil, "seen")
Zone("Duskwood") Advance(4000) Chat("WHISPER", "hello", "Anna Test", "Player-1-Anna") Advance(5)
eq(anna.lastPlace, nil, "no place") eq(anna.far, true, "heard, not seen") has(NS.LastText(anna.last, nil, anna.far), "last heard from", "in words")
Advance(4000) See(Unit("Anna")) eq(anna.far, nil, "seen again") eq(NS.db.places[anna.lastPlace].zone, "Duskwood", "in the new place")
Chat("WHISPER", "hi", "Berta Test", "Player-1-Berta") Advance(5) local berta, bertaId = P("Berta Test") has(NS.FirstText(berta, "today", berta.firstPlace), "First contact today, by whisper", "never met")

-- The first time, the newest one is open; nothing changes what you chose.
PlayerJournal_Toggle() Advance(1) Click(ui.frame.Tabs[1]) eq(ui.personId, bertaId, "the top one opens") NS.OpenPerson(annaId) Advance(1) Click(ui.frame.Tabs[2]) Click(ui.frame.Tabs[1]) eq(ui.personId, annaId, "your choice stays")
-- Opened from elsewhere, someone is in the list even if a filter had left them out.
ui.peopleSearch:SetText("Berta") Advance(1) eq(#ui.people, 1, "filtered") NS.OpenPerson(annaId) Advance(1) eq(#ui.people, 2, "the filter is off")
-- /pj with a name, in any case; and one nobody has.
SlashCmdList.PLAYERJOURNAL("bERTA") Advance(1) eq(ui.personId, bertaId, "found") W.prints = {} SlashCmdList.PLAYERJOURNAL("Zzz") Advance(1) has(W.prints[1], "Nobody in your journal matches", "says so")
eq(NS.NothingText(true) ~= NS.NothingText(false), true, "nothing found, or nothing there")

-- Labels: spaces around go, and renaming one to nothing keeps it.
eq(NS.CleanLabel("  good tank "), "good tank", "clean") eq(NS.CleanLabel("   "), nil, "nothing left")
-- Notes are cut after a word.
anna.note = ("word "):rep(60) local short = NS.ShortNote(anna, 32) has(short, "word...", "cut after a word") eq(#short <= 38, true, "and short") anna.note = "short" eq(NS.ShortNote(anna, 32), '"short"', "or not at all")
-- A long name is cut, its marks never.
anna.name = "Annabellaria Longsurnametest" anna.fav = true local f = CreateFrame("Frame") local text = NS.Look.NameText(f, "GameFontHighlight") text:SetPerson(annaId, 100)
eq(text:GetWidth() < 100, true, "room for the marks") has(text.marks.__text, "|", "the marks are there") text:SetPerson(nil, 100) eq(text.__text, "", "nobody")
eq(NS.Count(12345, "person", "people"), "12,345 people", "big numbers")
-- "new" only for those you had not met in any way before the run.
local run = {kind = "pvp", name = "Warsong Gulch", start = W.now - 5, bosses = {}, players = {annaId, bertaId}, foes = {}} berta.first = W.now
local who = NS.BestKnown(run, run.players) local fresh = {} for _, d in ipairs(who) do fresh[d.id] = d.new end eq(fresh[annaId], false, "met before") eq(fresh[bertaId], true, "new")
-- Words in a link's code are not found, those you can read are.
Chat("SAY", "want |cff1eff00|Hitem:7721:0:0|h[Hand of Righteousness]|h|r?", "Anna Test", "Player-1-Anna") Advance(5)
local function Found(word) local got NS.Search({text = word, limit = 10}, "test", function(rows) got = #rows end) Advance(5) return got end
eq(Found("hand of"), 1, "the name") eq(Found("7721"), 0, "not the number") eq(Found("hitem"), 0, "not the code")
-- Capitals with accents, and in Cyrillic.
eq(NS.Lower("ÄRGER Élan Ночь ПРИВЕТ Ёж ß×"), "ärger élan ночь привет ёж ß×", "small letters") Chat("SAY", "So ein Ärger", "Anna Test", "Player-1-Anna") Advance(5) eq(Found("ärger"), 1, "found") eq(Found("ÄRGER"), 1, "either way")
W.prints = {} SlashCmdList.PLAYERJOURNAL("help") eq(#W.prints, 3, "help")
-- A member of your group who is elsewhere was not seen where you are.
W.units.party1 = Unit("Carl") W.group, W.members, W.faraway = true, 2, {party1 = true} Fire("GROUP_ROSTER_UPDATE") Advance(3) local carl = P("Carl Test") eq(carl.far, true, "far away") W.faraway = nil Advance(301) eq(carl.far, nil, "seen while you play together") eq(carl.last > W.now - 300, true, "just now")
W.units.party1 = nil W.group, W.members = false, 0 Fire("GROUP_ROSTER_UPDATE") Advance(3)
-- Lists stay where they were when the question is the same.
ui = NS.ui if not ui.frame:IsShown() then PlayerJournal_Toggle() end Click(ui.frame.Tabs[2]) local kept local fill = ui.search.list.Fill ui.search.list.Fill = function(s, items, keep) kept = keep return fill(s, items, keep) end
NS.RefreshSearch() Advance(1) eq(kept, true, "the same search stays") ui.search.text:SetText("hello") Advance(1) eq(kept, false, "a new one starts at the top")
eq(NS.IsThanks("need tanks for Deadmines"), false, "no thank-you")
-- A hidden channel number may be Trade.
local before = NS.CountEntries() Chat("CHANNEL", "wts", "Anna Test", "Player-1-Anna", Secret(), "Trade") Advance(5) eq(NS.CountEntries(), before, "not kept")
-- Mail of someone you deleted does not bring them back; a new mail does.
W.inbox = {{nil, nil, "Mail Er", "Hi", 0, 0, 20, nil, false, false, false, true, false, body = "Hello"}} InboxFrame.openMailID = 0 InboxFrame:Show() Fire("MAIL_INBOX_UPDATE") Advance(1)
local _, er = P("Mail Er") eq(er ~= nil, true, "a profile") NS.DeletePlayer(er) Fire("MAIL_INBOX_UPDATE") Advance(1) eq(NS.FindPlayer("Mail Er"), nil, "stays gone")
table.insert(W.inbox, 1, {nil, nil, "Mail Er", "Again", 0, 0, 30, nil, false, false, false, true, false}) Fire("MAIL_INBOX_UPDATE") Advance(1) eq(NS.FindPlayer("Mail Er") ~= nil, true, "back with a new mail")
-- In a battleground, sides the game hides are not guessed.
local function Enter(name, kind, id) W.inst = {name, kind, 1, "Normal", 5, 0, false, id} Fire("PLAYER_ENTERING_WORLD", false, false) Advance(3) end
W.scores = {{name = "Dora Test", guid = "Player-1-Dora", faction = Secret()}} Enter("Warsong Gulch", "pvp", 489) Fire("UPDATE_BATTLEFIELD_SCORE") Advance(5) local _, dora = P("Dora Test") local match = NS.db.runs[NS.runId]
eq(#match.players + #match.foes, 0, "on neither side yet") W.scores[1].faction = 0 Fire("UPDATE_BATTLEFIELD_SCORE") Advance(5) eq(match.foes[1], dora, "an enemy, once it is known") eq(#match.players, 0, "never a teammate")
Fire("PVP_MATCH_COMPLETE", nil) eq(match.result, nil, "no result is no draw")
print(n .. " checks passed (improvement rounds)")
