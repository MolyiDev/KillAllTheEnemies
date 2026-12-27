-- The Flare Gun's shots as they are seen (a flying shot with no blast that sets what it hits burning, its fire
-- travelling: TDebuffMark Catch and Spread), in the house look (VFX.md 30: glowing pixels, square rings) in signal red.
-- The muzzle belches a red-white flash and a roll of pink smoke out of its bell; a copy of the gun's own shell flies
-- out spinning slowly, its star white-hot, sputtering sparks and laying a thick trail of smoke, lighting the floor
-- under it; it punches into a body star first and rides it, burning: sparks, flames and smoke pour out of the wound
-- and a light flickers on it until the fire's time is out, when it fizzles and goes. A body killed meanwhile drops it
-- to the floor, where it burns on. Every burning body (any Burn: DebuffsController hands them here) carries flames
-- and embers, the nearest of them a light; a fire caught or passed on from body to body is a ball of flame leaping
-- between them in an arc, bursting up on the body it lands on. On the gun, as flareAction breaks it open, the spent
-- case is thrown out of the open chamber over the shoulder with a puff of smoke, and the next shell's seating glints.
-- The look is on templates at ReplicatedStorage.Effects.FlareGunFx, a place instance, not Rojo, made by
-- Assets/effects/flare (its README.md); a template the place lacks is skipped, so the flares still fly, stick, burn
-- their lights and leap before the kit is pasted. It plays no sound: its moments go to the hooks below.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local burstLayers = require(script.Parent.burstLayers)
local flareAction = require(script.Parent.flareAction)
local fxLater = require(script.Parent.fxLater)
local heldFx = require(script.Parent.heldFx)
local kitLayers = require(script.Parent.kitLayers)
local DebuffsCore = require(ReplicatedStorage.GlobalShared.Core.DebuffsCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local TData = require(ReplicatedStorage.Types.TData)

local flareFx = {}

-- What the floor is looked for in (the lobby's range casts at its hall); nil is Workspace.Arena (sightCast's).
flareFx.FloorParams = nil :: RaycastParams?

-- Its sounds (Client/Utils/flareSounds, set by WeaponController): this module plays nothing, so its previews run with no
-- bank. A flare is handed as its part, which its flight and its burn ride; OnRelease comes before the part is reused.
flareFx.OnLaunch = nil :: ((part: BasePart) -> ())?
flareFx.OnLand = nil :: ((part: BasePart, at: Vector3) -> ())?
-- Each frame while its fire dies down: its level, from 1 to 0 (`lit`).
flareFx.OnLit = nil :: ((part: BasePart, lit: number) -> ())?
flareFx.OnOut = nil :: ((at: Vector3) -> ())?
flareFx.OnRelease = nil :: ((part: BasePart) -> ())?
flareFx.OnRest = nil :: ((at: Vector3) -> ())?
flareFx.OnCaseLand = nil :: ((at: Vector3) -> ())?
flareFx.OnLeap = nil :: ((to: Vector3, seconds: number, isCatch: boolean) -> ())?
flareFx.OnIgnite = nil :: ((at: Vector3, isCatch: boolean) -> ())?
-- Each frame: the burning body nearest the camera's chest, nil when none burns in reach.
flareFx.OnStep = nil :: ((now: number, nearest: Vector3?) -> ())?

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "FlareGunFx"
local UP = Vector3.yAxis
local FLARE_LIGHT = Color3.fromRGB(255, 86, 60)
local FIRE_LIGHT = Color3.fromRGB(255, 140, 50)
local STREAK_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 230)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 96, 70)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 22, 34)),
})
local STREAK_FADE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
local STREAK_TAPER = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) })
local LEAP_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 170)),
	ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 140, 40)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 40, 18)),
})

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer (a NumberRange each, so no two match).
	MUZZLE = {
		Core = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Slit = NumberRange.new(4, 5),
		DarkSlit = NumberRange.new(2, 3),
		Ring = NumberRange.new(1, 1),
		Sparks = NumberRange.new(10, 14),
		Shade = NumberRange.new(4, 6),
		Smoke = NumberRange.new(4, 5),
		SmokeDark = NumberRange.new(2, 3),
	},
	THUNK = {
		Core = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Sparks = NumberRange.new(12, 16),
		Shade = NumberRange.new(4, 6),
		Flame = NumberRange.new(6, 8),
		Smoke = NumberRange.new(2, 3),
	},
	BREECH = { Smoke = NumberRange.new(2, 3), Sparks = NumberRange.new(4, 6), Wisp = NumberRange.new(1, 2) },
	SEAT = { Glint = NumberRange.new(1, 1), Rays = NumberRange.new(3, 4) },
	OUT = { Smoke = NumberRange.new(2, 3), Sparks = NumberRange.new(5, 7), Pop = NumberRange.new(1, 1) },
	IGNITE = {
		Core = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Flame = NumberRange.new(7, 10),
		Sparks = NumberRange.new(6, 9),
		Shade = NumberRange.new(3, 4),
	},
	-- The same burst for a body caught by its neighbour's fire, fewer: a crowd catching is many at once.
	CATCH = { Flame = NumberRange.new(3, 4), Sparks = NumberRange.new(2, 3), Shade = NumberRange.new(1, 2) },
	-- First person draws the muzzle at this share (VFX.md 46), and its own flare starts this far out of the muzzle: one
	-- frame of its flight, so it never fills the view at the eye.
	CLOSE_SCALE = 0.35,
	CLOSE_SKIP = 2.2,
	-- The shell that flies is drawn this much bigger than the one in the barrel: at the gun's size it was a speck at
	-- twenty studs. It turns slowly about its line (radians a second) and its trail starts this far out.
	FLARE_SCALE = 1.6,
	SPIN = 5,
	TRAIL_CLEAR = 1,
	-- Its star's glow (the shine mask's EmissiveStrength) in flight and burning in a body.
	STAR_GLOW = 6,
	-- A flying flare's streak (a Trail across it, facing the camera): this long a life, this wide and bright.
	STREAK_LIFE = 0.11,
	STREAK_WIDTH = 0.42,
	STREAK_BRIGHTNESS = 2.4,
	-- Its light in flight, and on it while it burns: this bright, this many studs; a burning one flickers by FLICKER
	-- of it, a beat FLICKER_TIME long. Flares light what is round them: brighter, a flare dyed the crowd red.
	FLIGHT_LIGHT = 0.35,
	FLIGHT_RANGE = 18,
	BURN_LIGHT = 0.34,
	BURN_RANGE = 14,
	FLICKER = 0.35,
	FLICKER_TIME = 0.07,
	-- It goes in this share of its length, star first; its tail shivers about the wound this far (radians), a swing
	-- this long, fading.
	SINK = 0.4,
	WOBBLE = 0.35,
	WOBBLE_TIME = 0.05,
	WOBBLE_FADE = 0.1,
	-- How long it burns when the gun names no burn, and how long before its end it dies down (its rates and light
	-- falling to nothing).
	BURN_SECONDS = 3,
	DIE_DOWN = 0.7,
	-- Out of a body (killed) it drops, tumbling, and burns on where it lies.
	FALL_GRAVITY = 70,
	FALL_TUMBLE = 7,
	FALL_LOOK = 12,
	-- A body parked out of this client's view sits this far off: its flares hold where they were.
	PARKED_X = 50000,
	-- Flares kept parked for reuse, at most; past MOST burning at once the oldest goes out.
	POOL = 24,
	MOST = 40,
	-- The spent case: thrown out of the open chamber up and back over the shoulder this fast, spinning, falling, and
	-- gone after CASE_LIFE (fading over its last CASE_FADE). Its smoke, sparks and the seat's glint ride the beats of
	-- flareAction.
	CASE_SPEED = Vector3.new(4, 11, 7),
	CASE_SPIN = 16,
	CASE_GRAVITY = 55,
	CASE_LIFE = 1.1,
	CASE_FADE = 0.3,
	CASES = 12,
	-- The flames on burning bodies: the MOST_FLAMES nearest the camera within FLAMES_RANGE studs (both by the graphics
	-- scale), the nearest FLAME_LIGHTS of them lit. Their rates are the template's at a scale of 1.
	MOST_FLAMES = 16,
	FLAMES_RANGE = 130,
	FLAME_LIGHTS = 4,
	FLAME_LIGHT = 0.25,
	FLAME_RANGE = 12,
	-- A body's chest, over its feet, when its aim shape is not known.
	CHEST = 2.4,
	-- A fire leaping from body to body: a ball of flame along an arc this many studs a second (never longer than
	-- LEAP_MOST_SECONDS), rising this share of its length at its middle; at most LEAPS in the air.
	LEAP_SPEED = 55,
	LEAP_MOST_SECONDS = 0.35,
	LEAP_ARC = 0.28,
	LEAPS = 24,
	-- A light flash's reach grows this share as it goes out: it spreads as it dies, never a blink (VFX.md 68).
	LIGHT_SPREAD = 0.45,
	MUZZLE_LIGHT = 0.5,
	MUZZLE_RANGE = 21,
	MUZZLE_LIGHT_SECONDS = 0.16,
	THUNK_LIGHT = 0.48,
	THUNK_RANGE = 16,
	THUNK_LIGHT_SECONDS = 0.2,
	-- A flare is drawn this far at most.
	DRAW_RANGE = 400,
})
flareFx.Tune = Tune

-- A flare: its part (a copy of the gun's shell, its trail, its burn and its light on it), where it flies from and to,
-- and once there what it rides: a body's entity (its frame `Local` in the body's ground frame), else the world frame
-- it was left at, falling while `Velocity` is set.
type TFlare = {
	Part: BasePart,
	Surface: SurfaceAppearance?,
	Trail: { [string]: ParticleEmitter },
	Burn: { [string]: ParticleEmitter },
	Rates: { [ParticleEmitter]: number },
	Streak: Trail?,
	Light: PointLight,
	Offset: CFrame,
	From: Vector3,
	Unit: Vector3,
	Length: number,
	Speed: number,
	Born: number,
	IsTrailing: boolean,
	StuckAt: number,
	OutAt: number,
	-- Its burn's rates and light as last written (0 to 1).
	Lit: number,
	Entity: unknown?,
	IsSpent: boolean,
	Local: CFrame,
	World: CFrame,
	Velocity: Vector3?,
	Floor: number,
	Wobble: Vector3,
}

type TCase = {
	Part: BasePart,
	Source: BasePart,
	Velocity: Vector3,
	Spin: Vector3,
	Age: number,
	Floor: number,
	IsDown: boolean,
}
type TFlash = { Light: PointLight, Part: BasePart, Age: number, Seconds: number, Brightness: number, Range: number }
-- A part carrying a template's emitters (each with its authored Rate), and a light or a streak: found once, when made.
type TCarrier = {
	Part: BasePart,
	Emitters: { ParticleEmitter },
	Rates: { number },
	Light: PointLight?,
	Streak: Trail?,
	IsLit: boolean,
}
-- A burning body's flames: the enemy clock it burns until, its carrier while it has one, its rates as last written, and
-- its chest this frame (from the ranking).
type TBurning = { Entity: unknown, Until: number, Carrier: TCarrier?, Rate: number, Chest: Vector3 }
type TLeap = {
	Carrier: TCarrier,
	From: Vector3,
	To: () -> Vector3?,
	Last: Vector3,
	Born: number,
	Seconds: number,
	IsCatch: boolean,
}

local kit = heldFx.Kit(kitLayers.New({}))
local flying: { TFlare } = {}
local stuck: { TFlare } = {}
local cases: { TCase } = {}
local flashes: { TFlash } = {}
local spentFlashes: { TFlash } = {}
-- Burning bodies by their instance id, and the carriers not riding one.
local burning: { [number]: TBurning } = {}
local spareCarriers: { TCarrier } = {}
local leaps: { TLeap } = {}
local spareLeaps: { TCarrier } = {}
-- The case and seat beats owed after a shot (flareAction's), run from Step.
local later: fxLater.TCalls = {}
-- Flare parts made ready to fly (a copy of the source's shell with its trail and burn), by the source, and parked ones.
local readied: { [BasePart]: BasePart } = {}
local parked: { BasePart } = {}
local spareCases: { [BasePart]: { BasePart } } = {}
local folder: Folder? = nil
local random = Random.new()
local lastStep = heldFx.Now()
-- Scratch: the burning bodies near enough this frame, nearest first, and how near.
local ranked: { TBurning } = {}
local rankDistance: { [TBurning]: number } = {}

local function isNearer(a: TBurning, b: TBurning): boolean
	return rankDistance[a] < rankDistance[b]
end

-- Whether `gun` shoots flares: a shot that flies, with no blast and no bolt, that sets what it hits burning.
function flareFx.IsFlare(gun: TData.TGun): boolean
	if not gun.ProjectileSpeed or gun.SplashRadius or gun.Stick or gun.Lob or gun.Spell then return false end
	for _, mark in gun.Marks or {} do
		if mark.Debuff == "Burn" then return true end
	end
	return false
end

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local kitFolder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = kitFolder
	return kitFolder
end

-- Throws `counts` of template `name` at `at` (+Y along `up`), grown to `size`.
local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	local found = templates()
	if not found or not found:FindFirstChild(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

local function parentFolder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "Flares"
	made.Parent = Workspace
	folder = made
	return made
end

local function newLight(parent: Instance, color: Color3): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 0
	light.Shadows = false
	light.Parent = parent
	return light
end

local function plainPart(name: string, size: Vector3): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	return part
end

-- A light flashed at `at`, fading over `seconds`.
local function flash(at: Vector3, color: Color3, brightness: number, range: number, seconds: number)
	local lit = table.remove(spentFlashes)
	if not lit then
		local part = plainPart("FlareFlash", Vector3.one * 0.2)
		part.Parent = parentFolder()
		lit = { Light = newLight(part, color), Part = part, Age = 0, Seconds = 0, Brightness = 0, Range = 0 }
	end
	local found = lit :: TFlash
	found.Part.CFrame = CFrame.new(at)
	found.Light.Color = color
	found.Light.Range = range
	found.Light.Brightness = brightness
	found.Age, found.Seconds, found.Brightness, found.Range = 0, seconds, brightness, range
	flashes[#flashes + 1] = found
end

-- The emitters of template `name` copied onto `part` at `at`, off until lit, with each one's authored Rate.
local function rideOn(
	part: BasePart,
	name: string,
	at: CFrame,
	rates: { [ParticleEmitter]: number }
): { [string]: ParticleEmitter }
	local found = templates()
	local template = if found then found:FindFirstChild(name) else nil
	local emitters = {}
	if not template or not template:IsA("Attachment") then return emitters end
	local attachment = template:Clone()
	attachment.CFrame = at
	attachment.Parent = part
	for _, child in attachment:GetChildren() do
		if child:IsA("ParticleEmitter") then
			rates[child] = child.Rate
			child.Enabled = false
			emitters[child.Name] = child
		end
	end
	return emitters
end

-- An unbroken line behind a flying flare, off until it flies. A Trail needs its two attachments set, so it is made here
-- rather than on a template.
local function addStreak(part: BasePart, width: number, color: ColorSequence, life: number, brightness: number): Trail
	local edge0 = Instance.new("Attachment")
	edge0.Position = Vector3.new(0, width / 2, 0)
	edge0.Parent = part
	local edge1 = Instance.new("Attachment")
	edge1.Position = Vector3.new(0, -width / 2, 0)
	edge1.Parent = part

	local streak = Instance.new("Trail")
	streak.Name = "Streak"
	streak.Attachment0 = edge0
	streak.Attachment1 = edge1
	streak.FaceCamera = true
	streak.Lifetime = life
	streak.Color = color
	streak.Transparency = STREAK_FADE
	streak.WidthScale = STREAK_TAPER
	streak.LightEmission = 1
	streak.LightInfluence = 0
	streak.Brightness = brightness
	streak.Enabled = false
	streak.Parent = part
	return streak
end

-- How far the shell part reaches from its middle along `along` (a unit vector in its space): half its length.
local function halfAlong(part: BasePart, along: Vector3): number
	local size = part.Size
	return (math.abs(along.X) * size.X + math.abs(along.Y) * size.Y + math.abs(along.Z) * size.Z) / 2
end

-- A copy of `source` (a tool's shell) with nothing on it but its mesh and paint, its glow off.
local function bareCopy(source: BasePart): BasePart
	local part = source:Clone()
	for _, child in part:GetChildren() do
		if not child:IsA("SurfaceAppearance") and not child:IsA("SpecialMesh") then child:Destroy() end
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.Transparency = 0
	local surface = part:FindFirstChildOfClass("SurfaceAppearance")
	if surface then surface.EmissiveStrength = 0 end
	return part
end

-- A flare ready to fly off `source`: its star (its front, -Z in the flight's frame) carries the trail's and burn's
-- emitters and the light.
local function readyFrom(source: BasePart, front: CFrame): BasePart
	local ready = readied[source]
	if ready then return ready end
	local part = bareCopy(source)
	part.Name = "Flare"
	part.Size *= Tune.FLARE_SCALE
	local special = part:FindFirstChildOfClass("SpecialMesh")
	if special then
		special.Scale *= Tune.FLARE_SCALE
	end
	local unused = {}
	-- The trail's +Y back along the flight, the burn's out of the wound (the same way: back out of what it went into).
	rideOn(part, "Trail", front, unused)
	rideOn(part, "Burn", front, unused)
	addStreak(part, Tune.STREAK_WIDTH, STREAK_COLOR, Tune.STREAK_LIFE, Tune.STREAK_BRIGHTNESS)
	newLight(part, FLARE_LIGHT).Name = "Glow"
	readied[source] = part
	source.Destroying:Once(function()
		readied[source] = nil
	end)
	return part
end

local function emittersOf(
	part: BasePart,
	name: string,
	rates: { [ParticleEmitter]: number }
): { [string]: ParticleEmitter }
	local attachment = part:FindFirstChild(name)
	local emitters = {}
	if not attachment then return emitters end
	for _, child in attachment:GetChildren() do
		if child:IsA("ParticleEmitter") then
			emitters[child.Name] = child
			rates[child] = child.Rate
		end
	end
	return emitters
end

local function release(flare: TFlare)
	local part = flare.Part
	local onRelease = flareFx.OnRelease
	if onRelease then onRelease(part) end
	for _, emitter in flare.Trail do
		emitter.Enabled = false
	end
	for _, emitter in flare.Burn do
		emitter.Enabled = false
	end
	if flare.Streak then flare.Streak.Enabled = false end
	if flare.Surface then flare.Surface.EmissiveStrength = 0 end
	flare.Light.Brightness = 0
	part.Transparency = 1
	part.CFrame = CFrame.new(0, -10000, 0)
	if #parked < Tune.POOL then
		parked[#parked + 1] = part
	else
		part:Destroy()
	end
end

-- The muzzle as the flare leaves (+Y along the shot): a red-white flash, long bars, a thin ring, sparks thrown ahead
-- and a roll of pink smoke out of the bell, and a red light.
function flareFx.Muzzle(muzzle: Attachment, isClose: boolean)
	local frame = muzzle.WorldCFrame
	burst("Muzzle", Tune.MUZZLE, frame.Position, frame.LookVector, if isClose then Tune.CLOSE_SCALE else 1)
	flash(
		frame.Position + frame.LookVector * 0.6,
		FLARE_LIGHT,
		Tune.MUZZLE_LIGHT * (if isClose then 0.5 else 1),
		Tune.MUZZLE_RANGE,
		Tune.MUZZLE_LIGHT_SECONDS
	)
end

local function floorUnder(at: Vector3): number
	local hit = sightCast(at + UP, -UP * Tune.FALL_LOOK, flareFx.FloorParams)
	return if hit then hit.Position.Y + 0.25 else at.Y - Tune.FALL_LOOK
end

-- A case's part off its pool, or a new bare copy of `source`.
local function takeCase(source: BasePart): BasePart
	local spares = spareCases[source]
	local spare = if spares then table.remove(spares) else nil
	if spare then return spare end
	if not spares then
		spareCases[source] = {}
		source.Destroying:Once(function()
			spareCases[source] = nil
		end)
	end
	local part = bareCopy(source)
	part.Name = "FlareCase"
	return part
end

local function dropCase(case: TCase)
	case.Part.Parent = nil
	local spares = spareCases[case.Source]
	if spares then
		spares[#spares + 1] = case.Part
	else
		case.Part:Destroy()
	end
end

-- A case of `source` grown `ratio`, thrown out of `at` (the open chamber, world) up and back over the shoulder: `back`
-- along the barrel toward the shooter, `side` to the shooter's right.
local function throwCase(source: BasePart, ratio: number, at: CFrame, back: Vector3, side: Vector3)
	local part = takeCase(source)
	part.Size = source.Size * ratio
	part.CFrame = at
	part.Transparency = 0
	part.Parent = parentFolder()
	local speed = Tune.CASE_SPEED
	local velocity = (side * speed.X + UP * speed.Y + back * speed.Z)
		* random:NextNumber(0.85, 1.15)
		* math.max(ratio, 0.35)
	cases[#cases + 1] = {
		Part = part,
		Source = source,
		Velocity = velocity,
		Spin = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1)).Unit
			* Tune.CASE_SPIN,
		Age = 0,
		Floor = floorUnder(at.Position),
		IsDown = false,
	}
	if #cases > Tune.CASES then dropCase(table.remove(cases, 1) :: TCase) end
end

-- Flares in the air (the debug readout's).
function flareFx.Flying(): number
	return #flying
end

-- One flare of `gun` from `tool`, out of `muzzle` (the gun as it is drawn) at `from` to where the shot stops, `to`: in
-- the body `entity`, on `wall`, or nowhere. Also the gun's own beats after it: the spent case thrown out of the open
-- chamber and the next shell seating. False when the tool has no shell to draw.
function flareFx.Shot(
	gun: TData.TGun,
	tool: Tool,
	muzzle: Attachment?,
	from: Vector3,
	to: Vector3,
	wall: RaycastResult?,
	entity: unknown?,
	isClose: boolean
): boolean
	local source, sourceRest = flareAction.Shell(tool)
	local handle = tool:FindFirstChild("Handle")
	local toolMuzzle = if handle then handle:FindFirstChild("Muzzle") else nil
	if not source or not handle or not toolMuzzle or not toolMuzzle:IsA("Attachment") then return false end

	-- The gun's beats, on the gun as it is drawn (first person's copy is the tool grown or shrunk by one ratio).
	local host = if muzzle then muzzle.Parent else nil
	if host and host:IsA("BasePart") and handle:IsA("BasePart") then
		local ratio = host.Size.Magnitude / handle.Size.Magnitude
		local action = flareAction.Tune
		local now = heldFx.Now()
		local hostPart = host
		local back = (sourceRest.Position - toolMuzzle.Position).Unit
		-- From the case's middle to its back (the chamber's mouth), at the held tool's size.
		local toMouth = back * halfAlong(source, sourceRest:VectorToObjectSpace(back))
		fxLater.Add(later, now + action.EJECT_AT, function()
			if not hostPart:IsDescendantOf(Workspace) then return end
			local seated = flareAction.Seated(tool)
			local at = hostPart.CFrame * CFrame.new(seated.Position * ratio) * seated.Rotation
			-- The chamber's way now: the barrel's turn off its rest (the breech up toward the eye).
			local tubeTurn = seated * sourceRest:Inverse()
			local backWorld = hostPart.CFrame:VectorToWorldSpace(tubeTurn:VectorToWorldSpace(back))
			-- To the shooter's right, off the face.
			local side = UP:Cross(backWorld)
			side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
			-- Out of the chamber's mouth, behind the case.
			local mouth = at.Position + hostPart.CFrame:VectorToWorldSpace(tubeTurn:VectorToWorldSpace(toMouth)) * ratio
			throwCase(source, ratio, at, backWorld, side)
			burst("Breech", Tune.BREECH, mouth, backWorld + UP * 0.6, if isClose then Tune.CLOSE_SCALE else ratio)
		end)
		fxLater.Add(later, now + action.SEAT_AT, function()
			if not hostPart:IsDescendantOf(Workspace) then return end
			local seated = flareAction.Seated(tool)
			local at = hostPart.CFrame * CFrame.new(seated.Position * ratio)
			burst("Seat", Tune.SEAT, at.Position, UP, if isClose then Tune.CLOSE_SCALE else ratio)
		end)
	end

	local whole = to - from
	if isClose and whole.Magnitude > Tune.CLOSE_SKIP + 0.5 then
		from += whole.Unit * Tune.CLOSE_SKIP
	end
	local offset = to - from
	local length = offset.Magnitude
	if length < 0.05 then return true end
	if #stuck + #flying >= Tune.MOST then
		local oldest = table.remove(stuck, 1)
		if oldest then release(oldest) end
	end

	-- The shell's place off its front, as it lies in the barrel: its front is ahead of its middle along the barrel,
	-- toward the Muzzle. In the flight's frame (-Z ahead) it lies with its front at the origin.
	local ahead = (toolMuzzle.Position - sourceRest.Position).Unit
	local half = halfAlong(source, sourceRest:VectorToObjectSpace(ahead))
	local frontInHandle = sourceRest.Position + ahead * half
	local look = CFrame.lookAt(Vector3.zero, ahead)
	local rest = look:Inverse() * CFrame.new(-frontInHandle) * sourceRest
	-- The star's frame on the part, +Y back along it (what a template throws along): its trail and its burn.
	local backOnPart = sourceRest:VectorToObjectSpace(-ahead)
	local across = backOnPart:Cross(Vector3.xAxis)
	if across.Magnitude < 0.1 then across = backOnPart:Cross(Vector3.zAxis) end
	local frontOnPart = sourceRest:PointToObjectSpace(frontInHandle) * Tune.FLARE_SCALE
	local ready = readyFrom(source, CFrame.fromMatrix(frontOnPart, across.Unit, backOnPart))

	local part
	for index = #parked, 1, -1 do
		local candidate = parked[index]
		if candidate.Size ~= ready.Size then continue end
		parked[index] = parked[#parked]
		parked[#parked] = nil
		part = candidate
		break
	end
	if not part then
		-- Added on the copy: the one it is copied from throws nothing.
		part = ready:Clone()
		heldFx.AddAll(part)
	end
	part.Transparency = 0
	part.Parent = parentFolder()
	local unit = offset / length
	local rates = {}
	local surface = part:FindFirstChildOfClass("SurfaceAppearance")
	if surface then surface.EmissiveStrength = Tune.STAR_GLOW end
	local light = part:FindFirstChild("Glow") :: PointLight
	light.Brightness = Tune.FLIGHT_LIGHT
	light.Range = Tune.FLIGHT_RANGE
	local seconds = Tune.BURN_SECONDS
	for _, mark in gun.Marks or {} do
		-- As long as the server's burn: its time, by the holder's Duration (PassivesCore.Shape).
		if mark.Debuff == "Burn" then seconds = DebuffsCore.Seconds(mark) * (gun.DurationScale or 1) end
	end
	local streak = part:FindFirstChild("Streak") :: Trail?
	if streak then streak:Clear() end
	flying[#flying + 1] = {
		Part = part,
		Surface = surface,
		Trail = emittersOf(part, "Trail", rates),
		Burn = emittersOf(part, "Burn", rates),
		Rates = rates,
		Streak = streak,
		Light = light,
		Offset = CFrame.new(rest.Position * Tune.FLARE_SCALE) * rest.Rotation,
		From = from,
		Unit = unit,
		Length = length,
		Speed = gun.ProjectileSpeed or 150,
		Born = heldFx.Now(),
		IsTrailing = false,
		StuckAt = 0,
		OutAt = seconds,
		Lit = -1,
		Entity = entity,
		IsSpent = entity == nil and wall == nil,
		Local = CFrame.identity,
		World = CFrame.identity,
		Velocity = nil,
		Floor = -math.huge,
		Wobble = Vector3.xAxis,
	}
	local onLaunch = flareFx.OnLaunch
	if onLaunch then onLaunch(part) end
	return true
end

-- The ground frame of the body `entity` now, or nil when it is gone or down; and whether it is parked off this
-- client's view.
local function hostFrame(entity: any): (CFrame?, boolean)
	if not EnemyWorld:contains(entity) or not EnemyWorld:has(entity, Tags.Enemy) then return nil, false end
	local frame = EnemyWorld:get(entity, Components.CFrame)
	if not frame then return nil, false end
	if math.abs(frame.Position.X) > Tune.PARKED_X then return nil, true end
	return frame, false
end

-- A body's chest now, nil once it is gone or parked.
local function chestOf(entity: any): Vector3?
	local frame = hostFrame(entity)
	if not frame then return nil end
	local aim = EnemyWorld:get(entity, Components.AimShape)
	return frame.Position + Vector3.new(0, if aim then aim.x else Tune.CHEST, 0)
end

-- The flare's frame with its front at `head` along its way, turned `spin` about its line.
local function frameAt(flare: TFlare, head: Vector3, spin: number): CFrame
	return CFrame.lookAt(head, head + flare.Unit) * CFrame.Angles(0, 0, spin) * flare.Offset
end

-- The flare gets there: star first into what it hit, a burst, then it burns riding it (or held in the arena).
local function land(flare: TFlare, now: number): boolean
	if flare.IsSpent then
		release(flare)
		return false
	end

	local sink = flare.Part.Size.Magnitude * Tune.SINK * 0.6
	local head = flare.From + flare.Unit * (flare.Length + sink)
	local frame = frameAt(flare, head, (now - flare.Born) * Tune.SPIN)
	flare.StuckAt = now
	flare.OutAt = now + flare.OutAt
	flare.World = frame
	for _, emitter in flare.Trail do
		emitter.Enabled = false
	end
	for _, emitter in flare.Burn do
		emitter.Enabled = true
	end
	if flare.Streak then flare.Streak.Enabled = false end
	local side = flare.Unit:Cross(UP)
	flare.Wobble = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis

	local entity = flare.Entity
	local host, isParked = nil, false
	if entity then
		host, isParked = hostFrame(entity)
	end
	if host then
		flare.Local = host:ToObjectSpace(frame)
	elseif entity and not isParked then
		flare.Entity = nil
		flare.Velocity = flare.Unit * 5
		flare.Floor = floorUnder(frame.Position)
	end
	local at = flare.From + flare.Unit * flare.Length
	burst("Thunk", Tune.THUNK, at, -flare.Unit)
	local onLand = flareFx.OnLand
	if onLand then onLand(flare.Part, at) end
	flash(at - flare.Unit * 0.5, FLARE_LIGHT, Tune.THUNK_LIGHT, Tune.THUNK_RANGE, Tune.THUNK_LIGHT_SECONDS)
	return true
end

-- One burning flare's frame this frame (riding its body, shivering a moment; held; or falling), and its fire: full
-- until DIE_DOWN before its end, then dying down, then out with a puff. False once it is out.
local function stepStuck(flare: TFlare, now: number, dt: number, rateScale: number): boolean
	if now >= flare.OutAt then
		burst("Out", Tune.OUT, flare.World.Position, UP)
		local onOut = flareFx.OnOut
		if onOut then onOut(flare.World.Position) end
		release(flare)
		return false
	end
	local entity = flare.Entity
	if entity then
		local host, isParked = hostFrame(entity)
		if host then
			local frame = host * flare.Local
			local age = now - flare.StuckAt
			if age < Tune.WOBBLE_FADE * 4 then
				local angle = Tune.WOBBLE
					* math.exp(-age / Tune.WOBBLE_FADE)
					* math.sin(2 * math.pi * age / Tune.WOBBLE_TIME)
				local point = frame * flare.Offset:Inverse().Position
				frame = CFrame.new(point) * CFrame.fromAxisAngle(flare.Wobble, angle) * CFrame.new(-point) * frame
			end
			flare.World = frame
		elseif not isParked then
			-- Its body is gone (killed): it drops out of it and burns on where it lies.
			flare.Entity = nil
			flare.Velocity = Vector3.new(random:NextNumber(-3, 3), random:NextNumber(3, 7), random:NextNumber(-3, 3))
			flare.Floor = floorUnder(flare.World.Position)
		end
	end
	local velocity = flare.Velocity
	if velocity then
		velocity -= UP * Tune.FALL_GRAVITY * dt
		local at = flare.World.Position + velocity * dt
		local turn = CFrame.fromAxisAngle(flare.Wobble, Tune.FALL_TUMBLE * dt)
		if at.Y <= flare.Floor then
			at = Vector3.new(at.X, flare.Floor, at.Z)
			flare.Velocity = nil
			local onRest = flareFx.OnRest
			if onRest then onRest(at) end
			-- It comes to rest lying on its side.
			local look = flare.World.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			flare.World = if flat.Magnitude > 1e-3
				then CFrame.lookAt(at, at + flat.Unit)
				else CFrame.new(at) * (flare.World - flare.World.Position)
		else
			flare.Velocity = velocity
			flare.World = CFrame.new(at) * turn * (flare.World - flare.World.Position)
		end
	end
	flare.Part.CFrame = flare.World

	local lit = math.clamp((flare.OutAt - now) / Tune.DIE_DOWN, 0, 1)
	local onLit = flareFx.OnLit
	if onLit and lit < 1 then onLit(flare.Part, lit) end
	local flicker = 1 - Tune.FLICKER * (0.5 + 0.5 * math.sin(now * 2 * math.pi / Tune.FLICKER_TIME + flare.Born * 7))
	flare.Light.Brightness = Tune.BURN_LIGHT * lit * flicker
	local level = math.round(lit * 10) / 10
	if level ~= flare.Lit then
		flare.Lit = level
		flare.Light.Range = Tune.BURN_RANGE
		for _, emitter in flare.Burn do
			emitter.Rate = (flare.Rates[emitter] or 0) * level * rateScale
		end
		if flare.Surface then flare.Surface.EmissiveStrength = Tune.STAR_GLOW * math.max(level, 0.2) end
	end
	return true
end

local function stepFlight(flare: TFlare, now: number, rateScale: number): boolean
	local travelled = (now - flare.Born) * flare.Speed
	if travelled >= flare.Length then
		if land(flare, now) then stuck[#stuck + 1] = flare end
		return false
	end
	local head = flare.From + flare.Unit * travelled
	flare.Part.CFrame = frameAt(flare, head, (now - flare.Born) * Tune.SPIN)
	if not flare.IsTrailing and travelled >= Tune.TRAIL_CLEAR then
		flare.IsTrailing = true
		for _, emitter in flare.Trail do
			emitter.Rate = (flare.Rates[emitter] or 0) * rateScale
			emitter.Enabled = true
		end
		local streak = flare.Streak
		if streak then
			streak:Clear()
			streak.Enabled = true
		end
	end
	return true
end

-- ============================== Burning bodies ==============================

-- `instanceId` burns until `untilAt` on the enemy clock (any Burn: DebuffsController's word).
function flareFx.Burning(instanceId: number, untilAt: number)
	local entity = EnemyWorldRef:Search(instanceId)
	if not entity then return end
	local found = burning[instanceId]
	if found then
		found.Until = math.max(found.Until, untilAt)
		found.Entity = entity
		return
	end
	burning[instanceId] = { Entity = entity, Until = untilAt, Carrier = nil, Rate = -1, Chest = Vector3.zero }
end

-- A carrier of template `name` (off until lit), with a light or a streak: nil when the place lacks the template.
local function newCarrier(name: string, light: Color3?, hasStreak: boolean): TCarrier?
	local found = templates()
	local template = if found then found:FindFirstChild(name) else nil
	if not template or not template:IsA("Attachment") then return nil end
	local part = plainPart(`Flare{name}`, Vector3.one * 0.2)
	local copy = template:Clone()
	local emitters, rates = {}, {}
	for _, emitter in copy:GetChildren() do
		if not emitter:IsA("ParticleEmitter") then continue end
		emitter.Enabled = false
		emitters[#emitters + 1] = emitter
		rates[#emitters] = emitter.Rate
		heldFx.Add(emitter)
	end
	copy.Parent = part
	part.Parent = parentFolder()
	return {
		Part = part,
		Emitters = emitters,
		Rates = rates,
		Light = if light then newLight(part, light) else nil,
		Streak = if hasStreak then addStreak(part, 0.6, LEAP_COLOR, 0.12, 2) else nil,
		IsLit = false,
	}
end

-- Every emitter of `carrier` on at its authored Rate times `rate`, or off at 0.
local function setRates(carrier: TCarrier, rate: number)
	for index, emitter in carrier.Emitters do
		emitter.Rate = carrier.Rates[index] * rate
		emitter.Enabled = rate > 0
	end
end

-- A carrier's light, written only while lit or going out.
local function setLight(carrier: TCarrier, brightness: number)
	local light = carrier.Light
	if not light or (brightness <= 0 and not carrier.IsLit) then return end
	carrier.IsLit = brightness > 0
	light.Brightness = brightness
end

local function dropCarrier(body: TBurning)
	local carrier = body.Carrier
	if not carrier then return end
	body.Carrier = nil
	body.Rate = -1
	setRates(carrier, 0)
	for _, emitter in carrier.Emitters do
		heldFx.LetGo(emitter)
	end
	setLight(carrier, 0)
	spareCarriers[#spareCarriers + 1] = carrier
end

-- The burning bodies' flames: the nearest to the camera carry them (a carrier at the chest, its rates by how long the
-- fire has left), the nearest few lit; the rest, and those out, give theirs back.
local function stepBurning(enemyNow: number, now: number, rateScale: number)
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local range = Tune.FLAMES_RANGE * rateScale
	table.clear(ranked)
	for instanceId, body in burning do
		local chest = if enemyNow < body.Until then chestOf(body.Entity) else nil
		if not chest then
			dropCarrier(body)
			if enemyNow >= body.Until or not EnemyWorld:contains(body.Entity :: any) then burning[instanceId] = nil end
			continue
		end
		local distance = (chest - eye).Magnitude
		if distance > range then
			dropCarrier(body)
			continue
		end
		body.Chest = chest
		rankDistance[body] = distance
		ranked[#ranked + 1] = body
	end
	table.sort(ranked, isNearer)

	local most = math.max(1, math.round(Tune.MOST_FLAMES * rateScale))
	for index, body in ranked do
		if index > most then
			dropCarrier(body)
			continue
		end
		local carrier = body.Carrier
		if not carrier then
			carrier = table.remove(spareCarriers) or newCarrier("Flames", FIRE_LIGHT, false)
			if not carrier then break end
			body.Carrier = carrier
			local light = carrier.Light
			if light then light.Range = Tune.FLAME_RANGE end
		end
		carrier.Part.CFrame = CFrame.new(body.Chest)
		local left = math.clamp((body.Until - enemyNow) / Tune.DIE_DOWN, 0, 1)
		local level = math.round(left * 10) / 10
		if level ~= body.Rate then
			body.Rate = level
			setRates(carrier, level * rateScale)
		end
		local flicker = 1 - Tune.FLICKER * (0.5 + 0.5 * math.sin(now * 37 + index))
		setLight(carrier, if index <= Tune.FLAME_LIGHTS then Tune.FLAME_LIGHT * left * flicker else 0)
	end
	table.clear(rankDistance)
end

-- ============================== Leaps ==============================

local function setLeap(carrier: TCarrier, isOn: boolean)
	for _, emitter in carrier.Emitters do
		emitter.Enabled = isOn
	end
	local streak = carrier.Streak
	if streak then
		if isOn then streak:Clear() end
		streak.Enabled = isOn
	end
end

-- A body set alight at `to`: its burst, and its sound.
local function ignite(to: Vector3, isCatch: boolean)
	burst("Ignite", if isCatch then Tune.CATCH else Tune.IGNITE, to, UP)
	local onIgnite = flareFx.OnIgnite
	if onIgnite then onIgnite(to, isCatch) end
end

-- A fire caught (`isCatch`: by a body pressed against a burning one) or passed on (from a body that died burning) from
-- `fromId` to each of `toIds`: a ball of flame leaping along an arc onto each, bursting up on it.
function flareFx.Leap(fromId: number, toIds: { number }, isCatch: boolean)
	local fromEntity = EnemyWorldRef:Search(fromId)
	local from = if fromEntity then chestOf(fromEntity) else nil
	for _, toId in toIds do
		local toEntity = EnemyWorldRef:Search(toId)
		if not toEntity then continue end
		local target = toEntity
		local function toPoint(): Vector3?
			return chestOf(target)
		end
		local to = toPoint()
		if not to then continue end
		local start = from or to
		if #leaps >= Tune.LEAPS or (start - to).Magnitude < 0.5 then
			ignite(to, isCatch)
			continue
		end
		local carrier = table.remove(spareLeaps) or newCarrier("Leap", nil, true)
		if not carrier then
			ignite(to, isCatch)
			continue
		end
		carrier.Part.CFrame = CFrame.new(start)
		setLeap(carrier, true)
		local seconds = math.min((start - to).Magnitude / Tune.LEAP_SPEED, Tune.LEAP_MOST_SECONDS)
		local onLeap = flareFx.OnLeap
		if onLeap then onLeap(to, seconds, isCatch) end
		leaps[#leaps + 1] = {
			Carrier = carrier,
			From = start,
			To = toPoint,
			Last = to,
			Born = heldFx.Now(),
			Seconds = seconds,
			IsCatch = isCatch,
		}
	end
end

local function stepLeap(leap: TLeap, now: number): boolean
	local to = leap.To() or leap.Last
	leap.Last = to
	local share = math.clamp((now - leap.Born) / math.max(leap.Seconds, 1e-3), 0, 1)
	if share >= 1 then
		ignite(to, leap.IsCatch)
		flash(to, FIRE_LIGHT, if leap.IsCatch then 0.28 else 0.4, 12, 0.18)
		setLeap(leap.Carrier, false)
		spareLeaps[#spareLeaps + 1] = leap.Carrier
		return false
	end
	local rise = (leap.From - to).Magnitude * Tune.LEAP_ARC * 4 * share * (1 - share)
	leap.Carrier.Part.CFrame = CFrame.new(leap.From:Lerp(to, share) + UP * rise)
	return true
end

-- ============================== Each frame ==============================

-- Each frame, after everything shot that frame. `enemyNow` is the enemy clock the burns run on.
function flareFx.Step(enemyNow: number)
	local now = heldFx.Now()
	local dt = math.min(now - lastStep, 0.1)
	lastStep = now
	local rateScale = GraphicsQualityController.Scale()
	fxLater.Step(later, now)
	for index = #flying, 1, -1 do
		if stepFlight(flying[index], now, rateScale) then continue end
		flying[index] = flying[#flying]
		flying[#flying] = nil
	end
	for index = #stuck, 1, -1 do
		if stepStuck(stuck[index], now, dt, rateScale) then continue end
		table.remove(stuck, index)
	end
	for index = #cases, 1, -1 do
		local case = cases[index]
		case.Age += dt
		if case.Age >= Tune.CASE_LIFE then
			dropCase(case)
			table.remove(cases, index)
			continue
		end
		case.Velocity -= UP * Tune.CASE_GRAVITY * dt
		local frame = case.Part.CFrame
		local at = frame.Position + case.Velocity * dt
		if at.Y < case.Floor then
			at = Vector3.new(at.X, case.Floor, at.Z)
			local onCaseLand = flareFx.OnCaseLand
			if not case.IsDown and onCaseLand then onCaseLand(at) end
			case.IsDown = true
			case.Velocity = Vector3.zero
			case.Spin = Vector3.zero
		end
		local spin = case.Spin * dt
		case.Part.CFrame = CFrame.new(at) * CFrame.Angles(spin.X, spin.Y, spin.Z) * (frame - frame.Position)
		local left = Tune.CASE_LIFE - case.Age
		if left < Tune.CASE_FADE then case.Part.Transparency = 1 - left / Tune.CASE_FADE end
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
	local nearest: Vector3? = nil
	if next(burning) ~= nil then
		if not heldFx.IsResting() then stepBurning(enemyNow, now, rateScale) end
		local first = ranked[1]
		nearest = if first then first.Chest else nil
	end
	for index = #leaps, 1, -1 do
		if stepLeap(leaps[index], now) then continue end
		leaps[index] = leaps[#leaps]
		leaps[#leaps] = nil
	end
	local onStep = flareFx.OnStep
	if onStep then onStep(now, nearest) end
	kitLayers.EndFrame(kit)
end

-- A new run: every flare, case, flame and leap out goes, drawing nothing.
function flareFx.Clear()
	for _, flare in flying do
		release(flare)
	end
	for _, flare in stuck do
		release(flare)
	end
	table.clear(flying)
	table.clear(stuck)
	for _, case in cases do
		dropCase(case)
	end
	table.clear(cases)
	for _, body in burning do
		dropCarrier(body)
	end
	table.clear(burning)
	for _, leap in leaps do
		setLeap(leap.Carrier, false)
		spareLeaps[#spareLeaps + 1] = leap.Carrier
	end
	table.clear(leaps)
	table.clear(later)
end

return flareFx
