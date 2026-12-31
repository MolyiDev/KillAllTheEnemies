-- The Mace: how it is held and swung (meleeMotion plays it). One hand, a heavy head: two blows that both come
-- down the middle and never repeat, one hauled up over the right shoulder, one up over the left. A held trigger is one
-- figure: a blow from the right is dragged back past the left hip and comes up on that side for the next, and the other
-- way about. Let go of, it comes home to the right on a shorter way.
local motion = require(script.Parent.Parent.meleeMotion)
local V = Vector3.new

-- When the head is on the floor, and when the haul is over: the arm stands up over the shoulder, the head hangs behind it.
local HIT = 0.42
local TOP = 0.275
-- The springs land the body this much after its key.
local LATE = 0.013
-- The smear: from the fall picking up speed to the head on the floor.
local CUT = Vector2.new(TOP + 0.06, HIT + 0.009)

-- THE ARM SWINGS, in both views: a pose is where the arm points (`Yaw` + to the left, `Pitch` + up, 90 standing, past it
-- leaning back), its `Twist` about itself and how far the mace stands up off its line (`Bend`: the wrist, 35 degrees in
-- all: a little cocked at the top, let go at the end).
type TPose = { [string]: any }

-- ================================================================ The body
-- Third person's poses are in the torso's space: the stiff R6 arm about its shoulder, `Slide` studs out of it.
local JOINT_RIGHT, JOINT_LEFT, ARM, REACH = V(1, 0.5, 0), V(-1, 0.5, 0), 1.5, 1.46
local ARM_NAMES = { "Yaw", "Pitch", "Twist", "Bend", "Slide" }
local BODY_NAMES = { "Turn", "Chest", "Tilt", "Drop", "Lunge", "Stride" }
-- The hand closes this much nearer the pommel than the grip's middle: it does not come out through the arm.
local HELD_OUT = 0.2
local OFF_REST = V(-1.45, -0.95, -0.75)

local function bodyKey(at: number, pose: TPose): any
	local arm = CFrame.fromEulerAnglesYXZ(math.rad(pose.Pitch), math.rad(pose.Yaw), 0)
		* CFrame.Angles(0, 0, math.rad(pose.Twist))
	local held = arm * CFrame.Angles(math.rad(pose.Bend), 0, 0)
	-- The empty hand no nearer its shoulder than its stiff arm is long.
	local off = pose.Off - JOINT_LEFT
	return motion.Key(at, JOINT_RIGHT + arm.LookVector * (REACH + pose.Slide), held.LookVector, -held.RightVector, {
		Slide = -HELD_OUT,
		Twist = pose.Turn,
		Chest = pose.Chest,
		Tilt = pose.Tilt,
		Drop = pose.Drop,
		Lunge = pose.Lunge,
		Stride = pose.Stride,
		Off = JOINT_LEFT + off.Unit * math.max(off.Magnitude, ARM),
	})
end

local function pose(at: number, fields: TPose): TPose
	local own: TPose = { At = at, Off = OFF_REST }
	for _, names in { ARM_NAMES, BODY_NAMES } do
		for _, name in names do
			own[name] = 0
		end
	end
	for name, value in fields do
		own[name] = value
	end
	return own
end

-- One smooth line through the poses, never past one (its speed at a pose none where the way turns back), written as short
-- stretches: the fist goes round its shoulder, not straight across from key to key. A pose with a `Fall` is fallen to
-- from the one before: faster and faster, the wrist last.
local STEP = 0.02
-- In a fall the arm comes to the middle first, then down; the wrist lets go last.
local FALL_SHIFT = { Yaw = -0.8, Twist = -0.8, Turn = -0.5, Bend = 1 }
local function slope(a: any, b: any, name: string): number
	return (b[name] - a[name]) / (b.At - a.At)
end
local function speedAt(poses: { TPose }, index: number, name: string): number
	local a, b, c = poses[index - 1], poses[index], poses[index + 1]
	if not a or not c or b.Fall or c.Fall then return 0 end
	local before, after = slope(a, b, name), slope(b, c, name)
	if before * after <= 0 then return 0 end
	local most = 3 * math.min(math.abs(before), math.abs(after))
	return math.clamp((before + after) / 2, -most, most)
end
local function play(poses: { TPose }): { any }
	local keys = { bodyKey(poses[1].At, poses[1]) }
	for index = 2, #poses do
		local a, b = poses[index - 1], poses[index]
		local span = b.At - a.At
		local steps = math.max(math.round(span / STEP), 1)
		for step = 1, steps do
			local u = step / steps
			local own: TPose = {}
			for _, names in { ARM_NAMES, BODY_NAMES } do
				for _, name in names do
					if b.Fall then
						own[name] = a[name] + (b[name] - a[name]) * u ^ (b.Fall + (FALL_SHIFT[name] or 0))
						continue
					end
					local u2, u3 = u * u, u * u * u
					own[name] = a[name] * (2 * u3 - 3 * u2 + 1)
						+ speedAt(poses, index - 1, name) * span * (u3 - 2 * u2 + u)
						+ b[name] * (-2 * u3 + 3 * u2)
						+ speedAt(poses, index, name) * span * (u3 - u2)
				end
			end
			own.Off = a.Off:Lerp(b.Off, if b.Fall then u ^ b.Fall else u * u * (3 - 2 * u))
			keys[#keys + 1] = bodyKey(a.At + span * u, own)
		end
	end
	return keys
end

local REST_POSE = { Yaw = 4, Pitch = 12, Bend = 37, Turn = -0.22, Drop = 0.06, Stride = 0.16 }
local REST = bodyKey(0, pose(0, REST_POSE))
-- Struck, and the knees giving after it.
local LANDED = {
	Yaw = -9,
	Pitch = -21,
	Bend = 10,
	Slide = 0.3,
	Turn = 0.3,
	Chest = -0.34,
	Lunge = 0.66,
	Drop = 0.24,
	Stride = 0.46,
	Off = V(-1.85, -0.9, 0.55),
	Fall = 1.9,
}
local GIVEN = {
	Yaw = -11,
	Pitch = -17,
	Bend = 10,
	Slide = 0.3,
	Turn = 0.35,
	Chest = -0.4,
	Lunge = 0.72,
	Drop = 0.38,
	Stride = 0.52,
	Off = V(-1.85, -0.75, 0.8),
}

local RIGHT_KEYS = play({
	-- Up on the right and back over the shoulder, the chest opening after it; a breath, sinking a little further back.
	pose(0.06, {
		Yaw = -8,
		Pitch = 22,
		Bend = 37,
		Turn = -0.38,
		Chest = 0.03,
		Drop = 0.12,
		Stride = 0.12,
		Off = V(-1.35, -0.4, -1.1),
	}),
	pose(0.16, {
		Yaw = -8,
		Pitch = 74,
		Bend = 36,
		Slide = 0.1,
		Turn = -0.42,
		Chest = 0.13,
		Stride = 0.06,
		Off = V(-1.2, 0.3, -1.3),
	}),
	pose(0.225, {
		Yaw = -6,
		Pitch = 102,
		Bend = 34,
		Slide = 0.2,
		Turn = -0.34,
		Chest = 0.19,
		Lunge = 0.05,
		Stride = 0.05,
		Off = V(-1.25, 0.5, -1.3),
	}),
	pose(TOP - LATE, {
		Yaw = -4,
		Pitch = 110,
		Bend = 36,
		Slide = 0.2,
		Turn = -0.28,
		Chest = 0.21,
		Lunge = 0.1,
		Stride = 0.06,
		Off = V(-1.3, 0.5, -1.25),
	}),
	pose(HIT - LATE, LANDED),
	pose(HIT + 0.04, GIVEN),
	-- The arm drags it off to the left, round and up: where the next one starts.
	pose(HIT + 0.19, {
		Yaw = 30,
		Pitch = -30,
		Bend = 11,
		Turn = 0.58,
		Chest = -0.24,
		Lunge = 0.45,
		Drop = 0.28,
		Stride = 0.36,
		Off = V(-1.8, -1, 0.65),
	}),
	pose(HIT + 0.6, {
		Yaw = 42,
		Pitch = 44,
		Bend = 14,
		Turn = 0.33,
		Chest = -0.02,
		Lunge = 0.12,
		Drop = 0.12,
		Stride = 0.18,
		Off = V(-1.7, -1.2, 0.2),
	}),
	pose(HIT + 0.99, REST_POSE),
})
local LEFT_KEYS = play({
	-- Up on the left, across the chest and over the other shoulder.
	pose(0.06, {
		Yaw = 44,
		Pitch = 20,
		Twist = 6,
		Bend = 36,
		Turn = 0.42,
		Chest = 0.03,
		Drop = 0.1,
		Stride = 0.13,
		Off = V(-1.7, -1.1, 0.2),
	}),
	pose(0.16, {
		Yaw = 50,
		Pitch = 74,
		Twist = 44,
		Bend = 36,
		Slide = 0.5,
		Turn = 0.34,
		Chest = 0.12,
		Stride = 0.06,
		Off = V(-1.8, -0.8, 0),
	}),
	pose(0.225, {
		Yaw = 64,
		Pitch = 83,
		Twist = 66,
		Bend = 34,
		Slide = 0.55,
		Turn = 0.22,
		Chest = 0.18,
		Lunge = 0.05,
		Stride = 0.05,
		Off = V(-1.8, -0.4, -0.3),
	}),
	pose(TOP - LATE, {
		Yaw = 74,
		Pitch = 84,
		Twist = 78,
		Bend = 36,
		Slide = 0.55,
		Turn = 0.16,
		Chest = 0.2,
		Lunge = 0.1,
		Stride = 0.06,
		Off = V(-1.75, -0.2, -0.5),
	}),
	pose(HIT - LATE, LANDED),
	pose(HIT + 0.04, GIVEN),
	pose(HIT + 0.16, {
		Yaw = -34,
		Pitch = -32,
		Bend = 8,
		Turn = -0.08,
		Chest = -0.24,
		Lunge = 0.45,
		Drop = 0.28,
		Stride = 0.34,
		Off = V(-1.65, -0.75, 0.2),
	}),
	pose(HIT + 0.55, {
		Yaw = -39,
		Pitch = 31,
		Bend = 16,
		Turn = -0.31,
		Chest = -0.02,
		Lunge = 0.12,
		Drop = 0.14,
		Stride = 0.18,
		Off = V(-1.42, -0.72, -0.5),
	}),
	pose(HIT + 0.72, REST_POSE),
})

-- ================================================================ First person
-- ViewmodelController's THoldShape: the shoulders beside and behind the eye, where the user put the Spatula's right and the Rocket
-- Launcher's left; the size and the arm the rifles'. The arm swings about that shoulder and the mace goes with it: every key
-- is the arm's yaw (+ left) and pitch (+ up), how far out the fist is, and how far the mace stands up off the arm.
local HOLD = table.freeze({
	Scale = 0.5,
	Grip = V(0.95, -1.0, -1.8),
	Right = V(0.75, -1.6, 0.78),
	Left = V(-1.31, -1.76, 0.4),
	LeftRoll = 0,
	Fist = 0.3,
	Arm = 0.78,
	Stand = 0,
})
-- THE ARM DOES IT (Rivals' maul, frame by frame): the fist goes up past the eye and out of the top of the view with the mace
-- laid back over the shoulder, comes down through all of it with the arm straight, and drives on out of the bottom on the
-- far side, where it is dragged off and comes up for the next. The wrist only trails the head a little into the fall and
-- lets it go at the end. Never the fist kept in the middle and the mace turned in it.
local carried = motion.Carried(HOLD, V(0, -1.6, 0.9))
-- `yaw` + left, `pitch` + up, the forearm's own; `twist` it rolled (+ its top to the left); `bend` the mace off its line;
-- `shift` the shoulder come up, forward or down with the body.
local function show(
	t: number,
	chest: number,
	yaw: number,
	pitch: number,
	reach: number,
	twist: number,
	bend: number,
	shift: Vector3?,
	choke: number?
): any
	return carried(t, chest, yaw, pitch, reach, twist, bend, { Shift = shift, Choke = choke or 0 })
end
local WAY = HOLD.Grip - HOLD.Right
local REST_PITCH = math.deg(math.asin(WAY.Y / WAY.Magnitude))
local function ready(t: number): any
	return show(t, 0, math.deg(math.atan2(-WAY.X, -WAY.Z)), REST_PITCH, WAY.Magnitude, 0, 88 - REST_PITCH)
end
local VIEW_REST = ready(0)
-- The body: up and in with the haul (the forearm stands in the picture, the fist and the mace out of its top), down on the
-- far side with the blow.
local UP_RIGHT, UP_LEFT = V(0.06, 0.62, -1.75), V(-0.5, 0.62, -1.75)
local DOWN_LEFT, DOWN_RIGHT = V(-0.2, 0.72, -0.25), V(0.05, 0.72, -0.25)

-- Over the right shoulder, down across the middle, out at the bottom left.
local RIGHT_VIEW = {
	show(0.06, -3, -6, 6, 2.7, 0, 72, V(0, -0.08, 0.1)),
	show(0.17, -6, -7, 46, 2.3, -6, 56, UP_RIGHT * 0.7),
	show(TOP - 0.03, -8, -6, 74, 2.1, -8, 48, UP_RIGHT),
	show(TOP, -8, -6, 79, 2.1, -8, 48, UP_RIGHT),
	show(HIT - 0.055, 2, 9, 34, 2.25, -16, 38, V(-0.1, 0.6, -0.6)),
	show(HIT, 10, 21, -4, 2.3, -26, 4, DOWN_LEFT, 0.2),
	show(HIT + 0.03, 11, 23, -8, 2.3, -26, 0, DOWN_LEFT, 0.2),
	show(HIT + 0.09, 11, 23, -2, 2.26, -24, 9, DOWN_LEFT, 0.2),
	show(HIT + 0.17, 13, 27, -8, 2.26, -26, 2, DOWN_LEFT, 0.2),
	show(HIT + 0.36, 22, 40, -9, 2.3, -10, 20, V(-0.1, 0.4, -0.2), 0.1),
	show(HIT + 0.6, 16, 34, 8, 2.4, 8, 58, V(-0.05, 0.2, -0.3)),
	ready(HIT + 0.95),
}
-- Over the left one, down across the middle, out at the bottom right.
local LEFT_VIEW = {
	show(0.06, 16, 32, 16, 2.4, 10, 60, V(-0.1, 0.2, -0.3)),
	show(0.17, 17, 24, 50, 2.3, 16, 54, UP_LEFT * 0.8),
	show(TOP - 0.03, 16, 20, 74, 2.1, 18, 48, UP_LEFT),
	show(TOP, 15, 19, 79, 2.1, 18, 48, UP_LEFT),
	show(HIT - 0.055, 6, 10, 34, 2.25, 26, 38, V(-0.1, 0.6, -0.6)),
	show(HIT, -5, -9, -4, 2.3, 34, 4, DOWN_RIGHT, 0.2),
	show(HIT + 0.03, -6, -11, -8, 2.3, 34, 0, DOWN_RIGHT, 0.2),
	show(HIT + 0.09, -6, -11, -2, 2.26, 32, 9, DOWN_RIGHT, 0.2),
	show(HIT + 0.17, -8, -14, -8, 2.26, 34, 2, DOWN_RIGHT, 0.2),
	show(HIT + 0.36, -13, -23, -8, 2.4, 10, 24, V(0, 0.3, -0.1), 0.1),
	show(HIT + 0.6, -7, -13, 8, 2.6, 0, 66, V(0, 0.05, 0)),
	ready(HIT + 0.95),
}

return table.freeze({
	Hands = 1,
	Seconds = 0.95,
	Breath = 0.05,
	BreathRate = 0.4,
	HandRate = 120,
	HandDamping = 0.9,
	TwistRate = 46,
	TwistDamping = 0.75,
	TurnRate = 70,
	Rest = REST,
	ViewRest = VIEW_REST,
	Hold = HOLD,
	Home = { After = 0.16, View = 24, Body = 10.3 },
	Order = { "Right", "Left" },
	Swings = {
		Right = {
			Hit = HIT,
			Cut = CUT,
			Kick = V(-6.2, 0.9, 1.8),
			Keys = RIGHT_KEYS,
			View = table.freeze(RIGHT_VIEW) :: any,
		},
		Left = {
			Hit = HIT,
			Cut = CUT,
			Kick = V(-6.2, -0.9, -1.8),
			Keys = LEFT_KEYS,
			View = table.freeze(LEFT_VIEW) :: any,
		},
	},
	Feel = { Stop = 0.11, StopPace = 0.05, Shake = 1.2, Zoom = 3 },
	IsFloor = true,
	-- The haul and the fall are one sound, from the press to the floor: loudest just before HIT, so made again if HIT
	-- moves (Assets/sounds/Review/Melee/Mace/air_round3.py).
	Sounds = { { Node = "Swing", At = 0 } },
})
