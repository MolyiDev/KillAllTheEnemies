-- The treasure hunt's look (EventsController.Hunt, EventsService/Kinds/Hunt), in the house look (VFX.md 30, 51, 68):
-- dirt thrown as a mound rises, as a blow lands and as a step of it blows off (soft puffs in its dirt, dark pixels and
-- stud bricks of it bouncing away), the gold light leaking out of one with a chest under it, a mound dug out, the
-- chest's pop (a gold heart, first-frame bars, rays, pops past its edge and a twinkle), a blow from too far (reachFx: a
-- dud of grey dirt and its reach's edge in gold), and the sparkle over a mound still to dig. Built in code from the
-- house sprites, no place instance: `Assets/effects/hunt` films it through this module.
local Workspace = game:GetService("Workspace")
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local reachFx = require(script.Parent.reachFx)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)

local huntFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
	PUFF = "rbxassetid://137289777881204",
})

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis

-- The dirt's ramp, light to dark (the mound's own: EventsController.Hunt's DIRT), and the chest's Gold light (the
-- coins' amber, VFX.md 51's ramp: pale, hue, a deep tone and what it cools to).
local Dirt = table.freeze({
	Light = Color3.fromRGB(150, 126, 100),
	Mid = Color3.fromRGB(110, 89, 70),
	Dark = Color3.fromRGB(74, 59, 48),
	Shade = Color3.fromRGB(44, 35, 29),
})
local Gold = table.freeze({
	Pale = Color3.fromRGB(255, 246, 196),
	Hue = Color3.fromRGB(255, 196, 40),
	Deep = Color3.fromRGB(214, 112, 10),
	Cool = Color3.fromRGB(110, 50, 8),
})
huntFx.GOLD = Gold.Hue
huntFx.DIRT = Dirt

local Tune = table.freeze({
	-- A mound rising out of the floor: its dirt thrown up round its foot.
	RISE = table.freeze({ Puffs = 9, Clods = 12, Ring = 1 }),
	-- A blow on it, where it landed: mostly flung dark pixels, one puff (a stream of blows at two puffs each hid the
	-- mound and the chest coming up in it, in the first film).
	HIT = table.freeze({ Puffs = 1, Clods = 5 }),
	-- A step of it blown off, at its top: dirt every way and BRICKS stud bricks of it bouncing off.
	STEP = table.freeze({ Puffs = 7, Clods = 18 }),
	STEP_BRICKS = 5,
	-- Gold light out of the dirt over a chest (its first step, and every step after).
	LEAK = table.freeze({ Rays = 8, Glints = 10, Core = 1 }),
	-- Dug out: the dirt's big burst, its last bricks, and with a chest the light bursting out of the hole.
	DUG = table.freeze({ Puffs = 18, Clods = 28, Ring = 1 }),
	DUG_BRICKS = 10,
	DUG_GOLD = table.freeze({ Core = 1, Bars = 6, Rays = 12, Glints = 14 }),
	-- A chest bursting out: its shockwave (the monsters round it thrown out as far: EventsService/Kinds/Hunt's
	-- CHEST_THROW), a wide square ring of dust out along the floor, a skirt of puffs racing out under it, a gold ring.
	SHOCK = table.freeze({ Shock = 1, Skirt = 28, Clods = 12, GoldRing = 1 }),
	-- A dug mound with nothing under it: a grey puff of dust.
	EMPTY = table.freeze({ Dust = 10 }),
	-- The chest's pop: its gold blast at its mouth.
	OPEN = table.freeze({ Core = 1, Afterglow = 1, Bars = 7, Rays = 16, Pops = 8, Glints = 22, GoldRing = 1 }),
	-- A chest rising a step out of the dirt: a puff round it.
	NUDGE = table.freeze({ Puffs = 6, Clods = 8 }),
	-- Its mounds sinking at the end.
	SINK = table.freeze({ Puffs = 5, Clods = 4 }),
	-- The sparkle over a mound still to dig.
	SPARKLE = 1,
	-- Bricks are thrown out at OUT and up at LIFT studs a second.
	BRICK_OUT = NumberRange.new(10, 22),
	BRICK_LIFT = NumberRange.new(18, 34),
	BRICKS = 40,
	LIGHT_RANGE = 22,
})

type TKit = {
	Anchor: Attachment,
	Bursts: { [string]: ParticleEmitter },
}

local kit: TKit? = nil
local folder: Folder? = nil
local pieces = thrownPieces.NewPool("HuntPieces", Tune.BRICKS)
pieces.Landed = thrownPieces.BrickLanded
local brickTemplates: { BasePart } = {}
local random = Random.new()
-- Every emitter it made, run at the match's scale: a stopped match holds what it threw where it is.
local particles = scaledEmitters.New()
-- A blow from too far: its dud in the dirt greyed, its reach's edge in the chest's gold.
local reachKit = reachFx.New("HuntReach", {
	Pale = Gold.Pale,
	Hue = Gold.Hue,
	Deep = Gold.Deep,
	Dust = Color3.fromRGB(138, 128, 116),
	Chips = { Color3.fromRGB(156, 146, 132), Color3.fromRGB(112, 104, 96) },
}, {
	-- Assets/effects/reach/reach_arc.py's "hunt" (DirtMound's HitReach, 24).
	Image = "rbxassetid://79532354057356",
	Radius = 22.5,
	Width = 24.012,
	Depth = 10.175,
	Inward = 3.788,
}, particles)

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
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

-- Where its parts live: outside Workspace.Arena (nothing aims at or lands on them).
function huntFx.Folder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "HuntFx"
	made.Parent = Workspace
	folder = made
	return made
end

-- The dirt's layers: thrown dirt is lit (LightInfluence) so it sits in the map's light, the gold glows.
local function buildDirt(anchor: Attachment, bursts: { [string]: ParticleEmitter })
	-- Soft puffs of the dirt, thrown up and out, slowing and settling.
	local puffs = newEmitter("Puffs", Sprites.PUFF, anchor)
	puffs.EmissionDirection = Enum.NormalId.Top
	puffs.SpreadAngle = Vector2.new(75, 75)
	puffs.Lifetime = NumberRange.new(0.55, 0.9)
	puffs.Speed = NumberRange.new(10, 20)
	puffs.Drag = 4.5
	puffs.Acceleration = Vector3.new(0, -8, 0)
	puffs.Size = numbers({ 0, 1.4, 0.3, 2.8, 1, 3.6 })
	puffs.Transparency = numbers({ 0, 0.1, 0.6, 0.35, 1, 1 })
	puffs.Rotation = NumberRange.new(0, 360)
	puffs.RotSpeed = NumberRange.new(-40, 40)
	puffs.Color = colors(Dirt.Light, Dirt.Mid, Dirt.Dark)
	puffs.LightInfluence = 1
	bursts.Puffs = puffs

	-- Dark pixels of it flung high and falling back: the dark among the light (VFX.md 68).
	local clods = newEmitter("Clods", Sprites.BLOCK, anchor)
	clods.EmissionDirection = Enum.NormalId.Top
	clods.SpreadAngle = Vector2.new(60, 60)
	clods.Lifetime = NumberRange.new(0.7, 1.1)
	clods.Speed = NumberRange.new(18, 34)
	clods.Drag = 1.2
	clods.Acceleration = Vector3.new(0, -70, 0)
	clods.Size = numbers({ 0, 0.55, 0.7, 0.55, 1, 0 })
	clods.Rotation = NumberRange.new(0, 360)
	clods.RotSpeed = NumberRange.new(-300, 300)
	clods.Color = colors(Dirt.Mid, Dirt.Dark, Dirt.Shade)
	clods.LightInfluence = 1
	bursts.Clods = clods

	-- One square ring of dust flat on the floor (a mound rising, dug out).
	local ring = newEmitter("Ring", Sprites.FATFRAME, anchor)
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Top
	ring.SpreadAngle = Vector2.zero
	ring.Speed = NumberRange.new(0.01)
	ring.Lifetime = NumberRange.new(0.4, 0.45)
	ring.Size = numbers({ 0, 2, 0.25, 9, 1, 12 })
	ring.Transparency = numbers({ 0, 0.25, 0.6, 0.6, 1, 1 })
	ring.Color = colors(Dirt.Light, Dirt.Mid)
	ring.LightInfluence = 1
	bursts.Ring = ring

	-- A chest's shockwave: the ring as far as the monsters are thrown (20 studs), and puffs racing out low under it,
	-- slowing as they go (Drag: about Speed / Drag out).
	local shock = newEmitter("Shock", Sprites.FATFRAME, anchor)
	shock.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	shock.EmissionDirection = Enum.NormalId.Top
	shock.SpreadAngle = Vector2.zero
	shock.Speed = NumberRange.new(0.01)
	shock.Lifetime = NumberRange.new(0.5)
	shock.Size = numbers({ 0, 3, 0.3, 30, 1, 40 })
	shock.Transparency = numbers({ 0, 0.1, 0.5, 0.45, 1, 1 })
	shock.Color = colors(Dirt.Light, Dirt.Mid)
	shock.LightInfluence = 1
	bursts.Shock = shock

	-- Fanned flat all the way round (Front, turned half round either way about the up axis), not up a cone.
	local skirt = newEmitter("Skirt", Sprites.PUFF, anchor)
	skirt.EmissionDirection = Enum.NormalId.Front
	skirt.SpreadAngle = Vector2.new(8, 180)
	skirt.Lifetime = NumberRange.new(0.6, 0.95)
	skirt.Speed = NumberRange.new(55, 75)
	skirt.Drag = 4
	skirt.Acceleration = Vector3.new(0, 2, 0)
	skirt.Size = numbers({ 0, 1.5, 0.4, 3.2, 1, 4.4 })
	skirt.Transparency = numbers({ 0, 0.15, 0.55, 0.4, 1, 1 })
	skirt.Rotation = NumberRange.new(0, 360)
	skirt.RotSpeed = NumberRange.new(-60, 60)
	skirt.Color = colors(Dirt.Light, Dirt.Mid, Dirt.Dark)
	skirt.LightInfluence = 1
	bursts.Skirt = skirt

	-- Grey dust out of an empty hole.
	local dust = newEmitter("Dust", Sprites.PUFF, anchor)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.SpreadAngle = Vector2.new(50, 50)
	dust.Lifetime = NumberRange.new(0.8, 1.2)
	dust.Speed = NumberRange.new(5, 11)
	dust.Drag = 3
	dust.Acceleration = Vector3.new(0, 3, 0)
	dust.Size = numbers({ 0, 1.6, 1, 4.6 })
	dust.Transparency = numbers({ 0, 0.3, 0.6, 0.55, 1, 1 })
	dust.Rotation = NumberRange.new(0, 360)
	dust.Color = ColorSequence.new(Color3.fromRGB(150, 140, 128))
	dust.LightInfluence = 1
	bursts.Dust = dust
end

-- The Gold's layers (VFX.md 30, 51, 68 in the coins' amber).
local function buildGold(anchor: Attachment, bursts: { [string]: ParticleEmitter })
	local core = newEmitter("Core", Sprites.BLOCK, anchor)
	core.Lifetime = NumberRange.new(0.1, 0.12)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 6, 1, 0 })
	core.Color = colors(WHITE, Gold.Pale, Gold.Hue)
	core.LightEmission = 1
	core.Brightness = 2
	bursts.Core = core

	local bars = newEmitter("Bars", Sprites.BLOCK, anchor)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.Squash = numbers({ 0, -3.8, 1, -3.8 })
	bars.Lifetime = NumberRange.new(0.045, 0.07)
	bars.Speed = NumberRange.new(80, 130)
	bars.Drag = 14
	bars.Size = numbers({ 0, 1.2, 1, 0.8 })
	bars.Color = colors(WHITE, Gold.Pale, Gold.Hue)
	bars.LightEmission = 1
	bars.Brightness = 2
	bursts.Bars = bars

	local afterglow = newEmitter("Afterglow", Sprites.SOFT, anchor)
	afterglow.Lifetime = NumberRange.new(0.45, 0.55)
	afterglow.Speed = NumberRange.new(0)
	afterglow.Size = numbers({ 0, 10, 1, 18 })
	afterglow.Transparency = numbers({ 0, 0.45, 1, 1 })
	afterglow.Color = colors(Gold.Pale, Gold.Hue, Gold.Deep)
	afterglow.LightEmission = 1
	afterglow.ZOffset = -0.5
	bursts.Afterglow = afterglow

	-- Shafts of light out of the dirt or the chest's mouth, upward: they open, hold and die where they stop.
	local rays = newEmitter("Rays", Sprites.BLOCK, anchor)
	rays.Orientation = Enum.ParticleOrientation.VelocityParallel
	rays.EmissionDirection = Enum.NormalId.Top
	rays.SpreadAngle = Vector2.new(70, 70)
	rays.Squash = numbers({ 0, -2.8, 1, -2.8 })
	rays.Lifetime = NumberRange.new(0.18, 0.28)
	rays.Speed = NumberRange.new(30, 48)
	rays.Drag = 9
	rays.Size = numbers({ 0, 1.1, 1, 0.5 })
	rays.Transparency = numbers({ 0, 0.25, 1, 1 })
	rays.Color = colors(Gold.Pale, Gold.Hue)
	rays.LightEmission = 1
	rays.Brightness = 2
	bursts.Rays = rays

	-- Big pixels thrown past the edge that go off there after the heart is gone.
	local pops = newEmitter("Pops", Sprites.BLOCK, anchor)
	pops.EmissionDirection = Enum.NormalId.Top
	pops.SpreadAngle = Vector2.new(80, 80)
	pops.Lifetime = NumberRange.new(0.55, 0.8)
	pops.Speed = NumberRange.new(36, 60)
	pops.Drag = 5
	pops.Size = numbers({ 0, 0, 0.39, 0, 0.4, 2.2, 0.7, 1.2, 1, 0 })
	pops.Color = colors(WHITE, Gold.Hue, Gold.Deep)
	pops.LightEmission = 0.5
	pops.Brightness = 1.4
	bursts.Pops = pops

	-- A twinkle left hanging and drifting up.
	local glints = newEmitter("Glints", Sprites.BLOCK, anchor)
	glints.Lifetime = NumberRange.new(0.7, 1.3)
	glints.Speed = NumberRange.new(8, 22)
	glints.Drag = 3
	glints.Acceleration = Vector3.new(0, 5, 0)
	glints.Size = numbers({ 0, 0.7, 1, 0.7 })
	glints.Transparency = numbers({ 0, 0, 0.2, 0.7, 0.4, 0, 0.6, 0.8, 0.8, 0.1, 1, 1 })
	glints.Color = colors(Gold.Pale, Gold.Hue)
	glints.LightEmission = 1
	glints.Brightness = 1.5
	bursts.Glints = glints

	-- The sparkle over a mound still to dig: one slow glint rising off its top now and then.
	local sparkle = newEmitter("Sparkle", Sprites.BLOCK, anchor)
	sparkle.EmissionDirection = Enum.NormalId.Top
	sparkle.SpreadAngle = Vector2.new(30, 30)
	sparkle.Lifetime = NumberRange.new(0.9, 1.4)
	sparkle.Speed = NumberRange.new(2, 4)
	sparkle.Size = numbers({ 0, 0, 0.2, 0.6, 0.7, 0.5, 1, 0 })
	sparkle.Transparency = numbers({ 0, 0, 0.3, 0.6, 0.5, 0, 0.75, 0.7, 1, 0.2 })
	sparkle.Color = colors(Gold.Pale, Gold.Hue, Gold.Deep)
	sparkle.LightEmission = 1
	sparkle.Brightness = 1.5
	bursts.Sparkle = sparkle

	-- The pop's square ring, gold, most of its growth in its first quarter.
	local goldRing = newEmitter("GoldRing", Sprites.FATFRAME, anchor)
	goldRing.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	goldRing.EmissionDirection = Enum.NormalId.Top
	goldRing.SpreadAngle = Vector2.zero
	goldRing.Speed = NumberRange.new(0.01)
	goldRing.Lifetime = NumberRange.new(0.38, 0.42)
	-- Half see-through and about the mound's size: solid and 18 across it flooded the floor yellow (the first film).
	goldRing.Size = numbers({ 0, 1, 0.25, 10, 1, 13 })
	goldRing.Transparency = numbers({ 0, 0.3, 0.6, 0.6, 1, 1 })
	-- A fat ring is a solid shape: half light in the deep tone, or over a bright floor it burns white.
	goldRing.Color = colors(Gold.Hue, Gold.Deep)
	goldRing.LightEmission = 0.5
	goldRing.Brightness = 1.3
	bursts.GoldRing = goldRing
end

local function kitOf(): TKit
	local found = kit
	if found then return found end
	local anchor = burstHost.New("HuntBursts")
	local bursts: { [string]: ParticleEmitter } = {}
	buildDirt(anchor, bursts)
	buildGold(anchor, bursts)
	local made = { Anchor = anchor, Bursts = bursts }
	kit = made
	return made
end

local function emit(name: string, count: number, at: Vector3)
	local made = kitOf()
	local emitter = made.Bursts[name]
	if not emitter or count <= 0 then return end
	burstHost.PlaceAt(made.Anchor, at)
	fxBudget.Emit(emitter, count, at)
end

local function emitAll(layers: { [string]: number }, at: Vector3)
	for name, count in layers do
		emit(name, count, at)
	end
end

-- Stud bricks of dirt, built once, narrowest first (thrownPieces' templates).
local function bricks(): { BasePart }
	if #brickTemplates > 0 then return brickTemplates end
	for i, size in { Vector3.new(1, 0.6, 1), Vector3.new(1.6, 0.8, 1.2), Vector3.new(2, 1, 2) } do
		local brick = Instance.new("Part")
		brick.Name = `Brick{i}`
		brick.Size = size
		brick.Material = Enum.Material.SmoothPlastic
		brick.TopSurface = Enum.SurfaceType.Studs
		brick.BottomSurface = Enum.SurfaceType.Inlet
		brick.Anchored = true
		brick.CanCollide = false
		brick.CanQuery = false
		brick.CanTouch = false
		brick.CastShadow = false
		brickTemplates[i] = brick
	end
	return brickTemplates
end

local function throwBricks(feet: Vector3, from: Vector3, count: number, palette: { Color3 })
	local templates = bricks()
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - from).Magnitude else 0
	for _ = 1, thrownPieces.Allowed(pieces, count, distance) do
		local turn = random:NextNumber(-math.pi, math.pi)
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		thrownPieces.Throw(
			pieces,
			templates[random:NextInteger(1, #templates)],
			palette[random:NextInteger(1, #palette)],
			from + out * random:NextNumber(0, 1.5),
			out * random:NextNumber(Tune.BRICK_OUT.Min, Tune.BRICK_OUT.Max)
				+ UP * random:NextNumber(Tune.BRICK_LIFT.Min, Tune.BRICK_LIFT.Max),
			feet.Y
		)
	end
end

-- ============================== Its moments

-- A mound rising at `feet`: its dirt thrown up round its foot.
function huntFx.Rise(feet: Vector3)
	emitAll(Tune.RISE, feet + UP * 0.3)
end

-- A blow on a mound at `at`.
function huntFx.Hit(at: Vector3)
	emitAll(Tune.HIT, at)
end

-- A step of a mound standing at `feet` blown off its `top`, its bricks in `palette`; `hasChest`: the gold light
-- leaking out of it.
function huntFx.Step(feet: Vector3, top: Vector3, palette: { Color3 }, hasChest: boolean)
	emitAll(Tune.STEP, top)
	throwBricks(feet, top, Tune.STEP_BRICKS, palette)
	if hasChest then emitAll(Tune.LEAK, top) end
end

-- Gold light out of a mound's `top` (a chest rising a step under it).
function huntFx.Leak(top: Vector3)
	emitAll(Tune.LEAK, top)
end

-- A mound at `feet` dug out, from `middle` up: its last dirt every way, and with a chest the light bursting out, or an
-- empty hole's grey dust.
function huntFx.Dug(feet: Vector3, middle: Vector3, palette: { Color3 }, hasChest: boolean)
	emitAll(Tune.DUG, feet + UP * 0.4)
	emitAll(Tune.STEP, middle)
	throwBricks(feet, middle, Tune.DUG_BRICKS, palette)
	emitAll(if hasChest then Tune.DUG_GOLD else Tune.EMPTY, middle)
end

-- A chest bursting out of its mound at `feet`: its shockwave along the floor.
function huntFx.Shock(feet: Vector3)
	emitAll(Tune.SHOCK, feet + UP * 0.4)
end

-- A chest rising a step at `feet`: dirt pushed out round it.
function huntFx.Nudge(feet: Vector3)
	emitAll(Tune.NUDGE, feet + UP * 0.5)
end

-- The chest's pop at its `mouth`.
function huntFx.Open(mouth: Vector3)
	emitAll(Tune.OPEN, mouth)
end

-- A mound sinking at `feet`.
function huntFx.SinkPuff(feet: Vector3)
	emitAll(Tune.SINK, feet + UP * 0.5)
end

-- A blow from too far refused on a mound at `feet`, `size` its aim box, from the player at `from` (reachFx.Dud).
function huntFx.Dud(feet: Vector3, size: Vector3, from: Vector3, aimOnBody: Vector3?)
	reachFx.Dud(reachKit, feet, size, from, aimOnBody)
end

-- The edge of a mound's reach round its `feet`, on the stretch nearest the player at `from`.
function huntFx.Reach(feet: Vector3, from: Vector3)
	reachFx.Edge(reachKit, feet, from)
end

-- One glint off a mound's `top`.
function huntFx.Sparkle(top: Vector3)
	emit("Sparkle", Tune.SPARKLE, top)
end

-- A gold light for a chest, off until lit: its range is fixed, its brightness the caller's.
function huntFx.NewLight(parent: Instance): PointLight
	local light = Instance.new("PointLight")
	light.Range = Tune.LIGHT_RANGE
	light.Brightness = 0
	light.Color = Gold.Hue
	light.Shadows = false
	light.Enabled = false
	light.Parent = parent
	return light
end

-- Once a frame, at `scale` (the match's clock): its particles and its bricks.
function huntFx.StepFrame(scale: number)
	scaledEmitters.Set(particles, scale)
	thrownPieces.Step(pieces, scale)
	reachFx.Step(reachKit, scale)
end

return huntFx
