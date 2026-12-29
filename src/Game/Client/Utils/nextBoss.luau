-- Which boss the run's way leads to, as this client works it out (RoundService.NextBoss is the server's word): by the
-- map and the run's mission (TMission.Bosses).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MatchController = require(script.Parent.Parent.Controllers.MatchController)
local MissionsController = require(script.Parent.Parent.Controllers.MissionsController)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local nextBoss = {}

-- What it was worked out from, so asking every frame costs three comparisons.
local seenNumber, seenMap, seenMission = -1, "", -1
local found: TData.TEnemy? = nil

-- nil on a map with no boss, or none whose model is in the place.
function nextBoss.Of(): TData.TEnemy?
	local state = MissionsController.State
	-- Before the server has said, the first one.
	local number = math.max(MatchController.BossWayNumber, 1)
	local mapName = MatchController.MapName
	if number == seenNumber and mapName == seenMap and state.Id == seenMission then return found end

	seenNumber, seenMap, seenMission = number, mapName, state.Id
	found = RoundCore.GetBoss(number, mapName, DataCore.Enemies.ById, EnemiesCore.HasModel, MissionsController.DataOf())
	return found
end

-- What the way's bar shows it leads to: the boss's own picture, or the pods' once a run past its last boss (DeepCore) has only
-- them to come.
function nextBoss.Icon(): string
	local coming = nextBoss.Of()
	if coming and coming.Boss then return coming.Boss.Icon end
	local isPast = DeepCore.IsPastBosses(MatchController.BossWayNumber) and DeepCore.IsOn(MatchController.MapName)
	return if isPast then EIcons.DropPod else EIcons.BossSigil
end

return nextBoss
