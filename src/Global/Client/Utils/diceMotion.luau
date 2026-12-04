-- The Dice Cup's shot in code, sampled each frame (Animations.md 15 and 22: keys and a spring, nothing snaps): the cup
-- held mouth up in the right hand before the chest, its two dice showing in the mouth and clattering in it now and
-- then; each shot a hard shake (the cup jerked side to side, the dice rattling in it) cocked up and back, then a slam
-- forward and down that tips the mouth at the aim, the dice leaving it at the release key (DiceCore RELEASE, so every
-- side starts the toss on the same beat); held out a moment, the cup comes back mouth up as two new dice drop into it.
-- A shot asked before they are in fills it at once. Pure: it owns no instance, so the game's body, the viewmodel and a
-- preview pose the same numbers.
--
-- Spaces: torso space is the torso's CFrame on the aim's yaw (-Z ahead, +X right, +Y up), its middle the origin. The
-- held frame sits on the cup's middle line at its grip: -Z out of the mouth (the model's own: buildGunTool's Handle),
-- +X out of the side facing the way `Face` says.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DiceCore = require(ReplicatedStorage.GlobalShared.Core.DiceCore)

local diceMotion = {}

local Tune = table.freeze({
	-- Where the fist closes on the cup, in the held frame: on its wall (0.62 studs off its middle line: the cup is 1.6
	-- studs across, an R6 fist a stud, so the fist sinks into its wall as fingers round it would), on the side that
	-- faces the shoulder at rest. Fixed to the cup as a hand is: worked out each frame as the wall's point nearest the
	-- shoulder, it slid round the cup as the mouth swung through the arm's line, the arm turning 11 degrees in a frame
	-- on the way back up (2026-12-03).
	GRIP = Vector3.new(0.29, 0.55, 0),
	-- At rest: where the cup's middle is sent (before the chest, a little right: the fist 1.55 studs from the shoulder
	-- joint, a rigid R6 arm's reach), where its mouth points (up, tipped toward the eye so the dice show) and the way
	-- its seal looks; swaying this many studs at this rate.
	REST_HAND = Vector3.new(0.75, -0.05, -2.05),
	REST_TOP = Vector3.new(-0.08, 1, 0.22),
	REST_FACE = Vector3.new(1, 0, 0.35),
	SWAY = 0.035,
	SWAY_RATE = 0.35,
	-- The hand's spring (rate, radians a second; damping ratio) and how fast the cup turns after its keys (a share a
	-- second, exponential). The fist rides the cup, so the cup's turn swings the arm: at 30 the slam's tip turned the
	-- cup 34 degrees in a frame and the arm 11 (a snap); at 12 the arm turns at most 4 a frame (2026-12-03).
	HAND_RATE = 40,
	HAND_DAMPING = 0.6,
	TURN_RATE = 12,
	-- The shake: jerked side to side SHAKE_HZ times a second for SHAKE_SECONDS, this far each way (studs; the cup's
	-- mouth swinging SHAKE_TILT radians with it), fading in and out so it never starts or stops on a jump.
	SHAKE_HZ = 10,
	SHAKE_SECONDS = 0.17,
	SHAKE_SWING = Vector3.new(0.26, 0.09, 0.05),
	SHAKE_TILT = 0.42,
	-- The dice in the cup: rattling this far (studs, in the cup's space) and this much (radians) at the shake's height;
	-- now and then at rest a clatter (CLATTER_EVERY apart, give or take CLATTER_JITTER) of CLATTER at its height, dying
	-- over CLATTER_SECONDS.
	RATTLE = 0.075,
	RATTLE_TURN = 0.45,
	CLATTER = 0.35,
	CLATTER_EVERY = 2.6,
	CLATTER_JITTER = 1.1,
	CLATTER_SECONDS = 0.28,
	-- The new dice drop into the mouth from this far over it, landing with a little hop.
	REFILL_DROP = 1.3,
	-- First person's fist: the third-person grip (the hold liked as it was), moved FIRST_PERSON_GRIP_OUT further off the
	-- cup's line and FIRST_PERSON_GRIP_DOWN toward its foot. First person's arm is a block as thick as the cup there, so
	-- on the grip itself its end showed inside the rim once the cup tipped at the aim (2026-12-03); a grip on the side
	-- toward the shoulder instead put the arm over the mouth all the time, and was sent back.
	FIRST_PERSON_GRIP_OUT = 0.3,
	FIRST_PERSON_GRIP_DOWN = 0.3,
	-- First person: the eye over the torso's middle, and how the held frame is drawn there (the cup's place off the
	-- eye scaled by FIRST_PERSON_REACH and moved by FIRST_PERSON_SHIFT): at rest low on the right, looked down into,
	-- never nearer the eye than FIRST_PERSON_NEAREST. The copy is drawn at full size (its parts ride the held tool's
	-- own Welds), so it is kept small by distance.
	FIRST_PERSON_EYE = Vector3.new(0, 1.5, 0),
	FIRST_PERSON_REACH = Vector3.new(1.3, 1.15, 1.5),
	FIRST_PERSON_SHIFT = Vector3.new(1.05, -0.95, -2.2),
	FIRST_PERSON_NEAREST = 3.4,
	-- The gold's light (the mask's EmissiveStrength): a slow breath at rest, a flare at the slam and as the new dice
	-- land, fading over FLARE_SECONDS.
	GLOW = 0.45,
	GLOW_BREATH = 0.18,
	GLOW_RATE = 0.7,
	SLAM_GLOW = 2.4,
	FULL_GLOW = 1.4,
	FLARE_SECONDS = 0.22,
})
diceMotion.Tune = Tune

-- One key of a shot: when (seconds after the shot is asked), where the cup's middle is sent, where its mouth points
-- and its seal looks (torso space, not unit).
type TKey = { At: number, Hand: Vector3, Top: Vector3, Face: Vector3 }

-- The shot's keys after the start; it begins from wherever the hand is. The dice leave at RELEASE; the new ones drop in
-- from GROW to WHOLE.
local RELEASE = DiceCore.Tune.RELEASE
local GROW = 0.4
local WHOLE = 0.6
local KEYS: { TKey } = table.freeze({
	-- Cocked up and back through the shake, the mouth tipped back toward the shoulder.
	{
		At = 0.11,
		Hand = Vector3.new(0.9, 0.3, -2.0),
		Top = Vector3.new(0.05, 1, 0.55),
		Face = Vector3.new(1, 0, 0.2),
	},
	-- The slam: thrust out and down toward the aim, the mouth at it and a little down.
	{
		At = RELEASE,
		Hand = Vector3.new(0.5, 0.05, -2.4),
		Top = Vector3.new(0, -0.3, -1),
		Face = Vector3.new(1, 0, 0),
	},
	-- Followed through, a moment held out.
	{ At = 0.34, Hand = Vector3.new(0.55, -0.1, -2.3), Top = Vector3.new(0, -0.45, -1), Face = Vector3.new(1, 0, 0) },
	-- Back, mouth up, as the new dice drop in.
	{ At = 0.5, Hand = Vector3.new(0.75, 0.05, -2.0), Top = Vector3.new(-0.05, 1, 0.1), Face = Vector3.new(1, 0, 0.3) },
	{ At = 0.7, Hand = Tune.REST_HAND, Top = Tune.REST_TOP, Face = Tune.REST_FACE },
})
local STILL: TKey = table.freeze({ At = 0, Hand = Vector3.zero, Top = Vector3.zero, Face = Vector3.zero })

export type TState = {
	Clock: number,
	-- When the shot playing began (nil at rest), and the keys it started from (where the cup was).
	ShotAt: number?,
	FromHand: Vector3,
	FromTop: Vector3,
	FromFace: Vector3,
	-- The cup's middle where its spring has it, its speed, and its directions (unit).
	Hand: Vector3,
	HandSpeed: Vector3,
	Top: Vector3,
	Face: Vector3,
	-- Whether the dice are in the cup, how far the new ones have dropped in (0 to 1), when they last landed (the
	-- flare), when the last slam was, and the next idle clatter and the last.
	IsHolding: boolean,
	Grown: number,
	WholeAt: number,
	SlamAt: number,
	ClatterAt: number,
	NextClatterAt: number,
	-- How hard the dice rattle now (0 to 1), and the shake's sideways swing now (studs), for the dice's lag.
	Rattle: number,
	Swing: number,
}

function diceMotion.New(): TState
	return {
		Clock = 0,
		ShotAt = nil,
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
		SlamAt = -math.huge,
		ClatterAt = -math.huge,
		NextClatterAt = Tune.CLATTER_EVERY,
		Rattle = 0,
		Swing = 0,
	}
end

-- A shot begins from wherever the cup is. One asked before the last one's new dice were in puts them in now.
function diceMotion.Shoot(state: TState)
	state.ShotAt = state.Clock
	state.FromHand = state.Hand
	state.FromTop = state.Top
	state.FromFace = state.Face
	if not state.IsHolding then
		state.IsHolding = true
		state.Grown = 1
		state.WholeAt = state.Clock
	end
end

-- Key `index` of the shot playing, the 0th where it started.
local function keyOf(state: TState, index: number): TKey
	if index == 0 then return { At = 0, Hand = state.FromHand, Top = state.FromTop, Face = state.FromFace } end
	return KEYS[index]
end

-- How fast the shot goes through key `index` (a key's shape, per second): the mean of its two sides' slopes, still at
-- the start and at rest. Eased to a stop at every key, the slam stopped dead on its release and set off again, the arm
-- jumping 11 degrees in a frame (2026-12-03): through a key it keeps its speed, as a thrown arm does.
local function slopeAt(state: TState, index: number): TKey
	if index == 0 or index == #KEYS then return STILL end
	local before, key, after = keyOf(state, index - 1), KEYS[index], KEYS[index + 1]
	local into, out = key.At - before.At, after.At - key.At
	return {
		At = key.At,
		Hand = ((key.Hand - before.Hand) / into + (after.Hand - key.Hand) / out) / 2,
		Top = ((key.Top - before.Top) / into + (after.Top - key.Top) / out) / 2,
		Face = ((key.Face - before.Face) / into + (after.Face - key.Face) / out) / 2,
	}
end

-- A cubic from `from` to `to` leaving at `fromSlope` and arriving at `toSlope` (per second), `share` of `span` seconds.
local function hermite(from: Vector3, to: Vector3, fromSlope: Vector3, toSlope: Vector3, share: number, span: number)
	local s2, s3 = share * share, share * share * share
	return from * (2 * s3 - 3 * s2 + 1)
		+ fromSlope * (span * (s3 - 2 * s2 + share))
		+ to * (-2 * s3 + 3 * s2)
		+ toSlope * (span * (s3 - s2))
end

-- The shake's strength `at` seconds into a shot: up and down on a sine's hump, so it never starts on a jump.
local function shakeEnvelope(at: number): number
	if at <= 0 or at >= Tune.SHAKE_SECONDS then return 0 end
	return math.sin(at / Tune.SHAKE_SECONDS * math.pi)
end

-- Where the shot sends the cup now: (middle, mouth, seal), torso space.
local function target(state: TState): (Vector3, Vector3, Vector3)
	local clock = state.Clock
	local sway = Vector3.new(
		math.sin(clock * Tune.SWAY_RATE * 2 * math.pi) * Tune.SWAY,
		math.sin(clock * Tune.SWAY_RATE * 1.3 * 2 * math.pi) * Tune.SWAY,
		0
	)
	local shotAt = state.ShotAt
	if not shotAt then return Tune.REST_HAND + sway, Tune.REST_TOP, Tune.REST_FACE end

	local at = clock - shotAt
	local count = #KEYS
	if at >= KEYS[count].At then
		state.ShotAt = nil
		return Tune.REST_HAND + sway, Tune.REST_TOP, Tune.REST_FACE
	end
	local index = 1
	while KEYS[index].At <= at do
		index += 1
	end
	local before, after = keyOf(state, index - 1), KEYS[index]
	local span = after.At - before.At
	local share = (at - before.At) / span
	local beforeSlope, afterSlope = slopeAt(state, index - 1), slopeAt(state, index)
	return hermite(before.Hand, after.Hand, beforeSlope.Hand, afterSlope.Hand, share, span),
		hermite(before.Top, after.Top, beforeSlope.Top, afterSlope.Top, share, span),
		hermite(before.Face, after.Face, beforeSlope.Face, afterSlope.Face, share, span)
end

local function turnToward(from: Vector3, to: Vector3, share: number): Vector3
	local mixed = from:Lerp(to, share)
	return if mixed.Magnitude > 1e-4 then mixed.Unit else to
end

-- Steps the clock: the hand's spring with the shake on it, the cup's turn, the dice's rattle, and whether the dice are
-- in the cup (gone from the release, dropping in from GROW, in at WHOLE). Returns true the frame the dice leave, and
-- true as second answer the frame the new ones land.
function diceMotion.Step(state: TState, dt: number): (boolean, boolean)
	local before = state.Clock
	state.Clock += dt
	local clock = state.Clock
	local shotAt = state.ShotAt
	local isReleased, isWhole = false, false
	local shake = 0
	if shotAt then
		local from, to = before - shotAt, clock - shotAt
		if from < RELEASE and to >= RELEASE then
			state.IsHolding = false
			state.Grown = 0
			state.SlamAt = clock
			isReleased = true
		end
		if not state.IsHolding and not isReleased then
			state.Grown = math.clamp((to - GROW) / (WHOLE - GROW), 0, 1)
			if to >= WHOLE then
				state.IsHolding = true
				state.Grown = 1
				state.WholeAt = clock
				isWhole = true
			end
		end
		shake = shakeEnvelope(to)
	end
	-- Now and then at rest the dice clatter on their own.
	if not shotAt and state.IsHolding and clock >= state.NextClatterAt then
		state.ClatterAt = clock
		local wobble = math.sin(clock * 12.9898) * 43758.5453
		state.NextClatterAt = clock + Tune.CLATTER_EVERY + Tune.CLATTER_JITTER * (2 * (wobble - math.floor(wobble)) - 1)
	end

	local hand, top, face = target(state)
	local swing = math.sin((clock - (shotAt or clock)) * Tune.SHAKE_HZ * 2 * math.pi) * shake
	state.Swing = swing
	hand += Tune.SHAKE_SWING * Vector3.new(swing, math.abs(swing), -swing)
	local right = Vector3.new(1, 0, 0)
	top += right * (swing * Tune.SHAKE_TILT)
	local clatter = Tune.CLATTER * math.exp(-(clock - state.ClatterAt) / Tune.CLATTER_SECONDS * 3)
	state.Rattle = math.max(shake, if clock - state.ClatterAt < Tune.CLATTER_SECONDS then clatter else 0)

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
	return isReleased, isWhole
end

-- The held frame (torso space): on the cup's middle line at its grip, -Z out of the mouth, +X toward its seal's look.
function diceMotion.Held(state: TState): CFrame
	local z = -state.Top
	local face = state.Face - z * state.Face:Dot(z)
	local x = if face.Magnitude > 1e-3 then face.Unit else Vector3.yAxis:Cross(z).Unit
	return CFrame.fromMatrix(state.Hand, x, z:Cross(x), z)
end

-- Die `index`'s rattle in the cup now, in the Handle's space: how far it is knocked and how much it is turned (about
-- each axis, radians). Each die on its own beat, so they never move as one.
function diceMotion.Rattle(state: TState, index: number): (Vector3, Vector3)
	local rattle = state.Rattle
	if rattle <= 1e-3 then return Vector3.zero, Vector3.zero end
	local t = state.Clock * (if index == 1 then 1 else 1.37) + index * 1.9
	local knock = Vector3.new(math.sin(t * 61), math.sin(t * 47 + 1.1), math.sin(t * 53 + 2.3))
	local turn = Vector3.new(math.sin(t * 43 + 0.4), math.sin(t * 59 + 2.7), math.sin(t * 37 + 1.6))
	return knock * Tune.RATTLE * rattle, turn * Tune.RATTLE_TURN * rattle
end

-- How far over its seat a new die is as it drops in (studs along the mouth), `grown` of the way: falling, then a little
-- hop as it lands.
function diceMotion.Drop(grown: number): number
	if grown >= 1 then return 0 end
	local fall = 1 - math.min(grown / 0.75, 1)
	if grown < 0.75 then return Tune.REFILL_DROP * fall * fall end
	local hop = (grown - 0.75) / 0.25
	return 0.12 * math.sin(hop * math.pi)
end

-- Where the fist closes on a cup held at `held` (any space): its grip, turning with the cup.
function diceMotion.Fist(held: CFrame): Vector3
	return held * Tune.GRIP
end

-- Where first person's fist closes on a cup drawn at `held` (view space): its grip, out past the wall and down.
function diceMotion.FistFirstPerson(held: CFrame): Vector3
	local grip = Tune.GRIP
	local out = grip.Unit * (grip.Magnitude + Tune.FIRST_PERSON_GRIP_OUT)
	return held * (out + Vector3.zAxis * Tune.FIRST_PERSON_GRIP_DOWN)
end

-- A point of torso space as first person draws it, in the view's space (+X right, +Y up, -Z ahead).
function diceMotion.FirstPerson(point: Vector3): Vector3
	local drawn = (point - Tune.FIRST_PERSON_EYE) * Tune.FIRST_PERSON_REACH + Tune.FIRST_PERSON_SHIFT
	return Vector3.new(drawn.X, drawn.Y, math.min(drawn.Z, -Tune.FIRST_PERSON_NEAREST))
end

-- The held frame as first person draws it (view space): its middle moved, its turn kept.
function diceMotion.HeldFirstPerson(state: TState): CFrame
	local held = diceMotion.Held(state)
	return CFrame.new(diceMotion.FirstPerson(held.Position)) * held.Rotation
end

-- How lit the gold is now (EmissiveStrength).
function diceMotion.Glow(state: TState): number
	local clock = state.Clock
	local glow = Tune.GLOW + Tune.GLOW_BREATH * math.sin(clock * Tune.GLOW_RATE * 2 * math.pi)
	glow += Tune.SLAM_GLOW * math.exp(-(clock - state.SlamAt) / Tune.FLARE_SECONDS)
	glow += Tune.FULL_GLOW * math.exp(-(clock - state.WholeAt) / Tune.FLARE_SECONDS)
	return glow
end

return diceMotion
