-- Asking a mage for water and food: what you are short of, the whisper, the button beside
-- the target, and the box that the command, the key and the right-click menu open.
local _, ns = ...
local Plain, Look = ns.Plain, ns.Look
local Color = Look.Color

local STACK = 20         -- how many make a stack, until the game tells
local AGAIN = 5 * 60     -- seconds before the button offers the same mage again
local DONE_FOR = 3       -- seconds the button shows that the whisper is sent
local BELOW = 10         -- levels below yours from which their water is too weak for you
local MADE_FROM = { water = 4, food = 6 } -- the level a mage learns to conjure it at
local ITEM = { water = "item:5350", food = "item:5349" } -- the first kind a mage learns, to ask the game for its stack size
local STACKS = { water = "askWaterStacks", food = "askFoodStacks" } -- the field of a character, when changed
local USUAL = { water = 2, food = 1 }
local NO_MANA = { WARRIOR = true, ROGUE = true }

ns.ASK_TEXT = "Hi {name}! Could I get {what} when you have a moment?"
ns.ASK_MODES = { { key = "water", label = "Water only" }, { key = "food", label = "Food only" }, { key = "both", label = "Both" } }

-- What to ask for ----------------------------------------------------------------

local function MyClass() return (select(2, UnitClass("player"))) end

-- Each of your characters has its own mode and amounts, which are in stacks.
function ns.AskMode() return ns.char.askMode or NO_MANA[MyClass()] and "food" or "both" end
function ns.AskAmount(what) return ns.char[STACKS[what]] or USUAL[what] end

local function Includes(what)
	local mode = ns.AskMode()
	return mode == "both" or mode == what
end

-- "water and food", as the mode has it.
local function ModeText()
	local mode = ns.AskMode()
	return mode == "both" and "water and food" or mode
end

-- The conjured water and food in your bags.
local function InBags()
	local have = { water = 0, food = 0 }
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local item = C_Container.GetContainerItemInfo(bag, slot)
			local link = item and Plain(item.hyperlink)
			local what = link and ns.Conjured(link)
			if what then have[what] = have[what] + (Plain(item.stackCount) or 1) end
		end
	end
	return have
end

local function StackSize(what) return Plain(C_Item.GetItemMaxStackSizeByID(ITEM[what])) or STACK end

-- How many stacks to ask a mage of this level for, or nil for nothing. With `full` it is as if
-- your bags were empty.
local function Wanted(have, level, full)
	local out = {}
	for what, from in pairs(MADE_FROM) do
		local short = math.ceil(ns.AskAmount(what) - (full and 0 or have[what] / StackSize(what)))
		if Includes(what) and short > 0 and (level or from) >= from then out[what] = short end
	end
	return next(out) and out or nil
end

-- "You have 6 water and no food"
local function HaveText(have)
	local out = {}
	for _, what in ipairs({ "water", "food" }) do
		if Includes(what) then out[#out + 1] = (have[what] > 0 and ns.Number(have[what]) or "no") .. " " .. what end
	end
	return "You have " .. table.concat(out, " and ")
end

-- "2 stacks of water and 1 stack of food"
local function StacksText(wanted)
	local out = {}
	for _, what in ipairs({ "water", "food" }) do
		if wanted[what] then out[#out + 1] = wanted[what] .. (wanted[what] == 1 and " stack of " or " stacks of ") .. what end
	end
	return table.concat(out, " and ")
end

local function Message(name, wanted)
	local text = strtrim(ns.db.askText)
	if text == "" then text = ns.ASK_TEXT end
	local values = { name = name:match("^%S+"), what = StacksText(wanted) }
	return (text:gsub("{(%a+)}", function(word) return values[word:lower()] end))
end

-- What you would whisper to a mage now, what you have, and whether that is enough already,
-- in which case the whisper is for the full amounts. No whisper if there is nothing to ask for.
function ns.AskPreview(mage)
	local have = InBags()
	local wanted = Wanted(have, mage.level)
	local enough = not wanted
	wanted = wanted or Wanted(have, mage.level, true)
	return wanted and Message(mage.name, wanted), HaveText(have), enough
end

-- Mages --------------------------------------------------------------------------

-- The mage this unit is, if it is one of your side and not you: name, guid and level.
local function MageOf(unit)
	local name, guid = ns.WhoIs(unit)
	if not name or ns.IsMine(name, guid) or Plain((select(2, UnitClass(unit)))) ~= "MAGE" then return nil end
	if Plain((UnitFactionGroup(unit))) ~= UnitFactionGroup("player") or Plain(UnitIsConnected(unit)) == false then return nil end
	local level = Plain(UnitLevel(unit))
	return { name = name, guid = guid, level = level and level > 0 and level or nil }
end

local function Fed(mage)
	local p = ns.db.players[ns.FindPlayer(mage.name, mage.guid) or 0]
	return p and ns.Fed(p) or 0
end

-- Your target, then the mages of your group, those who gave you most first.
local function Mages()
	local out, group, seen = {}, {}, {}
	local target = MageOf("target")
	if target then
		out[1] = target
		seen[target.name] = true
	end
	for unit in ns.GroupUnits() do
		local mage = MageOf(unit)
		if mage and not seen[mage.name] then group[#group + 1] = mage end
	end
	table.sort(group, function(a, b)
		local x, y = Fed(a), Fed(b)
		if x ~= y then return x > y end
		return a.name < b.name
	end)
	for _, mage in ipairs(group) do out[#out + 1] = mage end
	return out
end

-- Someone to show the whisper with, on the page of its words.
function ns.AskExample() return Mages()[1] or { name = "Anna Lake" } end

-- Sending ------------------------------------------------------------------------

local askedAt = {} -- name -> when you last asked them

-- In boss fights and battlegrounds addons may not send anything, but you may.
local function IsBlocked() return C_ChatInfo.InChatMessagingLockdown() end

local Update

-- Whispers it, or where that is not allowed writes it in the chat box. Returns whether it is sent.
local function Ask(mage, message)
	askedAt[mage.name] = GetTime()
	C_Timer.After(AGAIN + 1, function() Update() end)
	if not IsBlocked() then
		C_ChatInfo.SendChatMessage(message, "WHISPER", nil, mage.name)
		return true
	end
	ChatFrameUtil.SendTell(mage.name)
	-- The game puts the name into the box a frame later.
	C_Timer.After(0.1, function()
		local box = ChatFrameUtil.GetActiveWindow()
		if box then box:Insert(message) end
	end)
	return false
end

-- The button beside the target ------------------------------------------------------

-- The target frames of addons that replace the game's, then its own; and how far from the
-- right edge the button stands. The game's frame is empty to the right of the portrait.
local FRAMES = {
	{ "ElvUF_Target", 6 }, { "SUFUnittarget", 6 }, { "PitBull4_Frames_Target", 6 }, { "oUF_TukuiTarget", 6 }, { "TargetFrame", -4 },
}

local button
local pointed = false -- whether its tooltip is open
local sentTo -- the name of the mage you just asked with it

local function Place()
	local own = ns.db.askPlace
	button:ClearAllPoints()
	if own then return button:SetPoint("CENTER", UIParent, "BOTTOMLEFT", own.x, own.y) end
	for _, frame in ipairs(FRAMES) do
		if _G[frame[1]] then return button:SetPoint("LEFT", _G[frame[1]], "RIGHT", frame[2], 0) end
	end
	button:SetPoint("CENTER", 0, -150)
end

local function ShowTip()
	pointed = true
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	if button.sent then
		GameTooltip:AddLine("You asked " .. button.mage.name, 1, 1, 1)
	else
		GameTooltip:AddLine("Ask " .. button.mage.name)
		GameTooltip:AddLine(Color(ns.THANK_BY.whisper.color, "Whisper: " .. button.message), 1, 1, 1, true)
		GameTooltip:AddLine(Color(Look.GRAY, button.have))
		GameTooltip:AddLine(Color(Look.GRAY, IsBlocked() and "Click to write it in chat, then press Enter." or "Click to send it."))
		GameTooltip:AddLine(Color(Look.GRAY, "Right-click to choose what to ask for."))
		GameTooltip:AddLine(Color(Look.GRAY, "Drag to move this button."))
	end
	GameTooltip:Show()
end

local function HideTip()
	if pointed and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
	pointed = false
end

-- After the mode, the amounts, the words or the place changed.
function ns.AskChanged()
	Update()
	if ns.ui.options and ns.ui.options:IsShown() then ns.ui.options:Refresh() end
end

function ns.SetAskMode(mode)
	ns.char.askMode = mode
	ns.AskChanged()
end

function ns.SetAskAmount(what, amount)
	ns.char[STACKS[what]] = amount
	ns.AskChanged()
end

local function OpenMenu()
	HideTip()
	MenuUtil.CreateContextMenu(button, function(_, root)
		root:CreateTitle("Ask mages for")
		for _, mode in ipairs(ns.ASK_MODES) do ns.AddChoice(root, mode.label, mode.key, ns.AskMode, ns.SetAskMode) end
		root:CreateDivider()
		root:CreateButton("Amounts and words...", ns.OpenAskOptions)
	end)
end

local function OnClick(_, mouse)
	if mouse == "RightButton" then return OpenMenu() end
	if button.sent then return end
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	HideTip()
	local name = button.mage.name
	if Ask(button.mage, button.message) then
		sentTo = name
		C_Timer.After(DONE_FOR, function()
			sentTo = nil
			Update()
		end)
	end
	Update()
end

local function Build()
	button = CreateFrame("Button", "PlayerJournalAskButton", UIParent)
	button:SetSize(34, 34)
	button:SetFrameStrata("MEDIUM")
	button:SetMovable(true)
	button:SetClampedToScreen(true)
	button:RegisterForClicks("AnyUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetAllPoints()
	button:SetScript("OnClick", OnClick)
	button:SetScript("OnEnter", ShowTip)
	button:SetScript("OnLeave", HideTip)
	button:SetScript("OnDragStart", function()
		HideTip()
		button:StartMoving()
	end)
	button:SetScript("OnDragStop", function()
		button:StopMovingOrSizing()
		local x, y = button:GetCenter()
		ns.db.askPlace = { x = x, y = y }
		Place()
		ns.AskChanged()
	end)
	Place()
end

-- Whether to offer your target the whisper.
local function Fits(mage)
	return ns.db.settings.askButton and MyClass() ~= "MAGE" and not InCombatLockdown()
		and not UnitIsDeadOrGhost("player") and not Plain(UnitIsDeadOrGhost("target"))
		and (not mage.level or mage.level >= UnitLevel("player") - BELOW)
		and not (askedAt[mage.name] and GetTime() - askedAt[mage.name] < AGAIN)
end

-- Reads the bags only for a mage it could show for.
function Update()
	local mage = MageOf("target")
	local sent = mage and mage.name == sentTo and not InCombatLockdown()
	local message, have, enough
	if mage and not sent and Fits(mage) then message, have, enough = ns.AskPreview(mage) end
	if not sent and (not message or enough) then
		if button then
			HideTip()
			button:Hide()
		end
		return
	end
	if not button then Build() end
	button.mage, button.message, button.have, button.sent = mage, message, have, sent
	button.icon:SetTexture("Interface\\AddOns\\PlayerJournal\\ask" .. (sent and "done" or ns.AskMode()) .. ".tga")
	button:Show()
	if pointed then ShowTip() end
end

-- Puts the button back beside the target.
function ns.ResetAskPlace()
	ns.db.askPlace = nil
	if button then Place() end
	ns.AskChanged()
end

-- The box --------------------------------------------------------------------------

local WIDTH = 360
local box
local picked -- the mage chosen in a menu or with "Other mage"

-- The mage it asks, and how many others there are.
local function Current()
	local mages = Mages()
	if not picked then return mages[1], mages end
	for _, mage in ipairs(mages) do
		if mage.name == picked.name then return mage, mages end
	end
	table.insert(mages, 1, picked)
	return picked, mages
end

local Refresh

local function NextMage()
	local current, mages = Current()
	for i, mage in ipairs(mages) do
		if mage == current then picked = mages[i % #mages + 1] end
	end
	Refresh()
end

local function BuildBox()
	box = Look.CreateBox("PlayerJournalAsk", WIDTH, 100, -420)
	ns.askBox = box
	table.insert(UISpecialFrames, "PlayerJournalAsk") -- closes with Escape
	Look.Fill(box, "17150f", 0.96)
	Look.Border(box, 0, 2):Paint("b0813a")
	box.icon = Look.Picture(box, 28, "TOPLEFT", 12, -11)
	box.title = Look.Text(box, "GameFontHighlight")
	box.title:SetPoint("TOPRIGHT", -34, -11)
	box.about = Look.Text(box, "GameFontHighlightSmall")
	box.about:SetPoint("TOPRIGHT", -34, -28)
	local close = Look.Button(box, 20, 20, "x", function() box:Hide() end)
	close:SetPoint("TOPRIGHT", -8, -8)
	box.modes = {}
	for i, mode in ipairs(ns.ASK_MODES) do
		local b = Look.Button(box, 107, 22, mode.label, function() ns.SetAskMode(mode.key) Refresh() end)
		b:SetPoint("TOPLEFT", 12 + (i - 1) * 114, -50)
		box.modes[mode.key] = b
	end
	box.says = Look.Text(box, "GameFontHighlightSmall", true)
	box.says:SetPoint("TOPLEFT", 12, -82)
	box.says:SetWidth(WIDTH - 24)
	box.says:SetSpacing(2)
	box.have = Look.Text(box, "GameFontHighlightSmall")
	box.have:SetPoint("BOTTOMLEFT", 12, 43)
	box.ask = Look.Button(box, 110, 24, "", function()
		Ask(box.mage, box.message)
		box:Hide()
		Update()
	end)
	box.ask:SetPoint("BOTTOMLEFT", 12, 11)
	box.other = Look.Button(box, 110, 24, "", NextMage)
	box.other:SetPoint("LEFT", box.ask, "RIGHT", 8, 0)
	box.change = Look.Button(box, 74, 24, "Change", function() ns.OpenAskOptions() end)
	box.change:SetPoint("BOTTOMRIGHT", -12, 11)
	Look.Tip(box.change, "The amounts, the words, and whether the button shows")
end

function Refresh()
	if not box or not box:IsShown() then return end
	local mage, mages = Current()
	local message, have, enough = ns.AskPreview(mage or ns.AskExample())
	local p = mage and ns.db.players[ns.FindPlayer(mage.name, mage.guid) or 0]
	box.mage, box.message = mage, message
	box.icon:SetShown(mage ~= nil)
	Look.SetIcon(box.icon, "MAGE")
	local left = mage and 48 or 12
	box.title:SetPoint("TOPLEFT", left, -11)
	box.about:SetPoint("TOPLEFT", left, -28)
	if mage then
		local given = p and ns.FedText(p)
		box.title:SetText("Ask " .. Color(RAID_CLASS_COLORS.MAGE.colorStr:sub(3), mage.name) .. " for " .. ModeText())
		box.about:SetText(Color(Look.GRAY, given and given .. " before" or mage.level and "Level " .. mage.level or "Mage"))
	else
		box.title:SetText(Color(Look.GOLD, "No mage in your group"))
		box.about:SetText(Color(Look.GRAY, "Target a mage nearby and this box asks them instead."))
	end
	for key, b in pairs(box.modes) do b:SetOn(ns.AskMode() == key) end
	local can = mage ~= nil and message ~= nil
	box.says:SetText(can and Color(ns.THANK_BY.whisper.color, "Whisper: " .. message) or "")
	box.have:SetText(Color(Look.GRAY, mage and not message and "Nothing to ask for: the amount is 0, or their level is too low."
		or have .. (enough and message and ", which is enough" or "") .. (can and IsBlocked() and ". Press Enter in chat to send it." or "")))
	local label = can and IsBlocked() and "Write it in chat" or enough and "Ask anyway" or "Ask"
	box.ask.text:SetText(Color(can and Look.GOLD or "777777", label))
	box.ask:SetEnabled(can)
	box.ask:SetOn(can, "7c1a10", "b0813a")
	box.other:SetShown(#mages > 1)
	box.other.text:SetText("Other mage (" .. #mages - 1 .. ")")
	box:SetHeight(82 + (can and math.ceil(box.says:GetStringHeight()) + 10 or 0) + 58)
end

local function OpenBox(mage)
	picked = mage
	if not box then BuildBox() end
	box:Show()
	Refresh()
end

-- From the key and "/pj water". Again closes it.
function PlayerJournal_AskForWater()
	if box and box:IsShown() then return box:Hide() end
	OpenBox()
end

-- The entry for the menu of a unit, if that is a mage to ask: its words, and what it does.
function ns.AskEntry(unit)
	local mage = MageOf(unit)
	if mage then return "Ask for " .. ModeText(), function() OpenBox(mage) end end
end

-- Events ---------------------------------------------------------------------------

local function Both()
	Update()
	Refresh()
end

ns.On("PLAYER_TARGET_CHANGED", function()
	if MageOf("target") then picked = nil end
	Both()
end)
ns.On("GROUP_ROSTER_UPDATE", function() Refresh() end)
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do ns.On(event, Both) end
-- The fight counts as begun only after this.
ns.On("PLAYER_REGEN_DISABLED", function()
	if button then
		HideTip()
		button:Hide()
	end
end)
