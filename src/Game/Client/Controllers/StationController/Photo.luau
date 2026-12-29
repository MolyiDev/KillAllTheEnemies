-- The squad's old photo (scene 12, PlanTutorial.md): the moment it was taken, staged out of sight in a copy of the
-- station's drop bay on a calm day years ago (the room as it was before anything was lost: every light up, their pods in
-- their racks), played from GOOBER setting the timer to the flash (Live). The lens IS the camera that took it: the print
-- in the commander's hand (Print) is the set's last frame, and the moment opens inside that print's paper (Paper).
-- Who the four are is Bravo.md's: read it before changing what one of them does.
-- Every body's acting is keyed (ACTS: poses at times, a curve through them, each part on its own lateness, sprung by
-- Commander for the overlap and the settle) and walked on the house stride, never sprung from one still to the next.
-- A plain module: Escape makes one with the bodies it hands it (TCast) and steps it; the set runs on its own clock (M,
-- 0 to LENGTH).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Commander = require(script.Parent.Commander)
local Curve = require(script.Parent.Curve)
local PhotoMask = require(script.Parent.PhotoMask)
local PhotoProps = require(script.Parent.PhotoProps)
local Room = require(script.Parent.Room)
local Space = require(script.Parent.Space)
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local Print = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SquadPrint)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local fingerHands = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fingerHands)
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local parentInTurns = require(script.Parent.Parent.Parent.Utils.parentInTurns)

local Photo = {}

local ease = Curve.Ease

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
	-- Its sounds stopped, at the flash.
	Hush: () -> (),
	Destroy: () -> (),
	-- The face's sheets when they are not the uploaded ones (a film's local files).
	Sheet: string?,
	Glow: string?,
}

-- Who is in it: the commander's body (the player's avatar, copied), Bravo's four (1 Reyes to 4 Doc: R6 bodies in their
-- kit, Reyes's SCAR in his right hand, the others' guns left out), GOOBER, the zombie mask Kane has on and then holds up by
-- its hair (zombieMask's; nil leaves his fist empty), Mira's phone and Doc's mug (squadProps', nil the same), their faces
-- (bravoFace's: a mood, held still, drawn), the sounds, and the set: a copy of the station nobody else holds
-- (ReplicatedStorage.Models.Station, Room's) and the sky's pieces out of its windows (Models.SkyPieces, Space's); with
-- no station the set is bare.
export type TCast = {
	Station: Model?,
	SkyPieces: Instance?,
	Commander: Model?,
	Troopers: { Model },
	Robot: TRobot?,
	Trophy: Model?,
	Phone: BasePart?,
	Mug: BasePart?,
	-- The faces taken onto the photo's own clock in their first moods, or given back (nil): the print and the moment
	-- show the same ones.
	Stage: (clock: (() -> number)?, moods: { string }?) -> (),
	Mood: (index: number, mood: string) -> (),
	Still: (index: number, isStill: boolean) -> (),
	Faces: () -> (),
}

local Tune = table.freeze({
	-- The commander run to the flash for the print (Figure): from here (seconds of the moment), a step this long, this
	-- many between two pauses.
	STILL_FROM = 5.7,
	STEP = 1 / 60,
	STEPS_A_PAUSE = 24,
	-- How many of the station's 1,700 instances are put away between two pauses (at once they took 8 ms on a desktop).
	CLEARED_A_PAUSE = 100,
	-- The pod's dark past the paper as the moment opens in it.
	DARK = Color3.fromRGB(15, 12, 15),
	-- GOOBER's screen in its own frame at its hover (the Idle's first frame, Assets/models/TraderRobot/anim/film): the
	-- screen's middle, its face turned up a little. The frame is aimed from the screen at the lens, from where its clip
	-- has the screen now while the moment plays (its head nods and looks about), from this in the run to the flash.
	SCREEN = CFrame.new(0, 12.48, -1.66) * CFrame.Angles(math.rad(2.6), 0, 0),
	-- Its hover's bob, and its thruster's power from its speed and climb.
	BOB = 0.11,
	THRUST_SPEED = 0.05,
	THRUST_CLIMB = 0.12,
	-- The mask from Kane's fist (zombieMask's Grip, its middle HANG under it): a pendulum swung by the fist's
	-- moves (turns a second, damping, how much of the fist's push it takes, how far out it may swing in shares of
	-- HANG: sideways less, toward him is his arm), turning on its hair.
	HANG = 1.0,
	-- Where the fist closes on the hair, in the right arm's frame (the middle of the glove on its end), the fist's half
	-- size with its sleeve, and how far under the Grip the crown is: the Grip is let down under the fist however it is
	-- turned, so the crown hangs clear of the fist and the forearm over it.
	FIST = Vector3.new(0, -1, -0.1),
	FIST_HALF = Vector3.new(0.62, 0.6, 0.62),
	CROWN = 0.45,
	-- Held over the shoulder: the mask's inner side (its half width with the swing's room, at points down it from the
	-- Grip) kept this far from the forearm's middle (its sleeve's half width and a margin).
	REST_WIDTH = 0.8,
	REST_POINTS = { 0.5, 1.1, 1.8 },
	REST_ARM = 0.7,
	SWING = 1.45,
	SWING_DAMP = 0.16,
	SWING_PUSH = 0.8,
	SWING_MOST = Vector2.new(0.07, 0.3),
	TWIST = 0.9,
	TWIST_DAMP = 0.2,
	-- The mask let down into his fist (`dropped`): how fast its swing dies away, that swing (radians a second), and how
	-- long until it only hangs (seconds).
	DROP_RATE = 7,
	DROP_TURN = 10.5,
	TAKEN = 1,
	-- The glove of the one hand with fingers, their tips out of it.
	GLOVE = Color3.fromRGB(28, 33, 56),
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
})

Photo.LENGTH = 7
-- When Kane's hand has the mask to pull it off (seconds of the moment): its sound's start.
Photo.MASK_OFF = PhotoMask.GRAB
-- How big the picture is as it comes alive, still inside its paper (a share of its size while it plays: the print's in
-- the commander's eyes then, Escape's EYES), and how long the paper takes to let go of it.
Photo.INTO = 0.9
Photo.OPEN = 0.95

-- The moment's beats (seconds of M): the commander's fist on Reyes's, Mira's swat at Kane, her arm
-- furthest back before she puts up her V (its hand goes on it there, out of sight behind the arm), the V. The timer
-- (GOOBER has just set it with a snap of its fingers) is one sound to the flash, Station.Photo.Timer. The phone's flight
-- is PhotoProps'.
local BEATS = table.freeze({
	BUMP = 0.62,
	SWAT = 4.22,
	WOUND = 5.2,
	V = 5.55,
})
local THROWN, CAUGHT = PhotoProps.THROWN, PhotoProps.CAUGHT
-- Where the four's eyes stop blinking and glancing about for the flash.
local EYES_UP = 6.2
-- Doc's jump: off the floor, at its top on the flash, how high.
local JUMP = table.freeze({ From = Photo.LENGTH - 0.3, Top = Photo.LENGTH, High = 1.3 })
-- Mira's start as she sees what is beside her phone: a jump clean off her feet, her legs flung out, back down into the
-- lunge after it. When, how long, how high, and how far each leg is thrown at its top (radians: ahead, out).
local START = table.freeze({ At = THROWN - 0.12, For = 0.42, High = 0.55, Ahead = 0.4, Out = 0.24 })
-- Reyes's step in to the commander as his arm goes round them: when, how long, how far (the set's frame), how high a foot
-- comes, and the share of it each foot takes (the near one, the left, first, the other brought after it). And Kane's back
-- from over Mira's shoulder to his own place as he roars.
type TStep = { At: number, For: number, By: Vector3, Lift: number, Foot: number }
local STEPS: { [string]: TStep } = table.freeze({
	Reyes = { At = 5.04, For = 0.52, By = Vector3.new(0.6, 0, -0.4), Lift = 0.2, Foot = 0.58 },
	Kane = { At = 2.88, For = 0.56, By = Vector3.new(1.9, 0, 1.1), Lift = 0.22, Foot = 0.6 },
})

local CHANNEL = Commander.CHANNELS
local pose = Commander.MakePose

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
	-- The commander: turned to Reyes for a fist bump (the right hand is put on the bump: HOLDS), rocked back by it, easy,
	-- an elbow into Reyes (look who is behind Mira), holding a laugh in, back on the heels as the phone goes over,
	-- laughing, pulled in against Reyes; then square on the stand the cheer starts from (CHEER).
	Bump = stood("Commander", {
		Torso = { -0.02, -0.03, -0.1, -0.06, -0.46, 0.02 },
		Head = { 0.02, 0, 0.03 },
		ArmR = { 1.6, 0, 0.2 },
		ArmL = { -0.12, 0, -0.14 },
	}),
	BumpOff = stood("Commander", {
		Torso = { -0.15, 0, 0.05, 0.06, -0.3, -0.02 },
		Head = { 0.08, 0, 0 },
		ArmR = { 0.95, 0, -0.3 },
		ArmL = { 0.08, 0, -0.16 },
	}),
	Easy = stood("Commander", {
		Torso = { -0.12, -0.03, 0.02, 0.012, 0.02, 0.035 },
		Head = { 0.02, 0, 0 },
		ArmR = { -0.02, 0, 0.09 },
		ArmL = { 0.03, 0, -0.07 },
	}),
	Nudge = stood("Commander", {
		Torso = { -0.02, -0.04, 0, -0.02, -0.14, -0.1 },
		Head = { 0, 0, 0.04 },
		ArmR = { 0.1, 0, 0.12 },
		ArmL = { 0.2, 0, -0.1 },
	}),
	HoldLaugh = stood("Commander", {
		Torso = { -0.08, -0.06, 0, -0.07, 0.15, 0.05 },
		Head = { -0.06, 0, 0.05 },
		ArmR = { 0.1, 0, 0.06 },
		ArmL = { 0.12, 0, -0.04 },
	}),
	LookUp = stood("Commander", {
		Torso = { -0.06, -0.06, 0.1, 0.14, -0.02, 0 },
		Head = { 0.1, 0, 0 },
		ArmR = { 0.15, 0, 0.02 },
		ArmL = { 0.42, 0, -0.4 },
	}),
	LookOver = stood("Commander", {
		Torso = { -0.06, -0.02, 0.06, 0.08, -0.34, -0.02 },
		Head = { 0.06, 0, 0 },
		ArmR = { 0.1, 0, 0.02 },
		ArmL = { 0.25, 0, -0.3 },
	}),
	LaughBend = stood("Commander", {
		Torso = { 0.02, -0.1, -0.04, -0.2, -0.12, -0.03 },
		Head = { 0.02, 0, 0 },
		ArmR = { 0.24, 0, 0.1 },
		ArmL = { 0.5, 0, 0.14 },
	}),
	LaughUp = stood("Commander", {
		Torso = { -0.04, 0, 0.05, 0.1, 0.02, 0.05 },
		Head = { 0.14, 0, 0.05 },
		ArmR = { 0.08, 0, 0.14 },
		ArmL = { 0.3, 0, -0.1 },
	}),
	Pulled = stood("Commander", {
		Torso = { 0.14, -0.06, -0.02, 0, -0.08, -0.12 },
		Head = { 0.06, 0, -0.06 },
		ArmR = { 0.1, 0, 0.02 },
		ArmL = { 0.2, 0, -0.3 },
	}),
	Square = stood("Commander", {
		Torso = { -0.05, 0, 0.02, 0, 0, 0 },
		ArmR = { 0, 0, 0.06 },
		ArmL = { 0, 0, -0.06 },
	}),
	-- Reyes, the leader, his SCAR up at his right shoulder through it all: the other fist to the commander's; round to
	-- the late one, that arm up and scooping him in; the hand up for the phone and the catch; the phone held up to
	-- whoever lost it; the arm round the commander, pulling them close (his hand is put there: HOLDS); and the rifle up.
	Fist = stood("Reyes", {
		Torso = { -0.02, -0.03, -0.12, -0.08, 0.44, -0.02 },
		Head = { 0.04, 0, -0.03 },
		ArmR = { 2.28, 0, 0.4 },
		ArmL = { 1.9, 0, 0.0 },
	}),
	FistOff = stood("Reyes", {
		Torso = { 0.15, 0, 0.05, 0.06, 0.2, 0.02 },
		Head = { 0.06, 0, 0 },
		ArmR = { 2.22, 0, 0.44 },
		ArmL = { 2.0, 0, 0.15 },
	}),
	CallUp = stood("Reyes", {
		Torso = { 0.18, 0.02, 0.05, 0.08, -0.3, -0.05 },
		Head = { 0.06, -0.1, 0 },
		ArmR = { 2.1, 0, 0.5 },
		ArmL = { 3, 0, -0.6 },
	}),
	CallIn = stood("Reyes", {
		Torso = { 0.2, -0.05, -0.05, -0.1, -0.1, 0.05 },
		Head = { -0.02, -0.06, 0 },
		ArmR = { 2.2, 0, 0.42 },
		ArmL = { 1.1, 0, 0.08 },
	}),
	CallAgain = stood("Reyes", {
		Torso = { 0.22, 0, 0.04, 0.05, -0.28, -0.04 },
		Head = { 0.04, -0.08, 0 },
		ArmR = { 2.12, 0, 0.47 },
		ArmL = { 2.92, 0, -0.65 },
	}),
	PortEasy = stood("Reyes", {
		Torso = { 0.12, -0.02, 0.02, 0.02, 0.06, 0.03 },
		Head = { 0.02, 0, 0.04 },
		ArmR = { 2.22, 0, 0.4 },
		ArmL = { 0.15, 0, 0.05 },
	}),
	HandUp = stood("Reyes", {
		Torso = { 0.12, -0.08, 0.06, 0.1, 0.12, -0.03 },
		Head = { 0.12, 0, 0 },
		ArmR = { 2.0, 0, 0.5 },
		ArmL = { 2.55, 0, 0.1 },
	}),
	Catch = stood("Reyes", {
		Torso = { 0.06, 0.05, 0.02, 0.06, 0.16, 0.05 },
		Head = { 0.1, 0, 0 },
		ArmR = { 1.95, 0, 0.52 },
		ArmL = { 2.72, 0, -0.18 },
	}),
	Caught = stood("Reyes", {
		Torso = { 0.12, -0.08, 0, -0.04, 0.1, 0 },
		Head = { 0.02, 0, 0 },
		ArmR = { 2.1, 0, 0.46 },
		ArmL = { 2.45, 0, -0.05 },
	}),
	Yours = stood("Reyes", {
		Torso = { 0.08, 0, 0.02, 0.02, 0.3, 0.03 },
		Head = { 0.04, 0, 0.1 },
		ArmR = { 2.18, 0, 0.42 },
		ArmL = { 2.6, 0, -0.08 },
	}),
	YoursHeld = stood("Reyes", {
		Torso = { 0.1, -0.03, 0.03, 0.06, 0.24, -0.02 },
		Head = { 0.06, 0, 0.04 },
		ArmR = { 2.14, 0, 0.45 },
		ArmL = { 2.72, 0, -0.1 },
	}),
	-- Up over the commander's shoulder on its way round them.
	Over = stood("Reyes", {
		Torso = { 0.02, 0, 0.03, 0.06, 0.12, 0.04 },
		Head = { 0.06, 0, 0.04 },
		ArmR = { 2.12, 0, 0.43 },
		ArmL = { 3.1, 0, -0.5 },
	}),
	Round = stood("Reyes", {
		Torso = { -0.14, 0, 0.04, 0.06, 0.06, 0.1 },
		Head = { 0.06, 0, 0.06 },
		ArmR = { 2.1, 0, 0.42 },
		ArmL = { 3.0, 0, -1.25 },
	}),
	Close = stood("Reyes", {
		Torso = { -0.2, -0.05, 0, -0.04, 0.02, 0.13 },
		Head = { -0.02, 0, 0.1 },
		ArmR = { 1.95, 0, 0.38 },
		ArmL = { 3.0, 0, -1.25 },
	}),
	Cheer = stood("Reyes", {
		Torso = { -0.12, 0.03, 0.04, 0.12, 0.02, 0.04 },
		Head = { 0.2, 0, 0.04 },
		ArmR = { 3.0, 0, 0.3 },
		ArmL = { 3.0, 0, -1.25 },
	}),
	CheerHeld = stood("Reyes", {
		Torso = { -0.13, 0.02, 0.04, 0.09, 0.02, 0.06 },
		Head = { 0.16, 0, 0.06 },
		ArmR = { 2.92, 0, 0.27 },
		ArmL = { 3.0, 0, -1.25 },
	}),
	-- Kane, the heavy, in his zombie mask: stooped and high-shouldered behind Mira, his hands out like claws, one side and
	-- then the other; reared up over her, his head cocked beside hers; down at her with a jolt, and off her as she jumps;
	-- a laugh with the whole chest, bent by it, swatted; then the mask pulled off, let down into his right fist and held up
	-- beside him.
	StalkR = stood("Kane", {
		Torso = { 0.1, -0.16, 0, -0.3, -0.12, -0.1 },
		Head = { 0.24, 0, 0.06 },
		ArmR = { 1.75, 0, 0.5 },
		ArmL = { 1.05, 0, -0.62 },
	}),
	StalkL = stood("Kane", {
		Torso = { -0.1, -0.2, 0, -0.32, 0.12, 0.1 },
		Head = { 0.26, 0, -0.06 },
		ArmR = { 1.05, 0, 0.62 },
		ArmL = { 1.75, 0, -0.5 },
	}),
	Loom = stood("Kane", {
		Torso = { 0.1, 0.06, -0.12, -0.12, -0.05, -0.1 },
		Head = { 0.02, 0, -0.04 },
		ArmR = { 2.95, 0, 0.8 },
		ArmL = { 2.95, 0, -0.85 },
	}),
	LoomTilt = stood("Kane", {
		Torso = { 0.16, 0.0, -0.22, -0.2, -0.05, -0.14 },
		Head = { 0.12, 0, -0.26 },
		ArmR = { 3.05, 0, 0.92 },
		ArmL = { 3.05, 0, -0.98 },
	}),
	Boo = stood("Kane", {
		Torso = { 0, 0.2, -0.12, -0.14, -0.05, -0.02 },
		Head = { 0.2, 0, 0.05 },
		ArmR = { 3.15, 0, 0.6 },
		ArmL = { 3.15, 0, -0.62 },
	}),
	-- Up and off her as her arms fly, both hands still high: what he has done, and the laugh starting.
	BooOff = stood("Kane", {
		Torso = { -0.3, 0.14, 0.02, 0.1, 0.05, 0.1 },
		Head = { 0.16, 0, 0.06 },
		ArmR = { 2.95, 0, 0.75 },
		ArmL = { 2.95, 0, -0.85 },
	}),
	MaskHand = stood("Kane", {
		Torso = { -0.08, -0.02, 0.04, 0.06, -0.28, 0.02 },
		Head = { 0.16, 0, -0.05 },
		ArmR = { 1.05, 0, 0.12 },
		ArmL = { 2.15, 0, -0.45 },
	}),
	MaskOff = stood("Kane", {
		Torso = { 0, 0.02, 0.1, 0.16, -0.16, 0 },
		Head = { 0.12, 0, 0 },
		ArmR = { 2.3, 0, 0.02 },
		ArmL = { 1.6, 0, -0.1 },
	}),
	Roar = stood("Kane", {
		Torso = { -0.12, 0.02, 0.1, 0.22, 0.14, 0.05 },
		Head = { 0.24, 0, 0.04 },
		ArmR = { 1.3, 0, 0 },
		ArmL = { 0.7, 0, -0.05 },
	}),
	Double = stood("Kane", {
		Torso = { -0.1, -0.12, -0.06, -0.14, 0.1, 0.02 },
		Head = { 0.0, 0, 0 },
		ArmR = { 1.4, 0, 0 },
		ArmL = { 0.75, 0, -0.05 },
	}),
	Swatted = stood("Kane", {
		Torso = { -0.35, 0, 0.06, 0.08, 0.3, 0.12 },
		Head = { 0.22, -0.05, 0 },
		ArmR = { 1.15, 0, 0 },
		ArmL = { 0.45, 0, -0.5 },
	}),
	Wind = stood("Kane", {
		Torso = { -0.14, -0.08, 0.02, -0.06, -0.12, -0.03 },
		Head = { -0.06, 0, 0 },
		ArmR = { 1.5, 0, -0.25 },
		ArmL = { 0.8, 0, -0.55 },
	}),
	Hoist = stood("Kane", {
		Torso = { 0.02, 0.05, 0.03, 0.06, 0, -0.02 },
		Head = { 0.14, 0, 0 },
		ArmR = { 1.7, 0, -0.25 },
		ArmL = { 0.1, 0, -0.12 },
	}),
	HoistHeld = stood("Kane", {
		Torso = { 0.06, 0.02, 0.03, 0.08, 0.08, -0.06 },
		Head = { 0.12, 0, -0.06 },
		ArmR = { 1.6, 0, -0.3 },
		ArmL = { -0.3, 0, -0.2 },
	}),
	Proud = stood("Kane", {
		Torso = { 0.08, 0.03, 0.03, 0.12, 0.06, -0.08 },
		Head = { 0.16, 0, -0.08 },
		ArmR = { 1.6, 0, -0.3 },
		ArmL = { -0.34, 0, -0.22 },
	}),
	-- Mira, lost in her phone as she is in her rifle on the dig (Commander's Inspect, InspectHigh and InspectTilt, the
	-- same chest and arms): caught by what has come up beside it, both arms flung up and the phone out of them as the
	-- rifle was by the blast, after it with a hand out too late; round on Kane with a swat; and into the lens with a V.
	Phone = stood("Mira", {
		Torso = { 0, -0.02, 0, -0.06, -0.12, 0.02 },
		Head = { 0.02, 0, 0 },
		ArmR = { 1.25, 0, -0.42 },
		ArmL = { 1.05, 0, 0.62 },
	}),
	PhoneHigh = stood("Mira", {
		Torso = { 0, -0.05, -0.08, -0.14, -0.2, 0 },
		Head = { -0.06, 0.1, 0.08 },
		ArmR = { 1.52, 0, -0.5 },
		ArmL = { 1.32, 0, 0.6 },
	}),
	PhoneTilt = stood("Mira", {
		Torso = { 0.06, 0, 0, -0.04, 0.14, -0.04 },
		Head = { 0.06, -0.12, -0.12 },
		ArmR = { 1.16, 0, -0.3 },
		ArmL = { 0.98, 0, 0.56 },
	}),
	Sees = stood("Mira", {
		Torso = { 0.03, 0.02, 0.05, 0.02, 0.05, -0.05 },
		Head = { 0.16, 0, -0.05 },
		ArmR = { 1.3, 0, -0.36 },
		ArmL = { 1.0, 0, 0.5 },
	}),
	Flung = stood("Mira", {
		Torso = { 0.12, 0.05, 0.14, 0.24, -0.06, -0.12 },
		Head = { 0.34, 0, 0 },
		ArmR = { 2.62, 0, 0.32 },
		ArmL = { 2.3, 0, -0.3 },
	}),
	-- MiraChase's line (Commander's, the dig's and her crystal's), the way the phone went: over to her right.
	Chase = stood("Mira", {
		Torso = { 0.02, -0.25, -0.18, -0.3, -0.2, -0.08 },
		Head = { 0.12, 0, -0.12 },
		ArmR = { 2.65, 0, 0.1 },
		ArmL = { -0.75, 0, 0.05 },
	}),
	Missed = stood("Mira", {
		Torso = { 0, -0.02, 0.05, 0.08, 0.1, 0.04 },
		Head = { 0.05, 0, 0 },
		ArmR = { 1.0, 0, 0.5 },
		ArmL = { 0.4, 0, -0.2 },
	}),
	-- Her arm back up for the slap.
	SwatBack = stood("Mira", {
		Torso = { 0, 0.02, 0.04, 0.06, 0.3, 0 },
		Head = { 0.04, 0, 0.02 },
		ArmR = { 0.3, 0, 0.1 },
		ArmL = { 3, 0, -0.7 },
	}),
	Swat = stood("Mira", {
		Torso = { -0.18, -0.04, -0.04, -0.06, 0.75, 0.1 },
		Head = { 0.04, 0, 0.06 },
		ArmR = { 0.15, 0, -0.05 },
		ArmL = { 1.3, 0, -0.75 },
	}),
	Giggle = stood("Mira", {
		Torso = { 0.04, -0.1, -0.05, -0.2, 0.2, -0.03 },
		Head = { 0.08, 0, -0.06 },
		ArmR = { 1.5, 0, -0.5 },
		ArmL = { 0.4, 0, 0.05 },
	}),
	Ready = stood("Mira", {
		Torso = { 0, 0.03, 0, 0.06, 0.02, 0 },
		Head = { 0.06, 0, 0 },
		ArmR = { -1.75, 0, 0.02 },
		ArmL = { 0.1, 0, -0.1 },
	}),
	Lean = stood("Mira", {
		Torso = { -0.03, -0.16, -0.1, -0.3, 0.1, -0.04 },
		Head = { 0.32, -0.04, -0.12 },
		ArmR = { 2.62, 0, 0.15 },
		ArmL = { 0.25, 0, 0 },
	}),
	LeanHeld = stood("Mira", {
		Torso = { -0.06, -0.15, -0.1, -0.28, 0.09, -0.05 },
		Head = { 0.3, -0.03, -0.15 },
		ArmR = { 2.58, 0, 0.16 },
		ArmL = { 0.27, 0, 0.02 },
	}),
	-- Doc, late, his mug in his right hand and never spilt: a sip on the way in, the free arm up ("coming!"); down under
	-- the phone with that arm over his head and the mug held in to him, as he ducks on the dig; a look out from under
	-- it; bent double laughing; down into a crouch and up into the air for the flash, the mug raised over them all.
	Sip = stood("Doc", {
		Head = { 0.12, 0, 0 },
		ArmR = { 1.9, 0, -0.45 },
		ArmL = { 0.1, 0, -0.12 },
	}),
	Hurry = stood("Doc", {
		Head = { 0.02, 0, 0 },
		ArmR = { 1.2, 0, 0.02 },
		ArmL = { 2.5, 0, -0.3 },
	}),
	Carry = stood("Doc", {
		Torso = { 0, -0.03, 0, -0.06, 0, 0 },
		ArmR = { 1.2, 0, 0.0 },
		ArmL = { 0.6, 0, -0.25 },
	}),
	-- The arm up to it across his chest.
	CoverUp = stood("Doc", {
		Torso = { 0.02, -0.2, 0.03, -0.2, 0.1, -0.08 },
		Head = { -0.2, 0.08, -0.1 },
		ArmR = { 1.1, 0, -0.3 },
		ArmL = { 1.9, 0, 0.3 },
	}),
	-- DocCover's line (Commander's, the dig's and his crystal's), not as far down: his boots stay where he stopped.
	Cover = stood("Doc", {
		Torso = { 0.02, -0.48, 0.05, -0.42, 0.15, -0.18 },
		Head = { -0.6, 0.15, -0.1 },
		ArmR = { 1.35, 0, -0.62 },
		ArmL = { 2.6, 0, 0.0 },
	}),
	Peek = stood("Doc", {
		Torso = { 0.02, -0.26, 0, -0.14, -0.1, 0.04 },
		Head = { 0.0, 0, -0.08 },
		ArmR = { 1.05, 0, -0.35 },
		ArmL = { 2.15, 0, 0.08 },
	}),
	Safe = stood("Doc", {
		Torso = { 0, 0, 0.03, 0.05, 0.05, 0.03 },
		Head = { -0.1, 0, 0 },
		ArmR = { 1.45, 0, -0.2 },
		ArmL = { 0.75, 0, 0.3 },
	}),
	Bent = stood("Doc", {
		Torso = { -0.03, -0.16, -0.06, -0.34, -0.14, 0.05 },
		Head = { 0.2, 0, 0.04 },
		ArmR = { 1.5, 0, 0.06 },
		ArmL = { 0.35, 0, 0.12 },
	}),
	Laughing = stood("Doc", {
		Torso = { 0, 0, 0.02, 0.08, 0.16, 0.05 },
		Head = { 0.18, 0, 0.04 },
		ArmR = { 1.4, 0, 0.04 },
		ArmL = { 0.2, 0, 0.02 },
	}),
	Toast = stood("Doc", {
		Torso = { 0.02, 0.02, 0.02, 0.05, -0.04, -0.03 },
		Head = { 0.12, 0, -0.05 },
		ArmR = { 2.1, 0, 0.1 },
		ArmL = { 0.3, 0, -0.15 },
	}),
	Crouch = stood("Doc", {
		Torso = { 0, -0.34, -0.04, -0.28, 0, 0 },
		Head = { 0.2, 0, 0 },
		ArmR = { 1.0, 0, 0.1 },
		ArmL = { -0.6, 0, -0.26 },
	}),
	Launch = pose({
		Torso = { 0, 0.05, 0, 0.05, 0.05, 0.02 },
		Head = { 0.22, 0, 0 },
		ArmR = { 2.0, 0, 0.12 },
		ArmL = { 1.8, 0, 0.15 },
		LegR = { 0.1, 0, 0.1 },
		LegL = { -0.15, 0, -0.1 },
	}),
	Jump = pose({
		Torso = { 0, 0, 0, 0.12, 0.1, 0.05 },
		Head = { 0.26, 0, 0.05 },
		ArmR = { 2.9, 0, 0.16 },
		ArmL = { 2.95, 0, -0.12 },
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

-- Kane's place, half a body behind Mira's shoulder: beside it, their arms went through each other this close.
local KANE_SPOT = Vector3.new(7.9, 0, -0.25)
-- The staging (the set's frame: its +Z toward the lens, everyone facing it, its floor the drop bay's): the lens
-- (where it stands and looks) and its picture's height in degrees; the room (its pivot in the set's frame: turned so
-- the lens looks down the bay at the last pod and the window over it, the squad between the two pairs of racks) and
-- the pods in their racks (the far pair, Mira's and Kane's, and the last one: Room's space,
-- tools/tutorial/station.luau's RACKS and LAST, change both; the near pair are behind the lens); where each stands
-- (four abreast and Doc behind the gap in the middle, so every face is whole in the picture, the commander's in a
-- wide hat too), where Kane and Doc walk in from, and GOOBER: its screen's way (the body hung from it, the screen
-- always on the lens), its lean about the line to the lens (radians), its clips and its moods. It hovers behind
-- them, its head over the middle, from the timer's snap to the flash, lining itself up, and comes down with both
-- arms up square for the flash. Its screen is about 12.5 studs over its thruster: a lens low enough to show the squad
-- this big (their feet just out of the picture) and all of GOOBER over them sees its face only from back here, never
-- close.
local STAGE = table.freeze({
	Lens = Vector3.new(1.5, 3.8, 14.5),
	Look = Vector3.new(1.5, 6.25, -5),
	-- Where the far window's burning giant sits in the picture (-1 to 1 each way): behind GOOBER's chest, its rim out
	-- past its shoulders (where the room's own hangs it, it sat on Mira's helmet; the window over the heads is too
	-- small a gap to show it whole).
	Giant = Vector2.new(-0.08, 0.5),
	Fov = 47,
	-- Where the commander's fist meets Reyes's: up between their heads, clear of both.
	Bump = Vector3.new(-3.95, 4, 1.15),
	Room = CFrame.new(0, -Room.FLOOR, 21.5) * CFrame.Angles(0, math.pi, 0),
	Pods = table.freeze({
		{ At = Vector3.new(-14, Room.FLOOR, 40), Name = "MIRA" },
		{ At = Vector3.new(14, Room.FLOOR, 40), Name = "KANE" },
		{ At = Room.LAST, Name = "BRAVO" },
	}),
	Spots = table.freeze({
		Commander = Vector3.new(-1.75, 0, 1.2),
		Mira = Vector3.new(3.5, 0, 1),
		Reyes = Vector3.new(-6.1, 0, 0),
		Doc = Vector3.new(0.55, 0, -2.15),
		Kane = KANE_SPOT,
	}),
	-- He comes up from behind her, the way she cannot see and the lens can, to just over her shoulder: a step (STEPS) short
	-- of his place.
	Kane = {
		From = Vector3.new(10.2, 0, -7.4),
		Points = { Vector3.new(8.3, 0, -4.4), KANE_SPOT - STEPS.Kane.By },
	},
	Doc = { From = Vector3.new(-13, 0, -4.4), Points = { Vector3.new(-3.4, 0, -4.6), Vector3.new(0, 0, -3.6) } },
	Robot = {
		Path = {
			timed(0, Vector3.new(-0.4, 14.2, -9.6)),
			timed(0.68, Vector3.new(-0.4, 14.25, -9.6)),
			timed(1.6, Vector3.new(1.0, 14.6, -9.1)),
			timed(2.6, Vector3.new(-0.9, 14.3, -9.6)),
			timed(3.3, Vector3.new(0.1, 14.75, -9.9)),
			timed(4.1, Vector3.new(-0.1, 14.2, -9.5)),
			timed(5.2, Vector3.new(-0.4, 14.0, -9.3)),
			timed(6.4, Vector3.new(-0.2, 14.05, -9.3)),
			timed(6.8, Vector3.new(-0.2, 12.5, -9.3)),
			timed(7, Vector3.new(-0.2, 12.45, -9.3)),
		},
		-- Its lean about the line to the lens as it lines itself up, never far (its hands would swing into the pods).
		Roll = {
			{ 0, 0 },
			{ 0.68, 0 },
			{ 1.6, 0.06 },
			{ 2.6, -0.05 },
			{ 3.4, 0.07 },
			{ 4.2, -0.03 },
			{ 5.2, 0.03 },
			{ 6.2, 0 },
			{ 7, 0 },
		},
		-- The timer set with a snap of its fingers, the 67 over them while they laugh, and on the flash, as the
		-- commander's fist goes up, "absolute cinema": both arms square, forearms straight up (Cheese's 0.6 s).
		Clips = {
			timed(0, "SnapLeft"),
			timed(1.6, "Idle"),
			timed(3.95, "SixSeven"),
			timed(6.4, "Cheese"),
		},
		Moods = {
			timed(0, "Thinking"),
			timed(0.25, "Determined"),
			timed(0.42, "Wink"),
			timed(1.15, "Glad"),
			timed(3.0, "Surprised"),
			timed(3.75, "Content"),
			timed(4.5, "Glad"),
			timed(6.45, "Wow"),
			timed(6.78, "Wink"),
		},
	},
})
local SPOTS = STAGE.Spots
local ROBOT = STAGE.Robot

-- Each body's acting: its keys ({ seconds, pose }: the curve runs through them, a pose given twice is held, its second
-- key passed a little and come back to), how late each part comes after the torso (torso, head, right arm, left arm,
-- right leg, left leg: seconds), its moods ({ seconds, mood }), what it looks at ({ seconds, thing }), its walks, its
-- arms kept over a stride ({ seconds, right, left }), its hands put on something (THand), its laughs ({ seconds, how
-- long, how big }), its breath, and the cheer laid over the stand its keys end on.
-- Nobody waits for the timer: each is in the middle of something of their own from the first frame, and what one does
-- is what moves the next (Bravo.md, whose one tell a trooper each keeps).
type TWalk = { At: number, Points: { Vector3 }, Speed: number }
-- A hand put on what HOLDS names, its share of the arm keyed ({ seconds, 0 to 1 }: 0 the pose's own).
type THand = { Arm: number, On: string, Keys: Curve.TKeys }
type TAct = {
	Index: number?,
	From: Vector3,
	Keys: { { any } },
	Lag: { number },
	Moods: { { any } }?,
	Looks: { { any } },
	Walks: { TWalk }?,
	Keep: { { number } }?,
	Hands: { THand }?,
	-- Its right hand's fingers, put on in the first of these. Only who makes a sign that is nothing without them has any
	-- (Mira's V): everybody else's arms are plain.
	Fingers: { fingerHands.TBeat }?,
	Laughs: { { number } }?,
	Breath: { number },
	Style: string,
	Cheer: typeof(CHEER)?,
}
local ARM_R, ARM_L = 3, 4
-- A wrist as the arm has it.
-- The fist bump's hands: on their way as the moment opens, together at BEATS.BUMP, knocked back off each other.
local function bumped(): Curve.TKeys
	return {
		timed(0, 0.75),
		timed(BEATS.BUMP, 1),
		timed(BEATS.BUMP + 0.07, 0.97),
		timed(BEATS.BUMP + 0.32, 0),
		timed(8, 0),
	}
end
local ACTS: { [string]: TAct } = {
	Commander = {
		From = SPOTS.Commander,
		Keys = {
			timed(0, POSES.Bump),
			timed(BEATS.BUMP, POSES.Bump),
			timed(BEATS.BUMP + 0.24, POSES.BumpOff),
			timed(1.35, POSES.Easy),
			timed(2, POSES.Nudge),
			timed(2.2, POSES.Nudge),
			timed(2.65, POSES.HoldLaugh),
			timed(THROWN, POSES.HoldLaugh),
			timed(THROWN + 0.32, POSES.LookUp),
			timed(CAUGHT - 0.05, POSES.LookOver),
			timed(4.4, POSES.LaughBend),
			timed(4.95, POSES.LaughUp),
			timed(5.4, POSES.Pulled),
			timed(CHEER.At, POSES.Square),
		},
		Lag = { 0, 0.08, 0.05, 0.11, 0, 0 },
		Looks = {
			timed(0, "Reyes"),
			timed(0.95, "Kane"),
			timed(1.75, "Reyes"),
			timed(2.25, "Mira"),
			timed(THROWN + 0.08, "Phone"),
			timed(CAUGHT + 0.3, "Mira"),
			timed(5.1, "Lens"),
		},
		Hands = { { Arm = ARM_R, On = "BumpOf", Keys = bumped() } },
		Laughs = { timed(2.35, 0.55, 0.03), timed(4.1, 1.1, 0.045) },
		Breath = { 0.26, 0.8, 0.4 },
		Style = "Stalk",
		Cheer = CHEER,
	},
	Reyes = {
		Index = 1,
		From = SPOTS.Reyes,
		Keys = {
			timed(0, POSES.Fist),
			timed(BEATS.BUMP, POSES.Fist),
			timed(BEATS.BUMP + 0.24, POSES.FistOff),
			timed(1.24, POSES.CallUp),
			timed(1.46, POSES.CallAgain),
			timed(1.82, POSES.CallIn),
			timed(2.4, POSES.PortEasy),
			timed(THROWN + 0.15, POSES.PortEasy),
			timed(CAUGHT - 0.35, POSES.HandUp),
			timed(CAUGHT, POSES.Catch),
			timed(CAUGHT + 0.18, POSES.Caught),
			timed(4.32, POSES.Yours),
			timed(4.7, POSES.YoursHeld),
			timed(5, POSES.Over),
			timed(5.26, POSES.Round),
			timed(5.5, POSES.Close),
			timed(5.7, POSES.Close),
			timed(6.1, POSES.Cheer),
			timed(6.55, POSES.CheerHeld),
			timed(Photo.LENGTH, POSES.CheerHeld),
		},
		Lag = { 0, 0.07, 0.03, 0.06, 0, 0 },
		Moods = {
			timed(0, "Grin"),
			timed(1.0, "Shout"),
			timed(1.95, "Smirk"),
			timed(THROWN + 0.12, "Surprised"),
			timed(CAUGHT + 0.06, "Smirk"),
			timed(4.95, "Shout"),
			timed(5.5, "Glad"),
			timed(6.0, "Laugh"),
		},
		Looks = {
			timed(0, "Commander"),
			timed(0.8, "Doc"),
			timed(1.28, "Lens"),
			timed(2.2, "Trophy"),
			timed(THROWN + 0.06, "Phone"),
			timed(CAUGHT + 0.2, "Mira"),
			timed(4.9, "Lens"),
			timed(5.2, "Commander"),
			timed(5.6, "Lens"),
		},
		Hands = {
			{ Arm = ARM_L, On = "BumpOn", Keys = bumped() },
			{
				Arm = ARM_L,
				On = "Catch",
				Keys = { timed(0, 0), timed(CAUGHT - 0.3, 0), timed(CAUGHT, 1), timed(CAUGHT + 0.2, 0), timed(8, 0) },
			},
			{ Arm = ARM_L, On = "Shoulder", Keys = { timed(0, 0), timed(5.08, 0), timed(5.42, 1), timed(8, 1) } },
		},
		Laughs = { timed(4.3, 0.7, 0.03), timed(6.0, 1.0, 0.03) },
		Breath = { 0.3, 0.9, 1.3 },
		Style = "March",
	},
	Kane = {
		Index = 2,
		From = STAGE.Kane.From,
		Keys = {
			timed(0, POSES.StalkL),
			timed(0.45, POSES.StalkR),
			timed(0.95, POSES.StalkL),
			timed(1.45, POSES.StalkR),
			timed(1.95, POSES.Loom),
			timed(2.4, POSES.LoomTilt),
			timed(THROWN - 0.3, POSES.LoomTilt),
			timed(THROWN - 0.14, POSES.Boo),
			timed(THROWN - 0.04, POSES.Boo),
			timed(THROWN + 0.14, POSES.BooOff),
			timed(THROWN + 0.42, POSES.Roar),
			timed(3.55, POSES.Double),
			timed(BEATS.SWAT - 0.1, POSES.Roar),
			timed(BEATS.SWAT + 0.16, POSES.Swatted),
			timed(PhotoMask.GRAB - 0.16, POSES.MaskHand),
			timed(PhotoMask.CLEAR + 0.06, POSES.MaskOff),
			timed(5.46, POSES.Wind),
			timed(5.72, POSES.Hoist),
			timed(6.1, POSES.HoistHeld),
			timed(6.6, POSES.Proud),
			timed(Photo.LENGTH, POSES.Proud),
		},
		Lag = { 0, 0.09, 0.03, 0.05, 0, 0 },
		Moods = {
			timed(0, "Smirk"),
			timed(2.2, "Grin"),
			timed(THROWN, "Laugh"),
			timed(4.5, "Laugh"),
			timed(5.3, "Grin"),
			timed(6.2, "Laugh"),
		},
		Looks = {
			timed(0, "Lens"),
			timed(1.2, "Mira"),
			timed(THROWN + 0.25, "Phone"),
			timed(BEATS.SWAT - 0.1, "Mira"),
			timed(4.26, "Lens"),
			timed(5.45, "Trophy"),
			timed(5.85, "Lens"),
		},
		Walks = { { At = 0, Points = STAGE.Kane.Points, Speed = 4.6 } },
		Keep = { timed(0, 1, 1), timed(8, 1, 1) },
		Hands = {
			{
				Arm = ARM_L,
				On = "Cheek",
				Keys = {
					timed(0, 0),
					timed(PhotoMask.GRAB - 0.26, 0),
					timed(PhotoMask.GRAB, 1),
					timed(PhotoMask.TAKE + 0.06, 1),
					timed(PhotoMask.TAKE + 0.36, 0),
					timed(8, 0),
				},
			},
			{
				Arm = ARM_R,
				On = "Tuft",
				Keys = {
					timed(0, 0),
					timed(PhotoMask.TAKE - 0.2, 0),
					timed(PhotoMask.TAKE, 1),
					timed(PhotoMask.TAKE + 0.05, 1),
					timed(PhotoMask.TAKE + 0.4, 0),
					timed(8, 0),
				},
			},
		},
		Laughs = { timed(THROWN + 0.15, 1.1, 0.08), timed(4.4, 1.5, 0.05), timed(6.2, 0.8, 0.03) },
		Breath = { 0.24, 1.1, 2.2 },
		Style = "Board",
	},
	Mira = {
		Index = 3,
		From = SPOTS.Mira,
		Keys = {
			timed(0, POSES.Phone),
			timed(0.8, POSES.PhoneHigh),
			timed(1.5, POSES.PhoneTilt),
			timed(2.2, POSES.Phone),
			timed(2.42, POSES.Phone),
			timed(THROWN - 0.2, POSES.Sees),
			timed(THROWN, POSES.Flung),
			timed(THROWN + 0.36, POSES.Chase),
			timed(CAUGHT - 0.22, POSES.Chase),
			timed(CAUGHT, POSES.Missed),
			timed(BEATS.SWAT - 0.22, POSES.SwatBack),
			timed(BEATS.SWAT - 0.12, POSES.SwatBack),
			timed(BEATS.SWAT, POSES.Swat),
			timed(BEATS.SWAT + 0.35, POSES.Giggle),
			timed(5.15, POSES.Ready),
			timed(5.7, POSES.Lean),
			timed(6.3, POSES.LeanHeld),
			timed(Photo.LENGTH, POSES.LeanHeld),
		},
		Lag = { 0, 0.06, 0.03, 0.05, 0, 0 },
		Moods = {
			timed(0, "Neutral"),
			timed(1.15, "Glad"),
			timed(2.0, "Neutral"),
			timed(THROWN - 0.3, "Alarmed"),
			timed(CAUGHT - 0.1, "Surprised"),
			timed(BEATS.SWAT - 0.1, "Determined"),
			timed(4.5, "Laugh"),
			timed(5.65, "Beam"),
		},
		Looks = {
			timed(0, "Phone"),
			timed(2.3, "Trophy"),
			timed(THROWN + 0.1, "Phone"),
			timed(CAUGHT + 0.12, "Kane"),
			timed(4.75, "Reyes"),
			timed(5.15, "Lens"),
		},
		Hands = {
			{
				Arm = ARM_L,
				On = "Swat",
				Keys = {
					timed(0, 0),
					timed(BEATS.SWAT - 0.09, 0),
					timed(BEATS.SWAT, 1),
					timed(BEATS.SWAT + 0.1, 1),
					timed(BEATS.SWAT + 0.34, 0),
					timed(8, 0),
				},
			},
		},
		Laughs = { timed(1.15, 0.5, 0.02), timed(4.45, 0.8, 0.04), timed(6.2, 0.7, 0.02) },
		Fingers = {
			timed(BEATS.WOUND, "Rock", 30, 0, 0, 0.5),
			timed(BEATS.V - 0.12, "Vee", 30, -1.2, -0.45, 0.5),
			-- Snipped twice at the lens, and wide open well before the flash.
			timed(6.02, "Snip", 44, -1.2, -0.45, 0.7),
			timed(6.12, "Vee", 34, -1.2, -0.45, 0.55),
			timed(6.28, "Snip", 44, -1.2, -0.45, 0.7),
			timed(6.38, "Vee", 30, -1.2, -0.45, 0.5),
		},
		Breath = { 0.32, 0.8, 3.1 },
		Style = "March",
	},
	Doc = {
		Index = 4,
		From = STAGE.Doc.From,
		Keys = {
			timed(0, POSES.Sip),
			timed(0.85, POSES.Sip),
			timed(1.2, POSES.Carry),
			timed(1.5, POSES.Hurry),
			timed(2.0, POSES.Hurry),
			timed(2.45, POSES.Carry),
			timed(THROWN + 0.05, POSES.Carry),
			timed(THROWN + 0.18, POSES.CoverUp),
			timed(THROWN + 0.34, POSES.Cover),
			timed(CAUGHT - 0.05, POSES.Cover),
			timed(CAUGHT + 0.28, POSES.Peek),
			timed(4.4, POSES.Safe),
			timed(4.8, POSES.Bent),
			timed(5.35, POSES.Laughing),
			timed(5.8, POSES.Toast),
			timed(6.2, POSES.Toast),
			timed(JUMP.From - 0.18, POSES.Crouch),
			timed(JUMP.From + 0.03, POSES.Launch),
			timed(Photo.LENGTH - 0.05, POSES.Jump),
			timed(Photo.LENGTH, POSES.Jump),
		},
		Lag = { 0, 0.06, 0.05, 0.02, 0.02, 0.05 },
		Moods = {
			timed(0, "Glad"),
			timed(1.2, "Surprised"),
			timed(1.75, "Effort"),
			timed(THROWN + 0.05, "Scared"),
			timed(CAUGHT + 0.15, "Worried"),
			timed(4.3, "Relieved"),
			timed(4.75, "Laugh"),
			timed(5.7, "Glad"),
			timed(JUMP.From - 0.2, "Determined"),
			timed(JUMP.From + 0.02, "Laugh"),
		},
		Looks = {
			timed(0, "Ahead"),
			timed(1.15, "Reyes"),
			timed(1.8, "Ahead"),
			timed(2.4, "Kane"),
			timed(THROWN + 0.04, "Phone"),
			timed(THROWN + 0.45, "Kane"),
			timed(CAUGHT + 0.12, "Phone"),
			timed(4.15, "Mug"),
			timed(4.6, "Kane"),
			timed(5.35, "Lens"),
		},
		Walks = {
			{ At = 0, Points = { STAGE.Doc.Points[1] }, Speed = 3.4 },
			{ At = 1.4, Points = { STAGE.Doc.Points[1], STAGE.Doc.Points[2], SPOTS.Doc }, Speed = 10.5 },
		},
		Keep = {
			timed(0, 1, 0),
			timed(1.15, 1, 0),
			timed(1.4, 1, 1),
			timed(8, 1, 1),
		},
		Hands = {
			{
				Arm = ARM_R,
				On = "Sip",
				Keys = { timed(0, 0.6), timed(0.35, 1), timed(0.85, 1), timed(1.2, 0), timed(8, 0) },
			},
		},
		Laughs = { timed(4.75, 1.0, 0.06) },
		Breath = { 0.55, 1.4, 0.7 },
		Style = "Board",
	},
}
local NAMES = table.freeze({ "Reyes", "Kane", "Mira", "Doc" })

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
-- Commander's six channel groups: their first and last channels.
local GROUPS = table.freeze({ { 1, 6 }, { 7, 9 }, { 10, 12 }, { 13, 15 }, { 16, 18 }, { 19, 21 } })

-- The zombie mask on Kane's fist: its Grip (moved; the rest rides it), its swing (the mask's middle off the line
-- under the fist, studs, in the world) and its turn on its hair, and the fist's last place and speed.
type TTrophy = {
	Grip: BasePart,
	Swing: Vector3,
	SwingSpeed: Vector3,
	Twist: number,
	TwistSpeed: number,
	-- How far it is swung out against a raised forearm (radians).
	Rest: number,
	FistWas: Vector3?,
	FistSpeed: Vector3,
	-- Its hair and its elastic.
	Mask: PhotoMask.TMask,
}

export type TPhoto = {
	Set: CFrame,
	Folder: Folder,
	Cast: TCast,
	M: number,
	IsLive: boolean,
	-- The next of CUES to come due.
	Next: number,
	Bodies: { [string]: Commander.TBody },
	Targets: { [string]: { number } },
	-- Mira's right hand with fingers, on her only for her V.
	Hand: fingerHands.THand?,
	-- How high Doc is off the floor now.
	Lifted: number,
	Robot: TRobot?,
	-- GOOBER's Heart in the set's frame, and its screen's frame on its Heart as its clip has it.
	RobotFrame: CFrame,
	ScreenOn: CFrame,
	Face: GooberFace.TFace?,
	Trophy: TTrophy?,
	Props: PhotoProps.TProps,
	-- The station's room (Room's set), the space out of its windows, and the pods in its racks.
	Room: any,
	Space: Space.TSpace?,
	Pods: { dropPodRig.TRig },
	-- The paper round the lens as it opens: its picture's box, every piece, and what was last written of them.
	Gui: ScreenGui,
	Paper: Frame,
	Pieces: { GuiObject },
	Drawn: { number },
}

-- The paper drawn round the lens as the moment opens in it (Print's own front) and the pod's dark past it: all laid once
-- in shares of the picture, whose middle is the screen's, where the lens looks. Paper sizes and clears it.
local function newPaper(): (ScreenGui, Frame, { GuiObject })
	local gui = Instance.new("ScreenGui")
	gui.Name = "StationPhoto"
	gui.ResetOnSpawn = false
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
	-- Its height is the screen's share Paper gives; its width follows.
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = Print.ASPECT
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = root
	root.Parent = gui

	local pieces = Print.Paper(root)
	local side, top, bottom = Print.SIDE / Print.ASPECT, Print.TOP, Print.BOTTOM
	local tall = 1 + top + bottom
	for _, spec in
		{
			{ Vector2.new(-6, -top - 6), Vector2.new(13, 6) },
			{ Vector2.new(-6, 1 + bottom), Vector2.new(13, 6) },
			{ Vector2.new(-side - 6, -top), Vector2.new(6, tall) },
			{ Vector2.new(1 + side, -top), Vector2.new(6, tall) },
		}
	do
		local dark = Instance.new("Frame")
		dark.Name = "Dark"
		dark.BackgroundColor3 = Tune.DARK
		dark.BorderSizePixel = 0
		dark.Position = UDim2.fromScale(spec[1].X, spec[1].Y)
		dark.Size = UDim2.fromScale(spec[2].X, spec[2].Y)
		dark.Parent = root
		table.insert(pieces, dark)
	end
	return gui, root, pieces
end

-- What a hand is put on (THand's On), in the world, `torso` the body's as it is posed now: nil when it is not there to be
-- put on (a body missing).
local HOLDS: { [string]: (photo: TPhoto, body: Commander.TBody, torso: CFrame) -> Vector3? } = {
	-- The commander's fist and Reyes's on the bump, each its arm's half width and a little off it on their own side.
	BumpOf = function(photo)
		if not photo.Bodies.Reyes then return nil end
		return photo.Set * (STAGE.Bump + Vector3.new(0.7, 0, 0.05))
	end,
	BumpOn = function(photo)
		if not photo.Bodies.Commander then return nil end
		return photo.Set * (STAGE.Bump + Vector3.new(-0.7, 0, -0.05))
	end,
	-- The phone out of the air, his hand under it.
	Catch = function(photo)
		if not photo.Props.Phone then return nil end
		return photo.Set * (PhotoProps.CATCH - UP * 0.35)
	end,
	-- Over the commander's near shoulder, on their back by the neck.
	Shoulder = function(photo)
		local commander = photo.Bodies.Commander
		if not commander then return nil end
		return Commander.PartNow(commander, 1) * Vector3.new(1.2, 1.55, 1.35)
	end,
	-- His fist by his chin, so the cup in it is at his mouth.
	Sip = function(_, body)
		return Commander.PartNow(body, 2) * Vector3.new(0.95, -0.6, -1.65)
	end,
	-- His left hand on the mask's left cheek, and with it as he pulls it off.
	Cheek = function(photo, body, torso)
		return PhotoMask.Frame(torso, Commander.PartNow(body, 2), photo.M) * PhotoMask.CHEEK
	end,
	-- His right fist round its hair as it comes to it.
	Tuft = function(photo, body, torso)
		return PhotoMask.Frame(torso, Commander.PartNow(body, 2), photo.M).Position + UP * 0.42
	end,
	-- Her palm on the near side of his shoulder, its top edge (the arm is held out before him: its front is up), going
	-- with it as he is knocked.
	Swat = function(photo)
		local kane = photo.Bodies.Kane
		if not kane then return nil end
		return Commander.PartNow(kane, 3) * Vector3.new(1.2, 0.8, -0.5)
	end,
}

-- `body`'s hands put on what its act says at the moment's now, over its pose (`parts`: Commander.Over's).
local function putHands(photo: TPhoto, name: string, body: Commander.TBody, parts: { CFrame })
	local torso = body.Frame * parts[1]
	for _, hand in ACTS[name].Hands or {} do
		local share = math.clamp(Curve.At(hand.Keys, photo.M), 0, 1)
		if share <= 0 then continue end
		local point = HOLDS[hand.On](photo, body, torso)
		if not point then continue end
		local arm = Commander.ArmTo(torso:PointToObjectSpace(point), hand.Arm == ARM_L)
		parts[hand.Arm] = parts[hand.Arm]:Lerp(arm, share)
	end
end

-- Where each body's soles stand, off its middle (its stance's legs: LEGS).
local SOLES: { [string]: { Vector3 } } = {}
for name, legs in LEGS :: { [string]: any } do
	SOLES[name] = {
		CFrame.new(0.5, -1, 0) * CFrame.Angles(legs.R[1], legs.R[2], legs.R[3]) * Vector3.new(0, -2, 0),
		CFrame.new(-0.5, -1, 0) * CFrame.Angles(legs.L[1], legs.L[2], legs.L[3]) * Vector3.new(0, -2, 0),
	}
end
-- A step of STEPS at `m`: how far the body has gone, and each foot (right, left) with its lift, in its own frame (it faces
-- the lens: the set's x is its left, its z ahead of it). The feet are one table, good until the next call.
local stepFeet: { Vector3 } = table.create(2)
local function stepAt(step: TStep, m: number): (Vector3, { Vector3 })
	local share = math.clamp((m - step.At) / step.For, 0, 1)
	local by = step.By * Vector3.new(-1, 0, -1)
	for i, from in { 1 - step.Foot, 0 } do
		local foot = math.clamp((share - from) / step.Foot, 0, 1)
		stepFeet[i] = by * ease(foot) + UP * (step.Lift * math.sin(math.pi * foot) ^ 2)
	end
	return by * ease(share), stepFeet
end
-- A standing body's soles kept where they stand while its hips go over them (a leg moved over whole, never aimed).
-- `feet`: how far a step has taken each of them from that spot, its hips gone `went`; a leg swings from its hip to it.
local function plant(
	name: string,
	body: Commander.TBody,
	parts: { CFrame },
	share: number,
	feet: { Vector3 }?,
	went: Vector3?
)
	share *= 1 - math.clamp(body.Gait * 1.5, 0, 1)
	if share <= 0 then return end
	local torso = parts[1]
	for i, spot in SOLES[name] do
		local leg = torso * parts[4 + i]
		local step = if feet then feet[i] else nil
		if step then
			local hip = CFrame.new(leg * UP)
			leg = hip * CFrame.Angles(0, 0, (step.X - (went or step).X) / 2) * hip:Inverse() * leg
			spot += step
		end
		local off = (spot - leg * Vector3.new(0, -1, 0)) * FLAT * share
		if step then
			off += UP * step.Y
		end
		parts[4 + i] = torso:ToObjectSpace(leg + off)
	end
end

-- A foot of `model` down on the drop bay's floor, heard as a step in the game is.
local function stepOn(model: Model, foot: string)
	FootstepsController.StepOn(model, foot, Enum.Material.Metal)
end

-- Trooper or commander model `model` made a body of Commander's, stood at `frame` until `begin` places it.
local function newBody(model: Model, folder: Folder, frame: CFrame): Commander.TBody
	for _, item in model:GetDescendants() do
		if item:IsA("Animator") then item:Destroy() end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then humanoid.PlatformStand = true end
	model.Parent = folder
	local body = Commander.New(model, nil)
	Commander.Place(body, frame)
	body.OnStep = function(foot: string)
		stepOn(model, foot)
	end
	return body
end

-- The mask ready to hang from a fist: its Grip anchored and moved, everything else riding it on its welds.
local function newTrophy(model: Model, folder: Folder): TTrophy?
	local grip = model.PrimaryPart
	if not grip then return nil end
	grip.Anchored = true
	model.Parent = folder
	return {
		Grip = grip,
		Swing = Vector3.zero,
		SwingSpeed = Vector3.zero,
		Twist = 0,
		TwistSpeed = 0,
		Rest = 0,
		FistWas = nil,
		FistSpeed = Vector3.zero,
		Mask = PhotoMask.New(grip, folder),
	}
end

-- The curve through poses at `t` for channels `from` to `to`, into `out`.
local function sample(keys: Curve.TKeys, t: number, from: number, to: number, out: { number })
	local a, b, c, d, wa, wb, wc, wd = Curve.Shares(keys, t)
	local pa, pb, pc, pd = keys[a][2], keys[b][2], keys[c][2], keys[d][2]
	for i = from, to do
		out[i] = pa[i] * wa + pb[i] * wb + pc[i] * wc + pd[i] * wd
	end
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

-- Where `thing` is now for a body's eyes: the lens, GOOBER's screen, a body's head, the trophy, the phone, the mug, or
-- where it walks.
local function pointOf(photo: TPhoto, thing: string, body: Commander.TBody): Vector3
	if thing == "Goober" then return photo.Set * (photo.RobotFrame * photo.ScreenOn).Position end
	if thing == "Trophy" then
		local trophy = photo.Trophy
		if trophy then return trophy.Grip.CFrame * Vector3.new(0, -Tune.HANG, 0) end
		local kane = photo.Bodies.Kane
		if kane then return Commander.PartNow(kane, 3) * Vector3.new(0, -1, 0) end
	end
	if thing == "Phone" or thing == "Mug" then
		local prop = if thing == "Phone" then photo.Props.Phone else photo.Props.Mug
		if prop then return prop.Position end
	end
	if thing == "Ahead" then return body.Frame * Vector3.new(0, 1.5, -8) end
	local other = photo.Bodies[thing]
	if other then return Commander.PartNow(other, 2).Position end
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

-- How far the mask has come from the hand that pulled it off to its hang from the fist, `since` it closed on the hair:
-- let down by its own weight, a little past plumb and back.
local function dropped(since: number): number
	if since <= 0 then return 0 end
	local rate, turn = Tune.DROP_RATE, Tune.DROP_TURN
	return 1 - math.exp(-rate * since) * (math.cos(turn * since) + rate / turn * math.sin(turn * since))
end

-- How far (radians) a mask hung from a fist held over its shoulder is swung out, so that its inner side clears the forearm:
-- tested in the arm's upright plane, the arm along (`ux`, `uy`) there and its fist `drop` over the Grip.
local function restOn(ux: number, uy: number, drop: number): number
	local rest = 0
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

	return rest
end

-- The mask from Kane's right fist: its Grip under his fist, the mask hung along the way it swings (a pendulum
-- pushed by the fist's moves), its face toward the lens and turning a little on its hair.
local function stepTrophy(photo: TPhoto, trophy: TTrophy, dt: number)
	local kane = photo.Bodies.Kane
	if not kane or dt <= 0 then return end
	local set = photo.Set
	local up = set.UpVector
	local arm = Commander.PartNow(kane, 3)
	local under = arm:VectorToObjectSpace(-up)
	local half = Tune.FIST_HALF
	local low = half.X * math.abs(under.X) + half.Y * math.abs(under.Y) + half.Z * math.abs(under.Z)
	local fist = arm * Tune.FIST - up * math.max(low - Tune.CROWN, 0)
	local was = trophy.FistWas
	local speed = if was then (fist - was) / dt else Vector3.zero
	local push = if was then (speed - trophy.FistSpeed) / dt else Vector3.zero
	trophy.FistWas, trophy.FistSpeed = fist, speed
	push -= up * up:Dot(push)
	-- The mask's middle lags the fist as a pendulum's bob does: the fist's push is felt the other way.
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
	-- A fist held over its shoulder: the mask rests out against the forearm, never through it.
	local reach = -arm.UpVector
	local out = reach - up * up:Dot(reach)
	local rest = 0
	if out.Magnitude > 1e-3 then
		local o = out.Unit
		-- Not looked for while he wears it: his arms are up over her then, and every step of it would be tried.
		if photo.M > PhotoMask.GRAB and up:Dot(reach) > 0 then
			rest = restOn(reach:Dot(o), reach:Dot(up), up:Dot(arm * Tune.FIST - fist))
		end
		hang = CFrame.fromAxisAngle(((-up):Cross(o)).Unit, trophy.Rest) * hang
	end
	-- Eased to, so a fist that lifts on swings the mask out smoothly.
	trophy.Rest += (rest - trophy.Rest) * math.min(1, dt * 30)
	local axis = (-up):Cross(hang)
	local tilt = if axis.Magnitude > 1e-5
		then CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(-hang:Dot(up), -1, 1)))
		else CFrame.identity
	-- Its face the way the lens looks back (the set's +Z), turning on its hair about that.
	local hung = CFrame.new(fist) * tilt * set.Rotation * CFrame.Angles(0, math.pi + trophy.Twist, 0)
	-- Until the fist has it, it is where his head or the hand that pulls it off has it.
	local m = photo.M
	local head = Commander.PartNow(kane, 2)
	local since = m - PhotoMask.TAKE
	local grip = if since >= Tune.TAKEN
		then hung
		else PhotoMask.Frame(Commander.PartNow(kane, 1), head, m):Lerp(hung, dropped(since))
	trophy.Grip.CFrame = grip
	PhotoMask.Step(trophy.Mask, grip, head, m, dt)
end

-- GOOBER's frame at `m` (the set's frame): its screen along its way, bobbing on its thrust, and the body hung from it,
-- turned about the screen until it looks straight at the lens wherever its clip has the head (`screenOn`), rolled about
-- that line; and its thrust's power.
local function robotFrame(m: number, screenOn: CFrame): (CFrame, number)
	local path = ROBOT.Path
	local bob = Tune.BOB * (math.sin(2 * math.pi * 0.5 * m) + 0.4 * math.sin(2 * math.pi * 1.27 * m + 1.3))
	local screen = (Curve.At(path, m) :: Vector3) + UP * bob
	local to = (STAGE.Lens - screen).Unit
	local face = screenOn.LookVector
	local turn = CFrame.Angles(0, math.atan2(-to.X, -to.Z), 0)
		* CFrame.Angles(math.asin(math.clamp(to.Y, -1, 1)), 0, 0)
		* CFrame.Angles(0, 0, Curve.At(ROBOT.Roll, m))
		* CFrame.Angles(math.asin(math.clamp(face.Y, -1, 1)), 0, 0):Inverse()
		* CFrame.Angles(0, math.atan2(-face.X, -face.Z), 0):Inverse()

	local velocity: Vector3 = (Curve.At(path, m + 0.02) - Curve.At(path, m - 0.02)) / 0.04
	local speed = (velocity * FLAT).Magnitude
	local power = math.clamp(0.15 + speed * Tune.THRUST_SPEED + math.max(velocity.Y, 0) * Tune.THRUST_CLIMB, 0, 1)
	return CFrame.new(screen - turn * screenOn.Position) * turn, power
end

-- Everyone on the moment's first frame: GOOBER hovering behind them, the commander, Reyes and Mira in their places, Kane
-- and Doc on their way in from either side.
local function begin(photo: TPhoto)
	photo.M = 0
	photo.Next = 1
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
	local hand = photo.Hand
	if hand then
		hand.Model.Parent = nil
		fingerHands.Turn(hand, 0, 0, true)
	end
	local trophy = photo.Trophy
	if trophy then
		trophy.Swing, trophy.SwingSpeed = Vector3.zero, Vector3.zero
		trophy.Twist, trophy.TwistSpeed, trophy.Rest = 0.2, 0, 0
		trophy.FistWas, trophy.FistSpeed = nil, Vector3.zero
		PhotoMask.Begin(trophy.Mask)
	end
	PhotoProps.Begin(photo.Props)
	local cast = photo.Cast
	local moods: { string } = {}
	for index, name in NAMES do
		moods[index] = (ACTS[name].Moods :: { { any } })[1][2]
	end
	cast.Stage(function(): number
		return photo.M
	end, moods)
	photo.ScreenOn = Tune.SCREEN
	photo.RobotFrame = (robotFrame(0, photo.ScreenOn))
	local robot = photo.Robot
	if robot then
		robot.Place(set * photo.RobotFrame)
		robot.Play(ROBOT.Clips[1][2], 0, 0)
	end
	local face = photo.Face
	if face then
		-- Its screen is dark until powered on: it boots before the timer is set.
		face.PowerOn()
		face.SetMood(ROBOT.Moods[1][2])
	end
end

-- What happens once in the moment, in order of time: the ticks, the walks, the moods, GOOBER's clips and moods, the shove
-- (a first mood or clip is begin's). One list worked out here, so a frame only looks at the next of it.
type TCue = { At: number, Run: (photo: TPhoto) -> () }
local CUES: { TCue } = {}
local function cue(at: number, run: (photo: TPhoto) -> ())
	table.insert(CUES, { At = at, Run = run })
end
-- A step of STEPS is no stride of Commander's, so its feet are heard from here.
for name, step in STEPS do
	for foot, share in { Left = step.Foot, Right = 1 } do
		cue(step.At + step.For * share, function(photo)
			local body = photo.Bodies[name]
			if body then stepOn(body.Model, foot) end
		end)
	end
end
for name, acting in ACTS do
	for _, walk in acting.Walks or {} do
		cue(walk.At, function(photo)
			local body = photo.Bodies[name]
			if not body then return end
			local points = table.create(#walk.Points)
			for i, point in walk.Points do
				points[i] = photo.Set * (point + UP * 3)
			end
			Commander.Go(body, points, walk.Speed, -photo.Set.LookVector)
		end)
	end
	for k, entry in acting.Fingers or {} do
		cue(entry[1], function(photo)
			local hand = photo.Hand
			if not hand then return end
			if k == 1 then hand.Model.Parent = photo.Bodies[name].Model end
			fingerHands.Act(hand, entry, k == 1)
		end)
	end
	local index = acting.Index
	for k, entry in acting.Moods or {} do
		if k == 1 or not index then continue end
		cue(entry[1], function(photo)
			if photo.Bodies[name] then photo.Cast.Mood(index, entry[2]) end
		end)
	end
end
for k, entry in ROBOT.Clips do
	if k == 1 then continue end
	cue(entry[1], function(photo)
		if photo.Robot then photo.Robot.Play(entry[2], entry[1]) end
	end)
end
for k, entry in ROBOT.Moods do
	if k == 1 then continue end
	cue(entry[1], function(photo)
		if photo.Face then photo.Face.SetMood(entry[2]) end
	end)
end
-- A blow taken by a body: a push its springs take back.
local function pushed(at: number, name: string, kicks: { { number } })
	cue(at, function(photo)
		local body = photo.Bodies[name]
		if not body then return end
		for _, kick in kicks do
			Commander.Kick(body, kick[1], kick[2])
		end
	end)
end
-- Every eye open and into the lens from here to the flash, whatever a face's own clock would have it do.
for index in NAMES do
	cue(EYES_UP, function(photo)
		photo.Cast.Still(index, true)
	end)
end
pushed(BEATS.BUMP, "Commander", { { CHANNEL.TORSO + 3, 0.7 }, { CHANNEL.TORSO + 4, 0.8 } })
pushed(BEATS.BUMP, "Reyes", { { CHANNEL.TORSO + 3, 0.9 }, { CHANNEL.TORSO + 4, -0.8 } })
pushed(THROWN - 0.1, "Mira", {
	{ CHANNEL.ARM_R, 7 },
	{ CHANNEL.ARM_L, 6 },
	{ CHANNEL.TORSO + 1, 1.4 },
	{ CHANNEL.TORSO + 3, 2 },
	{ CHANNEL.HEAD, 2 },
})
pushed(2.05, "Reyes", { { CHANNEL.TORSO + 5, 0.9 }, { CHANNEL.TORSO + 4, 0.6 } })
pushed(CAUGHT, "Reyes", { { CHANNEL.TORSO + 1, -0.8 }, { CHANNEL.TORSO + 4, 0.8 } })
pushed(BEATS.SWAT, "Kane", { { CHANNEL.TORSO + 4, 2.2 }, { CHANNEL.TORSO + 5, 1.6 }, { CHANNEL.HEAD + 2, 1.4 } })
pushed(5.36, "Commander", { { CHANNEL.TORSO + 5, -0.8 }, { CHANNEL.HEAD + 2, -0.8 } })
table.sort(CUES, function(a, b)
	return a.At < b.At
end)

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
	-- The cheer over the stand the keys end on (each channel's lateness is the clip's own).
	local cheer = acting.Cheer
	if cheer and m >= cheer.At then
		for _, channel in cheer.Channels do
			target[channel.Channel] = Curve.At(channel.Keys, m - cheer.At)
		end
		body.Frequency, body.Damping = cheer.Spring, 1
	end
	local laugh = laughOf(acting, m)
	if laugh ~= 0 then
		target[CHANNEL.TORSO + 3] += laugh
		target[CHANNEL.TORSO + 1] += laugh * 0.5
		target[CHANNEL.HEAD] += laugh * 1.3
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
	local coming = CUES[photo.Next]
	while coming and coming.At <= m do
		photo.Next += 1
		coming.Run(photo)
		coming = CUES[photo.Next]
	end
	for name, body in photo.Bodies do
		act(photo, name, body, m)
	end
	local doc = photo.Bodies.Doc
	if doc then
		local lift = liftOf(m)
		doc.Frame += set.UpVector * (lift - photo.Lifted)
		photo.Lifted = lift
	end
	for _, body in photo.Bodies do
		Commander.Step(body, dt)
	end
	if photo.Hand then fingerHands.Step(photo.Hand, dt) end
	local trophy = photo.Trophy
	if trophy then stepTrophy(photo, trophy, dt) end
	PhotoProps.Step(photo.Props, set, photo.Bodies, m, dt)
	local robot = photo.Robot
	if robot then
		robot.Place(set * frame)
		robot.Step(m)
		robot.Thrust(power, dt)
		-- Where its clip has the screen now (a posed part is a frame late in the game: the next frame's aim).
		local screen = robot.Screen.Adornee
		if screen and screen:IsA("BasePart") then photo.ScreenOn = (set * frame):ToObjectSpace(screen.CFrame) end
	end
	if photo.Face then photo.Face.Step(m) end
	stepSet(photo, dt)
end

-- Held as it was at the flash: the faces too (theirs and GOOBER's caught on its stopped clock).
local function freeze(photo: TPhoto)
	photo.IsLive = false
	if photo.Robot then photo.Robot.Hush() end
end

-- The station's drop bay as it was, into `photo`: every light up and every line live (a room just made is the calm one),
-- the racks' signs ready, pods in the racks the lens sees, the worlds out of its windows.
local function newSet(photo: TPhoto, pause: () -> ())
	local station = photo.Cast.Station
	if not station then return end
	local set, folder = photo.Set, photo.Folder
	local at = set * STAGE.Room
	local room = Room.New(station, at)
	for _, sign in room.Signs do
		sign.Word.Text = "READY"
	end
	photo.Room = room
	pause()
	parentInTurns(station, folder, pause)
	pause()
	for _, spec in STAGE.Pods do
		local pod = dropPodRig.New()
		if not pod then break end
		-- A racked pod's door faces the lane they walk up (the user's: facing the lens, nobody could have got in); the
		-- last one's faces down it.
		local lane = if spec.At.X == 0 then spec.At - Vector3.zAxis else Vector3.new(0, spec.At.Y, spec.At.Z)
		dropPodRig.Place(pod, at * CFrame.lookAt(spec.At, lane))
		dropPodRig.Name(pod, spec.Name)
		dropPodRig.Legs(pod, 0)
		dropPodRig.Visor(pod, 1)
		dropPodRig.Ramp(pod, 1)
		pod.Model.Parent = folder
		table.insert(photo.Pods, pod)
		pause()
	end
	local pieces = photo.Cast.SkyPieces
	if not pieces then return end
	local space = Space.New(pieces, at)
	space.Folder.Parent = folder
	photo.Space = space
	local lens = CFrame.lookAt(set * STAGE.Lens, set * STAGE.Look)
	local half = math.tan(math.rad(STAGE.Fov / 2))
	local giant = STAGE.Giant
	local toward = lens:VectorToWorldSpace(Vector3.new(giant.X * half * Print.ASPECT, giant.Y * half, -1))
	Space.Hang(space, "Giant", toward)
	pause()
end

-- The commander as the flash catches them, for the print (Print.Figure): `model` (a copy nobody else holds, never in the
-- world) run through the end of the moment alone, its parts left where it has them. They look at the lens by then and
-- stand in front of everybody, so nobody else is needed. `pause` as New's.
function Photo.Figure(set: CFrame, model: Model, pause: (() -> ())?): Model
	local rest = pause or function() end
	local acting = ACTS.Commander
	local at = set * (acting.From + UP * 3)
	local body = Commander.New(model, nil)
	Commander.Place(body, CFrame.lookAt(at, at - set.LookVector))
	Commander.Snap(body, POSES.Square)
	body.Frequency, body.Damping = Tune.SPRING, Tune.SPRING_DAMP
	body.Style = acting.Style
	Commander.Over(body, function(parts: { CFrame })
		plant("Commander", body, parts, 1)
	end)
	-- As much of a photo as act reads.
	local alone = {
		Set = set,
		Bodies = { Commander = body },
		Targets = { Commander = table.clone(POSES.Square) },
		RobotFrame = (robotFrame(Tune.STILL_FROM, Tune.SCREEN)),
		ScreenOn = Tune.SCREEN,
	} :: any
	local steps = 0
	for m = Tune.STILL_FROM, Photo.LENGTH, Tune.STEP do
		act(alone, "Commander", body, m)
		Commander.Step(body, Tune.STEP)
		steps += 1
		if steps % Tune.STEPS_A_PAUSE == 0 then rest() end
	end

	-- Its parts where the joints would have them, each worn piece with the part it is welded to: nothing solves them.
	local placed: { [BasePart]: CFrame } = { [body.Root] = body.Root.CFrame }
	for index, part in body.Parts do
		placed[part] = Commander.PartNow(body, index)
	end
	local welds = {}
	for _, item in model:GetDescendants() do
		if (item:IsA("Weld") or item:IsA("WeldConstraint") or item:IsA("Motor6D")) and item.Part0 and item.Part1 then
			table.insert(welds, item)
		end
	end
	for _ = 1, 4 do
		for _, item in welds do
			local a, b = item.Part0 :: BasePart, item.Part1 :: BasePart
			if placed[a] and not placed[b] then
				placed[b] = placed[a] * a.CFrame:ToObjectSpace(b.CFrame)
			elseif placed[b] and not placed[a] then
				placed[a] = placed[b] * b.CFrame:ToObjectSpace(a.CFrame)
			end
		end
	end
	for _, item in welds do
		item:Destroy()
	end
	for part, frame in placed do
		part.Anchored = true
		part.CFrame = frame
	end
	return model
end

-- The photo staged at `set` (far out of sight: its +Z toward the lens) with `cast`, on its first frame.
-- `pause` is called between one piece of the work and the next: made in one frame it was a frame of 180 ms, so whoever
-- makes it in a coroutine yields there. Nil does it all at once.
function Photo.New(set: CFrame, cast: TCast, pause: (() -> ())?): TPhoto
	local rest = pause or function() end
	local folder = Instance.new("Folder")
	folder.Name = "StationPhoto"
	folder.Parent = Workspace
	local gui, paper, pieces = newPaper()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local photo: TPhoto = {
		Set = set,
		Folder = folder,
		Cast = cast,
		M = 0,
		IsLive = false,
		Next = 1,
		Bodies = {},
		Targets = {},
		Hand = nil,
		Lifted = 0,
		Robot = cast.Robot,
		RobotFrame = CFrame.identity,
		ScreenOn = Tune.SCREEN,
		Face = nil,
		Trophy = nil,
		Props = PhotoProps.New(cast.Phone, cast.Mug, folder),
		Room = nil,
		Space = nil,
		Pods = {},
		Gui = gui,
		Paper = paper,
		Pieces = pieces,
		Drawn = {},
	}
	newSet(photo, rest)

	local home = CFrame.new(set.Position)
	local bodies = photo.Bodies
	if cast.Commander then
		local body = newBody(cast.Commander, folder, home)
		bodies.Commander = body
		Commander.Over(body, function(parts: { CFrame })
			putHands(photo, "Commander", body, parts)
			plant("Commander", body, parts, 1)
		end)
	end
	for index, model in cast.Troopers do
		local name = NAMES[index]
		local step = STEPS[name]
		local body = newBody(model, folder, home)
		bodies[name] = body
		-- An arm is never slid off its shoulder to clear a helmet or another arm: the pose is what gives way.
		Commander.Over(body, function(parts: { CFrame })
			local went, feet = nil, nil
			if step then
				-- Here, not in his place: Commander strides a body whose place moves.
				local by, stepping = stepAt(step, photo.M)
				went, feet = by, stepping
				parts[1] = CFrame.new(by) * parts[1]
			end
			local kept = 1
			if name == "Doc" then
				-- Let go as he springs.
				kept = 1 - ease((photo.M - JUMP.From + 0.1) / 0.1)
			elseif name == "Mira" then
				local along = math.clamp((photo.M - START.At) / START.For, 0, 1)
				local up = math.sin(math.pi * along) ^ 2
				if up > 0 then
					-- Her chest up on it, both legs thrown from the hips, one ahead of the other.
					parts[1] = CFrame.new(0, START.High * up, 0) * parts[1]
					for i, side in { 1, -1 } do
						local hip = CFrame.new(side * 0.5, -1, 0)
						local thrown = CFrame.Angles(START.Ahead * up * side, 0, START.Out * up * side)
						parts[4 + i] = hip * thrown * hip:Inverse() * parts[4 + i]
					end
					kept = 1 - ease(up * 2)
				end
			end
			putHands(photo, name, body, parts)
			-- Her hand has no wrist: its twist is the arm rolled about its own length.
			local hand = photo.Hand
			if hand and name == "Mira" then
				parts[ARM_R] *= CFrame.Angles(0, fingerHands.RollOf(hand), 0)
			end
			plant(name, body, parts, kept, feet, went)
		end)
	end
	if bodies.Mira then
		local model = bodies.Mira.Model
		local skin = (model:FindFirstChild("Head") :: BasePart).Color
		photo.Hand = fingerHands.Wear(model, "Right", { Skin = skin, Glove = Tune.GLOVE })
	end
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
	rest()

	begin(photo)
	stepSet(photo, Tune.STEP)
	return photo
end

-- The moment from its first frame, played on by Step until its flash.
function Photo.Live(photo: TPhoto)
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

-- The lens with the picture `scale` of the screen's height tall (1 the whole picture on the screen's height): its frame
-- and field of view.
function Photo.Lens(photo: TPhoto, scale: number): (CFrame, number)
	return Photo.LensAt(photo.Set, scale)
end

-- The same with no photo made yet.
function Photo.LensAt(set: CFrame, scale: number): (CFrame, number)
	local fov = 2 * math.deg(math.atan(math.tan(math.rad(STAGE.Fov / 2)) / scale))
	return CFrame.lookAt(set * STAGE.Lens, set * STAGE.Look), fov
end

-- The paper round the lens with its picture `scale` of the screen's height tall (Lens's), `gone` of the way clear (1 off).
function Photo.Paper(photo: TPhoto, scale: number, gone: number)
	local gui = photo.Gui
	if gone >= 1 then
		if gui.Enabled then gui.Enabled = false end
		return
	end
	local tall, clear = math.round(scale * 1000) / 1000, math.round(gone * 100) / 100
	local drawn = photo.Drawn
	if gui.Enabled and drawn[1] == tall and drawn[2] == clear then return end
	drawn[1], drawn[2] = tall, clear
	gui.Enabled = true
	photo.Paper.Size = UDim2.fromScale(20, tall)
	for _, piece in photo.Pieces do
		if piece:IsA("TextLabel") then
			piece.TextTransparency = clear
		else
			piece.BackgroundTransparency = clear
		end
	end
end

-- Everything of it put away, a piece between two pauses as New makes it.
function Photo.Destroy(photo: TPhoto, pause: (() -> ())?)
	local rest = pause or function() end
	photo.Cast.Stage(nil)
	photo.Gui:Destroy()
	for _, body in photo.Bodies do
		FootstepsController.Forget(body.Model)
	end
	if photo.Robot then photo.Robot.Destroy() end
	for _, pod in photo.Pods do
		dropPodRig.Destroy(pod)
		rest()
	end
	if photo.Space then Space.Destroy(photo.Space) end
	local station = photo.Cast.Station
	if station then
		-- From the last, so what is inside a piece goes before it.
		local items = station:GetDescendants()
		for i = #items, 1, -1 do
			items[i]:Destroy()
			if i % Tune.CLEARED_A_PAUSE == 0 then rest() end
		end
	end
	for _, piece in photo.Folder:GetChildren() do
		piece:Destroy()
		rest()
	end
	photo.Folder:Destroy()
end

return Photo
