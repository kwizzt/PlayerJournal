-- Made-up journals for the pictures of every page: JOURNAL is "empty", "day" (a first
-- evening) or "year" (thousands of people). Scene(name) opens a page and returns what to
-- draw, or nothing for the journal's window. MENU and TIP are drawn over it when set.
if QUIET then W.quiet = true end -- without what people say
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 41}
local CLASSES = {WARRIOR = "ffc69b6d", PRIEST = "ffffffff", ROGUE = "fffff468", HUNTER = "ffaad372", MAGE = "ff3fc7eb", PALADIN = "fff48cba", DRUID = "ffff7c0a", WARLOCK = "ff8788ee", SHAMAN = "ff0070dd"}
local ORDER = {"WARRIOR", "PRIEST", "ROGUE", "HUNTER", "MAGE", "PALADIN", "DRUID", "WARLOCK", "SHAMAN"}
for c, hex in pairs(CLASSES) do RAID_CLASS_COLORS[c] = {colorStr = hex} LOCALIZED_CLASS_NAMES_MALE[c] = c:sub(1, 1) .. c:sub(2):lower() end
local seed = 7
local function R(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
local function Pick(t) return t[R(#t)] end
local FIRST = {"Al", "Bren", "Cor", "Da", "El", "Fen", "Gar", "Hil", "Is", "Jor", "Kel", "Lys", "Mor", "Nel", "Os", "Per", "Quin", "Ro", "Syl", "Tor", "Ul", "Ver", "Wil", "Yor", "Zul"}
local LAST = {"a", "dan", "en", "ric", "wyn", "mira", "to", "sa", "bert", "gar", "eth", "ia", "or", "una"}
local SUR1 = {"Ash", "Bright", "Cinder", "Dusk", "Ember", "Frost", "Grim", "Hollow", "Iron", "Moon", "Oak", "Raven", "Stone", "Storm", "Thorn", "Winter"}
local SUR2 = {"brook", "fall", "field", "forge", "heart", "mane", "march", "reed", "shield", "song", "vale", "ward", "whisper", "wood", "blade"}
local ZONES = {"Elwynn Forest", "Westfall", "Duskwood", "Redridge Mountains", "Stranglethorn Vale", "Wetlands", "Hillsbrad Foothills", "Ashenvale", "Stormwind City", "Ironforge", "Tanaris", "Desolace"}
local SUBS = {["Elwynn Forest"] = {"Goldshire", "Northshire Abbey", "Tower of Azora"}, Westfall = {"Sentinel Hill", "Moonbrook"}, Duskwood = {"Darkshire", "Raven Hill"}, ["Stormwind City"] = {"Trade District", "Cathedral Square"}, ["Stranglethorn Vale"] = {"Booty Bay", "Grom'gol Base Camp", "Nesingwary's Expedition"}, ["Hillsbrad Foothills"] = {"Southshore", "Tarren Mill"}, Ironforge = {"The Commons"}, Tanaris = {"Gadgetzan"}}
local DUNGEONS = {{"The Deadmines", {"Rhahk'Zor", "Sneed", "Gilnid", "Mr. Smite", "Edwin VanCleef"}}, {"Shadowfang Keep", {"Baron Silverlaine", "Archmage Arugal"}}, {"The Stockade", {"Bazil Thredd"}}, {"Gnomeregan", {"Mekgineer Thermaplugg"}}, {"Scarlet Monastery", {"Herod", "Scarlet Commander Mograine", "High Inquisitor Whitemane"}}, {"Uldaman", {"Archaedas"}}, {"Zul'Farrak", {"Chief Ukorz Sandscalp"}}}
local TEXT = {"hey, need a hand with that quest?", "thanks!", "lol", "anyone selling linen? paying well over the auction house", "omw", "ty for the port, that would have been a long walk", "inc 3 from the bridge", "can you make a 10 slot bag if I bring the cloth and the thread?", "gg wp all", "we need one more healer and then we can start, I'll summon from the stone", "brb phone", "that was close", "Do you know where the entrance is? The map puts me on top of the mountain and I have been running around it for twenty minutes now.", "wait for mana please", "nice pull", "see you tomorrow"}
local LOOT = {"|cff1eff00|Hitem:1|h[Tigerstrike Mantle]|h|r", "|cff0070dd|Hitem:2|h[Cruel Barb]|h|r", "|cff1eff00|Hitem:3|h[Scarlet Belt of the Monkey]|h|r"}
local BUFFS = {"Power Word: Fortitude", "Arcane Intellect", "Mark of the Wild", "Blessing of Might"}
local NOW, DAY = 1766784000, 86400
W.now = NOW
if JOURNAL == "empty" then Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false) Advance(5) end
if JOURNAL == "day" then W.units.player[7] = 6 W.now = NOW - 7200 W.sub = "Goldshire" Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false) Advance(5)
 local function Meet(p, kind, text) W.units.target = p Fire("PLAYER_TARGET_CHANGED") Advance(20) if text then Chat(kind, text, p[1] .. " " .. p[2], p[3]) end Advance(600) W.units.target = nil end
 Meet({"Odo", "Copperpot", "Player-1-1", "PALADIN", "Dwarf", "Alliance", 5}, "SAY", "Do you know where Kobold Vineyards are?")
 Meet({"Mira", "Dawnfield", "Player-1-2", "PRIEST", "Human", "Alliance", 7, "Silver Vigil"}, "WHISPER", "ty for the help with Hogger :)")
 Meet({"Sable", "Winters", "Player-1-3", "ROGUE", "Night Elf", "Alliance", 6}) Advance(NOW - W.now) end
if JOURNAL == "year" then
 local players, places, runs, rows, guilds = {}, {}, {}, {}, {}
 for i = 1, 260 do guilds[i] = Pick({"Knights of", "Order of", "The", "Sons of", "Keepers of", "Friends of"}) .. " " .. Pick(SUR1) .. Pick(SUR2) .. (i % 9 == 0 and " Trading Co" or "") end
 guilds[1] = "The Wandering Alehouse" guilds[2] = "Night Harvest" guilds[3] = "Order of the Silver Flame" -- as long as a guild's name gets
 for _, z in ipairs(ZONES) do places[#places + 1] = {zone = z, map = 1} for _, s in ipairs(SUBS[z] or {}) do places[#places + 1] = {zone = z, sub = s, map = 1} end end
 local world = #places for _, d in ipairs(DUNGEONS) do places[#places + 1] = {zone = d[1], map = 2} d[3] = #places end places[#places + 1] = {zone = "Warsong Gulch"} local wsg = #places places[#places + 1] = {zone = "Arathi Basin"}
 local used = {}
 for i = 1, 6000 do local name repeat name = Pick(FIRST) .. Pick(LAST) .. " " .. Pick(SUR1) .. Pick(SUR2) until not used[name] used[name] = true
  local horde = i % 3 == 0 local met = NOW - math.floor(330 * DAY * (1 - (i / 6000) ^ 0.8)) - R(80000)
  players[i] = {name = name, guid = "Player-1-" .. i, class = i % 40 ~= 0 and (horde and ORDER[(i % 9) + 1] == "PALADIN" and "SHAMAN" or not horde and ORDER[(i % 9) + 1] == "SHAMAN" and "PALADIN" or ORDER[(i % 9) + 1]) or nil, race = horde and Pick({"Orc", "Undead", "Tauren", "Troll"}) or Pick({"Human", "Dwarf", "Night Elf", "Gnome"}), faction = horde and "Horde" or "Alliance", gender = Pick({"male", "female"}), level = i % 40 ~= 0 and 8 + R(40) or nil, guild = R(10) > 3 and guilds[(math.floor(R(260) * R(260) / 260)) + 1] or nil, first = met, last = met, firstPlace = R(world), lastPlace = 1} end
 local function Name(i, name, class, guild, more) local p = players[i] p.name, p.class, p.guild = name, class, guild for k, v in pairs(more or {}) do p[k] = v end end
 Name(1, "Anselm Thornwood", "PRIEST", "The Wandering Alehouse", {level = 42, note = "Best healer I know. Real life friend of Berta.\nAlways has water. Owes me nothing, I owe them a lot.\nPlays Tuesday and Thursday evenings, sometimes Sunday.\nWants to do Uldaman again for the shield.", labels = {["good healer"] = true, ["Tuesday group"] = true, crafter = true, ["knows Uldaman"] = true, ["speaks German"] = true}, fav = true, tag = "friend", levels = {1, 9, 2, 42}})
 Name(2, "Bartholomew Stormwhisper", "WARLOCK", "Order of the Silver Flame", {level = 40, labels = {["good tank"] = true}, tag = "friend"})
 Name(3, "Vexa Gravewhisper", "ROGUE", "Night Harvest", {level = 47, note = "Camps the Darkshire road. Always opens from stealth.", ganker = true, ganks = 9, gapMin = 6, gapMax = 14, tag = "kos"})
 Name(4, "Pip Quickfoot", "HUNTER", nil, {level = 38, note = "Took the hammer in Deadmines without rolling, then left the group. Did it again in Gnomeregan with the staff. Do not group again, whatever the others say about them.", labels = {["ninja looter"] = true}, tag = "avoid", formerly = "Pipkin Swiftfoot", levels = {1, 11, 2, 38}})
 Name(6, "Morgrath Duskbane", "MAGE", "Night Harvest", {level = 60, high = true, ganker = true, ganks = 2, gapHigh = true})
 for i = 7, 60 do if i % 3 ~= 0 then if i % 4 == 0 then players[i].fav = true end if i % 7 == 0 then players[i].tag = "friend" end if i % 5 == 0 then players[i].labels = {[Pick({"good tank", "good healer", "crafter"})] = true} end end end
 local own = {[true] = {1, 2, 4, 5, 7, 8, 10, 11, 13, 14}, [false] = {}}
 for t = 1, 430 do local start = NOW - 330 * DAY + math.floor(t * 330 * DAY / 432) + R(20000) local kind = t % 5 == 0 and "bg" or t % 5 < 3 and "dungeon" or "group" if t % 71 == 0 then kind = "raid" end
  local d = DUNGEONS[math.min(#DUNGEONS, math.floor(t / 70) + R(2))] local run = {kind = kind, char = t % 6 == 0 and 2 or 1, start = start, stop = start + 900 + R(5000), players = {}, foes = {}, bosses = {}, place = kind == "group" and R(world) or kind == "bg" and wsg or d[3]}
  if kind == "dungeon" or kind == "raid" then run.name, run.diff = kind == "raid" and "Zul'Gurub" or d[1], "Normal" if kind == "raid" then R(6) run.bosses = {"High Priest Venoxis", "High Priestess Jeklik", "High Priestess Mar'li", "Bloodlord Mandokir", "High Priest Thekal", "High Priestess Arlokk", "Jin'do the Hexxer", "Hakkar"} else for i = 1, math.min(#d[2], R(6)) do run.bosses[i] = d[2][i] end end elseif kind == "bg" then run.name, run.result = "Warsong Gulch", Pick({"Won", "Lost"}) end
  local has = {} local function Join(list, id) if not has[id] then has[id] = true list[#list + 1] = id end end
  for _ = 1, kind == "bg" and 2 or kind == "raid" and 6 or 1 + R(2) do Join(run.players, Pick(own[true])) end
  for _ = 1, kind == "bg" and 7 or kind == "raid" and 14 or R(3) - 1 do local i = R(6000) if i % 3 == 0 then i = i - 1 end Join(run.players, i) end
  if kind == "bg" then for _ = 1, 10 do Join(run.foes, R(4) == 1 and 3 or R(1999) * 3) end end
  runs[t] = run
  for i = 1, kind == "group" and 6 or 24 do rows[#rows + 1] = {start + i * 30, Pick(run.players), kind == "bg" and "i" or "p", Pick(TEXT), run.place, t} end
  if kind == "dungeon" then for i = 1, 3 do rows[#rows + 1] = {start + 600 + i * 100, Pick(run.players), "l", Pick(LOOT), run.place, t} end end
  if kind == "bg" then for i = 1, 6 do rows[#rows + 1] = {start + 100 + i * 70, Pick(run.foes), Pick({"k", "K", "v", "a"}), Pick({"Killing blow", "Killing blow: Ambush for 912"}), run.place, t} end end end
 for i = 1, 6000 do local p, z = players[i], R(world) p.lastPlace = z local t = p.first rows[#rows + 1] = {t, i, "x", "", p.firstPlace}
  for _ = 1, i < 20 and 90 or R(5) - 1 do t = t + (R(3) == 1 and R(i < 20 and 9 or 60) * DAY or 0) + R(900) if t > NOW - 3000 then break end rows[#rows + 1] = {t, i, i % 3 == 0 and Pick({"s", "x", "e"}) or Pick({"s", "s", "y", "w", "W", "e", "x", "s"}), Pick(TEXT), z} p.last = t end
  if i % 3 == 0 and i % 10 == 0 then rows[#rows + 1] = {p.last - 60, i, Pick({"k", "v", "a"}), "Killing blow: Frostbolt for 611", z} end end
 for i = 1, 12 do rows[#rows + 1] = {NOW - i * 20 * DAY, 3, "v", "Killing blow: Ambush for " .. 600 + i * 31 .. " (level 47 against 38)", 6} rows[#rows + 1] = {NOW - i * 21 * DAY, 3, "V", "Anselm Thornwood, with Eviscerate for 1204 (level 47 against 40)", 6} rows[#rows + 1] = {NOW - i * 25 * DAY, 3, "k", "Killing blow", 6}
  for _, k in ipairs({"b", "B+", "B-", "u"}) do rows[#rows + 1] = {NOW - i * 9 * DAY - 400, 1, k, k == "u" and "Brought you back to life" or Pick(BUFFS) .. (k == "B+" and " (buffed you back)" or k == "B-" and " (no buff, emote or thanks back)" or ""), 4} end end
 rows[#rows + 1] = {NOW - 40 * DAY, 1, "m", "Uldaman on Thursday\\nHi! We are going again on Thursday at eight. Could you bring the big mana potions? I will bring the stones and some food for everyone, and Berta says she can come this time.", 1} rows[#rows + 1] = {NOW - 41 * DAY, 1, "t", "Gave 12g 40s, Large Brilliant Shard x2; received Crystal Water x40", 1}
 players[1].last, players[2].last, players[3].last, players[4].last = NOW - 5000, NOW - 9 * 3600, NOW - 2 * DAY, NOW - 26 * DAY
 table.sort(rows, function(a, b) return a[1] < b[1] end)
 local chunks, from, to, tail = {}, {}, {}, {}
 for i, r in ipairs(rows) do tail[#tail + 1] = table.concat({r[1], "p" .. r[2], r[3], players[r[2]].level or "", "z" .. r[5], "r" .. (r[6] or ""), "c" .. (r[6] and runs[r[6]].char or 1), "431:655", r[4]}, ";")
  if #tail == 500 then chunks[#chunks + 1] = table.concat(tail, "\n") from[#from + 1], to[#to + 1] = rows[i - 499][1], r[1] tail = {} end end
 PlayerJournalDB = {schema = 2, players = players, places = places, runs = runs, chunks = chunks, chunkFrom = from, chunkTo = to, tail = tail, nextPlayer = 6001, nextPlace = #places + 1, nextRun = 431, chars = {{guid = "Player-1-ME", name = "Hero Bright"}, {guid = "Player-1-ALT", name = "Little Bright"}},
  labels = {"crafter", "good healer", "good tank", "knows Uldaman", "ninja looter", "sells ore", "speaks German", "Tuesday group", "twink", "loud but nice"}}
 Load("", FILES, SRC) Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false) Advance(5) end
local function ui() return NS.ui end
local function id(n) return (NS.FindPlayer(n)) end
local function Settle() for _ = 1, 40 do Advance(0.3) end end
local function RunOf(kind) local best for i, r in pairs(NS.db.runs) do if r.kind == kind and (not best or r.start > NS.db.runs[best].start) then best = i end end return best end
-- What the tooltip of the game says over a row, a button or a picture.
local function Point(at) GameTooltip.lines, GameTooltip.up = {}, false at.__scripts.OnEnter(at) TIP = {at, GameTooltip.lines} end
local function Text(f, font, text, x, y, w) local t = f:CreateFontString(nil, "ARTWORK", font) t:SetPoint("TOPLEFT", x, -y) t:SetJustifyH("LEFT") t:SetText(text) if w then t:SetWidth(w) t:SetWordWrap(true) end return t end
-- The chat window: what others said, and the lines the journal prints.
local function ChatWindow(lines) local f = CreateFrame("Frame") f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -20) f:SetSize(560, 14 + #lines * 34) NS.Look.Fill(f, "000000", 0.6) local y = 8 for _, l in ipairs(lines) do local t = Text(f, "GameFontHighlight", l, 10, y, 540) y = y + MEASURE_H(t) + 5 end f:SetSize(560, y + 6) return f end
local function Hover(who) local p = NS.db.players[id(who)] local g = GameTooltip g:SetOwner(UIParent) g.lines = {p.name, (p.guild or "") ~= "" and p.guild or nil} table.insert(g.lines, "Level " .. (p.high and "??" or p.level) .. " " .. p.race .. " " .. LOCALIZED_CLASS_NAMES_MALE[p.class] .. " (Player)") table.insert(g.lines, p.faction)
 for i = 1, #g.lines do g:GetLeftLine(i) end NS.AddJournal(g, id(who)) local w, h = 0, 18 for i = 1, #g.lines do w = math.max(w, math.min(300, MEASURE_W(g:GetLeftLine(i)))) end
 for i = 1, #g.lines do local f = g:GetLeftLine(i) f:Show() f:SetWidth(w) h = h + MEASURE_H(f) + 2 end g.__points = nil g:SetPoint("TOPLEFT", 20, -20) g:SetSize(w + 20, h) return g end
local S = {}
function S.people() SlashCmdList.PLAYERJOURNAL("") end
function S.people_nobody() SlashCmdList.PLAYERJOURNAL("Xyzzy") end
function S.friend() NS.OpenPerson(id("Anselm Thornwood")) end
function S.friend_note() S.friend() Settle() ui().note:SetFocus() end
function S.friend_oldest() S.friend() Settle() ui().personOrder.__scripts.OnClick() end
function S.friend_nothing() S.friend() ui().personSearch:SetText("xyzzy") end
function S.long_name() NS.OpenPerson(id("Bartholomew Stormwhisper")) end
function S.hunted() NS.OpenPerson(id("Vexa Gravewhisper")) end
function S.avoided() NS.OpenPerson(id("Pip Quickfoot")) end
function S.unknown() NS.OpenPerson(40) end
function S.once() NS.OpenPerson(5987) end
function S.people_none() S.people() ui().peopleSearch:SetText("xyzzy") end
function S.people_mark() S.people() ui().onlyButtons.avoid.__scripts.OnClick() end
function S.people_mark_none() S.people() ui().onlyButtons.ganker.__scripts.OnClick() end
function S.people_label() S.people() Settle() MENU = ui().peopleLabel end
function S.people_sort() S.people() Settle() MENU = ui().peopleSort end
function S.people_card() S.friend() Settle() ui().labelRow.add.__scripts.OnClick() end
function S.people_tip() S.friend() Settle() Point(ui().banner.buffs) end
function S.people_entry_tip() S.friend() Settle() for _, r in ipairs(ui().timeline.__rows) do if not r.data.head and r.data.k ~= "R" then return Point(r) end end end
function S.people_crowd() local set = {} for i = 1, 12 do set[i] = true end NS.OpenPeople(set) end
function S.options() S.people() Settle() ui().gear.__scripts.OnClick(ui().gear) end
function S.search() NS.OpenTab(NS.TAB.search) end
function S.search_word() S.search() ui().search.text:SetText("healer") end
function S.search_none() S.search() ui().search.text:SetText("xyzzy") end
function S.search_kind() S.search() Settle() MENU = ui().search.category end
function S.search_place() S.search() Settle() MENU = ui().search.place end
function S.search_loot() S.search() ui().search.state.category = "loot" NS.RefreshSearch() end
function S.runs() NS.OpenTab(NS.TAB.runs) end
function S.run_who() NS.OpenRun(RunOf("dungeon"), "who") end
function S.run_log() NS.OpenRun(RunOf("dungeon"), "log") end
function S.run_bg() NS.OpenRun(RunOf("bg"), "who") end
function S.run_bg_log() NS.OpenRun(RunOf("bg"), "log") end
function S.run_raid() NS.OpenRun(RunOf("raid"), "who") end
function S.run_group() NS.OpenRun(RunOf("group"), "who") end
function S.run_card() S.run_bg() Settle() ui().runs.who.mine.list.__rows[1].more.__scripts.OnClick() end
function S.guilds() NS.OpenTab(NS.TAB.guilds) end
function S.guild_history() S.guilds() ui().guilds.page.views.log.__scripts.OnClick() end
function S.guild_enemy() NS.OpenGuild("Night Harvest") ui().guilds.page.views.log.__scripts.OnClick() end
function S.guild_enemy_members() NS.OpenGuild("Night Harvest") end
function S.guild_none() S.guilds() ui().guilds.search:SetText("xyzzy") end
function S.stats() NS.OpenTab(NS.TAB.stats) end
function S.stats_mine() S.stats() Settle() ui().stats.mine.__scripts.OnClick() end
function S.hover_friend() return Hover("Anselm Thornwood") end
function S.hover_enemy() return Hover("Vexa Gravewhisper") end
function S.hover_avoid() return Hover("Pip Quickfoot") end
function S.hover_stranger() return Hover(NS.db.players[5987].name) end
function S.warning() local p, q = NS.db.players[4], NS.db.players[3] W.group, W.members = true, 3 W.units.party1, W.units.party2 = {"Pip", "Quickfoot", p.guid, p.class, p.race, p.faction, p.level}, {"Vexa", "Gravewhisper", q.guid, q.class, q.race, q.faction, q.level, q.guild} Fire("GROUP_ROSTER_UPDATE") Advance(3) return NS.warning end
function S.recap() NS.RunLeft(RunOf("dungeon")) Advance(4) return NS.recap end
function S.thanks() NS.OfferThanks(1, "u", "", GetTime()) NS.OfferThanks(2, "b", "Arcane Intellect", GetTime()) return NS.thanksBox end
function S.chat() W.prints = {} local p, q = NS.db.players[1], NS.db.players[2] p.talk, q.talk = NOW - 9 * DAY, NOW - 9 * DAY
 for _, r in pairs(NS.db.runs) do r.stop = math.min(r.stop, NOW - 3 * DAY) end
 Chat("WHISPER", "up for Uldaman tonight?", p.name, p.guid) Advance(1) W.group, W.members = true, 3 W.units.party1, W.units.party2 = {"Bartholomew", "Stormwhisper", q.guid, q.class, q.race, q.faction, q.level, q.guild}, {"Pip", "Quickfoot", NS.db.players[4].guid, "HUNTER", "Dwarf", "Alliance", 38} Fire("GROUP_ROSTER_UPDATE") Advance(3)
 local icon = NS.Look.Icon("journal", 13) .. " " local out = {"|cffff80ff" .. icon .. "[" .. p.name .. "] whispers: up for Uldaman tonight?|r", unpack(W.prints)} return ChatWindow(out) end
function S.status() W.prints = {} SlashCmdList.PLAYERJOURNAL("status") return ChatWindow(W.prints) end
function S.chat_first() Settle() return ChatWindow(#W.prints > 0 and W.prints or {"(the journal prints nothing when it is new)"}) end
function Scene(name) MENU, TIP = nil, nil local shown = S[name]() Settle() return shown end
PAGES = {empty = "people options search runs guilds stats status chat_first", day = "people once_met search runs guilds guild_history stats",
 year = "people people_nobody friend friend_note friend_oldest friend_nothing long_name hunted avoided unknown once people_none people_mark people_mark_none people_label people_sort people_card people_tip people_entry_tip people_crowd options search search_word search_none search_kind search_place search_loot runs run_who run_log run_bg run_bg_log run_raid run_group run_card guilds guild_history guild_enemy guild_enemy_members guild_none stats stats_mine hover_friend hover_enemy hover_avoid hover_stranger warning recap thanks chat status"}
function S.once_met() NS.OpenPerson(id("Mira Dawnfield")) end
