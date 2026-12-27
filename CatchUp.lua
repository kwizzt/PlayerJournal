-- Catching up on chat the game hides.
--
-- In dungeons and raids, boss fights and PvP matches, chat reaches addons as
-- unreadable values. The line number stays readable, so each hidden line is
-- held with its time and place, and looked up again once the block lifts.
local _, ns = ...

local MAX_HELD = 5000
local BATCH = 40

local function Locked()
	return C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
end
ns.ChatLocked = Locked

function ns.Hold(event, line, channel)
	if ns.isSecret(line) or type(line) ~= "number" or line <= 0 then return end
	local held = ns.db.pending
	if #held >= MAX_HELD then
		ns.overflow = (ns.overflow or 0) + 1
		return
	end
	local h = ns.Context()
	h.e, h.line, h.ch = event, line, channel
	held[#held + 1] = h
	ns.WatchHeld()
end

-- Leaves one visible marker per place for messages that could not be read.
local function MarkLost(lost)
	local groups, order = {}, {}
	for _, h in ipairs(lost) do
		local key = (h.r or "") .. "|" .. (h.z or "")
		if not groups[key] then
			groups[key] = { h = h, n = 0 }
			order[#order + 1] = groups[key]
		end
		groups[key].n = groups[key].n + 1
	end
	for _, g in ipairs(order) do
		ns.db.stats.lost = ns.db.stats.lost + g.n
		ns.Log("h", 0, g.n .. (g.n == 1 and " message" or " messages") .. " hidden by the game", g.h)
	end
end

local running = false

local function Lookup(fn, line)
	-- pcall: a line the game has already dropped may raise instead of returning nil.
	local ok, v = pcall(fn, line)
	if not ok then return nil end
	return v
end

local function Work()
	local held = ns.db.pending
	local lost, again = {}, {}
	local i = 0

	local function Finish()
		-- Anything not reached, or worth one more try, stays held.
		for j = i + 1, #held do again[#again + 1] = held[j] end
		ns.db.pending = again
		running = false
		if ns.overflow then
			local h = ns.Context()
			ns.db.stats.lost = ns.db.stats.lost + ns.overflow
			ns.Log("h", 0, ns.overflow .. " messages hidden by the game", h)
			ns.overflow = nil
		end
		MarkLost(lost)
	end

	local function Step()
		for _ = 1, BATCH do
			if i >= #held or Locked() then return Finish() end
			local h = held[i + 1]
			local text = Lookup(C_ChatInfo.GetChatLineText, h.line)
			local name = Lookup(C_ChatInfo.GetChatLineSenderName, h.line)
			local guid = Lookup(C_ChatInfo.GetChatLineSenderGUID, h.line)
			if ns.isSecret(text) or ns.isSecret(name) or ns.isSecret(guid) then
				return Finish()
			end
			i = i + 1
			if text and text ~= "" then
				ns.db.stats.recovered = ns.db.stats.recovered + 1
				ns.SaveHeld(h, text, name, guid)
			elseif not h.tried then
				h.tried = true
				again[#again + 1] = h
			else
				lost[#lost + 1] = h
			end
		end
		C_Timer.After(0, Step)
	end
	Step()
end

function ns.CatchUp()
	if running or not ns.db or #ns.db.pending == 0 or Locked() then return end
	running = true
	Work()
end

-- Only runs while something is held.
local ticker
function ns.WatchHeld()
	if ticker then return end
	ticker = C_Timer.NewTicker(5, function()
		if #ns.db.pending == 0 then
			ticker:Cancel()
			ticker = nil
		else
			ns.CatchUp()
		end
	end)
end

local soon = ns.Throttle(1, ns.CatchUp)
ns.On("ADDON_RESTRICTION_STATE_CHANGED", function() if ns.db then soon() end end)

ns.On("PLAYER_ENTERING_WORLD", function(_, isLogin)
	if not ns.db or #ns.db.pending == 0 then return end
	if isLogin then
		-- Line numbers start over when the game restarts, so old ones would
		-- point at the wrong messages.
		local lost = ns.db.pending
		ns.db.pending = {}
		MarkLost(lost)
	else
		ns.WatchHeld()
		soon()
	end
end)
