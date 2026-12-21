-- The squad's old photo (scene 12, PlanTutorial.md): the moment it was taken, staged out of sight in a copy of the
-- station's drop bay on a calm day years ago (the room as it was before anything was lost: every light up, their pods in
-- their racks), seen frozen as the print in the commander's hands (Print: the print's paper and the pod's dark drawn
-- round the lens), pushed into until it is the moment itself, played from GOOBER setting the timer to the flash (Live),
-- and frozen into the print again. The lens IS the camera that took it: the print is the set's last frame.
-- Every body's acting is keyed (ACTS: poses at times, a curve through them, each part on its own lateness, sprung by
-- Commander for the overlap and the settle) and walked on the house stride, never sprung from one still to the next.
-- A plain module: Escape makes one with the bodies it hands it (TCast) and steps it; the set runs on its own clock (M,
-- 0 to LENGTH), so its first frame is worked out at New by running the moment to its flash.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Commander = require(script.Parent.Commander)
local Room = require(script.Parent.Room)
local Space = require(script.Parent.Space)
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)

local Photo = {}

-- GOOBER's robot as the photo needs it (Escape's from StallController's Pieces and Rig; a film's from its local model):
-- its Heart placed, its clips played on the set's clock, its thruster's fire, and its screen to draw the face on.
export type TRobot = {
	Model: Model,
	Screen: SurfaceGui,
	Place: (frame: CFrame) -> (),
	-- A clip from `clock`, blended in (cut with a blend of 0: the moment's first frame).
	Play: (clip: string, clock: number, blend: number?) -> (),
	Step: (clock: number) -> (),
	Thrust: (power: number, dt: number) -> (),
	Destroy: () -> (),
	-- The face's sheets when they are not the uploaded ones (a film's local files).
	Sheet: string?,
	Glow: string?,
}

-- Who is in it: the commander's body (the player's avatar, copied), Bravo's four (1 Reyes to 4 Doc: R6 bodies in their
-- kit, Reyes's SCAR in his right hand, the others' guns left out), GOOBER, the zombie's head Kane holds up by its hair
-- (trophyHead's; nil leaves his fist empty), their faces (bravoFace's: a mood, held still, drawn), the sounds, the
-- commander's skin, and the set: a copy of the station nobody else holds (ReplicatedStorage.Models.Station, Room's) and
-- the sky's pieces out of its windows (Models.SkyPieces, Space's); with no station the set is bare.
export type TCast = {
	Station: Model?,
	SkyPieces: Instance?,
	Commander: Model?,
	Troopers: { Model },
	Robot: TRobot?,
	Trophy: Model?,
	Mood: (index: number, mood: string) -> (),
	Still: (index: number, isStill: boolean) -> (),
	Faces: () -> (),
	Cue: (name: string, pitch: number?) -> (),
	Skin: Color3,
}

local Tune = table.freeze({
	-- The run to the flash at New, a step this long.
	STEP = 1 / 60,
	-- The photo's picture's width over its height.
	ASPECT = 1.5,
	-- The print's paper round the picture (shares of the picture's height), its colours, and its ink.
	SIDE = 0.055,
	TOP = 0.055,
	BOTTOM = 0.19,
	PAPER = Color3.fromRGB(241, 233, 212),
	PAPER_EDGE = Color3.fromRGB(176, 160, 132),
	PICTURE_EDGE = Color3.fromRGB(92, 76, 62),
	INK = Color3.fromRGB(38, 52, 112),
	DARK = Color3.fromRGB(15, 12, 15),
	VIGNETTE = 0.14,
	-- The commander's thumb on its top right corner (shares of the picture's height).
	THUMB = Vector2.new(0.075, 0.13),
	-- GOOBER's screen in its own frame at its hover (the Idle's first frame, Assets/models/TraderRobot/anim/film): the
	-- screen's middle, its face turned up a little. The frame is aimed from the screen at the lens, from where its clip
	-- has the screen now while the moment plays (its head nods and looks about), from this in the run to the flash.
	SCREEN = CFrame.new(0, 12.48, -1.66) * CFrame.Angles(math.rad(2.6), 0, 0),
	-- Its flight: how far it banks into a turn for each radian a second of turn and stud a second of speed, and leans
	-- into its speed; its hover's bob; the thruster's power from its speed and climb.
	BANK = 0.055,
	-- Its middle in its own frame, which it banks and leans about in flight.
	MIDDLE = Vector3.new(0, 6, 0),
	BANK_MOST = 0.38,
	LEAN = 0.022,
	LEAN_MOST = 0.2,
	BOB = 0.11,
	THRUST_SPEED = 0.05,
	THRUST_CLIMB = 0.12,
	-- The zombie's head from Kane's fist (trophyHead's Grip, its middle HANG under it): a pendulum swung by the fist's
	-- moves (turns a second, damping, how much of the fist's push it takes, how far out it may swing in shares of
	-- HANG: sideways less, toward him is his arm), turning on its hair.
	HANG = 1.0,
	-- Where the fist closes on the hair, in the left arm's frame (the middle of the glove on its end), the fist's half
	-- size with its sleeve, and how far under the Grip the crown is: the Grip is let down under the fist however it is
	-- turned, so the crown hangs clear of the fist and the forearm over it.
	FIST = Vector3.new(0, -0.8, 0),
	FIST_HALF = Vector3.new(0.62, 0.6, 0.62),
	CROWN = 0.45,
	-- Held over the shoulder: the head's inner side (its half width with the swing's room, at points down it from the
	-- Grip) kept this far from the forearm's middle (its sleeve's half width and a margin).
	REST_WIDTH = 0.8,
	REST_POINTS = { 0.5, 1.1, 1.8 },
	REST_ARM = 0.7,
	SWING = 1.45,
	SWING_DAMP = 0.16,
	SWING_PUSH = 0.8,
	SWING_MOST = Vector2.new(0.07, 0.42),
	TWIST = 0.9,
	TWIST_DAMP = 0.2,
	-- The fingers of a V: their size, where they sit on the arm's end, and how far they part.
	FINGER = Vector3.new(0.24, 0.62, 0.24),
	FINGER_AT = 1.27,
	FINGER_SPREAD = 0.3,
	-- How a look moves from one thing to the next (seconds), and how far a head turns to one (radians, under
	-- Commander's own limits).
	LOOK_BLEND = 0.32,
	LOOK_YAW = 1.0,
	LOOK_PITCH = 0.6,
	-- The bodies' springs over their keys (radians a second, damping): late and a little past, never a snap.
	SPRING = 15,
	SPRING_DAMP = 0.72,
	-- A laugh's shoulders: shakes a second.
	LAUGH = 3.3,
	-- An arm swung out from the body slid off its shoulder as far as its pad needs (Bravo's arm kit: its inner face on
	-- the arm's, its top PAD_TOP over the arm's middle, the arm's half depth DEEP): its top inner edge kept out of the
	-- chest's middle (CORE either side of it) and out of the helmet (round about the head's up, HELMET across, from
	-- HELMET_LOW under the head's middle: the head as it looks, turned and tipped on its neck). Eased in over
	-- SLIDE_SOFT, never more than SLIDE_MOST.
	PAD_TOP = 1.175,
	DEEP = 0.625,
	CORE = 0.6,
	HELMET_LOW = -0.55,
	HELMET = 1.12,
	PAD_OUT = 0.7,
	SLIDE_SOFT = 0.08,
	SLIDE_MOST = 0.6,
})

Photo.LENGTH = 6
-- The picture's height on the screen's while the moment plays: the whole picture between the letterbox's bars (each a
-- tenth of the screen), so nothing it frames (GOOBER's screen, Kane's trophy) is under them.
Photo.LIVE = 0.8

-- The moment's beats (seconds of M): Doc's late shove, Mira's V, the timer's ticks closing in to the flash (GOOBER has
-- just set it with a snap of its fingers at the lens).
local BEATS = table.freeze({
	SHOVE = 2.84,
	V = 4.2,
	TICKS = { 0.42, 1.42, 2.42, 3.3, 4.05, 4.65, 5.1, 5.42, 5.66, 5.84 },
})

-- A pose in Commander's channels (torso place and turn, head, right arm, left arm, right leg, left leg).
local function pose(spec: { [string]: { number } }): { number }
	local out = table.create(21, 0)
	local channels = Commander.CHANNELS
	local function put(start: number, values: { number }?)
		if not values then return end
		for i, value in values do
			out[start + i - 1] = value
		end
	end
	put(channels.TORSO, spec.Torso)
	put(channels.HEAD, spec.Head)
	put(channels.ARM_R, spec.ArmR)
	put(channels.ARM_L, spec.ArmL)
	put(channels.LEG_R, spec.LegR)
	put(channels.LEG_L, spec.LegL)
	return table.freeze(out)
end

-- Everyone's poses (Commander's words: the torso slid x right, y up, z back and turned pitch back, yaw left, roll left;
-- an arm's x forward and up, z out from the body, the left's out negative). The set faces the lens, so a body's right
-- hand is on the picture's left. A standing body's legs keep one place through all its keys: only the torso, the head
-- and the arms act over them, so no sole slides.
local LEGS = table.freeze({
	Commander = { R = { -0.06, 0, 0.1 }, L = { 0.02, 0, -0.03 } },
	Reyes = { R = { -0.04, 0, 0.16 }, L = { 0.1, 0, -0.1 } },
	Kane = { R = { -0.06, 0, 0.16 }, L = { 0.04, 0, 0.03 } },
	Mira = { R = { -0.12, 0, 0.08 }, L = { 0.16, 0, -0.05 } },
	Doc = { R = { 0.02, 0, 0.1 }, L = { -0.02, 0, -0.1 } },
})
local function stood(name: string, spec: { [string]: { number } }): { number }
	local legs = LEGS[name]
	spec.LegR = spec.LegR or legs.R
	spec.LegL = spec.LegL or legs.L
	return pose(spec)
end

local POSES = table.freeze({
	-- The commander at ease (the results stage's At Ease idle's stand, Assets/animations/StageWalk/stage_clips.luau: the
	-- weight on the left leg, the right a little out and ahead, arms loose at the sides), the weight going slowly over
	-- and back, the chest turning with what they watch; then square on the stand the cheer starts from (CHEER).
	Easy = stood("Commander", {
		Torso = { -0.055, -0.03, 0.02, 0.012, 0.05, 0.035 },
		Head = { 0.02, 0, 0 },
		ArmR = { -0.02, 0, 0.09 },
		ArmL = { 0.03, 0, -0.07 },
	}),
	EasyOver = stood("Commander", {
		Torso = { -0.065, -0.04, 0.02, 0.0, -0.04, 0.045 },
		Head = { 0.03, 0, 0.02 },
		ArmR = { 0.01, 0, 0.1 },
		ArmL = { 0.0, 0, -0.08 },
	}),
	EasyTurn = stood("Commander", {
		Torso = { -0.05, -0.02, 0.02, 0.02, 0.12, 0.025 },
		Head = { 0.01, 0, -0.02 },
		ArmR = { -0.04, 0, 0.08 },
		ArmL = { 0.05, 0, -0.09 },
	}),
	Square = stood("Commander", {
		Torso = { -0.05, 0, 0.02, 0, 0, 0 },
		ArmR = { 0, 0, 0.06 },
		ArmL = { 0, 0, -0.06 },
	}),
	-- Reyes, the leader: his SCAR held up at his right shoulder, the free hand at his belt; thrown forward by Doc's
	-- shove, laughing it off, and the rifle up over his head in a cheer.
	Port = stood("Reyes", {
		Torso = { 0.03, 0, 0.02, 0.04, -0.12, 0.02 },
		Head = { 0.04, 0, 0 },
		ArmR = { 2.3, 0, 0.36 },
		ArmL = { 0.22, 0, -0.36 },
	}),
	PortEasy = stood("Reyes", {
		Torso = { -0.02, -0.02, 0.02, 0.02, -0.06, -0.025 },
		Head = { 0.02, 0, 0.04 },
		ArmR = { 2.22, 0, 0.4 },
		ArmL = { 0.3, 0, -0.42 },
	}),
	Lurch = stood("Reyes", {
		Torso = { -0.06, -0.08, -0.12, -0.3, 0.22, 0.14 },
		Head = { 0.18, 0.05, 0.1 },
		ArmR = { 1.9, 0, 0.62 },
		ArmL = { 1.0, 0, -0.05 },
	}),
	Laugh = stood("Reyes", {
		Torso = { 0, 0, 0.03, 0.12, 0.14, 0.03 },
		Head = { 0.24, 0.05, 0.06 },
		ArmR = { 2.15, 0, 0.44 },
		ArmL = { 0.5, 0, -0.08 },
	}),
	LaughDown = stood("Reyes", {
		Torso = { 0.02, -0.04, 0, -0.12, 0.08, -0.02 },
		Head = { -0.08, 0.02, 0.02 },
		ArmR = { 2.1, 0, 0.42 },
		ArmL = { 0.62, 0, -0.08 },
	}),
	Gather = stood("Reyes", {
		Torso = { 0, -0.07, 0, -0.1, -0.06, 0.05 },
		Head = { -0.06, 0, 0 },
		ArmR = { 1.85, 0, 0.36 },
		ArmL = { 0.15, 0, -0.02 },
	}),
	Cheer = stood("Reyes", {
		Torso = { 0.02, 0.03, 0.04, 0.13, -0.1, -0.07 },
		Head = { 0.22, 0, -0.06 },
		ArmR = { 3.0, 0, 0.3 },
		ArmL = { 0.35, 0, 0.04 },
	}),
	CheerHeld = stood("Reyes", {
		Torso = { 0.02, 0.02, 0.04, 0.1, -0.08, -0.05 },
		Head = { 0.18, 0, -0.04 },
		ArmR = { 2.92, 0, 0.27 },
		ArmL = { 0.32, 0, 0.04 },
	}),
	-- Kane, the heavy: the head carried out from his side by its hair as he comes, wound down and back, then held out by
	-- its hair at arm's length toward the lens and a little out, the arm just over level (an arm any higher has its own
	-- forearm where the head hangs, and the head tips onto its side against it), leaning away from it, shaken once to show it off, his other
	-- fist on his hip.
	Carry = stood("Kane", {
		Torso = { 0, 0, 0.02, 0, 0.08, -0.03 },
		Head = { 0, 0, 0 },
		ArmR = { 0.05, 0, 0.12 },
		ArmL = { 0.4, 0, -0.74 },
	}),
	Wind = stood("Kane", {
		Torso = { 0.03, -0.05, 0.02, -0.1, 0.14, 0.03 },
		Head = { -0.08, 0.06, 0 },
		ArmR = { 0.3, 0, 0.22 },
		ArmL = { -0.05, 0, -0.8 },
	}),
	Hoist = stood("Kane", {
		Torso = { -0.04, 0.03, 0.03, 0.1, -0.1, -0.08 },
		Head = { 0.14, 0, -0.06 },
		ArmR = { 0.55, 0, 0.5 },
		ArmL = { 2.2, 0, -0.22 },
	}),
	HoistHeld = stood("Kane", {
		Torso = { -0.05, 0.02, 0.03, 0.08, -0.16, -0.1 },
		Head = { 0.12, 0, -0.14 },
		ArmR = { -0.3, 0, 0.2 },
		ArmL = { 2.12, 0, -0.22 },
	}),
	Jolt = stood("Kane", {
		Torso = { 0.04, -0.04, -0.06, -0.2, 0.12, 0.06 },
		Head = { -0.02, 0.1, 0.06 },
		ArmR = { 0.5, 0, 0.6 },
		ArmL = { 2.1, 0, -0.26 },
	}),
	ShakeUp = stood("Kane", {
		Torso = { -0.03, 0.03, 0.03, 0.09, -0.09, -0.06 },
		Head = { 0.13, 0, -0.05 },
		ArmR = { -0.32, 0, 0.2 },
		ArmL = { 2.22, 0, -0.2 },
	}),
	ShakeDown = stood("Kane", {
		Torso = { -0.03, 0.01, 0.03, 0.07, -0.08, -0.05 },
		Head = { 0.1, 0, -0.05 },
		ArmR = { -0.32, 0, 0.2 },
		ArmL = { 2.02, 0, -0.24 },
	}),
	Proud = stood("Kane", {
		Torso = { -0.05, 0.03, 0.03, 0.12, -0.14, -0.11 },
		Head = { 0.16, 0, -0.16 },
		ArmR = { -0.34, 0, 0.22 },
		ArmL = { 2.12, 0, -0.22 },
	}),
	-- Mira waits with her hands behind her, leans away from the head Kane brings, then leans into the lens with a V.
	Wait = stood("Mira", {
		Torso = { 0.04, 0, 0, 0.02, 0.06, -0.03 },
		Head = { 0, 0, 0.05 },
		ArmR = { -0.5, 0, 0.06 },
		ArmL = { -0.5, 0, -0.05 },
	}),
	WaitOver = stood("Mira", {
		Torso = { -0.03, -0.01, 0, 0.01, -0.04, 0.03 },
		Head = { 0.02, 0, -0.04 },
		ArmR = { -0.47, 0, 0.05 },
		ArmL = { -0.53, 0, -0.02 },
	}),
	Away = stood("Mira", {
		Torso = { -0.06, 0, 0.04, 0.06, -0.2, -0.08 },
		Head = { 0.04, 0, -0.08 },
		ArmR = { -0.38, 0, 0.05 },
		ArmL = { -0.43, 0, -0.03 },
	}),
	Ready = stood("Mira", {
		Torso = { 0, 0.03, 0, 0.06, 0.02, 0 },
		Head = { 0.06, 0, 0 },
		ArmR = { 0.7, 0, 0.06 },
		ArmL = { -0.22, 0, -0.06 },
	}),
	Lean = stood("Mira", {
		Torso = { -0.03, -0.16, -0.1, -0.3, 0.1, -0.04 },
		Head = { 0.32, -0.04, -0.12 },
		ArmR = { 2.62, 0, 0.15 },
		ArmL = { 0.32, 0, -0.12 },
	}),
	LeanHeld = stood("Mira", {
		Torso = { -0.06, -0.15, -0.1, -0.28, 0.09, -0.05 },
		Head = { 0.3, -0.03, -0.15 },
		ArmR = { 2.58, 0, 0.16 },
		ArmL = { 0.34, 0, -0.1 },
	}),
	-- Doc, late: his right hand out on Reyes's back as he squeezes past, bent over his knees for breath, the laugh at
	-- Kane's head, down into a crouch and up into the air for the flash with a V.
	Hurry = stood("Doc", {
		ArmR = { 0.1, 0, 0.02 },
		ArmL = { 0.1, 0, -0.12 },
	}),
	Push = stood("Doc", {
		ArmR = { 0.26, 0, 0.22 },
		ArmL = { 0.1, 0, -0.12 },
	}),
	Breath = stood("Doc", {
		Torso = { 0, -0.07, -0.03, -0.24, 0, 0.02 },
		Head = { 0.12, 0, 0 },
		ArmR = { 0.42, 0, 0.12 },
		ArmL = { 0.4, 0, -0.1 },
	}),
	Laughing = stood("Doc", {
		Torso = { 0, 0, 0.02, 0.06, -0.2, 0.05 },
		Head = { 0.16, 0, 0.04 },
		ArmR = { 0.2, 0, 0.04 },
		ArmL = { 0.5, 0, -0.3 },
	}),
	Crouch = stood("Doc", {
		Torso = { 0, -0.34, -0.04, -0.3, 0, 0 },
		Head = { 0.2, 0, 0 },
		ArmR = { -0.55, 0, 0.12 },
		ArmL = { -0.6, 0, -0.26 },
	}),
	Launch = pose({
		Torso = { 0, 0.05, 0, 0.05, 0.05, 0.02 },
		Head = { 0.22, 0, 0 },
		ArmR = { 1.6, 0, 0.1 },
		ArmL = { 1.5, 0, -0.2 },
		LegR = { 0.1, 0, 0.1 },
		LegL = { -0.15, 0, -0.1 },
	}),
	Jump = pose({
		Torso = { 0, 0, 0, 0.12, 0.1, 0.05 },
		Head = { 0.26, 0, 0.05 },
		ArmR = { 2.85, 0, 0.15 },
		ArmL = { 2.7, 0, -0.3 },
		LegR = { 0.62, 0, 0.15 },
		LegL = { -0.72, 0, -0.1 },
	}),
})

-- The MVP's cheer on the results stage, Fist Pump (Assets/animations/StageWalk/stage_clips.luau's CHEERS.FistPump, played
-- in the lobby as avatarClips.CHEER), its keys copied channel for channel: that clip is baked from these same channels
-- and frames, so on Commander it is the same motion. Down into it, the right fist driven up overhead as the chest comes
-- up, pumped twice, the left arm thrown back and out, the head up after the fist; what it does not key holds the stand
-- (Square). It starts At seconds into the moment, so its second pump's top (1.24 s in) is the flash, played on a
-- stiffer spring than the rest (Spring, radians a second, damping 1) so its own curves and lateness are what is seen.
local CHANNEL = Commander.CHANNELS
local CHEER = table.freeze({
	At = Photo.LENGTH - 1.27,
	Spring = 36,
	Channels = table.freeze({
		{
			Channel = CHANNEL.TORSO + 1,
			Keys = {
				{ 0, 0 },
				{ 0.2, -0.17 },
				{ 0.46, 0.05 },
				{ 0.78, -0.01 },
				{ 1.05, 0.03 },
				{ 1.35, -0.01 },
				{ 1.9, 0.01 },
				{ 2.5, 0 },
			},
		},
		{
			Channel = CHANNEL.TORSO + 3,
			Keys = {
				{ 0, 0 },
				{ 0.22, -0.13 },
				{ 0.5, 0.13 },
				{ 0.85, 0.06 },
				{ 1.2, 0.09 },
				{ 1.7, 0.03 },
				{ 2.5, 0 },
			},
		},
		{
			Channel = CHANNEL.TORSO + 4,
			Keys = { { 0, 0 }, { 0.22, 0.16 }, { 0.52, -0.13 }, { 1.2, -0.07 }, { 2.0, -0.02 }, { 2.5, 0 } },
		},
		{
			Channel = CHANNEL.HEAD,
			Keys = { { 0, 0 }, { 0.26, -0.16 }, { 0.6, 0.3 }, { 0.95, 0.2 }, { 1.3, 0.26 }, { 2.0, 0.05 }, { 2.5, 0 } },
		},
		{ Channel = CHANNEL.HEAD + 1, Keys = { { 0, 0 }, { 0.3, -0.08 }, { 0.65, 0.1 }, { 1.6, 0.06 }, { 2.5, 0 } } },
		{
			Channel = CHANNEL.ARM_R,
			Keys = {
				{ 0, 0 },
				{ 0.22, -0.4 },
				{ 0.5, 2.85 },
				{ 0.72, 2.5 },
				{ 0.88, 2.95 },
				{ 1.08, 2.48 },
				{ 1.24, 2.95 },
				{ 1.62, 2.55 },
				{ 2.05, 0.45 },
				{ 2.32, -0.12 },
				{ 2.5, 0 },
			},
		},
		{
			Channel = CHANNEL.ARM_R + 2,
			Keys = { { 0, 0.06 }, { 0.22, 0.28 }, { 0.5, -0.06 }, { 1.62, -0.02 }, { 2.1, 0.12 }, { 2.5, 0.06 } },
		},
		{
			Channel = CHANNEL.ARM_L,
			Keys = { { 0, 0 }, { 0.26, 0.32 }, { 0.58, -0.38 }, { 1.3, -0.26 }, { 2.0, 0.08 }, { 2.5, 0 } },
		},
		{
			Channel = CHANNEL.ARM_L + 2,
			Keys = { { 0, -0.06 }, { 0.28, -0.12 }, { 0.6, -0.42 }, { 1.4, -0.34 }, { 2.1, -0.1 }, { 2.5, -0.06 } },
		},
	}),
})

-- A timed entry of a list ({ seconds, what... }).
local function timed(seconds: number, ...: any): { any }
	return { seconds, ... }
end

-- The staging (the set's frame: its +Z toward the lens, everyone facing it, its floor the drop bay's): the lens (where it
-- stands and looks) and its picture's height in degrees; the room (its pivot in the set's frame: turned so the lens
-- looks down the bay at the last pod and the window over it, the squad between the two pairs of racks) and the pods in
-- their racks (the far pair, Mira's and Kane's, and the last one: Room's space, tools/tutorial/station.luau's RACKS and
-- LAST, change both; the near pair are behind the lens); where each stands (two rows staggered so every head has its
-- own place in the picture), where Kane and Doc walk in from, and GOOBER: its screen's way (the body hung from it),
-- which way it faces (0 the way the lens looks, -pi at the lens), how much of its turn aims the screen at the lens, its
-- lean about that line (radians; under 0 its top toward the picture's left, which keeps its left arm, the one its clips
-- present with, the high one), its clips and its moods. GOOBER hovers behind them, its head over the middle and its face
-- at the lens from the timer's snap to the flash, lining itself up, and comes down with both arms flung up for the
-- flash. Its screen is about 12.5 studs over its thruster: a lens low enough to show the squad this big (their feet
-- just out of the picture) and all of GOOBER over them sees its face only from back here, never close to the lens.
local STAGE = table.freeze({
	Lens = Vector3.new(1.35, 3.8, 14.5),
	Look = Vector3.new(1.35, 6.25, -5),
	-- Where the far window's burning giant sits in the picture (-1 to 1 each way): behind GOOBER's chest, its rim out
	-- past its shoulders (where the room's own hangs it, it sat on Mira's helmet; the window over the heads is too
	-- small a gap to show it whole).
	Giant = Vector2.new(-0.08, 0.5),
	Fov = 44,
	Room = CFrame.new(0, -Room.FLOOR, 21.5) * CFrame.Angles(0, math.pi, 0),
	Pods = table.freeze({
		{ At = Vector3.new(-14, Room.FLOOR, 40), Name = "MIRA" },
		{ At = Vector3.new(14, Room.FLOOR, 40), Name = "KANE" },
		{ At = Room.LAST, Name = "BRAVO" },
	}),
	Spots = table.freeze({
		Commander = Vector3.new(-1.72, 0, 1.2),
		Mira = Vector3.new(3.2, 0, 1.2),
		Reyes = Vector3.new(-4.75, 0, -1.8),
		Doc = Vector3.new(0.45, 0, -1.8),
		Kane = Vector3.new(7.0, 0, -1.8),
	}),
	Kane = { From = Vector3.new(-6.8, 0, -5.8), Points = { Vector3.new(7.0, 0, -5.8) } },
	Doc = { From = Vector3.new(-14, 0, -5.8), Points = { Vector3.new(-1.2, 0, -5.7), Vector3.new(1.2, 0, -4.2) } },
	Robot = {
		Path = {
			timed(0, Vector3.new(-0.4, 14.2, -9.6)),
			timed(0.68, Vector3.new(-0.4, 14.25, -9.6)),
			timed(1.6, Vector3.new(1.0, 14.6, -9.1)),
			timed(2.6, Vector3.new(-0.9, 14.3, -9.6)),
			timed(3.4, Vector3.new(-0.2, 14.0, -9.3)),
			timed(5.4, Vector3.new(-0.2, 14.05, -9.3)),
			timed(5.8, Vector3.new(-0.2, 12.5, -9.3)),
			timed(6, Vector3.new(-0.2, 12.45, -9.3)),
		},
		Yaw = { { 0, -math.pi }, { 6, -math.pi } },
		-- Its screen aimed at the lens the whole moment.
		Aim = { { 0, 1 }, { 6, 1 } },
		-- Its lean about the line to the lens as it lines itself up, never far (its hands would swing into the pods).
		Roll = { { 0, 0 }, { 0.68, 0 }, { 1.6, 0.06 }, { 2.6, -0.05 }, { 3.4, 0 }, { 6, 0 } },
		-- The timer set with a snap of its fingers at the lens, and both arms flung up over them on the flash, as the
		-- commander's fist goes up (Wow's 0.6 s).
		Clips = { timed(0, "SnapLeft"), timed(1.6, "Idle"), timed(5.4, "Wow") },
		Moods = {
			timed(0.05, "Thinking"),
			timed(0.25, "Determined"),
			timed(0.42, "Wink"),
			timed(1.15, "Glad"),
			timed(2.85, "Surprised"),
			timed(3.25, "Glad"),
			timed(4.0, "Tender"),
			timed(4.6, "Glad"),
			timed(5.45, "Wow"),
			timed(5.78, "Wink"),
		},
	},
})
local SPOTS = STAGE.Spots
local ROBOT = STAGE.Robot

-- Each body's acting: its keys ({ seconds, pose }: the curve runs through them, a pose given twice is held, its second
-- key passed a little and come back to), how late each part comes after the torso (torso, head, right arm, left arm,
-- right leg, left leg: seconds), its moods ({ seconds, mood }), what it looks at ({ seconds, thing }), its walks, its
-- arms kept over a stride ({ seconds, right, left }), its laughs ({ seconds, how long, how big }) and its breath.
type TWalk = { At: number, Points: { Vector3 }, Speed: number }
type TAct = {
	Index: number?,
	From: Vector3,
	Keys: { { any } },
	Lag: { number },
	Moods: { { any } }?,
	Looks: { { any } },
	Walks: { TWalk }?,
	Keep: { { number } }?,
	Laughs: { { number } }?,
	Breath: { number },
	Style: string,
}
local ACTS: { [string]: TAct } = {
	Commander = {
		From = SPOTS.Commander,
		Keys = {
			timed(0, POSES.Easy),
			timed(1.4, POSES.EasyOver),
			timed(2.5, POSES.EasyTurn),
			timed(3.5, POSES.EasyOver),
			timed(4.25, POSES.Square),
			timed(CHEER.At - 0.12, POSES.Square),
		},
		Lag = { 0, 0.08, 0.05, 0.11, 0, 0 },
		Looks = {
			timed(0, "Goober"),
			timed(2.85, "Reyes"),
			timed(3.3, "Lens"),
			timed(3.75, "Trophy"),
			timed(4.4, "Lens"),
		},
		Breath = { 0.26, 0.8, 0.4 },
		Style = "Stalk",
	},
	Reyes = {
		Index = 1,
		From = SPOTS.Reyes,
		Keys = {
			timed(0, POSES.Port),
			timed(1.35, POSES.PortEasy),
			timed(2.78, POSES.PortEasy),
			timed(2.94, POSES.Lurch),
			timed(3.3, POSES.Laugh),
			timed(3.8, POSES.LaughDown),
			timed(4.3, POSES.Gather),
			timed(4.85, POSES.Cheer),
			timed(5.35, POSES.CheerHeld),
			timed(6, POSES.CheerHeld),
		},
		Lag = { 0, 0.07, 0.03, 0.1, 0, 0 },
		Moods = {
			timed(0, "Smirk"),
			timed(0.9, "Glad"),
			timed(2.84, "Surprised"),
			timed(3.2, "Laugh"),
			timed(4.25, "Determined"),
			timed(4.82, "Shout"),
		},
		Looks = {
			timed(0, "Goober"),
			timed(1.0, "Kane"),
			timed(2.0, "Lens"),
			timed(2.86, "Doc"),
			timed(3.6, "Lens"),
		},
		Laughs = { timed(3.2, 0.9, 0.05), timed(4.85, 1.15, 0.03) },
		Breath = { 0.3, 0.9, 1.3 },
		Style = "March",
	},
	Kane = {
		Index = 2,
		From = STAGE.Kane.From,
		Keys = {
			timed(0, POSES.Carry),
			timed(2.75, POSES.Carry),
			timed(2.95, POSES.Wind),
			timed(3.55, POSES.Hoist),
			timed(3.95, POSES.HoistHeld),
			timed(4.45, POSES.HoistHeld),
			timed(4.58, POSES.ShakeUp),
			timed(4.7, POSES.ShakeDown),
			timed(4.82, POSES.ShakeUp),
			timed(5.05, POSES.Proud),
			timed(6, POSES.Proud),
		},
		Lag = { 0, 0.09, 0.06, 0.03, 0, 0 },
		Moods = {
			timed(0, "Grin"),
			timed(3.3, "Laugh"),
			timed(4.2, "Grin"),
			timed(4.6, "Laugh"),
			timed(5.25, "Grin"),
		},
		Looks = {
			timed(0, "Ahead"),
			timed(2.3, "Lens"),
			timed(3.95, "Mira"),
			timed(4.3, "Lens"),
		},
		Walks = { { At = 0, Points = { STAGE.Kane.Points[1], SPOTS.Kane }, Speed = 7 } },
		Keep = { timed(0, 0, 1) },
		Laughs = { timed(3.35, 0.8, 0.045), timed(4.6, 0.6, 0.03) },
		Breath = { 0.24, 1.1, 2.2 },
		Style = "March",
	},
	Mira = {
		Index = 3,
		From = SPOTS.Mira,
		Keys = {
			timed(0, POSES.Wait),
			timed(1.2, POSES.WaitOver),
			timed(3.2, POSES.WaitOver),
			timed(3.45, POSES.Away),
			timed(3.85, POSES.Away),
			timed(3.95, POSES.Ready),
			timed(4.45, POSES.Lean),
			timed(5.1, POSES.LeanHeld),
			timed(6, POSES.LeanHeld),
		},
		Lag = { 0, 0.06, 0.08, 0.04, 0, 0 },
		Moods = {
			timed(0, "Neutral"),
			timed(0.4, "Surprised"),
			timed(1.0, "Glad"),
			timed(3.35, "Bored"),
			timed(4.0, "Glad"),
			timed(4.4, "Grin"),
		},
		Looks = {
			timed(0, "Goober"),
			timed(1.4, "Lens"),
			timed(2.85, "Reyes"),
			timed(3.3, "Trophy"),
			timed(4.0, "Lens"),
		},
		Laughs = { timed(4.45, 0.6, 0.025), timed(5.3, 0.7, 0.02) },
		Breath = { 0.32, 0.8, 3.1 },
		Style = "March",
	},
	Doc = {
		Index = 4,
		From = STAGE.Doc.From,
		Keys = {
			timed(0, POSES.Hurry),
			timed(2.6, POSES.Hurry),
			timed(2.74, POSES.Push),
			timed(2.9, POSES.Push),
			timed(3.06, POSES.Hurry),
			timed(3.85, POSES.Hurry),
			timed(4.15, POSES.Breath),
			timed(4.6, POSES.Laughing),
			timed(5.15, POSES.Laughing),
			timed(5.5, POSES.Crouch),
			timed(5.72, POSES.Launch),
			timed(5.95, POSES.Jump),
			timed(6, POSES.Jump),
		},
		Lag = { 0, 0.06, 0.03, 0.07, 0.02, 0.05 },
		Moods = {
			timed(0, "Effort"),
			timed(2.82, "Surprised"),
			timed(3.15, "Laugh"),
			timed(3.7, "Alarmed"),
			timed(4.6, "Laugh"),
			timed(5.4, "Determined"),
			timed(5.72, "Laugh"),
		},
		Looks = {
			timed(0, "Ahead"),
			timed(2.72, "Reyes"),
			timed(3.2, "Ahead"),
			timed(3.75, "Lens"),
			timed(4.4, "Trophy"),
			timed(5.2, "Lens"),
		},
		Walks = {
			{
				At = 1.4,
				Points = { STAGE.Doc.Points[1], STAGE.Doc.Points[2], SPOTS.Doc },
				Speed = 7.5,
			},
		},
		Keep = { timed(0, 0, 0), timed(2.6, 0, 0), timed(2.72, 1, 0), timed(2.96, 1, 0), timed(3.16, 0, 0) },
		Laughs = { timed(4.6, 0.75, 0.05) },
		Breath = { 0.55, 1.4, 0.7 },
		Style = "March",
	},
}
local NAMES = table.freeze({ "Reyes", "Kane", "Mira", "Doc" })
-- Doc's jump: off the floor, at its top on the flash, how high.
local JUMP = table.freeze({ From = 5.7, Top = 6.0, High = 1.3 })

-- The print's soft dark at each side of its picture (shares of the picture), each fading inward.
type TVignette = { Name: string, At: Vector2, Size: Vector2, Rotation: number }
local SIDE_SHARE = Tune.VIGNETTE / Tune.ASPECT
local VIGNETTES: { TVignette } = table.freeze({
	{ Name = "VignetteTop", At = Vector2.zero, Size = Vector2.new(1, Tune.VIGNETTE), Rotation = 90 },
	{
		Name = "VignetteBottom",
		At = Vector2.new(0, 1 - Tune.VIGNETTE),
		Size = Vector2.new(1, Tune.VIGNETTE),
		Rotation = -90,
	},
	{ Name = "VignetteLeft", At = Vector2.zero, Size = Vector2.new(SIDE_SHARE, 1), Rotation = 0 },
	{ Name = "VignetteRight", At = Vector2.new(1 - SIDE_SHARE, 0), Size = Vector2.new(SIDE_SHARE, 1), Rotation = 180 },
})
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
-- Commander's six channel groups: their first and last channels.
local GROUPS = table.freeze({ { 1, 6 }, { 7, 9 }, { 10, 12 }, { 13, 15 }, { 16, 18 }, { 19, 21 } })

-- The zombie's head on Kane's fist: its Grip (moved; the rest rides it), its swing (the head's middle off the line
-- under the fist, studs, in the world) and its turn on its hair, and the fist's last place and speed.
type TTrophy = {
	Model: Model,
	Grip: BasePart,
	Swing: Vector3,
	SwingSpeed: Vector3,
	Twist: number,
	TwistSpeed: number,
	-- How far it is swung out against a raised forearm (radians).
	Rest: number,
	FistWas: Vector3?,
	FistSpeed: Vector3,
}

export type TPhoto = {
	Set: CFrame,
	Folder: Folder,
	Cast: TCast,
	M: number,
	IsLive: boolean,
	IsQuiet: boolean,
	Done: { [string]: boolean },
	Bodies: { [string]: Commander.TBody },
	Targets: { [string]: { number } },
	Fingers: { [string]: { BasePart } },
	-- How high Doc is off the floor now.
	Lifted: number,
	Robot: TRobot?,
	-- GOOBER's Heart in the set's frame, and its screen's frame on its Heart as its clip has it.
	RobotFrame: CFrame,
	ScreenOn: CFrame,
	Face: GooberFace.TFace?,
	Trophy: TTrophy?,
	-- The station's room (Room's set), the space out of its windows, and the pods in its racks.
	Room: any,
	Space: Space.TSpace?,
	Pods: { dropPodRig.TRig },
	Gui: ScreenGui,
	Print: Frame,
	Drawn: { number },
}

local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

local function once(photo: TPhoto, name: string, at: number): boolean
	if photo.M < at or photo.Done[name] then return false end
	photo.Done[name] = true
	return true
end

local function frameOf(element: GuiObject, color: Color3, transparency: number?): GuiObject
	element.BackgroundColor3 = color
	element.BackgroundTransparency = transparency or 0
	element.BorderSizePixel = 0
	return element
end

-- The print's frame drawn over the lens: the paper round the picture (its edge, the picture's own edge, a soft dark at
-- the picture's sides, the words written on it), the commander's thumbs on it and the pod's dark beyond. Sized and
-- turned by Print; the picture's middle is the screen's, where the lens looks.
local function newPrint(skin: Color3): (ScreenGui, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = "StationPhoto"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	-- Under the scene's letterbox, flash and black (Overlay's, 50).
	gui.DisplayOrder = 49
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false

	local root = Instance.new("Frame")
	root.Name = "Picture"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.BackgroundTransparency = 1
	root.Parent = gui

	local function piece(name: string, color: Color3, z: number): Frame
		local made = frameOf(Instance.new("Frame"), color) :: Frame
		made.Name = name
		made.ZIndex = z
		made.Parent = root
		return made
	end
	-- The pod's dark round the paper, far past the screen on every side (the corners under the top and bottom ones).
	for _, name in { "DarkTop", "DarkBottom", "DarkLeft", "DarkRight" } do
		piece(name, Tune.DARK, 1)
	end
	for _, name in { "PaperTop", "PaperBottom", "PaperLeft", "PaperRight" } do
		piece(name, Tune.PAPER, 2)
	end
	local edge = Instance.new("Frame")
	edge.Name = "PaperEdge"
	edge.BackgroundTransparency = 1
	edge.ZIndex = 3
	local edgeStroke = Instance.new("UIStroke")
	edgeStroke.Color = Tune.PAPER_EDGE
	edgeStroke.Thickness = 2
	edgeStroke.Parent = edge
	edge.Parent = root
	local line = Instance.new("Frame")
	line.Name = "PictureEdge"
	line.BackgroundTransparency = 1
	line.Size = UDim2.fromScale(1, 1)
	line.ZIndex = 3
	local lineStroke = Instance.new("UIStroke")
	lineStroke.Color = Tune.PICTURE_EDGE
	lineStroke.Thickness = 1
	lineStroke.Parent = line
	line.Parent = root
	-- An old print's soft dark at its picture's sides.
	for _, spec in VIGNETTES do
		local shade = piece(spec.Name, Color3.fromRGB(60, 36, 20), 2)
		shade.Position = UDim2.fromScale(spec.At.X, spec.At.Y)
		shade.Size = UDim2.fromScale(spec.Size.X, spec.Size.Y)
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = spec.Rotation
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = shade
	end
	-- What is written on it (fixed words, translated by Roblox).
	local words = Instance.new("TextLabel")
	words.Name = "Words"
	words.BackgroundTransparency = 1
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Font = Enum.Font.PermanentMarker
	words.TextColor3 = Tune.INK
	words.TextScaled = true
	words.Rotation = -2
	words.Text = "BRAVO + GOOBER + ME"
	words.ZIndex = 4
	words.Parent = root
	-- One thumb: the commander holds it in the right hand (the left holds the green shard).
	local thumbPiece = piece("Thumb", skin, 5)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = thumbPiece
	-- Laid out once in shares of the picture (its width is ASPECT of its height), so Print only sizes and turns it.
	local side, top, bottom = Tune.SIDE / Tune.ASPECT, Tune.TOP, Tune.BOTTOM
	local thumb = Vector2.new(Tune.THUMB.X / Tune.ASPECT, Tune.THUMB.Y)
	local function put(name: string, anchor: Vector2, at: Vector2, size: Vector2)
		local laid = root:FindFirstChild(name) :: GuiObject
		laid.AnchorPoint = anchor
		laid.Position = UDim2.fromScale(at.X, at.Y)
		laid.Size = UDim2.fromScale(size.X, size.Y)
	end
	put("PaperTop", Vector2.zero, Vector2.new(-side, -top), Vector2.new(1 + side * 2, top))
	put("PaperBottom", Vector2.zero, Vector2.new(-side, 1), Vector2.new(1 + side * 2, bottom))
	put("PaperLeft", Vector2.zero, Vector2.new(-side, 0), Vector2.new(side, 1))
	put("PaperRight", Vector2.zero, Vector2.new(1, 0), Vector2.new(side, 1))
	put("PaperEdge", Vector2.zero, Vector2.new(-side, -top), Vector2.new(1 + side * 2, 1 + top + bottom))
	put("DarkTop", Vector2.new(0.5, 1), Vector2.new(0.5, -top), Vector2.new(12, 6))
	put("DarkBottom", Vector2.new(0.5, 0), Vector2.new(0.5, 1 + bottom), Vector2.new(12, 6))
	put("DarkLeft", Vector2.new(1, 0), Vector2.new(-side, -top), Vector2.new(6, 1 + top + bottom))
	put("DarkRight", Vector2.zero, Vector2.new(1 + side, -top), Vector2.new(6, 1 + top + bottom))
	put("Words", Vector2.new(0.5, 0.5), Vector2.new(0.5, 1 + bottom * 0.5), Vector2.new(0.7, bottom * 0.62))
	put("Thumb", Vector2.new(1, 0), Vector2.new(1 + side + thumb.X * 0.3, -top), thumb)
	-- Its height is the screen's share Print gives; its width follows.
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = Tune.ASPECT
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = root
	return gui, root
end

-- How far `need` asks an arm to slide, eased in from nothing (never a switch) and held under the most.
local function slideOf(need: number): number
	local soft = Tune.SLIDE_SOFT
	local eased = (need + math.sqrt(need * need + soft * soft)) / 2
	return math.min(eased, Tune.SLIDE_MOST)
end

-- Each arm of `body` (the six parts' frames on their Part0s, Commander.Over's) slid out along the shoulders as far as
-- its pad's top inner edge needs to stay out of the chest's middle and the helmet: an arm swung out turns that edge in
-- over the joint, as R6's shoulders do, and a head turned and tipped on its neck brings the helmet's rim down to it.
-- The look is laid on after this layer: it is the one Commander laid last frame.
local NECK = CFrame.new(0, 1, 0)
-- How fast what is under the chest's top or the helmet's rim stops counting (studs asked a stud under).
local FADE = 4
-- The pad's edges tested (the arm's space, x out from the body): its top outer edge, and lines across its inner face
-- from its top down past the joint.
local EDGES = table.freeze({
	Vector2.new(Tune.PAD_OUT, Tune.PAD_TOP),
	Vector2.new(-0.5, Tune.PAD_TOP),
	Vector2.new(-0.5, 0.84),
	Vector2.new(-0.5, 0.5),
	Vector2.new(-0.5, 0.17),
})
local function slideArms(body: Commander.TBody, parts: { CFrame })
	local head = NECK
		* CFrame.Angles(0, body.LookYaw, 0)
		* CFrame.Angles(body.LookPitch, 0, 0)
		* NECK:Inverse()
		* parts[2]
	for index = 3, 4 do
		local out = if index == 3 then 1 else -1
		local arm = parts[index]
		local need = -1
		for _, edgeAt in EDGES do
			-- An edge of the pad from its front to its back: both ends, and its nearest to the head's up through the
			-- middle (a turned arm's edge passes nearer the neck than either end).
			local x, y = edgeAt.X * out, edgeAt.Y
			local front = arm * Vector3.new(x, y, -Tune.DEEP)
			local back = arm * Vector3.new(x, y, Tune.DEEP)
			-- What is under the chest's top or the helmet's rim asks less the further under it is: never a switch.
			for _, edge in { front, back } do
				need = math.max(need, Tune.CORE - edge.X * out - FADE * math.max(-edge.Y, 0))
			end
			local a, b = head:PointToObjectSpace(front), head:PointToObjectSpace(back)
			local along = b - a
			local flat = along.X * along.X + along.Z * along.Z
			local share = if flat > 1e-6 then math.clamp(-(a.X * along.X + a.Z * along.Z) / flat, 0, 1) else 0
			local nearest = a + along * share
			local radial = math.sqrt(nearest.X * nearest.X + nearest.Z * nearest.Z)
			need = math.max(need, Tune.HELMET - radial - FADE * math.max(Tune.HELMET_LOW - nearest.Y, 0))
		end
		local slide = slideOf(need)
		if slide > 1e-3 then parts[index] = CFrame.new(out * slide, 0, 0) * arm end
	end
end

-- Trooper or commander model `model` made a body of Commander's at `frame`, on `start`.
local function newBody(model: Model, folder: Folder, frame: CFrame, start: { number }): Commander.TBody
	for _, item in model:GetDescendants() do
		if item:IsA("Animator") then item:Destroy() end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then humanoid.PlatformStand = true end
	model.Parent = folder
	local body = Commander.New(model, nil)
	Commander.Snap(body, start)
	Commander.Place(body, frame)
	body.Frequency, body.Damping = Tune.SPRING, Tune.SPRING_DAMP
	return body
end

-- A V of two fingers on the end of `arm` (a gloved hand: its own colour), hidden until it is put up.
local function newFingers(arm: BasePart?): { BasePart }
	if not arm then return {} end
	local fingers: { BasePart } = {}
	for _, side in { -1, 1 } do
		local finger = Instance.new("Part")
		finger.Name = "Finger"
		finger.Size = Tune.FINGER
		finger.Color = arm.Color
		finger.Material = Enum.Material.SmoothPlastic
		finger.CanCollide, finger.CanQuery, finger.CanTouch, finger.Massless = false, false, false, true
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = arm, finger
		weld.C0 = CFrame.new(side * 0.17, -Tune.FINGER_AT, 0) * CFrame.Angles(0, 0, side * Tune.FINGER_SPREAD)
		weld.Parent = finger
		table.insert(fingers, finger)
	end
	return fingers
end

-- The fingers on their hand, or put away with nil (written only when that changes).
local function showFingers(fingers: { BasePart }?, model: Model?)
	for _, finger in fingers or {} do
		if finger.Parent ~= model then finger.Parent = model end
	end
end

-- The zombie's head ready to hang from a fist: its Grip anchored and moved, everything else riding it on its welds.
local function newTrophy(model: Model, folder: Folder): TTrophy?
	local grip = model.PrimaryPart
	if not grip then return nil end
	grip.Anchored = true
	model.Parent = folder
	return {
		Model = model,
		Grip = grip,
		Swing = Vector3.zero,
		SwingSpeed = Vector3.zero,
		Twist = 0,
		TwistSpeed = 0,
		Rest = 0,
		FistWas = nil,
		FistSpeed = Vector3.zero,
	}
end

-- Part `index` (1 the torso to 6 the left leg) of `body` now, from its last Transforms: a joint's write reaches its
-- part a frame late, and the run to the flash steps many times in one frame.
function Photo.PartNow(body: Commander.TBody, index: number): CFrame
	local out = body.Last
	if not out then return body.Parts[index].CFrame end
	local c0s, c1s = body.C0, body.C1
	local torso = body.Frame * c0s[1] * out[1] * c1s[1]:Inverse()
	if index == 1 then return torso end
	local joint = if index == 2 then (body.HeadOut or out[2]) else out[index]
	return torso * c0s[index] * joint * c1s[index]:Inverse()
end

-- The keys' curve at `t` for channels `from` to `to`, into `out`: through every key at the speed its neighbours give
-- it, level before the first and after the last.
local function sample(keys: { { any } }, t: number, from: number, to: number, out: { number })
	local count = #keys
	if t <= keys[1][1] or count == 1 then
		table.move(keys[1][2], from, to, from, out)
		return
	end
	if t >= keys[count][1] then
		table.move(keys[count][2], from, to, from, out)
		return
	end
	local i = 1
	while keys[i + 1][1] < t do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local before, after = keys[math.max(i - 1, 1)], keys[math.min(i + 2, count)]
	local span = b[1] - a[1]
	local s = (t - a[1]) / span
	local s2, s3 = s * s, s * s * s
	local h00, h10, h01, h11 = 2 * s3 - 3 * s2 + 1, s3 - 2 * s2 + s, -2 * s3 + 3 * s2, s3 - s2
	local pa, pb, p0, p3 = a[2], b[2], before[2], after[2]
	local into = if i == 1 then 0 else span / (b[1] - before[1])
	local outOf = if i + 1 == count then 0 else span / (after[1] - a[1])
	for c = from, to do
		out[c] = h00 * pa[c] + h10 * (pb[c] - p0[c]) * into + h01 * pb[c] + h11 * (p3[c] - pa[c]) * outOf
	end
end

-- The same curve through points ({ seconds, Vector3 }) or numbers.
local function along(keys: { { any } }, t: number): any
	local count = #keys
	if t <= keys[1][1] then return keys[1][2] end
	if t >= keys[count][1] then return keys[count][2] end
	local i = 1
	while keys[i + 1][1] < t do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local before, after = keys[math.max(i - 1, 1)], keys[math.min(i + 2, count)]
	local span = b[1] - a[1]
	local s = (t - a[1]) / span
	local s2, s3 = s * s, s * s * s
	local into = if i == 1 then 0 else span / (b[1] - before[1])
	local outOf = if i + 1 == count then 0 else span / (after[1] - a[1])
	return a[2] * (2 * s3 - 3 * s2 + 1)
		+ (b[2] - before[2]) * into * (s3 - 2 * s2 + s)
		+ b[2] * (-2 * s3 + 3 * s2)
		+ (after[2] - a[2]) * outOf * (s3 - s2)
end

-- The last entry of `list` ({ seconds, ... }) due by `t`, and the one before it.
local function due(list: { { any } }, t: number): ({ any }?, { any }?)
	local now, was = nil, nil
	for _, entry in list do
		if entry[1] > t then break end
		was, now = now, entry
	end
	return now, was
end

-- Where `thing` is now for a body's eyes: the lens, GOOBER's screen, a body's head, the trophy, or where it walks.
local function pointOf(photo: TPhoto, thing: string, body: Commander.TBody): Vector3
	if thing == "Goober" then return photo.Set * (photo.RobotFrame * photo.ScreenOn).Position end
	if thing == "Trophy" then
		local trophy = photo.Trophy
		if trophy then return trophy.Grip.Position - photo.Set.UpVector * Tune.HANG end
		local kane = photo.Bodies.Kane
		if kane then return Photo.PartNow(kane, 4) * Vector3.new(0, -1, 0) end
	end
	if thing == "Ahead" then return body.Frame * Vector3.new(0, 1.5, -8) end
	local other = photo.Bodies[thing]
	if other then return Photo.PartNow(other, 2).Position end
	return photo.Set * STAGE.Lens
end

-- Which way `point` is from `body`'s eyes: its turn and its lift (radians), and how far.
local function bearing(body: Commander.TBody, point: Vector3): (number, number, number)
	local to = (body.Frame * CFrame.new(0, 1.5, 0)):PointToObjectSpace(point)
	return math.atan2(-to.X, -to.Z), math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z)), math.max(to.Magnitude, 1)
end

-- What `acting`'s body looks at by `t`: one thing to the next over LOOK_BLEND (the turn between their bearings, so it
-- never swings round through the back of the head), both followed as they move, and kept softly within how far a
-- head turns (Commander holds a look at its limit with a hard clamp: a look that ran into it would stop in a frame).
local function lookOf(photo: TPhoto, acting: TAct, body: Commander.TBody, t: number): Vector3
	local now, was = due(acting.Looks, t)
	if not now then return photo.Set * STAGE.Lens end
	local yaw, pitch, far = bearing(body, pointOf(photo, now[2], body))
	local share = if was then ease((t - now[1]) / Tune.LOOK_BLEND) else 1
	if was and share < 1 then
		local fromYaw, fromPitch, fromFar = bearing(body, pointOf(photo, was[2], body))
		yaw = fromYaw + (yaw - fromYaw) * share
		pitch = fromPitch + (pitch - fromPitch) * share
		far = fromFar + (far - fromFar) * share
	end
	yaw = Tune.LOOK_YAW * math.tanh(yaw / Tune.LOOK_YAW)
	pitch = Tune.LOOK_PITCH * math.tanh(pitch / Tune.LOOK_PITCH)
	return body.Frame
		* CFrame.new(0, 1.5, 0)
		* (CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * Vector3.new(0, 0, -far))
end

-- A laugh's shake at `t` for the torso's lean and the head: quick, rising in and dying away.
local function laughOf(acting: TAct, t: number): number
	local shake = 0
	for _, laugh in acting.Laughs or {} do
		local since = t - laugh[1]
		if since <= 0 or since >= laugh[2] then continue end
		shake += laugh[3] * math.sin(math.pi * since / laugh[2]) * math.sin(2 * math.pi * Tune.LAUGH * since)
	end
	return shake
end

-- How much of each arm `acting` keeps over its stride at `t`, eased from key to key.
local function keepOf(acting: TAct, t: number): (number, number)
	local now, was = nil, nil
	for _, entry in acting.Keep or {} do
		if entry[1] > t then
			now = entry
			break
		end
		was = entry
	end
	if not was then return 0, 0 end
	if not now then return was[2], was[3] end
	local share = ease((t - was[1]) / (now[1] - was[1]))
	return was[2] + (now[2] - was[2]) * share, was[3] + (now[3] - was[3]) * share
end

-- The zombie's head from Kane's left fist: its Grip under his fist, the head hung along the way it swings (a pendulum
-- pushed by the fist's moves), its face toward the lens and turning a little on its hair.
local function stepTrophy(photo: TPhoto, trophy: TTrophy, dt: number)
	local kane = photo.Bodies.Kane
	if not kane or dt <= 0 then return end
	local set = photo.Set
	local up = set.UpVector
	local arm = Photo.PartNow(kane, 4)
	local under = arm:VectorToObjectSpace(-up)
	local half = Tune.FIST_HALF
	local low = half.X * math.abs(under.X) + half.Y * math.abs(under.Y) + half.Z * math.abs(under.Z)
	local fist = arm * Tune.FIST - up * math.max(low - Tune.CROWN, 0)
	local was = trophy.FistWas
	local speed = if was then (fist - was) / dt else Vector3.zero
	local push = if was then (speed - trophy.FistSpeed) / dt else Vector3.zero
	trophy.FistWas, trophy.FistSpeed = fist, speed
	push -= up * up:Dot(push)
	-- The head's middle lags the fist as a pendulum's bob does: the fist's push is felt the other way.
	local omega = 2 * math.pi * Tune.SWING
	local swing, swingSpeed = trophy.Swing, trophy.SwingSpeed
	local accel = -swing * omega * omega - swingSpeed * 2 * Tune.SWING_DAMP * omega - push * Tune.SWING_PUSH
	swingSpeed += accel * dt
	swing += swingSpeed * dt
	-- Kept within its reach by a soft wall, never a switch.
	local here = set:VectorToObjectSpace(swing)
	local most = Tune.SWING_MOST * Tune.HANG
	here = Vector3.new(most.X * math.tanh(here.X / most.X), 0, most.Y * math.tanh(here.Z / most.Y))
	swing = set:VectorToWorldSpace(here)
	trophy.Swing, trophy.SwingSpeed = swing, swingSpeed
	local twistOmega = 2 * math.pi * Tune.TWIST
	trophy.TwistSpeed -= (trophy.Twist * twistOmega * twistOmega + trophy.TwistSpeed * 2 * Tune.TWIST_DAMP * twistOmega) * dt
	trophy.Twist += trophy.TwistSpeed * dt

	local hang = (swing - up * math.sqrt(math.max(Tune.HANG * Tune.HANG - swing:Dot(swing), 0.01))).Unit
	-- A fist held over its shoulder: the head rests out against the forearm, swung out round the Grip until its inner
	-- side clears the arm (tested in the arm's upright plane), never through it.
	local reach = -arm.UpVector
	local out = reach - up * up:Dot(reach)
	local rest = 0
	if up:Dot(reach) > 0 and out.Magnitude > 1e-3 then
		local o = out.Unit
		local ux, uy = reach:Dot(o), reach:Dot(up)
		local drop = up:Dot(arm * Tune.FIST - fist)
		for step = 0, 120 do
			rest = step * 0.01
			local hx, hy, ix, iy = math.sin(rest), -math.cos(rest), -math.cos(rest), -math.sin(rest)
			local isClear = true
			for _, depth in Tune.REST_POINTS do
				local rx = hx * depth + ix * Tune.REST_WIDTH
				local ry = hy * depth + iy * Tune.REST_WIDTH - drop
				local onArm = rx * ux + ry * uy
				if onArm < 0.3 and onArm > -2.2 and math.abs(rx * uy - ry * ux) < Tune.REST_ARM then
					isClear = false
					break
				end
			end
			if isClear then break end
		end
		hang = CFrame.fromAxisAngle(((-up):Cross(o)).Unit, trophy.Rest) * hang
	end
	-- Eased to, so a fist that lifts on swings the head out smoothly.
	trophy.Rest += (rest - trophy.Rest) * math.min(1, dt * 30)
	local axis = (-up):Cross(hang)
	local tilt = if axis.Magnitude > 1e-5
		then CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(-hang:Dot(up), -1, 1)))
		else CFrame.identity
	-- Its face the way the lens looks back (the set's +Z), turning on its hair about that.
	trophy.Grip.CFrame = CFrame.new(fist) * tilt * set.Rotation * CFrame.Angles(0, math.pi + trophy.Twist, 0)
end

-- GOOBER's frame at M (the set's frame): its screen along its way, the body hung from it facing as it flies, banked
-- into its turns and leant into its speed; turned about the screen (Aim of the way) until the screen looks straight
-- at the lens wherever its clip has the head, rolled about that line (Roll: its lean into the photo), bobbing on its
-- thrust; and its thrust's power.
local function robotFrame(m: number, screenOn: CFrame): (CFrame, number)
	local path, yaws = ROBOT.Path, ROBOT.Yaw
	local screen: Vector3 = along(path, m)
	local velocity = ((along(path, m + 0.02) :: Vector3) - (along(path, m - 0.02) :: Vector3)) / 0.04
	local yaw: number = along(yaws, m)
	local turnRate = ((along(yaws, m + 0.02) :: number) - (along(yaws, m - 0.02) :: number)) / 0.04
	local speed = (velocity * FLAT).Magnitude
	local facing = CFrame.Angles(0, yaw, 0)
	local ahead = -facing:VectorToObjectSpace(velocity).Z
	-- Soft limits, never a clamp: a turn coming off a hard limit jerks in a frame.
	local bank = Tune.BANK_MOST * math.tanh(turnRate * speed * Tune.BANK / Tune.BANK_MOST)
	local lean = Tune.LEAN_MOST * math.tanh(ahead * Tune.LEAN / Tune.LEAN_MOST)
	local flown = facing * CFrame.Angles(-lean, 0, bank)
	local aim = math.clamp(along(ROBOT.Aim, m) :: number, 0, 1)
	screen += UP * (Tune.BOB * math.sin(2 * math.pi * 0.5 * m) + 0.4 * Tune.BOB * math.sin(2 * math.pi * 1.27 * m + 1.3)) * (0.35 + 0.65 * aim)
	-- While it flies it banks and leans about its middle; aimed, it turns about its screen.
	local middle = screen - facing * screenOn.Position + facing * Tune.MIDDLE
	local heart = middle - flown * Tune.MIDDLE
	local turn = flown
	if aim > 0 then
		local to = (STAGE.Lens - screen).Unit
		local face = screenOn.LookVector
		-- The turn that brings the screen's face, wherever its head has it, onto the line to the lens, rolled about it.
		local aimed = CFrame.Angles(0, math.atan2(-to.X, -to.Z), 0)
			* CFrame.Angles(math.asin(math.clamp(to.Y, -1, 1)), 0, 0)
			* CFrame.Angles(0, 0, along(ROBOT.Roll, m) :: number)
			* CFrame.Angles(math.asin(math.clamp(face.Y, -1, 1)), 0, 0):Inverse()
			* CFrame.Angles(0, math.atan2(-face.X, -face.Z), 0):Inverse()
		turn = flown:Lerp(aimed, aim)
		heart = heart:Lerp(screen - aimed * screenOn.Position, aim)
	end
	local power = math.clamp(0.15 + speed * Tune.THRUST_SPEED + math.max(velocity.Y, 0) * Tune.THRUST_CLIMB, 0, 1)
	return CFrame.new(heart) * turn, power
end

-- Everyone on the moment's first frame: GOOBER beside the lens, the commander, Reyes and Mira in their places, Kane and
-- Doc out of the picture yet.
local function begin(photo: TPhoto)
	photo.M = 0
	table.clear(photo.Done)
	photo.Lifted = 0
	local set = photo.Set
	for name, body in photo.Bodies do
		local acting = ACTS[name]
		local start = acting.Keys[1][2]
		Commander.Snap(body, start)
		body.Frequency, body.Damping = Tune.SPRING, Tune.SPRING_DAMP
		local at = set * (acting.From + UP * 3)
		local walks = acting.Walks
		local way = if walks then (set * walks[1].Points[1] - set * acting.From) * FLAT else -set.LookVector
		Commander.Place(body, CFrame.lookAt(at, at + way.Unit))
		body.LookPoint = set * STAGE.Lens
		body.KeepR, body.KeepL = 0, 0
		body.Style = acting.Style
		local breath = acting.Breath
		Commander.Breathe(body, nil)
		Commander.Breathe(body, breath[1], breath[2], breath[3])
		photo.Targets[name] = table.clone(start)
	end
	for _, fingers in photo.Fingers do
		showFingers(fingers, nil)
	end
	local trophy = photo.Trophy
	if trophy then
		trophy.Swing, trophy.SwingSpeed = Vector3.zero, Vector3.zero
		trophy.Twist, trophy.TwistSpeed, trophy.Rest = 0.2, 0, 0
		trophy.FistWas, trophy.FistSpeed = nil, Vector3.zero
	end
	local cast = photo.Cast
	for _, acting in ACTS do
		local index = acting.Index
		if not index or not acting.Moods then continue end
		cast.Still(index, false)
		cast.Mood(index, acting.Moods[1][2])
	end
	photo.ScreenOn = Tune.SCREEN
	photo.RobotFrame = (robotFrame(0, photo.ScreenOn))
	local robot = photo.Robot
	if robot then
		robot.Place(set * photo.RobotFrame)
		robot.Play(ROBOT.Clips[1][2], 0, 0)
	end
	local face = photo.Face
	if face then
		-- Its screen is dark until powered on: it boots at the lens, unseen, before the timer is set.
		face.PowerOn()
		face.SetMood("Thinking")
	end
end

-- The beats that came due by M: walks, moods, GOOBER's clips and moods, the ticks.
local function beats(photo: TPhoto)
	local bodies, cast, face, robot = photo.Bodies, photo.Cast, photo.Face, photo.Robot
	local set = photo.Set
	for index, at in BEATS.TICKS do
		if once(photo, `tick{index}`, at) and not photo.IsQuiet then cast.Cue("Tick", 1 + (index - 1) * 0.035) end
	end
	for name, acting in ACTS do
		local body = bodies[name]
		if not body then continue end
		for k, walk in acting.Walks or {} do
			if not once(photo, `walk{name}{k}`, walk.At) then continue end
			local points = table.create(#walk.Points)
			for i, point in walk.Points do
				points[i] = set * (point + UP * 3)
			end
			Commander.Go(body, points, walk.Speed, -set.LookVector)
		end
		local index = acting.Index
		if not index then continue end
		for k, entry in acting.Moods or {} do
			if k > 1 and once(photo, `mood{name}{k}`, entry[1]) then cast.Mood(index, entry[2]) end
		end
	end
	for k, entry in ROBOT.Clips do
		if k > 1 and once(photo, `clip{k}`, entry[1]) and robot then robot.Play(entry[2], entry[1]) end
	end
	for k, entry in ROBOT.Moods do
		if once(photo, `face{k}`, entry[1]) and face then face.SetMood(entry[2]) end
	end
	if once(photo, "shove", BEATS.SHOVE) and bodies.Reyes then
		Commander.Kick(bodies.Reyes, Commander.CHANNELS.TORSO + 3, -2.2)
		Commander.Kick(bodies.Reyes, Commander.CHANNELS.TORSO + 4, 1.4)
	end
end

-- Doc's height off the floor at `m`: up on the flash's beat, at its top on the flash.
local function liftOf(m: number): number
	local since = m - JUMP.From
	if since <= 0 then return 0 end
	local share = math.min(since / (JUMP.Top - JUMP.From), 1)
	return JUMP.High * (2 * share - share * share)
end

-- A body's keyed pose at `m` into its target, its eyes, its kept arms and the laugh in its shoulders.
local function act(photo: TPhoto, name: string, body: Commander.TBody, m: number)
	local acting = ACTS[name]
	local target = photo.Targets[name]
	for group, range in GROUPS do
		sample(acting.Keys, m - acting.Lag[group], range[1], range[2], target)
	end
	-- The commander's cheer over the stand its keys end on (each channel's lateness is the clip's own).
	if name == "Commander" and m >= CHEER.At then
		for _, channel in CHEER.Channels do
			target[channel.Channel] = along(channel.Keys, m - CHEER.At)
		end
		body.Frequency, body.Damping = CHEER.Spring, 1
	end
	local laugh = laughOf(acting, m)
	if laugh ~= 0 then
		local channels = Commander.CHANNELS
		target[channels.TORSO + 3] += laugh
		target[channels.TORSO + 1] += laugh * 0.5
		target[channels.HEAD] += laugh * 1.3
	end
	body.Target = target
	body.LookPoint = lookOf(photo, acting, body, m)
	body.KeepR, body.KeepL = keepOf(acting, m)
end

-- The room's lines and screens and the worlds out of its windows `dt` on, seen from the lens. The room writes the
-- place's air itself (Room.Step): the photo's light is Look's, so that is put back.
local function stepSet(photo: TPhoto, dt: number)
	local room = photo.Room
	if room then
		local ambient, outdoor = Lighting.Ambient, Lighting.OutdoorAmbient
		Room.Step(room, photo.M, dt)
		Lighting.Ambient, Lighting.OutdoorAmbient = ambient, outdoor
	end
	if photo.Space then Space.Step(photo.Space, dt, photo.Set * STAGE.Lens) end
end

-- The moment `dt` on.
local function advance(photo: TPhoto, dt: number)
	photo.M = math.min(photo.M + dt, Photo.LENGTH)
	local m = photo.M
	local set = photo.Set
	local frame, power = robotFrame(m, photo.ScreenOn)
	photo.RobotFrame = frame
	beats(photo)
	for name, body in photo.Bodies do
		act(photo, name, body, m)
	end
	local doc = photo.Bodies.Doc
	if doc then
		local lift = liftOf(m)
		doc.Frame += set.UpVector * (lift - photo.Lifted)
		photo.Lifted = lift
		showFingers(photo.Fingers.Doc, if m >= JUMP.From - 0.12 then doc.Model else nil)
	end
	local mira = photo.Bodies.Mira
	if mira then showFingers(photo.Fingers.Mira, if m >= BEATS.V then mira.Model else nil) end
	for _, body in photo.Bodies do
		Commander.Step(body, dt)
	end
	local trophy = photo.Trophy
	if trophy then stepTrophy(photo, trophy, dt) end
	local robot = photo.Robot
	if robot then
		robot.Place(set * frame)
		robot.Step(m)
		if not photo.IsQuiet then
			robot.Thrust(power, dt)
			-- Where its clip has the screen now (a posed part is a frame late in the game: the next frame's aim).
			local screen = robot.Screen.Adornee
			if screen and screen:IsA("BasePart") then photo.ScreenOn = (set * frame):ToObjectSpace(screen.CFrame) end
		end
	end
	if photo.Face then photo.Face.Step(m) end
	if not photo.IsQuiet then stepSet(photo, dt) end
end

-- Held as it was at the flash: the faces too (GOOBER's caught on its stopped clock).
local function freeze(photo: TPhoto)
	photo.IsLive = false
	for index = 1, 4 do
		photo.Cast.Still(index, true)
	end
	photo.Cast.Faces()
end

-- The photo staged at `set` (far out of sight: its +Z toward the lens) with `cast`, run to its flash and held there.
function Photo.New(set: CFrame, cast: TCast): TPhoto
	local folder = Instance.new("Folder")
	folder.Name = "StationPhoto"
	-- The bay as it was: every light up and every line live (a room just made is the calm one), the racks' signs ready.
	local room, space = nil, nil
	local pods: { dropPodRig.TRig } = {}
	local station = cast.Station
	if station then
		local at = set * STAGE.Room
		room = Room.New(station, at)
		for _, sign in room.Signs do
			sign.Word.Text = "READY"
		end
		station.Parent = folder
		for _, spec in STAGE.Pods do
			local pod = dropPodRig.New()
			if not pod then continue end
			dropPodRig.Place(pod, at * CFrame.new(spec.At))
			dropPodRig.Name(pod, spec.Name)
			dropPodRig.Legs(pod, 0)
			dropPodRig.Visor(pod, 1)
			dropPodRig.Ramp(pod, 1)
			pod.Model.Parent = folder
			table.insert(pods, pod)
		end
		if cast.SkyPieces then
			space = Space.New(cast.SkyPieces, at)
			space.Folder.Parent = folder
			local lens = CFrame.lookAt(set * STAGE.Lens, set * STAGE.Look)
			local half = math.tan(math.rad(STAGE.Fov / 2))
			local giant = STAGE.Giant
			Space.Hang(
				space,
				"Giant",
				lens:VectorToWorldSpace(Vector3.new(giant.X * half * Tune.ASPECT, giant.Y * half, -1))
			)
		end
	end
	local gui, card = newPrint(cast.Skin)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local photo: TPhoto
	photo = {
		Set = set,
		Folder = folder,
		Cast = cast,
		M = 0,
		IsLive = false,
		IsQuiet = true,
		Done = {},
		Bodies = {},
		Targets = {},
		Fingers = {},
		Lifted = 0,
		Robot = cast.Robot,
		RobotFrame = CFrame.identity,
		ScreenOn = Tune.SCREEN,
		Face = nil,
		Trophy = nil,
		Room = room,
		Space = space,
		Pods = pods,
		Gui = gui,
		Print = card,
		Drawn = {},
	}
	local home = CFrame.new(set.Position)
	if cast.Commander then photo.Bodies.Commander = newBody(cast.Commander, folder, home, ACTS.Commander.Keys[1][2]) end
	for index, model in cast.Troopers do
		local name = NAMES[index]
		if name then photo.Bodies[name] = newBody(model, folder, home, ACTS[name].Keys[1][2]) end
	end
	-- Bravo's kit's pads (the commander is the player's own avatar).
	for _, name in NAMES do
		local body = photo.Bodies[name]
		if not body then continue end
		Commander.Over(body, function(parts: { CFrame })
			slideArms(body, parts)
		end)
	end
	photo.Fingers.Doc = newFingers(photo.Bodies.Doc and photo.Bodies.Doc.Parts[3])
	photo.Fingers.Mira = newFingers(photo.Bodies.Mira and photo.Bodies.Mira.Parts[3])
	if cast.Trophy then photo.Trophy = newTrophy(cast.Trophy, folder) end
	local robot = cast.Robot
	if robot then
		robot.Model.Parent = folder
		photo.Face = GooberFace.New(robot.Screen, {
			Clock = function(): number
				return photo.M
			end,
			Sheet = robot.Sheet,
			Glow = robot.Glow,
		})
	end
	folder.Parent = Workspace

	begin(photo)
	while photo.M < Photo.LENGTH - 1e-6 do
		advance(photo, Tune.STEP)
	end
	stepSet(photo, Tune.STEP)
	freeze(photo)
	photo.IsQuiet = false
	return photo
end

-- The moment from its first frame, played on by Step until its flash.
function Photo.Live(photo: TPhoto)
	photo.IsQuiet = false
	begin(photo)
	photo.IsLive = true
end

-- A frame of the moment while it plays; true on the frame it reaches its flash (and holds).
function Photo.Step(photo: TPhoto, dt: number): boolean
	if not photo.IsLive then return false end
	advance(photo, dt)
	photo.Cast.Faces()
	if photo.M < Photo.LENGTH then return false end
	freeze(photo)
	return true
end

-- The lens with the picture `scale` of the screen's height tall (1 the whole picture on the screen's height) and turned
-- `roll` radians as the print is: its frame and field of view.
function Photo.Lens(photo: TPhoto, scale: number, roll: number): (CFrame, number)
	local frame = CFrame.lookAt(photo.Set * STAGE.Lens, photo.Set * STAGE.Look) * CFrame.Angles(0, 0, roll)
	local fov = 2 * math.deg(math.atan(math.tan(math.rad(STAGE.Fov / 2)) / scale))
	return frame, fov
end

-- How big the picture must be on the screen for its paper to be past every edge of it.
function Photo.Covers(): number
	local size = Workspace.CurrentCamera.ViewportSize
	local wide = if size.Y > 0 then size.X / size.Y else 16 / 9
	return math.max(1.25, wide / Tune.ASPECT * (1 + 2 * Tune.SIDE) * 1.04, 1 + Tune.TOP + Tune.BOTTOM + 0.05)
end

-- The print drawn round the lens with its picture `scale` of the screen's height tall, turned `roll` radians (Lens's
-- two), or taken off with nil. Written only when a whole pixel of it changes.
function Photo.Print(photo: TPhoto, scale: number?, roll: number?)
	local gui = photo.Gui
	if not scale or scale >= Photo.Covers() then
		if gui.Enabled then gui.Enabled = false end
		return
	end
	local tall = math.round(scale * 500) / 500
	local degrees = math.round(math.deg(roll or 0) * 20) / 20
	local drawn = photo.Drawn
	if gui.Enabled and drawn[1] == tall and drawn[2] == degrees then return end
	drawn[1], drawn[2] = tall, degrees
	gui.Enabled = true
	local root = photo.Print
	-- Turned as the camera's roll turns its picture on the screen.
	root.Rotation = degrees
	root.Size = UDim2.fromScale(20, tall)
end

function Photo.Destroy(photo: TPhoto)
	photo.Gui:Destroy()
	if photo.Robot then photo.Robot.Destroy() end
	for _, pod in photo.Pods do
		dropPodRig.Destroy(pod)
	end
	if photo.Space then Space.Destroy(photo.Space) end
	photo.Folder:Destroy()
end

return Photo
