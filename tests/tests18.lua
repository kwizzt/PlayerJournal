-- The journal icon in Chattynator, which changes names after the game's filter. Run by run.py.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local changes = {} W.senderName = nil
-- Like its level option: finds nothing when something other than a color stands before the name.
local function Level(data) data.text = data.text:gsub("(|Hplayer:[^|]+|h%[)(|cff%x%x%x%x%x%x)([^|]+|r%])", "%125:%2%3", 1) end
Chattynator = {API = {AddModifier = function(f) table.insert(changes, f) end}}
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 26}
Load("", FILES, SRC) table.insert(changes, Level) -- even if it is set up later than the journal
Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false) Advance(5)
eq(#changes, 2, "one change of ours") eq(changes[1], Level, "after the level") eq(W.senderName, nil, "not in the game's filter too")
W.units.target = {"Mira", "Dawn", "Player-1-Mira", "PALADIN", "Human", "Alliance", 22} Fire("PLAYER_TARGET_CHANGED") Advance(5) W.units.target = nil
NS.db.players[NS.FindPlayer("Mira Dawn")].note = "hi" Advance(4000) local icon = NS.Look.Icon("journal", 0) .. " "
local function Show(text, player) local data = {text = text, typeInfo = {player = player}} for _, f in ipairs(changes) do if not issecretvalue(data.text) then f(data) end end return data.text end
local function Said(name) return "|Hplayer:" .. name .. ":1:CHANNEL:1|h[|cfff58cba" .. name .. "|r]|h: hello" end
eq(Show(Said("Mira Dawn"), {name = "Mira Dawn"}), "|Hplayer:Mira Dawn:1:CHANNEL:1|h[" .. icon .. "25:|cfff58cbaMira Dawn|r]|h: hello", "icon and level")
eq(Show(Said("Some Stranger"), {name = "Some Stranger"}), "|Hplayer:Some Stranger:1:CHANNEL:1|h[25:|cfff58cbaSome Stranger|r]|h: hello", "a stranger keeps the level")
local online = "|Hplayer:Mira Dawn|h[Mira Dawn]|h has come online." eq(Show(online), online, "a line nobody says")
NS.db.settings.chatIcon = false eq(Show(Said("Mira Dawn"), {name = "Mira Dawn"}):find(icon, 1, true), nil, "switched off")
-- Without it, or with one that cannot do this, the game's filter does the work.
for _, c in ipairs{false, {}, {API = {}}} do Chattynator, W.senderName, W.events = c or nil, nil, {} Load("", FILES, SRC) eq(W.senderName ~= nil, true, "the game's filter") end
Chattynator = nil
print(n .. " checks passed (icon in Chattynator)")
