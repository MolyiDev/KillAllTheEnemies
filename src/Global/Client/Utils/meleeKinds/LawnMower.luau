-- The Lawn Mower's hold: both hands on its bar, its wheels on the floor ahead (mowerMotion has how it moves).
local mowerMotion = require(script.Parent.Parent.mowerMotion)
local V = Vector3.new

return table.freeze({
	-- It stands on the floor: the body under it does not take the walk's lean (BodyPoseController).
	IsLevel = true,
	Hands = 2,
	Motion = mowerMotion,
	Hold = table.freeze({
		Scale = mowerMotion.CLOSE,
		Grip = V(0.38, -0.5, -0.8),
		Right = V(0.5, -0.86, 0.1),
		Left = V(-0.5, -0.86, 0.1),
		LeftRoll = 0,
		RightRoll = 0,
		Fist = 0.3,
		Arm = 0.73,
		Stand = 0,
	}),
	HitAfter = function(_kind: string): number
		return 0
	end,
	KickOf = function(_kind: string): Vector3
		return Vector3.zero
	end,
	-- The effects time the view's jolts themselves, by what it eats (on.Answer).
	Feel = table.freeze({ Stop = 0, StopPace = 1, Shake = 0.06, Zoom = 0 }),
	-- No burst at the chest for what it chews: ten a second hid the crowd. The blade's own cut is at the shins (meleeFx).
	HitGap = math.huge,
	-- What goes down under the deck comes out of the chute as bricks: it does not burst where it stood.
	IsQuietSwallow = true,
	Sounds = {},
	-- How its loops come in (SpecialMeleeController): seconds after they are asked, over how long, their speed and volume at level 0 and 1.
	Loops = { Run = { After = 0.45, Over = 0.3, Slow = 0.92, Fast = 1.12, Least = 0.8 } },
	-- The films' cameras: from behind the right shoulder, where the jet goes.
	Shots = table.freeze({
		third = { Eye = { 9, 11, 5.6 }, Target = { 3, 0.4, -7.6 }, Fov = 60 },
	}),
	Pieces = mowerMotion.Pieces,
	-- Under the deck a body goes DOWN, drawn in face first (swallows takes it from there); one the jet broke is thrown on with it.
	Corpse = function(_kind: string, feet: Vector3, from: Vector3, way: Vector3, random: Random): (Vector3, number?)
		local flat = (feet - from) * V(1, 0, 1)
		local ahead = flat:Dot(way)
		local right = V(-way.Z, 0, way.X)
		local across = flat:Dot(right)
		if across > 3.4 or ahead < 0 or ahead > 8.4 then
			return (right * 0.47 + way * 0.88) * random:NextNumber(24, 34) + V(0, random:NextNumber(10, 16), 0),
				random:NextNumber(7, 11)
		end
		return -way * random:NextNumber(7, 10) + V(0, 1, 0)
	end,
})
