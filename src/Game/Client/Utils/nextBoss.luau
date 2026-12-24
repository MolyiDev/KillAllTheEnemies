-- Which boss the run's way leads to, as this client works it out (RoundService.NextBoss is the server's word): by the
-- map, the run's mission (TMission.Bosses) and whether one the mission has once has fallen, which is what its being done
-- says (TMission.BossesOnce).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MatchController = require(script.Parent.Parent.Controllers.MatchController)
local MissionsController = require(script.Parent.Parent.Controllers.MissionsController)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local TData = require(ReplicatedStorage.Types.TData)

local nextBoss = {}

local function hasFallen(): boolean
	return MissionsController.State.IsDone
end

-- What it was worked out from, so asking every frame costs four comparisons.
local seenNumber, seenMap, seenMission, seenDone = -1, "", -1, false
local found: TData.TEnemy? = nil

-- nil on a map with no boss, or none whose model is in the place.
function nextBoss.Of(): TData.TEnemy?
	local state = MissionsController.State
	-- Before the server has said, the first one.
	local number = math.max(MatchController.BossWayNumber, 1)
	local mapName = MatchController.MapName
	if number == seenNumber and mapName == seenMap and state.Id == seenMission and state.IsDone == seenDone then
		return found
	end

	seenNumber, seenMap, seenMission, seenDone = number, mapName, state.Id, state.IsDone
	found = RoundCore.GetBoss(
		number,
		mapName,
		DataCore.Enemies.ById,
		EnemiesCore.HasModel,
		MissionsController.DataOf(),
		hasFallen
	)
	return found
end

return nextBoss
