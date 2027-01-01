-- Turns chat lines into journal entries: messages, duels and loot.
local _, ns = ...
local Plain, isSecret = ns.Plain, ns.isSecret

-- Chat -----------------------------------------------------------------------

-- why: creates a profile, see Why. known: only kept for players who already have one.
-- own: your own lines are kept too, so conversations read in full.
local CHAT = {
	CHAT_MSG_SAY = { k = "s", why = "chat", own = true },
	CHAT_MSG_YELL = { k = "y", why = "chat", own = true },
	CHAT_MSG_EMOTE = { k = "e", why = "chat", own = true, custom = true },
	CHAT_MSG_TEXT_EMOTE = { k = "e", why = "chat", own = true },
	CHAT_MSG_WHISPER = { k = "w", why = "whisper" },
	CHAT_MSG_WHISPER_INFORM = { k = "W", why = "whisper", own = true },
	CHAT_MSG_PARTY = { k = "p", why = "group", own = true },
	CHAT_MSG_PARTY_LEADER = { k = "p", why = "group", own = true },
	CHAT_MSG_RAID = { k = "r", why = "group", own = true },
	CHAT_MSG_RAID_LEADER = { k = "r", why = "group", own = true },
	CHAT_MSG_RAID_WARNING = { k = "r", why = "group", own = true },
	CHAT_MSG_INSTANCE_CHAT = { k = "i", why = "group", own = true },
	CHAT_MSG_INSTANCE_CHAT_LEADER = { k = "i", why = "group", own = true },
	CHAT_MSG_GUILD = { k = "g", known = "guild" },
	CHAT_MSG_OFFICER = { k = "g", known = "guild" },
	CHAT_MSG_CHANNEL = { k = "c", known = "general" },
	CHAT_MSG_COMMUNITIES_CHANNEL = { k = "c", known = "general" },
	CHAT_MSG_BN_WHISPER = { k = "w", why = "whisper", bnet = true },
	CHAT_MSG_BN_WHISPER_INFORM = { k = "W", why = "whisper", bnet = true },
}

-- Game channels by number, so this works in every language. Custom channels
-- have number 0. Trade, services and group-finder channels are never kept.
local KEEP_CHANNEL = { [0] = true, [1] = true, [22] = true } -- custom, General, LocalDefense

-- Kinds of chat that reach you from anywhere.
local FROM_AFAR = { w = true, W = true, g = true, c = true, p = true, r = true, i = true }

-- Battle.net names are placeholders that mean nothing once saved, so these
-- whispers are filed under the character the friend is playing.
local function BattleNetCharacter(bnID)
	if not Plain(bnID) or bnID == 0 then return nil end
	local acc = C_BattleNet.GetAccountInfoByID(bnID)
	local game = acc and acc.gameAccountInfo
	if not ns.PlaysHere(game) or not Plain(game.characterName) then return nil end
	return ns.CanonName(game.characterName, Plain(game.realmName)), Plain(game.playerGuid)
end

-- Why someone gets a profile for this, or nil when they don't: strangers who talk near you
-- are an option.
local function Why(rule)
	if rule.why == "chat" and not ns.db.settings.talk then return nil end
	return rule.why
end

local function SaveChat(rule, text, name, guid, bnID, channel, ctx)
	guid = Plain(guid)
	if not ns.IsPlayerGUID(guid) then guid = nil end
	if rule.bnet then
		name, guid = BattleNetCharacter(bnID)
	else
		name = ns.CanonName(name)
	end
	if not name then return end
	if rule.custom then text = name .. " " .. text end

	-- Without words, what is left is that you met or were in touch.
	if rule.known and not (ns.db.settings.words and ns.db.settings[rule.known]) then
		local id = ns.IsThanks(text) and ns.GetPlayer(name, guid)
		if id then ns.Replied(id, "said thanks") end
		return
	end
	local kind = rule.k
	if kind == "c" and channel then kind = "c/" .. channel:gsub("[;/%c]", " ") end

	if ns.IsMine(name, guid) then
		if not rule.own then return end
		local id = not ctx and ns.ThankedIn(rule.k, text) or 0
		if rule.k == "e" and not ctx then
			-- "You wave at Name": file it with the player it was aimed at.
			local target, targetGuid = ns.WhoIs("target")
			local first = target and target:match("^[^ %-]+")
			if id == 0 and first and text:find(first, 1, true) then
				id = ns.GetPlayer(target, targetGuid, Why(rule)) or 0
			end
		end
		if id ~= 0 then ns.Thanked(id) end
		-- What you say stays a line of the conversation around you.
		if rule.k ~= "e" then id = 0 end
		ns.LogWords(id == 0 and kind or "E", id, text, ctx)
		return
	end

	local id = ns.GetPlayer(name, guid, Why(rule))
	if not id then return end
	-- Asked before this message counts as contact. Late messages are no news.
	if rule.k == "w" and not rule.bnet and not ctx then ns.CheckWhisper(id) end
	ns.RefreshPlayer(id, guid, FROM_AFAR[rule.k])
	ns.LogWords(kind, id, text, ctx)
	if rule.k == "e" then
		ns.Replied(id, "answered with an emote")
	elseif rule.k == "W" then
		if ns.IsThanks(text) or not ctx and ns.ThankedIn("W") == id then ns.Thanked(id) end
	elseif ns.IsThanks(text) then
		ns.Replied(id, "said thanks")
	end
end

local function OnChat(event, text, name, _, _, _, _, zoneChannel, _, channel, _, line, guid, bnID)
	local rule = CHAT[event]
	if event == "CHAT_MSG_CHANNEL" then
		-- A hidden number could be that of Trade.
		if isSecret(zoneChannel) or not KEEP_CHANNEL[zoneChannel or 0] then return end
		channel = Plain(channel)
	else
		channel = nil
	end
	if isSecret(text) or isSecret(name) or isSecret(guid) or isSecret(bnID) then
		-- Battle.net senders cannot be looked up again by line, so those are not held.
		local words = ns.db.settings.words
		if not rule.bnet and (words or not rule.known) then ns.Hold(event, line, channel, not words) end
		return
	end
	if not text or text == "" then return end
	SaveChat(rule, text, name, guid, bnID, channel)
end
for event in pairs(CHAT) do ns.On(event, OnChat) end

-- The game's own lines ---------------------------------------------------------

-- Turns the game's texts, such as "%s receives loot: %s.", into patterns that find the
-- parts again. Each is { global, pat, order }: part i of a match is value order[i] of
-- the text, which other languages may put in another order.
function ns.Patterns(...)
	local out = {}
	for i = 1, select("#", ...) do
		local global = select(i, ...)
		if global then
			local order = {}
			local pat = global:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
			-- After escaping, "%1$s" reads "%1%$s".
			pat = pat:gsub("%%(%d)%%%$[sd]", function(n) order[#order + 1] = tonumber(n) return "(.+)" end)
			pat = pat:gsub("%%[sd]", function() order[#order + 1] = #order + 1 return "(.+)" end)
			out[#out + 1] = { global = global, pat = "^" .. pat .. "$", order = order }
		end
	end
	return out
end

local Patterns = ns.Patterns

-- Duels ---------------------------------------------------------------------

local DUEL_LASTS = 900 -- seconds; after that its end was missed

local duel -- the one you are in: { name, id, t }
local dueledAt = {} -- player id -> when a duel with them last ended

-- What your duel lines look like: { global, pat, order }, see Patterns.
local duelPatterns = Patterns(DUEL_WINNER_KNOCKOUT, DUEL_WINNER_RETREAT)

local function InDuel() return duel ~= nil and GetTime() - duel.t < DUEL_LASTS end

-- Whether you fought this player in a duel, now or since `since`.
function ns.Dueled(id, since)
	return InDuel() and duel.id == id or (dueledAt[id] or -1) >= since
end

local function DuelLine(text, ctx)
	for _, d in ipairs(duelPatterns) do
		local a, b = text:match(d.pat)
		if a then
			local winner, loser = a, b
			if d.order[1] == 2 then winner, loser = b, a end
			local won = ns.SameName(winner, ns.me)
			local lost = ns.SameName(loser, ns.me)
			if won == lost then return end -- somebody else's duel
			local other = won and loser or winner
			local id
			if duel and ns.SameName(other, duel.name) then
				id = duel.id
			else
				id = ns.GetPlayer(ns.CanonName(other), nil, "duel")
			end
			if id then
				dueledAt[id] = GetTime()
				local fled = d.global == DUEL_WINNER_RETREAT and (won and " (they fled)" or " (you fled)") or ""
				ns.Log("d", id, (won and "You won a duel" or "You lost a duel") .. fled, ctx)
			end
			duel = nil
			return
		end
	end
end

local function DuelWith(name, id)
	if id then duel = { name = name, id = id, t = GetTime() } end
end

local function OnDuelRequested(_, name)
	name = ns.CanonName(name)
	if name then DuelWith(name, ns.GetPlayer(name, nil, "duel")) end
end
ns.On("DUEL_REQUESTED", OnDuelRequested)
ns.On("DUEL_TO_THE_DEATH_REQUESTED", OnDuelRequested)

local function OnStartDuel(who)
	if isSecret(who) then return end
	local unit = type(who) == "string" and who ~= "" and who or "target"
	if ns.IsPlayerUnit(unit) then DuelWith((ns.WhoIs(unit)), ns.Snapshot(unit, "duel")) end
end
ns.On("PLAYER_LOGIN", function()
	if StartDuel then hooksecurefunc("StartDuel", OnStartDuel) end
end)

-- Loot ----------------------------------------------------------------------

-- The texts for more than one of an item come first, as they also match the others.
local lootOwn = Patterns(LOOT_ITEM_SELF_MULTIPLE, LOOT_ITEM_SELF)
local lootOthers = Patterns(LOOT_ITEM_MULTIPLE, LOOT_ITEM)

-- A loot line may name someone by first name only, so group members are matched
-- on that too. Never creates a profile: group members already have one.
local function LootOwner(said, name, guid, run)
	local id = ns.FindPlayer(ns.CanonName(name), Plain(guid)) or ns.FindPlayer(ns.CanonName(said))
	if id then return id end
	for _, pid in ipairs(run.players) do
		local p = ns.db.players[pid]
		if p and ns.SameName(said, p.name) then return pid end
	end
end

-- Who picked something up: a player id, 0 for you, or nil when the line is about
-- something else. The same event also reports rolls ("... won: ...").
local function LootedBy(text, name, guid, run)
	for _, l in ipairs(lootOwn) do
		if text:match(l.pat) then return 0 end
	end
	for _, l in ipairs(lootOthers) do
		local parts = { text:match(l.pat) }
		for i, value in ipairs(l.order) do
			if value == 1 and parts[i] then return LootOwner(parts[i], name, guid, run) end
		end
	end
end

local function LootLine(text, name, guid, ctx)
	local runId = ns.runId
	if ctx then runId = ctx.r end
	local run = runId and ns.db.runs[runId]
	if not run or ns.IsPvPRun(run) then return end
	local link = text:match("|c[^|]+|Hitem:.-|h.-|h|r") or text:match("|Hitem:.-|h.-|h")
	local id = link and LootedBy(text, name, guid, run)
	if not id then return end

	if not ns.db.settings.lootAll then
		local quality = tonumber(link:match("|cnIQ(%d+)")) or Plain(C_Item.GetItemQualityByID(link))
		if quality and quality < 2 then return end
	end
	local _, e = text:find(link, 1, true)
	local count = tonumber(text:match("^x(%d+)", e + 1))
	ns.Log("l", id, count and count > 1 and link .. " x" .. count or link, ctx)
end

ns.On("CHAT_MSG_LOOT", function(event, text, name, _, _, _, _, _, _, _, _, line, guid)
	if not ns.runId then return end
	if isSecret(text) then
		ns.Hold(event, line)
	elseif text then
		LootLine(text, name, guid)
	end
end)

-- Called when a held line becomes readable.
function ns.SaveHeld(h, text, name, guid)
	if h.e == "CHAT_MSG_SYSTEM" then
		DuelLine(text, h)
	elseif h.e == "CHAT_MSG_LOOT" then
		LootLine(text, name, guid, h)
	else
		SaveChat(CHAT[h.e], text, name, guid, nil, h.ch, h)
	end
end

local resetPatterns = Patterns(INSTANCE_RESET_SUCCESS)

ns.On("CHAT_MSG_SYSTEM", function(event, text, _, _, _, _, _, _, _, _, _, line)
	if isSecret(text) then
		if InDuel() then ns.Hold(event, line) end
		return
	end
	if not text then return end
	for _, reset in ipairs(resetPatterns) do
		if text:find(reset.pat) then
			ns.char.instance = nil -- the dungeon was reset: the next visit is a new run
			return
		end
	end
	DuelLine(text)
end)
