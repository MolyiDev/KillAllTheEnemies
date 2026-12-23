-- The gun in first person: the body's own arms and gun are hidden from this client, and a copy of the gun with two
-- arms (sleeves from the character's Shirt) is drawn in front of the camera. Gun and shoulders hang off one frame (the
-- rig) that turns to the aim, lags the look, bobs, leans and lands; the kick and the raise move the gun in the hands.
-- A picture only: shots leave from the head on the server whatever this draws.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local chargeCells = require(script.Parent.Parent.Utils.chargeCells)
local crossbowAction = require(script.Parent.Parent.Utils.crossbowAction)
local harpoonAction = require(script.Parent.Parent.Utils.harpoonAction)
local flareAction = require(script.Parent.Parent.Utils.flareAction)
local frogAction = require(script.Parent.Parent.Utils.frogAction)
local sharkAction = require(script.Parent.Parent.Utils.sharkAction)
local gunAction = require(script.Parent.Parent.Utils.gunAction)
local gunSpin = require(script.Parent.Parent.Utils.gunSpin)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SharkCore = require(ReplicatedStorage.GlobalShared.Core.SharkCore)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

-- Holds whose tool poses itself (Posers).
local POSED_HOLDS: { [TData.TGunHold]: true } = table.freeze({
	Book = true,
	Melee = true,
	Throw = true,
	Cast = true,
	Rock = true,
	Staff = true,
	Cup = true,
	Shoulder = true,
	Guitar = true,
	Whip = true,
	Axe = true,
	Skull = true,
})
-- The view this close to the camera's focus is first person.
local FIRST_PERSON_DISTANCE = 1.2
-- How far off the eye a drink's hand is about, which its arm is sized for, and that arm's length against its thickness.
local DRINK_DEPTH = 2.6
local DRINK_LENGTH = 4.5
local ARM_PARTS = table.freeze({ "Right Arm", "Left Arm" })

type THoldShape = {
	Scale: number,
	Grip: Vector3,
	Right: Vector3,
	Left: Vector3,
	LeftDrop: number,
	LeftSide: number,
	LeftRoll: number,
	Cant: Vector3,
	FocusGrip: Vector3,
	FocusCant: Vector3,
	Back: number,
	Climb: number,
	-- A hold drawn this many times as far from the eye as a gun's (nil: 1), at its own size: its sway, bob and raise
	-- are as many times bigger, so on screen they are a gun's.
	Reach: number?,
	-- Its arms this many times as long as they are thick (nil: Tune.ARM_LENGTH_RATIO), for a hand that reaches far
	-- past its rest.
	ArmLength: number?,
	-- Radians its tip is carried up on top of Cant and FocusCant (nil: 0), as third person's hold (BodyPoseController's
	-- THold): the Shark Launcher's, the way its shark leaves.
	Tilt: number?,
}

-- Per hold: the copy's scale, where the gun's barrel line passes at its right hand's depth (Grip, off the camera:
-- under the eye and a little right, so the barrel runs along the view to just under the crosshair), where each
-- shoulder is (behind and under the camera, so an arm runs forward to its hand and its cut end never shows), the
-- gun's resting cant, and how far the kick pushes back and up. LeftDrop lowers the left hand's point and LeftSide
-- moves it left of the gun's middle, for a hand that carries the gun from under or beside it rather than closing
-- round a grip. LeftRoll turns the left arm about its own length, so a hand cupping from beside shows a corner;
-- negative rolls it inward, its top edge rising toward the gun. FocusGrip and FocusCant are Grip and Cant with the aim
-- held (ViewmodelController.Focus): nearer the middle of the view and squarer to it, the gun braced on its target.
--
-- Heavy is carried low and seen from above and behind: the eye is over the rear grip, which stands up off the back
-- of a minigun and would hide the whole gun from level with it. The barrel line climbs from under the view's bottom
-- edge toward the crosshair, the carry handle and the left arm in view, the right arm under the screen. Its barrels
-- are fat: the muzzle's top stops about one muzzle's width under the crosshair (7% of the screen), and focused it
-- comes to the middle and drops further, never up into the crosshair.
local HOLDS: { [TData.TGunHold]: THoldShape } = table.freeze({
	Rifle = {
		Scale = 0.62,
		Grip = Vector3.new(0.26, -0.4, -0.63),
		Right = Vector3.new(0.2, -1.2, 0.4),
		Left = Vector3.new(-0.64, -0.8, 0.5),
		LeftDrop = 0.13,
		LeftSide = 0.06,
		LeftRoll = 0,
		Cant = Vector3.new(0.05, 0.0, 0.0),
		FocusGrip = Vector3.new(0.12, -0.36, -0.58),
		FocusCant = Vector3.new(0.03, 0.0, 0.0),
		Back = 0.097,
		Climb = 0.05,
	},
	Pistol = {
		Scale = 0.6,
		Grip = Vector3.new(0.34, -0.6, -1.65),
		Right = Vector3.new(0.6, -0.8, 0.3),
		Left = Vector3.new(0.2, -0.9, 0.3),
		LeftDrop = 0.06,
		LeftSide = 0.2,
		LeftRoll = -0.45,
		Cant = Vector3.new(0.06, 0.05, 0.0),
		FocusGrip = Vector3.new(0.18, -0.52, -1.5),
		FocusCant = Vector3.new(0.04, 0.02, 0.0),
		Back = 0.06,
		Climb = 0.09,
	},
	Heavy = {
		Scale = 0.62,
		Grip = Vector3.new(0.42, -1.12, -0.75),
		Right = Vector3.new(0.5, -1.2, 0.3),
		Left = Vector3.new(-0.8, -1.3, 0.3),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.new(0.15, 0.1, 0.0),
		FocusGrip = Vector3.new(0.12, -1.15, -0.7),
		FocusCant = Vector3.new(0.12, 0.02, 0.0),
		Back = 0.06,
		Climb = 0.02,
	},
	Launcher = {
		Scale = 0.75,
		Grip = Vector3.new(0.4, -0.49, -1.2),
		Right = Vector3.new(0.75, -1.2, 0.4),
		Left = Vector3.new(0.1, -1.2, 0.4),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.new(0.03, 0.03, 0.0),
		FocusGrip = Vector3.new(0.26, -0.45, -1.1),
		FocusCant = Vector3.new(0.02, 0.015, 0.0),
		Back = 0.17,
		Climb = 0.07,
	},
	-- A fat cannon on the shoulder (the Laser Cannon): further out and lower on the right than a launcher, so the pack
	-- behind the right hand sits in the bottom right corner instead of beside the eye.
	Cannon = {
		Scale = 0.65,
		Grip = Vector3.new(0.6, -0.78, -2.0),
		Right = Vector3.new(0.95, -1.4, 0.4),
		Left = Vector3.new(0.1, -1.3, 0.4),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.new(0.05, 0.03, 0.0),
		FocusGrip = Vector3.new(0.42, -0.74, -1.9),
		FocusCant = Vector3.new(0.02, 0.015, 0.0),
		Back = 0.04,
		Climb = 0.01,
	},
	-- The Shark Launcher: the Cannon's carry, smaller, lower and further right (Viewmodel.md section 25), its tip up the
	-- way its shark leaves (SharkCore's LAUNCH_DEG). On the Cannon's numbers its cylinder and ram filled the bottom right
	-- and the shark's fin stood at the crosshair.
	Shark = {
		Scale = 0.42,
		Grip = Vector3.new(0.8, -1.14, -2.0),
		Right = Vector3.new(0.95, -1.4, 0.4),
		Left = Vector3.new(0.1, -1.3, 0.4),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.new(0.05, 0.04, 0.0),
		FocusGrip = Vector3.new(0.62, -1.1, -1.95),
		FocusCant = Vector3.new(0.04, 0.02, 0.0),
		Back = 0.05,
		Climb = 0.015,
		Tilt = math.rad(SharkCore.Tune.LAUNCH_DEG),
	},
	-- The Frog Launcher: the Cannon's carry, lower, further right and tipped up (Models.md 74: on the Cannon's numbers
	-- the log's back and its toadstools filled the bottom right with only the toad's hump and eyes over them), so the toad
	-- sitting in its dish shows under the crosshair, its eyes looking out the way it leaps.
	Frog = {
		Scale = 0.55,
		Grip = Vector3.new(0.75, -1.05, -2.0),
		Right = Vector3.new(0.95, -1.4, 0.4),
		Left = Vector3.new(0.1, -1.3, 0.4),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.new(0.05, 0.05, 0.0),
		FocusGrip = Vector3.new(0.55, -1.0, -1.95),
		FocusCant = Vector3.new(0.04, 0.03, 0.0),
		Back = 0.05,
		Climb = 0.015,
		Tilt = math.rad(12),
	},
	-- The Eye Book poses itself (ViewmodelController.Posers): Grip is only where its palm rests, the point the rig turns
	-- about and the depth its arms are sized for. Drawn at its own size where its effects are (Reach: the palm is that
	-- many times as far off as a pistol's grip), its shoulders the Pistol hold's right and the Rifle's left, as far out
	-- again.
	Book = {
		Scale = 1,
		Grip = Vector3.new(1.85, -2.6, -4.4),
		Right = Vector3.new(1.6, -2.14, 0.8),
		Left = Vector3.new(-1.71, -2.14, 1.34),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(1.85, -2.6, -4.4),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Reach = 2.67,
		-- The casting hand reaches to 7.7 studs out, near twice the palm's rest: at 3 times its thickness the left arm's
		-- cut end was on screen in half of a casting run's frames, at 6 in none (measured over the run, lune).
		ArmLength = 6,
	},
	-- The Spatula poses itself (spatulaMotion): Grip is its palm at rest in first person, the right shoulder behind
	-- it under the view, the left one low and out of the view (its hand hangs out of sight).
	Melee = {
		Scale = 1,
		Grip = Vector3.new(1.56, -2.4, -2.52),
		Right = Vector3.new(1.7, -2.4, 0.6),
		Left = Vector3.new(-1.8, -3.2, 0.8),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(1.56, -2.4, -2.52),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Reach = 1.3,
		ArmLength = 5,
	},
	-- The Lightning Staff poses itself (staffMotion): Grip is its palm at rest in first person, low on the right with the
	-- staff standing up out of it, the right shoulder behind it under the view, the left one low and out of the view.
	Staff = {
		Scale = 1,
		Grip = Vector3.new(1.45, -2.1, -2.6),
		Right = Vector3.new(1.7, -2.4, 0.6),
		Left = Vector3.new(-1.8, -3.2, 0.8),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(1.45, -2.1, -2.6),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Reach = 1.3,
		ArmLength = 5,
	},
	-- The Potion Flask poses itself (flaskMotion): Grip is its palm at rest in first person, low on the right and
	-- further out than a gun's (Reach), the right shoulder behind it under the view, the left one low and out of the
	-- view (its hand hangs out of sight).
	Throw = {
		Scale = 1,
		Grip = Vector3.new(1.67, -1.72, -3.6),
		Right = Vector3.new(1.9, -2.6, 0.6),
		Left = Vector3.new(-1.8, -3.2, 0.8),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(1.67, -1.72, -3.6),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Reach = 1.85,
		ArmLength = 5,
	},
	-- The Dice Cup poses itself (diceMotion): Grip is the cup's middle at rest in first person, low on the right and
	-- looked down into, 5.3 studs out (Reach: its copy is drawn at full size, so kept small by distance), the shoulders
	-- as the flask's.
	Cup = {
		Scale = 1,
		Grip = Vector3.new(2.03, -2.73, -5.28),
		Right = Vector3.new(1.9, -2.6, 0.6),
		Left = Vector3.new(-1.8, -3.2, 0.8),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(2.03, -2.73, -5.28),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Reach = 2.7,
		ArmLength = 5,
	},
	-- The Fireball poses itself (fireballMotion): Grip is its palm at rest in first person, low on the right with the
	-- ball floating over it, 6 studs out (Reach: its copy is drawn at full size, so kept small by distance), the
	-- shoulders as the flask's.
	Cast = {
		Scale = 1,
		Grip = Vector3.new(2.665, -2.2, -6),
		Right = Vector3.new(1.9, -2.6, 0.6),
		Left = Vector3.new(-1.8, -3.2, 0.8),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(2.665, -2.2, -6),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Reach = 3.1,
		ArmLength = 5,
	},
	-- The Boulder poses itself (boulderMotion) and its rock is drawn by its effects on the Handle: Grip is the palm at
	-- rest in first person, low on the right, the Fireball's shoulders and reach.
	Rock = {
		Scale = 1,
		Grip = Vector3.new(2.4, -2.6, -5.4),
		Right = Vector3.new(1.9, -2.6, 0.6),
		Left = Vector3.new(-1.8, -3.2, 0.8),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(2.4, -2.6, -5.4),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Reach = 3.1,
		ArmLength = 5,
	},
	-- The Boombox poses itself (boomboxMotion): Grip is the palm under its base at rest in first person, low on the
	-- right 5.6 studs out (Reach: its copy is drawn at full size, so kept small by distance), the box turned to show its
	-- woofers; the shoulders as the flask's.
	Shoulder = {
		Scale = 1,
		Grip = Vector3.new(2.2, -3.0, -5.6),
		Right = Vector3.new(1.9, -2.6, 0.6),
		Left = Vector3.new(-1.8, -3.2, 0.8),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(2.2, -3.0, -5.6),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Reach = 2.9,
		ArmLength = 5,
	},
	-- The Electric Guitar poses itself (guitarMotion): Grip is the strum point at rest in first person, low on the right
	-- 3.6 studs out, the neck rising off to the left and away with the strings' face ahead, as third person carries it
	-- (Reach: its copy is drawn at full size, so kept small by distance). Both hands are on it: the right shoulder far
	-- out to the right at the strings' depth, a little over the strum point, so the strumming forearm comes in from the
	-- side over the body's top edge to the strings, as a strummer's lies along the body's top front edge; from behind the
	-- eye it ran through the body, and from low beyond it the hand came up at the strings from below (both sent back).
	-- The left low and out on the left, so the fretting arm comes in diagonally under the neck and the headstock stays
	-- clear. The arms are long so their cut ends stay out of the view.
	Guitar = {
		Scale = 1,
		Grip = Vector3.new(1.5, -1.55, -3.6),
		Right = Vector3.new(5.5, -1.2, -3.9),
		Left = Vector3.new(-2.4, -4.6, -2.0),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(1.5, -1.55, -3.6),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Reach = 1.9,
		ArmLength = 7,
	},
	-- The Whip poses itself (whipMotion): Grip is its palm at rest in first person, low on the right, the handle turned
	-- in so its coil hangs beside the arm; the shoulders as the Spatula's (its left hand hangs out of the view).
	Whip = {
		Scale = 1,
		Grip = Vector3.new(1.15, -1.1, -2.37),
		Right = Vector3.new(1.7, -2.4, 0.6),
		Left = Vector3.new(-1.8, -3.2, 0.8),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(1.15, -1.1, -2.37),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Reach = 1.3,
		ArmLength = 5,
	},
	-- The Double Axe poses itself (axeMotion): Grip is its right palm at rest in first person, low on the right with the
	-- haft rising across to the head over the corner (Reach: its copy is drawn at full size, so kept small by
	-- distance). Both hands are on it: the right shoulder out and under on the right, the left low on the left, so each
	-- arm comes up from under the view to its grip; long arms, so their cut ends stay out of it.
	Axe = {
		Scale = 1,
		Grip = Vector3.new(1.4, -0.89, -4.04),
		Right = Vector3.new(2.6, -3.0, -0.8),
		Left = Vector3.new(-2.4, -3.8, -1.2),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(1.4, -0.89, -4.04),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Reach = 2.1,
		ArmLength = 7,
	},
	-- The Skull Staff poses itself (skullStaffMotion): Grip is its palm at rest in first person, just under the bottom
	-- right of the view with the staff standing up out of it to the skull right of the crosshair (Reach: its copy is
	-- drawn at full size, so kept small by distance). The right shoulder under and behind the palm, the left low and out
	-- of the view; long arms, so their cut ends stay out of it.
	Skull = {
		Scale = 1,
		Grip = Vector3.new(2.7, -4.3, -5.4),
		Right = Vector3.new(3.2, -5.2, -1.4),
		Left = Vector3.new(-2.4, -4.6, -1.2),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(2.7, -4.3, -5.4),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Reach = 2.5,
		ArmLength = 7,
	},
})

local Tune = table.freeze({
	-- An arm is one block of a fixed size, a BeACastleLord arm (a Minecraft arm, 4 x 12 units, 0.64 studs across at
	-- its guns' 1.5 studs and FOV 90): ARM_THICKNESS across a stud of its hand's depth at the hold's rest, so every
	-- arm of every hold is the same on screen at its hand at our FOV 70, and ARM_LENGTH_RATIO times as long. It hangs
	-- off the hand toward its shoulder, which only gives it a direction: running back toward the eye, its cut end
	-- leaves the view under it.
	ARM_THICKNESS = 0.3,
	ARM_LENGTH_RATIO = 3,
	-- The arm the holds' grips were placed for: this thick, its hand end this far past the hand point (both times a
	-- hold's Reach). A thicker arm keeps that hand end and stands off the barrel's line by its extra half, so its
	-- face toward the gun is where that one's was and each hand still lands on its grip.
	PLACED_ARM_THICKNESS = 0.3,
	PLACED_ARM_REACH = 0.1,
	-- A spring stepped over more than this flies off (the first frame back from an unfocused window).
	MAX_DT = 1 / 30,
	-- Closer than CONVERGE the rig points along the view; the turn to the target comes in over the same distance
	-- again, so a body walking through it never snaps the gun.
	CONVERGE = 8,
	-- The rig turns to the aim about a point this far behind the grip (the wrists), at most this far, at this rate.
	-- Turned about the chest instead, a free cursor at the screen's edge carried the gun off the screen.
	AIM_PIVOT_BEHIND = 0.35,
	AIM_SHOULDER_SHARE = 0.3,
	AIM_YAW_MAX = math.rad(40),
	AIM_PITCH_MAX = math.rad(35),
	AIM_RATE = 16,
	RAISE_TIME = 0.3,
	RAISE_DROP = 0.55,
	RAISE_TILT = 0.5,
	RAISE_ROLL = 0.35,
	-- How far the raise carries past the hold before it settles (the easing's back term).
	RAISE_OVERSHOOT = 1.4,
	-- A bought upgrade comes up slower, from lower and the right, rolling once round its barrel; it is the first view
	-- built within FLOURISH_WINDOW of Flourish (the new Tool replicates a little after the server's word).
	FLOURISH_TIME = 0.62,
	FLOURISH_DROP = 0.85,
	FLOURISH_SIDE = 0.38,
	FLOURISH_SPIN = math.pi * 2,
	FLOURISH_WINDOW = 1,
	FLOURISH_TAKEOVER = 0.5,
	-- The look sway is a spring kicked by each frame's turn: it trails the view and swings a little past rest when
	-- the turn stops. A steady turn of 1 rad/s holds it SWAY_IMPULSE / SWAY_FREQUENCY ^ 2 off rest.
	SWAY_IMPULSE = 1.6,
	SWAY_FREQUENCY = 10,
	SWAY_DAMPING = 0.6,
	SWAY_TURN_MAX = 0.12,
	SWAY_MAX = 0.1,
	SWAY_MOVE = 0.55,
	SWAY_ROLL = 0.9,
	-- Walking leans the rig: off the way it strafes, back and down as it runs forward.
	LEAN_RATE = 7,
	LEAN_SIDE = 0.02,
	LEAN_ROLL = 0.04,
	LEAN_BACK = 0.035,
	LEAN_DROP = 0.012,
	-- BOB_STRIDE is the camera's own step rate (CameraController's ViewMotion.BobFrequency): at any other rate the
	-- gun's bob beats against the view's and the hands shake.
	BOB_SIDE = 0.012,
	BOB_LIFT = 0.012,
	BOB_ROLL = 0.008,
	BOB_YAW = 0.004,
	BOB_STRIDE = 0.4,
	BOB_FULL_SPEED = 16,
	BOB_RATE = 8,
	-- Two rates that never line up, so the idle hold drifts in a loop instead of pumping up and down.
	BREATH_LIFT = 0.006,
	BREATH_SIDE = 0.004,
	BREATH_ROLL = 0.008,
	BREATH_RATE = 1.6,
	BREATH_SIDE_RATIO = 0.63,
	KICK_IMPULSE = 40,
	KICK_STIFFNESS = 320,
	KICK_DAMPING = 26,
	KICK_ROLL = 0.05,
	KICK_YAW = 0.03,
	-- Share of the kick's push back that also lifts the gun.
	KICK_LIFT = 0.4,
	KICK_TWIST_RATE = 10,
	LAND_DROP = 0.06,
	LAND_STIFFNESS = 140,
	LAND_DAMPING = 14,
	LAND_FALL_MAX = 60,
	-- Leaving the floor upward dips the gun (the view rises, the gun trails it); in the air it floats against the
	-- fall; the dip and the float tip the muzzle with them.
	-- Slower than JUMP_MIN_SPEED upward it is a step or a bump under the feet, not a jump.
	JUMP_DROP = 1.2,
	JUMP_MIN_SPEED = 20,
	AIR_FLOAT = 0.0015,
	AIR_FLOAT_MAX = 0.05,
	AIR_RATE = 6,
	LAND_PITCH = 0.8,
})

-- One of the copy's moving pieces (GunsCore.PIECES): its parts run to `Last` in the view's list, from the piece
-- before it. `Frame` is its travel's Pivot in the Handle's space; the travel itself is the copy's own
-- (gunAction.Travel), since the copy is scaled.
type TViewPiece = {
	Name: string,
	IsSpin: boolean,
	IsCrystal: boolean,
	-- One of the Hand Crossbow's, posed by crossbowAction off the held tool's own (Shift), its place scaled to the copy;
	-- or one of the Harpoon Gun's, posed by harpoonAction the same way.
	IsCrossbow: boolean,
	IsHarpoon: boolean,
	-- One of the Flare Gun's, posed by flareAction the same way (the shell rides the barrel's drop).
	IsFlare: boolean,
	-- One of the Shark Launcher's, posed by sharkAction the same way (the jaw and tail ride the shark).
	IsShark: boolean,
	-- One of the Frog Launcher's, posed by frogAction the same way (the jaw rides the toad).
	IsFrog: boolean,
	-- A self-posing tool's piece its own controller moves on its Weld (the Dice Cup's dice, the Boombox's cones): its
	-- parts stay where their mirrors put them, never on the gun's travel.
	IsWelded: boolean,
	-- Hidden, as last written: a launcher's rocket that has flown (gunAction.IsGone).
	IsGone: boolean,
	-- Its Transparency, as last written: the crossbow's bolt flown, then fading in (crossbowAction.Shift).
	Fade: number,
	Last: number,
	Frame: CFrame,
	Unframe: CFrame,
	Slide: Vector3,
	Turn: number,
}

-- A copy's part following the held tool's own (a tool that poses itself): on its Weld off the Handle (its C1 never
-- moves, so its inverse is kept), as transparent, as lit and as grown (the Potion Flask's big flask) as its source, at
-- the copy's own size; the last values written, so only a change is written.
type TMirror = {
	Source: BasePart,
	Weld: Weld?,
	-- The inverse of the Weld's C1, at the tool's unit size (the copy's: a held tool is grown with its holder's body).
	Unweld: CFrame,
	Transparency: number,
	Surface: SurfaceAppearance?,
	SourceSurface: SurfaceAppearance?,
	Strength: number,
	Tint: Color3,
	-- The source's Size last seen, and the copy's size over it as the copy was built.
	SourceSize: Vector3,
	SizeRatio: number,
}

type TView = {
	Tool: Tool,
	Model: Model,
	Parts: { BasePart },
	Offsets: { CFrame },
	-- A tool that poses itself (ViewmodelController.Posers): one per part, nil for a gun.
	Mirrors: { TMirror }?,
	-- A tool that poses itself and bends (the Whip's lash): each of the copy's Bones beside the held tool's, whose
	-- Transform it takes each frame.
	Bones: { { Source: Bone, Copy: Bone } },
	-- The hold whose Poser draws it.
	PoseHold: TData.TGunHold,
	Reach: number,
	-- The Handle where it was drawn this frame.
	HandleFrame: CFrame,
	-- Parts up to this index stay on the Handle; each moving piece's follow it, piece after piece. A piece is placed
	-- by the held tool's own state: its travel from gunAction, its turn from gunSpin.
	Fixed: number,
	Pieces: { TViewPiece },
	-- Each moving piece's mesh in the copy, by its piece's name (GetPiece).
	PieceBodies: { [string]: BasePart },
	-- The piece the left hand holds and goes with (TGun.LeftHandOn), as an index into Pieces; 0 for none.
	LeftPiece: number,
	-- A gun's charge windows (BlockyPack's `cells`, the Shark Launcher's), each with the held tool's own and the
	-- Transparency last written: lit as the held one is. A tool that poses itself has its own in Mirrors.
	Cells: { { Source: BasePart, Copy: BasePart, Fade: number } },
	-- The gun's glow (gunSpin): the copy's SurfaceAppearances and the strength last written to them.
	Surfaces: { SurfaceAppearance },
	Strength: number,
	Muzzle: Attachment?,
	Hold: THoldShape,
	-- Where each hand closes, in the Handle's space, and the Handle off the point the hold's Grip places: on the
	-- barrel's axis (TGun.Barrel) at the right hand's depth. So every gun sits at the same depth by its own grip,
	-- and its barrel on the same line whatever hangs under it or stands on top.
	Mount: CFrame,
	-- The hold's cant (at rest and focused) and the left arm's roll as rotations, and the point the rig turns to the
	-- aim about.
	Cant: CFrame,
	FocusCant: CFrame,
	LeftRoll: CFrame,
	Pivot: Vector3,
	RightHand: Vector3,
	LeftHand: Vector3,
	-- The arms' length, how far each hand end sits past its hand point, how far each stands off the barrel's line
	-- past the placed arm, and for a gun the way off that line from each hand, in the Handle's space.
	RightLength: number,
	LeftLength: number,
	ArmReach: number,
	RightShift: number,
	LeftShift: number,
	RightAway: Vector3,
	LeftAway: Vector3,
	RightArm: BasePart?,
	LeftArm: BasePart?,
}

local ViewmodelController = {}

-- What this player is drinking, in the view's space: its left palm, the shoulder that arm comes from and how much of the arm is the
-- drink's (nil and 0: nothing).
ViewmodelController.DrinkOf = nil :: (() -> (Vector3?, Vector3?, number))?

-- Where the gun points (WeaponController sets it every frame it is armed).
ViewmodelController.Target = nil :: Vector3?
-- Drawn this frame: the body's arms and gun are hidden and the copy is shown.
ViewmodelController.IsActive = false
-- How far the aim is held, 0 to 1 (WeaponController sets it while it moves): the gun goes from its hold's Grip and
-- Cant to its FocusGrip and FocusCant.
ViewmodelController.Focus = 0
-- Each hold whose tool poses itself (EyeBookController's "Book", SpatulaController's "Melee"): its Handle's frame and
-- each hand's point this frame, in the view's space (+X right, +Y up, -Z ahead of the eye), or nil before it has a
-- pose. The copy then follows the held tool's own Welds, fades and glow instead of the hold's grips.
ViewmodelController.Posers = {} :: { [TData.TGunHold]: (tool: Tool) -> (CFrame?, Vector3?, Vector3?) }
-- Each self-posed hold whose tool bends on its Bones (WhipController's "Whip"): called with the held tool and the
-- copy's Handle frame (world) this frame, just before the copy takes the held tool's bones, so a bend that depends
-- on where the tool is drawn (the lash on the floor) is worked out for exactly this frame.
ViewmodelController.Benders = {} :: { [TData.TGunHold]: (tool: Tool, handle: CFrame) -> () }

local SWAY_STIFFNESS = Tune.SWAY_FREQUENCY * Tune.SWAY_FREQUENCY
local SWAY_DRAG = 2 * Tune.SWAY_DAMPING * Tune.SWAY_FREQUENCY

local random = Random.new()
local view: TView? = nil
local hiddenTool: Tool? = nil
local selfCharacter: Model? = nil
local selfHumanoid: Humanoid? = nil
local selfRoot: BasePart? = nil
-- The head carries the PlayerModule's first-person fade of the whole body.
local selfHead: BasePart? = nil
local raise = 1
-- os.clock of the last Flourish, and whether the view on screen is coming up with one.
local flourishAt = -math.huge
local isFlourishing = false
-- Yaw and pitch, radians: the rig's turn to the aim, and the look sway's spring.
local aim = Vector2.zero
local sway, swayVelocity = Vector2.zero, Vector2.zero
-- Strafe and forward speed as shares of full speed, eased.
local lean = Vector2.zero
local stride, bobAmount = 0, 0
local kick, kickVelocity = 0, 0
-- A shot's own yaw and roll, picked per shot and let go.
local twist = Vector2.zero
local land, landVelocity = 0, 0
local isAirborne = false
local fallSpeed, float = 0, 0
local lastCamera: CFrame? = nil
-- BulkMoveTo's lists, sized once per view and rewritten in place every frame.
local movedParts: { BasePart } = {}
local movedFrames: { CFrame } = {}

function ViewmodelController.Kick(scale: number)
	kickVelocity += Tune.KICK_IMPULSE * scale
	twist = Vector2.new(random:NextNumber(-1, 1) * Tune.KICK_YAW, random:NextNumber(-1, 1) * Tune.KICK_ROLL) * scale
end

-- The next gun drawn comes up with the upgrade's flourish rather than the plain raise. The new Tool and the server's
-- word arrive in either order, so a view still in its first moments of raising takes it over from the start.
function ViewmodelController.Flourish()
	if view and raise < Tune.FLOURISH_TAKEOVER then
		raise = 0
		isFlourishing = true
		return
	end

	flourishAt = os.clock()
end

-- The copy's muzzle while it is drawn, for tracers that leave the gun the player sees.
function ViewmodelController.GetMuzzle(): Attachment?
	local current = view
	return if ViewmodelController.IsActive and current then current.Muzzle else nil
end

-- The copy's Handle where it was last drawn, while it is: for effects that leave the tool the player sees.
function ViewmodelController.GetHandle(): CFrame?
	local current = view
	return if ViewmodelController.IsActive and current then current.HandleFrame else nil
end

-- The copy's Handle part while it is drawn, for effects that ride the tool the player sees.
function ViewmodelController.GetHandlePart(): BasePart?
	local current = view
	return if ViewmodelController.IsActive and current then current.Model.PrimaryPart else nil
end

-- The copy's mesh of the moving piece `name` (GunsCore.PIECES: the Shark Launcher's `Shark`, or `SharkBlack` while the
-- giant is in the channel), while first person is drawn: for an effect that leaves it, from where and how big the player
-- sees it (sharkFx). Its Transparency is the held piece's, written the frame it changes.
function ViewmodelController.GetPiece(name: string): BasePart?
	local current = view
	return if ViewmodelController.IsActive and current then current.PieceBodies[name] else nil
end

local function quiet(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
end

local function strip(root: Instance)
	for _, item in root:GetDescendants() do
		if item:IsA("JointInstance") or item:IsA("WeldConstraint") or item:IsA("Sound") then item:Destroy() end
	end
end

local function buildArm(character: Model, name: string, size: Vector3, parent: Model): BasePart?
	local source = character:FindFirstChild(name)
	if not source or not source:IsA("BasePart") then return nil end
	local arm = source:Clone()
	strip(arm)
	quiet(arm)
	for _, item in arm:GetChildren() do
		if item:IsA("Attachment") then item:Destroy() end
	end

	arm.Size = size
	arm.LocalTransparencyModifier = 0
	arm.Parent = parent
	return arm
end

-- Each Bone of `source` against its twin in `copy`, a clone of it (a clone keeps its children's order), into `into`.
local function pairBones(source: Instance, copy: Instance, into: { { Source: Bone, Copy: Bone } })
	local copyChildren = copy:GetChildren()
	for index, child in source:GetChildren() do
		local twin = copyChildren[index]
		if not twin or twin.Name ~= child.Name then continue end
		if child:IsA("Bone") and twin:IsA("Bone") then into[#into + 1] = { Source = child, Copy = twin } end
		pairBones(child, twin, into)
	end
end

-- Each part of `source` against its twin in `copy`, a clone of it (a clone keeps its children's order), into
-- `into` as copy -> source.
local function pairParts(source: Instance, copy: Instance, into: { [BasePart]: BasePart })
	local copyChildren = copy:GetChildren()
	for index, child in source:GetChildren() do
		local twin = copyChildren[index]
		if not twin or twin.Name ~= child.Name then continue end
		if child:IsA("BasePart") and twin:IsA("BasePart") then into[twin] = child end
		pairParts(child, twin, into)
	end
end

-- Each of the copy's parts on its source's Weld off the held tool's Handle, with its source's SurfaceAppearance.
local function mirrorsOf(tool: Tool, parts: { BasePart }, sourceOf: { [BasePart]: BasePart }): { TMirror }
	local weldOf: { [BasePart]: Weld } = {}
	local handle = tool:FindFirstChild("Handle")
	for _, weld in if handle then handle:GetChildren() else {} do
		if weld:IsA("Weld") and weld.Part1 then weldOf[weld.Part1 :: BasePart] = weld end
	end

	local shrink = 1 / bodyFit.Unit(tool)
	local mirrors = table.create(#parts)
	for index, part in parts do
		local source = sourceOf[part] or part
		local weld = weldOf[source]
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		mirrors[index] = {
			Source = source,
			Weld = weld,
			Unweld = if weld then bodyFit.Sized(weld.C1:Inverse(), shrink) else CFrame.identity,
			Transparency = part.Transparency,
			Surface = surface,
			SourceSurface = source:FindFirstChildOfClass("SurfaceAppearance"),
			Strength = if surface then surface.EmissiveStrength else 0,
			Tint = if surface then surface.EmissiveTint else Color3.new(),
			SourceSize = source.Size,
			SizeRatio = if source.Size.X > 0 then part.Size.X / source.Size.X else 1,
		}
	end
	return mirrors
end

-- A gun's charge windows in the copy `model` beside `tool`'s own, by their number.
local function cellsOf(tool: Tool, model: Model): { { Source: BasePart, Copy: BasePart, Fade: number } }
	local sources = chargeCells.Of(tool)
	local cells = {}
	for index, copy in chargeCells.Under(model) do
		local source = sources[index]
		if source then cells[#cells + 1] = { Source = source, Copy = copy, Fade = copy.Transparency } end
	end
	return cells
end

local function build(character: Model, tool: Tool): TView?
	local handle = tool:FindFirstChild("Handle")
	local gun = GunsCore.FromToolName(tool.Name)
	if not handle or not handle:IsA("BasePart") or not gun then return nil end

	local hold = HOLDS[gun.Hold]
	local model = Instance.new("Model")
	model.Name = "Viewmodel"
	local copy = wornLooks.CloneTool(tool)
	local sourceOf: { [BasePart]: BasePart }? = if POSED_HOLDS[gun.Hold] then {} else nil
	local bones = {}
	if sourceOf then
		pairParts(tool, copy, sourceOf)
		pairBones(tool, copy, bones)
		-- A held tool's model is drawn outside it (wornLooks): CloneTool put a copy of it in the copy, paired apart.
		local held, copied = wornLooks.ModelOf(tool), copy:FindFirstChild("Model")
		if held and copied and held.Parent ~= tool then
			pairParts(held, copied, sourceOf)
			pairBones(held, copied, bones)
		end
	end
	strip(copy)
	for _, child in copy:GetChildren() do
		child.Parent = model
	end

	copy:Destroy()
	local copyHandle = model:FindFirstChild("Handle") :: BasePart
	model.PrimaryPart = copyHandle
	-- The copy is drawn at the tool's own size, whatever body holds it: a held tool is grown with its holder's body (a
	-- class's size, an ultimate's), and the view's hands and poses are an avatar's.
	model:ScaleTo(hold.Scale / bodyFit.Unit(tool))

	-- Each moving piece's parts go after the fixed ones, piece by piece, so placing a piece is one more loop rather
	-- than a test per part.
	local pieceModels: { Model } = {}
	local pieceParts: { { BasePart } } = {}
	for _, name in GunsCore.PIECES do
		local piece = model:FindFirstChild(name, true)
		if not (piece and piece:IsA("Model") and piece.PrimaryPart) then continue end
		pieceModels[#pieceModels + 1] = piece
		pieceParts[#pieceParts + 1] = {}
	end

	local parts = {}
	local surfaces = {}
	for _, part in model:GetDescendants() do
		-- Only a surface with a mask glows (gunSpin heats the same ones).
		if part:IsA("SurfaceAppearance") and part.EmissiveMaskContent ~= Content.none then
			surfaces[#surfaces + 1] = part
		end
		if not part:IsA("BasePart") then continue end
		quiet(part)
		local owned = parts
		for index, piece in pieceModels do
			if part:IsDescendantOf(piece) then owned = pieceParts[index] end
		end
		owned[#owned + 1] = part
	end

	local fixed = #parts
	local pieces: { TViewPiece } = table.create(#pieceModels)
	local pieceBodies: { [string]: BasePart } = {}
	local leftPiece = 0
	for index, piece in pieceModels do
		local body = piece.PrimaryPart :: BasePart
		local pivot, slide, turn = gunAction.Travel(body)
		local frame = copyHandle.CFrame:ToObjectSpace(body.CFrame) * pivot
		table.move(pieceParts[index], 1, #pieceParts[index], #parts + 1, parts)
		pieces[index] = {
			Name = piece.Name,
			IsSpin = piece.Name == "Spin",
			IsCrystal = piece.Name == "Crystal",
			IsCrossbow = crossbowAction.IsPiece(piece.Name),
			IsHarpoon = harpoonAction.IsPiece(piece.Name),
			IsFlare = flareAction.IsPiece(piece.Name),
			-- Both launchers have a `Ram`: the gun's hold says whose.
			IsShark = sharkAction.IsPiece(piece.Name) and gun.Hold ~= "Frog",
			IsFrog = frogAction.IsPiece(piece.Name) and gun.Hold == "Frog",
			IsWelded = sourceOf ~= nil and piece.Name ~= "Spin" and piece.Name ~= "Crystal",
			IsGone = false,
			-- A shark piece's first fade is always written: the copy may be cloned with either colour shown.
			Fade = if sharkAction.IsPiece(piece.Name) or frogAction.IsPiece(piece.Name) then -1 else 0,
			Last = #parts,
			Frame = frame,
			Unframe = frame:Inverse(),
			Slide = slide,
			Turn = turn,
		}
		pieceBodies[piece.Name] = body
		if piece.Name == gun.LeftHandOn then leftPiece = index end
	end

	local offsets = table.create(#parts)
	for index, part in parts do
		offsets[index] = copyHandle.CFrame:ToObjectSpace(part.CFrame)
	end

	-- Measured before the arms and the Humanoid go in, so the box is the gun's alone.
	local grips = gunGrips(gun, copyHandle, model)

	-- A Humanoid so the cloned Shirt dresses the arms, in a model of the arms alone: every part of a model holding a
	-- Humanoid is drawn as one cluster that a glow write on any of them rebuilds (VFX.md 76), and the gun's glow moves.
	local arms = Instance.new("Model")
	arms.Name = "Arms"
	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.RequiresNeck = false
	humanoid.Parent = arms
	for _, className in { "Shirt", "BodyColors" } do
		local found = character:FindFirstChildOfClass(className)
		if found then found:Clone().Parent = arms end
	end
	arms.Parent = model

	local muzzle = (copyHandle:FindFirstChild("Muzzle") or copyHandle:FindFirstChild("Tip")) :: Attachment?
	local rightHand = grips.Right
	local leftHand = grips.Left - Vector3.new(hold.LeftSide, hold.LeftDrop, 0)
	local tilt = hold.Tilt or 0
	local cant = CFrame.Angles(hold.Cant.X + tilt, hold.Cant.Y, hold.Cant.Z)
	local anchor = grips.Barrel
	-- Each arm sized at its hand's depth at rest; a book's hands are its pose's, both about its palm's (Grip).
	local rest = CFrame.new(hold.Grip) * cant
	local isPosed = sourceOf ~= nil
	local rightDepth = if isPosed then -hold.Grip.Z else -(rest * (rightHand - anchor)).Z
	local leftDepth = if isPosed then -hold.Grip.Z else -(rest * (leftHand - anchor)).Z
	local rightThickness = Tune.ARM_THICKNESS * rightDepth
	local leftThickness = Tune.ARM_THICKNESS * leftDepth
	local placed = Tune.PLACED_ARM_THICKNESS * (hold.Reach or 1)
	local lengthRatio = hold.ArmLength or Tune.ARM_LENGTH_RATIO
	local rightArm = buildArm(
		character,
		"Right Arm",
		Vector3.new(rightThickness, rightThickness * lengthRatio, rightThickness),
		arms
	)
	local leftArm =
		buildArm(character, "Left Arm", Vector3.new(leftThickness, leftThickness * lengthRatio, leftThickness), arms)
	model.Parent = Workspace.CurrentCamera

	table.clear(movedParts)
	table.clear(movedFrames)
	for index, part in parts do
		movedParts[index] = part
		movedFrames[index] = CFrame.identity
	end

	if rightArm then
		movedParts[#movedParts + 1] = rightArm
		movedFrames[#movedFrames + 1] = CFrame.identity
	end

	if leftArm then
		movedParts[#movedParts + 1] = leftArm
		movedFrames[#movedFrames + 1] = CFrame.identity
	end

	return {
		Tool = tool,
		Model = model,
		Parts = parts,
		Offsets = offsets,
		Mirrors = if sourceOf then mirrorsOf(tool, parts, sourceOf) else nil,
		Cells = if sourceOf then {} else cellsOf(tool, model),
		Bones = bones,
		PoseHold = gun.Hold,
		Reach = hold.Reach or 1,
		HandleFrame = CFrame.identity,
		Fixed = fixed,
		Pieces = pieces,
		PieceBodies = pieceBodies,
		LeftPiece = leftPiece,
		Surfaces = surfaces,
		Strength = 0,
		Muzzle = muzzle,
		Hold = hold,
		Mount = CFrame.new(-anchor),
		Cant = cant,
		FocusCant = CFrame.Angles(hold.FocusCant.X + tilt, hold.FocusCant.Y, hold.FocusCant.Z),
		LeftRoll = CFrame.Angles(0, hold.LeftRoll, 0),
		Pivot = hold.Grip + Vector3.zAxis * Tune.AIM_PIVOT_BEHIND * (hold.Reach or 1),
		RightHand = rightHand,
		LeftHand = leftHand,
		RightLength = rightThickness * lengthRatio,
		LeftLength = leftThickness * lengthRatio,
		ArmReach = Tune.PLACED_ARM_REACH * (hold.Reach or 1),
		RightShift = (rightThickness - placed) / 2,
		LeftShift = (leftThickness - placed) / 2,
		RightAway = Vector3.new(rightHand.X - anchor.X, rightHand.Y - anchor.Y, 0),
		LeftAway = Vector3.new(leftHand.X - anchor.X, leftHand.Y - anchor.Y, 0),
		RightArm = rightArm,
		LeftArm = leftArm,
	}
end

local function setHidden(character: Model, tool: Tool?, amount: number)
	-- Let go, the arms take the body's fade rather than showing: the camera may still be zoomed in with the rest of
	-- the body hidden, and the PlayerModule writes its fade only when it changes.
	local head = selfHead
	local armAmount = if amount == 0 and head then head.LocalTransparencyModifier else amount
	for _, name in ARM_PARTS do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then part.LocalTransparencyModifier = armAmount end
	end

	if not tool then return end
	for _, part in wornLooks.ToolDescendants(tool) do
		if part:IsA("BasePart") then part.LocalTransparencyModifier = amount end
	end
end

local function release()
	local tool = hiddenTool
	if tool and tool.Parent then setHidden(tool.Parent :: Model, tool, 0) end
	hiddenTool = nil
	local current = view
	view = nil
	if current then current.Model:Destroy() end
end

-- An arm's block (`length` long): its hand end `reach` past `hand`, lying toward `shoulder`, moved `shift` off the
-- held thing along `away` (across the arm), its faces square to `frame` and then turned by `roll` about its length.
local function armFrame(
	hand: Vector3,
	shoulder: Vector3,
	length: number,
	reach: number,
	away: Vector3,
	shift: number,
	frame: CFrame,
	roll: CFrame
): CFrame
	local along = shoulder - hand
	local span = along.Magnitude
	local up = if span > 1e-3 then along / span else frame.UpVector
	local across = away - up * up:Dot(away)
	local offset = if across.Magnitude > 1e-3 then across.Unit * shift else Vector3.zero
	local flat = frame.RightVector - up * up:Dot(frame.RightVector)
	local side = if flat.Magnitude > 1e-3 then flat.Unit else frame.UpVector
	return CFrame.fromMatrix(hand + up * (length / 2 - reach) + offset, side, up) * roll
end

-- The look sway: each frame's turn kicks the spring, which trails the view and swings back past rest. `aimed` is the
-- view before its bob, recoil and shake: fed those, the spring rattles the gun against every step and shot.
local function stepSway(aimed: CFrame, dt: number)
	local last = lastCamera
	lastCamera = aimed
	if last then
		local pitch, yaw = last.Rotation:ToObjectSpace(aimed.Rotation):ToEulerAnglesYXZ()
		local max = Tune.SWAY_TURN_MAX
		swayVelocity += Vector2.new(math.clamp(-yaw, -max, max), math.clamp(-pitch, -max, max)) * Tune.SWAY_IMPULSE
	end

	swayVelocity += (sway * -SWAY_STIFFNESS - swayVelocity * SWAY_DRAG) * dt
	sway += swayVelocity * dt
end

-- The walk: the bob's stride and strength, and the lean off the body's speed in the view's own axes.
local function stepWalk(base: CFrame, velocity: Vector3, isGrounded: boolean, dt: number)
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = flat.Magnitude
	local wanted = if isGrounded then math.clamp(speed / Tune.BOB_FULL_SPEED, 0, 1) else 0
	bobAmount += (wanted - bobAmount) * (1 - math.exp(-Tune.BOB_RATE * dt))
	stride += dt * speed * Tune.BOB_STRIDE

	-- A shove (a blast, a knockback) is faster than any walk: the lean stops at a full walk's.
	local moved = base:VectorToObjectSpace(flat) / math.max(speed, Tune.BOB_FULL_SPEED)
	lean = lean:Lerp(Vector2.new(moved.X, -moved.Z), 1 - math.exp(-Tune.LEAN_RATE * dt))
end

-- Leaving the floor and coming back to it kick one spring; between them the gun floats against the fall. The fall's
-- speed is kept from the air: by the frame the floor is under the feet again it is already zero.
local function stepLand(velocity: Vector3, isGrounded: boolean, dt: number)
	if isGrounded and isAirborne then
		landVelocity -= fallSpeed * Tune.LAND_DROP
		fallSpeed = 0
	elseif not isGrounded and not isAirborne and velocity.Y > Tune.JUMP_MIN_SPEED then
		landVelocity -= Tune.JUMP_DROP
	end

	isAirborne = not isGrounded
	if isAirborne then fallSpeed = math.clamp(-velocity.Y, fallSpeed, Tune.LAND_FALL_MAX) end
	landVelocity += (-land * Tune.LAND_STIFFNESS - landVelocity * Tune.LAND_DAMPING) * dt
	land += landVelocity * dt

	local wanted = if isAirborne
		then math.clamp(-velocity.Y * Tune.AIR_FLOAT, -Tune.AIR_FLOAT_MAX, Tune.AIR_FLOAT_MAX)
		else 0
	float += (wanted - float) * (1 - math.exp(-Tune.AIR_RATE * dt))
end

-- The rig's turn to the target, as yaw and pitch off the view: none up close, where the gun would cross the screen.
local function stepAim(base: CFrame, grip: Vector3, dt: number)
	local wanted = Vector2.zero
	local target = ViewmodelController.Target
	if target then
		local toTarget = base:PointToObjectSpace(target) - grip
		local distance = toTarget.Magnitude
		local share = math.clamp(distance / Tune.CONVERGE - 1, 0, 1)
		if share > 0 then
			local yaw = math.atan2(-toTarget.X, -toTarget.Z)
			local pitch = math.asin(toTarget.Y / distance)
			wanted = Vector2.new(
				math.clamp(yaw, -Tune.AIM_YAW_MAX, Tune.AIM_YAW_MAX),
				math.clamp(pitch, -Tune.AIM_PITCH_MAX, Tune.AIM_PITCH_MAX)
			) * share
		end
	end

	aim = aim:Lerp(wanted, 1 - math.exp(-Tune.AIM_RATE * dt))
end

-- A self-posing tool's copy on the held tool's own Welds (the rest, the Handle, where it was built), as transparent and
-- as lit (and in the colour) as the held one.
-- `shrink` brings the held tool's own Welds (grown with its holder's body) back to the copy's unit size.
local function placeMirrors(
	mirrors: { TMirror },
	parts: { BasePart },
	offsets: { CFrame },
	handle: CFrame,
	shrink: number
)
	for index, mirror in mirrors do
		local weld = mirror.Weld
		movedFrames[index] = if weld
			then handle * bodyFit.Sized(weld.C0, shrink) * mirror.Unweld
			else handle * offsets[index]
		local source = mirror.Source
		local transparency = source.Transparency
		if transparency ~= mirror.Transparency then
			mirror.Transparency = transparency
			parts[index].Transparency = transparency
		end
		local size = source.Size
		if size ~= mirror.SourceSize then
			mirror.SourceSize = size
			parts[index].Size = size * mirror.SizeRatio
		end
		local surface, sourceSurface = mirror.Surface, mirror.SourceSurface
		if not surface or not sourceSurface then continue end
		local strength = sourceSurface.EmissiveStrength
		if strength ~= mirror.Strength then
			mirror.Strength = strength
			surface.EmissiveStrength = strength
		end
		-- The book's glow takes its charge's colour (EyeBookController).
		local tint = sourceSurface.EmissiveTint
		if tint ~= mirror.Tint then
			mirror.Tint = tint
			surface.EmissiveTint = tint
		end
	end
end

local function place(current: TView, camera: Camera, root: BasePart, humanoid: Humanoid, frameDt: number)
	local dt = math.min(frameDt, Tune.MAX_DT)
	local base = camera.CFrame
	local hold = current.Hold
	local now = os.clock()
	local velocity = root.AssemblyLinearVelocity
	local isGrounded = humanoid.FloorMaterial ~= Enum.Material.Air

	stepSway(CameraController.AimCFrame, dt)
	stepWalk(base, velocity, isGrounded, dt)
	stepLand(velocity, isGrounded, dt)
	stepAim(base, hold.Grip, dt)
	kickVelocity += (-kick * Tune.KICK_STIFFNESS - kickVelocity * Tune.KICK_DAMPING) * dt
	kick += kickVelocity * dt
	twist *= math.exp(-Tune.KICK_TWIST_RATE * dt)
	raise = math.min(1, raise + dt / (if isFlourishing then Tune.FLOURISH_TIME else Tune.RAISE_TIME))

	-- The rig: the view, shifted by what the body does, then turned about the wrists. The gun takes the whole turn
	-- to the aim; the shoulders are the body's, so they take a share of it and the arms swing after the gun
	-- without sweeping across the screen.
	local swayX = math.clamp(sway.X, -Tune.SWAY_MAX, Tune.SWAY_MAX)
	local swayY = math.clamp(sway.Y, -Tune.SWAY_MAX, Tune.SWAY_MAX)
	local step = math.sin(stride) * bobAmount
	local breath = now * Tune.BREATH_RATE
	local drift = math.sin(breath * Tune.BREATH_SIDE_RATIO) * (1 - bobAmount)
	local heave = land + float
	local offset = Vector3.new(
		step * Tune.BOB_SIDE + drift * Tune.BREATH_SIDE + swayX * Tune.SWAY_MOVE - lean.X * Tune.LEAN_SIDE,
		math.sin(stride * 2) * Tune.BOB_LIFT * bobAmount
			+ math.sin(breath) * Tune.BREATH_LIFT
			+ swayY * Tune.SWAY_MOVE
			- math.abs(lean.Y) * Tune.LEAN_DROP
			+ heave,
		lean.Y * Tune.LEAN_BACK
	)
	offset *= current.Reach
	local pivot = current.Pivot
	local pitch = swayY + heave * Tune.LAND_PITCH
	local yaw = swayX + step * Tune.BOB_YAW
	local roll = step * Tune.BOB_ROLL + drift * Tune.BREATH_ROLL + lean.X * Tune.LEAN_ROLL - swayX * Tune.SWAY_ROLL
	local carried = base * CFrame.new(offset) * CFrame.new(pivot)
	local unpivot = CFrame.new(-pivot)
	local rig = carried * CFrame.fromEulerAnglesYXZ(pitch + aim.Y, yaw + aim.X, roll) * unpivot
	local shoulders = carried
		* CFrame.fromEulerAnglesYXZ(
			pitch + aim.Y * Tune.AIM_SHOULDER_SHARE,
			yaw + aim.X * Tune.AIM_SHOULDER_SHARE,
			roll
		)
		* unpivot

	-- The gun in the hands: the raise brings it up from below (a plain one carries a little past the hold and
	-- settles), the kick shoves it back and tips it up about the grip.
	local back = 1 - raise
	local left = if isFlourishing
		then back ^ 3
		else (Tune.RAISE_OVERSHOOT + 1) * back ^ 3 - Tune.RAISE_OVERSHOOT * back ^ 2
	local drop = if isFlourishing then Tune.FLOURISH_DROP else Tune.RAISE_DROP
	local side = if isFlourishing then left * Tune.FLOURISH_SIDE else 0
	local spin = if isFlourishing then left * Tune.FLOURISH_SPIN else left * Tune.RAISE_ROLL
	local shove = kick * hold.Back
	local focus = ViewmodelController.Focus
	local grip = if focus > 0 then hold.Grip:Lerp(hold.FocusGrip, focus) else hold.Grip
	local cant = if focus > 0 then current.Cant:Lerp(current.FocusCant, focus) else current.Cant
	local handle = rig
		* CFrame.new(grip + Vector3.new(side, shove * Tune.KICK_LIFT - left * drop, shove))
		* cant
		* CFrame.Angles(kick * hold.Climb - left * Tune.RAISE_TILT, twist.X, twist.Y + spin)
		* current.Mount
	local tool = current.Tool
	-- What brings a measure of the held tool (grown with its holder's body) back to the copy's unit size.
	local shrink = 1 / bodyFit.Unit(tool)
	local mirrors = current.Mirrors
	local posed, rightAt, leftAt = nil, nil, nil
	local pose = ViewmodelController.Posers[current.PoseHold]
	if mirrors and pose then
		posed, rightAt, leftAt = pose(tool)
	end
	if posed then
		local reach = current.Reach
		handle = rig * CFrame.new(side * reach, -left * drop * reach, 0) * posed * CFrame.Angles(0, 0, spin)
	end
	current.HandleFrame = handle

	local offsets = current.Offsets
	local count = #offsets
	local placed = current.Fixed
	if mirrors then
		placeMirrors(mirrors, current.Parts, offsets, handle, shrink)
		local bend = ViewmodelController.Benders[current.PoseHold]
		if bend then bend(tool, handle) end
		for _, pair in current.Bones do
			pair.Copy.Transform = bodyFit.Sized(pair.Source.Transform, shrink)
		end
	else
		for index = 1, placed do
			movedFrames[index] = handle * offsets[index]
		end
	end

	-- The held tool's own pieces, spin and heat, drawn on the copy: each piece moved in its travel's own frame.
	local angle, strength = gunSpin.Get(tool)
	local leftHandle = handle
	for pieceIndex, piece in current.Pieces do
		local pieceHandle = handle
		if piece.IsWelded then
			placed = piece.Last
			continue
		end
		if piece.IsSpin then
			pieceHandle = handle * piece.Frame * CFrame.Angles(angle, 0, 0) * piece.Unframe
		elseif piece.IsCrystal then
			-- Its pose is at the held tool's size: the copy is scaled.
			local crystalPose = gunSpin.CrystalPose(tool)
			local scaled = CFrame.new(crystalPose.Position * (current.Hold.Scale * shrink)) * crystalPose.Rotation
			pieceHandle = handle * piece.Frame * scaled * piece.Unframe
		elseif piece.IsCrossbow or piece.IsHarpoon or piece.IsFlare or piece.IsShark or piece.IsFrog then
			-- Its place is at the held tool's size: the copy is scaled.
			local shift, fade
			if piece.IsFrog then
				shift, fade = frogAction.Shift(tool, piece.Name)
			elseif piece.IsHarpoon then
				shift, fade = harpoonAction.Shift(tool, piece.Name)
			elseif piece.IsShark then
				shift, fade = sharkAction.Shift(tool, piece.Name)
			elseif piece.IsFlare then
				shift, fade = flareAction.Shift(tool, piece.Name)
			else
				shift, fade = crossbowAction.Shift(tool, piece.Name)
			end
			pieceHandle = handle * (CFrame.new(shift.Position * (current.Hold.Scale * shrink)) * shift.Rotation)
			if fade ~= piece.Fade then
				piece.Fade = fade
				for index = placed + 1, piece.Last do
					current.Parts[index].Transparency = fade
				end
			end
		else
			local amount = gunAction.Amount(tool, piece.Name)
			if amount ~= 0 then
				pieceHandle = handle * piece.Frame * gunAction.Moved(piece.Slide, piece.Turn, amount) * piece.Unframe
			end
			-- Written only when it changes: a launcher's rocket is hidden from its shot until the next is pushed in.
			local isGone = gunAction.IsGone(tool, piece.Name)
			if isGone ~= piece.IsGone then
				piece.IsGone = isGone
				for index = placed + 1, piece.Last do
					current.Parts[index].Transparency = if isGone then 1 else 0
				end
			end
		end
		if pieceIndex == current.LeftPiece then leftHandle = pieceHandle end
		for index = placed + 1, piece.Last do
			movedFrames[index] = pieceHandle * offsets[index]
		end
		placed = piece.Last
	end
	for _, cell in current.Cells do
		local fade = cell.Source.Transparency
		if fade == cell.Fade then continue end
		cell.Fade = fade
		cell.Copy.Transparency = fade
	end
	if not mirrors and strength ~= current.Strength then
		current.Strength = strength
		for _, surface in current.Surfaces do
			surface.EmissiveStrength = strength
		end
	end

	-- The hands are on the gun and the shoulders are not, so a kick slides the arms back under the view instead of
	-- turning them.
	-- Off the barrel's line for a gun; off the Handle for a tool that poses itself.
	if current.RightArm then
		count += 1
		local hand = if rightAt then rig * rightAt else handle * current.RightHand
		movedFrames[count] = armFrame(
			hand,
			shoulders * hold.Right,
			current.RightLength,
			current.ArmReach,
			if posed then hand - handle.Position else handle:VectorToWorldSpace(current.RightAway),
			current.RightShift,
			if posed then rig else handle,
			CFrame.identity
		)
	end

	if current.LeftArm then
		count += 1
		local hand = if leftAt then rig * leftAt else leftHandle * current.LeftHand
		movedFrames[count] = armFrame(
			hand,
			shoulders * hold.Left,
			current.LeftLength,
			current.ArmReach,
			if posed then hand - handle.Position else leftHandle:VectorToWorldSpace(current.LeftAway),
			current.LeftShift,
			if posed then rig else handle,
			current.LeftRoll
		)
	end

	Workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- The left hand on what it drinks (DrinkOf), out of the hold's place by the drink's share. The arm goes to the size every arm has on
-- screen at that depth, or one sized for a tool held far off would fill the view.
local function placeDrink(current: TView, camera: CFrame)
	local arm = current.LeftArm
	local drinkOf = ViewmodelController.DrinkOf
	if not arm or not drinkOf then return end
	local palm, shoulder, share = drinkOf()
	if not palm or not shoulder then share = 0 end
	local length = current.LeftLength
	local thick = length / (current.Hold.ArmLength or Tune.ARM_LENGTH_RATIO)
	local near = Tune.ARM_THICKNESS * DRINK_DEPTH
	local size = thick + (near - thick) * share
	if math.abs(size - arm.Size.X) > 0.005 then
		arm.Size = Vector3.new(size, length + (near * DRINK_LENGTH - length) * share, size)
	end
	if share <= 0 or not palm or not shoulder then return end
	local hand = camera * palm
	local held = armFrame(hand, camera * shoulder, arm.Size.Y, 0.25, Vector3.zero, 0, camera, CFrame.identity)
	arm.CFrame = arm.CFrame:Lerp(held, share)
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	local character = selfCharacter
	local humanoid = selfHumanoid
	local root = selfRoot
	if not character or not humanoid then
		ViewmodelController.IsActive = false
		release()
		return
	end

	-- The view before recoil and shake, to the focus, which no pose moves. To the head, a heavy shot's jolt tipped it
	-- back out of first person for a frame, and the gun was built and raised again on every shot.
	local fromFocus = CameraController.AimCFrame.Position - camera.Focus.Position
	local isFirstPerson = fromFocus.Magnitude < FIRST_PERSON_DISTANCE
	local tool = character:FindFirstChildOfClass("Tool")
	local isArmed = tool ~= nil and tool:FindFirstChild("Handle") ~= nil and humanoid.Health > 0
	ViewmodelController.IsActive = isFirstPerson and isArmed
	if not ViewmodelController.IsActive then
		if hiddenTool or view then release() end
		lastCamera = nil
		return
	end

	-- Hidden once a view, not every frame: nothing else writes the gun's parts (the camera's own fade leaves Tools
	-- alone), and the arms are hidden by it in first person anyway.
	local held = tool :: Tool
	if not view or view.Tool ~= held or not view.Model.Parent then
		release()
		view = build(character, held)
		raise, kick, kickVelocity = 0, 0, 0
		isFlourishing = os.clock() - flourishAt < Tune.FLOURISH_WINDOW
		flourishAt = -math.huge
		hiddenTool = held
		setHidden(character, held, 1)
	end

	local current = view
	if not current or not root then return end
	place(current, camera, root, humanoid, dt)
	placeDrink(current, camera.CFrame)
end

ViewmodelController.OnSelfCharacterAdded = function(character)
	selfCharacter = character
	selfHumanoid = character.Humanoid
	selfRoot = character.HumanoidRootPart
	selfHead = character.Head
end :: TCharacterEvents.OnCharacterAdded

ViewmodelController.OnSelfCharacterRemoving = function()
	selfCharacter = nil
	selfHumanoid = nil
	selfRoot = nil
	selfHead = nil
	ViewmodelController.IsActive = false
	release()
end :: TCharacterEvents.OnCharacterRemoving

ViewmodelController.OnStart = function()
	-- After CameraController, which is bound to the render step and so runs before every PreRender: the gun rides
	-- the view as shown, shake and recoil included.
	RunService.PreRender:Connect(frameLabel("ViewmodelController", step))
end

return Ignis.Register(ViewmodelController)
