-- Shared helpers: events, "secret value" guards, names, group members and text.
local _, ns = ...

ns.VERSION = "0.10.0-test16"

-- The game hides some values from addons ("secret values"). Reading, comparing
-- or saving one raises an error, so every outside value goes through here first.
local isSecret = issecretvalue or function() return false end
ns.isSecret = isSecret

-- Returns the value, or nil if the game is hiding it (or it is empty).
function ns.Plain(v)
	if isSecret(v) or v == "" then return nil end
	return v
end

function ns.Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff8fc7ffPlayer Journal:|r " .. msg)
end

-- Events -------------------------------------------------------------------

local frame = CreateFrame("Frame")
local handlers = {}

-- Handlers of one event run in the order they were added.
function ns.On(event, fn)
	if not handlers[event] then
		-- pcall: an event missing from this game build must not stop the addon.
		if not pcall(frame.RegisterEvent, frame, event) then return end
		handlers[event] = {}
	end
	table.insert(handlers[event], fn)
end

-- The two events that load the saved data and your character. Handlers of all others
-- can count on having both.
local STARTS = { ADDON_LOADED = true, PLAYER_LOGIN = true }

frame:SetScript("OnEvent", function(_, event, ...)
	if not ns.ready and not STARTS[event] then return end
	for _, fn in ipairs(handlers[event]) do fn(event, ...) end
end)

-- The same for an event about units, but only when it is about you.
function ns.OnMine(event, fn)
	local own = CreateFrame("Frame")
	if not pcall(own.RegisterUnitEvent, own, event, "player") then return end
	own:SetScript("OnEvent", function(_, ...) if ns.ready then fn(...) end end)
end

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

-- Whether two forms of a name can be the same player: messages of the game often
-- give the first name only.
function ns.SameName(said, name)
	if not said or not name then return false end
	return said == name or said == name:match("^[^ %-]+")
end

function ns.IsPlayerGUID(guid)
	return type(guid) == "string" and guid:find("^Player%-") ~= nil
end

function ns.IsPetGUID(guid)
	return type(guid) == "string" and guid:find("^Pet%-") ~= nil
end

-- Units of everyone in your group, each with the unit of their pet. In a raid that
-- includes you.
function ns.GroupUnits()
	local raid = IsInRaid()
	local prefix, n, i = raid and "raid" or "party", GetNumGroupMembers(), 0
	if not raid then n = n - 1 end
	return function()
		i = i + 1
		if i <= n then return prefix .. i, prefix .. "pet" .. i end
	end
end

-- Text -----------------------------------------------------------------------

-- 1234567 to "1,234,567".
function ns.Number(n)
	local s = tostring(n)
	local left = #s % 3
	local out = s:sub(left + 1):gsub("(%d%d%d)", ",%1")
	return s:sub(1, left) .. (left == 0 and out:sub(2) or out)
end

-- "1 person", "3 people". Without `many` an "s" is added.
function ns.Count(n, one, many)
	return ns.Number(n) .. " " .. (n == 1 and one or many or one .. "s")
end

-- "once", "2 times".
function ns.Times(n) return n == 1 and "once" or ns.Count(n, "time") end

-- The same text in small letters, also with accents and in Cyrillic, which string.lower leaves alone.
function ns.Lower(text)
	text = text:lower()
	if not text:find("[\195\208]") then return text end
	return (text:gsub("\195([\128-\150\152-\158])", function(c) return "\195" .. string.char(c:byte() + 32) end)
		:gsub("\208([\144-\159])", function(c) return "\208" .. string.char(c:byte() + 32) end)
		:gsub("\208([\160-\175])", function(c) return "\209" .. string.char(c:byte() - 32) end)
		:gsub("\208\129", "\209\145"))
end

function ns.Capital(text) return (text:gsub("^%l", string.upper)) end

function ns.Money(copper)
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local out = {}
	if g > 0 then out[#out + 1] = g .. "g" end
	if s > 0 then out[#out + 1] = s .. "s" end
	if c > 0 or #out == 0 then out[#out + 1] = c .. "c" end
	return table.concat(out, " ")
end
