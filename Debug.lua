-- The log behind the debug panel, for finding bugs in this addon. "Options" turns it on.
--
-- While it is off nothing is kept, no event is listened to and ns.Debug does nothing.
-- The log is in the saved data, so that it is still there after a /reload. It never holds
-- the name of a player or what someone said; only the text of an error could.
local ADDON, ns = ...
local Plain = ns.Plain

local MAX_LINES, MAX_ERRORS = 300, 20
local MAX_TEXT = 2000 -- letters of an error, and of the calls that led to it
local EVERY = 5       -- seconds between two looks at what the game tells
local OURS = "[/\\]" .. ADDON .. "[/\\]" -- in the text of an error in one of our files

local function Off() end
ns.Debug = Off        -- ns.Debug(kind, text, ...) adds a line; the rest goes into string.format
ns.DebugChanged = Off -- called after the log changed; the panel sets it

local function Number()
	local log = ns.db.debug
	log.last = log.last + 1
	return log.last
end

local function Write(kind, text, ...)
	local lines = ns.db.debug.lines
	if select("#", ...) > 0 then text = text:format(...) end
	table.insert(lines, { n = Number(), t = time(), kind = kind, text = text })
	if #lines > MAX_LINES then table.remove(lines, 1) end
	ns.DebugChanged()
end

-- Errors ------------------------------------------------------------------------

-- A text box shows nothing at all when a text has control characters or half a letter.
local function Tidy(text)
	if #text > MAX_TEXT then text = text:sub(1, MAX_TEXT):gsub("[\194-\244][\128-\191]*$", "") .. "..." end
	return (text:gsub("[%z\1-\9\11-\31\127]", " "))
end

-- An error that comes again is counted, not added.
local function WriteError(text, stack)
	local errors = ns.db.debug.errors
	text = Tidy(text)
	local e
	for i, known in ipairs(errors) do
		if known.text == text then e = table.remove(errors, i) break end
	end
	e = e or { kind = "Error", text = text, stack = stack and Tidy(stack), count = 0, first = time() }
	e.n, e.t, e.count = Number(), time(), e.count + 1
	table.insert(errors, e)
	if #errors > MAX_ERRORS then table.remove(errors, 1) end
	ns.DebugChanged()
end

-- Every error of any addon comes by here. Ours are those in our files, or on the way
-- from them.
local function Seen(text, stack)
	text, stack = Plain(text), Plain(stack)
	if type(text) ~= "string" or text:find("ADDON_ACTION_", 1, true) then return end -- those come as events
	if text:find(OURS) or stack and stack:find(OURS) then WriteError(text, stack) end
end

-- Listens along with whoever shows the errors, the game or BugGrabber, and leaves the
-- game's error handler alone.
local hooked, listener = false, {}

-- The errors from before the log was on, such as those while the files were loading.
local function ReadPast()
	for _, e in ipairs(ScriptErrorsFrame.errorData or {}) do Seen(e.message, e.stack) end
	for _, e in ipairs(BugGrabber and BugGrabber:GetDB() or {}) do
		if e.session == BugGrabber:GetSessionId() then Seen(e.message, e.stack) end
	end
end

local function CatchErrors()
	EventRegistry:RegisterCallback("BugGrabber.BugGrabbed", function(_, id)
		local e = BugGrabber:GetErrorByID(id)
		if e then Seen(e.message, e.stack) end
	end, listener)
	if hooked then return end
	hooked = true
	hooksecurefunc(ScriptErrorsFrame, "DisplayMessageInternal", function(_, text, _, stack)
		if ns.db.settings.debug then Seen(text, stack) end
	end)
end

-- What the game tells ---------------------------------------------------------------

-- Written down when it changes.
local function States()
	local _, _, group, seen, me = ns.PathStatus()
	local placed = seen.UnitPosition + seen.map
	return {
		Chat = ns.ChatLocked() and "Chat is hidden by the game" or "Chat is readable",
		Meter = ns.MeterOn() and "The damage meter is on" or "The damage meter is off",
		Position = me and "Your position is told by " .. me or "Your position is not told",
		Group = group == 0 and "Nobody else in your group"
			or "The game tells the place of " .. (placed == 0 and "nobody" or placed == group and "everyone" or "some") .. " in your group",
	}
end

local states, ticker = {}, nil
local groupAt -- when the group's line was written; members go in and out of reach all the time
local function Watch()
	for name, text in pairs(States()) do
		if states[name] ~= text and (name ~= "Group" or not groupAt or GetTime() - groupAt >= 60) then
			if name == "Group" then groupAt = GetTime() end
			states[name] = text
			Write("State", text)
		end
	end
end

local function Place()
	local zone, area = Plain(GetRealZoneText()), Plain(GetSubZoneText())
	return (zone or "unknown") .. (area and ", " .. area or "")
end
ns.PlaceNow = Place

local EVENTS = {
	PLAYER_ENTERING_WORLD = function(login, reload)
		Write("Session", login and "Logged in, version " .. ns.VERSION or reload and "Reloaded, version " .. ns.VERSION
			or "Loading screen over, in " .. Place())
	end,
	PLAYER_LEAVING_WORLD = function() Write("Session", "Loading screen, /reload or logging out") end,
	ZONE_CHANGED_NEW_AREA = function() Write("Zone", "Now in " .. Place()) end,
	ADDON_ACTION_BLOCKED = function(addon, what)
		if addon == ADDON then WriteError("The game blocked a protected action: " .. (Plain(what) or "unknown"), Plain(debugstack(3))) end
	end,
}
EVENTS.ADDON_ACTION_FORBIDDEN = EVENTS.ADDON_ACTION_BLOCKED

-- On and off ------------------------------------------------------------------------

local frame

local function Start()
	ns.db.debug = ns.db.debug or { last = 0, lines = {}, errors = {} }
	ns.Debug = Write
	if not frame then
		frame = CreateFrame("Frame")
		frame:SetScript("OnEvent", function(_, event, ...) EVENTS[event](...) end)
	end
	for event in pairs(EVENTS) do frame:RegisterEvent(event) end
	ReadPast()
	CatchErrors()
	wipe(states)
	ticker = C_Timer.NewTicker(EVERY, Watch)
end

-- Forgets the log too.
local function Stop()
	ns.Debug = Off
	frame:UnregisterAllEvents()
	EventRegistry:UnregisterCallback("BugGrabber.BugGrabbed", listener)
	ticker:Cancel()
	ns.db.debug = nil
end

function ns.SetDebug(on)
	ns.db.settings.debug = on
	if on then Start() else Stop() end
end

function ns.ClearDebug()
	wipe(ns.db.debug.lines)
	wipe(ns.db.debug.errors)
	ns.DebugChanged()
end

-- Lines and errors together, newest first.
function ns.DebugLog()
	local all = {}
	for _, line in ipairs(ns.db.debug.lines) do all[#all + 1] = line end
	for _, e in ipairs(ns.db.debug.errors) do all[#all + 1] = e end
	table.sort(all, function(a, b) return a.n > b.n end)
	return all
end

-- The saved data is there from this event on, see Store.lua.
ns.On("ADDON_LOADED", function(_, name)
	if name == ADDON and ns.db.settings.debug then Start() end
end)
