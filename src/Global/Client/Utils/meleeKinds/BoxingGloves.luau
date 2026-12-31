-- The Boxing Gloves' hold and feel. A pair: the motion is its own (glovesMotion), each arm by itself, and places every piece.
local glovesMotion = require(script.Parent.Parent.glovesMotion)

local V = Vector3.new
local Tune = glovesMotion.Tune

local HOLD = table.freeze({
	Scale = 0.42,
	Grip = V(1.02, -0.93, -1.12),
	Right = V(1.2, -1.1, -0.1),
	Left = V(-1.2, -1.1, -0.1),
	LeftRoll = 0,
	RightRoll = 0,
	-- The arm's end is the hand: the cuff goes round it.
	Fist = 0,
	Arm = 1.2,
	Stand = 0,
})

-- The view thrown by each punch (degrees: pitch, yaw + left, roll + left), the right arm's; the left's is its mirror.
local KICKS = table.freeze({
	Straight = V(1.3, 1.5, 1.6),
	Hook = V(0.3, 3.2, 2.6),
	Under = V(2.9, 0.7, 0.9),
})

return table.freeze({
	Hands = 2,
	Hold = HOLD,
	Motion = glovesMotion,
	Pieces = glovesMotion.Pieces,
	HitAfter = function(_kind: string): number
		return Tune.HIT
	end,
	KickOf = function(kind: string): Vector3
		local isRight = string.sub(kind, 1, 5) == "Right"
		local kick = (KICKS :: any)[string.sub(kind, if isRight then 6 else 5)] or KICKS.Straight
		return if isRight then kick else V(kick.X, -kick.Y, -kick.Z)
	end,
	Feel = table.freeze({ Stop = 0.035, StopPace = 0.12, Shake = 0.7, Zoom = 1.6 }),
	-- Return's takes draw the coil in for 0.1 s before the knock on the cuff (0.255).
	Sounds = table.freeze({ { Node = "Punch", At = 0.03 }, { Node = "Return", At = 0.155 } }),
	IsWhole = true,
	-- Shot back over the heads of the rest like a ball out of a cannon, end over end (meleeFx's SHOT numbers are these).
	Corpse = function(_kind: string, feet: Vector3, from: Vector3, way: Vector3, random: Random): (Vector3, number)
		local out = (feet - from) * V(1, 0, 1)
		local back = if out.Magnitude > 0.1 then (way + out.Unit).Unit else way
		return back * random:NextNumber(80, 88) + V(0, random:NextNumber(31, 35), 0), 17
	end,
})
