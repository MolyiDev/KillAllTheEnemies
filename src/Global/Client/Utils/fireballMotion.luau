-- The Fireball's cast in code, sampled each frame (Animations.md 15 and 22: keys and a spring, nothing snaps): a ball of
-- fire floating over the open right palm before the belly, bobbing over it; each cast a short draw back by the shoulder
-- and a push straight out at shoulder height, the ball leaving the palm at the release key (FireballCore RELEASE, so
-- every side starts its flight on the same beat), the open hand held out a moment after it, then coming back palm up
-- as a new ball grows in it. A cast caught before the new ball is whole grows it at once. Pure: it owns no instance, so
-- the game's body, the viewmodel and a preview pose the same numbers.
--
-- Spaces: torso space is the torso's CFrame on the aim's yaw (-Z ahead, +X right, +Y up), its middle the origin. The
-- held frame sits on the palm: -Z up through the ball to its main flame (the model's own: buildGunTool's Handle), -X
-- out of the side that faces the eyes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FireballCore = require(ReplicatedStorage.GlobalShared.Core.FireballCore)

local fireballMotion = {}

local Tune = table.freeze({
	-- Studs from the palm to the ball's middle (the model at its data's Length, 0.2 studs a unit: the palm 3.5 units
	-- under the middle).
	BALL = 0.7,
	-- At rest: where the palm is sent (the forearm out ahead, nearly level), where the ball's top points and its face
	-- looks, swaying this many studs at this rate, and the ball bobbing this far over the palm at BOB_RATE.
	REST_HAND = Vector3.new(1.05, 0.1, -1.5),
	REST_TOP = Vector3.new(-0.08, 1, 0.12),
	REST_FACE = Vector3.new(-0.5, 0, 1),
	SWAY = 0.04,
	SWAY_RATE = 0.4,
	BOB = 0.09,
	BOB_RATE = 0.9,
	-- The hand's spring (rate, radians a second; damping ratio) and how fast the ball turns after its keys (a share a
	-- second, exponential).
	HAND_RATE = 46,
	HAND_DAMPING = 0.62,
	TURN_RATE = 26,
	-- A rigid R6 arm has no wrist: with the palm up, the ball sits on top of the forearm this far up off its line
	-- (half its thickness and a hair) and this far back from the fist, or it is drawn inside the arm; with the palm
	-- pushed out along the arm, on the fist's end.
	ON_ARM_UP = 0.55,
	ON_ARM_BACK = 0.45,
	-- First person: the eye over the torso's middle, and how the held frame is drawn there (the palm's place off the
	-- eye scaled by FIRST_PERSON_REACH and moved by FIRST_PERSON_SHIFT): at rest low on the right 6 studs out, the push
	-- toward the middle, never nearer the eye than FIRST_PERSON_NEAREST. The copy is drawn at full size (its parts
	-- ride the held tool's own Welds), so it is kept small by distance: 3.7 studs out, the ball and its flames stood
	-- half the screen tall over the crosshair.
	FIRST_PERSON_EYE = Vector3.new(0, 1.5, 0),
	FIRST_PERSON_REACH = Vector3.new(1.3, 1.1, 1.6),
	FIRST_PERSON_SHIFT = Vector3.new(1.3, -0.66, -3.6),
	FIRST_PERSON_NEAREST = 4.5,
	-- First person's right arm is placed by its hand point, as ViewmodelController draws the Cast hold's: from its
	-- Right shoulder, 1.8 studs thick (ARM_THICKNESS at the Grip's 6 studs) and shifted 0.435 off the ball, so its face
	-- is 0.465 off its hand line and its end 0.31 past its hand point (PLACED_ARM_REACH times Reach). The palm sits 0.05
	-- over that face (ON_ARM_UP's) and as far back from its end as ON_ARM_BACK is on a body's arm, for its thickness.
	FIRST_PERSON_SHOULDER = Vector3.new(1.9, -2.6, 0.6),
	FIRST_PERSON_ARM_UP = 0.515,
	FIRST_PERSON_ARM_BACK = 0.81,
	FIRST_PERSON_ARM_PAST = 0.31,
	-- The fire's light (the mask's EmissiveStrength): a flicker round GLOW (two waves and a quick shiver, never a
	-- repeat), a flare as a new ball is whole, and a surge at the push.
	GLOW = 1.4,
	GLOW_FLICKER = 0.35,
	NEW_GLOW = 3.5,
	NEW_GLOW_SECONDS = 0.25,
	PUSH_GLOW = 2.5,
	-- The flames' turn about the ball (radians a second), whipped up by the push and easing back.
	SPIN = 2.4,
	PUSH_SPIN = 14,
	PUSH_SPIN_SECONDS = 0.35,
})
fireballMotion.Tune = Tune

-- One key of a cast: when (seconds after the cast is asked), where the palm is sent, where the ball's top points and
-- its face looks (torso space, not unit).
type TKey = { At: number, Hand: Vector3, Top: Vector3, Face: Vector3 }

-- The cast's keys after the start; it begins from wherever the hand is. The ball leaves the palm at RELEASE; the new
-- one grows from GROW to WHOLE.
local RELEASE = FireballCore.Tune.RELEASE
local GROW = 0.22
local WHOLE = 0.5
local KEYS: { TKey } = table.freeze({
	-- Drawn back by the shoulder, the ball turned up and back over the wrist.
	{
		At = 0.05,
		Hand = Vector3.new(1.35, 0.15, -0.55),
		Top = Vector3.new(0.1, 1, 0.45),
		Face = Vector3.new(-1, 0, 0.6),
	},
	-- The push: the arm straight out at the shoulder's height toward the aim, the palm to the front, the ball ahead.
	{
		At = RELEASE,
		Hand = Vector3.new(0.55, 0.5, -2.1),
		Top = Vector3.new(-0.05, 0.25, -1),
		Face = Vector3.new(-1, 0, 0),
	},
	-- Held out a moment, open.
	{ At = 0.24, Hand = Vector3.new(0.6, 0.35, -2.0), Top = Vector3.new(0, 0.5, -1), Face = Vector3.new(-1, 0, 0) },
	-- Back to the belly, palm up, as the new ball grows in it.
	{ At = 0.46, Hand = Vector3.new(0.95, -0.2, -1.4), Top = Vector3.new(-0.05, 1, 0), Face = Vector3.new(-0.6, 0, 1) },
	{ At = 0.62, Hand = Tune.REST_HAND, Top = Tune.REST_TOP, Face = Tune.REST_FACE },
})

export type TState = {
	Clock: number,
	-- When the cast playing began (nil at rest), and the keys it started from (where the hand and ball were).
	CastAt: number?,
	FromHand: Vector3,
	FromTop: Vector3,
	FromFace: Vector3,
	-- The palm where its spring has it, its speed, and the ball's directions (unit).
	Hand: Vector3,
	HandSpeed: Vector3,
	Top: Vector3,
	Face: Vector3,
	-- Whether a whole ball is over the palm, how grown the next one is (0 to 1), when the last was whole (the flare),
	-- and when the last push was (the surge).
	IsHolding: boolean,
	Grown: number,
	WholeAt: number,
	PushedAt: number,
	-- The flames' turn about the ball, radians.
	Spin: number,
}

function fireballMotion.New(): TState
	return {
		Clock = 0,
		CastAt = nil,
		FromHand = Tune.REST_HAND,
		FromTop = Tune.REST_TOP.Unit,
		FromFace = Tune.REST_FACE.Unit,
		Hand = Tune.REST_HAND,
		HandSpeed = Vector3.zero,
		Top = Tune.REST_TOP.Unit,
		Face = Tune.REST_FACE.Unit,
		IsHolding = true,
		Grown = 1,
		WholeAt = -math.huge,
		PushedAt = -math.huge,
		Spin = 0,
	}
end

-- A cast begins from wherever the hand is. One asked before the last one's new ball was whole makes it whole now.
function fireballMotion.Cast(state: TState)
	state.CastAt = state.Clock
	state.FromHand = state.Hand
	state.FromTop = state.Top
	state.FromFace = state.Face
	if not state.IsHolding then
		state.IsHolding = true
		state.Grown = 1
		state.WholeAt = state.Clock
	end
end

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

-- Where the cast sends the hand and the ball now: (palm, top, face), torso space.
local function target(state: TState): (Vector3, Vector3, Vector3)
	local clock = state.Clock
	local sway = Vector3.new(
		math.sin(clock * Tune.SWAY_RATE * 2 * math.pi) * Tune.SWAY,
		math.sin(clock * Tune.SWAY_RATE * 1.3 * 2 * math.pi) * Tune.SWAY,
		0
	)
	local castAt = state.CastAt
	if not castAt then return Tune.REST_HAND + sway, Tune.REST_TOP, Tune.REST_FACE end

	local at = clock - castAt
	local fromAt, hand, top, face = 0, state.FromHand, state.FromTop, state.FromFace
	for _, key in KEYS do
		if at < key.At then
			local share = smooth((at - fromAt) / (key.At - fromAt))
			return hand:Lerp(key.Hand, share), top:Lerp(key.Top, share), face:Lerp(key.Face, share)
		end
		fromAt, hand, top, face = key.At, key.Hand, key.Top, key.Face
	end

	state.CastAt = nil
	return Tune.REST_HAND + sway, Tune.REST_TOP, Tune.REST_FACE
end

local function turnToward(from: Vector3, to: Vector3, share: number): Vector3
	local mixed = from:Lerp(to, share)
	return if mixed.Magnitude > 1e-4 then mixed.Unit else to
end

-- Steps the clock: the hand's spring, the ball's turn, the flames' spin, and whether a whole ball is over the palm (gone
-- from the release, growing from GROW, whole at WHOLE). Returns true the frame the ball leaves the palm, and true as
-- second answer the frame a new one is whole.
function fireballMotion.Step(state: TState, dt: number): (boolean, boolean)
	local before = state.Clock
	state.Clock += dt
	local castAt = state.CastAt
	local isReleased, isWhole = false, false
	if castAt then
		local from, to = before - castAt, state.Clock - castAt
		if from < RELEASE and to >= RELEASE then
			state.IsHolding = false
			state.Grown = 0
			state.PushedAt = state.Clock
			isReleased = true
		end
		if not state.IsHolding and not isReleased then
			state.Grown = math.clamp((to - GROW) / (WHOLE - GROW), 0, 1)
			if to >= WHOLE then
				state.IsHolding = true
				state.Grown = 1
				state.WholeAt = state.Clock
				isWhole = true
			end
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

	local whip = math.exp(-(state.Clock - state.PushedAt) / Tune.PUSH_SPIN_SECONDS)
	state.Spin = (state.Spin + (Tune.SPIN + Tune.PUSH_SPIN * whip) * dt) % (2 * math.pi)
	return isReleased, isWhole
end

-- The held frame (torso space): on the palm, -Z up through the ball, -X out of the side facing the eyes.
function fireballMotion.Held(state: TState): CFrame
	local z = -state.Top
	local face = state.Face - z * state.Face:Dot(z)
	local x = if face.Magnitude > 1e-3 then -face.Unit else z:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(state.Hand, x, z:Cross(x), z)
end

-- How far the ball floats over its rest on the palm now (studs, along its top): a slow bob that never stops, so the
-- ball never jumps when a cast begins or ends.
function fireballMotion.Float(state: TState): number
	return Tune.BOB * (0.5 + 0.5 * math.sin(state.Clock * Tune.BOB_RATE * 2 * math.pi))
end

-- Where the palm goes on a rigid arm whose hand end is at `handEnd`, reaching from `shoulder`, with the ball's top
-- along `top` (any space, all three in it): on the forearm's top near the fist when the palm is up, on the fist's end
-- when it pushes along the arm, between in between.
function fireballMotion.PalmOnArm(handEnd: Vector3, shoulder: Vector3, top: Vector3): Vector3
	local reach = handEnd - shoulder
	if reach.Magnitude < 1e-3 then return handEnd end
	local along = reach.Unit
	local lift = top - along * top:Dot(along)
	if lift.Magnitude < 1e-3 then return handEnd end
	local across = 1 - math.clamp(top:Dot(along), 0, 1)
	return handEnd + (lift.Unit * Tune.ON_ARM_UP - along * Tune.ON_ARM_BACK) * across
end

-- A point of torso space as first person draws it, in the view's space (+X right, +Y up, -Z ahead).
function fireballMotion.FirstPerson(point: Vector3): Vector3
	local drawn = (point - Tune.FIRST_PERSON_EYE) * Tune.FIRST_PERSON_REACH + Tune.FIRST_PERSON_SHIFT
	return Vector3.new(drawn.X, drawn.Y, math.min(drawn.Z, -Tune.FIRST_PERSON_NEAREST))
end

-- The held frame as first person draws it (view space): its palm moved, its turn kept.
function fireballMotion.HeldFirstPerson(state: TState): CFrame
	local held = fireballMotion.Held(state)
	return CFrame.new(fireballMotion.FirstPerson(held.Position)) * held.Rotation
end

-- Where first person's right hand point goes for the held frame `held` (view space, HeldFirstPerson's): PalmOnArm the
-- other way round, so the ball sits on the fist's face when the palm is up and on its end when it pushes along the arm.
function fireballMotion.HandFirstPerson(held: CFrame): Vector3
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

-- How lit the fire is now (EmissiveStrength).
function fireballMotion.Glow(state: TState): number
	local clock = state.Clock
	local flicker = 0.55 * math.sin(clock * 7.3) + 0.3 * math.sin(clock * 13.1 + 1.7) + 0.15 * math.sin(clock * 29.7)
	local glow = Tune.GLOW + Tune.GLOW_FLICKER * flicker
	-- Brightening through the draw back to the release, as if stoked.
	local castAt = state.CastAt
	local stoke = if castAt and state.IsHolding then math.min((clock - castAt) / RELEASE, 1) else 0
	return glow + Tune.NEW_GLOW * math.exp(-(clock - state.WholeAt) / Tune.NEW_GLOW_SECONDS) + Tune.PUSH_GLOW * stoke
end

return fireballMotion
