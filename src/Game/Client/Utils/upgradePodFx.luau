-- The upgrade pod's look over what it borrows from the meteor shower (meteorFx: the fire it falls on, its landing and
-- crater), in the house look (VFX.md 30, 51, 68): its landing zone marked on the floor in gold (a gift, not a blow:
-- never the enemies' warning colour), the blaze round its heat shield and the shock rings it punches through the air
-- as it falls, steam off its vents as it cools (a burst as it lands and as it is cold), while it is hot fire out of its
-- four roof vents (over the vases, never in front of them), embers and a flickering orange glow on the floor (each vase
-- throwing embers and small flames off its lid and doused in a puff of steam and ash as it cools), the
-- cyan sparks and flash of its power coming on with a ring along the floor, dust where each door slams down, the
-- burst of a vase lighting up in its rarity, and the orb a teammate's upgrade
-- flies to its taker as. Built in code from the house
-- sprites, no place instance: `Assets/effects/upgradepod` films it through this module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local floorWarning = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorWarning)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local upgradePodFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
	PUFF = "rbxassetid://137289777881204",
})

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis

-- Fire as the meteor burns (meteorFx.FIRE), and the pod's own: its gold, its power's cyan and its steam.
local Fire = table.freeze({
	Pale = Color3.fromRGB(255, 244, 196),
	Hue = Color3.fromRGB(255, 146, 36),
	Deep = Color3.fromRGB(222, 62, 14),
	Cool = Color3.fromRGB(92, 26, 10),
})
local GOLD = Color3.fromRGB(255, 190, 60)
local Power = table.freeze({
	Pale = Color3.fromRGB(214, 250, 255),
	Hue = Color3.fromRGB(70, 226, 255),
	Deep = Color3.fromRGB(24, 118, 196),
})
local Steam = table.freeze({
	Pale = Color3.fromRGB(238, 240, 244),
	Grey = Color3.fromRGB(168, 172, 180),
})
local DUST = Color3.fromRGB(176, 166, 150)
-- The smoke over its flames and the ash off a doused vase: warm grey to near black, unlit as dark paint.
local Smoke = table.freeze({
	Warm = Color3.fromRGB(96, 74, 62),
	Dark = Color3.fromRGB(36, 32, 34),
})

local Tune = table.freeze({
	-- The blaze round its shield as it falls: fire pixels this big, this many a second (its dark twin half as many).
	BLAZE_SIZE = 3.2,
	BLAZE_RATE = 70,
	-- Embers off it while hot, at most this many a second (times its heat), and steam off its vents.
	EMBER_RATE = 14,
	STEAM_RATE = 9,
	-- Its landing's steam burst, its power coming on, a door slamming down, a thing coming up.
	LAND_STEAM = 18,
	COOL_STEAM = 26,
	POWER = table.freeze({ Flash = 1, Sparks = 22, PowerRing = 1, PowerRays = 10 }),
	SEGMENT_SPARKS = 4,
	DOOR = table.freeze({ Dust = 6, Grit = 5 }),
	GLINTS = 12,
	-- A rarer one's reveal throws this many more glints a step up from Common.
	GLINTS_STEP = 4,
	-- Its take-off: steam and dust round its foot.
	LIFT = table.freeze({ Steam = 22, Dust = 14, DustRing = 1 }),
	-- While hot: fire out of each roof vent (a second, times its heat), soot over it, and its glow on the floor (a glow
	-- that stays: 0.35 at most, VFX.md 86), flickering FLICKER_HZ times a second. A flare (a heat tick in its last
	-- seconds) throws FLARE more fire pixels a vent; cooling, each vent snuffs in SNUFF puffs of soot. The vents stand
	-- VENT_OUT from its middle and VENT_UP over its runner, on the roof over each door (pod.py's scoops): over the
	-- vases, so the fire never stands in front of one as it turns to its player.
	FLAME_RATE = 34,
	SMOKE_RATE = 4,
	VENT_OUT = 2.9,
	VENT_UP = 10.7,
	GLOW = 0.32,
	GLOW_RANGE = 22,
	FLICKER_HZ = 11,
	FLARE = 7,
	FLARE_EMBERS = 10,
	SNUFF = 6,
	-- A vase while hot throws VASE_EMBERS and VASE_FLAMES a second (times its heat) off its lid; doused, a puff of steam
	-- and ash. Held out and lit, MOTES a second rise through the light under it, a step up from Common adding MOTES_STEP.
	VASE_EMBERS = 12,
	VASE_FLAMES = 26,
	QUENCH = table.freeze({ Steam = 7, Ash = 9 }),
	MOTES = 5,
	MOTES_STEP = 2,
	-- A vase lighting up in its rarity: the bars and pixels at Common, a step up adding STEP of them; from
	-- RING_RARITY its white heart and a ring thrown off it, from RAYS_RARITY its bars half again as many.
	LIT = table.freeze({ Bars = 3, Pixels = 7 }),
	LIT_STEP = 0.35,
	RING_RARITY = 4,
	RAYS_RARITY = 5,
	-- Its light's flash as it lights (0.8 at most: VFX.md 86) and how fast that goes.
	VASE_FLASH = 0.8,
	VASE_FLASH_DECAY = 7,
	-- Lit, it stays this bright on High alone (three more lights are more than a phone wants).
	VASE_GLOW = 0.3,
	-- An orb flying an upgrade to its taker: this big, its trail this long.
	ORB = 0.9,
	ORB_TRAIL = 0.16,
	ORB_TRAIL_WIDTH = 0.7,
	-- How far over a falling pod's underside its fire is born (FallPoints; the blaze's own lift comes from BLAZE_SIZE):
	-- the meteor's fire carried on it by half its 1-stud carrier and half a tail pixel at birth (meteorFx's TAIL_SIZE
	-- 3.6 at houseFire.Tongue's 0.7 of it); a shock ring (6 studs at birth, flat across the path) by its half's rise
	-- across a path 28 degrees off the pod's up (a drop pod coming upright as it brakes).
	CARRIER_LIFT = 1.8,
	SHOCK_LIFT = 1.5,
})

type TKit = { Anchor: Attachment, Bursts: { [string]: ParticleEmitter } }

-- A runner: an unseen part placed each frame with running emitters (the blaze on the shield, the vents' steam and
-- embers at its foot, its roof vents' fire and soot) and its heat's glow on the floor.
export type TRunner = {
	Part: Part,
	Emitters: { [string]: ParticleEmitter },
	Flames: { ParticleEmitter },
	Shades: { ParticleEmitter },
	Smokes: { ParticleEmitter },
	Glow: PointLight,
	Frame: CFrame,
	-- The heat its vents and glow were last written at, and the glow's last Brightness.
	Heat: number,
	Brightness: number,
}

-- What a vase throws: while hot (embers and flames off its lid), as it is doused (steam and ash), while it is held out
-- (motes up the light under it), and as it lights up (its heart, bars, pixels, ring and light), those in
-- its rarity's colour.
export type TVaseFx = {
	Embers: ParticleEmitter,
	Flames: ParticleEmitter,
	Shade: ParticleEmitter,
	Steam: ParticleEmitter,
	Ash: ParticleEmitter,
	Motes: ParticleEmitter,
	Heart: ParticleEmitter,
	Bars: ParticleEmitter,
	Pixels: ParticleEmitter,
	Ring: ParticleEmitter,
	Light: PointLight,
	Middle: Attachment,
	Color: Color3?,
	Heat: number,
	MotesRate: number,
	Flash: number,
	Brightness: number,
}

export type TWarning = { Flat: floorWarning.TFlat, Age: number, LandedAt: number? }

export type TOrb = { Part: Part, Trail: Trail, Light: PointLight }

local kit: TKit? = nil
local folder: Folder? = nil
local particles = scaledEmitters.New()
local clock = 0
local lastStepAt = -1
-- A scene that plays while the match is held runs these on real time (RunFree).
local isFree = false
-- Glints by rarity colour, made once each (an emitter's Color repaints what it already threw).
local glintsByColor: { [string]: ParticleEmitter } = {}
local freeOrbs: { TOrb } = {}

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

-- Tongues of the house fire on `parent` and their unlit dark twin. (the fire, its shade)
local function fireOf(
	name: string,
	parent: Instance,
	size: number,
	life: NumberRange,
	speed: NumberRange,
	spread: number
): (ParticleEmitter, ParticleEmitter)
	local fire: houseFire.TFire = { Size = size, Life = life, Speed = speed, Spread = spread }
	return houseFire.Tongue(newEmitter(name, Sprites.BLOCK, parent), fire),
		houseFire.Shade(newEmitter(name .. "Shade", Sprites.BLOCK, parent), fire)
end

-- Soot over fire on `parent`.
local function sootOf(name: string, parent: Instance, size: number): ParticleEmitter
	return houseFire.Soot(newEmitter(name, Sprites.PUFF, parent), size)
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
function upgradePodFx.Folder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "UpgradePodFx"
	made.Parent = Workspace
	folder = made
	return made
end

local function buildBursts(anchor: Attachment, bursts: { [string]: ParticleEmitter })
	-- A shock ring punched through the air as it falls: a square frame across its path, thrown open and gone.
	local shock = newEmitter("ShockRing", Sprites.FATFRAME, anchor)
	shock.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	shock.EmissionDirection = Enum.NormalId.Top
	shock.SpreadAngle = Vector2.zero
	shock.Speed = NumberRange.new(0.01)
	shock.Lifetime = NumberRange.new(0.24, 0.28)
	shock.Size = numbers({ 0, 6, 0.4, 12, 1, 15 })
	shock.Transparency = numbers({ 0, 0.45, 0.5, 0.75, 1, 1 })
	shock.Color = colors(Fire.Pale, Fire.Hue, Fire.Deep)
	shock.LightEmission = 1
	shock.Brightness = 1
	bursts.ShockRing = shock

	-- Steam off its vents: pale puffs thrown out low, swelling, rising and thinning.
	local steam = newEmitter("Steam", Sprites.PUFF, anchor)
	steam.EmissionDirection = Enum.NormalId.Top
	steam.SpreadAngle = Vector2.new(70, 70)
	steam.Lifetime = NumberRange.new(1.1, 1.8)
	steam.Speed = NumberRange.new(6, 14)
	steam.Drag = 3
	steam.Acceleration = Vector3.new(0, 5, 0)
	steam.Size = numbers({ 0, 2.4, 0.3, 5, 1, 8.5 })
	steam.Transparency = numbers({ 0, 0.15, 0.4, 0.4, 1, 1 })
	steam.Rotation = NumberRange.new(0, 360)
	steam.RotSpeed = NumberRange.new(-40, 40)
	steam.Color = colors(Steam.Pale, Steam.Grey)
	steam.LightInfluence = 0.7
	bursts.Steam = steam

	-- Its power coming on: a cyan flash at the beacon, sparks and bars thrown off it, a ring along the floor.
	local flash = newEmitter("Flash", Sprites.BLOCK, anchor)
	flash.Lifetime = NumberRange.new(0.12, 0.14)
	flash.Speed = NumberRange.new(0)
	flash.Size = numbers({ 0, 10, 1, 0 })
	flash.Color = colors(WHITE, Power.Pale, Power.Hue)
	flash.LightEmission = 1
	flash.Brightness = 2
	bursts.Flash = flash

	local sparks = newEmitter("Sparks", Sprites.BLOCK, anchor)
	sparks.Lifetime = NumberRange.new(0.3, 0.6)
	sparks.Speed = NumberRange.new(10, 26)
	sparks.Drag = 3
	sparks.Acceleration = Vector3.new(0, -24, 0)
	sparks.Size = numbers({ 0, 0.55, 1, 0.15 })
	sparks.Color = colors(WHITE, Power.Hue, Power.Deep)
	sparks.LightEmission = 1
	sparks.Brightness = 1.8
	bursts.Sparks = sparks

	local rays = newEmitter("PowerRays", Sprites.BLOCK, anchor)
	rays.Orientation = Enum.ParticleOrientation.VelocityParallel
	rays.Squash = numbers({ 0, -3, 1, -3 })
	rays.Lifetime = NumberRange.new(0.14, 0.2)
	rays.Speed = NumberRange.new(40, 70)
	rays.Drag = 10
	rays.Size = numbers({ 0, 1.2, 1, 0.4 })
	rays.Color = colors(WHITE, Power.Pale, Power.Hue)
	rays.LightEmission = 1
	rays.Brightness = 2
	bursts.PowerRays = rays

	local ring = newEmitter("PowerRing", Sprites.FATFRAME, anchor)
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Top
	ring.SpreadAngle = Vector2.zero
	ring.Speed = NumberRange.new(0.01)
	ring.Lifetime = NumberRange.new(0.32, 0.36)
	ring.Size = numbers({ 0, 5, 0.3, 15, 1, 19 })
	ring.Transparency = numbers({ 0, 0.25, 0.5, 0.7, 1, 1 })
	ring.Color = colors(WHITE, Power.Hue, Power.Deep)
	ring.LightEmission = 1
	ring.Brightness = 1.4
	bursts.PowerRing = ring

	-- Dust where a door slams down and round its foot as it lifts off, with grit, and a ring of it along the floor.
	local dust = newEmitter("Dust", Sprites.PUFF, anchor)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.SpreadAngle = Vector2.new(80, 80)
	dust.Lifetime = NumberRange.new(0.5, 0.9)
	dust.Speed = NumberRange.new(6, 16)
	dust.Drag = 4
	dust.Acceleration = Vector3.new(0, -6, 0)
	dust.Size = numbers({ 0, 1.6, 0.4, 3.4, 1, 4.4 })
	dust.Transparency = numbers({ 0, 0.25, 0.5, 0.5, 1, 1 })
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-50, 50)
	dust.Color = ColorSequence.new(DUST)
	dust.LightInfluence = 1
	bursts.Dust = dust

	local grit = newEmitter("Grit", Sprites.BLOCK, anchor)
	grit.EmissionDirection = Enum.NormalId.Top
	grit.SpreadAngle = Vector2.new(60, 60)
	grit.Lifetime = NumberRange.new(0.4, 0.7)
	grit.Speed = NumberRange.new(10, 20)
	grit.Acceleration = Vector3.new(0, -50, 0)
	grit.Size = numbers({ 0, 0.4, 1, 0.3 })
	grit.Color = ColorSequence.new(DUST:Lerp(Color3.new(), 0.4))
	grit.LightInfluence = 1
	bursts.Grit = grit

	local dustRing = newEmitter("DustRing", Sprites.FATFRAME, anchor)
	dustRing.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	dustRing.EmissionDirection = Enum.NormalId.Top
	dustRing.SpreadAngle = Vector2.zero
	dustRing.Speed = NumberRange.new(0.01)
	dustRing.Lifetime = NumberRange.new(0.5, 0.55)
	dustRing.Size = numbers({ 0, 6, 0.3, 22, 1, 28 })
	dustRing.Transparency = numbers({ 0, 0.45, 0.6, 0.75, 1, 1 })
	dustRing.Color = ColorSequence.new(DUST)
	dustRing.LightInfluence = 1
	bursts.DustRing = dustRing
end

local function kitOf(): TKit
	local found = kit
	if found then return found end
	local anchor = burstHost.New("UpgradePodBursts")
	local bursts: { [string]: ParticleEmitter } = {}
	buildBursts(anchor, bursts)
	local made = { Anchor = anchor, Bursts = bursts }
	kit = made
	return made
end

-- `count` of burst `name` at `at`, thrown along `up` (the world's up by default: its Top is the emitters' way).
local function emit(name: string, count: number, at: Vector3, up: Vector3?)
	local made = kitOf()
	local emitter = made.Bursts[name]
	if not emitter or count <= 0 then return end
	local way = up or UP
	if way == UP then
		burstHost.Place(made.Anchor, CFrame.new(at))
	else
		-- Its Top along `way`, its right any way across it.
		local across = if math.abs(way.Z) > 0.9 then Vector3.xAxis else Vector3.zAxis
		burstHost.Place(made.Anchor, CFrame.fromMatrix(at, way:Cross(across).Unit, way))
	end
	fxBudget.Emit(emitter, math.max(math.round(count), 1), at)
end

local function emitAll(layers: { [string]: number }, at: Vector3)
	for name, count in layers do
		emit(name, count, at)
	end
end

-- ============================== Its landing zone

-- Where it lands, `radius` out: a gold flat warning (the players' look: it is not a blow on them).
function upgradePodFx.NewWarning(radius: number): TWarning
	return {
		Flat = floorWarning.NewFlat("UpgradePodZone", ETelegraphs.Circle, radius, upgradePodFx.Folder()),
		Age = 0,
		LandedAt = nil,
	}
end

-- One frame of it: `share` of its time gone, `left` seconds to go; once landed it flashes and fades. False once done.
function upgradePodFx.DrawWarning(
	warning: TWarning,
	at: Vector3,
	radius: number,
	share: number,
	left: number,
	dt: number
): boolean
	local frame = CFrame.new(at)
	local landedAt = warning.LandedAt
	if landedAt then
		local t = math.clamp((clock - landedAt) / floorWarning.Look.IMPACT_SECONDS, 0, 1)
		local swell, tint, clear = floorWarning.Impact(GOLD, t)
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
		floorWarning.Pulse(warning.Flat, GOLD, dt, floorWarning.PulseHz(share), heat),
		floorWarning.PopClear(warning.Age),
		share,
		floorWarning.FillTint(GOLD, heat),
		0
	)
	return true
end

function upgradePodFx.WarningLanded(warning: TWarning)
	warning.LandedAt = clock
end

function upgradePodFx.FreeWarning(warning: TWarning)
	floorWarning.FreeFlat(warning.Flat)
end

-- ============================== What runs on it

-- The blaze off its shield (on while it falls or climbs), its embers and its vents' steam (driven by its heat).
function upgradePodFx.NewRunner(): TRunner
	local part = newPart("UpgradePodRunner", Vector3.new(8, 1, 8))
	local emitters: { [string]: ParticleEmitter } = {}

	-- The house fire peeling off the shield backwards (its frame's Top is the way back up its fall) and its dark twin:
	-- big fire pixels born over the whole shield, white-hot only at their birth (white stacked over the shield burned it
	-- white), cooling to deep red as they fall behind.
	local blazeFire: houseFire.TFire = {
		Size = Tune.BLAZE_SIZE,
		Life = NumberRange.new(0.2, 0.34),
		Speed = NumberRange.new(5, 14),
		Spread = 55,
		Rise = 0,
		Drag = 3,
	}
	local blaze = houseFire.Tongue(newEmitter("Blaze", Sprites.BLOCK, part), blazeFire)
	blaze.Shape = Enum.ParticleEmitterShape.Box
	emitters.Blaze = blaze
	local blazeShade = houseFire.Shade(newEmitter("BlazeShade", Sprites.BLOCK, part), blazeFire)
	blazeShade.Shape = Enum.ParticleEmitterShape.Box
	emitters.BlazeShade = blazeShade

	-- Embers drifting up off it while it is hot.
	local embers = newEmitter("Embers", Sprites.BLOCK, part)
	embers.Shape = Enum.ParticleEmitterShape.Box
	embers.EmissionDirection = Enum.NormalId.Top
	embers.SpreadAngle = Vector2.new(25, 25)
	embers.Lifetime = NumberRange.new(0.9, 1.6)
	embers.Speed = NumberRange.new(2, 6)
	embers.Acceleration = Vector3.new(0, 3, 0)
	embers.Size = numbers({ 0, 0.35, 0.7, 0.3, 1, 0 })
	embers.Color = colors(Fire.Pale, Fire.Hue, Fire.Deep)
	embers.LightEmission = 1
	embers.Brightness = 1.6
	emitters.Embers = embers

	-- Steam hissing out of its vents, low round its foot.
	local vents = newEmitter("Vents", Sprites.PUFF, part)
	vents.Shape = Enum.ParticleEmitterShape.Box
	vents.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	vents.EmissionDirection = Enum.NormalId.Top
	vents.SpreadAngle = Vector2.new(80, 80)
	vents.Lifetime = NumberRange.new(0.9, 1.4)
	vents.Speed = NumberRange.new(3, 7)
	vents.Drag = 2
	vents.Acceleration = Vector3.new(0, 4, 0)
	vents.Size = numbers({ 0, 1.6, 0.4, 3.6, 1, 5.5 })
	vents.Transparency = numbers({ 0, 0.3, 0.4, 0.5, 1, 1 })
	vents.Rotation = NumberRange.new(0, 360)
	vents.RotSpeed = NumberRange.new(-30, 30)
	vents.Color = colors(Steam.Pale, Steam.Grey)
	vents.LightInfluence = 0.7
	emitters.Vents = vents

	-- Fire out of each roof vent while hot: the house fire, its dark twin and soot over it.
	local flames, shades, smokes = table.create(4), table.create(4), table.create(4)
	for k = 1, 4 do
		local at = Instance.new("Attachment")
		at.Name = `Vent{k}`
		at.Position = CFrame.Angles(0, -(k - 1) * math.pi / 2, 0) * Vector3.new(0, Tune.VENT_UP, -Tune.VENT_OUT)
		at.Parent = part
		flames[k], shades[k] = fireOf("Flames", at, 1.5, NumberRange.new(0.38, 0.62), NumberRange.new(7, 12), 18)
		smokes[k] = sootOf("Smoke", at, 3)
	end

	local glow = Instance.new("PointLight")
	glow.Name = "HeatGlow"
	glow.Color = Fire.Hue
	glow.Range = Tune.GLOW_RANGE
	glow.Brightness = 0
	glow.Shadows = false
	glow.Parent = part

	part.Parent = upgradePodFx.Folder()
	return {
		Part = part,
		Emitters = emitters,
		Flames = flames,
		Shades = shades,
		Smokes = smokes,
		Glow = glow,
		Frame = part.CFrame,
		Heat = -1,
		Brightness = -1,
	}
end

-- Where a falling pod's fire is born, `base` the middle of its underside and `lean` its turn (its Top the pod's up):
-- its runner's frame, the meteor's fire carried on it and where a shock ring is punched. All of it over the base: the
-- pod outruns whatever it sheds, so fire born over its underside only streams up past it, and fire born under it was
-- drawn below the pod every frame.
function upgradePodFx.FallPoints(base: Vector3, lean: CFrame): (CFrame, Vector3, Vector3)
	local up = lean.UpVector
	local blazeLift = 0.5 + Tune.BLAZE_SIZE * 0.7 / 2
	return CFrame.new(base + up * blazeLift) * lean, base + up * Tune.CARRIER_LIFT, base + up * Tune.SHOCK_LIFT
end

-- Its runner at `frame` (FallPoints' while it falls, its foot once down): the blaze on with `isBlazing`, its
-- embers and steam at `heat` (0 to 1). Each Rate written only when it changes.
function upgradePodFx.Run(runner: TRunner, frame: CFrame, isBlazing: boolean, heat: number)
	if frame ~= runner.Frame then
		runner.Frame = frame
		runner.Part.CFrame = frame
	end
	local emitters = runner.Emitters
	local scale = fxBudget.Scale()
	local blaze = if isBlazing then math.round(Tune.BLAZE_RATE * scale) else 0
	local embers = if isBlazing then 0 else math.round(Tune.EMBER_RATE * heat * scale)
	local vents = if isBlazing or heat <= 0.02 then 0 else math.round(Tune.STEAM_RATE * (0.35 + heat) * scale)
	if emitters.Blaze.Rate ~= blaze then
		emitters.Blaze.Rate = blaze
		emitters.Blaze.Enabled = blaze > 0
		emitters.BlazeShade.Rate = blaze // 2
		emitters.BlazeShade.Enabled = blaze > 0
	end
	if emitters.Embers.Rate ~= embers then
		emitters.Embers.Rate = embers
		emitters.Embers.Enabled = embers > 0
	end
	if emitters.Vents.Rate ~= vents then
		emitters.Vents.Rate = vents
		emitters.Vents.Enabled = vents > 0
	end

	-- Its vents' fire and soot, in steps of heat so a cooling pod writes a few times.
	local fire = if isBlazing then 0 else math.round(heat * 20) / 20
	if fire ~= runner.Heat then
		runner.Heat = fire
		local flame = math.round(Tune.FLAME_RATE * fire ^ 1.2 * scale)
		local smoke = math.round(Tune.SMOKE_RATE * fire * scale)
		for k, emitter in runner.Flames do
			emitter.Rate = flame
			emitter.Enabled = flame > 0
			runner.Shades[k].Rate = flame
			runner.Shades[k].Enabled = flame > 0
			runner.Smokes[k].Rate = smoke
			runner.Smokes[k].Enabled = smoke > 0
		end
	end
	-- Its glow on the floor, flickering as fire does: a new value FLICKER_HZ times a second, in steps of 0.01.
	local flicker = if fire > 0 then 0.82 + 0.18 * math.noise(math.floor(clock * Tune.FLICKER_HZ) * 0.37, 0.5) else 0
	local brightness = math.round(Tune.GLOW * fire * flicker * 100) / 100
	if brightness ~= runner.Brightness then
		runner.Brightness = brightness
		runner.Glow.Brightness = brightness
		runner.Glow.Enabled = brightness > 0
	end
end

-- A heat tick in its last seconds: its vents flare up and it throws embers.
function upgradePodFx.Flare(runner: TRunner)
	for k, emitter in runner.Flames do
		fxBudget.Emit(emitter, Tune.FLARE)
		fxBudget.Emit(runner.Shades[k], Tune.FLARE // 2)
	end
	fxBudget.Emit(runner.Emitters.Embers, Tune.FLARE_EMBERS)
end

-- ============================== Its moments

-- A shock ring punched across its path at `at`, its path going along `way`.
function upgradePodFx.Shock(at: Vector3, way: Vector3)
	emit("ShockRing", 1, at, way.Unit)
end

-- Its landing at `feet` (over the meteor's landing, meteorFx.Land): a steam burst out of its vents.
function upgradePodFx.Land(feet: Vector3)
	emit("Steam", Tune.LAND_STEAM, feet + UP * 1.2)
end

-- It has cooled at `feet`: a hiss of steam out of it, and each vent's fire snuffed in a puff of soot.
function upgradePodFx.Cool(runner: TRunner, feet: Vector3)
	emit("Steam", Tune.COOL_STEAM, feet + UP * 1.5)
	for _, smoke in runner.Smokes do
		fxBudget.Emit(smoke, Tune.SNUFF)
	end
end

-- ============================== A vase

-- What the vase riding `item` throws, its jewel's tip `top` studs over its middle, its foot `under` it, `wide` across
-- (its front being -Z).
function upgradePodFx.NewVaseFx(item: BasePart, top: number, under: number, wide: number): TVaseFx
	local function point(name: string, at: Vector3): Attachment
		local made = Instance.new("Attachment")
		made.Name = name
		made.Position = at
		made.Parent = item
		return made
	end
	local middle = point("VaseMiddle", Vector3.zero)
	local face = point("VaseFace", Vector3.new(0, 0, -wide / 2))
	local function box(name: string, size: Vector3, up: number): Part
		local part = newPart(name, size)
		part.Anchored = false
		part.Massless = true
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = item, part, CFrame.new(0, up, 0)
		weld.Parent = part
		part.Parent = item
		return part
	end
	-- Its light, out in front of its glass so it falls on what is in it.
	local front = point("VaseFront", Vector3.new(0, 0.6, -wide / 2 - 0.9))
	-- What its fire and its motes are born in: its lid, and the light under it.
	local lid = box("VaseLid", Vector3.new(wide * 0.7, 0.2, wide * 0.7), top - 0.7)
	local base = box("VaseLight", Vector3.new(wide * 0.6, 0.4, wide * 0.6), -under - 1.6)

	-- Embers drifting up off its lid, hanging a moment, dark at their end.
	local embers = newEmitter("VaseEmbers", Sprites.BLOCK, lid)
	embers.Shape = Enum.ParticleEmitterShape.Box
	embers.EmissionDirection = Enum.NormalId.Top
	embers.SpreadAngle = Vector2.new(30, 30)
	embers.Lifetime = NumberRange.new(0.7, 1.3)
	embers.Speed = NumberRange.new(2.5, 5)
	embers.Drag = 2
	embers.Acceleration = Vector3.new(0, 2.5, 0)
	embers.Size = numbers({ 0, 0.3, 0.6, 0.24, 1, 0.1 })
	embers.Color = colors(Fire.Pale, Fire.Hue, Fire.Deep)
	embers.LightEmission = 1
	embers.Brightness = 1.6
	-- Small tongues of the house fire licking up off it, gone in a moment.
	local flames, shade = fireOf("VaseFlames", lid, 0.75, NumberRange.new(0.28, 0.46), NumberRange.new(2.5, 5), 14)
	flames.Shape = Enum.ParticleEmitterShape.Box
	shade.Shape = Enum.ParticleEmitterShape.Box

	-- Doused: a puff of steam off its face and ash falling from it.
	local steam = newEmitter("VaseSteam", Sprites.PUFF, face)
	steam.EmissionDirection = Enum.NormalId.Front
	steam.SpreadAngle = Vector2.new(60, 60)
	steam.Lifetime = NumberRange.new(0.6, 1)
	steam.Speed = NumberRange.new(4, 8)
	steam.Drag = 3
	steam.Acceleration = Vector3.new(0, 5, 0)
	steam.Size = numbers({ 0, 1.2, 0.35, 2.6, 1, 3.6 })
	steam.Transparency = numbers({ 0, 0.2, 0.5, 0.5, 1, 1 })
	steam.Rotation = NumberRange.new(0, 360)
	steam.RotSpeed = NumberRange.new(-40, 40)
	steam.Color = colors(Steam.Pale, Steam.Grey)
	steam.LightInfluence = 0.7
	local ash = newEmitter("VaseAsh", Sprites.BLOCK, face)
	ash.EmissionDirection = Enum.NormalId.Front
	ash.SpreadAngle = Vector2.new(70, 70)
	ash.Lifetime = NumberRange.new(0.5, 0.9)
	ash.Speed = NumberRange.new(3, 7)
	ash.Drag = 2
	ash.Acceleration = Vector3.new(0, -18, 0)
	ash.Size = numbers({ 0, 0.3, 1, 0.2 })
	ash.Color = colors(Smoke.Warm, Smoke.Dark)
	ash.LightInfluence = 0.6

	-- Held out: motes climbing the light under it.
	local motes = newEmitter("VaseMotes", Sprites.BLOCK, base)
	motes.Shape = Enum.ParticleEmitterShape.Box
	motes.EmissionDirection = Enum.NormalId.Top
	motes.SpreadAngle = Vector2.new(6, 6)
	motes.Lifetime = NumberRange.new(0.6, 1)
	motes.Speed = NumberRange.new(1.5, 3)
	motes.Size = numbers({ 0, 0, 0.3, 0.34, 0.7, 0.3, 1, 0 })
	motes.LightEmission = 1
	motes.Brightness = 1.6

	-- Lighting up (VFX.md 30's layers): the white-hot heart, the first frame's bars, pixels that swell, hang
	-- and pop, and a ring thrown flat off it.
	local heart = newEmitter("VaseHeart", Sprites.BLOCK, middle)
	heart.Lifetime = NumberRange.new(0.1, 0.12)
	heart.Speed = NumberRange.new(0)
	heart.Size = numbers({ 0, 5, 1, 0 })
	heart.LightEmission = 1
	heart.Brightness = 2
	heart.ZOffset = 1.5
	local bars = newEmitter("VaseBars", Sprites.BLOCK, middle)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.Squash = numbers({ 0, -3.8, 1, -3.8 })
	bars.Lifetime = NumberRange.new(0.06, 0.1)
	bars.Speed = NumberRange.new(80, 130)
	bars.Drag = 14
	bars.Size = numbers({ 0, 1.3, 1, 0.8 })
	bars.LightEmission = 1
	bars.Brightness = 2
	local pixels = newEmitter("VasePixels", Sprites.BLOCK, middle)
	pixels.Lifetime = NumberRange.new(0.4, 0.85)
	pixels.Speed = NumberRange.new(10, 24)
	pixels.Drag = 5
	pixels.Acceleration = Vector3.new(0, 3, 0)
	pixels.Size = numbers({ 0, 0.5, 0.25, 1, 0.7, 0.8, 1, 0 })
	pixels.LightEmission = 0.5
	pixels.Brightness = 1.4
	local ring = newEmitter("VaseRing", Sprites.FATFRAME, middle)
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Top
	ring.SpreadAngle = Vector2.zero
	ring.Speed = NumberRange.new(0.01)
	ring.Lifetime = NumberRange.new(0.26, 0.3)
	ring.Size = numbers({ 0, 3, 0.25, 8, 1, 10.5 })
	ring.Transparency = numbers({ 0, 0.15, 0.5, 0.55, 1, 1 })
	ring.LightEmission = 1
	ring.Brightness = 1.3

	local light = Instance.new("PointLight")
	light.Name = "VaseFlash"
	light.Range = 14
	light.Brightness = 0
	light.Enabled = false
	light.Shadows = false
	light.Parent = front

	return {
		Embers = embers,
		Flames = flames,
		Shade = shade,
		Steam = steam,
		Ash = ash,
		Motes = motes,
		Heart = heart,
		Bars = bars,
		Pixels = pixels,
		Ring = ring,
		Light = light,
		Middle = middle,
		Color = nil,
		Heat = -1,
		MotesRate = 0,
		Flash = 0,
		Brightness = 0,
	}
end

-- Its bursts, motes and light in `color` (an emitter's Color repaints what it threw, so it is written on a change).
local function paintVase(fx: TVaseFx, color: Color3)
	if fx.Color == color then return end
	fx.Color = color
	local pale, deep = color:Lerp(WHITE, 0.6), color:Lerp(Color3.new(), 0.45)
	fx.Heart.Color = colors(WHITE, pale, color)
	fx.Bars.Color = colors(WHITE, pale, color)
	fx.Pixels.Color = colors(pale, color, deep)
	fx.Ring.Color = colors(WHITE, color, deep)
	fx.Motes.Color = colors(color, deep)
	fx.Light.Color = color
end

-- Its embers and flames at `heat` (0 to 1: 0 stops them), each Rate written only when it changes.
function upgradePodFx.VaseHeat(fx: TVaseFx, heat: number)
	local stepped = math.round(heat * 10) / 10
	if stepped == fx.Heat then return end
	fx.Heat = stepped
	local scale = fxBudget.Scale()
	local embers = math.round(Tune.VASE_EMBERS * stepped * scale)
	local flames = math.round(Tune.VASE_FLAMES * stepped * scale)
	fx.Embers.Rate = embers
	fx.Embers.Enabled = embers > 0
	for _, emitter in { fx.Flames, fx.Shade } do
		emitter.Rate = flames
		emitter.Enabled = flames > 0
	end
end

-- Motes up the light under it, more the rarer it is; none at rarity 0.
function upgradePodFx.VaseMotes(fx: TVaseFx, rarity: number)
	local rate = if rarity > 0 then math.round((Tune.MOTES + Tune.MOTES_STEP * (rarity - 1)) * fxBudget.Scale()) else 0
	if rate == fx.MotesRate then return end
	fx.MotesRate = rate
	fx.Motes.Rate = rate
	fx.Motes.Enabled = rate > 0
end

-- It lights up in `color`: a bigger show the rarer it is (`rarity`, ERarities).
function upgradePodFx.VaseLit(fx: TVaseFx, color: Color3, rarity: number)
	paintVase(fx, color)
	local grown = 1 + Tune.LIT_STEP * (rarity - 1)
	fxBudget.Emit(fx.Pixels, math.round(Tune.LIT.Pixels * grown))
	fxBudget.Emit(fx.Bars, math.round(Tune.LIT.Bars * grown * (if rarity >= Tune.RAYS_RARITY then 1.5 else 1)))
	if rarity >= Tune.RING_RARITY then
		fxBudget.Emit(fx.Heart, 1)
		fxBudget.Emit(fx.Ring, 1)
	end
	fx.Flash = Tune.VASE_FLASH
end

-- Doused: steam off its face and ash falling, its colour now `color`.
function upgradePodFx.VaseQuench(fx: TVaseFx, color: Color3)
	paintVase(fx, color)
	fxBudget.Emit(fx.Steam, Tune.QUENCH.Steam)
	fxBudget.Emit(fx.Ash, Tune.QUENCH.Ash)
end

-- One frame of its light, `dt` on: a flash dying away to its glow while it `isLit`, in steps.
function upgradePodFx.StepVase(fx: TVaseFx, dt: number, isLit: boolean)
	local rest = if isLit and fxBudget.Share() >= 1 then Tune.VASE_GLOW else 0
	if fx.Flash == rest then return end
	fx.Flash = rest + (fx.Flash - rest) * math.exp(-Tune.VASE_FLASH_DECAY * dt)
	if math.abs(fx.Flash - rest) < 0.03 then fx.Flash = rest end
	local brightness = math.round(fx.Flash * 20) / 20
	if brightness == fx.Brightness then return end
	fx.Brightness = brightness
	fx.Light.Brightness = brightness
	fx.Light.Enabled = brightness > 0
end

-- A strip segment coming on at `at`.
function upgradePodFx.Segment(at: Vector3)
	emit("Sparks", Tune.SEGMENT_SPARKS, at)
end

-- Its power full: the flash at its beacon `beacon`, and the ring along the floor at `feet`.
function upgradePodFx.PowerOn(beacon: Vector3, feet: Vector3)
	emit("Flash", Tune.POWER.Flash, beacon)
	emit("Sparks", Tune.POWER.Sparks, beacon)
	emit("PowerRays", Tune.POWER.PowerRays, beacon)
	emit("PowerRing", Tune.POWER.PowerRing, feet + UP * 0.3)
end

-- A door slamming down along the floor at `at`.
function upgradePodFx.DoorDown(at: Vector3)
	emitAll(Tune.DOOR, at)
end

local function glintsOf(color: Color3): ParticleEmitter
	local key = `{math.round(color.R * 255)},{math.round(color.G * 255)},{math.round(color.B * 255)}`
	local found = glintsByColor[key]
	if found then return found end
	local made = newEmitter(`Glints{key}`, Sprites.BLOCK, kitOf().Anchor)
	made.EmissionDirection = Enum.NormalId.Top
	made.SpreadAngle = Vector2.new(60, 60)
	made.Lifetime = NumberRange.new(0.5, 0.9)
	made.Speed = NumberRange.new(5, 13)
	made.Drag = 2.5
	made.Acceleration = Vector3.new(0, 4, 0)
	made.Size = numbers({ 0, 0.55, 0.6, 0.4, 1, 0 })
	made.Color = colors(WHITE, color, color:Lerp(Color3.new(), 0.45))
	made.LightEmission = 1
	made.Brightness = 1.8
	glintsByColor[key] = made
	return made
end

-- A thing in `color` coming up at `at`: glints, more the rarer it is (`rarity`, ERarities).
function upgradePodFx.Reveal(at: Vector3, color: Color3, rarity: number)
	local made = kitOf()
	burstHost.Place(made.Anchor, CFrame.new(at))
	fxBudget.Emit(glintsOf(color), Tune.GLINTS + Tune.GLINTS_STEP * (rarity - 1), at)
end

-- Its take-off from `feet`: steam and dust thrown round its foot.
function upgradePodFx.Lift(feet: Vector3)
	emit("Steam", Tune.LIFT.Steam, feet + UP)
	emit("Dust", Tune.LIFT.Dust, feet + UP * 0.5)
	emit("DustRing", Tune.LIFT.DustRing, feet + UP * 0.3)
end

-- ============================== An upgrade's flight

-- An orb in `color` for an upgrade flying to its taker, off until placed: one freed before, or a new one.
function upgradePodFx.NewOrb(color: Color3): TOrb
	local orb = table.remove(freeOrbs)
	if not orb then
		local part = newPart("UpgradeOrb", Vector3.one * Tune.ORB)
		part.Transparency = 0
		part.Material = Enum.Material.Neon
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position = Vector3.new(0, Tune.ORB_TRAIL_WIDTH / 2, 0)
		b.Position = Vector3.new(0, -Tune.ORB_TRAIL_WIDTH / 2, 0)
		a.Parent, b.Parent = part, part
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a, b
		trail.FaceCamera = true
		trail.Lifetime = Tune.ORB_TRAIL
		trail.MinLength = 0.1
		trail.LightEmission = 0.8
		trail.Brightness = 1.2
		trail.Transparency = numbers({ 0, 0.2, 1, 1 })
		trail.WidthScale = numbers({ 0, 1, 1, 0 })
		trail.Parent = part
		local light = Instance.new("PointLight")
		light.Range = 12
		light.Brightness = 0.35
		light.Shadows = false
		light.Parent = part
		orb = { Part = part, Trail = trail, Light = light }
	end
	local found = orb :: TOrb
	found.Part.Color = color
	-- Its colour all along: a white head burned the whole streak white close to the camera.
	found.Trail.Color = colors(color:Lerp(WHITE, 0.35), color)
	found.Light.Color = color
	found.Trail:Clear()
	found.Part.Parent = upgradePodFx.Folder()
	return found
end

-- At `at`, turned `spin` rad (a cube tumbling as it flies).
function upgradePodFx.PlaceOrb(orb: TOrb, at: Vector3, spin: number)
	orb.Part.CFrame = CFrame.new(at) * CFrame.Angles(spin, spin * 0.7, 0)
end

-- Arrived: a burst of its glints, and it is kept for the next.
function upgradePodFx.FreeOrb(orb: TOrb, color: Color3, rarity: number)
	upgradePodFx.Reveal(orb.Part.Position, color, rarity)
	orb.Part.Parent = nil
	table.insert(freeOrbs, orb)
end

-- ============================== The frame

-- While `isOn`, every Step runs at full speed whatever scale it is handed: a scene that plays with the match held (the
-- drop pods' arrival and lift-off) still has its fire and dust, though another system steps this at the held scale.
function upgradePodFx.RunFree(isOn: boolean)
	isFree = isOn
end

-- Once a frame, at `scale` (the match's clock): its own clock and its particles.
function upgradePodFx.Step(scale: number)
	if isFree then scale = 1 end
	local now = os.clock()
	if lastStepAt < 0 then lastStepAt = now end
	local dt = math.min(now - lastStepAt, 1 / 20) * scale
	lastStepAt = now
	clock += dt
	scaledEmitters.Set(particles, scale)
end

return upgradePodFx
