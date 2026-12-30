-- Catching up on chat the game hides.
--
-- In dungeons and raids, boss fights and PvP matches, chat reaches addons as
-- unreadable values. The line number stays readable, so each hidden line is
-- held with its time and place, and looked up again once the block lifts.
local _, ns = ...

local MAX_HELD = 5000
local BATCH = 40 -- lines per frame

local overflow = 0 -- lines that came while the most were held already

function ns.ChatLocked()
	return C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
end

local function LogLost(n, ctx)
	ns.db.stats.lost = ns.db.stats.lost + n
	ns.Log("h", 0, ns.Count(n, "line") .. " hidden by the game", ctx)
end

-- Leaves one visible marker per place for messages that could not be read and would
-- have been saved.
local function MarkLost(lost)
	local groups, order = {}, {}
	for _, h in ipairs(lost) do
		if not h.quiet then
			local key = (h.r or "") .. "|" .. (h.z or "")
			if not groups[key] then
				groups[key] = { ctx = h, n = 0 }
				order[#order + 1] = groups[key]
			end
			groups[key].n = groups[key].n + 1
		end
	end
	for _, g in ipairs(order) do LogLost(g.n, g.ctx) end
end

local function Lookup(fn, line)
	-- pcall: a line the game has already dropped may raise instead of returning nil.
	local ok, v = pcall(fn, line)
	if ok then return v end
end

local running = false

local function CatchUp()
	local held = ns.db.pending
	if running or #held == 0 or ns.ChatLocked() then return end
	running = true
	local lost, again = {}, {}
	local i = 0

	local function Finish()
		-- Anything not reached, or worth one more try, stays held.
		for j = i + 1, #held do again[#again + 1] = held[j] end
		ns.db.pending = again
		running = false
		if overflow > 0 then
			LogLost(overflow)
			overflow = 0
		end
		MarkLost(lost)
	end

	local function Step()
		for _ = 1, BATCH do
			if i >= #held or ns.ChatLocked() then return Finish() end
			local h = held[i + 1]
			local text = Lookup(C_ChatInfo.GetChatLineText, h.line)
			local name = Lookup(C_ChatInfo.GetChatLineSenderName, h.line)
			local guid = Lookup(C_ChatInfo.GetChatLineSenderGUID, h.line)
			if ns.isSecret(text) or ns.isSecret(name) or ns.isSecret(guid) then return Finish() end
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

-- Only runs while something is held.
local ticker
local function WatchHeld()
	if ticker then return end
	ticker = C_Timer.NewTicker(5, function()
		if #ns.db.pending == 0 then
			ticker:Cancel()
			ticker = nil
		else
			CatchUp()
		end
	end)
end

-- Keeps a hidden line for later. `channel` is the name of its chat channel, if any.
-- `quiet`: only who said it matters, as words are not saved.
function ns.Hold(event, line, channel, quiet)
	if ns.isSecret(line) or type(line) ~= "number" or line <= 0 then return end
	local held = ns.db.pending
	if #held >= MAX_HELD then
		if not quiet then overflow = overflow + 1 end
		return
	end
	local h = ns.Context()
	h.e, h.line, h.ch, h.quiet = event, line, channel, quiet or nil
	held[#held + 1] = h
	WatchHeld()
end

local soon = ns.Throttle(1, CatchUp)
ns.On("ADDON_RESTRICTION_STATE_CHANGED", soon)

ns.On("PLAYER_ENTERING_WORLD", function(_, isLogin)
	if #ns.db.pending == 0 then return end
	if isLogin then
		-- Line numbers start over when the game restarts, so old ones would
		-- point at the wrong messages.
		local lost = ns.db.pending
		ns.db.pending = {}
		MarkLost(lost)
	else
		WatchHeld()
		soon()
	end
end)
