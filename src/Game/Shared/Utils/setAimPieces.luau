-- What a gun hits of an enemy body now: `pieces`, or its data's own with nil (a move that lays its body down, or lifts it,
-- moves them). Both sides aim by them, so a kind sets them on the server and on every client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local TData = require(ReplicatedStorage.Types.TData)

return function(entity: any, pieces: { TData.TEnemyAimPiece }?)
	local data = EnemyWorld:get(entity, Components.Data)
	local now = pieces or (if data then data.AimPieces else nil)
	if now then EnemyWorld:set(entity, Components.AimPieces, now) end
end
