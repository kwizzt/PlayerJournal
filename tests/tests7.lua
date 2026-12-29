-- Total RP 3's tooltip, the group finder, and buffs, revives and thanks.
local n = 0
local function eq(a, b, what)
	n = n + 1
	if a ~= b then error(("FAIL %s: got %s, want %s"):format(what, tostring(a), tostring(b)), 2) end
end
local function has(text, part, what)
	n = n + 1
	if not text or not text:find(part, 1, true) then error(("FAIL %s: %q not in %q"):format(what, part, tostring(text)), 2) end
end
W.units.player = {"Hero", "Bright", "Player-1-ME", "PRIEST", "Human", "Alliance", 24}
AddTRP3()
Load("", FILES, SRC)
Fire("PLAYER_LOGIN")
Fire("PLAYER_ENTERING_WORLD", true, false)
Advance(100)

local TOBIN = {"Tobin", "Harrow", "Player-1-T", "MAGE", "Human", "Alliance", 21}
local ROLAND = {"Roland", "Vale", "Player-1-R", "WARRIOR", "Human", "Alliance", 22}
local MIRA = {"Mira", "Dawn", "Player-1-D", "DRUID", "Night Elf", "Alliance", 23}
local KNOWN = {TOBIN, ROLAND, MIRA}
W.known = {}
for _, u in ipairs(KNOWN) do W.known[u[3]] = u end
local function Id(u) return (NS.FindPlayer(u[1] .. " " .. u[2])) end
local function P(u) return NS.db.players[Id(u)] end
local function Target(u) W.units.target = u Fire("PLAYER_TARGET_CHANGED") end
local function LastRow() return NS.db.tail[#NS.db.tail] end
local function RowOf(u, kind)
	local found
	for _, row in ipairs(NS.db.tail) do
		if row:find(";p" .. Id(u) .. ";" .. kind .. ";", 1, true) then found = row end
	end
	return found
end
local function Said(part)
	for _, line in ipairs(W.prints) do if line:find(part, 1, true) then return line end end
end

-- Total RP 3 -----------------------------------------------------------------
Target(TOBIN) Target(nil)
local theirs = TRP3_CharacterTooltip
local function Count(tip, part)
	local c = 0
	for _, line in ipairs(tip.lines) do if line:find(part, 1, true) then c = c + 1 end end
	return c
end
local function Hover(u)
	W.units.mouseover = u
	GameTooltip:SetOwner(UIParent) GameTooltip:AddLine(u[1])
	W.tooltip(GameTooltip, {guid = u[3]})
	ShowTRP3("mouseover")
end
Hover(TOBIN)
eq(Count(theirs, "First met"), 1, "our lines move to Total RP 3's tooltip")
eq(theirs.shows, 2, "it is made larger for them")
GameTooltip:Hide()
eq(Count(theirs, "First met"), 1, "and are not added twice")
ShowTRP3("mouseover")
eq(Count(theirs, "First met"), 1, "but again after it was filled again")
W.trpHides = false
Hover(TOBIN)
eq(Count(theirs, "First met"), 0, "nothing when the game's tooltip stays")
eq(Count(GameTooltip, "First met"), 1, "because it is there")
W.trpHides = true
NS.db.settings.hover = false Hover(TOBIN)
eq(Count(theirs, "First met"), 0, "the option turns it off") NS.db.settings.hover = true
theirs.isFading = true
theirs:SetOwner(UIParent) GameTooltip:Hide()
eq(Count(theirs, "First met"), 0, "not while it fades")
Hover(MIRA)
eq(Count(theirs, "First met"), Id(MIRA) and 1 or 0, "nothing for a stranger")
W.units.mouseover = nil

-- Group finder ----------------------------------------------------------------
local tip = OpenFinder()
W.listings = {{"Tobin Harrow", 3, members = {"Tobin Harrow", "Nobody Known", "Roland Vale"}}, {"Nobody Known", 1, members = {"Nobody Known"}}, {"Tobin Harrow", 1, hasSelf = true}, {"Someone Else", 3, members = {"Someone Else", "Tobin Harrow"}}}
Target(ROLAND) Target(nil)
local function Entry(i) local e = FinderEntry(i) LFGBrowseSearchEntry_Update(e) return e.Name:GetText() end
has(Entry(1), "logo.tga", "a journal icon before a leader you know")
has(Entry(1), "Tobin Harrow", "and the name")
eq(Entry(2), "Nobody Known", "strangers stay as they are")
eq(Entry(3), "Tobin Harrow", "so does your own listing")
has(Entry(4), "logo.tga", "a member you know counts")
NS.ToggleTag(Id(ROLAND), "avoid")
has(Entry(1), "AlertNew", "a warning for someone you avoid") NS.ToggleTag(Id(ROLAND), "avoid")
LFGBrowseSearchEntryTooltip_UpdateAndShow(tip, 1)
local part = NS.finderPart
eq(part:IsShown(), true, "history in the finder's tooltip")
has(part.text:GetText(), "Led by |cff3fc7ebTobin Harrow", "names the leader")
has(part.text:GetText(), "Roland Vale|r: last seen", "and one line for the member")
eq(tip:GetHeight() > 120, true, "with room made for it")
LFGBrowseSearchEntryTooltip_UpdateAndShow(tip, 2)
eq(part:IsShown(), false, "not for strangers")
eq(tip:GetHeight(), 100, "whose tooltip keeps its size")
LFGBrowseSearchEntryTooltip_UpdateAndShow(tip, 4)
eq(part.text:GetText():find("Led by"), nil, "no leader when only a member is known")
W.locked = true Entry(1) LFGBrowseSearchEntryTooltip_UpdateAndShow(tip, 1)
eq(part:IsShown(), false, "nothing while the game hides names") W.locked = false
NS.db.settings.finder = false
eq(Entry(1), "Tobin Harrow", "the option turns it off") NS.db.settings.finder = true

-- Receiving -------------------------------------------------------------------
local aura = 0
local function Give(unit, u, spell, left) aura = aura + 1
	table.insert(W.auras[unit], 1, {W.spells[spell], spell, u and u[3] or "Player-1-ME", 3600, W.clock + (left or 3600), aura})
	if unit == "player" then Fire("UNIT_AURA", "player") end
end
local box = function() return NS.thanksBox end
W.units.nameplate1 = MIRA
Give("player", MIRA, 1126)
Advance(1)
eq(P(MIRA).buffs, 1, "a stranger's buff makes a profile and counts")
has(RowOf(MIRA, "b"), "Mark of the Wild", "with the spell")
eq(box():IsShown(), true, "the box offers thanks")
eq(box().thank.__attr.macrotext, "/thank Mira Dawn", "with the game's own command")
Fire("UNIT_AURA", "player") Advance(1)
eq(P(MIRA).buffs, 1, "the same buff counts once")
-- thanking
box().thank.__scripts.PostClick()
eq(box():IsShown(), false, "the box goes away")
Chat("TEXT_EMOTE", "You thank Mira.", "Hero Bright", "Player-1-ME")
eq(NS.db.stats.thanksSent, 1, "the thank-you is seen")
has(RowOf(MIRA, "E"), "You thank Mira", "and saved with them")
Advance(4)
eq(NS.db.stats.thanksFailed, 0, "so it did not fail")
-- one that does not work
Advance(700)
Give("player", MIRA, 21562) Advance(1)
eq(box():IsShown(), true, "a later buff offers again")
box().thank.__scripts.PostClick() Advance(4)
eq(NS.db.stats.thanksFailed, 1, "no emote seen")
has(Said("showed no thank-you"), "Mira", "is told")
-- during a fight
Advance(700)
W.combat = true Fire("PLAYER_REGEN_DISABLED")
Give("player", TOBIN, 1459) Advance(60)
eq(P(TOBIN).buffs, nil, "hidden during a fight")
W.combat = false Fire("PLAYER_REGEN_ENABLED") Advance(2)
eq(P(TOBIN).buffs, 1, "found after it")
eq(tonumber(RowOf(TOBIN, "b"):match("^%d+")) <= W.now - 60, true, "with the time it was cast")
eq(box():IsShown(), true, "and thanks are offered then")
W.combat = true Fire("PLAYER_REGEN_DISABLED")
eq(box():IsShown(), false, "the box hides for the next fight")
W.combat = false Fire("PLAYER_REGEN_ENABLED") Advance(2)
eq(box():IsShown(), true, "and comes back")
Advance(31)
eq(box():IsShown(), false, "it leaves by itself")
-- group members and short buffs
W.group, W.members, W.units.party1 = true, 2, ROLAND Fire("GROUP_ROSTER_UPDATE") Advance(5)
Give("player", ROLAND, 21562) Advance(1)
eq(P(ROLAND).buffs, nil, "a group member's buff is no favor")
W.group, W.members, W.units.party1 = false, 0, nil Fire("GROUP_ROSTER_UPDATE") Advance(5)
W.auras.player[1] = {"Renew", 139, "Player-1-R", 12, W.clock + 12, 999} Fire("UNIT_AURA", "player") Advance(1)
eq(P(ROLAND).buffs, nil, "nor is a heal")
W.auras.player = {}

-- Giving ----------------------------------------------------------------------
Advance(4000)
local cast = 0
local function Buff(u, spell, unread)
	cast = cast + 1
	Target(u)
	W.auras.target = {}
	if not unread then Give("target", nil, spell) end
	Fire("UNIT_SPELLCAST_SENT", "player", u[1], "cast" .. cast, spell)
	Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast" .. cast, spell)
	Advance(1)
end
Buff(ROLAND, 21562)
has(RowOf(ROLAND, "B"), "Fortitude", "your buff is saved")
eq(P(ROLAND).unanswered, nil, "and not judged yet")
Advance(125)
eq(P(ROLAND).unanswered, 1, "no answer in two minutes")
has(RowOf(ROLAND, "B-"), "Fortitude (no emote or thanks back)", "a warrior has no buff to give")
eq(NS.GaveText(P(ROLAND)), "You buffed them 1 time, 1 with no emote or thanks back", "in words")
-- answers
Buff(ROLAND, 21562) Chat("SAY", "ty!", "Roland Vale", "Player-1-R") Advance(125)
eq(P(ROLAND).answered, 1, "thanks count")
has(RowOf(ROLAND, "B+"), "(said thanks)", "and are named")
Buff(ROLAND, 21562) Chat("TEXT_EMOTE", "Roland bows before you.", "Roland Vale", "Player-1-R") Advance(125)
eq(P(ROLAND).answered, 2, "an emote counts")
Buff(ROLAND, 21562) Chat("SAY", "anyone for Hogger", "Roland Vale", "Player-1-R") Advance(125)
eq(P(ROLAND).unanswered, 2, "other words do not")
Buff(TOBIN, 21562) Advance(10) Give("player", TOBIN, 1459) Advance(2)
eq(P(TOBIN).answered, 1, "a buff back counts")
eq(box():IsShown(), false, "and needs no thanks")
Advance(300) Buff(TOBIN, 21562)
eq(P(TOBIN).answered, 2, "so does one still on you")
W.auras.player = {}
-- two buffs in a row
Advance(4000) Buff(MIRA, 21562) W.spells[976] = "Shadow Protection" Buff(MIRA, 976) Advance(125)
eq(P(MIRA).unanswered, 1, "two buffs are one favor")
has(RowOf(MIRA, "B-"), "Fortitude, Shadow Protection (no buff, emote", "with both named")
-- during a fight
Advance(200) W.combat = true Fire("PLAYER_REGEN_DISABLED")
Buff(MIRA, 21562) Advance(30) Give("player", MIRA, 1126) Advance(200)
eq(P(MIRA).unanswered, 1, "not judged while the game hides buffs")
W.combat = false Fire("PLAYER_REGEN_ENABLED") Advance(10)
eq(P(MIRA).unanswered, 1, "their buff from the fight is found first")
eq(P(MIRA).answered, 1, "and counts as the answer")
W.auras.player = {}
Advance(4000) W.combat = true Buff(MIRA, 21562) Advance(300) W.combat = false Fire("PLAYER_REGEN_ENABLED") Advance(10)
eq(P(MIRA).unanswered, 2, "none in the fight is known after it")
-- unknown
Advance(200) Buff(MIRA, 21562) Fire("PLAYER_ENTERING_WORLD", false, false) Advance(130)
eq(P(MIRA).unanswered, 2, "a loading screen makes it unknown")
has(RowOf(MIRA, "B"), "Fortitude", "which is saved as that")
-- not a favor
Advance(200) local before = #NS.db.tail
W.auras.target = {} Buff(ROLAND, 139, true)
eq(RowOf(ROLAND, "B"), nil, "a heal is not a buff")
W.units.target = W.units.player Fire("UNIT_SPELLCAST_SENT", "player", "Hero", "self", 21562) Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "self", 21562) Advance(130)
eq(#NS.db.tail - before <= 1, true, "nor is one on yourself") -- a crossed path
Fire("UNIT_SPELLCAST_SENT", "player", Secret(), "hidden", 21562)
eq(NS.db.stats.buffsHidden, 1, "a hidden target is counted for /pj status")
W.inst = {"The Deadmines", "party", 1, "Normal", 5, 0, false, 36} Fire("PLAYER_ENTERING_WORLD", false, false) Advance(5)
Buff(ROLAND, 21562) Advance(130)
eq(RowOf(ROLAND, "B"), nil, "nothing in a dungeon")
W.inst = {"Elwynn Forest", "none", 0, "", 0, 0, false, 0} Fire("PLAYER_ENTERING_WORLD", false, false) Advance(5)
-- A row moved into a chunk is still found.
Buff(ROLAND, 21562) for _ = 1, NS.CHUNK do NS.Log("x", Id(TOBIN), "") end Advance(130)
eq(P(ROLAND).unanswered, 3, "counted")
has(table.concat(NS.db.chunks, "\n"), ";p" .. Id(ROLAND) .. ";B-;", "and rewritten in the chunk")

-- Revives ---------------------------------------------------------------------
Advance(700) W.dead = true
Target(TOBIN) Fire("RESURRECT_REQUEST", "Tobin") AcceptResurrect() Advance(4)
eq(P(TOBIN).revives, 1, "a stranger's revive")
eq(box():IsShown(), false, "no box while you are dead")
W.dead = false Advance(4)
eq(box():IsShown(), true, "but after")
has(box().title:GetText(), "revived you", "it says why")
Chat("WHISPER_INFORM", "thank you so much", "Tobin Harrow", "Player-1-T")
eq(box():IsShown(), false, "a whisper with thanks closes it")
eq(NS.HelpText(P(TOBIN)), "buffed you 2 times, revived you 1 time", "in words")

-- Words -----------------------------------------------------------------------
for _, text in ipairs({"ty", "Thanks!", "thx m8", "THANK YOU", "danke dir", "merci", "gracias", "obrigado", "спасибо", "谢谢", "감사합니다", "tyvm :)"}) do eq(NS.IsThanks(text), true, text) end
for _, text in ipairs({"party", "type", "no", "tank here", "city", "thousand"}) do eq(NS.IsThanks(text), false, text) end

-- Pages -----------------------------------------------------------------------
SlashCmdList.PLAYERJOURNAL("status")
has(Said("Thank-you button"), "worked 1 of 2 times", "status names the button")
has(Said("Group finder"), "leader", "and the group finder")
NS.OpenPerson(Id(TOBIN)) Advance(1)
has(NS.ui.personFacts:GetText(), "Buffed you 2 times, revived you 1 time", "the profile's line")
eq(NS.ui.personFacts:GetText():find("You buffed them"), nil, "without the buffs you gave")
local pill = NS.ui.banner.buffs
eq(pill:IsShown(), true, "which are on a pill")
local function Numbers(p) local out = {} for _, k in ipairs(p.__kids) do if k.__kind == "FontString" then out[#out + 1] = k:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "" end end return table.concat(out, "/") end
eq(Numbers(pill), "2/0", "with a 0 for the other half")
NS.OpenPerson(Id(ROLAND)) Advance(1) eq(Numbers(pill), "2/3", "both halves")
pill.__scripts.OnEnter(pill) eq(GameTooltip.lines[1], "You buffed them 5 times, 3 with no emote or thanks back", "in words when you point at it")
local stranger = NS.GetPlayer("New Face", nil, "chat") NS.OpenPerson(stranger) Advance(1) eq(pill:IsShown(), false, "none for someone you never buffed")
-- The pill in both tooltips
local function PillOf(tip) for _, k in ipairs(tip.__kids) do if k.__kind == "Frame" and k.__h == 18 then return k end end end
Hover(ROLAND) for i, t in ipairs({GameTooltip, theirs}) do eq(PillOf(t):IsShown(), true, "pill in tooltip " .. i) eq(Numbers(PillOf(t)), "2/3", "with its numbers") eq(Count(t, "spacer:18:" .. PillOf(t).__w), 1, "over a row of its size") eq(Count(t, "sparkle"), 0, "and not as text too") end
W.units.mouseover = nil
GameTooltip:SetOwner(UIParent) theirs:SetOwner(UIParent) eq(PillOf(theirs):IsShown(), false, "gone when the tooltip is emptied")
Hover(MIRA) W.units.mouseover = nil
W.listings = {{"Roland Vale", 1, members = {"Roland Vale"}}} LFGBrowseSearchEntryTooltip_UpdateAndShow(tip, 1) has(NS.finderPart.text:GetText(), "sparkle.tga", "the group finder has it as text")
NS.OpenPerson(Id(TOBIN)) Advance(1)
NS.ui.personFilter.category = "help"
local rows NS.Search({playerId = Id(ROLAND), kinds = NS.KindsOf("help")}, "t", function(r) rows = r end) Advance(1)
eq(#rows > 3, true, "the filter finds them")
NS.OpenTab(NS.TAB.stats) Advance(1)
eq(NS.ui.stats.tiles.unanswered.value:GetText(), "5 of 10", "Stats for everyone")
NS.ui.stats:Show(NS.charId) Advance(1)
eq(NS.ui.stats.tiles.unanswered.value:GetText(), "5 of 10", "and from the log for one character")

NS.db.settings.buffs, NS.db.settings.thanks = false, false
local rowsBefore = P(ROLAND).buffs Give("player", ROLAND, 1459) Advance(2)
eq(P(ROLAND).buffs, rowsBefore, "both options off: nothing saved")
eq(box():IsShown(), false, "and nothing offered")
print(n .. " checks passed (Total RP 3, group finder, buffs)")
