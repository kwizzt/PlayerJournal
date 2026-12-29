-- People you know in the game's group finder: an icon before the name of a listing, and
-- your history with them when you point at it.
local _, ns = ...
local Plain, Look = ns.Plain, ns.Look
local Color, Icon = Look.Color, Look.Icon

local FINDER = "Blizzard_GroupFinder_VanillaStyle" -- loads when it is first opened
local MAX_NAMED = 10 -- the game names the members of groups up to this size
local MIN_WIDTH = 260
local WARN = { kos = true, avoid = true }

-- Names of leaders seen in this session: name -> whether they are known.
local leaders = {}

-- For /pj status: how many, how many of them you know, and how many have no surname.
function ns.FinderCounts()
	local all, known, short = 0, 0, 0
	for name, isKnown in pairs(leaders) do
		all = all + 1
		if isKnown then known = known + 1 end
		if not name:find("[ %-]") then short = short + 1 end
	end
	return all, known, short
end

-- Who of a listing is in the journal: their ids with the leader first, whether the first
-- one leads others, and what the game tells about it. In a dungeon all of it is hidden.
local function KnownIn(resultID)
	local info = Plain(C_LFGList.GetSearchResultInfo(resultID))
	local size = info and Plain(info.numMembers)
	if not size or Plain(info.hasSelf) then return {} end
	local ids, has = {}, {}
	local function Add(name)
		local id = name and ns.FindPlayer(name)
		if id and not has[id] then
			has[id] = true
			ids[#ids + 1] = id
		end
		return id
	end
	local leader = ns.CanonName(info.leaderName)
	local leads = Add(leader) ~= nil and size > 1
	if leader then leaders[leader] = #ids > 0 end
	if size > 1 and size <= MAX_NAMED then
		for i = 1, size do
			local member = Plain(C_LFGList.GetSearchResultPlayerInfo(resultID, i))
			Add(member and ns.CanonName(member.name))
		end
	end
	return ids, leads, info
end

-- The icon -----------------------------------------------------------------------

-- The journal's icon, and with it the warning of someone you avoid or hunt.
local function Icons(ids)
	local warned
	for _, id in ipairs(ids) do
		local tag = ns.TagOf(id)
		if WARN[tag] and warned ~= "kos" then warned = tag end
	end
	return Icon("journal", 15) .. " " .. (warned and Icon(warned, 15) .. " " or "")
end

local function UpdateEntry(entry)
	if not ns.db.settings.finder then return end
	local ids, _, info = KnownIn(entry.resultID)
	if #ids == 0 then return end
	entry.Name:SetText(Icons(ids) .. (Plain(info.leaderName) or ""))
	-- The game has cut the name to the room it has; the same again with the icon.
	local room = entry.NameMaxWidth
	if entry.DiscordIcon and entry.DiscordIcon:IsShown() then room = room - entry.DiscordIcon:GetWidth() - 4 end
	if entry.NewPlayerFriendlyIcon:IsShown() then room = room - entry.NewPlayerFriendlyIcon:GetWidth() - 1 end
	entry.Name:SetWidth(0)
	if entry.Name:GetWidth() > room then entry.Name:SetWidth(room) end
end

-- Pointing at it ------------------------------------------------------------------

-- Everything about the leader or the only one there, and a line for each other member.
local function Lines(ids, leads)
	local out = {}
	for i, id in ipairs(ids) do
		if i == 1 and (leads or #ids == 1) then
			if leads then out[1] = "Led by " .. ns.ColorName(id) end
			for _, line in ipairs(ns.JournalLines(id)) do out[#out + 1] = line end
		else
			local p = ns.db.players[id]
			local together = ns.Together(id, true)
			local pvp = ns.PvPText(p)
			out[#out + 1] = ns.ColorName(id) .. Look.Marks(id, 13) .. ": "
				.. (together and "together " .. together or pvp or "last seen " .. ns.Ago(p.last))
		end
	end
	return out
end

local part, ruler

local function BuildPart(tip)
	part = CreateFrame("Frame", nil, tip)
	ns.finderPart = part
	part:SetPoint("BOTTOMLEFT", 11, 10)
	part:SetPoint("BOTTOMRIGHT", -11, 10)
	local head = CreateFrame("Frame", nil, part)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(18)
	part.title, part.rules = ns.CreateHeading(part, head)
	part.text = Look.Text(part, "GameTooltipText", true)
	part.text:SetPoint("TOPLEFT", 0, -22)
	part.text:SetPoint("TOPRIGHT", 0, -22)
	part.text:SetSpacing(2)
	part.text:SetTextColor(0.79, 0.77, 0.72)
	-- Measures the text; see the one in Tooltip.lua.
	ruler = Look.Text(UIParent, "GameTooltipText", true)
	ruler:SetSpacing(2)
	ruler:Hide()
end

-- The finder's tooltip is a plain frame that the game sizes to its contents, so our
-- part is made room for at the bottom.
local function UpdateTooltip(tip, resultID)
	if part then part:Hide() end
	if not ns.db.settings.finder then return end
	local ids, leads = KnownIn(resultID)
	if #ids == 0 then return end
	if not part then BuildPart(tip) end
	local text = table.concat(Lines(ids, leads), "\n")
	local width, comment = math.max(tip:GetWidth(), MIN_WIDTH), tip.Comment:GetHeight()
	tip:SetWidth(width)
	if tip.Comment:IsShown() then comment = comment - tip.Comment:GetHeight() else comment = 0 end
	ruler:SetWidth(width - 22)
	ruler:SetText(text)
	local height = 22 + math.ceil(ruler:GetStringHeight())
	part.text:SetText(text)
	part:SetHeight(height)
	tip:SetHeight(tip:GetHeight() - comment + height + 2)
	ns.ThinRules(part.rules)
	part:Show()
end

local function Hook()
	hooksecurefunc("LFGBrowseSearchEntry_Update", UpdateEntry)
	hooksecurefunc("LFGBrowseSearchEntryTooltip_UpdateAndShow", UpdateTooltip)
end

ns.On("PLAYER_LOGIN", function()
	if C_AddOns.IsAddOnLoaded(FINDER) then return Hook() end
	ns.On("ADDON_LOADED", function(_, name)
		if name == FINDER then Hook() end
	end)
end)
