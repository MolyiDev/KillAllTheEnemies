-- The Cursed Totem's look (EventsController.Totem, EventsService/Kinds/Totem), in the house look (VFX.md 30, 51, 68) in
-- the curse's own ramp (pale pink, crimson, a deep red, what it cools to): its fall's warning (the enemies' floor
-- warning: the hitbox), the trail it falls on, its landing (the Gargoyle statue's slam, painted the curse's colour,
-- with its own heart, bars and soot), the light and wisps it stands in, the breath it draws before each raise, the
-- pulse and bolts of a raise and the burst each body comes up in, the magic circle it stands in, its hits and cracks,
-- its breaking and its sinking. Built in code from
-- the house sprites, no place instance: `Assets/effects/totem` films it through this module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local floorWarning = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorWarning)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local fxPaint = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxPaint)
local gargoyleFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.gargoyleFx)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local totemFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
	PUFF = "rbxassetid://137289777881204",
})

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis

-- The curse's ramp: pale light, its hue, a deep tone and what it cools to (VFX.md 68: ramps that end dark). Its hue is
-- the model's glow (Assets/models/Events/CursedTotem, crimson: the user's pick of 2026-12-10), the ground warnings'
-- pink-red a step toward red; pale, hue and deep are the model's light, base and shadow.
local Ramp = table.freeze({
	Pale = Color3.fromRGB(255, 211, 218),
	Hue = Color3.fromRGB(255, 47, 98),
	Deep = Color3.fromRGB(176, 0, 60),
	Cool = Color3.fromRGB(70, 6, 28),
	-- Soot: dark, unlit, a little of the hue in it.
	Soot = Color3.fromRGB(48, 26, 34),
})
totemFx.HUE = Ramp.Hue
totemFx.PALE = Ramp.Pale
totemFx.DEEP = Ramp.Deep

-- The enemies' own warning colour (TelegraphController's COLOR): its landing is a monster's blow on the players.
-- selene: allow(roblox_incorrect_color3_new_bounds)
local WARNING = Color3.new(1.5, 0.18, 0.65)
-- Its magic circle's colours: a Texture's Color3 above 1 brightens it (doomRayFx's seals), so it glows under the bloom.
-- selene: allow(roblox_incorrect_color3_new_bounds)
local CIRCLE_GLOW = Color3.new(2.3, 0.42, 0.88)
-- selene: allow(roblox_incorrect_color3_new_bounds)
local CIRCLE_INNER_GLOW = Color3.new(1.5, 0.12, 0.5)
-- selene: allow(roblox_incorrect_color3_new_bounds)
local CIRCLE_HOT = Color3.new(2.2, 1.5, 1.7)

local Tune = table.freeze({
	-- Its middle and its top (the crystal floating over its skull) over its feet, for a body 18 studs tall
	-- (CursedTotem's CollisionSize).
	MIDDLE_UP = 9,
	TOP_UP = 16.2,
	-- The volume its wisps and motes are born in round it, and its light.
	CARRIER_SIZE = Vector3.new(6.5, 16, 6.5),
	LIGHT_RANGE = 26,
	LIGHT_REST = 0.2,
	LIGHT_CHARGED = 0.35,
	-- Its landing: the statue's slam at this reach, the floor broken this far round and this many of its bricks thrown;
	-- its own layers at the base.
	LAND_CRATER = 10,
	LAND_BRICKS = 18,
	LAND = table.freeze({ Core = 1, Bars = 5, Rays = 14, Shade = 10, Soot = 8, Glints = 10 }),
	-- Its breaking: the slam bigger, and its own layers at its middle.
	BREAK_REACH = 16,
	BREAK_CRATER = 12,
	BREAK_BRICKS = 24,
	BREAK = table.freeze({
		Core = 1,
		Afterglow = 1,
		Bars = 6,
		Rays = 16,
		Molten = 9,
		Shade = 12,
		Geyser = 30,
		Pops = 7,
		Glints = 18,
		Soot = 10,
	}),
	-- The chunks of it thrown as it breaks: this many, from along its height, out at OUT and up at LIFT studs a second.
	CHUNKS = 20,
	CHUNK_OUT = NumberRange.new(12, 26),
	CHUNK_LIFT = NumberRange.new(16, 34),
	-- A raise's pulse at its top, and its square ring on the floor reaching RING_REACH.
	PULSE = table.freeze({ Core = 1, Rays = 10, Glints = 8 }),
	-- The breath it draws before a raise: pixels pulled into its top from a ball this big round it, this many a tick.
	GATHER_BALL = 12,
	GATHER = 3,
	-- A body coming up round it: its burst on the floor where it comes up.
	RISEN = table.freeze({ Core = 1, Shade = 5, Soot = 4, Glints = 4, Geyser = 8 }),
	-- A hit on it, and a crack at each quarter of its health gone.
	HIT = table.freeze({ Glints = 2 }),
	CRACK = table.freeze({ Core = 1, Rays = 8, Shade = 6, Glints = 8, Soot = 4 }),
	CRACK_CHUNKS = 4,
	-- One of its monsters going (killed, or crumbling with it): the curse let out of it.
	CURSE_POP = table.freeze({ Core = 1, Shade = 3, Glints = 4 }),
	-- Its sinking: the floor broken round it for as long, puffs of its floor thrown over the rim.
	SINK_CRATER = 8,
	SINK_PUFFS = 5,
	-- Its bolts: a raise throws one at each body, flying this long on an arc this high.
	BOLT_SECONDS = 0.24,
	BOLT_ARC = 5,
	BOLTS = 16,
	BOLT_SIZE = Vector3.new(0.7, 0.7, 0.7),
	-- The trail it falls on.
	TRAIL_WIDTH = 3.6,
	-- The magic circle it stands in (the Eye Book's seal): OUTER studs across (its monsters come up inside it:
	-- EventsService/Kinds/Totem's RAISE_MAX_STUDS), an inner one INNER across turning the other way at INNER_SPIN
	-- times, SPIN degrees a second at rest and SPIN_CHARGED times that before a raise, UP over the floor. See-through
	-- REST_CLEAR at rest (INNER_CLEAR the inner), down to CHARGED_CLEAR before a raise: it brightens, it never blinks.
	CIRCLE_OUTER = 30,
	CIRCLE_INNER = 15,
	-- A soft pool of its light under it, POOL times the circle across: the ground reads cursed from a player's height,
	-- where the circle's lines are seen edge on. See-through POOL_CLEAR at rest, POOL_CHARGED_CLEAR before a raise.
	CIRCLE_POOL = 1.15,
	CIRCLE_POOL_CLEAR = 0.72,
	CIRCLE_POOL_CHARGED_CLEAR = 0.5,
	CIRCLE_SPIN = 10,
	CIRCLE_SPIN_CHARGED = 4,
	CIRCLE_INNER_SPIN = 1.8,
	CIRCLE_UP = 0.12,
	CIRCLE_REST_CLEAR = 0.2,
	CIRCLE_INNER_CLEAR = 0.4,
	CIRCLE_CHARGED_CLEAR = 0.08,
	-- It opens this long after the slam, this much too big and white-hot, settling over OPEN_SECONDS, its heat gone over
	-- HOT_SECONDS.
	CIRCLE_OPEN_DELAY = 0.1,
	CIRCLE_OPEN_SCALE = 1.35,
	CIRCLE_OPEN_SECONDS = 0.35,
	CIRCLE_HOT_SECONDS = 0.7,
	-- It fades in over SHOW_SECONDS. A raise swells it this much and heats it this much (of white-hot), easing back at
	-- PULSE_DECAY a second; its pool heats half as much (its whole face is lit, the circle's lines are thin).
	CIRCLE_SHOW_SECONDS = 0.06,
	CIRCLE_PULSE_SWELL = 0.08,
	CIRCLE_PULSE_HEAT = 0.6,
	CIRCLE_PULSE_DECAY = 4,
	-- Broken: it flares out this much bigger over FLARE_SECONDS. Gone: it fades over FADE_SECONDS, shrinking by SHRINK.
	CIRCLE_FLARE = 0.4,
	CIRCLE_FLARE_SECONDS = 0.45,
	CIRCLE_FADE_SECONDS = 0.35,
	CIRCLE_SHRINK = 0.25,
	-- Runes lifting off its rim (the outer RIM of its radius in): this many a second at rest and before a raise, and
	-- thrown at a raise and as it breaks.
	RUNES_RIM = 0.78,
	RUNES_REST = 5,
	RUNES_CHARGED = 16,
	RUNES_RAISE = 10,
	RUNES_BREAK = 24,
	-- Its floor, looked for this far over and under its feet.
	FLOOR_LOOK = 4,
	FLOOR_DEPTH = 12,
	DEFAULT_FLOOR = Color3.fromRGB(120, 120, 120),
	DIRT_SHADE = 0.72,
	SLABS = 32,
	PIECES = 40,
})

totemFx.MIDDLE_UP = Tune.MIDDLE_UP
totemFx.TOP_UP = Tune.TOP_UP
-- Its magic circle's picture and the runes lifting off it: the Eye Book's (Assets/effects/eyebook/images.json), white,
-- tinted here. A preview names its own files before the first draw.
totemFx.SEAL = "rbxassetid://104304356944629"
totemFx.RUNES = "rbxassetid://123893073605945"

-- The statue's slam moved from its amber to the curse (fxPaint), fading to the deep tone along each particle's life.
local paint = fxPaint.Of(gargoyleFx.AMBER, Ramp.Hue, Ramp.Deep)

-- One of its circles: a flat unseen part with the picture on its top, and what it was last given (a property write is
-- an engine call).
type TSeal = {
	Part: Part,
	Face: Texture,
	IsShown: boolean,
	Frame: CFrame,
	Across: number,
	Clear: number,
	Color: Color3,
}
-- (The pool is a seal drawn with the soft sprite.)

-- The circle it stands in: where, how far it has turned (radians), the time on its clock (Step) it opened at (later
-- than now while it waits for the slam), the charge toward a raise, a raise's pulse (1, easing to 0), and once it is
-- going the time it started to and whether it flares out (broken) or fades. Its runes ride a flat ring at its rim.
type TCircle = {
	Outer: TSeal,
	Inner: TSeal,
	Pool: TSeal,
	Rim: BasePart,
	Runes: ParticleEmitter,
	RunesRate: number,
	Feet: Vector3,
	IsOpen: boolean,
	OpenedAt: number,
	Turn: number,
	Charge: number,
	Pulse: number,
	ClosedAt: number?,
	IsFlare: boolean,
	CloseSeconds: number,
}

type TBolt = { Part: BasePart, Trail: Trail, From: Vector3, To: Vector3, Age: number, IsFlying: boolean }

type TKit = {
	Anchor: Attachment,
	Bursts: { [string]: ParticleEmitter },
	-- Rides its body: wisps and motes born round it, and its light.
	Carrier: BasePart,
	Running: { ParticleEmitter },
	Light: PointLight,
	-- A ball round its top the breath is pulled in from.
	Gather: BasePart,
	GatherEmitter: ParticleEmitter,
}

local kit: TKit? = nil
local circle: TCircle? = nil
local slabs = brokenFloor.NewPool("TotemSlabs", Tune.SLABS)
local pieces = thrownPieces.NewPool("TotemPieces", Tune.PIECES)
pieces.Landed = thrownPieces.BrickLanded
local chunkTemplates: { BasePart } = {}
local bolts: { TBolt } = {}
local folder: Folder? = nil
local random = Random.new()
local lastStepAt = -1
local isRunning = false
-- Its own clock (seconds at the match's scale, Step) and every emitter it made, run at that scale: a stopped match
-- holds its circle, its warning's flash and every particle it threw where they are.
local clock = 0
local particles = scaledEmitters.New()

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

local function newPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- Where its parts live: outside Workspace.Arena (nothing aims at or lands on them).
function totemFx.Folder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "TotemFx"
	made.Parent = Workspace
	folder = made
	return made
end

-- Every burst layer (VFX.md 30's, 51's glow and 68's forms in the curse's ramp) on one world anchor.
local function buildBursts(anchor: Attachment): { [string]: ParticleEmitter }
	local bursts: { [string]: ParticleEmitter } = {}

	-- The white-hot heart, biggest on its first frame.
	local core = newEmitter("Core", Sprites.BLOCK, anchor)
	core.Lifetime = NumberRange.new(0.1, 0.12)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 7, 1, 0 })
	core.Color = colors(WHITE, Ramp.Pale, Ramp.Hue)
	core.LightEmission = 1
	core.Brightness = 2
	bursts.Core = core

	-- The first frame's own picture: a few very long thin bars, gone in a few frames (VFX.md 68, 5).
	local bars = newEmitter("Bars", Sprites.BLOCK, anchor)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.Squash = numbers({ 0, -3.8, 1, -3.8 })
	bars.Lifetime = NumberRange.new(0.045, 0.07)
	bars.Speed = NumberRange.new(90, 150)
	bars.Drag = 14
	bars.Size = numbers({ 0, 1.3, 1, 0.9 })
	bars.Color = colors(WHITE, Ramp.Pale, Ramp.Hue)
	bars.LightEmission = 1
	bars.Brightness = 2
	bursts.Bars = bars

	-- The light it stands in after the flash, behind the rest.
	local afterglow = newEmitter("Afterglow", Sprites.SOFT, anchor)
	afterglow.Lifetime = NumberRange.new(0.45, 0.55)
	afterglow.Speed = NumberRange.new(0)
	afterglow.Size = numbers({ 0, 14, 1, 24 })
	afterglow.Transparency = numbers({ 0, 0.4, 1, 1 })
	afterglow.Color = colors(Ramp.Pale, Ramp.Hue, Ramp.Deep)
	afterglow.LightEmission = 1
	afterglow.ZOffset = -0.5
	bursts.Afterglow = afterglow

	-- Bars of light thrown every way: they open, hold and die where they stop.
	local rays = newEmitter("Rays", Sprites.BLOCK, anchor)
	rays.Orientation = Enum.ParticleOrientation.VelocityParallel
	rays.Squash = numbers({ 0, -2.8, 1, -2.8 })
	rays.Lifetime = NumberRange.new(0.16, 0.26)
	rays.Speed = NumberRange.new(34, 52)
	rays.Drag = 9
	rays.Size = numbers({ 0, 1.2, 1, 0.6 })
	rays.Transparency = numbers({ 0, 0.3, 1, 1 })
	rays.Color = colors(Ramp.Pale, Ramp.Hue)
	rays.LightEmission = 1
	rays.Brightness = 2
	bursts.Rays = rays

	-- A third of the pixels in the deep tone, unlit: the dark among the bright, hanging where the drag stops them.
	local shade = newEmitter("Shade", Sprites.BLOCK, anchor)
	shade.Lifetime = NumberRange.new(0.4, 0.65)
	shade.Speed = NumberRange.new(22, 40)
	shade.Drag = 9
	shade.Size = numbers({ 0, 1.1, 0.2, 1.5, 0.75, 1, 1, 0 })
	shade.Color = colors(Ramp.Deep, Ramp.Cool)
	shade.LightEmission = 0
	shade.Brightness = 1
	bursts.Shade = shade

	-- Big slow pixels at the heart, cooling to dark: the blast's body.
	local molten = newEmitter("Molten", Sprites.BLOCK, anchor)
	molten.Lifetime = NumberRange.new(0.5, 0.8)
	molten.Speed = NumberRange.new(4, 10)
	molten.Drag = 3
	molten.Size = numbers({ 0, 1.5, 0.3, 2.9, 1, 0 })
	molten.Color = colors(WHITE, Ramp.Hue, Ramp.Deep, Ramp.Cool)
	molten.LightEmission = 0.5
	molten.Brightness = 1.4
	bursts.Molten = molten

	-- The curse let out of it, shooting up in a column, hanging and cooling as it falls.
	local geyser = newEmitter("Geyser", Sprites.BLOCK, anchor)
	geyser.EmissionDirection = Enum.NormalId.Top
	geyser.SpreadAngle = Vector2.new(16, 16)
	geyser.Lifetime = NumberRange.new(0.8, 1.2)
	geyser.Speed = NumberRange.new(45, 78)
	geyser.Drag = 2.6
	geyser.Acceleration = Vector3.new(0, -30, 0)
	geyser.Size = numbers({ 0, 0.4, 0.15, 1.1, 0.5, 0.9, 1, 0 })
	geyser.Color = colors(Ramp.Pale, Ramp.Hue, Ramp.Deep, Ramp.Cool)
	geyser.LightEmission = 0.5
	geyser.Brightness = 1.4
	bursts.Geyser = geyser

	-- Big pixels thrown past the edge that go off there after the heart is gone.
	local pops = newEmitter("Pops", Sprites.BLOCK, anchor)
	pops.Lifetime = NumberRange.new(0.55, 0.8)
	pops.Speed = NumberRange.new(45, 70)
	pops.Drag = 5
	pops.Size = numbers({ 0, 0, 0.39, 0, 0.4, 2.6, 0.7, 1.4, 1, 0 })
	pops.Color = colors(WHITE, Ramp.Hue, Ramp.Deep)
	pops.LightEmission = 0.5
	pops.Brightness = 1.4
	bursts.Pops = pops

	-- A twinkle left after.
	local glints = newEmitter("Glints", Sprites.BLOCK, anchor)
	glints.Lifetime = NumberRange.new(0.7, 1.2)
	glints.Speed = NumberRange.new(12, 28)
	glints.Drag = 3
	glints.Acceleration = Vector3.new(0, 4, 0)
	glints.Size = numbers({ 0, 0.8, 1, 0.8 })
	glints.Transparency = numbers({ 0, 0, 0.2, 0.7, 0.4, 0, 0.6, 0.8, 0.8, 0.1, 1, 1 })
	glints.Color = colors(Ramp.Pale, Ramp.Hue)
	glints.LightEmission = 1
	glints.Brightness = 1.5
	bursts.Glints = glints

	-- Dark soot rolling up out of it: puffs, not light.
	local soot = newEmitter("Soot", Sprites.PUFF, anchor)
	soot.Lifetime = NumberRange.new(0.7, 1.1)
	soot.Speed = NumberRange.new(6, 14)
	soot.Drag = 3
	soot.Acceleration = Vector3.new(0, 5, 0)
	soot.Size = numbers({ 0, 1.6, 1, 4.2 })
	soot.Transparency = numbers({ 0, 0.35, 0.6, 0.55, 1, 1 })
	soot.Rotation = NumberRange.new(0, 360)
	soot.Color = ColorSequence.new(Ramp.Soot)
	soot.LightEmission = 0
	bursts.Soot = soot

	-- One square ring flat on the floor, most of its growth in its first quarter (a raise's pulse).
	local ring = newEmitter("Ring", Sprites.FATFRAME, anchor)
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Top
	ring.SpreadAngle = Vector2.zero
	ring.Speed = NumberRange.new(0.01)
	ring.Lifetime = NumberRange.new(0.38, 0.42)
	ring.Size = numbers({ 0, 1, 0.25, 15, 1, 21 })
	ring.Transparency = numbers({ 0, 0, 0.6, 0.4, 1, 1 })
	-- A fat ring is a solid shape: half light in the deep tone, or over a bright floor it burns white.
	ring.Color = colors(Ramp.Hue, Ramp.Deep)
	ring.LightEmission = 0.5
	ring.Brightness = 1.3
	bursts.Ring = ring

	-- The ring a body comes up in: small, the same look.
	local small = ring:Clone()
	small.Name = "SmallRing"
	small.Lifetime = NumberRange.new(0.26, 0.3)
	small.Size = numbers({ 0, 0.6, 0.25, 4.5, 1, 6 })
	small.Parent = anchor
	scaledEmitters.Add(particles, small)
	bursts.SmallRing = small

	-- Its floor thrown up as it sinks: soft puffs in the floor's colour (set per sinking).
	local dirt = newEmitter("Dirt", Sprites.PUFF, anchor)
	dirt.Lifetime = NumberRange.new(0.5, 0.8)
	dirt.Speed = NumberRange.new(9, 15)
	dirt.EmissionDirection = Enum.NormalId.Top
	dirt.SpreadAngle = Vector2.new(70, 70)
	dirt.Drag = 4
	dirt.Acceleration = Vector3.new(0, -6, 0)
	dirt.Size = numbers({ 0, 1, 1, 2.8 })
	dirt.Transparency = numbers({ 0, 0.2, 1, 1 })
	dirt.Rotation = NumberRange.new(0, 360)
	dirt.LightEmission = 0
	bursts.Dirt = dirt

	return bursts
end

local function buildKit(): TKit
	local anchor = burstHost.New("TotemBursts")
	local bursts = buildBursts(anchor)

	local carrier = newPart("TotemCarrier", Tune.CARRIER_SIZE)
	-- Dark wisps of the curse rising off it, slow: a little smoke it stands in.
	local wisps = newEmitter("Wisps", Sprites.PUFF, carrier)
	wisps.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	wisps.EmissionDirection = Enum.NormalId.Top
	wisps.SpreadAngle = Vector2.new(25, 25)
	wisps.Rate = 7
	wisps.Lifetime = NumberRange.new(1.2, 1.8)
	wisps.Speed = NumberRange.new(2, 4)
	wisps.Acceleration = Vector3.new(0, 2, 0)
	wisps.Size = numbers({ 0, 1.2, 1, 3.4 })
	wisps.Transparency = numbers({ 0, 1, 0.25, 0.55, 1, 1 })
	wisps.Rotation = NumberRange.new(0, 360)
	wisps.RotSpeed = NumberRange.new(-20, 20)
	wisps.Color = colors(Ramp.Deep, Ramp.Soot)
	wisps.LightEmission = 0

	-- Motes of its light drifting up round it, flickering.
	local motes = newEmitter("Motes", Sprites.BLOCK, carrier)
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	motes.EmissionDirection = Enum.NormalId.Top
	motes.SpreadAngle = Vector2.new(20, 20)
	motes.Rate = 14
	motes.Lifetime = NumberRange.new(0.8, 1.3)
	motes.Speed = NumberRange.new(1.5, 4)
	motes.Size = numbers({ 0, 0, 0.2, 0.75, 0.7, 0.6, 1, 0 })
	motes.Transparency = numbers({ 0, 0, 0.3, 0.7, 0.5, 0, 0.75, 0.8, 1, 0.2 })
	motes.Color = colors(Ramp.Pale, Ramp.Hue, Ramp.Deep)
	motes.LightEmission = 1
	motes.Brightness = 1.5

	local light = Instance.new("PointLight")
	light.Range = Tune.LIGHT_RANGE
	light.Brightness = Tune.LIGHT_REST
	light.Color = Ramp.Hue
	light.Shadows = false
	light.Enabled = false
	light.Parent = carrier
	carrier.Parent = totemFx.Folder()

	-- The breath: pixels born on a ball round its top flying into it, locked to it (VFX.md 30: a delayed blow draws its
	-- breath), white-hot as they arrive.
	local gather = newPart("TotemGather", Vector3.one * Tune.GATHER_BALL)
	gather.Shape = Enum.PartType.Ball
	local gatherEmitter = newEmitter("Gather", Sprites.BLOCK, gather)
	gatherEmitter.Shape = Enum.ParticleEmitterShape.Sphere
	gatherEmitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	gatherEmitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	gatherEmitter.LockedToPart = true
	gatherEmitter.Speed = NumberRange.new(14, 18)
	-- Its life is the ball's radius over its speed: it dies as it reaches the middle.
	gatherEmitter.Lifetime = NumberRange.new(Tune.GATHER_BALL / 2 / 16)
	gatherEmitter.Size = numbers({ 0, 0.3, 0.6, 0.9, 1, 0.4 })
	gatherEmitter.Color = colors(Ramp.Deep, Ramp.Hue, WHITE)
	gatherEmitter.LightEmission = 1
	gatherEmitter.Brightness = 1.8
	gather.Parent = totemFx.Folder()

	return {
		Anchor = anchor,
		Bursts = bursts,
		Carrier = carrier,
		Running = { wisps, motes },
		Light = light,
		Gather = gather,
		GatherEmitter = gatherEmitter,
	}
end

local function kitOf(): TKit
	local found = kit
	if found then return found end
	local made = buildKit()
	kit = made
	return made
end

-- One burst of layer `name` at `at`.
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

-- The colour of the floor under `at` and the point on it, or the default and nil.
local function floorAt(at: Vector3): (Color3, Vector3?)
	local hit = sightCast(at + UP * Tune.FLOOR_LOOK, UP * -Tune.FLOOR_DEPTH)
	if not hit then return Tune.DEFAULT_FLOOR, nil end
	local part = hit.Instance
	return if part:IsA("BasePart") then part.Color else Tune.DEFAULT_FLOOR, hit.Position
end

-- ============================== The warning

export type TWarning = { Flat: floorWarning.TFlat, Age: number, LandedAt: number? }

-- Where it will land, `radius` out: the enemies' warning, one flat piece (no floor cut: the server's blow is a flat
-- circle round it).
function totemFx.NewWarning(radius: number): TWarning
	return {
		Flat = floorWarning.NewFlat("TotemLanding", ETelegraphs.Circle, radius, totemFx.Folder()),
		Age = 0,
		LandedAt = nil,
	}
end

-- One frame of it: `share` of its time gone, `left` seconds to go. Its outline pulses faster as it nears, its fill
-- grows to full as it lands and it heats over its last moment; once landed it flashes white-hot and fades. False once
-- it is done (FreeWarning it).
function totemFx.DrawWarning(warning: TWarning, at: Vector3, radius: number, share: number, left: number, dt: number)
	local frame = CFrame.new(at)
	local landedAt = warning.LandedAt
	if landedAt then
		local t = math.clamp((clock - landedAt) / floorWarning.Look.IMPACT_SECONDS, 0, 1)
		local swell, tint, clear = floorWarning.Impact(WARNING, t)
		floorWarning.DrawFlat(warning.Flat, frame, radius, 0, swell, tint, clear, 0, tint, 1)
		return t < 1
	end

	warning.Age += dt
	local heat = floorWarning.Heat(left)
	floorWarning.DrawFlat(
		warning.Flat,
		frame,
		radius,
		0,
		floorWarning.PopScale(warning.Age),
		floorWarning.Pulse(warning.Flat, WARNING, dt, floorWarning.PulseHz(share), heat),
		floorWarning.PopClear(warning.Age),
		share,
		floorWarning.FillTint(WARNING, heat),
		0
	)
	return true
end

function totemFx.WarningLanded(warning: TWarning)
	warning.LandedAt = clock
end

function totemFx.FreeWarning(warning: TWarning)
	floorWarning.FreeFlat(warning.Flat)
end

-- ============================== Its magic circle

local function newSeal(name: string, across: number, picture: string): TSeal
	local part = newPart(name, Vector3.new(across, 0.05, across))
	local face = Instance.new("Texture")
	face.Face = Enum.NormalId.Top
	face.Texture = picture
	face.StudsPerTileU, face.StudsPerTileV = across, across
	face.Transparency = 1
	face.Parent = part
	return {
		Part = part,
		Face = face,
		IsShown = false,
		Frame = CFrame.identity,
		Across = across,
		Clear = 1,
		Color = WHITE,
	}
end

-- The circle at `frame`, `size` studs across, `clear` see-through, in `color`; all clear, it is taken out of the world.
local function drawSeal(seal: TSeal, frame: CFrame, size: number, clear: number, color: Color3)
	local isShown = clear < 0.99
	if isShown ~= seal.IsShown then
		seal.IsShown = isShown
		seal.Part.Parent = if isShown then totemFx.Folder() else nil
	end
	if not isShown then return end

	-- One tile a face whatever its size: the picture never slides or repeats.
	if math.abs(size - seal.Across) > 0.02 then
		seal.Across = size
		seal.Part.Size = Vector3.new(size, 0.05, size)
		seal.Face.StudsPerTileU, seal.Face.StudsPerTileV = size, size
	end
	if math.abs(clear - seal.Clear) > 0.01 then
		seal.Clear = clear
		seal.Face.Transparency = clear
	end
	if color ~= seal.Color then
		seal.Color = color
		seal.Face.Color3 = color
	end
	if frame ~= seal.Frame then
		seal.Frame = frame
		seal.Part.CFrame = frame
	end
end

local function circleOf(): TCircle
	local found = circle
	if found then return found end

	-- Runes born on a flat ring at its rim (a disc's outer part), lifting and swelling in, one of four a rune.
	local across = Tune.CIRCLE_OUTER * 0.95
	local rim = newPart("TotemRim", Vector3.new(across, 0.2, across))
	local runes = newEmitter("Runes", totemFx.RUNES, rim)
	runes.Shape = Enum.ParticleEmitterShape.Disc
	runes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	runes.ShapePartial = Tune.RUNES_RIM
	runes.EmissionDirection = Enum.NormalId.Top
	runes.SpreadAngle = Vector2.new(8, 8)
	runes.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
	runes.FlipbookMode = Enum.ParticleFlipbookMode.Loop
	runes.FlipbookFramerate = NumberRange.new(0)
	runes.FlipbookStartRandom = true
	runes.Lifetime = NumberRange.new(1.1, 1.7)
	runes.Speed = NumberRange.new(1.5, 4)
	runes.Acceleration = Vector3.new(0, 2.5, 0)
	runes.Drag = 1
	runes.Size = numbers({ 0, 0.6, 0.15, 1.5, 0.8, 1.3, 1, 0 })
	runes.Transparency = numbers({ 0, 1, 0.12, 0, 0.85, 0.15, 1, 1 })
	-- White-hot only as it is born, then the curse's crimson, ending deep.
	runes.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Ramp.Pale),
		ColorSequenceKeypoint.new(0.12, Ramp.Hue),
		ColorSequenceKeypoint.new(0.7, Ramp.Hue),
		ColorSequenceKeypoint.new(1, Ramp.Deep),
	})
	runes.LightEmission = 1
	runes.Brightness = 1.7
	runes.Rate = Tune.RUNES_REST
	rim.Parent = totemFx.Folder()

	local made: TCircle = {
		Outer = newSeal("TotemCircle", Tune.CIRCLE_OUTER, totemFx.SEAL),
		Inner = newSeal("TotemCircleInner", Tune.CIRCLE_INNER, totemFx.SEAL),
		Pool = newSeal("TotemPool", Tune.CIRCLE_OUTER * Tune.CIRCLE_POOL, Sprites.SOFT),
		Rim = rim,
		Runes = runes,
		RunesRate = Tune.RUNES_REST,
		Feet = Vector3.zero,
		IsOpen = false,
		OpenedAt = 0,
		Turn = 0,
		Charge = 0,
		Pulse = 0,
		ClosedAt = nil,
		IsFlare = false,
		CloseSeconds = 1,
	}
	circle = made
	return made
end

local function openCircle(feet: Vector3, openedAt: number)
	local made = circleOf()
	made.Feet = feet
	made.IsOpen = true
	made.OpenedAt = openedAt
	made.Charge = 0
	made.Pulse = 0
	made.ClosedAt = nil
	made.Rim.CFrame = CFrame.new(feet + UP * Tune.CIRCLE_UP)
end

-- Going: flared out (broken) or faded over `seconds`. The newest asked wins, but a fade never cuts a flare short.
local function closeCircle(isFlare: boolean, seconds: number)
	local made = circle
	if not made or not made.IsOpen then return end
	if made.ClosedAt and made.IsFlare and not isFlare then return end
	made.ClosedAt = clock
	made.IsFlare = isFlare
	made.CloseSeconds = seconds
	made.Runes.Enabled = false
end

local function shutCircle(made: TCircle)
	made.IsOpen = false
	made.Runes.Enabled = false
	local frame = CFrame.new(made.Feet)
	drawSeal(made.Outer, frame, made.Outer.Across, 1, made.Outer.Color)
	drawSeal(made.Inner, frame, made.Inner.Across, 1, made.Inner.Color)
	drawSeal(made.Pool, frame, made.Pool.Across, 1, made.Pool.Color)
end

local function between(rest: number, charged: number, k: number): number
	return rest + (charged - rest) * k
end

-- One frame of it: opening (too big and white-hot, settling), turning faster and brighter toward a raise, swelling
-- at one, then flaring out or fading.
local function stepCircle(dt: number)
	local made = circle
	if not made or not made.IsOpen then return end
	local now = clock
	local since = now - made.OpenedAt
	-- The charge eased in: it gathers late, toward the raise.
	local charge = made.Charge * made.Charge
	made.Turn += math.rad(Tune.CIRCLE_SPIN) * between(1, Tune.CIRCLE_SPIN_CHARGED, charge) * dt
	made.Pulse *= math.exp(-Tune.CIRCLE_PULSE_DECAY * dt)
	if since < 0 then return end

	local settle = 1 - (1 - math.clamp(since / Tune.CIRCLE_OPEN_SECONDS, 0, 1)) ^ 3
	local scale = (Tune.CIRCLE_OPEN_SCALE + (1 - Tune.CIRCLE_OPEN_SCALE) * settle)
		* (1 + Tune.CIRCLE_PULSE_SWELL * made.Pulse)
	local hot = math.max(1 - math.clamp(since / Tune.CIRCLE_HOT_SECONDS, 0, 1), made.Pulse * Tune.CIRCLE_PULSE_HEAT)
	local shown = math.clamp(since / Tune.CIRCLE_SHOW_SECONDS, 0, 1)
	local closedAt = made.ClosedAt
	if closedAt then
		local u = math.clamp((now - closedAt) / made.CloseSeconds, 0, 1)
		if u >= 1 then
			shutCircle(made)
			return
		end
		if made.IsFlare then
			scale *= 1 + Tune.CIRCLE_FLARE * (1 - (1 - u) * (1 - u))
			hot = math.max(hot, 1 - u)
		else
			scale *= 1 - Tune.CIRCLE_SHRINK * u
		end
		shown *= 1 - u
	elseif not made.Runes.Enabled then
		made.Runes.Enabled = true
	end

	local rate = math.round(between(Tune.RUNES_REST, Tune.RUNES_CHARGED, charge))
	if rate ~= made.RunesRate then
		made.RunesRate = rate
		made.Runes.Rate = rate
	end
	local outerClear = between(Tune.CIRCLE_REST_CLEAR, Tune.CIRCLE_CHARGED_CLEAR, charge)
	local innerClear = between(Tune.CIRCLE_INNER_CLEAR, Tune.CIRCLE_CHARGED_CLEAR, charge)
	local poolClear = between(Tune.CIRCLE_POOL_CLEAR, Tune.CIRCLE_POOL_CHARGED_CLEAR, charge)
	local frame = CFrame.new(made.Feet + UP * Tune.CIRCLE_UP)
	-- The pool a hair under the circles, so their lines draw over it.
	drawSeal(
		made.Pool,
		frame - UP * 0.03,
		Tune.CIRCLE_OUTER * Tune.CIRCLE_POOL * scale,
		1 - (1 - poolClear) * shown,
		Ramp.Hue:Lerp(WHITE, hot * 0.5)
	)
	drawSeal(
		made.Outer,
		frame * CFrame.Angles(0, made.Turn, 0),
		Tune.CIRCLE_OUTER * scale,
		1 - (1 - outerClear) * shown,
		CIRCLE_GLOW:Lerp(CIRCLE_HOT, hot)
	)
	drawSeal(
		made.Inner,
		frame * CFrame.Angles(0, -made.Turn * Tune.CIRCLE_INNER_SPIN, 0),
		Tune.CIRCLE_INNER * scale,
		1 - (1 - innerClear) * shown,
		CIRCLE_INNER_GLOW:Lerp(CIRCLE_HOT, hot)
	)
end

-- ============================== Its moments

-- The trail it falls on: a solid ribbon behind it, thick and glowing, drawn only while it falls (VFX.md 69). Hung on
-- `root` (its model's heart).
function totemFx.NewTrail(root: BasePart): Trail
	local a = Instance.new("Attachment")
	a.Position = Vector3.new(-Tune.TRAIL_WIDTH / 2, Tune.MIDDLE_UP, 0)
	local b = Instance.new("Attachment")
	b.Position = Vector3.new(Tune.TRAIL_WIDTH / 2, Tune.MIDDLE_UP, 0)
	a.Parent, b.Parent = root, root
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.FaceCamera = true
	trail.Lifetime = 0.28
	trail.MinLength = 0.2
	trail.LightEmission = 1
	trail.Brightness = 2
	trail.Color = colors(WHITE, Ramp.Pale, Ramp.Hue, Ramp.Deep)
	trail.Transparency = numbers({ 0, 0, 0.6, 0.3, 1, 1 })
	trail.WidthScale = numbers({ 0, 1, 1, 0.2 })
	trail.Enabled = false
	trail.Parent = root
	return trail
end

-- Down at `feet`: the statue's slam in the curse's colour (its burst in beats, square ring, light, the floor broken
-- and its bricks thrown), and its own white-hot heart, first-frame bars, dark pixels and soot rolling out of the
-- crater.
function totemFx.Land(feet: Vector3, radius: number)
	gargoyleFx.Painted(paint, function()
		gargoyleFx.Blow(feet, radius, Tune.LAND_CRATER, Tune.LAND_BRICKS, Ramp.Hue)
	end)
	emitAll(Tune.LAND, feet + UP * 1.2)
	openCircle(feet, clock + Tune.CIRCLE_OPEN_DELAY)
end

-- Its wisps, motes, light and magic circle on its body standing at `feet` (the circle opened at rest if it never
-- landed here), or off with nil (the circle fading); `charge` (0 to 1) brightens the light and the circle toward a
-- raise. Written only as it changes, but for where it stands.
function totemFx.Stand(feet: Vector3?, charge: number)
	local made = kitOf()
	local isOn = feet ~= nil
	if isOn ~= isRunning then
		isRunning = isOn
		for _, emitter in made.Running do
			emitter.Enabled = isOn
		end
		made.Light.Enabled = isOn
	end
	if not feet then
		closeCircle(false, Tune.CIRCLE_FADE_SECONDS)
		return
	end
	local ring = circleOf()
	if not ring.IsOpen then openCircle(feet, clock - Tune.CIRCLE_HOT_SECONDS) end
	if not ring.ClosedAt then ring.Charge = charge end
	made.Carrier.CFrame = CFrame.new(feet + UP * Tune.MIDDLE_UP)
	local brightness = Tune.LIGHT_REST + (Tune.LIGHT_CHARGED - Tune.LIGHT_REST) * charge * charge
	if math.abs(made.Light.Brightness - brightness) > 0.02 then made.Light.Brightness = brightness end
end

-- The breath it draws before a raise: a few pixels pulled into its top at `feet`.
function totemFx.Gather(feet: Vector3)
	local made = kitOf()
	local top = feet + UP * Tune.TOP_UP
	made.Gather.CFrame = CFrame.new(top)
	fxBudget.Emit(made.GatherEmitter, Tune.GATHER, top)
end

local function newBolt(): TBolt
	local part = Instance.new("Part")
	part.Name = "TotemBolt"
	part.Size = Tune.BOLT_SIZE
	part.Material = Enum.Material.Neon
	part.Color = Ramp.Pale
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, 0.35, 0), Vector3.new(0, -0.35, 0)
	a.Parent, b.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.FaceCamera = true
	trail.Lifetime = 0.16
	trail.LightEmission = 1
	trail.Brightness = 2
	trail.Color = colors(WHITE, Ramp.Hue, Ramp.Deep)
	trail.WidthScale = numbers({ 0, 1, 1, 0 })
	trail.Enabled = false
	trail.Parent = part
	return { Part = part, Trail = trail, From = Vector3.zero, To = Vector3.zero, Age = 0, IsFlying = false }
end

-- A bolt of the curse thrown from its top at `feet` to `to`, on a low arc: a body comes up where it lands.
local function throwBolt(feet: Vector3, to: Vector3)
	local bolt: TBolt? = nil
	for _, candidate in bolts do
		if not candidate.IsFlying then
			bolt = candidate
			break
		end
	end
	if not bolt then
		if #bolts >= Tune.BOLTS then return end
		bolt = newBolt()
		bolts[#bolts + 1] = bolt
	end
	local thrown = bolt :: TBolt
	thrown.From = feet + UP * Tune.TOP_UP
	thrown.To = to + UP * 0.8
	thrown.Age = 0
	thrown.IsFlying = true
	thrown.Part.CFrame = CFrame.new(thrown.From)
	thrown.Part.Parent = totemFx.Folder()
	thrown.Trail:Clear()
	thrown.Trail.Enabled = true
end

-- A raise from its body at `feet`: a pulse at its top and a square ring out across the floor, and a bolt at each of
-- `spots` (where its bodies come up).
function totemFx.Raise(feet: Vector3, spots: { Vector3 })
	emitAll(Tune.PULSE, feet + UP * Tune.TOP_UP)
	emit("Ring", 1, feet + UP * 0.25)
	local ring = circle
	if ring and ring.IsOpen and not ring.ClosedAt then
		ring.Pulse = 1
		fxBudget.Emit(ring.Runes, Tune.RUNES_RAISE, feet)
	end
	for _, spot in spots do
		throwBolt(feet, spot)
	end
end

-- A body coming up at `feet`: the floor bursting open under it in the curse.
function totemFx.Risen(feet: Vector3)
	emitAll(Tune.RISEN, feet + UP * 0.6)
	emit("SmallRing", 1, feet + UP * 0.2)
end

-- A blow on it at `at` (the stud chips are its own: enemyImpacts).
function totemFx.Hit(at: Vector3)
	emitAll(Tune.HIT, at)
end

-- Stud chunks, of it or of its floor, built once, narrowest first (thrownPieces' and brokenFloor's templates).
local function chunks(): { BasePart }
	if #chunkTemplates > 0 then return chunkTemplates end
	for i, size in { Vector3.new(1.6, 1.2, 1.6), Vector3.new(2.4, 1.6, 2), Vector3.new(3, 2.4, 2.6) } do
		local chunk = Instance.new("Part")
		chunk.Name = `Chunk{i}`
		chunk.Size = size
		chunk.Material = Enum.Material.Slate
		chunk.TopSurface = Enum.SurfaceType.Studs
		chunk.BottomSurface = Enum.SurfaceType.Inlet
		chunk.Anchored = true
		chunk.CanCollide = false
		chunk.CanQuery = false
		chunk.CanTouch = false
		chunk.CastShadow = false
		chunkTemplates[i] = chunk
	end
	return chunkTemplates
end

-- `count` of its chunks thrown off it from `at` (on its body standing at `feet`), in `colorsOf`, born within `spread`
-- studs up or down of `at`.
local function throwChunks(feet: Vector3, at: Vector3, count: number, colorsOf: { Color3 }, spread: number)
	local templates = chunks()
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - at).Magnitude else 0
	for _ = 1, thrownPieces.Allowed(pieces, count, distance) do
		local turn = random:NextNumber(-math.pi, math.pi)
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local from = at + out * random:NextNumber(0, 1.2) + UP * random:NextNumber(-spread, spread)
		thrownPieces.Throw(
			pieces,
			templates[random:NextInteger(1, #templates)],
			colorsOf[random:NextInteger(1, #colorsOf)],
			from,
			out * random:NextNumber(Tune.CHUNK_OUT.Min, Tune.CHUNK_OUT.Max)
				+ UP * random:NextNumber(Tune.CHUNK_LIFT.Min, Tune.CHUNK_LIFT.Max),
			feet.Y
		)
	end
end

-- A quarter of its health gone at once: a crack bursting out of its middle, a few chunks of it thrown off.
function totemFx.Crack(feet: Vector3, colorsOf: { Color3 })
	local middle = feet + UP * Tune.MIDDLE_UP
	emitAll(Tune.CRACK, middle)
	throwChunks(feet, middle, Tune.CRACK_CHUNKS, colorsOf, 2)
end

-- Broken, standing at `feet`: the curse let out of it in one blast (a white-hot heart, first-frame bars, rays, a body
-- of big pixels, dark pixels and soot, a column shooting up, pops past its edge and a twinkle left), the statue's slam
-- bigger at its foot, and it flies apart into chunks of itself in `colorsOf`.
function totemFx.Break(feet: Vector3, colorsOf: { Color3 })
	local middle = feet + UP * Tune.MIDDLE_UP
	emitAll(Tune.BREAK, middle)
	gargoyleFx.Painted(paint, function()
		gargoyleFx.Blow(feet, Tune.BREAK_REACH, Tune.BREAK_CRATER, Tune.BREAK_BRICKS, Ramp.Hue)
	end)
	throwChunks(feet, middle, Tune.CHUNKS, colorsOf, Tune.MIDDLE_UP - 1)
	local ring = circle
	if ring and ring.IsOpen then fxBudget.Emit(ring.Runes, Tune.RUNES_BREAK, feet) end
	closeCircle(true, Tune.CIRCLE_FLARE_SECONDS)
end

-- Sinking where it stands at `feet` for `seconds`: its floor broken round it as long, and the dirt it throws (Dirt)
-- dyed to match.
function totemFx.StartSink(feet: Vector3, seconds: number)
	closeCircle(false, seconds)
	local color, floor = floorAt(feet)
	kitOf().Bursts.Dirt.Color = ColorSequence.new(color:Lerp(Color3.new(0, 0, 0), 1 - Tune.DIRT_SHADE))
	if not floor then return end
	brokenFloor.Crater(slabs, chunks(), floor, color, Tune.SINK_CRATER, seconds + 0.8, { Size = 0.6 })
end

-- One shove of its sinking at `feet`: its floor's dirt over the crater's rim and a few motes of the curse.
function totemFx.SinkPuff(feet: Vector3)
	local at = feet + UP * 1.4
	emit("Dirt", Tune.SINK_PUFFS, at)
	emit("Glints", 2, at)
end

-- One of its monsters going at `chest`: the curse let out of it.
function totemFx.CursePop(chest: Vector3)
	emitAll(Tune.CURSE_POP, chest)
end

-- ============================== The frame

local function stepBolts(dt: number, onLanded: (Vector3) -> ())
	for _, bolt in bolts do
		if not bolt.IsFlying then continue end
		bolt.Age += dt
		local share = math.min(bolt.Age / Tune.BOLT_SECONDS, 1)
		local at = bolt.From:Lerp(bolt.To, share) + UP * (Tune.BOLT_ARC * 4 * share * (1 - share))
		bolt.Part.CFrame = CFrame.new(at)
		if share < 1 then continue end
		bolt.IsFlying = false
		bolt.Trail.Enabled = false
		bolt.Part.Parent = nil
		onLanded(bolt.To - UP * 0.8)
	end
end

-- Once a frame, at `scale` (the match's clock): its own clock, its particles, its bolts, its pieces and floor, and the
-- statue's kit it borrows. `onLanded` hears each bolt land, with where.
function totemFx.Step(scale: number, onLanded: (Vector3) -> ())
	local now = os.clock()
	if lastStepAt < 0 then lastStepAt = now end
	local dt = math.min(now - lastStepAt, 1 / 20) * scale
	lastStepAt = now
	clock += dt
	scaledEmitters.Set(particles, scale)
	stepBolts(dt, onLanded)
	stepCircle(dt)
	thrownPieces.Step(pieces, scale)
	brokenFloor.Step(slabs, scale)
	gargoyleFx.Step(scale)
end

return totemFx
