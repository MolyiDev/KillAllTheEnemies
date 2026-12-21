-- The tutorial's escape (PlanTutorial.md section 4). First the run to the one pod (between scenes 10 and 11, no prompt:
-- the player's own body run there on the game's path for a body run by something else, AbilityController's Steer, the
-- camera chasing it) into its dome, up since it landed, then the held scene: the commander climbs in and the door shuts
-- while the dead claw at the dome, the dome bursts as it lifts off on its fire out of the canyon; then the pod over the
-- planet the crystals' light has run over, banking round until the planet is in its window, and through its window the
-- commander takes out the squad's old photo and looks at it: in on it, into it (Photo: the moment it was taken played
-- to its flash), back out, while GOOBER says the one thing there is to say, and the photo goes back against their chest.
-- Then the T-Rex's remains where the beam left him, his eye lighting. Black, and the results (the beat "Results").
-- A plain module: StationController makes it and steps it as the camera's script.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Clips = require(script.Parent.Clips)
local Commander = require(script.Parent.Commander)
local Dig = require(script.Parent.Dig)
local Fall = require(script.Parent.Fall)
local Look = require(script.Parent.Look)
local Overlay = require(script.Parent.Overlay)
local Photo = require(script.Parent.Photo)
local Planet = require(script.Parent.Planet)
local Pieces = require(script.Parent.Parent.StallController.Pieces)
local Rig = require(script.Parent.Parent.StallController.Rig)
local bravoFace = require(script.Parent.Parent.Parent.Utils.bravoFace)
local bravoSquad = require(script.Parent.Parent.Parent.Utils.bravoSquad)
local dropPodShow = require(script.Parent.Parent.Parent.Utils.dropPodShow)
local fossilHeap = require(script.Parent.Parent.Parent.Utils.fossilHeap)
local greenShard = require(script.Parent.Parent.Parent.Utils.greenShard)
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local trophyHead = require(script.Parent.Parent.Parent.Utils.trophyHead)
local upgradePodFx = require(script.Parent.Parent.Parent.Utils.upgradePodFx)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
-- Through PlayerScripts, the copies that run.
local Steer = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController.Steer)
local domeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.domeFx)
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)

local Escape = {}

-- The run to the pod before the scene: its pod, the way there, its own clock, the letterbox it slides in (the scene
-- keeps it), the camera as it is drawn and as it was when the run took it, and whether the body is in at the door.
export type TRun = {
	Pod: CFrame,
	Points: { Vector3 },
	Index: number,
	Clock: number,
	Overlay: Overlay.TOverlay,
	Bars: number,
	Eye: Vector3,
	Look: Vector3,
	Fov: number,
	Frame: CFrame,
	BestLeft: number,
	StuckFor: number,
	IsIn: boolean,
}

-- Where it is played: the pod's frame, the run that brought the commander to the door (nil when the scene starts at
-- it), and the hooks for its line and beats. The T-Rex's remains are his heap where he fell (TutorialController's
-- Remains lays it there: BossesCore.FindHeap finds it).
export type TArgs = {
	Pod: CFrame,
	Run: TRun?,
	Name: string,
	Say: (text: string, hold: number?) -> (),
	OnBeat: (name: string) -> (),
	-- The pod's dome, up since it landed (the run went into it): the scene's to burst. Nil: raised at T.DOME.
	Dome: domeFx.TDome?,
}
export type TDome = domeFx.TDome

-- The photo's flash (its moment is Photo's, as long as Photo makes it), and the pod's beats after it, counted from
-- it so a longer moment moves them all; TutorialCore.ESCAPE_SECONDS and ESCAPE_RESULTS_AT stand 10.8 and 5.8 seconds
-- after AFTER + 4.0 (CUT_DIG) and are moved with them by hand.
local FLASH = 16.4 + Photo.LENGTH
local AFTER = FLASH + 1.8
local T = table.freeze({
	SHUT = 2.5,
	DOME = 2.9,
	LIFT = 5.3,
	BLAST = 5.8,
	CUT_SPACE = 10.2,
	-- Scene 12: the pod banks round over the planet; through its window the commander, the T-Rex's shard in the left
	-- hand, looks at it, then draws the photo from inside the jacket with the right (DRAW the hand off its grip, POCKET
	-- in under the lapel, OUT drawn, UP brought up before the face, HELD there) as the camera closes on it; on it (the
	-- print in their hand), pushed into it, the moment played to its flash, pulled back out; back on them, the look up
	-- out of the window (LOOK), GOOBER's line, the photo put back (AWAY, IN), the hand pressed on it, back on its grip
	-- (GRIP), a nod.
	STEERED = 12.4,
	WINDOW = 12.4,
	DRAW = 12.95,
	POCKET = 13.42,
	OUT = 13.98,
	UP = 14.3,
	HELD = 14.95,
	INSERT = 15.2,
	PUSH = 15.6,
	LIVE = 16.4,
	FLASH = FLASH,
	PULL = FLASH + 0.5,
	PULLED = FLASH + 1.4,
	BACK = AFTER,
	SAY = AFTER + 0.3,
	LOOK = AFTER + 0.35,
	AWAY = AFTER + 1.15,
	IN = AFTER + 1.85,
	GRIP = AFTER + 2.8,
	NOD = AFTER + 2.9,
	CUT_DIG = AFTER + 4.0,
	EYE = AFTER + 5.2,
	BEAT = AFTER + 6.2,
	BLACK = AFTER + 9.2,
	RESULTS = TutorialCore.ESCAPE_RESULTS_AT,
})
Escape.T = T
Escape.LENGTH = TutorialCore.ESCAPE_SECONDS

local Tune = table.freeze({
	-- The run: at the body's own run (Steer's pace on its walk; 1.45 read as a dash, the user's, 2026-12-20), on to
	-- the next point within this of one (the door's own within DOOR_REACH, where the escape takes the body over on the
	-- next frame); in at the door anyway after RUN_MOST seconds, or once no nearer for STUCK seconds.
	RUN_PACE = 1,
	TURN_RATE = 14,
	POINT_REACH = 2.5,
	DOOR_REACH = 1.2,
	RUN_MOST = 6,
	STUCK = 1.2,
	-- Its chase camera: behind, over and beside the body, easing (a share a second) after it from the player's own
	-- view; within NEAR of the door it swings onto the scene's first shot. The letterbox slides in over BARS_IN.
	CHASE_BACK = 12,
	CHASE_UP = 5.5,
	CHASE_SIDE = 4,
	CHASE_AHEAD = 8,
	CHASE_RATE = 5,
	CHASE_FOV = 60,
	NEAR = 14,
	BARS_IN = 0.5,
	-- The scene takes the camera from the run over this long.
	FROM_BLEND = 0.9,
	-- The planet seen through the window: below and ahead of the cabin, its top toward it; turning about this axis in
	-- its own frame at this rate (radians a second: a little, a planet going round).
	PLANET_OUT = CFrame.new(0, -520, -1350),
	PLANET_AXIS = Vector3.new(0.3, 0, 1).Unit,
	PLANET_TURN = math.rad(0.8),
	-- The pod as the climb left it over the planet (its window off the planet, rolled), banked round onto it by
	-- T.STEERED, its bells breathing with each turn; the camera rides most of the turn but not the roll, so the planet
	-- swings into the frame and the pod is seen to bank.
	STEER_FROM = CFrame.Angles(math.rad(26), math.rad(78), math.rad(-24)),
	VIEW_FROM = CFrame.Angles(math.rad(10), math.rad(64), 0),
	STEER_THRUST = 0.45,
	-- The photo's set, far out of sight (Photo), and the print as the camera sees it in their hands: its picture this
	-- share of the screen's height, growing a little as it is held up, turned as the hands hold it (radians).
	PHOTO_SET = CFrame.new(-3000, 6000, 3000),
	PRINT_SCALE = 0.54,
	PRINT_DRIFT = 0.03,
	PRINT_ROLL = math.rad(-3.5),
	-- The window's shots (the cabin's frame: from outside its open front, on the shard's side and at the chest's
	-- height, so the face tipped down to the print is seen past it and the right arm stays behind the body): the eye
	-- easing from FROM to TO, on LOOK; and back on them after the insert.
	WINDOW_FROM = Vector3.new(-2.0, 4.6, -12.0),
	WINDOW_TO = Vector3.new(-1.5, 4.5, -9.2),
	WINDOW_LOOK = Vector3.new(0.15, 4.35, -1.0),
	BACK_FROM = Vector3.new(-1.9, 4.6, -8.4),
	BACK_TO = Vector3.new(-1.3, 4.5, -7.2),
	BACK_LOOK = Vector3.new(0.1, 4.45, -0.7),
	-- The window's last beat before the insert: over PUSH_FOR seconds the camera closes on the print held up (where the
	-- acting has it then, the cabin's frame) to PUSH_EYE, its field of view to PUSH_FOV, rolled PUSH_ROLL (radians) so
	-- the print's top edge rises on the screen as the insert's does (Photo.Print turned PRINT_ROLL), its middle on the
	-- screen's as the insert's picture is: both read off Assets/cinematics/photo/pod.sh's MATCH line.
	PUSH_FOR = 0.6,
	PRINT_SEEN = Vector3.new(0.23, 3.958, -2.332),
	PUSH_EYE = Vector3.new(0.0, 3.2, -4.8),
	PUSH_FOV = 25,
	PUSH_ROLL = math.rad(-5.85),
	-- The print in the hand (held things at 20 pixels a stud: its words drawn as fine; the insert's paper's shape,
	-- Photo's ASPECT with its borders, and small enough to stand in the jacket on R6's chest), its paper.
	PRINT_SIZE = Vector3.new(1.1, 0.85, 0.04),
	PRINT_PAPER = Color3.fromRGB(241, 233, 212),
	PRINT_INK = Color3.fromRGB(38, 52, 112),
	-- The pocket inside the jacket across the chest (the torso's frame): its mouth a slit on the jacket's face by the
	-- middle of the chest, the slot running out of it to the right, turned this far from upright and leaning this far
	-- ahead (radians), so the print is drawn out sideways away from the face, the fist going right and forward and the
	-- print following it out of the chest, rising SLOT_RISE as it goes (clear of the thigh, the fist under the chin);
	-- its edge this far inside the mouth while it is in. Drawn up out of a pocket over the heart, the right arm went up
	-- across the face; drawn ahead, it swept over the right grip.
	POCKET = Vector3.new(0.03, 0.0, -0.5),
	SLOT_TURN = math.rad(-90),
	SLOT_RISE = 0.9,
	SLOT_LEAN = math.rad(50),
	SLOT_DEEP = 0.04,
	-- Where the right fist closes on the print in the pocket (the print's frame: its picture's side is -Z, the
	-- commander's right -X): out past the corner of their right edge and its top, a little off its back (outside the
	-- jacket); as it comes up it turns in the fingers to HELD_CORNER, the fist covering a thumb's
	-- worth of the picture there (Photo's insert draws the one thumb on that corner) and the print is left of the fist,
	-- the forearm right of it.
	PRINT_GRIP = Vector3.new(-0.66, 0.54, 0.08),
	-- Where the eyes look for the pocket and out of the window (the torso's frame), and how late they follow the
	-- print (seconds: the hand leads).
	POCKET_LOOK = Vector3.new(0.2, 0.6, -2.2),
	OUT_AT = Vector3.new(-1.0, 0.8, -8),
	GAZE_LATE = 0.12,
	-- The right fist pressed on the pocket once the print is in (the torso's frame), held there to this long after.
	PRESS = Vector3.new(0.1, 0.52, -0.62),
	PRESS_HOLD = 0.45,
	-- Where the held print's top right corner is on the fist's end (the end's frame, +Y back up the arm): under the
	-- end's corner, a hair past the end, the print hanging from it.
	HELD_CORNER = Vector3.new(0.3, -0.035, -0.3),
	-- The left hand on its grip (the root's frame, as the seat's clip puts it: PodCore.SEAT under the grip's knob), the
	-- shoulders' joints (the torso's frame), and how far an arm may sink into its joint to reach (R6 has no elbow:
	-- Commander's slide stops at 0.55, here the fist goes to the chest).
	GRIP_L = Vector3.new(-1.55, 0.42, -1.3),
	SHOULDER_R = Vector3.new(1, 0.5, 0),
	SHOULDER_L = Vector3.new(-1, 0.5, 0),
	SINK_MOST = 0.75,
	-- The shard in the left hand (greenShard's scale; on the arm's frame: its foot in the fist, the rest out ahead of
	-- it and a little down along the arm, so it lies forward along the thigh) and its light, a soft glow at the
	-- house's most (VFX.md 86).
	SHARD_SCALE = 0.42,
	SHARD_GRIP = CFrame.new(0, -0.84, 0) * CFrame.Angles(math.rad(-90), 0, 0) * CFrame.new(0, 0.5, 0),
	SHARD_LIGHT = 0.35,
	SHARD_RANGE = 12,
	-- The pod's float over the planet once it is round (studs, radians, radians a second), and how much of its sway
	-- the held print is late by (seconds squared).
	FLOAT = 0.06,
	FLOAT_ROLL = math.rad(0.5),
	FLOAT_RATE = 1.3,
	FLOAT_LATE = 0.4,
	-- The warm flash going into the photo, and the white one as it is taken.
	INTO_FLASH = Color3.fromRGB(255, 232, 196),
	-- The cabin's own light on its rider: before the face and a little to its side, soft and cool.
	FACE_LIGHT = CFrame.new(-0.9, 4.3, -3.1),
	FACE_COLOR = Color3.fromRGB(226, 234, 255),
	FACE_BRIGHTNESS = 0.35,
	FACE_RANGE = 14,
	-- The flame in his eyes lit to GLARE of his stare, his crystal stirred to WAKE (a little: the light is the eyes'),
	-- and its light a flash then held low (VFX.md 86).
	GLARE = 0.5,
	WAKE = 0.35,
	GLARE_IN = 0.8,
	EYE_FLASH = 0.8,
	EYE_HELD = 0.3,
	EYE_RANGE = 16,
})
-- Scene 12's acting in the pod, over the seat's clip (Commander.Over): each track its keys (Escape seconds), joined by
-- curves through them; built on the pod's seat (Animations.md 57: the hands on the grips, the legs together) and the
-- station's carriage (64), with R6's limits read in numbers (Assets/cinematics/photo/pod.sh's clearance report).
--   Torso: degrees of lean ahead, turn to the left and roll, about the hips (the legs stay where the seat has them).
--   Head: degrees of pitch, turn and roll laid over where the eyes are (Gaze).
--   Left / LeftTwist: the left fist (the root's frame) with the shard on it, and its turn about the arm (degrees).
--   Right: the right fist from its grip and back to it, through points worked out each frame (its grip as the seat's
--   clip has it, the pocket, the slot's mouth with the print drawn, the press, Hold's) or between two of them, bent.
--   Turn: how far the print has turned in the fingers from the pocket's hold to the held one (0 to 1); Hold the fist
--   while it is held up (the root's frame, as the grips and the knees are).
--   Shoulder: the right arm's joint slid off its shoulder (the torso's frame), lifting the arm over the right grip
--   and off the torso's corner while it holds the print out and on its way back to the grip.
--   Gaze: who the eyes are on from when, over how long (Shard, Pocket, Print, Out of the window).
type TKeys = { { any } }
local ACT = table.freeze({
	Torso = {
		{ T.CUT_SPACE, Vector3.new(15, 6, -2) },
		{ T.WINDOW - 0.6, Vector3.new(16, 7, -2.5) },
		{ T.WINDOW + 0.25, Vector3.new(15.5, 8, -2) },
		{ T.DRAW - 0.1, Vector3.new(14, 3, -1) },
		{ T.DRAW + 0.3, Vector3.new(9, -4, -1.5) },
		{ T.POCKET, Vector3.new(4, -7, -2.5) },
		{ T.POCKET + 0.25, Vector3.new(3.5, -6, -2) },
		{ T.OUT, Vector3.new(5, -3, -1) },
		{ T.UP, Vector3.new(8, -2, -0.5) },
		{ T.HELD - 0.15, Vector3.new(10, 7, -1.5) },
		{ T.HELD + 0.25, Vector3.new(9, 7.5, -1) },
		{ T.INSERT + 3, Vector3.new(9.5, 7, -1) },
		{ T.BACK - 1, Vector3.new(10, 7.5, -1.5) },
		{ T.LOOK - 0.05, Vector3.new(9.5, 7, -1) },
		{ T.LOOK + 0.4, Vector3.new(5, 5, 0.5) },
		{ T.AWAY, Vector3.new(7, 1, 0) },
		{ T.AWAY + 0.3, Vector3.new(6, -5, -2) },
		{ T.IN, Vector3.new(4, -7, -2.5) },
		{ T.IN + 0.45, Vector3.new(5, -5, -1.5) },
		{ T.GRIP - 0.2, Vector3.new(13, -1, -0.5) },
		{ T.GRIP + 0.1, Vector3.new(13.5, 0, 0) },
		{ T.NOD + 0.25, Vector3.new(16, 0, 0) },
		{ T.NOD + 0.6, Vector3.new(13, -0.5, 0) },
		{ T.CUT_DIG, Vector3.new(13.5, 0, 0) },
	} :: TKeys,
	Head = {
		{ T.CUT_SPACE, Vector3.new(0, 0, 4) },
		{ T.WINDOW + 0.3, Vector3.new(-3, 0, 6) },
		{ T.DRAW, Vector3.new(0, 0, 2) },
		{ T.POCKET - 0.15, Vector3.new(10, 6, 0) },
		{ T.POCKET + 0.2, Vector3.new(13, 4, -1) },
		{ T.OUT, Vector3.new(10, 0, -2) },
		{ T.HELD, Vector3.new(-4, 0, -3) },
		{ T.BACK, Vector3.new(-5, 0, -4) },
		{ T.LOOK + 0.5, Vector3.new(2, 0, 0) },
		{ T.AWAY + 0.2, Vector3.new(8, 0, 0) },
		{ T.IN + 0.2, Vector3.new(6, 0, 0) },
		{ T.NOD, Vector3.new(0, 0, 0) },
		{ T.NOD + 0.22, Vector3.new(-16, 0, 0) },
		{ T.NOD + 0.55, Vector3.new(-2, 0, 0) },
		{ T.CUT_DIG, Vector3.new(-3, 0, 0) },
	} :: TKeys,
	Left = {
		{ T.CUT_SPACE, Vector3.new(-1.72, 1.22, -1.8) },
		{ T.WINDOW - 0.5, Vector3.new(-1.7, 1.28, -1.84) },
		{ T.WINDOW + 0.3, Vector3.new(-1.69, 1.31, -1.83) },
		{ T.DRAW - 0.05, Vector3.new(-1.72, 1.22, -1.78) },
		{ T.DRAW + 0.25, Vector3.new(-1.95, 1.02, -1.55) },
		{ T.POCKET + 0.1, Tune.GRIP_L },
		{ T.CUT_DIG, Tune.GRIP_L },
	} :: TKeys,
	LeftTwist = {
		{ T.CUT_SPACE, -20 },
		{ T.WINDOW - 0.5, 10 },
		{ T.WINDOW + 0.35, 28 },
		{ T.DRAW + 0.2, 18 },
		{ T.DRAW + 0.6, 12 },
		{ T.NOD, 8 },
	} :: TKeys,
	Right = {
		{ T.DRAW, "Grip" },
		{ T.DRAW + 0.12, "Grip", "Pocket", 0.05, Vector3.new(0, 0.3, 0.02) },
		{ T.DRAW + 0.28, "Grip", "Pocket", 0.5, Vector3.new(0.15, 0.35, -0.1) },
		{ T.POCKET, "Pocket" },
		{ T.POCKET + 0.2, "Pocket", "Out", 0.15 },
		{ T.OUT - 0.1, "Pocket", "Out", 0.93 },
		{ T.OUT, "Out" },
		{ T.OUT + 0.18, "Out", "Hold", 0.3, Vector3.new(0.5, 0.25, 0.3) },
		{ T.UP, "Hold" },
		{ T.HELD, "Hold" },
		{ T.HELD + 0.3, "Hold" },
		{ T.INSERT, "Hold" },
		{ T.BACK + 0.3, "Hold" },
		{ T.LOOK + 0.35, "Hold" },
		{ T.AWAY, "Hold" },
		{ T.AWAY + 0.16, "Hold", "Out", 0.5, Vector3.new(0.04, 0.04, -0.08) },
		{ T.AWAY + 0.3, "Pocket", "Out", 0.85, Vector3.new(0, 0.3, 0.1) },
		{ T.AWAY + 0.43, "Pocket", "Out", 0.75, Vector3.new(0, 0.08, 0) },
		{ T.AWAY + 0.57, "Pocket", "Out", 0.3 },
		{ T.IN, "Pocket" },
		{ T.IN + 0.12, "Pocket", "Press", 0.6, Vector3.new(0, 0.04, -0.12) },
		{ T.IN + 0.3, "Press" },
		{ T.IN + Tune.PRESS_HOLD, "Press" },
		{ T.IN + 0.62, "Press", "Grip", 0.3, Vector3.new(0.1, 0.35, -0.9) },
		{ T.GRIP - 0.2, "Press", "Grip", 0.85, Vector3.new(0.12, 0.5, -0.1) },
		{ T.GRIP, "Grip" },
	} :: { { any } },
	Turn = {
		{ T.OUT - 0.3, 0 },
		{ T.OUT, 0.35 },
		{ T.UP, 0.65 },
		{ T.HELD - 0.1, 0.97 },
		{ T.HELD + 0.1, 1 },
		{ T.AWAY - 0.05, 1 },
		{ T.AWAY + 0.3, 0.3 },
		{ T.AWAY + 0.55, 0 },
	} :: TKeys,
	Hold = {
		{ T.UP, Vector3.new(1.15, 1.28, -1.6) },
		{ T.HELD, Vector3.new(1.15, 1.06, -2.0) },
		{ T.HELD + 0.3, Vector3.new(1.14, 1.05, -1.98) },
		{ T.INSERT, Vector3.new(1.15, 1.06, -2.0) },
		{ T.BACK + 0.3, Vector3.new(1.15, 0.97, -1.98) },
		{ T.LOOK + 0.35, Vector3.new(1.17, 0.94, -1.95) },
		{ T.AWAY, Vector3.new(1.0, 1.05, -1.8) },
	} :: TKeys,
	Shoulder = {
		{ T.DRAW, Vector3.zero },
		{ T.DRAW + 0.2, Vector3.new(-0.1, 0.3, -0.5) },
		{ T.POCKET - 0.15, Vector3.new(-0.1, 0.5, -0.5) },
		{ T.OUT - 0.2, Vector3.new(-0.15, 0.45, -0.4) },
		{ T.UP, Vector3.new(0.05, 0.45, -0.6) },
		{ T.HELD, Vector3.new(0.05, 0.32, 0) },
		{ T.AWAY, Vector3.new(0.05, 0.32, 0) },
		{ T.AWAY + 0.3, Vector3.new(-0.25, 0.5, -0.45) },
		{ T.IN, Vector3.new(-0.2, 0.45, -0.55) },
		{ T.IN + Tune.PRESS_HOLD, Vector3.new(-0.05, 0.6, -0.4) },
		{ T.IN + 0.62, Vector3.new(0.2, 0.3, 0) },
		{ T.GRIP - 0.2, Vector3.new(0.1, 0.12, 0) },
		{ T.GRIP, Vector3.zero },
	} :: TKeys,
	Gaze = {
		{ T.CUT_SPACE, "Shard", 0.01 },
		{ T.DRAW - 0.15, "Pocket", 0.45 },
		{ T.POCKET + 0.15, "Print", 0.35 },
		{ T.LOOK, "Out", 0.5 },
	} :: { { any } },
})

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
	Cabin: any?,
	CabinFrame: CFrame,
	Planet: Planet.TPlanet?,
	PlanetFrame: CFrame,
	-- The photo (Photo) and who is in it: the body copied for it, GOOBER (made with the escape so its clips load), the
	-- print in the commander's hand.
	Character: Model?,
	Photo: Photo.TPhoto?,
	Robot: Photo.TRobot?,
	Print: Part?,
	-- The print's frame on the torso this frame (the acting lays it), the shard in the left hand and its light.
	PrintFrame: CFrame,
	Shard: Model?,
	FaceLight: Part?,
	EyeLight: PointLight?,
	-- The camera the run handed over, eased off over FROM_BLEND.
	From: CFrame?,
	FromFov: number,
	Shake: number,
	IsInside: boolean,
}

local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

local function span(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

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

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Scene 11's first shot at `u` (0 to 1 of its way): over the crowd at the pod's door, high enough to see over it.
local function doorShot(frame: CFrame, u: number): (Vector3, Vector3, number)
	local eye = frame * Vector3.new(6 - u * 1.5, 7.2 - u * 0.6, -18 + u * 2.5)
	return eye, frame.Position + UP * (4 + u * 0.5), 50 - u * 2
end

-- ============================== The run to the pod

-- The run from the body at `root` to the pod at `pod`, the camera taken from `from` (and `fov`): round its side first
-- when they are behind it, then out in front of its door and in to the ramp's foot.
function Escape.NewRun(pod: CFrame, root: BasePart, from: CFrame, fov: number): TRun
	local mine = pod:PointToObjectSpace(root.Position)
	local points = {}
	if mine.Z > -4 then
		local side = if mine.X >= 0 then 1 else -1
		table.insert(points, (pod * CFrame.new(side * (PodCore.RADIUS + 5), 0, -3)).Position)
	end
	table.insert(points, (pod * CFrame.new(0, 0, PodCore.FOOT.Z - 4.5)).Position)
	table.insert(points, PodCore.FootRoot(pod).Position)
	local overlay = Overlay.New()
	-- No black over the player's own view: straight on from it, the bars sliding in.
	Overlay.Black(overlay, 0)
	overlay.Set.Black(0)
	overlay.Set.Bars(0)
	return {
		Pod = pod,
		Points = points,
		Index = 1,
		Clock = 0,
		Overlay = overlay,
		Bars = 0,
		Eye = from.Position,
		Look = from.Position + from.LookVector * 15,
		Fov = fov,
		Frame = from,
		BestLeft = math.huge,
		StuckFor = 0,
		IsIn = false,
	}
end

-- A frame of the run with the body at `root`: the camera (and field of view) and whether they are in at the door.
function Escape.StepRun(run: TRun, root: BasePart, dt: number): (CFrame, number, boolean)
	run.Clock += dt
	local bars = ease(run.Clock / Tune.BARS_IN)
	if bars ~= run.Bars then
		run.Bars = bars
		run.Overlay.Set.Bars(bars)
	end
	Overlay.Step(run.Overlay, dt)

	local at = root.Position
	local door = run.Points[#run.Points]
	local left = flat(door - at).Magnitude
	if not run.IsIn then
		local target = run.Points[run.Index]
		local toward = flat(target - at)
		local isLast = run.Index == #run.Points
		if toward.Magnitude <= (if isLast then Tune.DOOR_REACH else Tune.POINT_REACH) then
			run.Index += 1
			if run.Index > #run.Points then run.IsIn = true end
		elseif toward.Magnitude > 1e-3 then
			local way = toward.Unit
			Steer.Run(way, Tune.RUN_PACE)
			-- Turned onto its way as CameraController turns a body an ability runs (it does not while a scene has the
			-- camera, and a locked mouse leaves the Humanoid not turning it).
			local facing = root.CFrame.LookVector
			local current = math.atan2(-facing.X, -facing.Z)
			local delta = (math.atan2(-way.X, -way.Z) - current + math.pi) % (2 * math.pi) - math.pi
			local yaw = current + delta * (1 - math.exp(-Tune.TURN_RATE * dt))
			root.CFrame = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
		end
		if left < run.BestLeft - 0.3 then
			run.BestLeft, run.StuckFor = left, 0
		else
			run.StuckFor += dt
		end
		if run.StuckFor >= Tune.STUCK or run.Clock >= Tune.RUN_MOST then run.IsIn = true end
		if run.IsIn then Steer.Run(nil) end
	end

	-- Chasing the body, swung onto the scene's first shot as it nears the door.
	local way = flat(door - at)
	way = if way.Magnitude > 1e-3 then way.Unit else -run.Pod.LookVector
	local side = way:Cross(UP)
	local chaseEye = at - way * Tune.CHASE_BACK + UP * Tune.CHASE_UP + side * Tune.CHASE_SIDE
	local chaseLook = at + way * Tune.CHASE_AHEAD + UP
	local doorEye, doorLook, doorFov = doorShot(run.Pod, 0)
	local near = if run.IsIn then 1 else ease(1 - left / Tune.NEAR)
	local k = 1 - math.exp(-dt * Tune.CHASE_RATE)
	run.Eye += (chaseEye:Lerp(doorEye, near) - run.Eye) * k
	run.Look += (chaseLook:Lerp(doorLook, near) - run.Look) * k
	run.Fov += (Tune.CHASE_FOV + (doorFov - Tune.CHASE_FOV) * near - run.Fov) * k
	run.Frame = CFrame.lookAt(run.Eye, run.Look)
	Workspace.CurrentCamera.Focus = CFrame.new(at)

	return run.Frame, run.Fov, run.IsIn
end

-- The run let go of before its scene (a new run, the scene refused): the body given back to the keys, its letterbox
-- sliding away.
function Escape.EndRun(run: TRun)
	Steer.Run(nil)
	Overlay.Leave(run.Overlay)
end

-- ============================== The scene

-- GOOBER for the photo, made with the escape so its clips have loaded by then (Rig.Warm): StallController's own robot,
-- rig and thruster, handed to Photo as what it needs. The zombie's head Kane holds up in it is fetched now too (its
-- mesh is made from its asset, which yields).
local function newRobot(): Photo.TRobot
	local holder = Instance.new("Folder")
	holder.Name = "PhotoRobot"
	holder.Parent = Workspace
	local robot = Pieces.NewRobot(Tune.PHOTO_SET * CFrame.new(0, 0, -60), holder)
	local rig = robot.Rig
	if rig then Rig.Warm(rig) end
	trophyHead.Warm()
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
			Rig.Play(rig, clip, clock, if blend == 0 then nil else blend)
			-- A cut: nothing carried over from the pose before.
			if blend == 0 then rig.Blend:Cancel() end
		end,
		Step = function(clock: number)
			if rig then Rig.Step(rig, clock) end
		end,
		Thrust = function(power: number, dt: number)
			Pieces.ThrustRobot(robot, power, dt)
		end,
		Destroy = function()
			if rig then
				Rig.Destroy(rig)
			else
				robot.Model:Destroy()
			end
			holder:Destroy()
		end,
		Sheet = nil,
		Glow = nil,
	}
end

-- The escape for `character` (the player's own body, copied as the commander) from the pod at `args.Pod`.
function Escape.New(character: Model?, args: TArgs): TEscape
	local run = args.Run
	if run then Steer.Run(nil) end
	domeFx.Warm()
	local escape: TEscape = {
		Args = args,
		Clock = 0,
		Done = {},
		Overlay = if run then run.Overlay else Overlay.New(),
		Pod = dropPodShow.New(args.Pod, -math.huge, args.Name),
		Dome = args.Dome,
		Body = nil,
		Model = nil,
		Cabin = nil,
		CabinFrame = Fall.CABIN,
		Planet = nil,
		PlanetFrame = CFrame.identity,
		Character = character,
		Photo = nil,
		Robot = newRobot(),
		Print = nil,
		PrintFrame = CFrame.identity,
		Shard = nil,
		FaceLight = nil,
		EyeLight = nil,
		From = if run then run.Frame else nil,
		FromFov = if run then run.Fov else 50,
		Shake = 0,
		IsInside = false,
	}
	-- Out of the black onto the pod's door, or straight on from the run's camera.
	if not run then Overlay.Black(escape.Overlay, 0, 3) end
	local pod = escape.Pod
	if pod then
		dropPodShow.Stand(pod, 0)
		dropPodShow.Open(pod, -10)
	end
	local copy = if character then Commander.Copy(character) else nil
	local models = ReplicatedStorage:FindFirstChild("Models")
	local clips = if models then models:FindFirstChild("StationClips") else nil
	if copy then
		copy.Parent = Workspace
		local body = Commander.New(copy, if clips then Clips.From(clips) else nil)
		Commander.Place(body, PodCore.SeatRoot(args.Pod))
		Commander.Clip(body, "GetIn", 1, 0, 0.05)
		escape.Body, escape.Model = body, copy
	end
	return escape
end

-- The print the commander carries (the photo's paper; its words on the back, toward whoever looks at them while they look
-- at its picture), hidden until it is taken out.
local function newPrint(): Part
	local card = Instance.new("Part")
	card.Name = "Photo"
	card.Anchored, card.CanCollide, card.CanQuery, card.CanTouch = true, false, false, false
	card.Size = Tune.PRINT_SIZE
	card.Color = Tune.PRINT_PAPER
	card.Material = Enum.Material.SmoothPlastic
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 80
	gui.LightInfluence = 1
	local words = Instance.new("TextLabel")
	words.BackgroundTransparency = 1
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Position = UDim2.fromScale(0.5, 0.42)
	words.Size = UDim2.fromScale(0.8, 0.3)
	words.Rotation = -4
	words.Font = Enum.Font.PermanentMarker
	words.TextScaled = true
	words.TextColor3 = Tune.PRINT_INK
	words.Text = "BRAVO + GOOBER + ME"
	words.Parent = gui
	gui.Parent = card
	return card
end

-- The torso's frame now, from the last Transforms (a joint's write reaches its part a frame late).
local function torsoNow(body: Commander.TBody): CFrame
	local out = body.Last
	if not out then return body.Parts[1].CFrame end
	return body.Frame * body.C0[1] * out[1] * body.C1[1]:Inverse()
end

-- The photo's sounds: the timer's ticks (the round's countdown tick, climbing) and the shutter (the pod's unlatch).
local function photoCue(name: string, pitch: number?)
	if name == "Tick" then
		SoundsCore.PlayUINamed("UI", "CountdownTick", pitch)
	elseif name == "Shutter" then
		SoundsCore.PlayFlatNamed("Station.Events", "PodUnlatch")
	end
end

-- The photo staged with its cast: the commander's body copied again, Bravo's four (Reyes with his SCAR, the others'
-- guns left out), GOOBER, the zombie's head (none if its mesh has not come yet: Kane's fist is up empty, and the frame
-- step never waits on it), their faces (bravoFace: the ones their crystals hold, given back after), and the station's
-- drop bay it was taken in: a copy of the place's model of it (the intro's own went with the intro, and a jump to the
-- scene never had one) and the sky's pieces for its windows.
local function newPhoto(escape: TEscape): Photo.TPhoto
	local character = escape.Character
	local troopers: { Model } = {}
	if bravoSquad.IsReady() then
		for index = 1, 4 do
			local trooper = bravoSquad.New(index, Workspace, Tune.PHOTO_SET, true)
			if not trooper then break end
			if index ~= 1 then bravoSquad.Loose(trooper, nil) end
			table.insert(troopers, trooper.Model)
		end
	end
	local trophy: Model? = nil
	-- Runs on until its first wait: a head already fetched (Warm, at the escape's start) comes back at once.
	task.spawn(function()
		trophy = trophyHead.New()
	end)
	local arm = if character then character:FindFirstChild("Left Arm") else nil
	local robot = escape.Robot
	escape.Robot = nil
	local models = ReplicatedStorage:FindFirstChild("Models")
	local station = if models then models:FindFirstChild("Station") else nil
	return Photo.New(Tune.PHOTO_SET, {
		Station = if station then station:Clone() :: Model else nil,
		SkyPieces = if models then models:FindFirstChild("SkyPieces") else nil,
		Commander = if character then Commander.Copy(character) else nil,
		Troopers = troopers,
		Robot = robot,
		Trophy = trophy,
		Mood = bravoFace.SetMood,
		Still = bravoFace.SetStill,
		Faces = bravoFace.Step,
		Cue = photoCue,
		Skin = if arm and arm:IsA("BasePart") then arm.Color else Color3.fromRGB(234, 184, 146),
	})
end

-- The photo let go of, and Bravo's faces given back to their crystals (Field's: scared, held).
local function dropPhoto(escape: TEscape)
	local photo = escape.Photo
	if not photo then return end
	escape.Photo = nil
	Photo.Destroy(photo)
	for index = 1, 4 do
		bravoFace.SetStill(index, false)
		bravoFace.SetMood(index, "Scared")
		bravoFace.SetStill(index, true)
	end
end

-- ============================== Scene 12's acting in the pod (ACT)

-- `keys` at `t`: through every key, at each the slope between its neighbours (none at the ends), so nothing stops at a
-- key it passes through; a pause is two keys alike.
local function curve(keys: TKeys, t: number): any
	local count = #keys
	if t <= keys[1][1] then return keys[1][2] end
	if t >= keys[count][1] then return keys[count][2] end
	local i = 1
	while keys[i + 1][1] < t do
		i += 1
	end
	local t1, v1 = keys[i][1], keys[i][2]
	local t2, v2 = keys[i + 1][1], keys[i + 1][2]
	local still = v1 * 0
	local m1 = if i > 1 then (v2 - keys[i - 1][2]) / (t2 - keys[i - 1][1]) else still
	local m2 = if i + 2 <= count then (keys[i + 2][2] - v1) / (keys[i + 2][1] - t1) else still
	local h = t2 - t1
	local s = (t - t1) / h
	local s2, s3 = s * s, s * s * s
	return v1 * (2 * s3 - 3 * s2 + 1) + m1 * (h * (s3 - 2 * s2 + s)) + v2 * (-2 * s3 + 3 * s2) + m2 * (h * (s3 - s2))
end

-- The pod's float over the planet once it is round (none while it banks), on the cabin's frame.
local function floatAt(t: number): CFrame
	local on = ease(span(t, T.STEERED - 0.6, T.STEERED + 0.6))
	local wave = t * Tune.FLOAT_RATE
	return CFrame.new(0, on * Tune.FLOAT * math.sin(wave), 0)
		* CFrame.Angles(0, 0, on * Tune.FLOAT_ROLL * math.sin(wave * 0.71 + 1))
end

-- How far a held thing is left behind by the float (against its pull), in the torso's frame.
local function lateIn(t: number): Vector3
	local on = ease(span(t, T.STEERED - 0.6, T.STEERED + 0.6))
	local pull = -Tune.FLOAT * Tune.FLOAT_RATE * Tune.FLOAT_RATE * math.sin(t * Tune.FLOAT_RATE)
	return Vector3.new(0, -on * pull * Tune.FLOAT_LATE, 0)
end

-- The torso on the root at `t` over the seat's hips at `hip`: leant, turned and rolled about them, breathing.
local function torsoAt(hip: Vector3, t: number): CFrame
	local turn = curve(ACT.Torso, t) :: Vector3
	local breath = 0.8 * math.sin(t * 2 * math.pi / 1.6)
	return CFrame.new(hip)
		* CFrame.Angles(0, math.rad(turn.Y), 0)
		* CFrame.Angles(-math.rad(turn.X + breath), 0, math.rad(turn.Z))
		* CFrame.new(0, 1, 0)
end

-- The print in its pocket `out` of the way drawn (0 in, 1 out), on the torso: in the slot with the edge the fist
-- takes leading out of it, its picture to the chest.
local POCKET_FRAME = CFrame.new(Tune.POCKET)
	* CFrame.Angles(0, 0, Tune.SLOT_TURN)
	* CFrame.Angles(-Tune.SLOT_LEAN, 0, 0)
local ON_END = CFrame.fromMatrix(Vector3.zero, -Vector3.yAxis, -Vector3.xAxis)
local function pocketed(out: number): CFrame
	local long = Tune.PRINT_SIZE.X
	local top = -Tune.SLOT_DEEP + (long + 0.1) * out
	return POCKET_FRAME * CFrame.new(0, top - long / 2, 0) * ON_END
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

-- The print is carried by the fist (on the hand's end, its frame the arm's moved to the end: +Y back up the arm), as
-- the pocket had it when the fist closed on it (so it is drawn and put back along the slot as the hand goes), turning
-- in the fingers to HELD as it comes up: its picture back toward the eyes over the end of the fist, a thumb's worth of
-- its corner under it, beside the forearm and never in it.
local POCKET_HAND = pocketed(0) * Tune.PRINT_GRIP
local IN_HAND = (rightArm(POCKET_HAND, curve(ACT.Shoulder, T.POCKET)) * CFrame.new(0, -1, 0)):Inverse() * pocketed(0)
local HELD_IN_HAND = CFrame.Angles(0, math.pi, 0)
	* CFrame.fromMatrix(Tune.HELD_CORNER, Vector3.xAxis, Vector3.zAxis)
	* CFrame.new(Tune.PRINT_SIZE.X / 2, -Tune.PRINT_SIZE.Y / 2, 0)
local SLOT_WAY = POCKET_FRAME.UpVector * (Tune.PRINT_SIZE.X + 0.1) + Vector3.new(0, Tune.SLOT_RISE, 0)

-- The turn about the arm's length (radians) that stands the held print upright: its up as near the torso's as it can be.
local function upright(arm: CFrame): number
	local axis = arm.UpVector
	local up = (arm * CFrame.new(0, -1, 0) * HELD_IN_HAND).UpVector
	local from = up - axis * up:Dot(axis)
	local to = Vector3.yAxis - axis * axis.Y
	if from.Magnitude < 1e-3 or to.Magnitude < 1e-3 then return 0 end
	from, to = from.Unit, to.Unit
	return math.atan2(from:Cross(to):Dot(axis), from:Dot(to))
end

-- The right hand at `t` (the torso's frame), with `grip` where the seat's clip has it on its grip: off it to the
-- pocket, the print drawn along the slot, up before the face, held; down, slid back in, the hand pressed on it,
-- back to its grip. And how far the print has turned in the fingers (0 as the pocket had it, 1 held).
local function rightAt(t: number, grip: Vector3, toTorso: CFrame): (Vector3, number)
	local turn = math.clamp(curve(ACT.Turn, t), 0, 1)
	if t <= T.DRAW or t >= T.GRIP then return grip, 0 end
	local anchors = { Grip = grip, Pocket = POCKET_HAND, Out = POCKET_HAND + SLOT_WAY, Press = Tune.PRESS }
	local keys = table.create(#ACT.Right)
	for i, entry in ACT.Right do
		local at = entry[1] :: number
		local from, to = entry[2] :: string, entry[3] :: string?
		local point = if from == "Hold" then toTorso * (curve(ACT.Hold, at) :: Vector3) else anchors[from]
		if to then
			local toward = if to == "Hold" then toTorso * (curve(ACT.Hold, at) :: Vector3) else anchors[to]
			point = point:Lerp(toward, entry[4] :: number)
		end
		local bend = entry[5] :: Vector3?
		keys[i] = { at, if bend then point + bend else point }
	end
	return curve(keys, t), turn
end

-- The right arm at `t` and the print in its fist (nil while it is in the jacket), both on the torso.
local function holdingAt(t: number, grip: Vector3, late: Vector3, toTorso: CFrame): (CFrame, CFrame?)
	local hand, turn = rightAt(t, grip, toTorso)
	hand += late
	local arm = rightArm(hand, curve(ACT.Shoulder, t) :: Vector3)
	if t < T.POCKET or t >= T.IN then return arm, nil end
	-- Stood upright in the fingers (a turn about the arm's length) as it turns to be held.
	local stood = CFrame.Angles(0, upright(arm) * turn, 0)
	return arm, arm * CFrame.new(0, -1, 0) * stood * IN_HAND:Lerp(HELD_IN_HAND, turn)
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

	local left = toTorso * (curve(ACT.Left, t) :: Vector3)
	local putLeft = twisted(swung(Tune.SHOULDER_L, left, true), true, curve(ACT.LeftTwist, t))
	local leftArm = seatLeft:Lerp(putLeft, 1 - ease(span(t, T.DRAW + 0.2, T.POCKET + 0.1)))
	parts[4] = leftArm

	local late = lateIn(t)
	local grip = seatRight * Vector3.new(0, -1, 0)
	local putRight, held = holdingAt(t, grip, late, toTorso)
	escape.PrintFrame = held or CFrame.identity
	local off = ease(span(t, T.DRAW, T.DRAW + 0.15)) * (1 - ease(span(t, T.GRIP - 0.15, T.GRIP)))
	parts[3] = seatRight:Lerp(putRight, off)

	-- The eyes follow the print a beat late: where it was then, on the torso as it is now.
	local was = t - Tune.GAZE_LATE
	local wasTorso = torsoAt(hip, was)
	local _, seen = holdingAt(was, grip, lateIn(was), wasTorso:Inverse())
	local yaw, pitch = gaze(t, {
		Shard = (leftArm * Tune.SHARD_GRIP).Position,
		Pocket = Tune.POCKET_LOOK,
		Print = if seen then toTorso * wasTorso * seen.Position else Tune.POCKET_LOOK,
		Out = Tune.OUT_AT,
	})
	local extra = curve(ACT.Head, t) :: Vector3
	parts[2] = CFrame.new(0, 1, 0)
		* CFrame.Angles(0, yaw + math.rad(extra.Y), 0)
		* CFrame.Angles(pitch + math.rad(extra.X), 0, math.rad(extra.Z))
		* CFrame.new(0, 0.5, 0)
end

-- The shard in the commander's left hand (on the arm: it goes where the acting puts the fist), its light on them.
local function holdShard(escape: TEscape)
	local model = escape.Model
	local arm = if model then model:FindFirstChild("Left Arm") else nil
	if escape.Shard or not arm or not arm:IsA("BasePart") then return end
	local shard = greenShard.New(Tune.SHARD_SCALE)
	local part = shard.PrimaryPart :: BasePart
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = arm, part
	weld.C0 = Tune.SHARD_GRIP
	weld.Parent = part
	local light = Instance.new("PointLight")
	light.Color = TutorialCore.GREEN
	light.Range = Tune.SHARD_RANGE
	light.Brightness = Tune.SHARD_LIGHT
	light.Shadows = false
	light.Parent = part
	shard.Parent = model
	escape.Shard = shard
end

-- The print where the acting put it this frame (after the body's step, from the Transforms it wrote), shown only
-- while it is out of the jacket.
local function holdPhoto(escape: TEscape, body: Commander.TBody)
	local card = escape.Print
	if not card then return end
	local t = escape.Clock
	local isShown = t >= T.POCKET and t < T.IN
	if (card.Parent ~= nil) ~= isShown then card.Parent = if isShown then Workspace else nil end
	if isShown then card.CFrame = torsoNow(body) * escape.PrintFrame end
end

-- The cabin at `frame` with its rider and its light (the pod banking round over the planet).
local function placeCabin(escape: TEscape, frame: CFrame)
	if frame == escape.CabinFrame then return end
	escape.CabinFrame = frame
	if escape.Cabin then dropPodRig.Place(escape.Cabin, frame) end
	if escape.FaceLight then escape.FaceLight.CFrame = frame * Tune.FACE_LIGHT end
	if escape.Body then Commander.Place(escape.Body, PodCore.SeatRoot(frame)) end
end

-- Out of the world into the pod at the window: the cabin stood apart, lit as inside, the planet ahead and below.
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
	local holder = Instance.new("Part")
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = Fall.CABIN * Tune.FACE_LIGHT
	local face = Instance.new("PointLight")
	face.Color = Tune.FACE_COLOR
	face.Brightness = Tune.FACE_BRIGHTNESS
	face.Range = Tune.FACE_RANGE
	face.Shadows = false
	face.Parent = holder
	holder.Parent = Workspace
	escape.FaceLight = holder
	local cabin = dropPodRig.New()
	if cabin then
		dropPodRig.Place(cabin, Fall.CABIN)
		dropPodRig.Name(cabin, escape.Args.Name)
		dropPodRig.Legs(cabin, 0)
		dropPodRig.Visor(cabin, 1)
		dropPodRig.Ramp(cabin, 0)
		dropPodRig.Cabin(cabin, 1)
		dropPodRig.Lamp(cabin, 1)
		cabin.Model.Parent = Workspace
	end
	escape.Cabin = cabin
	escape.CabinFrame = Fall.CABIN
	local planetAt = Fall.CABIN * Tune.PLANET_OUT
	escape.PlanetFrame = CFrame.lookAt(planetAt.Position, Fall.CABIN.Position) * CFrame.Angles(-math.pi / 2, 0, 0)
	local planet = Planet.New(escape.PlanetFrame)
	if planet then
		Planet.Spread(planet, 1)
		planet.Model.Parent = Workspace
	end
	escape.Planet = planet
	local body = escape.Body
	if body then
		Commander.Place(body, PodCore.SeatRoot(Fall.CABIN))
		Commander.Clip(body, "PoseCommand", 0.55, 2, 0.05)
		body.LookPoint = nil
		Commander.Over(body, function(parts: { CFrame })
			act(escape, parts)
		end)
		holdShard(escape)
	end
	local card = newPrint()
	escape.Print = card
	escape.Photo = newPhoto(escape)
end

-- Back out of the cabin, onto the dig.
local function goOut(escape: TEscape)
	if not escape.IsInside then return end
	escape.IsInside = false
	Look.Off()
	if escape.Cabin then dropPodRig.Destroy(escape.Cabin) end
	escape.Cabin = nil
	if escape.FaceLight then escape.FaceLight:Destroy() end
	escape.FaceLight = nil
	if escape.Planet then Planet.Destroy(escape.Planet) end
	escape.Planet = nil
	if escape.Body then Commander.Over(escape.Body, nil) end
	if escape.Model then escape.Model.Parent = nil end
	dropPhoto(escape)
	if escape.Print then escape.Print:Destroy() end
	escape.Print = nil
end

-- The planet turned on by `seconds` of its going round, drawn for a camera at `eye` (Planet.Fit places it only when
-- its fit changes: at full size, it is placed here).
local function turnPlanet(escape: TEscape, seconds: number, eye: Vector3)
	local planet = escape.Planet
	if not planet then return end
	planet.Frame = escape.PlanetFrame * CFrame.fromAxisAngle(Tune.PLANET_AXIS, seconds * Tune.PLANET_TURN)
	local fit = planet.Fit
	Planet.Fit(planet, eye)
	if fit ~= 1 or planet.Fit ~= 1 then return end
	local frames = planet.Frames
	for index in planet.Parts do
		frames[index] = planet.Frame
	end
	Workspace:BulkMoveTo(planet.Parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- The T-Rex's skull as he lies in his heap (where the beam left him), and his two eyes.
local function rexOf(): (CFrame?, Vector3?, Vector3?)
	local heap = BossesCore.FindHeap()
	if not heap then return nil, nil, nil end
	local skull = Dig.SKULL
	local head = (heap.PrimaryPart :: BasePart).CFrame * skull.Head
	return head, head:PointToWorldSpace(skull.Eye), head:PointToWorldSpace(skull.Eye * Vector3.new(-1, 1, 1))
end

-- Scene 11: LIFT-OFF's camera (0 to T.CUT_SPACE).
local function outside(escape: TEscape, t: number): (Vector3, Vector3, number)
	local frame = escape.Args.Pod
	local pod = escape.Pod
	local podAt = if pod then pod.Frame.Position else frame.Position
	if t < T.DOME then
		-- Over the crowd at its door as they climb in and it shuts.
		return doorShot(frame, ease(t / T.DOME))
	end
	if t < T.LIFT then
		-- Its dome up: round and up over the crowd clawing at it, from where the door's shot ended.
		local u = ease(span(t, T.DOME, T.LIFT))
		local angle = 0.28 - u * 0.83
		local reach = 16.1 + u * 13.9
		local eye = frame * Vector3.new(math.sin(angle) * reach, 6.6 + u * 8.4, -math.cos(angle) * reach)
		return eye, frame.Position + UP * (4.5 - u * 1.5), 48 + u * 6
	end
	-- Low on the floor off its side, looking up as it bursts its dome and climbs on its fire; the cut is to it over the
	-- planet (a look down from high over the dig showed an empty sky: it is gone by then).
	local u = ease(span(t, T.BLAST, T.CUT_SPACE))
	local eye = frame * Vector3.new(-18, 1.8, -22)
	return eye, podAt + UP * (4 + u * 10), 62 + u * 6
end

-- Scene 12: THE PHOTO's shots in the pod (T.CUT_SPACE to T.INSERT and T.BACK to T.CUT_DIG), and the pod's frame, in
-- the cabin's frame (its window toward -Z, its floor at y = 0): first from outside and above as it banks round from
-- where the climb left it until the planet is in its window, the camera riding part of its turn so the planet swings
-- into the frame beyond it; then through its window from in front (the whole cabin and the commander sat in it) as the
-- photo comes out; back on them closer for GOOBER's line. No eye is inside the pod's shell: over the shoulder, the
-- head and the hull filled the frame. The shots on the photo are its own lens (photoShot).
local function inside(t: number): (Vector3, Vector3, number, CFrame, number)
	local cabin = Fall.CABIN
	if t < T.WINDOW then
		local steer = ease(span(t, T.CUT_SPACE, T.STEERED))
		local turn = CFrame.identity:Lerp(Tune.STEER_FROM, 1 - steer)
		local drift = math.sin(t * 0.9) * 0.012
		local pod = cabin * turn * CFrame.Angles(drift, 0, drift * 0.7) * floatAt(t)
		local view = cabin * CFrame.identity:Lerp(Tune.VIEW_FROM, 1 - steer)
		local u = ease(span(t, T.CUT_SPACE, T.WINDOW))
		local eye = view * Vector3.new(14 - u * 4, 12.5 - u * 2.5, 24 - u * 6)
		return eye, view * Vector3.new(-2, -4, -40), 58 - u * 4, pod, 0
	elseif t < T.BACK then
		local u = ease(span(t, T.WINDOW, T.INSERT - Tune.PUSH_FOR))
		local eye = cabin * Tune.WINDOW_FROM:Lerp(Tune.WINDOW_TO, u)
		local look = cabin * Tune.WINDOW_LOOK
		-- Closing on the print held up, rolled so its edge lies on the screen as the insert's does (PRINT_ROLL).
		local push = ease(span(t, T.INSERT - Tune.PUSH_FOR, T.INSERT))
		eye = eye:Lerp(cabin * Tune.PUSH_EYE, push)
		look = look:Lerp(cabin * Tune.PRINT_SEEN, push)
		return eye, look, 40 + (Tune.PUSH_FOV - 40) * push, cabin * floatAt(t), Tune.PUSH_ROLL * push
	end
	local u = ease(span(t, T.BACK, T.CUT_DIG))
	local eye = cabin * Tune.BACK_FROM:Lerp(Tune.BACK_TO, u)
	return eye, cabin * Tune.BACK_LOOK, 40 - u * 4, cabin * floatAt(t), 0
end

-- Scene 12 on the photo (T.INSERT to T.BACK): the print as the commander holds it, pushed into faster and faster until
-- its picture is the screen, the moment played on its lens, then pulled back out to the print. Its lens and field of
-- view, the print drawn round it (its paper let go of under the warm flash into it, back under the white one as it is
-- taken).
local function photoShot(escape: TEscape, t: number): (CFrame?, number)
	local photo = escape.Photo
	if not photo then return nil, 0 end
	local held = Tune.PRINT_SCALE + Tune.PRINT_DRIFT
	local scale, roll
	if t < T.PUSH then
		local u = span(t, T.INSERT, T.PUSH)
		scale = Tune.PRINT_SCALE + Tune.PRINT_DRIFT * ease(u)
		roll = Tune.PRINT_ROLL * (1 + 0.12 * math.sin(u * math.pi))
	elseif t < T.LIVE then
		local u = span(t, T.PUSH, T.LIVE)
		scale = held + (Photo.LIVE - held) * u * u * u
		roll = Tune.PRINT_ROLL * (1 - ease(u))
	elseif t < T.PULL then
		scale, roll = Photo.LIVE, 0
	else
		local u = ease(span(t, T.PULL, T.PULLED))
		scale = Photo.LIVE + (held - Photo.LIVE) * u
		roll = Tune.PRINT_ROLL * u
	end
	local isInto = t >= T.LIVE - 0.1 and t < T.FLASH + 0.04
	Photo.Print(photo, if isInto then nil else scale, roll)
	return Photo.Lens(photo, scale, roll)
end

-- The photo's grade at `t`: the print's warm fade, most of it let go of as the moment plays, back as it is taken.
local function gradeAt(t: number): number
	if t < T.PUSH then return 1 end
	if t < T.LIVE then return 1 - 0.6 * ease(span(t, T.PUSH, T.LIVE)) end
	if t < T.FLASH then return 0.4 end
	return 0.4 + 0.6 * ease(span(t, T.FLASH, T.FLASH + 0.6))
end

-- On the photo (the place's own sky under the photo's evening light, the planet put away) or back in the pod.
local function onPhoto(escape: TEscape, isOn: boolean)
	Look.Off()
	if isOn then
		Look.Shot("Photo")
		Look.Photo(1)
	else
		Look.On()
		Look.Shot("Window")
		if escape.Photo then Photo.Print(escape.Photo, nil) end
	end
	local planet = escape.Planet
	if planet then planet.Model.Parent = if isOn then nil else Workspace end
end

-- Scene 13: THE DIG, AFTER's camera (T.CUT_DIG to the end): low before his skull where he fell, off to its side,
-- slowly in on it as the flame in his eye lights. Nobody else (the user's, 2026-12-20: no Bravo here).
local function dig(escape: TEscape, t: number): (Vector3, Vector3, number)
	local skull, left, right = rexOf()
	if not skull or not left or not right then
		local pod = escape.Args.Pod.Position
		return pod + Vector3.new(20, 8, 20), pod, 50
	end
	local head = (left + right) / 2
	-- His snout's way (the skull's Z, as the dig reads it) and across it, flat.
	local face = Vector3.new(skull.ZVector.X, 0, skull.ZVector.Z)
	face = if face.Magnitude > 1e-3 then face.Unit else Vector3.zAxis
	local across = face:Cross(UP)
	local u = ease(span(t, T.CUT_DIG, T.BLACK))
	local from = head + face * (9 - u * 2.5) + across * (6 - u * 2) + UP * (2.4 - u * 0.8)
	local drift = Vector3.new(math.sin(t * 0.7) * 0.15, math.sin(t * 0.53 + 1) * 0.1, 0)
	return from + drift, head + UP * 0.3, 44 - u * 7
end

-- The flame in his eyes lit, and its soft green light over the remains.
local function lightEye(escape: TEscape)
	local _, left, right = rexOf()
	if not left or not right then return end
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.CFrame = CFrame.new((left + right) / 2 + UP)
	local light = Instance.new("PointLight")
	light.Color = TutorialCore.GREEN
	light.Range = Tune.EYE_RANGE
	light.Brightness = Tune.EYE_FLASH
	light.Shadows = false
	light.Parent = part
	part.Parent = Workspace
	escape.EyeLight = light
	trexFx.Glint(left, right)
	fossilHeap.Wake(Tune.WAKE)
	local litAt = escape.Clock
	trexFx.Glare(function(): (Vector3?, Vector3?, number)
		if escape.EyeLight ~= light or escape.Clock >= T.BLACK then return nil, nil, 0 end
		return left, right, Tune.GLARE * ease((escape.Clock - litAt) / Tune.GLARE_IN)
	end)
end

-- A frame of the escape; gives back the camera.
function Escape.Step(escape: TEscape, dt: number): (CFrame, number)
	escape.Clock += dt
	local t = escape.Clock
	local args = escape.Args
	local body = escape.Body
	local pod = escape.Pod
	-- Scene 11.
	if once(escape, "seat", podClips.CLIPS.GetIn.Seconds) and body then Commander.Clip(body, "Seat", 1, 0, 0.2) end
	if once(escape, "shut", T.SHUT) and pod then dropPodShow.Shut(pod, T.SHUT) end
	if once(escape, "dome", T.DOME) and not escape.Dome then
		-- No dome up since its landing (`tutorial scene` at the escape): shut in, it goes up round it (the upgrade
		-- pod's own), throwing off the crowd pressed on it.
		escape.Dome = domeFx.New({ Key = DOME_KEY, At = args.Pod.Position, Radius = TutorialCore.POD_DOME_RADIUS })
		escape.Shake = math.max(escape.Shake, 0.6)
		args.OnBeat("Dome")
	end
	if once(escape, "lift", T.LIFT) and pod then dropPodShow.Lift(pod, T.BLAST) end
	if once(escape, "blast", T.BLAST) then
		-- Its fire lights under it and bursts the dome: the crowd clawing at it thrown off.
		if escape.Dome then domeFx.Burst(escape.Dome) end
		escape.Dome = nil
		escape.Shake = 1.4
		args.OnBeat("Lift")
	end
	if pod then dropPodShow.Step(pod, t, dt) end
	-- The commander rides in it: the copy goes with the pod's frame until the cut inside.
	if body and pod and not escape.IsInside then Commander.Place(body, PodCore.SeatRoot(pod.Frame)) end
	if t >= T.BLAST and t < T.CUT_SPACE then escape.Shake = math.max(escape.Shake, 0.5) end

	-- Scene 12.
	if once(escape, "inside", T.CUT_SPACE) then
		goInside(escape)
		args.OnBeat("Clear")
	end
	local photo = escape.Photo
	if photo then
		if once(escape, "print", T.INSERT) then onPhoto(escape, true) end
		if once(escape, "into", T.LIVE - 0.2) then Overlay.Flash(escape.Overlay, 0.95, 2.2, Tune.INTO_FLASH) end
		if once(escape, "live", T.LIVE) then Photo.Live(photo) end
		if Photo.Step(photo, dt) then
			Overlay.Flash(escape.Overlay, 1, 1.3)
			photoCue("Shutter")
		end
		if t >= T.INSERT and t < T.BACK then Look.Photo(gradeAt(t)) end
		if once(escape, "back", T.BACK) then onPhoto(escape, false) end
	end
	if once(escape, "say", T.SAY) then
		args.Say(Translate.Mark("We'll come back for them, Commander. <font color='#59FFAA'>All of them.</font>"), 3.4)
	end
	-- Scene 13.
	if once(escape, "dig", T.CUT_DIG) then goOut(escape) end
	if once(escape, "eye", T.EYE) then
		lightEye(escape)
		args.OnBeat("Eye")
	end
	if once(escape, "beat", T.BEAT) then args.OnBeat("Beat") end
	local eyeLight = escape.EyeLight
	if eyeLight then eyeLight.Brightness = Tune.EYE_HELD + (eyeLight.Brightness - Tune.EYE_HELD) * math.exp(-dt * 3) end
	if once(escape, "black", T.BLACK) then Overlay.Black(escape.Overlay, 1, 1.6) end
	if once(escape, "results", T.RESULTS) then args.OnBeat("Results") end

	local eye, look, fov
	local roll = 0
	local lens: CFrame? = nil
	if t < T.CUT_SPACE then
		eye, look, fov = outside(escape, t)
	elseif t < T.CUT_DIG then
		local cabin
		eye, look, fov, cabin, roll = inside(t)
		placeCabin(escape, cabin)
		-- Its bells breathe as it turns, out once it is round.
		local cabinRig = escape.Cabin
		if cabinRig then
			local turning = span(t, T.CUT_SPACE, T.STEERED)
			dropPodRig.Thrust(cabinRig, Tune.STEER_THRUST * math.sin(math.pi * turning))
		end
		if t >= T.INSERT and t < T.BACK then
			local photoFov
			lens, photoFov = photoShot(escape, t)
			if lens then fov = photoFov end
		end
	else
		eye, look, fov = dig(escape, t)
	end
	if body and (t < T.CUT_DIG) then
		Commander.Step(body, dt)
		holdPhoto(escape, body)
	end
	upgradePodFx.Step(1)
	meteorFx.Step(1)
	domeFx.Step(1)
	if t >= T.CUT_DIG then trexFx.StepUnlessDriven(dt, os.clock()) end
	Overlay.Step(escape.Overlay, dt)
	escape.Shake = math.max(0, escape.Shake - dt * 1.2)
	local frame = lens or CFrame.lookAt(eye, look) * CFrame.Angles(0, 0, roll) * shake(t, escape.Shake)
	local from = escape.From
	if from and t < Tune.FROM_BLEND then
		local share = ease(t / Tune.FROM_BLEND)
		frame = from:Lerp(frame, share)
		fov = escape.FromFov + (fov - escape.FromFov) * share
	end
	if escape.Planet then turnPlanet(escape, t - T.CUT_SPACE, frame.Position) end
	Workspace.CurrentCamera.Focus = frame * CFrame.new(0, 0, -12)
	return frame, fov
end

function Escape.Destroy(escape: TEscape)
	goOut(escape)
	if escape.Pod then dropPodShow.Destroy(escape.Pod) end
	escape.Pod = nil
	if escape.Dome then domeFx.Drop(escape.Dome) end
	escape.Dome = nil
	if escape.Model then escape.Model:Destroy() end
	if escape.Robot then escape.Robot.Destroy() end
	escape.Robot = nil
	if escape.EyeLight then
		(escape.EyeLight.Parent :: Instance):Destroy()
		fossilHeap.Wake(nil)
	end
	escape.EyeLight = nil
	escape.Overlay.Destroy()
end

return Escape
