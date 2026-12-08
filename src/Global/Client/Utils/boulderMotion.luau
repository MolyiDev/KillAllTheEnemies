-- The Boulder's hold and throw in code, sampled each frame (Animations.md 15 and 22: keys and springs, nothing snaps):
-- an earth-bender's. The right arm is raised ahead, the hand open under the rock, and the rock floats over it and
-- ahead, never touching it: held up by the hand's power, its debris hanging in the gap. The rock rides a spring of its
-- own off the hand, softer than the hand's, so it lags, bobs and leans into every move as a weight held at a distance.
-- Each throw the hand draws back, pulling the rock in over it, and pushes out down the aim; the rock leaves at the
-- release key (BoulderCore RELEASE, so every side starts its flight on the same beat), the open hand held out, then
-- coming back up under the next rock as it forms. Pure: it owns no instance, so the game's body, the viewmodel and a
-- preview pose the same numbers.
--
-- Spaces: torso space is the torso's CFrame on the aim's yaw (-Z ahead, +X right, +Y up), its middle the origin. The
-- held frame sits on the palm: -Z out of the palm (its top), -X out of the side that faces the eyes. The rock's place
-- is in torso space too. Sizes are an avatar's: the controller grows them with the body (bodyFit).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BoulderCore = require(ReplicatedStorage.GlobalShared.Core.BoulderCore)

local boulderMotion = {}

local Tune = table.freeze({
	-- At rest the open hand is held out ahead and to the right at the chest's height, palm up and tipped toward the
	-- rock, a little further out for a bigger rock (studs a stud of its half width).
	REST_HAND = Vector3.new(1.3, 0.3, -1.45),
	REST_GROW = Vector3.new(0.25, 0.05, -0.1),
	REST_TOP = Vector3.new(0.05, 1, -0.3),
	REST_FACE = Vector3.new(-0.4, 0, 1),
	-- The rock floats over the hand and ahead of it: GAP clear over the palm under its own half height, AHEAD and
	-- AHEAD_GROW of its half width ahead, OUT of its half width further right. A bigger rock is held up and out of the
	-- way of the head.
	GAP = 1.05,
	AHEAD = 0.55,
	AHEAD_GROW = 0.55,
	OUT = 0.15,
	-- It sways this many studs at this rate, bobs this far at BOB_RATE, and rocks a little about its middle.
	SWAY = 0.05,
	SWAY_RATE = 0.33,
	BOB = 0.18,
	BOB_RATE = 0.5,
	WOBBLE = 0.07,
	-- The hand's spring (rate, radians a second; damping ratio), the rock's (softer: it lags the hand), how far the
	-- rock leans into its own motion (radians a stud a second, at most LEAN_MOST), and how fast the palm turns after its
	-- keys (a share a second, exponential).
	HAND_RATE = 30,
	HAND_DAMPING = 0.75,
	ROCK_RATE = 10,
	ROCK_DAMPING = 0.78,
	LEAN = 0.05,
	LEAN_MOST = 0.35,
	TURN_RATE = 16,
	-- The rock turns slowly about its own up while held (radians a second).
	SPIN = 0.45,
	-- A rigid R6 arm has no wrist: with the palm up, the palm sits over the forearm this far up off its line and this far
	-- back from the fist (the Fireball's).
	ON_ARM_UP = 0.55,
	ON_ARM_BACK = 0.45,
	-- First person, the Fireball's numbers: the eye over the torso's middle, a place in torso space scaled and moved,
	-- never nearer the eye than FIRST_PERSON_NEAREST, low on the right; the rock is drawn FIRST_PERSON_SIZE of its size
	-- there (at 0.55 and the hand at the view's middle, the rock was too small and the arm in the way: round 5).
	FIRST_PERSON_EYE = Vector3.new(0, 1.5, 0),
	FIRST_PERSON_REACH = Vector3.new(1.3, 1.1, 1.6),
	FIRST_PERSON_SHIFT = Vector3.new(1.5, -1.9, -2.6),
	FIRST_PERSON_NEAREST = 4.5,
	FIRST_PERSON_SIZE = 0.85,
	FIRST_PERSON_SHOULDER = Vector3.new(1.9, -2.6, 0.6),
	FIRST_PERSON_ARM_UP = 0.515,
	FIRST_PERSON_ARM_BACK = 0.81,
	FIRST_PERSON_ARM_PAST = 0.31,
})
boulderMotion.Tune = Tune

-- One key of a throw: when (seconds after the throw), where the palm is sent, where its top points and its face looks,
-- and where the rock is sent past its rest over the hand (torso space, not unit).
type TKey = { At: number, Hand: Vector3, Top: Vector3, Face: Vector3, Rock: Vector3 }

local RELEASE = BoulderCore.Tune.RELEASE
-- The throw's keys after the start; it begins from wherever the hand is, and goes back to the rest's after BACK_AT.
local KEYS: { TKey } = table.freeze({
	-- Drawn back toward the shoulder, the palm turning to face the rock, the rock pulled in over the hand and up.
	{
		At = 0.12,
		Hand = Vector3.new(1.25, 0.7, -0.6),
		Top = Vector3.new(0, 0.55, -1),
		Face = Vector3.new(-1, 0, 0.3),
		Rock = Vector3.new(0, 0.45, 1.1),
	},
	-- The push: the arm straight out at the shoulder's height toward the aim, the palm to the front, the rock sent on.
	{
		At = RELEASE,
		Hand = Vector3.new(0.8, 0.55, -2.15),
		Top = Vector3.new(0, 0.15, -1),
		Face = Vector3.new(-1, 0, 0),
		Rock = Vector3.new(-0.15, 0, -1.6),
	},
	-- Held out a moment, open.
	{
		At = 0.42,
		Hand = Vector3.new(0.85, 0.45, -2.05),
		Top = Vector3.new(0, 0.3, -1),
		Face = Vector3.new(-1, 0, 0),
		Rock = Vector3.zero,
	},
})
local BACK_AT = 0.85

export type TState = {
	Clock: number,
	-- When the throw playing began (nil at rest), and where the hand, its turn and the rock's push were as it began.
	ThrowAt: number?,
	FromHand: Vector3,
	FromTop: Vector3,
	FromFace: Vector3,
	FromPush: Vector3,
	-- The palm where its spring has it and its speed, the palm's directions (unit), the rock where its own spring has
	-- it (torso space, its middle) and its speed.
	Hand: Vector3,
	HandSpeed: Vector3,
	Top: Vector3,
	Face: Vector3,
	Rock: Vector3,
	RockSpeed: Vector3,
	-- The rock's push past its rest over the hand now (the throw's keys).
	Push: Vector3,
	-- Half the width of the rock held (studs at an avatar's size): where the rest is.
	Radius: number,
	-- The rock's turn about its own up, radians.
	Spin: number,
}

local function restHand(radius: number): Vector3
	return Tune.REST_HAND + Tune.REST_GROW * radius
end

-- Where the rock rests off the hand at `hand` (torso space).
local function rockRest(hand: Vector3, radius: number): Vector3
	return hand + Vector3.new(Tune.OUT * radius, Tune.GAP + radius, -(Tune.AHEAD + Tune.AHEAD_GROW * radius))
end

function boulderMotion.New(radius: number): TState
	local hand = restHand(radius)
	return {
		Clock = 0,
		ThrowAt = nil,
		FromHand = hand,
		FromTop = Tune.REST_TOP.Unit,
		FromFace = Tune.REST_FACE.Unit,
		FromPush = Vector3.zero,
		Hand = hand,
		HandSpeed = Vector3.zero,
		Top = Tune.REST_TOP.Unit,
		Face = Tune.REST_FACE.Unit,
		Rock = rockRest(hand, radius),
		RockSpeed = Vector3.zero,
		Push = Vector3.zero,
		Radius = radius,
		Spin = 0,
	}
end

-- A throw begins from wherever the hand is.
function boulderMotion.Throw(state: TState)
	state.ThrowAt = state.Clock
	state.FromHand = state.Hand
	state.FromTop = state.Top
	state.FromFace = state.Face
	state.FromPush = state.Push
end

-- The rock held is now `radius` studs half wide (the next throw's): the rest moves with it, and the springs carry the
-- hand and the rock there.
function boulderMotion.SetRadius(state: TState, radius: number)
	state.Radius = radius
end

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

-- Where the throw sends the hand, its turn and the rock's push now: (palm, top, face, push), torso space.
local function target(state: TState): (Vector3, Vector3, Vector3, Vector3)
	local clock = state.Clock
	local sway = Vector3.new(
		math.sin(clock * Tune.SWAY_RATE * 2 * math.pi) * Tune.SWAY,
		math.sin(clock * Tune.SWAY_RATE * 1.3 * 2 * math.pi) * Tune.SWAY,
		0
	)
	local rest = restHand(state.Radius) + sway
	local throwAt = state.ThrowAt
	if not throwAt then return rest, Tune.REST_TOP, Tune.REST_FACE, Vector3.zero end

	local at = clock - throwAt
	local fromAt, hand, top, face, push = 0, state.FromHand, state.FromTop, state.FromFace, state.FromPush
	for _, key in KEYS do
		if at < key.At then
			local share = smooth((at - fromAt) / (key.At - fromAt))
			return hand:Lerp(key.Hand, share),
				top:Lerp(key.Top, share),
				face:Lerp(key.Face, share),
				push:Lerp(key.Rock, share)
		end
		fromAt, hand, top, face, push = key.At, key.Hand, key.Top, key.Face, key.Rock
	end
	if at < BACK_AT then
		local share = smooth((at - fromAt) / (BACK_AT - fromAt))
		local back = Vector3.zero
		return hand:Lerp(rest, share),
			top:Lerp(Tune.REST_TOP, share),
			face:Lerp(Tune.REST_FACE, share),
			push:Lerp(back, share)
	end

	state.ThrowAt = nil
	return rest, Tune.REST_TOP, Tune.REST_FACE, Vector3.zero
end

local function turnToward(from: Vector3, to: Vector3, share: number): Vector3
	local mixed = from:Lerp(to, share)
	return if mixed.Magnitude > 1e-4 then mixed.Unit else to
end

-- Steps the clock: the hand's spring and turn, the rock's spring off it and its spin. Returns true the frame the rock
-- leaves the hand.
function boulderMotion.Step(state: TState, dt: number): boolean
	local before = state.Clock
	state.Clock += dt
	local throwAt = state.ThrowAt
	local isReleased = throwAt ~= nil and before - throwAt < RELEASE and state.Clock - throwAt >= RELEASE

	local hand, top, face, push = target(state)
	state.Push = push
	local steps = math.max(math.ceil(dt / (1 / 240)), 1)
	local h = dt / steps
	local handRate, rockRate = Tune.HAND_RATE, Tune.ROCK_RATE
	for _ = 1, steps do
		local handPull = (hand - state.Hand) * handRate * handRate
		state.HandSpeed += (handPull - state.HandSpeed * 2 * Tune.HAND_DAMPING * handRate) * h
		state.Hand += state.HandSpeed * h
		-- The rock follows the hand where its spring has it, never where the hand is sent: it lags the hand.
		local rockPull = (rockRest(state.Hand, state.Radius) + push - state.Rock) * rockRate * rockRate
		state.RockSpeed += (rockPull - state.RockSpeed * 2 * Tune.ROCK_DAMPING * rockRate) * h
		state.Rock += state.RockSpeed * h
	end

	local share = 1 - math.exp(-Tune.TURN_RATE * dt)
	state.Top = turnToward(state.Top, top.Unit, share)
	state.Face = turnToward(state.Face, face.Unit, share)
	state.Spin = (state.Spin + Tune.SPIN * dt) % (2 * math.pi)
	return isReleased
end

-- The held frame (torso space): on the palm, -Z out of it, -X out of the side facing the eyes.
function boulderMotion.Held(state: TState): CFrame
	local z = -state.Top
	local face = state.Face - z * state.Face:Dot(z)
	local x = if face.Magnitude > 1e-3 then -face.Unit else z:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(state.Hand, x, z:Cross(x), z)
end

-- The rock's middle (torso space): where its spring has it, bobbing.
function boulderMotion.Rock(state: TState): Vector3
	return state.Rock + Vector3.yAxis * Tune.BOB * math.sin(state.Clock * Tune.BOB_RATE * 2 * math.pi)
end

-- The rock's turn (torso space): its slow spin about its up, a little rocking, and its lean into its own motion.
function boulderMotion.RockTurn(state: TState): CFrame
	local speed = state.RockSpeed
	local most = Tune.LEAN_MOST
	local pitch = math.clamp(speed.Z * Tune.LEAN, -most, most)
	local roll = math.clamp(-speed.X * Tune.LEAN, -most, most)
	local clock = state.Clock
	local wobble = Tune.WOBBLE
	return CFrame.Angles(pitch + wobble * math.sin(clock * 1.3), 0, roll + wobble * math.sin(clock * 0.9 + 1))
		* CFrame.Angles(0, state.Spin, 0)
end

-- Where the palm goes on a rigid arm whose hand end is at `handEnd`, reaching from `shoulder`, with the palm's top along
-- `top` (any space, all three in it): fireballMotion's.
function boulderMotion.PalmOnArm(handEnd: Vector3, shoulder: Vector3, top: Vector3): Vector3
	local reach = handEnd - shoulder
	if reach.Magnitude < 1e-3 then return handEnd end
	local along = reach.Unit
	local lift = top - along * top:Dot(along)
	if lift.Magnitude < 1e-3 then return handEnd end
	local across = 1 - math.clamp(top:Dot(along), 0, 1)
	return handEnd + (lift.Unit * Tune.ON_ARM_UP - along * Tune.ON_ARM_BACK) * across
end

-- A point of torso space as first person draws it, in the view's space (+X right, +Y up, -Z ahead).
function boulderMotion.FirstPerson(point: Vector3): Vector3
	local drawn = (point - Tune.FIRST_PERSON_EYE) * Tune.FIRST_PERSON_REACH + Tune.FIRST_PERSON_SHIFT
	return Vector3.new(drawn.X, drawn.Y, math.min(drawn.Z, -Tune.FIRST_PERSON_NEAREST))
end

-- The held frame as first person draws it (view space): its palm moved, its turn kept.
function boulderMotion.HeldFirstPerson(state: TState): CFrame
	local held = boulderMotion.Held(state)
	return CFrame.new(boulderMotion.FirstPerson(held.Position)) * held.Rotation
end

-- Where first person's right hand point goes for the held frame `held` (view space): fireballMotion's.
function boulderMotion.HandFirstPerson(held: CFrame): Vector3
	local palm = held.Position
	local reach = palm - Tune.FIRST_PERSON_SHOULDER
	if reach.Magnitude < 1e-3 then return palm end
	local along = reach.Unit
	local top = held.LookVector
	local lift = top - along * top:Dot(along)
	local across = 1 - math.clamp(top:Dot(along), 0, 1)
	local under = if lift.Magnitude > 1e-3 then lift.Unit * Tune.FIRST_PERSON_ARM_UP else Vector3.zero
	return palm - along * Tune.FIRST_PERSON_ARM_PAST - (under - along * Tune.FIRST_PERSON_ARM_BACK) * across
end

return boulderMotion
