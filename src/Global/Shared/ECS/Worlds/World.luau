local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
require(ReplicatedStorage.GlobalShared.ECS.Tags) -- Required for the meta (Tags module side-effects)

local World = jecs.world()

-- The jabby debugger, for its Studio plugin only: once required its loop runs every frame on every client and the
-- server (0.27 ms a client frame, performance/18).
if RunService:IsStudio() then
	local jabby = require(ReplicatedStorage.Packages.jabby)
	jabby.register({
		applet = jabby.applets.world,
		name = "Default",
		configuration = {
			world = World,
		},
	})
end

-- Deleting a parent deletes its ChildOf children with it.
World:add(jecs.ChildOf, jecs.pair(jecs.OnDeleteTarget, jecs.Delete))

-- An entity's Cleanup callback runs as the component leaves it.
World:removed(Components.Cleanup, function(entity)
	local callback = World:get(entity, Components.Cleanup)
	if callback ~= nil then callback(entity) end
end)

return World
