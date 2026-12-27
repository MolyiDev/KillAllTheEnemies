-- The commander's body in the tutorial's station (PlanTutorial.md section 2): any R6 model (the player's own avatar copied
-- in the game, the films' stand-in offline) moved with no Animator. A pose is every part's turn in the body's own terms,
-- each part sprung toward it on its own clock, so a change never snaps and never moves as one block; the stride is the
-- reference walk's legs (Animations.md 56: hung ahead of the hip and trailing far behind it, straight) under the
-- commander's carriage; a hand can be put on a point (Reach); a clip (Clips) is sampled at any moment. A change of source
-- is blended from where the body was.
-- A plain module: StationController's Scene makes one and steps it, and so do the offline films.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Clips = require(script.Parent.Clips)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)

local Commander = {}

-- Channels: torso place (3) and turn (3), head turn (3), then right arm, left arm, right leg, left leg turns (3 each).
-- Turns are CFrame.Angles(x, y, z): x forward and up (a limb swung to the front), y about the limb, z out to the side.
local COUNT = 21
local TORSO, HEAD, ARM_R, ARM_L, LEG_R, LEG_L = 1, 7, 10, 13, 16, 19
Commander.CHANNELS =
	table.freeze({ TORSO = TORSO, HEAD = HEAD, ARM_R = ARM_R, ARM_L = ARM_L, LEG_R = LEG_R, LEG_L = LEG_L })
local JOINT_NAMES = { "RootJoint", "Neck", "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip" }
local PART_NAMES = { "Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
-- R6's own C0 and C1 for each joint: a copy of a live character carries whatever its body pose had turned them to (the
-- lean, the hips' turn, the head's aim), and a clip or a pose read over those came out twisted.
local function r6(x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22): CFrame
	return CFrame.new(x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22)
end
local R6 = table.freeze({
	{ r6(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), r6(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ r6(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), r6(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ r6(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), r6(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ r6(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), r6(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
	{ r6(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), r6(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ r6(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), r6(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
})

-- Each channel group's share of a pose's pace: the torso leads, the head and the arms come after it, the left arm last.
local PACE = table.create(COUNT, 1)
for i = HEAD, HEAD + 2 do
	PACE[i] = 0.82
end
for i = ARM_R, ARM_R + 2 do
	PACE[i] = 0.9
end
for i = ARM_L, ARM_L + 2 do
	PACE[i] = 0.76
end

local Tune = table.freeze({
	-- How a body driven along a path gathers speed and turns (studs a second a second, radians a second).
	ACCEL = 22,
	TURN_RATE = 4.2,
	-- How fast the gait comes and goes.
	GAIT_RATE = 7,
	-- A turn on the spot steps the feet as this many studs a second for each radian a second.
	TURN_STEPS = 1.4,
	-- A hand put on a point comes this far out of or into its shoulder (R6's elbow) to reach it.
	SLIDE_OUT = 0.3,
	SLIDE_IN = 0.55,
	-- A body on feet of its own (Stand). A pose asked of it is come to by each part a little later than the one before
	-- (the torso, the head, the right arm, the left: this many times the pose's pace), so nothing starts at once nor on
	-- one frame.
	STAND_LAG = table.freeze({ 3.4, 2.7, 2.2, 1.8 }),
	-- A foot steps once it is this far off where the stance wants it (studs, radians), the other down; both may be off
	-- the floor only past FOOT_RUSH. A step's seconds (and more for each stud of it) and how high it goes (the same).
	FOOT_OFF = 0.32,
	FOOT_TURN = 0.45,
	FOOT_RUSH = 1.25,
	FOOT_TIME = table.freeze({ 0.17, 0.07 }),
	FOOT_RISE = table.freeze({ 0.14, 0.2 }),
	-- A step this long lands at a walk's full volume, the smallest shift at this share of it.
	FOOT_FULL = 1.4,
	FOOT_SOFT = 0.3,
	-- The leg tips this much of the way after a hip that has moved off its foot; the knee ahead as it is carried over.
	FOOT_FOLLOW = 0.42,
	FOOT_KNEE = 0.3,
	-- The weight over the foot that is down while the other is carried: across, the roll with it, the sink, and its pace.
	SWAY = table.freeze({ 0.13, 0.035, 0.05 }),
	SWAY_RATE = 11,
	-- Moved over its feet it leans that way (radians for each stud a second), its speed read this smoothly; and a foot
	-- comes down this many seconds ahead of the body.
	LEAN_SPEED = table.freeze({ 0.03, 0.02 }),
	SPEED_RATE = 14,
	FOOT_LEAD = 0.1,
	-- The eyes of a standing body: how stiff the head turns onto what it looks at, and the share the chest takes.
	LOOK_RATE = 9,
	LOOK_CHEST = 0.16,
})

-- One leg of the reference walk (Assets/animations/R6Reference/arczi walk_v1, Animations.md 56) at sixteenths of its
-- cycle from the moment it lands ahead: its swing (degrees, under 0 ahead of the hip), its top ahead of the hip, and how
-- far it is slid up its own length (under 0: pulled out of the hip). On the floor to about 0.58, carried through after.
local REF_SWING = { -25, -18, -7, 4, 14, 26, 36, 40, 43, 47, 49, 46, 34, 14, -8, -22 }
local REF_AHEAD =
	{ 0.49, 0.46, 0.42, 0.35, 0.19, -0.11, -0.36, -0.40, -0.32, -0.20, 0.01, 0.36, 0.64, 0.67, 0.58, 0.52 }
local REF_ALONG =
	{ -0.11, -0.08, 0.0, 0.04, 0.03, -0.06, -0.22, -0.28, -0.28, -0.25, -0.08, 0.26, 0.51, 0.44, 0.22, 0.01 }
-- How the commander carries the stride (the legs are the reference's, only their reach changes). Each a whole
-- way of walking, never a mirror of another, and none a runway's: little hip in it, the weight landing.
--   Reach: the reference's stride this much bigger. Speed: studs a second.
--   Lean / Nod: the chest ahead, and more on each foot as the weight lands on it. Drop: the hips sinking with it.
--   Twist, Roll, Sway: the chest's turn with the legs, its tip over the standing leg, the hips' slide over it.
--   Swing / Ahead / Out / Late: each arm's swing against its leg, where it swings about, how far out from the body, how
--   far behind the legs' beat. Head / Bob: where the eyes are, and the nod as each foot lands.
export type TStyle = {
	Reach: number,
	Speed: number,
	Lean: number,
	Nod: number,
	Drop: number,
	Twist: number,
	Roll: number,
	Sway: number,
	Swing: number,
	Ahead: number,
	Out: number,
	Late: number,
	Head: number,
	Bob: number,
	-- No sole goes under the floor (a leg whose sole would takes it in its knee: Animations.md 67), and one that is down
	-- stays on its spot until it lifts (hold).
	IsFirm: boolean?,
}
Commander.STYLES = table.freeze({
	-- A: heavy and set, every step landing in the shoulders, the arms held a little ahead and swinging short.
	Heavy = table.freeze({
		Reach = 1.05,
		Speed = 6,
		Lean = 0.15,
		Nod = 0.06,
		Drop = 0.1,
		Twist = 0.07,
		Roll = 0.012,
		Sway = 0.015,
		Swing = 0.3,
		Ahead = 0.18,
		Out = 0.17,
		Late = 0.1,
		Head = -0.08,
		Bob = 0.05,
	}) :: TStyle,
	-- B: a soldier's: upright, the arms straight and swung hard front to back, crisp on every step.
	March = table.freeze({
		Reach = 1.12,
		Speed = 7.2,
		Lean = 0.03,
		Nod = 0.02,
		Drop = 0.03,
		Twist = 0.035,
		Roll = 0,
		Sway = 0,
		Swing = 0.62,
		Ahead = 0.05,
		Out = 0.06,
		Late = 0.03,
		Head = 0.02,
		Bob = 0.015,
	}) :: TStyle,
	-- C, the user's pick (2026-12-17): stalking: long slow strides, leant right into them, the arms hanging out from the body, the head low.
	Stalk = table.freeze({
		Reach = 1.28,
		Speed = 5.2,
		Lean = 0.24,
		Nod = 0.06,
		Drop = 0.12,
		Twist = 0.1,
		Roll = 0.02,
		Sway = 0.03,
		Swing = 0.16,
		Ahead = 0.08,
		Out = 0.25,
		Late = 0.16,
		Head = -0.24,
		Bob = 0.05,
	}) :: TStyle,
	-- A soldier's run (Bravo's four, bravoHome), the gun or the arms going with it: long, leant in, the chest up.
	Run = table.freeze({
		Reach = 1.5,
		Speed = 15,
		Lean = 0.3,
		Nod = 0.07,
		Drop = 0.14,
		Twist = 0.13,
		Roll = 0.025,
		Sway = 0.02,
		Swing = 0.95,
		Ahead = 0.3,
		Out = 0.16,
		Late = 0.05,
		Head = 0.12,
		Bob = 0.04,
		IsFirm = true,
	}) :: TStyle,
	-- A few quick steps to somebody, upright: a jog's.
	Jog = table.freeze({
		Reach = 1.15,
		Speed = 9,
		Lean = 0.16,
		Nod = 0.05,
		Drop = 0.08,
		Twist = 0.1,
		Roll = 0.02,
		Sway = 0.02,
		Swing = 0.6,
		Ahead = 0.16,
		Out = 0.14,
		Late = 0.06,
		Head = 0.02,
		Bob = 0.035,
		IsFirm = true,
	}) :: TStyle,
	-- The last strides to the one pod (Boarding), out of the player's own run into the pod clip's shorter steps: Stalk's
	-- carriage, upright enough to come out of a run, its steps its own pace.
	Board = table.freeze({
		Reach = 0.8,
		Speed = 5.2,
		Lean = 0.13,
		Nod = 0.04,
		Drop = 0.05,
		Twist = 0.1,
		Roll = 0.015,
		Sway = 0.02,
		Swing = 0.34,
		Ahead = 0.06,
		Out = 0.12,
		Late = 0.08,
		Head = -0.06,
		Bob = 0.03,
		IsFirm = true,
	}) :: TStyle,
})
local STYLES = Commander.STYLES

-- A stood leg's top sits a little ahead of the hip (the reference's idle).
local STAND_AHEAD = 0.12
-- Where in its cycle each foot comes down.
local LANDS = 0.0

-- A pose in the channels: its torso's place and turn, its head, arms and legs as given, the rest at 0.
-- FootR and FootL are for a body on feet of its own (Stand; no other reads them): where each sole stands off the root
-- (across, ahead) and the leg's lean (its top ahead of its sole). Without them they are read off the legs' turns.
local FEET: { [{ number }]: { { number } } } = {}
function Commander.MakePose(spec: { [string]: { number } }): { number }
	local out = table.create(COUNT, 0)
	local function put(start: number, values: { number }?)
		if not values then return end
		for i, value in values do
			out[start + i - 1] = value
		end
	end
	put(TORSO, spec.Torso)
	put(HEAD, spec.Head)
	put(ARM_R, spec.ArmR)
	put(ARM_L, spec.ArmL)
	put(LEG_R, spec.LegR)
	put(LEG_L, spec.LegL)
	table.freeze(out)
	if spec.FootR and spec.FootL then FEET[out] = { spec.FootR, spec.FootL } end
	return out
end
local pose = Commander.MakePose

Commander.POSES = table.freeze({
	Stand = pose({ ArmR = { 0, 0, 0.06 }, ArmL = { 0, 0, -0.06 } }),
	-- Reyes on the radio (AtEase, Shaken): the right hand up to the helmet's side, the left arm never idle: held low and
	-- open to who he looks at, out to them, thrown back to keep them behind him.
	RadioCount = pose({
		Torso = { 0, 0, 0, 0.02, 0.1, 0.03 },
		Head = { 0.02, 0, 0.1 },
		ArmR = { 2.55, 0, 0.5 },
		ArmL = { 0.75, 0, -0.35 },
		LegR = { 0.06, 0, 0.12 },
		LegL = { -0.08, 0, -0.1 },
	}),
	RadioOut = pose({
		Torso = { 0, -0.03, -0.05, -0.08, -0.2, 0.02 },
		Head = { 0.02, 0, 0.1 },
		ArmR = { 2.55, 0, 0.5 },
		ArmL = { 1.5, 0, -0.5 },
		LegR = { -0.1, 0, 0.12 },
		LegL = { 0.16, 0, -0.1 },
	}),
	RadioHold = pose({
		Torso = { 0, -0.08, 0.05, 0.04, 0.25, -0.04 },
		Head = { 0.05, -0.1, 0.08 },
		ArmR = { 2.55, 0, 0.5 },
		ArmL = { -1.6, 0, -0.75 },
		LegR = { -0.2, 0, 0.16 },
		LegL = { 0.24, 0, -0.16 },
	}),
	-- Kane planted at the sky, the chest out; KaneWall: himself put before somebody, as wide as he goes, the gun out across
	-- them in one fist and the other arm out too.
	KaneBig = pose({
		Torso = { 0, -0.05, 0.1, 0.14, 0, 0 },
		Head = { 0.25, 0, 0 },
		ArmR = { 1, 0, -0.3 },
		ArmL = { 1.2, 0, 0.55 },
		LegR = { -0.2, 0, 0.34 },
		LegL = { 0.2, 0, -0.34 },
		FootR = { 0.78, 0.3, -0.05 },
		FootL = { -0.8, -0.35, 0.12 },
	}),
	KaneWall = pose({
		Torso = { 0, -0.2, -0.08, -0.06, 0, 0 },
		Head = { 0.08, 0, 0 },
		ArmR = { 1.5, 0, 1 },
		ArmL = { 1.5, 0, -1 },
		LegR = { -0.2, 0, 0.42 },
		LegL = { 0.2, 0, -0.42 },
		FootR = { 0.8, 0.35, 0.02 },
		FootL = { -0.82, -0.45, 0.2 },
	}),
	-- Rock, paper, scissors (AtEase): each with the left hand, the fist up and down on the count, then out between them.
	-- Kane, his gun hung from the other fist as if it weighed nothing: all of it from the shoulders; won, his gun thrust
	-- up and his fist with it, and a laugh with the whole chest. Doc, his own hugged, small over his hand; lost, his hand
	-- to his helmet, and at once at Kane again: one more.
	KaneFistUp = pose({
		Torso = { 0, 0, 0, -0.02, -0.38, 0.03 },
		Head = { 0.02, 0.3, 0 },
		ArmR = { 0.02, 0, 0.3 },
		ArmL = { 1.95, 0, 0.42 },
		FootR = { 0.7, -0.4, 0.14 },
		FootL = { -0.62, 0.35, 0 },
	}),
	KaneFistDown = pose({
		Torso = { 0, -0.2, -0.12, -0.17, -0.46, 0 },
		Head = { 0.12, 0.34, 0 },
		ArmR = { -0.22, 0, 0.36 },
		ArmL = { 1.05, 0, 0.42 },
		FootR = { 0.7, -0.4, 0.14 },
		FootL = { -0.62, 0.35, 0 },
	}),
	KaneThrow = pose({
		Torso = { 0, -0.18, -0.25, -0.2, -0.5, 0.02 },
		Head = { 0.12, 0.4, 0 },
		ArmR = { -0.42, 0, 0.42 },
		ArmL = { 1.4, 0, 0.34 },
		FootR = { 0.7, -0.4, 0.14 },
		FootL = { -0.62, 0.35, 0 },
	}),
	KaneWon = pose({
		Torso = { 0.06, 0.03, 0.16, 0.26, 0.05, -0.06 },
		Head = { 0.3, -0.05, 0.05 },
		ArmR = { 2.75, 0, 0.42 },
		ArmL = { 2.45, 0, -0.75 },
		FootR = { 0.74, -0.3, 0.1 },
		FootL = { -0.7, 0.2, 0 },
	}),
	KaneLaugh = pose({
		Torso = { 0.04, -0.1, 0.1, 0.12, 0.1, -0.04 },
		Head = { 0.42, 0, 0.08 },
		ArmR = { 2.5, 0, 0.5 },
		ArmL = { 2, 0, -0.95 },
		FootR = { 0.74, -0.3, 0.1 },
		FootL = { -0.7, 0.2, 0 },
	}),
	DocFistUp = pose({
		Torso = { 0, -0.1, 0, -0.12, 0.14, 0.02 },
		Head = { 0.05, -0.1, 0 },
		ArmR = { 0.8, 0, -0.45 },
		ArmL = { 1.95, 0, 0.02 },
		FootR = { 0.48, -0.4, 0.2 },
		FootL = { -0.48, 0.3, 0.02 },
	}),
	DocFistDown = pose({
		Torso = { 0, -0.24, -0.1, -0.27, 0.08, 0 },
		Head = { 0.16, -0.06, 0 },
		ArmR = { 0.85, 0, -0.5 },
		ArmL = { 1.15, 0, 0.02 },
		FootR = { 0.48, -0.4, 0.2 },
		FootL = { -0.48, 0.3, 0.02 },
	}),
	DocThrow = pose({
		Torso = { 0, -0.24, -0.2, -0.3, 0.02, 0 },
		Head = { 0.18, 0, 0 },
		ArmR = { 0.85, 0, -0.5 },
		ArmL = { 1.62, 0, 0 },
		FootR = { 0.48, -0.4, 0.2 },
		FootL = { -0.48, 0.3, 0.02 },
	}),
	DocLost = pose({
		Torso = { 0, -0.3, 0.08, -0.38, 0.12, -0.1 },
		Head = { -0.32, -0.1, 0.12 },
		ArmR = { 0.95, 0, -0.55 },
		ArmL = { 2.75, 0, 0.02 },
		FootR = { 0.48, -0.4, 0.2 },
		FootL = { -0.48, 0.3, 0.02 },
	}),
	-- Doc talking at Kane (AtEase), hunched over it, the shotgun hugged in his right hand and the left arm doing the
	-- talking: up, out, at him; then up at the sky, already going down. DocPeek: still down, the arm coming off his helmet.
	DocTalkAt = pose({
		Torso = { 0, -0.12, -0.2, -0.28, -0.4, 0 },
		Head = { 0.25, 0.25, 0 },
		ArmR = { 0.8, 0, -0.5 },
		ArmL = { 1.85, 0, 0.05 },
		LegR = { -0.16, 0, 0.1 },
		LegL = { 0.26, 0, -0.1 },
	}),
	DocSky = pose({
		Torso = { 0, -0.3, 0.15, 0.02, 0.1, -0.08 },
		Head = { 0.3, 0, 0 },
		ArmR = { 0.9, 0, -0.55 },
		ArmL = { 2.6, 0, -0.3 },
		LegR = { 0.26, 0, 0.14 },
		LegL = { -0.24, 0, -0.14 },
		FootR = { 0.5, -0.35, 0.12 },
		FootL = { -0.5, 0.3, -0.05 },
	}),
	DocPeek = pose({
		Torso = { 0, -0.45, 0, -0.3, 0.1, -0.08 },
		Head = { 0.05, -0.1, 0 },
		ArmR = { 1, 0, -0.55 },
		ArmL = { 2.3, 0, 0.1 },
		LegR = { 0.5, 0, 0.16 },
		LegL = { -0.4, 0, -0.16 },
		FootR = { 0.5, -0.8, 0.6 },
		FootL = { -0.48, 0.42, 0.06 },
	}),
	-- Mira at ease: the rifle brought up before the chest in the right hand, the left hand to it, the weight back on one
	-- leg, looking it over (Dig turns it in the hand and the head follows it: LookPoint).
	Inspect = pose({
		Torso = { 0, -0.02, 0, -0.06, -0.12, 0.02 },
		Head = { -0.3, 0, 0 },
		ArmR = { 1.25, 0, -0.42 },
		ArmL = { 1.05, 0, 0.62 },
		LegR = { -0.08, 0, 0.14 },
		LegL = { 0.12, 0, -0.06 },
	}),
	-- Mira bringing it up close to her eyes, leaning in over it, the weight forward.
	InspectHigh = pose({
		Torso = { 0, -0.05, -0.1, -0.16, -0.2, 0 },
		Head = { -0.45, 0.1, 0.08 },
		ArmR = { 1.4, 0, -0.4 },
		ArmL = { 1.25, 0, 0.35 },
		LegR = { 0.1, 0, 0.12 },
		LegL = { -0.12, 0, -0.08 },
	}),
	-- Mira turned the other way over it, the weight on her left leg, the rifle tipped out, the head cocked.
	InspectTilt = pose({
		Torso = { 0.06, 0, 0, -0.04, 0.14, -0.04 },
		Head = { -0.25, -0.15, -0.12 },
		ArmR = { 1.12, 0, -0.18 },
		ArmL = { 0.92, 0, 0.48 },
		LegR = { 0.14, 0, 0.08 },
		LegL = { -0.1, 0, -0.14 },
	}),
	-- On guard, the dead about to come: the gun up before the belt in both hands, square on the legs (Dig hands the
	-- body to the game's hold from here: only the arms are posed, so nothing but the draw moves at the hand-over).
	Ready = pose({
		ArmR = { 0.95, 0, -0.35 },
		ArmL = { 1.15, 0, 0.6 },
		LegR = { 0.04, 0, 0.1 },
		LegL = { -0.04, 0, -0.1 },
		FootR = { 0.5, 0, 0 },
		FootL = { -0.5, 0, 0 },
	}),
	-- The gun low, the eyes on the ground by the boots.
	-- Squad Bravo taking the meteor's blast (StationController/Shaken), each their own way, every sole on the sand (a
	-- body sunk past half a stud takes its legs down with it, and they lean with its chest: their angles are solved for
	-- the feet). Reyes blown back on his heels, an arm over his face; Kane turned away hunched over his machine gun, then
	-- hunkered under it; Mira catching herself low, down on a knee reaching for the rifle on the sand, and once she is up,
	-- on the hand out past her, her rifle at her shoulder.
	ReyesThrown = pose({
		Torso = { 0, -0.2, 0.25, 0.32, 0.18, 0.06 },
		Head = { -0.3, 0.25, 0 },
		ArmR = { -0.35, 0, 0.75 },
		ArmL = { 1.85, 0, 0.35 },
		LegR = { -0.3, 0, 0.12 },
		LegL = { 0.34, 0, -0.12 },
		FootR = { 0.52, 0.4, -0.12 },
		FootL = { -0.55, -0.6, 0.12 },
	}),
	KaneThrown = pose({
		Torso = { 0, -0.3, 0, -0.28, -0.5, 0.04 },
		Head = { -0.42, -0.35, 0 },
		ArmR = { 1.25, 0, -0.62 },
		ArmL = { 1.6, 0, 0.82 },
		LegR = { 0.16, 0, 0.26 },
		LegL = { -0.2, 0, -0.24 },
		FootR = { 0.75, -0.45, 0.2 },
		FootL = { -0.72, 0.35, 0.02 },
	}),
	KaneHunker = pose({
		Torso = { 0, -0.4, 0, -0.18, 0.32, 0 },
		Head = { 0.04, 0.2, 0 },
		ArmR = { 1.05, 0, -0.38 },
		ArmL = { 1.28, 0, 0.62 },
		LegR = { 0.2, 0, 0.26 },
		LegL = { -0.2, 0, -0.26 },
		FootR = { 0.72, 0.4, 0.06 },
		FootL = { -0.72, -0.6, 0.4 },
	}),
	MiraCatch = pose({
		Torso = { 0, -0.72, -0.1, -0.62, 0.18, 0.05 },
		Head = { 0.4, 0, 0 },
		ArmR = { 0.75, 0, 0.55 },
		ArmL = { 0.55, 0, -0.35 },
		LegR = { 1.18, 0, 0.1 },
		LegL = { -0.49, 0, -0.1 },
		FootR = { 0.5, 0.65, 0.05 },
		FootL = { -0.5, -0.95, 0.62 },
	}),
	MiraGrab = pose({
		Torso = { 0.12, -1.2, -0.25, -0.88, -0.2, -0.24 },
		Head = { -0.35, 0, 0 },
		ArmR = { 0.9, 0, 0.1 },
		ArmL = { 0.95, 0, -0.2 },
		LegR = { 1.93, 0, 0.12 },
		LegL = { -0.41, 0, -0.1 },
		FootR = { 0.5, -1.2, 1.18 },
		FootL = { -0.5, 0.62, 0.08 },
	}),
	-- Up off the knee with the rifle's weight hung from her right hand, the other out for her balance; then (the first
	-- hand's shot) what she has heard; the sand by the crystal looked at, bent to it; and back from it on her heels.
	MiraLift = pose({
		Torso = { 0, -0.55, 0.05, -0.36, -0.1, -0.04 },
		Head = { -0.1, 0, 0 },
		ArmR = { 0.75, 0, 0.12 },
		ArmL = { 0.45, 0, -0.55 },
		FootR = { 0.5, -0.75, 0.5 },
		FootL = { -0.5, 0.5, 0.04 },
	}),
	MiraHear = pose({
		Torso = { 0.05, -0.05, 0.1, 0.04, 0.12, -0.03 },
		Head = { 0.02, 0, 0.06 },
		ArmR = { 1.05, 0, -0.2 },
		ArmL = { 1, 0, 0.5 },
		FootR = { 0.52, -0.2, 0.1 },
		FootL = { -0.48, 0.15, 0 },
	}),
	MiraPeer = pose({
		Torso = { -0.05, -0.22, -0.22, -0.34, -0.18, 0.05 },
		Head = { -0.05, 0.1, -0.12 },
		ArmR = { 0.72, 0, 0.08 },
		ArmL = { 0.8, 0, 0.35 },
		FootR = { 0.52, -0.35, 0.22 },
		FootL = { -0.48, 0.5, 0.02 },
	}),
	MiraStartle = pose({
		Torso = { 0, -0.2, 0.28, 0.24, 0.2, 0 },
		Head = { -0.1, -0.1, 0 },
		ArmR = { 1.2, 0, 0.3 },
		ArmL = { 1.35, 0, 0.2 },
		FootR = { 0.55, -0.7, 0.05 },
		FootL = { -0.48, 0.35, -0.12 },
	}),
	MiraAim = pose({
		Torso = { 0, -0.12, 0.05, -0.12, 0.12, 0.03 },
		Head = { -0.05, -0.1, -0.1 },
		ArmR = { 1.5, 0, 0.12 },
		ArmL = { 1.5, 0, 0.8 },
		LegR = { -0.16, 0, 0.14 },
		LegL = { 0.2, 0, -0.12 },
		FootR = { 0.5, -0.55, 0.16 },
		FootL = { -0.5, 0.35, -0.02 },
	}),
	-- Reyes back on the radio before he is upright, that arm out behind him for the others.
	ReyesLow = pose({
		Torso = { 0, -0.5, 0.05, -0.38, 0.2, 0.05 },
		Head = { -0.05, 0.1, 0.1 },
		ArmR = { 2.45, 0, 0.4 },
		ArmL = { -1.5, 0, -0.4 },
		LegR = { 0.4, 0, 0.14 },
		LegL = { -0.42, 0, -0.14 },
		FootR = { 0.5, 0.45, 0.05 },
		FootL = { -0.52, -0.75, 0.5 },
	}),
	-- Doc up off the sand behind Kane, still hunched, a hand out to his back.
	DocReach = pose({
		Torso = { 0, -0.3, -0.1, -0.26, -0.2, 0 },
		Head = { 0.12, 0.1, 0 },
		ArmR = { 0.95, 0, -0.55 },
		ArmL = { 1.75, 0, 0.05 },
		LegR = { -0.2, 0, 0.14 },
		LegL = { 0.26, 0, -0.14 },
		FootR = { 0.5, -0.4, 0.2 },
		FootL = { -0.5, 0.4, 0.04 },
	}),
	-- Squad Bravo's tells (Bravo.md): the one line of the body each has in the dig, in their crystal and in the photo
	-- (Photo takes the chest, head and arms), so one could be laid over the other. MiraChase: what she held has just
	-- left her hands, and she is after it whole: her right arm out long and up at it, the other flung back low. DocCover:
	-- something is about to land on him: down small, his left arm over his helmet, what he carries hugged in his
	-- right, his face out from under the arm to Kane.
	MiraChase = pose({
		Torso = { 0, -0.62, -0.35, -0.42, 0.55, -0.1 },
		Head = { 0.45, -0.4, 0 },
		ArmR = { 2.45, 0, 0.3 },
		ArmL = { -0.8, 0, -0.12 },
		LegR = { 0.82, 0, 0.06 },
		LegL = { -0.53, 0, -0.06 },
		FootR = { 0.45, 0.5, 0.05 },
		FootL = { -0.45, -0.9, 0.62 },
	}),
	DocCover = pose({
		Torso = { 0, -0.72, 0.05, -0.5, 0.2, -0.2 },
		Head = { -0.3, -0.45, -0.25 },
		ArmR = { 1, 0, -0.62 },
		ArmL = { 2.95, 0, 0.1 },
		LegR = { 1.19, 0, 0.18 },
		LegL = { -0.51, 0, -0.18 },
		FootR = { 0.52, -1.15, 1.12 },
		FootL = { -0.5, 0.5, 0.04 },
	}),
	-- The two others as the crystals took them: Reyes braced in a lunge, firing with one arm to the last, the other
	-- thrown out behind him to keep his people back; Kane his back to the danger, wide, both arms up and out over Doc,
	-- his gun still in his fist. (Mira and Doc on their tells.)
	ShutReyes = pose({
		Torso = { 0, -0.32, -0.1, -0.12, 0.5, 0 },
		Head = { 0.06, -0.42, 0 },
		ArmR = { 1.68, 0, 0.12 },
		ArmL = { -1.3, 0, -0.55 },
		LegR = { 0.66, 0, 0.08 },
		LegL = { -0.68, 0, -0.1 },
	}),
	ShutKane = pose({
		Torso = { 0, -0.22, -0.3, -0.36, 0, 0 },
		Head = { -0.35, 0, 0 },
		ArmR = { 2.75, 0, -0.1 },
		ArmL = { 2.6, 0, 0.25 },
		LegR = { -0.55, 0, 0.26 },
		LegL = { 0.6, 0, -0.26 },
	}),
	-- Standing easy, chin a little down.
	Cool = pose({
		Torso = { 0, 0, 0, -0.03, 0, 0 },
		Head = { -0.12, 0, 0 },
		ArmR = { 0.05, 0, 0.1 },
		ArmL = { 0.05, 0, -0.1 },
	}),
	-- At the console: leant on both hands on the desk, eyes up at the screen.
	Console = pose({
		Torso = { 0, -0.12, 0, -0.3, 0, 0 },
		Head = { 0.72, 0, 0 },
		ArmR = { 1.35, 0, 0.2 },
		ArmL = { 1.35, 0, -0.2 },
		LegR = { -0.12, 0, 0.08 },
		LegL = { -0.12, 0, -0.08 },
	}),
	-- A loss taken: the shoulders drop, the head with them.
	ConsoleLow = pose({
		Torso = { 0, -0.2, 0, -0.42, 0, 0 },
		Head = { -0.3, 0, 0 },
		ArmR = { 1.5, 0, 0.2 },
		ArmL = { 1.5, 0, -0.2 },
		LegR = { -0.16, 0, 0.08 },
		LegL = { -0.16, 0, -0.08 },
	}),
	-- The fist up over the shoulder, the body wound back.
	PunchUp = pose({
		Torso = { 0, 0, 0.1, 0.06, -0.3, 0 },
		Head = { -0.2, 0.2, 0 },
		ArmR = { 2.75, 0, 0.35 },
		ArmL = { 1.2, 0, -0.2 },
	}),
	-- The fist down in the desk, the whole body over it.
	PunchDown = pose({
		Torso = { 0, -0.3, -0.15, -0.6, 0.12, 0 },
		Head = { -0.42, 0, 0 },
		ArmR = { 1.78, 0, -0.35 },
		ArmL = { 1.62, 0, -0.2 },
		LegR = { -0.3, 0, 0.1 },
		LegL = { -0.2, 0, -0.1 },
	}),
	-- Still over the desk after the blow, what was in the arm gone out of it.
	Spent = pose({
		Torso = { 0, -0.22, -0.1, -0.46, 0.06, 0 },
		Head = { -0.5, 0, 0.04 },
		ArmR = { 1.62, 0, -0.1 },
		ArmL = { 1.55, 0, -0.2 },
		LegR = { -0.2, 0, 0.1 },
		LegL = { -0.16, 0, -0.1 },
	}),
	-- Up off the desk, the head turned down and away from the right hand coming up to the band (Reach puts the hand on it:
	-- the arm here is near where that is, so the two never part the long way round).
	HeadsetGrab = pose({
		Torso = { 0.04, -0.06, 0, -0.18, 0.08, 0.05 },
		Head = { -0.3, -0.1, 0.12 },
		ArmR = { 2.7, 0, -0.35 },
		ArmL = { 0.45, 0, -0.16 },
		LegR = { -0.06, 0, 0.08 },
		LegL = { -0.08, 0, -0.08 },
	}),
	-- Torn off: the arm straight up and out, the head ducked down and away out from under it.
	HeadsetLift = pose({
		Torso = { -0.06, -0.14, 0.04, -0.2, 0.12, 0.16 },
		Head = { -0.55, -0.1, 0.3 },
		ArmR = { 2.95, 0, 0.42 },
		ArmL = { 0.3, 0, -0.3 },
		LegR = { -0.04, 0, 0.1 },
		LegL = { -0.1, 0, -0.1 },
	}),
	-- Wound across the body: the chest turned away to the left, the headset carried over to the left shoulder, the eyes
	-- staying out to the right where it is going.
	HeadsetWind = pose({
		Torso = { 0.06, -0.1, 0.05, -0.14, 0.62, 0.07 },
		Head = { -0.08, -0.42, 0 },
		ArmR = { 1.3, 0, -1.05 },
		ArmL = { 0.45, 0, -0.55 },
		LegR = { 0.1, 0, 0.12 },
		LegL = { -0.16, 0, -0.1 },
	}),
	-- Hurled backhand out to the right and down at the floor: the chest unwound all the way round, the arm flung out
	-- straight, the other thrown the other way.
	HeadsetToss = pose({
		Torso = { -0.14, -0.18, 0, -0.22, -0.72, -0.12 },
		Head = { -0.2, -0.1, 0 },
		ArmR = { 0.5, 0, 1.5 },
		ArmL = { 0.7, 0, -0.75 },
		LegR = { -0.2, 0, 0.16 },
		LegL = { 0.14, 0, -0.1 },
	}),
	-- After it: still turned to where it went, breathing, the arm let fall (the head follows it: LookPoint).
	HeadsetAfter = pose({
		Torso = { 0, -0.08, 0, -0.16, -0.34, 0 },
		Head = { -0.15, 0, 0 },
		ArmR = { 0.15, 0, 0.32 },
		ArmL = { 0.2, 0, -0.12 },
		LegR = { -0.1, 0, 0.1 },
		LegL = { 0, 0, -0.1 },
	}),
	-- Straightened, the chin down, about to turn.
	Resolve = pose({
		Torso = { 0, 0, 0, -0.06, 0, 0 },
		Head = { -0.2, 0, 0 },
		ArmR = { 0.08, 0, 0.12 },
		ArmL = { 0.06, 0, -0.12 },
	}),
	-- Up and out for the shard as it comes (Cannon).
	CatchOut = pose({
		Torso = { 0, 0, 0, 0.04, -0.12, 0 },
		Head = { 0.34, 0, 0 },
		ArmR = { 2.45, 0, 0.12 },
		ArmL = { 0.25, 0, -0.34 },
		LegR = { -0.16, 0, 0.18 },
		LegL = { 0.14, 0, -0.18 },
	}),
	-- The shard flipped over the head from the right hand to the left (Shard): the arm drawn down with it, thrown up
	-- and across with the left coming for it, taken.
	TossDip = pose({
		Torso = { 0, -0.05, 0, -0.06, -0.12, -0.03 },
		Head = { 0.24, -0.1, 0 },
		ArmR = { 2.2, 0, 0.1 },
		ArmL = { 0.75, 0, -0.3 },
	}),
	TossUp = pose({
		Torso = { 0, 0.05, 0, 0.1, 0.14, 0.05 },
		Head = { 0.5, 0.14, 0 },
		ArmR = { 3.0, 0, -0.18 },
		ArmL = { 2.1, 0, -0.16 },
	}),
	Taken = pose({
		Torso = { 0, 0, 0, 0.02, 0.1, 0.02 },
		Head = { 0.22, 0.22, 0 },
		ArmR = { 0.45, 0, 0.3 },
		ArmL = { 2.2, 0, -0.1 },
	}),
	-- The shard before the chest in the left hand, on the way to the pod.
	Carry = pose({
		Torso = { 0, 0, 0, -0.03, 0, 0 },
		Head = { -0.03, 0, 0 },
		ArmR = { 0, 0, 0.07 },
		ArmL = { 1.36, 0, -0.12 },
	}),
	-- A pod coming down before them: down on spread legs into its blast, the free arm up before the face, the shard
	-- kept back from it.
	Blast = pose({
		Torso = { 0, -0.12, 0, -0.2, 0.12, 0 },
		Head = { -0.18, 0, 0 },
		ArmR = { 1.75, 0, -0.5 },
		ArmL = { 0.6, 0, -0.3 },
		LegR = { -0.34, 0, 0.08 },
		LegL = { 0.32, 0, -0.08 },
	}),
	-- The caller thrust up overhead, the body stretched up under it, the head back to it.
	CallerUp = pose({
		Torso = { 0, 0.06, 0, 0.12, 0.08, 0 },
		Head = { 0.42, 0, 0 },
		ArmR = { 3.05, 0, 0.18 },
		ArmL = { 0.3, 0, -0.42 },
		LegR = { -0.12, 0, 0.18 },
		LegL = { 0.1, 0, -0.18 },
	}),
	-- The caller up before the chest in both hands, the weight set, the head over it (the hands are Device's): the
	-- ending film's, as are the three after it.
	DeviceUp = pose({
		Torso = { 0, -0.05, 0, -0.04, 0, 0 },
		Head = { -0.3, 0.12, 0 },
		ArmR = { 1.2, 0, -0.5 },
		ArmL = { 1.3, 0, 0.4 },
		LegR = { -0.16, 0, 0.1 },
		LegL = { 0.16, 0, -0.1 },
	}),
	-- The head come up off the caller to what is coming.
	DeviceLook = pose({
		Torso = { 0, -0.05, 0.04, 0.05, 0, 0 },
		Head = { 0.26, 0, 0 },
		ArmR = { 1.2, 0, -0.5 },
		ArmL = { 1.3, 0, 0.4 },
		LegR = { -0.16, 0, 0.1 },
		LegL = { 0.16, 0, -0.1 },
	}),
	-- The hand at the brow, then thrown off it: the goodbye.
	Brow = pose({
		Torso = { 0, 0, 0, 0.03, 0, 0 },
		Head = { 0.08, 0, 0 },
		ArmR = { 2.5, 0, 0.55 },
		ArmL = { 0.05, 0, -0.08 },
	}),
	BrowOff = pose({
		Torso = { 0, 0, 0, 0.05, -0.1, 0 },
		Head = { 0.1, 0, 0 },
		ArmR = { 1.6, 0, 1.3 },
		ArmL = { 0.05, 0, -0.08 },
	}),
})
local POSES = Commander.POSES

export type TBody = {
	Model: Model,
	Root: BasePart,
	Parts: { BasePart },
	Joints: { Motor6D },
	C0: { CFrame },
	C1: { CFrame },
	Clips: Clips.TClips?,
	Value: { number },
	Velocity: { number },
	Target: { number },
	Frequency: number,
	Damping: number,
	Gait: number,
	Phase: number,
	Speed: number,
	TurnSpeed: number,
	Facing: Vector3?,
	Path: any,
	Clip: any,
	Blend: any,
	Last: { CFrame }?,
	LastFrame: CFrame?,
	WasAt: Vector3?,
	LookPoint: Vector3?,
	LookYaw: number,
	LookPitch: number,
	Reach: any,
	-- The caller held before the chest in both hands (Device), nil when it is not.
	Device: TDevice?,
	HeadOut: CFrame?,
	-- Where the body is (its root as it would stand), and where its root part is held instead when it is (Anchor).
	Frame: CFrame,
	Anchor: CFrame?,
	-- The scene's own space it is acted in (bravoHome), Frame and everything asked of the body told in it: nil, the world's.
	Origin: CFrame?,
	Style: string,
	-- A foot come down ("Left", "Right"): of a stride, a clip (`isOnPod`: on the pod's metal) or a standing body's feet.
	OnStep: ((foot: string, scale: number, isOnPod: boolean?) -> ())?,
	-- Breathing (Breathe): breaths a second, how deep, its phase and its clock, nil for none; and the pose with the
	-- breath on it, reused.
	Breath: TBreath?,
	Shown: { number },
	-- A layer laid over the rest (Over), nil for none.
	Over: ((parts: { CFrame }) -> ())?,
	-- The studs of a cycle of its stride (Steps), nil for its style's own.
	Cycle: number?,
	-- Where each foot stands while it is down (a firm style's), and how far its leg is moved over to keep it there.
	Planted: { { At: Vector3?, Off: Vector3 } },
	-- How much of each arm stays the pose's while the body strides (an arm carrying something), 0 none.
	KeepR: number,
	KeepL: number,
	-- Its feet (Stand), nil for a body whose legs are its pose's alone.
	Stood: TStood?,
}

-- One foot of a standing body: its spot on the floor and the way it points, its leg's lean and how fast that turns;
-- while it is carried to a new one, from where, for how long and how far into it (nil: down).
type TFoot = {
	Spot: Vector3,
	Yaw: number,
	Lean: number,
	LeanSpeed: number,
	From: Vector3,
	FromYaw: number,
	Age: number?,
	For: number,
	Rise: number,
	-- How loud it lands (a share): as far as it was carried, a stance shifted softly.
	Loud: number,
}
-- The two (right, left; nil until first stood), what the stance wants of them, the pose as its parts are come to, the
-- weight's sway and its speed, where the body was and how fast it goes, and how fast the look turns.
type TStood = {
	Feet: { TFoot }?,
	Want: { { number } },
	Aim: { number },
	Sway: number,
	SwaySpeed: number,
	Dip: number,
	Was: Vector3?,
	Speed: Vector3,
	LookSpeedYaw: number,
	LookSpeedPitch: number,
}

-- A body breathing over its pose: the chest rising and opening with each breath, the head kept level, and the weight
-- swayed slowly from foot to foot (its legs stand where they are).
type TBreath = { Rate: number, Depth: number, Phase: number, Clock: number }

-- The caller (its Body part, which every other part is welded to, and its Button's weld) held before the chest: the
-- thumb `Reach` studs off the button (0 pressing it), brought `Share` of the way up (0 to 1).
export type TDevice = {
	Body: BasePart,
	Button: Weld?,
	ButtonRest: CFrame,
	Reach: number,
	Share: number,
	-- The button's push last written (in steps), so it is written only when it changes.
	Pushed: number,
}

-- `character` as it stands, copied to be posed: nothing in it runs, moves by itself or is touched. Nil if it cannot be.
function Commander.Copy(character: Model): Model?
	local was = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = was
	if not copy then return nil end
	for _, item in copy:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Animator") or item:IsA("Tool") or item:IsA("ForceField") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = false
			item.CanCollide, item.CanQuery, item.CanTouch, item.Massless = false, false, false, true
			item.LocalTransparencyModifier = 0
		end
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.EvaluateStateMachine = false
		humanoid.PlatformStand = true
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	copy.Name = "Commander"
	return copy
end

-- `model` touched by nothing, its collisions off: its Humanoid turns its torso's on again each time it comes into the
-- Workspace (Copy's are off only until then). Standing where the player's own body does, that torso was a wall right
-- behind them to the camera's own check: it threw the view 12 studs in and out again on its way home (2026-12-26).
function Commander.Quiet(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then part.CanCollide = false end
	end
end

-- The R6 model `model` (its HumanoidRootPart anchored and its joints put back to R6's own by this), sampling clips from
-- `clips`.
function Commander.New(model: Model, clips: Clips.TClips?): TBody
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local torso = model:FindFirstChild("Torso") :: BasePart
	root.Anchored = true
	Commander.Quiet(model)
	local parts, joints, c0s, c1s = {}, {}, {}, {}
	for i, name in JOINT_NAMES do
		local holder = if i == 1 then root else torso
		local joint = holder:FindFirstChild(name) :: Motor6D
		joint.C0, joint.C1 = R6[i][1], R6[i][2]
		joints[i], c0s[i], c1s[i] = joint, R6[i][1], R6[i][2]
		parts[i] = model:FindFirstChild(PART_NAMES[i]) :: BasePart
	end
	return {
		Model = model,
		Root = root,
		Parts = parts,
		Joints = joints,
		C0 = c0s,
		C1 = c1s,
		Clips = clips,
		Value = table.clone(POSES.Stand),
		Velocity = table.create(COUNT, 0),
		Target = POSES.Stand,
		Frequency = 5,
		Damping = 1,
		Gait = 0,
		Phase = 0,
		Speed = 0,
		TurnSpeed = 0,
		Facing = nil,
		Path = nil,
		Clip = nil,
		Blend = nil,
		Last = nil,
		LastFrame = nil,
		WasAt = nil,
		LookPoint = nil,
		LookYaw = 0,
		LookPitch = 0,
		Reach = nil,
		Device = nil,
		HeadOut = nil,
		Frame = root.CFrame,
		Anchor = nil,
		Origin = nil,
		Style = "Stalk",
		OnStep = nil,
		Breath = nil,
		Shown = table.create(COUNT, 0),
		Over = nil,
		Cycle = nil,
		Planted = { { At = nil, Off = Vector3.zero }, { At = nil, Off = Vector3.zero } },
		KeepR = 0,
		KeepL = 0,
		Stood = nil,
	}
end

-- Blends what comes next from where the body is now, over `seconds`.
local function blend(body: TBody, seconds: number)
	if not body.Last then return end
	body.Blend = { From = table.clone(body.Last), Root = body.LastFrame, Age = 0, For = seconds, Offsets = nil }
end

function Commander.Pose(body: TBody, target: { number }, frequency: number?, damping: number?)
	body.Target = target
	body.Frequency = frequency or 5
	body.Damping = damping or 1
	if body.Clip then
		blend(body, 0.3)
		body.Clip = nil
	end
end

-- The body breathes over whatever it does, `rate` breaths a second, `depth` deep (1 a calm breath), each on its own
-- `phase`; nil stops it. Its rate and depth change with no jump.
function Commander.Breathe(body: TBody, rate: number?, depth: number?, phase: number?)
	if not rate then
		body.Breath = nil
		return
	end
	local breath = body.Breath
	if breath then
		-- The same moment of the breath at the new rate.
		breath.Phase += 2 * math.pi * (breath.Rate - rate) * breath.Clock
		breath.Rate, breath.Depth = rate, depth or 1
		return
	end
	body.Breath = { Rate = rate, Depth = depth or 1, Phase = phase or 0, Clock = 0 }
end

-- Puts the body on a pose at once (a cut).
function Commander.Snap(body: TBody, target: { number })
	body.Target = target
	body.Value = table.clone(target)
	for i = 1, COUNT do
		body.Velocity[i] = 0
	end
	body.Clip, body.Blend, body.Last, body.Path, body.Reach, body.Facing = nil, nil, nil, nil, nil, nil
	body.Gait, body.Speed, body.TurnSpeed, body.LookYaw, body.LookPitch = 0, 0, 0, 0, 0
	body.WasAt = nil
	-- Its feet are stood afresh where it is next seen.
	local stood = body.Stood
	if stood then
		stood.Feet, stood.Was, stood.Speed = nil, nil, Vector3.zero
		stood.Aim = table.clone(target)
		stood.Sway, stood.SwaySpeed, stood.Dip, stood.LookSpeedYaw, stood.LookSpeedPitch = 0, 0, 0, 0, 0
	end
end

-- A push on one channel (radians or studs a second): a flinch that the spring takes back.
function Commander.Kick(body: TBody, channel: number, speed: number)
	body.Velocity[channel] += speed
end

-- Plays a clip from `from` seconds in at `rate`, until a pose is asked for; blended in over `seconds`.
function Commander.Clip(body: TBody, name: string, rate: number?, from: number?, seconds: number?)
	blend(body, seconds or 0.3)
	-- A pod's clip says where its feet come down (podClips): the next one still to come.
	local info = podClips.CLIPS[name]
	local steps = if info then info.Steps else {}
	local upcoming = 1
	while steps[upcoming] and steps[upcoming].At < (from or 0) do
		upcoming += 1
	end
	body.Clip = { Name = name, Time = from or 0, Rate = rate or 1, Steps = steps, Next = upcoming }
	body.Gait, body.Speed, body.Path = 0, 0, nil
end

-- A layer over whatever the body does (its clip, pose and reach), under the blend and the look: `over` is handed the
-- six parts' frames on their Part0s (the torso on the root, the rest on the torso) each frame and rewrites what it acts
-- (a scene's keyed acting over a seated clip). Nil lets it go.
function Commander.Over(body: TBody, over: ((parts: { CFrame }) -> ())?)
	body.Over = over
end

-- The right hand put on the point `at()` gives, by `weight` (0 to 1, eased by whoever asks); nil lets it go.
function Commander.Reach(body: TBody, at: (() -> Vector3)?, weight: number?)
	body.Reach = if at then { At = at, Weight = weight or 1 } else nil
end

-- The caller `body` (anchored here, its parts welded to it; `button` its Button's weld) held before the chest in both
-- hands: the left round its foot, the right thumb `reach` studs off its button, brought `share` of the way up. Nil lets
-- it go (the caller is left where it was: hide it).
function Commander.Device(body: TBody, caller: BasePart?, button: Weld?, reach: number?, share: number?)
	if not caller then
		body.Device = nil
		return
	end
	local device = body.Device
	if not device or device.Body ~= caller then
		caller.Anchored = true
		local made: TDevice = {
			Body = caller,
			Button = button,
			ButtonRest = if button then button.C0 else CFrame.identity,
			Reach = 0.6,
			Share = 1,
			Pushed = 0,
		}
		body.Device = made
		device = made
	end
	local held = device :: TDevice
	held.Reach = reach or held.Reach
	held.Share = share or held.Share
end

-- Walks along `points` at `speed` studs a second: gathering pace, turning as it goes and easing to a stand at the end,
-- where it turns to `facing` when given.
function Commander.Go(body: TBody, points: { Vector3 }, speed: number, facing: Vector3?)
	body.Path = { Points = points, Index = 1, Speed = speed, Facing = facing }
end

-- Turns on the spot to face along `way`, stepping round.
function Commander.Face(body: TBody, way: Vector3)
	body.Facing = Vector3.new(way.X, 0, way.Z).Unit
end

function Commander.Place(body: TBody, at: CFrame)
	body.Frame = at
	if not body.Anchor then body.Root.CFrame = at end
	body.Facing, body.Path, body.WasAt, body.Speed = nil, nil, nil, 0
end

-- The root part held at `at` while the body goes where Place and Go put it, carried by the torso's joint; nil lets it
-- go with the body again (where the body is: hold it where it will be wanted). A root moved under a body playing on
-- shows it a frame at the new place in the old pose (a joint's Transform reaches its part a frame after the root), so a
-- walk into a clip that holds the root on a pod's seat has the root waiting on the seat from the start.
function Commander.Anchor(body: TBody, at: CFrame?)
	body.Anchor = at
	local stood = at or body.Frame
	local origin = body.Origin
	body.Root.CFrame = if origin then origin * stood else stood
end

-- The torso's frame at `from` seconds into clip `name` played with the root at `root`: where the clip has the body.
function Commander.ClipStart(body: TBody, name: string, from: number, root: CFrame): CFrame
	local at = Clips.At(body.Clips :: Clips.TClips, name, from)[1]
	return root * body.C0[1] * at * body.C1[1]:Inverse()
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- The root a frame along its path or round to its facing.
local function drive(body: TBody, dt: number)
	local path = body.Path
	local frame = body.Frame
	local look = frame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local wanted = nil
	local position = frame.Position
	if path then
		local goal = path.Points[path.Index]
		local to = (goal - position) * Vector3.new(1, 0, 1)
		while path.Index < #path.Points and to.Magnitude < 1.6 do
			path.Index += 1
			goal = path.Points[path.Index]
			to = (goal - position) * Vector3.new(1, 0, 1)
		end
		local left = to.Magnitude
		for i = path.Index, #path.Points - 1 do
			left += (path.Points[i + 1] - path.Points[i]).Magnitude
		end
		local target = math.min(path.Speed, math.sqrt(2 * Tune.ACCEL * 0.55 * math.max(left - 0.04, 0)))
		body.Speed += math.clamp(target - body.Speed, -Tune.ACCEL * 2 * dt, Tune.ACCEL * dt)
		if left < 0.06 then
			body.Speed, body.Path = 0, nil
			if path.Facing then body.Facing = path.Facing.Unit end
		else
			wanted = math.atan2(-to.X, -to.Z)
			-- It goes the way it faces, closing on the line as it comes round: a body turned away first turns.
			local off = wrap(wanted - yaw)
			local heading = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
				:Lerp(to.Unit, 1 - math.clamp(math.abs(off) / 1.4, 0, 0.75))
			-- Never the way it faces while that is away from the goal: turned round on the spot first, or a body
			-- facing a desk walks into it as it turns from it.
			local step = if heading:Dot(to) <= 0
				then 0
				else math.min(
					body.Speed * math.max(0.12, math.cos(math.min(math.abs(off), 1.5))) * dt,
					to.Magnitude
				)
			position += heading.Unit * step
			position = Vector3.new(position.X, position.Y + (goal.Y - position.Y) * math.min(1, dt * 8), position.Z)
		end
	end
	if not wanted and body.Facing then wanted = math.atan2(-body.Facing.X, -body.Facing.Z) end
	if wanted then
		local off = wrap(wanted - yaw)
		local rate = math.clamp(off * 6, -Tune.TURN_RATE, Tune.TURN_RATE)
		body.TurnSpeed += (rate - body.TurnSpeed) * math.min(1, dt * 9)
		yaw += body.TurnSpeed * dt
		body.Frame = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
	else
		body.TurnSpeed = 0
		if path then body.Frame = CFrame.new(position) * frame.Rotation end
	end
end

local function limb(v: { number }, start: number, joint: Vector3, onPart: Vector3): CFrame
	return CFrame.new(joint) * CFrame.Angles(v[start], v[start + 1], v[start + 2]) * CFrame.new(onPart)
end

-- Each part's frame on its Part0 for channel values. A standing body's legs stay where they stand while the torso tips,
-- turns and sinks over them; a body sunk below its hips takes them with it.
local function frames(v: { number }): { CFrame }
	local torso = CFrame.new(v[TORSO], v[TORSO + 1], v[TORSO + 2])
		* CFrame.Angles(v[TORSO + 3], v[TORSO + 4], v[TORSO + 5])
	local ride = math.clamp((-v[TORSO + 1] - 0.5) / 0.4, 0, 1)
	local stood = torso:ToObjectSpace(
		CFrame.new(v[TORSO] * 0.55, 0, v[TORSO + 2] * 0.35) * CFrame.Angles(0, v[TORSO + 4] * 0.35, 0)
	)
	local under = stood:Lerp(CFrame.identity, ride)
	return {
		torso,
		CFrame.new(0, 1, 0) * CFrame.Angles(v[HEAD], v[HEAD + 1], v[HEAD + 2]) * CFrame.new(0, 0.5, 0),
		limb(v, ARM_R, Vector3.new(1, 0.5, 0), Vector3.new(0.5, -0.5, 0)),
		limb(v, ARM_L, Vector3.new(-1, 0.5, 0), Vector3.new(-0.5, -0.5, 0)),
		under * limb(v, LEG_R, Vector3.new(0.5, -1, 0), Vector3.new(0, -1, 0)),
		under * limb(v, LEG_L, Vector3.new(-0.5, -1, 0), Vector3.new(0, -1, 0)),
	}
end

-- What pose `v` wants of the two feet: its own FootR and FootL, or where its legs' turns put their soles, never wider or
-- longer than a stance is.
local function footing(v: { number }): { { number } }
	local known = FEET[v]
	if known then return known end
	local parts = frames(v)
	local made = {}
	for i, side in { 1, -1 } do
		local leg = parts[1] * parts[4 + i]
		local sole = leg * Vector3.new(0, -1, 0)
		local up = leg.UpVector
		made[i] = {
			side * math.clamp(sole.X * side, 0.4, 0.82),
			math.clamp(-sole.Z, -0.65, 0.6),
			math.clamp(math.atan2(-up.Z, up.Y), -0.3, 0.35),
		}
	end
	if table.isfrozen(v) then FEET[v] = made end
	return made
end

-- The body stands on feet of its own from here: each sole stays on its spot on the floor whatever the body does over
-- it, and is stepped to a new one, one at a time, when the stance or the body has moved off it (a shove is staggered
-- out of, a turn is stepped round, a crouch puts a knee down); a pose is come to a part after another and the head turns
-- on a spring. Walked (Go), it steps along on the same feet, its arms still the pose's. A clip has its own legs.
function Commander.Stand(body: TBody)
	body.Stood = {
		Feet = nil,
		Want = footing(body.Target),
		Aim = table.clone(body.Value),
		Sway = 0,
		SwaySpeed = 0,
		Dip = 0,
		Was = nil,
		Speed = Vector3.zero,
		LookSpeedYaw = 0,
		LookSpeedPitch = 0,
	}
end

-- The stance a standing body's feet take, when its pose is worked out each frame (AtEase's keys) and names none.
function Commander.Footing(body: TBody, target: { number })
	local stood = body.Stood
	if stood then stood.Want = footing(target) end
end

local function transforms(body: TBody, parts: { CFrame }): { CFrame }
	local out = table.create(6)
	for i = 1, 6 do
		out[i] = body.C0[i]:Inverse() * parts[i] * body.C1[i]
	end
	return out
end

-- A periodic curve through sixteen evenly spaced keys at `u` (0 to 1), smooth through every key.
local function loop16(keys: { number }, u: number): number
	local at = (u % 1) * 16
	local i = math.floor(at)
	local s = at - i
	local v0, v1, v2, v3 = keys[(i - 1) % 16 + 1], keys[i % 16 + 1], keys[(i + 1) % 16 + 1], keys[(i + 2) % 16 + 1]
	local m1, m2 = (v2 - v0) / 2, (v3 - v1) / 2
	local s2, s3 = s * s, s * s * s
	return (2 * s3 - 3 * s2 + 1) * v1 + (s3 - 2 * s2 + s) * m1 + (-2 * s3 + 3 * s2) * v2 + (s3 - s2) * m2
end

-- How much of the weight a leg at `p` of its cycle carries (the two legs' add to about 1).
local function stance(p: number): number
	p %= 1
	local function smooth(x: number): number
		x = math.clamp(x, 0, 1)
		return x * x * (3 - 2 * x)
	end
	return if p < 0.3 then smooth(p / 0.08) else 1 - smooth((p - 0.5) / 0.08)
end

-- One leg at `p`: its swing (radians, forward and up as the channels have it), its top ahead of the hip, its slide.
local function leg(p: number, g: number, reach: number): (number, number, number)
	local swing = math.rad(loop16(REF_SWING, p)) * reach * g
	local ahead = STAND_AHEAD + (loop16(REF_AHEAD, p) * reach - STAND_AHEAD) * g
	return -swing, ahead, loop16(REF_ALONG, p) * g
end

-- The studs the body goes in one cycle of a stride `reach` times the reference's: how far a planted sole travels back
-- under it over its stance.
local function cycleStuds(reach: number): number
	local function sole(p: number): number
		local x, ahead, along = leg(p, 1, reach)
		return ahead + (2 - along) * math.sin(x)
	end
	return (sole(0) - sole(0.5)) / 0.5
end
local CYCLE_STUDS = {}
for name, style in STYLES do
	CYCLE_STUDS[name] = cycleStuds(style.Reach)
end

-- The stride's parts at phase `p` (the left leg's; the right is half a cycle on), at gait `g`, over pose values `v`, in
-- `style`: the legs hang from the hips at the reference's numbers, the hips ride at the height the weighted legs stand
-- them at, and the chest, the arms and the head go over them as the style has it, each on a beat of its own.
local function stride(v: { number }, p: number, g: number, style: TStyle): { CFrame }
	local u = table.clone(v)
	local wave = 2 * math.pi
	local function mix(i: number, value: number)
		u[i] = v[i] * (1 - g) + g * value
	end
	-- How much a foot's landing is in the body now: twice a cycle, a little after each foot comes down.
	local landed = (0.5 + 0.5 * math.cos(2 * wave * (p - 0.08))) ^ 2
	local headLanded = (0.5 + 0.5 * math.cos(2 * wave * (p - 0.13))) ^ 2
	local twist = style.Twist * math.cos(wave * (p - 0.02))
	mix(TORSO, style.Sway * math.sin(wave * (p - 0.04)))
	mix(TORSO + 2, 0.08)
	mix(TORSO + 3, -(style.Lean + style.Nod * landed))
	mix(TORSO + 4, twist)
	mix(TORSO + 5, -style.Roll * math.sin(wave * (p - 0.04)))
	mix(HEAD, style.Head - style.Bob * headLanded + style.Nod * 0.6 * landed)
	mix(HEAD + 1, -0.7 * twist)
	mix(HEAD + 2, 0.4 * style.Roll * math.sin(wave * (p - 0.12)))
	-- Each arm against its leg, the right a little ahead of the left, with a beat of its own on the way through.
	local right = wave * (p - 0.05 - style.Late)
	local left = wave * (p - 0.09 - style.Late)
	mix(ARM_R, style.Ahead + style.Swing * (math.cos(right) + 0.12 * math.cos(2 * right + 0.6)))
	mix(ARM_R + 2, style.Out + 0.03 * math.cos(right))
	mix(ARM_L, style.Ahead * 0.9 - style.Swing * 0.92 * (math.cos(left) - 0.1 * math.cos(2 * left + 1.1)))
	mix(ARM_L + 2, -(style.Out * 0.94 + 0.03 * math.cos(left)))

	-- The hips at the height the legs that carry the weight stand them at, their soles on the floor (3 under the root).
	local legs = {}
	local high, weights = 0, 0
	for i, at in { p + 0.5, p } do
		local x, ahead, along = leg(at, g, style.Reach)
		local need = -2 - (along - 2) * math.cos(x)
		local w = stance(at) + 1e-3
		high += need * w
		weights += w
		legs[i] = { x, ahead, along }
	end
	u[TORSO + 1] = v[TORSO + 1] * (1 - g) + g * (high / weights - style.Drop * landed)
	local parts = frames(u)
	local torso = parts[1]
	local pelvis = CFrame.new(u[TORSO], u[TORSO + 1], u[TORSO + 2]) * CFrame.Angles(0, u[TORSO + 4] * 0.5, 0)
	for i, side in { 0.5, -0.5 } do
		local x, ahead, along = legs[i][1], legs[i][2], legs[i][3]
		if style.IsFirm then
			local sole = pelvis.Y - 1 + (along - 2) * math.cos(x) - 0.2 * math.abs(math.sin(x))
			along += math.max(-3 - sole, 0) / math.max(math.cos(x), 0.4)
		end
		local hip = Vector3.new(side, -1, -ahead)
		local mine = pelvis * CFrame.new(hip) * CFrame.Angles(x, 0, 0) * CFrame.new(0, along - 1, 0)
		parts[4 + i] = parts[4 + i]:Lerp(torso:ToObjectSpace(mine), g)
	end
	return parts
end

-- The joints' values that put the body, where it was placed, in the pose of `model`, a live R6 body, and that body's
-- parts. Nil when it is not whole.
local function poseOf(body: TBody, model: Model): ({ CFrame }?, { CFrame }?)
	local c0s, c1s = body.C0, body.C1
	local parts = {}
	for i, name in PART_NAMES do
		local part = model:FindFirstChild(name)
		if not part or not part:IsA("BasePart") then return nil, nil end
		parts[i] = part.CFrame
	end
	local out = table.create(6)
	out[1] = c0s[1]:Inverse() * body.Frame:ToObjectSpace(parts[1]) * c1s[1]
	for i = 2, 6 do
		out[i] = c0s[i]:Inverse() * parts[1]:ToObjectSpace(parts[i]) * c1s[i]
	end
	return out, parts
end

-- Stands in the very pose of `model` this frame (placed where its root is), with nothing of its own: a copy kept ready
-- out of sight, so it is there already on the frame it takes over (a joint's Transform reaches its part a frame or two
-- late, and an anchored root showed it at its anchor meanwhile).
function Commander.Mirror(body: TBody, model: Model)
	local out = poseOf(body, model)
	if not out then return end
	local anchor = body.Anchor
	if anchor then out[1] = body.C0[1]:Inverse() * anchor:ToObjectSpace(body.Frame) * body.C0[1] * out[1] end
	for i, joint in body.Joints do
		joint.Transform = out[i]
	end
end

-- Takes over from `model`, a live R6 body, where the body was placed: in its very pose, let go of over `seconds`, its
-- stride where that body's legs are in theirs (`legs`: how fast its left and right swing, radians a second, going
-- `speed` studs a second), so a body seen running goes on running.
function Commander.Match(body: TBody, model: Model, seconds: number, legs: { number }, speed: number)
	local out, parts = poseOf(body, model)
	if not out or not parts then return end
	body.Last, body.LastFrame = out, body.Frame
	blend(body, seconds)
	body.Speed = speed
	if speed < 2 then return end
	body.Gait = 1
	-- The phase whose legs are nearest both where these are and which way they are going.
	local style = STYLES[body.Style]
	local rate = speed / CYCLE_STUDS[body.Style]
	local best, bestOff = 0, math.huge
	for step = 0, 31 do
		local p = step / 32
		local off = 0
		for i, at in { p, p + 0.5 } do
			local up = body.Frame:VectorToObjectSpace(parts[7 - i].UpVector)
			local x = leg(at, 1, style.Reach)
			local later = leg(at + 0.02, 1, style.Reach)
			off += (x - math.atan2(up.Z, up.Y)) ^ 2 + (((later - x) / 0.02 * rate - legs[i]) * 0.05) ^ 2
		end
		if off < bestOff then
			best, bestOff = p, off
		end
	end
	body.Phase = best
end

-- Its stride over the next `studs` made to end at `phase` of its cycle (the left foot's: 0 as it lands), its steps a
-- little longer or shorter for it, so what goes on from there finds the feet where it has them.
function Commander.StepTo(body: TBody, studs: number, phase: number)
	local own = studs / CYCLE_STUDS[body.Style]
	local over = (phase - body.Phase) % 1
	local cycles = over + math.max(math.round(own - over), 0)
	body.Cycle = studs / math.max(cycles, 0.5)
end

-- The right arm's frame on the torso for its hand to be on `point` (the torso's space): turned as the poses turn an arm
-- (CFrame.Angles(x, 0, z), so going to or from a pose never swings it the other way round its length), slid out of or
-- into its shoulder to reach.
local ARM_HAND = Vector3.new(0.5, -1.5, 0)
local ARM_LONG = ARM_HAND.Magnitude
local ARM_PHASE = math.atan2(ARM_HAND.Unit.Y, ARM_HAND.Unit.X)
local function armTo(point: Vector3): CFrame
	local shoulder = Vector3.new(1, 0.5, 0)
	local to = point - shoulder
	local d = to.Unit
	local a = ARM_HAND.Unit
	-- Out to the side first (z), so the hand is as far across as it must be; then forward and up (x).
	local spread = math.acos(math.clamp(d.X, -1, 1))
	local z = spread - ARM_PHASE
	local low = a.X * math.sin(z) + a.Y * math.cos(z)
	if low > 0 then
		z = -spread - ARM_PHASE
		low = a.X * math.sin(z) + a.Y * math.cos(z)
	end
	local x = if math.abs(low) > 1e-4 then math.atan2(d.Z / low, d.Y / low) else 0
	local slide = math.clamp(to.Magnitude - ARM_LONG, -Tune.SLIDE_IN, Tune.SLIDE_OUT)
	return CFrame.new(shoulder + d * slide) * CFrame.Angles(x, 0, z) * CFrame.new(0.5, -0.5, 0)
end

-- The left arm's frame on the torso for its hand to be on `point`: armTo's mirrored across the body.
local function mirror(frame: CFrame): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = frame:GetComponents()
	return CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
end

local function armToLeft(point: Vector3): CFrame
	return mirror(armTo(Vector3.new(-point.X, point.Y, point.Z)))
end

-- The right arm's frame on the torso (the left's with `isLeft`) for the end of its hand to be on `point`, the torso's
-- space: for a layer (Over) that puts a hand on something.
function Commander.ArmTo(point: Vector3, isLeft: boolean): CFrame
	return if isLeft then armToLeft(point) else armTo(point)
end

-- Where the caller is held off the torso's frame (the ending film's hold, its foot the frame's origin): the button
-- turned up to the face, the right hand coming down on it from over the top. The game's model's Body stands
-- CALLER_FOOT over its foot.
local CALLER_FOOT = 1.18
local CALLER_PUSH = 0.07
local function holdDevice(device: TDevice, torso: CFrame, parts: { CFrame })
	local up = device.Share
	local held = torso
		* CFrame.new(-0.1, -0.62 - 1.1 * (1 - up), -1.66 + 0.5 * (1 - up))
		* CFrame.Angles(0, math.pi, 0)
		* CFrame.Angles(0.62, 0, 0)
	device.Body.CFrame = held * CFrame.new(0, CALLER_FOOT, 0)
	-- The button goes in under the thumb, in four steps.
	local pushed = math.floor(math.clamp(1 - device.Reach / 0.05, 0, 1) * 4 + 0.5) / 4
	local button = device.Button
	if button and pushed ~= device.Pushed then
		device.Pushed = pushed
		button.C0 = device.ButtonRest * CFrame.new(0, 0, CALLER_PUSH * pushed)
	end
	local face = held * Vector3.new(0, 0.6, -0.41)
	local thumb = face + held:VectorToWorldSpace(-Vector3.zAxis) * device.Reach
	local foot = held * Vector3.new(-0.1, 0.2, 0.2)
	parts[3] = parts[3]:Lerp(armTo(torso:PointToObjectSpace(thumb)), up)
	parts[4] = parts[4]:Lerp(armToLeft(torso:PointToObjectSpace(foot)), up)
end

-- A stride's feet held where they came down until they lift, the leg moved over whole (it keeps its angle: a leg aimed
-- from its foot at its hip reads wrong, Animations.md 56), then let back over the way through.
local PLANT_FROM, PLANT_TO, PLANT_MOST = 0.03, 0.5, 0.7
local function hold(body: TBody, frame: CFrame, parts: { CFrame }, dt: number)
	local torso = frame * parts[1]
	for i, at in { body.Phase + 0.5, body.Phase } do
		local plant = body.Planted[i]
		local p = at % 1
		local sole = torso * parts[4 + i] * Vector3.new(0, -1, 0)
		if p >= PLANT_FROM and p < PLANT_TO then
			local spot = plant.At or sole + plant.Off
			plant.At = spot
			local off = (spot - sole) * Vector3.new(1, 0, 1)
			plant.Off = if off.Magnitude > PLANT_MOST then off.Unit * PLANT_MOST else off
		else
			plant.At = nil
			plant.Off *= math.exp(-9 * dt)
		end
		if plant.Off.Magnitude > 1e-3 then parts[4 + i] = torso:ToObjectSpace(torso * parts[4 + i] + plant.Off) end
	end
end

local function turnTo(from: number, to: number): number
	return (to - from + math.pi) % (2 * math.pi) - math.pi
end

-- A standing body's feet, a frame: each kept on its spot or stepped to where the stance wants it, ahead of a body that
-- is going somewhere; and the legs over them.
local function tread(body: TBody, stood: TStood, v: { number }, parts: { CFrame }, dt: number)
	local frame = body.Frame
	local look = frame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local floor = frame.Position.Y - 3
	local torso = frame * parts[1]
	local want = stood.Want
	local feet = stood.Feet
	if not feet then
		feet = table.create(2)
		for i, foot in want do
			local spot = frame * Vector3.new(foot[1], 0, -foot[2])
			feet[i] = {
				Spot = spot,
				Yaw = yaw,
				Lean = foot[3],
				LeanSpeed = 0,
				From = spot,
				FromYaw = yaw,
				Age = nil,
				For = 0.2,
				Rise = 0.2,
				Loud = 1,
			}
		end
		stood.Feet = feet
	end
	local made = feet :: { TFoot }
	-- Whichever is furthest off is stepped, the other down (or both, thrown far).
	local worst, most = 0, 0
	for i, foot in made do
		if foot.Age then continue end
		local goal = frame * Vector3.new(want[i][1], 0, -want[i][2]) + stood.Speed * Tune.FOOT_LEAD
		local off = ((goal - foot.Spot) * Vector3.new(1, 0, 1)).Magnitude
		local turned = math.abs(turnTo(foot.Yaw, yaw))
		local need = math.max(off / Tune.FOOT_OFF, turned / Tune.FOOT_TURN)
		local other = made[3 - i]
		local isFree = not other.Age or (other.Age :: number) > other.For * 0.7 or off > Tune.FOOT_RUSH
		if need > 1 and need > most and isFree then
			worst, most = i, need
		end
	end
	if worst > 0 then
		local foot = made[worst]
		local goal = frame * Vector3.new(want[worst][1], 0, -want[worst][2])
		local off = math.min(((goal - foot.Spot) * Vector3.new(1, 0, 1)).Magnitude, 2)
		foot.From, foot.FromYaw, foot.Age = foot.Spot, foot.Yaw, 0
		foot.For = Tune.FOOT_TIME[1] + Tune.FOOT_TIME[2] * off
		foot.Rise = Tune.FOOT_RISE[1] + Tune.FOOT_RISE[2] * off
		foot.Loud = math.clamp(off / Tune.FOOT_FULL, Tune.FOOT_SOFT, 1)
	end

	local carried = 0
	local rate = math.clamp(body.Frequency, 6, 13)
	for i, foot in made do
		local wanted = want[i]
		local lift, knee = 0, 0
		local age = foot.Age
		if age then
			age += dt
			local u = math.min(age / foot.For, 1)
			local share = u * u * (3 - 2 * u)
			local goal = frame * Vector3.new(wanted[1], 0, -wanted[2])
				+ stood.Speed * (math.max(foot.For - age, 0) + Tune.FOOT_LEAD)
			foot.Spot = foot.From:Lerp(goal, share)
			foot.Yaw = foot.FromYaw + turnTo(foot.FromYaw, yaw) * share
			local up = math.sin(math.pi * u)
			lift, knee = foot.Rise * up * up, Tune.FOOT_KNEE * up * up
			carried += if i == 1 then -up else up
			foot.Age = if u >= 1 then nil else age
			if u >= 1 and body.OnStep then body.OnStep(if i == 1 then "Right" else "Left", foot.Loud) end
		end
		-- Its lean: the stance's, and after the hip when the body has moved off the foot.
		local at = frame:PointToObjectSpace(foot.Spot)
		local behind = math.clamp(wanted[2] + at.Z, -1.2, 1.2)
		local lean = wanted[3] + Tune.FOOT_FOLLOW * behind
		foot.LeanSpeed += (rate * rate * (lean - foot.Lean) - 2 * rate * foot.LeanSpeed) * dt
		foot.Lean += foot.LeanSpeed * dt
		local tip = foot.Lean + knee
		local side = if i == 1 then 0.5 else -0.5
		local across = math.asin(math.clamp((at.X - side - v[TORSO] * 0.55) / 2, -0.5, 0.5)) * math.cos(tip)
		-- The box's lowest edge on the floor.
		local high = 0.5 * math.abs(math.sin(tip)) + 0.5 * math.abs(math.sin(across)) * math.cos(tip)
		local stands = CFrame.new(foot.Spot.X, floor + high + lift, foot.Spot.Z)
			* CFrame.Angles(0, foot.Yaw, 0)
			* CFrame.Angles(-tip, 0, 0)
			* CFrame.Angles(0, 0, across)
			* CFrame.new(0, 1, 0)
		parts[4 + i] = torso:ToObjectSpace(stands)
	end
	-- The weight over the foot that stays (read by the next frame's pose).
	local pull = Tune.SWAY_RATE
	stood.SwaySpeed += (pull * pull * (carried - stood.Sway) - 2 * pull * stood.SwaySpeed) * dt
	stood.Sway += stood.SwaySpeed * dt
	stood.Dip += (math.abs(carried) - stood.Dip) * (1 - math.exp(-pull * dt))
end

local function passed(from: number, to: number, at: number): boolean
	if to < 1 then return from < at and to >= at end
	return from < at or to - 1 >= at
end

-- A frame of the body.
function Commander.Step(body: TBody, dt: number)
	dt = math.min(dt, 1 / 30)
	if dt <= 0 then dt = 1e-4 end
	drive(body, dt)
	local frame = body.Frame
	local velocity = Vector3.zero
	if body.WasAt and not body.Clip then
		velocity = (frame.Position - body.WasAt) / dt
		-- Moved by a cut.
		if velocity.Magnitude > 45 then velocity = Vector3.zero end
		velocity = Vector3.new(velocity.X, 0, velocity.Z)
	end
	body.WasAt = frame.Position

	-- The pose's springs.
	local value, speeds, target = body.Value, body.Velocity, body.Target
	local stood = body.Stood
	if stood then
		-- Its parts come to a new pose one after another, each easing out of what it was at.
		if table.isfrozen(target) then stood.Want = footing(target) end
		local aim, lags = stood.Aim, Tune.STAND_LAG
		for i = 1, COUNT do
			local lag = if i < HEAD then lags[1] elseif i < ARM_R then lags[2] elseif i < ARM_L then lags[3] else lags[4]
			aim[i] += (target[i] - aim[i]) * (1 - math.exp(-lag * body.Frequency * dt))
		end
		target = aim
	end
	for i = 1, COUNT do
		local omega = body.Frequency * PACE[i]
		local accel = omega * omega * (target[i] - value[i]) - 2 * body.Damping * omega * speeds[i]
		speeds[i] += accel * dt
		value[i] += speeds[i] * dt
	end
	-- The breath over the pose, never into its springs.
	local shown = value
	local breath = body.Breath
	if breath then
		breath.Clock += dt
		local clock = breath.Clock
		local depth = breath.Depth
		local inhale = math.sin(2 * math.pi * breath.Rate * clock + breath.Phase)
		local sway = math.sin(2 * math.pi * breath.Rate * 0.29 * clock + breath.Phase * 1.7)
		shown = body.Shown
		for i = 1, COUNT do
			shown[i] = value[i]
		end
		shown[TORSO + 1] += 0.035 * depth * inhale
		shown[TORSO + 3] += 0.035 * depth * inhale
		shown[HEAD] -= 0.03 * depth * inhale
		shown[ARM_R + 2] += 0.035 * depth * inhale
		shown[ARM_L + 2] -= 0.035 * depth * inhale
		shown[TORSO] += 0.06 * depth * sway
		shown[TORSO + 5] += 0.025 * depth * sway
	end
	if stood then
		if shown == value then
			shown = body.Shown
			for i = 1, COUNT do
				shown[i] = value[i]
			end
		end
		shown[TORSO] += Tune.SWAY[1] * stood.Sway
		shown[TORSO + 5] -= Tune.SWAY[2] * stood.Sway
		shown[TORSO + 1] -= Tune.SWAY[3] * stood.Dip
		shown[TORSO + 4] += Tune.LOOK_CHEST * body.LookYaw
		local at = frame.Position
		local went = if stood.Was then (at - stood.Was) * Vector3.new(1, 0, 1) / dt else Vector3.zero
		stood.Was = at
		stood.Speed += (went - stood.Speed) * (1 - math.exp(-Tune.SPEED_RATE * dt))
		local along = frame:VectorToObjectSpace(stood.Speed)
		shown[TORSO + 3] += Tune.LEAN_SPEED[1] * along.Z
		shown[TORSO + 5] -= Tune.LEAN_SPEED[2] * along.X
	end
	local parts = frames(shown)

	-- The stride over it, as fast as the body goes (a turn on the spot steps round too).
	local pace = if not stood then velocity.Magnitude + math.abs(body.TurnSpeed) * Tune.TURN_STEPS else 0
	body.Gait += ((if pace > 0.5 then 1 else 0) - body.Gait) * (1 - math.exp(-Tune.GAIT_RATE * dt))
	if body.Gait > 0.004 then
		local from = body.Phase
		local to = from + math.max(pace, 1.5 * body.Gait) / (body.Cycle or CYCLE_STUDS[body.Style]) * dt
		if pace > 0.5 and body.OnStep then
			if passed(from, to, LANDS) then body.OnStep("Left", body.Gait) end
			if passed(from, to, LANDS + 0.5) then body.OnStep("Right", body.Gait) end
		end
		body.Phase = to % 1
		local g = body.Gait * body.Gait * (3 - 2 * body.Gait)
		local posed = parts
		parts = stride(value, body.Phase, g, STYLES[body.Style])
		if STYLES[body.Style].IsFirm then hold(body, frame, parts, dt) end
		if body.KeepR > 0 then parts[3] = parts[3]:Lerp(posed[3], body.KeepR) end
		if body.KeepL > 0 then parts[4] = parts[4]:Lerp(posed[4], body.KeepL) end
	end

	if stood and not body.Clip then tread(body, stood, shown, parts, dt) end

	-- A hand put somewhere, or both on the caller.
	local reach = body.Reach
	if reach and reach.Weight > 0 then
		local arm = armTo((frame * parts[1]):PointToObjectSpace(reach.At()))
		parts[3] = parts[3]:Lerp(arm, math.clamp(reach.Weight, 0, 1))
	end
	local device = body.Device
	if device then holdDevice(device, frame * parts[1], parts) end
	local out = transforms(body, parts)

	local clip = body.Clip
	if clip and body.Clips then
		clip.Time += dt * clip.Rate
		out = Clips.At(body.Clips, clip.Name, clip.Time)
		local due = clip.Steps[clip.Next]
		if due and clip.Time >= due.At then
			clip.Next += 1
			if body.OnStep then body.OnStep(due.Foot, 1, due.OnPod) end
		end
	end
	local layer = body.Over
	if layer then
		local c0s, c1s = body.C0, body.C1
		local laid = table.create(6)
		for i = 1, 6 do
			laid[i] = c0s[i] * out[i] * c1s[i]:Inverse()
		end
		layer(laid)
		for i = 1, 6 do
			out[i] = c0s[i]:Inverse() * laid[i] * c1s[i]
		end
	end

	-- Eased out of where it was when its source changed.
	local change = body.Blend
	if change then
		if not change.Offsets then
			-- A root put somewhere else meanwhile (stood on a pod's seat for its clip): the body itself has not moved.
			local base = body.C0[1]
			change.From[1] = base:Inverse() * (frame:Inverse() * change.Root) * base * change.From[1]
			change.Offsets = table.create(6)
			for i = 1, 6 do
				change.Offsets[i] = out[i]:Inverse() * change.From[i]
			end
		end
		change.Age += dt
		local u = math.clamp(change.Age / change.For, 0, 1)
		local left = 1 - u * u * (3 - 2 * u)
		for i = 1, 6 do
			out[i] *= CFrame.identity:Lerp(change.Offsets[i], left)
		end
		if u >= 1 then body.Blend = nil end
	end
	body.Last, body.LastFrame = out, frame

	-- The head to what it looks at, over whatever the body does (kept out of Last: the look is blended on its own).
	local c0s = body.C0
	local torsoOut, headOut = out[1], out[2]
	local wantYaw, wantPitch = 0, 0
	if body.LookPoint then
		local torso = frame * c0s[1] * out[1] * body.C1[1]:Inverse()
		local to = torso:PointToObjectSpace(body.LookPoint) - Vector3.new(0, 1.5, 0)
		wantYaw = math.clamp(math.atan2(-to.X, -to.Z), -1.15, 1.15)
		wantPitch = math.clamp(math.atan2(to.Y, math.sqrt(to.X ^ 2 + to.Z ^ 2)), -0.7, 0.75)
	end
	if stood then
		local pull = Tune.LOOK_RATE
		stood.LookSpeedYaw += (pull * pull * (wantYaw - body.LookYaw) - 1.8 * pull * stood.LookSpeedYaw) * dt
		stood.LookSpeedPitch += (pull * pull * (wantPitch - body.LookPitch) - 1.8 * pull * stood.LookSpeedPitch) * dt
		body.LookYaw += stood.LookSpeedYaw * dt
		body.LookPitch += stood.LookSpeedPitch * dt
	else
		local follow = 1 - math.exp(-5.5 * dt)
		body.LookYaw += (wantYaw - body.LookYaw) * follow
		body.LookPitch += (wantPitch - body.LookPitch) * follow
	end
	if math.abs(body.LookYaw) + math.abs(body.LookPitch) > 0.002 then
		local neck = CFrame.new(0, 1, 0)
		headOut = c0s[2]:Inverse()
			* neck
			* CFrame.Angles(0, body.LookYaw, 0)
			* CFrame.Angles(body.LookPitch, 0, 0)
			* neck:Inverse()
			* c0s[2]
			* headOut
	end
	body.HeadOut = headOut
	local anchor = body.Anchor
	if anchor then
		-- The torso carried from the held root to where the body is.
		torsoOut = c0s[1]:Inverse() * anchor:ToObjectSpace(frame) * c0s[1] * torsoOut
	else
		local origin = body.Origin
		body.Root.CFrame = if origin then origin * frame else frame
	end
	local joints = body.Joints
	joints[1].Transform, joints[2].Transform = torsoOut, headOut
	for i = 3, 6 do
		joints[i].Transform = out[i]
	end
end

-- Part `index` (1 the torso, 2 the head, 3 and 4 the right and left arms, 5 and 6 the legs) worked out without waiting for
-- the engine, from the root and the last Transforms written: a joint's Transform reaches its part a frame late.
function Commander.PartNow(body: TBody, index: number): CFrame
	local out = body.Last
	if not out then return body.Parts[index].CFrame end
	local c0s, c1s = body.C0, body.C1
	local torso = body.Frame * c0s[1] * out[1] * c1s[1]:Inverse()
	if index == 1 then return torso end
	local joint = if index == 2 then (body.HeadOut or out[2]) else out[index]
	return torso * c0s[index] * joint * c1s[index]:Inverse()
end

-- Where the right hand closes, at the end of its arm, and the head, the same way.
function Commander.HandNow(body: TBody): CFrame
	return Commander.PartNow(body, 3) * CFrame.new(0, -1, 0)
end

function Commander.HeadNow(body: TBody): CFrame
	return Commander.PartNow(body, 2)
end

return Commander
