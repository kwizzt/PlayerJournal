-- What other addons can use. README.md describes it. Fields and functions may be
-- added here, but the ones that exist keep their meaning.
local _, ns = ...

-- A copy, so that nobody else changes what is saved.
local function Describe(id, p, together)
	return {
		id = id, name = p.name, guid = p.guid,
		class = p.class, race = p.race, raceKey = p.raceKey, gender = p.gender,
		faction = p.faction, guild = p.guild, level = p.level,
		tag = (ns.TagOf(id)), favorite = p.fav == true, ganker = p.ganker == true, labels = ns.LabelsOf(id),
		timesMet = (p.met or 0) + together, firstMet = p.first, lastSeen = p.last,
	}
end

PlayerJournalAPI = {
	VERSION = 1,

	-- Everyone in the journal, in no particular order.
	GetPeople = function()
		local together, out = ns.TogetherTimes(), {}
		for id, p in pairs(ns.db.players) do
			out[#out + 1] = Describe(id, p, together[id] and #together[id] or 0)
		end
		return out
	end,

	-- One person, or nil once their profile is deleted. Asks the game for what is missing.
	GetPerson = function(id)
		local p = ns.db.players[id]
		if not p then return nil end
		ns.FillIn(id)
		return Describe(id, p, ns.TimesTogether(id))
	end,

	OpenPerson = function(id)
		if ns.db.players[id] then ns.OpenPerson(id) end
	end,

	OpenPeople = function() ns.OpenPeople(nil) end,

	AddTab = ns.AddTab,
}
