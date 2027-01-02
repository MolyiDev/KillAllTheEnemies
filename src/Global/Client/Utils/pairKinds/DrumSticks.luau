-- The Drum Sticks: a drummer's hands. Right, left, right: one falls as the other rises, six beats, and on the seventh both come
-- down from over the head; a ring lights on the sticks for every beat of the bar.
local drumMotion = require(script.Parent.Parent.drumMotion)
local V = Vector3.new

return table.freeze({
	Motion = drumMotion,
	-- Its FireInterval: the next stroke is on its way before its shot.
	Interval = 0.36,
	-- After this beat of the bar the next one waits one Interval more: the breath the whole kit rings in.
	RestAfter = 7,
	-- Where the fist closes on the stick, in its baked frame (the tip at x 0, the butt at 4.2).
	Grip = V(3.5, 0.45, 0),
	-- How far down the stick it goes round the fingers in a twirl (studs, full size).
	TwirlSlide = 1.8,
	RingCount = 4,
	-- Lift: 0 on the skin, 1 over the shoulder. Cock: the wrist's, the same way.
	Rest = table.freeze({ Lift = 0.24, Cock = 0.6 }),
	Slam = table.freeze({ Lift = -0.22, Cock = -0.1 }),
	Hold = table.freeze({
		Scale = 0.5,
		Grip = V(0, -0.72, -1.65),
		-- Held as a drummer's: the stick stands up out of the fist, which is closed across its grip, the butt under it.
		-- Beats 1 to 6 are the wrist's: the fist stays low (by the lift: out, up, back), the forearm near level.
		Fists = table.freeze({
			{ -0.22, V(0.46, -0.96, -2.0) },
			{ 0, V(0.74, -1.0, -1.92) },
			{ 0.24, V(0.96, -0.86, -1.7) },
			{ 1, V(1.04, -0.8, -1.86) },
			{ 1.36, V(1.04, -0.8, -1.86) },
		}),
		Forearm = table.freeze({ { -0.22, -8 }, { 0, -4 }, { 0.24, 4 }, { 1, 12 }, { 1.36, 12 } }),
		-- By the cock: the stick's pitch in the view, and how far it points in.
		Pitch = table.freeze({
			{ -0.1, -12 },
			{ 0, -7 },
			{ 0.3, 28 },
			{ 0.6, 60 },
			{ 1, 82 },
			{ 1.16, 88 },
			{ 1.52, 94 },
		}),
		Yaw = table.freeze({ { -0.1, 8 }, { 0, 10 }, { 0.3, 12 }, { 0.6, 12 }, { 1, 10 }, { 1.52, 8 } }),
		-- The seventh: both from over the head, out of the view's top.
		OverFists = table.freeze({
			{ -0.22, V(0.46, -0.96, -2.0) },
			{ 0, V(0.56, -0.94, -2.05) },
			{ 0.24, V(0.7, -0.8, -1.66) },
			{ 1, V(0.96, -0.1, -1.5) },
			{ 1.36, V(0.92, 0.14, -1.55) },
		}),
		OverForearm = table.freeze({ { -0.22, -8 }, { 0, -5 }, { 0.24, 0 }, { 1, 46 }, { 1.36, 54 } }),
		OverPitch = table.freeze({ { -0.1, -11 }, { 0, -8 }, { 0.18, 13 }, { 1, 90 }, { 1.52, 136 } }),
		OverYaw = table.freeze({ { -0.1, 7 }, { 0, 9 }, { 0.18, 9.5 }, { 1, 2 }, { 1.52, 4 } }),
		-- Going round the fingers the stick stands more across the view and the fist goes out of its middle.
		TwirlMove = V(0.3, -0.2, -0.25),
		-- The fist on the stick (out, up, back), and what is added as the stick comes in line with the arm.
		FistAt = V(0.0031, -0.0354, -0.1134),
		-- Where the arm comes from, off the fist and turned with the forearm.
		Elbow = V(0.02, -0.1, 8),
		Under = 0.02,
		Behind = 0.24,
		-- The right click: both hands drawn in.
		FocusMove = V(-0.16, 0.03, 0),
		-- The raise's start, and the click: the hands in, the sticks up and across each other.
		LowMove = V(0.2, -1.15, 0.2),
		CrossMove = V(-0.3, 0.05, -0.1),
		CrossTurn = V(-6, 26),
		Fist = 0.3,
		Arm = 0.82,
		Stand = 0,
		LeftRoll = 0,
		RightRoll = 0.2094,
	}),
	-- The drum of each beat, unseen until it is met. In the view (its own space, true left and right): where the tip meets the skin, the
	-- stick's pitch there and how far it points in, the forearm's pitch. Tilt, Turn, Size: how the drum lies (to the player, about the up)
	-- and how big it is. Body: the arm's pitch, how far out it goes, the stick's pitch off it and in, and the drum's size there.
	-- A mirror: what the right hand strikes and what the left does next stand alike, as far out, as low and as big, and each hand stays on
	-- its own side (Tip: minus is left). Right, left, low, near, high, then both on the skull.
	Kit = table.freeze({
		{
			Drum = "FloorTom",
			Tip = V(2.38, -1.4, -3.55),
			Pitch = -11,
			Yaw = -11,
			Forearm = -6,
			Tilt = 20,
			Turn = -12,
			Size = 0.3,
			Body = { V(-23, 37, 0), V(7, 0, 0), 0.49 },
		},
		{
			Drum = "Snare",
			Tip = V(-2.38, -1.4, -3.55),
			Pitch = -11,
			Yaw = -11,
			Forearm = -6,
			Tilt = 20,
			Turn = 12,
			Size = 0.36,
			Body = { V(-23, 37, 0), V(7, 0, 0), 0.588 },
		},
		{
			Drum = "MidTom",
			Tip = V(0.84, -0.38, -4.6),
			Pitch = 4,
			Yaw = 4,
			Forearm = 4,
			Tilt = 30,
			Turn = -6,
			Size = 0.28,
			Body = { V(2.5, 6.5, 0), V(5, 2, 0), 0.48 },
		},
		{
			Drum = "MidTom",
			Tip = V(-0.84, -0.38, -4.6),
			Pitch = 4,
			Yaw = 4,
			Forearm = 4,
			Tilt = 30,
			Turn = 6,
			Size = 0.28,
			Body = { V(2.5, 6.5, 0), V(5, 2, 0), 0.48 },
		},
		{
			Drum = "Crash",
			Tip = V(1.75, -0.42, -3.8),
			Pitch = 11,
			Yaw = -9,
			Forearm = 5,
			Tilt = 22,
			Turn = -20,
			Size = 0.36,
			Body = { V(6, 21, 0), V(8, 0, 0), 0.7 },
		},
		{
			Drum = "Crash",
			Tip = V(-1.75, -0.42, -3.8),
			Pitch = 11,
			Yaw = -9,
			Forearm = 5,
			Tilt = 22,
			Turn = 20,
			Size = 0.36,
			Body = { V(6, 21, 0), V(8, 0, 0), 0.7 },
		},
		{
			Drum = "Bass",
			Tip = V(0.3, -1.63, -3.7),
			Pitch = -14,
			Yaw = 14,
			Forearm = -13,
			Tilt = -50,
			Turn = 0,
			Size = 0.29,
			Body = { V(-10, -12, 0), V(-6, 7, 0), 0.6 },
		},
	}),
	Body = table.freeze({
		-- As the user holds it in first person (seat.py): the fist this far along it and under it, gun and arm rolled as one, the arms straight ahead.
		At = 1.15,
		Off = V(-0.05, 0.24, 0),
		ArmRoll = 12,
		-- In line with the arm the stick leaves the fist's front.
		Behind = 0.3,
		-- How much of a look up or down the arms take.
		Look = 0.9,
		-- By the lift: the straight arm's pitch and how far out it goes; by the cock: the stick's pitch off the arm, and in.
		Arm = table.freeze({ { -0.22, -40 }, { 0, -20 }, { 0.24, 0 }, { 1, 112 }, { 1.36, 146 } }),
		Out = table.freeze({ { -0.22, -12 }, { 0, -8 }, { 0.24, -3 }, { 1, 6 }, { 1.36, -2 } }),
		Pitch = table.freeze({ { -0.1, 2 }, { 0, 8 }, { 0.3, 38 }, { 0.6, 60 }, { 1, 62 }, { 1.36, 62 } }),
		Yaw = table.freeze({ { -0.1, 4 }, { 0, 6 }, { 0.6, 8 }, { 1, 0 }, { 1.36, 0 } }),
		CrossIn = 14,
		CrossTurn = 12,
		Twist = 1,
		Bow = 1,
		Lean = 3,
		Drop = 0.1,
		Knee = 1,
		Feet = V(0.62, 0, -0.16),
		Split = 9,
		Splay = 4,
	}),
	Feel = table.freeze({
		-- Degrees the chest turns with one arm up and the other down, and leans back with both up.
		Twist = 20,
		TwistHit = 60,
		Back = 9,
		-- A hit's speeds: the knees give, the chest bows.
		Knee = 4.5,
		Bow = 90,
		SlamKnee = 14,
		SlamBow = 420,
		Jump = 1.2,
	}),
	BodyBlaze = 1.6,
	RingBlaze = 4,
	Pieces = table.freeze({
		Body = { Glow = 1.3 },
		Ring1 = { Ring = 1, Glow = 2 },
		Ring2 = { Ring = 2, Glow = 2 },
		Ring3 = { Ring = 3, Glow = 2 },
		Ring4 = { Ring = 4, Glow = 2 },
	}),
})
