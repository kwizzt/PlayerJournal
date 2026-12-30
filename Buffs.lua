-- Buffs and revives between you and people outside your group, in the open world: who
-- helped you, and whether those you buffed gave something back.
--
-- During a fight the game hides the buffs on you, so they are read again when it is
-- over. When a reply cannot be known, a buff counts neither as answered nor as not.
local _, ns = ...
local Plain = ns.Plain

local LONG = 5 * 60    -- seconds a buff lasts at least; heals and shields are shorter
local WAIT = 2 * 60    -- seconds they have to answer, and longer while you fight
local UNITS = { "target", "mouseover", "focus", "softfriend" }

local loadedAt = 0     -- when the latest loading screen ended; buffs from before are old news

local function BuffsHidden() return C_Secrets.ShouldAurasBeSecret() end

-- Giving -----------------------------------------------------------------------

local seen = {}    -- "<character id>/<spell>" -> when that buff on you runs out
local recent = {}  -- player id -> the latest time you buffed them, see Gave

-- Whether a buff of theirs is on you now.
local function HasTheirs(guid)
	for key, ends in pairs(seen) do
		if ends > GetTime() and key:sub(1, #guid + 1) == guid .. "/" then return true end
	end
	return false
end

-- Rewrites the entry of a buff you gave. `kind` is B while open, B+ answered, B- not.
local function Rewrite(r, kind, text)
	local start = r.row:match("^.*;"):gsub("^(%d+;p%d+;)[^;]*", "%1" .. kind)
	local row = start .. ns.Escape(text)
	ns.ReplaceRow(r.row, row)
	r.row = row
end

local function Settle(r, answered, how)
	r.open = false
	if not ns.db.players[r.id] then return end -- deleted meanwhile
	Rewrite(r, answered and "B+" or "B-", r.spells .. " (" .. how .. ")")
	ns.Bump(r.id, answered and "answered" or "unanswered")
end

-- Someone did something that answers a buff, if you gave them one just now.
function ns.Replied(id, how)
	local r = recent[id]
	if r and r.open then Settle(r, true, how) end
end

-- From here on a reply may have been missed.
local function DoubtReplies()
	for _, r in pairs(recent) do r.unsure = true end
end

local Scan

local function Judge(r)
	if not r.open then return end
	if BuffsHidden() or InCombatLockdown() then
		C_Timer.After(5, function() Judge(r) end)
		return
	end
	Scan() -- they may have buffed you back during the fight
	if not r.open then return end
	if r.unsure or IsInInstance() or ns.ChatLocked() then
		r.open = false
	elseif ns.db.players[r.id] then
		Settle(r, false, ns.NothingBack(ns.db.players[r.id]))
	end
end

-- `cast` is { name, guid, spell, at }. Several buffs in a row are one favor.
local function Gave(cast)
	local id = ns.GetPlayer(cast.name, cast.guid, "buff")
	if not id or ns.InMyGroup(id) then return end
	ns.RefreshPlayer(id, cast.guid)
	ns.CountMeeting(id)
	local r = recent[id]
	if r and cast.at - r.at < WAIT then
		if r.open and not r.spells:find(cast.spell, 1, true) then
			r.spells = r.spells .. ", " .. cast.spell
			Rewrite(r, "B", r.spells)
		end
		return
	end
	r = { id = id, at = cast.at, spells = cast.spell, open = true }
	r.row = ns.Log("B", id, cast.spell, ns.ContextAt(cast.at))
	recent[id] = r
	if cast.guid and HasTheirs(cast.guid) then
		Settle(r, true, "you have theirs")
	else
		C_Timer.After(WAIT, function() Judge(r) end)
	end
end

local doubtful = {} -- casts made while the buff on them could not be read

-- Which spells are long buffs is learned from the buffs themselves, by reading the one
-- just cast, or one on you.
local function Check(cast)
	if ns.db.longBuffs[cast.id] then return Gave(cast) end
	if BuffsHidden() then
		doubtful[#doubtful + 1] = cast
		return
	end
	local unit = select(2, ns.WhoIs(cast.unit)) == cast.guid and cast.unit or cast.guid and Plain(UnitTokenFromGUID(cast.guid))
	local aura = unit and Plain(C_UnitAuras.GetAuraDataBySpellName(unit, cast.spell, "HELPFUL"))
	local duration = aura and Plain(aura.duration)
	if duration and duration >= LONG then
		ns.db.longBuffs[cast.id] = true
		Gave(cast)
	end
end

local casts, waiting = {}, 0 -- your casts on the way: cast id -> { unit, name, guid, spell, id }

-- The unit a cast is for. The game gives their name only, sometimes just the first.
local function UnitNamed(said)
	for _, unit in ipairs(UNITS) do
		local name, guid = ns.WhoIs(unit)
		if ns.SameName(said, name) then return unit, name, guid end
	end
end

ns.OnMine("UNIT_SPELLCAST_SENT", function(_, _, target, castGUID, spell)
	castGUID, spell = Plain(castGUID), Plain(spell)
	if not ns.db.settings.buffs or not castGUID or not spell or IsInInstance() then return end
	if not C_Spell.IsSpellHelpful(spell) then return end
	if ns.isSecret(target) then
		if ns.db.longBuffs[spell] then ns.db.stats.buffsHidden = ns.db.stats.buffsHidden + 1 end
		return
	end
	local unit, name, guid = UnitNamed(ns.CanonName(target))
	if not unit or guid == ns.myGUID then return end
	if waiting > 20 then casts, waiting = {}, 0 end -- casts that never landed
	waiting = waiting + 1
	casts[castGUID] = { unit = unit, name = name, guid = guid, spell = C_Spell.GetSpellName(spell), id = spell }
end)

ns.OnMine("UNIT_SPELLCAST_SUCCEEDED", function(_, _, castGUID)
	castGUID = Plain(castGUID)
	local cast = castGUID and casts[castGUID]
	if not cast then return end
	casts[castGUID], waiting = nil, waiting - 1
	cast.at = GetTime()
	C_Timer.After(0.5, function() Check(cast) end) -- the buff appears a moment later
end)

-- Receiving --------------------------------------------------------------------

local function NameOf(guid)
	local unit = Plain(UnitTokenFromGUID(guid))
	local name = unit and ns.WhoIs(unit)
	if name then return name end
	local first, second = select(6, GetPlayerInfoByGUID(guid))
	return ns.CanonName(first, second)
end

-- Remembers help from someone outside your group and offers to thank them. `kind` is b
-- for a buff, u for a revive. `at` is when it was, on the clock of GetTime.
local function Helped(kind, name, guid, text, at)
	local id = ns.GetPlayer(name, guid, "buff")
	if not id then return end
	local r = recent[id]
	local returned = r ~= nil and at - r.at < 2 * WAIT -- it answers yours, so it needs no thanks
	if kind == "b" then ns.Replied(id, "buffed you back") end
	if ns.InMyGroup(id) then return end
	if guid then ns.RefreshPlayer(id, guid) else ns.Touch(id) end
	ns.CountMeeting(id)
	if ns.db.settings.buffs then ns.Log(kind, id, text, ns.ContextAt(at)) end
	if not returned then ns.OfferThanks(id, kind, text, at) end
end

-- Reads the buffs on you and picks out the new ones that others gave you.
function Scan()
	if not (ns.db.settings.buffs or ns.db.settings.thanks) or BuffsHidden() then return end
	local new, order = {}, {}
	for i = 1, 100 do
		local aura = Plain(C_UnitAuras.GetBuffDataByIndex("player", i))
		if not aura then break end
		local instance, spell = Plain(aura.auraInstanceID), Plain(aura.spellId)
		local duration, ends = Plain(aura.duration), Plain(aura.expirationTime)
		if instance and spell and duration and ends and duration >= LONG then
			ns.db.longBuffs[spell] = true
			local guid = Plain(C_UnitAuras.GetAuraCasterGUID("player", instance))
			local key = guid and guid .. "/" .. spell
			if ns.IsPlayerGUID(guid) and guid ~= ns.myGUID and ends > (seen[key] or 0) + 5 then
				seen[key] = ends
				local at = ends - duration
				if at >= loadedAt and not IsInInstance() then
					if not new[guid] then
						new[guid] = { at = at, spells = {} }
						order[#order + 1] = guid
					end
					table.insert(new[guid].spells, Plain(aura.name) or "a buff")
				end
			end
		end
	end
	for _, guid in ipairs(order) do
		Helped("b", NameOf(guid), guid, table.concat(new[guid].spells, ", "), new[guid].at)
	end
end

local scanSoon = ns.Throttle(0.5, function() Scan() end)
ns.OnMine("UNIT_AURA", scanSoon)

-- After a fight, or when the game hides or shows things for another reason.
local function AfterHiding()
	if ns.ChatLocked() then DoubtReplies() end
	if BuffsHidden() then return end
	Scan()
	local again = doubtful
	doubtful = {}
	for _, cast in ipairs(again) do Check(cast) end
end
local afterSoon = ns.Throttle(1, AfterHiding)
ns.On("PLAYER_REGEN_ENABLED", afterSoon)
ns.On("ADDON_RESTRICTION_STATE_CHANGED", afterSoon)

ns.On("PLAYER_ENTERING_WORLD", function()
	loadedAt = GetTime()
	doubtful = {}
	DoubtReplies()
	scanSoon()
end)

-- Revives ----------------------------------------------------------------------

local reviver -- who offers to bring you back

ns.On("RESURRECT_REQUEST", function(_, name) reviver = ns.CanonName(name) end)

ns.On("PLAYER_LOGIN", function()
	hooksecurefunc("AcceptResurrect", function()
		local said = reviver
		reviver = nil
		if not said or IsInInstance() or not (ns.db.settings.buffs or ns.db.settings.thanks) then return end
		local _, name, guid = UnitNamed(said)
		for i = 1, name and 0 or 40 do
			local near, nearGuid = ns.WhoIs("nameplate" .. i)
			if ns.SameName(said, near) then name, guid = near, nearGuid break end
		end
		Helped("u", name or said, guid, "Brought you back to life", GetTime())
	end)
end)
