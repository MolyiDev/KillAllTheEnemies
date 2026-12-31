-- Solid painted shapes as effects: spikes driven up out of the floor, shards and pieces flung, trails, fire on a body.
-- Each is a little model in its own pixel paint (a Part under a SpecialMesh, standing on its origin with +Y the way it
-- grows) on a pooled GlobalClient/Utils/motorParts joint. A shape is moved by its joint and grown by its mesh's Scale,
-- never by a Size or a Transparency (performance/07). An owner makes its own pool, which is its cap, and steps it once
-- a frame.
local motorParts = require(script.Parent.motorParts)

local paintedShapes = {}

local Tune = table.freeze({
	-- How bright the paint is drawn at rest, and the frame it is born: it cools over FLASH_SECONDS in FLASH_STEPS.
	LIGHT = 1.7,
	FLASH = 2.8,
	FLASH_SECONDS = 0.14,
	FLASH_STEPS = 5,
	-- Up past its size and back (a back-out ease), thin as it shoots up and fat as it settles; then drawn back down.
	RISE = 0.13,
	OVERSHOOT = 2.4,
	SINK = 0.26,
	-- A flung piece falls at this, and shrinks to nothing over the last FADE of its life.
	GRAVITY = 80,
	FADE = 0.4,
	STEP_MAX = 1 / 20,
})

export type TStand = {
	Delay: number?,
	Hold: number,
	Rise: number?,
	Sink: number?,
	Overshoot: number?,
	-- A plain Part's colour (a slab: it is moved, not grown) and how far it comes up from, in the world.
	Color: Color3?,
	Drop: Vector3?,
	-- How bright its paint is drawn at rest and the frame it is born (LIGHT and FLASH): bone is no light.
	Light: number?,
	Flash: number?,
	-- Its paint in what light there is, a channel each (a light of its own is as bright in a dark cave).
	Tint: Vector3?,
}

type TShape = {
	-- nil until it rises: a wave of them asked for at once is taken as it goes, not in one frame.
	Mover: motorParts.TMover?,
	Template: BasePart,
	Color: Color3?,
	Foot: CFrame,
	Scale: Vector3,
	StartsAt: number,
	EndsAt: number,
	Rise: number,
	Sink: number,
	Overshoot: number,
	IsSettled: boolean,
	Heat: number,
	Drop: Vector3,
	Light: number,
	Flash: number,
	Tint: Vector3,
}

type TFlung = {
	Mover: motorParts.TMover,
	At: Vector3,
	Velocity: Vector3,
	Turn: CFrame,
	Axis: Vector3,
	Spin: number,
	Scale: number,
	Age: number,
	Life: number,
}

export type TPool = {
	Parts: motorParts.TPool,
	Shapes: { TShape },
	Flung: { TFlung },
	LastStep: number,
	Clock: number,
}

local random = Random.new()

function paintedShapes.NewPool(name: string, limit: number): TPool
	return { Parts = motorParts.NewPool(name, limit), Shapes = {}, Flung = {}, LastStep = os.clock(), Clock = 0 }
end

-- 0 to 1 past 1 and back: `overshoot` is how hard.
local function backOut(share: number, overshoot: number): number
	local t = share - 1
	return 1 + (overshoot + 1) * t * t * t + overshoot * t * t
end

-- A frame at `at` with +Y along `up`, turned `spin` radians round it.
function paintedShapes.Along(at: Vector3, up: Vector3, spin: number?): CFrame
	local y = up.Unit
	local side = if math.abs(y.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis
	local x = y:Cross(side).Unit
	local frame = CFrame.fromMatrix(at, x, y, x:Cross(y))
	return if spin then frame * CFrame.Angles(0, spin, 0) else frame
end

local function paint(mover: motorParts.TMover, light: number, tint: Vector3?)
	local mesh = mover.Mesh
	if mesh then mesh.VertexColor = (tint or Vector3.one) * light end
end

-- `template` stood at `foot` (its origin there, growing along +Y), `scale` times its own size. Nothing with the pool
-- out.
function paintedShapes.Stand(pool: TPool, template: Instance?, foot: CFrame, scale: Vector3, how: TStand)
	if not template or not template:IsA("BasePart") then return end
	local startsAt = pool.Clock + (how.Delay or 0)
	local rise = how.Rise or Tune.RISE
	table.insert(pool.Shapes, {
		Mover = nil,
		Template = template,
		Color = how.Color,
		Foot = foot,
		Scale = scale,
		StartsAt = startsAt,
		EndsAt = startsAt + rise + how.Hold,
		Rise = rise,
		Sink = how.Sink or Tune.SINK,
		Overshoot = how.Overshoot or Tune.OVERSHOOT,
		IsSettled = false,
		Heat = 0,
		Drop = how.Drop or foot.UpVector * scale.Y,
		Light = how.Light or Tune.LIGHT,
		Flash = how.Flash or Tune.FLASH,
		Tint = how.Tint or Vector3.one,
	})
end

-- `template` flung from `at` at `velocity`, `scale` times its size, gone in `life` seconds. With no `spin` (radians a
-- second) it flies point first; `turn` is how it starts.
function paintedShapes.Fling(
	pool: TPool,
	template: Instance?,
	at: Vector3,
	velocity: Vector3,
	scale: number,
	life: number,
	spin: number?,
	turn: CFrame?
)
	if not template or not template:IsA("BasePart") then return end
	local mover = motorParts.Take(pool.Parts, template)
	if not mover then return end
	paint(mover, Tune.LIGHT * 1.25)
	table.insert(pool.Flung, {
		Mover = mover,
		At = at,
		Velocity = velocity,
		Turn = if turn then turn.Rotation else CFrame.fromAxisAngle(random:NextUnitVector(), random:NextNumber(0, 6)),
		Axis = random:NextUnitVector(),
		Spin = spin or 0,
		Scale = scale,
		Age = 0,
		Life = life,
	})
end

-- ================================================================ What an owner moves itself (a trail, the axe)

-- What it was last drawn at: each is written only when it changes.
export type TRider = { Mover: motorParts.TMover, Light: number, Scale: Vector3, IsShown: boolean }

function paintedShapes.Take(pool: TPool, template: Instance?): TRider?
	if not template or not template:IsA("BasePart") then return nil end
	local mover = motorParts.Take(pool.Parts, template)
	if not mover then return nil end
	paint(mover, Tune.LIGHT)
	return { Mover = mover, Light = Tune.LIGHT, Scale = Vector3.zero, IsShown = false }
end

-- `rider` drawn at `frame`, `scale` times its size; with `light`, that many times its paint's own brightness.
function paintedShapes.Place(rider: TRider, frame: CFrame, scale: Vector3, light: number?)
	local mesh = rider.Mover.Mesh
	rider.Mover.Joint.Transform = frame
	rider.IsShown = true
	if mesh and scale ~= rider.Scale then
		rider.Scale = scale
		mesh.Scale = scale
	end
	local wanted = math.round(Tune.LIGHT * (light or 1) * 8) / 8
	if wanted ~= rider.Light then
		rider.Light = wanted
		paint(rider.Mover, wanted)
	end
end

function paintedShapes.Hide(rider: TRider)
	if not rider.IsShown then return end
	rider.IsShown = false
	motorParts.Hide(rider.Mover)
end

function paintedShapes.Give(pool: TPool, rider: TRider)
	motorParts.Release(pool.Parts, rider.Mover)
end

-- ================================================================ What is part of a body (a flame off a horn)

-- A shape jointed to a part of a body: the engine carries it with the part, so it never shows a frame behind it, as one
-- placed in the world from the part's CFrame did (VFX.md 6). `Clear` is the LocalTransparencyModifier it wears.
export type TMount = {
	Part: BasePart,
	Joint: Motor6D,
	Mesh: SpecialMesh?,
	Light: number,
	Clear: number,
	Template: BasePart,
}
local spareMounts: { [BasePart]: { TMount } } = {}

-- `template` jointed to `host`, unseen until PlaceOn; kept under `folder`, outside the body's model.
function paintedShapes.Mount(template: Instance?, host: BasePart, folder: Instance): TMount?
	if not template or not template:IsA("BasePart") then return nil end
	local spares = spareMounts[template]
	local mount = if spares then table.remove(spares) else nil
	if not mount then
		local part = template:Clone()
		part.Anchored = false
		part.Massless = true
		local joint = Instance.new("Motor6D")
		joint.Part1 = part
		joint.Parent = part
		mount = {
			Part = part,
			Joint = joint,
			Mesh = part:FindFirstChildOfClass("SpecialMesh"),
			Light = 0,
			Clear = 0,
			Template = template,
		}
	end
	local made = mount :: TMount
	made.Joint.Part0 = host
	if made.Mesh then made.Mesh.Scale = Vector3.one * 0.001 end
	made.Part.Parent = folder
	return made
end

-- `mount` drawn at `frame` in its host's own space.
function paintedShapes.PlaceOn(mount: TMount, frame: CFrame, scale: Vector3, light: number?)
	mount.Joint.Transform = frame
	local mesh = mount.Mesh
	if not mesh then return end
	mesh.Scale = scale
	local wanted = math.round(Tune.LIGHT * (light or 1) * 8) / 8
	if wanted == mount.Light then return end
	mount.Light = wanted
	mesh.VertexColor = Vector3.one * wanted
end

-- `mount` as unseen as its host is (first person, a scene's camera). Called every frame.
function paintedShapes.Veil(mount: TMount)
	local host = mount.Joint.Part0
	if not host then return end
	local clear = host.LocalTransparencyModifier
	if clear == mount.Clear then return end
	mount.Clear = clear
	mount.Part.LocalTransparencyModifier = clear
end

function paintedShapes.Unmount(mount: TMount)
	mount.Joint.Part0 = nil
	mount.Part.Parent = nil
	local spares = spareMounts[mount.Template]
	if not spares then
		spares = {}
		spareMounts[mount.Template] = spares
	end
	spares[#spares + 1] = mount
end

-- ================================================================ The frame

-- The piece `shape` rises with, off the pool; nil with none to spare.
local function rise(pool: TPool, shape: TShape): motorParts.TMover?
	local mover = motorParts.Take(pool.Parts, shape.Template)
	local color = shape.Color
	if mover and color then mover.Part.Color = color end
	shape.Mover = mover
	return mover
end

local function stepShape(pool: TPool, shape: TShape, now: number): boolean
	local age = now - shape.StartsAt
	if age < 0 then return true end
	local mover = shape.Mover or rise(pool, shape)
	if not mover then return false end
	local mesh = mover.Mesh
	local share, wide = 1, 1
	if age < shape.Rise then
		share = math.max(backOut(age / shape.Rise, shape.Overshoot), 0.02)
		wide = 1 / math.sqrt(math.max(share, 0.55))
	elseif now >= shape.EndsAt then
		local t = (now - shape.EndsAt) / shape.Sink
		if t >= 1 then
			motorParts.Release(pool.Parts, mover)
			return false
		end
		share = 1 - t * t
		wide = 1 - 0.45 * t * t
	elseif shape.IsSettled then
		return true
	else
		shape.IsSettled = true
	end

	if not mesh then
		-- A slab: up out of the floor by its own height.
		mover.Joint.Transform = shape.Foot + shape.Drop * (share - 1)
		return true
	end
	local scale = shape.Scale
	mover.Joint.Transform = shape.Foot
	mesh.Scale = Vector3.new(scale.X * wide, scale.Y * math.max(share, 0.01), scale.Z * wide)

	local heat = math.ceil((1 - math.min(age / Tune.FLASH_SECONDS, 1)) * Tune.FLASH_STEPS) / Tune.FLASH_STEPS
	if heat ~= shape.Heat or age < 1e-3 then
		shape.Heat = heat
		paint(mover, shape.Light + (shape.Flash - shape.Light) * heat, shape.Tint)
	end
	return true
end

local function stepFlung(pool: TPool, piece: TFlung, dt: number): boolean
	piece.Age += dt
	local left = 1 - piece.Age / piece.Life
	if left <= 0 then
		motorParts.Release(pool.Parts, piece.Mover)
		return false
	end
	piece.Velocity -= Vector3.yAxis * (Tune.GRAVITY * dt)
	piece.At += piece.Velocity * dt
	local frame
	if piece.Spin == 0 then
		frame = paintedShapes.Along(piece.At, piece.Velocity)
	else
		frame = CFrame.new(piece.At) * CFrame.fromAxisAngle(piece.Axis, piece.Spin * piece.Age) * piece.Turn
	end
	piece.Mover.Joint.Transform = frame
	local mesh = piece.Mover.Mesh
	if mesh then mesh.Scale = Vector3.one * (piece.Scale * math.min(left / Tune.FADE, 1)) end
	return true
end

-- `timeScale` is the match's (0 holds every shape where it is).
function paintedShapes.Step(pool: TPool, timeScale: number?)
	local real = os.clock()
	local dt = math.min(real - pool.LastStep, Tune.STEP_MAX) * (timeScale or 1)
	pool.LastStep = real
	pool.Clock += dt
	local shapes, flung = pool.Shapes, pool.Flung
	for index = #shapes, 1, -1 do
		if stepShape(pool, shapes[index], pool.Clock) then continue end
		shapes[index] = shapes[#shapes]
		shapes[#shapes] = nil
	end
	for index = #flung, 1, -1 do
		if stepFlung(pool, flung[index], dt) then continue end
		flung[index] = flung[#flung]
		flung[#flung] = nil
	end
end

return paintedShapes
