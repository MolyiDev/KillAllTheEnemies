local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local standIns = require(ReplicatedStorage.GlobalShared.Utils.standIns)
local jecs = require(ReplicatedStorage.Packages.jecs)

local PlayerEntityQuery = World:query(Components.Player):cached()

-- A stand-in (standIns) answers with the body of the player it counts for.
return function(player: Player): jecs.Entity<any>?
	player = standIns.Of[player] or player
	for entity, p in PlayerEntityQuery do
		if p == player then
			for characterEntity in World:query(jecs.pair(jecs.ChildOf, entity), Tags.Character) do
				return characterEntity
			end
		end
	end

	return nil
end
