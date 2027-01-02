-- What the Spider Queen's cave family's effects share (CreaturesController's kinds), so its nine read as one family and
-- pay for one set of emitters: its colours, its rock, its light (painted in each creature's own, LIGHTS), its silk, the
-- camera's shake, and calls owed a beat later. In the house look (VFX.md 30, 51, 69). Stepped by CreaturesController on
-- the enemies' clock. What only one of them throws is its own kind's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
-- Up through PlayerScripts (this module runs there), the copies that run (see HudController).
local CameraController = require(script.Parent.Parent.Parent.GlobalClient.Controllers.CameraController)
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local floorMap = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorMap)
local fxLater = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxLater)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local creatureFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
creatureFx.SPRITES = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	PUFF = "rbxassetid://137289777881204",
})

-- The family's: the Queen's red light, bone, the cave's rock, silk, a miner's lamp and steel.
creatureFx.COLORS = table.freeze({
	RED_HOT = Color3.fromRGB(255, 232, 206),
	RED = Color3.fromRGB(255, 70, 48),
	RED_DEEP = Color3.fromRGB(178, 22, 34),
	RED_DARK = Color3.fromRGB(72, 10, 24),
	BONE = Color3.fromRGB(233, 213, 170),
	BONE_DEEP = Color3.fromRGB(150, 116, 88),
	-- The Cave Scorpion's, off its paint.
	SHELL_PALE = Color3.fromRGB(143, 116, 230),
	SHELL = Color3.fromRGB(90, 69, 168),
	SHELL_DEEP = Color3.fromRGB(39, 29, 78),
	ROCK_PALE = Color3.fromRGB(142, 170, 190),
	ROCK = Color3.fromRGB(85, 114, 136),
	ROCK_DEEP = Color3.fromRGB(34, 48, 62),
	SILK = Color3.fromRGB(240, 234, 222),
	SILK_DEEP = Color3.fromRGB(176, 166, 168),
	LAMP = Color3.fromRGB(255, 196, 84),
	STEEL_HOT = Color3.fromRGB(255, 240, 200),
	STEEL = Color3.fromRGB(255, 178, 64),
})

local C = creatureFx.COLORS
local SPRITES = creatureFx.SPRITES

-- What the lit bursts (LIT) are drawn in, one for each creature: red cubes out of a body or left dripping read as blood,
-- whatever threw them, and the game's age rating rests on there being none. Each is born Hot, cools through Full and Deep
-- and dies Dark; Else is the unlit burst its pixels and embers go as while another's are still in the air. Queen is her
-- own red light: the Red Queen's and the Crystal Eye's ray, never for what comes off a body.
type TLight = { Hot: Color3, Full: Color3, Deep: Color3, Dark: Color3, Else: string? }
creatureFx.LIGHTS = table.freeze({
	Queen = { Hot = C.RED_HOT, Full = C.RED, Deep = C.RED_DEEP, Dark = C.RED_DARK },
	-- The Burst Tick's: the house fire.
	Fire = {
		Hot = houseFire.Flame.Hot,
		Full = houseFire.Flame.Amber,
		Deep = houseFire.Flame.Orange,
		Dark = Color3.fromRGB(96, 46, 26),
		Else = "Sparks",
	},
	-- The Nest Walker's: a lantern's light through an egg's shell.
	Egg = {
		Hot = Color3.fromRGB(255, 251, 236),
		Full = Color3.fromRGB(255, 208, 116),
		Deep = Color3.fromRGB(214, 156, 88),
		Dark = C.BONE_DEEP,
		Else = "Bone",
	},
	-- The Cave Scorpion's: its violet shell.
	Shell = {
		Hot = Color3.fromRGB(238, 230, 255),
		Full = C.SHELL_PALE,
		Deep = C.SHELL,
		Dark = C.SHELL_DEEP,
		Else = "Gravel",
	},
	-- The Rock Worm's: the cave's stone struck.
	Rock = {
		Hot = Color3.fromRGB(226, 240, 250),
		Full = C.ROCK_PALE,
		Deep = C.ROCK,
		Dark = C.ROCK_DEEP,
		Else = "Gravel",
	},
	-- The Cart Crab's: its iron, cooling grey.
	Iron = {
		Hot = C.STEEL_HOT,
		Full = C.STEEL,
		Deep = Color3.fromRGB(132, 116, 108),
		Dark = Color3.fromRGB(58, 62, 74),
		Else = "Sparks",
	},
	-- The Web Spinner's: its silk.
	Silk = {
		Hot = Color3.new(1, 1, 1),
		Full = C.SILK,
		Deep = C.SILK_DEEP,
		Dark = Color3.fromRGB(98, 92, 102),
		Else = "Silk",
	},
} :: { [string]: TLight })
-- The lit bursts and the longest any of each is in the air; the ones that linger past a flash.
local LIT: { [string]: number } = table.freeze({ Glow = 0.3, Core = 0.1, Bars = 0.17, Pixels = 0.5, Embers = 1.3 })
local LINGERS = table.freeze({ Pixels = true, Embers = true })

local Tune = table.freeze({
	RING_WAYS = 8,
	SHAKE_ROUGHNESS = 9,
	SHAKE_SECONDS = 0.28,
	FELT = 40,
	-- Slabs of broken floor standing at once, for the whole family.
	MAX_SLABS = 60,
	WARM_A_FRAME = 2,
	CRATER_SEEN = 110,
})

local particles = scaledEmitters.New()
local bursts: { [string]: ParticleEmitter } = {}
-- The light each lit burst is painted in now, when the last of it is out of the air, and each light's ramps, made once.
local painted: { [string]: string } = {}
local litUntil: { [string]: number } = {}
local ramps: { [string]: { [string]: ColorSequence } } = {}
local ringThrows: { [string]: { ParticleEmitter } } = {}
local ringScales: { [string]: number } = {}
local anchor: Attachment? = nil
local ringHolder: Part? = nil
local slabs: brokenFloor.TPool? = nil
local rubble: { BasePart } = {}
local calls: fxLater.TCalls = {}
local clock = 0

function creatureFx.Numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

function creatureFx.Ramp(...: Color3): ColorSequence
	local list = { ... }
	if #list == 1 then return ColorSequence.new(list[1]) end
	local keys = table.create(#list)
	for i, color in list do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), color)
	end
	return ColorSequence.new(keys)
end

local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp

-- An emitter of the house's under `parent`, off (Rate 0) until its owner fires or runs it, on the match's clock. A pixel
-- and a streak are never turned; the soft puffs are. `isReal`: in real time instead, the match held or not.
function creatureFx.NewEmitter(name: string, texture: string, parent: Instance, isReal: boolean?): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == SPRITES.BLOCK then voxels.Dress(emitter) end
	if texture == SPRITES.PUFF then houseFire.Sheet(emitter) end
	emitter.LightInfluence = 0
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = if texture == SPRITES.PUFF then NumberRange.new(0, 360) else NumberRange.new(0)
	if not isReal then scaledEmitters.Add(particles, emitter) end
	emitter.Parent = parent
	return emitter
end

local function newBurst(name: string, texture: string, parent: Instance): ParticleEmitter
	local emitter = creatureFx.NewEmitter(name, texture, parent)
	bursts[name] = emitter
	return emitter
end

local function build(): Attachment
	local made = burstHost.New("CreatureBursts")

	-- The cave's rock heaved up: soft, heavy, no light of its own.
	local dust = newBurst("Dust", SPRITES.PUFF, made)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.SpreadAngle = Vector2.new(75, 75)
	dust.Lifetime = NumberRange.new(0.55, 0.95)
	dust.Speed = NumberRange.new(6, 13)
	dust.Drag = 4
	dust.Acceleration = Vector3.new(0, -6, 0)
	dust.Size = numbers({ 0, 1.2, 0.3, 2.5, 1, 3.3 })
	dust.Transparency = numbers({ 0, 0.15, 0.6, 0.45, 1, 1 })
	dust.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
	dust.LightEmission = 0

	-- Gravel thrown up that falls back.
	local gravel = newBurst("Gravel", SPRITES.BLOCK, made)
	gravel.EmissionDirection = Enum.NormalId.Top
	gravel.SpreadAngle = Vector2.new(42, 42)
	gravel.Lifetime = NumberRange.new(0.5, 0.85)
	gravel.Speed = NumberRange.new(12, 24)
	gravel.Acceleration = Vector3.new(0, -62, 0)
	gravel.Size = numbers({ 0, 0.42, 1, 0.26 })
	gravel.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
	gravel.LightEmission = 0

	-- A soft light, biggest on its first frame.
	local glow = newBurst("Glow", SPRITES.SOFT, made)
	glow.Lifetime = NumberRange.new(0.22, 0.3)
	glow.Speed = NumberRange.new(0)
	glow.Size = numbers({ 0, 7, 0.3, 5.2, 1, 1.5 })
	glow.Transparency = numbers({ 0, 0.45, 1, 1 })
	glow.Color = ramp(C.RED_HOT, C.RED, C.RED_DEEP)
	glow.LightEmission = 1
	glow.ZOffset = 0.5

	-- Its white-hot heart, gone in a blink.
	local core = newBurst("Core", SPRITES.BLOCK, made)
	core.Lifetime = NumberRange.new(0.07, 0.1)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 2.6, 1, 0.3 })
	core.Color = ramp(C.RED_HOT, C.RED)
	core.LightEmission = 1
	core.Brightness = 1.6
	core.ZOffset = 1

	-- Long bars on a blow's first frame, gone before they slow (VFX.md 69).
	local bars = newBurst("Bars", SPRITES.BLOCK, made)
	bars.EmissionDirection = Enum.NormalId.Top
	bars.SpreadAngle = Vector2.new(75, 75)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.Squash = numbers({ 0, -3.2, 1, -1.6 })
	bars.Lifetime = NumberRange.new(0.1, 0.17)
	bars.Speed = NumberRange.new(55, 90)
	bars.Drag = 6
	bars.Size = numbers({ 0, 0.8, 1, 0.3 })
	bars.Color = ramp(C.RED_HOT, C.RED, C.RED_DEEP)
	bars.LightEmission = 1
	bars.Brightness = 1.8

	-- Pixels that swell as they fly, hang and pop.
	local pixels = newBurst("Pixels", SPRITES.BLOCK, made)
	pixels.EmissionDirection = Enum.NormalId.Top
	pixels.SpreadAngle = Vector2.new(80, 80)
	pixels.Lifetime = NumberRange.new(0.28, 0.5)
	pixels.Speed = NumberRange.new(14, 34)
	pixels.Drag = 5
	pixels.Acceleration = Vector3.new(0, 4, 0)
	pixels.Size = numbers({ 0, 0.5, 0.25, 0.95, 0.7, 0.8, 1, 0 })
	pixels.Color = ramp(C.RED_HOT, C.RED, C.RED_DEEP, C.RED_DARK)
	pixels.LightEmission = 0.5
	pixels.Brightness = 1.4

	-- Embers left drifting up after it.
	local embers = newBurst("Embers", SPRITES.BLOCK, made)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.SpreadAngle = Vector2.new(60, 60)
	embers.Lifetime = NumberRange.new(0.8, 1.3)
	embers.Speed = NumberRange.new(4, 10)
	embers.Drag = 2.5
	embers.Acceleration = Vector3.new(0, 5, 0)
	embers.Size = numbers({ 0, 0.36, 0.7, 0.3, 1, 0 })
	embers.Transparency = numbers({ 0, 0, 0.3, 0.6, 0.45, 0, 0.65, 0.7, 0.8, 0.1, 1, 1 })
	embers.Color = ramp(C.RED_HOT, C.RED, C.RED_DEEP)
	embers.LightEmission = 0.7

	-- Steel struck: thin sparks that slow and hang a moment.
	local sparks = newBurst("Sparks", SPRITES.BLOCK, made)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(55, 55)
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Squash = numbers({ 0, -2.4, 1, -1 })
	sparks.Lifetime = NumberRange.new(0.18, 0.34)
	sparks.Speed = NumberRange.new(22, 40)
	sparks.Drag = 8
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Size = numbers({ 0, 0.5, 1, 0.15 })
	sparks.Color = ramp(C.STEEL_HOT, C.STEEL, C.BONE_DEEP)
	sparks.LightEmission = 1
	sparks.Brightness = 1.6

	-- Chips of bone and shell: what a blow knocks off one of the family. Never its red (Pixels): red bits off a struck body
	-- read as blood, and the game's age rating rests on there being none.
	local chips = newBurst("Bone", SPRITES.BLOCK, made)
	chips.EmissionDirection = Enum.NormalId.Top
	chips.SpreadAngle = Vector2.new(60, 60)
	chips.Lifetime = NumberRange.new(0.5, 0.85)
	chips.Speed = NumberRange.new(14, 28)
	chips.Acceleration = Vector3.new(0, -58, 0)
	chips.Size = numbers({ 0, 0.5, 1, 0.3 })
	chips.Color = ramp(C.BONE, C.BONE_DEEP)
	chips.LightEmission = 0

	-- Silk torn: pale flecks that fall slowly.
	local silk = newBurst("Silk", SPRITES.BLOCK, made)
	silk.EmissionDirection = Enum.NormalId.Top
	silk.SpreadAngle = Vector2.new(110, 110)
	silk.Lifetime = NumberRange.new(0.6, 1.1)
	silk.Speed = NumberRange.new(5, 15)
	silk.Drag = 4
	silk.Acceleration = Vector3.new(0, -9, 0)
	silk.Size = numbers({ 0, 0.34, 0.8, 0.26, 1, 0 })
	silk.Color = ramp(C.SILK, C.SILK_DEEP)
	silk.LightEmission = 0.15

	return made
end

local function newThrow(name: string, color: Color3, deep: Color3, light: number, opacity: number, parent: Attachment)
	local throw = creatureFx.NewEmitter(name, SPRITES.PUFF, parent)
	throw.EmissionDirection = Enum.NormalId.Front
	throw.SpreadAngle = Vector2.new(22, 7)
	throw.Lifetime = NumberRange.new(0.7, 1.1)
	throw.Speed = NumberRange.new(40, 70)
	throw.Drag = 8
	throw.Acceleration = Vector3.new(0, 1.5, 0)
	throw.RotSpeed = NumberRange.new(-40, 40)
	throw.Size = numbers({ 0, 1.2, 0.25, 2.6, 1, 3.6 })
	throw.Transparency = numbers({ 0, 1 - opacity, 0.4, 1 - opacity * 0.8, 1, 1 })
	throw.Color = ramp(color, deep)
	throw.LightEmission = light
	local list = ringThrows[name]
	if not list then
		list = {}
		ringThrows[name] = list
	end
	table.insert(list, throw)
end

local function buildRing(): Part
	local holder = Instance.new("Part")
	holder.Name = "CreatureRing"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	for way = 1, Tune.RING_WAYS do
		local attachment = Instance.new("Attachment")
		attachment.CFrame = CFrame.Angles(0, (way - 1) / Tune.RING_WAYS * 2 * math.pi, 0)
		attachment.Parent = holder
		newThrow("RingRock", C.ROCK_PALE, C.ROCK_DEEP, 0, 0.6, attachment)
		-- (Soot, and never fire: a coloured puff reads as smoke that changed colour.)
		newThrow("RingSoot", houseFire.Flame.Soot, C.ROCK_DEEP, 0, 0.6, attachment)
	end
	holder.Parent = Workspace.Terrain
	return holder
end

-- A light's ramp for each lit burst, made once.
local function rampsOf(light: string): { [string]: ColorSequence }
	local found = ramps[light]
	if found then return found end
	local own = creatureFx.LIGHTS[light]
	local warm = ramp(own.Hot, own.Full, own.Deep)
	local made = {
		Glow = warm,
		Core = ramp(own.Hot, own.Full),
		Bars = warm,
		Pixels = ramp(own.Hot, own.Full, own.Deep, own.Dark),
		Embers = warm,
	}
	ramps[light] = made
	return made
end

-- The lit burst `name` in `light`: the one emitter there is, painted when the light changes and nothing of it is in the air
-- (a Color turns what is already thrown). Still in the air in another's: a flash, gone in a third of a second, takes the
-- new light; pixels and embers go as the material the light names (Else); and the Queen's red is never laid over
-- another's, hers go in the colour that is there.
local function litBurst(name: string, light: string): ParticleEmitter
	local emitter = bursts[name]
	if painted[name] ~= light then
		local isBusy = clock < (litUntil[name] or 0)
		local other = creatureFx.LIGHTS[light].Else
		if isBusy and LINGERS[name] and other then return bursts[other] end
		if not isBusy or light ~= "Queen" then
			emitter.Color = rampsOf(light)[name]
			painted[name] = light
		end
	end
	litUntil[name] = clock + LIT[name]
	return emitter
end

-- `count` of the shared burst `name` (Dust, Gravel, Glow, Core, Bars, Pixels, Embers, Sparks, Bone, Silk) at `at`, thrown
-- up or along `direction`; a lit one (LIT) in `light` (LIGHTS, or the Queen's). An emitter fired at two places in one
-- frame draws only one of them: a kind that throws the same burst twice a frame staggers them (Later) or makes its own.
function creatureFx.Burst(name: string, count: number, at: Vector3, direction: Vector3?, light: string?)
	if count <= 0 then return end
	local made = anchor or build()
	anchor = made
	burstHost.Place(
		made,
		if direction and direction.Magnitude > 1e-3
			then CFrame.lookAt(at, at + direction) * CFrame.Angles(-math.pi / 2, 0, 0)
			else CFrame.new(at)
	)
	fxBudget.Emit(if LIT[name] then litBurst(name, light or "Queen") else bursts[name], count, at)
end

-- A flat ring thrown out over the floor round `at`: "RingRock" or "RingSoot", `count` from each of its eight throws,
-- `scale` its reach (1 is about 12 studs). A new scale is a write an emitter: keep to a few.
function creatureFx.Ring(name: string, count: number, at: Vector3, scale: number)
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

-- How far `at` is from what the camera looks at; math.huge with no camera.
function creatureFx.DistanceTo(at: Vector3): number
	local camera = Workspace.CurrentCamera
	return if camera then (camera.Focus.Position - at).Magnitude else math.huge
end

function creatureFx.IsNear(at: Vector3, reach: number): boolean
	return creatureFx.DistanceTo(at) <= reach
end

-- An attachment to throw effects from, loose in the world.
function creatureFx.NewHost(name: string): Attachment
	local host = Instance.new("Attachment")
	host.Name = name
	host.Parent = Workspace.Terrain
	return host
end

-- A blow at `at` felt by this camera, `strength` at its middle, gone FELT studs (or `felt`) off.
function creatureFx.Shake(at: Vector3, strength: number, felt: number?)
	local reach = felt or Tune.FELT
	local distance = creatureFx.DistanceTo(at)
	if distance >= reach then return end
	local share = 1 - distance / reach
	CameraController.Shake(strength * share * share, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
end

-- The floor under `at` (its colour and where), or the cave's rock with none.
function creatureFx.FloorAt(at: Vector3): (Color3, Vector3?, BasePart?)
	local floor, _, part = floorMap.Under(at + Vector3.yAxis * 3, 12)
	return if part then part.Color else C.ROCK, floor, part
end

-- The pool every slab of the family's broken floor comes from, for brokenFloor's own calls.
function creatureFx.Slabs(): brokenFloor.TPool
	local pool = slabs or brokenFloor.NewPool("CreatureSlabs", Tune.MAX_SLABS)
	slabs = pool
	return pool
end

-- The stud chunks the floor is broken into, built once, narrowest first (brokenFloor's templates).
local function rubbleTemplates(): { BasePart }
	if #rubble > 0 then return rubble end
	for i, size in
		{ Vector3.new(1.4, 1.2, 1.2), Vector3.new(2, 1.6, 1.6), Vector3.new(3, 2.2, 2.2), Vector3.new(4, 3, 2.6) }
	do
		local chunk = Instance.new("Part")
		chunk.Name = `Chunk{i}`
		chunk.Anchored = true
		chunk.CanCollide = false
		chunk.CanQuery = false
		chunk.CanTouch = false
		chunk.CastShadow = false
		chunk.Size = size
		chunk.TopSurface = Enum.SurfaceType.Studs
		chunk.BottomSurface = Enum.SurfaceType.Inlet
		rubble[i] = chunk
	end
	return rubble
end

-- Those chunks, narrowest first, for a kind that pushes its own up one by one (brokenFloor.Push with Slabs).
function creatureFx.Rubble(): { BasePart }
	return rubbleTemplates()
end

-- The floor broken up in rings round `at`, in its own colour, out to `radius`, standing `hold` seconds; `size` is how
-- big its slabs are (nil: by the radius). Nothing past where it could be seen: solid pieces are not fxBudget's.
function creatureFx.Crater(at: Vector3, radius: number, hold: number, size: number?)
	if not creatureFx.IsNear(at, Tune.CRATER_SEEN) then return end
	local color, floor = creatureFx.FloorAt(at)
	if not floor then return end
	brokenFloor.Crater(
		creatureFx.Slabs(),
		rubbleTemplates(),
		floor,
		color,
		radius,
		hold,
		if size then { Size = size } else nil
	)
end

-- `run` in `seconds` of the enemies' time, inside the frame step (never task.delay).
function creatureFx.Later(seconds: number, run: () -> ())
	fxLater.Add(calls, clock + seconds, run)
end

-- The family's broken floor built ahead, a few slabs a call: true once it is.
function creatureFx.WarmFloor(): boolean
	return brokenFloor.Warm(creatureFx.Slabs(), rubbleTemplates(), Tune.MAX_SLABS, Tune.WARM_A_FRAME)
end

-- All the family's shared effects are made of, a piece a call: true once it is.
function creatureFx.Warm(): boolean
	if not anchor then
		anchor = build()
		return false
	end
	if not ringHolder then
		ringHolder = buildRing()
		return false
	end
	return brokenFloor.Warm(creatureFx.Slabs(), rubbleTemplates(), Tune.MAX_SLABS, 1)
end

-- A giant's entrance is over a held match: what it sprays and throws runs on, or it hangs in the air until he has come.
-- `pace`: how fast the entrance itself goes, held back where there is something to look at.
local isEntrance, entrancePace = false, 1
function creatureFx.SetEntrance(isOn: boolean, pace: number?)
	isEntrance, entrancePace = isOn, pace or 1
end

function creatureFx.IsEntrance(): boolean
	return isEntrance
end

-- How fast what is thrown goes: the match's pace.
function creatureFx.Pace(): number
	return if isEntrance then entrancePace else TimeCore.TimeScale
end

-- Once a frame: `dt` of enemy time, 0 while the match is held.
function creatureFx.Step(dt: number)
	clock += dt
	fxLater.Step(calls, clock)
	scaledEmitters.Set(particles, if isEntrance then entrancePace else TimeCore.TimeScale * TimeCore.EnemyTimeScale)
	if slabs then brokenFloor.Step(slabs, creatureFx.Pace()) end
end

return creatureFx
