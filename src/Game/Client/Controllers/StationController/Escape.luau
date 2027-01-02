-- The tutorial's escape, scenes 11 to 13 (PlanTutorial.md, "The scenes, numbered"): the beats, the cuts and what each
-- scene stands and lets go of, and the commander's acting with the photo. The run to the pod, getting in and scene 11's
-- shots are Boarding's, the way off the planet Climb's, the moment in the photo Photo's.
-- A plain module: StationController makes it and steps it as the camera's script.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Climb = require(script.Parent.Climb)
local Boarding = require(script.Parent.Boarding)
local Commander = require(script.Parent.Commander)
local Curve = require(script.Parent.Curve)
local Dig = require(script.Parent.Dig)
local EyeFire = require(script.Parent.EyeFire)
local Eyes = require(script.Parent.Eyes)
local Fall = require(script.Parent.Fall)
local Ghosts = require(script.Parent.Ghosts)
local Look = require(script.Parent.Look)
local Overlay = require(script.Parent.Overlay)
local Photo = require(script.Parent.Photo)
local Planet = require(script.Parent.Planet)
local Shard = require(script.Parent.Shard)
local Skull = require(script.Parent.Skull)
local StallCues = require(script.Parent.Parent.StallController.Cues)
local Pieces = require(script.Parent.Parent.StallController.Pieces)
local Rig = require(script.Parent.Parent.StallController.Rig)
local bravoFace = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bravoFace)
local bravoSquad = require(script.Parent.Parent.Parent.Utils.bravoSquad)
local clearView = require(script.Parent.Parent.Parent.Utils.clearView)
local dropPodShow = require(script.Parent.Parent.Parent.Utils.dropPodShow)
local fossilHeap = require(script.Parent.Parent.Parent.Utils.fossilHeap)
local greenShard = require(script.Parent.Parent.Parent.Utils.greenShard)
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local squadProps = require(script.Parent.Parent.Parent.Utils.squadProps)
local zombieMask = require(script.Parent.Parent.Parent.Utils.zombieMask)
local upgradePodFx = require(script.Parent.Parent.Parent.Utils.upgradePodFx)
local Print = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SquadPrint)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
-- Through PlayerScripts, the copies that run.
local domeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.domeFx)
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local fingerHands = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fingerHands)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)

local ease = Curve.Ease
local span = Curve.Span

local Escape = {}

-- Where it is played: the pod's frame, the run that brought the commander to the door (nil when the scene starts at
-- it), and the hooks for its line and beats. The T-Rex's remains are his heap where he fell (TutorialController's
-- Remains lays it there: BossesCore.FindHeap finds it).
export type TArgs = {
	Pod: CFrame,
	Run: Boarding.TRun?,
	Name: string,
	Say: (text: string, hold: number?) -> (),
	-- Shut (its door), Lift, Clear, Dig (scene 13's cut, the station's light just off) and Results.
	OnBeat: (name: string) -> (),
	-- The pod's dome, up since it landed (the run went into it): the scene's to burst. Nil: raised at T.DOME.
	Dome: domeFx.TDome?,
	-- The pod as it stands since it landed (on os.clock). Nil: one stood there cold, its doors open.
	Show: dropPodShow.TPod?,
}
export type TDome = domeFx.TDome
type TSkull = { Shot: Eyes.TShot, Plan: Eyes.TPlan }
export type TPod = dropPodShow.TPod

-- The cut out of the lift-off into space: scene 12's beats are counted from it.
local CUT_SPACE = Boarding.T.BLAST + 3.04
-- The window's first shot: the photo's beats are counted from it.
local WINDOW = CUT_SPACE + Climb.SECONDS
-- The photo's flash (its moment is Photo's, as long as Photo makes it), and the pod's beats after it, counted from
-- it so a longer moment moves them all.
local FLASH = WINDOW + 4.6 + Photo.LENGTH
local AFTER = FLASH + 3.6
local CUT_DIG = AFTER + 1.9
local T = table.freeze({
	-- Scene 11's own (Boarding.T): sat, the door shut, out over the dome, low for the lift-off, its fire.
	SAT = Boarding.T.SAT,
	SHUT = Boarding.T.SHUT,
	DOME = Boarding.T.DOME,
	LIFT = Boarding.T.LIFT,
	BLAST = Boarding.T.BLAST,
	CUT_SPACE = CUT_SPACE,
	-- Scene 12: the pod climbs away from the planet (Climb); through its window the commander, the T-Rex's shard in the left
	-- hand, looks at it, then draws the photo from inside the jacket with the right (DRAW the hand off its grip, POCKET
	-- in under the lapel, TAKE to HELD drawn and brought up before the face in one move) as the camera closes on them.
	-- Through their own eyes then (INSERT): the photo held up over the planet it was left on, in on it (PUSH) until its
	-- moment comes alive (LIVE) and plays to its flash; back out of it (PULL, PULLED), GOOBER's line, and up from it to
	-- the planet (LOOK). Back on them, the photo put away (IN) and the hand pressed on it to the cut.
	-- Both hands on the grips up to here, the left then lifting the shard.
	LIFTED = WINDOW - 1.3,
	WINDOW = WINDOW,
	DRAW = WINDOW + 0.1,
	POCKET = WINDOW + 0.78,
	TAKE = WINDOW + 0.85,
	HELD = WINDOW + 1.8,
	INSERT = WINDOW + 2.3,
	PUSH = WINDOW + 3.7,
	LIVE = WINDOW + 4.6,
	FLASH = FLASH,
	PULL = FLASH + 0.2,
	PULLED = FLASH + 1.6,
	SAY = FLASH + 1.35,
	LOOK = FLASH + 2.3,
	BACK = AFTER,
	IN = AFTER + 0.6,
	CUT_DIG = CUT_DIG,
	-- Scene 13: his skull stirs, rattles and settles (Skull's beats, counted from EYE), and his eye catches on EYE.
	EYE = CUT_DIG + 2.15,
	BLACK = CUT_DIG + 4,
	RESULTS = CUT_DIG + 4.6,
})
Escape.T = T
Escape.LENGTH = T.RESULTS + TutorialCore.ESCAPE_RESULTS_SECONDS
if math.abs(Escape.LENGTH - TutorialCore.ESCAPE_SECONDS) > 0.01 then
	-- The server's cutscene would end before it, or hold them after it.
	warn(string.format("[Escape] TutorialCore.ESCAPE_SECONDS has to be %.2f", Escape.LENGTH))
end

local Tune = table.freeze({
	-- The photo's light is heard this long before its moment opens: its swell is loudest on it.
	ALIVE_LEAD = 0.55,
	-- The scene takes the camera from the run over this long.
	FROM_BLEND = 1,
	-- Scene 11's lens is kept clear this far ahead of it.
	LENS_CLEAR = 10,
	-- Scene 13's camera is planned this long (seconds) a frame, from the photo's flash on.
	PLAN_SLICE = 0.002,
	-- The planet's turning is about this axis in its own frame (Climb.Turned).
	PLANET_AXIS = Vector3.new(0.3, 0, 1).Unit,
	GLASS = 0.85,
	-- When its cabin is made (scene 11's seconds), clear of the planet's frame.
	CABIN_AT = 1.1,
	-- The planet's pictures are in after this many seconds drawn.
	PLANET_WARM = 1.6,
	-- The photo's set, far out of sight (Photo).
	PHOTO_SET = CFrame.new(2600, 14000, 3000),
	-- The window's shots (the cabin's frame: from outside its open front, on the shard's side and at the chest's
	-- height, so the face tipped down to the print is seen past it and the right arm stays behind the body): the eye
	-- easing from FROM to TO, its look from LOOK to ON (the print held up); and back on them after their own eyes'.
	WINDOW_FROM = Vector3.new(-0.5, 7.4, -11.8),
	WINDOW_TO = Vector3.new(0.15, 5.4, -7.4),
	WINDOW_LOOK = Vector3.new(0, 4.5, -1.0),
	WINDOW_ON = Vector3.new(0.12, 4.35, -1.6),
	WINDOW_FOV = 32,
	BACK_FROM = Vector3.new(-0.7, 5.2, -8.2),
	BACK_TO = Vector3.new(-0.35, 5.0, -6.9),
	BACK_LOOK = Vector3.new(0.0, 4.4, -0.9),
	-- Through the commander's own eyes (T.INSERT to T.BACK, the moment itself apart): the picture's middle as the hand
	-- holds it up (the root's frame, read off pod_path.sh), and the lens before it, square on it (EYES), how far off its
	-- middle it starts, a glance settling.
	EYES_ON = Vector3.new(0.19, 0.797, -2.346),
	EYES_FOV = 52,
	-- How far they see sharp (studs), the cabin soft past it.
	EYES_FOCUS = 1.6,
	EYES_OFF = Vector3.new(-0.16, 0.12, 0.1),
	-- Up from the photo to the world they are leaving them on, low past the window.
	EYES_UP = math.rad(-12),
	-- The sky's turn behind the climb, on the pod as it starts.
	CLIMB_SKY = CFrame.Angles(0, math.rad(-16), 0),
	-- The pod on the cabin's frame as its window looks back down at the planet (Climb.Upright: from standing on its
	-- climb's line to this).
	ROUND = CFrame.Angles(0, math.rad(191), 0),
	-- The right fist on its way (the torso's frame): in under the jacket's edge at the middle of the chest, the print
	-- drawn and put back from there, and pressed on it once it is in.
	POCKET = Vector3.new(0.05, -0.05, -0.55),
	PRESS = Vector3.new(-0.02, 0.12, -0.7),
	-- Where the fist holds the print up (the root's frame): low, at the picture's lower right, so the print stands over
	-- it and no hand is on the picture (the user's, 2026-12-21); and where it is let down to as they look up from it.
	HOLD = Vector3.new(0.6, -0.1, -2.05),
	LOW = Vector3.new(0.6, -0.14, -1.8),
	-- The fingers on the fist (its arm's frame) and what they pinch: the paper's corner under the picture (its own
	-- frame: its picture's side is -Z, the commander's right -X); as it is drawn, its edge.
	FINGERS = Vector3.new(-0.12, -0.98, -0.5),
	PINCH = Vector3.new(-0.33, -0.4, 0),
	PINCH_DRAWN = Vector3.new(-0.5, -0.02, 0),
	-- How far in past the fingers it lies until they have closed on it (studs).
	PINCH_IN = 0.45,
	-- The print's way out of the jacket (the torso's frame: it is drawn along its own length, so it slides through the
	-- jacket's edge and never sweeps out of the chest), and how far back it leans from upright as it is held up, toward
	-- the eyes (radians), and as it is let down.
	DRAWN = Vector3.new(0.12, 0.12, -0.98).Unit,
	HELD_LEAN = math.rad(27),
	LOW_LEAN = math.rad(62),
	HELD_ROLL = math.rad(2),
	-- Where the eyes look for the pocket and out of the window (the torso's frame), and how late they follow the
	-- print (seconds: the hand leads).
	POCKET_LOOK = Vector3.new(0.2, 0.6, -2.2),
	OUT_AT = Vector3.new(-1.0, 0.8, -8),
	SKY_AT = Vector3.new(0.6, 3.6, -8),
	GAZE_LATE = 0.12,
	-- The left hand on its grip (the root's frame, as the seat's clip puts it: PodCore.SEAT under the grip's knob), the
	-- shoulders' joints (the torso's frame), and how far an arm may sink into its joint to reach (R6 has no elbow:
	-- Commander's slide stops at 0.55, here the fist goes to the chest).
	GRIP_L = Vector3.new(-1.55, 0.42, -1.3),
	SHOULDER_R = Vector3.new(1, 0.5, 0),
	SHOULDER_L = Vector3.new(-1, 0.5, 0),
	SINK_MOST = 0.75,
	-- The pod's float under its shaking (studs, radians, radians a second).
	FLOAT = 0.05,
	FLOAT_ROLL = math.rad(0.5),
	FLOAT_RATE = 1.3,
	-- The warm flash going into the photo, and the white one as it is taken.
	INTO_FLASH = Color3.fromRGB(255, 232, 196),
	-- The cabin's own light on its rider: before the face and a little to its side, soft and cool.
	FACE_LIGHT = CFrame.new(-0.9, 4.3, -3.1),
	FACE_COLOR = Color3.fromRGB(226, 234, 255),
	FACE_BRIGHTNESS = 0.35,
	FACE_RANGE = 14,
	-- Scene 13's lens: how far into its move it is as his eye catches, once it has jumped at it, and as he heaves.
	EYE_CREEP = 0.34,
	EYE_JUMP = 0.7,
	EYE_JUMP_SECONDS = 0.4,
})
-- Scene 12's acting in the pod, over the seat's clip (Commander.Over): each track its keys (Escape seconds), joined by
-- curves through them; built on the pod's seat (Animations.md 57: the hands on the grips, the legs together) and the
-- station's carriage (64), with R6's limits read in numbers (Assets/cinematics/photo/pod.sh's clearance report).
--   Torso: degrees of lean ahead, turn to the left and roll, about the hips (the legs stay where the seat has them).
--   Head: degrees of pitch, turn and roll laid over where the eyes are (Gaze).
--   Left / LeftTwist: the left fist (the root's frame) with the shard on it, and its turn about the arm (degrees).
--   Right: the right fist's strokes from its grip on: each one curve (its two bends off its ends) between two
--   places, gathering speed once and losing it once. One stroke draws the print and brings it up: a stop on the way,
--   or a place beside its way, read as the hand shaking (the user's, 2026-12-21).
--   Shoulder: the right arm's joint slid off its shoulder (the torso's frame), clearing the grip and the torso's corner.
--   Gaze: who the eyes are on from when, over how long (Shard, Pocket, Print, Out of the window).
local ACT = table.freeze({
	Torso = {
		-- Pressed back into the seat by the climb, let go of as it eases.
		{ T.CUT_SPACE, Vector3.new(-2, 0, 0) },
		{ T.CUT_SPACE + 1.3, Vector3.new(2, 0, 0.5) },
		{ T.WINDOW - 0.6, Vector3.new(16, 7, -2.5) },
		{ T.WINDOW + 0.2, Vector3.new(15.5, 8, -2) },
		{ T.DRAW + 0.25, Vector3.new(8, 1, -1.5) },
		{ T.POCKET, Vector3.new(4, -5, -2.5) },
		{ T.TAKE + 0.1, Vector3.new(3.5, -5.5, -2) },
		{ T.HELD - 0.25, Vector3.new(8, 3, -0.5) },
		{ T.HELD + 0.25, Vector3.new(9.5, 4, -0.5) },
		{ T.INSERT + 3, Vector3.new(10, 4, -0.5) },
		{ T.LOOK - 0.05, Vector3.new(10, 4, -0.5) },
		{ T.LOOK + 0.8, Vector3.new(6, 2, 0) },
		{ T.BACK, Vector3.new(6, 0, 0) },
		{ T.IN, Vector3.new(4, -5, -2) },
		{ T.IN + 0.5, Vector3.new(6, -4, -1.5) },
		{ T.CUT_DIG, Vector3.new(4.5, -3, -1) },
	} :: Curve.TKeys,
	Head = {
		{ T.CUT_SPACE, Vector3.new(4, 0, 0) },
		{ T.CUT_SPACE + 1.5, Vector3.new(0, 0, 1) },
		{ T.WINDOW + 0.05, Vector3.new(-3, 0, 6) },
		{ T.DRAW + 0.1, Vector3.new(0, 0, 2) },
		{ T.POCKET, Vector3.new(6, 4, 0) },
		{ T.TAKE + 0.3, Vector3.new(6, 2, -1) },
		{ T.HELD + 0.1, Vector3.new(-3, 0, -4) },
		{ T.LOOK, Vector3.new(-3, 0, -4) },
		{ T.LOOK + 0.6, Vector3.new(2, 0, 0) },
		{ T.BACK + 0.1, Vector3.new(2, 0, 0) },
		{ T.IN + 0.1, Vector3.new(-6, 0, 3) },
		{ T.CUT_DIG, Vector3.new(-2, 0, 2) },
	} :: Curve.TKeys,
	Left = {
		{ T.CUT_SPACE, Tune.GRIP_L },
		{ T.LIFTED, Tune.GRIP_L },
		{ T.WINDOW - 0.5, Vector3.new(-1.7, 1.28, -1.84) },
		{ T.WINDOW + 0.05, Vector3.new(-1.69, 1.31, -1.83) },
		{ T.DRAW + 0.05, Vector3.new(-1.72, 1.22, -1.78) },
		{ T.DRAW + 0.35, Vector3.new(-1.95, 1.02, -1.55) },
		{ T.POCKET + 0.1, Tune.GRIP_L },
		{ T.CUT_DIG, Tune.GRIP_L },
	} :: Curve.TKeys,
	LeftTwist = {
		{ T.CUT_SPACE, 8 },
		{ T.LIFTED, 8 },
		{ T.WINDOW - 0.5, 10 },
		{ T.WINDOW + 0.05, 28 },
		{ T.DRAW + 0.2, 18 },
		{ T.DRAW + 0.6, 12 },
		{ T.CUT_DIG, 8 },
	} :: Curve.TKeys,
	Right = {
		{ T.DRAW, T.POCKET, "Grip", "Pocket", Vector3.new(-0.15, 0.75, -0.6), Vector3.new(0.55, 0.15, -0.9) },
		{ T.TAKE, T.HELD, "Pocket", "Hold", Vector3.new(0.17, -0.16, -1.02), Vector3.new(0, 0.18, 0.2) },
		{ T.LOOK, T.LOOK + 0.95, "Hold", "Low", Vector3.new(0, 0.05, 0), Vector3.new(0, 0.2, -0.1) },
		{ T.BACK - 0.12, T.IN, "Low", "Pocket", Vector3.new(0.05, 0.1, -0.1), Vector3.new(0.35, 0.05, -0.5) },
		{ T.IN + 0.05, T.IN + 0.45, "Pocket", "Press", Vector3.new(0, 0.05, -0.12), Vector3.new(0, 0, -0.1) },
	} :: Curve.TKeys,
	Shoulder = {
		{ T.DRAW, Vector3.zero },
		{ T.DRAW + 0.3, Vector3.new(0, 0.2, -0.1) },
		{ T.POCKET, Vector3.new(-0.05, 0.2, -0.45) },
		{ T.TAKE + 0.3, Vector3.new(0, 0.12, -0.4) },
		{ T.HELD, Vector3.new(-0.25, -0.1, -0.1) },
		{ T.BACK, Vector3.new(-0.25, -0.1, -0.1) },
		{ T.IN, Vector3.new(-0.05, 0.2, -0.45) },
		{ T.IN + 0.6, Vector3.new(-0.05, 0.3, -0.4) },
	} :: Curve.TKeys,
	Gaze = {
		{ T.CUT_SPACE, "Sky", 0.01 },
		{ T.LIFTED, "Shard", 0.5 },
		{ T.DRAW - 0.15, "Pocket", 0.45 },
		{ T.TAKE + Tune.GAZE_LATE + 0.02, "Print", 0.45 },
		{ T.LOOK, "Out", 0.7 },
		{ T.BACK, "Pocket", 0.4 },
		{ T.IN + 0.45, "Out", 0.7 },
	} :: Curve.TKeys,
})

-- How big the picture is in the eyes, a share of what it is on the screen while its moment plays (liveShare): slowly in
-- on it, face by face, then into it, as big at LIVE as the moment opens (Photo.INTO) and at FLASH as it ends, so nothing
-- jumps at either; back out of it after.
local EYES = table.freeze({
	{ T.INSERT - 0.8, 0.52 },
	{ T.INSERT, 0.59 },
	{ T.PUSH, 0.79 },
	{ T.LIVE, Photo.INTO },
	{ T.LIVE + 0.5, 1.05 },
	{ T.FLASH, 1 },
	{ T.PULL, 0.99 },
	{ T.PULLED, 0.63 },
	{ T.LOOK + 0.6, 0.58 },
}) :: Curve.TKeys

-- How hard the pod shakes with its rider in it (a share of Climb's, Escape seconds): the climb's rattle easing to a
-- tremble that never stops while they are inside (the user's, 2026-12-21), least where the photo is looked at.
local SHAKE = table.freeze({
	{ T.CUT_SPACE, 1 },
	{ T.CUT_SPACE + 0.8, 0.85 },
	{ T.CUT_SPACE + 2.2, 0.42 },
	{ T.WINDOW, 0.26 },
	{ T.DRAW, 0.19 },
	{ T.HELD - 0.2, 0.14 },
	{ T.INSERT, 0.1 },
	{ T.BACK, 0.14 },
	{ T.CUT_DIG, 0.2 },
}) :: Curve.TKeys
-- Its drive (the bells' power), and the quiet heard in the pod (a share of its Volume), in as the climb's own sound dies away.
local DRIVE = table.freeze({
	{ T.CUT_SPACE, 1 },
	{ T.CUT_SPACE + 1.7, 0.9 },
	-- Let go of as it leaves the frame: it coasts from there.
	{ T.CUT_SPACE + 2.8, 0.45 },
	{ T.WINDOW, 0.35 },
	{ T.CUT_DIG, 0.35 },
}) :: Curve.TKeys
local HUM = table.freeze({
	{ T.CUT_SPACE + 2.2, 0 },
	{ T.WINDOW + 0.4, 1 },
	{ T.CUT_DIG - 0.3, 1 },
	{ T.CUT_DIG, 0 },
}) :: Curve.TKeys

-- The photo's set waits for its cast no later than this before its moment (seconds).
local LAST_CALL = 1.5

local UP = Vector3.yAxis
local DOME_KEY = "TutorialPodDome"

export type TEscape = {
	Args: TArgs,
	Clock: number,
	Done: { [string]: boolean },
	Overlay: Overlay.TOverlay,
	Pod: dropPodShow.TPod?,
	Dome: domeFx.TDome?,
	Body: Commander.TBody?,
	Model: Model?,
	Cabin: dropPodRig.TRig?,
	CabinFrame: CFrame,
	-- Its drive (Climb): what burns under it, flies past it and is heard.
	Drive: Climb.TDrive?,
	Planet: Planet.TPlanet?,
	-- Where the planet stands (its top toward the pod), before it is turned.
	PlanetFrame: CFrame,
	-- How it is turned for where the pod stood to be under them (Planet.Topped).
	PlanetTop: CFrame,
	-- When it was first drawn (os.clock), unseen under scene 11 (Planet.Ghost).
	DrawnAt: number?,
	-- The photo (Photo) and who is in it: the body copied for it, GOOBER (made with the escape so its clips load), the
	-- print in the commander's hand.
	Character: Model?,
	Photo: Photo.TPhoto?,
	-- The photo being made or put away, a piece a call (work); nil once it is done.
	Work: (() -> ())?,
	-- What is left of the work is wanted at once: it waits for nothing.
	IsHurried: boolean,
	Robot: Photo.TRobot?,
	Print: Print.TCard?,
	-- The print's frame on the torso this frame (the acting lays it), the shard in the left hand and its light.
	PrintFrame: CFrame,
	Shard: Shard.TShard?,
	FaceLight: Part?,
	-- Scene 13: his skull, and the fire in its eyes.
	Dead: Skull.TSkull?,
	-- The sky in the photo's windows, streaming in unseen until its moment.
	Ghosts: Ghosts.TGhosts?,
	EyeFire: EyeFire.TEyeFire?,
	-- The camera the run handed over, eased off over FROM_BLEND.
	From: CFrame?,
	FromFov: number,
	FromSpeed: Vector3,
	-- Scene 11's moves planned over the ground, and the copy getting in.
	Shots: Boarding.TShots,
	-- Scene 13's, planned a little a frame before it is cut to (PLAN_SLICE).
	Skull: TSkull?,
	Rider: Boarding.TRider?,
	-- What walks right before scene 11's lens, out of its shot (nil once it is over).
	Clear: clearView.TView?,
	Shake: number,
	IsInside: boolean,
	-- Held to skip: when (os.clock), the picture going black over PodCore.SKIP_FADE_SECONDS, and then cut to its results.
	SkippedAt: number?,
	IsCut: boolean,
}

local function shake(clock: number, magnitude: number): CFrame
	if magnitude <= 0 then return CFrame.identity end
	local x = math.sin(clock * 31.7) * 0.5 + math.sin(clock * 53.3 + 1.3) * 0.3
	local y = math.sin(clock * 37.9 + 2) * 0.5 + math.sin(clock * 47.1 + 0.4) * 0.3
	return CFrame.new(x * 0.4 * magnitude, y * 0.4 * magnitude, 0)
		* CFrame.Angles(y * 0.015 * magnitude, x * 0.015 * magnitude, 0)
end

local function once(escape: TEscape, name: string, at: number): boolean
	if escape.Clock < at or escape.Done[name] then return false end
	escape.Done[name] = true
	return true
end

-- ============================== The scene

-- GOOBER for the photo, made with the escape so its clips have loaded by then (Rig.Warm): StallController's own robot,
-- rig, thruster and its clips' own sounds, handed to Photo as what it needs. The zombie's head Kane holds up in it is
-- fetched now too (its mesh is made from its asset, which yields).
local function newRobot(): Photo.TRobot
	local holder = Instance.new("Folder")
	holder.Name = "PhotoRobot"
	holder.Parent = Workspace
	local robot = Pieces.NewRobot(Tune.PHOTO_SET * CFrame.new(0, 0, -60), holder)
	local rig = robot.Rig
	if rig then Rig.Warm(rig) end
	-- Its sounds as at its stall, from the clip playing and how far into it the last frame was.
	local cues = StallCues.New()
	local startedAt, last, steppedAt = 0, 0, 0
	zombieMask.Warm()
	squadProps.Warm()
	return {
		Model = robot.Model,
		Screen = robot.Screen,
		Place = function(frame: CFrame)
			if rig then
				Rig.Place(rig, frame)
			else
				robot.Model:PivotTo(frame)
			end
		end,
		Play = function(clip: string, clock: number, blend: number?)
			if not rig then return end
			StallCues.Cut(cues)
			startedAt, last = clock, -1e-6
			Rig.Play(rig, clip, clock, if blend == 0 then nil else blend)
			-- A cut: nothing carried over from the pose before.
			if blend == 0 then rig.Blend:Cancel() end
		end,
		Step = function(clock: number)
			if not rig then return end
			Rig.Step(rig, clock)
			local playing, body = rig.Playing, rig.Parts.Root
			local into = clock - startedAt
			if playing and body then StallCues.Passed(cues, "Robot", playing, last, into, body) end
			last = into
			StallCues.Step(cues, clock - steppedAt)
			steppedAt = clock
		end,
		Hush = function()
			StallCues.Clear(cues)
		end,
		Thrust = function(power: number, dt: number)
			Pieces.ThrustRobot(robot, power, dt)
		end,
		Destroy = function()
			StallCues.Clear(cues)
			if rig then
				Rig.Destroy(rig)
			else
				robot.Model:Destroy()
			end
			holder:Destroy()
		end,
	}
end

-- The escape for `character` (the player's own body, copied as the commander) from the pod at `args.Pod`.
function Escape.New(character: Model?, args: TArgs): TEscape
	local run = args.Run
	if run then Boarding.End(run, false) end
	if not args.Dome then domeFx.Ready(TutorialCore.POD_DOME_RADIUS, T.DOME) end
	Climb.Warm()
	Print.Warm()
	-- The fingers of Mira's V in the moment.
	fingerHands.Warm()
	bravoSquad.Warm()
	local robot = newRobot()
	local kept: { Instance } = { robot.Model }
	local escape: TEscape = {
		Args = args,
		Clock = 0,
		Done = {},
		Overlay = if run then run.Overlay else Overlay.New(),
		Pod = args.Show or dropPodShow.New(args.Pod, -math.huge, args.Name),
		Dome = args.Dome,
		Body = nil,
		Model = nil,
		Cabin = nil,
		CabinFrame = Fall.CABIN,
		Drive = nil,
		Planet = nil,
		PlanetFrame = CFrame.identity,
		PlanetTop = Planet.Topped(args.Pod.Position),
		DrawnAt = nil,
		Character = character,
		Photo = nil,
		Work = nil,
		IsHurried = false,
		Robot = robot,
		Print = nil,
		PrintFrame = CFrame.identity,
		Shard = nil,
		FaceLight = nil,
		Dead = nil,
		-- GOOBER's paint with them: it came in on the moment (2026-12-26).
		Ghosts = Ghosts.New({}, Workspace, kept),
		EyeFire = nil,
		-- One that never got to the door is cut from (a flash of the black over it).
		From = if run and not run.IsCut then run.Frame else nil,
		FromSpeed = if run then run.EyeSpeed else Vector3.zero,
		Shots = Boarding.Shots(if run then run.Eyes else Boarding.Ground(), args.Pod, if run then run.Doorway else nil),
		Rider = nil,
		Clear = clearView.new(0, false, false),
		Skull = nil,
		FromFov = if run then run.Fov else 50,
		Shake = 0,
		IsInside = false,
		SkippedAt = nil,
		IsCut = false,
	}
	-- Out of the black onto the pod's door, or straight on from the run's camera.
	if not run or run.IsCut then
		Overlay.Black(escape.Overlay, 1)
		Overlay.Black(escape.Overlay, 0, 3)
	end
	local pod = escape.Pod
	if pod and args.Show then
		dropPodShow.Rebase(pod, -os.clock())
	elseif pod then
		dropPodShow.Stand(pod, 0)
		dropPodShow.Open(pod, -10)
	end
	-- The copy of them the run made ready takes over from the body, mid stride; one made now with no run.
	local rider = if run and run.Ready then run.Ready elseif character then Boarding.Rider(character) else nil
	if rider then
		Boarding.TakeOver(rider, args.Pod, run)
		escape.Rider, escape.Body, escape.Model = rider, rider.Body, rider.Model
	end
	if run then Boarding.DropHeld(run) end
	-- In their left hand since the Cannon's scene; with nobody to hold it, gone with that scene's commander.
	local shard = if run and run.Held then run.Held.Shard else nil
	if shard and not rider then
		Shard.Destroy(shard)
	else
		escape.Shard = shard
	end
	return escape
end

-- Whether the photo's work may still wait for something being fetched.
local function canWait(escape: TEscape): boolean
	return not escape.IsHurried and escape.Clock < T.LIVE - LAST_CALL
end

-- The photo staged with its cast: the commander's body copied again, Bravo's four (Reyes with his SCAR, the others'
-- guns left out), GOOBER, the zombie's head (none if its mesh has not come yet: Kane's fist is up empty, and the frame
-- step never waits on it), their faces (bravoFace: the ones their crystals hold, given back after), and the station's
-- drop bay it was taken in: a copy of the place's model of it (the intro's own went with the intro, and a jump to the
-- scene never had one) and the sky's pieces for its windows.
local function newPhoto(escape: TEscape): Photo.TPhoto
	local pause = coroutine.yield
	local character = escape.Character
	local troopers: { Model } = {}
	-- Nobody is left out for having come late: what is still being fetched is waited for, as long as the moment allows.
	while not bravoSquad.IsReady() and canWait(escape) do
		pause()
	end
	if bravoSquad.IsReady() then
		for index = 1, 4 do
			local trooper = bravoSquad.New(index, Workspace, Tune.PHOTO_SET, true)
			if not trooper then break end
			if index ~= 1 then bravoSquad.Loose(trooper, nil) end
			table.insert(troopers, trooper.Model)
			pause()
		end
	end
	local trophy: Model? = nil
	local isAsked = false
	-- Runs on until its first wait: a mask already fetched (Warm, at the escape's start) comes back at once.
	task.spawn(function()
		trophy = zombieMask.New()
		isAsked = true
	end)
	while not (isAsked and squadProps.IsReady()) and canWait(escape) do
		pause()
	end
	local robot = escape.Robot
	escape.Robot = nil
	local models = ReplicatedStorage:FindFirstChild("Models")
	local model = if models then models:FindFirstChild("Station") else nil
	local station = if model then model:Clone() :: Model else nil
	pause()
	return Photo.New(Tune.PHOTO_SET, {
		Station = station,
		SkyPieces = if models then models:FindFirstChild("SkyPieces") else nil,
		Commander = if character then Commander.Copy(character) else nil,
		Troopers = troopers,
		Robot = robot,
		Trophy = trophy,
		Phone = squadProps.New("Phone"),
		Mug = squadProps.New("Mug"),
		Stage = bravoFace.Stage,
		Mood = bravoFace.SetMood,
		Still = bravoFace.SetStill,
		Faces = bravoFace.Step,
	}, pause)
end

-- The photo let go of, and Bravo's faces given back to their crystals (each their own there, held).
local function dropPhoto(escape: TEscape)
	local photo = escape.Photo
	if not photo then return end
	escape.Photo = nil
	bravoFace.Stage(nil)
	for index = 1, 4 do
		bravoFace.SetStill(index, false)
		bravoFace.SetMood(index, bravoSquad.SHUT_MOODS[index])
		bravoFace.SetStill(index, true)
	end
	Photo.Destroy(photo, coroutine.yield)
end

-- The photo made while the pod climbs and its rider takes the print out, and put away once they are back from it, a piece
-- a frame: each in one frame froze the cut it was done on (180 and 400 ms on a desktop, 2026-12-21).
local function startWork(escape: TEscape, job: () -> ())
	escape.Work = coroutine.wrap(function()
		job()
		escape.Work = nil
	end)
end

-- What is left of the work done at once: its result is wanted now.
local function finishWork(escape: TEscape)
	escape.IsHurried = true
	while escape.Work do
		escape.Work()
	end
end

-- ============================== Scene 12's acting in the pod (ACT)

local function shakeOf(t: number): number
	return Curve.At(SHAKE, t)
end

-- The pod off its place at `t`, on the cabin's frame: its float and its shaking.
local function floatAt(t: number): CFrame
	local wave = t * Tune.FLOAT_RATE
	return CFrame.new(0, Tune.FLOAT * math.sin(wave), 0)
		* CFrame.Angles(0, 0, Tune.FLOAT_ROLL * math.sin(wave * 0.71 + 1))
		* Climb.Rattle(t, shakeOf(t))
end

-- The share of the shaking a lens on the pod takes, on the cabin's frame.
local function rideAt(t: number): CFrame
	return Climb.Ride(t, shakeOf(t))
end

-- How far a held thing is left behind by it (against its pull), in the torso's frame.
local function lateIn(t: number): Vector3
	return Climb.Late(t, shakeOf(t))
end

-- The torso on the root at `t` over the seat's hips at `hip`: leant, turned and rolled about them, breathing.
local function torsoAt(hip: Vector3, t: number): CFrame
	local turn = Curve.At(ACT.Torso, t) :: Vector3
	local breath = 0.8 * math.sin(t * 2 * math.pi / 1.6)
	-- The shaking taken late in the shoulders (its hips are the seat's).
	local give = Climb.Sway(t, shakeOf(t))
	return CFrame.new(hip + give * 0.5)
		* CFrame.Angles(give.Z * 0.5, math.rad(turn.Y), -give.X * 0.5)
		* CFrame.Angles(-math.rad(turn.X + breath), 0, math.rad(turn.Z))
		* CFrame.new(0, 1, 0)
end

-- An arm's frame on the torso turned `degrees` about its own length (the line from its joint to its hand).
local function twisted(arm: CFrame, isLeft: boolean, degrees: number): CFrame
	local hand = arm * Vector3.new(0, -1, 0)
	local joint = arm * Vector3.new(if isLeft then 0.5 else -0.5, 0.5, 0)
	return CFrame.new(hand) * CFrame.fromAxisAngle((joint - hand).Unit, math.rad(degrees)) * CFrame.new(-hand) * arm
end

-- The head's turn (yaw, pitch) on the torso for the eyes to be on `point` (the torso's frame).
local function aim(point: Vector3): (number, number)
	local to = point - Vector3.new(0, 1.5, 0)
	return math.atan2(-to.X, -to.Z), math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z))
end

-- Where the eyes are at `t`: on each of ACT.Gaze's in turn, coming onto it over its blend from wherever they were.
local function gaze(t: number, points: { [string]: Vector3 }): (number, number)
	local yaw, pitch = 0, 0
	for i, step in ACT.Gaze do
		local at, name, blend = step[1] :: number, step[2] :: string, step[3] :: number
		if i > 1 and t < at then break end
		local wantYaw, wantPitch = aim(points[name])
		local u = if i == 1 then 1 else ease(span(t, at, at + blend))
		yaw += (wantYaw - yaw) * u
		pitch += (wantPitch - pitch) * u
	end
	return math.clamp(yaw, -1.15, 1.15), math.clamp(pitch, -0.55, 0.6)
end

-- An arm's frame on the torso with its hand on `hand` (the torso's frame), its joint at `joint`: swung there by the
-- least turn from the arm held straight out ahead as it would be raised from hanging (none about its own length, so
-- its box keeps standing out from the joint's line), and slid along its line into or out of the joint to reach (R6's
-- elbow: Commander's slide, here as far as SINK_MOST in). Swung from hanging instead, a hand up across the chest was
-- half a turn away and the arm flipped about itself in a frame.
local AHEAD = CFrame.Angles(math.pi / 2, 0, 0)
local REST_R, REST_L = AHEAD * Vector3.new(0.5, -1.5, 0), AHEAD * Vector3.new(-0.5, -1.5, 0)
local function swung(joint: Vector3, hand: Vector3, isLeft: boolean): CFrame
	local rest = if isLeft then REST_L else REST_R
	local to = hand - joint
	local way = to.Unit
	local slide = math.clamp(to.Magnitude - rest.Magnitude, -Tune.SINK_MOST, 0.3)
	local from = rest.Unit
	local axis = from:Cross(way)
	local turn = if axis.Magnitude > 1e-6
		then CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, from:Dot(way)))
		else CFrame.identity
	return CFrame.new(joint + way * slide) * turn * AHEAD * CFrame.new(if isLeft then -0.5 else 0.5, -0.5, 0)
end

-- The right arm with its hand on `hand`, its joint slid `slide` off the shoulder (the arm moved off its joint to clear
-- what it would pass through, never turned about itself to dodge it).
local function rightArm(hand: Vector3, slide: Vector3?): CFrame
	return swung(Tune.SHOULDER_R + (slide or Vector3.zero), hand, false)
end

-- One rise and one fall of speed over a stroke (0 to 1), its start and its end both still: a hand's own way of moving.
local function stroke(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (10 - 15 * u + 6 * u * u)
end

-- The right hand at `t` (the torso's frame), with `grip` where the seat's clip has it on its grip: on the stroke it is
-- on, or at rest where the last one ended (ACT.Right).
local function rightAt(t: number, grip: Vector3, toTorso: CFrame): Vector3
	-- A held hand is never quite still.
	local alive = Vector3.new(0, 0.014 * math.sin(t * 1.9), 0.01 * math.sin(t * 1.3 + 1))
	local places = {
		Grip = grip,
		Pocket = Tune.POCKET,
		Press = Tune.PRESS,
		Hold = toTorso * (Tune.HOLD + alive),
		Low = toTorso * (Tune.LOW + alive),
	}
	local now = nil
	for _, one in ACT.Right do
		if t < one[1] :: number then break end
		now = one
	end
	if not now then return grip end
	local from, to = places[now[3] :: string], places[now[4] :: string]
	local s = stroke(span(t, now[1] :: number, now[2] :: number))
	local out, into = from + now[5] :: Vector3, to + now[6] :: Vector3
	local r = 1 - s
	return from * (r * r * r) + out * (3 * r * r * s) + into * (3 * r * s * s) + to * (s * s * s)
end

-- A turn (on the torso) whose picture's side looks along `face` with its right edge (as the commander sees it) `right`.
local function facing(right: Vector3, face: Vector3): CFrame
	local ahead = (face - right * right:Dot(face)).Unit
	return CFrame.fromMatrix(Vector3.zero, -right, ahead:Cross(right), -ahead)
end
-- Leaning back `lean` toward the eyes, rolled a little in the fingers.
local function leaning(lean: number): CFrame
	return facing(Vector3.xAxis, Vector3.new(0, math.sin(lean), math.cos(lean))) * CFrame.Angles(0, 0, Tune.HELD_ROLL)
end
-- How the print is turned: drawn along its own length out of the jacket (on the torso), held up, let down (both on the
-- root).
local TURNS = table.freeze({
	Drawn = facing(Tune.DRAWN, Tune.DRAWN:Cross(Vector3.yAxis)),
	Held = leaning(Tune.HELD_LEAN),
	Low = leaning(Tune.LOW_LEAN),
})

-- The right arm at `t` and the print in its fist (nil while it is in the jacket), both on the torso. The print is
-- pinched in the fingers and turns there, whatever the arm does about its own length.
local function holdingAt(t: number, grip: Vector3, late: Vector3, toTorso: CFrame): (CFrame, CFrame?)
	local hand = rightAt(t, grip, toTorso) + late
	local arm = rightArm(hand, Curve.At(ACT.Shoulder, t) :: Vector3)
	if t < T.TAKE or t >= T.IN then return arm, nil end
	-- Turned in the fingers as the hand goes, a little late on it: up before the eyes, let down, and to its way back in.
	local up = stroke(span(t, T.TAKE + 0.12, T.HELD + 0.14))
	local down = stroke(span(t, T.LOOK + 0.08, T.LOOK + 1.1))
	local back = stroke(span(t, T.BACK - 0.1, T.IN - 0.08))
	local onRoot = toTorso.Rotation
	local turned = TURNS.Drawn:Lerp((onRoot * TURNS.Held):Lerp(onRoot * TURNS.Low, down), up):Lerp(TURNS.Drawn, back)
	local deep = 1 - stroke(span(t, T.TAKE - 0.1, T.TAKE + 0.42)) * (1 - stroke(span(t, T.IN - 0.3, T.IN)))
	-- Its corner comes into the fingers as soon as it is clear of the jacket, so the fist never covers what is written.
	local low = stroke(span(t, T.TAKE + 0.15, T.TAKE + 0.72)) * (1 - back)
	local drawn, held = Tune.PINCH_DRAWN, Tune.PINCH
	local x = drawn.X + (held.X - drawn.X) * up * (1 - back) - Tune.PINCH_IN * deep
	local pinch = Vector3.new(x, drawn.Y + (held.Y - drawn.Y) * low, 0)
	return arm, CFrame.new(arm * Tune.FINGERS) * turned * CFrame.new(-pinch)
end

-- Scene 12's acting laid over the seat's clip (Commander.Over): the torso, the head, the left fist with the shard,
-- the right from its grip to the print and back, the print's frame kept for holdPhoto.
local function act(escape: TEscape, parts: { CFrame })
	local t = escape.Clock
	local seat = parts[1]
	local hip = seat * Vector3.new(0, -1, 0)
	local torso = torsoAt(hip, t)
	local toTorso = torso:Inverse()
	local fromSeat = toTorso * seat
	-- On their grips the arms are the seat clip's own (its hold, measured), kept where the clip has them in the pod's
	-- frame; off them, put where the acting has the hands, and eased between the two.
	local seatRight, seatLeft = fromSeat * parts[3], fromSeat * parts[4]
	parts[5] = fromSeat * parts[5]
	parts[6] = fromSeat * parts[6]
	parts[1] = torso

	local left = toTorso * (Curve.At(ACT.Left, t) :: Vector3)
	local putLeft = twisted(swung(Tune.SHOULDER_L, left, true), true, Curve.At(ACT.LeftTwist, t))
	local isUp = ease(span(t, T.LIFTED, T.LIFTED + 0.35)) * (1 - ease(span(t, T.DRAW + 0.2, T.POCKET + 0.1)))
	local leftArm = seatLeft:Lerp(putLeft, isUp)
	parts[4] = leftArm

	local late = lateIn(t)
	local grip = seatRight * Vector3.new(0, -1, 0)
	local putRight, held = holdingAt(t, grip, late, toTorso)
	escape.PrintFrame = held or CFrame.identity
	-- The seat's clip has the arm turned a way of its own about its length: let go of over the whole stroke off the grip
	-- (in a quarter of a second it spun).
	local across = rightArm(grip):VectorToObjectSpace(seatRight.XVector)
	local own = 1 - stroke(span(t, T.DRAW, T.POCKET))
	putRight *= CFrame.Angles(0, math.atan2(-across.Z, across.X) * own, 0)
	local off = ease(span(t, T.DRAW, T.DRAW + 0.25))
	parts[3] = seatRight:Lerp(putRight, off)

	-- The eyes follow the print a beat late: where it was then, on the torso as it is now.
	local was = t - Tune.GAZE_LATE
	local wasTorso = torsoAt(hip, was)
	local _, seen = holdingAt(was, grip, lateIn(was), wasTorso:Inverse())
	local yaw, pitch = gaze(t, {
		Shard = (leftArm * Shard.SEAT_GRIP).Position,
		Pocket = Tune.POCKET_LOOK,
		Print = if seen then toTorso * wasTorso * seen.Position else Tune.POCKET_LOOK,
		Out = Tune.OUT_AT,
		Sky = Tune.SKY_AT,
	})
	local extra = Curve.At(ACT.Head, t) :: Vector3
	-- and later still in the neck.
	local _, nod = Climb.Sway(t, shakeOf(t))
	parts[2] = CFrame.new(0, 1, 0)
		* CFrame.Angles(0, yaw + math.rad(extra.Y), 0)
		* CFrame.Angles(pitch + math.rad(extra.X) + nod.Y, 0, math.rad(extra.Z) - nod.X)
		* CFrame.new(0, 0.5, 0)
end

-- The shard in the commander's left hand (on the arm: it goes where the acting puts the fist): the one they came in with,
-- or one of its own with no run before the scene.
local function holdShard(escape: TEscape, body: Commander.TBody)
	local model = escape.Model
	if not model then return end
	local shard = escape.Shard or Shard.Hold(greenShard.New(greenShard.HELD), body, true)
	escape.Shard = shard
	Shard.Seat(shard, body, model)
end

-- The print where the acting put it this frame (after the body's step, from the Transforms it wrote), shown only
-- while it is out of the jacket.
local function holdPhoto(escape: TEscape, body: Commander.TBody)
	local card = escape.Print
	if not card then return end
	local t = escape.Clock
	local isShown = t >= T.TAKE and t < T.IN
	Print.Show(card, if isShown then Workspace else nil)
	if isShown then card.Part.CFrame = Commander.PartNow(body, 1) * escape.PrintFrame end
end

-- The light on the print: sliding over it once as they look, once as it comes back, and its picture filling with a
-- warm light as they go into it.
local function lightPhoto(card: Print.TCard, t: number)
	local first, last = span(t, T.INSERT + 0.55, T.INSERT + 1.35), span(t, T.PULLED - 0.5, T.PULLED + 0.4)
	Print.SetGleam(card, if first < 1 then first else last)
	local glow = 0
	if t < T.LIVE then
		glow = ease(span(t, T.LIVE - 0.32, T.LIVE))
	elseif t >= T.FLASH then
		glow = 1 - ease(span(t, T.FLASH, T.FLASH + 0.5))
	end
	Print.SetGlow(card, glow)
end

-- The cabin at `frame` with its rider and its light (the pod banking round over the planet).
local function placeCabin(escape: TEscape, frame: CFrame)
	if frame == escape.CabinFrame then return end
	escape.CabinFrame = frame
	if escape.Cabin then dropPodRig.Place(escape.Cabin, frame) end
	if escape.FaceLight then escape.FaceLight.CFrame = frame * Tune.FACE_LIGHT end
	if escape.Body then Commander.Place(escape.Body, PodCore.SeatRoot(frame)) end
end

-- The planet's middle at `at` (the cabin's frame), its top toward the pod.
local function placePlanet(escape: TEscape, at: Vector3)
	local middle = Fall.CABIN * at
	escape.PlanetFrame = CFrame.lookAt(middle, Fall.CABIN.Position) * CFrame.Angles(-math.pi / 2, 0, 0)
end

-- The cabin's frame at `t`: straight up off the planet, then bowed over until its window looks down at it.
local function roundAt(t: number): CFrame
	return Fall.CABIN * Tune.ROUND * CFrame.Angles(Climb.Upright(t - T.CUT_SPACE), 0, 0)
end

-- The cabin's light on its rider, `at` on `host`.
local function faceLight(at: CFrame, host: BasePart)
	local spot = Instance.new("Attachment")
	spot.CFrame = at
	local face = Instance.new("PointLight")
	face.Color = Tune.FACE_COLOR
	face.Brightness = Tune.FACE_BRIGHTNESS
	face.Range = Tune.FACE_RANGE
	face.Shadows = false
	face.Parent = spot
	spot.Parent = host
end

-- Out of the world into the pod at the window: the cabin stood apart, lit as inside, the planet ahead and below.
-- The cabin the climb is seen in, out of the world: shut, as a pod in space is, its glass cleared so its rider is seen
-- through it.
local function newCabin(escape: TEscape): dropPodRig.TRig?
	local cabin = dropPodRig.New()
	if not cabin then return nil end
	dropPodRig.Place(cabin, Fall.CABIN)
	dropPodRig.Name(cabin, escape.Args.Name)
	dropPodRig.Legs(cabin, 0)
	dropPodRig.Visor(cabin, 0)
	local glass = cabin.Model:FindFirstChild("Glass")
	if glass and glass:IsA("BasePart") then glass.Transparency = Tune.GLASS end
	dropPodRig.Ramp(cabin, 0)
	dropPodRig.Cabin(cabin, 1)
	dropPodRig.Lamp(cabin, 1)
	dropPodRig.Lights(cabin, dropPodRig.LIGHTS)
	dropPodRig.Slit(cabin, dropPodRig.Colors.Ready)
	return cabin
end

local function goInside(escape: TEscape)
	if escape.IsInside then return end
	escape.IsInside = true
	local pod = escape.Pod
	if pod then
		dropPodShow.Destroy(pod)
		escape.Pod = nil
	end
	Look.On()
	Look.Shot("Window")
	-- Nebulas on both sides of the pod as it climbs, until the cut to the commander's own eyes, that look the other way.
	Look.TurnSky(roundAt(T.CUT_SPACE).Rotation * Tune.CLIMB_SKY * Fall.CABIN.Rotation:Inverse())
	local holder = Instance.new("Part")
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = Fall.CABIN * Tune.FACE_LIGHT
	faceLight(CFrame.identity, holder)
	holder.Parent = Workspace
	escape.FaceLight = holder
	local cabin = escape.Cabin
	if cabin then cabin.Model.Parent = Workspace end
	escape.CabinFrame = Fall.CABIN
	escape.Drive = if cabin then Climb.New(cabin, roundAt(T.CUT_SPACE)) else nil
	if escape.Planet then Planet.Ghost(escape.Planet, nil) end
	local body = escape.Body
	if body then
		Commander.Place(body, PodCore.SeatRoot(Fall.CABIN))
		Commander.Clip(body, "PoseCommand", 0.55, 2, 0.05)
		body.LookPoint = nil
		Commander.Over(body, function(parts: { CFrame })
			act(escape, parts)
		end)
		holdShard(escape, body)
	end
	escape.Print = Print.New()
	startWork(escape, function()
		-- The commander in the print first: it is seen in the hand well before the moment is.
		local character, card = escape.Character, escape.Print
		local copy = if character then Commander.Copy(character) else nil
		if copy and card then
			coroutine.yield()
			-- At the origin of the picture's own world: it is nobody's set.
			Print.Figure(card, Photo.Figure(CFrame.identity, copy, coroutine.yield), Photo.LensAt(CFrame.identity, 1))
			coroutine.yield()
		end
		escape.Photo = newPhoto(escape)
	end)
end

-- Back out of the cabin, onto the dig.
local function goOut(escape: TEscape)
	if not escape.IsInside then return end
	escape.IsInside = false
	Look.Off()
	if escape.Drive then Climb.Destroy(escape.Drive) end
	escape.Drive = nil
	if escape.Cabin then dropPodRig.Destroy(escape.Cabin) end
	escape.Cabin = nil
	if escape.FaceLight then escape.FaceLight:Destroy() end
	escape.FaceLight = nil
	if escape.Planet then Planet.Destroy(escape.Planet) end
	escape.Planet = nil
	if escape.Body then Commander.Over(escape.Body, nil) end
	if escape.Model then escape.Model.Parent = nil end
	-- Left early: a photo half made is made first, so there is one thing to put away.
	finishWork(escape)
	startWork(escape, function()
		dropPhoto(escape)
	end)
	finishWork(escape)
	if escape.Print then Print.Destroy(escape.Print) end
	escape.Print = nil
end

-- The planet falling away and turning under them `age` seconds into the scene, drawn for a camera at `eye`.
local function turnPlanet(escape: TEscape, age: number, eye: Vector3)
	local planet = escape.Planet
	if not planet then return end
	placePlanet(escape, Climb.Planet(age))
	planet.Frame = escape.PlanetFrame * Climb.Turned(age, Tune.PLANET_AXIS, escape.Clock < T.INSERT) * escape.PlanetTop
	Planet.Fit(planet, eye)
end

-- Scene 11: LIFT-OFF's camera (0 to T.CUT_SPACE).
local function outside(escape: TEscape, t: number): (Vector3, Vector3, number)
	return Boarding.View(escape.Shots, t)
end

-- The picture's height on the screen's while its moment plays: the whole of it between the letterbox's bars as drawn
-- (taller where a speaker's face needs it), so nothing it frames (GOOBER's screen, Kane's trophy) is under them.
local function liveShare(): number
	return math.min(0.8, 1 - 2 * Overlay.Bar())
end

-- What the commander sees (T.INSERT to T.BACK, on the root's seat): square on the print held up, a little off it at
-- first, in on its picture; and after, up from it to the planet out of the window.
local HELD_WAY = Vector3.new(0, math.sin(Tune.HELD_LEAN), math.cos(Tune.HELD_LEAN))
local function eyesAt(t: number): (Vector3, Vector3, number, CFrame, number)
	local cabin = roundAt(t)
	local pod = cabin * floatAt(t)
	local seat = cabin * rideAt(t) * PodCore.SEAT
	local far = Print.TALL / (2 * math.tan(math.rad(Tune.EYES_FOV / 2)) * Curve.At(EYES, t) * liveShare())
	local off = 1 - ease(span(t, T.INSERT - 0.4, T.PUSH))
	local eye = Tune.EYES_ON + HELD_WAY * far + Tune.EYES_OFF * off
	local up = ease(span(t, T.LOOK + 0.05, T.LOOK + 1.15))
	local pitch = -Tune.HELD_LEAN + (Tune.EYES_UP + Tune.HELD_LEAN) * up
	local ahead = (Tune.EYES_ON - eye).Unit:Lerp(Vector3.new(0, math.sin(pitch), -math.cos(pitch)), up)
	return seat * eye, seat * (eye + ahead), Tune.EYES_FOV, pod, Tune.HELD_ROLL * (1 - up)
end

-- Scene 12: THE PHOTO's shots in the pod (T.CUT_SPACE to T.CUT_DIG, the moment itself apart: photoShot), and the pod's
-- frame, in the cabin's frame (its window toward -Z, its floor at y = 0): first the climb away from the planet, coming
-- down onto the window with no cut (Climb.At); through its window from in front as the photo comes out, its back to the
-- lens; through the commander's own eyes, where its picture is; and back on them as it goes in again. No eye is inside
-- the pod's shell but theirs: over the shoulder, the head and the hull filled the frame.
local WINDOW_LENS = table.freeze({ Eye = Tune.WINDOW_FROM, Look = Tune.WINDOW_LOOK, Fov = 44 })
local function inside(t: number): (Vector3, Vector3, number, CFrame, number)
	local cabin = roundAt(t)
	if t < T.WINDOW then
		-- Leaving the planet, down to the window's first lens with no cut.
		local eye, look, fov, off, roll = Climb.At(t - T.CUT_SPACE, WINDOW_LENS)
		local ride = cabin * rideAt(t)
		return ride * eye, ride * look, fov, cabin * off * floatAt(t), roll
	elseif t < T.INSERT then
		local u = ease(span(t, T.WINDOW, T.INSERT + 0.3))
		local ride = cabin * rideAt(t)
		local eye = ride * Tune.WINDOW_FROM:Lerp(Tune.WINDOW_TO, u)
		return eye,
			ride * Tune.WINDOW_LOOK:Lerp(Tune.WINDOW_ON, u),
			WINDOW_LENS.Fov + (Tune.WINDOW_FOV - WINDOW_LENS.Fov) * u,
			cabin * floatAt(t),
			0
	elseif t < T.BACK then
		return eyesAt(t)
	end
	local u = ease(span(t, T.BACK, T.CUT_DIG))
	local ride = cabin * rideAt(t)
	local eye = ride * Tune.BACK_FROM:Lerp(Tune.BACK_TO, u)
	return eye, ride * Tune.BACK_LOOK, 40 - u * 4, cabin * floatAt(t), 0
end

-- The moment itself (T.LIVE to T.FLASH), on the photo's own lens: alive inside its paper at the size the print had in
-- the eyes, still going in, and its paper lets go of it.
local function photoShot(escape: TEscape, t: number): (CFrame?, number)
	local photo = escape.Photo
	if not photo then return nil, 0 end
	local age = t - T.LIVE
	local scale = liveShare() * (Photo.INTO + (1 - Photo.INTO) * (1 - (1 - math.min(age / Photo.OPEN, 1)) ^ 3))
	Photo.Paper(photo, scale, ease(age / Photo.OPEN))
	return Photo.Lens(photo, scale)
end

-- The photo's grade at `t`: its warmth spreading over the cabin as they go into it, on the moment while it plays, let go
-- of as they look up.
local function gradeAt(t: number): number
	if t < T.LIVE then return 0.7 * ease(span(t, T.INSERT + 0.4, T.LIVE)) end
	if t < T.FLASH then return 0.4 end
	return 0.7 * (1 - ease(span(t, T.PULLED, T.LOOK + 0.8)))
end

-- Seeing with the commander's eyes: their own head and what they wear on it, or round it, not drawn; the dark past the
-- print soft.
local function throughEyes(escape: TEscape, isOn: boolean)
	local model = escape.Model
	local hidden = if isOn then 1 else 0
	for _, piece in if model then model:GetChildren() else {} do
		if piece.Name == "Head" and piece:IsA("BasePart") then
			piece.LocalTransparencyModifier = hidden
		elseif piece:IsA("Accessory") then
			for _, part in piece:GetDescendants() do
				if part:IsA("BasePart") then part.LocalTransparencyModifier = hidden end
			end
		end
	end
	if not isOn then Look.Focus(nil) end
end

-- On the photo (the station's calm light, the planet put away) or back in the pod.
local function onPhoto(escape: TEscape, isOn: boolean)
	Look.Off()
	if isOn then
		Look.Shot("Photo")
	else
		Look.On()
		Look.Shot("Window")
	end
	local planet = escape.Planet
	if planet then planet.Model.Parent = if isOn then nil else Workspace end
end

-- Where scene 13's lens can stand before his skull: degrees round from his snout, studs up and how near it starts (1:
-- the shot as it was laid out). He falls wherever he was killed, by a wall as likely as not: the first of these with
-- open air to both his eyes is taken.
local BEFORE_SKULL: { { number } } = {}
local PLACES: { number } = {}
for _, up in { 2.4, 4.5, 7 } do
	for _, near in { 1, 0.72 } do
		for _, turn in { 34, -34, 52, -52, 18, -18, 72, -72 } do
			table.insert(BEFORE_SKULL, { math.rad(turn), up, near })
			table.insert(PLACES, #BEFORE_SKULL)
		end
	end
end

-- His skull's outline (its frame, which lies on its head: up is its -Y): over and behind the sockets, their sides, half
-- way down the snout.
local SKULL_POINTS = table.freeze({
	Vector3.new(0, -2.6, -1),
	Vector3.new(2.4, -1.8, 0.4),
	Vector3.new(-2.4, -1.8, 0.4),
	Vector3.new(2.2, 0.4, 1.2),
	Vector3.new(-2.2, 0.4, 1.2),
	Vector3.new(0, -1, 6),
})
-- Six studs out along the corners of the frame (its lens' 44 degrees on a wide screen).
local LENS_CORNERS = table.freeze({
	Vector3.new(4, 2, -6),
	Vector3.new(-4, 2, -6),
	Vector3.new(4, -0.6, -6),
	Vector3.new(-4, -0.6, -6),
})

-- The move in on his skull (its frame, its eyes' middle) from each of those places.
function Escape.SkullShot(skull: CFrame, head: Vector3): Eyes.TShot
	-- His snout's way (the skull's Z, as the dig reads it) and across it, flat.
	local face = Vector3.new(skull.ZVector.X, 0, skull.ZVector.Z)
	face = if face.Magnitude > 1e-3 then face.Unit else Vector3.zAxis
	local across = face:Cross(UP)
	return function(u: number, index: number): (Vector3, Vector3)
		local place = BEFORE_SKULL[index]
		local turn, up, near = place[1], place[2], place[3]
		-- Round to his side as it goes in: his brow is seen from there.
		local round = turn * (1 + 0.4 * u)
		local way = face * math.cos(round) + across * math.sin(round)
		-- In on the eye on the lens' side.
		local side = if skull.XVector:Dot(across) * turn >= 0 then 1 else -1
		local eye = EyeFire.Socket(skull, side) - face * 0.9 + UP * 0.35
		local look = (head + UP * 0.3 + face * 1.4):Lerp(eye, u * 0.75)
		return head + way * ((11.6 - 2.5 * u) * near) + UP * (up - 0.9 * u), look
	end
end

-- Whether a lens at `from` looking at `look` has open air to all of `seen`, and to the corners of its frame right before it.
local function isOpenAt(on: Eyes.TWorld, from: Vector3, look: Vector3, seen: { Vector3 }): boolean
	-- In the rock, or under a floor it would be lifted over.
	if Eyes.IsBuried(on, from) or (Eyes.Clear(on, from, look) - from).Magnitude > 1 then return false end
	for _, point in seen do
		if Eyes.IsBlocked(on, from, point) then return false end
	end
	local lens = CFrame.lookAt(from, look)
	for _, corner in LENS_CORNERS do
		if Eyes.IsBlocked(on, from, lens * corner) then return false end
	end
	return Eyes.Crowd(on, from, look) == 0
end

-- The first of those places (BEFORE_SKULL) all of him the frame holds is seen from the whole way in, nil with none: not
-- his eyes alone (a crystal beside one stood over half the picture). `pause` is called between two of them.
local function openPlace(on: Eyes.TWorld, shot: Eyes.TShot, seen: { Vector3 }, pause: (() -> ())?): number?
	-- His head in the rock is seen from nowhere.
	if Eyes.IsBuried(on, (seen[1] + seen[2]) / 2) then return nil end
	for _, index in PLACES do
		if pause then pause() end
		local isOpen = true
		for step = 0, 4 do
			local from, look = shot(step / 4, index)
			isOpen = isOpenAt(on, from, look, seen)
			if not isOpen then break end
		end
		if isOpen then return index end
	end
	return nil
end

-- His skull and his eyes with him lying as he fell at `stage` (his feet, turned as he stood).
function Escape.SkullOf(stage: CFrame): (CFrame, { Vector3 })
	local skull = stage * BossesCore.HEAP_ROOT:Inverse() * Dig.SKULL.Head
	return skull, { skull * Dig.SKULL.Eye, skull * (Dig.SKULL.Eye * Vector3.new(-1, 1, 1)) }
end

-- That move planned over the ground with him lying at `stage`: nil where he is not seen clear the whole way, or with
-- `isAnyway` the best there is.
function Escape.SkullPlan(on: Eyes.TWorld, stage: CFrame, isAnyway: boolean, pause: (() -> ())?): TSkull?
	local skull, eyes = Escape.SkullOf(stage)
	local shot = Escape.SkullShot(skull, (eyes[1] + eyes[2]) / 2)
	local seen = table.clone(eyes)
	for _, point in SKULL_POINTS do
		table.insert(seen, skull * point)
	end
	local open = if isAnyway then nil else openPlace(on, shot, seen, pause)
	if not open and not isAnyway then return nil end
	return { Shot = shot, Plan = Eyes.Plan(on, shot, if open then { open } else PLACES, seen, pause) }
end

-- Where he can lie to be seen, with his skull shut in a crystal or a wall at `stage` (he falls where he is killed, and his
-- neck reaches 28 studs from his feet), and the move there: turned round on his feet, then a little aside. Nil with
-- nowhere. Nobody has looked at him since the pod left.
function Escape.LieOpen(on: Eyes.TWorld, stage: CFrame, pause: (() -> ())?): (CFrame?, TSkull?)
	-- On his own level first (he can fall down in the pit).
	for _, level in { 3, 9 } do
		for _, aside in { 0, 8, 16, 28, 44, 64 } do
			for step = 0, 11 do
				local turn = (if step % 2 == 0 then 1 else -1) * math.ceil(step / 2) * math.pi / 6
				local round = stage * CFrame.Angles(0, turn, 0)
				-- Aside, the way he then faces: off what his skull was in.
				local lies = round * CFrame.new(0, 0, -aside)
				local floor = Eyes.Floor(on, lies.Position + UP * 6)
				if not floor or math.abs(floor - stage.Y) > level then continue end
				lies = lies.Rotation + Vector3.new(lies.X, floor, lies.Z)
				local planned = Escape.SkullPlan(on, lies, false, pause)
				if planned then return lies, planned end
			end
		end
	end
	return nil, nil
end

-- Scene 13's move planned, his remains laid where he can be seen. Nil with no remains.
local function planSkull(pause: (() -> ())?): TSkull?
	local heap = BossesCore.FindHeap()
	if not heap then return nil end
	local on = Eyes.On(nil, nil, heap)
	local stage = BossesCore.HeapStage(heap)
	local planned = Escape.SkullPlan(on, stage, false, pause)
	if planned then return planned end
	if fossilHeap.Laid() then
		local lies, open = Escape.LieOpen(on, stage, pause)
		if lies then
			fossilHeap.Lay(lies)
			return open
		end
	end
	return Escape.SkullPlan(on, stage, true, pause)
end

-- Scene 13: THE DIG, AFTER's camera (T.CUT_DIG to the end): low before his skull where he fell, off to its side,
-- creeping in on it, then at his eye in one jump as it catches, and on in as he heaves at it. Nobody else (the user's,
-- 2026-12-20: no Bravo here).
local function dig(escape: TEscape, t: number): (Vector3, Vector3, number)
	local planned = escape.Skull or planSkull()
	if not planned then
		local pod = escape.Args.Pod.Position
		return pod + Vector3.new(20, 8, 20), pod, 50
	end
	escape.Skull = planned
	local jump = span(t, T.EYE + 0.1, T.EYE + 0.1 + Tune.EYE_JUMP_SECONDS)
	local u = Tune.EYE_CREEP * span(t, T.CUT_DIG, T.EYE)
		+ (Tune.EYE_JUMP - Tune.EYE_CREEP) * (1 - (1 - jump) ^ 3)
		+ (1 - Tune.EYE_JUMP) * span(t, T.EYE + 0.1, T.BLACK) ^ 2
	local from, look = Eyes.At(planned.Plan, planned.Shot, u)
	local drift = Vector3.new(math.sin(t * 0.7) * 0.15, math.sin(t * 0.53 + 1) * 0.1, 0)
	return from + drift, look, 45 - u * 7
end

-- Scene 13's frame, seen by `lens`: his skull, and from T.EYE on the fire in its eyes.
local function stepSkull(escape: TEscape, t: number, dt: number, lens: CFrame)
	local dead = escape.Dead
	if not dead then return end
	local left = T.BLACK - t
	local skull, jolt = Skull.Step(dead, t - T.EYE, left, dt, lens.Position)
	escape.Shake = math.max(escape.Shake, jolt)
	if once(escape, "eye", T.EYE) then escape.EyeFire = EyeFire.New(skull, lens.Position) end
	local fire = escape.EyeFire
	if not fire then return end
	EyeFire.Step(fire, dt, skull, lens, Skull.Heave(left))
	Skull.Light(dead, EyeFire.Caught(fire))
end

local function dropGhosts(escape: TEscape)
	if escape.Ghosts then Ghosts.Destroy(escape.Ghosts) end
	escape.Ghosts = nil
end

-- A frame of the escape; gives back the camera.
function Escape.Step(escape: TEscape, dt: number): (CFrame, number)
	if escape.IsCut then
		-- Only its results are left, on the black.
		escape.Clock += dt
		Overlay.Step(escape.Overlay, dt)
		local camera = Workspace.CurrentCamera
		return camera.CFrame, camera.FieldOfView
	end
	-- Come to the planet too soon for its pictures (`tutorial scene` straight to it): held in the cut's white.
	local drawnAt = escape.DrawnAt
	if escape.IsInside and drawnAt and os.clock() - drawnAt < Tune.PLANET_WARM and escape.Clock < T.WINDOW then
		dt = 0
	end
	escape.Clock += dt
	local t = escape.Clock
	local args = escape.Args
	local body = escape.Body
	local pod = escape.Pod
	-- Scene 11.
	if once(escape, "getin", Boarding.T.GET_IN) and escape.Shard then Shard.Sit(escape.Shard) end
	if once(escape, "seat", T.SAT) and body then Commander.Clip(body, "Seat", 1, 0, 0.2) end
	if once(escape, "shut", T.SHUT) and pod then dropPodShow.Shut(pod, T.SHUT) end
	if once(escape, "dome", T.DOME) and not escape.Dome then
		-- No dome up since its landing (`tutorial scene` at the escape): shut in, it goes up round it (the upgrade
		-- pod's own), throwing off the crowd pressed on it.
		escape.Dome = domeFx.New({ Key = DOME_KEY, At = args.Pod.Position, Radius = TutorialCore.POD_DOME_RADIUS })
		escape.Shake = math.max(escape.Shake, 0.6)
	end
	if once(escape, "lift", T.LIFT) and pod then dropPodShow.Lift(pod, T.BLAST, nil, T.CUT_SPACE - T.BLAST + 0.5) end
	if once(escape, "blast", T.BLAST) then
		-- Its fire lights under it and bursts the dome: the crowd clawing at it thrown off.
		if escape.Dome then domeFx.Burst(escape.Dome) end
		escape.Dome = nil
		escape.Shake = 1.4
		-- Its lights and its cabin up with its fire, as the climb has them: its rider is seen going.
		if pod then
			local rig = pod.Rig
			dropPodRig.Cabin(rig, 1)
			dropPodRig.Lamp(rig, 1)
			dropPodRig.Lights(rig, dropPodRig.LIGHTS)
			dropPodRig.Slit(rig, dropPodRig.Colors.Ready)
			local glass = rig.Model:FindFirstChild("Glass")
			if glass and glass:IsA("BasePart") then glass.Transparency = Tune.GLASS end
			Boarding.Fire(rig)
			faceLight(Tune.FACE_LIGHT, rig.Heart)
		end
		args.OnBeat("Lift")
	end
	-- Out of the dusk with it: the sky darkens to the climb's as the dig falls away.
	if t >= T.BLAST and t < T.CUT_SPACE then Look.LiftOff(t - T.BLAST, T.CUT_SPACE - T.BLAST) end
	if pod then dropPodShow.Step(pod, t, dt) end
	-- The commander's last strides in and up, then riding in it: the copy goes with the pod until the cut inside.
	local rider = escape.Rider
	if rider and pod and not escape.IsInside then Boarding.StepRider(rider, t, pod.Frame) end
	if once(escape, "shutBeat", T.SHUT) then args.OnBeat("Shut") end
	if t >= T.BLAST and t < T.CUT_SPACE then escape.Shake = math.max(escape.Shake, 0.5) end

	-- The planet stood ready under scene 11: made and fetched at the cut, it froze it and came in as a blur.
	if once(escape, "planet", 0.6) then
		placePlanet(escape, Climb.Planet(0))
		local planet = Planet.New(escape.PlanetFrame, true)
		if planet then planet.Model.Parent = Workspace end
		escape.Planet = planet
	end

	-- So does the cabin, out of the world.
	if once(escape, "cabin", Tune.CABIN_AT) then escape.Cabin = newCabin(escape) end

	-- Scene 12.
	if once(escape, "rush", T.CUT_SPACE - Climb.RUSH_LEAD) then Climb.Rush() end
	if once(escape, "inside", T.CUT_SPACE) then
		goInside(escape)
		if escape.Clear then clearView.Release(escape.Clear, true) end
		escape.Clear = nil
		-- The cut is in the white of a cloud: out of the canyon's sky into it, out of it over the planet.
		Overlay.Flash(escape.Overlay, 0.95, 4.5)
		args.OnBeat("Clear")
	end
	if escape.Work then escape.Work() end
	if once(escape, "made", T.LIVE - 0.05) then finishWork(escape) end
	-- The hand in under the jacket, and the photo slid back in.
	if once(escape, "reach", T.DRAW) then SoundsCore.PlayFlatNamed("Station.Photo", "Out") end
	if once(escape, "away", T.BACK + 0.25) then SoundsCore.PlayFlatNamed("Station.Photo", "Away") end
	-- Into the commander's own eyes, the photo coming up before them; and out of them again.
	if once(escape, "eyes", T.INSERT) then
		throughEyes(escape, true)
		Look.TurnSky(CFrame.identity)
	end
	local card = escape.Print
	if card then lightPhoto(card, t) end
	local photo = escape.Photo
	if photo then
		if once(escape, "alive", T.LIVE - Tune.ALIVE_LEAD) then SoundsCore.PlayFlatNamed("Station.Photo", "Alive") end
		if once(escape, "into", T.LIVE - 0.1) then Overlay.Flash(escape.Overlay, 0.92, 2.4, Tune.INTO_FLASH) end
		if once(escape, "live", T.LIVE) then
			onPhoto(escape, true)
			Photo.Live(photo)
			-- All they do in it, baked on Photo's beats (BEATS, THROWN, CAUGHT): a beat moved asks for a new bake.
			SoundsCore.PlayFlatNamed("Station.Photo", "Day")
			-- GOOBER's timer, closing in on the flash (T.FLASH).
			SoundsCore.PlayFlatNamed("Station.Photo", "Timer")
		end
		if once(escape, "mask", T.LIVE + Photo.MASK_OFF) then SoundsCore.PlayFlatNamed("Station.Photo", "Mask") end
		Photo.Step(photo, dt)
	end
	if once(escape, "out", T.FLASH) then
		if photo then
			Overlay.Flash(escape.Overlay, 1, 1.5)
			SoundsCore.PlayFlatNamed("Station.Photo", "Flash")
			onPhoto(escape, false)
		end
		startWork(escape, function()
			dropPhoto(escape)
			local from = os.clock()
			escape.Skull = planSkull(function()
				if os.clock() - from < Tune.PLAN_SLICE then return end
				coroutine.yield()
				from = os.clock()
			end)
		end)
	end
	if t >= T.INSERT and t < T.BACK then Look.Photo(gradeAt(t)) end
	-- Sharp on the photo, then on the world past it as the eyes come up.
	if (t >= T.INSERT and t < T.LIVE) or (t >= T.FLASH and t < T.BACK) then
		Look.Focus(Tune.EYES_FOCUS * (1 + 60 * ease(span(t, T.LOOK + 0.2, T.LOOK + 1.1)) ^ 2))
	end
	if once(escape, "back", T.BACK) then throughEyes(escape, false) end
	if once(escape, "say", T.SAY) then
		args.Say(Translate.Mark("We'll come back for them, Commander. <font color='#59FFAA'>All of them.</font>"), 3.4)
	end
	-- Scene 13. His skull's rig ahead of the cut, once the plan is made (it may lay him elsewhere): its clip has to come.
	if t >= T.IN and (escape.Skull or t >= T.CUT_DIG) and once(escape, "skull", T.IN) then
		fossilHeap.Settle()
		local heap = BossesCore.FindHeap()
		escape.Dead = if heap then Skull.New(heap) else nil
	end
	if once(escape, "dig", T.CUT_DIG) then
		goOut(escape)
		args.OnBeat("Dig")
	end
	-- Cut to black at the height of his heave.
	if once(escape, "black", T.BLACK) then Overlay.Black(escape.Overlay, 1) end
	if once(escape, "results", T.RESULTS) then args.OnBeat("Results") end

	local eye, look, fov
	local up, roll = UP, 0
	local lens: CFrame? = nil
	if t < T.CUT_SPACE then
		eye, look, fov = outside(escape, t)
		-- The dead on their way to the dome pass the lens: one that near fills it, and is taken out of the shot. Those
		-- at the dome stay.
		local view = escape.Clear
		if view then
			local near = eye + (look - eye).Unit * Tune.LENS_CLEAR
			local shot = { Eye = eye, Subjects = { near }, Reaches = { 0 }, FloorY = args.Pod.Y }
			clearView.Step(view, shot, dt, false)
		end
	elseif t < T.CUT_DIG then
		if t >= T.LIVE and t < T.FLASH then
			lens, fov = photoShot(escape, t)
		end
		if not lens then
			local cabin
			eye, look, fov, cabin, roll = inside(t)
			placeCabin(escape, cabin)
			-- Upright with the pod, not the world: the planet is down.
			up = roundAt(t).UpVector
		end
		-- Its fire is under the window's shots: burnt only while the climb has it in the frame.
		local drive = escape.Drive
		if drive then
			local isSeen = t < T.WINDOW - 0.1
			local power, hum = Curve.At(DRIVE, t), Curve.At(HUM, t)
			Climb.Step(drive, t - T.CUT_SPACE, dt, escape.CabinFrame, power, isSeen, hum)
		end
	else
		eye, look, fov = dig(escape, t)
	end
	if body and t < T.CUT_DIG then
		Commander.Step(body, dt)
		holdPhoto(escape, body)
	end
	upgradePodFx.Step(1)
	meteorFx.Step(1)
	domeFx.Step(1)
	Overlay.Step(escape.Overlay, dt)
	escape.Shake = math.max(0, escape.Shake - dt * 1.2)
	local frame = lens or CFrame.lookAt(eye, look, up) * CFrame.Angles(0, 0, roll) * shake(t, escape.Shake)
	local from = escape.From
	if from and t < Tune.FROM_BLEND then
		local share = ease(t / Tune.FROM_BLEND)
		-- The run's camera goes on as it was going while it is let go of: the move never stops at the hand-over.
		frame = (from + escape.FromSpeed * (t * (1 - 0.5 * t / Tune.FROM_BLEND))):Lerp(frame, share)
		fov = escape.FromFov + (fov - escape.FromFov) * share
	end
	local planet = escape.Planet
	if planet then
		if escape.IsInside then
			turnPlanet(escape, t - T.CUT_SPACE, frame.Position)
		else
			Planet.Ghost(planet, frame)
			escape.DrawnAt = escape.DrawnAt or os.clock()
		end
	end
	if escape.Dead and t < T.CUT_DIG then Skull.Warm(escape.Dead, frame) end
	if escape.Ghosts then
		if t < T.LIVE then
			Ghosts.Step(escape.Ghosts, frame)
		else
			dropGhosts(escape)
		end
	end
	-- After the lens is where it is this frame: what his eye throws lies level with the picture.
	if t >= T.CUT_DIG then
		if t < T.RESULTS then stepSkull(escape, t, dt, frame) end
		trexFx.StepUnlessDriven(dt, os.clock())
	end
	if escape.Shard and body and t < T.CUT_DIG then Shard.Step(escape.Shard, body, dt, frame.Position) end
	Workspace.CurrentCamera.Focus = frame * CFrame.new(0, 0, -12)
	return frame, fov
end

-- Everything it drew let go of but its overlay (the letterbox and the black).
local function strike(escape: TEscape)
	Look.LiftOff(nil)
	dropGhosts(escape)
	goOut(escape)
	-- Made under scene 11 and never gone into.
	if escape.Cabin then dropPodRig.Destroy(escape.Cabin) end
	escape.Cabin = nil
	if escape.Planet then Planet.Destroy(escape.Planet) end
	escape.Planet = nil
	if escape.Pod then dropPodShow.Destroy(escape.Pod) end
	escape.Pod = nil
	if escape.Dome then domeFx.Drop(escape.Dome) end
	escape.Dome = nil
	if escape.Shard then Shard.Destroy(escape.Shard) end
	escape.Shard = nil
	if escape.Rider then Boarding.DropRider(escape.Rider) end
	escape.Rider = nil
	if escape.Clear then clearView.Release(escape.Clear, true) end
	escape.Clear = nil
	if escape.Robot then escape.Robot.Destroy() end
	escape.Robot = nil
	if escape.EyeFire then EyeFire.Destroy(escape.EyeFire) end
	escape.EyeFire = nil
	if escape.Dead then Skull.Destroy(escape.Dead) end
	escape.Dead = nil
end

-- Held to skip: it plays on under a black coming in. `since` (os.clock): held in the scene before it, whose black it
-- goes on with. False with nothing left to skip (its own black is in).
function Escape.Skip(escape: TEscape, since: number?): boolean
	if escape.SkippedAt or escape.Clock >= T.BLACK then return false end
	escape.SkippedAt = since or os.clock()
	Overlay.Black(escape.Overlay, 1, 1 / PodCore.SKIP_FADE_SECONDS)
	return true
end

-- Whether a skip has gone to black, and is to be cut (Cut).
function Escape.IsDark(escape: TEscape): boolean
	local skippedAt = escape.SkippedAt
	return skippedAt ~= nil and not escape.IsCut and os.clock() - skippedAt >= PodCore.SKIP_FADE_SECONDS
end

-- The skip's cut: nothing of the scene is left but the black, with its results up on it as at its own end.
function Escape.Cut(escape: TEscape)
	escape.IsCut = true
	Overlay.Black(escape.Overlay, 1)
	strike(escape)
	escape.Clock = T.RESULTS
	-- The dig emptied, as its cut inside does: nobody is heard clawing under the results.
	if not escape.Done.inside then escape.Args.OnBeat("Clear") end
	if not escape.Done.results then escape.Args.OnBeat("Results") end
end

function Escape.Destroy(escape: TEscape)
	strike(escape)
	escape.Overlay.Destroy()
end

return Escape
