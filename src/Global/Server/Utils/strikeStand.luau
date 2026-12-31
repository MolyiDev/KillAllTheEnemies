-- Where a player's blow that lands now is struck from: their feet, the flat way they face (`way` kept when they face
-- straight up or down) and their head. Their body is moved on by its own walk first: a press reaches the server as late as
-- the steps round it do, but the body then trails by the engine's smoothing of parts others move, 0.14 s, the same at no
-- ping and at 400 ms (measured 2026-12-30: 3.1 studs at a walk of 22). Never further than MOST, nor through a wall.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local MeleeCore = require(ReplicatedStorage.GlobalShared.Core.MeleeCore)
local isRealPoint = require(ReplicatedStorage.GlobalShared.Utils.isRealPoint)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local TRAILS_SECONDS = 0.14
local MOST = 6
-- Kept this far off a wall in the way.
local WALL_PAD = 1

local function walkedOn(root: BasePart): CFrame
	local frame = root.CFrame
	local velocity = root.AssemblyLinearVelocity
	if not isRealPoint(velocity) then return frame end
	local walked = Vector3.new(velocity.X, 0, velocity.Z) * TRAILS_SECONDS
	local distance = math.min(walked.Magnitude, MOST)
	if distance < 0.1 then return frame end
	local way = walked.Unit
	local wall, clear = sightCast(frame.Position, way * (distance + WALL_PAD))
	if wall then distance = math.clamp(clear - WALL_PAD, 0, distance) end
	return frame + way * distance
end

local function strikeStand(root: BasePart, way: Vector3): (Vector3, Vector3, Vector3)
	local frame = walkedOn(root)
	local feet, faced = MeleeCore.Stand(frame, way)
	return feet, faced, frame.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
end

return strikeStand
