-- The mummies' own moments (Data/Enemies: the tomb's family), in the house look (VFX.md 30, 68): the sand a body throws
-- up as it climbs out of the floor (TEnemy.RiseSeconds), the sparks off the Sarcophagus Guard's lid when a blow from
-- in front glances off it (TEnemy.FrontGuard), the strips of linen an Embalmer winds out to the graves it raises
-- (its Wrap), the Falcon Diver's dive, slam, daze and climb, the Guard's charge and skid, the Cursed Priest's orb and
-- the curse fire it bursts into, and the Stone Colossus's stamp and its rock: the floor smashed, the boulder hauled
-- out of it, its seams beating open alight as it is swung, flown, and thrown apart in its plates where it lands
-- (mummyMoves times them). Built in code from the house sprites, the rock the place's model
-- (ReplicatedStorage.Models.Enemies.ColossusRock, Assets/models/Enemies/Mummy/rock). Stepped by EnemiesController
-- (Step) on the enemy clock, so a held match holds them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local fxLater = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxLater)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local colossusRockShapes = require(script.Parent.colossusRockShapes)
local riseBeats = require(script.Parent.riseBeats)

local mummyFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	PUFF = "rbxassetid://137289777881204",
})

local Tune = table.freeze({
	-- The tomb's sand, pale to deep (VFX.md 68: a ramp that ends dark), and the lid's gold.
	SAND_PALE = Color3.fromRGB(238, 216, 168),
	SAND = Color3.fromRGB(206, 172, 116),
	SAND_DEEP = Color3.fromRGB(122, 92, 58),
	GOLD_PALE = Color3.fromRGB(255, 240, 190),
	GOLD = Color3.fromRGB(255, 186, 52),
	GOLD_DEEP = Color3.fromRGB(176, 92, 18),
	LINEN = Color3.fromRGB(226, 206, 166),
	-- The falcon's slate feathers, the Priest's curse (its crystals' blue, ending in indigo), the Colossus's granite.
	FEATHER_PALE = Color3.fromRGB(150, 162, 196),
	FEATHER = Color3.fromRGB(88, 100, 132),
	FEATHER_DEEP = Color3.fromRGB(40, 46, 70),
	CURSE_HOT = Color3.fromRGB(228, 250, 255),
	CURSE = Color3.fromRGB(80, 196, 255),
	CURSE_DEEP = Color3.fromRGB(70, 58, 204),
	CURSE_DARK = Color3.fromRGB(30, 20, 72),
	GRANITE_PALE = Color3.fromRGB(204, 184, 188),
	GRANITE = Color3.fromRGB(155, 134, 141),
	GRANITE_DEEP = Color3.fromRGB(84, 68, 78),
	-- The Colossus's own light (its eyes, the stone in its chest, its rock's heart: the mummies' basic "fire").
	TEAL_HOT = Color3.fromRGB(236, 255, 251),
	TEAL = Color3.fromRGB(34, 220, 198),
	TEAL_DEEP = Color3.fromRGB(14, 136, 140),
	TEAL_DARK = Color3.fromRGB(10, 66, 82),
	-- A dive's slam: bars on the first frame, the flat ring's throws, sand, grains, feathers, sparks; a daze's stars
	-- (three round the head, a step apart, every DAZE_EVERY); a climb's sand and feathers.
	SLAM_BARS = 10,
	SLAM_RING = 3,
	SLAM_SAND = 10,
	SLAM_GRAINS = 14,
	SLAM_FEATHERS = 16,
	SLAM_SPARKS = 8,
	DAZE_EVERY = 0.11,
	DAZE_RADIUS = 1.1,
	DAZE_TURN = 0.9,
	CLIMB_RING = 2,
	CLIMB_FEATHERS = 5,
	-- A charge: the sand and grit kicked back each step of the run, sparks off the lid's foot, and the skid's plume.
	KICK_SAND = 3,
	KICK_GRAINS = 2,
	SCRAPE_SPARKS = 2,
	SKID_SAND = 12,
	SKID_GRAINS = 12,
	SKID_SPARKS = 9,
	SKID_RING = 2,
	-- A cast: the flare at the staff; the orb's arc (its peak at least ORB_PEAK_MIN, ORB_PEAK_SHARE of its way); its
	-- burst's bars, flames, pixels and smoke, and the fire left burning LINGER_SECONDS.
	FLARE_PIXELS = 8,
	-- A cast's charge at the staff's crystal through its wind-up: pixels drawn in from a shell CHARGE_REACH out,
	-- arriving as they die; a glow growing to CHARGE_GLOW across, trembling harder as it fills (CHARGE_TREMBLE studs at
	-- the end, growing with t^2); it fades over CHARGE_FADE once the orb is gone.
	CHARGE_REACH = 2.4,
	CHARGE_RATE = 60,
	CHARGE_GLOW = 4.2,
	CHARGE_TREMBLE = 0.12,
	CHARGE_FADE = 0.3,
	MAX_CHARGES = 8,
	ORB_PEAK_MIN = 5,
	ORB_PEAK_SHARE = 0.32,
	CURSE_BARS = 9,
	CURSE_FLAMES = 12,
	CURSE_PIXELS = 16,
	CURSE_SMOKE = 5,
	CURSE_RING = 3,
	LINGER_SECONDS = 1.3,
	LINGER_RATE = 26,
	MAX_ORBS = 8,
	MAX_LINGERS = 8,
	-- A stamp: grit chips, the flat ring, sand.
	STOMP_CHIPS = 18,
	STOMP_RING = 4,
	STOMP_SAND = 12,
	-- The flat ring's throws: this many emitters round a holder, each a narrow spread outward (a spread is a cone).
	RING_WAYS = 8,
	-- A rise, for a body R6's height (scaled by its own): its puffs, the grains thrown up and falling back.
	RISE_PUFFS = 7,
	RISE_GRAINS = 12,
	-- Each beat of a climb out (riseBeats: a hand slapped on the floor, a foot planted, a lid or a staff landing), at its
	-- Size 1: puffs, grains, and from BEAT_RING_FROM a flat ring of sand, full size past BEAT_RING_FULL_FROM and
	-- BEAT_RING_SMALL under it (two sizes only: a ring's scale is a write).
	BEAT_PUFFS = 3,
	BEAT_GRAINS = 5,
	BEAT_RING_FROM = 1,
	BEAT_RING_FULL_FROM = 1.25,
	BEAT_RING_SMALL = 0.6,
	-- A glance off the lid: its sparks, a puff of its dust, and how often its knock may sound.
	GLANCE_SPARKS = 6,
	GLANCE_DUST = 2,
	GLANCE_SOUND_GAP = 0.09,
	-- A strip of linen: its width at the hands and at the grave, how far it sags, how fast its weave runs along it.
	STRIP_WIDTH_FROM = 0.45,
	STRIP_WIDTH_TO = 0.2,
	STRIP_SAG = 2.2,
	STRIP_SPEED = 1.4,
	-- It reaches its grave over this share of the wind-up, then holds; sand curls off the grave as it is wound.
	STRIP_REACH_SECONDS = 0.35,
	STRIP_PUFF_EVERY = 0.45,
	-- Strips at once, the oldest let go first.
	MAX_STRIPS = 12,
	-- The Colossus's smash: chips, the flat rings, sand, teal pixels out of the break; its floor broken up round the
	-- fist SMASH_CRATER out for SMASH_HOLD seconds (the floor's own colour, stud chunks of SMASH_SIZE).
	SMASH_CHIPS = 16,
	SMASH_RING = 3,
	SMASH_SAND = 10,
	SMASH_PIXELS = 10,
	SMASH_CRATER = 4.5,
	SMASH_HOLD = 1.6,
	SMASH_SIZE = 0.55,
	-- A foot stamped down from the throw's stride.
	STAMP_SAND = 5,
	STAMP_GRAINS = 6,
	-- The rock: at most MAX_ROCKS out; its seams opened at most OPEN of colossusRockShapes.OPEN, a whole pixel of its
	-- map (PIXELS a stud) at a time; its glow (the appearance's EmissiveStrength) written in steps of GLOW_STEP.
	MAX_ROCKS = 4,
	PIXELS = 8,
	GLOW_STEP = 0.1,
	-- Hauled out of the floor: sand and grains poured off it every POUR_EVERY.
	POUR_EVERY = 0.07,
	POUR_SAND = 2,
	POUR_GRAINS = 3,
	-- Let go: a teal flash and pixels off it, dust shaken from it.
	RELEASE_PIXELS = 10,
	RELEASE_DUST = 4,
	-- Its trail in the air, a second each (graphics tier scales them).
	TRAIL_GRIT = 46,
	TRAIL_DUST = 16,
	TRAIL_SPARKS = 24,
	-- Its landing: bars and pixels of its light, chips, the rings thrown flat, sand, the floor broken up
	-- LAND_CRATER of its warning's radius; its plates thrown PLATE_OUT studs a second off their lines, PLATE_LIFT up.
	LAND_BARS = 12,
	LAND_PIXELS = 18,
	LAND_CHIPS = 26,
	LAND_RING = 4,
	LAND_SAND = 16,
	LAND_CRATER = 0.75,
	LAND_HOLD = 1.8,
	LAND_SIZE = 0.75,
	PLATE_OUT = NumberRange.new(10, 18),
	PLATE_LIFT = NumberRange.new(8, 15),
	MAX_PLATES = 30,
	SLABS = 60,
})

-- The curse burns in the house fire's shape (houseFire): its pale only at a pixel's birth, cooling through its blue to
-- its deep while solid, and an unlit twin in the deep.
local CURSE_RAMP = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Tune.CURSE_HOT),
	ColorSequenceKeypoint.new(0.08, Tune.CURSE),
	ColorSequenceKeypoint.new(0.45, Tune.CURSE),
	ColorSequenceKeypoint.new(0.8, Tune.CURSE_DEEP),
	ColorSequenceKeypoint.new(1, Tune.CURSE_DARK),
})
local CURSE_SHADES = ColorSequence.new(Tune.CURSE_DEEP, Tune.CURSE_DARK)

local anchor: Attachment? = nil
local bursts: { [string]: ParticleEmitter } = {}
-- The flat ring's holder: one part, RING_WAYS attachments round it facing out, each with its throw of every ring kind.
local ringHolder: Part? = nil
local ringThrows: { [string]: { ParticleEmitter } } = {}
-- The scale each ring kind's throws were last set to: a write only when it changes.
local ringScales: { [string]: number } = {}
local particles = scaledEmitters.New()
local calls: fxLater.TCalls = {}
local clock = 0
local glanceSoundAt = 0

type TStrip = { Beam: Beam, From: Attachment, To: Attachment }
local strips: { TStrip } = {}
-- Orbs in flight, each on its own carrier (pooled): from, to, the arc's peak, and its enemy-clock start and end.
type TOrb = { Carrier: Attachment, From: Vector3, To: Vector3, Peak: number, StartAt: number, EndAt: number }
local orbs: { TOrb } = {}
local freeCarriers: { Attachment } = {}
-- Curse fire left burning (pooled parts, each a box of flames over the circle), and when each goes out.
type TLinger = { Part: Part, Emitter: ParticleEmitter, Shade: ParticleEmitter, EndAt: number }
local lingers: { TLinger } = {}
local freeLingers: { TLinger } = {}
-- Charges at a staff (pooled hosts): where the crystal is now, when the charge began, when its orb leaves.
type TChargeHost = {
	Part: Part,
	Motes: ParticleEmitter,
	Gather: ParticleEmitter,
	Sparks: ParticleEmitter,
	Glow: ParticleEmitter,
	GlowSize: number,
}
type TCharge = { Host: TChargeHost, TipOf: () -> Vector3?, StartAt: number, ReleaseAt: number, At: Vector3 }
local charges: { TCharge } = {}
local freeChargeHosts: { TChargeHost } = {}

-- A Colossus's rock: its heart (placed), each plate on a Motor6D to it (opened through its Transform: Line, the pixel
-- last written, the place's template it is thrown as), every appearance (its glow), the trail's emitters on the
-- heart, and what was last written.
export type TRock = {
	Model: Model,
	Heart: BasePart,
	Joints: { Motor6D },
	Lines: { Vector3 },
	Pixels: { number },
	Templates: { BasePart },
	Surfaces: { SurfaceAppearance },
	Trail: { ParticleEmitter },
	Glow: number,
	IsTrailing: boolean,
}
local freeRocks: { TRock } = {}
local rocksOut = 0
local rockFolder: Folder? = nil
local HEART_OFFSET = CFrame.new(colossusRockShapes.HEART)
local HIDDEN = CFrame.new(0, -500, 0)
-- Thrown plates (the meteor's way: two low bounces, a beat lying, then sinking) and the floor broken up.
local rockPlates = thrownPieces.NewPool("ColossusRockPlates", Tune.MAX_PLATES)
rockPlates.Landed = thrownPieces.BrickLanded
local PLATE_HERO: thrownPieces.THero =
	table.freeze({ Bounce = 0.32, Bounces = 2, ReboundMax = 9, Rest = 0.5, Moved = nil, MovedBounces = 0 })
local slabs = brokenFloor.NewPool("ColossusSlabs", Tune.SLABS)
-- The Stone Colossus's own sounds (Data/Enemies/StoneColossus's Sounds.Group): its fist through the floor, its rock.
local COLOSSUS_SOUNDS = "Enemies.StoneColossus"
local rubble: { BasePart } = {}
local hasWarnedRock = false
local random = Random.new()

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

-- An emitter switched off, on the match's clock (scaledEmitters), under `parent`.
local function looseEmitter(name: string, texture: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == Sprites.BLOCK then voxels.Dress(emitter) end
	if texture == Sprites.PUFF then houseFire.Sheet(emitter) end
	emitter.LightInfluence = 0
	emitter.Enabled = false
	-- A pixel is never turned (VFX.md 30), and a streak along its flight turned off it stands crooked: only the soft
	-- puffs turn.
	emitter.Rotation = if texture == Sprites.BLOCK then NumberRange.new(0) else NumberRange.new(0, 360)
	scaledEmitters.Add(particles, emitter)
	emitter.Parent = parent
	return emitter
end

-- A burst's emitter on the shared anchor, fired by name (emit).
local function newEmitter(name: string, texture: string, parent: Instance): ParticleEmitter
	local emitter = looseEmitter(name, texture, parent)
	emitter.Rate = 0
	emitter.SpreadAngle = Vector2.new(180, 180)
	bursts[name] = emitter
	return emitter
end

-- An invisible anchored part nothing touches or sees, to emit from or carry attachments.
local function hostPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	return part
end

-- The emitters, built the first time any is drawn, on one world anchor.
local function build(): Attachment
	local made = Instance.new("Attachment")
	made.Name = "MummyBursts"
	made.Parent = Workspace.Terrain

	-- Sand heaved up round the feet: soft and heavy, not light.
	local sand = newEmitter("Sand", Sprites.PUFF, made)
	sand.EmissionDirection = Enum.NormalId.Top
	sand.SpreadAngle = Vector2.new(75, 75)
	sand.Lifetime = NumberRange.new(0.55, 0.9)
	sand.Speed = NumberRange.new(6, 12)
	sand.Drag = 4
	sand.Acceleration = Vector3.new(0, -7, 0)
	sand.Size = numbers({ 0, 1.2, 0.3, 2.4, 1, 3.2 })
	sand.Transparency = numbers({ 0, 0.15, 0.6, 0.45, 1, 1 })
	sand.Color = colors(Tune.SAND_PALE, Tune.SAND, Tune.SAND_DEEP)
	sand.LightEmission = 0

	-- Grains thrown up out of it that fall back in.
	local grains = newEmitter("Grains", Sprites.BLOCK, made)
	grains.EmissionDirection = Enum.NormalId.Top
	grains.SpreadAngle = Vector2.new(40, 40)
	grains.Lifetime = NumberRange.new(0.5, 0.8)
	grains.Speed = NumberRange.new(10, 18)
	grains.Acceleration = Vector3.new(0, -60, 0)
	grains.Size = numbers({ 0, 0.35, 1, 0.25 })
	grains.Color = colors(Tune.SAND, Tune.SAND_DEEP)
	grains.LightEmission = 0

	-- Sparks off the lid's gold: streaks that fly, slow and hang a moment before they go (VFX.md 69).
	local sparks = newEmitter("Sparks", Sprites.BLOCK, made)
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Squash = numbers({ 0, -2.4, 1, -1 })
	sparks.Lifetime = NumberRange.new(0.18, 0.32)
	sparks.Speed = NumberRange.new(22, 38)
	sparks.SpreadAngle = Vector2.new(55, 55)
	sparks.Drag = 8
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Size = numbers({ 0, 0.5, 1, 0.15 })
	sparks.Color = colors(Tune.GOLD_PALE, Tune.GOLD, Tune.GOLD_DEEP)
	sparks.LightEmission = 1
	sparks.Brightness = 1.6

	-- The dust knocked off it.
	local dust = newEmitter("Dust", Sprites.PUFF, made)
	dust.Lifetime = NumberRange.new(0.3, 0.45)
	dust.Speed = NumberRange.new(2, 5)
	dust.Drag = 5
	dust.Size = numbers({ 0, 0.8, 1, 1.8 })
	dust.Transparency = numbers({ 0, 0.3, 1, 1 })
	dust.Color = colors(Tune.SAND_PALE, Tune.SAND)
	dust.LightEmission = 0

	-- Long gold bars on a slam's first frame, gone before they slow (VFX.md 69).
	local bars = newEmitter("Bars", Sprites.BLOCK, made)
	bars.EmissionDirection = Enum.NormalId.Top
	bars.SpreadAngle = Vector2.new(70, 70)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.Squash = numbers({ 0, -3.2, 1, -1.6 })
	bars.Lifetime = NumberRange.new(0.1, 0.16)
	bars.Speed = NumberRange.new(60, 95)
	bars.Drag = 10
	bars.Size = numbers({ 0, 0.6, 1, 0.3 })
	bars.Color = colors(Tune.GOLD_PALE, Tune.GOLD, Tune.GOLD_DEEP)
	bars.LightEmission = 1
	bars.Brightness = 1.5

	-- Feathers shaken loose: thrown, then drifting down turning.
	local feathers = newEmitter("Feathers", Sprites.BLOCK, made)
	feathers.EmissionDirection = Enum.NormalId.Top
	feathers.SpreadAngle = Vector2.new(80, 80)
	feathers.Lifetime = NumberRange.new(1, 1.6)
	feathers.Speed = NumberRange.new(9, 17)
	feathers.Drag = 3.5
	feathers.Acceleration = Vector3.new(0, -4, 0)
	feathers.Size = numbers({ 0, 0.9, 0.8, 0.7, 1, 0 })
	feathers.Color = colors(Tune.FEATHER_PALE, Tune.FEATHER, Tune.FEATHER_DEEP)
	feathers.LightEmission = 0

	-- A daze's stars over the head, put down in a turning ring.
	local stars = newEmitter("Stars", Sprites.BLOCK, made)
	stars.Lifetime = NumberRange.new(0.28, 0.34)
	stars.Speed = NumberRange.new(0, 0)
	stars.Size = numbers({ 0, 0.55, 0.5, 0.45, 1, 0 })
	stars.Color = colors(Tune.GOLD_PALE, Tune.GOLD, Tune.GOLD_DEEP)
	stars.LightEmission = 1
	stars.Brightness = 1.4

	-- Wind streaking off a body diving or running, along its way.
	local wind = newEmitter("Wind", Sprites.BLOCK, made)
	wind.EmissionDirection = Enum.NormalId.Top
	wind.SpreadAngle = Vector2.new(6, 6)
	wind.Orientation = Enum.ParticleOrientation.VelocityParallel
	wind.Squash = numbers({ 0, -3, 1, -1.5 })
	wind.Lifetime = NumberRange.new(0.14, 0.2)
	wind.Speed = NumberRange.new(26, 40)
	wind.Size = numbers({ 0, 0.35, 1, 0.12 })
	wind.Color = colors(Tune.GOLD_PALE, Tune.SAND_PALE)
	wind.Transparency = numbers({ 0, 0.2, 1, 0.8 })
	wind.LightEmission = 0.6

	-- The curse: blue flames rising, pixels thrown and falling, bars on the first frame, smoke dark and unlit.
	local curseFire: houseFire.TFire = {
		Size = 1.9,
		Life = NumberRange.new(0.45, 0.75),
		Speed = NumberRange.new(7, 13),
		Spread = 35,
		Rise = 6,
		Colors = CURSE_RAMP,
		Shades = CURSE_SHADES,
	}
	houseFire.Tongue(newEmitter("CurseFlame", Sprites.BLOCK, made), curseFire)
	houseFire.Shade(newEmitter("CurseFlameShade", Sprites.BLOCK, made), curseFire)

	local pixels = newEmitter("CursePixels", Sprites.BLOCK, made)
	pixels.EmissionDirection = Enum.NormalId.Top
	pixels.SpreadAngle = Vector2.new(70, 70)
	pixels.Lifetime = NumberRange.new(0.4, 0.7)
	pixels.Speed = NumberRange.new(14, 26)
	pixels.Drag = 3
	pixels.Acceleration = Vector3.new(0, -28, 0)
	pixels.Size = numbers({ 0, 0.5, 0.7, 0.4, 1, 0 })
	pixels.Color = colors(Tune.CURSE_HOT, Tune.CURSE, Tune.CURSE_DEEP)
	pixels.LightEmission = 0.8

	local deep = newEmitter("CurseDeep", Sprites.BLOCK, made)
	deep.EmissionDirection = Enum.NormalId.Top
	deep.SpreadAngle = Vector2.new(60, 60)
	deep.Lifetime = NumberRange.new(0.45, 0.7)
	deep.Speed = NumberRange.new(10, 20)
	deep.Drag = 3
	deep.Acceleration = Vector3.new(0, -28, 0)
	deep.Size = numbers({ 0, 0.5, 1, 0.2 })
	deep.Color = colors(Tune.CURSE_DEEP, Tune.CURSE_DARK)
	deep.LightEmission = 0

	local curseBars = newEmitter("CurseBars", Sprites.BLOCK, made)
	curseBars.EmissionDirection = Enum.NormalId.Top
	curseBars.SpreadAngle = Vector2.new(28, 28)
	curseBars.Orientation = Enum.ParticleOrientation.VelocityParallel
	curseBars.Squash = numbers({ 0, -3.4, 1, -1.6 })
	curseBars.Lifetime = NumberRange.new(0.12, 0.18)
	curseBars.Speed = NumberRange.new(55, 85)
	curseBars.Drag = 10
	curseBars.Size = numbers({ 0, 0.6, 1, 0.25 })
	curseBars.Color = colors(Tune.CURSE_HOT, Tune.CURSE, Tune.CURSE_DEEP)
	curseBars.LightEmission = 1
	curseBars.Brightness = 1.5

	local smoke = newEmitter("CurseSmoke", Sprites.PUFF, made)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.SpreadAngle = Vector2.new(50, 50)
	smoke.Lifetime = NumberRange.new(0.8, 1.2)
	smoke.Speed = NumberRange.new(3, 6)
	smoke.Drag = 2
	smoke.Acceleration = Vector3.new(0, 2.5, 0)
	smoke.Size = numbers({ 0, 1.6, 1, 3.6 })
	smoke.Transparency = numbers({ 0, 0.35, 1, 1 })
	smoke.Color = colors(Tune.CURSE_DEEP, Tune.CURSE_DARK)
	smoke.LightEmission = 0

	-- The flare at the staff as it casts: one soft flash.
	local flare = newEmitter("CastFlare", Sprites.SOFT, made)
	flare.Lifetime = NumberRange.new(0.18, 0.22)
	flare.Speed = NumberRange.new(0, 0)
	flare.Size = numbers({ 0, 1.2, 0.25, 3.2, 1, 0 })
	flare.Transparency = numbers({ 0, 0.1, 1, 1 })
	flare.Color = colors(Tune.CURSE_HOT, Tune.CURSE)
	flare.LightEmission = 1

	-- The Colossus's granite knocked off the floor and its feet: chips thrown up, falling hard; a third unlit deep.
	local chips = newEmitter("Chips", Sprites.BLOCK, made)
	chips.EmissionDirection = Enum.NormalId.Top
	chips.SpreadAngle = Vector2.new(55, 55)
	chips.Lifetime = NumberRange.new(0.6, 0.9)
	chips.Speed = NumberRange.new(20, 34)
	chips.Acceleration = Vector3.new(0, -75, 0)
	chips.Size = numbers({ 0, 0.9, 1, 0.6 })
	chips.Color = colors(Tune.GRANITE_PALE, Tune.GRANITE, Tune.GRANITE_DEEP)
	chips.LightEmission = 0

	-- The Colossus's light out of its rock: pixels thrown and falling, bars on a landing's first frame, a soft flash.
	local tealPixels = newEmitter("TealPixels", Sprites.BLOCK, made)
	tealPixels.EmissionDirection = Enum.NormalId.Top
	tealPixels.SpreadAngle = Vector2.new(70, 70)
	tealPixels.Lifetime = NumberRange.new(0.4, 0.7)
	tealPixels.Speed = NumberRange.new(12, 24)
	tealPixels.Drag = 3
	tealPixels.Acceleration = Vector3.new(0, -30, 0)
	tealPixels.Size = numbers({ 0, 0.5, 0.7, 0.4, 1, 0 })
	tealPixels.Color = colors(Tune.TEAL_HOT, Tune.TEAL, Tune.TEAL_DEEP)
	tealPixels.LightEmission = 0.7

	local tealBars = newEmitter("TealBars", Sprites.BLOCK, made)
	tealBars.EmissionDirection = Enum.NormalId.Top
	tealBars.SpreadAngle = Vector2.new(72, 72)
	tealBars.Orientation = Enum.ParticleOrientation.VelocityParallel
	tealBars.Squash = numbers({ 0, -3.4, 1, -1.6 })
	tealBars.Lifetime = NumberRange.new(0.12, 0.18)
	tealBars.Speed = NumberRange.new(60, 95)
	tealBars.Drag = 10
	tealBars.Size = numbers({ 0, 0.65, 1, 0.3 })
	tealBars.Color = colors(Tune.TEAL_HOT, Tune.TEAL, Tune.TEAL_DEEP)
	tealBars.LightEmission = 1
	tealBars.Brightness = 1.5

	-- Fully additive it summed to white over a bright sky (the curse's lesson): half lit keeps its teal.
	local tealFlare = newEmitter("TealFlare", Sprites.SOFT, made)
	tealFlare.Lifetime = NumberRange.new(0.18, 0.24)
	tealFlare.Speed = NumberRange.new(0, 0)
	tealFlare.Size = numbers({ 0, 2, 0.25, 6, 1, 0 })
	tealFlare.Transparency = numbers({ 0, 0.2, 1, 1 })
	tealFlare.Color = colors(Tune.TEAL, Tune.TEAL_DEEP)
	tealFlare.LightEmission = 0.5

	return made
end

-- A dust throw facing out of a ring's holder: the floor's dust thrown flat, fast into heavy drag, standing as a hollow
-- ring and hanging (the house's flat dust, VFX.md 69).
local function newThrow(
	name: string,
	color: Color3,
	deepColor: Color3,
	light: number,
	opacity: number,
	parent: Attachment
)
	local throw = looseEmitter(name, Sprites.PUFF, parent)
	throw.Rate = 0
	throw.EmissionDirection = Enum.NormalId.Front
	throw.SpreadAngle = Vector2.new(22, 7)
	throw.Lifetime = NumberRange.new(0.8, 1.2)
	throw.Speed = NumberRange.new(40, 70)
	throw.Drag = 8
	throw.Acceleration = Vector3.new(0, 1.5, 0)
	throw.RotSpeed = NumberRange.new(-40, 40)
	throw.Size = numbers({ 0, 1.2, 0.25, 2.6, 1, 3.6 })
	throw.Transparency = numbers({ 0, 1 - opacity, 0.4, 1 - opacity * 0.8, 1, 1 })
	throw.Color = colors(color, deepColor)
	throw.LightEmission = light
	local list = ringThrows[name]
	if not list then
		list = {}
		ringThrows[name] = list
	end
	table.insert(list, throw)
end

local function buildRing(): Part
	local holder = hostPart("MummyRing")
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	for way = 1, Tune.RING_WAYS do
		local attachment = Instance.new("Attachment")
		attachment.CFrame = CFrame.Angles(0, (way - 1) / Tune.RING_WAYS * 2 * math.pi, 0)
		attachment.Parent = holder
		newThrow("RingSand", Tune.SAND, Tune.SAND_DEEP, 0, 0.45, attachment)
		newThrow("RingCurse", Tune.CURSE, Tune.CURSE_DEEP, 0.5, 0.45, attachment)
		-- Grey on the sand it lands on reads only near solid.
		newThrow("RingGranite", Tune.GRANITE_PALE, Tune.GRANITE_DEEP, 0, 0.7, attachment)
	end
	holder.Parent = Workspace.Terrain
	return holder
end

-- A flat ring of `name` (RingSand, RingCurse, RingGranite) round `at`: `count` from each of its throws, `scale` its
-- speed (its reach).
local function ring(name: string, count: number, at: Vector3, scale: number)
	if count <= 0 then return end
	local holder = ringHolder or buildRing()
	ringHolder = holder
	holder.CFrame = CFrame.new(at)
	local throws = ringThrows[name]
	if ringScales[name] ~= scale then
		ringScales[name] = scale
		for _, throw in throws do
			throw.Speed = NumberRange.new(40 * scale, 70 * scale)
		end
	end
	for _, throw in throws do
		fxBudget.Emit(throw, count, at)
	end
end

local function emit(name: string, count: number, at: Vector3, direction: Vector3?)
	if count <= 0 then return end
	local made = anchor or build()
	anchor = made
	made.WorldPosition = at
	made.WorldCFrame = if direction and direction.Magnitude > 1e-3
		then CFrame.lookAt(at, at + direction) * CFrame.Angles(-math.pi / 2, 0, 0)
		else CFrame.new(at)
	fxBudget.Emit(bursts[name], count, at)
end

-- A body `height` studs tall climbing out of the floor at `feet`: sand heaved up round it and grains falling back.
function mummyFx.Rise(feet: Vector3, height: number)
	local scale = math.clamp(height / 5, 0.7, 2)
	emit("Sand", math.round(Tune.RISE_PUFFS * scale), feet + Vector3.yAxis * 0.3)
	emit("Grains", math.round(Tune.RISE_GRAINS * scale), feet + Vector3.yAxis * 0.2)
end

-- The beats of a body of `set` climbing out of the floor (riseBeats), `root` its ground frame (riseBeats' X and Z are
-- along its own: the body faces its ZVector), `age` seconds into its rise: the sand each hand, foot, lid or staff throws
-- up as it breaks the floor or lands on it, each at its moment on the enemy clock. Beats already past are skipped.
function mummyFx.RiseBeats(set: string, root: CFrame, age: number)
	local beats = riseBeats[set]
	if not beats then return end
	for _, beat in beats do
		if beat.At < age then continue end
		local at = root:PointToWorldSpace(Vector3.new(beat.X, 0, beat.Z))
		local size = beat.Size
		fxLater.Add(calls, clock + beat.At - age, function()
			emit("Sand", math.round(Tune.BEAT_PUFFS * size), at + Vector3.yAxis * 0.25)
			emit("Grains", math.round(Tune.BEAT_GRAINS * size), at + Vector3.yAxis * 0.15)
			if size >= Tune.BEAT_RING_FROM then
				local scale = if size > Tune.BEAT_RING_FULL_FROM then 1 else Tune.BEAT_RING_SMALL
				ring("RingSand", 1, at + Vector3.yAxis * 0.15, scale)
			end
		end)
	end
end

-- A blow glancing off a guard's lid at `at`, from `from`: sparks thrown back toward whoever dealt it and a stone knock.
function mummyFx.Glance(at: Vector3, from: Vector3?)
	local back = if from then (from - at) * Vector3.new(1, 0, 1) else nil
	emit("Sparks", Tune.GLANCE_SPARKS, at, if back then back + Vector3.yAxis * back.Magnitude * 0.4 else nil)
	emit("Dust", Tune.GLANCE_DUST, at)
	local now = os.clock()
	if now - glanceSoundAt < Tune.GLANCE_SOUND_GAP then return end
	glanceSoundAt = now
	SoundsCore.PlayWorldNamed("Enemies.SarcophagusGuard", "Glance", at)
end

local function release(strip: TStrip)
	strip.Beam:Destroy()
	strip.From:Destroy()
	strip.To:Destroy()
end

-- A strip of linen from `hands` out to the grave at `grave`, held `seconds` (an Embalmer's Wrap), sand curling off
-- the grave as it is wound.
function mummyFx.Strip(hands: Vector3, grave: Vector3, seconds: number)
	if #strips >= Tune.MAX_STRIPS then release(table.remove(strips, 1) :: TStrip) end
	local from = Instance.new("Attachment")
	from.Name = "LinenFrom"
	from.WorldPosition = hands
	from.Parent = Workspace.Terrain
	local to = Instance.new("Attachment")
	to.Name = "LinenTo"
	to.WorldPosition = hands
	to.Parent = Workspace.Terrain
	local beam = Instance.new("Beam")
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Color = ColorSequence.new(Tune.LINEN)
	beam.LightInfluence = 1
	beam.LightEmission = 0
	beam.Width0 = Tune.STRIP_WIDTH_FROM
	beam.Width1 = Tune.STRIP_WIDTH_TO
	beam.Segments = 12
	beam.CurveSize0 = Tune.STRIP_SAG
	beam.CurveSize1 = -Tune.STRIP_SAG * 0.5
	beam.FaceCamera = true
	beam.Texture = Sprites.BLOCK
	beam.TextureMode = Enum.TextureMode.Static
	beam.TextureLength = 1.5
	beam.TextureSpeed = Tune.STRIP_SPEED
	beam.Transparency = NumberSequence.new(0)
	beam.Parent = from
	local strip: TStrip = { Beam = beam, From = from, To = to }
	table.insert(strips, strip)

	-- It reaches out in steps (a few writes, never one a frame), then sand curls off the grave while it holds.
	local reach = Tune.STRIP_REACH_SECONDS
	for step = 1, 4 do
		fxLater.Add(calls, clock + reach * step / 4, function()
			if to.Parent then to.WorldPosition = hands:Lerp(grave, step / 4) end
		end)
	end
	local puffAt = reach
	while puffAt < seconds do
		fxLater.Add(calls, clock + puffAt, function()
			if to.Parent then emit("Sand", 2, grave + Vector3.yAxis * 0.4) end
		end)
		puffAt += Tune.STRIP_PUFF_EVERY
	end
	fxLater.Add(calls, clock + seconds, function()
		local index = table.find(strips, strip)
		if not index then return end
		table.remove(strips, index)
		release(strip)
	end)
end

-- A diving body slamming into the floor at `at` (`scale` its size against R6's): gold bars and sparks on the first
-- frame, the floor thrown flat round it and heaved up, grains, and feathers shaken loose drifting down.
function mummyFx.Slam(at: Vector3, scale: number)
	local up = at + Vector3.yAxis * 0.3
	emit("Bars", math.round(Tune.SLAM_BARS * scale), up)
	emit("Sparks", math.round(Tune.SLAM_SPARKS * scale), up, Vector3.yAxis)
	ring("RingSand", Tune.SLAM_RING, at + Vector3.yAxis * 0.2, scale)
	emit("Sand", math.round(Tune.SLAM_SAND * scale), up)
	emit("Grains", math.round(Tune.SLAM_GRAINS * scale), up)
	fxLater.Add(calls, clock + 0.05, function()
		emit("Feathers", math.round(Tune.SLAM_FEATHERS * scale), at + Vector3.yAxis * 1.5)
	end)
end

-- Stars turning round a dazed head at `head` for `seconds`.
function mummyFx.Daze(head: Vector3, seconds: number)
	local turn = 0
	local at = 0
	while at < seconds do
		local spin = turn
		fxLater.Add(calls, clock + at, function()
			for star = 0, 2 do
				local angle = spin + star * 2 * math.pi / 3
				local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * Tune.DAZE_RADIUS
				emit("Stars", 1, head + offset)
			end
		end)
		turn += Tune.DAZE_TURN
		at += Tune.DAZE_EVERY
	end
end

-- A body beating up off the floor at `feet`: the floor blown flat round it and feathers.
function mummyFx.Climb(feet: Vector3)
	ring("RingSand", Tune.CLIMB_RING, feet + Vector3.yAxis * 0.2, 0.7)
	emit("Feathers", Tune.CLIMB_FEATHERS, feet + Vector3.yAxis * 1.2)
end

-- Wind streaking off a body at `at` moving along `direction` (its speed's way).
function mummyFx.Wind(at: Vector3, direction: Vector3)
	emit("Wind", 2, at, direction)
end

-- A step of a charge at `feet` running along `direction`: sand and grit kicked back and up behind it, and sparks off
-- the lid's foot at `lid` streaking back.
function mummyFx.Kick(feet: Vector3, direction: Vector3, lid: Vector3)
	local back = -direction + Vector3.yAxis * 0.8
	emit("Sand", Tune.KICK_SAND, feet + Vector3.yAxis * 0.3, back)
	emit("Grains", Tune.KICK_GRAINS, feet + Vector3.yAxis * 0.2, back)
	emit("Sparks", Tune.SCRAPE_SPARKS, lid, -direction + Vector3.yAxis * 0.35)
end

-- A charge sliding to a stop at `feet` along `direction`: a plume of sand thrown on ahead, the floor thrown flat,
-- grit, and a fan of sparks off the lid.
function mummyFx.Skid(feet: Vector3, direction: Vector3, lid: Vector3)
	local ahead = direction + Vector3.yAxis * 0.9
	emit("Sand", Tune.SKID_SAND, feet + direction * 0.8 + Vector3.yAxis * 0.4, ahead)
	emit("Grains", Tune.SKID_GRAINS, feet + direction * 0.8 + Vector3.yAxis * 0.2, ahead)
	emit("Sparks", Tune.SKID_SPARKS, lid, ahead)
	ring("RingSand", Tune.SKID_RING, feet + Vector3.yAxis * 0.2, 0.8)
end

-- The flash at a staff's crystal at `at` as it casts.
function mummyFx.Flare(at: Vector3)
	emit("CastFlare", 1, at)
	emit("CursePixels", Tune.FLARE_PIXELS, at)
end

-- A cursed burst on the floor at `at` over a circle `radius` wide: bars and pixels on the first frame, blue flames,
-- the floor's flat ring in the curse's colour, dark smoke after, and fire left burning over the circle.
function mummyFx.Curse(at: Vector3, radius: number)
	local scale = math.clamp(radius / 6, 0.6, 1.8)
	local up = at + Vector3.yAxis * 0.4
	emit("CurseBars", math.round(Tune.CURSE_BARS * scale), up)
	emit("CursePixels", math.round(Tune.CURSE_PIXELS * scale * 0.66), up)
	emit("CurseDeep", math.round(Tune.CURSE_PIXELS * scale * 0.34), up)
	emit("CurseFlame", math.round(Tune.CURSE_FLAMES * scale), up)
	emit("CurseFlameShade", math.round(Tune.CURSE_FLAMES * 0.5 * scale), up)
	ring("RingCurse", Tune.CURSE_RING, at + Vector3.yAxis * 0.2, scale * 0.8)
	fxLater.Add(calls, clock + 0.1, function()
		emit("CurseSmoke", math.round(Tune.CURSE_SMOKE * scale), up)
	end)

	local linger = table.remove(freeLingers)
	if not linger then
		if #lingers >= Tune.MAX_LINGERS then return end
		local part = hostPart("CurseFire")
		local lingerFire: houseFire.TFire = {
			Size = 1.1,
			Life = NumberRange.new(0.4, 0.7),
			Speed = NumberRange.new(3, 6),
			Spread = 10,
			Rise = 5,
			Drag = 0,
			Colors = CURSE_RAMP,
			Shades = CURSE_SHADES,
		}
		local fire = houseFire.Tongue(looseEmitter("Linger", Sprites.BLOCK, part), lingerFire)
		local shade = houseFire.Shade(looseEmitter("LingerShade", Sprites.BLOCK, part), lingerFire)
		part.Parent = Workspace.Terrain
		linger = { Part = part, Emitter = fire, Shade = shade, EndAt = 0 }
	end
	local held = linger :: TLinger
	held.Part.Size = Vector3.new(radius * 1.5, 0.3, radius * 1.5)
	held.Part.CFrame = CFrame.new(at + Vector3.yAxis * 0.3)
	held.Emitter.Rate = Tune.LINGER_RATE * scale
	held.Emitter.Enabled = true
	held.Shade.Rate = Tune.LINGER_RATE * 0.5 * scale
	held.Shade.Enabled = true
	held.EndAt = clock + Tune.LINGER_SECONDS
	table.insert(lingers, held)
end

local function newCarrier(): Attachment
	local carrier = Instance.new("Attachment")
	carrier.Name = "CurseOrb"

	-- A hot core and its halo ride the orb; pixels and dark ones fall off behind it as its trail.
	local core = looseEmitter("Core", Sprites.SOFT, carrier)
	core.Speed = NumberRange.new(0, 0)
	core.LockedToPart = true
	core.Rate = 30
	core.Lifetime = NumberRange.new(0.1, 0.12)
	core.Size = numbers({ 0, 1.1, 0.5, 1.5, 1, 1.1 })
	core.Color = colors(Tune.CURSE, Tune.CURSE_DEEP)
	-- Fully additive it summed to white over a bright sky: half lit keeps the curse's blue.
	core.LightEmission = 0.5
	local halo = looseEmitter("Halo", Sprites.SOFT, carrier)
	halo.Speed = NumberRange.new(0, 0)
	halo.LockedToPart = true
	halo.Rate = 20
	halo.Lifetime = NumberRange.new(0.12, 0.15)
	halo.Size = numbers({ 0, 2.8, 1, 3.6 })
	halo.Transparency = numbers({ 0, 0.3, 1, 0.85 })
	halo.Color = colors(Tune.CURSE, Tune.CURSE_DEEP)
	halo.LightEmission = 0.5
	local trail = looseEmitter("Trail", Sprites.BLOCK, carrier)
	trail.Rate = 60
	trail.Lifetime = NumberRange.new(0.35, 0.55)
	trail.Speed = NumberRange.new(0, 1.5)
	trail.SpreadAngle = Vector2.new(180, 180)
	trail.Acceleration = Vector3.new(0, -3, 0)
	trail.Size = numbers({ 0, 0.9, 1, 0 })
	trail.Color = colors(Tune.CURSE_HOT, Tune.CURSE, Tune.CURSE_DEEP)
	trail.LightEmission = 0.6
	local trailDeep = looseEmitter("TrailDeep", Sprites.BLOCK, carrier)
	trailDeep.Rate = 15
	trailDeep.Lifetime = NumberRange.new(0.35, 0.5)
	trailDeep.Speed = NumberRange.new(0, 1)
	trailDeep.SpreadAngle = Vector2.new(180, 180)
	trailDeep.Size = numbers({ 0, 0.5, 1, 0 })
	trailDeep.Color = colors(Tune.CURSE_DEEP, Tune.CURSE_DARK)
	trailDeep.LightEmission = 0
	carrier.Parent = Workspace.Terrain
	return carrier
end

local function setCarrier(carrier: Attachment, isOn: boolean)
	for _, child in carrier:GetChildren() do
		if child:IsA("ParticleEmitter") then child.Enabled = isOn end
	end
end

-- A cursed orb flown from `from` onto `to` over `seconds` in an arc, bursting into curse fire `radius` wide there.
function mummyFx.Orb(from: Vector3, to: Vector3, seconds: number, radius: number)
	if #orbs >= Tune.MAX_ORBS then return end
	local carrier = table.remove(freeCarriers) or newCarrier()
	carrier.WorldPosition = from
	setCarrier(carrier, true)
	local flat = (to - from) * Vector3.new(1, 0, 1)
	local peak = math.max(Tune.ORB_PEAK_MIN, flat.Magnitude * Tune.ORB_PEAK_SHARE)
	table.insert(orbs, {
		Carrier = carrier,
		From = from,
		To = to,
		Peak = peak,
		StartAt = clock,
		EndAt = clock + math.max(seconds, 0.05),
	})
	mummyFx.Flare(from)
	-- From half way: a sound is put down once, and the orb crosses the arena in the length of this one.
	SoundsCore.PlayWorldNamed("Enemies.CursedPriest", "Orb", from:Lerp(to, 0.5))
	fxLater.Add(calls, clock + seconds, function()
		mummyFx.Curse(to, radius)
	end)
end

local function newChargeHost(): TChargeHost
	-- A sphere whose surface emits inward: the pixels fly in from the shell and die on the crystal.
	local part = hostPart("CurseCharge")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * Tune.CHARGE_REACH * 2
	-- On a part an emitter fills its volume: what comes off the crystal itself is on an attachment at its middle.
	local middle = Instance.new("Attachment")
	middle.Parent = part

	-- The house's gather (the crossbow's, the axe's): pixels born on the sphere flying into its middle, a life of its
	-- radius over their speed landing them there, and thin streaks of light along their flight (squashed wide, a
	-- VelocityParallel picture's width being along the flight), both locked to the host so they follow the staff.
	local function inward(emitter: ParticleEmitter, speed: number)
		emitter.Shape = Enum.ParticleEmitterShape.Sphere
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
		emitter.LockedToPart = true
		local life = Tune.CHARGE_REACH / speed
		emitter.Lifetime = NumberRange.new(life * 0.9, life * 0.97)
		emitter.Speed = NumberRange.new(speed, speed)
	end

	local motes = looseEmitter("Motes", Sprites.BLOCK, part)
	inward(motes, 9)
	motes.Size = numbers({ 0, 0.2, 0.5, 0.45, 1, 0.2 })
	motes.Transparency = numbers({ 0, 1, 0.2, 0, 0.85, 0, 1, 0.3 })
	motes.Color = colors(Tune.CURSE_DEEP, Tune.CURSE, Tune.CURSE_HOT)
	motes.LightEmission = 1
	motes.Brightness = 1.8

	local gather = looseEmitter("Gather", Sprites.BLOCK, part)
	inward(gather, 13)
	gather.Orientation = Enum.ParticleOrientation.VelocityParallel
	gather.Squash = numbers({ 0, -3, 1, -3 })
	gather.Size = numbers({ 0, 0.07, 0.5, 0.14, 1, 0.06 })
	gather.Transparency = numbers({ 0, 1, 0.25, 0.2, 0.85, 0.1, 1, 0.6 })
	gather.Color = colors(Tune.CURSE_DEEP, Tune.CURSE, Tune.CURSE_HOT)
	gather.LightEmission = 1
	gather.Brightness = 1.6

	-- Crackles thrown off the crystal as it fills.
	local sparks = looseEmitter("Sparks", Sprites.BLOCK, middle)
	sparks.Lifetime = NumberRange.new(0.15, 0.25)
	sparks.Speed = NumberRange.new(5, 10)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 6
	sparks.Size = numbers({ 0, 0.35, 1, 0 })
	sparks.Color = colors(Tune.CURSE_HOT, Tune.CURSE)
	sparks.LightEmission = 1

	-- The glow on the crystal, riding it: its size set as it grows and fades.
	local glow = looseEmitter("Glow", Sprites.SOFT, middle)
	glow.LockedToPart = true
	glow.Rate = 24
	glow.Lifetime = NumberRange.new(0.12, 0.14)
	glow.Speed = NumberRange.new(0, 0)
	glow.Transparency = numbers({ 0, 0.25, 1, 0.7 })
	glow.Color = colors(Tune.CURSE, Tune.CURSE_DEEP)
	glow.LightEmission = 0.6

	part.Parent = Workspace.Terrain
	return { Part = part, Motes = motes, Gather = gather, Sparks = sparks, Glow = glow, GlowSize = 0 }
end

local function setChargeHost(host: TChargeHost, isOn: boolean)
	host.Motes.Enabled = isOn
	host.Gather.Enabled = isOn
	host.Sparks.Enabled = isOn
	host.Glow.Enabled = isOn
end

-- A curse gathering at a staff's crystal (where `tipOf` says it is each frame) for `seconds` before its orb leaves:
-- pixels drawn in, crackles and a glow growing and trembling, fading after.
function mummyFx.Charge(tipOf: () -> Vector3?, seconds: number)
	local at = tipOf()
	if not at then return end
	local host = table.remove(freeChargeHosts)
	if not host then
		if #charges >= Tune.MAX_CHARGES then return end
		host = newChargeHost()
	end
	local held = host :: TChargeHost
	held.Part.CFrame = CFrame.new(at)
	held.Motes.Rate = Tune.CHARGE_RATE * 0.25
	held.Gather.Rate = Tune.CHARGE_RATE * 0.4
	held.Sparks.Rate = 0
	held.Glow.Size = NumberSequence.new(0.2)
	held.GlowSize = 0.2
	setChargeHost(held, true)
	table.insert(charges, { Host = held, TipOf = tipOf, StartAt = clock, ReleaseAt = clock + seconds, At = at })
end

-- A granite stamp at `at` rolling a ring `radius` wide: chips knocked up, the floor thrown flat, sand heaved.
function mummyFx.Stomp(at: Vector3, radius: number)
	local scale = math.clamp(radius / 10, 0.7, 1.6)
	local up = at + Vector3.yAxis * 0.3
	emit("Chips", math.round(Tune.STOMP_CHIPS * scale), up)
	ring("RingGranite", Tune.STOMP_RING, at + Vector3.yAxis * 0.2, scale)
	ring("RingSand", Tune.STOMP_RING - 1, at + Vector3.yAxis * 0.2, scale * 0.8)
	emit("Sand", math.round(Tune.STOMP_SAND * scale), up)
	emit("Grains", math.round(Tune.STOMP_SAND * scale), up)
end

-- The floor under `at`: its colour and where it is (nil over none).
local function floorAt(at: Vector3): (Color3, Vector3?)
	local hit = sightCast(at + Vector3.yAxis * 3, Vector3.yAxis * -12)
	if not hit then return Tune.SAND, nil end
	local part = hit.Instance
	return if part:IsA("BasePart") then part.Color else Tune.SAND, hit.Position
end

-- The stud chunks the floor is broken into, built once, narrowest first (brokenFloor's templates).
local function rubbleTemplates(): { BasePart }
	if #rubble > 0 then return rubble end
	for i, size in { Vector3.new(2, 1.6, 1.6), Vector3.new(3, 2.2, 2.2), Vector3.new(4, 3, 2.6) } do
		local chunk = hostPart(`Chunk{i}`)
		chunk.Size = size
		chunk.Transparency = 0
		chunk.TopSurface = Enum.SurfaceType.Studs
		chunk.BottomSurface = Enum.SurfaceType.Inlet
		rubble[i] = chunk
	end
	return rubble
end

-- The Colossus's fist through the floor at `fist`: granite chips knocked up, the floor thrown flat and broken up round
-- it in its own colour, sand heaved, and its rock's light through the break.
function mummyFx.Smash(fist: Vector3)
	local color, floor = floorAt(fist)
	local at = if floor then floor else fist
	local up = at + Vector3.yAxis * 0.3
	emit("Chips", Tune.SMASH_CHIPS, up)
	ring("RingGranite", Tune.SMASH_RING, at + Vector3.yAxis * 0.2, 0.8)
	ring("RingSand", Tune.SMASH_RING - 1, at + Vector3.yAxis * 0.2, 0.7)
	emit("Sand", Tune.SMASH_SAND, up)
	emit("Grains", Tune.SMASH_SAND, up)
	emit("TealPixels", Tune.SMASH_PIXELS, up)
	SoundsCore.PlayWorldNamed(COLOSSUS_SOUNDS, "ThrowSmash", at)
	if floor then
		brokenFloor.Crater(slabs, rubbleTemplates(), floor, color, Tune.SMASH_CRATER, Tune.SMASH_HOLD, {
			Size = Tune.SMASH_SIZE,
		})
	end
end

-- A foot of the Colossus stamped down at `feet` from its stride.
function mummyFx.Stamp(feet: Vector3)
	local _, floor = floorAt(feet)
	local at = if floor then floor else feet
	ring("RingSand", 1, at + Vector3.yAxis * 0.15, 0.6)
	emit("Sand", Tune.STAMP_SAND, at + Vector3.yAxis * 0.3)
	emit("Grains", Tune.STAMP_GRAINS, at + Vector3.yAxis * 0.2)
end

-- The trail's emitters on a rock's heart: grit and sand falling off behind it, pixels of its light.
local function newTrail(heart: BasePart): { ParticleEmitter }
	local carrier = Instance.new("Attachment")
	carrier.Name = "Trail"
	carrier.Parent = heart
	local grit = looseEmitter("Grit", Sprites.BLOCK, carrier)
	grit.Lifetime = NumberRange.new(0.5, 0.8)
	grit.Speed = NumberRange.new(1, 4)
	grit.SpreadAngle = Vector2.new(180, 180)
	grit.Acceleration = Vector3.new(0, -40, 0)
	grit.Size = numbers({ 0, 0.55, 1, 0.35 })
	grit.Color = colors(Tune.GRANITE_PALE, Tune.GRANITE, Tune.GRANITE_DEEP)
	grit.LightEmission = 0
	local dust = looseEmitter("Dust", Sprites.PUFF, carrier)
	dust.Lifetime = NumberRange.new(0.5, 0.8)
	dust.Speed = NumberRange.new(0.5, 2)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Drag = 3
	dust.Size = numbers({ 0, 1.6, 1, 3.2 })
	dust.Transparency = numbers({ 0, 0.4, 1, 1 })
	dust.Color = colors(Tune.SAND_PALE, Tune.SAND)
	dust.LightEmission = 0
	local sparks = looseEmitter("Sparks", Sprites.BLOCK, carrier)
	sparks.Lifetime = NumberRange.new(0.3, 0.5)
	sparks.Speed = NumberRange.new(0, 2)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Acceleration = Vector3.new(0, -6, 0)
	sparks.Size = numbers({ 0, 0.5, 1, 0 })
	sparks.Color = colors(Tune.TEAL_HOT, Tune.TEAL, Tune.TEAL_DEEP)
	sparks.LightEmission = 0.6
	return { grit, dust, sparks }
end

-- A copy of the place's rock (its heart and every plate on a joint to it), or plain blocks where the place has none.
local function newRock(): TRock
	local models = ReplicatedStorage:FindFirstChild("Models")
	local enemies = if models then models:FindFirstChild("Enemies") else nil
	local source = if enemies then enemies:FindFirstChild("ColossusRock") else nil
	if not source and not hasWarnedRock then
		hasWarnedRock = true
		warn("mummyFx: no ReplicatedStorage.Models.Enemies.ColossusRock, its rock drawn as a block")
	end
	if not rockFolder then
		local made = Instance.new("Folder")
		made.Name = "ColossusRocks"
		made.Parent = Workspace
		rockFolder = made
	end
	local folder = rockFolder :: Folder

	local model = Instance.new("Model")
	model.Name = "ColossusRock"
	local heartTemplate = if source then source:FindFirstChild("Heart") else nil
	local heart: BasePart
	if heartTemplate and heartTemplate:IsA("BasePart") then
		heart = heartTemplate:Clone()
	else
		heart = hostPart("Heart")
		heart.Size = Vector3.new(4.6, 4.4, 4.6)
		heart.Transparency = 0
		heart.Color = Tune.GRANITE
	end
	heart.Name = "Heart"
	heart.Anchored = true
	heart.CFrame = HIDDEN
	heart.Parent = model

	local surfaces: { SurfaceAppearance } = {}
	local found = heart:FindFirstChildOfClass("SurfaceAppearance")
	if found then table.insert(surfaces, found) end
	local joints, lines, pixels, templates = {}, {}, {}, {}
	for _, plate in colossusRockShapes.PLATES do
		local template = if source then source:FindFirstChild(plate.Name) else nil
		if not template or not template:IsA("BasePart") then continue end
		local part = template:Clone()
		part.Anchored = false
		local joint = Instance.new("Motor6D")
		joint.Part0, joint.Part1 = heart, part
		joint.C0 = CFrame.new(plate.Middle - colossusRockShapes.HEART)
		joint.Parent = part
		part.Parent = model
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		if surface then table.insert(surfaces, surface) end
		table.insert(joints, joint)
		table.insert(lines, plate.Line)
		table.insert(pixels, 0)
		table.insert(templates, template)
	end
	model.Parent = folder

	return {
		Model = model,
		Heart = heart,
		Joints = joints,
		Lines = lines,
		Pixels = pixels,
		Templates = templates,
		Surfaces = surfaces,
		Trail = newTrail(heart),
		Glow = -1,
		IsTrailing = false,
	}
end

-- A rock to throw: one freed before, or a new one; nil with MAX_ROCKS out.
function mummyFx.TakeRock(): TRock?
	if rocksOut >= Tune.MAX_ROCKS then return nil end
	rocksOut += 1
	return table.remove(freeRocks) or newRock()
end

local function setTrail(rock: TRock, isOn: boolean)
	if rock.IsTrailing == isOn then return end
	rock.IsTrailing = isOn
	local scale = fxBudget.Scale()
	local rates = { Tune.TRAIL_GRIT, Tune.TRAIL_DUST, Tune.TRAIL_SPARKS }
	for i, emitter in rock.Trail do
		emitter.Rate = rates[i] * scale
		emitter.Enabled = isOn
	end
end

-- Done with: out of sight, its seams shut by its next PlaceRock, kept for the next throw.
function mummyFx.FreeRock(rock: TRock)
	setTrail(rock, false)
	rock.Heart.CFrame = HIDDEN
	rocksOut = math.max(rocksOut - 1, 0)
	table.insert(freeRocks, rock)
end

-- The rock's middle at `cf`, its seams `open` (0 shut to 1 as far as they go) and its heart's light `glow` (the
-- appearances' EmissiveStrength), each written only when it changes (a pixel of the map, a step of the glow).
function mummyFx.PlaceRock(rock: TRock, cf: CFrame, open: number, glow: number)
	rock.Heart.CFrame = cf * HEART_OFFSET
	local pixel = math.round(colossusRockShapes.OPEN * Tune.PIXELS * math.clamp(open, 0, 1))
	local pixels, lines = rock.Pixels, rock.Lines
	for i, joint in rock.Joints do
		if pixels[i] == pixel then continue end
		pixels[i] = pixel
		joint.Transform = CFrame.new(lines[i] * (pixel / Tune.PIXELS))
	end
	local stepped = math.round(glow / Tune.GLOW_STEP) * Tune.GLOW_STEP
	if stepped == rock.Glow then return end
	rock.Glow = stepped
	for _, surface in rock.Surfaces do
		surface.EmissiveStrength = stepped
	end
end

-- Sand and grains poured off a rock at `at` as it is hauled out of the floor.
function mummyFx.Pour(at: Vector3)
	emit("Sand", Tune.POUR_SAND, at)
	emit("Grains", Tune.POUR_GRAINS, at)
end

-- A rock let go at `at`: a flash of its light, pixels of it and dust shaken off, and its trail on.
function mummyFx.Release(rock: TRock, at: Vector3)
	emit("TealFlare", 1, at)
	emit("TealPixels", Tune.RELEASE_PIXELS, at)
	emit("Sand", Tune.RELEASE_DUST, at)
	setTrail(rock, true)
	-- Riding the rock: it rushes past whoever it flies at (heard louder as it comes).
	SoundsCore.PlayNamedOnPart(COLOSSUS_SOUNDS, "RockFlight", rock.Heart)
end

-- Every plate of `rock` (its heart's middle at `middle`) thrown off along its line from `from`, over a floor at
-- `floorY`, `scale` as hard.
local function throwPlates(rock: TRock, from: Vector3, floorY: number, scale: number)
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - from).Magnitude else 0
	local allowed = thrownPieces.Allowed(rockPlates, #rock.Joints, distance)
	local heart = rock.Heart.CFrame
	for i, joint in rock.Joints do
		if i > allowed then break end
		local at = (heart * joint.C0 * joint.Transform).Position
		local line = heart:VectorToWorldSpace(rock.Lines[i])
		local flat = Vector3.new(line.X, 0, line.Z)
		if flat.Magnitude < 0.2 then flat = Vector3.new(math.cos(i), 0, math.sin(i)) end
		local velocity = flat.Unit * random:NextNumber(Tune.PLATE_OUT.Min, Tune.PLATE_OUT.Max) * scale
			+ Vector3.yAxis * random:NextNumber(Tune.PLATE_LIFT.Min, Tune.PLATE_LIFT.Max) * scale
		thrownPieces.ThrowHero(rockPlates, rock.Templates[i], nil, at, velocity, floorY, PLATE_HERO)
	end
end

-- A rock down on its warning at `center` (`radius` out): its plates thrown off the blow, its light burst out of it
-- (bars, pixels, a flash), granite chips, the floor thrown flat and heaved, and broken up round it in its own colour.
function mummyFx.LandRock(rock: TRock, center: Vector3, radius: number)
	local color, floor = floorAt(center)
	local at = if floor then floor else center
	local scale = math.clamp(radius / 7, 0.7, 1.4)
	throwPlates(rock, at + Vector3.yAxis * 1.6, at.Y, 1)
	mummyFx.FreeRock(rock)
	local up = at + Vector3.yAxis * 0.6
	emit("TealBars", math.round(Tune.LAND_BARS * scale), up)
	emit("TealPixels", math.round(Tune.LAND_PIXELS * scale), up)
	emit("TealFlare", 1, up)
	emit("Chips", math.round(Tune.LAND_CHIPS * scale), up)
	ring("RingGranite", Tune.LAND_RING, at + Vector3.yAxis * 0.2, scale)
	ring("RingSand", Tune.LAND_RING - 1, at + Vector3.yAxis * 0.2, scale * 0.85)
	emit("Sand", math.round(Tune.LAND_SAND * scale), up)
	emit("Grains", math.round(Tune.LAND_SAND * scale), up)
	if floor then
		brokenFloor.Crater(slabs, rubbleTemplates(), floor, color, radius * Tune.LAND_CRATER, Tune.LAND_HOLD, {
			Size = Tune.LAND_SIZE,
		})
	end
end

-- A rock dropped where it is (its thrower fell holding it): its plates fall apart off it, a little of its light.
function mummyFx.DropRock(rock: TRock)
	local at = rock.Heart.Position
	local _, floor = floorAt(at)
	throwPlates(rock, at, if floor then floor.Y else at.Y - 3, 0.4)
	emit("TealPixels", Tune.RELEASE_PIXELS, at)
	emit("Sand", Tune.RELEASE_DUST, at)
	mummyFx.FreeRock(rock)
end

-- Every strip, orb and fire let go at once (the match over).
function mummyFx.Clear()
	for _, strip in strips do
		release(strip)
	end
	table.clear(strips)
	for _, orb in orbs do
		setCarrier(orb.Carrier, false)
		table.insert(freeCarriers, orb.Carrier)
	end
	table.clear(orbs)
	for _, linger in lingers do
		linger.Emitter.Enabled = false
		linger.Shade.Enabled = false
		table.insert(freeLingers, linger)
	end
	table.clear(lingers)
	for _, charge in charges do
		setChargeHost(charge.Host, false)
		table.insert(freeChargeHosts, charge.Host)
	end
	table.clear(charges)
	table.clear(calls)
end

-- Each orb's place on its arc at `now`, and its carrier given back once it lands.
local function stepOrbs(now: number)
	for i = #orbs, 1, -1 do
		local orb = orbs[i]
		local t = math.clamp((now - orb.StartAt) / (orb.EndAt - orb.StartAt), 0, 1)
		orb.Carrier.WorldPosition = orb.From:Lerp(orb.To, t) + Vector3.yAxis * (orb.Peak * 4 * t * (1 - t))
		if t < 1 then continue end
		setCarrier(orb.Carrier, false)
		table.insert(freeCarriers, orb.Carrier)
		orbs[i] = orbs[#orbs]
		orbs[#orbs] = nil
	end
end

-- Each charge's host on its crystal: filling until its orb leaves (the gather and crackles quickening, the glow
-- growing in steps of a tenth, trembling with t^2), then its glow shrinking away.
local function stepCharges(now: number)
	for i = #charges, 1, -1 do
		local charge = charges[i]
		local host = charge.Host
		local tip = charge.TipOf()
		if tip then charge.At = tip end
		local fill = math.clamp((now - charge.StartAt) / math.max(charge.ReleaseAt - charge.StartAt, 1e-3), 0, 1)
		local fade = math.clamp((now - charge.ReleaseAt) / Tune.CHARGE_FADE, 0, 1)
		if fade >= 1 then
			setChargeHost(host, false)
			table.insert(freeChargeHosts, host)
			charges[i] = charges[#charges]
			charges[#charges] = nil
			continue
		end

		local tremble = Tune.CHARGE_TREMBLE * fill * fill * (1 - fade)
		local shake = Vector3.new(math.sin(now * 53), math.sin(now * 47), math.cos(now * 61)) * tremble
		host.Part.CFrame = CFrame.new(charge.At + shake)
		if now >= charge.ReleaseAt then
			host.Motes.Enabled = false
			host.Gather.Enabled = false
			host.Sparks.Enabled = false
		else
			host.Motes.Rate = Tune.CHARGE_RATE * (0.25 + 0.35 * fill)
			host.Gather.Rate = Tune.CHARGE_RATE * (0.4 + 0.6 * fill)
			host.Sparks.Rate = 30 * fill * fill
		end
		-- Written in steps, never every frame: each is a new sequence.
		local glow = math.round(Tune.CHARGE_GLOW * (0.15 + 0.85 * fill * fill) * (1 - fade) * 10) / 10
		if math.abs(host.GlowSize - glow) >= 0.05 then
			host.GlowSize = glow
			host.Glow.Size = NumberSequence.new(glow)
		end
	end
end

local function stepLingers(now: number)
	for i = #lingers, 1, -1 do
		local linger = lingers[i]
		if now < linger.EndAt then continue end
		linger.Emitter.Enabled = false
		linger.Shade.Enabled = false
		table.insert(freeLingers, linger)
		lingers[i] = lingers[#lingers]
		lingers[#lingers] = nil
	end
end

-- Once a frame: `dt` of enemy time (0 while held), the particles at `scale` (the match's clock).
function mummyFx.Step(dt: number, scale: number)
	clock += dt
	fxLater.Step(calls, clock)
	if dt > 0 and #orbs > 0 then stepOrbs(clock) end
	if #charges > 0 then stepCharges(clock) end
	if #lingers > 0 then stepLingers(clock) end
	thrownPieces.Step(rockPlates, scale)
	brokenFloor.Step(slabs, scale)
	scaledEmitters.Set(particles, scale)
end

return mummyFx
