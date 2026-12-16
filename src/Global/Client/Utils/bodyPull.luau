-- What admin abuse does to the local body's own moves (AbuseController sets it): its weight and its walk, each times
-- this. In a match TimeController, the one writer of those, lays them on; the lobby has no such writer, so
-- AbuseController writes them there itself.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Signal = require(ReplicatedStorage.Packages.Signal)

local bodyPull = {}

bodyPull.Gravity = 1
bodyPull.Walk = 1
-- The place's gravity, read before anything changes it.
bodyPull.OwnGravity = Workspace.Gravity
bodyPull.OnGravity = Signal.new()
bodyPull.OnWalk = Signal.new()

function bodyPull.SetGravity(share: number)
	if bodyPull.Gravity == share then return end
	bodyPull.Gravity = share
	bodyPull.OnGravity:Fire()
end

function bodyPull.SetWalk(share: number)
	if bodyPull.Walk == share then return end
	bodyPull.Walk = share
	bodyPull.OnWalk:Fire()
end

return bodyPull
