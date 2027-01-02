-- The meteor shower's look (EventsController.Meteor, EventsService/Kinds/Meteor), in the house look (VFX.md 30, 51, 68)
-- in two ramps, fire and crystal: a meteor's floor warning (the enemies' own: the hitbox), the fire, sparks and black
-- smoke it trails across the sky and the light it throws on the floor as it comes, its landing (the Gargoyle statue's
-- slam painted in fire, its white-hot heart, first-frame bars, a fireball, a ring of dust out along the floor, a column
-- of smoke, embers, its plates (meteorPieces.BreakRock) with grit and hot chunks flung out, a crater of its own dark
-- rock round a scorched floor
-- with embers cooling in it), its crystal's sparkle as it grows, its hum as it stands (twinkles on its faces, a breath on
-- each beat of its shine, light drawn into it), the chips and glints of a blow, a step breaking off,
-- the shatter of one mined out, the burst of one whose fuse ran out (its own floor warning before it), a blow from too
-- far (reachFx: a dud of grey rock and its reach's edge in cyan) and the fizzle of one a boss took. Built in code from
-- the house sprites, no place instance: `Assets/effects/meteor` films it through this module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local builtAhead = require(script.Parent.Parent.Parent.GlobalClient.Utils.builtAhead)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local floorWarning = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorWarning)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local fxPaint = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxPaint)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local gargoyleFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.gargoyleFx)
local reachFx = require(script.Parent.reachFx)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local motorParts = require(script.Parent.Parent.Parent.GlobalClient.Utils.motorParts)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local meteorFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
	PUFF = "rbxassetid://137289777881204",
})

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis

-- Fire: pale, its hue, a deep tone, what it cools to (VFX.md 68: ramps that end dark), and its soot.
local Fire = table.freeze({
	Pale = Color3.fromRGB(255, 244, 196),
	Hue = Color3.fromRGB(255, 146, 36),
	Deep = Color3.fromRGB(222, 62, 14),
	Soot = Color3.fromRGB(38, 31, 33),
	Smoke = Color3.fromRGB(74, 66, 68),
})
-- The crystal: pale, its violet, its pink and cyan (the cluster's three), the T-Rex's green (the tutorial's meteor
-- alone: TutorialCore.GREEN), a deep tone and what it cools to.
local Crystal = table.freeze({
	Pale = Color3.fromRGB(244, 226, 255),
	Hue = Color3.fromRGB(176, 104, 255),
	Pink = Color3.fromRGB(255, 112, 218),
	Cyan = Color3.fromRGB(92, 214, 255),
	Green = Color3.fromRGB(96, 255, 140),
	Deep = Color3.fromRGB(98, 38, 196),
	Cool = Color3.fromRGB(40, 16, 84),
})
-- The cave's crystals (MapCrystalsController): the same light, cold. Violet is the living crystal's alone (PlanMissions.md,
-- "The roots"). Pink and Cyan are its second and third.
local Blue = table.freeze({
	Pale = Color3.fromRGB(224, 246, 255),
	Hue = Color3.fromRGB(58, 158, 255),
	Pink = Color3.fromRGB(118, 236, 255),
	Cyan = Color3.fromRGB(92, 214, 255),
	Deep = Color3.fromRGB(18, 70, 196),
	Cool = Color3.fromRGB(8, 24, 84),
})
type TRamp = { Pale: Color3, Hue: Color3, Pink: Color3, Cyan: Color3, Deep: Color3, Cool: Color3 }
meteorFx.FIRE = Fire
meteorFx.CRYSTAL = Crystal
meteorFx.BLUE = Blue
-- The dust a landing throws along the floor (a pale grey, lit by the map).
local DUST = Color3.fromRGB(196, 188, 178)
-- The meteor's rock: the crater it leaves and the chunks it throws.
meteorFx.ROCK = table.freeze({
	Color3.fromRGB(46, 40, 44),
	Color3.fromRGB(62, 54, 56),
	Color3.fromRGB(78, 68, 66),
})

-- The enemies' own warning colour (TelegraphController's COLOR): a landing and a burst are blows on the players.
-- selene: allow(roblox_incorrect_color3_new_bounds)
local WARNING = Color3.new(1.5, 0.18, 0.65)

local Tune = table.freeze({
	-- Its landing: the statue's slam at its warning's reach, the floor unbroken (its crater is its own rock, below) and
	-- LAND_BRICKS of its bricks thrown; its own layers at its heart, LAND_UP over the floor.
	LAND_UP = 2,
	LAND_BRICKS = 12,
	LAND = table.freeze({
		Core = 1,
		Bars = 6,
		Fireball = 24,
		FireShade = 11,
		FireGlow = 1,
		FirePops = 7,
		Rays = 14,
		Shade = 10,
		Smoke = 6,
		Embers = 18,
		DustRing = 1,
		Dust = 12,
	}),
	-- Its fireball's pixels fly out to about this far (houseFire.Body).
	FIREBALL_RADIUS = 12,
	-- A crystal meteor's landing adds its sparkle: what came down is worth going to.
	LAND_CRYSTAL = table.freeze({ Glints = 18, CrystalRays = 8 }),
	-- Stud chunks of its rock thrown as it lands (a few of them hot), out at OUT and up at LIFT studs a second: grit
	-- under its own plates (meteorPieces.BreakRock), which are the rock thrown.
	ROCK_CHUNKS = 4,
	HOT_CHUNKS = 4,
	CHUNK_OUT = NumberRange.new(14, 30),
	CHUNK_LIFT = NumberRange.new(20, 42),
	-- The crater of its own dark rock: CRATER_SHARE of its warning's radius, its slabs this big, standing a while.
	CRATER_SHARE = 0.8,
	CRATER_SIZE = 0.5,
	-- How far past its ring a crater's slab can rest (its jitter and the clumps stuck on it), for EndCrater.
	CRATER_REACH = 4,
	-- A crystal growing in its crater: its sparkle and a small ring of it.
	GROW = table.freeze({ Core = 1, CrystalRays = 10, Glints = 14, CrystalRing = 1 }),
	-- A prism shoved out of its rock (Shove): grit and glints at its socket, SHOVE_CHUNKS chips of the rock, soft; the
	-- last of all is the GROW.
	SHOVE = table.freeze({ Glints = 3 }),
	SHOVE_CHUNKS = 5,
	SHOVE_OUT = NumberRange.new(4, 9),
	SHOVE_LIFT = NumberRange.new(7, 14),
	SHOVE_DROP = NumberRange.new(-4, 2),
	-- A blow on a crystal: its glints and a chip of it (the controller's HIT_FX_SECONDS apart).
	HIT = table.freeze({ Glints = 2, Spark = 1 }),
	HIT_SHARDS = 1,
	-- A step of it breaking off: its burst at the piece and this many shards of the piece.
	STEP = table.freeze({ Core = 1, CrystalRays = 10, Glints = 14, CrystalPops = 5 }),
	STEP_SHARDS = 6,
	-- Mined out: the whole cluster flies apart.
	MINED = table.freeze({
		Core = 1,
		Afterglow = 1,
		CrystalBars = 6,
		CrystalRays = 18,
		CrystalPops = 9,
		Glints = 26,
		CrystalRing = 1,
	}),
	MINED_SHARDS = 16,
	-- One come down off a roof and flown apart on the floor (Smash), and one that stands where it struck (SMASH_STOOD: its
	-- own light is there to see). SMASH_SHARDS of it, SMASH_ROCKS chunks and SMASH_GRIT crumbs of the rock it tore out with; the floor's own slabs heaved
	-- up SMASH_CRATER of its warning's radius out.
	SMASH = table.freeze({
		Core = 1,
		CrystalBars = 5,
		CrystalRays = 18,
		CrystalShade = 12,
		CrystalPops = 7,
		CrystalPuffs = 9,
		Glints = 20,
		Dust = 11,
	}),
	SMASH_STOOD = table.freeze({ Core = 1, CrystalRays = 14, CrystalShade = 6, Glints = 22, Dust = 16 }),
	SMASH_UP = 2.4,
	SMASH_SHARDS = 9,
	SMASH_ROCKS = 4,
	SMASH_GRIT = 6,
	SMASH_CRATER = 0.62,
	-- Crumbs off a roof as something grows out of it: straight down, nearly.
	CRUMB_OUT = NumberRange.new(0.5, 4),
	CRUMB_LIFT = NumberRange.new(-14, 0),
	-- Its fuse out: it bursts, flinging shards far.
	BURST = table.freeze({
		Core = 1,
		Afterglow = 1,
		CrystalBars = 8,
		CrystalRays = 24,
		CrystalShade = 14,
		CrystalPops = 12,
		Glints = 30,
		CrystalPuffs = 16,
		CrystalRing = 1,
	}),
	BURST_SHARDS = 20,
	-- The shards of a pair of crystals, built ahead (WantShards): of each size, and how many a frame.
	SHARDS_AHEAD = 18,
	SHARDS_A_FRAME = 1,
	-- A boss took it: it fizzles into the floor.
	FIZZLE = table.freeze({ Glints = 8, Dust = 6 }),
	-- A meteor still falling as a boss came burns up where it is.
	BURN_UP = table.freeze({ Core = 1, Fireball = 6, FireShade = 3, Smoke = 4, Embers = 10 }),
	-- Shards thrown off it: out at OUT and up at LIFT studs a second (a burst's twice as far out).
	SHARD_OUT = NumberRange.new(9, 22),
	SHARD_LIFT = NumberRange.new(16, 34),
	-- The trail a meteor falls on: its ribbon's width, and its fire, smoke and sparks a second.
	TRAIL_WIDTH = 4.6,
	-- Its tail: fire pixels this big at their fullest, this many a second (their dark twin half as many), scattered
	-- enough to close the gaps a fall at 270 studs a second leaves between them (the ribbon draws the line itself).
	TAIL_SIZE = 3.6,
	FIRE_RATE = 130,
	SMOKE_RATE = 42,
	SPARK_RATE = 36,
	-- The light it throws on the floor as it comes: a glow that stays, at most 0.35 (VFX.md 86), wide.
	FALL_LIGHT_RANGE = 40,
	FALL_LIGHT = 0.35,
	-- Pools: slabs of the craters, chunks and shards in the air at once, and meteors' plates thrown at once.
	SLABS = 140,
	PIECES = 90,
	PLATES = 64,
	-- A crystal's light (meteorPieces sets its brightness, within VFX.md 86's 0.35).
	CRYSTAL_LIGHT_RANGE = 22,
	-- Its hum: pixels born on a ball HUM_SIZE across round its cluster (flatter than it is wide, its top under the
	-- tallest tip: a ball over the cluster left them hanging in the sky), drawn into its heart, HUM_RATE a second
	-- at its fuse's start to HUM_RATE_FULL at its end (on the fuse to the power HUM_CURVE) at HUM_SPEED studs a
	-- second, and over its last moment its breath before the burst, HUM_BREATH_RATE at HUM_BREATH_SPEED. Rates are
	-- scaled by the graphics setting (fxBudget.Scale).
	HUM_SIZE = Vector3.new(9.5, 7, 9.5),
	HUM_RATE = 7,
	HUM_RATE_FULL = 30,
	HUM_CURVE = 1.5,
	HUM_SPEED = NumberRange.new(5, 9),
	HUM_BREATH_RATE = 75,
	HUM_BREATH_SPEED = 19,
	-- The scorch a landing leaves: SCORCH times its warning's radius across, this dark, fading over SCORCH_FADE.
	SCORCH = 2.5,
	SCORCH_CLEAR = 0.28,
	SCORCH_FADE = 1.5,
})

-- The statue's slam moved from its amber to fire (fxPaint), fading to the deep tone along each particle's life.
local paint = fxPaint.Of(gargoyleFx.AMBER, Fire.Hue, Fire.Deep)

type TKit = {
	Anchor: Attachment,
	Bursts: { [string]: ParticleEmitter },
}

-- A meteor's carrier: the unseen part its fire, smoke, sparks, ribbon and light ride, placed each frame with its rock
-- and left where it lands until its smoke is gone.
export type TCarrier = {
	Part: Part,
	Running: { ParticleEmitter },
	Trail: Trail,
	Light: PointLight,
	Sparks: ParticleEmitter,
}

export type TWarning = { Flat: floorWarning.TFlat, Age: number, LandedAt: number? }

-- A crystal's hum: the unseen ball its pixels are born on (meteorPieces places it with the crystal, so what it drew in
-- shakes and sinks with it), and the Rate and Speed last written.
export type THum = { Part: Part, Motes: ParticleEmitter, Rate: number, Speed: number }

-- A scorch left on the floor: its flat part and decal, and the clock it starts fading at.
type TScorch = { Part: Part, Decal: Decal, Feet: Vector3, FadeFrom: number, Shown: number }

-- A landing's crater, as Land made it, for EndCrater.
export type TCrater = { Feet: Vector3, Radius: number }

local kit: TKit? = nil
local folder: Folder? = nil
local slabs = brokenFloor.NewPool("MeteorSlabs", Tune.SLABS)
local pieces = thrownPieces.NewPool("MeteorPieces", Tune.PIECES)
pieces.Landed = thrownPieces.BrickLanded
-- The crystals' shards apart: in the rocks' pool what bursts out of the floor before them took the ones built ahead.
local shardPieces = thrownPieces.NewPool("MeteorShards", Tune.PIECES)
shardPieces.Landed = thrownPieces.BrickLanded
local plates = thrownPieces.NewPool("MeteorPlates", Tune.PLATES)
plates.Landed = thrownPieces.BrickLanded
-- A meteor's plate thrown where it lands: two low bounces, a beat lying in the crater, then it sinks (lying long, a
-- crystal meteor's glowing plates read as its crystal's loot).
local PLATE_HERO: thrownPieces.THero = table.freeze({
	Bounce = 0.32,
	Bounces = 2,
	ReboundMax = 9,
	Rest = 0.25,
})
local rockTemplates: { BasePart } = {}
local gritTemplates: { BasePart } = {}
local hotTemplates: { BasePart } = {}
local slabTemplates: { BasePart } = {}
local shardTemplates: { BasePart } = {}
-- Whether a crystal's shards are still to be built (WantShards).
local areShardsWanted = false
local scorches: { TScorch } = {}
-- Scorches faded out, out of sight under the map, kept for the next landing.
local freeScorches: { TScorch } = {}
-- Carriers whose meteor is done and whose smoke is gone, kept to be let go again (their emitters stay in `particles`).
local freeCarriers: { TCarrier } = {}
-- Hums whose crystal is gone, parked, kept for the next crystal (their emitters stay in `particles`).
local freeHums: { THum } = {}
-- A hum's ColorSequence by its tint's packed bytes (a Color3 is no table key: VFX.md 30).
local humSequences: { [string]: ColorSequence } = {}
local random = Random.new()
-- Its own clock (seconds at the match's scale, Step) and every emitter it made, run at that scale: a stopped match
-- holds every particle it threw where it is.
local clock = 0
local lastStepAt = -1
-- What is thrown now is the cave's (Dress), and what its copies of the crystal's layers are named by.
local isBlue = false
local BLUE_SUFFIX = "Blue"
-- A scene that plays while the match is held runs these on real time (RunFree).
local isFree = false
local particles = scaledEmitters.New()
-- A blow from too far: its dud in the rock's greys, its reach's edge in the crystal's cyan (light, never the warnings'
-- pink-red: it says where to stand, it is not a hit).
local reachKit = reachFx.New("MeteorReach", {
	Pale = Color3.fromRGB(226, 250, 255),
	Hue = Crystal.Cyan,
	Deep = Color3.fromRGB(28, 110, 196),
	Dust = Color3.fromRGB(150, 144, 140),
	Chips = { Color3.fromRGB(150, 144, 140), Color3.fromRGB(98, 92, 92) },
}, {
	-- Assets/effects/reach/reach_arc.py's "crystal" (MeteorCrystal's HitReach, 15).
	Image = "rbxassetid://125842123845327",
	Radius = 13.5,
	Width = 22.318,
	Depth = 11.909,
	Inward = 4.655,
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
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0)
	emitter.SpreadAngle = Vector2.new(180, 180)
	if texture == Sprites.PUFF then houseFire.Sheet(emitter) end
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
function meteorFx.Folder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "MeteorFx"
	made.Parent = Workspace
	folder = made
	return made
end

-- The fire's layers (VFX.md 30's, 51's glow and 68's forms in the fire's ramp).
local function buildFire(anchor: Attachment, bursts: { [string]: ParticleEmitter })
	-- The white-hot heart, biggest on its first frame.
	local core = newEmitter("Core", Sprites.BLOCK, anchor)
	core.Lifetime = NumberRange.new(0.1, 0.12)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 9, 1, 0 })
	core.Color = colors(WHITE, Fire.Pale, Fire.Hue)
	core.LightEmission = 1
	core.Brightness = 2
	bursts.Core = core

	-- The first frame's own picture: a few very long thin bars, gone in a few frames.
	local bars = newEmitter("Bars", Sprites.BLOCK, anchor)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.EmissionDirection = Enum.NormalId.Top
	bars.SpreadAngle = Vector2.new(80, 80)
	bars.Squash = numbers({ 0, -3.8, 1, -3.8 })
	bars.Lifetime = NumberRange.new(0.05, 0.08)
	bars.Speed = NumberRange.new(100, 160)
	bars.Drag = 14
	bars.Size = numbers({ 0, 1.5, 1, 1 })
	bars.Color = colors(WHITE, Fire.Pale, Fire.Hue)
	bars.LightEmission = 1
	bars.Brightness = 2
	bursts.Bars = bars

	-- The fireball: the house fire's ball of big pixels thrown up and out, solid as it cools to the ember, and its dark
	-- twin among them (soft puffs tinted fire read as cartoon smoke).
	local fireball = houseFire.Body(newEmitter("Fireball", Sprites.BLOCK, anchor), Tune.FIREBALL_RADIUS)
	fireball.SpreadAngle = Vector2.new(75, 75)
	bursts.Fireball = fireball
	local fireShade = houseFire.BodyShade(newEmitter("FireShade", Sprites.BLOCK, anchor), Tune.FIREBALL_RADIUS)
	fireShade.SpreadAngle = Vector2.new(80, 80)
	bursts.FireShade = fireShade

	-- The explosion's glow (VFX.md 51): the light the ball stands in after the flash, behind it, and pops thrown past
	-- its edge that go off a beat later, so the blast rolls on round its rim after its heart is gone (the puff cloud
	-- before it filled more of the sky than the ball alone).
	local glow = newEmitter("FireGlow", Sprites.SOFT, anchor)
	glow.Lifetime = NumberRange.new(0.42, 0.52)
	glow.Speed = NumberRange.new(0)
	glow.Size = numbers({ 0, 16, 1, 26 })
	glow.Transparency = numbers({ 0, 0.45, 0.6, 0.65, 1, 1 })
	glow.Color = colors(houseFire.Flame.Amber, houseFire.Flame.Orange, houseFire.Flame.Deep)
	glow.LightEmission = 1
	glow.ZOffset = -0.5
	bursts.FireGlow = glow

	local pops = newEmitter("FirePops", Sprites.BLOCK, anchor)
	pops.EmissionDirection = Enum.NormalId.Top
	pops.SpreadAngle = Vector2.new(85, 85)
	pops.Lifetime = NumberRange.new(0.6, 0.8)
	pops.Speed = NumberRange.new(34, 50)
	pops.Drag = 5
	pops.Acceleration = Vector3.new(0, 4, 0)
	pops.Size = numbers({ 0, 0.1, 0.39, 0.1, 0.4, 3.2, 0.7, 2.5, 1, 0 })
	pops.Transparency = numbers({ 0, 1, 0.39, 1, 0.4, 0, 1, 0 })
	pops.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, houseFire.Flame.Hot),
		ColorSequenceKeypoint.new(0.4, houseFire.Flame.Hot),
		ColorSequenceKeypoint.new(0.45, houseFire.Flame.Yellow),
		ColorSequenceKeypoint.new(0.62, houseFire.Flame.Orange),
		ColorSequenceKeypoint.new(1, houseFire.Flame.Red),
	})
	pops.LightEmission = houseFire.SHAPE_EMISSION
	pops.Brightness = 1.5
	bursts.FirePops = pops

	-- Bars of light thrown every way: they open, hold and die where they stop.
	local rays = newEmitter("Rays", Sprites.BLOCK, anchor)
	rays.Orientation = Enum.ParticleOrientation.VelocityParallel
	rays.EmissionDirection = Enum.NormalId.Top
	rays.SpreadAngle = Vector2.new(85, 85)
	rays.Squash = numbers({ 0, -2.8, 1, -2.8 })
	rays.Lifetime = NumberRange.new(0.16, 0.28)
	rays.Speed = NumberRange.new(36, 58)
	rays.Drag = 9
	rays.Size = numbers({ 0, 1.3, 1, 0.6 })
	rays.Transparency = numbers({ 0, 0.25, 1, 1 })
	rays.Color = colors(Fire.Pale, Fire.Hue)
	rays.LightEmission = 1
	rays.Brightness = 2
	bursts.Rays = rays

	-- A third of the pixels burnt, unlit: the dark among the bright, hanging where the drag stops them.
	local shade = newEmitter("Shade", Sprites.BLOCK, anchor)
	shade.EmissionDirection = Enum.NormalId.Top
	shade.SpreadAngle = Vector2.new(80, 80)
	shade.Lifetime = NumberRange.new(0.45, 0.7)
	shade.Speed = NumberRange.new(24, 44)
	shade.Drag = 8
	shade.Size = numbers({ 0, 1.2, 0.2, 1.6, 0.75, 1, 1, 0 })
	shade.Color = colors(houseFire.Flame.Burnt, houseFire.Flame.BurntDark)
	bursts.Shade = shade

	-- The black smoke that rolls up out of the crater and hangs: big puffs, slow, long.
	local smoke = newEmitter("Smoke", Sprites.PUFF, anchor)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.SpreadAngle = Vector2.new(30, 30)
	smoke.Lifetime = NumberRange.new(1.6, 2.6)
	smoke.Speed = NumberRange.new(6, 17)
	smoke.Drag = 1.4
	smoke.Acceleration = Vector3.new(0, 3, 0)
	smoke.Size = numbers({ 0, 3, 0.25, 7, 1, 13 })
	smoke.Transparency = numbers({ 0, 0.1, 0.6, 0.35, 1, 1 })
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-25, 25)
	smoke.Color = colors(Fire.Soot, Fire.Smoke)
	smoke.LightInfluence = 0.6
	bursts.Smoke = smoke

	-- Embers flung up out of it, drifting, flickering as they cool.
	local embers = newEmitter("Embers", Sprites.BLOCK, anchor)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.SpreadAngle = Vector2.new(60, 60)
	embers.Lifetime = NumberRange.new(1, 2)
	embers.Speed = NumberRange.new(12, 34)
	embers.Drag = 2.2
	embers.Acceleration = Vector3.new(0, -9, 0)
	embers.Size = numbers({ 0, 0.6, 1, 0.35 })
	embers.Transparency = numbers({ 0, 0, 0.3, 0.6, 0.45, 0, 0.7, 0.7, 0.85, 0.1, 1, 1 })
	embers.Color = colors(Fire.Pale, Fire.Hue, Fire.Deep)
	embers.LightEmission = 1
	embers.Brightness = 1.6
	bursts.Embers = embers

	-- The shock out along the floor: one flat square ring of dust, most of its growth in its first quarter (set per
	-- landing to its reach), and puffs of dust rolling out low.
	local dustRing = newEmitter("DustRing", Sprites.FATFRAME, anchor)
	dustRing.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	dustRing.EmissionDirection = Enum.NormalId.Top
	dustRing.SpreadAngle = Vector2.zero
	dustRing.Speed = NumberRange.new(0.01)
	dustRing.Lifetime = NumberRange.new(0.5, 0.55)
	dustRing.Transparency = numbers({ 0, 0.45, 0.6, 0.75, 1, 1 })
	dustRing.Color = ColorSequence.new(DUST)
	dustRing.LightInfluence = 1
	bursts.DustRing = dustRing

	local dust = newEmitter("Dust", Sprites.PUFF, anchor)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.SpreadAngle = Vector2.new(85, 85)
	dust.Lifetime = NumberRange.new(0.6, 1)
	dust.Speed = NumberRange.new(18, 34)
	dust.Drag = 4.5
	dust.Acceleration = Vector3.new(0, -14, 0)
	dust.Size = numbers({ 0, 2, 0.4, 4, 1, 5.5 })
	dust.Transparency = numbers({ 0, 0.2, 0.6, 0.5, 1, 1 })
	dust.Rotation = NumberRange.new(0, 360)
	dust.Color = ColorSequence.new(DUST)
	dust.LightInfluence = 1
	bursts.Dust = dust
end

-- The crystal's layers in ramp `Crystal`, each kept under its name and `suffix` (a ramp's own copies: Dress).
local function buildCrystal(anchor: Attachment, bursts: { [string]: ParticleEmitter }, ramp: TRamp, suffix: string)
	-- The light a crystal's end stands in after its flash, behind the rest.
	local afterglow = newEmitter("Afterglow", Sprites.SOFT, anchor)
	afterglow.Lifetime = NumberRange.new(0.45, 0.55)
	afterglow.Speed = NumberRange.new(0)
	afterglow.Size = numbers({ 0, 12, 1, 22 })
	afterglow.Transparency = numbers({ 0, 0.4, 1, 1 })
	afterglow.Color = colors(ramp.Pale, ramp.Hue, ramp.Deep)
	afterglow.LightEmission = 1
	afterglow.ZOffset = -0.5
	bursts[`Afterglow{suffix}`] = afterglow

	local bars = scaledEmitters.Copy(particles, bursts.Bars)
	bars.Name = "CrystalBars"
	bars.SpreadAngle = Vector2.new(180, 180)
	bars.Color = colors(WHITE, ramp.Pale, ramp.Hue)
	bars.Parent = anchor
	scaledEmitters.Add(particles, bars)
	bursts[`CrystalBars{suffix}`] = bars

	local rays = scaledEmitters.Copy(particles, bursts.Rays)
	rays.Name = "CrystalRays"
	rays.SpreadAngle = Vector2.new(180, 180)
	rays.Color = colors(ramp.Pale, ramp.Hue, ramp.Pink)
	rays.Parent = anchor
	scaledEmitters.Add(particles, rays)
	bursts[`CrystalRays{suffix}`] = rays

	local shade = scaledEmitters.Copy(particles, bursts.Shade)
	shade.Name = "CrystalShade"
	shade.SpreadAngle = Vector2.new(180, 180)
	shade.Color = colors(ramp.Deep, ramp.Cool)
	voxels.Dress(shade)
	shade.Parent = anchor
	scaledEmitters.Add(particles, shade)
	bursts[`CrystalShade{suffix}`] = shade

	-- Big pixels thrown past the edge that go off there after the heart is gone, in the cluster's three colours.
	local pops = newEmitter("CrystalPops", Sprites.BLOCK, anchor)
	pops.Lifetime = NumberRange.new(0.55, 0.8)
	pops.Speed = NumberRange.new(36, 62)
	pops.Drag = 5
	pops.Size = numbers({ 0, 0, 0.39, 0, 0.4, 2.2, 0.7, 1.2, 1, 0 })
	pops.Color = colors(WHITE, ramp.Pink, ramp.Hue, ramp.Cyan)
	pops.LightEmission = 0.5
	pops.Brightness = 1.5
	bursts[`CrystalPops{suffix}`] = pops

	-- A twinkle left hanging and drifting up.
	local glints = newEmitter("Glints", Sprites.BLOCK, anchor)
	glints.Lifetime = NumberRange.new(0.7, 1.3)
	glints.Speed = NumberRange.new(8, 24)
	glints.Drag = 3
	glints.Acceleration = Vector3.new(0, 5, 0)
	glints.Size = numbers({ 0, 0.7, 1, 0.7 })
	glints.Transparency = numbers({ 0, 0, 0.2, 0.7, 0.4, 0, 0.6, 0.8, 0.8, 0.1, 1, 1 })
	glints.Color = colors(ramp.Pale, ramp.Cyan, ramp.Pink, ramp.Hue)
	glints.LightEmission = 1
	glints.Brightness = 1.6
	bursts[`Glints{suffix}`] = glints

	-- A blow's spark: a quick white-hot square where it landed.
	local spark = newEmitter("Spark", Sprites.BLOCK, anchor)
	spark.Lifetime = NumberRange.new(0.06, 0.08)
	spark.Speed = NumberRange.new(0)
	spark.Size = numbers({ 0, 2.2, 1, 0 })
	spark.Color = colors(WHITE, ramp.Pale)
	spark.LightEmission = 1
	spark.Brightness = 2
	bursts[`Spark{suffix}`] = spark

	-- Its square ring flat on the floor (a crystal growing, mined out), half light in its deep tone.
	local ring = newEmitter("CrystalRing", Sprites.FATFRAME, anchor)
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Top
	ring.SpreadAngle = Vector2.zero
	ring.Speed = NumberRange.new(0.01)
	ring.Lifetime = NumberRange.new(0.38, 0.42)
	ring.Size = numbers({ 0, 1, 0.25, 9, 1, 11 })
	ring.Transparency = numbers({ 0, 0.55, 0.6, 0.75, 1, 1 })
	ring.Color = colors(ramp.Hue, ramp.Deep)
	ring.LightEmission = 0.5
	ring.Brightness = 1.3
	bursts[`CrystalRing{suffix}`] = ring

	-- A burst's body: soft puffs of its light thrown every way, swelling and dying dark (its reach on the floor is its
	-- warning's flash: a ring out to it painted the floor in the first film).
	local puffs = newEmitter("CrystalPuffs", Sprites.PUFF, anchor)
	puffs.Lifetime = NumberRange.new(0.35, 0.6)
	puffs.Speed = NumberRange.new(14, 32)
	puffs.Drag = 5
	puffs.Size = numbers({ 0, 3, 0.3, 6.5, 1, 8.5 })
	puffs.Transparency = numbers({ 0, 0, 0.55, 0.2, 1, 1 })
	puffs.Rotation = NumberRange.new(0, 360)
	puffs.RotSpeed = NumberRange.new(-60, 60)
	puffs.Color = colors(ramp.Pale, ramp.Pink, ramp.Hue, ramp.Deep, ramp.Cool)
	puffs.LightEmission = 0.8
	puffs.Brightness = 1.6
	bursts[`CrystalPuffs{suffix}`] = puffs

	-- A glint off a prism as it breaks the rock's face, or left where one thrown off shrank away, drifting up.
	local sparkle = newEmitter("Sparkle", Sprites.BLOCK, anchor)
	sparkle.EmissionDirection = Enum.NormalId.Top
	sparkle.SpreadAngle = Vector2.new(35, 35)
	sparkle.Lifetime = NumberRange.new(0.9, 1.4)
	sparkle.Speed = NumberRange.new(2, 5)
	sparkle.Size = numbers({ 0, 0, 0.2, 0.7, 0.7, 0.5, 1, 0 })
	sparkle.Transparency = numbers({ 0, 0, 0.3, 0.6, 0.5, 0, 0.75, 0.7, 1, 0.2 })
	sparkle.Color = colors(ramp.Pale, ramp.Pink, ramp.Hue)
	sparkle.LightEmission = 1
	sparkle.Brightness = 1.6
	bursts[`Sparkle{suffix}`] = sparkle

	-- A twinkle ON a standing prism's face: a pixel white-hot and biggest on its first frame, shrinking into its
	-- prism's colour where it was born, drawn over the face (ZOffset toward the camera). A glint that drifted up off
	-- the top hung in the air over the cluster (2026-12-11).
	local twinkle = newEmitter("Twinkle", Sprites.BLOCK, anchor)
	twinkle.Speed = NumberRange.new(0)
	twinkle.Lifetime = NumberRange.new(0.22, 0.34)
	twinkle.Size = numbers({ 0, 1.9, 0.12, 1.3, 0.5, 0.8, 1, 0 })
	twinkle.Transparency = numbers({ 0, 0, 0.6, 0.05, 1, 0.4 })
	twinkle.LightEmission = 1
	twinkle.Brightness = 2
	twinkle.ZOffset = 1
	bursts[`Twinkle{suffix}`] = twinkle

	-- Its breath on a beat of its shine: a soft light swelling behind the cluster as its glow peaks, and fading.
	local breath = newEmitter("Breath", Sprites.SOFT, anchor)
	breath.Speed = NumberRange.new(0)
	breath.Lifetime = NumberRange.new(0.5, 0.55)
	breath.Size = numbers({ 0, 6.5, 0.22, 10, 1, 12 })
	breath.Transparency = numbers({ 0, 1, 0.14, 0.62, 0.5, 0.82, 1, 1 })
	breath.LightEmission = 1
	breath.ZOffset = -3
	bursts[`Breath{suffix}`] = breath
end

local function kitOf(): TKit
	local found = kit
	if found then return found end
	local anchor = burstHost.New("MeteorBursts")
	local bursts: { [string]: ParticleEmitter } = {}
	buildFire(anchor, bursts)
	buildCrystal(anchor, bursts, Crystal, "")
	local made = { Anchor = anchor, Bursts = bursts }
	kit = made
	return made
end

-- The crystals' effects thrown from here on in the cave's blue (Blue) instead of the shower's violet, until it is called
-- with false: whoever turns it on turns it off in the same breath.
function meteorFx.Dress(isOn: boolean)
	isBlue = isOn
	if not isOn then return end
	local made = kitOf()
	if made.Bursts[`Glints{BLUE_SUFFIX}`] then return end
	buildCrystal(made.Anchor, made.Bursts, Blue, BLUE_SUFFIX)
	-- The heart's edge is fire's: its own, cold.
	local core = scaledEmitters.Copy(particles, made.Bursts.Core)
	core.Name = `Core{BLUE_SUFFIX}`
	core.Color = colors(WHITE, Blue.Pale, Blue.Hue)
	scaledEmitters.Add(particles, core)
	core.Parent = made.Anchor
	made.Bursts[core.Name] = core
end

local function emit(name: string, count: number, at: Vector3)
	local made = kitOf()
	local emitter = if isBlue then made.Bursts[`{name}{BLUE_SUFFIX}`] or made.Bursts[name] else made.Bursts[name]
	if not emitter or count <= 0 then return end
	burstHost.PlaceAt(made.Anchor, at)
	fxBudget.Emit(emitter, count, at)
end

local function emitAll(layers: { [string]: number }, at: Vector3)
	for name, count in layers do
		emit(name, count, at)
	end
end

-- ============================== Thrown pieces

local function newTemplate(name: string, size: Vector3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- The meteor's rock (studs on top) and its hot core's chunks (glowing), and the crystal's chips, built once,
-- narrowest first (thrownPieces' templates).
local function rocks(): { BasePart }
	if #rockTemplates > 0 then return rockTemplates end
	for i, size in { Vector3.new(1.2, 1, 1.2), Vector3.new(2, 1.4, 1.6), Vector3.new(2.6, 2, 2.2) } do
		local rock = newTemplate(`Rock{i}`, size, Enum.Material.Slate)
		rock.TopSurface = Enum.SurfaceType.Studs
		rockTemplates[i] = rock
	end
	return rockTemplates
end

-- What crumbles off a rock's face: small studded crumbs.
local function grit(): { BasePart }
	if #gritTemplates > 0 then return gritTemplates end
	for i, size in { Vector3.new(0.3, 0.3, 0.3), Vector3.new(0.5, 0.4, 0.45), Vector3.new(0.75, 0.6, 0.65) } do
		local crumb = newTemplate(`Grit{i}`, size, Enum.Material.Plastic)
		crumb.TopSurface = Enum.SurfaceType.Studs
		gritTemplates[i] = crumb
	end
	return gritTemplates
end

-- The floor's own slabs, in its studs (a place without the material shows plain plastic).
local function floorSlabs(): { BasePart }
	if #slabTemplates > 0 then return slabTemplates end
	for i, size in { Vector3.new(1.4, 1, 1.4), Vector3.new(2.2, 1.4, 1.8), Vector3.new(3, 1.8, 2.4) } do
		local slab = newTemplate(`Slab{i}`, size, Enum.Material.Plastic)
		slab.MaterialVariant = "Studs"
		slabTemplates[i] = slab
	end
	return slabTemplates
end

local function hots(): { BasePart }
	if #hotTemplates > 0 then return hotTemplates end
	for i, size in { Vector3.new(0.45, 0.45, 0.45), Vector3.new(0.7, 0.65, 0.7) } do
		hotTemplates[i] = newTemplate(`Hot{i}`, size, Enum.Material.Neon)
	end
	return hotTemplates
end

local function shards(): { BasePart }
	if #shardTemplates > 0 then return shardTemplates end
	-- Unlit: a chip is the crystal's colour, the glow is the glints' (glowing chips burned white in the first film).
	for i, size in { Vector3.new(0.3, 0.7, 0.3), Vector3.new(0.45, 1, 0.45), Vector3.new(0.6, 1.4, 0.6) } do
		shardTemplates[i] = newTemplate(`Shard{i}`, size, Enum.Material.SmoothPlastic)
	end
	return shardTemplates
end

-- `count` of `templates` thrown from `from` over a floor at `floorY`, each in one of `palette`, every way round,
-- `reach` times the usual speed out.
local function throwPieces(
	templates: { BasePart },
	palette: { Color3 },
	from: Vector3,
	floorY: number,
	count: number,
	out: NumberRange,
	lift: NumberRange,
	reach: number
)
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - from).Magnitude else 0
	local pool = if templates == shardTemplates then shardPieces else pieces
	for _ = 1, thrownPieces.Allowed(pool, count, distance) do
		local turn = random:NextNumber(-math.pi, math.pi)
		local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
		thrownPieces.Throw(
			pool,
			templates[random:NextInteger(1, #templates)],
			palette[random:NextInteger(1, #palette)],
			from + way * random:NextNumber(0, 1.5),
			way * random:NextNumber(out.Min, out.Max) * reach + UP * random:NextNumber(lift.Min, lift.Max),
			floorY
		)
	end
end

local SHARD_COLORS = { Crystal.Hue, Crystal.Pink, Crystal.Cyan, Crystal.Deep }
local BLUE_COLORS = { Blue.Hue, Blue.Pink, Blue.Cyan, Blue.Deep }
local HOT_COLORS = { Fire.Hue, Fire.Deep, Fire.Pale }

local function shardColors(): { Color3 }
	return if isBlue then BLUE_COLORS else SHARD_COLORS
end

-- ============================== The warnings

-- Where a meteor lands, or where a crystal bursts, `radius` out: the enemies' warning, one flat piece (the server's
-- blow is a flat circle).
function meteorFx.NewWarning(radius: number): TWarning
	return {
		Flat = floorWarning.NewFlat("MeteorWarning", ETelegraphs.Circle, radius, meteorFx.Folder()),
		Age = 0,
		LandedAt = nil,
	}
end

-- One frame of it: `share` of its time gone, `left` seconds to go. Its outline pulses faster as it nears, its fill
-- grows to full as it lands and it heats over its last moment; once landed it flashes white-hot and fades. False once
-- it is done (FreeWarning it).
function meteorFx.DrawWarning(warning: TWarning, at: Vector3, radius: number, share: number, left: number, dt: number)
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

function meteorFx.WarningLanded(warning: TWarning)
	warning.LandedAt = clock
end

function meteorFx.FreeWarning(warning: TWarning)
	floorWarning.FreeFlat(warning.Flat)
end

-- ============================== A meteor in the sky

local SPARKS = colors(Fire.Pale, Fire.Hue, Fire.Deep)
-- Sparks in a crystal meteor's own colour (its colourway's: violet, pink or cyan), made once a colour.
local tintedSparks: { [Color3]: ColorSequence } = {}

local function sparksOf(tint: Color3?): ColorSequence
	if not tint then return SPARKS end
	local made = tintedSparks[tint]
	if made then return made end
	local fresh = colors(Crystal.Pale, tint, tint:Lerp(Color3.new(), 0.45))
	tintedSparks[tint] = fresh
	return fresh
end

-- A carrier for one meteor's fire, smoke, sparks and light (in its crystal's colour `tint`, fire's with none) and
-- ribbon, off until it is let go (Light): one freed before, or a new one.
function meteorFx.NewCarrier(tint: Color3?): TCarrier
	local free = table.remove(freeCarriers)
	if free then
		free.Sparks.Color = sparksOf(tint)
		free.Light.Color = tint or Fire.Hue
		return free
	end
	local part = newPart("MeteorCarrier", Vector3.one)

	-- The house fire shed behind it as it flies, its dark twin among it: a stream of fire pixels is its burning tail.
	local tail: houseFire.TFire = {
		Size = Tune.TAIL_SIZE,
		Life = NumberRange.new(0.25, 0.42),
		Speed = NumberRange.new(2, 7),
		Spread = 180,
		Rise = 3,
		Drag = 4,
	}
	local fire = houseFire.Tongue(newEmitter("Fire", Sprites.BLOCK, part), tail)
	fire.Rate = Tune.FIRE_RATE
	local fireShade = houseFire.Shade(newEmitter("FireShade", Sprites.BLOCK, part), tail)
	fireShade.Rate = Tune.FIRE_RATE // 2

	-- Black smoke left hanging in the sky along its path, swelling as it fades: the streak still there after it lands.
	local smoke = newEmitter("Smoke", Sprites.PUFF, part)
	smoke.Rate = Tune.SMOKE_RATE
	smoke.Lifetime = NumberRange.new(1.6, 2.6)
	smoke.Speed = NumberRange.new(0.5, 3)
	smoke.Drag = 1
	smoke.Acceleration = Vector3.new(0, 1.5, 0)
	smoke.Size = numbers({ 0, 3, 0.3, 6, 1, 10 })
	smoke.Transparency = numbers({ 0, 0.2, 0.5, 0.45, 1, 1 })
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-20, 20)
	smoke.Color = colors(Fire.Soot, Fire.Smoke)
	smoke.LightInfluence = 0.6
	-- Well behind the fire and the ribbon it trails (its puffs are many studs across: SMOKE_BEHIND is too little here).
	smoke.ZOffset = -2

	-- Sparks flicking off it.
	local sparks = newEmitter("Sparks", Sprites.BLOCK, part)
	sparks.Rate = Tune.SPARK_RATE
	sparks.Lifetime = NumberRange.new(0.3, 0.6)
	sparks.Speed = NumberRange.new(8, 22)
	sparks.Drag = 2
	sparks.Acceleration = Vector3.new(0, -20, 0)
	sparks.Size = numbers({ 0, 0.6, 1, 0.2 })
	sparks.Color = sparksOf(tint)
	sparks.LightEmission = 1
	sparks.Brightness = 1.6

	-- Its ribbon: thick and glowing, white-hot at its head, gone before it settles (VFX.md 69).
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, Tune.TRAIL_WIDTH / 2, 0), Vector3.new(0, -Tune.TRAIL_WIDTH / 2, 0)
	a.Parent, b.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.FaceCamera = true
	trail.Lifetime = 0.24
	trail.MinLength = 0.2
	trail.LightEmission = 1
	trail.Brightness = 2
	trail.Color = colors(WHITE, Fire.Pale, Fire.Hue, Fire.Deep)
	trail.Transparency = numbers({ 0, 0, 0.6, 0.25, 1, 1 })
	trail.WidthScale = numbers({ 0, 1, 1, 0.15 })
	trail.Enabled = false
	trail.Parent = part

	local light = Instance.new("PointLight")
	light.Range = Tune.FALL_LIGHT_RANGE
	light.Brightness = Tune.FALL_LIGHT
	light.Color = tint or Fire.Hue
	light.Shadows = false
	light.Enabled = false
	light.Parent = part
	part.Parent = meteorFx.Folder()

	return { Part = part, Running = { fire, fireShade, smoke, sparks }, Trail = trail, Light = light, Sparks = sparks }
end

-- Its fire, ribbon and light on (as it is let go, placed at `at`) or off (it landed: what it shed stays to fade).
function meteorFx.Light(carrier: TCarrier, isOn: boolean, at: Vector3)
	carrier.Part.CFrame = CFrame.new(at)
	if isOn then carrier.Trail:Clear() end
	carrier.Trail.Enabled = isOn
	carrier.Light.Enabled = isOn
	for _, emitter in carrier.Running do
		emitter.Enabled = isOn
	end
end

-- Done with, once its smoke is gone: kept for the next meteor.
function meteorFx.FreeCarrier(carrier: TCarrier)
	meteorFx.Light(carrier, false, carrier.Part.Position)
	table.insert(freeCarriers, carrier)
end

-- A meteor's plate (a copy of `template`, its own look) thrown from `at` at `velocity` over a floor at `floorY`: it
-- tumbles, bounces low twice and lies a moment before it sinks. Nothing past thrownPieces' range from the camera.
function meteorFx.ThrowPlate(template: BasePart, at: Vector3, velocity: Vector3, floorY: number)
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - at).Magnitude else 0
	if thrownPieces.Allowed(plates, 1, distance) == 0 then return end
	thrownPieces.ThrowHero(plates, template, nil, at, velocity, floorY, PLATE_HERO)
end

-- A meteor still falling burns up at `at` (a boss came).
function meteorFx.BurnUp(at: Vector3)
	emitAll(Tune.BURN_UP, at)
end

-- ============================== Its landing

local function newScorch(): TScorch
	local part = newPart("Scorch", Vector3.one)
	local decal = Instance.new("Decal")
	decal.Texture = Sprites.SOFT
	decal.Face = Enum.NormalId.Top
	decal.Color3 = Fire.Soot
	decal.Parent = part
	part.Parent = meteorFx.Folder()
	return { Part = part, Decal = decal, Feet = Vector3.zero, FadeFrom = 0, Shown = 0 }
end

-- A scorch under a landing at `feet`, its warning `radius` out, fading after `hold`: one faded before, or a new one.
local function scorch(feet: Vector3, radius: number, hold: number)
	local mark = table.remove(freeScorches) or newScorch()
	local across = radius * Tune.SCORCH
	mark.Part.Size = Vector3.new(across, 0.05, across)
	-- Just over the floor: under the warnings' marks, over the floor's own studs.
	mark.Part.CFrame = CFrame.new(feet + UP * 0.04) * CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)
	mark.Decal.Transparency = Tune.SCORCH_CLEAR
	mark.Feet = feet
	mark.FadeFrom = clock + hold
	mark.Shown = 1 - Tune.SCORCH_CLEAR
	table.insert(scorches, mark)
end

-- Down at `feet`, its warning `radius` out: the statue's slam painted in fire, the white-hot heart, first-frame bars,
-- the fireball, rays and dark pixels, a ring of dust out along the floor and puffs of it rolling out, the smoke column,
-- embers, its rock flung out in chunks (a few still hot), the crater of its own dark rock standing `hold` seconds on a
-- scorched floor; with `hasCrystal` its crystal's sparkle; `isBare`, with no dust ring (a square frame: past 20 studs out it
-- reads as a pane on the floor, and what lands that big throws waves of its own). Returns its crater.
function meteorFx.Land(feet: Vector3, radius: number, hasCrystal: boolean, hold: number, isBare: boolean?): TCrater
	gargoyleFx.Painted(paint, function()
		gargoyleFx.Blow(feet, radius, 0, Tune.LAND_BRICKS, Fire.Hue)
	end)
	local made = kitOf()
	local across = radius * 2
	made.Bursts.DustRing.Size = numbers({ 0, across * 0.3, 0.25, across * 1.05, 1, across * 1.3 })
	local heart = feet + UP * Tune.LAND_UP
	for name, count in Tune.LAND do
		if not (isBare and name == "DustRing") then emit(name, count, heart) end
	end
	if hasCrystal then emitAll(Tune.LAND_CRYSTAL, heart) end

	throwPieces(rocks(), meteorFx.ROCK, heart, feet.Y, Tune.ROCK_CHUNKS, Tune.CHUNK_OUT, Tune.CHUNK_LIFT, 1)
	throwPieces(hots(), HOT_COLORS, heart, feet.Y, Tune.HOT_CHUNKS, Tune.CHUNK_OUT, Tune.CHUNK_LIFT, 0.8)
	brokenFloor.Crater(
		slabs,
		rocks(),
		feet,
		meteorFx.ROCK[2],
		radius * Tune.CRATER_SHARE,
		hold,
		{ Size = Tune.CRATER_SIZE }
	)
	scorch(feet, radius, hold)

	return { Feet = feet, Radius = radius }
end

-- A crystal down off a roof at `feet`, its warning `radius` out, on a floor of `color`: it flies apart, or with `isStanding`
-- strikes and stays; the floor's own slabs stand round it for `hold` seconds. No fire and no scorch, a cold thing fell; and no
-- square ring (its owner's wave says how far it reached). Returns its crater.
function meteorFx.Smash(feet: Vector3, radius: number, color: Color3, isStanding: boolean, hold: number): TCrater
	local heart = feet + UP * Tune.SMASH_UP
	emitAll(if isStanding then Tune.SMASH_STOOD else Tune.SMASH, heart)
	if not isStanding then
		throwPieces(shards(), shardColors(), heart, feet.Y, Tune.SMASH_SHARDS, Tune.SHARD_OUT, Tune.SHARD_LIFT, 1.5)
	end
	local rock = { color, color:Lerp(Color3.new(), 0.15), color:Lerp(Color3.new(), 0.35) }
	throwPieces({ floorSlabs()[1] }, rock, heart, feet.Y, Tune.SMASH_ROCKS, Tune.CHUNK_OUT, Tune.CHUNK_LIFT, 0.8)
	throwPieces(grit(), rock, heart, feet.Y, Tune.SMASH_GRIT, Tune.CHUNK_OUT, Tune.CHUNK_LIFT, 0.7)
	brokenFloor.Crater(
		slabs,
		floorSlabs(),
		feet,
		color:Lerp(Color3.new(), 0.1),
		radius * Tune.SMASH_CRATER,
		hold,
		{ Size = Tune.CRATER_SIZE }
	)
	return { Feet = feet, Radius = radius }
end

-- `count` crumbs of a roof in `color` falling from `at` to a floor at `floorY`, and a glint or two with them.
function meteorFx.Crumbs(at: Vector3, floorY: number, color: Color3, count: number)
	emit("Glints", 2, at)
	throwPieces(grit(), { color, color:Lerp(Color3.new(), 0.3) }, at, floorY, count, Tune.CRUMB_OUT, Tune.CRUMB_LIFT, 1)
end

-- A crater and its scorch going `delay` seconds from now instead of when its hold ends: what stood in it is gone (a
-- crystal broken, a machine lifted off). What holds a crater for its own life calls this as it goes, and its hold is
-- only a bound.
function meteorFx.EndCrater(crater: TCrater, delay: number)
	local feet = crater.Feet
	brokenFloor.SinkNear(slabs, feet, crater.Radius * Tune.CRATER_SHARE + Tune.CRATER_REACH, delay)
	local fadeFrom = clock + delay
	for _, mark in scorches do
		local off = mark.Feet - feet
		if off.X * off.X + off.Z * off.Z > Tune.CRATER_REACH * Tune.CRATER_REACH then continue end
		if mark.FadeFrom > fadeFrom then mark.FadeFrom = fadeFrom end
	end
end

-- The slabs of a crater within `reach` of `at` (across the floor) sinking now: a way through it (a pod's ramp down on
-- them, whoever walks up it knee deep in them otherwise).
function meteorFx.ClearRocks(at: Vector3, reach: number)
	brokenFloor.SinkNear(slabs, at, reach, 0)
end

-- ============================== Its crystal

-- A crystal grown at `feet`: its sparkle and ring out of the crater.
function meteorFx.Grow(feet: Vector3, middle: Vector3)
	meteorFx.WantShards()
	emitAll(Tune.GROW, middle)
	emit("CrystalRing", 1, feet + UP * 0.25)
end

-- A crystal is coming: its shards are built a few a frame from now on (Step). Built by the first one mined, the 36 of them
-- were 3.6 of the 5 ms its breaking took on a PC.
function meteorFx.WantShards()
	areShardsWanted = true
end

-- A prism shoved out of its rock at `at`, coming `way`, over a floor at `floorY`: the rock crumbles round it.
function meteorFx.Shove(at: Vector3, way: Vector3, floorY: number)
	emitAll(Tune.SHOVE, at)
	local lift = if way.Y > 0.3 then Tune.SHOVE_LIFT else Tune.SHOVE_DROP
	throwPieces(grit(), meteorFx.ROCK, at, floorY, Tune.SHOVE_CHUNKS, Tune.SHOVE_OUT, lift, 1)
end

-- A blow on a crystal landing at `at`, standing at `feet`: a spark, glints and a chip or two of it.
function meteorFx.Hit(feet: Vector3, at: Vector3)
	emitAll(Tune.HIT, at)
	throwPieces(shards(), shardColors(), at, feet.Y, Tune.HIT_SHARDS, Tune.SHARD_OUT, Tune.SHARD_LIFT, 0.6)
end

-- A piece of it in `color` breaking off at `at` (a step mined).
function meteorFx.BreakOff(feet: Vector3, at: Vector3, color: Color3)
	emitAll(Tune.STEP, at)
	throwPieces(
		shards(),
		{ color, color, if isBlue then Blue.Deep else Crystal.Deep },
		at,
		feet.Y,
		Tune.STEP_SHARDS,
		Tune.SHARD_OUT,
		Tune.SHARD_LIFT,
		1
	)
end

-- Mined out at `feet`, its middle at `middle`: the whole cluster flies apart in its colours.
function meteorFx.Mined(feet: Vector3, middle: Vector3)
	emitAll(Tune.MINED, middle)
	emit("CrystalRing", 1, feet + UP * 0.25)
	throwPieces(shards(), shardColors(), middle, feet.Y, Tune.MINED_SHARDS, Tune.SHARD_OUT, Tune.SHARD_LIFT, 1.2)
end

-- Its fuse out at `feet`, its middle at `middle`: it bursts out to `radius`, flinging its shards far.
function meteorFx.Burst(feet: Vector3, middle: Vector3, radius: number)
	emitAll(Tune.BURST, middle)
	throwPieces(shards(), shardColors(), middle, feet.Y, Tune.BURST_SHARDS, Tune.SHARD_OUT, Tune.SHARD_LIFT, 2)
	gargoyleFx.Flash(feet, math.clamp(radius / 10, 1, 1.6), if isBlue then Blue.Hue else Crystal.Hue)
end

-- A boss took it at `middle`: it fizzles into the floor.
function meteorFx.Fizzle(middle: Vector3)
	emitAll(Tune.FIZZLE, middle)
end

-- A blow from too far refused on a crystal at `feet`, `size` its aim box, from the player at `from` (reachFx.Dud).
function meteorFx.Dud(feet: Vector3, size: Vector3, from: Vector3, aimOnBody: Vector3?)
	reachFx.Dud(reachKit, feet, size, from, aimOnBody)
end

-- The edge of a crystal's reach round its `feet`, on the stretch nearest the player at `from`.
function meteorFx.Reach(feet: Vector3, from: Vector3)
	reachFx.Edge(reachKit, feet, from)
end

-- `count` glints drifting up off `at` (a prism breaking the rock's face, or shrunk away in the air).
function meteorFx.Sparkle(at: Vector3, count: number)
	emit("Sparkle", count, at)
end

local function packed(tint: Color3): string
	return `{math.round(tint.R * 255)},{math.round(tint.G * 255)},{math.round(tint.B * 255)}`
end

-- The kit's emitter `name` in `tint` (its ramp made by `build`): a copy a tint, made once, since an emitter's Color
-- repaints the particles it already threw (a crystal's prisms wear three colours).
local function tintedEmitter(name: string, tint: Color3, build: (Color3) -> ColorSequence): string
	local key = `{name}{packed(tint)}`
	local made = kitOf()
	if made.Bursts[key] then return key end
	local copy = scaledEmitters.Copy(particles, made.Bursts[name])
	copy.Name = key
	copy.Color = build(tint)
	-- Copied in the frame the kit was built, it is still the flat square.
	voxels.Dress(copy)
	scaledEmitters.Add(particles, copy)
	copy.Parent = made.Anchor
	made.Bursts[key] = copy
	return key
end

local function twinkleColors(tint: Color3): ColorSequence
	return colors(WHITE, Crystal.Pale, tint)
end

local function breathColors(tint: Color3): ColorSequence
	return colors(Crystal.Pale, tint, tint:Lerp(Crystal.Cool, 0.5))
end

-- Deep as they are born far out, pale as they reach the heart.
local function humColors(tint: Color3): ColorSequence
	return colors(tint:Lerp(Crystal.Cool, 0.5), tint, tint:Lerp(Crystal.Pale, 0.6))
end

-- A twinkle on a prism's face at `at`, shrinking into its colour `tint`.
function meteorFx.Twinkle(at: Vector3, tint: Color3)
	emit(tintedEmitter("Twinkle", tint, twinkleColors), 1, at)
end

-- A crystal's breath at its `middle`, in its colour `tint`.
function meteorFx.Breath(middle: Vector3, tint: Color3)
	emit(tintedEmitter("Breath", tint, breathColors), 1, middle)
end

-- A hum's ball and its stream, off (Rate 0). Its pixels are born on the ball's skin (a Sphere on a block is a ball
-- stretched to the block), flying in, locked to it (VFX.md 30: a delayed blow draws its breath); each dies as it
-- reaches the heart from over or under it (its life the ball's height over its speed, DriveHum), short of it from the
-- side, inside the cluster, pale as it arrives.
local function newHum(): THum
	local part = newPart("CrystalHum", Tune.HUM_SIZE)
	local motes = newEmitter("Motes", Sprites.BLOCK, part)
	motes.Shape = Enum.ParticleEmitterShape.Sphere
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	motes.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	motes.LockedToPart = true
	-- A stream (its Rate DriveHum's), not a burst: on for good.
	motes.Enabled = true
	motes.Size = numbers({ 0, 0.45, 0.7, 0.75, 1, 0.3 })
	motes.Transparency = numbers({ 0, 1, 0.3, 0.15, 0.85, 0, 1, 0.4 })
	-- A solid pixel: additive, it burned white over the sky.
	motes.LightEmission = 0.5
	motes.Brightness = 1.5
	part.Parent = meteorFx.Folder()
	return { Part = part, Motes = motes, Rate = 0, Speed = 0 }
end

-- A crystal's hum in its colour `tint`, off until driven (DriveHum): one freed before, or a new one.
function meteorFx.NewHum(tint: Color3): THum
	local hum = table.remove(freeHums) or newHum()
	local key = packed(tint)
	local sequence = humSequences[key] or humColors(tint)
	humSequences[key] = sequence
	hum.Motes.Color = sequence
	return hum
end

-- Its hum at `fuse` (0 to 1) of its fuse: drawn in faster as it runs out, its breath before the burst `isBreath`, off
-- with `isOff`. Written only when the Rate or Speed changes.
function meteorFx.DriveHum(hum: THum, fuse: number, isBreath: boolean, isOff: boolean)
	local rate, speed
	if isOff then
		rate, speed = 0, hum.Speed
	elseif isBreath then
		rate, speed = Tune.HUM_BREATH_RATE, Tune.HUM_BREATH_SPEED
	else
		rate = Tune.HUM_RATE + (Tune.HUM_RATE_FULL - Tune.HUM_RATE) * fuse ^ Tune.HUM_CURVE
		speed = Tune.HUM_SPEED.Min + (Tune.HUM_SPEED.Max - Tune.HUM_SPEED.Min) * fuse
	end
	rate = math.round(rate * fxBudget.Scale())
	speed = math.round(speed * 2) / 2
	local motes = hum.Motes
	if rate ~= hum.Rate then
		hum.Rate = rate
		motes.Rate = rate
	end
	if speed == hum.Speed or speed <= 0 then return end
	hum.Speed = speed
	motes.Speed = NumberRange.new(speed)
	motes.Lifetime = NumberRange.new(Tune.HUM_SIZE.Y / 2 / speed)
end

-- Done with (its crystal gone): its pixels cleared, parked out of sight, kept for the next crystal.
function meteorFx.FreeHum(hum: THum)
	hum.Rate = 0
	hum.Motes.Rate = 0
	hum.Motes:Clear()
	-- A crystal broken while it was see-through took its motes out with it (meteorPieces).
	hum.Motes.LocalTransparencyModifier = 0
	hum.Part.CFrame = CFrame.new(0, -500, 0)
	table.insert(freeHums, hum)
end

-- A light for a crystal, its brightness the caller's.
function meteorFx.NewLight(parent: Instance): PointLight
	local light = Instance.new("PointLight")
	light.Range = Tune.CRYSTAL_LIGHT_RANGE
	light.Brightness = 0
	light.Color = Crystal.Hue
	light.Shadows = false
	light.Parent = parent
	return light
end

-- ============================== The frame

local function stepScorches()
	for i = #scorches, 1, -1 do
		local mark = scorches[i]
		local fade = math.clamp((clock - mark.FadeFrom) / Tune.SCORCH_FADE, 0, 1)
		if fade >= 1 then
			mark.Decal.Transparency = 1
			table.remove(scorches, i)
			table.insert(freeScorches, mark)
			continue
		end
		local shown = math.round((1 - Tune.SCORCH_CLEAR) * (1 - fade) * 16) / 16
		if shown == mark.Shown then continue end
		mark.Shown = shown
		mark.Decal.Transparency = 1 - shown
	end
end

-- While `isOn`, every Step runs at full speed whatever scale it is handed: a scene that plays with the match held (the
-- drop pods' arrival and lift-off) still has its fire and dust, though another system steps this at the held scale.
function meteorFx.RunFree(isOn: boolean)
	isFree = isOn
end

local function buildShards()
	for _, template in shards() do
		if not motorParts.WarmFree(shardPieces.Parts, template, Tune.SHARDS_AHEAD, Tune.SHARDS_A_FRAME) then return end
	end
	areShardsWanted = false
end

-- Once a frame, at `scale` (the match's clock): its own clock, its particles, its pieces and craters, its scorches and
-- the statue's kit it borrows.
function meteorFx.Step(scale: number)
	if isFree then scale = 1 end
	local now = os.clock()
	if lastStepAt < 0 then lastStepAt = now end
	local dt = math.min(now - lastStepAt, 1 / 20) * scale
	lastStepAt = now
	clock += dt
	if areShardsWanted then buildShards() end
	scaledEmitters.Set(particles, scale)
	thrownPieces.Step(pieces, scale)
	thrownPieces.Step(shardPieces, scale)
	thrownPieces.Step(plates, scale)
	brokenFloor.Step(slabs, scale)
	gargoyleFx.Step(scale)
	reachFx.Step(reachKit, scale)
	stepScorches()
end

-- Every match opens on a landing of its own (the squad's pods), whatever falls after: from the start, on no kit's word.
-- Cold, a pod's crater was 27 slabs built in the frame it lands. Not all of the pool: a crystal's crater (Smash) takes the
-- floor's own slabs from it.
builtAhead.Add("MeteorFx", slabs, pieces, function()
	local thrown = table.clone(rocks())
	table.move(hots(), 1, #hots(), #thrown + 1, thrown)
	return rocks(), thrown
end)
builtAhead.Want("MeteorFx")

return meteorFx
