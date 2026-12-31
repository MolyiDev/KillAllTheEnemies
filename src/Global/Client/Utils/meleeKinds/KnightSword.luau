-- The Knight Sword's hold and swings (meleeMotion's TSpec): BOTH HANDS on the grip, the blade laid over and swept round the
-- holder in a wide flat bow, as BeACastleLord's slash. `Left`: up and out beside the right shoulder, round through the
-- middle with the point at the enemies, spent low on the left. The way home from there first lifts over the left shoulder:
-- the wind-up of `Right`, the same cut from the other side. A held trigger is so one flat figure of eight.
local motion = require(script.Parent.Parent.meleeMotion)
local V, key, at = Vector3.new, motion.Key, motion.At

local HIT = 0.2
local INTERVAL = 0.58
-- The top of the wind-up, and the end of the cut.
local WOUND, SPENT = 0.11, 0.25

-- First person's grip: the right fist close under the guard, the left against it on the grip's end and the pommel.
local CHOKE, LEFT_FIST = 0, 0.13
-- BeACastleLord's own idle (its Sword.luau, RigPose.Viewmodel: ModelMount, RightShoulder, LeftShoulder, LeftGrip) at 0.545 of its
-- size, the depth stretched 1.428 times for a 70 degree view where theirs is 90: the same picture. Its arm is 0.64 thick.
local HOLD = table.freeze({
	Scale = 0.453,
	Grip = V(0.763, -0.736, -1.246),
	Right = V(0.36, -0.62, -0.1),
	Left = V(-0.4, -0.62, -0.25),
	LeftRoll = 0,
	Fist = 0.3,
	Arm = 0.68,
	Stand = 0,
})
-- THE BODY SWINGS IT (Rivals' katana, scythe and battle axe, frame by frame): the chest turns the shoulders, the arms go with
-- them and the blade stands off the forearm by the wrist alone, trailing into the cut and a little ahead out of it. The
-- fists go out of the view on one side, cross all of it in a tenth of a second at arm's length and are gone past the other
-- edge, where they hang; the next cut comes from there. Never the fists kept in the middle and the blade turned in them.
local carried = motion.Carried(HOLD, V(0, -0.62, 0.35))
local WAY = HOLD.Grip - HOLD.Right
-- The forearm's own yaw, pitch and reach at the hold.
local REST_YAW, REST_PITCH, REST_REACH =
	math.deg(math.atan2(-WAY.X, -WAY.Z)), math.deg(math.asin(WAY.Y / WAY.Magnitude)), WAY.Magnitude
-- `twist` the forearm rolled (+ its top to the left), so the wrist's `bend` lays the blade to that side; `roll` the grip turned in the fist.
local function show(
	t: number,
	chest: number,
	yaw: number,
	pitch: number,
	reach: number,
	twist: number,
	bend: number,
	roll: number?
): any
	return carried(t, chest, yaw, pitch, reach, twist, bend, { Choke = CHOKE, Left = LEFT_FIST, Roll = roll or 0 })
end
local function ready(t: number): any
	return show(t, 0, REST_YAW, REST_PITCH, REST_REACH, 0, 88 - REST_PITCH, REST_YAW)
end
local VIEW_REST = ready(0)

-- To the right edge over the shoulder, across on a slant, past the left edge low; it hangs there, half out, still sliding,
-- and comes up over that shoulder.
local LEFT_VIEW = {
	show(0.045, -12, -29, 6, 1.24, -14, 80, REST_YAW),
	show(WOUND, -26, -42, 22, 1.36, -50, 62),
	show(HIT, 4, 6, 10, 1.66, -82, 36),
	show(SPENT, 24, 50, 3, 1.66, -92, 8),
	show(0.34, 30, 58, 0, 1.62, -94, -4),
	show(0.46, 29, 57, 4, 1.58, -66, 12),
	show(0.62, 25, 52, 16, 1.5, 36, 54),
	ready(1.05),
}
-- And back, from past the left edge to past the right.
local RIGHT_VIEW = {
	show(0.05, 16, 32, 12, 1.4, 24, 68),
	show(WOUND, 26, 54, 22, 1.55, 50, 58),
	show(HIT, -2, 6, 10, 1.68, 82, 36),
	show(SPENT, -22, -33, 3, 1.55, 92, 8),
	show(0.34, -28, -42, 0, 1.48, 94, -4),
	show(0.46, -27, -41, 4, 1.44, 66, 12),
	show(0.62, -23, -38, 16, 1.36, -30, 60),
	ready(1.05),
}

-- The body's keys (the first is hardly a key: it gives the springs a lead, or a press stops the arms for a frame): both fists on the grip in front of the chest, the blade's way in the chest's own yaw (+ left) and pitch
-- (+ up), `roll` 90 its flat up. The chest turning carries the bow round.
-- An R6 arm is a stud thick and the grip a stud long: both fists sit on its end, so the guard stays in sight.
local GRIP, GRIP_LEFT = -0.27, 0.62
local function both(t: number, hand: Vector3, yaw: number, pitch: number, roll: number, more: { [string]: any })
	local held = CFrame.fromEulerAnglesYXZ(math.rad(pitch), math.rad(yaw), 0) * CFrame.Angles(0, 0, math.rad(roll))
	more.Slide, more.Left = GRIP, GRIP_LEFT
	return key(t, hand, held.LookVector, held.RightVector, more)
end
local REST = both(0, V(0.2, -0.15, -1.3), -6, 62, 90, { Twist = -0.2, Stride = 0.12 })

local LEFT = table.freeze({
	Hit = HIT,
	Cut = Vector2.new(0.135, 0.265),
	Kick = V(-1.5, 2.1, 2.6),
	Keys = {
		both(0.02, V(0.87, 0.44, -1.4), -50, 33, 90, { Twist = -0.94, Chest = 0.05, Stride = 0.06, Lunge = 0.05 }),
		both(0.105, V(0.88, 0.86, -1.4), -45, 45, 90, { Twist = -0.9, Chest = 0.08, Stride = 0.05 }),
		both(0.15, V(0.75, 0.45, -1.5), -38, 28, 90, { Twist = -0.6, Lunge = 0.08, Stride = 0.16 }),
		both(HIT, V(0.15, 0, -1.7), 6, 10, 90, { Twist = 0.35, Chest = -0.1, Lunge = 0.22, Drop = 0.1, Stride = 0.3 }),
		both(
			0.255,
			V(-0.35, -0.2, -1.5),
			40,
			0,
			90,
			{ Twist = 1, Chest = -0.1, Lunge = 0.26, Drop = 0.14, Stride = 0.33 }
		),
		both(0.5, V(-0.42, 0.3, -1.4), 50, 31, 90, { Twist = 0.98, Lunge = 0.08, Stride = 0.22 }),
		at(REST, 1),
	},
	View = table.freeze(LEFT_VIEW) :: any,
})
local RIGHT = table.freeze({
	Hit = HIT,
	Cut = Vector2.new(0.135, 0.265),
	Kick = V(-1.3, -2.1, -2.6),
	Keys = {
		both(0.02, V(-0.44, 0.4, -1.4), 50, 33, 90, { Twist = 0.97, Chest = 0.03, Stride = 0.21, Lunge = 0.05 }),
		both(0.105, V(-0.4, 0.8, -1.4), 45, 45, 90, { Twist = 0.9, Chest = 0.06, Stride = 0.2 }),
		both(0.15, V(-0.2, 0.35, -1.5), 38, 28, 90, { Twist = 0.6, Lunge = 0.1, Stride = 0.24 }),
		both(HIT, V(0.3, 0, -1.7), -6, 10, 90, { Twist = -0.3, Chest = -0.1, Lunge = 0.2, Drop = 0.1, Stride = 0.24 }),
		both(
			0.255,
			V(0.75, -0.15, -1.5),
			-40,
			0,
			90,
			{ Twist = -0.9, Chest = -0.1, Lunge = 0.23, Drop = 0.13, Stride = 0.15 }
		),
		both(0.5, V(0.9, 0.36, -1.4), -50, 31, 90, { Twist = -0.94, Lunge = 0.08, Stride = 0.07 }),
		at(REST, 1),
	},
	View = table.freeze(RIGHT_VIEW) :: any,
})

return table.freeze({
	Hands = 2,
	Seconds = INTERVAL,
	Breath = 0.05,
	BreathRate = 0.45,
	HandRate = 60,
	HandDamping = 0.8,
	TwistRate = 50,
	TwistDamping = 0.8,
	TurnRate = 60,
	Home = { After = 0.1, View = 15, Body = 14 },
	Rest = REST,
	ViewRest = VIEW_REST,
	Order = { "Left", "Right" },
	Hold = HOLD,
	Swings = { Left = LEFT, Right = RIGHT },
	Feel = { Stop = 0.05, StopPace = 0.12, Shake = 0.55, Zoom = 1 },
	Sounds = { { Node = "Swing", At = 0 } },
})
