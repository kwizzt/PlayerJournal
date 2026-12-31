-- The members of your own guild, as the game lists them. They stay in memory only: nobody
-- gets a profile for being in your guild.
local _, ns = ...
local Plain, isSecret = ns.Plain, ns.isSecret

local roster -- what was read last: { guild, members, online, at, by, has }

-- The name of your guild, or nil.
function ns.OwnGuild() return IsInGuild() and Plain((GetGuildInfo("player"))) or nil end

local function Hours(years, months, days, hours)
	if not (years or months or days or hours) then return nil end
	return (((years or 0) * 365 + (months or 0) * 30 + (days or 0)) * 24) + (hours or 0)
end

-- Each way of reading calls add(name, guid, member) for everyone, you too. A member is
-- { class, level, rank, order, zone, note, online, hours }: `order` is that of the rank,
-- and `hours` how long they have been offline, if known.

-- What the game's own guild window reads.
local function ReadClub(add)
	local club = C_Club.GetGuildClubId()
	if not club then return end
	if not C_Club.AreMembersReady(club) then return C_Club.FocusMembers(club) end -- asks for them
	local ids = C_Club.GetClubMembers(club)
	if isSecret(ids) then return end
	local presence = Enum.ClubMemberPresence
	for _, memberId in ipairs(ids) do
		local m = C_Club.GetMemberInfo(club, memberId)
		if m then
			add(m.name, m.guid, {
				class = m.classID and C_CreatureInfo.GetClassInfo(m.classID).classFile, level = m.level,
				rank = m.guildRank, order = m.guildRankOrder, zone = m.zone, note = m.memberNote,
				online = m.presence ~= presence.Offline and m.presence ~= presence.Unknown,
				hours = Hours(m.lastOnlineYear, m.lastOnlineMonth, m.lastOnlineDay, m.lastOnlineHour),
			})
		end
	end
end

-- The older list. The game's documentation leaves it out, but other guild addons use it.
local function ReadList(add)
	for i = 1, GetNumGuildMembers() do
		local name, rank, order, level, _, zone, note, _, online, _, class, _, _, _, _, _, guid = GetGuildRosterInfo(i)
		add(name, guid, {
			class = class, level = level, rank = rank, order = order, zone = zone, note = note,
			online = online, hours = Hours(GetGuildRosterLastOnline(i)),
		})
	end
end

local function Read(way, by, guild)
	local new = { guild = guild, members = {}, online = 0, at = time(), by = by, has = {} }
	way(function(name, guid, m)
		name, guid = ns.CanonName(name), Plain(guid)
		if not name or ns.IsMine(name, guid) then return end
		m.name, m.zone, m.note = name, Plain(m.zone), Plain(m.note)
		m.id = ns.FindPlayer(name, guid)
		if m.id then
			new.has[m.id] = true
			ns.Update(m.id, { guildKnown = true, guild = guild, level = m.level, class = m.class })
		end
		if m.online then new.online = new.online + 1 end
		new.members[#new.members + 1] = m
	end)
	return #new.members > 0 and new or nil
end

-- Your guild's members, or nil while the game has not told them. `fresh` reads them
-- again. Where the game hides them, such as in a dungeon, you get those read before.
function ns.Roster(fresh)
	local guild = ns.OwnGuild()
	if not guild then return nil end
	if roster and roster.guild ~= guild then roster = nil end
	if (fresh or not roster) and not ns.ChatLocked() then
		roster = Read(ReadClub, "the guild window's list", guild) or Read(ReadList, "the older list", guild) or roster
	end
	return roster
end

-- Asks the game to bring its list up to date. GUILD_ROSTER_UPDATE follows.
function ns.RequestRoster()
	if IsInGuild() then C_GuildInfo.GuildRoster() end
end

-- Whether someone with a profile is in your guild.
function ns.IsGuildmate(id)
	local known = ns.Roster()
	if known and known.has[id] then return true end
	known = ns.Roster(true) -- may have joined since
	return known ~= nil and known.has[id] == true
end
