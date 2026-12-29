-- Gender, and what other addons can use.
local n = 0
local function eq(a, b, what)
	n = n + 1
	if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end
end
local function Boot()
	W.timers, W.events, W.prints = {}, {}, {}
	Load("", FILES, SRC)
end
local function Login()
	Fire("PLAYER_LOGIN")
	Fire("PLAYER_ENTERING_WORLD", true, false)
	Advance(5)
end
local function See(unit)
	W.units.target = unit
	Fire("PLAYER_TARGET_CHANGED")
	W.units.target = nil
end
local function Person(name) return NS.db.players[NS.FindPlayer(name)] end
local function Printed(text)
	for _, line in ipairs(W.prints) do
		if line:find(text, 1, true) then return true end
	end
	return false
end

W.units.player = { "Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 26 }
Boot()
Login()

-- From a unit in sight.
local mira = { "Mira", "Dawn", "Player-1-Mira", "PALADIN", "Night Elf", "Alliance", 22, sex = 3, raceKey = "NightElf" }
See(mira)
eq(Person("Mira Dawn").gender, "female", "female")
eq(Person("Mira Dawn").raceKey, "NightElf", "race key")
See({ "Bram", "Oak", "Player-1-Bram", "WARRIOR", "Human", "Alliance", 20, sex = 2 })
eq(Person("Bram Oak").gender, "male", "male")
for _, sex in ipairs({ 1, Secret() }) do
	mira.sex = sex
	See(mira)
	eq(Person("Mira Dawn").gender, "female", "kept when the game does not say")
end
mira.raceKey, mira[5] = Secret(), Secret()
See(mira)
eq(Person("Mira Dawn").raceKey, "NightElf", "hidden race")
See({ "No", "Idea", "Player-1-No", "MAGE", "Human", "Alliance", 20, sex = Secret() })
eq(Person("No Idea").gender, nil, "not known")

-- From chat, and for a profile from before gender was saved.
W.known = { ["Player-1-Far"] = { "Far", "Away", "Player-1-Far", "MAGE", "Orc", "Horde", 30, sex = 3 } }
Chat("SAY", "hi", "Far Away", "Player-1-Far")
Advance(1)
eq(Person("Far Away").gender, "female", "from chat")
local old = NS.GetPlayer("Old Friend", "Player-1-Old", "chat")
NS.Update(old, { class = "ROGUE", race = "Human", faction = "Alliance", level = 40 })
W.known["Player-1-Old"] = { "Old", "Friend", "Player-1-Old", "ROGUE", "Human", "Alliance", 31, sex = 2 }
NS.FillIn(old)
eq(NS.db.players[old].gender, "male", "filled in")
eq(NS.db.players[old].level, 40, "but not an older level")
W.known["Player-1-Old"].sex = 3
Advance(60)
NS.FillIn(old)
eq(NS.db.players[old].gender, "male", "not asked again once known")

-- On a scoreboard.
W.inst = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }
W.known["Player-1-Foe"] = { "Score", "Board", "Player-1-Foe", "MAGE", "Orc", "Horde", 30, sex = 3 }
W.scores = {
	{ name = "Score Board", guid = "Player-1-Foe", faction = 0, classToken = "MAGE", raceName = "Orc" },
	{ name = "Hidden Id", guid = Secret(), faction = 0, classToken = "MAGE", raceName = "Orc" },
}
Fire("PLAYER_ENTERING_WORLD", false, false)
Advance(40)
eq(Person("Score Board").gender, "female", "scoreboard")
eq(Person("Hidden Id").gender, nil, "hidden id")
W.inst, W.scores = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }, {}
Fire("PLAYER_ENTERING_WORLD", false, false)
Advance(3)

-- /pj status
W.prints, W.units.target = {}, mira
SlashCmdList.PLAYERJOURNAL("status")
W.units.target = nil
eq(Printed("Gender known for 5 of 7 people. Your target Mira Dawn: female."), true, "status with a target")
W.prints = {}
SlashCmdList.PLAYERJOURNAL("status")
eq(Printed("Gender known for 5 of 7 people."), true, "status")

-- Other addons: people.
local api = PlayerJournalAPI
local id = NS.FindPlayer("Mira Dawn")
NS.ToggleTag(id, "friend")
NS.ToggleFavorite(id)
NS.SetLabel(id, "crafter", true)
local people, p = api.GetPeople()
eq(#people, 7, "everyone")
for _, one in ipairs(people) do
	if one.id == id then p = one end
	local alone = api.GetPerson(one.id)
	for field, value in pairs(one) do
		if field ~= "labels" then eq(alone[field], value, "the same alone: " .. field) end
	end
end
eq(p.name .. p.guid .. p.class .. p.race .. p.raceKey .. p.gender .. p.faction .. p.level,
	"Mira DawnPlayer-1-MiraPALADINNight ElfNightElffemaleAlliance22", "who")
eq(p.tag, "friend", "tag")
eq(p.favorite, true, "favorite")
eq(p.ganker, false, "ganker")
eq(p.labels[1], "crafter", "label")
eq(p.timesMet, 1, "met once")
p.name, p.labels[1] = "Changed", nil
eq(api.GetPerson(id).name, "Mira Dawn", "a copy")
eq(#api.GetPerson(id).labels, 1, "a copy of the labels")
eq(api.GetPerson(9999), nil, "nobody")

-- One meeting lasts until you were apart for half an hour.
local function Met() return api.GetPerson(id).timesMet end
local function Group(on)
	W.units.party1, W.group, W.members = on and mira or nil, on, on and 2 or 0
	Fire("GROUP_ROSTER_UPDATE")
	Advance(3)
end
local function Instance(map)
	W.inst = map and { "Dungeon " .. map, "party", 1, "", 5, 0, false, map } or { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }
	Fire("PLAYER_ENTERING_WORLD", false, false)
	Advance(3)
end
Group(true)
eq(Met(), 1, "met, then grouped")
Advance(3 * 3600)
Group(false)
See(mira)
eq(Met(), 1, "still there after a long group")
Advance(600)
Group(true)
for map = 1, 3 do
	Instance(map)
	Advance(2400)
	Instance(nil)
end
Group(false)
eq(Met(), 1, "three dungeons, one evening")
for _ = 1, 18 do
	Advance(600)
	See(mira)
end
eq(Met(), 1, "side by side for three hours")
Advance(1801)
See(mira)
eq(Met(), 2, "apart for half an hour")
Advance(4000)
Chat("WHISPER", "hi", "Mira Dawn", "Player-1-Mira")
Advance(1)
eq(Met(), 2, "a whisper is no meeting")
Group(true)
eq(Met(), 3, "a new group later")
Group(false)
eq(api.GetPerson(NS.FindPlayer("Score Board")).timesMet, 0, "against you is not met")

-- A journal from before is counted once.
local db, t = NS.db, W.now + 86400
local past = NS.GetPlayer("Past Mate", "Player-1-Past", "chat")
local function Crossed(at) NS.Log("x", past, "", { t = at }) end
Crossed(t)
Crossed(t + 1900)
Crossed(t + 3900) -- stayed around
NS.Log("s", past, "1;p" .. past .. ";x;", { t = t + 50000 }) -- only looks like one
local run = NS.NewRun("dungeon", "The Deadmines", 36)
NS.AddToRun(run, past)
db.runs[run].start, db.runs[run].stop = t + 6000, t + 12000
Crossed(t + 13000)
while #db.tail > 0 do NS.Log("s", past, "filler") end
Crossed(t + 90000)
NS.Log("x", 9999, "", { t = t })
db.players[past].visits, db.players[past].near = nil, nil
local messages = db.players[past].messages
db.schema = 3
Boot()
eq(NS.db.schema, 4, "upgraded")
eq(NS.db.players[past].visits, 2, "past meetings")
eq(NS.db.players[past].near, t + 90000, "and the last one")
eq(NS.db.players[past].messages, messages, "the rest as it was")
NS.db.players[past].visits = 7
Boot()
eq(NS.db.players[past].visits, 7, "only once")
NS.DeletePlayer(past)
Login()

-- Without other addons the window is as before.
PlayerJournal_Toggle()
eq(NS.ui.tab, NS.TAB.people, "opens on People")
eq(#NS.ui.frame.Tabs, 5, "five tabs")
eq(NS.ui.frame.Tabs[1].__points.TOPLEFT[2], NS.ui.frame, "People first")
eq(NS.ui.frame.Tabs[2].__points.TOPLEFT[2], NS.ui.frame.Tabs[1], "then Search")
eq(pcall(PlayerJournalAPI.AddTab, "Late", function() end), false, "too late")

-- With a start tab and one with mistakes in it.
Boot()
api = PlayerJournalAPI
local built, refreshed = nil, 0
api.AddTab("Broken", function() error("oops") end, function() error("again") end)
api.AddTab("The Inn", function(page) built = page end, function() refreshed = refreshed + 1 end, true)
api.AddTab("Plain", function() end)
Login()
PlayerJournal_Toggle()
local ui = NS.ui
local tabs = ui.frame.Tabs
eq(built, ui.pages[7], "built on its page")
eq(built:IsShown(), true, "the journal opens on it")
eq(refreshed, 1, "refreshed")
eq(#W.errors, 1, "the mistake is reported")
eq(tabs[7].__points.TOPLEFT[2], ui.frame, "stands first")
eq(tabs[1].__points.TOPLEFT[2], tabs[7], "then People")
eq(tabs[6].__points.TOPLEFT[2], tabs[5], "then the others")
eq(tabs[8].__points.TOPLEFT[2], tabs[6], "in order")
tabs[6].__scripts.OnClick()
eq(ui.pages[6]:IsShown(), true, "a broken tab still opens")
tabs[8].__scripts.OnClick()
eq(ui.pages[8]:IsShown(), true, "a tab without refresh")
api.OpenPerson(id)
eq(ui.tab, NS.TAB.people, "profile on People")
eq(ui.personId, id, "the right one")
api.OpenPerson(9999)
eq(ui.personId, id, "nobody to open")
NS.OpenPeople({ [id] = true })
api.OpenPeople()
Advance(1)
eq(#ui.peopleList.__data, 7, "everyone listed")
tabs[7].__scripts.OnClick()
ui.frame:Hide()
ui.tab = nil
PlayerJournal_OpenTarget()
eq(ui.tab, NS.TAB.people, "the target key still goes to People")
print(n .. " checks passed (gender, other addons)")
