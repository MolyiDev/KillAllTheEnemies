-- Who in this run is in one of their first (NewcomerCore), and whether its free revive is still to come. By UserId, for as
-- long as the run lasts: whoever leaves and comes back is in the same one. MatchService begins and
-- clears it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local NewcomerCore = require(ReplicatedStorage.Shared.Core.NewcomerCore)

local newcomers = {}

-- Whether each player of the run is one, and whether the run has had its free revive.
local isNew: { [number]: boolean } = {}
local isChanceSpent = false

-- The run begins for `player`, whose save is open. One who came into a run already on is helped in it, and it is not
-- counted as one of theirs.
function newcomers.Begin(player: Player, isLate: boolean)
	local userId = player.UserId
	if isNew[userId] ~= nil then return end
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local begun = NewcomerCore.Begun(profile)
	isNew[userId] = begun < NewcomerCore.RUNS
	if isLate then return end
	DatabaseService.Update(player, function(draft)
		local count = math.min(begun + 1, NewcomerCore.RUNS)
		if draft.EarlyRuns == count then return false end
		draft.EarlyRuns = count
		return true
	end)
end

function newcomers.Is(player: Player): boolean
	return isNew[player.UserId] == true
end

-- Whether everybody here is one: a wave is only made smaller for who all need it.
function newcomers.AreAll(): boolean
	local players = Players:GetPlayers()
	for _, player in players do
		if not newcomers.Is(player) then return false end
	end
	return #players > 0
end

-- Whether nobody left standing is not the end: the run's free revive is still to come, and somebody in it is one of these. A
-- boss leaves the body that makes it so alone: its finish would hold them down for as long as it plays, with a revive for
-- sale on the screen.
function newcomers.HasChance(): boolean
	if isChanceSpent or CharacterService.CountAlive() > 0 then return false end
	for _, player in Players:GetPlayers() do
		if newcomers.Is(player) and not CharacterService.IsGone(player) then return true end
	end
	return false
end

-- The free revive, taken now: once a run, whoever is in it.
function newcomers.TakeChance(): boolean
	local hasChance = newcomers.HasChance()
	isChanceSpent = isChanceSpent or hasChance
	return hasChance
end

-- The `newcomer` command: `player` as one from now on, the free revive to come again, or not.
function newcomers.Set(player: Player, isOn: boolean)
	isNew[player.UserId] = isOn
	isChanceSpent = false
end

function newcomers.Clear()
	table.clear(isNew)
	isChanceSpent = false
end

return newcomers
