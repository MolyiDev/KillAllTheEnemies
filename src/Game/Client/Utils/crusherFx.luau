-- The Crusher's own look over what it borrows from the meteor shower and the upgrade pod (its fall's fire and shock
-- rings, its landing's blast: meteorFx, upgradePodFx), in the house look (VFX.md 30, 51, 68): its thrusters' flames
-- (cyan, a white core, ending deep blue), roaring as it brakes, slams and lifts off; a slam's beats: a white flash
-- along its plate's edges, a square shock ring the plate's shape thrown out along the floor, dust driven out of every
-- edge, sparks off its rim, stud bricks of the floor flung out, and the floor round it cracked up in slabs leaning
-- away; gold glints squeezed out of its sides with the pay; steam out of its piston as the plate rises; crackling
-- sparks round its rim while it is armed; a flash and sparks off its button as it is struck; a puff where a player is
-- pancaked. Built in code from the house sprites, no place instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local crusherTune = require(ReplicatedStorage.Shared.Utils.crusherTune)

local crusherFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
	PUFF = "rbxassetid://137289777881204",
})

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
-- The press is drawn this many times its file (crusherTune): what it throws off its own size (its flames, its rings,
-- dust and steam) grows with it; sparks, grit, glints and the pay are their own size. Its plate's edges come in as
-- `half`, already grown.
local SCALE = crusherTune.SCALE

local Thrust = table.freeze({
	Pale = Color3.fromRGB(214, 250, 255),
	Hue = Color3.fromRGB(70, 226, 255),
	Deep = Color3.fromRGB(30, 96, 200),
	Dark = Color3.fromRGB(16, 30, 80),
})
local Spark = table.freeze({
	Hue = Color3.fromRGB(255, 176, 60),
	Deep = Color3.fromRGB(196, 66, 16),
})
local Gold = table.freeze({
	Pale = Color3.fromRGB(255, 244, 196),
	Hue = Color3.fromRGB(255, 196, 60),
	Deep = Color3.fromRGB(176, 96, 20),
})
local Heat = table.freeze({
	Hue = Color3.fromRGB(255, 70, 40),
	Deep = Color3.fromRGB(150, 20, 30),
})
local DUST = Color3.fromRGB(176, 166, 150)
local STEAM = Color3.fromRGB(236, 240, 246)
local DEFAULT_FLOOR = Color3.fromRGB(120, 120, 118)

local Tune = table.freeze({
	-- A thruster's flame at full (its Rate times its glow), down out of its mouth.
	FLAME_RATE = 34,
	-- A slam's beats, off the whole of each of its plate's edges (each burst's count times EDGE_SPOTS a side).
	EDGE_SPOTS = 5,
	SLAM_EDGE = table.freeze({ Dust = 3, Grit = 3, Sparks = 3, EdgeFlash = 1 }),
	SLAM_MIDDLE = table.freeze({ SlamRing = 1, Shock = 1 }),
	-- Bricks of the floor flung out from under its edges: BRICKS a slam (more the more it crushed, up to BRICKS_MOST),
	-- out at BRICK_OUT and up at BRICK_LIFT studs a second.
	BRICKS = 10,
	BRICKS_MOST = 26,
	BRICK_PIECES = 40,
	BRICK_OUT = NumberRange.new(14, 26),
	BRICK_LIFT = NumberRange.new(16, 30),
	BRICK_HEARD = 0.12,
	-- The floor cracked up round it: SLABS_EDGE slabs along each edge, SLAB_OUT studs out of it, leaning away, standing
	-- SLAB_HOLD seconds.
	SLABS_EDGE = 3,
	SLAB_OUT = 1.6,
	SLAB_HOLD = 1.6,
	SLAB_POOL = 40,
	-- Its pay squeezed out of its sides: glints at each edge's middle, more the more it paid (a share of a full slam).
	SQUEEZE = table.freeze({ Glints = 10, GoldSpout = 8 }),
	PISTON_STEAM = table.freeze({ Steam = 6 }),
	VENT = table.freeze({ Vent = 14 }),
	ARMED_SPARKS = table.freeze({ Sparks = 4, EdgeFlash = 1 }),
	BUTTON = table.freeze({ Sparks = 14, EdgeFlash = 1, ButtonRing = 1 }),
	PANCAKE = table.freeze({ Dust = 8, Stars = 6 }),
	ROAR = table.freeze({ Dust = 6 }),
})

-- Its bursts: the ones round a point (an unturned attachment: its rings lie on the floor), and on each of four strips
-- (one a side of its plate) the ones thrown out of an edge, each strip's +Y out of it. A burst fired twice in a frame
-- draws once, so each side has its own, and an edge's burst comes off the whole strip at once.
-- The four ways out of its edges, flat.
local OUTS = table.freeze({ Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis })

type TKit = {
	Anchor: Attachment,
	Bursts: { [string]: ParticleEmitter },
	Strips: { BasePart },
	StripBursts: { { [string]: ParticleEmitter } },
}

-- Its thrusters' flames: one emitter in each thruster's mouth (an attachment on the press's Heart, so it rides the
-- hull for free).
export type TFlames = { Emitters: { ParticleEmitter }, Rate: number }

local kit: TKit? = nil
local particles = scaledEmitters.New()
local bricks = thrownPieces.NewPool("CrusherBricks", Tune.BRICK_PIECES)
local slabs = brokenFloor.NewPool("CrusherSlabs", Tune.SLAB_POOL)
local brickTemplates: { BasePart } = {}
local slabTemplates: { BasePart } = {}
local brickHeardAt = -math.huge
local random = Random.new()

-- Each brick is heard where it first comes down, but not one after another.
bricks.Landed = function(position: Vector3, bounces: number)
	if bounces ~= 1 then return end
	local now = os.clock()
	if now - brickHeardAt < Tune.BRICK_HEARD then return end
	brickHeardAt = now
	thrownPieces.BrickLanded(position, bounces)
end

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

-- A size over a particle's life (`numbers`'), grown with the press.
local function sized(points: { number }): NumberSequence
	local grown = table.clone(points)
	for i = 2, #grown, 2 do
		grown[i] *= SCALE
	end
	return numbers(grown)
end

local function colors(...: Color3): ColorSequence
	local list = { ... }
	local keys = table.create(#list)
	for i, color in list do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), color)
	end
	return ColorSequence.new(keys)
end

local function newEmitter(name: string, texture: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == Sprites.BLOCK then voxels.Dress(emitter) end
	if texture == Sprites.PUFF then houseFire.Sheet(emitter) end
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0)
	emitter.SpreadAngle = Vector2.new(180, 180)
	scaledEmitters.Add(particles, emitter)
	emitter.Parent = parent
	return emitter
end

-- A square frame laid along the floor, thrown open and gone.
local function ringEmitter(
	name: string,
	parent: Instance,
	color: ColorSequence,
	from: number,
	to: number
): ParticleEmitter
	local ring = newEmitter(name, Sprites.FATFRAME, parent)
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Top
	ring.SpreadAngle = Vector2.zero
	ring.Speed = NumberRange.new(0.01)
	ring.Lifetime = NumberRange.new(0.42, 0.45)
	ring.Size = numbers({ 0, from, 0.35, (from + to) / 2, 1, to })
	ring.Transparency = numbers({ 0, 0.1, 0.5, 0.5, 1, 1 })
	ring.Color = color
	return ring
end

local function buildBursts(anchor: Instance, bursts: { [string]: ParticleEmitter })
	-- Dust driven out of an edge: the anchor's +Y faces out of it, so it goes out flat and fast into drag.
	local dust = newEmitter("Dust", Sprites.PUFF, anchor)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.SpreadAngle = Vector2.new(35, 12)
	dust.Lifetime = NumberRange.new(0.7, 1.3)
	dust.Speed = NumberRange.new(18, 34)
	dust.Drag = 3.5
	dust.Acceleration = Vector3.new(0, 2, 0)
	dust.Size = sized({ 0, 2, 0.4, 4.4, 1, 6 })
	dust.Transparency = numbers({ 0, 0.25, 0.5, 0.5, 1, 1 })
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-60, 60)
	dust.Color = ColorSequence.new(DUST)
	dust.LightInfluence = 1
	bursts.Dust = dust

	local grit = newEmitter("Grit", Sprites.BLOCK, anchor)
	grit.EmissionDirection = Enum.NormalId.Top
	grit.SpreadAngle = Vector2.new(40, 30)
	grit.Lifetime = NumberRange.new(0.4, 0.8)
	grit.Speed = NumberRange.new(16, 30)
	grit.Acceleration = Vector3.new(0, -60, 0)
	grit.Size = numbers({ 0, 0.45, 1, 0.3 })
	grit.Color = ColorSequence.new(DUST:Lerp(Color3.new(), 0.45))
	grit.LightInfluence = 1
	bursts.Grit = grit

	-- Sparks off the rim: out fast into drag, hanging, falling (VFX.md 68).
	local sparks = newEmitter("Sparks", Sprites.BLOCK, anchor)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(70, 70)
	sparks.Lifetime = NumberRange.new(0.3, 0.6)
	sparks.Speed = NumberRange.new(20, 38)
	sparks.Drag = 7
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Size = numbers({ 0, 0.5, 1, 0.12 })
	sparks.Color = colors(WHITE, Spark.Hue, Spark.Deep)
	sparks.LightEmission = 1
	sparks.Brightness = 1.6
	bursts.Sparks = sparks

	local edgeFlash = newEmitter("EdgeFlash", Sprites.BLOCK, anchor)
	edgeFlash.Lifetime = NumberRange.new(0.07, 0.09)
	edgeFlash.Speed = NumberRange.new(0)
	edgeFlash.Size = numbers({ 0, 3.4, 1, 0.6 })
	edgeFlash.Color = colors(WHITE, Spark.Hue)
	edgeFlash.LightEmission = 1
	edgeFlash.Brightness = 2
	bursts.EdgeFlash = edgeFlash

	-- The plate's own square thrown out along the floor: a white-hot frame, then a dust-coloured one wider and slower.
	bursts.SlamRing = ringEmitter("SlamRing", anchor, colors(WHITE, Spark.Hue, Spark.Deep), 22 * SCALE, 40 * SCALE)
	bursts.SlamRing.LightEmission = 0.8
	bursts.Shock = ringEmitter("Shock", anchor, ColorSequence.new(DUST), 24 * SCALE, 62 * SCALE)
	bursts.Shock.Lifetime = NumberRange.new(0.7, 0.75)
	bursts.Shock.Transparency = numbers({ 0, 0.35, 0.6, 0.7, 1, 1 })
	bursts.Shock.LightInfluence = 1

	-- The pay squeezed out: glints and a spout of gold blocks out of an edge.
	local glints = newEmitter("Glints", Sprites.SOFT, anchor)
	glints.EmissionDirection = Enum.NormalId.Top
	glints.SpreadAngle = Vector2.new(50, 50)
	glints.Lifetime = NumberRange.new(0.6, 1.1)
	glints.Speed = NumberRange.new(10, 22)
	glints.Drag = 3
	glints.Acceleration = Vector3.new(0, 4, 0)
	glints.Size = numbers({ 0, 1.4, 0.5, 1, 1, 0 })
	glints.Color = colors(WHITE, Gold.Pale, Gold.Hue)
	glints.LightEmission = 1
	glints.Brightness = 1.5
	bursts.Glints = glints

	local spout = newEmitter("GoldSpout", Sprites.BLOCK, anchor)
	spout.EmissionDirection = Enum.NormalId.Top
	spout.SpreadAngle = Vector2.new(30, 30)
	spout.Lifetime = NumberRange.new(0.7, 1.1)
	spout.Speed = NumberRange.new(20, 34)
	spout.Drag = 1.5
	spout.Acceleration = Vector3.new(0, -50, 0)
	spout.Size = numbers({ 0, 0.9, 0.6, 0.7, 1, 0.3 })
	spout.Color = colors(Gold.Pale, Gold.Hue, Gold.Deep)
	spout.LightEmission = 0.6
	spout.Brightness = 1.4
	spout.RotSpeed = NumberRange.new(0)
	bursts.GoldSpout = spout

	-- Steam out of the piston as the plate rises: quick out, slow to swell, white to clear.
	local steam = newEmitter("Steam", Sprites.PUFF, anchor)
	steam.EmissionDirection = Enum.NormalId.Top
	steam.SpreadAngle = Vector2.new(90, 20)
	steam.Lifetime = NumberRange.new(0.6, 1)
	steam.Speed = NumberRange.new(8, 14)
	steam.Drag = 4
	steam.Acceleration = Vector3.new(0, 4, 0)
	steam.Size = sized({ 0, 1, 0.3, 2.6, 1, 4 })
	steam.Transparency = numbers({ 0, 0.2, 0.6, 0.6, 1, 1 })
	steam.Rotation = NumberRange.new(0, 360)
	steam.RotSpeed = NumberRange.new(-40, 40)
	steam.Color = ColorSequence.new(STEAM)
	steam.LightInfluence = 0.8
	bursts.Steam = steam

	-- The ram's stroke spent: a hard jet of steam out of the barrel's slits, round and down, slow to swell.
	local vent = newEmitter("Vent", Sprites.PUFF, anchor)
	vent.EmissionDirection = Enum.NormalId.Bottom
	vent.SpreadAngle = Vector2.new(75, 75)
	vent.Lifetime = steam.Lifetime
	vent.Speed = NumberRange.new(14, 24)
	vent.Drag = 5
	vent.Acceleration = Vector3.new(0, 3, 0)
	vent.Size = sized({ 0, 1.2, 0.3, 3.2, 1, 5 })
	vent.Transparency = steam.Transparency
	vent.Rotation = steam.Rotation
	vent.RotSpeed = steam.RotSpeed
	vent.Color = steam.Color
	vent.LightInfluence = steam.LightInfluence
	bursts.Vent = vent

	-- The button struck: a square of red thrown open round it.
	bursts.ButtonRing = ringEmitter("ButtonRing", anchor, colors(WHITE, Heat.Hue, Heat.Deep), 4 * SCALE, 14 * SCALE)
	bursts.ButtonRing.Orientation = Enum.ParticleOrientation.FacingCamera
	bursts.ButtonRing.LightEmission = 1

	-- A pancaked player: little gold squares spinning round where they lie.
	local stars = newEmitter("Stars", Sprites.BLOCK, anchor)
	stars.EmissionDirection = Enum.NormalId.Top
	stars.SpreadAngle = Vector2.new(60, 60)
	stars.Lifetime = NumberRange.new(0.6, 0.9)
	stars.Speed = NumberRange.new(6, 10)
	stars.Drag = 3
	stars.Size = numbers({ 0, 0.7, 1, 0 })
	stars.Rotation = NumberRange.new(0, 90)
	stars.RotSpeed = NumberRange.new(-300, 300)
	stars.Color = colors(WHITE, Gold.Hue)
	stars.LightEmission = 1
	bursts.Stars = stars
end

-- What an edge's strip carries (the rest are the point's alone).
local STRIP_BURSTS: { [string]: true } = {
	Dust = true,
	Grit = true,
	Sparks = true,
	EdgeFlash = true,
	Glints = true,
	GoldSpout = true,
}

local function kitOf(): TKit
	local found = kit
	if found then return found end
	local anchor = burstHost.New("CrusherBursts")
	local bursts: { [string]: ParticleEmitter } = {}
	buildBursts(anchor, bursts)

	local folder = Instance.new("Folder")
	folder.Name = "CrusherStrips"
	folder.Parent = Workspace
	local strips: { BasePart } = table.create(4)
	local stripBursts: { { [string]: ParticleEmitter } } = table.create(4)
	for index = 1, 4 do
		local strip = Instance.new("Part")
		strip.Name = `Strip{index}`
		strip.Transparency = 1
		strip.Anchored = true
		strip.CanCollide = false
		strip.CanQuery = false
		strip.CanTouch = false
		strip.CastShadow = false
		strip.Size = Vector3.new(1, 0.2, 0.2)
		local own: { [string]: ParticleEmitter } = {}
		buildBursts(strip, own)
		for name, emitter in own do
			if STRIP_BURSTS[name] then continue end
			particles.Authored[emitter] = nil
			emitter:Destroy()
			own[name] = nil
		end
		strip.Parent = folder
		strips[index] = strip
		stripBursts[index] = own
	end

	local made = { Anchor = anchor, Bursts = bursts, Strips = strips, StripBursts = stripBursts }
	kit = made
	return made
end

local function emitFrom(
	bursts: { [string]: ParticleEmitter },
	layers: { [string]: number },
	at: Vector3,
	scale: number?
)
	for name, count in layers do
		local emitter = bursts[name]
		local wanted = count * (scale or 1)
		if emitter and wanted > 0 then fxBudget.Emit(emitter, math.max(math.round(wanted), 1), at) end
	end
end

-- `layers` round the point `at` (never turned: its rings lie on the floor), each count times `scale`.
local function emitAll(layers: { [string]: number }, at: Vector3, scale: number?)
	local made = kitOf()
	burstHost.PlaceAt(made.Anchor, at)
	emitFrom(made.Bursts, layers, at, scale)
end

-- `layers` thrown out of side `side` (1 to 4, OUTS') from a strip `long` studs along it at `at`, out along `out` (up
-- off the flat for a spout), each count times `scale`.
local function emitEdge(
	side: number,
	layers: { [string]: number },
	at: Vector3,
	out: Vector3,
	long: number,
	scale: number?
)
	local made = kitOf()
	local strip = made.Strips[side]
	local size = Vector3.new(math.max(long, 0.2), 0.2, 0.2)
	if strip.Size ~= size then strip.Size = size end
	strip.CFrame = CFrame.fromMatrix(at, UP:Cross(OUTS[side]), out)
	emitFrom(made.StripBursts[side], layers, at, scale)
end

-- The floor's colour under `at`, the default off any floor.
local function floorColor(at: Vector3): Color3
	local hit = sightCast(at + UP * 3, UP * -8)
	if not hit then return DEFAULT_FLOOR end
	local part = hit.Instance
	return if part:IsA("BasePart") then part.Color else DEFAULT_FLOOR
end

-- Stud chunks of floor, built once, narrowest first (thrownPieces' and brokenFloor's templates).
local function chunks(list: { BasePart }, sizes: { Vector3 }, name: string): { BasePart }
	if #list > 0 then return list end
	for i, size in sizes do
		local chunk = Instance.new("Part")
		chunk.Name = `{name}{i}`
		chunk.Size = size
		chunk.Material = Enum.Material.SmoothPlastic
		chunk.TopSurface = Enum.SurfaceType.Studs
		chunk.BottomSurface = Enum.SurfaceType.Inlet
		chunk.Anchored = true
		chunk.CanCollide = false
		chunk.CanQuery = false
		chunk.CanTouch = false
		chunk.CastShadow = false
		list[i] = chunk
	end
	return list
end

local BRICK_SIZES = { Vector3.new(1.2, 0.8, 1.2), Vector3.new(1.8, 1, 1.4), Vector3.new(2.4, 1.2, 1.8) }
local SLAB_SIZES = { Vector3.new(2.4, 1.4, 1.8), Vector3.new(3.4, 1.8, 2.4), Vector3.new(4.4, 2.2, 3) }

-- ============================== Its flames

-- A flame in each of `mouths` (its thrusters' mouths, unturned on the hull: -Y is down out of the bell), all off.
function crusherFx.NewFlames(mouths: { Attachment }): TFlames
	local emitters = table.create(#mouths)
	for index, mouth in mouths do
		local flame = newEmitter("Flame", Sprites.BLOCK, mouth)
		flame.EmissionDirection = Enum.NormalId.Bottom
		flame.SpreadAngle = Vector2.new(8, 8)
		flame.Lifetime = NumberRange.new(0.18, 0.3)
		flame.Speed = NumberRange.new(24 * SCALE, 34 * SCALE)
		flame.Drag = 2
		flame.Size = sized({ 0, 1.6, 0.4, 1.2, 1, 0.2 })
		flame.Color = colors(WHITE, Thrust.Pale, Thrust.Hue, Thrust.Deep, Thrust.Dark)
		flame.Transparency = numbers({ 0, 0, 0.7, 0.2, 1, 1 })
		flame.LightEmission = 1
		flame.Brightness = 1.6
		emitters[index] = flame
	end
	return { Emitters = emitters, Rate = -1 }
end

-- Its flames at `power` (0 off to 1 hovering; more as it brakes or lifts off), each Rate written only when it changes.
function crusherFx.Flames(flames: TFlames, power: number)
	local rate = math.round(Tune.FLAME_RATE * power * fxBudget.Scale())
	if rate == flames.Rate then return end
	flames.Rate = rate
	for _, emitter in flames.Emitters do
		emitter.Rate = rate
		emitter.Enabled = rate > 0
	end
end

-- Its flames gone with its model: out of the match's clock's set.
function crusherFx.FreeFlames(flames: TFlames)
	for _, emitter in flames.Emitters do
		particles.Authored[emitter] = nil
	end
end

-- Its thrusters roar (it brakes, or lifts off) at `feet`: dust blown out along the floor under it.
function crusherFx.Roar(feet: Vector3)
	for side, out in OUTS do
		emitEdge(side, Tune.ROAR, feet + UP * 0.5 + out * 6 * SCALE, out, 8 * SCALE)
	end
end

-- ============================== A slam

-- Its plate hits the floor at `feet`, `half` out each way: every beat along its edges, its square thrown out along the
-- floor, the floor's bricks flung out from under it (more with `crushed`) and slabs cracked up round it.
function crusherFx.Slam(feet: Vector3, half: number, crushed: number)
	local color = floorColor(feet + Vector3.new(half + 3, 0, 0))
	emitAll(Tune.SLAM_MIDDLE, feet + UP * 0.3)
	for side, out in OUTS do
		emitEdge(side, Tune.SLAM_EDGE, feet + out * (half + 0.4) + UP * 0.6, out, half * 2, Tune.EDGE_SPOTS)
	end

	-- Bricks of the floor, flung out from under each edge.
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - feet).Magnitude else 0
	local templates = chunks(brickTemplates, BRICK_SIZES, "Brick")
	local wanted = math.min(Tune.BRICKS + crushed // 2, Tune.BRICKS_MOST)
	for _ = 1, thrownPieces.Allowed(bricks, wanted, distance) do
		local out = OUTS[random:NextInteger(1, 4)]
		local slide = random:NextNumber(-half, half)
		local from = feet + out * (half + 0.6) + UP:Cross(out) * slide + UP * 0.8
		local shade = random:NextNumber(0, 0.35)
		thrownPieces.Throw(
			bricks,
			templates[random:NextInteger(1, #templates)],
			color:Lerp(Color3.new(), shade),
			from,
			(out + UP:Cross(out) * random:NextNumber(-0.4, 0.4))
					* random:NextNumber(Tune.BRICK_OUT.Min, Tune.BRICK_OUT.Max)
				+ UP * random:NextNumber(Tune.BRICK_LIFT.Min, Tune.BRICK_LIFT.Max),
			feet.Y
		)
	end

	-- The floor cracked up along its edges, each slab leaning away from it.
	local slabList = chunks(slabTemplates, SLAB_SIZES, "Slab")
	for _, out in OUTS do
		local along = UP:Cross(out)
		for index = 1, Tune.SLABS_EDGE do
			local slide = ((index - 0.5) / Tune.SLABS_EDGE * 2 - 1) * half * 0.8 + random:NextNumber(-1.5, 1.5)
			local at = feet + out * (half + Tune.SLAB_OUT) + along * slide
			local template = slabList[random:NextInteger(1, #slabList)]
			brokenFloor.Push(slabs, template, color, at, at + out * 3 + UP * 2.2, index * 0.02, Tune.SLAB_HOLD)
		end
	end
end

-- Its pay squeezed out of its sides at `feet`, `half` out: glints and gold, `share` of a full slam's (more past 1).
function crusherFx.Squeeze(feet: Vector3, half: number, share: number)
	local scale = math.clamp(share, 0.25, 1.6)
	for side, out in OUTS do
		emitEdge(side, Tune.SQUEEZE, feet + out * (half + 0.3) + UP * 1.4, (out + UP * 1.4).Unit, half, scale)
	end
end

-- Steam out of the piston at `at` as the plate rises.
function crusherFx.Steam(at: Vector3)
	emitAll(Tune.PISTON_STEAM, at)
end

-- Steam blown out of the barrel's mouth at `at` (a slam's stroke spent, the plate pulled in).
function crusherFx.Vent(at: Vector3)
	emitAll(Tune.VENT, at)
end

-- A crackle of sparks at a random spot of its plate's rim, `half` out round `feet` and `over` studs over them.
function crusherFx.Crackle(feet: Vector3, half: number, over: number)
	local side = random:NextInteger(1, 4)
	local out = OUTS[side]
	local at = feet + out * (half + 0.3) + UP:Cross(out) * random:NextNumber(-half, half) + UP * over
	emitEdge(side, Tune.ARMED_SPARKS, at, out, 0.2)
end

-- Its button struck at `at`.
function crusherFx.Button(at: Vector3)
	emitAll(Tune.BUTTON, at)
end

-- A player pancaked at `feet`.
function crusherFx.Pancake(feet: Vector3)
	emitAll(Tune.PANCAKE, feet + UP * 0.6)
end

-- Once a frame, at `scale` (the match's clock).
function crusherFx.Step(scale: number)
	scaledEmitters.Set(particles, scale)
	thrownPieces.Step(bricks, scale)
	brokenFloor.Step(slabs, scale)
end

return crusherFx
