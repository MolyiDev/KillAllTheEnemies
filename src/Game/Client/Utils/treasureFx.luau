-- A treasure body's look (EventsController.Treasure, EventsService), in the house look (VFX.md 30, 51) in its loot's
-- own ramp: the light and glints it runs in, the burst of each spill, the jackpot's blast, and its dig: its floor
-- clawed up in puffs and stud chunks (GlobalClient/Utils/brokenFloor) and the way its body is drawn going under
-- (DigFrame). Built in code from the house sprites, no place instance: `Assets/effects/treasure` films it through this
-- module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)

local treasureFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
	PUFF = "rbxassetid://137289777881204",
})

-- Each loot's ramp: pale light, its hue, a deep tone and what it cools to (VFX.md 68: ramps that end dark).
type TRamp = { Pale: Color3, Hue: Color3, Deep: Color3, Cool: Color3 }
local RAMPS: { [string]: TRamp } = table.freeze({
	Gold = table.freeze({
		Pale = Color3.fromRGB(255, 244, 200),
		Hue = Color3.fromRGB(255, 190, 40),
		Deep = Color3.fromRGB(214, 112, 10),
		Cool = Color3.fromRGB(110, 46, 6),
	}),
	Gems = table.freeze({
		Pale = Color3.fromRGB(215, 248, 255),
		Hue = Color3.fromRGB(80, 205, 255),
		Deep = Color3.fromRGB(30, 110, 235),
		Cool = Color3.fromRGB(16, 34, 120),
	}),
})

local Tune = table.freeze({
	-- The body's middle over its feet: where its bursts go off and its glints are born.
	BODY_UP = 2.6,
	-- The glints' volume round the body, and its light.
	CARRIER_SIZE = Vector3.new(2.4, 4.8, 2.4),
	LIGHT_RANGE = 13,
	-- Just a hint of its loot's colour on what is round it: at 1.6 it burned within its range, 0.45 still a little much
	-- (the user, 2026-12-10).
	LIGHT_BRIGHTNESS = 0.35,
	-- Each spill bursts this much out of the body.
	SPILL_RAYS = 6,
	SPILL_GLINTS = 7,
	-- The jackpot's layers.
	JACKPOT = table.freeze({
		Core = 1,
		Afterglow = 1,
		Rays = 16,
		Geyser = 28,
		Pops = 7,
		Glints = 18,
	}),
	-- The dig: it claws (shaken, sinking a little) for this share of it, then dives under, spinning, accelerating to
	-- this depth. It is under once this deep.
	DIG_SHARE = 0.55,
	DIG_SINK = 0.5,
	DIG_SHAKE = 0.12,
	DIG_SHAKE_RATE = 38,
	DIVE_DEPTH = 7,
	DIVE_TURNS = 1.25,
	BURIED_DEPTH = 3.2,
	-- While it claws: each puff of its floor and its glints, and a crater of the floor round it this wide.
	DIRT_PUFFS = 5,
	DIRT_GLINTS = 3,
	CRATER_RADIUS = 4.5,
	CRATER_SIZE = 0.5,
	CRATER_SLABS = 24,
	-- Its floor, looked for this far over and under its feet.
	FLOOR_LOOK = 4,
	FLOOR_DEPTH = 12,
	DEFAULT_FLOOR = Color3.fromRGB(120, 120, 120),
	-- Its dirt is its floor this much darker, or a puff of sand on sand is not seen.
	DIRT_SHADE = 0.72,
	-- Gone into the floor: a last puff of dirt and glints where it went.
	ESCAPE_PUFFS = 8,
	ESCAPE_GLINTS = 10,
})

treasureFx.BODY_UP = Tune.BODY_UP
treasureFx.DIG_SHARE = Tune.DIG_SHARE

-- One loot's emitters, built the first time it is drawn: the bursts on one world anchor, the glints on the part that
-- rides the body.
export type TKit = {
	Anchor: Attachment,
	Bursts: { [string]: ParticleEmitter },
	Carrier: BasePart,
	Running: { ParticleEmitter },
	Light: PointLight,
	IsRunning: boolean,
}

local kits: { [string]: TKit } = {}
local slabs = brokenFloor.NewPool("TreasureSlabs", Tune.CRATER_SLABS)
-- The floor chunks a dig pushes up, narrowest first.
local rubble: { BasePart } = {}
-- Every emitter of every kit, run at the match's scale (Step).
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

-- The pieces of one loot's look (VFX.md 30's layers and 51's glow, in its ramp): the bursts and the running glints.
local function buildKit(ramp: TRamp): TKit
	local anchor = burstHost.New("TreasureBursts")
	local bursts: { [string]: ParticleEmitter } = {}

	-- The white-hot heart, biggest on its first frame.
	local core = newEmitter("Core", Sprites.BLOCK, anchor)
	core.Lifetime = NumberRange.new(0.1, 0.12)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 7, 1, 0 })
	core.Color = colors(Color3.new(1, 1, 1), ramp.Pale, ramp.Hue)
	core.LightEmission = 1
	core.Brightness = 2
	bursts.Core = core

	local spillCore = newEmitter("SpillCore", Sprites.BLOCK, anchor)
	spillCore.Lifetime = NumberRange.new(0.08, 0.1)
	spillCore.Speed = NumberRange.new(0)
	spillCore.Size = numbers({ 0, 2.6, 1, 0 })
	spillCore.Color = colors(Color3.new(1, 1, 1), ramp.Hue)
	spillCore.LightEmission = 1
	spillCore.Brightness = 1.8
	bursts.SpillCore = spillCore

	-- The light it stands in after the flash, behind the fire.
	local afterglow = newEmitter("Afterglow", Sprites.SOFT, anchor)
	afterglow.Lifetime = NumberRange.new(0.45, 0.55)
	afterglow.Speed = NumberRange.new(0)
	afterglow.Size = numbers({ 0, 12, 1, 20 })
	afterglow.Transparency = numbers({ 0, 0.4, 1, 1 })
	afterglow.Color = colors(ramp.Pale, ramp.Hue, ramp.Deep)
	afterglow.LightEmission = 1
	afterglow.ZOffset = -0.5
	bursts.Afterglow = afterglow

	-- One square ring flat on the floor, most of its growth in its first quarter.
	local ring = newEmitter("Ring", Sprites.FATFRAME, anchor)
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Top
	ring.SpreadAngle = Vector2.zero
	ring.Speed = NumberRange.new(0.01)
	ring.Lifetime = NumberRange.new(0.34, 0.38)
	ring.Size = numbers({ 0, 1, 0.25, 10, 1, 14 })
	ring.Transparency = numbers({ 0, 0, 0.6, 0.4, 1, 1 })
	-- A fat ring is a solid shape: half light in the deep tone, or additive over a bright floor it burns white.
	ring.Color = colors(ramp.Hue, ramp.Deep)
	ring.LightEmission = 0.5
	ring.Brightness = 1.3
	bursts.Ring = ring

	-- Bars of light thrown every way: they open, hold and die where they stop.
	local rays = newEmitter("Rays", Sprites.BLOCK, anchor)
	rays.Orientation = Enum.ParticleOrientation.VelocityParallel
	rays.Squash = numbers({ 0, -2.8, 1, -2.8 })
	rays.Lifetime = NumberRange.new(0.16, 0.26)
	rays.Speed = NumberRange.new(34, 52)
	rays.Drag = 9
	rays.Size = numbers({ 0, 1.2, 1, 0.6 })
	rays.Transparency = numbers({ 0, 0.3, 1, 1 })
	rays.Color = colors(ramp.Pale, ramp.Hue)
	rays.LightEmission = 1
	rays.Brightness = 2
	bursts.Rays = rays

	-- The loot's light shooting up out of it in a column, hanging, cooling as it falls.
	local geyser = newEmitter("Geyser", Sprites.BLOCK, anchor)
	geyser.EmissionDirection = Enum.NormalId.Top
	geyser.SpreadAngle = Vector2.new(16, 16)
	geyser.Lifetime = NumberRange.new(0.8, 1.2)
	geyser.Speed = NumberRange.new(45, 78)
	geyser.Drag = 2.6
	geyser.Acceleration = Vector3.new(0, -30, 0)
	geyser.Size = numbers({ 0, 0.4, 0.15, 1.1, 0.5, 0.9, 1, 0 })
	geyser.Color = colors(ramp.Pale, ramp.Hue, ramp.Deep, ramp.Cool)
	geyser.LightEmission = 0.5
	geyser.Brightness = 1.4
	bursts.Geyser = geyser

	-- Big pixels thrown past the edge that go off there after the heart is gone.
	local pops = newEmitter("Pops", Sprites.BLOCK, anchor)
	pops.Lifetime = NumberRange.new(0.55, 0.8)
	pops.Speed = NumberRange.new(45, 70)
	pops.Drag = 5
	pops.Size = numbers({ 0, 0, 0.39, 0, 0.4, 2.4, 0.7, 1.4, 1, 0 })
	pops.Color = colors(Color3.new(1, 1, 1), ramp.Hue, ramp.Deep)
	pops.LightEmission = 0.5
	pops.Brightness = 1.4
	bursts.Pops = pops

	-- A twinkle left after the blast.
	local glints = newEmitter("Glints", Sprites.BLOCK, anchor)
	glints.Lifetime = NumberRange.new(0.7, 1.2)
	glints.Speed = NumberRange.new(16, 34)
	glints.Drag = 3
	glints.Acceleration = Vector3.new(0, 4, 0)
	glints.Size = numbers({ 0, 0.8, 1, 0.8 })
	glints.Transparency = numbers({ 0, 0, 0.2, 0.7, 0.4, 0, 0.6, 0.8, 0.8, 0.1, 1, 1 })
	glints.Color = colors(ramp.Pale, ramp.Hue)
	glints.LightEmission = 1
	glints.Brightness = 1.5
	bursts.Glints = glints

	-- The floor kicked up by its dig: soft puffs, not light, in the floor's colour (set per dig).
	local dirt = newEmitter("Dirt", Sprites.PUFF, anchor)
	dirt.Lifetime = NumberRange.new(0.5, 0.8)
	dirt.Speed = NumberRange.new(9, 15)
	dirt.EmissionDirection = Enum.NormalId.Top
	dirt.SpreadAngle = Vector2.new(70, 70)
	dirt.Drag = 4
	dirt.Acceleration = Vector3.new(0, -6, 0)
	dirt.Size = numbers({ 0, 1, 1, 2.6 })
	dirt.Transparency = numbers({ 0, 0.2, 1, 1 })
	dirt.Rotation = NumberRange.new(0, 360)
	dirt.LightEmission = 0
	bursts.Dirt = dirt

	-- The part that rides the body: glints born inside it, flecks shed off it, and its light.
	local carrier = Instance.new("Part")
	carrier.Name = "TreasureGlints"
	carrier.Size = Tune.CARRIER_SIZE
	carrier.Transparency = 1
	carrier.Anchored = true
	carrier.CanCollide = false
	carrier.CanQuery = false
	carrier.CanTouch = false
	carrier.CastShadow = false

	local sparkle = newEmitter("Sparkle", Sprites.BLOCK, carrier)
	sparkle.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	sparkle.Rate = 22
	sparkle.Lifetime = NumberRange.new(0.5, 0.9)
	sparkle.Speed = NumberRange.new(0.5, 2)
	sparkle.Acceleration = Vector3.new(0, 2.5, 0)
	sparkle.Size = numbers({ 0, 0, 0.2, 0.9, 0.7, 0.65, 1, 0 })
	sparkle.Transparency = numbers({ 0, 0, 0.3, 0.7, 0.5, 0, 0.75, 0.8, 1, 0.2 })
	sparkle.Color = colors(ramp.Pale, ramp.Hue)
	sparkle.LightEmission = 1
	sparkle.Brightness = 1.6

	local shed = newEmitter("Shed", Sprites.BLOCK, carrier)
	shed.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	shed.EmissionDirection = Enum.NormalId.Top
	shed.SpreadAngle = Vector2.new(60, 60)
	shed.Rate = 12
	shed.Lifetime = NumberRange.new(0.45, 0.7)
	shed.Speed = NumberRange.new(5, 9)
	shed.Acceleration = Vector3.new(0, -55, 0)
	shed.Size = numbers({ 0, 0.5, 1, 0.4 })
	shed.Color = colors(ramp.Hue, ramp.Deep)
	shed.LightEmission = 0.5
	shed.Brightness = 1.3

	local light = Instance.new("PointLight")
	light.Range = Tune.LIGHT_RANGE
	light.Brightness = Tune.LIGHT_BRIGHTNESS
	light.Color = ramp.Hue
	light.Shadows = false
	light.Enabled = false
	light.Parent = carrier
	carrier.Parent = Workspace

	return {
		Anchor = anchor,
		Bursts = bursts,
		Carrier = carrier,
		Running = { sparkle, shed },
		Light = light,
		IsRunning = false,
	}
end

-- The kit of a loot (TEnemyTreasure.Currency: "Gold" or "Gems").
function treasureFx.Kit(currency: string): TKit
	local kit = kits[currency] or buildKit(RAMPS[currency] or RAMPS.Gold)
	kits[currency] = kit
	return kit
end

-- One burst of `kit`'s layer `name` at `at`.
local function emit(kit: TKit, name: string, count: number, at: Vector3)
	local emitter = kit.Bursts[name]
	if not emitter or count <= 0 then return end
	burstHost.PlaceAt(kit.Anchor, at)
	fxBudget.Emit(emitter, count, at)
end

-- Its glints and light on its body standing at `feet` (a ground CFrame), or off with nil. Written only as it changes.
function treasureFx.Run(kit: TKit, feet: CFrame?)
	local isRunning = feet ~= nil
	if isRunning ~= kit.IsRunning then
		kit.IsRunning = isRunning
		for _, emitter in kit.Running do
			emitter.Enabled = isRunning
		end
		kit.Light.Enabled = isRunning
	end
	if feet then kit.Carrier.CFrame = feet + Vector3.yAxis * Tune.BODY_UP end
end

-- A spill bursting out of a body standing at `feet`: a white-hot heart, bars of light and a twinkle.
function treasureFx.Spill(kit: TKit, feet: Vector3)
	local middle = feet + Vector3.yAxis * Tune.BODY_UP
	emit(kit, "SpillCore", 1, middle)
	emit(kit, "Rays", Tune.SPILL_RAYS, middle)
	emit(kit, "Glints", Tune.SPILL_GLINTS, middle)
end

-- The jackpot as a body standing at `feet` falls: its loot's light blowing out of it, a column of it shooting up and
-- a square ring on the floor.
function treasureFx.Jackpot(kit: TKit, feet: Vector3)
	local middle = feet + Vector3.yAxis * Tune.BODY_UP
	for name, count in Tune.JACKPOT :: { [string]: number } do
		emit(kit, name, count, middle)
	end
	emit(kit, "Ring", 1, feet + Vector3.yAxis * 0.2)
end

-- The colour of the floor under `at` and the point on it, or the default and nil.
local function floorAt(at: Vector3): (Color3, Vector3?)
	local hit = sightCast(at + Vector3.yAxis * Tune.FLOOR_LOOK, Vector3.yAxis * -Tune.FLOOR_DEPTH)
	if not hit then return Tune.DEFAULT_FLOOR, nil end
	local part = hit.Instance
	return if part:IsA("BasePart") then part.Color else Tune.DEFAULT_FLOOR, hit.Position
end

-- The stud chunks a dig pushes up out of the floor, built once, narrowest first (brokenFloor's templates).
local function rubbleTemplates(): { BasePart }
	if #rubble > 0 then return rubble end
	for i, size in { Vector3.new(2, 1.6, 1.6), Vector3.new(3, 2.2, 2.2), Vector3.new(4, 3, 2.6) } do
		local chunk = Instance.new("Part")
		chunk.Name = `Chunk{i}`
		chunk.Size = size
		chunk.TopSurface = Enum.SurfaceType.Studs
		chunk.BottomSurface = Enum.SurfaceType.Inlet
		chunk.Anchored = true
		chunk.CanCollide = false
		chunk.CanQuery = false
		chunk.CanTouch = false
		chunk.CastShadow = false
		rubble[i] = chunk
	end
	return rubble
end

-- A dig starting at `feet`, `seconds` long: its floor broken up round it for as long, in its own colour, and the
-- puffs that follow (DigPuff) dyed to match.
function treasureFx.StartDig(kit: TKit, feet: Vector3, seconds: number)
	local color, floor = floorAt(feet)
	kit.Bursts.Dirt.Color = ColorSequence.new(color:Lerp(Color3.new(0, 0, 0), 1 - Tune.DIRT_SHADE))
	if not floor then return end
	brokenFloor.Crater(slabs, rubbleTemplates(), floor, color, Tune.CRATER_RADIUS, seconds + 0.8, {
		Size = Tune.CRATER_SIZE,
	})
end

-- One claw at the floor at `feet`: its dirt kicked up with a few glints of the loot.
function treasureFx.DigPuff(kit: TKit, feet: Vector3)
	-- Over the rim of its crater, or the chunks hide it.
	local at = feet + Vector3.yAxis * 1.2
	emit(kit, "Dirt", Tune.DIRT_PUFFS, at)
	emit(kit, "Glints", Tune.DIRT_GLINTS, at)
end

-- Gone into the floor at `feet` with what it carried: a last puff of dirt and a twinkle where it went.
function treasureFx.Escape(kit: TKit, feet: Vector3)
	emit(kit, "Dirt", Tune.ESCAPE_PUFFS, feet + Vector3.yAxis * 0.5)
	emit(kit, "Glints", Tune.ESCAPE_GLINTS, feet + Vector3.yAxis * 1.5)
end

-- Where a body digging from `from` (its ground CFrame) is drawn `age` seconds into a dig of `seconds`, and whether it
-- is under the floor: clawing, shaken where it stands and sinking a little as the floor gives, then diving under,
-- spinning, faster and faster, and held there.
function treasureFx.DigFrame(from: CFrame, age: number, seconds: number): (CFrame, boolean)
	local position = from.Position
	-- A ground frame is CFrame.Angles(0, yaw, 0) at the feet (EnemiesController's buildTarget).
	local yaw = math.atan2(from.ZVector.X, from.ZVector.Z)
	local clawSeconds = seconds * Tune.DIG_SHARE
	if age < clawSeconds then
		local shake = Tune.DIG_SHAKE
		local rate = Tune.DIG_SHAKE_RATE
		local wobble = Vector3.new(math.sin(age * rate) * shake, 0, math.cos(age * rate * 1.3) * shake)
		local sink = Tune.DIG_SINK * age / clawSeconds
		return CFrame.new(position + wobble - Vector3.yAxis * sink) * CFrame.Angles(0, yaw, 0), false
	end

	local u = math.min((age - clawSeconds) / math.max(seconds - clawSeconds, 1e-3), 1)
	local eased = u * u
	local depth = Tune.DIG_SINK + (Tune.DIVE_DEPTH - Tune.DIG_SINK) * eased
	local turn = yaw + 2 * math.pi * Tune.DIVE_TURNS * eased
	return CFrame.new(position - Vector3.yAxis * depth) * CFrame.Angles(0, turn, 0), depth >= Tune.BURIED_DEPTH
end

-- Once a frame, at `scale` (the match's clock): the dig's floor chunks and every particle, held where they are while
-- the match is stopped.
function treasureFx.Step(scale: number?)
	brokenFloor.Step(slabs, scale)
	scaledEmitters.Set(particles, scale or 1)
end

return treasureFx
