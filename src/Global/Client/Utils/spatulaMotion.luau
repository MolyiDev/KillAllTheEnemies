-- The Spatula's motion in code, sampled each frame (Animations.md 15: every path blends, nothing snaps): held up in
-- the right hand in front of the shoulder, its blade up and its face to the eyes, swaying a little; each swing a
-- smack across the front that leads with the blade's face, forehand (right to left) and backhand (left to right) in
-- turn, so a held stream of swings rocks back and forth; the flip a scoop from low that snaps up and over. A swing
-- is keys the hand is sent along (a quick draw back, a fast strike through the front, a slower recovery: recoveries
-- slower than strikes), and the hand rides a stiff spring after them, so a swing caught by the next one turns into it
-- instead of jumping. Pure: it owns no instance, so the game's body, the viewmodel and a preview pose the same numbers.
--
-- Spaces: torso space is the torso's CFrame on the aim's yaw (-Z ahead, +X right, +Y up), its middle the origin. The
-- held frame sits on the palm: -Z along the handle to the tip, +X out of the blade's face (the side that leads a
-- forehand), +Y across the blade.
local spatulaMotion = {}

local Tune = table.freeze({
	-- Studs from the palm to the tip and to the blade's middle (the model at its data's Length: the hand at a quarter
	-- of it from the hang ring, the blade the front half).
	TIP = 2.85,
	BLADE_MIDDLE = 1.95,
	-- At rest: where the palm is sent, where the tip points and the face looks, swaying this many studs at this rate.
	REST_HAND = Vector3.new(1.15, -0.45, -1.2),
	REST_TIP = Vector3.new(0.25, 1, -0.45),
	REST_FACE = Vector3.new(-0.35, 0, 1),
	SWAY = 0.05,
	SWAY_RATE = 0.5,
	-- The hand's spring (rate, radians a second; damping ratio) and how fast the blade turns after its keys (a share
	-- a second, exponential): stiff, so a strike keeps its speed, a little under critical so it carries through.
	HAND_RATE = 42,
	HAND_DAMPING = 0.72,
	TURN_RATE = 34,
	-- A swing's keys are laid out for this long between shots; a faster gun (a Fire Rate card) plays them faster.
	SWING_SECONDS = 0.6,
	-- First person: the eye over the torso's middle, and how the held frame is drawn there: the palm's place off the
	-- eye scaled by FIRST_PERSON_REACH and moved by FIRST_PERSON_SHIFT, so the swing crosses the screen low and the
	-- blade stands at the right of it at rest.
	FIRST_PERSON_EYE = Vector3.new(0, 1.5, 0),
	FIRST_PERSON_REACH = Vector3.new(1.05, 1, 1.35),
	FIRST_PERSON_SHIFT = Vector3.new(0.35, -0.45, -0.9),
	-- The polish's light (the mask's EmissiveStrength): a slow breath at rest, a flash at each strike fading in
	-- STRIKE_GLOW_SECONDS, climbing with the flip's charge and shimmering when the next swing is the flip.
	GLOW = 0.35,
	GLOW_BREATH = 0.15,
	GLOW_RATE = 0.8,
	STRIKE_GLOW = 2.2,
	STRIKE_GLOW_SECONDS = 0.22,
	CHARGE_GLOW = 1.1,
	FULL_SHIMMER = 0.6,
	FULL_SHIMMER_RATE = 9,
})
spatulaMotion.Tune = Tune

export type TSwingKind = "Fore" | "Back" | "Flip"

-- One key of a swing: when (a share of SWING_SECONDS), where the palm is sent, where the tip points and the face
-- looks (torso space, not unit).
type TKey = { At: number, Hand: Vector3, Tip: Vector3, Face: Vector3 }

-- Each swing's keys after the start; it begins from wherever the hand is. IMPACT is the share at which the blade is
-- through the middle of the front: when its effects are thrown.
local SWINGS: { [TSwingKind]: { TKey } } = table.freeze({
	Fore = {
		{
			At = 0.1,
			Hand = Vector3.new(1.75, 0.75, -0.35),
			Tip = Vector3.new(0.75, 0.55, 0.45),
			Face = Vector3.new(-1, 0, -0.5),
		},
		{
			At = 0.2,
			Hand = Vector3.new(0.45, 0.25, -1.75),
			Tip = Vector3.new(-0.2, 0.2, -1),
			Face = Vector3.new(-1, 0, 0.1),
		},
		{
			At = 0.3,
			Hand = Vector3.new(-0.75, -0.05, -1.15),
			Tip = Vector3.new(-1, 0.05, -0.35),
			Face = Vector3.new(-0.3, 0, 1),
		},
		{
			At = 0.75,
			Hand = Vector3.new(1.15, -0.45, -1.2),
			Tip = Vector3.new(0.25, 1, -0.45),
			Face = Vector3.new(-0.35, 0, 1),
		},
	},
	Back = {
		{
			At = 0.1,
			Hand = Vector3.new(-0.45, 0.7, -0.75),
			Tip = Vector3.new(-0.75, 0.6, 0.35),
			Face = Vector3.new(1, 0, -0.5),
		},
		{
			At = 0.2,
			Hand = Vector3.new(0.85, 0.2, -1.8),
			Tip = Vector3.new(0.25, 0.15, -1),
			Face = Vector3.new(1, 0, 0.1),
		},
		{
			At = 0.3,
			Hand = Vector3.new(1.9, -0.1, -0.85),
			Tip = Vector3.new(1, 0.05, -0.35),
			Face = Vector3.new(0.3, 0, 1),
		},
		{
			At = 0.75,
			Hand = Vector3.new(1.15, -0.45, -1.2),
			Tip = Vector3.new(0.25, 1, -0.45),
			Face = Vector3.new(-0.35, 0, 1),
		},
	},
	Flip = {
		{
			At = 0.12,
			Hand = Vector3.new(0.85, -1.25, -1.05),
			Tip = Vector3.new(0.05, -0.55, -1),
			Face = Vector3.new(0, 1, -0.2),
		},
		{
			At = 0.24,
			Hand = Vector3.new(0.7, 0.45, -1.95),
			Tip = Vector3.new(0, 0.6, -1),
			Face = Vector3.new(0, 0.8, 0.6),
		},
		{
			At = 0.36,
			Hand = Vector3.new(0.85, 1.35, -0.95),
			Tip = Vector3.new(0.1, 1, 0.35),
			Face = Vector3.new(0, -0.2, 1),
		},
		{
			At = 0.95,
			Hand = Vector3.new(1.15, -0.45, -1.2),
			Tip = Vector3.new(0.25, 1, -0.45),
			Face = Vector3.new(-0.35, 0, 1),
		},
	},
})
local IMPACT: { [TSwingKind]: number } = table.freeze({ Fore = 0.2, Back = 0.2, Flip = 0.24 })
-- The cut of each swing (shares of SWING_SECONDS): from the wind-up's end through the follow-through, the only time its
-- blade trails (the draw back and the way home do not).
local CUTS: { [TSwingKind]: Vector2 } = table.freeze({
	Fore = Vector2.new(0.1, 0.3),
	Back = Vector2.new(0.1, 0.3),
	Flip = Vector2.new(0.12, 0.36),
})

export type TState = {
	Clock: number,
	-- The swing playing (nil at rest), when it began, how fast its keys play (1 at SWING_SECONDS), and the keys it
	-- started from (where the hand and blade were).
	Kind: TSwingKind?,
	SwingAt: number,
	Pace: number,
	FromHand: Vector3,
	FromTip: Vector3,
	FromFace: Vector3,
	-- Forehand next (false: backhand).
	IsForeNext: boolean,
	-- The palm where its spring has it, its speed, and the blade's directions (unit).
	Hand: Vector3,
	HandSpeed: Vector3,
	Tip: Vector3,
	Face: Vector3,
	-- The flip's charge (0 to 1: swings since the last over the flip's count), and whether the next swing is it.
	Charge: number,
	IsFull: boolean,
	StruckAt: number,
}

function spatulaMotion.New(): TState
	return {
		Clock = 0,
		Kind = nil,
		SwingAt = -math.huge,
		Pace = 1,
		FromHand = Tune.REST_HAND,
		FromTip = Tune.REST_TIP.Unit,
		FromFace = Tune.REST_FACE.Unit,
		IsForeNext = true,
		Hand = Tune.REST_HAND,
		HandSpeed = Vector3.zero,
		Tip = Tune.REST_TIP.Unit,
		Face = Tune.REST_FACE.Unit,
		Charge = 0,
		IsFull = false,
		StruckAt = -math.huge,
	}
end

-- A swing begins: the flip when `isFlip`, else the next of forehand and backhand. `interval` is the seconds until the
-- next swing may come (the gun's FireInterval over its rate), so a faster gun plays its keys faster. Returns its kind.
function spatulaMotion.Swing(state: TState, isFlip: boolean, interval: number): TSwingKind
	local kind: TSwingKind = if isFlip then "Flip" elseif state.IsForeNext then "Fore" else "Back"
	if not isFlip then state.IsForeNext = not state.IsForeNext end
	state.Kind = kind
	state.SwingAt = state.Clock
	state.Pace = math.max(Tune.SWING_SECONDS / math.max(interval, 0.05), 1)
	state.FromHand = state.Hand
	state.FromTip = state.Tip
	state.FromFace = state.Face
	return kind
end

-- Seconds from a swing's start to its blade crossing the front, at the pace it plays.
function spatulaMotion.ImpactAfter(state: TState, kind: TSwingKind): number
	return IMPACT[kind] * Tune.SWING_SECONDS / state.Pace
end

-- Whether the blade is cutting now: from its swing's wind-up through its follow-through.
function spatulaMotion.IsCutting(state: TState): boolean
	local kind = state.Kind
	if not kind then return false end
	local cut = CUTS[kind :: TSwingKind]
	local at = (state.Clock - state.SwingAt) * state.Pace / Tune.SWING_SECONDS
	return at >= cut.X and at <= cut.Y
end

-- The flip's charge: `share` of the way (0 to 1) and whether the next swing is the flip.
function spatulaMotion.SetCharge(state: TState, share: number, isFull: boolean)
	state.Charge = share
	state.IsFull = isFull
end

-- The blade has met a body: its polish flares.
function spatulaMotion.Struck(state: TState)
	state.StruckAt = state.Clock
end

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

-- Where the swing sends the hand and the blade now: (palm, tip, face), torso space.
local function target(state: TState): (Vector3, Vector3, Vector3)
	local kind = state.Kind
	local sway = Vector3.new(
		math.sin(state.Clock * Tune.SWAY_RATE * 2 * math.pi) * Tune.SWAY,
		math.sin(state.Clock * Tune.SWAY_RATE * 1.3 * 2 * math.pi) * Tune.SWAY,
		0
	)
	if not kind then return Tune.REST_HAND + sway, Tune.REST_TIP, Tune.REST_FACE end

	local keys = SWINGS[kind :: TSwingKind]
	local at = (state.Clock - state.SwingAt) * state.Pace / Tune.SWING_SECONDS
	local fromAt, hand, tip, face = 0, state.FromHand, state.FromTip, state.FromFace
	for _, key in keys do
		if at < key.At then
			local share = smooth((at - fromAt) / (key.At - fromAt))
			return hand:Lerp(key.Hand, share), tip:Lerp(key.Tip, share), face:Lerp(key.Face, share)
		end
		fromAt, hand, tip, face = key.At, key.Hand, key.Tip, key.Face
	end

	-- Played out: back at rest (IsCutting and the next swing read it).
	state.Kind = nil
	return Tune.REST_HAND + sway, Tune.REST_TIP, Tune.REST_FACE
end

-- `from` turned toward `to` (both unit) by `share`, through their plane.
local function turnToward(from: Vector3, to: Vector3, share: number): Vector3
	local mixed = from:Lerp(to, share)
	return if mixed.Magnitude > 1e-4 then mixed.Unit else to
end

function spatulaMotion.Step(state: TState, dt: number)
	state.Clock += dt
	local hand, tip, face = target(state)

	-- The hand's spring, stepped finely so a long frame never flies off.
	local steps = math.max(math.ceil(dt / (1 / 240)), 1)
	local h = dt / steps
	local rate = Tune.HAND_RATE
	for _ = 1, steps do
		state.HandSpeed += ((hand - state.Hand) * rate * rate - state.HandSpeed * 2 * Tune.HAND_DAMPING * rate) * h
		state.Hand += state.HandSpeed * h
	end

	local share = 1 - math.exp(-Tune.TURN_RATE * dt)
	state.Tip = turnToward(state.Tip, tip.Unit, share)
	state.Face = turnToward(state.Face, face.Unit, share)
end

-- The held frame (torso space): on the palm, -Z to the tip, +X out of the face.
function spatulaMotion.Held(state: TState): CFrame
	local z = -state.Tip
	local face = state.Face - z * state.Face:Dot(z)
	local x = if face.Magnitude > 1e-3 then face.Unit else z:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(state.Hand, x, z:Cross(x), z)
end

-- A point of the held frame (torso space) as first person draws it, in the view's space (+X right, +Y up, -Z ahead).
function spatulaMotion.FirstPerson(point: Vector3): Vector3
	return (point - Tune.FIRST_PERSON_EYE) * Tune.FIRST_PERSON_REACH + Tune.FIRST_PERSON_SHIFT
end

-- The held frame as first person draws it (view space): its palm moved, its turn kept.
function spatulaMotion.HeldFirstPerson(state: TState): CFrame
	local held = spatulaMotion.Held(state)
	return CFrame.new(spatulaMotion.FirstPerson(held.Position)) * held.Rotation
end

-- How lit the polish is now (EmissiveStrength).
function spatulaMotion.Glow(state: TState): number
	local clock = state.Clock
	local glow = Tune.GLOW + Tune.GLOW_BREATH * math.sin(clock * Tune.GLOW_RATE * 2 * math.pi)
	glow += Tune.STRIKE_GLOW * math.exp(-(clock - state.StruckAt) / Tune.STRIKE_GLOW_SECONDS)
	glow += Tune.CHARGE_GLOW * state.Charge * state.Charge
	if state.IsFull then
		glow += Tune.FULL_SHIMMER * (0.5 + 0.5 * math.sin(clock * Tune.FULL_SHIMMER_RATE * 2 * math.pi))
	end
	return glow
end

return spatulaMotion
