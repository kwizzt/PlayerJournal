-- What people say is only saved when you ask for it; the rest of the journal works without.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local function has(s, t, what) n = n + 1 if not (s or ""):find(t, 1, true) then error(("FAIL %s: %q not in %q"):format(what, t, tostring(s)), 2) end end
local OH = {SendMail, StartDuel, InboxFrame_OnClick}
local function Boot(login) SendMail, StartDuel, InboxFrame_OnClick = OH[1], OH[2], OH[3] W.events, W.timers, W.prints = {}, {}, {} W.asks = true Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", login, not login) Advance(8) end
local function Click(b) b.__scripts.OnClick(b, "LeftButton") end
local function Size(t) local c = 0 for _ in pairs(t) do c = c + 1 end return c end
-- Whether a text is anywhere in what the game writes to the disk.
local function Saved(text, v) if v == nil then v = PlayerJournalDB end if type(v) == "string" then return v:find(text, 1, true) ~= nil end if type(v) ~= "table" then return false end for k, x in pairs(v) do if Saved(text, k) or Saved(text, x) then return true end end return false end
local function Kinds() local out = {} for _, row in ipairs(NS.AllRows()) do out[#out + 1] = select(3, NS.ParseRow(row)) end return table.concat(out, " ") end
W.units.player = {"Hero", "Bright", "Player-1-ME", "PRIEST", "Human", "Alliance", 24}
local ANNA, ROLAND = {"Anna", "Lake", "Player-1-L", "MAGE", "Gnome", "Alliance", 20}, {"Roland", "Ironvale", "Player-1-A", "WARRIOR", "Human", "Alliance", 24}

-- The question: off unless you change it, and nothing happens before the button.
Boot(true) local box, s = NS.choiceBox, NS.db.settings eq(s.words, false, "off at first") eq(box.cards.words[false].dot:GetChecked(), true, "and chosen so") eq(box.cards.who.play.dot:GetChecked(), true, "the careful answers")
Click(box.cards.words[true]) eq(box.cards.words[false].dot:GetChecked(), false, "one at a time") eq(s.words, false, "not before the button") eq(NS.db.ask, true, "still asks") box:Hide() PlayerJournal_Toggle() eq(box.cards.words[true].dot:GetChecked(), false, "closed: starts over") Click(box.start) eq(s.words, false, "off") eq(NS.Choice(), "play", "people you play with") eq(NS.db.ask, nil, "answered")
Boot(false) s = NS.db.settings eq(s.words, false, "stays off") eq(NS.choiceBox, nil, "asked once")

-- Every kind of chat, both ways: someone is remembered, their words are nowhere.
for e in ("SAY YELL EMOTE TEXT_EMOTE WHISPER PARTY PARTY_LEADER RAID RAID_LEADER RAID_WARNING INSTANCE_CHAT INSTANCE_CHAT_LEADER GUILD OFFICER"):gmatch("%S+") do Chat(e, "SECRET " .. e, "Anna Lake", "Player-1-L") Chat(e, "SECRET own " .. e, "Hero Bright", "Player-1-ME") end
Chat("WHISPER_INFORM", "SECRET back", "Anna Lake", "Player-1-L") s.general = true Chat("CHANNEL", "SECRET general", "Anna Lake", "Player-1-L", 1, "General") Advance(5)
local db, anna = NS.db, NS.FindPlayer("Anna Lake") local p = db.players[anna] eq(Size(db.players), 1, "a profile") eq(Saved("SECRET"), false, "no words") eq(NS.CountEntries(), 0, "no entries") eq(p.messages, nil, "none counted") eq(p.talk, NS.Context().t - 5, "but that you were in touch")
-- A thank-you still counts, a note still works, and later whispers bring the line in chat.
eq(NS.IsThanks("ty"), true) p.note = "Sold me a bag." Advance(7200) W.prints = {} Chat("WHISPER", "SECRET again", "Anna Lake", "Player-1-L") Advance(1) has(table.concat(W.prints, "|"), "last in touch with", "met again") has(table.concat(W.prints, "|"), "Sold me a bag.", "with the note") eq(Saved("SECRET"), false, "still none")
-- Shared history: groups, dungeons and loot.
W.inst = {"The Deadmines", "party", 1, "Normal", 5, 0, false, 36} W.units.party1, W.group, W.members = ROLAND, true, 2 Fire("PLAYER_ENTERING_WORLD", false, false) Fire("GROUP_ROSTER_UPDATE") Advance(30) Chat("PARTY", "SECRET pull", "Roland Ironvale", "Player-1-A") local run = db.runs[NS.runId] eq(run.kind, "dungeon", "a run") eq(run.players[1], NS.FindPlayer("Roland Ironvale"), "with them")

-- Hidden chat: the person is read later, the words are not kept, and no marker says that some are missing.
W.locked = true Chat("WHISPER", "SECRET hidden", "Mia Far", "Player-1-M") local hiddenLine = LINE Chat("GUILD", "SECRET guild", "Anna Lake", "Player-1-L") eq(#db.pending, 1, "guild chat is not even held") eq(db.pending[1].quiet, true, "marked") W.locked = false W.lines[hiddenLine] = {"SECRET hidden", "Mia Far", "Player-1-M"} Advance(12) eq(NS.FindPlayer("Mia Far") ~= nil, true, "remembered") eq(Saved("SECRET"), false, "without words") eq(#db.pending, 0, "read")
W.locked = true Chat("WHISPER", "gone", "Nobody Known", "Player-1-NK") W.lines = {} W.locked = false Advance(20) eq(Kinds():find("h"), nil, "no marker") eq(#db.pending, 0, "given up")
-- Said while off, read after it was turned on: not saved. The other way round neither.
W.locked = true Chat("WHISPER", "SECRET before", "Mia Far", "Player-1-M") W.lines[LINE] = {"SECRET before", "Mia Far", "Player-1-M"} s.words = true Chat("WHISPER", "SECRET after", "Mia Far", "Player-1-M") W.lines[LINE] = {"SECRET after", "Mia Far", "Player-1-M"} W.locked = false Advance(12) eq(Saved("SECRET before"), false, "was off") eq(Saved("SECRET after"), true, "was on")
W.locked = true Chat("WHISPER", "SECRET third", "Mia Far", "Player-1-M") W.lines[LINE] = {"SECRET third", "Mia Far", "Player-1-M"} s.words = false W.locked = false Advance(12) eq(Saved("SECRET third"), false, "turned off meanwhile") eq(Saved("SECRET after"), true, "what was saved stays")
W.inst = {"Elwynn Forest", "none", 0, "", 0, 0, false, 0} W.units.party1, W.group, W.members = nil, false, 0 Fire("PLAYER_ENTERING_WORLD", false, false) Fire("GROUP_ROSTER_UPDATE") Advance(100)

-- Mail: no subject, no text, and looking into the mailbox again is not news.
local function Mail(from, subject, body, days) return {nil, nil, from, subject, 0, 0, days or 30, nil, false, false, false, true, false, body = body} end
W.inbox = {Mail("Post Er", "SECRET subject", "SECRET body")} InboxFrame:Show() InboxFrame.openMailID = 1 OpenMailFrame:Show() Fire("MAIL_INBOX_UPDATE") Advance(1) local post = NS.FindPlayer("Post Er") eq(post ~= nil, true, "a profile") eq(Saved("SECRET subject") or Saved("SECRET body"), false, "nothing of the mail") local last = db.players[post].last Advance(600) W.inbox[1][7] = 30 - 600 / 86400 Fire("MAIL_INBOX_UPDATE") Advance(1) eq(db.players[post].last, last, "counted once")
SendMail("Post Er", "SECRET reply", "SECRET text") Fire("MAIL_SEND_SUCCESS") Advance(1) eq(Saved("SECRET reply") or Saved("SECRET text"), false, "nor of yours") eq(db.players[post].talk, NS.Context().t - 1, "in touch")
s.words = true Fire("MAIL_INBOX_UPDATE") Advance(1) eq(Saved("SECRET subject"), false, "turned on: mail from before stays out") table.insert(W.inbox, 1, Mail("Post Er", "Fresh", "Fresh body")) Fire("MAIL_INBOX_UPDATE") Advance(1) eq(Saved("Fresh"), true, "new mail is saved") eq(Saved("SECRET subject"), false, "the other is told apart")
do local kept = W.inbox s.words = false W.inbox = {Mail("Quick Er", "SECRET quick", "SECRET quick body")} InboxFrame.openMailID = 0 Fire("MAIL_INBOX_UPDATE") Advance(1) s.words = true table.insert(W.inbox, 1, Mail("Quick Er", "Right after")) table.insert(W.inbox, 1, Mail("Quick Er", "On delivery", nil, 3)) Fire("MAIL_INBOX_UPDATE") Advance(1) eq(Saved("Right after"), true, "a moment later too") eq(Saved("On delivery"), true, "and one that expires sooner") InboxFrame.openMailID = 3 Fire("MAIL_INBOX_UPDATE") Advance(1) eq(Saved("SECRET quick"), false, "the first stays out, opened too") NS.DeletePlayer(NS.FindPlayer("Quick Er")) eq(Saved("Right after") or Saved("On delivery"), false, "no subject is left of someone deleted") W.inbox = kept db.mail[1] = {db.mail[1][1], db.mail[1][2]} InboxFrame.openMailID = 1 end
s.words = false table.insert(W.inbox, 1, Mail("Post Er", "Third")) InboxFrame.openMailID = 2 Fire("MAIL_INBOX_UPDATE") Advance(1) eq(Saved("Third"), false, "off again") eq(#db.mail[1], 3, "three mails") NS.DeletePlayer(post) Fire("MAIL_INBOX_UPDATE") Advance(1) eq(NS.FindPlayer("Post Er"), nil, "deleted stays deleted") InboxFrame:Hide() W.inbox = {}
-- Deleting someone removes what was saved about them.
NS.DeletePlayer(NS.FindPlayer("Mia Far")) eq(Saved("SECRET"), false, "words gone") eq(Saved("Mia Far"), false, "and the name")

-- The pages: they open, and say where words are turned on.
Boot(false) db, s = NS.db, NS.db.settings anna = NS.FindPlayer("Anna Lake") PlayerJournal_Toggle() for _, tab in ipairs(NS.ui.frame.Tabs) do Click(tab) Advance(1) end eq(#(W.errors or {}), 0, "no errors")
NS.OpenPerson(anna) Advance(1) has(NS.ui.timelineEmpty.__text, "What people say", "profile") eq(NS.ui.timelineEmpty:IsShown(), true, "shown") has(NS.ui.firstCard.label.__text, "First ", "when you met") has(NS.NothingText(true, "whisper"), "What people say", "whispers") eq(NS.NothingText(true, "loot"):find("What people say"), nil, "loot has nothing to do with it") has(NS.ui.stats.talked.empty.__text, "What people say", "stats") NS.OpenRun(next(db.runs), "log") Advance(1) has(NS.ui.runs.empty.__text, "What people say", "a run")
Click(NS.ui.gear) local page = NS.ui.options eq(page.rows.guild:IsEnabled(), false, "guild chat needs it") has(page.rows.general.text.__text, "which is off", "and says why") Click(page.rows.words) eq(s.words, true, "on") eq(page.rows.guild:IsEnabled(), true, "guild chat again") eq(NS.NothingText(true, "whisper"):find("What people say"), nil, "no hint") Chat("WHISPER", "hello again", "Anna Lake", "Player-1-L") eq(Saved("hello again"), true, "saved from now on") Click(page.rows.words) eq(Saved("hello again"), true, "and kept") Click(page.choices.everyone) eq(s.words, false, "who is another question") Click(page.choices.play)

-- An import with words in it does not turn them on, and says so; nor does the backup's own option.
s.words = true local text = NS.MakeBackup()[1] local function Open(t) return NS.OpenBackup((NS.ReadParts(t))) end
PlayerJournalDB = nil Boot(true) db = NS.db local r = NS.ImportBackup(Open(text)) eq(r.options, true, "options came along") eq(db.settings.words, false, "but not this one") eq(r.words, true, "told") eq(Saved("hello again"), true, "its words are added") eq(NS.choiceBox:IsShown(), false, "no question") Chat("WHISPER", "SECRET now", "Anna Lake", "Player-1-L") eq(Saved("SECRET"), false, "new ones are not saved")
NS.ShowBackup() NS.backupPanel.pages.done.result = r NS.backupPanel.pages.done:Open() has(NS.backupPanel.pages.done.text.__text, "What people say", "in the window") 
-- A backup without words into a journal that saves them: it goes on saving, and mail stays known.
PlayerJournalDB = nil Boot(true) db = NS.db W.inbox = {Mail("Post Er", "SECRET s")} InboxFrame:Show() Fire("MAIL_INBOX_UPDATE") Advance(1) NS.DeletePlayer(NS.FindPlayer("Post Er")) Chat("WHISPER", "x", "Anna Lake", "Player-1-L") text = NS.MakeBackup()[1] PlayerJournalDB = nil Boot(true) db = NS.db Click(NS.choiceBox.cards.words[true]) Click(NS.choiceBox.start) r = NS.ImportBackup(Open(text)) eq(db.settings.words, true, "stays on") eq(r.words, nil, "nothing to tell") Fire("MAIL_INBOX_UPDATE") Advance(1) eq(NS.FindPlayer("Post Er"), nil, "deleted mail stays out")
-- Undoing an import does not turn it on again; a thank-you in guild chat counts without words.
s = db.settings NS.ShowBackup() s.words = false db.undo = true Boot(false) db = NS.db eq(db.settings.words, false, "off since the import: stays off")
do local id = NS.GetPlayer("Gil Der", "Player-1-G", "group") local got NS.Replied = function(who, how) got = who .. how end Chat("GUILD", "SECRET thanks!", "Gil Der", "Player-1-G") eq(got, id .. "said thanks", "thanks in guild chat") eq(Saved("SECRET"), false, "not its words") end
-- A journal from before goes on as it was.
PlayerJournalDB = {schema = 4, players = {}, settings = {}} Boot(true) eq(NS.db.settings.words, true, "an older journal keeps saving") eq(NS.choiceBox, nil, "and is not asked")
print(n .. " checks passed (what people say)")
