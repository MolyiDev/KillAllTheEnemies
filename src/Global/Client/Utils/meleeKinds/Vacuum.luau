-- The Vacuum (meleeKinds): both hands on a machine that runs while the trigger is held. How it moves is vacuumMotion; here
-- is how it is held, where its fan and its bag are, and how hard its Blast feels.
local meleeMotion = require(script.Parent.Parent.meleeMotion)
local vacuumMotion = require(script.Parent.Parent.vacuumMotion)

local V = Vector3.new

-- First person, as the Laser Cannon is held: on the right, the nozzle just right of the crosshair, a fist round each grip
-- under the housing and both forearms running back out of the bottom of the view; the bag's skull to its holder.
local HOLD = table.freeze({
	Scale = 0.46,
	Grip = V(1.002, -1.216, -1.615),
	Right = V(2.6, -2.4, 8),
	Left = V(-4.2, -3, 5.5),
	LeftRoll = -0.2,
	Fist = 0.3,
	Arm = 1.15,
	Stand = 0,
})
local CARRY_VIEW = CFrame.new(HOLD.Grip) * CFrame.fromEulerAnglesYXZ(math.rad(9.5), math.rad(16), 0)
-- Third person: the right palm over the feet, the tool level down the aim, the left shoulder turned ahead under it.
local CARRY = CFrame.new(0.5, 2.64, -0.98) * CFrame.Angles(0, 0, math.rad(-9))
local REST = meleeMotion.Key(0, V(0, 0, 0), -Vector3.zAxis, Vector3.xAxis, {
	Twist = -1.03,
	Chest = 0.02,
	Stride = -0.22,
	Drop = 0.05,
})

-- The baked frame (ahead -x, up +y, right -z) in the held one, and its origin (on the fan's axis) from the right palm.
local AXES = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis, -Vector3.xAxis)
local ORIGIN = CFrame.new(V(0, 1, -0.82))
-- The bag's clamp on the body (GunRemakes/Vacuum/out/Vacuum/pieces.json), as a turn of the held axes.
local BAG = ORIGIN
	* AXES
	* CFrame.fromMatrix(
		V(-0.301, 0.448, 1.217),
		V(0.69918, 0.06992, -0.71152),
		V(-0.27518, 0.94486, -0.17756),
		V(0.65987, 0.31994, 0.67986)
	)
local FROM_AXES = AXES:Inverse()
-- First person's bag, of its size: full, it would cover the arm that holds the nozzle, and the
-- middle of the view.
local CLOSE_BAG = V(0.78, 0.78, 0.58)
-- A size is written in steps of this share: a bag at rest writes nothing.
local STEP = 1 / 90

local pieces = {
	Fan = { Frame = ORIGIN },
	Bag = { Frame = BAG * FROM_AXES, Stretch = Vector3.one },
}

return table.freeze({
	Hands = 2,
	Hold = HOLD,
	Motion = vacuumMotion,
	Rest = REST,
	Carry = CARRY,
	CarryView = CARRY_VIEW,
	-- How much of the tool's throws first person shows: it is right under the eye.
	ViewShare = 0.62,
	-- It has no one blow: the next shot is there before a Blast has landed, so its effects time the Blast, the view's answer
	-- to it and every sound (meleeFx/Vacuum).
	HitAfter = function(_kind: string): number
		return math.huge
	end,
	Sounds = {},
	-- How its loops come in (SpecialMeleeController): seconds after they are asked, over how long, their speed and volume at level 0 and 1.
	-- `Load` is the same machine working hard: silent on an empty bag, all of it on a full one.
	Loops = {
		Run = { After = 0.4, Over = 0.3, Slow = 0.95, Fast = 1.15, Least = 0.85 },
		Load = { After = 0.4, Over = 0.3, Slow = 0.95, Fast = 1.15, Least = 0 },
	},
	-- The least between two of one cue.
	Gaps = { Gulp = 0.07 },
	Feel = { Stop = 0, StopPace = 1, Shake = 0, Zoom = 0 },
	-- It hurts all it draws in four times a second: the bricks each blow knocks off a body are the crowd hidden, and it has
	-- chips of its own (vacuumFx).
	HitGap = 1.2,
	-- What it swallows goes in whole: its bricks come out with the Blast.
	IsQuietSwallow = true,
	-- What a Blast kills is blown away whole, tumbling; one in five comes apart on the spot.
	IsWhole = true,
	Breaks = function(_kind: string, share: number): boolean
		return share > vacuumMotion.Tune.BLAST_OVER and math.random() < 0.2
	end,
	-- Its fan's turn and its bag, as full as what it has swallowed. The tables are the spec's own scratch.
	Pieces = function(state: any, isClose: boolean): any
		pieces.Fan.Frame = ORIGIN * CFrame.Angles(0, 0, state.Fan)
		local bag = if isClose then state.Bag * CLOSE_BAG else state.Bag
		local stretch = V(math.round(bag.X / STEP), math.round(bag.Y / STEP), math.round(bag.Z / STEP)) * STEP
		if stretch ~= pieces.Bag.Stretch then pieces.Bag.Stretch = stretch end
		-- On its clamp it nods and swings, and hangs a little when there is nothing in it.
		local sag = 0.2 * (1 - math.clamp(bag.Z, 0, 1))
		pieces.Bag.Frame = BAG * CFrame.Angles(state.BagTurn.X * 0.5 + sag, state.BagTurn.Y * 0.5, 0) * FROM_AXES
		return pieces
	end,
	-- Only a Blast's are ever thrown (the pull's own go down the mouth): the way it blew, low and far.
	Corpse = function(_kind: string, feet: Vector3, from: Vector3, way: Vector3, random: Random): (Vector3, number)
		local out = (feet - from) * V(1, 0, 1)
		out = if out.Magnitude > 0.05 then out.Unit else way
		return (out + way * 0.6).Unit * random:NextNumber(48, 80) + V(0, random:NextNumber(14, 34), 0),
			random:NextNumber(9, 16)
	end,
	Told = function(state: any, _code: number, value: number)
		vacuumMotion.Told(state, value)
	end,
})
