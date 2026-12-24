-- What the breaker's strikes throw (breakerShow): one kit of layers in the ray's blue and the crystal's violet, thrown at
-- three sizes (off its mouth, where the ray lands, and the crystal's end), each a deep tone among the bright and a first
-- frame of its own (VFX.md 51, 68); the burning where the ray lands, for as long as it is held; chunks of the crystal and
-- of the floor thrown out; the floor stood up along the ray's line; and the view's dimming under the charge, with the
-- white frame of a strike. Built in code from the house sprites. Its owner steps it (Step).
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local breakerFrames = require(script.Parent.breakerFrames)
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local trexFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.trexFx)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)

local breakerBlast = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local SOFT = "rbxassetid://131076345923453"
local BLOCK = "rbxassetid://89149759592651"
local PUFF = "rbxassetid://137289777881204"

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local Ice = table.freeze({
	Pale = Color3.fromRGB(186, 232, 255),
	Hue = Color3.fromRGB(52, 150, 255),
	Deep = Color3.fromRGB(22, 76, 210),
	Dark = Color3.fromRGB(12, 28, 104),
})
local Violet = table.freeze({
	Pale = Color3.fromRGB(238, 206, 255),
	Hue = Color3.fromRGB(176, 92, 255),
	Deep = Color3.fromRGB(104, 34, 190),
	Dark = Color3.fromRGB(52, 14, 104),
})

-- The three sizes it is thrown at.
breakerBlast.MOUTH, breakerBlast.LANDING, breakerBlast.END = 0.42, 1.05, 1.9
-- The ball's level while the ray runs: what burns on between the prongs, narrower than the gap between them.
breakerBlast.HELD = 4

local Tune = table.freeze({
	-- What each throw is made of; times a strike's strength.
	THROW = table.freeze({
		Core = 1,
		Bars = 9,
		DarkBars = 5,
		Glow = 1,
		Shell = 22,
		ShellShade = 14,
		Streaks = 16,
		Pops = 6,
		Glints = 14,
	}) :: { [string]: number },
	-- Copies of the kit at each size: throws in one frame at one size take turns.
	COPIES = 3,
	-- Where the ray lands, a second at full strength.
	BURN = table.freeze({
		Heart = 20,
		Spray = 110,
		SprayShade = 70,
		Sparks = 70,
		Jet = 30,
		Smoke = 9,
	}) :: { [string]: number },
	BURN_STEPS = 8,
	-- Down the ray while it is on: thin square frames a second and their speed (a tube of light), and fat ones that open as
	-- they go. Each dies where the ray lands.
	LINE = table.freeze({ Rings = 13, Seals = 1.6 }) :: { [string]: number },
	LINE_SPEED = table.freeze({ Rings = 150, Seals = 62 }) :: { [string]: number },
	LINE_LIGHT = table.freeze({ Rings = 0.35, Seals = 0.25 }) :: { [string]: number },
	-- Off the ball as it fills, a second, from a charge's start to its end: its halo, bars of light cracking off it, pixels
	-- spat that fall; how big, by which strike it is for.
	BALL = table.freeze({
		Glow = NumberRange.new(16, 18),
		Arcs = NumberRange.new(12, 70),
		Spat = NumberRange.new(4, 26),
	}) :: { [string]: NumberRange },
	BALL_SIZE = table.freeze({ 0.7, 0.95, 1.3, 0.4 }),
	-- Chunks of crystal and floor in the air at once.
	PIECES = 64,
	-- How tall the crystal's chunks are, by turns.
	SHARD_TALL = table.freeze({ 1.8, 3, 4.4 }),
	-- The floor stood up along the ray's line: slabs either side of it, OUT studs off it, HOLD seconds up.
	SLABS = 44,
	SLAB_EVERY = 3.6,
	SLAB_OUT = NumberRange.new(2.2, 3.8),
	SLAB_HOLD = NumberRange.new(1.4, 2.6),
	SLAB_SPEED = 120,
	-- The view, dimmed at most: brightness, contrast, saturation; and a strike's white, gone at WHITE_RATE.
	DIM = Vector3.new(-0.13, 0.16, -0.12),
	DIM_TINT = Color3.fromRGB(196, 216, 255),
	DIM_RATE = 9,
	WHITE = 0.3,
	WHITE_RATE = 12,
	STEPS = 40,
})

type TKit = { Host: Attachment, Layers: { [string]: ParticleEmitter } }

local particles = scaledEmitters.New()
local kits: { [number]: { TKit } } = {}
local turns: { [number]: number } = {}
local burn: TKit? = nil
local burnShown = -1
local line: TKit? = nil
local lineShown, lineSize, lineLength = false, 0, 0
local balls: { [number]: TKit } = {}
local ballShown = ""
local pieces: thrownPieces.TPool? = nil
local slabs: brokenFloor.TPool? = nil
local shards: { BasePart } = {}
local rubble: { BasePart } = {}
local view: ColorCorrectionEffect? = nil
local dimWanted, dim, white, viewShown = 0, 0, 0, -1
local random = Random.new()

local function numbers(points: { number }, scale: number?): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1] * (scale or 1))
	end
	return NumberSequence.new(keys)
end

local function ramp(...: Color3): ColorSequence
	local list = { ... }
	local keys = table.create(#list)
	for i, color in list do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), color)
	end
	return ColorSequence.new(keys)
end

local function newEmitter(name: string, texture: string, host: Attachment): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == BLOCK then voxels.Dress(emitter) end
	if texture == PUFF then houseFire.Sheet(emitter) end
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Rotation = NumberRange.new(0)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(180, 180)
	scaledEmitters.Add(particles, emitter)
	emitter.Parent = host
	return emitter
end

-- A streak: laid along its flight, never turned.
local function streak(emitter: ParticleEmitter, from: number, to: number)
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Squash = numbers({ 0, from, 1, to })
end

local function newHost(name: string): Attachment
	local host = Instance.new("Attachment")
	host.Name = name
	host.Parent = Workspace.Terrain
	return host
end

local function buildKit(size: number): TKit
	local host = newHost("BreakerBlast")
	local layers = {}
	local function layer(name: string, texture: string): ParticleEmitter
		local emitter = newEmitter(name, texture, host)
		layers[name] = emitter
		return emitter
	end

	-- The first frames: a white heart and very long thin bars, some of them dark.
	local core = layer("Core", SOFT)
	core.Lifetime = NumberRange.new(0.09)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 9, 1, 13 }, size)
	core.Transparency = numbers({ 0, 0.1, 0.5, 0.35, 1, 1 })
	core.Color = ramp(WHITE, Ice.Pale)
	core.LightEmission = 1
	core.Brightness = 2
	core.ZOffset = 1
	for _, name in { "Bars", "DarkBars" } do
		local isDark = name == "DarkBars"
		local bars = layer(name, BLOCK)
		streak(bars, -3.8, -3)
		bars.Lifetime = NumberRange.new(0.05, 0.085)
		bars.Speed = NumberRange.new(90 * size, 170 * size)
		bars.Drag = 12
		bars.Size = numbers({ 0, 1.1, 1, 0.5 }, size)
		bars.Color = if isDark then ramp(Ice.Deep, Violet.Dark) else ramp(WHITE, Ice.Pale)
		bars.LightEmission = if isDark then 0 else 1
		bars.Brightness = if isDark then 1 else 2.2
		bars.ZOffset = if isDark then 0.3 else 0.8
	end
	local glow = layer("Glow", SOFT)
	glow.Lifetime = NumberRange.new(0.42, 0.5)
	glow.Speed = NumberRange.new(0)
	glow.Size = numbers({ 0, 12, 1, 17 }, size)
	glow.Transparency = numbers({ 0, 0.4, 0.5, 0.6, 1, 1 })
	glow.Color = ramp(Ice.Pale, Ice.Hue, Ice.Deep)
	glow.LightEmission = 1
	glow.ZOffset = -0.5

	-- Its body: pixels that jump out and hang on its edge, solid to the end, the violet among them unlit.
	for _, name in { "Shell", "ShellShade" } do
		local isShade = name == "ShellShade"
		local shell = layer(name, BLOCK)
		shell.Lifetime = NumberRange.new(0.4, if isShade then 0.85 else 0.68)
		shell.Speed = NumberRange.new(34 * size, 88 * size)
		shell.Drag = 9
		shell.Acceleration = Vector3.new(0, -14, 0)
		shell.Size = numbers({ 0, 1.5, 0.7, 1.1, 1, 0 }, size * (if isShade then 0.85 else 1))
		shell.Color = if isShade
			then ramp(Violet.Hue, Violet.Deep, Violet.Dark)
			else ramp(WHITE, Ice.Pale, Ice.Hue, Ice.Deep, Ice.Dark)
		shell.LightEmission = if isShade then 0 else 0.4
		shell.Brightness = if isShade then 1 else 1.5
	end
	local streaks = layer("Streaks", BLOCK)
	streak(streaks, -2.4, -1.3)
	streaks.SpreadAngle = Vector2.new(85, 85)
	streaks.Lifetime = NumberRange.new(0.3, 0.52)
	streaks.Speed = NumberRange.new(70 * size, 135 * size)
	streaks.Drag = 1.8
	streaks.Acceleration = Vector3.new(0, -34, 0)
	streaks.Size = numbers({ 0, 1.15, 1, 0.45 }, size)
	streaks.Color = ramp(WHITE, Ice.Pale, Ice.Hue, Ice.Deep)
	streaks.LightEmission = 1
	streaks.Brightness = 2
	-- What rolls on after its heart is gone, and what twinkles after that.
	local pops = layer("Pops", BLOCK)
	pops.Lifetime = NumberRange.new(0.55, 0.85)
	pops.Speed = NumberRange.new(48 * size, 78 * size)
	pops.Drag = 5
	pops.Size = numbers({ 0, 0, 0.38, 0, 0.45, 2.4, 0.8, 1.5, 1, 0 }, size)
	pops.Color = ramp(WHITE, WHITE, Ice.Pale, Violet.Hue, Violet.Deep)
	pops.LightEmission = 0.5
	local glints = layer("Glints", BLOCK)
	glints.Lifetime = NumberRange.new(0.8, 1.6)
	glints.Speed = NumberRange.new(14 * size, 36 * size)
	glints.Drag = 2.4
	glints.Acceleration = Vector3.new(0, -3, 0)
	glints.Size = numbers({ 0, 0.8, 0.8, 0.7, 1, 0 }, math.max(size, 0.8))
	glints.Transparency = numbers({ 0, 0, 0.25, 0.7, 0.4, 0, 0.6, 0.8, 0.8, 0.1, 1, 0.75 })
	glints.Color = ramp(WHITE, Ice.Pale, Ice.Hue)
	glints.LightEmission = 1
	glints.Brightness = 2
	return { Host = host, Layers = layers }
end

local function buildBurn(): TKit
	local host = newHost("BreakerBurn")
	local layers = {}
	local function layer(name: string, texture: string): ParticleEmitter
		local emitter = newEmitter(name, texture, host)
		layers[name] = emitter
		return emitter
	end

	local heart = layer("Heart", SOFT)
	heart.Lifetime = NumberRange.new(0.08, 0.14)
	heart.Speed = NumberRange.new(0)
	heart.Size = numbers({ 0, 9, 1, 13 })
	heart.Transparency = numbers({ 0, 0.15, 1, 0.75 })
	heart.Color = ramp(WHITE, Ice.Pale)
	heart.LightEmission = 1
	heart.Brightness = 1.6
	heart.ZOffset = 2.5
	-- Thrown back out along the ray and round it: the ray's own light, and the crystal it eats.
	for _, name in { "Spray", "SprayShade" } do
		local isShade = name == "SprayShade"
		local spray = layer(name, BLOCK)
		spray.SpreadAngle = Vector2.new(74, 74)
		spray.Lifetime = NumberRange.new(0.35, 0.75)
		spray.Speed = NumberRange.new(26, 78)
		spray.Drag = 2.6
		spray.Acceleration = Vector3.new(0, -52, 0)
		spray.Size = numbers({ 0, 0.8, 0.3, 1.6, 0.8, 1, 1, 0 })
		spray.Color = if isShade
			then ramp(Violet.Pale, Violet.Hue, Violet.Deep, Violet.Dark)
			else ramp(WHITE, Ice.Pale, Ice.Hue, Ice.Deep)
		spray.LightEmission = if isShade then 0.05 else 0.5
		spray.Brightness = if isShade then 1.1 else 1.6
		spray.ZOffset = 0.6
	end
	local sparks = layer("Sparks", BLOCK)
	streak(sparks, -2.5, -1.4)
	sparks.SpreadAngle = Vector2.new(66, 66)
	sparks.Lifetime = NumberRange.new(0.2, 0.42)
	sparks.Speed = NumberRange.new(58, 124)
	sparks.Drag = 2
	sparks.Acceleration = Vector3.new(0, -40, 0)
	sparks.Size = numbers({ 0, 1.3, 1, 0.4 })
	sparks.Color = ramp(WHITE, Ice.Pale, Ice.Hue)
	sparks.LightEmission = 1
	sparks.Brightness = 2.2
	sparks.ZOffset = 0.8
	local jet = layer("Jet", BLOCK)
	streak(jet, -3.4, -2.4)
	jet.SpreadAngle = Vector2.new(24, 24)
	jet.Lifetime = NumberRange.new(0.1, 0.2)
	jet.Speed = NumberRange.new(80, 150)
	jet.Drag = 5
	jet.Size = numbers({ 0, 2.2, 1, 0.6 })
	jet.Transparency = numbers({ 0, 0.15, 1, 0.5 })
	jet.Color = ramp(WHITE, Ice.Pale)
	jet.LightEmission = 1
	jet.Brightness = 2
	jet.ZOffset = 0.9
	local smoke = layer("Smoke", PUFF)
	smoke.SpreadAngle = Vector2.new(50, 50)
	smoke.Lifetime = NumberRange.new(0.8, 1.3)
	smoke.Speed = NumberRange.new(8, 16)
	smoke.Drag = 2
	smoke.Acceleration = Vector3.new(0, 9, 0)
	smoke.Size = numbers({ 0, 2, 1, 5.5 })
	smoke.Transparency = numbers({ 0, 0.6, 0.5, 0.75, 1, 1 })
	smoke.Color = ramp(Violet.Pale, Violet.Hue)
	return { Host = host, Layers = layers }
end

-- Its Top along `way`.
local function facing(at: Vector3, way: Vector3): CFrame
	if way.Magnitude < 1e-3 or math.abs(way.Unit.Y) > 0.999 then return CFrame.new(at) end
	return CFrame.lookAt(at, at + way) * CFrame.Angles(-math.pi / 2, 0, 0)
end

-- A burst at `at`, leaning along `way`, at one of its sizes (MOUTH, LANDING, END), `strength` times its counts.
function breakerBlast.Throw(at: Vector3, way: Vector3, size: number, strength: number)
	local copies = kits[size]
	if not copies then
		copies = {}
		kits[size] = copies
	end
	local turn = (turns[size] or 0) % Tune.COPIES + 1
	turns[size] = turn
	local kit = copies[turn] or buildKit(size)
	copies[turn] = kit
	kit.Host.WorldCFrame = facing(at, way)
	for name, count in Tune.THROW do
		fxBudget.Emit(kit.Layers[name], if count == 1 then 1 else math.round(count * strength), at)
	end
end

-- The ray burning at `at`, thrown back along `back`, `strength` (0: off, to 1) of its fullest.
function breakerBlast.Burn(at: Vector3, back: Vector3, strength: number)
	if strength <= 0 and burnShown <= 0 then return end
	local kit = burn or buildBurn()
	burn = kit
	if strength > 0 then kit.Host.WorldCFrame = facing(at, back + UP * 0.25) end
	local step = math.ceil(math.clamp(strength, 0, 1) * Tune.BURN_STEPS) / Tune.BURN_STEPS
	if step == burnShown then return end
	burnShown = step
	local share = step * fxBudget.Share()
	for name, rate in Tune.BURN do
		kit.Layers[name].Rate = rate * share
	end
end

-- ============================== What runs down it, and what the ball throws

local function buildLine(): TKit
	local host = newHost("BreakerLine")
	local layers = {}
	for name, texture in { Rings = breakerFrames.THIN, Seals = breakerFrames.FAT } do
		local ring = newEmitter(name, texture, host)
		ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		ring.SpreadAngle = Vector2.zero
		local speed = Tune.LINE_SPEED[name]
		ring.Speed = NumberRange.new(speed)
		ring.Color = if name == "Rings" then ramp(Ice.Pale, Ice.Hue, Ice.Deep) else ramp(Ice.Pale, Ice.Hue, Ice.Deep)
		ring.Transparency = if name == "Rings"
			then numbers({ 0, 0.2, 0.7, 0.45, 1, 0.8 })
			else numbers({ 0, 0.1, 0.6, 0.4, 1, 1 })
		ring.LightEmission = Tune.LINE_LIGHT[name]
		ring.Brightness = 1.6
		ring.ZOffset = 0.4
		if name == "Seals" then ring.RotSpeed = NumberRange.new(220) end
		layers[name] = ring
	end
	return { Host = host, Layers = layers }
end

-- The frames running down a ray `width` wide from `at` along `way` for `length` studs, while `isOn`.
function breakerBlast.Line(at: Vector3, way: Vector3, length: number, width: number, isOn: boolean)
	if not isOn and not lineShown then return end
	local kit = line or buildLine()
	line = kit
	if isOn ~= lineShown then
		lineShown = isOn
		for name, rate in Tune.LINE do
			kit.Layers[name].Rate = if isOn then rate * math.max(fxBudget.Share(), 0.5) else 0
		end
	end
	if not isOn then return end
	kit.Host.WorldCFrame = facing(at, way)
	local far = math.round(length)
	if far ~= lineLength then
		lineLength = far
		for name, speed in Tune.LINE_SPEED do
			kit.Layers[name].Lifetime = NumberRange.new(math.max(far, 4) / speed)
		end
	end
	local size = math.round(width * 2) / 2
	if size == lineSize then return end
	lineSize = size
	-- They hug the ray (the picture is a little smaller than its square): much wider, they are panes of glass over it.
	local across = size * 1.3 + 0.7
	-- Out of the fork as narrow as its neck is, and open as it opens.
	kit.Layers.Rings.Size = numbers({ 0, across * 0.25, 0.3, across, 1, across * 1.05 })
	kit.Layers.Seals.Size = numbers({ 0, across * 0.25, 0.3, across * 1.15, 1, across * 1.35 })
end

local function buildBall(size: number): TKit
	local host = newHost("BreakerBall")
	local layers = {}
	local glow = newEmitter("Glow", SOFT, host)
	glow.Lifetime = NumberRange.new(0.1, 0.14)
	glow.Speed = NumberRange.new(0)
	glow.Size = numbers({ 0, 6.4, 0.5, 7.6, 1, 6 }, size)
	glow.Transparency = numbers({ 0, 0.55, 0.5, 0.62, 1, 1 })
	glow.Color = ramp(Ice.Hue, Ice.Deep)
	glow.LightEmission = 0.7
	glow.Brightness = 1.5
	glow.ZOffset = -0.5
	glow.LockedToPart = true
	layers.Glow = glow
	local arcs = newEmitter("Arcs", BLOCK, host)
	streak(arcs, -3, -3)
	arcs.Lifetime = NumberRange.new(0.07, 0.13)
	arcs.Speed = NumberRange.new(16 * size, 34 * size)
	arcs.Drag = 10
	arcs.Size = numbers({ 0, 0.6, 0.3, 2.7, 1, 0.4 }, size)
	arcs.Transparency = numbers({ 0, 0, 0.6, 0.2, 1, 1 })
	arcs.Color = ramp(WHITE, Ice.Pale, Ice.Hue)
	arcs.LightEmission = 1
	arcs.Brightness = 2.2
	arcs.ZOffset = 1.2
	arcs.LockedToPart = true
	layers.Arcs = arcs
	local spat = newEmitter("Spat", BLOCK, host)
	spat.Lifetime = NumberRange.new(0.35, 0.6)
	spat.Speed = NumberRange.new(9 * size, 22 * size)
	spat.Drag = 1.5
	spat.Acceleration = Vector3.new(0, -26, 0)
	spat.Size = numbers({ 0, 0.5, 0.3, 0.9, 1, 0 }, size)
	spat.Color = ramp(WHITE, Ice.Pale, Ice.Hue, Ice.Deep)
	spat.LightEmission = 0.5
	spat.Brightness = 1.5
	layers.Spat = spat
	return { Host = host, Layers = layers }
end

-- The ball at `at`, `share` (0: none, to 1) of the way through a charge for strike `level`.
function breakerBlast.Ball(at: Vector3, share: number, level: number)
	local step = math.ceil(share * 6) / 6
	local key = if step > 0 then `{level} {step}` else ""
	if step > 0 then
		local kit = balls[level] or buildBall(Tune.BALL_SIZE[level])
		balls[level] = kit
		kit.Host.WorldCFrame = CFrame.new(at)
	end
	if key == ballShown then return end
	ballShown = key
	local thinned = math.max(fxBudget.Share(), 0.4)
	for index, kit in balls do
		for name, range in Tune.BALL do
			local rate = if index == level and step > 0 then range.Min + (range.Max - range.Min) * step else 0
			kit.Layers[name].Rate = rate * thinned
		end
	end
end

-- ============================== Solid pieces

local function newChunk(name: string, size: Vector3): BasePart
	local chunk = Instance.new("Part")
	chunk.Name = name
	chunk.Anchored = true
	chunk.CanCollide, chunk.CanQuery, chunk.CanTouch, chunk.CastShadow = false, false, false, false
	chunk.Size = size
	chunk.TopSurface = Enum.SurfaceType.Studs
	chunk.BottomSurface = Enum.SurfaceType.Inlet
	return chunk
end

local function piecePool(): thrownPieces.TPool
	local pool = pieces or thrownPieces.NewPool("BreakerPieces", Tune.PIECES)
	pieces = pool
	if #rubble == 0 then
		rubble[1] = newChunk("Rubble1", Vector3.new(1, 0.8, 1))
		rubble[2] = newChunk("Rubble2", Vector3.new(1.6, 1.2, 1.3))
		rubble[3] = newChunk("Rubble3", Vector3.new(2.4, 1.6, 1.8))
	end
	return pool
end

-- `count` chunks of the crystal torn off at `at`, most of them out along `way`, over a floor at `floorY`: small copies of
-- `prisms` (its own, so they are its paint).
function breakerBlast.Shards(
	prisms: { BasePart },
	at: Vector3,
	way: Vector3,
	count: number,
	speed: number,
	floorY: number
)
	local pool = piecePool()
	if #shards == 0 then
		for index, prism in prisms do
			local shard = prism:Clone()
			shard:ClearAllChildren()
			local surface = prism:FindFirstChildOfClass("SurfaceAppearance")
			if surface then surface:Clone().Parent = shard end
			shard.Name = `Shard{index}`
			shard.Size *= Tune.SHARD_TALL[index % #Tune.SHARD_TALL + 1] / math.max(prism.Size.Y, 0.1)
			shard.CanCollide, shard.CanQuery, shard.CanTouch, shard.CastShadow = false, false, false, false
			shards[index] = shard
		end
	end
	if #shards == 0 then return end
	local wanted = math.round(count * fxBudget.Share())
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.Focus.Position - at).Magnitude else 0
	for index = 1, thrownPieces.Allowed(pool, wanted, distance) do
		local out = (way + random:NextUnitVector() * 0.95).Unit
		thrownPieces.Throw(
			pool,
			shards[index % #shards + 1],
			nil,
			at + out * 1.5,
			out * speed * random:NextNumber(0.5, 1.1) + UP * speed * random:NextNumber(0.35, 0.8),
			floorY
		)
	end
end

-- One chunk of the floor in `color`, thrown from `at` at `velocity`.
function breakerBlast.Rubble(at: Vector3, velocity: Vector3, color: Color3, floorY: number)
	thrownPieces.Throw(piecePool(), rubble[random:NextInteger(1, 2)], color, at, velocity, floorY)
end

-- The floor stood up along the line `from` to `to` as the blow runs down it, `strength` (0 to 1) of its slabs, with
-- chunks thrown off it.
function breakerBlast.Trench(from: Vector3, to: Vector3, strength: number)
	local pool = slabs or brokenFloor.NewPool("BreakerTrench", Tune.SLABS)
	slabs = pool
	piecePool()
	local offset = to - from
	local length = offset.Magnitude
	if length < 1 then return end
	local way = offset.Unit
	local side = way:Cross(UP)
	local _, _, color = trexFx.FloorUnder(from + offset * 0.5)
	for out = 0, length, Tune.SLAB_EVERY / math.max(strength * fxBudget.Share(), 0.2) do
		for _, hand in { -1, 1 } do
			local off = random:NextNumber(Tune.SLAB_OUT.Min, Tune.SLAB_OUT.Max) * (0.7 + 0.5 * strength)
			local at = from + way * (out + random:NextNumber(-1, 1)) + side * hand * off
			-- Its studded top leaned away from the line, as a furrow's banks are.
			local lean = (side * hand + UP * random:NextNumber(0.5, 1.1) + way * random:NextNumber(-0.3, 0.3)).Unit
			local hold = random:NextNumber(Tune.SLAB_HOLD.Min, Tune.SLAB_HOLD.Max)
			local template = rubble[random:NextInteger(1, if strength > 0.7 then 3 else 2)]
			brokenFloor.Push(pool, template, color, at, lean, out / Tune.SLAB_SPEED, hold)
			if random:NextNumber() > 0.35 * strength then continue end
			breakerBlast.Rubble(
				at + UP,
				side * hand * random:NextNumber(10, 26)
					+ UP * random:NextNumber(22, 46)
					+ way * random:NextNumber(-6, 14),
				color,
				from.Y
			)
		end
	end
end

-- ============================== The view

-- The view dimmed toward `share` (0 to 1) of its most, and its light turned to the ray's.
function breakerBlast.Dim(share: number)
	dimWanted = share
end

-- One white frame and its fall, `share` of the brightest.
function breakerBlast.White(share: number)
	white = math.max(white, share)
end

local function stepView(dt: number)
	dim += (dimWanted - dim) * (1 - math.exp(-Tune.DIM_RATE * dt))
	if math.abs(dim) < 0.01 and dimWanted == 0 then dim = 0 end
	white *= math.exp(-Tune.WHITE_RATE * dt)
	if white < 0.02 then white = 0 end
	local shown = math.round(dim * Tune.STEPS) * 1000 + math.round(white * Tune.STEPS)
	if shown == viewShown then return end
	viewShown = shown
	local made = view
	if not made then
		made = Instance.new("ColorCorrectionEffect")
		made.Name = "BreakerView"
		made.Parent = Lighting
		view = made
	end
	-- The white first: it falls onto the dim, not beside it.
	local under = dim * (1 - math.min(white * 1.5, 1))
	made.Enabled = shown ~= 0
	made.Brightness = Tune.DIM.X * under + Tune.WHITE * white
	made.Contrast = Tune.DIM.Y * under
	made.Saturation = Tune.DIM.Z * under
	made.TintColor = WHITE:Lerp(Tune.DIM_TINT, under)
end

-- Once a frame, `dt` seconds of the match on, at its `scale`.
function breakerBlast.Step(dt: number, scale: number)
	scaledEmitters.Set(particles, scale)
	if pieces then thrownPieces.Step(pieces, scale) end
	if slabs then brokenFloor.Step(slabs, scale) end
	stepView(dt)
end

-- Its stream off and the view given back at once.
function breakerBlast.Clear()
	breakerBlast.Burn(Vector3.zero, UP, 0)
	breakerBlast.Line(Vector3.zero, UP, 0, 0, false)
	breakerBlast.Ball(Vector3.zero, 0, 1)
	dimWanted, dim, white, viewShown = 0, 0, 0, -1
	local made = view
	view = nil
	if made then made:Destroy() end
end

return breakerBlast
