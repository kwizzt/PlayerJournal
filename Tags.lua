-- Favorites, and the "friend", "avoid" and "Kill on Sight" tags.
--
-- A tag you set by hand is kept in the profile. Without one, players on your
-- friends list count as friends, and players on Spy's list as Kill on Sight.
-- Both lists are only ever read. "Avoid" is only ever set by hand.
local _, ns = ...
local Plain = ns.Plain

local friends = {}      -- names and character ids on your friends lists right now
local battleTags = nil  -- your Battle.net friends, or nil while not connected

local function Remember(name, guid)
	if name then friends[name] = true end
	if guid then friends[guid] = true end
end

local function ReadFriends()
	if not ns.ready then return end
	friends, battleTags = {}, nil
	for i = 1, C_FriendList.GetNumFriends() or 0 do
		local info = C_FriendList.GetFriendInfoByIndex(i)
		if info then Remember(ns.CanonName(info.name), Plain(info.guid)) end
	end
	-- Battle.net only tells which characters a friend has while they are online,
	-- so the link is saved. It stops counting once they leave your list.
	for i = 1, BNGetNumFriends() or 0 do
		local account = C_BattleNet.GetFriendAccountInfo(i)
		local tag = account and Plain(account.battleTag)
		if tag then
			battleTags = battleTags or {}
			battleTags[tag] = true
			for j = 1, C_BattleNet.GetFriendNumGameAccounts(i) or 0 do
				local game = C_BattleNet.GetFriendGameAccountInfo(i, j)
				local guid = game and Plain(game.playerGuid)
				if guid then
					local name = Plain(game.characterName) and ns.CanonName(game.characterName)
					Remember(name, guid)
					local id = ns.FindPlayer(name, guid)
					if id then ns.db.bnet[id] = tag end
				end
			end
		end
	end
end
local friendsSoon = ns.Throttle(2, ReadFriends)
for _, event in ipairs({ "FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_LIST_SIZE_CHANGED",
	"BN_FRIEND_ACCOUNT_ONLINE", "BN_CONNECTED" }) do
	ns.On(event, friendsSoon)
end
ns.On("PLAYER_LOGIN", function()
	C_FriendList.ShowFriends() -- asks the game to load the list; answers with FRIENDLIST_UPDATE
	friendsSoon()
end)

local function IsFriend(id, p)
	if friends[p.name] or p.guid and friends[p.guid] then return true end
	local tag = ns.db.bnet[id]
	return tag ~= nil and (battleTags == nil or battleTags[tag] == true)
end

-- Spy keeps its list in a global table, by "First Surname", while it is loaded.
local function InSpy(p)
	local spy = SpyPerCharDB
	local list = type(spy) == "table" and spy.KOSData
	return type(list) == "table" and list[p.name] ~= nil
end

function ns.SpyCount()
	local spy = SpyPerCharDB
	local list = type(spy) == "table" and spy.KOSData
	if type(list) ~= "table" then return nil end
	local n = 0
	for _ in pairs(list) do n = n + 1 end
	return n
end

local function AutoTag(id, p)
	if not ns.db.settings.autoTag then return nil end
	if InSpy(p) then return "kos", "On Spy's Kill on Sight list" end
	if IsFriend(id, p) then return "friend", "On your friends list" end
end

-- Returns "friend", "avoid", "kos" or nil, and where the tag comes from.
function ns.TagOf(id)
	local p = ns.db.players[id]
	if not p or p.tag == "none" then return nil end
	if p.tag then return p.tag, "Tagged by you" end
	return AutoTag(id, p)
end

-- Turns a tag on, or off if the player already has it.
function ns.ToggleTag(id, tag)
	local p = ns.db.players[id]
	local auto = AutoTag(id, p)
	local want = ns.TagOf(id) ~= tag and tag or nil
	if want == auto then
		p.tag = nil
	else
		p.tag = want or "none"
	end
	ns.MarkedByHand(id)
end

function ns.ToggleFavorite(id)
	local p = ns.db.players[id]
	p.fav = not p.fav or nil
end

-- `mark` is "fav" or a tag.
function ns.HasMark(id, mark)
	if mark == "fav" then return ns.db.players[id].fav == true end
	return ns.TagOf(id) == mark
end
