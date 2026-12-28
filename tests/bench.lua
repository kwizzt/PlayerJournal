W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 20}
Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false) Advance(5)
collectgarbage() local m0 = collectgarbage("count")
local words = {"need","tank","healer","for","deadmines","thanks","mate","pull","the","boss","wait","mana","go","north","quest","hogger","nice","one","lol","sure"}
W.known = {}
for i = 1, 10000 do NS.GetPlayer("Player" .. i .. " Sur" .. i, "Player-1-" .. i, "chat") end
for i = 1, 2000 do local r = NS.NewRun("bg", "Warsong Gulch", 489) for j = 1, 19 do NS.AddToRun(r, (i * 7 + j * 131) % 10000 + 1) end end
NS.runSets = {}
local c0 = os.clock()
for i = 1, 200000 do W.now = W.now + 30 W.clock = W.clock + 30
  local t = {} for j = 1, 8 do t[j] = words[(i * j * 7 + j) % 20 + 1] end
  local k = i % 9973 + 1 Chat("SAY", table.concat(t, " ") .. (i % 50000 == 0 and " zebra" or ""), "Player" .. k .. " Sur" .. k, "Player-1-" .. k) W.lines = {} end
print(("record one message: %.3f ms (includes fake game)"):format((os.clock() - c0) / 200000 * 1000))
collectgarbage() collectgarbage() print(("memory: %.0f MB"):format((collectgarbage("count") - m0) / 1024))
local After = C_Timer.After local q
C_Timer.After = function(d, f) if d == 0 then q = f else After(d, f) end end
local function T(name, query) local total, worst, frames, res, more = 0, 0, 0
  local function step(f) local a = os.clock() f() a = (os.clock() - a) * 1000 total = total + a worst = math.max(worst, a) frames = frames + 1 end
  q = nil step(function() NS.Search(query, "b", function(r, m) res, more = r, m end) end) while q do local f = q q = nil step(f) end
  print(("%-28s %5d hits  total %4.0f ms over %2d frames, worst frame %4.1f ms"):format(name, #res, total, frames, worst)) end
T("rare word", {text = "zebra"}) T("common word", {text = "hogger"}) T("no match", {text = "xyzzy"})
T("one player", {playerId = 42}) T("player + word", {player = "Player42 ", text = "mana"}) T("broad name", {player = "9", text = "zebra"}) T("last week", {from = W.now - 7 * 86400})
NS.db.settings.sort = "most" local a = os.clock() NS.ListPlayers("") print(("people list, 10,000: %.0f ms"):format((os.clock() - a) * 1000)) a = os.clock() NS.RunsWith(42) print(("shared runs: %.1f ms"):format((os.clock() - a) * 1000))
local function Pages(name, start) local total, worst, frames, stats = 0, 0, 0 local function step(f) local x = os.clock() f() x = (os.clock() - x) * 1000 total = total + x worst = math.max(worst, x) frames = frames + 1 end
  q = nil step(start) while q do local f = q q = nil step(f) end print(("%-28s total %4.0f ms over %2d frames, worst frame %4.1f ms"):format(name, total, frames, worst)) end
for i, p in ipairs(NS.db.players) do p.guild = "Guild " .. i % 300 end for _, p in pairs(NS.db.players) do p.guild = p.guild or "Guild 1" end
Pages("stats, everyone", function() NS.CountStats(nil, function() end) end) Pages("stats, one character", function() NS.CountStats(1, function() end) end)
a = os.clock() NS.TimesTogether(42) print(("times together: %.1f ms"):format((os.clock() - a) * 1000)) a = os.clock() NS.GuildInfo("Guild 1") print(("guild members: %.1f ms"):format((os.clock() - a) * 1000))
a = os.clock() NS.ListGuilds("") print(("guild list, %d guilds: %.1f ms"):format(#NS.ListGuilds(""), (os.clock() - a) * 1000))
NS.OpenGuild("Guild 1") a = os.clock() NS.ui.guilds:Refresh() print(("guilds tab: %.1f ms"):format((os.clock() - a) * 1000))
