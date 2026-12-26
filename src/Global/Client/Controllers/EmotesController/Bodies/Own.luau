-- The local player's own body through an emote: carried to its mark by its own client (nobody else can), its keys and its
-- trigger held meanwhile, and the view out of first person so they see what they do. Everything is given back as it was,
-- whatever ends it. And how far any body can go across the floor, which every client works out alike.
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Controllers = script.Parent.Parent.Parent
local Steer = require(Controllers.AbilityController.Steer)
local CameraController = require(Controllers.CameraController)
local WeaponController = require(Controllers.WeaponController)
local bodyFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.bodyFit)

local Own = {}

local Tune = table.freeze({
	-- The fastest it is carried, and within this of its mark it stands (studs a second, studs). Far under what the
	-- server's bodyWatch puts back.
	SPEED_MOST = 20,
	NEAR = 0.12,
	-- What it is off its way is closed in this long (seconds).
	CATCH_UP = 0.12,
	-- The way over the floor is felt out this many studs at a time, with a ball of this radius at the waist, for a floor
	-- no further under the last than STEP_DOWN (a ledge) and no higher than STEP_UP.
	STRIDE = 1,
	GIRTH = 0.9,
	STEP_DOWN = 2.5,
	STEP_UP = 2,
})
local FLAT = Vector3.new(1, 0, 1)

-- The humanoid carried, its walk as it was taken, and the way last written: another that writes Steer has the body.
type TCarried = { Humanoid: Humanoid, Root: BasePart, Walk: number, Way: Vector3 }
local carried: TCarried? = nil
-- Whether this put the gun by (WeaponController.IsMounted), so one put by for a turret is left so.
local isQuiet = false

local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
castParams.RespectCanCollide = true

-- How far from `from` (a root's place) toward `to` a body of `scale` can walk: `to`, or the last spot before a wall, a
-- ledge or a step too high. `bodies` are in nobody's way.
function Own.Reach(from: Vector3, to: Vector3, scale: number, bodies: { Instance }): Vector3
	local way = (to - from) * FLAT
	local far = way.Magnitude
	if far < 1e-3 then return from end
	local unit = way / far
	castParams.FilterDescendantsInstances = bodies
	local girth = Tune.GIRTH * scale
	local stands = 3 * scale
	local at = from
	local gone = 0
	while gone < far do
		local step = math.min(Tune.STRIDE, far - gone)
		-- Up to what is in the way, and no further.
		local wall = Workspace:Spherecast(at, girth, unit * (step + 0.1), castParams)
		if wall then step = math.min(step, wall.Distance - 0.1) end
		if step <= 0.01 then break end
		local goal = at + unit * step
		local floor = Workspace:Raycast(goal, Vector3.yAxis * -(stands + Tune.STEP_DOWN), castParams)
		if not floor or floor.Position.Y > at.Y - stands + Tune.STEP_UP then break end
		at = Vector3.new(goal.X, floor.Position.Y + stands, goal.Z)
		if wall then break end
		gone += step
	end

	return Vector3.new(at.X, from.Y, at.Z)
end

function Own.IsCarried(): boolean
	return carried ~= nil
end

-- Takes the body of `humanoid` from the keys. False when something else runs it (an ability) or holds it still.
function Own.Take(humanoid: Humanoid, root: BasePart): boolean
	if carried then return true end
	if Steer.Way or humanoid.WalkSpeed < 1 or humanoid.Health <= 0 or root.Anchored then return false end
	carried = { Humanoid = humanoid, Root = root, Walk = humanoid.WalkSpeed, Way = Vector3.zero }
	Steer.Way = Vector3.zero
	if not WeaponController.IsMounted then
		isQuiet = true
		WeaponController.IsMounted = true
	end

	return true
end

-- The body to be at `at` (across the floor), going at `velocity` there, turned to `face`.
function Own.Lead(at: Vector3, velocity: Vector3, face: Vector3)
	local held = carried
	if not held then return end
	-- An ability has it now, or whoever cleared Steer: it is no longer ours to give back.
	if Steer.Way ~= held.Way then
		Own.Release()
		return
	end
	local off = (at - held.Root.Position) * FLAT
	local wanted = velocity * FLAT + off / Tune.CATCH_UP
	local speed = math.min(wanted.Magnitude, Tune.SPEED_MOST * bodyFit.Of(held.Root))
	local isStill = speed < 0.4 or (velocity.Magnitude < 0.1 and off.Magnitude < Tune.NEAR)
	-- Stood still by its way, never by a pace of 0: the lobby lays the pace on the walk it finds, and never got it back.
	held.Way = if isStill then Vector3.zero else wanted.Unit
	Steer.Way = held.Way
	Steer.Pace = if isStill then 1 else speed / held.Walk
	Steer.Face = face
end

-- The keys have the body back, and the trigger the gun.
function Own.Release()
	if isQuiet then
		isQuiet = false
		WeaponController.IsMounted = false
	end
	local held = carried
	if not held then return end
	carried = nil
	if Steer.Way == held.Way then Steer.Run(nil) end
end

-- The view out of first person to see an emote, and back in after it.
function Own.Watch(isWatched: boolean)
	CameraController.PullOut(isWatched)
end

return Own
