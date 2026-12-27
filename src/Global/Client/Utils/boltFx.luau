-- The Hand Crossbow's bolts as they are seen (TGun.Stick, CrossbowCore), in the house look (VFX.md 30: glowing pixels,
-- square rings), in gold (VFX.md 46). The string's snap flashes at the bolt's point; a copy of the bolt on the rail
-- (its own mesh and paint) flies, spinning, shedding gold pixels, and stops dead where the shot stops: in a body it
-- goes in point first with a flash and splinters and its tail shivers, riding the body; in a wall or the floor it
-- sticks where it hit. Each shooter's bolts in one body are a stack whose fuse runs from its first bolt: they glow
-- hotter, spit sparks off their tails faster, a light on them beats faster and faster, and each beat draws the blow's
-- reach as a ring on the floor under them (the hitbox, wider for every bolt); over its last moments the stack draws
-- gold in round it. On the fuse every bolt pops where it sits and they blow as one, gold, sized to the stack (VFX.md
-- 51's glow layers, a ball of molten gold, a fountain and flakes), the bodies it kills thrown out of it trailing gold
-- (Utils/blasts). A body killed meanwhile drops its bolts, which blow where they fall. On the gun, the next bolt's
-- landing on the rail and its glint once home ride the Handle it is drawn on, on crossbowAction's beats.
-- Every client counts the bolts from the same shots the server deals (WeaponService's stuck bolts), so the blow is
-- drawn on the beat it is dealt. The look is on templates at ReplicatedStorage.Effects.HandCrossbowFx, a place
-- instance, not Rojo, made by Assets/effects/crossbow (its README.md); a template the place lacks is skipped, so the
-- bolts still fly, stick, glow and light their blow before the kit is pasted.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local blasts = require(script.Parent.blasts)
local burstLayers = require(script.Parent.burstLayers)
local crossbowAction = require(script.Parent.crossbowAction)
local heldRide = require(script.Parent.heldRide)
local heldFx = require(script.Parent.heldFx)
local kitLayers = require(script.Parent.kitLayers)
local CrossbowCore = require(ReplicatedStorage.GlobalShared.Core.CrossbowCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local TData = require(ReplicatedStorage.Types.TData)

local boltFx = {}

-- Told of every blow drawn (where, its radius, its bolts) for the view's shake and its sound (WeaponController sets
-- it): this module plays nothing, so its previews run with no bank.
boltFx.OnBlow = nil :: ((at: Vector3, radius: number, bolts: number) -> ())?
-- The moments a sound sits on (WeaponController hands them to crossbowSounds): a bolt stopping (in a body, or in the
-- arena: a wall, the floor, a bolt dropped out of a body landing), each fuse beat drawn with how far it has burned, a
-- stack starting to draw its breath (GATHER_SECONDS before its blow), and its blow coming due BlowLeads[bolts] seconds
-- before it (a sound that leads into the blow), once a stack.
boltFx.OnStick = nil :: ((at: Vector3, isBody: boolean) -> ())?
boltFx.OnTick = nil :: ((at: Vector3, burned: number) -> ())?
boltFx.OnGather = nil :: ((at: Vector3, bolts: number) -> ())?
boltFx.OnBlowDue = nil :: ((at: Vector3, bolts: number) -> ())?
boltFx.BlowLeads = {} :: { number }
-- What the floor is looked for in (the lobby's range casts at its hall); nil is Workspace.Arena (sightCast's).
boltFx.FloorParams = nil :: RaycastParams?

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "HandCrossbowFx"
local UP = Vector3.yAxis
local GOLD_LIGHT = Color3.fromRGB(255, 200, 60)
local STREAK_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 244, 200)),
	ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 214, 20)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 140, 24)),
})
local STREAK_FADE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
local STREAK_TAPER = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.15) })
-- A body thrown out of a blow chars to this instead of ash (Utils/blasts' TBurn).
local ASH = Color3.fromRGB(150, 104, 40)

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer (a NumberRange each, so no two match).
	RELEASE = {
		Core = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Pixels = NumberRange.new(6, 9),
		Puff = NumberRange.new(1, 2),
	},
	THUNK = {
		Core = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Pixels = NumberRange.new(5, 7),
		Shade = NumberRange.new(2, 3),
		Splinters = NumberRange.new(3, 5),
	},
	TICK = { Core = NumberRange.new(1, 1), Ring = NumberRange.new(1, 1) },
	-- Each bolt going off where it sits, at the blow.
	POP = {
		Core = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Sparks = NumberRange.new(6, 9),
		Shards = NumberRange.new(2, 3),
	},
	MARK = { Ring = NumberRange.new(1, 1), Wash = NumberRange.new(1, 1) },
	-- One bolt's blow; each bolt after it throws BLOW_GROWTH more of the layers that are many.
	BLOW = {
		Core = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Afterglow = NumberRange.new(1, 1),
		Slit = NumberRange.new(4, 5),
		DarkSlit = NumberRange.new(2, 3),
		Rays = NumberRange.new(8, 11),
		DarkRays = NumberRange.new(3, 5),
		Streaks = NumberRange.new(10, 14),
		Pops = NumberRange.new(4, 6),
		Glints = NumberRange.new(6, 9),
		Shell = NumberRange.new(9, 12),
		ShellShade = NumberRange.new(4, 5),
		Molten = NumberRange.new(8, 11),
		MoltenShade = NumberRange.new(3, 4),
		Pixels = NumberRange.new(7, 10),
		Sparks = NumberRange.new(8, 12),
		Fountain = NumberRange.new(8, 11),
		Flakes = NumberRange.new(10, 14),
		Shards = NumberRange.new(3, 4),
		GoldShards = NumberRange.new(3, 4),
		Smoke = NumberRange.new(3, 4),
	},
	GROUND = {
		Under = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
		Wash = NumberRange.new(1, 1),
		Scorch = NumberRange.new(1, 1),
		Glints = NumberRange.new(6, 9),
		Cinders = NumberRange.new(8, 12),
		Dust = NumberRange.new(4, 6),
	},
	ONE_EACH = table.freeze({
		Core = true,
		Bloom = true,
		Afterglow = true,
		Slit = true,
		DarkSlit = true,
		Under = true,
		Ring = true,
		Echo = true,
		Wash = true,
		Scorch = true,
	}),
	BLOW_GROWTH = 0.3,
	-- The floor's dust thrown flat round a blow on the floor: this many puffs, each along its own way (an emitter's
	-- spread is a cone, never a disc), the first turned at random.
	DUST_FLAT = table.freeze({ Dust = NumberRange.new(1, 1) }),
	DUST_THROWS = 7,
	-- A light's reach grows this share as it goes out: it spreads as it dies, never a blink (VFX.md 68).
	LIGHT_SPREAD = 0.45,
	-- A thrown body's gold glitter: a puff of the Thunk's pixels off it every GLITTER_EVERY for GLITTER_SECONDS.
	GLITTER = { Pixels = NumberRange.new(2, 3) },
	GLITTER_EVERY = 0.035,
	GLITTER_SECONDS = 0.9,
	-- The stack draws its breath over the fuse's last GATHER_SECONDS: the Gather's motes and streaks sucked into it,
	-- these many a second.
	GATHER_SECONDS = 0.45,
	GATHER_RATES = table.freeze({ Motes = 70, Streaks = 50 }),
	-- A flying bolt's streak (a Trail across it, facing the camera): this long a life, this wide and bright, fading out.
	STREAK_LIFE = 0.06,
	STREAK_WIDTH = 0.2,
	STREAK_BRIGHTNESS = 2,
	-- The radius the Blow, Ground and Mark are drawn for (make_crossbow_effects_rbxmx.py's DRAWN_RADIUS).
	DRAWN_RADIUS = 4,
	-- First person draws the snap a quarter of the size (VFX.md 46), and its own bolt starts this far out of the muzzle:
	-- one frame of its flight, so it is never a bolt filling the view at the eye.
	CLOSE_SCALE = 0.25,
	CLOSE_SKIP = 2.5,
	-- A flying bolt turns about its line this fast (radians a second): its vanes.
	SPIN = 14,
	-- The bolt that leaves is drawn this much bigger than the one on the rail: at the gun's size it was a sliver in a
	-- body ten studs off.
	BOLT_SCALE = 1.3,
	-- Its trail starts this far from the muzzle (it has its own flash).
	TRAIL_CLEAR = 1.2,
	-- It goes in this far, point first; its tail shivers about its point this far (radians), a swing this long, fading.
	SINK = 0.45,
	WOBBLE = 0.3,
	WOBBLE_TIME = 0.045,
	WOBBLE_FADE = 0.09,
	-- In a body it rides the body's ground frame; a body killed (or a dummy down) drops it, tumbling, to the floor.
	FALL_GRAVITY = 70,
	FALL_TUMBLE = 9,
	FALL_LOOK = 12,
	-- A body parked out of this client's view sits this far off: its bolts hold where they were.
	PARKED_X = 50000,
	-- The fuse's beats: this far apart at first and at the end, closing in by this power of how far it has burned.
	TICK_FIRST = 0.3,
	TICK_LAST = 0.055,
	TICK_CURVE = 0.8,
	-- The bolts' glow (their gold's EmissiveStrength) from lit to white-hot over the fuse, a beat kicking it this much.
	GLOW_FROM = 0.6,
	GLOW_TO = 5,
	GLOW_BEAT = 2.5,
	BEAT_FADE = 0.06,
	-- The stack's light: from this bright to that, a beat kicking it, out to this many studs. Brighter, it dyed the
	-- bodies round it orange.
	LIGHT_FROM = 0.06,
	LIGHT_TO = 0.23,
	LIGHT_BEAT = 0.12,
	LIGHT_RANGE = 12,
	-- The fuse's sparks off each bolt's tail, a second: from the first to the last at the blow.
	SPARKS_FROM = 6,
	SPARKS_TO = 45,
	PIXELS_FROM = 2,
	PIXELS_TO = 12,
	GLOWS_FROM = 6,
	GLOWS_TO = 24,
	-- The blow's light: this bright, this many radii out, fading over BLOW_LIGHT_SECONDS; the snap's, small and short.
	BLOW_LIGHT = 0.74,
	BLOW_LIGHT_REACH = 3.5,
	BLOW_LIGHT_SECONDS = 0.28,
	SNAP_LIGHT = 0.4,
	SNAP_LIGHT_RANGE = 12,
	SNAP_LIGHT_SECONDS = 0.06,
	-- The blow stands this high over the feet of what it is in (about a chest), and its Ground goes on a floor at most
	-- this far under it.
	BLOW_HEIGHT = 2.2,
	FLOOR_REACH = 6,
	-- A stuck bolt is drawn this far at most, its fuse's sparks and beats this far.
	DRAW_RANGE = 400,
	-- Bolts kept parked for reuse, at most.
	POOL = 24,
	-- The next bolt on the gun: chips and dust as it lands on the rail, its point's glint once it is home in the
	-- string, and how long the carrier stays on the Handle after (the last of them gone).
	LOAD_LAND = { Chips = NumberRange.new(5, 7), Dust = NumberRange.new(1, 1) },
	LOAD_HOME = { Glint = NumberRange.new(1, 1), Glow = NumberRange.new(1, 1), Rays = NumberRange.new(3, 5) },
	LOAD_LIFE = 0.3,
})
boltFx.Tune = Tune

-- A bolt: its part (a copy of the gun's own bolt, its trail and fuse on it) and its gold, where it flies from and
-- to, and once there what it rides: a body's entity (its frame `Local` in the body's ground frame), else the world
-- frame it was left at, falling while `Velocity` is set.
type TBolt = {
	Part: BasePart,
	Surface: SurfaceAppearance?,
	Trail: { [string]: ParticleEmitter },
	Streak: Trail?,
	Fuse: { [string]: ParticleEmitter },
	FuseAt: Attachment?,
	Offset: CFrame,
	From: Vector3,
	Unit: Vector3,
	Length: number,
	Speed: number,
	Born: number,
	IsTrailing: boolean,
	StuckAt: number,
	Entity: unknown?,
	-- It stopped in nothing (its range ran out in the air): gone once it gets there.
	IsSpent: boolean,
	Local: CFrame,
	World: CFrame,
	Velocity: Vector3?,
	Floor: number,
	Shooter: Model,
	Gun: TData.TGun,
	Wobble: Vector3,
}

-- A shooter's bolts in one body (or one bolt in a wall): the fuse runs from its first bolt.
type TStack = {
	Shooter: Model,
	Entity: unknown?,
	Gun: TData.TGun,
	Bolts: { TBolt },
	FirstAt: number,
	BlowAt: number,
	NextBeat: number,
	BeatAt: number,
	-- Whether its fuse's emitters are on (near enough to the camera), and for how many bolts, as last written.
	IsLit: boolean,
	LitBolts: number,
	Light: PointLight,
	-- Its Gather, once its fuse is in its last GATHER_SECONDS.
	Gather: BasePart?,
	-- Whether OnBlowDue has been told of it.
	IsDue: boolean,
}

type TFlash = { Light: PointLight, Part: BasePart, Age: number, Seconds: number, Brightness: number, Range: number }
-- A gun's next bolt drawn coming home: the Load's emitters on a carrier riding the Handle its muzzle is on (`Host`),
-- and which of its beats (landed on the rail, home in the string) have been drawn.
type TLoad = {
	Host: BasePart,
	Carrier: BasePart,
	Weld: Weld,
	Layers: TLayers,
	LandAt: number,
	HomeAt: number,
	HasLanded: boolean,
	IsHome: boolean,
	IsLoading: boolean,
}
type TGlitter = { Body: any, Age: number, NextAt: number }

-- The layers lying flat grow with the blow's radius; the rest are thrown further.
local kit = heldFx.Kit(kitLayers.New({ Under = true, Ring = true, Echo = true, Wash = true, Scorch = true }))
local flying: { TBolt } = {}
local stuck: { TBolt } = {}
local stacks: { TStack } = {}
local stacksOf: { [Model]: { [any]: TStack } } = {}
local flashes: { TFlash } = {}
-- Lights done flashing, kept for the next.
local spentFlashes: { TFlash } = {}
local glitters: { TGlitter } = {}
-- Each Handle's Load, kept while the Handle is, and the ones drawing now.
local loadsOf: { [BasePart]: TLoad } = {}
local loading: { TLoad } = {}
-- Gathers done drawing a breath, kept for the next.
local spentGathers: { BasePart } = {}
-- Bolt parts made ready to fly (a copy of the source's bolt with its trail and fuse), by the source part, and parked
-- ones kept for the next shot.
local readied: { [BasePart]: BasePart } = {}
local parked: { BasePart } = {}
local folder: Folder? = nil
local random = Random.new()
local lastStep = heldFx.Now()

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local kitFolder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = kitFolder
	return kitFolder
end

local function place(name: string, at: Vector3, up: Vector3?, size: number?): TLayers?
	local found = templates()
	if not found or not found:FindFirstChild(name) then return nil end
	return kitLayers.PlaceSized(kit, name, size or 1, at, up)
end

-- Throws `counts` of template `name` at `at`, the layers that are many `more` times as many.
local function burst(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3?,
	size: number?,
	more: number?
)
	local layers = place(name, at, up, size)
	if not layers then return end
	local scale = more or 1
	for layer, range in counts do
		local count = roll(range)
		if scale ~= 1 and not Tune.ONE_EACH[layer] then count = math.round(count * scale) end
		emit(layers, layer, count)
	end
end

local function parentFolder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "Bolts"
	made.Parent = Workspace
	folder = made
	return made
end

local function newLight(parent: Instance): PointLight
	local light = Instance.new("PointLight")
	light.Color = GOLD_LIGHT
	light.Brightness = 0
	light.Shadows = false
	light.Parent = parent
	return light
end

-- A light flashed at `at`, fading over `seconds`: one done flashing, else a new one.
local function flash(at: Vector3, brightness: number, range: number, seconds: number)
	local lit = table.remove(spentFlashes)
	if not lit then
		local part = Instance.new("Part")
		part.Name = "BoltLight"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.one * 0.2
		part.Parent = parentFolder()
		lit = { Light = newLight(part), Part = part, Age = 0, Seconds = 0, Brightness = 0, Range = 0 }
	end
	local found = lit :: TFlash
	found.Part.CFrame = CFrame.new(at)
	found.Light.Range = range
	found.Light.Brightness = brightness
	found.Age, found.Seconds, found.Brightness, found.Range = 0, seconds, brightness, range
	flashes[#flashes + 1] = found
end

-- The emitters of template `name` copied onto `part` at `at` (+Y along `up` in its space), off until lit.
local function rideOn(part: BasePart, name: string, at: CFrame): (Attachment?, { [string]: ParticleEmitter })
	local found = templates()
	local template = if found then found:FindFirstChild(name) else nil
	if not template or not template:IsA("Attachment") then return nil, {} end
	local attachment = template:Clone()
	attachment.CFrame = at
	attachment.Parent = part
	local emitters = {}
	for _, child in attachment:GetChildren() do
		if child:IsA("ParticleEmitter") then
			child.Enabled = false
			emitters[child.Name] = child
		end
	end
	return attachment, emitters
end

-- An unbroken line behind a flying bolt, off until it flies: at its speed the shed pixels alone are two studs apart.
-- A Trail needs its two attachments set, so it is made here rather than on a template.
local function addStreak(part: BasePart)
	local edge0 = Instance.new("Attachment")
	edge0.Position = Vector3.new(0, Tune.STREAK_WIDTH / 2, 0)
	edge0.Parent = part
	local edge1 = Instance.new("Attachment")
	edge1.Position = Vector3.new(0, -Tune.STREAK_WIDTH / 2, 0)
	edge1.Parent = part

	local streak = Instance.new("Trail")
	streak.Name = "Streak"
	streak.Attachment0 = edge0
	streak.Attachment1 = edge1
	streak.FaceCamera = true
	streak.Lifetime = Tune.STREAK_LIFE
	streak.Color = STREAK_COLOR
	streak.Transparency = STREAK_FADE
	streak.WidthScale = STREAK_TAPER
	streak.LightEmission = 1
	streak.LightInfluence = 0
	streak.Brightness = Tune.STREAK_BRIGHTNESS
	streak.Enabled = false
	streak.Parent = part
end

-- A bolt ready to fly off `source` (a tool's bolt on the rail): its own mesh and paint, nothing it collides with, its
-- tail (+X in its space: its point is at -X) carrying the fuse's emitters and its middle the trail's.
local function readyFrom(source: BasePart): BasePart
	local ready = readied[source]
	if ready then return ready end
	local part = source:Clone()
	for _, child in part:GetChildren() do
		-- Its paint stays (a SurfaceAppearance; the previews' SpecialMesh); its attachments do not.
		if not child:IsA("SurfaceAppearance") and not child:IsA("SpecialMesh") then child:Destroy() end
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.Transparency = 0
	part.Name = "Bolt"
	part.Size *= Tune.BOLT_SCALE
	local special = part:FindFirstChildOfClass("SpecialMesh")
	if special then
		special.Scale *= Tune.BOLT_SCALE
	end
	-- The trail's and fuse's +Y back along the bolt (its +X).
	local back = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.xAxis)
	rideOn(part, "Trail", back)
	rideOn(part, "Fuse", CFrame.new(part.Size.X * 0.42, 0, 0) * back)
	addStreak(part)
	readied[source] = part
	source.Destroying:Once(function()
		readied[source] = nil
	end)
	return part
end

-- A bolt part off `source`: a parked one of the same mesh, else a new copy.
local function takePart(source: BasePart): BasePart
	local ready = readyFrom(source)
	for index = #parked, 1, -1 do
		local part = parked[index]
		if part.Size ~= ready.Size then continue end
		parked[index] = parked[#parked]
		parked[#parked] = nil
		part.Transparency = 0
		return part
	end
	-- Added on the copy: the one it is copied from throws nothing.
	local made = ready:Clone()
	heldFx.AddAll(made)
	return made
end

local function release(bolt: TBolt)
	local part = bolt.Part
	for _, emitter in bolt.Trail do
		emitter.Enabled = false
	end
	for _, emitter in bolt.Fuse do
		emitter.Enabled = false
	end
	if bolt.Streak then bolt.Streak.Enabled = false end
	if bolt.Surface then bolt.Surface.EmissiveStrength = 0 end
	part.Transparency = 1
	part.CFrame = CFrame.new(0, -10000, 0)
	if #parked < Tune.POOL then
		parked[#parked + 1] = part
	else
		part:Destroy()
	end
end

local function emittersOf(part: BasePart, name: string): { [string]: ParticleEmitter }
	local attachment = part:FindFirstChild(name)
	local emitters = {}
	if not attachment then return emitters end
	for _, child in attachment:GetChildren() do
		if child:IsA("ParticleEmitter") then emitters[child.Name] = child end
	end
	return emitters
end

-- The Load riding `host` (grown to `size`), made the first time; nil when the place lacks the template.
local function loadOn(host: BasePart, size: number?): TLoad?
	local found = loadsOf[host]
	if found then return found end
	local kitFolder = templates()
	local template = if kitFolder then kitFolder:FindFirstChild("Load") else nil
	if not template then return nil end

	local carrier, weld = heldRide.Carrier("BoltLoad")
	local layers = kitLayers.CopyOf(kit, template, size)
	layers.Attachment.Parent = carrier
	local made: TLoad = {
		Host = host,
		Carrier = carrier,
		Weld = weld,
		Layers = layers,
		LandAt = 0,
		HomeAt = 0,
		HasLanded = false,
		IsHome = false,
		IsLoading = false,
	}
	loadsOf[host] = made
	host.Destroying:Once(function()
		loadsOf[host] = nil
		-- The kit keeps every copy's emitters for its time scale: these go with the Handle.
		for _, emitter in layers.Emitters do
			kit.AuthoredScales[emitter] = nil
		end
		carrier:Destroy()
	end)
	return made
end

-- Bolts in the air (the debug readout's).
function boltFx.Flying(): number
	return #flying
end

-- The snap at the bolt's point as the string lets go: the Release's flash, ring, pixels and puff along the shot, and
-- a short light. The next bolt's Load is drawn on the Handle `muzzle` is on (the tool's, or first person's copy).
function boltFx.Release(muzzle: Attachment, isClose: boolean)
	local frame = muzzle.WorldCFrame
	burst("Release", Tune.RELEASE, frame.Position, frame.LookVector, if isClose then Tune.CLOSE_SCALE else 1)
	flash(frame.Position, Tune.SNAP_LIGHT, Tune.SNAP_LIGHT_RANGE, Tune.SNAP_LIGHT_SECONDS)

	local host = muzzle.Parent
	if not (host and host:IsA("BasePart")) then return end
	local load = loadOn(host, if isClose then Tune.CLOSE_SCALE else nil)
	if not load then return end
	local now, cycle = heldFx.Now(), crossbowAction.Tune
	-- The carrier sits on its host's own frame, so the muzzle's place in the Handle is the Load's.
	load.Layers.Attachment.CFrame = muzzle.CFrame
	load.LandAt = now + cycle.SEAT_AT
	load.HomeAt = now + cycle.SEAT_AT + cycle.SLIDE_TIME
	load.HasLanded, load.IsHome = false, false
	heldRide.Carry(load.Weld, host)
	if load.IsLoading then return end
	load.IsLoading = true
	loading[#loading + 1] = load
end

-- One bolt of `gun` from `shooter`'s `tool`, out of the muzzle at `from` to where the shot stops, `to`: in the body
-- `entity` (an EnemyWorld entity), on `wall`, or nowhere (its range ran out). False when the tool has no bolt to draw.
function boltFx.Shot(
	shooter: Model,
	gun: TData.TGun,
	tool: Tool,
	from: Vector3,
	to: Vector3,
	wall: RaycastResult?,
	entity: unknown?,
	isClose: boolean
): boolean
	local source, sourceRest = crossbowAction.Quarrel(tool)
	local handle = tool:FindFirstChild("Handle")
	local muzzle = if handle then handle:FindFirstChild("Muzzle") else nil
	if not source or not muzzle or not muzzle:IsA("Attachment") then return false end

	local whole = to - from
	if isClose and whole.Magnitude > Tune.CLOSE_SKIP + 0.5 then
		from += whole.Unit * Tune.CLOSE_SKIP
	end
	local offset = to - from
	local length = offset.Magnitude
	if length < 0.05 then return true end

	local part = takePart(source)
	part.Parent = parentFolder()
	local unit = offset / length
	-- The bolt's place off its point, as it lies on the rail: the Muzzle is its point, unturned in the Handle's space.
	local rest = CFrame.new(-muzzle.Position) * sourceRest
	local bolt: TBolt = {
		Part = part,
		Surface = part:FindFirstChildOfClass("SurfaceAppearance"),
		Trail = emittersOf(part, "Trail"),
		Streak = part:FindFirstChild("Streak") :: Trail?,
		Fuse = emittersOf(part, "Fuse"),
		FuseAt = part:FindFirstChild("Fuse") :: Attachment?,
		Offset = CFrame.new(rest.Position * Tune.BOLT_SCALE) * rest.Rotation,
		From = from,
		Unit = unit,
		Length = length,
		Speed = gun.ProjectileSpeed or 170,
		Born = heldFx.Now(),
		IsTrailing = false,
		StuckAt = 0,
		Entity = entity,
		IsSpent = entity == nil and wall == nil,
		Local = CFrame.identity,
		World = CFrame.identity,
		Velocity = nil,
		Floor = -math.huge,
		Shooter = shooter,
		Gun = gun,
		Wobble = Vector3.xAxis,
	}
	flying[#flying + 1] = bolt
	return true
end

-- The ground frame of the body `entity` now, or nil when it is gone or down; and whether it is parked off this
-- client's view (its bolts then hold where they are).
local function hostFrame(entity: any): (CFrame?, boolean)
	if not EnemyWorld:contains(entity) or not EnemyWorld:has(entity, Tags.Enemy) then return nil, false end
	local frame = EnemyWorld:get(entity, Components.CFrame)
	if not frame then return nil, false end
	if math.abs(frame.Position.X) > Tune.PARKED_X then return nil, true end
	return frame, false
end

-- The bolt's frame with its point at `head` along `unit`, turned `spin` about its line.
local function frameAt(bolt: TBolt, head: Vector3, spin: number): CFrame
	return CFrame.lookAt(head, head + bolt.Unit) * CFrame.Angles(0, 0, spin) * bolt.Offset
end

-- The bolt joins its shooter's stack in what it went into, or is a stack of its own in a wall.
local function joinStack(bolt: TBolt, now: number)
	local stick = bolt.Gun.Stick
	if not stick then return end
	local key = bolt.Entity
	local byEntity = stacksOf[bolt.Shooter]
	if key and byEntity and byEntity[key] then
		table.insert(byEntity[key].Bolts, bolt)
		return
	end
	local stack: TStack = {
		Shooter = bolt.Shooter,
		Entity = key,
		Gun = bolt.Gun,
		Bolts = { bolt },
		FirstAt = now,
		BlowAt = CrossbowCore.BlowAt(stick, now),
		NextBeat = now + Tune.TICK_FIRST * 0.5,
		BeatAt = -math.huge,
		IsLit = false,
		LitBolts = 0,
		Light = newLight(bolt.Part),
		IsDue = false,
	}
	stack.Light.Range = Tune.LIGHT_RANGE
	stacks[#stacks + 1] = stack
	if key then
		if not byEntity then
			byEntity = {}
			stacksOf[bolt.Shooter] = byEntity
		end
		byEntity[key] = stack
	end
end

-- Where the floor is under `at` (its height), or the lowest a falling bolt goes.
local function floorUnder(at: Vector3): number
	local hit = sightCast(at + UP, -UP * Tune.FALL_LOOK, boltFx.FloorParams)
	return if hit then hit.Position.Y + 0.15 else at.Y - Tune.FALL_LOOK
end

-- The bolt gets there: point first into what it hit, a thunk, then it rides it (or holds in the arena).
local function land(bolt: TBolt, now: number)
	if bolt.IsSpent then
		release(bolt)
		return false
	end

	local head = bolt.From + bolt.Unit * (bolt.Length + Tune.SINK)
	local frame = frameAt(bolt, head, 0)
	bolt.StuckAt = now
	bolt.World = frame
	for _, emitter in bolt.Trail do
		emitter.Enabled = false
	end
	if bolt.Streak then bolt.Streak.Enabled = false end
	local side = bolt.Unit:Cross(UP)
	bolt.Wobble = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis

	local entity = bolt.Entity
	local host, isParked = nil, false
	if entity then
		host, isParked = hostFrame(entity)
	end
	if host then
		bolt.Local = host:ToObjectSpace(frame)
	elseif entity and not isParked then
		-- Gone before it got there: it drops where it hit.
		bolt.Entity = nil
		bolt.Velocity = bolt.Unit * 6
		bolt.Floor = floorUnder(frame.Position)
	end
	local at = bolt.From + bolt.Unit * bolt.Length
	burst("Thunk", Tune.THUNK, at, -bolt.Unit)
	local onStick = boltFx.OnStick
	if onStick then onStick(at, bolt.Entity ~= nil) end
	joinStack(bolt, now)
	return true
end

-- One stuck bolt's frame this frame: riding its body (shivering about its point a moment), held, or falling.
local function stepStuck(bolt: TBolt, now: number, dt: number)
	local entity = bolt.Entity
	if entity then
		local host, isParked = hostFrame(entity)
		if host then
			local frame = host * bolt.Local
			local age = now - bolt.StuckAt
			if age < Tune.WOBBLE_FADE * 4 then
				local angle = Tune.WOBBLE
					* math.exp(-age / Tune.WOBBLE_FADE)
					* math.sin(2 * math.pi * age / Tune.WOBBLE_TIME)
				local point = frame * bolt.Offset:Inverse().Position
				frame = CFrame.new(point) * CFrame.fromAxisAngle(bolt.Wobble, angle) * CFrame.new(-point) * frame
			end
			bolt.World = frame
		elseif not isParked then
			-- Its body is gone (killed, or a dummy down): it drops out of it.
			bolt.Entity = nil
			bolt.Velocity = Vector3.new(random:NextNumber(-3, 3), random:NextNumber(2, 6), random:NextNumber(-3, 3))
			bolt.Floor = floorUnder(bolt.World.Position)
		end
	end
	local velocity = bolt.Velocity
	if velocity then
		velocity -= UP * Tune.FALL_GRAVITY * dt
		local at = bolt.World.Position + velocity * dt
		local turn = CFrame.fromAxisAngle(bolt.Wobble, Tune.FALL_TUMBLE * dt)
		if at.Y <= bolt.Floor then
			-- Down: it lies on the floor.
			at = Vector3.new(at.X, bolt.Floor, at.Z)
			bolt.Velocity = nil
			bolt.World = CFrame.new(at) * (bolt.World - bolt.World.Position)
			local onStick = boltFx.OnStick
			if onStick then onStick(at, false) end
		else
			bolt.Velocity = velocity
			bolt.World = CFrame.new(at) * turn * (bolt.World - bolt.World.Position)
		end
	end
	bolt.Part.CFrame = bolt.World
end

-- Where a stack blows: over its body's feet while it stands, else where its first bolt is.
local function stackPoint(stack: TStack): Vector3
	local entity = stack.Entity
	local host = if entity then (hostFrame(entity)) else nil
	if host then return host.Position + UP * Tune.BLOW_HEIGHT end
	return stack.Bolts[1].World.Position
end

-- What a body a blow throws does: it chars gold, and trails gold glitter as it flies.
local BURN: blasts.TBurn = {
	AshColor = ASH,
	OnThrown = function(body: any)
		glitters[#glitters + 1] = { Body = body, Age = 0, NextAt = 0 }
	end,
}

-- A Gather drawing in at its rates times `rateScale`: one done drawing a breath, else a copy of the kit's template;
-- nil when the place lacks the template.
local function takeGather(rateScale: number): BasePart?
	local part = table.remove(spentGathers)
	if not part then
		local found = templates()
		local template = if found then found:FindFirstChild("Gather") else nil
		if not template or not template:IsA("BasePart") then return nil end
		part = template:Clone()
		heldFx.AddAll(part)
		part.Anchored = true
		part.Parent = parentFolder()
	end

	for _, child in (part :: BasePart):GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		child.Rate = (Tune.GATHER_RATES[child.Name] or 0) * rateScale
		child.Enabled = true
	end
	return part
end

-- The stack's breath held: its Gather's motes put out (the blow's flash is over them) and the part kept.
local function endGather(stack: TStack)
	local part = stack.Gather
	if not part then return end
	stack.Gather = nil
	for _, child in part:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		child.Enabled = false
		child:Clear()
	end
	part.CFrame = CFrame.new(0, -10000, 0)
	spentGathers[#spentGathers + 1] = part
end

-- The stack's blow coming due: told once, its lead before the blow (or on it, when the frame came later).
local function blowDue(stack: TStack, at: Vector3)
	if stack.IsDue then return end
	stack.IsDue = true
	local onDue = boltFx.OnBlowDue
	if onDue then onDue(at, #stack.Bolts) end
end

-- The floor's dust thrown flat round a blow: DUST_THROWS puffs, each along the floor its own way.
local function dustFlat(floor: Vector3, normal: Vector3, size: number)
	local frame = kitLayers.Aimed(floor + normal * 0.4, normal)
	local turn = random:NextNumber(0, math.pi * 2)
	local throws = Tune.DUST_THROWS
	for index = 1, throws do
		local angle = turn + index / throws * math.pi * 2
		local way = frame:VectorToWorldSpace(Vector3.new(math.cos(angle), 0, math.sin(angle)))
		burst("DustFlat", Tune.DUST_FLAT, frame.Position, way, size)
	end
end

local function blowStack(stack: TStack)
	local stick = stack.Gun.Stick :: TData.TGunStick
	local count = #stack.Bolts
	local radius = CrossbowCore.Radius(stick, count)
	local size = radius / Tune.DRAWN_RADIUS
	local at = stackPoint(stack)
	blowDue(stack, at)
	local more = 1 + Tune.BLOW_GROWTH * (math.min(count, stick.MaxBolts) - 1)
	blasts.Add(at, radius, BURN)
	burst("Blow", Tune.BLOW, at, UP, size, more)
	flash(at, Tune.BLOW_LIGHT, radius * Tune.BLOW_LIGHT_REACH, Tune.BLOW_LIGHT_SECONDS)
	local floor = sightCast(at + UP * 0.5, -UP * (Tune.FLOOR_REACH + 0.5), boltFx.FloorParams)
	if floor and floor.Normal.Y > 0.6 then
		burst("Ground", Tune.GROUND, floor.Position, floor.Normal, size, more)
		dustFlat(floor.Position, floor.Normal, size)
	end
	endGather(stack)

	for _, bolt in stack.Bolts do
		-- Every bolt goes off where it sits, so the blow shows how many were in it.
		burst("Pop", Tune.POP, bolt.World.Position, bolt.World.XVector)
		local index = table.find(stuck, bolt)
		if index then
			stuck[index] = stuck[#stuck]
			stuck[#stuck] = nil
		end
		release(bolt)
	end
	stack.Light:Destroy()
	local onBlow = boltFx.OnBlow
	if onBlow then onBlow(at, radius, count) end
end

-- A stack's fuse burning: its bolts glowing and spitting faster, its light beating faster, a ring on the floor at its
-- reach on each beat; true while it has not blown.
local function stepStack(stack: TStack, now: number, rateScale: number): boolean
	if now >= stack.BlowAt then
		blowStack(stack)
		return false
	end

	local stick = stack.Gun.Stick :: TData.TGunStick
	local burned = math.clamp((now - stack.FirstAt) / stick.Fuse, 0, 1)
	local lead = stack.Bolts[#stack.Bolts]
	local tail = if lead.FuseAt then lead.FuseAt.WorldPosition else lead.World.Position
	local isNear = (Workspace.CurrentCamera.CFrame.Position - tail).Magnitude <= Tune.DRAW_RANGE
	if now >= stack.NextBeat then
		stack.BeatAt = now
		local gap = Tune.TICK_FIRST + (Tune.TICK_LAST - Tune.TICK_FIRST) * burned ^ Tune.TICK_CURVE
		stack.NextBeat = now + gap
		if isNear then
			burst("Tick", Tune.TICK, tail, UP)
			local onTick = boltFx.OnTick
			if onTick then onTick(tail, burned) end
			local center = stackPoint(stack)
			local floor = sightCast(center + UP * 0.5, -UP * (Tune.FLOOR_REACH + 0.5), boltFx.FloorParams)
			if floor then
				local radius = CrossbowCore.Radius(stick, #stack.Bolts)
				burst("Mark", Tune.MARK, floor.Position, floor.Normal, radius / Tune.DRAWN_RADIUS)
			end
		end
	end

	local beat = math.exp(-(now - stack.BeatAt) / Tune.BEAT_FADE)
	local glow = Tune.GLOW_FROM + (Tune.GLOW_TO - Tune.GLOW_FROM) * burned + Tune.GLOW_BEAT * beat
	local sparks = (Tune.SPARKS_FROM + (Tune.SPARKS_TO - Tune.SPARKS_FROM) * burned) * rateScale
	local pixels = (Tune.PIXELS_FROM + (Tune.PIXELS_TO - Tune.PIXELS_FROM) * burned) * rateScale
	local glows = Tune.GLOWS_FROM + (Tune.GLOWS_TO - Tune.GLOWS_FROM) * burned
	-- A bolt joining a lit stack comes with its emitters off: they are turned on whenever the count changes too.
	local isLitChange = isNear ~= stack.IsLit or #stack.Bolts ~= stack.LitBolts
	stack.IsLit, stack.LitBolts = isNear, #stack.Bolts
	for _, bolt in stack.Bolts do
		if bolt.Surface then bolt.Surface.EmissiveStrength = glow end
		local fuse = bolt.Fuse
		local spit, bits, heat = fuse.Sparks, fuse.Pixels, fuse.Glow
		if spit then spit.Rate = sparks end
		if bits then bits.Rate = pixels end
		if heat then heat.Rate = glows end
		if not isLitChange then continue end
		for _, emitter in fuse do
			emitter.Enabled = isNear
		end
	end
	stack.Light.Brightness = Tune.LIGHT_FROM + (Tune.LIGHT_TO - Tune.LIGHT_FROM) * burned + Tune.LIGHT_BEAT * beat

	if not stack.IsDue then
		local leads = boltFx.BlowLeads
		local dueBefore = leads[math.min(#stack.Bolts, #leads)] or 0
		if stack.BlowAt - now <= dueBefore then blowDue(stack, stackPoint(stack)) end
	end

	if stack.BlowAt - now > Tune.GATHER_SECONDS then return true end
	local gather = stack.Gather
	if not gather and isNear then
		gather = takeGather(rateScale)
		stack.Gather = gather
		local onGather = boltFx.OnGather
		if onGather then onGather(stackPoint(stack), #stack.Bolts) end
	end
	if gather then gather.CFrame = CFrame.new(stackPoint(stack)) end
	return true
end

local function stepFlight(bolt: TBolt, now: number): boolean
	local travelled = (now - bolt.Born) * bolt.Speed
	if travelled >= bolt.Length then
		if land(bolt, now) then stuck[#stuck + 1] = bolt end
		return false
	end
	local head = bolt.From + bolt.Unit * travelled
	bolt.Part.CFrame = frameAt(bolt, head, (now - bolt.Born) * Tune.SPIN)
	if not bolt.IsTrailing and travelled >= Tune.TRAIL_CLEAR then
		bolt.IsTrailing = true
		for _, emitter in bolt.Trail do
			emitter.Enabled = true
		end
		local streak = bolt.Streak
		if streak then
			-- Its last flight's points would draw a line from where it was parked.
			streak:Clear()
			streak.Enabled = true
		end
	end
	return true
end

local function stepGlitter(glitter: TGlitter, dt: number): boolean
	glitter.Age += dt
	if glitter.Age >= Tune.GLITTER_SECONDS then return false end
	if glitter.Age < glitter.NextAt then return true end
	glitter.NextAt = glitter.Age + Tune.GLITTER_EVERY
	local center = glitter.Body.center
	if typeof(center) == "Vector3" then burst("Thunk", Tune.GLITTER, center, UP) end
	return true
end

-- Every layer of `counts` thrown from `layers`.
local function throw(layers: TLayers, counts: { [string]: NumberRange })
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- Whether `load` is still drawing: a Handle put away (or gone) stops it.
local function stepLoad(load: TLoad, now: number): boolean
	if not load.Host:IsDescendantOf(Workspace) then return false end
	if not load.HasLanded and now >= load.LandAt then
		load.HasLanded = true
		throw(load.Layers, Tune.LOAD_LAND)
	end
	if load.HasLanded and not load.IsHome and now >= load.HomeAt then
		load.IsHome = true
		throw(load.Layers, Tune.LOAD_HOME)
	end
	return now < load.HomeAt + Tune.LOAD_LIFE
end

-- A Load done drawing: its carrier off its Handle until the next shot (gone already with a destroyed Handle).
local function endLoad(load: TLoad)
	load.IsLoading = false
	if load.Carrier.Parent then load.Carrier.Parent = nil end
end

-- Each frame, after everything shot that frame.
function boltFx.Step()
	local now = heldFx.Now()
	local dt = math.min(now - lastStep, 0.1)
	lastStep = now
	for index = #flying, 1, -1 do
		if stepFlight(flying[index], now) then continue end
		flying[index] = flying[#flying]
		flying[#flying] = nil
	end
	for _, bolt in stuck do
		stepStuck(bolt, now, dt)
	end
	local rateScale = GraphicsQualityController.Scale()
	for index = #stacks, 1, -1 do
		local stack = stacks[index]
		if stepStack(stack, now, rateScale) then continue end
		stacks[index] = stacks[#stacks]
		stacks[#stacks] = nil
		local byEntity = stacksOf[stack.Shooter]
		if byEntity and stack.Entity then
			byEntity[stack.Entity] = nil
			if next(byEntity) == nil then stacksOf[stack.Shooter] = nil end
		end
	end
	for index = #flashes, 1, -1 do
		local lit = flashes[index]
		lit.Age += dt
		if lit.Age < lit.Seconds then
			local left = 1 - lit.Age / lit.Seconds
			lit.Light.Brightness = lit.Brightness * left * left
			lit.Light.Range = lit.Range * (1 + Tune.LIGHT_SPREAD * (1 - left))
			continue
		end
		lit.Light.Brightness = 0
		spentFlashes[#spentFlashes + 1] = lit
		flashes[index] = flashes[#flashes]
		flashes[#flashes] = nil
	end
	for index = #glitters, 1, -1 do
		if stepGlitter(glitters[index], dt) then continue end
		glitters[index] = glitters[#glitters]
		glitters[#glitters] = nil
	end
	for index = #loading, 1, -1 do
		local load = loading[index]
		if stepLoad(load, now) then continue end
		endLoad(load)
		loading[index] = loading[#loading]
		loading[#loading] = nil
	end
	kitLayers.EndFrame(kit)
end

-- A new run: every bolt out goes, drawing nothing.
function boltFx.Clear()
	for _, bolt in flying do
		release(bolt)
	end
	for _, bolt in stuck do
		release(bolt)
	end
	for _, stack in stacks do
		endGather(stack)
		stack.Light:Destroy()
	end
	table.clear(flying)
	table.clear(stuck)
	for _, load in loading do
		endLoad(load)
	end
	table.clear(stacks)
	table.clear(stacksOf)
	table.clear(loading)
end

return boltFx
