-- Records what each player has met for the lobby's index (TProfile.Index): a type is discovered for everybody in the
-- match the first time the squad kills one, and each player's own kills of it are counted. The run's events go in
-- TProfile.Events: one is met by everybody in the run each time it comes (EventsService.OnEventMet), and completed by
-- each it pays as it ends (OnEventCompleted). The relics go in TProfile.Relics: one is found by a player each time a run
-- gives them a copy (RelicsService.OnFound). The passives go in TProfile.Passives: one is found each time a run gives a
-- player a card of it (UpgradesService.OnFound). A kill comes dozens of times a second and a profile write clones the
-- whole profile, so the counts gather in memory and are written every FLUSH_SECONDS, and once more as the player leaves.
-- **The tutorial's kills count too, written only once it is behind the player** (isHeld).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EnemiesService = require(script.Parent.EnemiesService)
local EventsService = require(script.Parent.EventsService)
local RelicsService = require(script.Parent.RelicsService)
local UpgradesService = require(script.Parent.UpgradesService)
local unsavedRun = require(script.Parent.Parent.Utils.unsavedRun)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local IndexCore = require(ReplicatedStorage.GlobalShared.Core.IndexCore)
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
-- Per player: upgrade data Name -> cards taken not written yet.
local pendingPassives: { [Player]: { [string]: number } } = {}
-- Every table of counts waiting for its flush, each by player.
local allPending: { { [Player]: any } } = { pending, pendingEvents, pendingRelics, pendingPassives }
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

-- Discovers `name` for everybody in the match who has not met it.
local function discover(name: string)
	for _, player in Players:GetPlayers() do
		if not isKnown(player, name) then add(player, name, 0) end
	end
end

-- Adds each name's `times` to its entry's Found in `entries` (a profile's Relics or Passives), a new one IsNew.
local function addFound(entries: { [string]: { Found: number, IsNew: boolean? } }, counts: { [string]: number })
	for name, times in counts do
		local entry = entries[name]
		if entry then
			entry.Found += times
		else
			entries[name] = { Found = times, IsNew = true }
		end
	end
end

-- Whether `player`'s counts wait: in the tutorial, until they finish it or walk out of it (TutorialService's markDone).
-- A save with an index is no new player's (hasPlayed): written half way, it would keep whoever drops out from ever
-- being sent back. Their counts go as they leave, since they play it again.
local function isHeld(player: Player): boolean
	if not unsavedRun.IsOn then return false end
	local profile = DatabaseService.Get(player)
	return not profile or profile.Tutorial.Step == 0
end

-- Kept when the profile is not open, so it goes in with the next flush.
local function flush(player: Player)
	local counts, met, found = pending[player], pendingEvents[player], pendingRelics[player]
	local taken = pendingPassives[player]
	if not counts and not met and not found and not taken then return end
	if isHeld(player) then return end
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
			addFound(relics, found)
			profile.Relics = relics
		end
		if taken then
			local passives = profile.Passives or {}
			addFound(passives, taken)
			profile.Passives = passives
		end
		return true
	end, { "Index", "Events", "Relics", "Passives" })

	if not isWritten then return end
	for _, byPlayer in allPending do
		byPlayer[player] = nil
	end
end

IndexService.OnPlayerDisconnected = function(player: Player)
	flush(player)
	for _, byPlayer in allPending do
		byPlayer[player] = nil
	end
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
	-- By its own name, another version of a boss too: each has its card.
	local name = enemyData.Name
	if killer then add(killer, name, 1) end
	discover(name)
	local tutorialBoss = IndexCore.TutorialBossOf(enemyData)
	if tutorialBoss then discover(tutorialBoss.Name) end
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
	if unsavedRun.IsOn then return end
	local counts = eventCounts(player, eventId)
	if counts then
		counts.Met += 1
	end
end)

EventsService.OnEventCompleted:Connect(function(player: Player, eventId: number)
	if unsavedRun.IsOn then return end
	local counts = eventCounts(player, eventId)
	if counts then
		counts.Completed += 1
	end
end)

RelicsService.OnFound:Connect(function(player: Player, relicId: number)
	if unsavedRun.IsOn then return end
	local relic = DataCore.Relics.ById[relicId]
	if not relic then return end
	local byName = pendingRelics[player]
	if not byName then
		byName = {}
		pendingRelics[player] = byName
	end
	byName[relic.Name] = (byName[relic.Name] or 0) + 1
end)

UpgradesService.OnFound:Connect(function(player: Player, upgradeId: number)
	if unsavedRun.IsOn then return end
	local upgrade = DataCore.Upgrades.ById[upgradeId]
	if not upgrade then return end
	local byName = pendingPassives[player]
	if not byName then
		byName = {}
		pendingPassives[player] = byName
	end
	byName[upgrade.Name] = (byName[upgrade.Name] or 0) + 1
end)

return Ignis.Register(IndexService)
