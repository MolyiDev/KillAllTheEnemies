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
local slimeBlasterAction = require(script.Parent.Parent.Utils.slimeBlasterAction)
local giantHandsMotion = require(script.Parent.Parent.Utils.giantHandsMotion)
local gunAction = require(script.Parent.Parent.Utils.gunAction)
local gunSpin = require(script.Parent.Parent.Utils.gunSpin)
local viewMotion = require(script.Parent.Parent.Utils.viewMotion)
local swordKind = require(script.Parent.Parent.Utils.meleeKinds.KnightSword)
local maceKind = require(script.Parent.Parent.Utils.meleeKinds.Mace)
local spearKind = require(script.Parent.Parent.Utils.meleeKinds.Spear)
local wholeTool = require(script.Parent.Parent.Utils.wholeTool)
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
	Swing = true,
	Special = true,
	Pair = true,
	Puppet = true,
})
-- The view this close to the camera's focus is first person.
local FIRST_PERSON_DISTANCE = 1.2
-- How far off the eye a drink's hand is about, which its arm is sized for.
local DRINK_DEPTH = 2.6
-- The moving pieces that clear with a scope's `Front`.
local SCOPE_PIECES = table.freeze({ "Bolt", "Barrel" })
local ARM_PARTS = table.freeze({ "Right Arm", "Left Arm" })

type THoldShape = {
	Scale: number,
	Grip: Vector3,
	Right: Vector3,
	Left: Vector3,
	LeftDrop: number,
	LeftSide: number,
	-- Studs the left hand is moved ahead on the gun (nil: 0).
	LeftAhead: number?,
	LeftRoll: number,
	-- Radians the right arm is turned about its own length (nil: 0).
	RightRoll: number?,
	Cant: Vector3,
	FocusGrip: Vector3,
	FocusCant: Vector3,
	-- A gun whose model has iron sights (an attachment `Sight`, the front post's tip) is aimed down them instead of
	-- FocusGrip and FocusCant: the tip on the middle of the view, its back end this many studs from the eye.
	SightReach: number?,
	-- Degrees such a gun is tipped up about that tip (nil: 0, level), for one whose own breech would hide its barrels.
	SightTilt: number?,
	Back: number,
	Climb: number,
	-- A hold drawn this many times as far from the eye as a gun's (nil: 1), at its own size: its sway, bob and raise
	-- are as many times bigger, so on screen they are a gun's.
	Reach: number?,
	-- How far past the grip the hand's end is, in arm widths: 0.5 has the grip in the middle of the fist. Its arms are then at
	-- the gun's scale (nil: sized by depth). Stand moves them off the barrel's line, studs.
	Fist: number?,
	-- Its arms this many times as thick as the gun's scale has them (nil: 1). Never as long: an arm is always the same box.
	Arm: number?,
	-- Studs the right hand is lowered on its grip, so a fist taller than the grip stays under the gun; and moved left of
	-- the gun's middle and ahead (nil: 0). A tool that poses itself takes the three off its own hand.
	RightDrop: number?,
	RightSide: number?,
	RightAhead: number?,
	-- A gun with a scope (a part `Front`): studs the left hand goes down as it is aimed, or it stands in the glass.
	ScopeDrop: number?,
	Stand: number?,
	-- Radians its tip is carried up on top of Cant and FocusCant (nil: 0), as third person's hold (BodyPoseController's
	-- THold): the Shark Launcher's, the way its shark leaves.
	Tilt: number?,
}

-- Per hold: the copy's scale, where the gun's barrel line passes at its right hand's depth (Grip, off the camera:
-- under the eye and a little right, so the barrel runs along the view to just under the crosshair), where each
-- shoulder is (behind and under the camera, so an arm runs forward to its hand and at rest its cut end is under the
-- view), the gun's resting cant, and how far the kick pushes back and up. LeftDrop lowers the left hand's point
-- and LeftSide moves it left of the gun's middle, for a hand that carries the gun from under or beside it rather than
-- closing round a grip. LeftRoll turns the left arm about its own length, so a hand cupping from beside shows a corner;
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
		Grip = Vector3.new(0.5, -1.3, -1.2),
		Right = Vector3.new(1.0, -2.4, -0.3),
		Left = Vector3.new(-1.3, -2.2, -0.5),
		LeftDrop = 0,
		LeftSide = 0.06,
		LeftRoll = 0,
		Cant = Vector3.new(0.17, 0.05, 0),
		FocusGrip = Vector3.new(0.36, -1.25, -1.15),
		FocusCant = Vector3.new(0.15, 0.04, 0),
		Back = 0.06,
		Climb = 0.02,
		Fist = 0.2,
	},
	Launcher = {
		Scale = 0.645,
		Grip = Vector3.new(0.703, -0.745, -1.76),
		Right = Vector3.new(1.5, -1.9, 0.2),
		Left = Vector3.new(-0.3, -2.8, -1.4),
		LeftDrop = 0.12,
		LeftSide = 0.08,
		LeftRoll = -0.45,
		Cant = Vector3.new(0.03, 0.03, 0.0),
		FocusGrip = Vector3.new(0.497, -0.658, -1.588),
		FocusCant = Vector3.new(0.02, 0.015, 0.0),
		SightReach = -0.35,
		Back = 0.17,
		Climb = 0.07,
		Fist = 0.4,
		RightDrop = 0.12,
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
	},
	-- The Electric Guitar poses itself (guitarMotion): Grip is the strum point at rest in first person, low on the right
	-- 3.6 studs out, the neck rising off to the left and away with the strings' face ahead, as third person carries it
	-- (Reach: its copy is drawn at full size, so kept small by distance). Both hands are on it: the right shoulder far
	-- out to the right at the strings' depth, a little over the strum point, so the strumming forearm comes in from the
	-- side over the body's top edge to the strings, as a strummer's lies along the body's top front edge; from behind the
	-- eye it ran through the body, and from low beyond it the hand came up at the strings from below (both sent back).
	-- The left low and out on the left, so the fretting arm comes in diagonally under the neck and the headstock stays
	-- clear.
	Guitar = {
		Scale = 1,
		Grip = Vector3.new(1.5, -1.55, -3.6),
		Right = Vector3.new(5.5, -1.2, -2.4),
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
	},
	-- The Double Axe poses itself (axeMotion, whose hands and shoulders these are at rest: the user's, from the arm
	-- editor). Grip is where its right palm is, at the depth its arms are sized by (Reach: its copy is drawn at full size,
	-- so kept small by distance).
	Axe = {
		Scale = 1,
		Grip = Vector3.new(0.077, -1.206, -3.155),
		Right = Vector3.new(1.3295, -1.8808, 0.0396),
		Left = Vector3.new(-1.2035, -2.2096, -0.7674),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0.4014,
		RightRoll = -1.1694,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(0.077, -1.206, -3.155),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Reach = 2.1,
	},
	-- The Skull Staff poses itself (skullStaffMotion): Grip is its palm at rest in first person, just under the bottom
	-- right of the view with the staff standing up out of it to the skull right of the crosshair (Reach: its copy is
	-- drawn at full size, so kept small by distance). The right shoulder under and behind the palm, the left low and out
	-- of the view.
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
	},
	-- A plain melee weapon poses itself (meleeMotion) and its own keys say how it is held (OWN_HOLDS, meleeKinds): what is
	-- here is only what one with none would have.
	Swing = {
		Scale = 0.5,
		Grip = Vector3.new(0.95, -1, -1.8),
		Right = Vector3.new(0.75, -1.6, 0.78),
		Left = Vector3.new(-0.42, -1.7, 0.1),
		LeftDrop = 0,
		LeftSide = 0,
		LeftRoll = 0,
		Cant = Vector3.zero,
		FocusGrip = Vector3.new(0.95, -1, -1.8),
		FocusCant = Vector3.zero,
		Back = 0,
		Climb = 0,
		Fist = 0.3,
	},
})

-- `base` with what `own` says in its place.
local function like(base: { [string]: any }, own: { [string]: any }): THoldShape
	local hold = table.clone(base)
	for key, value in own do
		hold[key] = value
	end
	return table.freeze(hold) :: any
end

-- A long gun held close, its butt by the eye: the arms come from far behind the hands, so they lie nearly level.
local LONG_GUN = {
	Scale = 0.6,
	Grip = Vector3.new(0.36, -0.5, -0.95),
	Right = Vector3.new(2.6, -2.4, 8),
	LeftRoll = -0.2,
	Cant = Vector3.new(0.05, 0.03, 0),
	FocusGrip = Vector3.new(0.12, -0.36, -0.58),
	FocusCant = Vector3.new(0.03, 0, 0),
	SightReach = 0.05,
	Back = 0.097,
	Climb = 0.05,
	Fist = 0.3,
	Arm = 0.7,
}
-- Both fists on one grip, the forearms straight ahead, seen from above. The left one is tilted, its outer edge up.
local HANDGUN = {
	Scale = 0.6,
	Grip = Vector3.new(0.34, -0.6, -1.65),
	Right = Vector3.new(0.36, -0.874, 8),
	Left = Vector3.new(-1.35, -1, 8),
	LeftRoll = -0.25,
	Cant = Vector3.new(0.06, 0.05, 0),
	FocusGrip = Vector3.new(0.18, -0.52, -1.5),
	FocusCant = Vector3.new(0.04, 0.02, 0),
	SightReach = 1.4,
	Back = 0.06,
	Climb = 0.09,
	Fist = 0.3,
}

-- A weapon's hold of its own over its kind's, by name. Their numbers are the user's own, set by hand in the arm editor
-- (tools/arm_editor): changed there, never here.
local OWN_HOLDS: { [string]: THoldShape } = table.freeze({
	["AK-47"] = like(LONG_GUN, {
		Left = Vector3.new(-4.0363, -2.8805, 8.7556),
		LeftDrop = 0.1708,
		LeftSide = 0.0746,
		LeftAhead = 0.0775,
	}),
	["Assault Rifle"] = like(LONG_GUN, {
		Left = Vector3.new(-4.036, -2.881, 8.756),
		LeftDrop = 0.1802,
		LeftSide = 0.075,
		LeftAhead = 0.0263,
	}),
	SCAR = like(LONG_GUN, {
		Left = Vector3.new(-4.1562, -2.0102, 8.6491),
		LeftDrop = 0.2384,
		LeftSide = 0.0494,
		LeftAhead = 0.04,
		LeftRoll = -0.1745,
		RightDrop = 0.057,
		RightSide = -0.0238,
		RightAhead = 0.0355,
	}),
	SMG = like(LONG_GUN, {
		Left = Vector3.new(-5.5, -2.881, 8.756),
		LeftDrop = 0.069,
		LeftSide = 0.0416,
		LeftAhead = 0.0251,
		LeftRoll = -0.1745,
	}),
	["Machine Gun"] = like(LONG_GUN, {
		Left = Vector3.new(-5.6023, -2.6178, 9.0701),
		LeftDrop = 0.0613,
		LeftSide = 0.0912,
		LeftAhead = 0.0087,
		LeftRoll = -0.1745,
		RightAhead = 0.04,
	}),
	["Pump Shotgun"] = like(LONG_GUN, {
		Left = Vector3.new(-4.036, -2.881, 8.756),
		LeftDrop = 0.2531,
		LeftSide = 0.0755,
		LeftAhead = 0.1047,
		RightDrop = 0.1027,
		RightSide = 0.002,
		RightAhead = -0.0079,
		Arm = 0.8,
	}),
	["Double Barrel"] = like(LONG_GUN, {
		Grip = Vector3.new(0.32, -0.42, -0.57),
		Right = Vector3.new(8.6, -0.7, 3.1),
		Left = Vector3.new(-4.5, -2.881, 8.756),
		LeftDrop = 0.1572,
		LeftSide = 0.0788,
		LeftAhead = 0.1175,
		LeftRoll = 0,
		RightDrop = 0.111,
		Cant = Vector3.new(0.02, 0.05, 0),
		FocusCant = Vector3.new(0, 0, 0),
		SightReach = -0.2,
		SightTilt = 3,
	}),
	["Auto Shotgun"] = like(LONG_GUN, {
		Left = Vector3.new(-4.0363, -2.8805, 8.7556),
		LeftDrop = 0.2,
		LeftSide = 0.09,
		LeftAhead = 0.267,
		RightDrop = 0.06,
	}),
	Sniper = like(LONG_GUN, {
		Left = Vector3.new(-4.036, -2.881, 8.756),
		LeftDrop = 0.1832,
		LeftSide = 0.0597,
		LeftAhead = 0.2888,
		RightDrop = 0.0213,
		RightSide = 0.007,
		RightAhead = 0.0599,
		SightReach = -0.444,
		ScopeDrop = 0.16,
	}),
	["Heavy Sniper"] = like(LONG_GUN, {
		Left = Vector3.new(-4.036, -2.881, 8.756),
		LeftDrop = 0.186,
		LeftSide = 0.0597,
		LeftAhead = 0.1,
		RightDrop = 0.0213,
		RightSide = 0.007,
		RightAhead = 0.0599,
		SightReach = -0.566,
		ScopeDrop = 0.17,
	}),
	["Freeze Ray"] = like(LONG_GUN, {
		Scale = 0.55,
		Grip = Vector3.new(0.42, -0.6, -1.05),
		Left = Vector3.new(-5.0184, -1.9507, 8.4325),
		LeftDrop = 0.2053,
		LeftSide = 0.1381,
		LeftAhead = 0.2563,
		SightReach = 0.1,
		Arm = 1,
	}),
	["Grenade Launcher"] = like(LONG_GUN, {
		Scale = 0.55,
		Grip = Vector3.new(0.42, -0.62, -1.05),
		Left = Vector3.new(-6.2933, -2.5337, 9.5272),
		LeftDrop = -0.0075,
		LeftSide = 0.0632,
		LeftAhead = 0.0274,
		SightReach = -0.1,
	}),
	["Harpoon Gun"] = like(LONG_GUN, {
		Left = Vector3.new(-4.5923, -2.381, 8.7705),
		LeftDrop = 0.196,
		LeftSide = 0.066,
		LeftAhead = 0.079,
	}),
	Pistol = like(HANDGUN, {
		LeftDrop = 0.04,
		LeftSide = 0.14,
		Arm = 0.82,
		Stand = 0.12,
	}),
	Revolver = like(HANDGUN, {
		LeftDrop = 0.0592,
		LeftSide = 0.1422,
		LeftAhead = 0.0081,
		RightDrop = -0.001,
		RightSide = -0.0001,
		Arm = 0.82,
		Stand = 0.12,
	}),
	UZI = like(HANDGUN, {
		Right = Vector3.new(0.36, -1.8, 8),
		Left = Vector3.new(-1.35, -1.8, 8),
		LeftDrop = -0.044,
		LeftSide = 0.1021,
		LeftAhead = -0.0083,
		RightDrop = -0.0996,
		RightSide = 0.0009,
		RightAhead = 0.0116,
		SightReach = 1.1,
		Arm = 0.7,
		Stand = 0.16,
	}),
	["Flare Gun"] = like(HANDGUN, {
		LeftDrop = 0.0674,
		LeftSide = 0.2001,
		LeftAhead = 0.0728,
		RightDrop = 0.0033,
		RightSide = -0.0025,
		RightAhead = 0.0414,
		Arm = 0.95,
		Stand = 0.02,
	}),
	["Hand Crossbow"] = like(HANDGUN, {
		LeftDrop = 0.0806,
		LeftSide = 0.1662,
		LeftAhead = 0.0006,
		RightDrop = -0.0003,
		RightSide = -0.0001,
		RightAhead = -0.002,
		Arm = 0.95,
		Stand = 0.14,
	}),
	["Slime Blaster"] = like(HANDGUN, {
		Grip = Vector3.new(0.54, -0.76, -1.85),
		FocusGrip = Vector3.new(0.36, -0.74, -1.75),
		LeftDrop = 0.0674,
		LeftSide = 0.2001,
		LeftAhead = 0.0728,
		RightDrop = 0.0033,
		RightSide = -0.0025,
		RightAhead = 0.0414,
		Arm = 0.95,
		Stand = 0.02,
	}),
	["Rocket Launcher"] = like(HOLDS.Launcher, {
		Right = Vector3.new(0.6252, -1.5334, 0.7882),
		Left = Vector3.new(-1.3087, -1.7597, 0.3967),
		LeftDrop = 0.115,
		LeftSide = 0.0908,
		LeftAhead = -0.0158,
		LeftRoll = -0.1745,
		RightDrop = 0.1111,
		RightSide = -0.0612,
		RightAhead = -0.0934,
	}),
	["Laser Cannon"] = like(HOLDS.Cannon, {
		Right = Vector3.new(2.6, -2.4, 8),
		Left = Vector3.new(-5.1921, -2.5007, 8.7098),
		LeftDrop = 0.1567,
		LeftSide = 0.1071,
		LeftAhead = 0.0068,
		LeftRoll = -0.2,
		RightDrop = 0.078,
		RightSide = 0.014,
		RightAhead = 0.087,
		Fist = 0.3,
		Arm = 0.82,
	}),
	["Shark Launcher"] = like(HOLDS.Shark, {
		Right = Vector3.new(2.6, -4.8, 8),
		Left = Vector3.new(-4.3316, -3.731, 8.6957),
		LeftDrop = 0.051,
		LeftSide = 0.1141,
		LeftAhead = 0.0985,
		LeftRoll = -0.2,
		RightDrop = 0.0335,
		RightSide = -0.0149,
		RightAhead = 0.0174,
		Fist = 0.3,
		Arm = 1,
	}),
	["Frog Launcher"] = like(HOLDS.Frog, {
		Right = Vector3.new(2.6, -5.6, 8),
		Left = Vector3.new(-5.9248, -3.8049, 8.5034),
		LeftDrop = 0.047,
		LeftSide = 0.1441,
		LeftAhead = 0.0437,
		LeftRoll = -0.2,
		RightDrop = 0.039,
		RightSide = 0.01,
		RightAhead = 0.09,
		Fist = 0.3,
		Arm = 1,
	}),
	["Potion Flask"] = like(HOLDS.Throw, {
		RightDrop = -0.0916,
		RightSide = 0.0237,
		RightAhead = -0.083,
	}),
	["Skull Staff"] = like(HOLDS.Skull, {
		Right = Vector3.new(3.7828, -3.334, -1.2213),
		RightDrop = 0.2443,
		RightSide = -0.0026,
		RightAhead = 0.0834,
	}),
	["Knight Sword"] = like(HOLDS.Swing, swordKind.Hold),
	Mace = like(HOLDS.Swing, maceKind.Hold),
	Spear = like(HOLDS.Swing, spearKind.Hold),
	Spatula = like(HOLDS.Melee, {
		Right = Vector3.new(0.9895, -1.6051, 0.7785),
		RightDrop = 0.1176,
		RightSide = 0.1747,
		RightAhead = 0.1234,
	}),
})

local Tune = table.freeze({
	-- Both arms of a hold are one box (a gun's left one its own, until its hold has a Fist), BeACastleLord's Minecraft arm
	-- (4 x 4 x 12 units): ARM_THICKNESS across a stud of the RIGHT hand's depth at the hold's rest, which is its size on
	-- screen there at our FOV 70, and three times as long. The left hand is the same box further out, so it looks slimmer.
	-- It hangs off the hand toward its shoulder, which only gives it a direction, and ends where it ends: never
	-- lengthened to keep that end out of the view.
	ARM_THICKNESS = 0.28,
	ARM_LENGTH_RATIO = 3,
	-- With a Fist the arm is drawn at the gun's own scale, as BeACastleLord's are: this many studs across beside the Tool.
	ARM_SCALE = 0.83,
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
	SIGHT_SHOULDER_SHARE = 0.45,
	AIM_SHOULDER_SHARE = 0.3,
	AIM_YAW_MAX = math.rad(40),
	AIM_PITCH_MAX = math.rad(35),
	AIM_RATE = 16,
	-- A bought upgrade comes up slower, from lower and the right, rolling once round its barrel; it is the first view
	-- built within FLOURISH_WINDOW of Flourish (the new Tool replicates a little after the server's word).
	FLOURISH_TIME = 0.62,
	FLOURISH_DROP = 0.85,
	FLOURISH_TILT = 0.5,
	FLOURISH_SIDE = 0.38,
	FLOURISH_SPIN = math.pi * 2,
	FLOURISH_WINDOW = 1,
	FLOURISH_TAKEOVER = 0.5,
	-- The share of a full walk the body's speed is read against (viewMotion).
	FULL_SPEED = 16,
	-- Aimed through a scope, what is ahead of the eyepiece clears from SCOPE_FROM of the aim over SCOPE_OVER of it.
	SCOPE_FROM = 0.65,
	SCOPE_OVER = 0.3,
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
	-- One of the Slime Blaster's, posed by slimeBlasterAction the same way, and stretched with it: its Size at rest in the
	-- copy, and the stretch last written.
	IsBlaster: boolean,
	RestSize: Vector3,
	Stretch: Vector3,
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
	-- Whether that is down its sights (THoldShape.SightReach).
	IsSighted: boolean,
	-- Its sight in the Handle's space: what an aimed gun turns about (viewMotion's SightTurn).
	SightAt: Vector3,
	-- A gun with a scope: what stands ahead of its eyepiece (none for any other), and how clear it was last written.
	ScopeParts: { BasePart },
	ScopeFade: number,
	LeftRoll: CFrame,
	RightRoll: CFrame,
	Pivot: Vector3,
	RightHand: Vector3,
	LeftHand: Vector3,
	-- What the hold takes off the right hand's own point, in the Handle's space.
	RightOff: Vector3,
	-- The arms' length, how far each hand end sits past its hand point, how far each stands off the barrel's line
	-- past the placed arm, and for a gun the way off that line from each hand, in the Handle's space.
	ArmLength: number,
	LeftLength: number,
	LeftThick: number,
	ArmReach: number,
	ArmShift: number,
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
-- pose; each shoulder, for one whose arms swing from a turning chest (nil: the hold's); and how far the right arm and the left
-- are turned about themselves, for one worn on them (radians; nil: the hold's). The copy then follows the held tool's own Welds, fades and glow
-- instead of the hold's grips.
ViewmodelController.Posers =
	{} :: { [TData.TGunHold]: (tool: Tool) -> (CFrame?, Vector3?, Vector3?, Vector3?, Vector3?, number?, number?) }
-- Each self-posed hold whose tool bends on its Bones (WhipController's "Whip"): called with the held tool and the
-- copy's Handle frame (world) this frame, just before the copy takes the held tool's bones, so a bend that depends
-- on where the tool is drawn (the lash on the floor) is worked out for exactly this frame.
ViewmodelController.Benders = {} :: { [TData.TGunHold]: (tool: Tool, handle: CFrame) -> () }

local view: TView? = nil
local hiddenTool: Tool? = nil
local hiddenBody: Model? = nil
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
local lastCamera: CFrame? = nil
local viewFrame: viewMotion.TViewFrame = {
	Turn = Vector2.zero,
	Moved = Vector2.zero,
	Speed = 0,
	Rise = 0,
	IsGrounded = true,
	Focus = 0,
	Sighted = 0,
	Scoped = 0,
}
-- BulkMoveTo's lists, sized once per view and rewritten in place every frame.
local movedParts: { BasePart } = {}
local movedFrames: { CFrame } = {}

-- Whether the gun on screen is one the aim brings its sights to the eye with.
function ViewmodelController.IsSighted(): boolean
	local current = view
	return ViewmodelController.IsActive and current ~= nil and current.IsSighted
end

function ViewmodelController.Kick(scale: number)
	viewMotion.Shot(scale)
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

-- The arms as first person draws them (the hand's end at -Y), for effects that lie on them.
function ViewmodelController.GetLeftArm(): BasePart?
	local current = view
	return if ViewmodelController.IsActive and current then current.LeftArm else nil
end

function ViewmodelController.GetRightArm(): BasePart?
	local current = view
	return if ViewmodelController.IsActive and current then current.RightArm else nil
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

-- The grip that puts a gun's front sight (`mark`) on the middle of the view, its back end `reach` studs from the eye.
local function sightedGrip(
	mark: Attachment,
	parts: { BasePart },
	handle: BasePart,
	anchor: Vector3,
	reach: number,
	cant: CFrame
): Vector3
	local turn = cant * CFrame.new(-anchor) * handle.CFrame:Inverse()
	local back = -math.huge
	for _, part in parts do
		local box, half = turn * part.CFrame, part.Size / 2
		local depth = math.abs(box.RightVector.Z * half.X)
			+ math.abs(box.UpVector.Z * half.Y)
			+ math.abs(box.LookVector.Z * half.Z)
		back = math.max(back, box.Z + depth)
	end
	local at = turn * mark.WorldPosition
	return Vector3.new(-at.X, -at.Y, -reach - back)
end

local function build(character: Model, tool: Tool): TView?
	local handle = tool:FindFirstChild("Handle")
	local gun = GunsCore.FromToolName(tool.Name)
	if not handle or not handle:IsA("BasePart") or not gun then return nil end

	local hold = OWN_HOLDS[gun.Name] or HOLDS[gun.Hold]
	-- A special melee weapon's own keys say how it is held.
	if gun.Hold == "Pair" then
		hold = like(HOLDS.Swing, (require(script.Parent.Parent.Utils.pairKinds[gun.ModelName]) :: any).Hold)
	end
	if gun.Hold == "Puppet" then hold = like(HOLDS.Swing, giantHandsMotion.Hold) end
	if gun.Hold == "Special" then
		hold = like(HOLDS.Swing, (require(script.Parent.Parent.Utils.meleeKinds[gun.ModelName]) :: any).Hold)
	end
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
			IsBlaster = gun.Spell == "Blob" and slimeBlasterAction.IsPiece(piece.Name),
			RestSize = body.Size,
			Stretch = Vector3.one,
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
	-- The slime is copied in the middle of whatever it is at: its pieces start from their rest.
	for _, piece in pieces do
		if not piece.IsBlaster then continue end
		local rest, size = slimeBlasterAction.Rest(tool, piece.Name)
		if not rest or not size then continue end
		local shrunk = hold.Scale / bodyFit.Unit(tool)
		offsets[piece.Last] = CFrame.new(rest.Position * shrunk) * rest.Rotation
		piece.RestSize = size * shrunk
		piece.Stretch, piece.Fade = Vector3.zero, -1
	end

	-- The eye is close behind a scope's eyepiece, so all the rest of the gun would stand in its glass. (The Eye Book's front
	-- cover has the name too, and poses itself.)
	local scopeParts: { BasePart } = {}
	local front = if sourceOf then nil else model:FindFirstChild("Front", true)
	if front and front:IsA("BasePart") then
		scopeParts[1] = front
		for _, name in SCOPE_PIECES do
			if pieceBodies[name] then scopeParts[#scopeParts + 1] = pieceBodies[name] end
		end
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
	local rightOff = Vector3.new(hold.RightSide or 0, hold.RightDrop or 0, hold.RightAhead or 0)
	local rightHand = grips.Right - rightOff
	local leftHand = grips.Left - Vector3.new(hold.LeftSide, hold.LeftDrop, hold.LeftAhead or 0)
	local tilt = hold.Tilt or 0
	local cant = CFrame.Angles(hold.Cant.X + tilt, hold.Cant.Y, hold.Cant.Z)
	local anchor = grips.Barrel
	local focusCant = CFrame.Angles(hold.FocusCant.X + tilt, hold.FocusCant.Y, hold.FocusCant.Z)
	local sight = if hold.SightReach then model:FindFirstChild("Sight", true) :: Attachment? else nil
	if sight then
		hold = table.clone(hold)
		focusCant = CFrame.Angles(math.rad(hold.SightTilt or 0), 0, 0)
		hold.FocusGrip = sightedGrip(sight, parts, copyHandle, anchor, hold.SightReach :: number, focusCant)
	end
	-- Sized at the right hand's depth at rest; a tool that poses itself has its hands about its palm's (Grip).
	local rest = CFrame.new(hold.Grip) * cant
	local isPosed = sourceOf ~= nil
	local rightDepth = if isPosed then -hold.Grip.Z else -(rest * (rightHand - anchor)).Z
	local fist = hold.Fist
	local thickness = if fist then Tune.ARM_SCALE * hold.Scale * (hold.Arm or 1) else Tune.ARM_THICKNESS * rightDepth
	local length = thickness * Tune.ARM_LENGTH_RATIO
	local armSize = Vector3.new(thickness, length, thickness)
	-- A gun whose hold has no Fist yet has its left shoulder set for an arm sized at its own hand's depth, further out:
	-- cut to the right one's size it is a stump beside the gun.
	local leftThickness = thickness
	if not fist and not isPosed then leftThickness = Tune.ARM_THICKNESS * -(rest * (leftHand - anchor)).Z end
	local leftLength = leftThickness * Tune.ARM_LENGTH_RATIO
	local placed = Tune.PLACED_ARM_THICKNESS * (hold.Reach or 1)
	local rightArm = buildArm(character, "Right Arm", armSize, arms)
	local leftArm = buildArm(character, "Left Arm", Vector3.new(leftThickness, leftLength, leftThickness), arms)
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
		FocusCant = focusCant,
		IsSighted = sight ~= nil,
		SightAt = if sight then copyHandle.CFrame:PointToObjectSpace(sight.WorldPosition) else Vector3.zero,
		ScopeParts = scopeParts,
		ScopeFade = 0,
		LeftRoll = CFrame.Angles(0, hold.LeftRoll, 0),
		RightRoll = CFrame.Angles(0, hold.RightRoll or 0, 0),
		Pivot = hold.Grip + Vector3.zAxis * Tune.AIM_PIVOT_BEHIND * (hold.Reach or 1),
		RightHand = rightHand,
		LeftHand = leftHand,
		RightOff = rightOff,
		ArmLength = length,
		LeftLength = leftLength,
		LeftThick = leftThickness,
		ArmReach = if fist then thickness * fist else Tune.PLACED_ARM_REACH * (hold.Reach or 1),
		ArmShift = if fist then hold.Stand or 0 else (thickness - placed) / 2,
		LeftShift = if fist then hold.Stand or 0 else (leftThickness - placed) / 2,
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
	local tool, body = hiddenTool, hiddenBody
	-- The body's own arms, the gun gone or not: an upgrade destroys the one that was hidden.
	if tool and body then setHidden(body, tool, 0) end
	hiddenTool, hiddenBody = nil, nil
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

-- What the view and the body did since the last frame, for viewMotion. `aimed` is the view before its bob, recoil and
-- shake: fed those, the sway rattles the gun against every step and shot.
local function readFrame(aimed: CFrame, base: CFrame, velocity: Vector3, isGrounded: boolean)
	local last = lastCamera
	lastCamera = aimed
	local turn = Vector2.zero
	if last then
		local pitch, yaw = last.Rotation:ToObjectSpace(aimed.Rotation):ToEulerAnglesYXZ()
		turn = Vector2.new(yaw, pitch)
	end

	-- A shove (a blast, a knockback) is faster than any walk: it leans the gun no further than a full walk does.
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = flat.Magnitude
	local moved = base:VectorToObjectSpace(flat) / math.max(speed, Tune.FULL_SPEED)
	viewFrame.Turn = turn
	viewFrame.Moved = Vector2.new(moved.X, -moved.Z)
	viewFrame.Speed = speed
	viewFrame.Rise = velocity.Y
	viewFrame.IsGrounded = isGrounded
	viewFrame.Focus = ViewmodelController.Focus
	local held = view
	viewFrame.Sighted = if held and held.IsSighted then ViewmodelController.Focus else 0
	viewFrame.Scoped = if held and #held.ScopeParts > 0 then ViewmodelController.Focus else 0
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
			-- With its sights up a gun lies on the view's own line: turned at all, its front sight leaves the shot's place.
			wanted *= 1 - viewFrame.Sighted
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
	local hold = current.Hold
	local base = camera.CFrame
	local velocity = root.AssemblyLinearVelocity
	local isGrounded = humanoid.FloorMaterial ~= Enum.Material.Air

	readFrame(CameraController.AimCFrame, base, velocity, isGrounded)
	viewMotion.Step(viewFrame, dt)
	stepAim(base, hold.Grip, dt)
	raise = if isFlourishing then math.min(1, raise + dt / Tune.FLOURISH_TIME) else 1

	-- The rig: the view, shifted by what the body does, then turned about the wrists. The gun takes the whole turn
	-- to the aim; the shoulders are the body's, so they take a share of it and the arms swing after the gun
	-- without sweeping across the screen.
	local offset = viewMotion.RigMove * current.Reach
	local pivot = current.Pivot
	local rigTurn = viewMotion.RigTurn
	local pitch, yaw, roll = rigTurn.X, rigTurn.Y, rigTurn.Z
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

	-- The gun in the hands: viewMotion's, and a bought upgrade's flourish over it.
	local left = (1 - raise) ^ 3
	local gunMove = viewMotion.GunMove + Vector3.new(left * Tune.FLOURISH_SIDE, -left * Tune.FLOURISH_DROP, 0)
	local gunTurn = viewMotion.GunTurn
	local spin = gunTurn.Z + left * Tune.FLOURISH_SPIN
	local focus = ViewmodelController.Focus
	local grip = if focus > 0 then hold.Grip:Lerp(hold.FocusGrip, focus) else hold.Grip
	local cant = if focus > 0 then current.Cant:Lerp(current.FocusCant, focus) else current.Cant
	local handle = rig
		* CFrame.new(grip + gunMove)
		* cant
		* CFrame.fromEulerAnglesYXZ(gunTurn.X - left * Tune.FLOURISH_TILT, gunTurn.Y, spin)
		* current.Mount
	if current.IsSighted and focus > 0 then
		local turn = viewMotion.SightTurn
		local pin = base.Rotation + handle * current.SightAt
		local unpin = pin:Inverse()
		handle = pin * CFrame.fromEulerAnglesYXZ(turn.X, turn.Y, turn.Z) * unpin * handle
		-- The shoulders go some of the way, so the arms swing with the gun and are not wrung by it.
		shoulders = pin * CFrame.Angles(0, 0, turn.Z * Tune.SIGHT_SHOULDER_SHARE) * unpin * shoulders
	end
	local tool = current.Tool
	-- What brings a measure of the held tool (grown with its holder's body) back to the copy's unit size.
	local shrink = 1 / bodyFit.Unit(tool)
	local mirrors = current.Mirrors
	local posed, rightAt, leftAt = nil, nil, nil
	local rightFrom, leftFrom = hold.Right, hold.Left
	local pose = ViewmodelController.Posers[current.PoseHold]
	local rightRoll, leftRoll = current.RightRoll, current.LeftRoll
	if mirrors and pose then
		local rightOwn, leftOwn, rollOwn, rollLeft
		posed, rightAt, leftAt, rightOwn, leftOwn, rollOwn, rollLeft = pose(tool)
		-- A hand worn on the arm turns the arm with it.
		if rollOwn then rightRoll = CFrame.Angles(0, rollOwn, 0) end
		if rollLeft then leftRoll = CFrame.Angles(0, rollLeft, 0) end
		rightFrom, leftFrom = rightOwn or rightFrom, leftOwn or leftFrom
	end
	local posedRig = rig
	if posed then
		-- Moved and turned about itself in the view's space, its hands with it.
		local at = posed.Position
		posedRig = rig
			* CFrame.new(gunMove * current.Reach + at)
			* CFrame.fromEulerAnglesYXZ(gunTurn.X, gunTurn.Y, spin)
			* CFrame.new(-at)
		handle = posedRig * posed
	end
	current.HandleFrame = handle

	local offsets = current.Offsets
	local count = #offsets
	local placed = current.Fixed
	if mirrors then
		-- A special melee weapon's moving pieces stand as far apart as its copy is small.
		local drawnAt = if current.PoseHold == "Special"
				or current.PoseHold == "Pair"
				or current.PoseHold == "Puppet"
			then shrink * hold.Scale
			else shrink
		placeMirrors(mirrors, current.Parts, offsets, handle, drawnAt)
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
		elseif piece.IsBlaster then
			local shift, fade, stretch = slimeBlasterAction.Shift(tool, piece.Name)
			pieceHandle = handle * (CFrame.new(shift.Position * (current.Hold.Scale * shrink)) * shift.Rotation)
			local part = current.Parts[piece.Last]
			if stretch ~= piece.Stretch then
				piece.Stretch = stretch
				part.Size = piece.RestSize * stretch
			end
			if fade ~= piece.Fade then
				piece.Fade = fade
				part.Transparency = fade
			end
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
	if #current.ScopeParts > 0 then
		local fade = math.clamp((focus - Tune.SCOPE_FROM) / Tune.SCOPE_OVER, 0, 1)
		if fade ~= current.ScopeFade then
			current.ScopeFade = fade
			for _, part in current.ScopeParts do
				part.Transparency = fade
			end
		end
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
	-- Aimed down its sights the body comes in behind the gun: the shoulders with it, or both arms reach across.
	local behind = if current.IsSighted then Vector3.xAxis * (grip.X - hold.Grip.X) else Vector3.zero
	if current.RightArm then
		count += 1
		local hand = if rightAt
			then posedRig * rightAt - handle:VectorToWorldSpace(current.RightOff)
			else handle * current.RightHand
		movedFrames[count] = armFrame(
			hand,
			shoulders * (rightFrom + behind),
			current.ArmLength,
			current.ArmReach,
			if posed then hand - handle.Position else handle:VectorToWorldSpace(current.RightAway),
			current.ArmShift,
			if posed then rig else handle,
			rightRoll
		)
	end

	if current.LeftArm then
		count += 1
		local hand = if leftAt then posedRig * leftAt else leftHandle * current.LeftHand
		if hold.ScopeDrop then
			hand -= rig.UpVector * (hold.ScopeDrop * viewFrame.Scoped)
		end
		local shoulder = shoulders * (leftFrom + behind)
		movedFrames[count] = armFrame(
			hand,
			shoulder,
			current.LeftLength,
			current.ArmReach,
			if posed then hand - handle.Position else leftHandle:VectorToWorldSpace(current.LeftAway),
			current.LeftShift,
			if posed then rig else handle,
			leftRoll
		)
	end

	Workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- The left hand on what it drinks (DrinkOf), out of the hold's place by the drink's share. The arm goes to the size
-- every arm has on screen at that depth, or one sized for a tool held far off would fill the view.
local function placeDrink(current: TView, camera: CFrame)
	local arm = current.LeftArm
	local drinkOf = ViewmodelController.DrinkOf
	if not arm or not drinkOf then return end
	local palm, shoulder, share = drinkOf()
	if not palm or not shoulder then share = 0 end
	local thick = current.LeftThick
	local size = thick + (Tune.ARM_THICKNESS * DRINK_DEPTH - thick) * share
	if math.abs(size - arm.Size.X) > 0.005 then arm.Size = Vector3.new(size, size * Tune.ARM_LENGTH_RATIO, size) end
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
	-- Copied once a gun, so only once all of it is here.
	local isArmed = tool ~= nil and humanoid.Health > 0 and wholeTool(tool) ~= nil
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
		isFlourishing = os.clock() - flourishAt < Tune.FLOURISH_WINDOW
		raise = if isFlourishing then 0 else 1
		local built = view
		if built then viewMotion.Raise(built.PoseHold, built.Hold.Back, built.Hold.Climb, not isFlourishing) end
		flourishAt = -math.huge
		hiddenTool, hiddenBody = held, character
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
