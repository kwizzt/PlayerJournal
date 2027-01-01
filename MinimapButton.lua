-- The button at the minimap. With LibDBIcon, which many addons bring along, it is made by
-- that, so addons that collect or arrange minimap buttons find it. Else it is our own.
local _, ns = ...

local NAME = "PlayerJournal"
local ICON = "Interface\\AddOns\\PlayerJournal\\corner.tga"
local START = 225 -- degrees around the minimap, from the right and against the clock
local OUTSIDE = 5 -- from the edge of the minimap to the middle of the button

local function OnClick(_, mouse)
	if mouse == "RightButton" then ns.OpenOptions() else PlayerJournal_Toggle() end
end

local function Describe(tooltip)
	tooltip:AddLine("Player Journal")
	tooltip:AddLine("Click to open or close it.", 1, 1, 1)
	tooltip:AddLine("Right-click for the options.", 1, 1, 1)
	tooltip:AddLine("Drag to move this button.", 1, 1, 1)
end

-- Our own button -----------------------------------------------------------------

local function Place(button)
	local angle = math.rad(ns.db.minimap.minimapPos or START)
	local x, y = math.cos(angle), math.sin(angle)
	-- Addons that change the minimap's shape tell it with this function.
	if GetMinimapShape and GetMinimapShape() ~= "ROUND" then
		local side = math.max(math.abs(x), math.abs(y))
		x, y = x / side, y / side
	end
	button:SetPoint("CENTER", Minimap, "CENTER", x * (Minimap:GetWidth() / 2 + OUTSIDE), y * (Minimap:GetHeight() / 2 + OUTSIDE))
end

local function FollowMouse(button)
	local x, y = Minimap:GetCenter()
	local scale = Minimap:GetEffectiveScale()
	local mouseX, mouseY = GetCursorPosition()
	ns.db.minimap.minimapPos = math.deg(math.atan2(mouseY / scale - y, mouseX / scale - x)) % 360
	Place(button)
end

local function Texture(button, layer, file, size, x, y)
	local texture = button:CreateTexture(nil, layer)
	texture:SetTexture(file)
	texture:SetSize(size, size)
	texture:SetPoint("TOPLEFT", x, y)
end

local function CreateOwn()
	local button = CreateFrame("Button", "PlayerJournalMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("AnyUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	Texture(button, "ARTWORK", ICON, 19, 6, -5)
	Texture(button, "OVERLAY", "Interface\\Minimap\\MiniMap-TrackingBorder", 53, 0, 0)
	button:SetScript("OnClick", OnClick)
	button:SetScript("OnEnter", function()
		GameTooltip:SetOwner(button, "ANCHOR_LEFT")
		Describe(GameTooltip)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button:SetScript("OnDragStart", function()
		GameTooltip:Hide()
		button:SetScript("OnUpdate", FollowMouse)
	end)
	button:SetScript("OnDragStop", function() button:SetScript("OnUpdate", nil) end)
	Place(button)
	return button
end

-- Either one ---------------------------------------------------------------------

local library, own

-- Shows or hides the button, as chosen under Options.
function ns.ShowMinimapButton()
	local shown = ns.db.settings.minimapButton
	ns.db.minimap.hide = not shown -- read by the library
	if library then
		library:Refresh(NAME)
	else
		if shown and not own then own = CreateOwn() end
		if own then own:SetShown(shown) end
	end
end

-- At login every addon that can bring the library is loaded.
ns.On("PLAYER_LOGIN", function()
	ns.db.minimap.hide = not ns.db.settings.minimapButton
	library = LibStub and LibStub("LibDBIcon-1.0", true)
	if library then
		local launcher = LibStub("LibDataBroker-1.1"):NewDataObject(NAME, {
			type = "launcher", label = "Player Journal", icon = ICON, OnClick = OnClick, OnTooltipShow = Describe,
		})
		library:Register(NAME, launcher, ns.db.minimap)
	else
		ns.ShowMinimapButton()
	end
end)
