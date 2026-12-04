-- The Lightning Staff's motion in code, sampled each frame (Animations.md 15: every path blends, nothing snaps), as the
-- reference pack holds it (SamusDev's Awakened Mage: upright in the hand, its head up): held in the right hand at the
-- hip, the staff standing up and leaning a little ahead, swaying; each cast a jab that tips its crystals at the target
-- and eases back; the thunder strike (TGun.Strike) the staff raised high over the head, held a beat while it gathers,
-- then brought down at the target as the bolt from the sky lands (the data's Strike.Delay, 0.3 s, is that beat). A
-- motion is keys the hand is sent along, and the hand rides a stiff spring after them, so a cast caught by the next
-- one turns into it instead of jumping. Pure: it owns no instance, so the game's body, the viewmodel and a preview
-- pose the same numbers.
--
-- Spaces: torso space is the torso's CFrame on the aim's yaw (-Z ahead, +X right, +Y up), its middle the origin. The
-- held frame sits on the palm: -Z along the shaft to the head, +X out of the side the skull is stamped on.
local staffMotion = {}

local Tune = table.freeze({
	-- Studs from the palm to the crystals' tip (the model at its data's Length: the hand just over the lower collar).
	HEAD = 4,
	-- At rest: where the palm is sent, where the head points and the stamped side looks, swaying this many studs at
	-- this rate.
	REST_HAND = Vector3.new(1.05, -0.55, -0.95),
	REST_HEAD = Vector3.new(0.18, 1, -0.32),
	-- The skull is stamped on two opposite sides: one looks back at the holder, the other at the target.
	REST_FACE = Vector3.new(-0.14, 0.32, 0.94),
	SWAY = 0.05,
	SWAY_RATE = 0.45,
	-- The hand's spring (rate, radians a second; damping ratio) and how fast the staff turns after its keys (a share a
	-- second, exponential): stiff enough that a jab keeps its snap, damped so the long staff does not wobble.
	HAND_RATE = 34,
	HAND_DAMPING = 0.8,
	TURN_RATE = 26,
	-- A cast's keys are laid out for this long between casts; a faster gun (a Fire Rate card) plays them faster. The
	-- strike's keys are its own seconds, its slam on the bolt from the sky.
	CAST_SECONDS = 0.5,
	-- First person: the eye over the torso's middle, and how the held frame is drawn there: the palm's place off the
	-- eye scaled by FIRST_PERSON_REACH and moved by FIRST_PERSON_SHIFT, so the staff stands at the right of the screen
	-- with its head up by the crosshair's height, and a jab tips the crystals in toward it. Held 2 studs nearer, the
	-- raise for a strike filled the right third of the screen with the shaft.
	FIRST_PERSON_EYE = Vector3.new(0, 1.5, 0),
	FIRST_PERSON_REACH = Vector3.new(1, 1, 0.8),
	FIRST_PERSON_SHIFT = Vector3.new(0.65, -0.8, -2.1),
})

export type TMotionKind = "Cast" | "Strike"

-- One key of a motion: when (a share of CAST_SECONDS for a cast, seconds for the strike), where the palm is sent,
-- where the head points and the stamped side looks (torso space, not unit).
type TKey = { At: number, Hand: Vector3, Head: Vector3, Face: Vector3 }

local MOTIONS: { [TMotionKind]: { TKey } } = table.freeze({
	Cast = {
		{
			At = 0.08,
			Hand = Vector3.new(1, -0.2, -1.75),
			Head = Vector3.new(0.02, 0.5, -1),
			Face = Vector3.new(0, 0.89, 0.45),
		},
		{
			At = 0.2,
			Hand = Vector3.new(1, -0.25, -1.7),
			Head = Vector3.new(0.04, 0.58, -1),
			Face = Vector3.new(0, 0.87, 0.5),
		},
		{ At = 0.7, Hand = Tune.REST_HAND, Head = Tune.REST_HEAD, Face = Tune.REST_FACE },
	},
	Strike = {
		{
			At = 0.12,
			Hand = Vector3.new(0.85, 1.15, -0.6),
			Head = Vector3.new(0.05, 1, 0.12),
			Face = Vector3.new(-0.1, -0.11, 0.99),
		},
		{
			At = 0.26,
			Hand = Vector3.new(0.88, 1.3, -0.65),
			Head = Vector3.new(0, 1, 0.18),
			Face = Vector3.new(-0.1, -0.18, 0.98),
		},
		{
			At = 0.33,
			Hand = Vector3.new(0.95, -0.25, -1.9),
			Head = Vector3.new(0, 0.25, -1),
			Face = Vector3.new(0, 0.97, 0.24),
		},
		{
			At = 0.45,
			Hand = Vector3.new(0.95, -0.3, -1.85),
			Head = Vector3.new(0, 0.3, -1),
			Face = Vector3.new(0, 0.96, 0.29),
		},
		{ At = 1, Hand = Tune.REST_HAND, Head = Tune.REST_HEAD, Face = Tune.REST_FACE },
	},
})

export type TState = {
	Clock: number,
	-- The motion playing (nil at rest), when it began, how fast its keys play, and the keys it started from.
	Kind: TMotionKind?,
	StartAt: number,
	Pace: number,
	FromHand: Vector3,
	FromHead: Vector3,
	FromFace: Vector3,
	-- The palm where its spring has it, its speed, and the staff's directions (unit).
	Hand: Vector3,
	HandSpeed: Vector3,
	Head: Vector3,
	Face: Vector3,
}

function staffMotion.New(): TState
	return {
		Clock = 0,
		Kind = nil,
		StartAt = -math.huge,
		Pace = 1,
		FromHand = Tune.REST_HAND,
		FromHead = Tune.REST_HEAD.Unit,
		FromFace = Tune.REST_FACE.Unit,
		Hand = Tune.REST_HAND,
		HandSpeed = Vector3.zero,
		Head = Tune.REST_HEAD.Unit,
		Face = Tune.REST_FACE.Unit,
	}
end

local function start(state: TState, kind: TMotionKind, pace: number)
	state.Kind = kind
	state.StartAt = state.Clock
	state.Pace = pace
	state.FromHand = state.Hand
	state.FromHead = state.Head
	state.FromFace = state.Face
end

-- A cast begins. `interval` is the seconds until the next may come (the gun's FireInterval over its rate), so a
-- faster gun plays its keys faster.
function staffMotion.Cast(state: TState, interval: number)
	start(state, "Cast", math.max(Tune.CAST_SECONDS / math.max(interval, 0.05), 1))
end

-- The thunder strike begins: the staff raised, held, and brought down on its beat.
function staffMotion.Strike(state: TState)
	start(state, "Strike", 1)
end

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

-- Where the motion sends the hand and the staff now: (palm, head, face), torso space.
local function target(state: TState): (Vector3, Vector3, Vector3)
	local kind = state.Kind
	local sway = Vector3.new(
		math.sin(state.Clock * Tune.SWAY_RATE * 2 * math.pi) * Tune.SWAY,
		math.sin(state.Clock * Tune.SWAY_RATE * 1.3 * 2 * math.pi) * Tune.SWAY,
		0
	)
	if not kind then return Tune.REST_HAND + sway, Tune.REST_HEAD, Tune.REST_FACE end

	local keys = MOTIONS[kind :: TMotionKind]
	local elapsed = (state.Clock - state.StartAt) * state.Pace
	local at = if kind == "Cast" then elapsed / Tune.CAST_SECONDS else elapsed
	local fromAt, hand, head, face = 0, state.FromHand, state.FromHead, state.FromFace
	for _, key in keys do
		if at < key.At then
			local share = smooth((at - fromAt) / (key.At - fromAt))
			return hand:Lerp(key.Hand, share), head:Lerp(key.Head, share), face:Lerp(key.Face, share)
		end
		fromAt, hand, head, face = key.At, key.Hand, key.Head, key.Face
	end

	state.Kind = nil
	return Tune.REST_HAND + sway, Tune.REST_HEAD, Tune.REST_FACE
end

-- `from` turned toward `to` (both unit) by `share`, through their plane.
local function turnToward(from: Vector3, to: Vector3, share: number): Vector3
	local mixed = from:Lerp(to, share)
	return if mixed.Magnitude > 1e-4 then mixed.Unit else to
end

function staffMotion.Step(state: TState, dt: number)
	state.Clock += dt
	local hand, head, face = target(state)

	-- The hand's spring, stepped finely so a long frame never flies off.
	local steps = math.max(math.ceil(dt / (1 / 240)), 1)
	local h = dt / steps
	local rate = Tune.HAND_RATE
	for _ = 1, steps do
		state.HandSpeed += ((hand - state.Hand) * rate * rate - state.HandSpeed * 2 * Tune.HAND_DAMPING * rate) * h
		state.Hand += state.HandSpeed * h
	end

	local share = 1 - math.exp(-Tune.TURN_RATE * dt)
	state.Head = turnToward(state.Head, head.Unit, share)
	state.Face = turnToward(state.Face, face.Unit, share)
end

-- The held frame (torso space): on the palm, -Z to the head, +X out of the stamped side.
function staffMotion.Held(state: TState): CFrame
	local z = -state.Head
	local face = state.Face - z * state.Face:Dot(z)
	local x = if face.Magnitude > 1e-3 then face.Unit else z:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(state.Hand, x, z:Cross(x), z)
end

-- A point of the held frame (torso space) as first person draws it, in the view's space (+X right, +Y up, -Z ahead).
function staffMotion.FirstPerson(point: Vector3): Vector3
	return (point - Tune.FIRST_PERSON_EYE) * Tune.FIRST_PERSON_REACH + Tune.FIRST_PERSON_SHIFT
end

-- The held frame as first person draws it (view space): its palm moved, its turn kept.
function staffMotion.HeldFirstPerson(state: TState): CFrame
	local held = staffMotion.Held(state)
	return CFrame.new(staffMotion.FirstPerson(held.Position)) * held.Rotation
end

return staffMotion
