-- The Dragon Claws' hold and their rakes (clawMotion plays them): a claw on each hand, held up like a creature's about to
-- pounce. A held trigger is one figure: the right hand rakes across to the left, which draws the left one back to rake to the
-- right, and so on by turns (the third comes down from over the right shoulder), each hand coming home low and out of the way of
-- the one that cuts. Then both arms are thrown wide, talons spread and burning, and rake down across each other: the X they cut
-- calls the giant's claw.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rule = require(ReplicatedStorage.GlobalShared.Core.MeleeRules.DragonClaw)
local motion = require(script.Parent.Parent.clawMotion)
local V = Vector3.new

local HIT, DOWN_HIT = Rule.Tune.CLAWS.Left.Hit, Rule.Tune.CLAWS.Down.Hit
local GIANT_HIT, GIANT_SECONDS = Rule.Tune.GIANT.Hit, Rule.Tune.GIANT.Seconds
-- The X is cut.
local CROSS = Rule.Tune.CLAWS.Cross.Hit
-- Both arms wrench it open: the giant hauls itself out of it.
local WRENCH = 0.415

-- ================================================================ The body

-- Every key is a RIGHT arm's (torso space, -Z ahead); the left hand's are worked out so too and mirrored (clawMotion). The stiff
-- R6 arm about its shoulder: the way it points, where the back of the hand looks, how far it is slid out of its shoulder.
local JOINT, ARM = V(1, 0.5, 0), 1.46
local function reach(at: number, way: Vector3, back: Vector3, out: number, more: { [string]: any }?): any
	return motion.Key(at, JOINT + way.Unit * (ARM + out), way, back, more)
end

-- About to pounce: low over legs set wide, the chest leaning in and turned, the left hand out low ahead and the right one drawn
-- back high by its shoulder; talons in and down, their backs up. Never the two alike, and never up with the palms ahead, which
-- is somebody giving in. What moves in it is clawStance's.
local CROUCH = { Twist = -0.26, Chest = -0.3, Drop = 0.42, Lunge = 0.12, Stride = 0.2 }
local REST = reach(0, V(0.52, 0.2, -0.8), V(0.5, 0.86, 0.1), 0.02, CROUCH)
local LEFT_REST = reach(0, V(0.72, -0.28, -0.85), V(0.6, 0.8, 0), 0.14, CROUCH)

-- Running: an R6 run's own shape (Animations.md 20) held still, for heavy hands: the chest leaning in and turned, the left claw out
-- ahead, the right one trailing low behind, clear of the leg, where the first rake takes it from. Both show the backs of their
-- hands, their talons curled under (clawStance.CURLED): held out to the sides and open they flapped like a pair of big gloves.
local RUN = { Twist = -0.42, Chest = -0.4 }
-- An arm as whoever stands before it sees it: degrees over level and inward, its hand's back tipped out by so much. Laid on the
-- chest by the chest's own turn, which for the left hand (worked out as a right one) is the other way round.
local function guard(twist: number, up: number, inward: number, tipped: number, out: number): any
	local chest = (CFrame.Angles(0, twist, 0) * CFrame.Angles(RUN.Chest, 0, 0)):Inverse()
	local arm = CFrame.Angles(0, math.rad(inward), 0) * CFrame.Angles(math.rad(up), 0, 0)
	return reach(0, chest * arm.LookVector, chest * (arm * CFrame.Angles(0, 0, -math.rad(tipped))).UpVector, out, RUN)
end
local RUN_RIGHT = guard(RUN.Twist, -120, 42, 150, 0.2)
local RUN_LEFT = guard(-RUN.Twist, 2, 2, 26, 0.34)

-- The body's channels the other way round.
local function turnedOver(key: any): any
	local copy = table.clone(key)
	copy.Twist, copy.Tilt, copy.Stride = -key.Twist, -key.Tilt, -key.Stride
	return table.freeze(copy)
end

-- `arms` with the body of `body`, key by key: the hand that is not cutting while the other is.
local function bodyOf(arms: { any }, body: { any }): { any }
	local made = {}
	for index, key in arms do
		local own = table.clone(key)
		for _, name in { "Twist", "Chest", "Tilt", "Drop", "Lunge", "Stride" } do
			own[name] = body[index][name]
		end
		made[index] = table.freeze(own)
	end
	return made
end

-- ================================================================ First person

-- The arm is the house's box, its end inside the hand (no Fist): what is held IS the hand.
local HOLD = table.freeze({
	Scale = 0.5,
	Grip = V(1.2, -0.76, -1.28),
	Right = V(1.62, -1.42, 0.42),
	Left = V(-1.62, -1.42, 0.42),
	LeftRoll = 0,
	Fist = 0,
	Arm = 1.205,
	Stand = 0,
})
-- The chest turns about here and takes the shoulders round: a hand crosses the view because the body does.
local carried = motion.Carried(HOLD, V(0, -0.9, 0.6))
-- `yaw` + left and `pitch` + up, the forearm's own; `twist` it rolled (+ the hand's back to the left).
local function show(
	at: number,
	chest: number,
	yaw: number,
	pitch: number,
	far: number,
	twist: number,
	shift: Vector3?
): any
	return carried(at, chest, yaw, pitch, far, twist, 0, { Shift = shift })
end
local WAY = HOLD.Grip - HOLD.Right
local YAW, PITCH, FAR = math.deg(math.atan2(-WAY.X, -WAY.Z)), math.deg(math.asin(WAY.Y / WAY.Magnitude)), WAY.Magnitude
-- Rolled, its back up and out: flat, the talons read as finger nails. The right one is drawn back and high, the left one out
-- low ahead (`readyLeft`), as on the body.
local function ready(at: number): any
	return show(at, 0, YAW + 2, PITCH + 3, FAR + 0.04, -40, V(0.06, 0.05, -0.04))
end
local function readyLeft(at: number): any
	return show(at, 0, YAW + 6, PITCH - 4, FAR + 0.1, -46, V(0, -0.04, -0.26))
end

-- ================================================================ The rakes

-- How a hand is over a swing (clawMotion.POSES), how quick it goes there: the one that cuts, and the one drawn back.
local function open(hooksAt: number): { any }
	return {
		{ At = 0, Pose = "Spread", Rate = 46 },
		{ At = hooksAt, Pose = "Hook", Rate = 52, Damping = 0.62 },
		{ At = hooksAt + 0.26, Pose = "Rest", Rate = 13 },
	}
end
local function drawn(hit: number): { any }
	return {
		{ At = 0, Pose = "Hook", Rate = 30 },
		{ At = hit, Pose = "Rest", Rate = 20 },
		{ At = hit + 0.14, Pose = "Spread", Rate = 16, Damping = 0.7 },
		{ At = hit + 0.5, Pose = "Rest", Rate = 11 },
	}
end

-- The hand that cuts: from out at its own side, across the whole body, hooked shut on the far one.
local ACROSS_BODY = {
	reach(
		0.075,
		V(0.72, 0.42, -0.5),
		V(0.5, 0.62, 0.6),
		0.1,
		{ Twist = -0.5, Chest = 0.07, Stride = 0.06, Drop = 0.1 }
	),
	reach(HIT, V(-0.05, 0.08, -1), V(0.9, 0.42, 0), 0.4, {
		Twist = 0.28,
		Chest = -0.1,
		Lunge = 0.34,
		Drop = 0.18,
		Stride = 0.2,
	}),
	reach(HIT + 0.075, V(-0.62, -0.22, -0.76), V(0.62, 0.72, -0.3), 0.3, {
		Twist = 0.92,
		Chest = -0.18,
		Lunge = 0.42,
		Drop = 0.28,
		Stride = 0.27,
	}),
	reach(HIT + 0.25, V(-0.62, -0.32, -0.72), V(0.55, 0.78, -0.2), 0.15, {
		Twist = 0.88,
		Chest = -0.13,
		Lunge = 0.28,
		Drop = 0.24,
		Stride = 0.24,
	}),
	motion.At(REST, 0.95),
}
-- The other one, from wherever it hooked shut: home low, then up and out behind its shoulder, which the turn of the chest has
-- drawn back for it.
local function drawnBack(hit: number, body: { any }): { any }
	return bodyOf({
		reach(body[1].At, V(0.1, -0.62, -0.7), V(0.7, 0.6, -0.3), 0.1),
		reach(hit, V(0.62, -0.48, -0.5), V(0.75, 0.55, 0), 0),
		reach(hit + 0.075, V(0.8, -0.05, -0.36), V(0.6, 0.7, 0.2), 0),
		reach(hit + 0.25, V(0.78, 0.46, -0.34), V(0.4, 0.62, 0.68), 0.1),
		motion.At(REST, 0.95),
	}, body)
end
local BACK_BODY = drawnBack(HIT, ACROSS_BODY)

-- `keys` that end in the other hand's hold.
local function homeTo(rest: any, keys: { any }): { any }
	local made = table.clone(keys)
	made[#made] = motion.At(rest, keys[#keys].At)
	return made
end

local ACROSS_VIEW = {
	show(0.075, -20, -12, 24, 1.85, -36, V(0, 0.4, -0.3)),
	show(HIT, 10, 22, 13, 2.2, -72, V(0, 0.55, -0.3)),
	show(HIT + 0.065, 38, 62, 0, 2.1, -66, V(-0.1, 0.42, -0.3)),
	show(HIT + 0.24, 42, 72, -12, 1.95, -44, V(-0.1, 0.1, -0.1)),
	ready(0.9),
}
local function drawnView(hit: number): { any }
	return {
		show(hit - 0.075, 16, 38, -34, 1.75, -40, V(0, -0.1, -0.1)),
		show(hit, 0, 10, -34, 1.7, -40, V(0, 0, -0.1)),
		show(hit + 0.065, -8, 0, -8, 1.8, -42, V(0, 0.15, -0.2)),
		show(hit + 0.24, -12, -3, 20, 1.9, -44, V(-0.05, 0.36, -0.35)),
		ready(0.9),
	}
end
local BACK_VIEW = drawnView(HIT)

-- A rake of one hand while the other is drawn back; the left hand's is the right one's in the mirror.
local LEFT = {
	With = "Right",
	Hit = HIT,
	Cut = Vector2.new(0.09, 0.24),
	Kick = V(-0.7, 2.6, 2.8),
	Hand = open(HIT + 0.01),
	Keys = ACROSS_BODY,
	View = ACROSS_VIEW,
	LeftHand = drawn(HIT),
	LeftKeys = homeTo(LEFT_REST, BACK_BODY),
	LeftView = homeTo(readyLeft(0), BACK_VIEW),
}

local RIGHT = {
	With = "Left",
	Hit = HIT,
	Cut = Vector2.new(0.09, 0.24),
	Kick = V(-0.7, -2.6, -2.8),
	Hand = drawn(HIT),
	Keys = (function()
		local keys = {}
		for index, key in BACK_BODY do
			keys[index] = turnedOver(key)
		end
		return homeTo(REST, keys)
	end)(),
	View = BACK_VIEW,
	LeftHand = open(HIT + 0.01),
	LeftKeys = homeTo(LEFT_REST, ACROSS_BODY),
	LeftView = homeTo(readyLeft(0), ACROSS_VIEW),
}

local DOWN_BODY = {
	reach(
		0.09,
		V(0.3, 0.92, -0.22),
		V(0.15, 0.25, 0.95),
		0.3,
		{ Twist = -0.45, Chest = 0.2, Stride = 0.04, Drop = 0.05 }
	),
	reach(DOWN_HIT, V(-0.1, 0.12, -1), V(0.3, 0.95, 0.1), 0.45, {
		Twist = 0.25,
		Chest = -0.2,
		Lunge = 0.4,
		Drop = 0.18,
		Stride = 0.18,
	}),
	reach(DOWN_HIT + 0.075, V(-0.42, -0.62, -0.66), V(0.25, 0.7, -0.66), 0.35, {
		Twist = 0.72,
		Chest = -0.36,
		Lunge = 0.5,
		Drop = 0.32,
		Stride = 0.28,
	}),
	reach(DOWN_HIT + 0.25, V(-0.52, -0.55, -0.66), V(0.3, 0.75, -0.5), 0.15, {
		Twist = 0.8,
		Chest = -0.24,
		Lunge = 0.32,
		Drop = 0.26,
		Stride = 0.26,
	}),
	motion.At(REST, 0.95),
}
local DOWN = {
	With = "Right",
	Hit = DOWN_HIT,
	Cut = Vector2.new(0.1, 0.26),
	Kick = V(-3.4, 0.9, 1.2),
	Hand = open(DOWN_HIT + 0.01),
	Keys = DOWN_BODY,
	View = {
		show(0.09, -12, -4, 66, 1.85, -6, V(0, 0.45, -0.7)),
		show(DOWN_HIT, 8, 20, 12, 2.2, -10, V(-0.1, 0.55, -0.35)),
		show(DOWN_HIT + 0.065, 16, 32, -34, 2.1, -6, V(-0.05, 0.35, -0.25)),
		show(DOWN_HIT + 0.24, 26, 46, -34, 1.9, 0, V(0, 0.1, 0)),
		ready(0.9),
	},
	LeftHand = drawn(DOWN_HIT),
	LeftKeys = homeTo(LEFT_REST, drawnBack(DOWN_HIT, DOWN_BODY)),
	LeftView = homeTo(readyLeft(0), drawnView(DOWN_HIT)),
}

-- The X. Both arms thrown wide and high, the chest open to it; raked down across each other, the right one over the left; held
-- crossed and low while the giant's hand takes hold of what they cut; and torn apart to their own sides as it hauls itself out,
-- where the next rake begins.
local function crossing(over: number): { any }
	return {
		reach(0.1, V(0.9, 0.62, -0.12), V(0.1, 0.55, 0.85), 0.35, { Chest = 0.24, Stride = 0.1, Drop = 0.02 }),
		reach(CROSS - 0.035, V(0.7, 0.62, -0.5), V(0.45, 0.5, 0.7), 0.42, {
			Chest = 0.12,
			Lunge = 0.12,
			Stride = 0.16,
			Drop = 0.08,
		}),
		reach(CROSS + 0.01, V(-0.06, 0.14 + over, -1), V(0.8, 0.6, 0), 0.4 + over, {
			Chest = -0.16,
			Lunge = 0.34,
			Stride = 0.22,
			Drop = 0.2,
		}),
		reach(CROSS + 0.07, V(-0.6, -0.34 + over, -0.72), V(0.6, 0.75, -0.3), 0.3 + over, {
			Chest = -0.32,
			Lunge = 0.46,
			Stride = 0.26,
			Drop = 0.33,
		}),
		reach(WRENCH - 0.03, V(-0.52, -0.5 + over, -0.7), V(0.5, 0.8, -0.3), 0.2 + over, {
			Chest = -0.26,
			Lunge = 0.4,
			Stride = 0.25,
			Drop = 0.3,
		}),
		reach(WRENCH + 0.09, V(0.74, -0.1, -0.5), V(0.55, 0.75, 0.2), 0.2, {
			Chest = 0.06,
			Lunge = 0.24,
			Stride = 0.2,
			Drop = 0.2,
		}),
		motion.At(REST, 1.15),
	}
end
local function crossingView(over: number): { any }
	return {
		show(0.1, -16, -22, 40, 2, -28, V(0.05, 0.5, -0.45)),
		show(CROSS - 0.035, -10, -10, 38, 2.15, -36, V(0, 0.6, -0.45)),
		show(CROSS + 0.01, 10, 24, 10 + over * 40, 2.2 + over, -62, V(0, 0.55, -0.4)),
		show(CROSS + 0.07, 30, 54, -14 + over * 40, 2.1 + over, -60, V(-0.05, 0.4, -0.3)),
		show(WRENCH - 0.03, 30, 58, -26 + over * 40, 1.95 + over, -50, V(0, 0.1, -0.1)),
		show(WRENCH + 0.09, -14, -14, 4, 1.8, -42, V(0, 0.2, -0.2)),
		ready(1.1),
	}
end
local CROSSED = {
	{ At = 0, Pose = "Spread", Rate = 40 },
	{ At = CROSS + 0.01, Pose = "Hook", Rate = 60, Damping = 0.6 },
	{ At = WRENCH, Pose = "Spread", Rate = 30, Damping = 0.7 },
	{ At = WRENCH + 0.3, Pose = "Rest", Rate = 11 },
}
local GIANT = {
	With = "Both",
	Hit = WRENCH,
	Cut = Vector2.new(CROSS - 0.06, CROSS + 0.09),
	-- The X's kick and the giant's are given as they are seen (meleeFx/DragonClaw).
	Kick = Vector3.zero,
	Hand = CROSSED,
	Keys = crossing(0.12),
	View = crossingView(0.12),
	LeftHand = CROSSED,
	LeftKeys = homeTo(LEFT_REST, crossing(-0.06)),
	LeftView = homeTo(readyLeft(0), crossingView(-0.06)),
}

local FEEL = table.freeze({ Stop = 0.045, StopPace = 0.12, Shake = 0.9, Zoom = 1.8 })
local GIANT_FEEL = table.freeze({ Stop = 0, StopPace = 1, Shake = 0, Zoom = 0 })
local SWINGS: { [string]: any } = { Left = LEFT, Right = RIGHT, Down = DOWN, Giant = GIANT }

local SPEC: { [string]: any } = {
	Motion = motion,
	Hands = 2,
	Hold = HOLD,
	HitAfter = Rule.HitAfter,
	KickOf = function(kind: string): Vector3
		return SWINGS[kind].Kick
	end,
	FeelOf = function(kind: string)
		return if kind == "Giant" then GIANT_FEEL else FEEL
	end,
	Pieces = motion.Pieces,
	-- Whose a hit is: the giant's while its hand drags, whatever its holder has thrown since; before that the X's.
	KindNow = function(state: any, kind: string): string
		local since = state.Clock - state.BlazeAt - GIANT_HIT
		if since >= -0.02 and since < GIANT_SECONDS + 0.25 then return "Giant" end
		return if kind == "Giant" then "Cross" else kind
	end,
	-- Thrown the way the hand went: low off a rake, high and far off the giant's.
	Corpse = function(kind: string, _feet: Vector3, _from: Vector3, way: Vector3, random: Random): (Vector3, number)
		local along = V(way.Z, 0, -way.X) * Rule.Side(kind)
		if kind == "Giant" then
			return along * random:NextNumber(34, 50) + way * random:NextNumber(-4, 14) + V(
				0,
				random:NextNumber(30, 44),
				0
			),
				random:NextNumber(7, 13)
		end
		return along * random:NextNumber(16, 24) + way * random:NextNumber(12, 20) + V(0, random:NextNumber(12, 18), 0),
			random:NextNumber(5, 9)
	end,
	-- What two slashes meet in, or one alone finishes, goes in burnt bricks on the spot; the giant's are thrown whole.
	Breaks = function(kind: string, _share: number): boolean
		return kind ~= "Giant"
	end,
	Seconds = 0.5,
	-- What breathes is the stance (clawStance), which begins this long after a blow, on the way home.
	Breath = 0,
	BreathRate = 0.3,
	StanceAfter = 0.3,
	HandRate = 95,
	HandDamping = 0.86,
	TwistRate = 62,
	TwistDamping = 0.82,
	TurnRate = 60,
	Home = { After = 0.1, View = 15, Body = 13 },
	Rest = REST,
	Run = RUN_RIGHT,
	ViewRest = ready(0),
	Order = Rule.Tune.KINDS,
	Swings = SWINGS,
	Feel = FEEL,
	-- The giant's own blow is heard: no Bite under it (SpecialMeleeController).
	Unbitten = { Giant = true },
	Sounds = {
		{ Node = "Swipe", At = 0.05, Kind = "Left" },
		{ Node = "Swipe", At = 0.05, Kind = "Right" },
		{ Node = "SwipeDown", At = 0.05, Kind = "Down" },
		{ Node = "Palm", At = 0, Kind = "Giant" },
		-- The X. The giant's own two are its effects' (meleeFx/DragonClaw): the next press comes before it is down.
		{ Node = "Cross", At = CROSS, Kind = "Giant" },
	},
}

-- The left hand's own: the same clock and springs, its keys.
local leftSpec = table.clone(SPEC)
leftSpec.Swings = {}
leftSpec.Rest, leftSpec.ViewRest = LEFT_REST, readyLeft(0)
leftSpec.Run = RUN_LEFT
for kind, swing in SWINGS do
	leftSpec.Swings[kind] = table.freeze({
		Hit = swing.Hit,
		Cut = swing.Cut,
		Hand = swing.LeftHand,
		Keys = swing.LeftKeys,
		View = swing.LeftView,
	})
end
SPEC.LeftSpec = table.freeze(leftSpec)

return table.freeze(SPEC)
