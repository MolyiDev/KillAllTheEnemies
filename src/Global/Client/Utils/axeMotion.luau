-- The Double Axe's motion in code, sampled each frame (Animations.md 31, Viewmodel.md 20): the carry, and each swing of
-- its combo (AxeCore.Kind), a full sweep to the left, one back to the right, and the slam. Two tracks run on one clock
-- and land on the same beats: the body's (KEYS, in torso space: both rigid arms on the haft, the torso's twist, lean
-- and drop for BodyPoseController.SwingOf) and first person's (VIEW_KEYS, authored on the screen: the camera never
-- turns or leans with the torso, so the body's pose seen from the eye is not a swing). The blow lands at AxeCore's
-- moment at any pace: the wind-up and the blow are fixed seconds, only the follow-through and the way home are quicker
-- on a faster axe. Pure: it owns no instance, so the game's body, the viewmodel and a preview pose the same numbers.
--
-- Spaces: torso space is the torso's own CFrame (-Z ahead, +X right, +Y up), its middle the origin; the swing's twist
-- turns the torso, and everything here with it. The held frame sits on the right palm at rest on its grip: -Z along
-- the haft to the head, +X out of a face, +Y across the blades (the Handle's axes, buildGunTool). View space is the
-- camera's. The body's keys are searched for and checked by Assets/models/GunSources/DoubleAxe/hold (swing_plan.py,
-- swing_check.luau: both arms in reach, nothing in the body, the blade on the floor on AxeCore's beat).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AxeCore = require(ReplicatedStorage.GlobalShared.Core.AxeCore)

local axeMotion = {}

local AxeTune = AxeCore.Tune
-- When each swing's blow lands, seconds after the press: a sweep's blade across the aim, the slam's head on the floor.
local SWEEP_HIT = AxeTune.SWEEP_FROM + AxeTune.SWEEP_SECONDS / 2
local IMPACTS = table.freeze({ Left = SWEEP_HIT, Right = SWEEP_HIT, Slam = AxeTune.SLAM_AFTER })

local Tune = table.freeze({
	-- Studs along the haft from the right palm (at rest on its grip) to the left fist, to the socket's middle, to the
	-- spike's point and to the pommel's (the model at its data's 8 studs: make_doubleaxe.py).
	HANDS = 1.38,
	HEAD = 3.0,
	SPIKE = 4.78,
	POMMEL = 3.08,
	-- How far the blades reach across the haft either side of the socket's middle.
	BLADE = 1.95,
	-- The follow-through and the way home are laid out for this long between swings; a faster axe (a Fire Rate card)
	-- plays them faster. The wind-up and the blow are always their impact's seconds long.
	SWING_SECONDS = 0.5,
	-- The breath at rest: the axe rises and settles this much at this rate (studs, a second).
	BREATH = 0.05,
	BREATH_RATE = 0.45,
	-- The springs (rate, radians a second; damping ratio): stiff, a little under critical so a blow carries through.
	HAND_RATE = 46,
	HAND_DAMPING = 0.75,
	TWIST_RATE = 42,
	TWIST_DAMPING = 0.72,
	TURN_RATE = 34,
	-- A sweep caught with the left fist still this far down the haft (out of the slam) goes by way of its VIA key.
	CHOKED = 0.4,
	-- Each arm turns about its real joint (an R6 shoulder's, the arm's top inner corner), its hand end ARM_REACH from
	-- it; a hand's end lies HAND_INSET past the point it closes on, and the arm slides along its reach out of the
	-- shoulder at most SLIDE_OUT (in at most SLIDE_IN) to reach. A gun hold's limit out is 0.5; the slam's raise takes
	-- 0.9, both fists over the forehead: two rigid arms meet on one haft over the head only by leaving the shoulders,
	-- and higher or further back than this they pass through the head.
	RIGHT_JOINT = Vector3.new(1, 0.5, 0),
	LEFT_JOINT = Vector3.new(-1, 0.5, 0),
	ARM_REACH = math.sqrt(0.5 * 0.5 + 1.5 * 1.5),
	HAND_INSET = 0.12,
	SLIDE_OUT = 0.9,
	SLIDE_IN = 0.15,
	-- The edges' light (the mask's EmissiveStrength): a slow breath at rest, a flash at each blow fading in
	-- STRIKE_GLOW_SECONDS (the slam's SLAM_GLOW), and the rage: FURY_GLOW more at full fury, beating like a heart
	-- (HEART_RATE beats a second at full fury, HEART_SLOW at none) once its holder is past FURY_HEART of it; and the
	-- combo's heat: HEAT_GLOW more with the slam next.
	GLOW = 0.3,
	GLOW_BREATH = 0.12,
	GLOW_RATE = 0.6,
	STRIKE_GLOW = 2.6,
	SLAM_GLOW = 4.5,
	STRIKE_GLOW_SECONDS = 0.2,
	FURY_GLOW = 2.2,
	HEAT_GLOW = 1.6,
	FURY_HEART = 0.25,
	HEART_GLOW = 1.4,
	HEART_SLOW = 1.1,
	HEART_RATE = 2.4,
})
axeMotion.Tune = Tune

-- ================================================================ The body's keys
-- A sweep is the whole body: two rigid R6 arms reach one haft only while it points 55 to 85 degrees off the chest to
-- the right (pointed further round, its butt runs through the chest or the head), so the torso turns through the swing
-- while the arms keep the haft where they hold it. Keys pass through each other on a cubic (each key's speed the mean
-- of its two sides'), and the palm and the twist ride stiff springs after them, so a swing caught by the next one
-- turns into it.
-- One key of a swing: when (seconds after the press up to its impact, then seconds of the way home at SWING_SECONDS),
-- the right fist, where the head points and a face looks (torso space, not unit), how far the right hand has slid up
-- its grip (studs; under 0, down it toward the left fist), the torso's twist (radians, + turns the chest to the left),
-- the chest's lean (radians, + back), how far the left fist has slid down its grip toward the pommel (studs) and how
-- far the torso has sunk over the legs (studs).
type TKey = {
	At: number,
	Hand: Vector3,
	Tip: Vector3,
	Face: Vector3,
	Slide: number,
	Twist: number,
	Chest: number,
	Left: number,
	Drop: number,
}

local function key(
	at: number,
	hand: Vector3,
	tip: Vector3,
	face: Vector3,
	slide: number,
	twist: number,
	chest: number,
	left: number?,
	drop: number?
)
	return table.freeze({
		At = at,
		Hand = hand,
		Tip = tip,
		Face = face,
		Slide = slide,
		Twist = twist,
		Chest = chest,
		Left = left or 0,
		Drop = drop or 0,
	})
end

local V = Vector3.new
-- The carry at the ready (hold/pose.py's): the haft 45 degrees off upright toward the right, tipped a little forward,
-- the blades' flats ahead.
local REST = key(0, V(0.3, 0.6, -1.4), V(0.704, 0.704, -0.087), V(0, 0, -1), 0, 0, 0)
-- A sweep's blades lie flat (a face looking up), so either edge leads across.
local FLAT = V(0, 1, 0)
-- The slam's blades stand in the plane it swings through, straight down the aim: the face a sweep turns up looks left.
local SLAM_FACE = V(-1, 0, 0)
-- Through the slam both fists are at the end of the haft: the left slid CHOKE down toward the pommel (its end half a
-- stud past the fist's middle), the right down after it to SLAM_SLIDE of its grip (half a stud from the left: one fist
-- on the other). Further apart, or with more haft behind them, its butt went into the chest on the way down.
local CHOKE = 1.15
local SLAM_SLIDE = -2.03
local HIT = SWEEP_HIT
local SLAM = AxeTune.SLAM_AFTER
local KEYS: { [AxeCore.TSwingKind]: { TKey } } = table.freeze({
	-- Wound back behind the right shoulder (the chest turned 69 degrees right, the right hand slid up), the whole body
	-- whipping round through the aim and on 123 degrees left, the chest leaning into it; held there, then home.
	Left = table.freeze({
		key(0.12, V(1.2, 0.4, -1.6), V(0.98, 0.08, -0.17), FLAT, 0.3, -1.2, 0.08),
		key(HIT, V(1.0, 0.25, -1.75), V(0.82, -0.3, -0.48), FLAT, 0, 1.05, -0.12),
		key(HIT + 0.07, V(1.0, 0.15, -1.7), V(0.8, -0.38, -0.47), FLAT, 0, 2.0, -0.22),
		key(HIT + 0.16, V(1.0, 0.15, -1.7), V(0.8, -0.38, -0.47), FLAT, 0, 2.15, -0.25),
		key(HIT + 0.26, V(1.0, 0.2, -1.7), V(0.8, -0.3, -0.5), FLAT, 0, 2.05, -0.2),
		key(HIT + 0.75, REST.Hand, REST.Tip, REST.Face, 0, 0, 0),
	}),
	-- From the far left (gathered a little further round, the head lifted), back round through the aim to behind the
	-- right shoulder, the other blade leading; held there, then home.
	Right = table.freeze({
		key(0.12, V(1.1, 0.45, -1.9), V(0.9, 0.15, -0.4), FLAT, 0.25, 2.3, -0.05),
		key(HIT, V(1.1, 0.4, -1.8), V(0.92, -0.15, -0.36), FLAT, 0, 1.2, -0.1),
		key(HIT + 0.07, V(1.25, 0.45, -1.5), V(0.97, 0.05, -0.2), FLAT, 0.15, -0.4, 0),
		key(HIT + 0.16, V(1.25, 0.45, -1.5), V(0.97, 0.05, -0.2), FLAT, 0.15, -0.85, 0.05),
		key(HIT + 0.26, V(1.25, 0.45, -1.5), V(0.97, 0.05, -0.2), FLAT, 0.1, -0.75, 0.03),
		key(HIT + 0.75, REST.Hand, REST.Tip, REST.Face, 0, 0, 0),
	}),
	-- Squared to the aim as the axe comes to the middle and goes up through the hands (they end at the haft's end);
	-- towering over the head, tipping back a beat; straight down onto the floor ahead, its lower blade and its spike in
	-- the ground a little before AxeCore's moment (the springs land it on it); the body sinking onto it after, its lean
	-- arriving late (an R6 landing: the drop, then the lean); held; then home, the hands sliding back up to their grips.
	Slam = table.freeze({
		key(0.1, V(0.5, 1.36, -1.4), V(0.5, 0.85, -0.1), V(-0.85, 0.5, 0), -0.88, -0.25, 0.03, 0.5),
		key(0.2, V(0, 1.9, -1.55), V(0, 0.995, 0.1), SLAM_FACE, SLAM_SLIDE, 0, 0.14, CHOKE),
		key(0.265, V(0, 1.87, -1.54), V(0, 0.947, 0.322), SLAM_FACE, SLAM_SLIDE, 0, 0.2, CHOKE),
		key(SLAM - 0.03, V(0, 0.6, -1.72), V(0, -0.3, -0.954), SLAM_FACE, SLAM_SLIDE, 0, -0.08, CHOKE),
		key(SLAM, V(0, 0.6, -1.72), V(0, -0.3, -0.954), SLAM_FACE, SLAM_SLIDE, 0, -0.08, CHOKE),
		key(SLAM + 0.12, V(0, 0.65, -1.75), V(0, -0.139, -0.99), SLAM_FACE, SLAM_SLIDE, 0, -0.18, CHOKE, 0.25),
		key(SLAM + 0.3, V(0, 0.65, -1.75), V(0, -0.15, -0.989), SLAM_FACE, SLAM_SLIDE, 0, -0.16, CHOKE, 0.22),
		key(SLAM + 0.85, REST.Hand, REST.Tip, REST.Face, 0, 0, 0),
	}),
})
-- A sweep to the left caught out of the slam, the fists still at the haft's end: the haft is turned half way round to
-- the right first, the fists still down it, and only then do they slide back up to their grips. Let straight to the
-- wind-up, the butt the fists free swung through the chest as the haft turned.
local VIA: { [AxeCore.TSwingKind]: TKey } = table.freeze({
	Left = key(0.05, V(0.52, 0.61, -1.8), V(0.704, 0.1, -0.704), V(-0.6, 0.8, 0), -1.93, -0.5, 0, CHOKE),
})
-- When the edges trail: from each swing's wind-up through its follow-through.
local CUTS: { [AxeCore.TSwingKind]: Vector2 } = table.freeze({
	Left = Vector2.new(0.11, HIT + 0.12),
	Right = Vector2.new(0.11, HIT + 0.12),
	Slam = Vector2.new(0.2, SLAM + 0.05),
})

-- ================================================================ First person's keys
-- One key of a swing as first person draws it, in the view's space (-Z ahead, +X right, +Y up, the eye the origin):
-- when (the body keys' clock), the right fist, the haft's yaw (0 pointing ahead, + to the left), its pitch (0 level,
-- 90 straight up, past it leaning back over the shoulder) and its roll about itself (180 the blades standing, edge
-- on to an eye behind it; 270 lying flat), all degrees, how far the axe has slid out through both fists toward its
-- head (studs: the fists end at the haft's end, the head further out in the view and the pommel out of the eye), and
-- how the stretch up to it is eased. Channels run straight from key to key, each stretch on its own curve: the hands
-- lead and the head follows (every turn has hand travel under it), a wind-up is thrown out and settles, a cut speeds
-- up all the way to its blow, a follow-through carries past it and slows, the way home is even and its last stretch
-- settles.
type TViewKey = {
	At: number,
	Palm: Vector3,
	Yaw: number,
	Pitch: number,
	Roll: number,
	Choke: number,
	Ease: (number) -> number,
}
type TViewPose = { Palm: Vector3, Yaw: number, Pitch: number, Roll: number, Choke: number }

local function thrown(u: number): number
	local left = 1 - u
	return 1 - left * left * left
end

-- A fall or a cut: steady speeding up. A cubic over a tenth of a second lands nearly half its way in its last frame.
local function falling(u: number): number
	return u * u
end

local function even(u: number): number
	return u
end

local function view(
	at: number,
	palm: Vector3,
	yaw: number,
	pitch: number,
	roll: number,
	choke: number,
	ease: (number) -> number
)
	return table.freeze({ At = at, Palm = palm, Yaw = yaw, Pitch = pitch, Roll = roll, Choke = choke, Ease = ease })
end

-- The carry: the palm low on the right four studs out (ViewmodelController's HOLDS.Axe Grip), the haft rising to the
-- head over the right corner, its blades turned a little to the eye.
local VIEW_REST = view(0, V(1.405, -0.89, -4.04), -83, 44.7, 216.5, 0, even)
local function viewRest(at: number)
	return view(at, VIEW_REST.Palm, VIEW_REST.Yaw, VIEW_REST.Pitch, VIEW_REST.Roll, 0, thrown)
end

-- `pose` as a pose of its own (a state's, written each frame).
local function poseOf(pose: TViewPose): TViewPose
	return { Palm = pose.Palm, Yaw = pose.Yaw, Pitch = pose.Pitch, Roll = pose.Roll, Choke = pose.Choke }
end
-- FIRST PERSON SHOWS WHAT THIRD PERSON DOES, where it goes and how far: a sweep goes right to left and back and
-- leaves the view at both ends, and the slam comes to the MIDDLE of the view, goes up the middle and comes down the
-- middle. Carried on the right, or kept inside the view, each was sent back.
-- THE HEAD IS WHAT THE EYE FOLLOWS, and two things keep it worth seeing while it is in the view. The fists swing low,
-- most of the way under the view's bottom edge, the haft rising out of it: held up in the view, the swings were two
-- arm blocks and a pole, and a fallen axe on the eye's own line was its pommel's end and nothing else (with the fists
-- well under the eye, the eye looks down along the haft to the head). And the haft points up to its head through a
-- sweep (the eye then looks down ONTO the flat blades: level or pointing down, they are a sliver, edge on).
local VIEW_KEYS: { [AxeCore.TSwingKind]: { TViewKey } } = table.freeze({
	-- As far as the body swings it: the hands go out to the right and back and the axe lies over and lifts, its head
	-- gone behind the right shoulder, out of the view; they come across low and the head crosses the aim on the blow at
	-- the slash's own height, flat, seen from above, still speeding up; it carries on out of the left edge to behind
	-- the left shoulder and is held there for the sweep back; unanswered, it comes home on its own shorter way and
	-- settles.
	Left = table.freeze({
		view(0.12, V(3.1, -2.3, -2.5), -125, 28, 280, 0.9, thrown),
		view(HIT, V(0.9, -3.1, -3.7), 6, 17, 278, 1, falling),
		view(HIT + 0.13, V(-2.0, -3.0, -2.9), 118, 8, 275, 1, thrown),
		view(HIT + 0.27, V(-2.1, -3.0, -2.8), 126, 7, 275, 1, even),
		view(HIT + 0.58, V(1.0, -1.2, -3.85), -55, 36, 225, 0.1, even),
		viewRest(HIT + 0.75),
	}),
	-- The same sweep back from behind the left shoulder, the other blade leading, to behind the right.
	Right = table.freeze({
		view(0.12, V(-2.3, -2.3, -2.5), 132, 28, 262, 0.9, thrown),
		view(HIT, V(0.5, -3.1, -3.7), -6, 17, 262, 1, falling),
		view(HIT + 0.13, V(3.3, -3.0, -2.7), -118, 8, 265, 1, thrown),
		view(HIT + 0.27, V(3.4, -3.0, -2.6), -126, 7, 265, 1, even),
		view(HIT + 0.58, V(1.7, -1.2, -3.9), -95, 25, 228, 0.1, even),
		viewRest(HIT + 0.75),
	}),
	-- As the body does it: the axe comes to the middle of the view and is hauled straight up it, the fists going up
	-- past the eye and out of the top of the view; it tips back over the eye a beat (20 degrees past upright, as the
	-- body's) and falls straight down the middle onto the floor where the blow lands; it sinks a little into the floor,
	-- then home. Its blades are turned 25 degrees off the plane it falls in: dead in it, a head seen from behind is a
	-- line.
	Slam = table.freeze({
		view(0.1, V(0.5, -1.4, -3.4), -10, 62, 195, 0.6, thrown),
		view(0.2, V(0, 0.5, -2.7), 0, 86, 155, 1.2, thrown),
		view(0.265, V(0, 1.1, -2.3), 0, 110, 155, 1.2, even),
		view(SLAM, V(0, -3.2, -3.4), 0, 2, 155, 1.2, falling),
		view(SLAM + 0.12, V(0, -3.3, -3.35), 0, 0, 155, 1.2, thrown),
		view(SLAM + 0.3, V(0, -3.28, -3.35), 0, 0, 155, 1.2, even),
		view(SLAM + 0.62, V(1.2, -1.4, -3.9), -55, 30, 210, 0.2, even),
		viewRest(SLAM + 0.85),
	}),
})
-- A sweep to the right thrown with the axe on the right (not caught out of a sweep to the left) takes it over the
-- top to its wind-up on the left, its head passing up through the view. Straight across, the wind-up was itself a
-- sweep through the view, the wrong way.
local VIEW_VIA: { [AxeCore.TSwingKind]: TViewKey } = table.freeze({
	Right = view(0.06, V(0.7, -2.2, -3.4), 5, 70, 240, 0.5, even),
})
-- Further right than this yaw, a sweep to the right goes by its VIEW_VIA.
local VIEW_VIA_YAW = 30

export type TState = {
	Clock: number,
	-- The swing playing (nil at rest), when it began, how fast its way home plays (1 at SWING_SECONDS), and the key it
	-- started from (where everything was).
	Kind: AxeCore.TSwingKind?,
	-- Its keys: the kind's own, after its VIA key when it was caught out of the slam.
	Keys: { TKey },
	SwingAt: number,
	Pace: number,
	From: TKey,
	-- The right fist and the twist where their springs have them, and their speeds; the head's and a face's ways
	-- (unit), the slides, the chest and the drop as keyed.
	Hand: Vector3,
	HandSpeed: Vector3,
	Twist: number,
	TwistSpeed: number,
	Tip: Vector3,
	Face: Vector3,
	Slide: number,
	Chest: number,
	Left: number,
	Drop: number,
	-- First person's pose now, the pose its swing started from and its keys (the kind's, after its VIEW_VIA).
	View: TViewPose,
	ViewFrom: TViewPose,
	ViewKeys: { TViewKey },
	-- The rage (AxeCore.Fury of the holder's health: 0 to 1), the combo's heat (0 after a slam to 1 with the slam
	-- next), when the last blow landed, and whether it was the slam.
	Fury: number,
	Heat: number,
	StruckAt: number,
	IsSlamStruck: boolean,
}

function axeMotion.New(): TState
	return {
		Clock = 0,
		Kind = nil,
		Keys = KEYS.Left,
		SwingAt = -math.huge,
		Pace = 1,
		From = REST,
		Hand = REST.Hand,
		HandSpeed = Vector3.zero,
		Twist = 0,
		TwistSpeed = 0,
		Tip = REST.Tip.Unit,
		Face = REST.Face.Unit,
		Slide = 0,
		Chest = 0,
		Left = 0,
		Drop = 0,
		View = poseOf(VIEW_REST),
		ViewFrom = poseOf(VIEW_REST),
		ViewKeys = VIEW_KEYS.Left,
		Fury = 0,
		Heat = 0,
		StruckAt = -math.huge,
		IsSlamStruck = false,
	}
end

-- A swing of `kind` begins. `interval` is the seconds until the next swing may come (the gun's FireInterval over its
-- rate), so a faster axe comes home faster.
function axeMotion.Swing(state: TState, kind: AxeCore.TSwingKind, interval: number)
	state.Kind = kind
	state.SwingAt = state.Clock
	state.Pace = math.max(Tune.SWING_SECONDS / math.max(interval, 0.05), 1)

	local via = if state.Left > Tune.CHOKED then VIA[kind] else nil
	state.Keys = if via then { via, table.unpack(KEYS[kind]) } else KEYS[kind]
	state.From =
		key(0, state.Hand, state.Tip, state.Face, state.Slide, state.Twist, state.Chest, state.Left, state.Drop)

	local viewVia = if state.View.Yaw < VIEW_VIA_YAW then VIEW_VIA[kind] else nil
	state.ViewKeys = if viewVia then { viewVia, table.unpack(VIEW_KEYS[kind]) } else VIEW_KEYS[kind]
	state.ViewFrom = poseOf(state.View)
end

-- Seconds from a swing's press to its blow: a sweep's blade across the aim, the slam's head on the floor.
function axeMotion.ImpactAfter(kind: AxeCore.TSwingKind): number
	return IMPACTS[kind]
end

-- Seconds into the swing playing, on its keys' clock (the way home scaled by the pace); nil at rest.
local function keyTime(state: TState): number?
	local kind = state.Kind
	if not kind then return nil end
	local impact = IMPACTS[kind]
	local age = state.Clock - state.SwingAt
	if age <= impact then return age end
	return impact + (age - impact) * state.Pace
end

-- Whether the edges are cutting now: from the swing's wind-up through its follow-through.
function axeMotion.IsCutting(state: TState): boolean
	local at = keyTime(state)
	if not at then return false end
	local cut = CUTS[state.Kind :: AxeCore.TSwingKind]
	return at >= cut.X and at <= cut.Y
end

-- The rage: `fury` (0 to 1, AxeCore.Fury of the holder's health).
function axeMotion.SetFury(state: TState, fury: number)
	state.Fury = fury
end

-- The combo's heat: `heat` (0 after a slam to 1 with the slam next).
function axeMotion.SetHeat(state: TState, heat: number)
	state.Heat = heat
end

-- A blow has landed (the slam's when `isSlam`): the edges flare.
function axeMotion.Struck(state: TState, isSlam: boolean?)
	state.StruckAt = state.Clock
	state.IsSlamStruck = isSlam == true
end

-- One channel of the cubic through the keys: the value at share `u` between `p1` (at `t1`) and `p2` (at `t2`), each
-- key's speed the mean of its two sides' (`p0` at `t0` before, `p3` at `t3` after; nil at an end: no speed there).
local function hermite(u: number, t0: number?, t1: number, t2: number, t3: number?, p0: any, p1: any, p2: any, p3: any)
	local span = t2 - t1
	local slope = (p2 - p1) / span
	local m1 = if t0 then (slope + (p1 - p0) / (t1 - t0)) * 0.5 else slope * 0
	local m2 = if t3 then ((p3 - p2) / (t3 - t2) + slope) * 0.5 else slope * 0
	local u2, u3 = u * u, u * u * u
	return p1 * (2 * u3 - 3 * u2 + 1) + m1 * span * (u3 - 2 * u2 + u) + p2 * (-2 * u3 + 3 * u2) + m2 * span * (u3 - u2)
end

-- What `target` answers with while a swing plays: read at once by Step and written over by the next call.
local wanted: TKey = table.clone(REST)

-- Where the swing sends everything now (a key's worth of values, the caller's until the next call), or REST once it
-- has played out.
local function target(state: TState): TKey
	local at = keyTime(state)
	if not at then return REST end
	local keys = state.Keys
	if at >= keys[#keys].At then
		-- Played out: back at rest (IsCutting and the next swing read it).
		state.Kind = nil
		return REST
	end

	-- The segment `at` is in: from `a` (the start, where everything was, or a key) to `b`, with the keys either side.
	local index = 1
	while keys[index].At <= at do
		index += 1
	end
	local a: TKey = if index == 1 then state.From else keys[index - 1]
	local b = keys[index]
	local before: TKey? = if index == 1 then nil elseif index == 2 then state.From else keys[index - 2]
	local after: TKey? = keys[index + 1]
	local u = math.clamp((at - a.At) / (b.At - a.At), 0, 1)
	local t0 = if before then before.At else nil
	local t3 = if after then after.At else nil
	local p0: any = before or a
	local p3: any = after or b
	local t1, t2 = a.At, b.At
	wanted.At = at
	wanted.Hand = hermite(u, t0, t1, t2, t3, p0.Hand, a.Hand, b.Hand, p3.Hand)
	wanted.Tip = hermite(u, t0, t1, t2, t3, p0.Tip, a.Tip, b.Tip, p3.Tip)
	wanted.Face = hermite(u, t0, t1, t2, t3, p0.Face, a.Face, b.Face, p3.Face)
	wanted.Slide = hermite(u, t0, t1, t2, t3, p0.Slide, a.Slide, b.Slide, p3.Slide)
	wanted.Twist = hermite(u, t0, t1, t2, t3, p0.Twist, a.Twist, b.Twist, p3.Twist)
	wanted.Chest = hermite(u, t0, t1, t2, t3, p0.Chest, a.Chest, b.Chest, p3.Chest)
	wanted.Left = hermite(u, t0, t1, t2, t3, p0.Left, a.Left, b.Left, p3.Left)
	wanted.Drop = hermite(u, t0, t1, t2, t3, p0.Drop, a.Drop, b.Drop, p3.Drop)
	return wanted
end

-- `from` turned toward `to` (unit) by `share`, through their plane.
local function turnToward(from: Vector3, to: Vector3, share: number): Vector3
	local mixed = from:Lerp(to, share)
	return if mixed.Magnitude > 1e-4 then mixed.Unit else to
end

-- First person's pose `at` seconds into the swing on its keys' clock (nil: at rest), written into `state.View`.
local function stepView(state: TState, at: number?, breath: number)
	local pose = state.View
	local keys = state.ViewKeys
	if not at or at >= keys[#keys].At then
		pose.Palm = VIEW_REST.Palm + Vector3.new(0, breath, 0)
		pose.Yaw, pose.Pitch, pose.Roll, pose.Choke = VIEW_REST.Yaw, VIEW_REST.Pitch, VIEW_REST.Roll, 0
		return
	end

	local index = 1
	while keys[index].At <= at do
		index += 1
	end
	local to = keys[index]
	local from: TViewPose = if index == 1 then state.ViewFrom else keys[index - 1]
	local startedAt = if index == 1 then 0 else keys[index - 1].At
	local u = to.Ease(math.clamp((at - startedAt) / (to.At - startedAt), 0, 1))
	pose.Palm = from.Palm:Lerp(to.Palm, u) + Vector3.new(0, breath, 0)
	pose.Yaw = from.Yaw + (to.Yaw - from.Yaw) * u
	pose.Pitch = from.Pitch + (to.Pitch - from.Pitch) * u
	pose.Roll = from.Roll + (to.Roll - from.Roll) * u
	pose.Choke = from.Choke + (to.Choke - from.Choke) * u
end

function axeMotion.Step(state: TState, dt: number)
	state.Clock += dt
	-- The time on the keys before `target` ends a swing that has played out.
	local at = keyTime(state)
	local sent = target(state)
	local breath = math.sin(state.Clock * Tune.BREATH_RATE * 2 * math.pi) * Tune.BREATH
	stepView(state, at, breath)

	-- The springs, stepped finely so a long frame never flies off.
	local hand, twist = sent.Hand + Vector3.new(0, breath, breath * 0.4), sent.Twist
	local steps = math.max(math.ceil(dt / (1 / 240)), 1)
	local h = dt / steps
	local pull, drag = Tune.HAND_RATE * Tune.HAND_RATE, 2 * Tune.HAND_DAMPING * Tune.HAND_RATE
	local twistPull, twistDrag = Tune.TWIST_RATE * Tune.TWIST_RATE, 2 * Tune.TWIST_DAMPING * Tune.TWIST_RATE
	for _ = 1, steps do
		state.HandSpeed += ((hand - state.Hand) * pull - state.HandSpeed * drag) * h
		state.Hand += state.HandSpeed * h
		state.TwistSpeed += ((twist - state.Twist) * twistPull - state.TwistSpeed * twistDrag) * h
		state.Twist += state.TwistSpeed * h
	end

	local share = 1 - math.exp(-Tune.TURN_RATE * dt)
	state.Tip = turnToward(state.Tip, sent.Tip.Unit, share)
	state.Face = turnToward(state.Face, sent.Face.Unit, share)
	state.Slide = sent.Slide
	state.Chest = sent.Chest
	-- A cubic through keys can pass a little under nothing: neither goes below it.
	state.Left = math.max(sent.Left, 0)
	state.Drop = math.max(sent.Drop, 0)
end

-- The held frame (torso space): on the right palm at rest on its grip, -Z to the head, +X out of a face. The Handle
-- is this * CFrame.new(-palm), palm the data's right hand in the Handle's space.
function axeMotion.Held(state: TState): CFrame
	local z = -state.Tip
	local face = state.Face - z * state.Face:Dot(z)
	local x = if face.Magnitude > 1e-3 then face.Unit else z:Cross(Vector3.yAxis).Unit
	-- The right fist has slid up the grip: the axe sits that much further down from it.
	return CFrame.fromMatrix(state.Hand - state.Tip * state.Slide, x, z:Cross(x), z)
end

-- The left fist in the held frame, off the rest palm: `grip` is where it closes at rest (the data's left hand less its
-- right, in the Handle's space), slid down toward the pommel as the swing has it.
function axeMotion.LeftFist(state: TState, grip: Vector3): Vector3
	return grip + Vector3.new(0, 0, state.Left)
end

-- Both fists in the held frame as first person draws them, off the rest palm: the right, and the left (`grip` as
-- LeftFist's), each as far down the haft as the axe has slid out through them.
function axeMotion.FirstPersonFists(state: TState, grip: Vector3): (Vector3, Vector3)
	local slid = Vector3.new(0, 0, state.View.Choke)
	return slid, grip + slid
end

-- The torso's twist (radians, + to the left), the chest's lean (+ back) and how far the torso has sunk over the legs
-- (studs), for BodyPoseController.
function axeMotion.Body(state: TState): (number, number, number)
	return state.Twist, state.Chest, state.Drop
end

-- An arm part's frame (torso space) for the arm on `side` (1 right, -1 left) closing its hand on `hand`: turned about
-- its joint (the top inner corner) the least way that points its hand end at the point, slid along its reach to put the
-- hand end HAND_INSET past it (at most SLIDE_OUT out of the shoulder, SLIDE_IN into it).
function axeMotion.ArmFrame(side: number, hand: Vector3): CFrame
	local joint = if side > 0 then Tune.RIGHT_JOINT else Tune.LEFT_JOINT
	-- At rest the arm hangs with its middle half a stud out from the joint and its hand end two studs under its top.
	local restMiddle = Vector3.new(side * 0.5, -0.5, 0)
	local restHand = Vector3.new(side * 0.5, -1.5, 0)
	local reach = hand - joint
	local distance = reach.Magnitude
	local way = if distance > 1e-3 then reach / distance else -Vector3.yAxis
	local from = restHand.Unit
	local axis = from:Cross(way)
	local turn = CFrame.identity
	if axis.Magnitude > 1e-5 then
		turn = CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(from:Dot(way), -1, 1)))
	elseif from:Dot(way) < 0 then
		turn = CFrame.fromAxisAngle(Vector3.zAxis, math.pi)
	end
	local slide = math.clamp(distance + Tune.HAND_INSET - Tune.ARM_REACH, -Tune.SLIDE_IN, Tune.SLIDE_OUT)
	return CFrame.new(joint + way * slide) * turn * CFrame.new(restMiddle)
end

-- The held frame as first person draws it (view space), from its own keys: on the right palm, -Z along the haft to
-- the head.
function axeMotion.HeldFirstPerson(state: TState): CFrame
	local pose = state.View
	return CFrame.new(pose.Palm)
		* CFrame.fromEulerAnglesYXZ(math.rad(pose.Pitch), math.rad(pose.Yaw), 0)
		* CFrame.Angles(0, 0, math.rad(pose.Roll))
		* CFrame.new(0, 0, -pose.Choke)
end

-- How lit the edges are now (EmissiveStrength): the breath, a blow's flash, and the rage's heat and heartbeat.
function axeMotion.Glow(state: TState): number
	local clock = state.Clock
	local fury = state.Fury
	local glow = Tune.GLOW + Tune.GLOW_BREATH * math.sin(clock * Tune.GLOW_RATE * 2 * math.pi)
	local flash = if state.IsSlamStruck then Tune.SLAM_GLOW else Tune.STRIKE_GLOW
	glow += flash * math.exp(-(clock - state.StruckAt) / Tune.STRIKE_GLOW_SECONDS)
	glow += Tune.FURY_GLOW * fury * fury + Tune.HEAT_GLOW * state.Heat
	return glow + Tune.HEART_GLOW * axeMotion.Heart(state)
end

-- How hard the rage's heart is thumping now (0 to about 1): two thumps close together, then a rest, quicker the
-- deeper the rage.
function axeMotion.Heart(state: TState): number
	local fury = state.Fury
	if fury <= Tune.FURY_HEART then return 0 end
	local rate = Tune.HEART_SLOW + (Tune.HEART_RATE - Tune.HEART_SLOW) * fury
	local beat = (state.Clock * rate) % 1
	return fury * (math.exp(-((beat - 0.1) / 0.06) ^ 2) + 0.6 * math.exp(-((beat - 0.32) / 0.06) ^ 2))
end

return axeMotion
