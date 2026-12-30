-- Shared runs: a dungeon, raid, battleground, arena match, scenario or group you were
-- in with others. `players` are those on your side, `foes` those against you.
local _, ns = ...

ns.RUN_KIND = {
	dungeon = "Dungeon", raid = "Raid", bg = "Battleground", arena = "Arena",
	scenario = "Scenario", group = "Group",
}

function ns.IsPvPRun(run) return run.kind == "bg" or run.kind == "arena" end

-- How many others were there.
function ns.RunSize(run) return #run.players + #run.foes end

-- What you are doing now does not count as something from before.
local function IsNow(runId) return runId == ns.groupRun or runId == ns.instanceRun end

local function Contains(list, id)
	for i = 1, #list do
		if list[i] == id then return true end
	end
	return false
end

-- Recording ------------------------------------------------------------------

local sets = {} -- run id -> { [player id] = true }, for the runs of this session

local function SetOf(runId)
	local set = sets[runId]
	if not set then
		set = {}
		local run = ns.db.runs[runId]
		for _, id in ipairs(run.players) do set[id] = true end
		for _, id in ipairs(run.foes) do set[id] = true end
		sets[runId] = set
	end
	return set
end

function ns.NewRun(kind, name, inst, diff)
	local db = ns.db
	local id = db.nextRun
	db.nextRun = id + 1
	db.runs[id] = {
		kind = kind, name = name, inst = inst, diff = diff, char = ns.charId, place = ns.placeId,
		start = time(), stop = time(), players = {}, foes = {}, bosses = {},
	}
	return id
end

-- After a run was changed by an import.
function ns.ForgetRunSets() sets = {} end

function ns.AddToRun(runId, id, isFoe)
	local run, set = ns.db.runs[runId], SetOf(runId)
	run.stop = time()
	if not isFoe then ns.CountMeeting(id) end
	if set[id] then return end
	set[id] = true
	local list = isFoe and run.foes or run.players
	list[#list + 1] = id
	ns.CountRun(id, run)
end

-- Whether someone is in the run you are in now.
function ns.InCurrentRun(id)
	return ns.runId ~= nil and SetOf(ns.runId)[id] == true
end

-- `runId` may be nil, when you are in no such run.
function ns.OnMySide(runId, id)
	return runId ~= nil and Contains(ns.db.runs[runId].players, id)
end

local function Remove(list, id)
	for i = #list, 1, -1 do
		if list[i] == id then table.remove(list, i) end
	end
end

function ns.RemoveFromRuns(id)
	for _, run in pairs(ns.db.runs) do
		Remove(run.players, id)
		Remove(run.foes, id)
	end
	for _, set in pairs(sets) do set[id] = nil end
end

-- Looking up -----------------------------------------------------------------

-- Runs with company, newest first. `kinds` is a set of run kinds, or nil for all.
function ns.ListRuns(kinds)
	local runs, out = ns.db.runs, {}
	for id, run in pairs(runs) do
		if ns.RunSize(run) > 0 and (not kinds or kinds[run.kind]) then out[#out + 1] = id end
	end
	table.sort(out, function(a, b)
		if runs[a].start ~= runs[b].start then return runs[a].start > runs[b].start end
		return a > b
	end)
	return out
end

-- Runs shared with a player, newest first: { id, run, foe }.
function ns.RunsWith(id)
	local out = {}
	for runId, run in pairs(ns.db.runs) do
		if Contains(run.players, id) then
			out[#out + 1] = { id = runId, run = run, foe = false }
		elseif Contains(run.foes, id) then
			out[#out + 1] = { id = runId, run = run, foe = true }
		end
	end
	table.sort(out, function(a, b) return a.run.start > b.run.start end)
	return out
end

-- The latest run with each player of `set`, leaving out what you are doing now.
-- A group and the dungeon it went to are one evening, so the dungeon is named.
function ns.LastRuns(set)
	local best, group = {}, {}
	local function Note(into, list, run, foe)
		for i = 1, #list do
			local id = list[i]
			if set[id] and (not into[id] or run.stop > into[id].run.stop) then
				into[id] = { run = run, foe = foe }
			end
		end
	end
	for runId, run in pairs(ns.db.runs) do
		if not IsNow(runId) then
			local into = run.kind == "group" and group or best
			Note(into, run.players, run, false)
			Note(into, run.foes, run, true)
		end
	end
	for id, r in pairs(group) do
		if not best[id] or best[id].run.stop < r.run.start - 60 then best[id] = r end
	end
	return best
end

local RUN_WORDS = {
	{ "dungeon", "dungeon" }, { "raid", "raid" }, { "bg", "battleground" },
	{ "arena", "arena match", "arena matches" }, { "group", "group" },
}

-- "2 dungeons, 1 group" from times per kind of run, or nil.
function ns.RunsText(times)
	local out = {}
	for _, word in ipairs(RUN_WORDS) do
		local n = times[word[1]]
		if n then out[#out + 1] = ns.Count(n, word[2], word[3]) end
	end
	return #out > 0 and table.concat(out, ", ") or nil
end

-- "3 dungeons, 1 group" or nil for the runs on the same side, and the same for those
-- against each other. `before` leaves out what you are doing now.
function ns.Together(id, before)
	local with, against = {}, {}
	for _, r in ipairs(ns.RunsWith(id)) do
		if not (before and IsNow(r.id)) then
			local times, kind = r.foe and against or with, r.run.kind
			times[kind] = (times[kind] or 0) + 1
		end
	end
	return ns.RunsText(with), ns.RunsText(against)
end

-- When you were together with each player, oldest first: { [id] = { time, ... } }.
-- A group and the runs it did count once. `only` limits it to one player, `char`
-- to one of your characters.
function ns.TogetherTimes(only, char)
	local solid, groups, out = {}, {}, {}
	for _, run in pairs(ns.db.runs) do
		if not char or run.char == char then
			local into = run.kind == "group" and groups or solid
			for _, id in ipairs(run.players) do
				if not only or id == only then
					into[id] = into[id] or {}
					table.insert(into[id], run)
				end
			end
		end
	end
	for id, runs in pairs(solid) do
		out[id] = {}
		for i, run in ipairs(runs) do out[id][i] = run.start end
	end
	for id, list in pairs(groups) do
		out[id] = out[id] or {}
		for _, group in ipairs(list) do
			local apart = true
			for _, run in ipairs(solid[id] or {}) do
				if run.start <= group.stop and run.stop >= group.start then apart = false break end
			end
			if apart then table.insert(out[id], group.start) end
		end
	end
	for _, times in pairs(out) do table.sort(times) end
	return out
end

-- How often you were with each player and how often against them, for pages with many.
function ns.AllTimes()
	local with, against = {}, {}
	for id, times in pairs(ns.TogetherTimes()) do with[id] = #times end
	for _, run in pairs(ns.db.runs) do
		for _, id in ipairs(run.foes) do against[id] = (against[id] or 0) + 1 end
	end
	return with, against
end

function ns.TimesTogether(id)
	local times = ns.TogetherTimes(id)[id]
	return times and #times or 0
end
