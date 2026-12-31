-- The journal icon in ElvUI's chat, which hands every finished line to the addon. Run by run.py.
local n = 0
local function eq(a, b, what) n = n + 1 if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end end
local filters, asked = {}, nil
ElvUI = {{GetModule = function(_, name, silent) asked = name eq(silent, true, "no error without the module") return {AddPluginMessageFilter = function(_, f) table.insert(filters, f) end} end}}
W.units.player = {"Hero", "Bright", "Player-1-ME", "MAGE", "Human", "Alliance", 26}
Load("", FILES, SRC) ElvUI = nil eq(asked, "Chat", "the chat module") eq(#filters, 1, "one filter") local Line = filters[1]
Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD", true, false) Advance(5)
W.units.target = {"Mira", "Dawn", "Player-1-Mira", "PALADIN", "Human", "Alliance", 22} Fire("PLAYER_TARGET_CHANGED") Advance(5) W.units.target = nil
local id = NS.FindPlayer("Mira Dawn") NS.db.players[id].note = "hi" local icon = NS.Look.Icon("journal", 0) .. " "
local SAY = "|Hplayer:Mira Dawn:1:SAY:|h[|cfff58cbaMira Dawn|r]|h says: hello"
eq(Line(SAY), SAY, "met just now") Advance(4000)
eq(Line(SAY), "|Hplayer:Mira Dawn:1:SAY:|h[" .. icon .. "|cfff58cbaMira Dawn|r]|h says: hello", "before the name") eq(Line(Line(SAY)), Line(SAY), "never twice")
eq(Line("|Hchannel:GUILD|h[G]|h |Hplayer:Mira Dawn:2:GUILD:|h[Mira Dawn]|h: hi"), "|Hchannel:GUILD|h[G]|h |Hplayer:Mira Dawn:2:GUILD:|h[" .. icon .. "Mira Dawn]|h: hi", "after the channel")
eq(Line("|Hplayer:Mira Dawn:3:TEXT_EMOTE:|hMira Dawn|h waves."), "|Hplayer:Mira Dawn:3:TEXT_EMOTE:|h" .. icon .. "Mira Dawn|h waves.", "emote")
eq(Line("|HplayerCommunity:Mira Dawn:7:8:1:2|h[Mira Dawn]|h: hey"), "|HplayerCommunity:Mira Dawn:7:8:1:2|h[" .. icon .. "Mira Dawn]|h: hey", "community")
for _, s in ipairs{"", "Mira Dawn says: boo", "|Hplayer:Some Stranger:4:SAY:|h[Some Stranger]|h says: |Hplayer:Mira Dawn:1:SAY:|h[Mira Dawn]|h", "|HBNplayer:|Kq1|k:0:5:BN_WHISPER:|Kq1|k|h[|Kq1|k]|h whispers: yo", "|Hplayer:|Kq1|k:6:SAY:|h[x]|h"} do eq(Line(s), s, "left alone") end
local hidden = Secret() eq(rawequal(Line(hidden), hidden), true, "a hidden line")
NS.db.settings.chatIcon = false eq(Line(SAY), SAY, "switched off") NS.db.settings.chatIcon = true
-- At the next login ElvUI shows its older lines before the journal is ready.
W.events, W.timers = {}, {} ElvUI = {{GetModule = function() return {AddPluginMessageFilter = function(_, f) Line = f end} end}} Load("", FILES, SRC)
eq(NS.ready, nil, "not ready") eq(Line(SAY):find(icon, 1, true) ~= nil, true, "older lines")
-- ElvUI without its chat module, and no ElvUI at all.
W.events, W.timers = {}, {} ElvUI = {{GetModule = function() end}} Load("", FILES, SRC) ElvUI = nil Load("", FILES, SRC) eq(#filters, 1, "nothing to hook into")
eq(W.senderName("Mira Dawn"), icon .. "<Mira Dawn>", "the game's own chat")
print(n .. " checks passed (icon in ElvUI chat)")
