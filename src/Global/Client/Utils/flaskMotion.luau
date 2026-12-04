-- The Poison Flask's throw in code, sampled each frame (Animations.md 15 and 22: keys and a spring, nothing snaps):
-- held up in the right hand before the chest, upright, its tag to the eyes, swaying a little and sloshing; each throw
-- a snap up past the shoulder and over, the flask leaving the hand at the release key (FlaskCore RELEASE, so every side
-- starts its flight on the same beat), the hand following through low, dropping to the hip for the next flask and
-- bringing it up. A throw caught by the next turns into it. Pure: it owns no instance, so the game's body, the
-- viewmodel and a preview pose the same numbers.
--
-- Spaces: torso space is the torso's CFrame on the aim's yaw (-Z ahead, +X right, +Y up), its middle the origin. The
-- held frame sits on the palm (the belly's middle): -Z along the flask to its stopper, -X out of the side the tag
-- hangs on (the model's own: buildGunTool's Handle).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FlaskCore = require(ReplicatedStorage.GlobalShared.Core.FlaskCore)

local flaskMotion = {}

local Tune = table.freeze({
	-- Studs from the palm to the stopper's top (the model at its data's Length: the belly's middle 2.75 units in from
	-- its foot's 4.75, the stopper's top at -5.25, 0.2 studs a unit).
	TOP = 1.45,
	-- At rest: where the palm is sent, where the stopper points and the tag looks, swaying this many studs at this
	-- rate and tipping this many radians either way as the poison sloshes.
	REST_HAND = Vector3.new(1.05, -0.15, -1.25),
	REST_TOP = Vector3.new(0.12, 1, 0.1),
	REST_FACE = Vector3.new(-0.55, 0, 1),
	SWAY = 0.05,
	SWAY_RATE = 0.45,
	SLOSH = 0.06,
	SLOSH_RATE = 0.7,
	-- The hand's spring (rate, radians a second; damping ratio) and how fast the flask turns after its keys (a share
	-- a second, exponential).
	HAND_RATE = 40,
	HAND_DAMPING = 0.7,
	TURN_RATE = 30,
	-- First person: the eye over the torso's middle, and how the held frame is drawn there (the palm's place off the
	-- eye scaled by FIRST_PERSON_REACH and moved by FIRST_PERSON_SHIFT): at rest low on the right, the wind-up off
	-- the right edge, the release across the middle, the hand gone under the screen for the next flask.
	FIRST_PERSON_EYE = Vector3.new(0, 1.5, 0),
	FIRST_PERSON_REACH = Vector3.new(1.3, 1.1, 1.6),
	FIRST_PERSON_SHIFT = Vector3.new(0.3, 0.1, -1.6),
	-- and never nearer the eye than this: the wind-up and the way back up from the hip came within 1.5 studs and
	-- filled the right of the screen.
	FIRST_PERSON_NEAREST = 3,
	-- The poison's light (the mask's EmissiveStrength): a slow breath, a flare as the next flask comes up.
	GLOW = 0.55,
	GLOW_BREATH = 0.25,
	GLOW_RATE = 0.7,
	NEW_GLOW = 1.6,
	NEW_GLOW_SECONDS = 0.3,
})
flaskMotion.Tune = Tune

-- One key of a throw: when (seconds after the throw is asked), where the palm is sent, where the stopper points and the
-- tag looks (torso space, not unit).
type TKey = { At: number, Hand: Vector3, Top: Vector3, Face: Vector3 }

-- The throw's keys after the start; it begins from wherever the hand is. The flask leaves the hand at RELEASE and the
-- next is in it from GRAB, under the hip (out of first person's view).
local RELEASE = FlaskCore.Tune.RELEASE
local GRAB = 0.4
local KEYS: { TKey } = table.freeze({
	{
		At = 0.08,
		Hand = Vector3.new(1.8, 0.9, 0),
		Top = Vector3.new(0.25, 0.55, 0.85),
		Face = Vector3.new(-1, 0, 0.2),
	},
	{
		At = RELEASE,
		Hand = Vector3.new(0.7, 0.8, -1.7),
		Top = Vector3.new(0, 0.45, -1),
		Face = Vector3.new(-1, 0, -0.1),
	},
	{ At = 0.26, Hand = Vector3.new(0.3, -0.55, -1.4), Top = Vector3.new(0, -0.35, -1), Face = Vector3.new(-1, 0, 0) },
	{ At = GRAB, Hand = Vector3.new(1.5, -1.75, -0.9), Top = Vector3.new(0.3, 1, 0), Face = Vector3.new(-0.3, 0, 1) },
	{ At = 0.66, Hand = Tune.REST_HAND, Top = Tune.REST_TOP, Face = Tune.REST_FACE },
})

export type TState = {
	Clock: number,
	-- When the throw playing began (nil at rest), and the keys it started from (where the hand and flask were).
	ThrowAt: number?,
	FromHand: Vector3,
	FromTop: Vector3,
	FromFace: Vector3,
	-- The palm where its spring has it, its speed, and the flask's directions (unit).
	Hand: Vector3,
	HandSpeed: Vector3,
	Top: Vector3,
	Face: Vector3,
	-- Whether a flask is in the hand, and when the last came up (the glow's flare).
	IsHolding: boolean,
	GrabbedAt: number,
}

function flaskMotion.New(): TState
	return {
		Clock = 0,
		ThrowAt = nil,
		FromHand = Tune.REST_HAND,
		FromTop = Tune.REST_TOP.Unit,
		FromFace = Tune.REST_FACE.Unit,
		Hand = Tune.REST_HAND,
		HandSpeed = Vector3.zero,
		Top = Tune.REST_TOP.Unit,
		Face = Tune.REST_FACE.Unit,
		IsHolding = true,
		GrabbedAt = -math.huge,
	}
end

-- A throw begins from wherever the hand is. A throw asked before the last one's next flask came up takes it up now.
function flaskMotion.Throw(state: TState)
	state.ThrowAt = state.Clock
	state.FromHand = state.Hand
	state.FromTop = state.Top
	state.FromFace = state.Face
	if not state.IsHolding then
		state.IsHolding = true
		state.GrabbedAt = state.Clock
	end
end

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

-- Where the throw sends the hand and the flask now: (palm, top, face), torso space.
local function target(state: TState): (Vector3, Vector3, Vector3)
	local clock = state.Clock
	local sway = Vector3.new(
		math.sin(clock * Tune.SWAY_RATE * 2 * math.pi) * Tune.SWAY,
		math.sin(clock * Tune.SWAY_RATE * 1.3 * 2 * math.pi) * Tune.SWAY,
		0
	)
	local slosh = Vector3.new(math.sin(clock * Tune.SLOSH_RATE * 2 * math.pi) * Tune.SLOSH, 0, 0)
	local throwAt = state.ThrowAt
	if not throwAt then return Tune.REST_HAND + sway, Tune.REST_TOP + slosh, Tune.REST_FACE end

	local at = clock - throwAt
	local fromAt, hand, top, face = 0, state.FromHand, state.FromTop, state.FromFace
	for _, key in KEYS do
		if at < key.At then
			local share = smooth((at - fromAt) / (key.At - fromAt))
			return hand:Lerp(key.Hand, share), top:Lerp(key.Top, share), face:Lerp(key.Face, share)
		end
		fromAt, hand, top, face = key.At, key.Hand, key.Top, key.Face
	end

	state.ThrowAt = nil
	return Tune.REST_HAND + sway, Tune.REST_TOP + slosh, Tune.REST_FACE
end

local function turnToward(from: Vector3, to: Vector3, share: number): Vector3
	local mixed = from:Lerp(to, share)
	return if mixed.Magnitude > 1e-4 then mixed.Unit else to
end

-- Steps the clock: the hand's spring, the flask's turn, and whether a flask is in the hand (gone from the release to
-- the grab). Returns true the frame the flask leaves the hand.
function flaskMotion.Step(state: TState, dt: number): boolean
	local before = state.Clock
	state.Clock += dt
	local throwAt = state.ThrowAt
	local isReleased = false
	if throwAt then
		local from, to = before - throwAt, state.Clock - throwAt
		if from < RELEASE and to >= RELEASE then
			state.IsHolding = false
			isReleased = true
		end
		if not state.IsHolding and not isReleased and to >= GRAB then
			state.IsHolding = true
			state.GrabbedAt = state.Clock
		end
	end

	local hand, top, face = target(state)
	local steps = math.max(math.ceil(dt / (1 / 240)), 1)
	local h = dt / steps
	local rate = Tune.HAND_RATE
	for _ = 1, steps do
		state.HandSpeed += ((hand - state.Hand) * rate * rate - state.HandSpeed * 2 * Tune.HAND_DAMPING * rate) * h
		state.Hand += state.HandSpeed * h
	end

	local share = 1 - math.exp(-Tune.TURN_RATE * dt)
	state.Top = turnToward(state.Top, top.Unit, share)
	state.Face = turnToward(state.Face, face.Unit, share)
	return isReleased
end

-- The held frame (torso space): on the palm, -Z to the stopper, -X out of the tag's side.
function flaskMotion.Held(state: TState): CFrame
	local z = -state.Top
	local face = state.Face - z * state.Face:Dot(z)
	local x = if face.Magnitude > 1e-3 then -face.Unit else z:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(state.Hand, x, z:Cross(x), z)
end

-- A point of torso space as first person draws it, in the view's space (+X right, +Y up, -Z ahead).
function flaskMotion.FirstPerson(point: Vector3): Vector3
	local drawn = (point - Tune.FIRST_PERSON_EYE) * Tune.FIRST_PERSON_REACH + Tune.FIRST_PERSON_SHIFT
	return Vector3.new(drawn.X, drawn.Y, math.min(drawn.Z, -Tune.FIRST_PERSON_NEAREST))
end

-- The held frame as first person draws it (view space): its palm moved, its turn kept.
function flaskMotion.HeldFirstPerson(state: TState): CFrame
	local held = flaskMotion.Held(state)
	return CFrame.new(flaskMotion.FirstPerson(held.Position)) * held.Rotation
end

-- How lit the poison is now (EmissiveStrength).
function flaskMotion.Glow(state: TState): number
	local clock = state.Clock
	local glow = Tune.GLOW + Tune.GLOW_BREATH * math.sin(clock * Tune.GLOW_RATE * 2 * math.pi)
	return glow + Tune.NEW_GLOW * math.exp(-(clock - state.GrabbedAt) / Tune.NEW_GLOW_SECONDS)
end

return flaskMotion
