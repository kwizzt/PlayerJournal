-- Your own guild: its page, and the hello lines. Run by run.py.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(tostring(what), tostring(a), tostring(b)), 2) end end
local function has(s, t, what) n = n + 1 if not (s or ""):find(t, 1, true) then error(("FAIL %s: %q not in %q"):format(what, t, tostring(s)), 2) end end
local OH = {SendMail, StartDuel, InboxFrame_OnClick}
local function Boot(login) SendMail, StartDuel, InboxFrame_OnClick = OH[1], OH[2], OH[3] W.events, W.timers, W.prints = {}, {}, {} Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", login, not login) Advance(1) end
local function Click(b) b.__scripts.OnClick(b, "LeftButton") end
local function Plain(s) return (s:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")) end
local function Said() local s = {} for i, l in ipairs(W.prints) do s[i] = Plain(l) end W.prints = {} return table.concat(s, "\n") end
local function Size(t) local c = 0 for _ in pairs(t) do c = c + 1 end return c end
local DAY, GUILD = 86400, "Night Owls"
W.units.player = {"Hero", "Bright", "Player-1-ME", "PRIEST", "Human", "Alliance", 24, GUILD}
W.guild = {
 {"Hero Bright", "Player-1-ME", 5, 24, "Member", 3, "Elwynn Forest", nil, 1},
 {"Anna Lake", "Player-1-A", 8, 30, "Officer", 1, "Duskwood", "asks nicely", 1},
 {"Bert Hill", "Player-1-B", 1, 41, "Member", 3, "Westfall", "", 3, {0, 0, 2, 5}},
 {"Cora Moss", "Player-1-C", 5, 12, "Initiate", 4, "Loch Modan", nil, 3, {0, 1, 0, 0}},
 {"Dirk Vale", "Player-1-D", 4, 60, "Member", 3, "Ironforge", nil, 4},
 {"Emma Reed", "Player-1-E", 11, 33, "Member", 3, "Darkshore", nil, 3, {0, 0, 0, 0}},
}
Boot(true) local db = NS.db db.settings.words = true
local function Person(name, guid) return (NS.GetPlayer(name, guid, "group")) end
local function Run(kind, name, ago, ...) local r = NS.NewRun(kind, name) for _, id in ipairs({...}) do NS.AddToRun(r, id) end db.runs[r].start, db.runs[r].stop = time() - ago - 3600, time() - ago return r end
local anna, bert = Person("Anna Lake", "Player-1-A"), Person("Bert Hill", "Player-1-B")
Run("dungeon", "The Deadmines", 14 * DAY, anna, bert) Run("dungeon", "Uldaman", 3 * DAY, anna) Run("raid", "Onyxia's Lair", 5 * DAY, anna)
db.players[anna].last, db.players[bert].last = time() - 3 * DAY, time() - 26 * DAY
local function Tag(id, tag) NS.db.players[id].tag = tag end
W.prints = {}

-- Reading: both ways give the same, make no profiles, and leave you out.
for _, noClub in ipairs({false, true}) do
 W.noClub = noClub local r = NS.Roster(true) local by = {} for _, m in ipairs(r.members) do by[m.name] = m end
 eq(#r.members, 5, "without you") eq(r.online, 2, "online, away counts") eq(by["Bert Hill"].hours, 53, "offline for") eq(by["Cora Moss"].hours, 720, "a month") eq(by["Emma Reed"].hours, 0, "just now") eq(by["Anna Lake"].id, anna, "known") eq(by["Cora Moss"].id, nil, "not met") eq(by["Cora Moss"].class, "PRIEST", "class") eq(by["Anna Lake"].note, "asks nicely", "note") eq(Size(db.players), 2, "no profiles")
end
W.noClub = false eq(db.players[anna].guild, GUILD, "known people get their guild") eq(db.players[anna].level, 30, "and level")
has(NS.StatusLines and table.concat(NS.StatusLines(), "\n") or "Your guild", "Your guild", "status")
W.ready = false eq(NS.Roster(true).by, "the older list", "not there yet") eq(W.ready, true, "asked for") eq(NS.Roster(true).by, "the guild window's list", "then there")

-- The page.
PlayerJournal_Toggle() local asked = W.asked NS.OpenGuild(GUILD) eq(W.asked, asked + 1, "asks for news") local page = NS.ui.guilds.page local own = page.own
local function Names() local t = {} own.list:ForEachFrame(function() end) for _, r in ipairs(own.list.__rows) do if r.__parent ~= nil and r.data then t[#t + 1] = r.data.name:match("%S+") end end return table.concat(t, " ") end
eq(own:IsShown(), true, "shown") eq(page.members:IsShown(), false, "in place of the met ones") eq(Names(), "Anna Dirk Bert Emma Cora", "online first")
local function Counts() local t = {} for _, k in ipairs({"all", "yes", "never", "long"}) do t[#t + 1] = Plain(own.filters[k].text.__text) end return table.concat(t, ", ") end
eq(Counts(), "Everyone 5, Grouped with 2, Never grouped 3, Not seen in 3 weeks 1", "counts")
Click(own.filters.yes) eq(Names(), "Anna Bert", "grouped") Click(own.filters.never) eq(Names(), "Dirk Emma Cora", "never") Click(own.filters.long) eq(Names(), "Bert", "long") Click(own.filters.all)
for id, want in pairs({together = "Anna Bert Dirk Emma Cora", seen = "Bert Anna Dirk Emma Cora", away = "Anna Dirk Emma Bert Cora", rank = "Anna Bert Dirk Emma Cora", name = "Anna Bert Cora Dirk Emma"}) do db.settings.ownSort = id own:Refresh() eq(Names(), want, id) end db.settings.ownSort = "online"
local rows = {} own:Refresh() for _, r in ipairs(own.list.__rows) do rows[r.data.name] = r end
eq(Plain(rows["Anna Lake"].together.__text), "2 dungeons, 1 raid", "together") eq(Plain(rows["Cora Moss"].seen.__text), "Not met yet", "not met") eq(Plain(rows["Emma Reed"].online.__text), "under 1 h ago", "hours")
eq(Plain(rows["Bert Hill"].online.__text), "2 d ago", "days") Click(rows["Cora Moss"]) eq(NS.ui.guilds.page:IsVisible(), true, "nobody to open") eq(Size(db.players), 2, "still no profile") for _, r in pairs(rows) do r.__scripts.OnEnter(r) end
Click(page.views.log) eq(own:IsShown(), false, "history") eq(own.sort:IsShown(), false, "without its order") Click(page.views.members) eq(own:IsShown(), true, "back")
-- On top of the list, found by its name, and there before you met anyone.
Run("group", nil, DAY, (function() local id = Person("Zed Far", "Player-1-Z") NS.Update(id, {guildKnown = true, guild = "Aces"}) return id end)()) eq(NS.ListGuilds("", nil)[1].name, GUILD, "first") eq(#NS.ListGuilds("", nil), 2, "once") eq(NS.ListGuilds("aces", nil)[1].name, "Aces", "search") eq(#NS.ListGuilds("", "Horde"), 0, "one side")
-- News while the page is open, and none read while it is not.
W.guild[3][9] = 1 Fire("GUILD_ROSTER_UPDATE") Advance(3) eq(NS.Roster().online, 3, "read again") W.guild[3][9] = 3 NS.ui.frame:Hide() Fire("GUILD_ROSTER_UPDATE") Advance(3) eq(NS.Roster().online, 3, "not while closed")
-- In a dungeon the last list stays; after a login there, the people you met are shown.
W.locked = true NS.OpenGuild(GUILD) eq(#NS.Roster(true).members, 5, "kept") W.locked = false W.guild, W.units.player[8] = W.guild, "Other" eq(NS.Roster(true).guild, "Other", "another guild") W.units.player[8] = nil eq(NS.Roster(true), nil, "none") eq(NS.OwnGuild(), nil) NS.OpenGuild(GUILD) eq(page.own:IsShown(), false, "an ordinary guild now") W.units.player[8] = GUILD
W.locked = true Boot(false) db = NS.db NS.OpenGuild(GUILD) eq(NS.ui.guilds.page.own:IsShown(), false, "no list") eq(NS.ui.guilds.page.members:IsShown(), true, "the people you met") W.locked = false
do local function Saved(v) if type(v) == "string" then return v:find("Cora", 1, true) end if type(v) == "table" then for k, x in pairs(v) do if Saved(k) or Saved(x) then return true end end end end eq(Saved(PlayerJournalDB) or false, false, "nobody unmet is saved") end

-- Hello lines.
local function Online(name) Fire("CHAT_MSG_SYSTEM", ERR_FRIEND_ONLINE_SS:format(name, name)) Advance(1) return Said() end
local function Join(name) Fire("CHAT_MSG_SYSTEM", ERR_GUILD_JOIN_S:format(name)) Advance(1) return Said() end
NS.Roster(true) Said() Advance(400)
eq(Online("Anna Lake"), "", "not marked: nothing") db.players[anna].fav = true
Fire("CHAT_MSG_SYSTEM", ERR_FRIEND_ONLINE_SS:format("Anna Lake", "Anna Lake")) eq(Said(), "", "below the game's line") Advance(1)
local line = Said() has(line, "[Anna Lake]", "who") has(line, "and you: 2 dungeons, 1 raid. Last: Uldaman, 3 days ago.", "what") eq(Online("Anna Lake"), "", "once a day")
Advance(400) Tag(bert, "friend") line = Online("Bert Hill") has(line, "and you: 1 dungeon. You last saw each other 3 weeks ago.", "long ago")
local zed = NS.FindPlayer("Zed Far") db.players[zed].fav = true eq(Online("Zed Far"), "", "a friend outside the guild") eq(Online("Nobody Known"), "", "a stranger")
Advance(DAY) eq(Online("Anna Lake"):find("Anna", 1, true) ~= nil, true, "the next day again") eq(Online("Bert Hill"), "", "within five minutes: waits") Advance(300) has(Said(), "[Bert Hill] and you", "alone after all")
Advance(DAY) Online("Anna Lake") local dirk = Person("Dirk Vale", "Player-1-D") db.players[dirk].fav = true Online("Bert Hill") Online("Dirk Vale") Advance(300) eq(Said():find("2 more friends and favorites from your guild came online. [Show them]", 1, true) ~= nil, true, "one line for several")
do local set local old = NS.OpenPeople NS.OpenPeople = function(s) set = s end NS.ShowHello(1) eq(set[bert] and set[dirk], true, "shows them") NS.OpenPeople = old end
Advance(DAY) W.inst = {"The Deadmines", "party", 1, "Normal", 5, 0, false, 36} eq(Online("Anna Lake"), "", "not in a dungeon") W.inst = {"Elwynn Forest", "none", 0, "", 0, 0, false, 0} db.settings.hello = false eq(Online("Anna Lake"), "", "turned off") db.settings.hello = true Fire("CHAT_MSG_SYSTEM", Secret()) eq(Said(), "", "hidden")

-- Joining: people you grouped with or marked.
Advance(DAY) eq(Join("Nobody Known"), "", "a stranger") db.players[zed].fav = nil has(Join("Zed Far"), "You know [Zed Far]: you were in a group together", "a group") eq(Join("Zed Far"), "", "once")
Advance(DAY) Tag(bert, nil) has(Join("Bert Hill"), "you ran The Deadmines together", "a dungeon") Advance(DAY) Tag(bert, "avoid") line = Join("Bert Hill") has(line, "Avoid", "a warning") eq(line:find("Deadmines"), nil, "and only that") Advance(DAY) db.players[bert].note = "Took the sword." has(Join("Bert Hill"), "Took the sword.", "the note")
local mia = Person("Mia Far", "Player-1-M") eq(Join("Mia Far"), "", "only seen") eq(W.events and #(W.errors or {}), 0, "no errors")

-- At login: one line for those who are on.
Tag(bert, "friend") Advance(DAY) W.guild[3][9] = 1 Boot(true) db = NS.db Advance(8) Said() Advance(4) has(Said(), "3 friends and favorites from your guild are online. [Show them]", "summary") eq(Online("Anna Lake"), "", "counts as their hello") Boot(false) Advance(15) eq(Said():find("online"), nil, "not on a reload")
Advance(DAY) Tag(bert, nil) db.players[dirk].fav = nil Boot(true) Advance(12) has(Said(), "Online in your guild: [Anna Lake] and you:", "one person")
print(n .. " checks passed (your guild, hello lines)")
