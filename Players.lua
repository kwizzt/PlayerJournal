-- Reading players: from a unit in sight, or from what the game remembers of a character.
local _, ns = ...
local Plain, isSecret = ns.Plain, ns.isSecret

local MET_AGAIN = 30 * 60 -- a new "crossed paths" entry at most this often per player
local INFO_AGE = 60       -- how often a chatting player's details are re-read

-- Units ----------------------------------------------------------------------

function ns.IsPlayerUnit(unit)
	return Plain(UnitExists(unit)) and Plain(UnitIsPlayer(unit))
end

local GENDER = { [2] = "male", [3] = "female" } -- the game says 1 when it does not know

local function GenderOf(sex) return GENDER[Plain(sex) or 1] end

local function UnitDetails(unit)
	local class = Plain((select(2, UnitClass(unit))))
	local race, raceKey = UnitRace(unit)
	local faction = Plain((UnitFactionGroup(unit)))
	if faction ~= "Alliance" and faction ~= "Horde" then faction = nil end
	local guild = GetGuildInfo(unit)
	return {
		class = class, race = Plain(race), raceKey = Plain(raceKey), faction = faction,
		gender = GenderOf(UnitSex(unit)),
		guild = Plain(guild),
		-- A missing guild only means "none" when the unit is close enough to read.
		guildKnown = not isSecret(guild) and (guild ~= nil or Plain(UnitIsVisible(unit)) or false),
		level = Plain(UnitLevel(unit)),
	}
end

-- The name and character id of a player, or nothing for anyone else.
function ns.WhoIs(unit)
	if not ns.IsPlayerUnit(unit) then return end
	return ns.CanonName(UnitName(unit)) or ns.CanonName(UnitNameUnmodified(unit)), Plain(UnitGUID(unit))
end

-- Group members have a unit wherever they are.
local function IsFar(unit) return Plain(UnitIsVisible(unit)) == false end

-- `why` nil means: only if this player already has a profile.
function ns.Snapshot(unit, why)
	local name, guid = ns.WhoIs(unit)
	local id = ns.GetPlayer(name, guid, why)
	if id then ns.Touch(id, UnitDetails(unit), IsFar(unit)) end
	return id
end

-- Characters by id -----------------------------------------------------------

-- The game names a race where it does not name the faction.
local RACE_FACTION = {
	Human = "Alliance", Dwarf = "Alliance", NightElf = "Alliance", Gnome = "Alliance", Draenei = "Alliance",
	Orc = "Horde", Scourge = "Horde", Tauren = "Horde", Troll = "Horde", BloodElf = "Horde",
}

-- What the game remembers about a character by id. Nothing for a while after
-- first hearing from someone far away.
local function DetailsByGUID(id, guid)
	local _, class, race, raceKey, sex, _, _, level = GetPlayerInfoByGUID(guid)
	class, raceKey = Plain(class), Plain(raceKey)
	if not class then return nil end
	local p = ns.db.players[id]
	return {
		class = class, race = Plain(race), raceKey = raceKey, gender = GenderOf(sex), level = Plain(level),
		faction = not p.faction and raceKey and RACE_FACTION[raceKey] or nil,
	}
end

local triedAt = {} -- player id -> when FillIn last asked

-- Tries again for a profile that lacks something, such as one from before gender was saved.
-- `now`: also if it was just tried.
function ns.FillIn(id, now)
	local p = ns.db.players[id]
	if not p or not p.guid or p.class and p.faction and p.gender then return end
	if not now and triedAt[id] and GetTime() - triedAt[id] < 30 then return end
	triedAt[id] = GetTime()
	local info = DetailsByGUID(id, p.guid)
	if not info then return end
	if p.level then info.level = nil end -- may be older than the one you saw
	ns.Update(id, info)
end

local infoAt = {}  -- player id -> when their details were last read
local waiting = {} -- player id -> whether a second try is on its way

-- Updates a player seen by id alone, from whatever the game still knows of them.
-- `anywhere`: they may be far away, as with a whisper, unless the game shows them to you.
function ns.RefreshPlayer(id, guid, anywhere)
	local now = GetTime()
	local unit = guid and Plain(UnitTokenFromGUID(guid))
	local far = anywhere and (not unit or IsFar(unit))
	if infoAt[id] and now - infoAt[id] < INFO_AGE then
		ns.Touch(id, nil, far)
		return
	end
	local info
	if unit then
		info = UnitDetails(unit)
	elseif guid then
		info = DetailsByGUID(id, guid)
		-- The answer often arrives a moment after the first message.
		if not info and not waiting[id] then
			waiting[id] = true
			C_Timer.After(3, function()
				waiting[id] = nil
				ns.FillIn(id, true)
			end)
		end
	end
	if info then infoAt[id] = now end
	ns.Touch(id, info, far)
end

-- Open world meetings --------------------------------------------------------

-- Enemy players near you: character id -> level, until you log out. A stranger who
-- kills someone may be out of sight by the time the death can be read.
local levelSeen, levelsSeen = {}, 0

local function NoteLevel(unit)
	if Plain(UnitFactionGroup(unit)) == UnitFactionGroup("player") and not Plain(UnitIsEnemy("player", unit)) then return end
	local guid, level = Plain(UnitGUID(unit)), Plain(UnitLevel(unit))
	if not guid or not level or level == 0 then return end
	if not levelSeen[guid] then
		if levelsSeen >= 500 then levelSeen, levelsSeen = {}, 0 end
		levelsSeen = levelsSeen + 1
	end
	levelSeen[guid] = level
end

-- The level of someone you may not have a profile of, or -1 for "??".
function ns.LevelSeen(guid) return levelSeen[guid] end

-- `setting` is the option that decides whether strangers get a profile.
local function Meet(unit, why, setting)
	if not ns.IsPlayerUnit(unit) then return end
	NoteLevel(unit)
	local id = ns.Snapshot(unit, ns.db.settings[setting] and why or nil)
	if not id or IsInInstance() or ns.InCurrentRun(id) then return end
	ns.CountMeeting(id)
	local p = ns.db.players[id]
	local now = time()
	if now - (p.metAt or 0) >= MET_AGAIN then
		p.metAt = now
		p.met = (p.met or 0) + 1
		ns.Log("x", id, "")
	end
end

ns.On("PLAYER_TARGET_CHANGED", function() Meet("target", "target", "targets") end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() Meet("mouseover", "nearby", "nearby") end)
ns.On("NAME_PLATE_UNIT_ADDED", function(_, unit) Meet(unit, "nearby", "nearby") end)
