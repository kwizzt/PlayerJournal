-- Colors, icons and small building blocks for the window.
local _, ns = ...

local Look = {}
ns.Look = Look

-- "rrggbb" to the three numbers textures want.
function Look.RGB(hex)
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end
local RGB = Look.RGB

function Look.Paint(texture, hex, alpha)
	local r, g, b = RGB(hex)
	texture:SetColorTexture(r, g, b, alpha or 1)
end

-- Fills the background of a frame. Without a color it stays empty until it is painted.
function Look.Fill(frame, hex, alpha)
	local fill = frame:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	if hex then Look.Paint(fill, hex, alpha) end
	return fill
end

-- Lights a frame up while the mouse is over it.
function Look.Highlight(frame, alpha)
	local light = frame:CreateTexture(nil, "HIGHLIGHT")
	light:SetAllPoints()
	light:SetColorTexture(1, 1, 1, alpha)
	return light
end

function Look.Color(hex, text) return "|cff" .. hex .. text .. "|r" end

Look.FACTION = {
	Alliance = { fill = "14284f", dark = "0a1226", edge = "3f7de0", ink = "a9c8ff" },
	Horde = { fill = "541513", dark = "260706", edge = "d8382c", ink = "ffb3a8" },
}
Look.NO_FACTION = { fill = "2b2720", dark = "14110d", edge = "5d574b", ink = "b9b2a3" }
Look.PLACE = { fill = "123b39", edge = "2f8f86", ink = "86eadb", sub = "a5cfc8" }
Look.GRAY = "b9b2a3"
Look.GOLD = "ffd100"
Look.TEXT = "e6e1d6"
Look.NOTE = "ffe9a8"
Look.AGAINST = "ff8a80" -- fights and opponents
Look.MARK = {
	fav = { hex = "ffd100", label = "Favorite" },
	friend = { hex = "4fe08a", label = "Friend", tint = "1d5c3a", dark = "0c2b1a", on = "1f6b3f" },
	avoid = { hex = "ffb84d", label = "Avoid", tint = "6b4a12", dark = "1d1404", on = "6b4a12" },
	kos = { hex = "ff7a45", label = "Kill on Sight", tint = "7a2410", dark = "140503", on = "7a2410" },
	ganker = { hex = "d9a0ff", label = "Ganker", tint = "4a235e", dark = "1d0a29" },
}
Look.ANSWERED = { ink = "9ff0b0", fill = "143821", left = "pillleft", right = "pillright" } -- buffs you gave, by whether something came back
Look.UNANSWERED = { ink = "ff9a90", fill = "4a1412", left = "pillleft", right = "pillright" }
Look.WATER = { ink = "9fd4ff", fill = "123050", left = "pillwaterleft", right = "pillwaterright" } -- from mages
Look.FOOD = { ink = "f2c884", fill = "4a3212", left = "pillfoodleft", right = "pillfoodright" }
Look.LABEL = { hex = "f0dcae", dark = "2b2416" }
Look.TAGS = { "friend", "avoid", "kos" }
Look.MARKS = { "fav", "friend", "avoid", "kos", "ganker" }

-- The name of a side in the game's language, in capitals and in its color.
function Look.FactionText(faction)
	local name = faction == "Horde" and FACTION_HORDE or FACTION_ALLIANCE
	return Look.Color(Look.FACTION[faction].ink, name:upper())
end

-- A number, gray when it is zero.
function Look.DimZero(n, text) return Look.Color(n > 0 and "ffffff" or "8f887a", text or n) end

function Look.Faction(p) return Look.FACTION[p.faction] or Look.NO_FACTION end

-- Icons ------------------------------------------------------------------------

-- The game's own art: an atlas name, and a file for builds without that atlas.
local ART = {
	fav = { "auctionhouse-icon-favorite", "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1" },
	favOff = { "auctionhouse-icon-favorite-off", "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1" },
	friend = { "groupfinder-icon-friend", "Interface\\FriendsFrame\\PlusManz-Alliance" },
	avoid = { nil, "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew" },
	kos = { nil, "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" },
	ganker = { nil, "Interface\\AddOns\\PlayerJournal\\ganker.tga" },
	label = { nil, "Interface\\AddOns\\PlayerJournal\\label.tga" },
	sparkle = { nil, "Interface\\AddOns\\PlayerJournal\\sparkle.tga" },
	water = { nil, "Interface\\AddOns\\PlayerJournal\\water.tga" },
	food = { nil, "Interface\\AddOns\\PlayerJournal\\food.tga" },
	clock = { nil, "Interface\\AddOns\\PlayerJournal\\clock.tga" },
	flag = { nil, "Interface\\AddOns\\PlayerJournal\\flag.tga" },
	journal = { nil, "Interface\\AddOns\\PlayerJournal\\logo.tga" },
	gear = { "questlog-icon-setting", "Interface\\Buttons\\UI-OptionsButton" },
	check = { nil, "Interface\\Buttons\\UI-CheckBox-Check" },
	pin = { "waypoint-mappin-minimap-untracked", "Interface\\Icons\\INV_Misc_Map_01" },
	Alliance = { "UI-HUD-UnitFrame-Player-PVP-AllianceIcon", "Interface\\Timer\\Alliance-Logo" },
	Horde = { "UI-HUD-UnitFrame-Player-PVP-HordeIcon", "Interface\\Timer\\Horde-Logo" },
	unknown = { nil, "Interface\\Icons\\INV_Misc_QuestionMark" },
}
Look.ART = ART

local function Resolve(name)
	local art = ART[name]
	if not art then -- a class
		art = { GetClassAtlas(name:lower()), ART.unknown[2] }
		ART[name] = art
	end
	if art.atlas == nil then art.atlas = art[1] ~= nil and C_Texture.GetAtlasInfo(art[1]) ~= nil end
	return art
end

function Look.SetIcon(texture, name)
	local art = Resolve(name)
	if art.atlas then
		texture:SetAtlas(art[1])
	else
		texture:SetTexture(art[2])
	end
end

-- `p` is a player.
function Look.SetClassIcon(texture, p) Look.SetIcon(texture, p.class or "unknown") end

-- The same icon as part of a text.
function Look.Icon(name, size)
	local art = Resolve(name)
	if art.atlas then return "|A:" .. art[1] .. ":" .. size .. ":" .. size .. "|a" end
	return "|T" .. art[2] .. ":" .. size .. "|t"
end

-- The icons of everything a player is marked with, and a tag if they have a label.
function Look.Marks(id, size)
	local out = ""
	for _, mark in ipairs(Look.MARKS) do
		if ns.HasMark(id, mark) then out = out .. " " .. Look.Icon(mark, size) end
	end
	if ns.db.players[id].labels then out = out .. " " .. Look.Icon("label", size) end
	return out
end

-- The color of a player's row: the strongest mark decides.
function Look.Tint(id)
	local tag = ns.TagOf(id)
	if tag ~= "kos" and ns.HasMark(id, "ganker") then tag = "ganker" end
	return tag and Look.MARK[tag].tint
end

-- Paints a row's background: in gold when it is the one that is open, else in `tint`.
function Look.PaintRow(row, tint, alpha, open)
	if open then
		Look.Paint(row.fill, "6a5a2e", 0.5)
	elseif tint then
		Look.Paint(row.fill, tint, alpha)
	end
	row.fill:SetShown(open or tint ~= nil)
end

-- Frames -----------------------------------------------------------------------

-- A box outside the journal's window that you can drag around.
function Look.CreateBox(name, width, height, y)
	local box = CreateFrame("Frame", name, UIParent)
	box:SetSize(width, height)
	box:SetPoint("TOP", 0, y)
	Look.MakeWindow(box)
	box:SetScript("OnShow", box.Raise) -- in front of the journal
	return box
end

-- Sets a frame up as a window: over the game, movable, and hidden until it is shown.
function Look.MakeWindow(frame)
	frame:SetFrameStrata("HIGH")
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:Hide()
end

-- A thin line along the bottom of a frame.
function Look.BottomLine(frame, size)
	local line = frame:CreateTexture(nil, "BORDER")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	line:SetHeight(size)
	return line
end

-- The strip in the color of someone's side, at the left end of their row.
function Look.Stripe(row)
	local stripe = row:CreateTexture(nil, "ARTWORK")
	stripe:SetPoint("TOPLEFT")
	stripe:SetPoint("BOTTOMLEFT")
	stripe:SetWidth(5)
	return stripe
end

-- A square picture at a place in the row.
function Look.Picture(row, size, ...)
	local picture = row:CreateTexture(nil, "ARTWORK")
	picture:SetSize(size, size)
	picture:SetPoint(...)
	return picture
end

-- Text on one line, or on more with `wrap`.
function Look.Text(frame, font, wrap)
	local text = frame:CreateFontString(nil, "ARTWORK", font)
	text:SetJustifyH("LEFT")
	text:SetWordWrap(wrap or false)
	return text
end

-- A player's name with their marks behind it. In little room the name is cut, not the marks.
function Look.NameText(frame, font)
	local name = Look.Text(frame, font)
	name.marks = Look.Text(frame, font)
	name.marks:SetPoint("LEFT", name, "RIGHT")
	-- `id` can be 0 for you, or nil for nobody. `before` comes first in the text.
	function name:SetPerson(id, room, before)
		self:SetWidth(0) -- no limit, to measure it
		self:SetText(id and (before or "") .. ns.ColorName(id) or "")
		self.marks:SetText(ns.db.players[id or 0] and Look.Marks(id, 13) or "")
		self:SetWidth(math.max(1, math.min(math.ceil(self:GetStringWidth()) + 1, room - math.ceil(self.marks:GetStringWidth()))))
	end
	return name
end

-- Four lines around a frame, `out` pixels outside it.
function Look.Border(frame, out, size)
	local lines = {}
	for i = 1, 4 do lines[i] = frame:CreateTexture(nil, "BORDER") end
	local top, bottom, left, right = lines[1], lines[2], lines[3], lines[4]
	top:SetPoint("TOPLEFT", -out, out)
	top:SetPoint("TOPRIGHT", out, out)
	top:SetHeight(size)
	bottom:SetPoint("BOTTOMLEFT", -out, -out)
	bottom:SetPoint("BOTTOMRIGHT", out, -out)
	bottom:SetHeight(size)
	left:SetPoint("TOPLEFT", -out, out - size)
	left:SetPoint("BOTTOMLEFT", -out, size - out)
	left:SetWidth(size)
	right:SetPoint("TOPRIGHT", out, out - size)
	right:SetPoint("BOTTOMRIGHT", out, size - out)
	right:SetWidth(size)
	function lines:Paint(hex, alpha)
		for i = 1, 4 do Look.Paint(self[i], hex, alpha) end
	end
	function lines:SetShown(shown)
		for i = 1, 4 do self[i]:SetShown(shown) end
	end
	return lines
end

-- Marks in the four corners, like a target.
function Look.Corners(frame, out, long, thick, hex)
	local all = {}
	for _, v in ipairs({ "TOP", "BOTTOM" }) do
		for _, h in ipairs({ "LEFT", "RIGHT" }) do
			local x, y = h == "LEFT" and -out or out, v == "TOP" and out or -out
			for _, size in ipairs({ { long, thick }, { thick, long } }) do
				local t = frame:CreateTexture(nil, "OVERLAY")
				t:SetSize(size[1], size[2])
				t:SetPoint(v .. h, x, y)
				Look.Paint(t, hex)
				all[#all + 1] = t
			end
		end
	end
	function all:SetShown(shown)
		for i = 1, #self do self[i]:SetShown(shown) end
	end
	return all
end

-- A flat button with a border. SetOn(true) makes it look pressed in, in gold unless
-- colors are given. With a `template` whose click does something in the game, onClick
-- comes after it.
function Look.Button(parent, width, height, text, onClick, template)
	local b = CreateFrame("Button", nil, parent, template)
	b:SetSize(width, height)
	b.fill = Look.Fill(b)
	b.border = Look.Border(b, 0, 1)
	Look.Highlight(b, 0.1)
	b.text = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	b.text:SetPoint("CENTER")
	b.text:SetText(text)
	b:SetScript(template and "PostClick" or "OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		onClick()
	end)
	function b:SetOn(on, fill, edge)
		Look.Paint(self.fill, on and (fill or "5c4a1c") or "2a241b")
		self.border:Paint(on and (edge or Look.GOLD) or "7a6a45")
	end
	b:SetOn(false)
	return b
end

-- A rounded-looking tag with a small x: SetPill(icon, text, ink, fill). The x calls
-- onRemove, which may be left out.
function Look.Pill(parent, onRemove)
	local b = CreateFrame("Frame", nil, parent)
	b:SetHeight(20)
	b.fill = Look.Fill(b)
	b.border = Look.Border(b, 0, 1)
	b.text = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	b.text:SetPoint("LEFT", 8, 0)
	if onRemove then
		b.x = CreateFrame("Button", nil, b)
		b.x:SetSize(18, 20)
		b.x:SetPoint("RIGHT")
		b.x.text = b.x:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		b.x.text:SetPoint("CENTER", -2, 0)
		Look.Highlight(b.x, 0.15)
		b.x:SetScript("OnClick", function()
			PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
			onRemove(b)
		end)
		Look.Tip(b.x, "Remove")
	end
	function b:SetPill(icon, text, ink, fill)
		self.text:SetText(Look.Icon(icon, 12) .. " " .. Look.Color(ink, text))
		if self.x then self.x.text:SetText(Look.Color(ink, "x")) end
		Look.Paint(self.fill, fill)
		self.border:Paint(ink)
		local width = math.ceil(self.text:GetStringWidth()) + (self.x and 28 or 16)
		self:SetWidth(width)
		return width
	end
	-- For a tag or "ganker", in capitals.
	function b:SetMark(mark)
		local look = Look.MARK[mark]
		self:SetPill(mark, look.label:upper(), look.hex, look.dark)
	end
	return b
end

-- Measures the numbers of a pill. It hangs on nothing, see the one in Tooltip.lua.
local ruler = UIParent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
ruler:Hide()

local function Counted(count, look)
	local text = Look.Color(look.ink, count)
	ruler:SetText(text)
	return text, math.ceil(ruler:GetStringWidth())
end

local EDGE = "c9a24a"

-- One number of a pill: its ends, for when it stands first or last, the middle with an edge
-- above and below, a line after it, an icon if it has one, and the number.
local function CreatePart(pill, part)
	local look = part.look
	local function End(file)
		local cap = pill:CreateTexture(nil, "ARTWORK")
		cap:SetTexture("Interface\\AddOns\\PlayerJournal\\" .. file .. ".tga")
		cap:SetSize(9, 18)
		return cap
	end
	local left, right, middle = End(look.left), End(look.right), {}
	for i, hex in ipairs({ look.fill, EDGE, EDGE }) do
		middle[i] = pill:CreateTexture(nil, i == 1 and "BORDER" or "ARTWORK")
		middle[i]:SetHeight(i == 1 and 18 or 1)
		Look.Paint(middle[i], hex)
	end
	local line = pill:CreateTexture(nil, "OVERLAY")
	line:SetSize(1, 18)
	Look.Paint(line, EDGE)
	local icon = part.icon and Look.Picture(pill, 11, "LEFT", 0, 0)
	if icon then Look.SetIcon(icon, part.icon) end
	local number = Look.Text(pill, "GameFontHighlightSmall")
	local regions = { left, right, line, number, icon, unpack(middle) }

	-- Places it at `x`, or hides it without an `x`. Returns where it ends.
	return function(x, n, isFirst, isLast)
		for _, region in pairs(regions) do region:SetShown(x ~= nil) end
		if not x then return nil end
		left:SetShown(isFirst)
		right:SetShown(isLast)
		line:SetShown(not isLast)
		local text, width = Counted(ns.Number(n), look)
		number:SetText(text)
		local at = x + 7
		if icon then
			icon:SetPoint("LEFT", at, 0)
			at = at + 14
		end
		number:SetPoint("LEFT", at, 0)
		local stop = at + width + (isLast and 9 or 7)
		left:SetPoint("LEFT", x, 0)
		right:SetPoint("LEFT", stop - 9, 0)
		line:SetPoint("LEFT", stop, 0)
		local from, to = isFirst and x + 9 or x, isLast and stop - 9 or stop
		for i, point in ipairs({ "LEFT", "TOPLEFT", "BOTTOMLEFT" }) do
			middle[i]:SetPoint(point, from, 0)
			middle[i]:SetWidth(to - from)
		end
		return isLast and stop or stop + 1
	end
end

-- The buffs you gave, by whether something came back. Both numbers are always there.
Look.BUFFS_GIVEN = {
	{ field = "answered", look = Look.ANSWERED, icon = "sparkle", always = true },
	{ field = "unanswered", look = Look.UNANSWERED, always = true },
}
-- What a mage gave you; only what there is.
Look.WATER_AND_FOOD = {
	{ field = "water", look = Look.WATER, icon = "water" },
	{ field = "food", look = Look.FOOD, icon = "food" },
}

-- A small pill with a number in each half, for the parts above. SetCounts(player) fills it
-- and returns its width.
function Look.CountPill(parent, parts)
	local pill = CreateFrame("Frame", nil, parent)
	pill:SetHeight(18)
	local place = {}
	for i, part in ipairs(parts) do place[i] = CreatePart(pill, part) end
	function pill:SetCounts(p)
		local first, last
		for i, part in ipairs(parts) do
			if part.always or p[part.field] then first, last = first or i, i end
		end
		local x = 0
		for i, part in ipairs(parts) do
			local has = part.always or p[part.field]
			x = place[i](has and x or nil, p[part.field] or 0, i == first, i == last) or x
		end
		self:SetWidth(x)
		return x
	end
	return pill
end

-- Shows those of the texts in full that had to be cut.
function Look.ShowCut(owner, ...)
	GameTooltip:SetOwner(owner, "ANCHOR_TOPLEFT")
	for _, text in ipairs({ ... }) do
		if text:IsTruncated() then GameTooltip:AddLine(text:GetText(), 1, 1, 1, true) end
	end
	GameTooltip:Show() -- without a line it stays hidden
end

-- Shows `text` when you point at the frame. It can be a function that returns the text.
function Look.Tip(frame, text)
	frame:SetScript("OnEnter", function(self)
		local line = type(text) == "function" and text() or text
		if not line then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(line, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
