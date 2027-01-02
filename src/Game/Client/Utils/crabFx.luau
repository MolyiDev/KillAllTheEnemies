-- The Cart Crab's effects (CreaturesController/Kinds/CartCrab times them): bullets ringing off its shut cart, the iron
-- banging down, the claw's sweep and its snap, and the forge light of a body with its cart off, the moment to shoot it. In
-- the family's colours and pools (creatureFx, VFX.md 30, 69); stepped on the enemies' clock.
local Workspace = game:GetService("Workspace")
-- Up through PlayerScripts (this module runs there), the copy that runs (see HudController).
local creatureFx = require(script.Parent.creatureFx)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local crabFx = {}

local C = creatureFx.COLORS
local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local UP = Vector3.yAxis
local LIGHT = creatureFx.LIGHTS.Iron

local Tune = table.freeze({
	-- Emitters that run (a soft body's light, a claw's sweep) drawn at once, and how far off.
	GLOWS = 7,
	SWEEPS = 3,
	SEEN = 90,
	-- Copies of the bullet's burst, as many bullets may land in one frame.
	RICOCHETS = 4,
	-- The cart's foot: dust and rock are thrown out from RIM_WAYS points round it, RIM_OUT off its middle (off the middle
	-- itself they came up inside the cart, unseen).
	RIMS = 2,
	RIM_WAYS = 7,
	RIM_OUT = 2.5,
})

export type TGlow = { Host: Attachment, Emitters: { ParticleEmitter }, IsUsed: boolean }
export type TSweep = { Part: BasePart, Trail: Trail, IsUsed: boolean }
type TRicochet = { Host: Attachment, Bars: ParticleEmitter, Sparks: ParticleEmitter, Glint: ParticleEmitter }
type TRim = { Part: BasePart, Dust: { ParticleEmitter }, Rock: { ParticleEmitter }, Sparks: { ParticleEmitter } }
type TSnap = { [string]: ParticleEmitter }

local glows: { TGlow } = {}
local sweeps: { TSweep } = {}
local ricochets: { TRicochet } = {}
local nextRicochet = 1
local rims: { TRim } = {}
local nextRim = 1
local snapHost: Attachment? = nil
local snap: TSnap = {}
local random = Random.new()

function crabFx.IsSeen(at: Vector3): boolean
	return creatureFx.IsNear(at, Tune.SEEN)
end

-- ============================== A bullet on the cart

local function newRicochet(): TRicochet
	local host = burstHost.New("CrabRicochet")
	-- The bullet itself going off somewhere else: one or two long bars, gone in a blink.
	local bars = creatureFx.NewEmitter("Bars", SPRITES.BLOCK, host)
	bars.EmissionDirection = Enum.NormalId.Front
	bars.SpreadAngle = Vector2.new(26, 26)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.Squash = numbers({ 0, -3.4, 1, -2 })
	bars.Lifetime = NumberRange.new(0.1, 0.16)
	bars.Speed = NumberRange.new(70, 110)
	bars.Drag = 3
	bars.Size = numbers({ 0, 0.85, 1, 0.4 })
	bars.Color = ramp(C.STEEL_HOT, C.STEEL, C.STEEL)
	bars.LightEmission = 1
	bars.Brightness = 2.2

	local sparks = creatureFx.NewEmitter("Sparks", SPRITES.BLOCK, host)
	sparks.EmissionDirection = Enum.NormalId.Front
	sparks.SpreadAngle = Vector2.new(58, 58)
	sparks.Lifetime = NumberRange.new(0.2, 0.42)
	sparks.Speed = NumberRange.new(14, 30)
	sparks.Drag = 4
	sparks.Acceleration = Vector3.new(0, -46, 0)
	sparks.Size = numbers({ 0, 0.42, 0.6, 0.36, 1, 0 })
	sparks.Color = ramp(LIGHT.Hot, LIGHT.Full, LIGHT.Full, LIGHT.Deep)
	sparks.LightEmission = 0.8
	sparks.Brightness = 1.8

	-- The white point where it struck.
	local glint = creatureFx.NewEmitter("Core", SPRITES.BLOCK, host)
	glint.Lifetime = NumberRange.new(0.06, 0.08)
	glint.Speed = NumberRange.new(0)
	glint.Size = numbers({ 0, 1.9, 1, 0.3 })
	glint.Color = ramp(Color3.new(1, 1, 1), C.STEEL_HOT)
	glint.LightEmission = 1
	glint.Brightness = 2
	glint.ZOffset = 1
	return { Host = host, Bars = bars, Sparks = sparks, Glint = glint }
end

-- A bullet from `from` glances off the cart at `at`, which stands round `center`.
function crabFx.Ricochet(at: Vector3, center: Vector3, from: Vector3)
	local copy = ricochets[nextRicochet]
	if not copy then
		copy = newRicochet()
		ricochets[nextRicochet] = copy
	end
	nextRicochet = nextRicochet % Tune.RICOCHETS + 1

	local out = (at - center) * Vector3.new(1, 0.3, 1)
	local normal = if out.Magnitude > 1e-3 then out.Unit else UP
	local way = (at - from).Unit
	local glance = way - normal * (2 * way:Dot(normal)) + UP * random:NextNumber(0.2, 0.8)
	burstHost.Place(copy.Host, CFrame.lookAt(at, at + glance))
	fxBudget.Emit(copy.Glint, 1, at)
	fxBudget.Emit(copy.Bars, 2, at)
	fxBudget.Emit(copy.Sparks, 6, at)
end

-- ============================== The iron and the claw

-- A shut cart shaken from inside, its light leaking from under its front rim at `front` (it faces `way`): what gives its
-- ambush away. `strength` 0 to 1, harder as it comes.
function crabFx.Tell(front: Vector3, way: Vector3, strength: number)
	creatureFx.Burst("Glow", 1, front + way * 0.6 + UP * 0.4, nil, "Iron")
	creatureFx.Burst("Sparks", math.floor(8 + 11 * strength), front, way * 1.3 + UP)
	creatureFx.Burst("Gravel", 3, front)
	creatureFx.Shake(front, 0.15 + 0.25 * strength, 28)
end

local function hiddenPart(name: string): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	return part
end

local function newRim(): TRim
	local part = hiddenPart("CrabRim")
	local rim: TRim = { Part = part, Dust = {}, Rock = {}, Sparks = {} }
	for way = 1, Tune.RIM_WAYS do
		local spot = Instance.new("Attachment")
		spot.CFrame = CFrame.Angles(0, way / Tune.RIM_WAYS * 2 * math.pi, 0) * CFrame.new(0, 0, -Tune.RIM_OUT)
		spot.Parent = part

		local dust = creatureFx.NewEmitter("RimDust", SPRITES.PUFF, spot)
		dust.EmissionDirection = Enum.NormalId.Front
		dust.SpreadAngle = Vector2.new(30, 14)
		dust.Lifetime = NumberRange.new(0.45, 0.8)
		dust.Speed = NumberRange.new(9, 20)
		dust.Drag = 5
		dust.Acceleration = Vector3.new(0, 3, 0)
		dust.RotSpeed = NumberRange.new(-50, 50)
		dust.Size = numbers({ 0, 0.8, 0.3, 1.9, 1, 2.8 })
		dust.Transparency = numbers({ 0, 0.15, 0.5, 0.45, 1, 1 })
		dust.Color = ramp(C.ROCK_PALE:Lerp(Color3.new(1, 1, 1), 0.25), C.ROCK_PALE, C.ROCK)
		dust.LightEmission = 0
		rim.Dust[way] = dust

		local rock = creatureFx.NewEmitter("RimRock", SPRITES.BLOCK, spot)
		rock.EmissionDirection = Enum.NormalId.Front
		rock.SpreadAngle = Vector2.new(35, 30)
		rock.Lifetime = NumberRange.new(0.35, 0.6)
		rock.Speed = NumberRange.new(9, 19)
		rock.Acceleration = Vector3.new(0, -34, 0)
		rock.Size = numbers({ 0, 0.55, 1, 0.3 })
		rock.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
		rock.LightEmission = 0
		rim.Rock[way] = rock

		local sparks = creatureFx.NewEmitter("RimSparks", SPRITES.BLOCK, spot)
		sparks.EmissionDirection = Enum.NormalId.Front
		sparks.SpreadAngle = Vector2.new(40, 12)
		sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
		sparks.Squash = numbers({ 0, -2.8, 1, -1.4 })
		sparks.Lifetime = NumberRange.new(0.13, 0.22)
		sparks.Speed = NumberRange.new(26, 46)
		sparks.Drag = 5
		sparks.Size = numbers({ 0, 0.6, 1, 0.25 })
		sparks.Color = ramp(LIGHT.Hot, LIGHT.Full, LIGHT.Deep)
		sparks.LightEmission = 1
		sparks.Brightness = 1.8
		rim.Sparks[way] = sparks
	end
	part.Parent = Workspace.Terrain
	return rim
end

-- The cart comes down on the floor round `at`, `strength` 0 to 1.
function crabFx.Bang(at: Vector3, strength: number)
	local rim = rims[nextRim]
	if not rim then
		rim = newRim()
		rims[nextRim] = rim
	end
	nextRim = nextRim % Tune.RIMS + 1
	rim.Part.CFrame = CFrame.new(at + UP * 0.35) * CFrame.Angles(0, random:NextNumber(0, math.pi), 0)
	for way = 1, Tune.RIM_WAYS do
		fxBudget.Emit(rim.Dust[way], 1 + 2 * strength, at)
		-- (A burst of one always draws: a light bang is dust alone.)
		if strength < 0.4 then continue end
		fxBudget.Emit(rim.Rock[way], 1.5 * strength, at)
		if strength >= 0.5 then fxBudget.Emit(rim.Sparks[way], 1.6 * strength, at) end
	end
	-- Slammed down whole, it cracks the floor round its rim.
	if strength >= 1 then creatureFx.Crater(at, 3.3, 0.9, 0.3) end
	creatureFx.Shake(at, 0.75 * strength, 34)
end

local function buildSnap(): Attachment
	local host = burstHost.New("CrabSnap")
	local flash = creatureFx.NewEmitter("Flash", SPRITES.SOFT, host)
	flash.Lifetime = NumberRange.new(0.12)
	flash.Speed = NumberRange.new(0)
	flash.Size = numbers({ 0, 11, 1, 6 })
	flash.Transparency = numbers({ 0, 0.25, 1, 1 })
	flash.Color = ramp(LIGHT.Hot, LIGHT.Full)
	flash.LightEmission = 1
	flash.ZOffset = 1.5

	local core = creatureFx.NewEmitter("Core", SPRITES.BLOCK, host)
	core.Lifetime = NumberRange.new(0.08)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 4.2, 1, 0.8 })
	core.Color = ramp(Color3.new(1, 1, 1), C.STEEL_HOT)
	core.LightEmission = 1
	core.Brightness = 2
	core.ZOffset = 2

	-- The two halves meeting: bars thrown out along the line they shut on, thick and gone before they slow.
	local bars = creatureFx.NewEmitter("Bars", SPRITES.BLOCK, host)
	bars.EmissionDirection = Enum.NormalId.Front
	bars.SpreadAngle = Vector2.new(70, 22)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.Squash = numbers({ 0, -3, 1, -1.6 })
	bars.Lifetime = NumberRange.new(0.12, 0.2)
	bars.Speed = NumberRange.new(48, 92)
	bars.Drag = 6
	bars.Size = numbers({ 0, 1.15, 1, 0.4 })
	bars.Color = ramp(LIGHT.Hot, LIGHT.Full, LIGHT.Deep)
	bars.LightEmission = 1
	bars.Brightness = 2

	local chips = creatureFx.NewEmitter("Chips", SPRITES.BLOCK, host)
	chips.EmissionDirection = Enum.NormalId.Front
	chips.SpreadAngle = Vector2.new(65, 40)
	chips.Lifetime = NumberRange.new(0.35, 0.7)
	chips.Speed = NumberRange.new(16, 38)
	chips.Drag = 3
	chips.Acceleration = Vector3.new(0, -26, 0)
	chips.Size = numbers({ 0, 0.5, 0.2, 0.95, 0.7, 0.7, 1, 0 })
	chips.Color = ramp(LIGHT.Hot, LIGHT.Full, LIGHT.Deep, LIGHT.Dark)
	chips.LightEmission = 0.5
	chips.Brightness = 1.6

	snap = { Flash = flash, Core = core, Bars = bars, Chips = chips }
	return host
end

-- The claw shuts at `at`, snapping along `way` (flat). `isHard`: out of its cart, the blow that hurts.
function crabFx.Snap(at: Vector3, way: Vector3, isHard: boolean)
	if not isHard then
		creatureFx.Burst("Sparks", 11, at, way + UP * 0.4)
		creatureFx.Shake(at, 0.3, 22)
		return
	end
	local host = snapHost or buildSnap()
	snapHost = host
	burstHost.Place(host, CFrame.lookAt(at, at + way))
	fxBudget.Emit(snap.Flash, 1, at)
	fxBudget.Emit(snap.Core, 1, at)
	fxBudget.Emit(snap.Bars, 14, at)
	fxBudget.Emit(snap.Chips, 18, at)
	creatureFx.Shake(at, 1.5, 42)
	local floor = Vector3.new(at.X, at.Y - 1.4, at.Z)
	creatureFx.Burst("Gravel", 10, floor, way * 0.7 + UP)
	creatureFx.Ring("RingRock", 2, floor, 0.55)
	creatureFx.Crater(floor, 2.4, 1.1, 0.26)
end

local function newSweep(): TSweep
	local part = hiddenPart("CrabSweep")
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 0, 1.1)
	top.Parent = part
	local foot = Instance.new("Attachment")
	foot.Position = Vector3.new(0, 0, -0.9)
	foot.Parent = part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, foot
	trail.Lifetime = 0.16
	trail.MinLength = 0.05
	trail.FaceCamera = false
	trail.LightEmission = 0.75
	trail.LightInfluence = 0
	trail.Brightness = 1.6
	trail.Color = ramp(LIGHT.Hot, LIGHT.Full, LIGHT.Deep, LIGHT.Dark)
	trail.Transparency = numbers({ 0, 0.1, 0.5, 0.35, 1, 1 })
	trail.Enabled = false
	trail.Parent = part
	part.Parent = Workspace.Terrain
	return { Part = part, Trail = trail, IsUsed = false }
end

-- The claw's sweep, from now until EndSweep, moved by MoveSweep; nil with as many as may be are out.
function crabFx.Sweep(at: CFrame): TSweep?
	for index = 1, Tune.SWEEPS do
		local sweep = sweeps[index]
		if not sweep then
			sweep = newSweep()
			sweeps[index] = sweep
		end
		if sweep.IsUsed then continue end
		sweep.IsUsed = true
		sweep.Part.CFrame = at
		sweep.Trail:Clear()
		sweep.Trail.Enabled = true
		return sweep
	end

	return nil
end

function crabFx.MoveSweep(sweep: TSweep, at: CFrame)
	sweep.Part.CFrame = at
end

function crabFx.EndSweep(sweep: TSweep)
	sweep.IsUsed = false
	sweep.Trail.Enabled = false
end

-- ============================== Soft

local function newGlow(): TGlow
	local host = burstHost.New("CrabSoft")
	local light = creatureFx.NewEmitter("Light", SPRITES.SOFT, host)
	light.Lifetime = NumberRange.new(0.32, 0.4)
	light.Speed = NumberRange.new(0)
	light.Size = numbers({ 0, 7, 0.5, 12, 1, 8 })
	light.Transparency = numbers({ 0, 1, 0.4, 0.45, 1, 1 })
	light.Color = ramp(LIGHT.Hot, LIGHT.Full, LIGHT.Deep)
	light.LightEmission = 1
	light.LockedToPart = true
	-- Over the cart that hangs round it.
	light.ZOffset = 3.5
	light.Rate = 9

	local embers = creatureFx.NewEmitter("Heat", SPRITES.BLOCK, host)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.SpreadAngle = Vector2.new(50, 50)
	embers.Lifetime = NumberRange.new(0.4, 0.7)
	embers.Speed = NumberRange.new(7, 14)
	embers.Drag = 2.5
	embers.Acceleration = Vector3.new(0, 7, 0)
	embers.Size = numbers({ 0, 0.45, 0.3, 0.95, 0.75, 0.7, 1, 0 })
	embers.Color = ramp(LIGHT.Hot, LIGHT.Full, LIGHT.Deep, LIGHT.Dark)
	embers.LightEmission = 0.5
	embers.Brightness = 1.5
	embers.ZOffset = 1
	embers.Rate = 22
	return { Host = host, Emitters = { light, embers }, IsUsed = false }
end

-- The light out of a body with its cart off it, until Dim; nil when too far, or as many are lit as may be.
function crabFx.Light(at: Vector3): TGlow?
	if not crabFx.IsSeen(at) then return nil end
	for index = 1, Tune.GLOWS do
		local glow = glows[index]
		if not glow then
			glow = newGlow()
			glows[index] = glow
		end
		if glow.IsUsed then continue end
		glow.IsUsed = true
		burstHost.PlaceAt(glow.Host, at)
		for _, emitter in glow.Emitters do
			emitter.Enabled = true
		end
		return glow
	end

	return nil
end

function crabFx.MoveLight(glow: TGlow, at: Vector3)
	burstHost.PlaceAt(glow.Host, at)
end

function crabFx.Dim(glow: TGlow)
	glow.IsUsed = false
	for _, emitter in glow.Emitters do
		emitter.Enabled = false
	end
end

-- A shot into it while it is out of its cart: it chips and sparks, far more than from any other hit.
function crabFx.Gush(at: Vector3, from: Vector3)
	local back = (from - at) * Vector3.new(1, 0, 1)
	local way = (if back.Magnitude > 1e-3 then back.Unit else UP) + UP * 0.7
	creatureFx.Burst("Core", 1, at, nil, "Iron")
	creatureFx.Burst("Sparks", 8, at, way)
	creatureFx.Burst("Bone", 10, at, way)
end

return crabFx
