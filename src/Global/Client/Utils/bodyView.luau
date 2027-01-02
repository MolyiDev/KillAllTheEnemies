-- The player's own camera on a body that grows and flies (a Dragon Form's change, its flight and the way back), which
-- CameraController rides (Ride): the PlayerModule's orbit at the player's own yaw and pitch, which nothing here ever touches,
-- round a point that chases the body. What is driven (the point, the distance, the shoulder, the field of view, the roll) goes
-- by one critically damped spring each that is never restarted: a blow is a push on the shakes over it, never a new goal.
-- In a narrow place the lens comes in before the rock is on it (it feels for it where the body will be, not only where it
-- is), and what is small enough to be seen round (a pillar, a prop) is drawn see-through instead, as what comes between the
-- eye and the fight is everywhere (nearView, VFX.md 141).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local bodyView = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- The point: how fast it goes after the body across the floor and up and down (rad/s): a leap leaves it 2 v / FLAT behind.
	FLAT = 34,
	UP = 5.2,
	-- Over the body's middle, its own size and grown, and how fast it gets there.
	RISE = 1.5,
	RISE_GROWN = 4.2,
	RISE_RATE = 4,
	-- How far behind, grown, at the usual zoom; another zoom is kept as a share of it, softened by ZOOM_SHARE.
	DISTANCE = 27,
	USUAL = 12.5,
	ZOOM_SHARE = 0.4,
	ZOOM_LEAST = 7,
	-- Home into the player's own head (IsHead): the distance goes there this fast, this near.
	HEAD_SLOW = 5,
	HEAD_DISTANCE = 0.4,
	-- The distance goes slowly, so the body grows into the picture before the lens gives it room; the shoulder slower still.
	SLOW = 3.9,
	SHOULDER = 7,
	-- And more at full speed: what it flies at and burns is then seen past it.
	SHOULDER_SPEED = 4,
	SHOULDER_RATE = 3,
	-- As it turns, its head swings across the picture ahead of its chest: the shoulder goes with it.
	HEAD_AHEAD = 13,
	-- The view opens with speed, from SPEED_FROM studs a second to SPEED_TO.
	FOV = 5,
	FOV_SPEED = 8,
	SPEED_FROM = 14,
	SPEED_TO = 43,
	-- It rolls this share of the body's lean, late.
	ROLL = 0.22,
	ROLL_RATE = 3,
	-- Rock behind or over it: the lens comes in fast and goes back out slowly, this far clear of it, never nearer the body than
	-- LEAST. It always feels as far back as CLEAR_LOOK, or its room would seem to shut as the distance grows; and where the
	-- body will be CLEAR_AHEAD seconds on.
	CLEAR_IN = 16,
	CLEAR_OUT = 2.5,
	CLEAR_STUDS = 1.6,
	CLEAR_LOOK = 48,
	CLEAR_AHEAD = 0.24,
	LEAST = 2,
	-- That is felt for this often (about a dozen rays, most of a frame's cost here on a phone), its two halves in turn, and at
	-- once where the player has turned further than LOOK_TURN (a cosine) since. What the lens is never behind is felt every frame.
	LOOK_SECONDS = 0.06,
	LOOK_TURN = math.cos(math.rad(1)),
	-- The lens is as wide as the rays it feels with stand apart.
	LENS_WIDE = 1.4,
	LENS_TALL = 1.2,
	-- Near its limit the distance runs into it round a corner this soft, never onto it.
	CORNER = 2,
	-- A piece no wider than this across the floor is seen through rather than kept clear of: at most PEELS of them on a ray,
	-- VEIL see-through, there and back at VEIL_RATE a second in steps of VEIL_STEP.
	VEIL_WIDE = 13,
	PEELS = 3,
	PEEL_STEP = 0.05,
	VEIL = 0.8,
	VEIL_RATE = 7,
	VEIL_STEP = 0.1,
})
bodyView.Tune = Tune

-- CameraController's own springs.
export type TSprings = {
	Chase: (Vector3, Vector3, Vector3, number, number) -> (Vector3, Vector3),
	ChaseNumber: (number, number, number, number, number) -> (number, number),
}
export type TView = {
	Point: Vector3,
	PointVelocity: Vector3,
	Rise: number,
	RiseVelocity: number,
	Distance: number,
	DistanceVelocity: number,
	Shoulder: number,
	ShoulderVelocity: number,
	Fov: number,
	FovVelocity: number,
	Roll: number,
	RollVelocity: number,
	-- How far back the lens may go, -1 before it has felt.
	Clear: number,
	ClearVelocity: number,
	-- What was open as last felt (LOOK_SECONDS), where the body is and where it will be; how soon each is felt again; and the way the
	-- player looked as they were.
	Near: number,
	Ahead: number,
	NearIn: number,
	AheadIn: number,
	LookWay: Vector3,
	-- What is drawn see-through, how much, and whether it stood in the way this frame.
	Veils: { [BasePart]: { Amount: number, Shown: number, IsWanted: boolean } },
}
-- What the lens is on this frame: the body's middle, how grown it is (0 to 1), how fast it goes across the floor and its lean
-- and heading (radians).
export type TBody = {
	At: Vector3,
	Grown: number,
	Velocity: Vector3,
	Bank: number,
	Heading: number,
	-- The lens is on its way into the player's own head, to be let go there (Distance says how far it still is).
	IsHead: boolean?,
}

-- Starts where the player's own camera stands: the body's middle and its velocity, the distance and shoulder it has.
function bodyView.New(at: Vector3, velocity: Vector3, distance: number, shoulder: number): TView
	return {
		Point = at,
		PointVelocity = velocity,
		Rise = Tune.RISE,
		RiseVelocity = 0,
		Distance = distance,
		DistanceVelocity = 0,
		Shoulder = shoulder,
		ShoulderVelocity = 0,
		Fov = 0,
		FovVelocity = 0,
		Roll = 0,
		RollVelocity = 0,
		Clear = -1,
		ClearVelocity = 0,
		Near = Tune.CLEAR_LOOK,
		Ahead = math.huge,
		NearIn = 0,
		AheadIn = 0,
		LookWay = Vector3.zero,
		Veils = {},
	}
end

local function isSmall(part: BasePart): boolean
	local size = part.Size
	-- Its least width across: a pillar is tall, a wall is wide one way and thick the other.
	local cframe = part.CFrame
	local x = math.abs(cframe.XVector.X) * size.X
		+ math.abs(cframe.YVector.X) * size.Y
		+ math.abs(cframe.ZVector.X) * size.Z
	local z = math.abs(cframe.XVector.Z) * size.X
		+ math.abs(cframe.YVector.Z) * size.Y
		+ math.abs(cframe.ZVector.Z) * size.Z
	return math.max(x, z) <= Tune.VEIL_WIDE
end

-- How far along `way` the first thing too big to see through is, as a share of it (1: nothing); what is small on the way
-- there is told to be see-through (`view` nil: only felt for).
local function feel(view: TView?, from: Vector3, way: Vector3, params: RaycastParams?): number
	local length = way.Magnitude
	if length < 1e-3 then return 1 end
	local unit = way / length
	local gone = 0
	for _ = 0, Tune.PEELS do
		local hit, distance = sightCast(from + unit * gone, unit * (length - gone), params)
		if not hit then return 1 end
		local part = hit.Instance :: BasePart?
		-- (a dome's wall is no part)
		if not part or not isSmall(part) then return (gone + distance) / length end
		if view then
			local veil = view.Veils[part]
			if veil then
				veil.IsWanted = true
			else
				view.Veils[part] = { Amount = 0, Shown = 0, IsWanted = true }
			end
		end
		-- Through it: out of its far side.
		local out = part.Size.Magnitude
		gone += distance + math.min(out, 2) * 0.5 + Tune.PEEL_STEP
		if gone >= length then return 1 end
	end
	return 1
end

local OFFSETS = table.freeze({
	Vector3.zero,
	Vector3.new(Tune.LENS_WIDE, 0, 0),
	Vector3.new(-Tune.LENS_WIDE, 0, 0),
	Vector3.new(0, Tune.LENS_TALL, 0),
	Vector3.new(0, -Tune.LENS_TALL, 0),
})

local function clearOf(point: Vector3, turn: CFrame, shoulder: number, params: RaycastParams?): number
	local least = 1
	local back = turn.RightVector * shoulder - turn.LookVector * Tune.CLEAR_LOOK
	for _, offset in OFFSETS do
		least = math.min(least, feel(nil, point, back + turn:VectorToWorldSpace(offset), params))
	end
	return least * Tune.CLEAR_LOOK
end

-- How far back is open this frame, for the body where it is and where it will be.
local function openBehind(
	view: TView,
	point: Vector3,
	turn: CFrame,
	velocity: Vector3,
	dt: number,
	params: RaycastParams?
): number
	local hasTurned = turn.LookVector:Dot(view.LookWay) < Tune.LOOK_TURN
	view.NearIn -= dt
	view.AheadIn -= dt
	if hasTurned or view.NearIn <= 0 then
		view.NearIn = Tune.LOOK_SECONDS
		view.Near = clearOf(point, turn, view.Shoulder, params)
	end
	if hasTurned or view.AheadIn <= 0 then
		view.AheadIn = if hasTurned then Tune.LOOK_SECONDS * 1.5 else Tune.LOOK_SECONDS
		-- Where it will be only counts while the way there is open.
		local reach = velocity * Tune.CLEAR_AHEAD
		view.Ahead = math.huge
		if reach.Magnitude > 2 and feel(nil, point, reach, params) >= 1 then
			view.Ahead = clearOf(point + reach, turn, view.Shoulder, params)
		end
	end
	if hasTurned then view.LookWay = turn.LookVector end
	return math.min(view.Near, view.Ahead)
end

local function stepVeils(view: TView, dt: number)
	for part, veil in view.Veils do
		local goal = if veil.IsWanted then Tune.VEIL else 0
		veil.IsWanted = false
		veil.Amount += math.clamp(goal - veil.Amount, -Tune.VEIL_RATE * dt, Tune.VEIL_RATE * dt)
		local shown = math.round(veil.Amount / Tune.VEIL_STEP) * Tune.VEIL_STEP
		if shown ~= veil.Shown then
			veil.Shown = shown
			part.LocalTransparencyModifier = shown
		end
		if veil.Amount <= 0 then view.Veils[part] = nil end
	end
end

-- Whatever it drew see-through solid again: the view is let go.
function bodyView.Release(view: TView)
	for part, veil in view.Veils do
		if veil.Shown > 0 then part.LocalTransparencyModifier = 0 end
	end
	table.clear(view.Veils)
end

-- One frame: the camera, and how much wider than the player's own the field of view is (degrees). `yaw` and `pitch` are the
-- player's, `zoom` what they dialed, `shoulder` how far aside their own view stands; `params` is what a sight stops on
-- (sightCast's).
function bodyView.Step(
	view: TView,
	springs: TSprings,
	dt: number,
	body: TBody,
	yaw: number,
	pitch: number,
	zoom: number,
	shoulder: number,
	params: RaycastParams?
): (CFrame, number)
	local chaseNumber = springs.ChaseNumber
	local grown = body.Grown
	local across, acrossVelocity =
		springs.Chase(view.Point * FLAT, view.PointVelocity * FLAT, body.At * FLAT, Tune.FLAT, dt)
	local high, highVelocity = chaseNumber(view.Point.Y, view.PointVelocity.Y, body.At.Y, Tune.UP, dt)
	view.Point = across + UP * high
	view.PointVelocity = acrossVelocity + UP * highVelocity

	local rise = Tune.RISE + (Tune.RISE_GROWN - Tune.RISE) * grown
	view.Rise, view.RiseVelocity = chaseNumber(view.Rise, view.RiseVelocity, rise, Tune.RISE_RATE, dt)
	local big = Tune.DISTANCE * (math.max(zoom, Tune.ZOOM_LEAST) / Tune.USUAL) ^ Tune.ZOOM_SHARE
	local distance = zoom + (big - zoom) * grown
	local slow, least = Tune.SLOW, Tune.LEAST
	if body.IsHead then
		distance, shoulder, grown = Tune.HEAD_DISTANCE, 0, 0
		slow, least = Tune.HEAD_SLOW, Tune.HEAD_DISTANCE
	end
	view.Distance, view.DistanceVelocity = chaseNumber(view.Distance, view.DistanceVelocity, distance, slow, dt)

	local open = math.clamp((body.Velocity.Magnitude - Tune.SPEED_FROM) / (Tune.SPEED_TO - Tune.SPEED_FROM), 0, 1)
	local ahead = Tune.HEAD_AHEAD * math.clamp(math.sin(yaw - body.Heading), -0.1, 0.5)
	local aside = shoulder + (Tune.SHOULDER - shoulder + Tune.SHOULDER_SPEED * open * open + ahead) * grown
	view.Shoulder, view.ShoulderVelocity =
		chaseNumber(view.Shoulder, view.ShoulderVelocity, aside, Tune.SHOULDER_RATE, dt)
	view.Fov, view.FovVelocity = chaseNumber(view.Fov, view.FovVelocity, Tune.FOV_SPEED * open, Tune.FOV, dt)
	view.Roll, view.RollVelocity = chaseNumber(view.Roll, view.RollVelocity, body.Bank * Tune.ROLL, Tune.ROLL_RATE, dt)

	local turn = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
	local point = view.Point + UP * view.Rise
	local free = openBehind(view, point, turn, body.Velocity, dt, params) - Tune.CLEAR_STUDS
	-- Its first frame stands where the player's camera already stood.
	if view.Clear < 0 then view.Clear = free end
	local rate = if free < view.Clear then Tune.CLEAR_IN else Tune.CLEAR_OUT
	view.Clear, view.ClearVelocity = chaseNumber(view.Clear, view.ClearVelocity, free, rate, dt)

	local gap, soft = view.Clear - view.Distance, Tune.CORNER
	local shown = if gap >= soft
		then view.Distance
		elseif gap <= -soft then view.Clear
		else view.Distance - (soft - gap) ^ 2 / (4 * soft)
	shown = math.max(shown, least)
	-- What stands between the lens and the body is seen through; what it cannot see through, it is never behind.
	local way = turn.RightVector * view.Shoulder - turn.LookVector * shown
	local share = feel(view, point, way, params)
	if share < 1 then
		local length = way.Magnitude
		way *= math.max(share * length - Tune.CLEAR_STUDS * 0.5, 0.5) / length
	end
	stepVeils(view, dt)
	return (turn + (point + way)) * CFrame.Angles(0, 0, view.Roll), view.Fov
end

return bodyView
