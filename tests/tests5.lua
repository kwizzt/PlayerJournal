-- The journal as saved data: old bugs, and searches that take shortcuts.
local n = 0
local function eq(a, b, what)
	n = n + 1
	if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end
end
local function Boot()
	W.timers, W.events, W.prints = {}, {}, {}
	Load("", FILES, SRC)
	Fire("PLAYER_LOGIN")
	Fire("PLAYER_ENTERING_WORLD", true, false)
	Advance(5)
end
local function Find(query)
	local found
	NS.Search(query, "test", function(rows) found = rows end)
	Advance(1)
	return found
end
W.units.player = { "Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 26 }
Boot()
local db = NS.db

-- An entry that is the start of a longer one is not mistaken for it.
local id = NS.GetPlayer("Mira Dawn", "Player-1-Mira", "chat")
local long, short = NS.Log("m", id, "Hello again"), NS.Log("m", id, "Hello")
while #db.tail > 0 do NS.Log("s", id, "filler") end
eq(NS.ReplaceRow(short, short .. "\\nbody"), true, "found")
eq(db.chunks[1]:find(long .. "\n", 1, true), 1, "the longer one is as it was")
eq(db.chunks[1]:find("Hello\\nbody\n", 1, true) ~= nil, true, "the right one has it")
eq(NS.CountEntries(), NS.CHUNK, "none lost")
eq(NS.ReplaceRow("nothing like it", "x"), false, "not found")

-- Someone in your group stays in the run when another profile is deleted.
W.units.party1 = { "Ally", "Test", "Player-1-Ally", "PRIEST", "Human", "Alliance", 20 }
W.group, W.members = true, 2
Fire("GROUP_ROSTER_UPDATE")
Advance(3)
NS.DeletePlayer(NS.GetPlayer("Gone Soon", nil, "chat"))
W.units.target = W.units.party1
Fire("PLAYER_TARGET_CHANGED")
W.units.target = nil
local ally = NS.FindPlayer("Ally Test")
eq(#Find({ playerId = ally, kinds = "x" }), 0, "not crossed paths")
NS.DeletePlayer(ally)
eq(#NS.RunsWith(ally), 0, "deleted from the run")
W.group, W.members, W.units.party1 = false, 0, nil
Fire("GROUP_ROSTER_UPDATE")
Advance(3)

-- A search for one run or person finds the same as going through everything.
local run = NS.NewRun("dungeon", "The Deadmines", 36)
for i = 1, 1200 do
	local who = NS.GetPlayer("Player" .. i % 7 .. " Test", nil, "chat")
	NS.Log("s", who, i % 5 == 0 and ";r" .. run .. "; and ;p" .. who + 1 .. ";" or "hi", { t = W.now + i, r = i % 3 == 0 and run or nil })
end
local inRun, by, all = 0, {}, Find({ limit = 1e6 })
for _, e in ipairs(all) do
	if e.r == run then inRun = inRun + 1 end
	by[e.p] = (by[e.p] or 0) + 1
end
eq(#Find({ runId = run }), inRun, "one run")
for i = 0, 6 do
	local who = NS.FindPlayer("Player" .. i .. " Test")
	eq(#Find({ playerId = who }), by[who], "one person")
	eq(#Find({ players = { [who] = true } }), by[who], "a set of one")
end
eq(#Find({ players = {} }), 0, "nobody")

-- A name that was given up and taken by someone else belongs to the newer one, also after a relog.
for i = 1, 5 do
	NS.GetPlayer("Twin" .. i .. " Test", "Player-1-Old" .. i, "chat")
	NS.GetPlayer("Twin" .. i .. " Test", "Player-1-New" .. i, "chat")
end
Boot()
for i = 1, 5 do eq(NS.FindPlayer("Twin" .. i .. " Test"), NS.FindPlayer(nil, "Player-1-New" .. i), "the newer twin") end

-- Top lists: five at most, the largest first, equal ones by name.
for i = 1, 7 do
	local p = NS.db.players[NS.GetPlayer("Top" .. 8 - i .. " Test", nil, "chat")]
	p.kills = i == 4 and 9 or 3
end
NS.CountStats(nil, function(s)
	local names = {}
	for i, o in ipairs(s.opponents) do names[i] = NS.db.players[o.key].name:sub(1, 4) end
	eq(table.concat(names, " "), "Top4 Top1 Top2 Top3 Top5", "order")
end)
-- A deleted profile leaves the run that is open.
local first, second = NS.GetPlayer("First Mate", nil, "chat"), NS.GetPlayer("Second Mate", nil, "chat")
local shared = NS.NewRun("dungeon", "The Deadmines", 36)
NS.AddToRun(shared, first)
NS.AddToRun(shared, second)
NS.OpenRun(shared, "who")
eq(#NS.ui.runs.who.all.__data, 2, "both there")
NS.OpenPerson(first)
StaticPopupDialogs.PLAYERJOURNAL_DELETE.OnAccept(nil, first)
eq(NS.ui.runs.who.all.__data[1].id, second, "one left")
eq(#NS.ui.runs.who.all.__data, 1, "only one")

-- An entry right after the start of a longer one is still found.
db = NS.db
while #db.tail > 0 do NS.Log("s", second, "filler") end
local longer, shorter = NS.Log("m", second, "Re: x"), NS.Log("m", second, "Re:")
NS.Log("m", second, "Re: x")
while #db.tail > 0 do NS.Log("s", second, "filler") end
NS.ReplaceRow(shorter, "new")
eq(db.chunks[#db.chunks]:sub(1, #longer + 5), longer .. "\nnew\n", "between two longer ones")
print(n .. " checks passed (saved data)")
