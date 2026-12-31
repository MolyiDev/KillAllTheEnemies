-- The Scythe's hold and its sweeps (scytheMotion plays them). BIG AND LOW, as a field is mown: both hands on a tall shaft, the
-- blade flat, its point leading, so it hooks round the crowd. `Left` from out past the right edge to past the left one,
-- `Right` the same way back with the blade turned over in the hands behind the holder; a held trigger is one flat figure
-- of eight. `Harvest`: the full blade hoisted up the middle, hauled behind the right shoulder, and swept the whole way round
-- with the body turning under it.
-- First person is held as our own two-handed weapons are (the Knight Sword's place and arms, the Double Axe's sweeps): on the
-- right of the screen, the head up at the right, the blade over toward the middle with its point just short of the crosshair.
local motion = require(script.Parent.Parent.scytheMotion)
local V, key, at = Vector3.new, motion.Key, motion.At
local Ease = motion.Ease

local HIT, HARVEST_HIT = 0.27, 0.4
local INTERVAL = 0.72

-- The Knight Sword's shoulders, and its arms' share of the view (8.7% of its width at the right fist).
local HOLD = table.freeze({
	Scale = 0.42,
	Grip = V(0.8, -0.72, -1.36),
	Right = V(0.36, -0.62, -0.1),
	Left = V(-0.4, -0.62, -0.25),
	LeftRoll = 0,
	RightRoll = 0,
	Fist = 0.3,
	Arm = 0.81,
	Stand = 0,
})

-- ================================================================ First person

-- The chest turns about here and takes both shoulders round (`chest` degrees, + left).
local NECK = V(0, -0.62, 0.35)
-- The blade's roll about the shaft: flat with its point to the left, and to the right; between the two it is turned over
-- by way of standing up over the shaft (UP), where its cells are seen lighting.
local TO_LEFT, UP, TO_RIGHT = -90, -180, -270
-- The left fist closes up under the right one at rest, and has slid some way down the shaft in a blow.
local CLOSED, OPEN = -0.5, -0.2
local SUNK = V(0, -0.8, 0)
local function view(
	when: number,
	palm: Vector3,
	yaw: number,
	pitch: number,
	roll: number,
	choke: number,
	chest: number,
	ease: (number) -> number,
	left: number?
): any
	local turn = CFrame.new(NECK) * CFrame.Angles(0, math.rad(chest), 0) * CFrame.new(-NECK)
	-- In a blow the body sinks under it: from there the arms come up to the shaft and it lies on them; level with it, it ran
	-- down through them.
	local sunk = if left == CLOSED then Vector3.zero else SUNK
	return motion.View(when, palm, yaw, pitch, roll, ease, {
		Choke = choke,
		Left = left or OPEN,
		Elbow = turn * HOLD.Right + sunk,
		ElbowLeft = turn * HOLD.Left + sunk,
	})
end
local VIEW_REST = view(0, HOLD.Grip, -83.8, 65.2, -98.9, 0.26, 0, Ease.Even, CLOSED)
local function home(when: number): any
	return at(VIEW_REST, when, Ease.Smooth)
end

local LEFT_VIEW = table.freeze({
	view(0.1, V(1.8, -0.85, -1.3), -104, 12, TO_LEFT, -0.08, -30, Ease.Thrown),
	view(0.19, V(1.45, -0.82, -1.5), -72, 12, TO_LEFT, -0.12, -22, Ease.Falling),
	view(HIT, V(0.22, -0.74, -1.74), 8, 13, TO_LEFT, -0.15, 6, Ease.Even),
	view(HIT + 0.08, V(-1.7, -1.12, -1.55), 74, 8, TO_LEFT - 8, -0.12, 36, Ease.Even),
	-- It hangs there past the left edge, turning over: the head low in the corner, the blade coming up over it.
	view(HIT + 0.26, V(-1.6, -1.4, -1.5), 48, 12, UP + 24, -0.05, 42, Ease.Thrown),
	view(HIT + 0.45, V(-1.45, -1.3, -1.5), 44, 18, UP - 10, 0, 36, Ease.Even),
	home(1.25),
})
local RIGHT_KEYS = {
	view(0.1, V(-1.9, -1.1, -1.35), 100, 10, TO_RIGHT, -0.08, 34, Ease.Thrown),
	view(0.19, V(-1.35, -0.92, -1.4), 68, 12, TO_RIGHT, -0.12, 26, Ease.Falling),
	view(HIT, V(0.12, -0.74, -1.74), -8, 13, TO_RIGHT, -0.15, -4, Ease.Even),
	view(HIT + 0.08, V(1.8, -1.12, -1.55), -74, 8, TO_RIGHT + 8, -0.12, -30, Ease.Even),
	view(HIT + 0.26, V(1.65, -1.35, -1.5), -50, 12, UP - 24, -0.05, -34, Ease.Thrown),
	view(HIT + 0.45, V(1.4, -1.2, -1.5), -47, 20, UP + 16, 0, -26, Ease.Even),
	home(1.2),
}
-- Thrown with the scythe on the right (from rest, not out of a sweep to the left), it goes to its wind-up over the top, as
-- the Double Axe does: straight across, the wind-up was itself a sweep the wrong way.
local RIGHT_OVER = table.freeze({
	view(0.055, V(-0.2, -0.5, -1.3), -4, 74, UP, 0, 6, Ease.Even),
	table.unpack(RIGHT_KEYS),
})
-- The full blade hoisted to the middle where it is seen burning, hauled down behind the right edge, and across.
local HARVEST_VIEW = table.freeze({
	view(0.13, V(0.46, -0.6, -1.4), -84, 78.6, -124, 0.26, 4, Ease.Thrown, CLOSED),
	view(0.18, V(0.5, -0.54, -1.38), -85, 76.5, -122, 0.26, 0, Ease.Even, CLOSED),
	view(0.29, V(2, -0.85, -1.25), -118, 14, TO_LEFT, -0.08, -36, Ease.Smooth),
	view(HARVEST_HIT, V(0.22, -0.78, -1.8), 6, 13, TO_LEFT, -0.1, 6, Ease.Falling),
	view(0.47, V(-2.1, -1.2, -1.5), 95, 8, TO_LEFT, 0, 42, Ease.Even),
	view(0.56, V(-2.7, -1.6, -0.6), 150, 6, TO_LEFT, 0, 60, Ease.Even),
})
-- And back from behind the right edge as the body comes round under it.
local BEHIND = view(0, V(2.8, -1.5, -0.45), -160, 6, TO_LEFT, -0.12, -60, Ease.Even)
local AROUND_VIEW = table.freeze({
	view(0.12, V(1.8, -1.1, -1.4), -100, 12, TO_LEFT, -0.12, -30, Ease.Even),
	home(0.5),
})

-- ================================================================ The body

-- The right fist, the shaft's way to the head and the way the blade's point looks (torso space); `out` how far both fists
-- have run down the shaft, so the head is that much further out.
local function both(
	when: number,
	hand: Vector3,
	tip: Vector3,
	blade: Vector3,
	out: number,
	more: { [string]: any }
): any
	-- The fists stay a grip's length apart on it, the shaft square across both forearms: closer, the left one lay along it.
	more.Slide, more.Left = -out, out
	return key(when, hand, tip, blade:Cross(tip), more)
end
-- Flat, the point leading round to the left (`side` 1) or to the right (-1).
local function flat(when: number, hand: Vector3, tip: Vector3, side: number, out: number, more: { [string]: any }): any
	return both(when, hand, tip, V(tip.Z, 0, -tip.X) * side, out, more)
end
-- Turned over, the blade stands over the shaft.
local OVER = Vector3.yAxis

-- Tall at the right side, the blade over the head to the left and ahead: its whole shape against the sky from behind and
-- from the front (straight ahead, from behind it was a stick).
local REST = both(0, V(0.95, 0.75, -1.45), V(0.62, 1, 0.05), V(-0.8, 0, -0.6), 0, { Twist = -0.12, Stride = 0.14 })

local LEFT = table.freeze({
	Hit = HIT,
	Cut = Vector2.new(0.17, 0.4),
	Kick = V(-1.5, 3.2, 3.6),
	Keys = {
		flat(
			0.1,
			V(0.95, 0.35, -1.6),
			V(0.98, 0.1, -0.08),
			1,
			0.4,
			{ Twist = -1.11, Chest = 0.06, Drop = 0.12, Stride = 0.1 }
		),
		flat(
			0.17,
			V(0.95, 0.2, -1.65),
			V(0.96, -0.02, -0.08),
			1,
			0.7,
			{ Twist = -0.88, Chest = 0.02, Drop = 0.2, Lunge = 0.05, Stride = 0.16 }
		),
		flat(
			HIT,
			V(0.75, 0.05, -1.75),
			V(0.93, -0.26, -0.08),
			1,
			1,
			{ Twist = 1.49, Chest = -0.14, Drop = 0.36, Lunge = 0.3, Stride = 0.36 }
		),
		flat(
			HIT + 0.08,
			V(0.75, 0, -1.7),
			V(0.95, -0.2, -0.08),
			1,
			1,
			{ Twist = 2.49, Chest = -0.2, Drop = 0.4, Lunge = 0.34, Stride = 0.4 }
		),
		both(
			HIT + 0.26,
			V(0.75, 0.1, -1.85),
			V(0.96, -0.1, -0.08),
			OVER,
			0.9,
			{ Twist = 2.52, Chest = -0.18, Drop = 0.28, Lunge = 0.2, Stride = 0.34 }
		),
		both(
			HIT + 0.45,
			V(0.77, 0.25, -1.92),
			V(0.96, 0.08, -0.08),
			OVER,
			0.8,
			{ Twist = 2.37, Chest = -0.08, Drop = 0.16, Lunge = 0.1, Stride = 0.26 }
		),
		at(REST, 1.15),
	},
	View = LEFT_VIEW,
})
local RIGHT_BODY = {
	flat(
		0.1,
		V(0.8, 0.35, -1.9),
		V(0.96, 0.1, -0.08),
		-1,
		0.8,
		{ Twist = 2.55, Chest = -0.05, Drop = 0.16, Stride = 0.24, Lunge = 0.08 }
	),
	flat(
		0.17,
		V(0.85, 0.25, -1.85),
		V(0.96, 0.02, -0.08),
		-1,
		0.9,
		{ Twist = 2.55, Chest = -0.08, Drop = 0.22, Stride = 0.26, Lunge = 0.14 }
	),
	flat(
		HIT,
		V(0.85, 0.15, -1.8),
		V(0.95, -0.16, -0.08),
		-1,
		1,
		{ Twist = 1.19, Chest = -0.14, Drop = 0.34, Stride = 0.26, Lunge = 0.28 }
	),
	flat(
		HIT + 0.08,
		V(1, 0.2, -1.55),
		V(0.97, -0.02, -0.08),
		-1,
		1,
		{ Twist = -0.33, Chest = -0.04, Drop = 0.36, Stride = 0.1, Lunge = 0.24 }
	),
	both(
		HIT + 0.26,
		V(1, 0.3, -1.5),
		V(0.97, 0.1, -0.08),
		OVER,
		0.7,
		{ Twist = -0.83, Chest = 0.04, Drop = 0.22, Stride = 0.02, Lunge = 0.1 }
	),
	both(
		HIT + 0.45,
		V(0.95, 0.45, -1.5),
		V(0.95, 0.3, -0.08),
		OVER,
		0.3,
		{ Twist = -0.7, Chest = 0.05, Drop = 0.1, Stride = 0.06, Lunge = 0.04 }
	),
	at(REST, 1.15),
}
local RIGHT = table.freeze({
	Hit = HIT,
	Cut = Vector2.new(0.17, 0.4),
	Kick = V(-1.5, -3.2, -3.6),
	Keys = RIGHT_BODY,
	View = table.freeze(RIGHT_KEYS),
})
local HARVEST = table.freeze({
	Hit = HARVEST_HIT,
	Cut = Vector2.new(0.28, 0.6),
	Kick = V(-3, 6, 6),
	Keys = {
		-- Towering, the blade over the head; then down and behind, sunk on the legs.
		both(
			0.14,
			V(0.7, 1.15, -1.45),
			V(0.45, 1, 0.12),
			V(-0.95, 0, -0.35),
			0,
			{ Twist = 0.1, Chest = 0.14, Stride = 0.05 }
		),
		flat(
			0.28,
			V(0.95, 0.3, -1.6),
			V(0.98, 0.06, -0.08),
			1,
			0.7,
			{ Twist = -1.21, Chest = 0, Drop = 0.4, Stride = 0.3 }
		),
		flat(
			HARVEST_HIT,
			V(0.8, 0.1, -1.75),
			V(0.95, -0.16, -0.08),
			1,
			1.2,
			{ Twist = 0.52, Chest = -0.14, Drop = 0.5, Stride = 0.42 }
		),
		flat(
			0.52,
			V(0.75, 0.1, -1.7),
			V(0.95, -0.12, -0.08),
			1,
			1.2,
			{ Twist = 1.02, Chest = -0.16, Drop = 0.42, Stride = 0.4 }
		),
		flat(
			0.66,
			V(0.75, 0.3, -1.6),
			V(0.93, 0.2, -0.08),
			1,
			0.7,
			{ Twist = 0.88, Chest = -0.06, Drop = 0.2, Stride = 0.3 }
		),
		at(REST, 1.2),
	},
	View = HARVEST_VIEW,
})
-- Only first person changes over to it; the body goes on along the Harvest's own way home.
local AROUND = table.freeze({
	Hit = 0.01,
	Cut = Vector2.zero,
	Keys = {
		flat(
			0.1,
			V(0.75, 0.3, -1.6),
			V(0.93, 0.2, -0.08),
			1,
			0.7,
			{ Twist = 0.88, Chest = -0.06, Drop = 0.2, Stride = 0.3 }
		),
		at(REST, 0.62),
	},
	View = AROUND_VIEW,
})

-- ================================================================ What a blow does to its holder's view, and to a body

local FEEL = table.freeze({ Stop = 0.06, StopPace = 0.12, Shake = 0.8, Zoom = 1.6 })
local HARVEST_FEEL = table.freeze({ Stop = 0.09, StopPace = 0.12, Shake = 1.8, Zoom = 5 })

return table.freeze({
	Motion = motion,
	HitAfter = function(kind: string): number
		return if kind == "Harvest" then HARVEST_HIT else HIT
	end,
	KickOf = function(kind: string): Vector3
		return if kind == "Harvest" then HARVEST.Kick elseif kind == "Left" then LEFT.Kick else RIGHT.Kick
	end,
	FeelOf = function(kind: string)
		return if kind == "Harvest" then HARVEST_FEEL else FEEL
	end,
	Told = motion.Told,
	Pieces = function(state: any)
		return state.Pieces
	end,
	-- Swept off its feet the way the edge went, low, like stalks; the Harvest lifts them all.
	Corpse = function(kind: string, feet: Vector3, from: Vector3, way: Vector3, random: Random): Vector3
		local out = (feet - from) * Vector3.new(1, 0, 1)
		out = if out.Magnitude > 0.05 then out.Unit else way
		local along = Vector3.new(out.Z, 0, -out.X) * (if kind == "Right" then -1 else 1)
		if kind == "Harvest" then
			return along * random:NextNumber(12, 18)
				+ out * random:NextNumber(10, 16)
				+ V(0, random:NextNumber(24, 32), 0)
		end
		return along * random:NextNumber(18, 26) + out * random:NextNumber(3, 8) + V(0, random:NextNumber(10, 15), 0)
	end,
	-- Where the scythe comes back into first person from, half way round.
	Behind = table.freeze({
		Palm = BEHIND.Palm,
		Yaw = BEHIND.Yaw,
		Pitch = BEHIND.Pitch,
		Roll = BEHIND.Roll,
		Choke = BEHIND.Choke,
		Elbow = BEHIND.Elbow,
		ElbowLeft = BEHIND.ElbowLeft,
		Left = BEHIND.Left,
	}),
	Hands = 2,
	-- Studs between the two grips on the shaft (the model's, as its data has them).
	Apart = 1.989,
	Seconds = INTERVAL,
	Breath = 0.05,
	BreathRate = 0.35,
	HandRate = 48,
	HandDamping = 0.8,
	TwistRate = 44,
	TwistDamping = 0.8,
	TurnRate = 46,
	Home = { After = 0.12, View = 11, Body = 12 },
	Rest = REST,
	ViewRest = VIEW_REST,
	Order = { "Left", "Right" },
	Hold = HOLD,
	Swings = {
		Left = LEFT,
		Right = RIGHT,
		RightOver = table.freeze({ Hit = HIT, Cut = RIGHT.Cut, Keys = RIGHT_BODY, View = RIGHT_OVER }),
		Harvest = HARVEST,
		Around = AROUND,
	},
	Feel = FEEL,
	-- The Harvest has its own blow: no Bite under it (SpecialMeleeController).
	Unbitten = { Harvest = true },
	-- The takes of these are steps, every step several times over: this many steps.
	Steps = { Cell = 6 },
	Sounds = {
		{ Node = "Swing", At = 0.06, Kind = "Left" },
		{ Node = "Swing", At = 0.06, Kind = "Right" },
		{ Node = "Harvest", At = 0.1, Kind = "Harvest" },
		{ Node = "HarvestHit", At = HARVEST_HIT, Kind = "Harvest" },
	},
})
