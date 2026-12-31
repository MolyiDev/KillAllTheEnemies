-- The Yo-Yo: how it is held and thrown (yoyoMotion plays it). At rest it stands on the end of the raised hand, a skull to its
-- holder. Two throws, as a player throws a real one: `Over`, the sleeper's, cocked by the ear and flicked down over the
-- shoulder; `Side`, the forward pass, from behind the hip round and across. The arm goes through with the throw, comes back to
-- hold the string at the disc, braced against it, hauls it home and is knocked back by it: into the next one's wind-up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local motion = require(script.Parent.Parent.yoyoMotion)
local rule = require(ReplicatedStorage.GlobalShared.Core.MeleeRules.YoYo)
local V, pose = Vector3.new, motion.Pose
local LEAVES = rule.Tune.LEAVES

-- ================================================================ The body

local REST = pose("Press", 0, {
	Yaw = -13,
	Pitch = 40,
	Twist = -0.14,
	Drop = 0.05,
	Stride = 0.14,
	Off = V(-1.45, -1.1, -0.45),
})
-- Arm out to the disc, the right shoulder ahead, sat back against the pull.
local HELD = {
	Yaw = 0,
	Pitch = 6,
	Reach = 0.25,
	Aim = 0.92,
	Twist = 0.32,
	Chest = 0.05,
	Lunge = 0.22,
	Drop = 0.22,
	Stride = 0.42,
	Off = V(-1.9, -0.75, 0.35),
}
local PULLED = {
	Yaw = 0,
	Pitch = 7,
	Reach = 0.36,
	Aim = 0.92,
	Twist = 0.4,
	Chest = -0.04,
	Lunge = 0.34,
	Drop = 0.2,
	Stride = 0.44,
	Off = V(-1.9, -0.7, 0.45),
}

local OVER = {
	pose("Press", 0.036, {
		Yaw = -24,
		Pitch = 98,
		Reach = 0.1,
		Twist = -0.5,
		Chest = 0.17,
		Lunge = -0.08,
		Stride = 0.02,
		Off = V(-1.25, 0.25, -1.45),
	}),
	pose("Press", LEAVES, {
		Yaw = -2,
		Pitch = 24,
		Reach = 0.5,
		Aim = 0.1,
		Twist = 0.16,
		Chest = -0.12,
		Lunge = 0.36,
		Stride = 0.34,
		Drop = 0.08,
		Off = V(-1.75, -0.55, 0.1),
	}),
	pose("Press", 0.145, {
		Yaw = 12,
		Pitch = -24,
		Reach = 0.5,
		Twist = 0.5,
		Chest = -0.3,
		Lunge = 0.62,
		Drop = 0.24,
		Stride = 0.5,
		Off = V(-1.85, -0.6, 0.75),
	}),
	pose("Press", 0.27, HELD),
	pose("Yank", -0.02, PULLED),
	-- The haul: elbow back past the ribs, the palm coming up.
	pose("Yank", 0.075, {
		Yaw = -14,
		Pitch = 56,
		Reach = -0.1,
		Twist = -0.48,
		Chest = 0.2,
		Lunge = -0.14,
		Drop = 0.16,
		Stride = 0.18,
		Off = V(-1.5, -0.35, -1.05),
	}),
	pose("Catch", -0.012, {
		Yaw = -6,
		Pitch = 38,
		Reach = 0.2,
		Twist = -0.26,
		Chest = 0.08,
		Drop = 0.1,
		Stride = 0.14,
		Off = V(-1.55, -0.7, -0.85),
	}),
	-- Knocked back by it.
	pose("Catch", 0.05, {
		Yaw = -26,
		Pitch = 46,
		Reach = -0.1,
		Twist = -0.42,
		Chest = 0.16,
		Lunge = -0.2,
		Drop = 0.14,
		Stride = -0.02,
		Off = V(-1.45, -0.5, -1),
	}),
	-- Where the next throw comes from, if it comes.
	pose("Catch", 0.17, {
		Yaw = -58,
		Pitch = 12,
		Twist = -0.5,
		Chest = 0.08,
		Lunge = -0.1,
		Drop = 0.16,
		Stride = 0,
		Off = V(-1.3, -0.6, -1.05),
	}),
	pose("Catch", 0.62, REST),
}

local SIDE = {
	pose("Press", 0.036, {
		Yaw = -88,
		Pitch = -4,
		Reach = 0.2,
		Twist = -0.85,
		Chest = 0.02,
		Tilt = -0.12,
		Drop = 0.2,
		Lunge = -0.05,
		Stride = 0,
		Off = V(-1.05, -0.35, -1.4),
	}),
	pose("Press", LEAVES, {
		Yaw = -12,
		Pitch = 4,
		Reach = 0.55,
		Aim = 0.1,
		Twist = 0.05,
		Chest = -0.06,
		Tilt = -0.06,
		Drop = 0.2,
		Lunge = 0.34,
		Stride = 0.34,
		Off = V(-1.8, -0.5, -0.1),
	}),
	pose("Press", 0.15, {
		Yaw = 44,
		Pitch = 9,
		Reach = 0.4,
		Twist = 0.75,
		Chest = -0.12,
		Tilt = 0.06,
		Drop = 0.24,
		Lunge = 0.5,
		Stride = 0.48,
		Off = V(-1.8, -0.55, 0.85),
	}),
	pose("Press", 0.28, HELD),
	pose("Yank", -0.02, PULLED),
	pose("Yank", 0.075, {
		Yaw = -34,
		Pitch = 24,
		Reach = -0.1,
		Twist = -0.6,
		Chest = 0.14,
		Lunge = -0.14,
		Drop = 0.24,
		Stride = 0.16,
		Off = V(-1.45, -0.4, -1.1),
	}),
	pose("Catch", -0.012, {
		Yaw = -8,
		Pitch = 30,
		Reach = 0.2,
		Twist = -0.3,
		Chest = 0.06,
		Drop = 0.14,
		Stride = 0.14,
		Off = V(-1.55, -0.7, -0.85),
	}),
	pose("Catch", 0.05, {
		Yaw = -26,
		Pitch = 50,
		Reach = -0.1,
		Twist = -0.42,
		Chest = 0.16,
		Lunge = -0.2,
		Drop = 0.12,
		Stride = -0.02,
		Off = V(-1.45, -0.5, -1),
	}),
	pose("Catch", 0.17, {
		Yaw = -26,
		Pitch = 68,
		Twist = -0.4,
		Chest = 0.12,
		Lunge = -0.1,
		Drop = 0.08,
		Stride = 0.02,
		Off = V(-1.3, -0.3, -1.2),
	}),
	pose("Catch", 0.62, REST),
}

-- ================================================================ First person

-- An arm as thick as the Mace's (0.83 * Arm * Scale), the hand raised low on the right.
local HOLD = table.freeze({
	Scale = 0.453,
	Grip = V(0.95, -0.87, -1.62),
	Right = V(0.8, -1.84, -0.92),
	Left = V(-1.4, -5, 0),
	LeftRoll = 0,
	Fist = 0.3,
	Arm = 0.86,
	Stand = 0,
})
-- `elbow` where the forearm comes from (the shoulder's, the chest's and the elbow's own going together), `yaw` + left, `pitch` + up.
local function show(
	on: string,
	at: number,
	elbow: Vector3,
	yaw: number,
	pitch: number,
	reach: number,
	aim: number?
): any
	return pose(
		on,
		at,
		{ Elbow = elbow, Yaw = yaw, Pitch = pitch, Reach = reach, Aim = aim or 0, Off = V(-1.6, -4.2, -2.4) }
	)
end
local WAY = HOLD.Grip - HOLD.Right
local REST_YAW, REST_PITCH = math.deg(math.atan2(-WAY.X, -WAY.Z)), math.deg(math.asin(WAY.Y / WAY.Magnitude))
local function ready(on: string, at: number): any
	return show(on, at, HOLD.Right, REST_YAW, REST_PITCH, WAY.Magnitude)
end
local HELD_ELBOW = V(0.86, -1.08, -0.3)

-- Up and out of the top of the view, down through it, out of the bottom past the middle; then at the string, low on the right.
local OVER_VIEW = {
	show("Press", 0.036, V(1.34, -1.36, -0.6), -4, 74, 1.42),
	show("Press", LEAVES, V(0.68, -1.08, -0.34), 3, 15, 1.5),
	show("Press", 0.145, V(0.5, -1.06, -0.24), 16, -16, 1.75),
	show("Press", 0.27, HELD_ELBOW, 4, 8, 1.5, 0.6),
	show("Yank", -0.02, HELD_ELBOW + V(-0.02, 0.03, -0.12), 4, 9, 1.55, 0.6),
	show("Yank", 0.07, V(1.0, -0.95, 0.35), -14, 30, 1.15),
	show("Catch", -0.012, V(0.82, -1.62, -0.75), -5, 50, 1.25),
	show("Catch", 0.045, V(1.02, -1.9, -0.45), -10, 60, 1.15),
	show("Catch", 0.18, V(1.15, -1.3, -0.1), -30, 26, 1.2),
	ready("Catch", 0.62),
}
-- Out of the right edge, round across all of it, out of the left; then at the string.
local SIDE_VIEW = {
	show("Press", 0.036, V(0.95, -0.82, 0.1), -64, -4, 1.35),
	show("Press", LEAVES, V(0.64, -1.0, -0.32), -4, 10, 1.5),
	show("Press", 0.15, V(0.3, -0.98, -0.2), 60, 6, 1.75),
	show("Press", 0.28, HELD_ELBOW, 4, 8, 1.5, 0.6),
	show("Yank", -0.02, HELD_ELBOW + V(-0.02, 0.03, -0.12), 4, 9, 1.55, 0.6),
	show("Yank", 0.07, V(1.05, -1.1, 0.3), -26, 12, 1.15),
	show("Catch", -0.012, V(0.82, -1.62, -0.75), -5, 50, 1.25),
	show("Catch", 0.045, V(1.02, -1.9, -0.45), -10, 60, 1.15),
	show("Catch", 0.18, V(0.98, -0.95, 0), -12, 56, 1.2),
	ready("Catch", 0.62),
}

-- ================================================================

-- A body it breaks is flung off along the disc's rim, the way it turns: over the shoulder it turns one way, from the side the other.
local function corpse(kind: string, _feet: Vector3, _from: Vector3, way: Vector3, random: Random): Vector3
	local side = Vector3.new(-way.Z, 0, way.X) * (if kind == "Side" then -1 else 1)
	return side * random:NextNumber(12, 24)
		+ way * random:NextNumber(-2, 10)
		+ Vector3.new(0, random:NextNumber(16, 25), 0)
end

return table.freeze({
	Hands = 1,
	Hold = HOLD,
	Motion = motion,
	Rest = REST,
	ViewRest = ready("Press", 0),
	Order = { "Over", "Side" },
	-- `Spin` which way it turns about its axle; `Roll` how far it lies over on its string as it flies and as it spins (90 flat: a
	-- saw); `Bow` how far its way out bends off the straight line (the holder's right, up).
	Throws = {
		Over = { Body = OVER, View = OVER_VIEW, Spin = 1, Roll = 20, SpinRoll = 72, Bow = V(0, 0.5, 0) },
		Side = { Body = SIDE, View = SIDE_VIEW, Spin = -1, Roll = 80, SpinRoll = 106, Bow = V(0.9, 0.1, 0) },
	},
	Loose = { Body = 19, View = 18 },
	-- The disc lands where it lands: nothing falls on a fixed beat (its effects time the view's answers).
	HitAfter = function(_kind: string): number
		return math.huge
	end,
	Told = motion.Told,
	Pieces = motion.Pieces,
	Corpse = corpse,
	-- A body's own bricks once a throw, or they bury the saw.
	HitGap = 0.7,
	Feel = { Stop = 0, StopPace = 1, Shake = 0, Zoom = 0 },
	Sounds = { { Node = "Throw", At = 0.06 } },
	-- Heard for a third of a second a throw: from another place in it each time (SpecialMeleeController).
	Loops = { Spin = { After = 0, Over = 0.04, Slow = 1, Fast = 1, Least = 1 } },
})
