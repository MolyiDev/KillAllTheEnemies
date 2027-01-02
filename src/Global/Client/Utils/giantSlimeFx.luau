-- The Giant Slime as it is seen (kit GiantSlimeFx, Assets/effects/giantslime): the slime itself (its model posed by
-- giantSlimeMotion from what its caster's body does), its fall with the shadow growing under it, its landing, the splats
-- it leaves as it hops and the drops off its heel, its gulps, what fizzes and is digested inside it, its swelling and
-- its burst. Its slimelings are slimelings.luau's. Whoever drives it (AbilityController's GiantSlime) tells it where it
-- is each frame (Place) and when things happen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local brokenFloor = require(script.Parent.brokenFloor)
local builtAhead = require(script.Parent.builtAhead)
local burstLayers = require(script.Parent.burstLayers)
local floorMap = require(script.Parent.floorMap)
local fxBudget = require(script.Parent.fxBudget)
local fxLater = require(script.Parent.fxLater)
local giantSlimeMotion = require(script.Parent.giantSlimeMotion)
local kitLayers = require(script.Parent.kitLayers)
local slimeModels = require(script.Parent.slimeModels)
local slimePoses = require(script.Parent.slimePoses)
local springStep = require(script.Parent.springStep)
local thrownPieces = require(script.Parent.thrownPieces)
local GiantSlimeCore = require(ReplicatedStorage.GlobalShared.Core.GiantSlimeCore)

local giantSlimeFx = {}

local SlimeTune = GiantSlimeCore.Tune
local KIT = "GiantSlimeFx"
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local random = Random.new()

local Tune = table.freeze({
	FALL = { Streaks = NumberRange.new(2, 3), Drops = NumberRange.new(2, 3) },
	LAND = {
		Core = NumberRange.new(1, 1),
		Glow = NumberRange.new(1, 1),
		Bars = NumberRange.new(12, 16),
		Pixels = NumberRange.new(18, 24),
		Shade = NumberRange.new(8, 11),
		Puffs = NumberRange.new(8, 11),
	},
	-- At each of HOP_SPOTS round its hem; a landing's crown at each of CROWN_SPOTS.
	HOP = { Drops = NumberRange.new(1, 3), Pixels = NumberRange.new(0, 2), Puffs = NumberRange.new(1, 1) },
	HOP_SPOTS = 6,
	CROWN = { Drops = NumberRange.new(3, 4) },
	CROWN_SPOTS = 9,
	-- The puddles, no two alike; a wave of jelly runs out over the floor with those of its own weight.
	SPLATS = table.freeze({
		{ Splat1 = NumberRange.new(1, 1) },
		{ Splat2 = NumberRange.new(1, 1) },
		{ Splat3 = NumberRange.new(1, 1) },
		{ Splat4 = NumberRange.new(1, 1) },
	} :: { { [string]: NumberRange } }),
	LIP = { Lip = NumberRange.new(1, 1) },
	WAKE = { Drops = NumberRange.new(1, 2), Pixels = NumberRange.new(1, 2) },
	BUMP = {
		Core = NumberRange.new(1, 1),
		Glow = NumberRange.new(1, 1),
		Bars = NumberRange.new(8, 11),
		Drops = NumberRange.new(10, 14),
		Pixels = NumberRange.new(9, 12),
	},
	SLURP = { Drops = NumberRange.new(5, 8), Bubbles = NumberRange.new(3, 5), Bars = NumberRange.new(3, 5) },
	DIGEST = { Bubbles = NumberRange.new(5, 7), Pixels = NumberRange.new(4, 6), Flash = NumberRange.new(1, 1) },
	FIZZ = { Bubbles = NumberRange.new(1, 1) },
	GATHER = { Pixels = NumberRange.new(2, 3), Streaks = NumberRange.new(1, 2) },
	BURST = {
		Core = NumberRange.new(1, 1),
		Glow = NumberRange.new(1, 1),
		Long = NumberRange.new(9, 12),
		Bars = NumberRange.new(20, 26),
		Body = NumberRange.new(9, 12),
		Puffs = NumberRange.new(10, 13),
	},
	-- Its skin, from each of SHELL_SPOTS over the whole of it.
	SHELL = {
		Drops = NumberRange.new(3, 4),
		Pixels = NumberRange.new(2, 3),
		Shade = NumberRange.new(1, 2),
		Bubbles = NumberRange.new(1, 1),
	},
	SHELL_SPOTS = 16,
	DUST = { Dust = NumberRange.new(2, 3) },
	-- The size its bursts are drawn at: a reach of 9 is 1.
	OWN_REACH = 9,
	-- Its size springs onto what the server says, past it and back; it is written in steps, at most so often (each write
	-- is its meshes built again).
	SIZE_OMEGA = 10,
	SIZE_DAMP = 0.34,
	SIZE_STEP = 0.015,
	SIZE_SECONDS = 1 / 32,
	-- What it has grown by is held back until the gulp that did it is seen (at most this long), then kicks it past its size:
	-- this many of its reaches a second.
	GROW_WAIT = 0.5,
	GULP_KICK = 0.95,
	GULP_KICK_MOST = 1.5,
	-- It looks back over its shoulder at whoever watches: this far off them, so an eye and a cheek come round its side;
	-- after a stop, a turn of so much in a second or a clump of so many, or at any gulp once it has not for GLANCE_LATE; for
	-- so long, no sooner again than GLANCE_GAP.
	GLANCE_OFF = math.rad(58),
	GLANCE_SECONDS = 0.95,
	GLANCE_AFTER = 0.22,
	GLANCE_GAP = 1.2,
	GLANCE_LATE = 1.4,
	GLANCE_FIRST = 1.1,
	GLANCE_STILL = 5,
	GLANCE_STOP = 0.4,
	GLANCE_TURN = math.rad(48),
	GLANCE_CLUMP = 4,
	TURN_FADE = 1.6,
	KEEL_RATE = 9,
	-- Behind whoever rides in it, so they are read first: a soft light this big.
	HALO = "rbxassetid://131076345923453",
	HALO_SIZE = 9,
	HALO_COLOR = Color3.fromRGB(255, 240, 205),
	HALO_CLEAR = 0.45,
	HALO_BEHIND = -2.5,
	-- An R6 root stands this far over its floor.
	STAND = 3,
	-- Falling, it leaves a streak this often; its shadow is this share of its reach as it starts, and all of it as it lands.
	FALL_EVERY = 0.03,
	SHADE_FROM = 0.35,
	SHADE_CLEAR = 0.35,
	-- Its tip is held this far under a roof lower than this many of its own heights, down by at most so much (the model's
	-- studs), and comes up again this fast.
	DUCK_CLEAR = 0.8,
	DUCK_FROM = 1.5,
	DUCK_MOST = 6,
	DUCK_BACK = 5,
	-- Under a roof it squeezes out of the rock from this small.
	ROOF_FROM = 0.3,
	-- A landing: the floor broken this share of its reach out, dust along it this many ways, lumps thrown.
	CRATER = 1.18,
	CRATER_HOLD = 1.1,
	DUST_WAYS = 9,
	LAND_LUMPS = 9,
	-- A drop off its heel this often on the floor, going at least so fast; a bubble in it this often.
	WAKE_EVERY = 0.055,
	WAKE_SPEED = 7,
	FIZZ_EVERY = 0.12,
	-- What it draws in as it swells: this often, from this many reaches out.
	GATHER_EVERY = 0.035,
	GATHER_FROM = 2.1,
	-- Swelling, it is this much bigger by the time it bursts.
	SWELL_GROW = 0.24,
	-- The burst: lumps of it thrown, splats of it left on the floor as they fall, over this long.
	BURST_LUMPS = 26,
	BURST_LEFT = 13,
	LEFT_FROM = 0.3,
	LEFT_TO = 0.75,
	-- One light in it, on High alone, and the flash of its burst.
	LIGHT = 0.34,
	LIGHT_RANGE = 2.4,
	FLASH = 0.8,
	FLASH_SECONDS = 0.28,
	-- Near white, so its rider keeps their own colours; warmer than this turns its mint crown green.
	LIGHT_COLOR = Color3.fromRGB(232, 236, 255),
	SHADE_COLOR = Color3.fromRGB(38, 28, 92),
	FLOOR_COLOR = Color3.fromRGB(150, 146, 136),
	FLOOR_LOOK_UP = 3,
	FLOOR_SEARCH = 60,
	-- Past this from the camera nothing is thrown on the floor under it.
	NEAR = 170,
	SLABS = 70,
	LUMPS = 60,
	-- Parked here between casts.
	PARK = CFrame.new(0, -420, 0),
})

-- What a slime did this frame that its driver may voice.
export type TCue = "Hop" | "Launch"

type TSlime = {
	Model: Model?,
	Bones: { [string]: Bone },
	-- The tip of its curl, and how far it ducks for a roof.
	Tip: Bone?,
	Duck: number,
	-- The size its model was built at, times which it is written, and when it last was.
	Built: number,
	Scale: number,
	ScaledAt: number,
	-- Its reach as drawn, sprung toward Want.
	Reach: number,
	ReachSpeed: number,
	Want: number,
	Full: number,
	-- Grown to, not shown yet, and until when that waits for its gulp.
	Due: number?,
	DueBy: number,
	-- Which way what floats in it faces: its way, whatever its face does.
	Keel: number,
	-- Looking back: from when, until when, to which side; when it may again; how far it has turned of late.
	GlanceFrom: number,
	GlanceUntil: number,
	GlanceSide: number,
	GlanceNext: number,
	GlanceBy: number,
	Turned: number,
	-- When it last moved on; math.huge once it has looked back from where it stopped.
	MovedAt: number,
	Halo: Beam,
	HaloTop: Attachment,
	HaloFoot: Attachment,
	Motion: giantSlimeMotion.TMotion,
	-- The frame its model stands at, its floor and how high it is over it.
	Frame: CFrame,
	Base: Vector3,
	Hop: number,
	Last: Vector3,
	-- Falling: how far through it, how high it starts, whether out of a roof.
	Fall: { Age: number, Seconds: number, From: number, Roof: number, IsRoofed: boolean }?,
	Shade: BasePart?,
	Light: PointLight?,
	Holder: Attachment,
	FallAt: number,
	WakeAt: number,
	FizzAt: number,
	GatherAt: number,
}

-- What a slime does this frame, as its driver sees it.
export type TPlace = {
	Base: Vector3,
	Hop: number,
	Way: Vector3?,
	IsHungry: boolean,
	Pressed: { number }?,
	-- From its floor to the roof, math.huge under none.
	Roof: number,
}

local slimes: { [number]: TSlime } = {}
local spare: { TSlime } = {}
local kit = kitLayers.New({
	Ring = true,
	Echo = true,
	Glow = true,
	Lip = true,
	Splat1 = true,
	Splat2 = true,
	Splat3 = true,
	Splat4 = true,
})
local slabs = brokenFloor.NewPool("GiantSlimeSlabs", Tune.SLABS)
local lumps = thrownPieces.NewPool("GiantSlimeLumps", Tune.LUMPS)
local floorParams: RaycastParams? = nil
local rubble: { BasePart } = {}
local pieces: { BasePart } = {}
local calls: fxLater.TCalls = {}
local clock = 0
local flash: { Light: PointLight, Holder: Attachment, At: number }? = nil
local partsFolder: Folder? = nil

-- (casterId, cue, at) Its feet's own moments, for its driver to voice and shake.
giantSlimeFx.OnCue = nil :: ((casterId: number, cue: TCue, at: Vector3, size: number) -> ())?

-- Builds one more of what else a cast takes, true once there is no more (slimelings).
giantSlimeFx.WarmMore = nil :: (() -> boolean)?

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

local function partsOf(name: string, into: { BasePart }): { BasePart }
	if #into > 0 and into[1].Parent then return into end
	table.clear(into)
	local folder = templates()
	local found = if folder then folder:FindFirstChild(name) else nil
	if not found then return into end
	for _, child in found:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
	table.sort(into, function(a, b)
		return a.Name < b.Name
	end)
	return into
end

builtAhead.Add(KIT, slabs, lumps, function()
	return partsOf("Rubble", rubble), partsOf("Lumps", pieces)
end, function(): boolean
	giantSlimeFx.Warm()
	local more = giantSlimeFx.WarmMore
	return more == nil or more()
end)

-- What the slabs, the lumps and Floor stand on; nil is Workspace.Arena. The lobby's range names its own hall.
function giantSlimeFx.SetFloorParams(params: RaycastParams?)
	floorParams = params
	slabs.Params = params
	lumps.FloorParams = params
end

-- The floor under `at` and its colour, or nil over none.
function giantSlimeFx.Floor(at: Vector3): (Vector3?, Color3)
	local floor, _, part =
		floorMap.Under(at + UP * Tune.FLOOR_LOOK_UP, Tune.FLOOR_LOOK_UP + Tune.FLOOR_SEARCH, floorParams)
	return floor, if part then part.Color else Tune.FLOOR_COLOR
end

function giantSlimeFx.Folder(): Folder
	local found = partsFolder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "GiantSlimeFx"
	made.Parent = Workspace
	partsFolder = made
	return made
end

-- Throws template `name` at `at` (+Y along `up`), as many of each layer as `counts` says, grown to `size`; `color` for
-- what is the floor's (its dust).
function giantSlimeFx.Burst(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3?,
	size: number?,
	color: Color3?
)
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	for layer, range in counts do
		local emitter = layers.Emitters[layer]
		if not emitter then continue end
		if color and (layer == "Puffs" or layer == "Dust") then emitter.Color = ColorSequence.new(color) end
		fxBudget.Emit(emitter, burstLayers.Roll(range))
	end
end
local throw = giantSlimeFx.Burst

-- Which puddle was laid last: the next is another.
local lastSplat = 0

-- A puddle of template `name` on the floor at `at`, grown to `size`.
function giantSlimeFx.Splat(name: "Wet" | "Left" | "Patter", at: Vector3, size: number)
	local splats = Tune.SPLATS
	lastSplat = (lastSplat + random:NextInteger(1, #splats - 1) - 1) % #splats + 1
	throw(name, splats[lastSplat], at, UP, size)
	if name == "Wet" then throw(name, Tune.LIP, at + UP * 0.06, UP, size) end
end

local splat = giantSlimeFx.Splat

local function isNear(at: Vector3): boolean
	return (at - Workspace.CurrentCamera.CFrame.Position).Magnitude < Tune.NEAR
end

-- The flat way from `at` to this client's camera.
local function toCamera(at: Vector3): Vector3?
	local way = (Workspace.CurrentCamera.CFrame.Position - at) * FLAT
	return if way.Magnitude > 1 then way.Unit else nil
end

-- `count` lumps of jelly out of `at`, over the floor at `floorY`.
local function throwLumps(at: Vector3, floorY: number, count: number, out: NumberRange, lift: NumberRange)
	local found = partsOf("Lumps", pieces)
	if #found == 0 then return end
	local distance = (at - Workspace.CurrentCamera.CFrame.Position).Magnitude
	local wanted = math.round(count * fxBudget.Share())
	for _ = 1, thrownPieces.Allowed(lumps, wanted, distance) do
		local turn = random:NextNumber(0, 2 * math.pi)
		local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
		thrownPieces.Throw(
			lumps,
			found[random:NextInteger(1, #found)],
			nil,
			at + way * random:NextNumber(0, 3) + UP * random:NextNumber(0, 3),
			way * random:NextNumber(out.Min, out.Max) + UP * random:NextNumber(lift.Min, lift.Max),
			floorY
		)
	end
end

-- A slime's own things: its model on its bones, or nothing drawn while the place lacks it.
local function build(): TSlime
	local model = slimeModels.Clone("GiantSlime")
	if model then
		model:PivotTo(Tune.PARK)
		model.Parent = giantSlimeFx.Folder()
	end
	local holder = Instance.new("Attachment")
	holder.Name = "GiantSlimeLight"
	holder.Parent = Workspace.Terrain
	local light = Instance.new("PointLight")
	light.Color = Tune.LIGHT_COLOR
	light.Brightness = Tune.LIGHT
	light.Shadows = false
	light.Enabled = false
	light.Parent = holder
	local top, foot = Instance.new("Attachment"), Instance.new("Attachment")
	local halo = Instance.new("Beam")
	halo.Name, top.Name, foot.Name = "GiantSlimeHalo", "GiantSlimeHaloTop", "GiantSlimeHaloFoot"
	halo.Texture = Tune.HALO
	halo.TextureMode = Enum.TextureMode.Stretch
	halo.TextureSpeed = 0
	halo.FaceCamera = true
	halo.Segments = 1
	halo.Width0, halo.Width1 = Tune.HALO_SIZE, Tune.HALO_SIZE
	halo.Color = ColorSequence.new(Tune.HALO_COLOR)
	halo.Transparency = NumberSequence.new(Tune.HALO_CLEAR)
	halo.LightEmission = 1
	halo.LightInfluence = 0
	halo.ZOffset = Tune.HALO_BEHIND
	halo.Enabled = false
	halo.Attachment0, halo.Attachment1 = top, foot
	top.Parent, foot.Parent, halo.Parent = Workspace.Terrain, Workspace.Terrain, top
	local built = if model then model:GetScale() else 1
	local bones = if model then slimeModels.Bones(model) else {}
	return {
		Model = model,
		Bones = bones,
		Tip = bones.Peak2,
		Duck = 0,
		Built = built,
		Scale = 1,
		ScaledAt = -math.huge,
		Reach = SlimeTune.MODEL_REACH,
		ReachSpeed = 0,
		Want = SlimeTune.MODEL_REACH,
		Full = 0,
		Due = nil,
		DueBy = 0,
		Keel = 0,
		GlanceFrom = 0,
		GlanceUntil = 0,
		GlanceSide = 1,
		GlanceNext = 0,
		GlanceBy = 0,
		Turned = 0,
		MovedAt = math.huge,
		Halo = halo,
		HaloTop = top,
		HaloFoot = foot,
		Motion = giantSlimeMotion.New(Vector3.zero, Vector3.zAxis, "Riding", 1),
		Frame = Tune.PARK,
		Base = Vector3.zero,
		Hop = 0,
		Last = Vector3.zero,
		Fall = nil,
		Shade = nil,
		Light = light,
		Holder = holder,
		FallAt = 0,
		WakeAt = 0,
		FizzAt = 0,
		GatherAt = 0,
	}
end

local function shadeOf(slime: TSlime): BasePart?
	local shade = slime.Shade
	if shade and shade.Parent then return shade end
	local folder = templates()
	local template = if folder then folder:FindFirstChild("Shade") else nil
	if not template or not template:IsA("BasePart") then return nil end
	local made = template:Clone()
	made.Anchored = true
	made.Parent = giantSlimeFx.Folder()
	slime.Shade = made
	return made
end

local function unshade(slime: TSlime)
	local shade = slime.Shade
	if not shade then return end
	slime.Shade = nil
	shade:Destroy()
end

-- Back in the park, for the next cast.
local function park(casterId: number)
	local slime = slimes[casterId]
	if not slime then return end
	slimes[casterId] = nil
	unshade(slime)
	if slime.Light then slime.Light.Enabled = false end
	slime.Halo.Enabled = false
	if slime.Model then slime.Model:PivotTo(Tune.PARK) end
	spare[#spare + 1] = slime
end

local function discard(slime: TSlime)
	slime.Holder:Destroy()
	slime.HaloTop:Destroy()
	slime.HaloFoot:Destroy()
end

-- One slime ready ahead of its first cast (its model cloned then is a long frame).
function giantSlimeFx.Warm()
	if #spare > 0 or next(slimes) ~= nil then return end
	local made = build()
	if made.Model then
		spare[1] = made
	else
		discard(made)
	end
end

-- Template `name` thrown out of each of `spots` round a slime's hem at `at`, `reach` out and `lift` up for each stud out.
local function throwRound(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	reach: number,
	spots: number,
	lift: number,
	size: number,
	color: Color3?
)
	local turned = random:NextNumber(0, 1)
	for index = 1, spots do
		local turn = (index + turned) / spots * 2 * math.pi
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		throw(name, counts, at + out * reach + UP * 0.6, (out + UP * lift).Unit, size, color)
	end
end

-- It looks back at whoever watches in `after` seconds, if it may.
local function glance(slime: TSlime, after: number)
	if clock < slime.GlanceNext or slime.Motion.Mood ~= "Riding" then return end
	slime.GlanceFrom = clock + after
	slime.GlanceUntil = slime.GlanceFrom + Tune.GLANCE_SECONDS
	slime.GlanceNext = slime.GlanceUntil + Tune.GLANCE_GAP
	slime.GlanceBy = slime.GlanceUntil + Tune.GLANCE_LATE
	slime.GlanceSide = 0
end

-- The way its face is turned while it looks back, nil while it looks where it goes.
local function glanceWay(slime: TSlime, way: Vector3): Vector3?
	if clock < slime.GlanceFrom or clock >= slime.GlanceUntil then return nil end
	local lens = toCamera(slime.Base)
	if not lens then return nil end
	local off = math.atan2(way.Z * lens.X - way.X * lens.Z, way:Dot(lens))
	if math.abs(off) <= Tune.GLANCE_OFF then return nil end
	-- Over one shoulder from start to end, the nearer one.
	if slime.GlanceSide == 0 then slime.GlanceSide = if off >= 0 then 1 else -1 end
	local yaw = math.atan2(lens.X, lens.Z) - slime.GlanceSide * Tune.GLANCE_OFF
	return Vector3.new(math.sin(yaw), 0, math.cos(yaw))
end

local function sizeTo(slime: TSlime, scale: number, isForced: boolean?)
	local model = slime.Model
	if not model then
		slime.Scale = scale
		return
	end
	if scale == slime.Scale then return end
	if not isForced then
		if math.abs(scale / slime.Scale - 1) < Tune.SIZE_STEP or clock - slime.ScaledAt < Tune.SIZE_SECONDS then
			return
		end
	end
	slime.Scale = scale
	slime.ScaledAt = clock
	model:ScaleTo(slime.Built * scale)
end

local function begin(casterId: number, at: Vector3, way: Vector3, reach: number, mood: giantSlimeMotion.TMood): TSlime
	park(casterId)
	local slime = table.remove(spare)
	-- One made before the place had the model is made again.
	if slime and not slime.Model then
		discard(slime)
		slime = nil
	end
	local made = slime or build()
	made.Reach, made.ReachSpeed, made.Want, made.Full = reach, 0, reach, 0
	made.Motion = giantSlimeMotion.New(at, way, mood, casterId + math.floor(clock * 60))
	made.Base, made.Last, made.Hop = at, at, 0
	made.Fall = nil
	made.Duck = 0
	made.Due, made.Keel = nil, math.atan2(way.X, way.Z)
	made.GlanceFrom, made.GlanceUntil, made.Turned, made.MovedAt = 0, 0, 0, math.huge
	made.GlanceNext, made.GlanceBy = clock + Tune.GLANCE_FIRST, clock + Tune.GLANCE_LATE
	made.FallAt, made.WakeAt, made.FizzAt, made.GatherAt = clock, clock, clock, clock
	made.ScaledAt = -math.huge
	sizeTo(made, reach / SlimeTune.MODEL_REACH, true)
	slimes[casterId] = made
	return made
end

-- A slime falls onto `at` (on the floor) in `seconds`, facing `way`; `roof` studs over that floor is rock (math.huge
-- none), and it squeezes out of it instead of coming from the sky.
function giantSlimeFx.Drop(casterId: number, at: Vector3, way: Vector3, seconds: number, reach: number, roof: number)
	local slime = begin(casterId, at, toCamera(at) or way, reach, "Falling")
	local isRoofed = roof < SlimeTune.FALL_FROM
	slime.Fall = {
		Age = 0,
		Seconds = seconds,
		From = if isRoofed then math.max(roof - reach * 0.6, 1) else SlimeTune.FALL_FROM,
		Roof = if isRoofed then roof else math.huge,
		IsRoofed = isRoofed,
	}
end

-- Who came in while one is out: it is there, riding.
function giantSlimeFx.Join(casterId: number, at: Vector3, way: Vector3, reach: number)
	begin(casterId, at, way, reach, "Riding")
end

function giantSlimeFx.Has(casterId: number): boolean
	return slimes[casterId] ~= nil
end

-- It is down on `at`, its blow reaching `blow`.
function giantSlimeFx.Land(casterId: number, at: Vector3, blow: number)
	local slime = slimes[casterId]
	if not slime then return end
	local reach = slime.Want
	slime.Fall = nil
	unshade(slime)
	slime.Base, slime.Hop = at, 0
	slime.Motion.Mood = "Riding"
	slime.Motion.IsDown = true
	giantSlimeMotion.Land(slime.Motion, 58)

	local size = blow / 16
	local _, color = giantSlimeFx.Floor(at)
	throw("Land", Tune.LAND, at + UP * 0.6, UP, size, color)
	throwRound("Crown", Tune.CROWN, at, reach * 0.9, Tune.CROWN_SPOTS, 1.7, size)
	splat("Wet", at + UP * 0.12, reach / Tune.OWN_REACH * 1.5)
	if not isNear(at) then return end
	for index = 1, Tune.DUST_WAYS do
		local turn = (index + random:NextNumber(-0.25, 0.25)) / Tune.DUST_WAYS * 2 * math.pi
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		throw("Dust", Tune.DUST, at + out * reach * 0.9 + UP * 0.8, out, size, color)
	end
	brokenFloor.Crater(
		slabs,
		partsOf("Rubble", rubble),
		at,
		color,
		reach * Tune.CRATER,
		Tune.CRATER_HOLD,
		{ Size = 0.62 }
	)
	throwLumps(at + UP * 2, at.Y, Tune.LAND_LUMPS, NumberRange.new(14, 30), NumberRange.new(26, 44))
end

-- Its size on the server's word, and how much it has swallowed.
function giantSlimeFx.Size(casterId: number, reach: number, swallowed: number)
	local slime = slimes[casterId]
	if not slime then return end
	slime.Full = GiantSlimeCore.Full(swallowed)
	if reach <= slime.Want then
		slime.Want, slime.Due = reach, nil
		return
	end
	if not slime.Due then slime.DueBy = clock + Tune.GROW_WAIT end
	slime.Due = reach
end

function giantSlimeFx.ReachOf(casterId: number): number?
	local slime = slimes[casterId]
	return if slime then slime.Reach else nil
end

-- Its middle on its floor, and the frame it stands in (looking where its face does), as last drawn.
function giantSlimeFx.FrameOf(casterId: number): CFrame?
	local slime = slimes[casterId]
	return if slime then slime.Frame else nil
end

-- Its mouth as it is drawn, looking out of it, or nil.
function giantSlimeFx.Mouth(casterId: number): CFrame?
	local slime = slimes[casterId]
	if not slime then return nil end
	local bone = slime.Bones.Jaw
	local up, ahead = GiantSlimeCore.Mouth(slime.Reach)
	if not bone then return slime.Frame * CFrame.new(0, up, -ahead) end
	local at = bone.TransformedWorldCFrame.Position
	return slime.Frame.Rotation + (at + slime.Frame.LookVector * 0.6 + UP * slime.Scale * 0.9)
end

-- It throws something out of its mouth now (a Slime Ball, thrown from it while it lasts): the mouth opens and it kicks back.
function giantSlimeFx.Spit(casterId: number)
	local slime = slimes[casterId]
	if not slime then return end
	-- It throws the way it goes.
	slime.GlanceUntil = 0
	giantSlimeMotion.Spit(slime.Motion)
end

-- Where the swallowed in room `slot` (1 to 4) floats, a frame for its middle, off its Pivot's floor and as it leans.
function giantSlimeFx.Inside(casterId: number, slot: number): CFrame?
	local slime = slimes[casterId]
	if not slime then return nil end
	local motion = slime.Motion
	local room = slimePoses.Room
	local pose = if motion.Stretch >= 0 then room.Fall else room.Land
	local rest = room.Rest[slot]
	local toward = pose[slot]
	local at = rest:Lerp(toward, math.clamp(math.abs(motion.Stretch), 0, 1))
	-- With the crown it leans under.
	local lean = (motion.Crown - motion.At) * math.clamp(at.Position.Y / 11, 0, 0.8)
	local keel = CFrame.lookAlong(slime.Frame.Position, Vector3.new(math.sin(slime.Keel), 0, math.cos(slime.Keel)))
	return (keel * (at.Rotation + at.Position * slime.Scale)) + lean
end

-- `count` bodies went in, one of them at `at` (on its skin), from `way` (flat, out of it).
function giantSlimeFx.Gulp(casterId: number, at: Vector3, way: Vector3, count: number)
	local slime = slimes[casterId]
	if not slime then return end
	giantSlimeMotion.Gulp(slime.Motion, way, count)
	if slime.Due then
		slime.Want, slime.Due = slime.Due, nil
	end
	slime.ReachSpeed =
		math.max(slime.ReachSpeed, slime.Reach * math.min(Tune.GULP_KICK * count ^ 0.4, Tune.GULP_KICK_MOST))
	if count >= Tune.GLANCE_CLUMP or clock >= slime.GlanceBy then glance(slime, Tune.GLANCE_AFTER) end
	throw("Slurp", Tune.SLURP, at, (way * FLAT + UP * 0.35).Unit, math.min(0.9 + count * 0.08, 1.5))
end

-- One of what is in it is digested, at `at`.
function giantSlimeFx.Digest(at: Vector3)
	throw("Digest", Tune.DIGEST, at)
end

-- It runs into something at `at` and is thrown back along `away`.
function giantSlimeFx.Bump(casterId: number, at: Vector3, away: Vector3)
	local slime = slimes[casterId]
	if not slime then return end
	giantSlimeMotion.Bump(slime.Motion, away, 46)
	local size = slime.Reach / Tune.OWN_REACH
	throw("Bump", Tune.BUMP, at + UP * slime.Reach * 0.4, (away * FLAT + UP * 0.4).Unit, size)
end

function giantSlimeFx.Swell(casterId: number, seconds: number)
	local slime = slimes[casterId]
	if slime then giantSlimeMotion.Swell(slime.Motion, seconds) end
end

local function flashAt(at: Vector3, range: number)
	local made = flash
	if not made then
		local holder = Instance.new("Attachment")
		holder.Name = "GiantSlimeFlash"
		holder.Parent = Workspace.Terrain
		local light = Instance.new("PointLight")
		light.Color = Tune.LIGHT_COLOR
		light.Shadows = false
		light.Parent = holder
		made = { Light = light, Holder = holder, At = clock }
		flash = made
	end
	local lit = made :: any
	lit.Holder.WorldPosition = at
	lit.Light.Range = math.min(range, 60)
	lit.Light.Enabled = true
	lit.At = clock
end

-- It bursts over `at` (its floor), the blow reaching `radius`.
function giantSlimeFx.Pop(casterId: number, at: Vector3, radius: number)
	local slime = slimes[casterId]
	local reach = if slime then slime.Reach else Tune.OWN_REACH
	park(casterId)
	local middle = at + UP * reach * 0.6
	local _, color = giantSlimeFx.Floor(at)
	throw("Burst", Tune.BURST, middle, UP, radius / 22, color)
	-- Spread evenly over its dome: each a golden turn from the last, and higher.
	for index = 1, Tune.SHELL_SPOTS do
		local turn = index * 2.39996
		local high = 0.1 + 0.85 * (index - 0.5) / Tune.SHELL_SPOTS
		local wide = math.sqrt(1 - high * high)
		local out = Vector3.new(math.cos(turn) * wide, high, math.sin(turn) * wide)
		throw("Shell", Tune.SHELL, at + out * Vector3.new(1, 1.25, 1) * reach * 0.8, out, radius / 24)
	end
	splat("Wet", at + UP * 0.12, reach / Tune.OWN_REACH * 1.4)
	if not isNear(at) then return end
	flashAt(middle, radius * 1.8)
	throwLumps(middle, at.Y, Tune.BURST_LUMPS, NumberRange.new(18, 52), NumberRange.new(24, 62))
	for index = 1, Tune.DUST_WAYS do
		local turn = (index + random:NextNumber(-0.25, 0.25)) / Tune.DUST_WAYS * 2 * math.pi
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		throw("Dust", Tune.DUST, at + out * reach * 0.7 + UP * 0.8, out, radius / 18, color)
	end
	-- What was thrown up comes down round it as splats.
	for _ = 1, math.round(Tune.BURST_LEFT * fxBudget.Share()) do
		local turn = random:NextNumber(0, 2 * math.pi)
		local far = radius * math.sqrt(random:NextNumber(0.06, 1))
		local spot = at + Vector3.new(math.cos(turn), 0, math.sin(turn)) * far
		local due = clock + random:NextNumber(Tune.LEFT_FROM, Tune.LEFT_TO)
		fxLater.Add(calls, due, function()
			local floor = giantSlimeFx.Floor(spot)
			if not floor then return end
			splat("Left", floor + UP * (0.1 + 0.02 * random:NextNumber()), random:NextNumber(0.6, 1.3))
		end)
	end
end

-- Gone with no burst: it lets go and runs out over the floor.
function giantSlimeFx.Leave(casterId: number)
	local slime = slimes[casterId]
	if not slime then return end
	if not slime.Fall then
		local size = slime.Reach / Tune.OWN_REACH
		throwRound("Hop", Tune.HOP, slime.Base, slime.Reach * 0.7, Tune.HOP_SPOTS, 0.9, size)
		throw("Bump", Tune.BUMP, slime.Base + UP * slime.Reach * 0.5, UP, size)
		splat("Wet", slime.Base + UP * 0.12, size * 1.3)
	end
	park(casterId)
end

local function pose(slime: TSlime)
	local bones, scale = slime.Bones, slime.Scale
	local moves, turns = slime.Motion.Moves, slime.Motion.Turns
	for name, bone in bones do
		local move, turn = moves[name], turns[name]
		if not move and not turn then continue end
		local angle = if turn then turn.Magnitude else 0
		local at = if move then move * scale else Vector3.zero
		bone.Transform = if angle > 1e-4 then CFrame.fromAxisAngle(turn / angle, angle) + at else CFrame.new(at)
	end
end

-- How far its tip ducks, from where the roof found it last frame: down at once, up again slowly.
local function duckOf(slime: TSlime, place: TPlace, tall: number, dt: number): number
	local tip = slime.Tip
	local roof = place.Roof
	if not tip or roof > tall * Tune.DUCK_FROM then
		slime.Duck = math.max(slime.Duck - Tune.DUCK_BACK * dt, 0)
		return slime.Duck
	end
	local over = (tip.TransformedWorldCFrame.Position.Y - place.Base.Y - roof + Tune.DUCK_CLEAR) / slime.Scale
	slime.Duck = math.clamp(slime.Duck + math.max(over, -Tune.DUCK_BACK * dt), 0, Tune.DUCK_MOST)
	return slime.Duck
end

local function draw(slime: TSlime, place: TPlace, dt: number): boolean
	local scale = slime.Scale
	local motion = slime.Motion
	local wasUp = slime.Hop > 0.05
	local tall = SlimeTune.MODEL_HEIGHT * scale
	local way = place.Way
	local look = way
	if motion.Mood == "Swelling" then
		-- Full, it turns to whoever watches with its face at bursting.
		look = toCamera(place.Base)
	elseif way then
		look = glanceWay(slime, way) or way
	end
	if way then
		local off = (math.atan2(way.X, way.Z) - slime.Keel + math.pi) % (2 * math.pi) - math.pi
		local turn = off * (1 - math.exp(-Tune.KEEL_RATE * dt))
		slime.Keel += turn
		slime.Turned = slime.Turned * math.exp(-Tune.TURN_FADE * dt) + math.abs(turn)
	end
	giantSlimeMotion.Step(motion, {
		At = place.Base,
		Hop = place.Hop,
		Way = look,
		Scale = scale,
		Full = slime.Full,
		IsHungry = place.IsHungry,
		IsGlancing = look ~= way,
		Pressed = place.Pressed,
		Room = (place.Roof - place.Hop) / tall,
		Duck = duckOf(slime, place, tall, dt),
	}, dt)
	slime.Base, slime.Hop = place.Base, place.Hop
	local face = Vector3.new(math.sin(motion.Yaw), 0, math.cos(motion.Yaw))
	slime.Frame = CFrame.lookAlong(place.Base + UP * place.Hop, face)
	if slime.Model then
		slime.Model:PivotTo(slime.Frame)
		pose(slime)
	end

	-- Its rider stands out of the jelly's blue: a light on them and a soft one behind.
	local rider = place.Base + UP * (place.Hop + GiantSlimeCore.Float(slime.Reach) + Tune.STAND)
	local halo, top, foot = slime.Halo, slime.HaloTop, slime.HaloFoot
	local isRidden = not slime.Fall
	if halo.Enabled ~= isRidden then halo.Enabled = isRidden end
	if isRidden then
		top.WorldPosition = rider + UP * Tune.HALO_SIZE * 0.5
		foot.WorldPosition = rider - UP * Tune.HALO_SIZE * 0.5
	end

	local light = slime.Light
	if light then
		local isLit = GraphicsQualityController.Tier() >= 3
		if light.Enabled ~= isLit then light.Enabled = isLit end
		if isLit then
			local lens = toCamera(rider)
			slime.Holder.WorldPosition = rider + UP * 2 + (if lens then lens * 4 else Vector3.zero)
			light.Range = math.clamp(math.round(slime.Reach * Tune.LIGHT_RANGE), 12, 60)
		end
	end
	return wasUp
end

local function stepFall(slime: TSlime, dt: number)
	local fall = slime.Fall
	if not fall then return end
	fall.Age += dt
	local share = math.clamp(fall.Age / fall.Seconds, 0, 1)
	-- Out of the sky it falls faster and faster; out of a roof it hangs on, then lets go.
	local down = if fall.IsRoofed then share ^ 3.2 else share ^ 1.6
	local high = fall.From * (1 - down)
	if fall.IsRoofed then
		local grown = Tune.ROOF_FROM + (1 - Tune.ROOF_FROM) * math.min(share / 0.6, 1)
		sizeTo(slime, slime.Want * grown / SlimeTune.MODEL_REACH)
	end
	local way = toCamera(slime.Base)
	draw(slime, { Base = slime.Base, Hop = high, Way = way, IsHungry = false, Pressed = nil, Roof = fall.Roof }, dt)

	local shade = shadeOf(slime)
	if shade then
		local across = slime.Want * 2 * (Tune.SHADE_FROM + (1 - Tune.SHADE_FROM) * share)
		shade.Size = Vector3.new(across, 0.05, across)
		shade.CFrame = CFrame.new(slime.Base + UP * 0.08)
		local texture = shade:FindFirstChildWhichIsA("Decal")
		if texture then texture.Transparency = 1 - (1 - Tune.SHADE_CLEAR) * share end
	end
	if clock < slime.FallAt or fall.IsRoofed then return end
	slime.FallAt = clock + Tune.FALL_EVERY
	local turn = random:NextNumber(0, 2 * math.pi)
	local out = Vector3.new(math.cos(turn), 0, math.sin(turn)) * slime.Reach * random:NextNumber(0.4, 0.95)
	throw("Fall", Tune.FALL, slime.Frame.Position + out + UP * slime.Reach * random:NextNumber(0.4, 1.4), UP)
end

-- One frame of a slime that is down, where its driver says.
function giantSlimeFx.Place(casterId: number, place: TPlace, dt: number)
	local slime = slimes[casterId]
	if not slime or slime.Fall or dt <= 0 then return end
	if slime.Due and clock >= slime.DueBy then
		slime.Want, slime.Due = slime.Due, nil
	end
	slime.Reach, slime.ReachSpeed =
		springStep(slime.Reach, slime.ReachSpeed, slime.Want, Tune.SIZE_OMEGA, Tune.SIZE_DAMP, dt)
	local tight = giantSlimeMotion.Swelled(slime.Motion)
	sizeTo(slime, math.max(slime.Reach, 1) * (1 + Tune.SWELL_GROW * tight * tight) / SlimeTune.MODEL_REACH)
	local before = slime.Last
	local wasUp = draw(slime, place, dt)
	slime.Last = place.Base

	local size = slime.Reach / Tune.OWN_REACH
	local moved = (place.Base - before) * FLAT
	local speed = moved.Magnitude / dt
	if slime.Turned > Tune.GLANCE_TURN then
		glance(slime, Tune.GLANCE_AFTER)
		slime.Turned = 0
	end
	if speed > Tune.GLANCE_STILL then
		slime.MovedAt = clock
	elseif clock - slime.MovedAt > Tune.GLANCE_STOP then
		-- Once a stop.
		glance(slime, 0)
		slime.MovedAt = math.huge
	end
	local isUp = place.Hop > 0.05
	local onCue = giantSlimeFx.OnCue
	if wasUp and not isUp then
		local _, color = giantSlimeFx.Floor(place.Base)
		throwRound("Hop", Tune.HOP, place.Base, slime.Reach * 0.95, Tune.HOP_SPOTS, 0.9, size, color)
		splat("Wet", place.Base + UP * 0.1, size)
		if onCue then onCue(casterId, "Hop", place.Base, size) end
	elseif isUp and not wasUp and onCue then
		onCue(casterId, "Launch", place.Base, size)
	end

	if speed > Tune.WAKE_SPEED and clock >= slime.WakeAt then
		slime.WakeAt = clock + Tune.WAKE_EVERY
		local back = -moved.Unit
		local side = Vector3.new(-back.Z, 0, back.X) * random:NextNumber(-0.8, 0.8)
		local at = place.Base + (back + side).Unit * slime.Reach * 0.95 + UP * (place.Hop + 0.8)
		throw("Wake", Tune.WAKE, at, (back + UP * 0.8).Unit, size)
	end
	if clock >= slime.FizzAt then
		slime.FizzAt = clock + Tune.FIZZ_EVERY
		local turn, out = random:NextNumber(0, 2 * math.pi), slime.Reach * random:NextNumber(0, 0.55)
		local at = slime.Frame.Position + Vector3.new(math.cos(turn) * out, slime.Reach * 0.25, math.sin(turn) * out)
		throw("Fizz", Tune.FIZZ, at, UP)
	end

	local swelled = giantSlimeMotion.Swelled(slime.Motion)
	if swelled <= 0 or clock < slime.GatherAt then return end
	slime.GatherAt = clock + Tune.GATHER_EVERY
	local turn, tip = random:NextNumber(0, 2 * math.pi), random:NextNumber(0.05, 0.9)
	local out = Vector3.new(math.cos(turn), tip, math.sin(turn)).Unit
	local middle = slime.Frame.Position + UP * slime.Reach * 0.6
	throw("Gather", Tune.GATHER, middle + out * slime.Reach * Tune.GATHER_FROM, -out, size)
end

-- What nobody drives: the falls, the pieces, the light's flash. Once a frame, after every Place.
function giantSlimeFx.Step(dt: number, timeScale: number)
	clock += dt
	kitLayers.SetTimeScale(kit, timeScale)
	for _, slime in slimes do
		if slime.Fall and dt > 0 then stepFall(slime, dt) end
	end
	fxLater.Step(calls, clock)
	local lit = flash
	if lit and lit.Light.Enabled then
		local share = 1 - (clock - lit.At) / Tune.FLASH_SECONDS
		if share <= 0 then
			lit.Light.Enabled = false
		else
			lit.Light.Brightness = Tune.FLASH * share
		end
	end
	brokenFloor.Step(slabs, timeScale)
	thrownPieces.Step(lumps, timeScale)
	kitLayers.EndFrame(kit)
end

return giantSlimeFx
