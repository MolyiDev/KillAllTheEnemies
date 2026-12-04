-- The Poison Flask as both sides keep it (PlanWeapons.md, the tier 3 Epic): thrown from the hand on its lob
-- (TGun.Lob, GunsCore.Lob), it breaks on the first thing it meets, splashes what is round it and leaves a puddle on the
-- floor under it (TGun.Puddle) that melts whatever stands in it. The server deals on these numbers
-- (WeaponService/Spells/Flask, RangeService), the clients draw them (FlaskController, flaskFx) and the balance tools
-- score them (tools/lune/crowd.luau), so a change here moves all three. No engine object at load: the headless tools
-- read it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)

local FlaskCore = {}

FlaskCore.Tune = table.freeze({
	-- The flask leaves the hand this long after the throw is asked (flaskMotion's release key): its flight starts
	-- then on every side, from the head the server shoots from.
	RELEASE = 0.15,
	-- Every puddle deals on one beat, this many seconds apart, so a body standing in two takes one.
	TICK = 0.25,
	-- The floor under a break is looked for from this far over it down to this far under; off a wall, from this far
	-- back out of it. A surface this upright is no floor.
	FLOOR_LOOK_UP = 1.5,
	FLOOR_SEARCH = 24,
	WALL_STEP_OUT = 0.6,
	FLOOR_NORMAL_Y = 0.6,
	-- A body whose feet are this far above or below a puddle is on another floor: it does not stand in it, and its
	-- break does not splash it.
	RISE = 3,
})

local Tune = FlaskCore.Tune
local UP = Vector3.yAxis

-- A downward cast for the floor: what it meets and how far, as sightCast answers.
export type TFloorCast = (origin: Vector3, direction: Vector3) -> (RaycastResult?, number)

-- Where flask `path` (GunsCore.Lob) breaks: the floor its puddle lies on and that floor's up, or nil over nothing (a
-- throw into the sky, a break over a drop). On a floor it is where it landed; on a body or a wall, the floor under it.
function FlaskCore.Floor(path: GunsCore.TLobPath, cast: TFloorCast): (Vector3?, Vector3?)
	local surface = path.Surface
	if surface and surface.Normal.Y >= Tune.FLOOR_NORMAL_Y then return path.At, surface.Normal end

	local out = if surface then surface.Normal * Tune.WALL_STEP_OUT else Vector3.zero
	local floor = cast(path.At + out + UP * Tune.FLOOR_LOOK_UP, -UP * (Tune.FLOOR_LOOK_UP + Tune.FLOOR_SEARCH))
	if not floor or floor.Normal.Y < Tune.FLOOR_NORMAL_Y then return nil, nil end
	return floor.Position, floor.Normal
end

-- Whether `feet` stand within `radius` flat studs of `center` on its floor.
function FlaskCore.Stands(center: Vector3, radius: number, feet: Vector3): boolean
	if math.abs(feet.Y - center.Y) > Tune.RISE then return false end
	local dx, dz = feet.X - center.X, feet.Z - center.Z
	return dx * dx + dz * dz <= radius * radius
end

return FlaskCore
