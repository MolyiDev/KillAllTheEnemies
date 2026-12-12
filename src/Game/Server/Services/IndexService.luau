-- Records what each player has met for the lobby's index (TProfile.Index): a type is discovered for everybody in the
-- match the first time the squad kills one, and each player's own kills of it are counted. The run's events go in
-- TProfile.Events: one is met by everybody in the run each time it comes (EventsService.OnEventMet), and completed by
-- each it pays as it ends (OnEventCompleted). The relics go in TProfile.Relics: one is found by a player each time a run
-- gives them a copy (RelicsService.OnFound). A kill comes dozens of times a second and a profile write clones the
-- whole profile, so the counts gather in memory and are written every FLUSH_SECONDS, and once more as the player leaves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EnemiesService = require(script.Parent.EnemiesService)
local EventsService = require(script.Parent.EventsService)
local RelicsService = require(script.Parent.RelicsService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local FLUSH_SECONDS = 3

local IndexService = {}

-- Per player: enemy data Name -> kills not written yet. A 0 is a discovery with no kill of their own.
local pending: { [Player]: { [string]: number } } = {}
-- Per player: the types already in their index or on its way there, remembered once seen. A type known stays known, and
-- every kill asks this for every player in the match.
local known: { [Player]: { [string]: true } } = {}
-- Per player: event data Name -> times met and times completed not written yet.
local pendingEvents: { [Player]: { [string]: { Met: number, Completed: number } } } = {}
-- Per player: relic data Name -> times found not written yet.
local pendingRelics: { [Player]: { [string]: number } } = {}
-- Every table of counts waiting for its flush, each by player.
local allPending: { { [Player]: any } } = { pending, pendingEvents, pendingRelics }
local nextFlushAt = 0

local function add(player: Player, name: string, kills: number)
	local counts = pending[player]
	if not counts then
		counts = {}
		pending[player] = counts
	end
	counts[name] = (counts[name] or 0) + kills
end

-- Whether `player` already has `name` in their index or on its way there: a squad kill of a type they know adds
-- nothing, so it writes nothing.
local function isKnown(player: Player, name: string): boolean
	local names = known[player]
	if names and names[name] then return true end
	local counts = pending[player]
	local profile = DatabaseService.Get(player)
	local index = if profile then profile.Index else nil
	if not (counts and counts[name]) and not (index and index[name]) then return false end
	if not names then
		names = {}
		known[player] = names
	end
	names[name] = true
	return true
end

-- Kept when the profile is not open, so it goes in with the next flush.
local function flush(player: Player)
	local counts, met, found = pending[player], pendingEvents[player], pendingRelics[player]
	if not counts and not met and not found then return end
	local isWritten = DatabaseService.Update(player, function(profile)
		if counts then
			local index = profile.Index or {}
			for name, kills in counts do
				local entry = index[name]
				if entry then
					entry.Kills += kills
				else
					index[name] = { Kills = kills, IsNew = true }
				end
			end
			profile.Index = index
		end
		if met then
			local events = profile.Events or {}
			for name, times in met do
				local entry = events[name]
				local completed = if times.Completed > 0 then times.Completed else nil
				if entry then
					entry.Met += times.Met
					if completed then entry.Completed = (entry.Completed or 0) + completed end
				else
					events[name] = { Met = times.Met, Completed = completed, IsNew = true }
				end
			end
			profile.Events = events
		end
		if found then
			local relics = profile.Relics or {}
			for name, times in found do
				local entry = relics[name]
				if entry then
					entry.Found += times
				else
					relics[name] = { Found = times, IsNew = true }
				end
			end
			profile.Relics = relics
		end
		return true
	end)

	if not isWritten then return end
	pending[player] = nil
	pendingEvents[player] = nil
	pendingRelics[player] = nil
end

IndexService.OnPlayerDisconnected = function(player: Player)
	flush(player)
	pending[player] = nil
	pendingEvents[player] = nil
	pendingRelics[player] = nil
	known[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

local function isAnyPending(): boolean
	for _, byPlayer in allPending do
		if next(byPlayer) ~= nil then return true end
	end
	return false
end

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now < nextFlushAt or not isAnyPending() then return end
	nextFlushAt = now + FLUSH_SECONDS
	-- A flush writes all of a player's counts at once, written or not: once a player a tick.
	local flushed: { [Player]: true } = {}
	for _, byPlayer in allPending do
		for player in byPlayer do
			if flushed[player] then continue end
			flushed[player] = true
			flush(player)
		end
	end
end)

EnemiesService.OnEnemyDied:Connect(function(_, enemyData: TData.TEnemy, killer: Player?)
	local name = enemyData.Name
	if killer then add(killer, name, 1) end
	for _, player in Players:GetPlayers() do
		if player ~= killer and not isKnown(player, name) then add(player, name, 0) end
	end
end)

-- The counts of `eventId` still to be written for `player`, made on first use.
local function eventCounts(player: Player, eventId: number): { Met: number, Completed: number }?
	local event = DataCore.Events.ById[eventId]
	if not event then return nil end
	local byName = pendingEvents[player]
	if not byName then
		byName = {}
		pendingEvents[player] = byName
	end
	local counts = byName[event.Name]
	if not counts then
		counts = { Met = 0, Completed = 0 }
		byName[event.Name] = counts
	end
	return counts
end

EventsService.OnEventMet:Connect(function(player: Player, eventId: number)
	local counts = eventCounts(player, eventId)
	if counts then
		counts.Met += 1
	end
end)

EventsService.OnEventCompleted:Connect(function(player: Player, eventId: number)
	local counts = eventCounts(player, eventId)
	if counts then
		counts.Completed += 1
	end
end)

RelicsService.OnFound:Connect(function(player: Player, relicId: number)
	local relic = DataCore.Relics.ById[relicId]
	if not relic then return end
	local byName = pendingRelics[player]
	if not byName then
		byName = {}
		pendingRelics[player] = byName
	end
	byName[relic.Name] = (byName[relic.Name] or 0) + 1
end)

return Ignis.Register(IndexService)
