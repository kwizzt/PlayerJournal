-- Player names in chat: your history with them when you point at a name, and an icon
-- before the names of people you know. Also the entry that opens someone's profile in
-- the menu of a name in chat and of a player's frame.
local _, ns = ...
local Plain, Look = ns.Plain, ns.Look

-- The player a chat link is about: a name in chat, or one the journal printed.
-- While the game hides chat, the link is hidden too.
local function PlayerOf(link)
	link = Plain(link)
	if not link or not ns.ready then return nil end
	local id = ns.LinkedPlayer(link)
	if id then return id end
	local name = link:match("^player:([^:]+)") or link:match("^playerCommunity:([^:]+)")
	return name and ns.FindPlayer(ns.CanonName(name))
end

local over -- the frame the tooltip was opened for

local function ShowTip(owner, link)
	local id = PlayerOf(link)
	if not id or not ns.db.settings.hover then return end
	ns.FillIn(id)
	local p = ns.db.players[id]
	over = owner
	GameTooltip:SetOwner(owner, "ANCHOR_CURSOR_RIGHT")
	GameTooltip:AddLine(ns.ColorName(id))
	if p.guild then GameTooltip:AddLine("<" .. p.guild .. ">", 1, 1, 1) end
	GameTooltip:AddLine(ns.WhoText(p), 1, 1, 1)
	ns.AddJournal(GameTooltip, id)
	GameTooltip:Show()
end

local function HideTip()
	if over and GameTooltip:IsOwned(over) then GameTooltip:Hide() end
	over = nil
end

EventRegistry:RegisterCallback("ChatFrame.OnHyperlinkEnter", function(_, window, link) ShowTip(window, link) end, "PlayerJournalChat")
EventRegistry:RegisterCallback("ChatFrame.OnHyperlinkLeave", HideTip, "PlayerJournalChat")

-- Chattynator draws its own chat windows and takes over what happens when you point
-- at a link, so the game's events above never come. By now it has done so.
ns.On("PLAYER_LOGIN", function()
	local api = Chattynator and Chattynator.API
	local handler = api and api.GetHyperlinkHandler and api.GetHyperlinkHandler()
	if not handler then return end
	-- The handler has no size of its own, so the tooltip belongs to its parent.
	handler:HookScript("OnHyperlinkEnter", function(self, link) ShowTip(self:GetParent(), link) end)
	handler:HookScript("OnHyperlinkLeave", HideTip)
end)

local function AddEntry(root, open)
	root:CreateDivider()
	root:CreateButton(Look.Icon("journal", 16) .. " Open in Player Journal", open)
end

-- The menu of a name in chat, which the friends list uses too.
Menu.ModifyMenu("MENU_UNIT_FRIEND", function(_, root, context)
	local id = context and ns.FindPlayer(ns.CanonName(context.name))
	if id then AddEntry(root, function() ns.OpenPerson(id) end) end
end)

-- The menus of the target, focus, party, raid and arena frames. Someone new gets a
-- profile when you choose the entry, not because you opened the menu.
for _, which in ipairs({ "PLAYER", "ENEMY_PLAYER", "PARTY", "RAID_PLAYER", "RAID", "FOCUS", "ARENAENEMY" }) do
	Menu.ModifyMenu("MENU_UNIT_" .. which, function(_, root, context)
		local unit = context and Plain(context.unit)
		if not unit then return end
		-- Read now: by the time of the click the unit can be someone else.
		local name, guid = ns.WhoIs(unit)
		if ns.IsMine(name, guid) or not (name or ns.FindPlayer(nil, guid)) then return end
		AddEntry(root, function()
			local id = ns.GetPlayer(name, guid, "target")
			if id then ns.OpenPerson(id) end
		end)
		local label, ask = ns.AskEntry(unit)
		if label then root:CreateButton(Look.Icon(ns.AskMode() == "food" and "food" or "water", 16) .. " " .. label, ask) end
	end)
end

-- Whether there is more than passing by, from before this visit.
local function HasHistory(id)
	local p = ns.db.players[id]
	return time() - p.first > ns.SAME_VISIT
		and (p.shared or p.groups or p.talk or p.note or p.labels or p.fav or ns.TagOf(id) or ns.Fights(p) > 0
			or ns.Helped(p) > 0 or ns.Gave(p) > 0)
end

-- The icon to put before the name of someone who speaks, or nil. Needs only the saved
-- data: ElvUI shows its older chat again while you are still logging in.
local function SpeakerIcon(name)
	if not ns.db or not ns.db.settings.chatIcon then return nil end
	local id = ns.FindPlayer(ns.CanonName(name))
	-- Size 0 is the height of the chat text.
	if id and HasHistory(id) then return Look.Icon("journal", 0) .. " " end
end

-- Puts the icon into a finished line of chat, in which the first link to a player is the
-- one who speaks. For chat addons that hand over their lines; what they save of them for
-- the next login is without the icon.
local function AddIcon(line)
	if ns.isSecret(line) then return line end
	local before, kind, name, after = line:match("^(.-|H(player%a*):([^:|]+)[^|]*|h%[?)(.*)$")
	local icon = (kind == "player" or kind == "playerCommunity") and SpeakerIcon(name)
	if not icon or after:sub(1, #icon) == icon then return line end
	return before .. icon .. after
end

-- Chattynator adds the level and shortens the name after the game's filter has run, and
-- finds no name to do it to behind an icon. So there the icon comes last: by the login
-- Chattynator's own changes are in line before this one.
if Chattynator and Chattynator.API and Chattynator.API.AddModifier then
	ns.On("PLAYER_LOGIN", function()
		Chattynator.API.AddModifier(function(data)
			if data.typeInfo.player then data.text = AddIcon(data.text) end
		end)
	end)
else
	-- The game skips this for names it hides from addons.
	ChatFrameUtil.AddSenderNameFilter(function(_, shown, _, sender)
		local icon = SpeakerIcon(sender)
		return icon and icon .. shown
	end)
end

-- ElvUI's chat writes the names itself and skips the game's filter.
local elvChat = ElvUI and ElvUI[1]:GetModule("Chat", true)
if elvChat then elvChat:AddPluginMessageFilter(AddIcon) end
