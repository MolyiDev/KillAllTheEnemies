-- The Jackhammer as it is held and felt: both fists on the bar across its top, the tool going away from its holder to the
-- floor. How it moves: Client/Utils/jackhammerMotion. A pound's answer in the view is tiny, there are six or seven a
-- second; the break through's, every eighth, is the weapon's blow.
local motion = require(script.Parent.Parent.jackhammerMotion)
local V = Vector3.new

local HOLD = table.freeze({
	Scale = 0.5,
	-- The bar's middle at rest (view space), which its depth sizes the arms by.
	Grip = V(0, -0.98, -1.6),
	Right = V(0.85, -1.3, -0.25),
	Left = V(-0.85, -1.3, -0.25),
	LeftRoll = 0,
	Fist = 0.3,
	Arm = 0.68,
	Stand = 0,
})

local KICKS = table.freeze({ Pound = V(0.11, 0, 0), Break = V(3, 0, 1) })
local FEELS = table.freeze({
	Pound = table.freeze({ Stop = 0, StopPace = 1, Shake = 0.1, Zoom = 0 }),
	Break = table.freeze({ Stop = 0, StopPace = 1, Shake = 1.1, Zoom = 2.2 }),
})

return table.freeze({
	-- It stands on the floor: the body under it does not take the walk's lean (BodyPoseController).
	IsLevel = true,
	Hands = 2,
	Hold = HOLD,
	Motion = motion,
	-- First person: the bar's middle and how far under level the tool points (degrees), leant on, running, and what
	-- walking with it hoisted adds.
	View = table.freeze({
		Rest = table.freeze({ Bar = V(0, -1.04, -1.6), Pitch = 5 }),
		Run = table.freeze({ Bar = V(0, -0.98, -1.6), Pitch = 1 }),
		Hoist = table.freeze({ Bar = V(0, 0.03, 0.05), Pitch = 2 }),
	}),
	HitAfter = function(_kind: string): number
		return 0
	end,
	KickOf = function(kind: string): Vector3
		return KICKS[kind]
	end,
	Feel = FEELS.Pound,
	FeelOf = function(kind: string): any
		return FEELS[kind]
	end,
	-- A body's own bricks burst at most this often (seconds): pounded six times a second a crowd was all bursts and no crowd.
	HitGap = 0.45,
	-- It lands on the floor, body or none.
	IsFloor = true,
	Pieces = motion.Pieces,
	-- What a body it kills is thrown at: up off the floor that broke under it, a little away from its holder.
	Corpse = function(kind: string, feet: Vector3, from: Vector3, way: Vector3, random: Random): Vector3
		local out = Vector3.new(feet.X - from.X, 0, feet.Z - from.Z)
		out = if out.Magnitude > 0.05 then out.Unit else way
		if kind == "Break" then return out * random:NextNumber(9, 16) + V(0, random:NextNumber(38, 48), 0) end
		return out * random:NextNumber(6, 11) + V(0, random:NextNumber(20, 27), 0)
	end,
	-- `Run` is a loop and `Stop` its end, both the effects' to start (meleeFx): only the break through is timed here.
	Sounds = { { Node = "Break", At = 0, Kind = "Break" } },
	-- Its loop is 64 pounds 0.15 s apart: louder with the patch, never faster (SpecialMeleeController).
	Loops = { Run = { After = 0, Over = 0.03, Slow = 1, Fast = 1, Least = 0.8, Beat = 0.15 } },
	-- The least between two of one cue: a trigger that stutters as the near ones die stops it once.
	Gaps = { Stop = 1.5 },
})
