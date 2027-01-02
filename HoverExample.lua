-- A picture of the hover info in one of its two layouts, for choosing between them under
-- Options. It shows someone who does not exist; the real one is in Tooltip.lua.
local _, ns = ...
local Look = ns.Look
local Color, Icon = Look.Color, Look.Icon

local EDGE, DAY = 10, 86400
local PERSON = { answered = 3, unanswered = 1, water = 40 }
local MARKS = ns.MarkText("friend", 14) .. "   " .. ns.MarkText("fav", 14)
local LABELS = Icon("label", 14) .. " " .. Color(Look.LABEL.hex, "crafter, good tank")
local NOTE = Color(Look.NOTE, "\"Good tank, knows Deadmines well.\"")
local TOGETHER = "1 dungeon, 1 battleground, 1 group"
local ZONE, PLACE = "Elwynn Forest", "Goldshire, Elwynn Forest"

local function Time(icon, when) return Icon(icon, 14) .. " " .. Color("ffffff", when) end

-- Place() puts the lines below each other and returns the height.
function ns.CreateHoverExample(parent, width, roomy)
	local example = CreateFrame("Frame", nil, parent)
	example:SetWidth(width)
	Look.Fill(example, "111111")
	local head = example:CreateTexture(nil, "ARTWORK")
	head:SetColorTexture(0, 0, 0, 0)
	head:SetPoint("TOPLEFT", EDGE, -7)
	head:SetSize(width - 2 * EDGE, 16)
	local _, rules = ns.CreateHeading(example, head)

	local lines = {}
	-- `gap` is the space above it, `right` a text at the right edge.
	local function Add(gap, text, right)
		local line = Look.Text(example, "GameTooltipText")
		line:SetText(text)
		local other
		if right then
			other = Look.Text(example, "GameTooltipText")
			other:SetText(Color(Look.GRAY, right))
		end
		lines[#lines + 1] = { region = line, gap = gap, right = other }
	end
	local function AddPills(gap)
		local buffs, fed = Look.CountPill(example, Look.BUFFS_GIVEN), Look.CountPill(example, Look.WATER_AND_FOOD)
		fed:SetPoint("LEFT", buffs, buffs:SetCounts(PERSON) + 6, 0)
		fed:SetCounts(PERSON)
		lines[#lines + 1] = { region = buffs, gap = gap, height = 18 }
	end

	local seen, met = "1 hour ago", ns.Date(time() - 100 * DAY)
	if roomy then
		Add(8, MARKS)
		Add(6, LABELS)
		Add(6, NOTE)
		Add(11, Time("clock", seen), ZONE)
		Add(2, Time("flag", met), ZONE)
		Add(11, Color(Look.GRAY, TOGETHER))
		AddPills(6)
	else
		Add(4, MARKS)
		Add(2, LABELS)
		Add(2, NOTE)
		Add(2, Color("ffffff", "Together: " .. TOGETHER))
		AddPills(2)
		Add(2, Time("clock", seen) .. "  " .. Color(Look.GRAY, PLACE))
		Add(2, Time("flag", met) .. "  " .. Color(Look.GRAY, PLACE))
	end

	function example:Place()
		ns.ThinRules(rules)
		local y = 23
		for _, line in ipairs(lines) do
			y = y + line.gap
			line.region:SetPoint("TOPLEFT", EDGE, -y)
			if line.right then line.right:SetPoint("TOPRIGHT", -EDGE, -y) end
			y = y + (line.height or math.ceil(line.region:GetStringHeight()))
		end
		return y + 8
	end
	return example
end
