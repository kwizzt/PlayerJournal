-- Turns game events into journal entries.
local _, ns = ...
local Plain, isSecret = ns.Plain, ns.isSecret

local MET_AGAIN = 30 * 60      -- a new "crossed paths" entry at most this often per player
local INFO_AGE = 60            -- how often a chatting player's details are re-read
local DUNGEON_RESUME = 60 * 60 -- walking back in within this time continues the same run

local INSTANCE_KIND = {
	party = "dungeon", raid = "raid", pvp = "bg", arena = "arena", scenario = "scenario",
}

-- Reading a player from a unit ----------------------------------------------

local function IsPlayerUnit(unit)
	return Plain(UnitExists(unit)) and Plain(UnitIsPlayer(unit))
end

local function UnitDetails(unit)
	local class = Plain((select(2, UnitClass(unit))))
	local race = Plain((UnitRace(unit)))
	local faction = Plain((UnitFactionGroup(unit)))
	if faction ~= "Alliance" and faction ~= "Horde" then faction = nil end
	local guild = GetGuildInfo(unit)
	return {
		class = class, race = race, faction = faction,
		guild = Plain(guild),
		-- A missing guild only means "none" when the unit is close enough to read.
		guildKnown = not isSecret(guild) and (guild ~= nil or Plain(UnitIsVisible(unit)) or false),
		level = Plain(UnitLevel(unit)),
	}
end

local function UnitIdentity(unit)
	local name = ns.CanonName(UnitName(unit)) or ns.CanonName(UnitNameUnmodified(unit))
	return name, Plain(UnitGUID(unit))
end

-- The name and character id of a player, or nothing for anyone else.
function ns.WhoIs(unit)
	if IsPlayerUnit(unit) then return UnitIdentity(unit) end
end

-- `why` nil means: only if this player already has a profile.
function ns.Snapshot(unit, why)
	if not IsPlayerUnit(unit) then return nil end
	local name, guid = UnitIdentity(unit)
	local id = ns.GetPlayer(name, guid, why)
	if id then ns.Touch(id, UnitDetails(unit)) end
	return id
end

-- Open world meetings --------------------------------------------------------

-- Enemy players near you: character id -> level, until you log out. A stranger who
-- kills someone may be out of sight by the time the death can be read.
local levelSeen, levelsSeen = {}, 0

local function NoteLevel(unit)
	if not IsPlayerUnit(unit) then return end
	if Plain(UnitFactionGroup(unit)) == UnitFactionGroup("player") and not Plain(UnitIsEnemy("player", unit)) then return end
	local guid, level = Plain(UnitGUID(unit)), Plain(UnitLevel(unit))
	if not guid or not level or level == 0 then return end
	if not levelSeen[guid] then
		if levelsSeen >= 500 then levelSeen, levelsSeen = {}, 0 end
		levelsSeen = levelsSeen + 1
	end
	levelSeen[guid] = level
end

-- The level of someone you may not have a profile of, or -1 for "??".
function ns.LevelSeen(guid) return levelSeen[guid] end

local function Meet(unit, why)
	NoteLevel(unit)
	local id = ns.Snapshot(unit, why)
	if not id or IsInInstance() or ns.InRun(ns.runId, id) then return end
	local p = ns.db.players[id]
	local now = time()
	if now - (p.metAt or 0) >= MET_AGAIN then
		p.metAt = now
		p.met = (p.met or 0) + 1
		ns.Log("x", id, "")
	end
end

ns.On("PLAYER_TARGET_CHANGED", function()
	if ns.ready then Meet("target", ns.db.settings.targets and "target" or nil) end
end)
ns.On("UPDATE_MOUSEOVER_UNIT", function()
	if ns.ready then Meet("mouseover", ns.db.settings.nearby and "nearby" or nil) end
end)
ns.On("NAME_PLATE_UNIT_ADDED", function(_, unit)
	if ns.ready then Meet(unit, ns.db.settings.nearby and "nearby" or nil) end
end)

-- Chat -----------------------------------------------------------------------

-- why: creates a profile. known: only kept for players who already have one.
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

local infoAt = {}

-- The game names a race where it does not name the faction.
local RACE_FACTION = {
	Human = "Alliance", Dwarf = "Alliance", NightElf = "Alliance", Gnome = "Alliance", Draenei = "Alliance",
	Orc = "Horde", Scourge = "Horde", Tauren = "Horde", Troll = "Horde", BloodElf = "Horde",
}

-- What the game remembers about a character by id. Nothing for a while after
-- first hearing from someone far away.
local function DetailsByGUID(id, guid)
	local _, class, race, raceKey, _, _, _, level = GetPlayerInfoByGUID(guid)
	class, raceKey = Plain(class), Plain(raceKey)
	if not class then return nil end
	local p = ns.db.players[id]
	return {
		class = class, race = Plain(race), level = Plain(level),
		faction = not p.faction and raceKey and RACE_FACTION[raceKey] or nil,
	}
end

local triedAt, waiting = {}, {}

-- Tries again for a profile that has no class yet.
function ns.FillIn(id)
	local p = ns.db.players[id]
	if not p or not p.guid or p.class and p.faction then return end
	if triedAt[id] and GetTime() - triedAt[id] < 30 then return end
	triedAt[id] = GetTime()
	local info = DetailsByGUID(id, p.guid)
	if info then ns.Update(id, info) end
end

-- Updates a player seen by id alone, from whatever the game still knows of them.
function ns.RefreshPlayer(id, guid)
	local now = GetTime()
	if infoAt[id] and now - infoAt[id] < INFO_AGE then
		ns.Touch(id)
		return
	end
	local unit = guid and Plain(UnitTokenFromGUID(guid))
	local info
	if unit then
		info = UnitDetails(unit)
	elseif guid then
		info = DetailsByGUID(id, guid)
		-- The answer often arrives a moment after the first message.
		if not info and not waiting[id] then
			waiting[id] = true
			C_Timer.After(3, function()
				waiting[id] = nil
				ns.FillIn(id)
			end)
		end
	end
	if info then infoAt[id] = now end
	ns.Touch(id, info)
end

-- Battle.net names are placeholders that mean nothing once saved, so these
-- whispers are filed under the character the friend is playing.
local function BattleNetCharacter(bnID)
	if not Plain(bnID) or bnID == 0 then return nil end
	local acc = C_BattleNet.GetAccountInfoByID(bnID)
	local game = acc and acc.gameAccountInfo
	if not game or not Plain(game.characterName) then return nil end
	return ns.CanonName(game.characterName, Plain(game.realmName)), Plain(game.playerGuid)
end

local function SaveChat(rule, text, name, guid, bnID, channel, ctx)
	guid = Plain(guid)
	if guid and not guid:find("^Player%-") then guid = nil end
	if rule.bnet then
		name, guid = BattleNetCharacter(bnID)
	else
		name = ns.CanonName(name)
	end
	if not name then return end
	if rule.custom then text = name .. " " .. text end

	local kind = rule.k
	if kind == "c" and channel then kind = "c/" .. channel:gsub("[;/%c]", " ") end

	if ns.IsMine(name, guid) then
		if not rule.own then return end
		local id = 0
		if rule.k == "e" and not ctx and IsPlayerUnit("target") then
			-- "You wave at Name": file it with the player it was aimed at.
			local target, targetGuid = UnitIdentity("target")
			local first = target and target:match("^[^ %-]+")
			if first and text:find(first, 1, true) then
				id = ns.GetPlayer(target, targetGuid, rule.why) or 0
			end
		end
		ns.Log(id == 0 and kind or "E", id, text, ctx)
		return
	end

	if rule.known and not ns.db.settings[rule.known] then return end
	local id = ns.GetPlayer(name, guid, rule.why)
	if not id then return end
	-- Asked before this message counts as contact. Late messages are no news.
	if rule.k == "w" and not rule.bnet and not ctx then ns.CheckWhisper(id) end
	ns.RefreshPlayer(id, guid)
	ns.Log(kind, id, text, ctx)
end

local function OnChat(event, text, name, _, _, _, _, zoneChannel, _, channel, _, line, guid, bnID)
	if not ns.ready then return end
	local rule = CHAT[event]
	if event == "CHAT_MSG_CHANNEL" then
		if not KEEP_CHANNEL[Plain(zoneChannel) or 0] then return end
		channel = Plain(channel)
	else
		channel = nil
	end
	if isSecret(text) or isSecret(name) or isSecret(guid) or isSecret(bnID) then
		-- Battle.net senders cannot be looked up again by line, so those are not held.
		if not rule.bnet then ns.Hold(event, line, channel) end
		return
	end
	if not text or text == "" then return end
	SaveChat(rule, text, name, guid, bnID, channel)
end
for event in pairs(CHAT) do ns.On(event, OnChat) end

-- Duels ---------------------------------------------------------------------

local duel
local dueledAt = {} -- player id -> when a duel with them last ended

local function ToPattern(global)
	if type(global) ~= "string" then return nil end
	local order = {}
	local pat = global:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
	-- After escaping, "%1$s" reads "%1%$s".
	pat = pat:gsub("%%(%d)%%%$[sd]", function(n) order[#order + 1] = tonumber(n) return "(.+)" end)
	pat = pat:gsub("%%[sd]", function() order[#order + 1] = #order + 1 return "(.+)" end)
	return "^" .. pat .. "$", order
end

local duelPatterns = {}

local function SameName(said, name)
	if not said or not name then return false end
	return said == name or said == name:match("^[^ %-]+")
end

ns.SameName = SameName

-- Whether you fought this player in a duel, now or since `since`.
function ns.Dueled(id, since)
	return duel ~= nil and duel.id == id and GetTime() - duel.t < 900 or (dueledAt[id] or -1) >= since
end

local function DuelLine(text, ctx)
	for _, d in ipairs(duelPatterns) do
		local a, b = text:match(d.pat)
		if a then
			local winner, loser = a, b
			if d.order[1] == 2 then winner, loser = b, a end
			local won = SameName(winner, ns.me)
			local lost = SameName(loser, ns.me)
			if won == lost then return end -- somebody else's duel
			local other = won and loser or winner
			local id
			if duel and SameName(other, duel.name) then
				id = duel.id
			else
				id = ns.GetPlayer(ns.CanonName(other), nil, "duel")
			end
			if id then
				dueledAt[id] = GetTime()
				ns.Log("d", id, (won and "You won a duel" or "You lost a duel")
					.. (d.fled and (won and " (they fled)" or " (you fled)") or ""), ctx)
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
	if name and ns.ready then DuelWith(name, ns.GetPlayer(name, nil, "duel")) end
end
ns.On("DUEL_REQUESTED", OnDuelRequested)
ns.On("DUEL_TO_THE_DEATH_REQUESTED", OnDuelRequested)

local function OnStartDuel(who)
	if not ns.ready or isSecret(who) then return end
	local unit = type(who) == "string" and who ~= "" and who or "target"
	if IsPlayerUnit(unit) then
		DuelWith(UnitIdentity(unit), ns.Snapshot(unit, "duel"))
	end
end

-- Loot ----------------------------------------------------------------------

local lootOthers, lootOwn = {}, {}

-- A loot line may name someone by first name only, so group members are matched
-- on that too. Never creates a profile: group members already have one.
local function LootOwner(said, name, guid, run)
	local id = ns.FindPlayer(ns.CanonName(name), Plain(guid)) or ns.FindPlayer(ns.CanonName(said))
	if id then return id end
	for _, pid in ipairs(run.players) do
		local p = ns.db.players[pid]
		if p and SameName(said, p.name) then return pid end
	end
end

local function LootLine(text, name, guid, ctx)
	local runId = ctx and ctx.r or not ctx and ns.runId
	local run = runId and ns.db.runs[runId]
	if not run or run.kind == "bg" or run.kind == "arena" then return end
	local link = text:match("|c[^|]+|Hitem:.-|h.-|h|r") or text:match("|Hitem:.-|h.-|h")
	if not link then return end

	-- The same event also reports rolls ("... won: ..."); only real pick-ups
	-- match one of these.
	local id
	for _, l in ipairs(lootOwn) do
		if text:match(l.pat) then id = 0 break end
	end
	for i = 1, id and 0 or #lootOthers do
		local l = lootOthers[i]
		local caps = { text:match(l.pat) }
		if caps[1] then
			local said
			for j, n in ipairs(l.order) do
				if n == 1 then said = caps[j] end
			end
			id = LootOwner(said, name, guid, run)
			break
		end
	end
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
	if not ns.ready or not ns.runId then return end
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

local resetPattern

ns.On("CHAT_MSG_SYSTEM", function(event, text, _, _, _, _, _, _, _, _, _, line)
	if not ns.ready then return end
	if isSecret(text) then
		if duel and GetTime() - duel.t < 900 then ns.Hold(event, line) end
		return
	end
	if not text then return end
	if resetPattern and text:find(resetPattern) then
		ns.char.instance = nil -- the dungeon was reset: the next visit is a new run
		return
	end
	DuelLine(text)
end)

-- Trades --------------------------------------------------------------------

local trade

local function TradeSide(link, info, money)
	local out = {}
	for i = 1, 6 do
		local l = Plain(link(i))
		if l then
			local _, _, count = info(i)
			count = Plain(count) or 1
			out[#out + 1] = count > 1 and (l .. " x" .. count) or l
		end
	end
	money = Plain(money) or 0
	if money > 0 then out[#out + 1] = ns.Money(money) end
	return #out > 0 and table.concat(out, ", ") or nil
end

-- The slot that is not traded, where an item goes to be enchanted or unlocked. The
-- owner keeps the item, and what was done to it comes from the other side.
local WORK_SLOT = 7

local function Work(link, enchant, done, whose)
	local item = Plain(link(WORK_SLOT))
	if not item then return nil end
	enchant = Plain(enchant)
	if enchant and enchant ~= "" then return done .. enchant .. " on " .. whose .. " " .. item end
	return "had " .. whose .. " " .. item .. " in the slot for enchanting and unlocking"
end

local function ReadTrade()
	local gave = TradeSide(GetTradePlayerItemLink, GetTradePlayerItemInfo, GetPlayerTradeMoney())
	local got = TradeSide(GetTradeTargetItemLink, GetTradeTargetItemInfo, GetTargetTradeMoney())
	local parts = {
		Work(GetTradePlayerItemLink, (select(5, GetTradePlayerItemInfo(WORK_SLOT))), "they put ", "your"),
	}
	parts[#parts + 1] = Work(GetTradeTargetItemLink, (select(6, GetTradeTargetItemInfo(WORK_SLOT))), "you put ", "their")
	-- Work without a payment is common, and "nothing" would only be in the way.
	local worked = #parts > 0
	if gave or not worked then parts[#parts + 1] = "gave " .. (gave or "nothing") end
	if got or not worked then parts[#parts + 1] = "received " .. (got or "nothing") end
	trade.text = table.concat(parts, "; "):gsub("^%l", string.upper)
end

ns.On("TRADE_SHOW", function()
	if not ns.ready then return end
	-- "npc" is the game's unit for whoever the open window belongs to.
	local id = ns.Snapshot("npc", "trade")
	trade = id and { id = id } or nil
end)

-- A change takes back both sides' yes, so what was there at the last yes is the deal.
ns.On("TRADE_ACCEPT_UPDATE", function(_, mine, theirs)
	if trade and (mine == 1 or theirs == 1) then ReadTrade() end
end)

ns.On("UI_INFO_MESSAGE", function(_, _, msg)
	if not trade or isSecret(msg) or msg ~= ERR_TRADE_COMPLETE then return end
	ns.Log("t", trade.id, trade.text or "Traded")
	trade = nil
end)

-- Mail ----------------------------------------------------------------------

local function MailExtras(items, money, cod)
	local out = {}
	if items and items > 0 then out[#out + 1] = items .. (items == 1 and " item" or " items") end
	if money and money > 0 then out[#out + 1] = ns.Money(money) end
	if cod and cod > 0 then out[#out + 1] = "COD " .. ns.Money(cod) end
	return #out > 0 and " (" .. table.concat(out, ", ") .. ")" or ""
end

-- Mails carry no id. The expiry date tells two with the same sender and subject
-- apart; it can only get shorter, when the mail is read.
local function FindMail(mails, id, subject, expiry, taken)
	for _, m in ipairs(mails) do
		if not taken[m] and m.p == id and m.s == subject and expiry <= m.x + 600 then
			taken[m] = true
			return m
		end
	end
end

local function ReadBody(index, m)
	if m.b or not m.r then return end
	-- Only for the mail that is open: asking for a body marks the mail as read.
	local body = Plain((GetInboxText(index)))
	if not body then return end
	m.b = true
	local row = m.r .. "\\n" .. body:gsub("\\", "/"):gsub("\r?\n", "\\n")
	if ns.ReplaceRow(m.r, row) then m.r = row end
end

local function ScanInbox()
	if not ns.ready or not InboxFrame or not InboxFrame:IsVisible() then return end
	local all = ns.db.mail
	local mails = all[ns.charId] or {}
	all[ns.charId] = mails
	local now = time()
	for i = #mails, 1, -1 do
		if mails[i].x < now - 86400 then table.remove(mails, i) end
	end
	local taken = {}
	for i = 1, (GetInboxNumItems()) do
		local _, _, sender, subject, money, cod, daysLeft, items, _, returned, _, canReply, isGM = GetInboxHeaderInfo(i)
		-- Auctions, vendors and system mail cannot be replied to.
		local name = canReply and not isGM and not returned and ns.CanonName(sender)
		local id = name and ns.GetPlayer(name, nil, "mail")
		if id then
			subject = Plain(subject) or "(no subject)"
			local expiry = math.floor(now + (daysLeft or 30) * 86400)
			local m = FindMail(mails, id, subject, expiry, taken)
			if not m then
				m = { p = id, s = subject, x = expiry }
				m.r = ns.Log("m", id, subject .. MailExtras(Plain(items), Plain(money), Plain(cod)))
				mails[#mails + 1] = m
				taken[m] = true
			end
			if InboxFrame.openMailID == i and OpenMailFrame and OpenMailFrame:IsVisible() then
				ReadBody(i, m)
			end
		end
	end
end

local scanSoon = ns.Throttle(0.3, ScanInbox)
ns.On("MAIL_INBOX_UPDATE", scanSoon)

local outgoing

local function OnSendMail(name, subject, body)
	if isSecret(name) or type(name) ~= "string" then return end
	local items = 0
	for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
		if Plain((GetSendMailItem(i))) then items = items + 1 end
	end
	outgoing = {
		name = name, items = items, money = Plain(GetSendMailMoney()), cod = Plain(GetSendMailCOD()),
		subject = Plain(subject) or "(no subject)", body = Plain(body),
	}
end

ns.On("MAIL_SEND_SUCCESS", function()
	local o = outgoing
	outgoing = nil
	if not o or not ns.ready then return end
	local name = ns.CanonName(strtrim(o.name))
	if not name or ns.IsMine(name) then return end
	local id = ns.FindPlayerTyped(name) or ns.GetPlayer(name, nil, "mail")
	if id then
		ns.Log("M", id, o.subject .. MailExtras(o.items, o.money, o.cod) .. (o.body and "\n" .. o.body or ""))
	end
end)
ns.On("MAIL_FAILED", function() outgoing = nil end)

-- Dungeons, battlegrounds and groups -----------------------------------------

local function SetCurrentRun()
	ns.runId = ns.instanceRun or ns.groupRun
end

local function ScanRoster()
	if not ns.ready then return end
	-- A group formed by the game for a dungeon or battleground belongs to that
	-- run; only groups you formed yourself count as a "group".
	local home = IsInGroup(LE_PARTY_CATEGORY_HOME)
	local instanceGroup = IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
	if not home then
		ns.groupRun, ns.char.group = nil, nil
	end
	local n = GetNumGroupMembers()
	local present, complete = {}, true
	if n > 0 then
		local raid = IsInRaid()
		for i = 1, raid and n or n - 1 do
			local unit = (raid and "raid" or "party") .. i
			local id = ns.Snapshot(unit, "group")
			if id then
				present[id] = true
				if ns.instanceRun then ns.AddToRun(ns.instanceRun, id) end
				if home and not instanceGroup then
					if not ns.groupRun then
						local last = ns.char.group and ns.db.runs[ns.char.group]
						if last and time() - last.stop < 3600 then
							ns.groupRun = ns.char.group -- same group, after a reload or relog
						else
							ns.groupRun = ns.NewRun("group", "Group")
						end
						ns.char.group = ns.groupRun
					end
					ns.AddToRun(ns.groupRun, id)
				end
			elseif not UnitExists(unit) or UnitIsPlayer(unit) and not UnitIsUnit(unit, "player") then
				complete = false -- a member the game cannot name yet
			end
		end
	end
	SetCurrentRun()
	ns.CheckGroup(present, complete)
end
local rosterSoon = ns.Throttle(1, ScanRoster)
ns.On("GROUP_ROSTER_UPDATE", rosterSoon)
ns.On("UNIT_LEVEL", function(_, unit)
	if ns.ready and not isSecret(unit) and unit and unit:find("^party%d") then ns.Snapshot(unit) end
end)

local function ScanScoreboard()
	local run = ns.instanceRun and ns.db.runs[ns.instanceRun]
	if not run or (run.kind ~= "bg" and run.kind ~= "arena") then return end
	local mine = Plain(GetBattlefieldArenaFaction())
	for i = 1, GetNumBattlefieldScores() do
		local s = C_PvP.GetScoreInfo(i)
		-- The name stays readable during a match; the rest opens up at the end.
		local name = s and ns.CanonName(s.name)
		if name then
			local side = Plain(s.faction)
			local id = ns.GetPlayer(name, s.guid, "bg")
			if id then
				local faction
				if Plain(C_PvP.IsMatchFactional()) then
					faction = side == 0 and "Horde" or side == 1 and "Alliance" or nil
				end
				ns.Touch(id, { class = Plain(s.classToken), race = Plain(s.raceName), faction = faction })
				ns.AddToRun(ns.instanceRun, id, mine ~= nil and side ~= nil and side ~= mine)
			end
		end
	end
end
ns.On("UPDATE_BATTLEFIELD_SCORE", ns.Throttle(2, ScanScoreboard))

local scoreTicker
local function WatchScoreboard(on)
	if on and not scoreTicker then
		RequestBattlefieldScoreData()
		scoreTicker = C_Timer.NewTicker(30, function() RequestBattlefieldScoreData() end)
	elseif not on and scoreTicker then
		scoreTicker:Cancel()
		scoreTicker = nil
	end
end

local function CheckInstance()
	if not ns.ready then return end
	ns.UpdatePlace()
	local name, itype, _, diff, _, _, _, inst = GetInstanceInfo()
	local kind = INSTANCE_KIND[itype]
	local saved = ns.char.instance
	local run = saved and ns.db.runs[saved]
	local pvp = kind == "bg" or kind == "arena"
	if kind then
		if not (run and run.inst == inst and run.kind == kind) or time() - run.stop > DUNGEON_RESUME then
			saved = ns.NewRun(kind, Plain(name) or "?", inst, not pvp and Plain(diff) or nil)
			ns.char.instance = saved
		end
		ns.instanceRun = saved
		ns.RunEntered(saved)
	else
		if ns.instanceRun then
			ns.db.runs[ns.instanceRun].stop = time()
			ns.RunLeft(ns.instanceRun)
		end
		-- Dungeons can be walked back into. A battleground that was left is over.
		if run and (run.kind == "bg" or run.kind == "arena") then ns.char.instance = nil end
		ns.instanceRun = nil
	end
	SetCurrentRun()
	WatchScoreboard(pvp)
	rosterSoon()
end
local instanceSoon = ns.Throttle(1, CheckInstance)
-- Checked at once so the first messages get the right tags, then again shortly
-- after, when the zone name has settled.
ns.On("PLAYER_ENTERING_WORLD", function()
	CheckInstance()
	instanceSoon()
end)
ns.On("ZONE_CHANGED_NEW_AREA", instanceSoon)

local function OnZone() if ns.ready then ns.UpdatePlace() end end
ns.On("ZONE_CHANGED", OnZone)
ns.On("ZONE_CHANGED_INDOORS", OnZone)

ns.On("ENCOUNTER_END", function(_, _, boss, _, _, success)
	local run = ns.instanceRun and ns.db.runs[ns.instanceRun]
	boss = Plain(boss)
	if not run or not boss or Plain(success) ~= 1 then return end
	for _, b in ipairs(run.bosses) do
		if b == boss then -- already dead in this run, so this is a fresh one
			ns.char.instance = nil
			CheckInstance()
			run = ns.db.runs[ns.instanceRun]
			break
		end
	end
	run.bosses[#run.bosses + 1] = boss
end)

ns.On("PVP_MATCH_COMPLETE", function(_, winner)
	local run = ns.instanceRun and ns.db.runs[ns.instanceRun]
	if not run then return end
	local mine = Plain(GetBattlefieldArenaFaction())
	winner = Plain(winner)
	if winner == 0 or winner == 1 then
		run.result = winner == mine and "Won" or "Lost"
	else
		run.result = "Draw"
	end
	RequestBattlefieldScoreData()
	ns.RunLeft(ns.instanceRun)
end)

-- Start-up --------------------------------------------------------------------

function ns.CheckSize()
	local n = ns.db.nextPlayer
	if n == 30000 then
		ns.Print("30,000 profiles saved. The game may struggle to load a much larger file. "
			.. "Consider turning off saving for everyone nearby or everyone you target.")
	end
end

ns.On("ADDON_LOADED", function(_, name)
	if name == "PlayerJournal" then ns.LoadStore() end
end)

ns.On("PLAYER_LOGIN", function()
	ns.LoadCharacter()
	for _, g in ipairs({ { DUEL_WINNER_KNOCKOUT }, { DUEL_WINNER_RETREAT, true } }) do
		local pat, order = ToPattern(g[1])
		if pat then duelPatterns[#duelPatterns + 1] = { pat = pat, order = order, fled = g[2] } end
	end
	resetPattern = ToPattern(INSTANCE_RESET_SUCCESS)
	for list, globals in pairs({
		[lootOthers] = { LOOT_ITEM_MULTIPLE or "", LOOT_ITEM or "" },
		[lootOwn] = { LOOT_ITEM_SELF_MULTIPLE or "", LOOT_ITEM_SELF or "" },
	}) do
		for _, g in ipairs(globals) do
			if g ~= "" then
				local pat, order = ToPattern(g)
				list[#list + 1] = { pat = pat, order = order }
			end
		end
	end
	if StartDuel then hooksecurefunc("StartDuel", OnStartDuel) end
	if SendMail then hooksecurefunc("SendMail", OnSendMail) end
	if InboxFrame_OnClick then hooksecurefunc("InboxFrame_OnClick", scanSoon) end
	ns.ready = true
	ns.UpdatePlace()
end)
