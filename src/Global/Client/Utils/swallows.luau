-- The jaws open this moment (the Skull Staff's Death's Head, skullFx), so a body that dies in them is swallowed instead
-- of falling: its ragdoll is drawn into the mouth, flailing, and gone there. A leaf: the effects open and close the
-- mouths, the place's bodies ask as one dies (Near) and pull its corpse each frame (Pull).
local swallows = {}

local Tune = table.freeze({
	-- A body this far up or down from a mouth's floor line is on another floor.
	HEIGHT = 8,
	-- How fast a body is drawn in: from PULL_FROM to PULL_SPEED studs a second over RAMP seconds, each point of it
	-- turned toward the mouth at GRIP a second, so its limbs trail and it flails in.
	PULL_FROM = 6,
	PULL_SPEED = 46,
	RAMP = 0.22,
	GRIP = 14,
	-- Its middle this near the mouth, or this long pulled, and it is gone down it.
	GULP_DISTANCE = 1.6,
	MOST_SECONDS = 0.9,
})

-- Where a mouth is now (nil once it is gone: what it was pulling falls), and how far round it a death is its.
type TMouth = { At: () -> Vector3?, Radius: number }

local mouths: { [any]: TMouth } = {}
-- What each mouth asked to be told of, by its `At`: a body may go down it after it has shut.
-- What it takes, by its `At`: asked with where a body died, within its radius (nil: everything).
local takes: { [() -> Vector3?]: (point: Vector3) -> boolean } = setmetatable({}, { __mode = "k" }) :: any
local gulps: { [() -> Vector3?]: (at: Vector3) -> () } = setmetatable({}, { __mode = "k" }) :: any

-- Called with where a body went down a mouth, to draw the gulp. skullFx sets it.
swallows.OnGulp = nil :: ((at: Vector3) -> ())?

-- A mouth `key` open at `at` (a function: it moves), taking what dies within `radius` across the floor of it.
function swallows.Open(
	key: any,
	at: () -> Vector3?,
	radius: number,
	onGulp: ((at: Vector3) -> ())?,
	taken: ((point: Vector3) -> boolean)?
)
	mouths[key] = { At = at, Radius = radius }
	gulps[at] = onGulp :: any
	takes[at] = taken :: any
end

-- A body went down `mouth` (Near's) at `at`.
function swallows.Gulp(mouth: () -> Vector3?, at: Vector3)
	local onGulp = gulps[mouth] or swallows.OnGulp
	if onGulp then onGulp(at) end
end

function swallows.Close(key: any)
	mouths[key] = nil
end

-- The mouth a body dying with its middle at `point` goes down, or nil.
function swallows.Near(point: Vector3): (() -> Vector3?)?
	if next(mouths) == nil then return nil end
	for _, mouth in mouths do
		local at = mouth.At()
		if not at then continue end
		local dx, dz = point.X - at.X, point.Z - at.Z
		if dx * dx + dz * dz > mouth.Radius * mouth.Radius or math.abs(point.Y - at.Y) > Tune.HEIGHT then continue end
		local taken = takes[mouth.At]
		if taken and not taken(point) then continue end
		return mouth.At
	end
	return nil
end

-- One frame of a corpse's ragdoll (Client/Utils/ragdoll's body) drawn toward `mouth`, `age` seconds after it died:
-- (whether it is gone down it, whether the mouth is gone and the corpse falls on its own).
function swallows.Pull(body: any, mouth: () -> Vector3?, dt: number, age: number): (boolean, boolean)
	local at = mouth()
	if not at then return false, true end
	local toMouth = at - body.center
	if toMouth.Magnitude < Tune.GULP_DISTANCE or age > Tune.MOST_SECONDS then
		swallows.Gulp(mouth, at)
		return true, false
	end

	-- Held off the floor and on the move: the ragdoll settles nothing while it is drawn in.
	body.isSettled = false
	body.hasLanded = false
	local speed = Tune.PULL_FROM + (Tune.PULL_SPEED - Tune.PULL_FROM) * math.min(age / Tune.RAMP, 1)
	local grip = 1 - math.exp(-Tune.GRIP * dt)
	local velocities = body.velocities
	for index, point in body.points do
		local way = at - point
		local studs = way.Magnitude
		if studs < 1e-3 then continue end
		local want = way / studs * math.min(speed, studs / math.max(dt, 1e-3))
		velocities[index] = velocities[index]:Lerp(want, grip)
	end
	return false, false
end

return swallows
