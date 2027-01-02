-- The Twin Pistols: quick hands. Left, right, left: each kicks high out of the way of the other's shot, its slide open for a blink,
-- and after a long string both are whirled about the finger.
local pairMotion = require(script.Parent.Parent.pairMotion)
local V = Vector3.new

return table.freeze({
	Motion = pairMotion,
	-- The middle of the grip in the gun's baked frame, and the trigger finger off the palm.
	Grip = V(1.89, 0.63, 0),
	Finger = V(0, 0.2, -0.56),
	-- After a long string: turns, seconds, and the left hand's delay.
	WhirlTurns = 2,
	WhirlSeconds = 0.56,
	WhirlLate = 0.03,
	Hold = table.freeze({
		Scale = 0.6,
		Grip = V(0, -0.72, -1.65),
		Hand = V(0.9584, -0.851, -1.6602),
		-- Pitch up, yaw out (minus: in), roll: its top out.
		Turn = V(3.4, -3, -12),
		-- The user's arms (2026-12-31); the right click is the same hand drawn in, rolled as it is.
		FocusHand = V(0.658, -0.711, -1.6),
		FocusTurn = V(2.4, -2, -12),
		-- The fist under the gun: off the palm (out, up, back).
		FistAt = V(0.0091, -0.0388, -0.0813),
		Elbow = V(0.75, -1.15, 8),
		Fist = 0.3,
		Arm = 0.82,
		Stand = 0,
		LeftRoll = 0,
		RightRoll = 0.2094,
		-- Going round the finger it never leaves the hand: the fist comes up beside the trigger guard, flush with the gun, and stays
		-- on it (out, up, back); the circle both are driven with.
		WhirlGun = V(-0.04, -0.02, 0.05),
		WhirlHand = V(0.19, 0.06, -0.2),
		WhirlCircle = 0.03,
	}),
	Body = table.freeze({
		-- As the user holds it in first person (seat.py): the fist this far along it and under it, gun and arm rolled as one, the arms straight ahead.
		At = 1.155,
		Off = V(-0.044, 0.21, 0),
		Turn = V(2, 0, -12),
		ArmIn = 0,
		ArmUp = -1,
		ArmRoll = 12,
		WhirlGun = V(0.56, -0.06, 0.4),
		WhirlArm = V(0, 5, 0),
		WhirlCircle = 0.07,
		Tuck = 0.05,
		Climb = 0.42,
		Rise = 0.5,
		Push = 1.7,
		Chest = 1.15,
		Lean = -4,
		LeanBack = 0.5,
		Lunge = 0.12,
		Back = 0.012,
		Drop = 0.1,
		Stride = 0.24,
	}),
	Feel = table.freeze({
		-- Studs (out, up, back) and degrees (up, out, its top out) a shot throws the hand.
		Push = V(0.02, 0.05, 0.17),
		Turn = V(21, 3, 11),
		PushRate = 24,
		PushDamping = 0.58,
		TurnRate = 18.5,
		TurnDamping = 0.5,
		Other = V(0, -0.012, -0.035),
		OtherTurn = -1.6,
		-- The chest: turned to the shot's side, thrown back, sunk (degrees and small measures).
		Chest = V(9, 3.5, 1),
		ChestRate = 13,
		ChestDamping = 0.62,
		StrainShot = 0.09,
		Tremble = 0,
		-- The slide home: the gun is knocked ahead and its tip down.
		Knock = 0.7,
		KnockTurn = 45,
	}),
	Raise = table.freeze({
		Move = V(0.22, -0.95, 0.25),
		Turn = V(-58, 10, 24),
		Late = 0.08,
		Rate = 17,
		Damping = 0.72,
		Whirl = 1,
		WhirlSeconds = 0.34,
	}),
	FlourishSound = "Spin",
	Flourish = "Whirl",
	FlourishAfter = 7,
	Pieces = table.freeze({
		Body = { Kind = "Still" },
		Slide = { Kind = "Slide", Way = V(0.35, 0, 0) },
		Hammer = { Kind = "Turn", Is = "Hammer", Pivot = V(2.12, 1.175, 0), Degrees = -60 },
		Trigger = { Kind = "Turn", Is = "Trigger", Pivot = V(1.375, 0.99, 0), Degrees = 16 },
	}),
})
