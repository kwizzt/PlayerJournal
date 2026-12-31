-- Favorites, the "friend", "avoid" and "Kill on Sight" tags, the automatic
-- "Ganker" label, and the labels you make yourself.
--
-- A tag you set by hand is kept in the profile. Without one, players on your
-- friends list count as friends, and players on Spy's list as Kill on Sight.
-- Both lists are only ever read. "Avoid" is only ever set by hand.
local _, ns = ...
local Plain = ns.Plain

local friends = {}      -- names and character ids on your friends lists right now
local battleTags = nil  -- your Battle.net friends, or nil while not connected

-- Whether a Battle.net friend is on this version of WoW. Their characters on another one,
-- or in another game, are nobody you can meet here.
function ns.PlaysHere(game)
	return game ~= nil and Plain(game.wowProjectID) == WOW_PROJECT_ID
end

local function Remember(name, guid)
	if name then friends[name] = true end
	if guid then friends[guid] = true end
end

local function ReadFriends()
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
				local guid = ns.PlaysHere(game) and Plain(game.playerGuid)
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
local function SpyList()
	local list = type(SpyPerCharDB) == "table" and SpyPerCharDB.KOSData
	return type(list) == "table" and list or nil
end

local function InSpy(p)
	local list = SpyList()
	return list ~= nil and list[p.name] ~= nil
end

-- How many players are on it, or nil without Spy.
function ns.SpyCount()
	local list = SpyList()
	if not list then return nil end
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

-- Ganker -----------------------------------------------------------------------

ns.GANK_GAP = 6 -- levels above the player who died

-- Counts a kill by an enemy who was far above the one who died. `gap` is nil
-- when the game showed ?? for their level. The label comes back with every such
-- kill, also after you took it off.
function ns.AddGank(id, gap)
	local p = ns.db.players[id]
	p.ganker = true
	p.ganks = (p.ganks or 0) + 1
	if gap then
		p.gapMin = math.min(p.gapMin or gap, gap)
		p.gapMax = math.max(p.gapMax or gap, gap)
	else
		p.gapHigh = true
	end
end

function ns.ClearGanker(id) ns.db.players[id].ganker = nil end

-- "3 kills, 8 to 11 levels above the player who died", or nil.
function ns.GankText(p)
	if not p.ganker then return nil end
	local text = ns.Count(p.ganks, "kill") .. ", "
	if not p.gapMin then return text .. "too high for the game to show a level" end
	return text .. (p.gapMin == p.gapMax and p.gapMin or p.gapMin .. " to " .. p.gapMax) .. (p.gapHigh and " or more" or "")
		.. " levels above the player who died"
end

-- Labels -----------------------------------------------------------------------

-- Names you make up yourself. The list is shared by your characters; a profile
-- holds { [name] = true }, or nothing.

ns.LABEL_MAX = 24

local function SortNames(names)
	table.sort(names, function(a, b) return a:lower() < b:lower() end)
	return names
end

local function Existing(name)
	for _, l in ipairs(ns.db.labels) do
		if l:lower() == name:lower() then return l end
	end
end

-- A label's name without what the game would not show, or nil if nothing is left.
local function Clean(name)
	name = strtrim((name:gsub("[|%c]", ""):gsub("%s+", " ")))
	return name ~= "" and name or nil
end

ns.CleanLabel = Clean

function ns.LabelsOf(id)
	local out = {}
	local p = ns.db.players[id]
	for name in pairs(p and p.labels or {}) do out[#out + 1] = name end
	return SortNames(out)
end

function ns.SetLabel(id, name, on)
	local p = ns.db.players[id]
	p.labels = p.labels or {}
	p.labels[name] = on or nil
	if not next(p.labels) then p.labels = nil end
end

-- Returns the label's name, which may be one you already had in other capitals.
function ns.AddLabel(name)
	name = Clean(name)
	if not name then return nil end
	local have = Existing(name)
	if have then return have end
	table.insert(ns.db.labels, name)
	SortNames(ns.db.labels)
	return name
end

-- Without a new name the label is deleted. Renaming to one that exists joins them.
function ns.ChangeLabel(old, new)
	for i, l in ipairs(ns.db.labels) do
		if l == old then table.remove(ns.db.labels, i) break end
	end
	new = new and ns.AddLabel(new)
	for id, p in pairs(ns.db.players) do
		if p.labels and p.labels[old] then
			ns.SetLabel(id, old, false)
			if new then ns.SetLabel(id, new, true) end
		end
	end
	return new
end

-- `mark` is "fav", "ganker" or a tag.
function ns.HasMark(id, mark)
	local p = ns.db.players[id]
	if mark == "ganker" then return p.ganker == true end
	if mark == "fav" then return p.fav == true end
	return ns.TagOf(id) == mark
end

-- Turns a favorite or a tag on or off.
function ns.ToggleMark(id, mark)
	if mark == "fav" then ns.ToggleFavorite(id) else ns.ToggleTag(id, mark) end
	ns.PersonChanged()
end
