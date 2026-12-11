-- The upgrade pod's look over what it borrows from the meteor shower (meteorFx: the fire it falls on, its landing and
-- crater), in the house look (VFX.md 30, 51, 68): its landing zone marked on the floor in gold (a gift, not a blow:
-- never the enemies' warning colour), the blaze round its heat shield and the shock rings it punches through the air
-- as it falls, steam off its vents as it cools (a burst as it lands and as it is cold), embers while it is hot, the
-- cyan sparks and flash of its power coming on with a ring along the floor, dust where each door slams down, glints
-- in a card's rarity as it comes up, and the orb a card taken flies to its taker as. Built in code from the house
-- sprites, no place instance: `Assets/effects/upgradepod` films it through this module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local floorWarning = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorWarning)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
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

local Tune = table.freeze({
	-- The blaze round its shield as it falls: puffs this big, this many a second.
	BLAZE_RATE = 70,
	-- Embers off it while hot, at most this many a second (times its heat), and steam off its vents.
	EMBER_RATE = 14,
	STEAM_RATE = 9,
	-- Its landing's steam burst, its power coming on, a door slamming down, a card coming up.
	LAND_STEAM = 18,
	COOL_STEAM = 26,
	POWER = table.freeze({ Flash = 1, Sparks = 22, PowerRing = 1, PowerRays = 10 }),
	SEGMENT_SPARKS = 4,
	DOOR = table.freeze({ Dust = 6, Grit = 5 }),
	GLINTS = 12,
	-- A rarer card's reveal throws this many more glints a step up from Common.
	GLINTS_STEP = 4,
	-- Its take-off: steam and dust round its foot.
	LIFT = table.freeze({ Steam = 22, Dust = 14, DustRing = 1 }),
	-- An orb flying a card to its taker: this big, its trail this long.
	ORB = 0.9,
	ORB_TRAIL = 0.16,
	ORB_TRAIL_WIDTH = 0.7,
})

type TKit = { Anchor: Attachment, Bursts: { [string]: ParticleEmitter } }

-- A runner: an unseen part placed each frame with running emitters (the blaze on the shield, the vents' steam and
-- embers at its foot).
export type TRunner = { Part: Part, Emitters: { [string]: ParticleEmitter }, Frame: CFrame }

export type TWarning = { Flat: floorWarning.TFlat, Age: number, LandedAt: number? }

export type TOrb = { Part: Part, Trail: Trail, Light: PointLight }

local kit: TKit? = nil
local folder: Folder? = nil
local particles = scaledEmitters.New()
local clock = 0
local lastStepAt = -1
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
	local anchor = Instance.new("Attachment")
	anchor.Name = "UpgradePodBursts"
	anchor.Parent = Workspace.Terrain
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
		made.Anchor.WorldCFrame = CFrame.new(at)
	else
		-- Its Top along `way`, its right any way across it.
		local across = if math.abs(way.Z) > 0.9 then Vector3.xAxis else Vector3.zAxis
		made.Anchor.WorldCFrame = CFrame.fromMatrix(at, way:Cross(across).Unit, way)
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

-- The blaze round its shield (on while it falls), its embers and its vents' steam (driven by its heat).
function upgradePodFx.NewRunner(): TRunner
	local part = newPart("UpgradePodRunner", Vector3.new(8, 1, 8))
	local emitters: { [string]: ParticleEmitter } = {}

	-- Flame petals round the shield: big fire puffs peeling off backwards, white-hot at its nose.
	local blaze = newEmitter("Blaze", Sprites.PUFF, part)
	blaze.Shape = Enum.ParticleEmitterShape.Box
	blaze.Lifetime = NumberRange.new(0.14, 0.26)
	blaze.Speed = NumberRange.new(2, 8)
	blaze.Size = numbers({ 0, 4.5, 0.35, 6.5, 1, 3 })
	blaze.Transparency = numbers({ 0, 0.05, 0.6, 0.2, 1, 1 })
	blaze.Rotation = NumberRange.new(0, 360)
	blaze.RotSpeed = NumberRange.new(-120, 120)
	-- Pale only at its birth: a white puff stacked additively burned the whole shield white.
	blaze.Color = colors(Fire.Pale, Fire.Hue, Fire.Deep, Fire.Cool)
	blaze.LightEmission = 0.6
	blaze.Brightness = 1.3
	emitters.Blaze = blaze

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

	part.Parent = upgradePodFx.Folder()
	return { Part = part, Emitters = emitters, Frame = part.CFrame }
end

-- Its runner at `frame` (its shield's middle while it falls, its foot once down): the blaze on with `isBlazing`, its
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
	end
	if emitters.Embers.Rate ~= embers then
		emitters.Embers.Rate = embers
		emitters.Embers.Enabled = embers > 0
	end
	if emitters.Vents.Rate ~= vents then
		emitters.Vents.Rate = vents
		emitters.Vents.Enabled = vents > 0
	end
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

-- It has cooled at `feet`: a hiss of steam out of it.
function upgradePodFx.Cool(feet: Vector3)
	emit("Steam", Tune.COOL_STEAM, feet + UP * 1.5)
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

-- A card in `color` coming up at `at`: glints, more the rarer it is (`rarity`, ERarities).
function upgradePodFx.Reveal(at: Vector3, color: Color3, rarity: number)
	local made = kitOf()
	made.Anchor.WorldCFrame = CFrame.new(at)
	fxBudget.Emit(glintsOf(color), Tune.GLINTS + Tune.GLINTS_STEP * (rarity - 1), at)
end

-- Its take-off from `feet`: steam and dust thrown round its foot.
function upgradePodFx.Lift(feet: Vector3)
	emit("Steam", Tune.LIFT.Steam, feet + UP)
	emit("Dust", Tune.LIFT.Dust, feet + UP * 0.5)
	emit("DustRing", Tune.LIFT.DustRing, feet + UP * 0.3)
end

-- ============================== A card's flight

-- An orb in `color` for a card flying to its taker, off until placed: one freed before, or a new one.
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

-- Once a frame, at `scale` (the match's clock): its own clock and its particles.
function upgradePodFx.Step(scale: number)
	local now = os.clock()
	if lastStepAt < 0 then lastStepAt = now end
	local dt = math.min(now - lastStepAt, 1 / 20) * scale
	lastStepAt = now
	clock += dt
	scaledEmitters.Set(particles, scale)
end

return upgradePodFx
