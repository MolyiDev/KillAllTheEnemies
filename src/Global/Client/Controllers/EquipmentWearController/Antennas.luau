-- GOOBER's Head's two antennas (goober_head.py's AntennaL and AntennaR), each a whip on a spring at its socket: left behind
-- as the body sets off, thrown on by a stop and a turn, knocked down by a landing and shivering as they settle. Standing
-- they are all but still. The two are not one spring twice: each its own stiffness, so they never move as a pair.
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local springStep = require(script.Parent.Parent.Parent.Utils.springStep)

local Tune = table.freeze({
	-- Each one's spring (radians a second) and damping ratio: loose, so a knock rings a few times.
	SPRING = table.freeze({ AntennaL = 23, AntennaR = 26 }),
	DAMPING = 0.16,
	-- Radians a stud a second squared of the body's own push leans one, the speed eased this fast before its change is read.
	PUSH = 0.0034,
	SMOOTH = 14,
	-- Radians a second a radian a second of the body's turning leans them.
	TURN = 0.035,
	-- Coming down faster than LAND_SPEED and stopping is a landing: this many radians a second, a stud a second of the fall.
	LAND_SPEED = 10,
	LAND = 0.09,
	-- The gait's nod at full walk (radians, nods a second), and the drift standing.
	NOD = math.rad(2.2),
	NOD_HZ = 3.4,
	WALK_SPEED = 16,
	DRIFT = math.rad(0.8),
	DRIFT_HZ = 0.31,
	-- What is shown eases to this and never past it: further, a mast goes through its socket (goober_head.py's Whip).
	MOST = math.rad(24),
})

type TWhip = {
	Piece: equipmentPieces.TPiece,
	Pivot: CFrame,
	Unpivot: CFrame,
	Spring: number,
	Side: number,
	-- Leaning back and to its side (radians), and how fast.
	Lean: Vector2,
	Speed: Vector2,
}

export type TRig = { Whips: { TWhip }, Velocity: Vector3?, FallSpeed: number }

local Antennas = {}

function Antennas.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local whips = {}
	for _, piece in parts do
		local spring = Tune.SPRING[piece.Accessory.Name]
		local pivot = piece.Pivot
		if not spring or not pivot then continue end
		local spot = CFrame.new((piece.Attachment.CFrame:Inverse() * pivot.CFrame).Position)
		table.insert(whips, {
			Piece = piece,
			Pivot = spot,
			Unpivot = spot:Inverse(),
			Spring = spring,
			Side = math.sign(spot.X),
			Lean = Vector2.zero,
			Speed = Vector2.zero,
		})
	end
	if #whips == 0 then return nil end

	return { Whips = whips, Velocity = nil, FallSpeed = 0 }
end

-- `turned`: how far the body turned this frame (radians).
function Antennas.Step(rig: TRig, dt: number, now: number, root: BasePart, turned: number)
	local velocity = root.AssemblyLinearVelocity
	local last = rig.Velocity or velocity
	local eased = last:Lerp(velocity, 1 - math.exp(-Tune.SMOOTH * dt))
	rig.Velocity = eased
	local push = root.CFrame:VectorToObjectSpace((eased - last) / dt)
	local walk = math.min(Vector3.new(velocity.X, 0, velocity.Z).Magnitude / Tune.WALK_SPEED, 1)
	local fallen = rig.FallSpeed
	local falling = -velocity.Y
	rig.FallSpeed = falling
	local knock = if fallen > Tune.LAND_SPEED and falling < fallen * 0.3 then fallen * Tune.LAND else 0

	-- -Z is ahead: pushed ahead, a whip is left leaning back.
	local target = Vector2.new(
		-push.Z * Tune.PUSH + math.sin(now * Tune.NOD_HZ * math.pi * 2) * Tune.NOD * walk,
		-push.X * Tune.PUSH + turned / dt * Tune.TURN
	)
	for _, whip in rig.Whips do
		local drift = math.sin((now + whip.Side) * Tune.DRIFT_HZ * math.pi * 2) * Tune.DRIFT * (1 - walk)
		-- A landing splays the pair: each to its own side.
		whip.Speed += Vector2.new(knock, knock * 0.6 * whip.Side)
		whip.Lean, whip.Speed =
			springStep(whip.Lean, whip.Speed, target + Vector2.new(0, drift), whip.Spring, Tune.DAMPING, dt)
		local back = Tune.MOST * math.tanh(whip.Lean.X / Tune.MOST)
		local side = Tune.MOST * math.tanh(whip.Lean.Y / Tune.MOST)
		equipmentPieces.Move(whip.Piece, whip.Pivot * CFrame.Angles(back, 0, -side) * whip.Unpivot)
	end
end

return Antennas
