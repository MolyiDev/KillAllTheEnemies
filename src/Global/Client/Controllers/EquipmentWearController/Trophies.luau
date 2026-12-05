-- The Trophy Belt's moving parts (make_trophy.py's groups): each skull hangs from its hook as a pendulum the body's
-- own motion swings (left behind as it sets off and stops, thrown out as it turns, bounced by its stride), and the
-- bull's nose ring swings under the buckle the same way. Only as many skulls as are on the belt are shown, hung in
-- their order (make_trophy.py's: a hip at a time); one put on pops onto its hook, squashed and swinging, and one
-- broken is gone at once, the rest jolted. Every swing stays inside make_trophy.py's SWING, eased into near it.
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)

local RAD = math.pi / 180

local Tune = table.freeze({
	-- make_trophy.py SWING (degrees): what check_swing held every skull and the ring to, every way.
	SKULL_MOST = 10 * RAD,
	RING_MOST = 20 * RAD,
	-- A pendulum's spring (radians a second) and damping ratio: loose, so a skull swings on after the body stops.
	SPRING = 9,
	DAMPING = 0.18,
	RING_SPRING = 12,
	-- The body's acceleration (studs a second squared, in its own space) swings a skull this far a stud a second
	-- squared, and its turning (radians a second) throws the skulls out this far a radian a second.
	PUSH = 0.0045,
	-- The body's speed is eased this fast (a share a second) before its change is read.
	SMOOTH = 14,
	THROW = 0.06,
	-- Walking, each skull is bounced by the stride (radians, at the steps' rate a stud a second walked).
	STRIDE = 2.5 * RAD,
	STRIDE_HZ_PER_SPEED = 1 / 7,
	WALK_SPEED = 16,
	-- A skull put on: kicked out this hard (radians a second), and popped onto its hook over POP_SECONDS (squashed
	-- tall to wide, POP of its size at the start, wobbling at POP_HZ). A skull broken kicks its neighbours.
	HANG_KICK = 4,
	POP = 0.3,
	POP_SECONDS = 0.45,
	POP_HZ = 3.2,
	BREAK_KICK = 3,
	-- Longer than this between two frames is taken as this.
	MAX_DT = 1 / 20,
})

type TSwing = {
	Piece: equipmentPieces.TPiece,
	Pivot: CFrame,
	Unpivot: CFrame,
	About: Vector3,
	-- Which side of the body it hangs on (+1 right, -1 left), and its beat in the stride.
	Side: number,
	Phase: number,
	Pitch: number,
	PitchVelocity: number,
	Roll: number,
	RollVelocity: number,
	-- When it was popped on (nil: settled).
	PoppedAt: number?,
}

export type TRig = {
	-- The skulls in the order they are hung, and the ring.
	Skulls: { TSwing },
	Ring: TSwing?,
	-- How many are shown (-1: every one, the belt out of play).
	Shown: number,
	Velocity: Vector3?,
	Heading: number?,
	Stride: number,
}

local Trophies = {}

local SKULL = "Skull"
local RING = "NoseRing"

local function swingOf(piece: equipmentPieces.TPiece, pivot: Attachment): TSwing
	local at = piece.Attachment.CFrame:Inverse() * pivot.CFrame
	local spot = CFrame.new(at.Position)
	return {
		Piece = piece,
		Pivot = spot,
		Unpivot = spot:Inverse(),
		About = pivot.Position,
		Side = if at.Position.X >= 0 then 1 else -1,
		Phase = math.random() * math.pi * 2,
		Pitch = 0,
		PitchVelocity = 0,
		Roll = 0,
		RollVelocity = 0,
		PoppedAt = nil,
	}
end

-- The Trophy Belt's parts among `parts` (one piece's), or nil when they are not it.
function Trophies.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local skulls: { [number]: TSwing } = {}
	local ring = nil
	for _, piece in parts do
		local pivot = piece.Pivot
		if not pivot then continue end
		local name = piece.Accessory.Name
		if name == RING then
			ring = swingOf(piece, pivot)
			continue
		end
		local index = if string.sub(name, 1, #SKULL) == SKULL then tonumber(string.sub(name, #SKULL + 1)) else nil
		if index then skulls[index] = swingOf(piece, pivot) end
	end
	if not ring and not skulls[1] then return nil end

	local order = {}
	for index = 1, #skulls do
		table.insert(order, skulls[index])
	end
	return { Skulls = order, Ring = ring, Shown = -1, Velocity = nil, Heading = nil, Stride = 0 }
end

local function show(swing: TSwing, isShown: boolean)
	local transparency = if isShown then 0 else 1
	if swing.Piece.Handle.Transparency ~= transparency then swing.Piece.Handle.Transparency = transparency end
end

-- `count` skulls shown on the belt (-1: every one), the rest hidden at once.
function Trophies.Show(rig: TRig, count: number)
	rig.Shown = count
	for index, swing in rig.Skulls do
		show(swing, count < 0 or index <= count)
	end
end

-- The `index`th skull's hook, as it hangs at rest in the world: where a skull flying to it lands. Nil off the body.
function Trophies.Hook(rig: TRig, index: number): CFrame?
	local swing = rig.Skulls[index]
	local spot = if swing then swing.Piece.BodyAttachment else nil
	if not swing or not spot then return nil end
	return spot.WorldCFrame * swing.Piece.Attachment.CFrame:Inverse()
end

-- The `index`th skull's handle (what a flying copy is cloned from).
function Trophies.Skull(rig: TRig, index: number): BasePart?
	local swing = rig.Skulls[index]
	return if swing then swing.Piece.Handle else nil
end

-- The `index`th skull lands on its hook: shown, popped and swinging.
function Trophies.Hang(rig: TRig, index: number, now: number)
	local swing = rig.Skulls[index]
	if not swing then return end
	show(swing, true)
	rig.Shown = math.max(rig.Shown, index)
	swing.PoppedAt = now
	swing.PitchVelocity += Tune.HANG_KICK * (if math.random() < 0.5 then 1 else -1)
	swing.RollVelocity -= Tune.HANG_KICK * swing.Side
end

-- The `index`th skull breaks off: gone, and those left jolted.
function Trophies.Break(rig: TRig, index: number)
	local swing = rig.Skulls[index]
	if swing then show(swing, false) end
	rig.Shown = math.min(rig.Shown, index - 1)
	for _, other in rig.Skulls do
		other.PitchVelocity += Tune.BREAK_KICK * (math.random() * 2 - 1)
		other.RollVelocity += Tune.BREAK_KICK * other.Side
	end
end

local function soft(angle: number, most: number): number
	return most * math.tanh(angle / most)
end

local function spring(value: number, velocity: number, target: number, omega: number, damping: number, dt: number)
	velocity += (omega * omega * (target - value) - 2 * damping * omega * velocity) * dt
	return value + velocity * dt, velocity
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- The size a popped skull is drawn at `age` seconds after it landed: tall and thin to wide and short, settling.
local function popScale(age: number): Vector3
	local u = age / Tune.POP_SECONDS
	if u >= 1 then return Vector3.one end
	local wobble = Tune.POP * (1 - u) * (1 - u) * math.cos(u * Tune.POP_HZ * 2 * math.pi)
	return Vector3.new(1 - wobble * 0.6, 1 + wobble, 1 - wobble * 0.6)
end

-- `push` the body's acceleration in its own space, `turned` its turning, `bounce` the stride's on this one.
local function stepSwing(
	swing: TSwing,
	dt: number,
	now: number,
	push: Vector3,
	turned: number,
	bounce: number,
	most: number
)
	local pitchTarget = push.Z * Tune.PUSH + bounce
	local rollTarget = -push.X * Tune.PUSH + turned * Tune.THROW * swing.Side
	local omega = if most == Tune.RING_MOST then Tune.RING_SPRING else Tune.SPRING
	swing.Pitch, swing.PitchVelocity = spring(swing.Pitch, swing.PitchVelocity, pitchTarget, omega, Tune.DAMPING, dt)
	swing.Roll, swing.RollVelocity = spring(swing.Roll, swing.RollVelocity, rollTarget, omega, Tune.DAMPING, dt)
	local turn = swing.Pivot
		* CFrame.fromEulerAnglesXYZ(soft(swing.Pitch, most), 0, soft(swing.Roll, most))
		* swing.Unpivot
	local popped = swing.PoppedAt
	if not popped then
		equipmentPieces.Move(swing.Piece, turn)
		return
	end
	local age = now - popped
	if age >= Tune.POP_SECONDS then swing.PoppedAt = nil end
	equipmentPieces.MoveScaled(swing.Piece, turn, swing.About, popScale(age))
end

-- One frame of `rig` on a body whose root is `root`.
function Trophies.Step(rig: TRig, dt: number, now: number, root: BasePart)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 then return end
	local frame = root.CFrame
	-- The body's speed eased first: a frame's own difference of it is mostly the physics' jitter.
	local was = rig.Velocity or root.AssemblyLinearVelocity
	local velocity = was + (root.AssemblyLinearVelocity - was) * (1 - math.exp(-Tune.SMOOTH * dt))
	rig.Velocity = velocity
	-- The body's acceleration in its own space: a skull swings against it.
	local push = frame:VectorToObjectSpace((velocity - was) / dt)
	local look = frame.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	local turned = if rig.Heading then wrap(heading - rig.Heading) / dt else 0
	rig.Heading = heading
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	rig.Stride += speed * Tune.STRIDE_HZ_PER_SPEED * 2 * math.pi * dt
	local walk = math.min(speed / Tune.WALK_SPEED, 1)

	for index, swing in rig.Skulls do
		if rig.Shown >= 0 and index > rig.Shown then continue end
		-- The stride bounces each skull on its own beat.
		local bounce = Tune.STRIDE * walk * math.sin(rig.Stride + swing.Phase)
		stepSwing(swing, dt, now, push, turned, bounce, Tune.SKULL_MOST)
	end
	local ring = rig.Ring
	if ring then stepSwing(ring, dt, now, push, 0, 0, Tune.RING_MOST) end
end

return Trophies
