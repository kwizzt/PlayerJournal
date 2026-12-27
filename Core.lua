-- Shared helpers: events, "secret value" guards, and name handling.
local ADDON, ns = ...

ns.VERSION = "0.8.1"

-- The game hides some values from addons ("secret values"). Reading, comparing
-- or saving one raises an error, so every outside value goes through here first.
local isSecret = issecretvalue or function() return false end
ns.isSecret = isSecret

-- Returns the value, or nil if the game is hiding it (or it is empty).
function ns.Plain(v)
	if isSecret(v) or v == "" then return nil end
	return v
end
local Plain = ns.Plain

function ns.Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff8fc7ffPlayer Journal:|r " .. msg)
end

-- Events -------------------------------------------------------------------

local frame = CreateFrame("Frame")
local handlers = {}

function ns.On(event, fn)
	if not handlers[event] then
		-- pcall: an event missing from this game build must not stop the addon.
		if not pcall(frame.RegisterEvent, frame, event) then return false end
		handlers[event] = {}
	end
	table.insert(handlers[event], fn)
	return true
end

frame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	for i = 1, #list do list[i](event, ...) end
end)

-- Runs fn once after `delay`, however many times it is requested meanwhile.
function ns.Throttle(delay, fn)
	local waiting = false
	return function()
		if waiting then return end
		waiting = true
		C_Timer.After(delay, function()
			waiting = false
			fn()
		end)
	end
end

-- Names --------------------------------------------------------------------

-- Forever characters have a first name and a surname, unique in the region.
-- UnitName returns the surname where Retail returns the realm, and chat sends
-- "First Surname". Everything is stored in the "First Surname" form.
local function UniqueNames()
	return RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled()
end

function ns.CanonName(name, second)
	if isSecret(name) or isSecret(second) then return nil end
	if type(name) ~= "string" or name == "" or name:find("|K", 1, true) then return nil end
	if second == "" then second = nil end
	if UniqueNames() then
		if name:find(" ", 1, true) then
			return (name:gsub("%-.*$", ""))
		end
		if second then return name .. " " .. second end
		local first, rest = name:match("^([^%-]+)%-(.*)$")
		if not first then return name end
		if rest == "" or rest == GetNormalizedRealmName() then return first end
		return first .. " " .. rest
	end
	if name:find("-", 1, true) then return name end
	return name .. "-" .. (second or GetNormalizedRealmName() or "?")
end

-- Formatting ---------------------------------------------------------------

function ns.Money(copper)
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local out = {}
	if g > 0 then out[#out + 1] = g .. "g" end
	if s > 0 then out[#out + 1] = s .. "s" end
	if c > 0 or #out == 0 then out[#out + 1] = c .. "c" end
	return table.concat(out, " ")
end
