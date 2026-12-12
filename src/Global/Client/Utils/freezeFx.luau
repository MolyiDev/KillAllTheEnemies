-- The Freeze Ray's shots and what its chill does to the bodies, as they are seen (a charged shot through bodies whose
-- marks chill: TDebuffMark "Chill"), in the house look (VFX.md 30: glowing pixels, square rings) in ice: a blue-white
-- heart, pale ice, azure and their deep blues, and a cold mist that sinks. Each shot charges first (TGun.Charge): a
-- crystal of ice light grows in front of the emitter, frost streaking into it, steps popping rings across the aim, then
-- a held breath; let go early, it fizzles. Then the boom out of the emitter and the ray, ribbons of ice light from the
-- crystal to where it stops (a white core in a pale body on a deep blue rim, rows of frost pixels racing down it),
-- narrow at the crystal and opening out, that shoots out in a blink, cracks on each body it goes through, holds and
-- collapses; square rings of frost slide down it, snow is left hanging along its line and frost thrown up off the floor.
-- Every chilled body (any Chill: DebuffsController and RangeController hand them here) sheds mist and snow, the more
-- the further it is chilled; chilled through, a ring of frost bursts out over the floor under it and it is cased in ice
-- to the knees, glinting and steaming, until it thaws and the ice cracks off. Killed frozen it shatters
-- (EnemiesController asks IsFrozen and draws the body coming apart): ice chunks, a burst of frost, the case flung off in
-- pieces and frost left on the floor, and shards of ice flying from it into each body the shatter hits
-- (Enemies.DebuffBurst). The look is on templates at ReplicatedStorage.Effects.FreezeRayFx, a place instance, not Rojo,
-- made by Assets/effects/freeze (its README.md); a template the place lacks is skipped (without the ray's ribbons the
-- gun's plain bullet is drawn). It plays no sound: its moments go to the hooks below.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local burstLayers = require(script.Parent.burstLayers)
local kitLayers = require(script.Parent.kitLayers)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local TData = require(ReplicatedStorage.Types.TData)

local freezeFx = {}

-- What the floor is looked for in (the lobby's range casts at its hall); nil is Workspace.Arena (sightCast's).
freezeFx.FloorParams = nil :: RaycastParams?

-- Its sounds (freezeSounds, which WeaponController sets here): this module plays nothing, so its previews run with no
-- bank. A charge's sound rides the part its muzzle is on and is ended where its charge is (the shot, the fizzle).
freezeFx.OnCharge = nil :: ((owner: Model, part: BasePart) -> ())?
freezeFx.OnChargeEnd = nil :: ((owner: Model) -> ())?
freezeFx.OnFizzle = nil :: ((at: Vector3) -> ())?
freezeFx.OnShot = nil :: ((at: Vector3) -> ())?
freezeFx.OnHit = nil :: ((at: Vector3, isBody: boolean) -> ())?
freezeFx.OnFreeze = nil :: ((at: Vector3) -> ())?
freezeFx.OnThaw = nil :: ((at: Vector3) -> ())?
freezeFx.OnShatter = nil :: ((at: Vector3) -> ())?
freezeFx.OnShard = nil :: ((to: Vector3, seconds: number) -> ())?

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "FreezeRayFx"
local UP = Vector3.yAxis
local COLD_LIGHT = Color3.fromRGB(120, 200, 255)
local CORE_COLOR = Color3.fromRGB(226, 248, 255)
local ICE_COLOR = Color3.fromRGB(176, 222, 252)
local ICE_DEEP = Color3.fromRGB(132, 188, 240)
local STREAK_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(240, 252, 255)),
	ColorSequenceKeypoint.new(0.3, Color3.fromRGB(138, 210, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(36, 88, 186)),
})
local STREAK_FADE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
local STREAK_TAPER = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.15) })

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer (a NumberRange each, so no two match).
	-- The boom: the charge let go out of the emitter (the `Muzzle` template).
	MUZZLE = {
		Core = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Slit = NumberRange.new(6, 8),
		DarkSlit = NumberRange.new(3, 4),
		Ring = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
		Sparks = NumberRange.new(12, 16),
		Shade = NumberRange.new(5, 7),
		Snow = NumberRange.new(8, 10),
		Back = NumberRange.new(6, 8),
		Mist = NumberRange.new(2, 3),
		MistLow = NumberRange.new(2, 2),
	},
	-- Each step the charge takes, at the ball, a ring across the aim; and a charge given up.
	NOTCH = {
		Core = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Pixels = NumberRange.new(6, 8),
		Shade = NumberRange.new(2, 3),
	},
	FIZZLE = { Pixels = NumberRange.new(6, 8), Shade = NumberRange.new(2, 3), Mist = NumberRange.new(1, 2) },
	-- The floor under the ray: frost thrown up off it as the ray passes over.
	ERUPT = { Chips = NumberRange.new(2, 3), Snow = NumberRange.new(2, 3), Rime = NumberRange.new(2, 3) },
	HIT = {
		Core = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Sparks = NumberRange.new(8, 11),
		Chips = NumberRange.new(6, 8),
		Shade = NumberRange.new(3, 4),
		Snow = NumberRange.new(4, 6),
		Mist = NumberRange.new(1, 1),
	},
	-- A body the ray goes on through: the same crack, fewer.
	PASS = {
		Core = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Sparks = NumberRange.new(5, 7),
		Chips = NumberRange.new(4, 5),
		Shade = NumberRange.new(2, 3),
	},
	SPLAT = { Rime = NumberRange.new(7, 9), Ring = NumberRange.new(1, 1) },
	FREEZE = {
		Core = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
		Spikes = NumberRange.new(8, 10),
		Chips = NumberRange.new(7, 9),
		Shade = NumberRange.new(4, 5),
		Glints = NumberRange.new(5, 7),
		Mist = NumberRange.new(3, 3),
	},
	THAW = { Chips = NumberRange.new(7, 9), Shade = NumberRange.new(3, 4), Mist = NumberRange.new(1, 2) },
	SHATTER = {
		Core = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Afterglow = NumberRange.new(1, 1),
		Rays = NumberRange.new(5, 6),
		Slit = NumberRange.new(5, 6),
		DarkSlit = NumberRange.new(4, 5),
		Ring = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
		Chunks = NumberRange.new(9, 12),
		Chips = NumberRange.new(14, 18),
		Streaks = NumberRange.new(10, 13),
		Shade = NumberRange.new(7, 9),
		Glints = NumberRange.new(8, 11),
		Snow = NumberRange.new(10, 14),
		Mist = NumberRange.new(4, 4),
	},
	RIME = { Stain = NumberRange.new(1, 1), Flakes = NumberRange.new(10, 13) },
	-- First person draws the boom, the charge and the rings down the ray at this share (VFX.md 46), the ray this wide.
	CLOSE_SCALE = 0.35,
	CLOSE_CHARGE = 0.45,
	CLOSE_WIDTH = 0.55,
	-- The charge (TGun.Charge's seconds): a crystal of ice light in front of the emitter (BALL_AHEAD studs), a bright
	-- core turned on its corner in a paler shell SHELL times as big, swelling from SEED to FULL studs as it fills,
	-- spinning faster (SPIN to SPIN_MORE times that, radians a second), shivering SHIVER of its size by the end. At each
	-- share in NOTCHES it takes a step: a frost ring across the aim and the crystal jumps POP of its size, gone over
	-- POP_SECONDS. Over its last HUSH seconds it holds its breath (VFX.md 68: anticipation, then a gap): it draws in
	-- HUSH_SHRINK of its size and its light dims HUSH_DIM, then the boom. Its light grows to LIGHT bright, LIGHT_RANGE.
	BALL_AHEAD = 0.7,
	SEED = 0.12,
	FULL = 1,
	SHELL = 1.7,
	SHELL_SEE_THROUGH = 0.45,
	SPIN = 2,
	SPIN_MORE = 6,
	SHIVER = 0.08,
	SHIVER_HZ = 23,
	NOTCHES = { 0.33, 0.66 },
	POP = 0.35,
	POP_SECONDS = 0.18,
	HUSH = 0.09,
	HUSH_SHRINK = 0.4,
	HUSH_DIM = 0.8,
	LIGHT = 0.4,
	LIGHT_RANGE = 18,
	-- The streaks of frost into the crystal: each STREAK_FLIGHT seconds from a ring STREAK_OUT studs round the aim (and
	-- STREAK_DEPTH either way along it), closing in slow at first (STREAK_POWER) as it whirls STREAK_TURN radians round
	-- it; one every STREAK_EVERY seconds (the first to the last), none launched that could not land by the boom.
	STREAK_FLIGHT = 0.3,
	STREAK_OUT = Vector2.new(2.4, 3.2),
	STREAK_DEPTH = 1.2,
	STREAK_POWER = 2,
	STREAK_TURN = 2.6,
	STREAK_EVERY = Vector2.new(0.07, 0.02),
	STREAK_SIZE = 0.2,
	-- A streak's and a shard's line behind it (a Trail): this long a life, this bright; a streak's this wide.
	STREAK_LIFE = 0.12,
	STREAK_BRIGHTNESS = 2.4,
	STREAK_WIDTH = 0.22,
	STREAKS = 48,
	-- The ray: its ribbons' widths (studs) at rest, inside to out (an Edge of deep blue under the body, VFX.md 68's
	-- value gap). It leaves the crystal NECK of its width and opens to all of it over NECK_REACH studs (at full width
	-- beside its own camera it was a pane over half the screen). It reaches its end in RAY_REACH, OVERSHOOT times as
	-- wide, settles over RAY_HOLD, then collapses over RAY_FADE, each ribbon GOES of the way through it (the band of light
	-- first, the core a hairline to the end).
	WIDTHS = table.freeze({
		RayGlow = 2.3,
		RayEdge = 1.75,
		RayBody = 1.55,
		RayCore = 0.6,
		RayStream = 1.3,
		RayMotes = 0.8,
	} :: { [string]: number }),
	GOES = table.freeze({
		RayGlow = 0.55,
		RayEdge = 0.8,
		RayBody = 0.85,
		RayCore = 1,
		RayStream = 0.6,
		RayMotes = 0.75,
	} :: { [string]: number }),
	NECK = 0.3,
	NECK_REACH = 9,
	RAY_REACH = 0.06,
	RAY_HOLD = 0.14,
	RAY_FADE = 0.36,
	OVERSHOOT = 1.5,
	RAYS = 12,
	RAY_LIGHT = 0.48,
	RAY_RANGE = 24,
	RAY_LIGHT_SECONDS = 0.3,
	-- What the ray leaves along its line: rings sliding down it over RING_SECONDS (the `Line` template's sliders: their
	-- speeds are set by its length), snow hanging in the air every WAKE_STEP studs (at most WAKE_MOST places), and frost
	-- thrown up off the floor under it where the floor is within ERUPT_BELOW studs.
	LINE = { Rings = NumberRange.new(5, 6), Sparkle = NumberRange.new(10, 12) } :: { [string]: NumberRange },
	LINE_SLIDERS = { "Rings", "Sparkle" },
	RING_SECONDS = 0.22,
	WAKE = { Snow = NumberRange.new(2, 3), Glint = NumberRange.new(0, 1), Mist = NumberRange.new(0, 1) },
	WAKE_STEP = 2.5,
	WAKE_MOST = 18,
	ERUPT_BELOW = 7,
	-- The boom's own light at the muzzle.
	MUZZLE_LIGHT = 0.59,
	MUZZLE_RANGE = 24,
	MUZZLE_LIGHT_SECONDS = 0.25,
	-- A light flash's reach grows this share as it goes out: it spreads as it dies, never a blink (VFX.md 68).
	LIGHT_SPREAD = 0.45,
	HIT_LIGHT = 0.43,
	HIT_RANGE = 15,
	HIT_LIGHT_SECONDS = 0.18,
	FREEZE_LIGHT = 0.45,
	FREEZE_RANGE = 21,
	SHATTER_LIGHT = 0.56,
	SHATTER_RANGE = 24,
	SHATTER_LIGHT_SECONDS = 0.35,
	-- The chilled bodies: the MOST_CHILLED nearest the camera within CHILL_RANGE studs carry mist and snow (both by the
	-- graphics scale), at their template's rates times how far each is chilled (at least CHILL_LEAST of them); the
	-- MOST_CASED nearest of the frozen ones are cased in ice.
	MOST_CHILLED = 16,
	CHILL_RANGE = 130,
	CHILL_LEAST = 0.35,
	MOST_CASED = 10,
	-- A case grows over this long as the body freezes, and its pieces fly this fast when it shatters (out, up) and
	-- fall, tumbling, gone by DEBRIS_LIFE (shrinking over its last DEBRIS_FADE); a thaw drops them where they are.
	CASE_GROW = 0.12,
	DEBRIS_OUT = 14,
	DEBRIS_UP = 16,
	DEBRIS_SPIN = 9,
	DEBRIS_GRAVITY = 70,
	DEBRIS_BOUNCE = 0.3,
	DEBRIS_LIFE = 1.3,
	DEBRIS_FADE = 0.35,
	DEBRIS = 48,
	SHATTER_PIECE = 0.6,
	FALL_LOOK = 12,
	-- A shard of ice flies from a shattered body to each it hits this fast, never longer than SHARD_MOST_SECONDS: the
	-- server deals the shatter as it sends it. At most SHARDS in the air.
	SHARD_SPEED = 110,
	SHARD_MOST_SECONDS = 0.14,
	SHARD_SIZE = Vector3.new(0.3, 0.3, 1.6),
	SHARDS = 24,
	-- A body's chest, over its feet, and its size, when its aim shape is not known.
	CHEST = 2.4,
	HEIGHT = 5,
	RADIUS = 1.2,
	-- A body parked out of this client's view sits this far off.
	PARKED_X = 50000,
	-- A shatter is remembered this long, so the kill and the server's shards (either first) draw it once.
	SHATTER_MEMORY = 1,
})

-- The pieces of the ice case, in the body's ground frame: where each sits as shares of the body's radius (X, Z) and
-- height (Y), its size the same way, and its tilt (degrees about X and Z). A block round the feet, shards up the shins,
-- a crag on the back, a chunk on a shoulder and one up the front.
local CASE = table.freeze({
	{ At = Vector3.new(0, 0.16, 0), Size = Vector3.new(1.7, 0.32, 1.5), Tilt = Vector2.new(0, 0) },
	{ At = Vector3.new(0.5, 0.38, 0.2), Size = Vector3.new(0.6, 0.34, 0.6), Tilt = Vector2.new(6, 16) },
	{ At = Vector3.new(-0.5, 0.34, -0.15), Size = Vector3.new(0.55, 0.3, 0.55), Tilt = Vector2.new(-8, -18) },
	{ At = Vector3.new(0.1, 0.48, -0.75), Size = Vector3.new(0.55, 0.42, 0.55), Tilt = Vector2.new(-28, 8) },
	{ At = Vector3.new(0.75, 0.72, 0), Size = Vector3.new(0.6, 0.3, 0.75), Tilt = Vector2.new(10, 32) },
	{ At = Vector3.new(-0.35, 0.4, 0.8), Size = Vector3.new(0.5, 0.44, 0.5), Tilt = Vector2.new(26, -12) },
})

type TFlash = { Light: PointLight, Part: BasePart, Age: number, Seconds: number, Brightness: number, Range: number }
-- A part carrying templates' emitters (each with its authored Rate, by template), and maybe a light or a streak.
type TCarrier = {
	Part: BasePart,
	Emitters: { [string]: { ParticleEmitter } },
	Rates: { [ParticleEmitter]: number },
	Light: PointLight?,
	Streak: Trail?,
}
-- One shot's ray: two sets of ribbons, the neck (from the crystal to Mid) and the rest (Mid to the end), between ends
-- in Terrain on one line from the muzzle as it is drawn now; what it goes through and ends in.
type TRay = {
	Start: Attachment,
	Mid: Attachment,
	End: Attachment,
	Muzzle: Attachment?,
	Near: { [string]: Beam },
	Far: { [string]: Beam },
	From: Vector3,
	Unit: Vector3,
	Length: number,
	Born: number,
	Passes: { number },
	NextPass: number,
	IsBody: boolean,
	Wall: Vector3?,
	IsClose: boolean,
	Width: number,
}
-- A shot charging on a character's gun: where its muzzle is drawn (and whether in first person), its crystal and what
-- rides it, its streaks in the air and when the next leaves, the steps taken.
type TStreak = { Part: BasePart, Trail: Trail, Angle: number, Out: number, Depth: number, Born: number }
type TCharge = {
	MuzzleOf: () -> (Attachment?, boolean),
	Seconds: number,
	Born: number,
	Core: BasePart,
	Shell: BasePart,
	Carrier: TCarrier,
	Streaks: { TStreak },
	NextStreakAt: number,
	Steps: number,
	PoppedAt: number,
	Spin: number,
	SpunAt: number,
	-- Its Charge template's rates and its shell's see-through as last written (written only when they change).
	Rate: number,
	ShellClear: number,
	Center: Vector3,
	Scale: number,
}
type TDebris = { Part: BasePart, Velocity: Vector3, Spin: Vector3, Age: number, Floor: number, Size: Vector3 }
-- A chilled body: how far it is chilled (0 to 1) until the enemy clock `Until`, frozen through until `FrozenUntil`,
-- its carrier and case while it has them, its frame and size this frame (from the ranking).
type TBody = {
	Entity: unknown,
	Level: number,
	Until: number,
	FrozenUntil: number,
	FrozenAt: number,
	Carrier: TCarrier?,
	Mode: string,
	Rate: number,
	Case: { BasePart }?,
	Ground: CFrame,
	Height: number,
	Radius: number,
	Chest: Vector3,
}
type TShard = {
	Part: BasePart,
	Carrier: TCarrier,
	From: Vector3,
	To: () -> Vector3?,
	Last: Vector3,
	Born: number,
	Seconds: number,
}

local kit = kitLayers.New({})
local rays: { TRay } = {}
local spareRays: { TRay } = {}
-- Each textured ribbon's repeat length along the ray (its template's), by name.
local neckTextures: { [string]: number } = {}
local charges: { [Model]: TCharge } = {}
-- Every streak in the air, all charges', for its cap.
local streaks: { TStreak } = {}
local spareStreaks: { BasePart } = {}
local spareBalls: { { Core: BasePart, Shell: BasePart, Carrier: TCarrier } } = {}
local flashes: { TFlash } = {}
local spentFlashes: { TFlash } = {}
local debris: { TDebris } = {}
local spareIce: { BasePart } = {}
local bodies: { [number]: TBody } = {}
local spareCarriers: { TCarrier } = {}
local shards: { TShard } = {}
local spareShards: { TShard } = {}
-- Where the bodies last frozen were, kept a moment past their death for the server's shards; and the shatters drawn.
local lastSeen: { [number]: { Chest: Vector3, Height: number, At: number } } = {}
local shattered: { [number]: number } = {}
local folder: Folder? = nil
local random = Random.new()
local lastStep = os.clock()
-- Scratch: the chilled bodies near enough this frame, nearest first, and how near.
local ranked: { TBody } = {}
local rankDistance: { [TBody]: number } = {}

local function isNearer(a: TBody, b: TBody): boolean
	return rankDistance[a] < rankDistance[b]
end

-- Whether `gun` shoots the Freeze Ray's rays: a shot through bodies (no blast, bolt, lob, flight or spell) whose marks
-- chill.
function freezeFx.IsFreeze(gun: TData.TGun): boolean
	if gun.ProjectileSpeed or gun.SplashRadius or gun.Stick or gun.Lob or gun.Spell or gun.Chain or gun.IsBeam then
		return false
	end
	for _, mark in gun.Marks or {} do
		if mark.Debuff == "Chill" then return true end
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
	made.Name = "FreezeRay"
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

local function neonPart(name: string, size: Vector3, color: Color3, seeThrough: number): BasePart
	local part = plainPart(name, size)
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = seeThrough
	return part
end

-- A piece of ice: the case round a frozen body, a chunk flung off it.
local function icePart(): BasePart
	local part = table.remove(spareIce)
	if part then return part end
	local made = plainPart("Ice", Vector3.one)
	made.Material = Enum.Material.SmoothPlastic
	made.Color = ICE_COLOR
	return made
end

local function dropIce(part: BasePart)
	part.Transparency = 1
	part.CFrame = CFrame.new(0, -10000, 0)
	spareIce[#spareIce + 1] = part
end

-- A light flashed at `at`, fading over `seconds`.
local function flash(at: Vector3, brightness: number, range: number, seconds: number)
	local lit = table.remove(spentFlashes)
	if not lit then
		local part = plainPart("FreezeFlash", Vector3.one * 0.2)
		part.Parent = parentFolder()
		lit = { Light = newLight(part, COLD_LIGHT), Part = part, Age = 0, Seconds = 0, Brightness = 0, Range = 0 }
	end
	local found = lit :: TFlash
	found.Part.CFrame = CFrame.new(at)
	found.Light.Range = range
	found.Light.Brightness = brightness
	found.Age, found.Seconds, found.Brightness, found.Range = 0, seconds, brightness, range
	flashes[#flashes + 1] = found
end

-- An unbroken line behind what flies, off until it flies. A Trail needs its two attachments set, so it is made here.
local function addStreak(part: BasePart, width: number, life: number, brightness: number): Trail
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
	streak.Color = STREAK_COLOR
	streak.Transparency = STREAK_FADE
	streak.WidthScale = STREAK_TAPER
	streak.LightEmission = 1
	streak.LightInfluence = 0
	streak.Brightness = brightness
	streak.Enabled = false
	streak.Parent = part
	return streak
end

-- A carrier of the templates `names` (off until lit), at `at` on `part` (+Y back along a flight, or up), with a light
-- or a streak.
local function newCarrier(part: BasePart, names: { string }, at: CFrame, light: boolean, streak: number?): TCarrier
	local found = templates()
	local emitters, rates = {}, {}
	for _, name in names do
		local list = {}
		emitters[name] = list
		local template = if found then found:FindFirstChild(name) else nil
		if not template or not template:IsA("Attachment") then continue end
		local copy = template:Clone()
		copy.CFrame = at
		for _, child in copy:GetChildren() do
			if not child:IsA("ParticleEmitter") then continue end
			child.Enabled = false
			list[#list + 1] = child
			rates[child] = child.Rate
		end
		copy.Parent = part
	end
	return {
		Part = part,
		Emitters = emitters,
		Rates = rates,
		Light = if light then newLight(part, COLD_LIGHT) else nil,
		Streak = if streak then addStreak(part, streak, Tune.STREAK_LIFE, Tune.STREAK_BRIGHTNESS) else nil,
	}
end

-- The emitters of template `name` on `carrier` on at their authored Rate times `rate`, or off at 0.
local function setRates(carrier: TCarrier, name: string, rate: number)
	for _, emitter in carrier.Emitters[name] or {} do
		emitter.Rate = (carrier.Rates[emitter] or 0) * rate
		emitter.Enabled = rate > 0
	end
end

local function setStreak(carrier: TCarrier, isOn: boolean)
	local streak = carrier.Streak
	if not streak then return end
	if isOn then streak:Clear() end
	streak.Enabled = isOn
end

local function floorUnder(at: Vector3): number
	local hit = sightCast(at + UP, -UP * Tune.FALL_LOOK, freezeFx.FloorParams)
	return if hit then hit.Position.Y else at.Y - Tune.FALL_LOOK
end

-- ============================== The shot ==============================

-- The boom out of the emitter as the charge is let go (+Y along the shot): a blue-white heart, long bars, fat frost
-- rings, frost sparks, cold air blasted back out of its sides, snow and mist, and a cold light.
function freezeFx.Muzzle(muzzle: Attachment, isClose: boolean)
	local frame = muzzle.WorldCFrame
	burst("Muzzle", Tune.MUZZLE, frame.Position, frame.LookVector, if isClose then Tune.CLOSE_SCALE else 1)
	flash(
		frame.Position + frame.LookVector * 0.8,
		Tune.MUZZLE_LIGHT * (if isClose then 0.5 else 1),
		Tune.MUZZLE_RANGE,
		Tune.MUZZLE_LIGHT_SECONDS
	)
	local onShot = freezeFx.OnShot
	if onShot then onShot(frame.Position) end
end

-- ============================== The charge ==============================

local function takeBall(): { Core: BasePart, Shell: BasePart, Carrier: TCarrier }
	local spare = table.remove(spareBalls)
	if spare then return spare end
	local core = neonPart("FreezeCharge", Vector3.one, CORE_COLOR, 1)
	local shell = neonPart("FreezeChargeShell", Vector3.one, ICE_DEEP, 1)
	-- What rides the crystal (its emitters, +Y along the aim, and its light) is on a part of its own: the core turns.
	local holder = plainPart("FreezeChargeCarrier", Vector3.one * 0.2)
	holder.Parent = parentFolder()
	local carrier = newCarrier(holder, { "Charge" }, CFrame.identity, true, nil)
	return { Core = core, Shell = shell, Carrier = carrier }
end

local function takeStreak(): (BasePart, Trail)
	local part = table.remove(spareStreaks)
	if part then return part, part:FindFirstChild("Streak") :: Trail end
	local made = neonPart("FreezeStreak", Vector3.one * Tune.STREAK_SIZE, CORE_COLOR, 1)
	return made, addStreak(made, Tune.STREAK_WIDTH, Tune.STREAK_LIFE, Tune.STREAK_BRIGHTNESS)
end

local function dropStreak(streak: TStreak)
	streak.Trail.Enabled = false
	streak.Part.Transparency = 1
	streak.Part.CFrame = CFrame.new(0, -10000, 0)
	spareStreaks[#spareStreaks + 1] = streak.Part
end

-- The charge on `owner` taken down: its crystal and streaks back to their pools.
local function endCharge(owner: Model)
	local charge = charges[owner]
	if not charge then return end
	charges[owner] = nil
	local onChargeEnd = freezeFx.OnChargeEnd
	if onChargeEnd then onChargeEnd(owner) end
	for _, streak in charge.Streaks do
		dropStreak(streak)
		local index = table.find(streaks, streak)
		if index then table.remove(streaks, index) end
	end
	setRates(charge.Carrier, "Charge", 0)
	local light = charge.Carrier.Light
	if light then light.Brightness = 0 end
	charge.Core.Transparency = 1
	charge.Shell.Transparency = 1
	charge.Core.CFrame = CFrame.new(0, -10000, 0)
	charge.Shell.CFrame = CFrame.new(0, -10000, 0)
	spareBalls[#spareBalls + 1] = { Core = charge.Core, Shell = charge.Shell, Carrier = charge.Carrier }
end

-- `owner`'s shot begins to charge for `seconds`, drawn at the muzzle `muzzleOf` hands back each frame (and whether that
-- is first person's): WeaponController's own, or another character's on its word (Weapons.Charging).
function freezeFx.Charge(owner: Model, muzzleOf: () -> (Attachment?, boolean), seconds: number)
	endCharge(owner)
	local ball = takeBall()
	ball.Core.Parent = parentFolder()
	ball.Shell.Parent = parentFolder()
	ball.Core.Transparency = 0
	local now = os.clock()
	charges[owner] = {
		MuzzleOf = muzzleOf,
		Seconds = seconds,
		Born = now,
		Core = ball.Core,
		Shell = ball.Shell,
		Carrier = ball.Carrier,
		Streaks = {},
		NextStreakAt = now,
		Steps = 0,
		PoppedAt = -math.huge,
		Spin = 0,
		SpunAt = now,
		Rate = -1,
		ShellClear = -1,
		Center = Vector3.zero,
		Scale = 1,
	}
	local onCharge = freezeFx.OnCharge
	local muzzle = muzzleOf()
	local part = if muzzle then muzzle.Parent else nil
	if onCharge and part and part:IsA("BasePart") then onCharge(owner, part) end
end

-- `owner`'s charge given up before it fired: the crystal bursts into a puff of frost.
function freezeFx.Fizzle(owner: Model)
	local charge = charges[owner]
	if not charge then return end
	local center = charge.Center
	endCharge(owner)
	-- Seen and heard once drawn a frame (its first is placed by Step): one given up before then showed nothing.
	if center == Vector3.zero then return end
	burst("Fizzle", Tune.FIZZLE, center, UP, charge.Scale)
	local onFizzle = freezeFx.OnFizzle
	if onFizzle then onFizzle(center) end
end

-- One charge this frame: the crystal swelling and spinning in front of the muzzle, the streaks flying into it, its
-- steps, its breath held before the boom. False once its muzzle is gone.
local function stepCharge(charge: TCharge, now: number, rateScale: number): boolean
	local muzzle, isClose = charge.MuzzleOf()
	if not muzzle or not muzzle.Parent then return false end
	local scale = if isClose then Tune.CLOSE_CHARGE else 1
	local frame = muzzle.WorldCFrame
	local look = frame.LookVector
	local age = now - charge.Born
	local share = math.clamp(age / charge.Seconds, 0, 1)
	local center = frame.Position + look * Tune.BALL_AHEAD * scale
	charge.Center, charge.Scale = center, scale

	-- Its steps: a frost ring across the aim, the crystal jumping.
	local step = charge.Steps + 1
	if Tune.NOTCHES[step] and share >= Tune.NOTCHES[step] then
		charge.Steps = step
		charge.PoppedAt = now
		burst("Notch", Tune.NOTCH, center, look, scale * (0.55 + 0.2 * step))
	end

	local size = (Tune.SEED + (Tune.FULL - Tune.SEED) * share ^ 0.7) * scale
	local pop = math.clamp(1 - (now - charge.PoppedAt) / Tune.POP_SECONDS, 0, 1)
	size *= 1 + Tune.POP * pop * pop
	local hush = math.clamp((age - (charge.Seconds - Tune.HUSH)) / Tune.HUSH, 0, 1)
	size *= 1 - Tune.HUSH_SHRINK * hush
	local shiver = Tune.SHIVER * share * size * math.sin(now * Tune.SHIVER_HZ * 2 * math.pi)
	local dt = now - charge.SpunAt
	charge.SpunAt = now
	charge.Spin += dt * Tune.SPIN * (1 + (Tune.SPIN_MORE - 1) * share)
	local turned = CFrame.lookAt(center, center + look)
		* CFrame.new(shiver, shiver * 0.6, 0)
		* CFrame.Angles(charge.Spin * 0.7, charge.Spin * 0.4, charge.Spin)
	charge.Core.Size = Vector3.one * size
	charge.Core.CFrame = turned * CFrame.Angles(math.pi / 4, math.pi / 4, 0)
	charge.Shell.Size = Vector3.one * size * Tune.SHELL
	charge.Shell.CFrame = turned
	local shellClear = Tune.SHELL_SEE_THROUGH + (1 - Tune.SHELL_SEE_THROUGH) * hush * 0.6
	if shellClear ~= charge.ShellClear then
		charge.ShellClear = shellClear
		charge.Shell.Transparency = shellClear
	end
	local light = charge.Carrier.Light
	if light then
		light.Brightness = Tune.LIGHT * share * (1 - Tune.HUSH_DIM * hush) * (if isClose then 0.5 else 1)
		light.Range = Tune.LIGHT_RANGE * (0.67 + 0.33 * share)
	end
	-- Its emitters' rates in fifths of the charge, written only when they step.
	local rate = math.round((0.3 + 0.7 * share) * (1 - hush) * 5) / 5 * rateScale
	if rate ~= charge.Rate then
		charge.Rate = rate
		setRates(charge.Carrier, "Charge", rate)
	end
	local basis = CFrame.lookAt(center, center + look)
	-- +Y along the aim.
	charge.Carrier.Part.CFrame = basis * CFrame.Angles(-math.pi / 2, 0, 0)

	-- The streaks: launched faster and faster, none that could not land by the boom, each closing in on the crystal
	-- as it whirls round it.
	if now >= charge.NextStreakAt and age + Tune.STREAK_FLIGHT <= charge.Seconds and #streaks < Tune.STREAKS then
		local every = Tune.STREAK_EVERY
		charge.NextStreakAt = now + every.X + (every.Y - every.X) * share
		local part, trail = takeStreak()
		part.Transparency = 0
		part.Parent = parentFolder()
		local streak = {
			Part = part,
			Trail = trail,
			Angle = random:NextNumber(0, 2 * math.pi),
			Out = random:NextNumber(Tune.STREAK_OUT.X, Tune.STREAK_OUT.Y),
			Depth = random:NextNumber(-Tune.STREAK_DEPTH, Tune.STREAK_DEPTH),
			Born = now,
		}
		charge.Streaks[#charge.Streaks + 1] = streak
		streaks[#streaks + 1] = streak
		trail:Clear()
		trail.Enabled = true
	end
	for index = #charge.Streaks, 1, -1 do
		local streak = charge.Streaks[index]
		local t = math.clamp((now - streak.Born) / Tune.STREAK_FLIGHT, 0, 1)
		if t >= 1 then
			dropStreak(streak)
			table.remove(charge.Streaks, index)
			table.remove(streaks, table.find(streaks, streak) :: number)
			continue
		end
		local left = (1 - t) ^ Tune.STREAK_POWER
		local angle = streak.Angle + Tune.STREAK_TURN * t
		local point = basis:PointToWorldSpace(
			Vector3.new(math.cos(angle) * streak.Out * left, math.sin(angle) * streak.Out * left, -streak.Depth * left)
				* scale
		)
		streak.Part.Size = Vector3.one * Tune.STREAK_SIZE * scale * (0.5 + left)
		streak.Part.CFrame = CFrame.new(point) * basis.Rotation
	end
	return true
end

-- ============================== The ray ==============================

-- A neck's ribbons hold the strength their template starts at: a template fades out at its far end (the ray's tip), and
-- a neck faded that way left a gap where it meets the rest.
local function cloneRibbons(found: Instance, a0: Attachment, a1: Attachment, isNeck: boolean): { [string]: Beam }
	local ribbons = {}
	for name in Tune.WIDTHS do
		local template = found:FindFirstChild(name)
		if not template or not template:IsA("Beam") then continue end
		local ribbon = template:Clone()
		if isNeck then
			ribbon.Transparency = NumberSequence.new(template.Transparency.Keypoints[1].Value)
			if template.Texture ~= "" and template.TextureMode == Enum.TextureMode.Wrap then
				neckTextures[name] = template.TextureLength
			end
		end
		ribbon.Attachment0 = a0
		ribbon.Attachment1 = a1
		ribbon.Enabled = false
		ribbon.Parent = Workspace.Terrain
		ribbons[name] = ribbon
	end
	return ribbons
end

local function newRay(): TRay?
	local found = templates()
	if not found or not found:FindFirstChildOfClass("Beam") then return nil end
	local a0, mid, a1 = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name = "FreezeRayStart"
	mid.Name = "FreezeRayMid"
	a1.Name = "FreezeRayEnd"
	a0.Parent = Workspace.Terrain
	mid.Parent = Workspace.Terrain
	a1.Parent = Workspace.Terrain
	return {
		Start = a0,
		Mid = mid,
		End = a1,
		Muzzle = nil,
		Near = cloneRibbons(found, a0, mid, true),
		Far = cloneRibbons(found, mid, a1, false),
		From = Vector3.zero,
		Unit = -Vector3.zAxis,
		Length = 0,
		Born = 0,
		Passes = {},
		NextPass = 1,
		IsBody = false,
		Wall = nil,
		IsClose = false,
		Width = 1,
	}
end

local function releaseRay(ray: TRay)
	for _, ribbon in ray.Near do
		ribbon.Enabled = false
	end
	for _, ribbon in ray.Far do
		ribbon.Enabled = false
	end
	ray.Muzzle = nil
	spareRays[#spareRays + 1] = ray
end

-- The frost the ray leaves along its line as it fires (`from` along `unit` for `length` studs): square rings of frost
-- sliding down it from the emitter, snow left hanging in the air all along it, and frost thrown up off the floor under
-- it.
local function wake(from: Vector3, unit: Vector3, length: number, isClose: boolean)
	local found = templates()
	if found and found:FindFirstChild("Line") then
		local layers = kitLayers.PlaceSized(kit, "Line", if isClose then Tune.CLOSE_SCALE else 1, from, unit)
		-- Thrown at speeds that spread them down the whole ray in their life, the fastest reaching its end.
		local reach = length / Tune.RING_SECONDS
		for _, name in Tune.LINE_SLIDERS do
			local emitter = layers.Emitters[name]
			if emitter then emitter.Speed = NumberRange.new(reach * 0.15, reach) end
		end
		for layer, range in Tune.LINE do
			emit(layers, layer, roll(range))
		end
	end
	local points = math.min(math.floor(length / Tune.WAKE_STEP), Tune.WAKE_MOST)
	if points <= 0 then return end
	local step = length / (points + 1)
	for index = 1, points do
		local at = from + unit * (step * index)
		burst("Wake", Tune.WAKE, at, UP)
		-- Every other place, the floor under it if it is near.
		if index % 2 == 0 then
			local floor = sightCast(at, -UP * Tune.ERUPT_BELOW, freezeFx.FloorParams)
			if floor then burst("Erupt", Tune.ERUPT, floor.Position + UP * 0.05, UP) end
		end
	end
end

-- `owner`'s shot (nil: a shot no character's charge waits on) as a ray from `muzzle` (the gun as it is drawn; `from`
-- when there is none) to where the shot stops, `to`: through the bodies at `passes`, then into a body (`isBody`), onto
-- `wall`, or nowhere. Its charge ends in it. It shoots out to its end in a blink, fat, cracking on each body it goes
-- through, holds a moment and collapses, its band of light first and its core last.
function freezeFx.Shot(
	owner: Model?,
	muzzle: Attachment?,
	from: Vector3,
	to: Vector3,
	wall: RaycastResult?,
	passes: { Vector3 }?,
	isBody: boolean,
	isClose: boolean
): boolean
	if owner then endCharge(owner) end
	local offset = to - from
	local length = offset.Magnitude
	if length < 0.05 then return true end
	if #rays >= Tune.RAYS then releaseRay(table.remove(rays, 1) :: TRay) end
	local ray = table.remove(spareRays) or newRay()
	if not ray then return false end

	local unit = offset / length
	-- The near end follows the muzzle each frame, so the ray leaves the emitter wherever the gun is drawn. It is
	-- never parented to the gun: a held tool is in its holder's character, which keeps nothing of ours.
	ray.Muzzle = muzzle
	ray.Start.WorldPosition = if muzzle then muzzle.WorldPosition else from
	ray.Mid.WorldPosition = from
	ray.End.WorldPosition = from
	ray.From, ray.Unit, ray.Length = from, unit, length
	ray.Born = os.clock()
	ray.IsBody = isBody
	ray.Wall = if wall then wall.Normal else nil
	ray.IsClose = isClose
	ray.Width = if isClose then Tune.CLOSE_WIDTH else 1
	table.clear(ray.Passes)
	for _, point in passes or {} do
		ray.Passes[#ray.Passes + 1] = (point - from):Dot(unit)
	end
	table.sort(ray.Passes)
	ray.NextPass = 1
	rays[#rays + 1] = ray
	wake(from, unit, length, isClose)
	flash(from + unit * math.min(length * 0.5, 14), Tune.RAY_LIGHT, Tune.RAY_RANGE, Tune.RAY_LIGHT_SECONDS)
	return true
end

-- The ray cracking on what it hit at `at` (+Y back out of it): a pass through a body, its end in one, or on a wall or
-- the floor, where it leaves frost.
local function crack(ray: TRay, at: Vector3, isPass: boolean)
	local back = -ray.Unit
	local size = if ray.IsClose then 0.7 else 1.2
	burst("Hit", if isPass then Tune.PASS else Tune.HIT, at, back, size)
	flash(at + back * 0.5, Tune.HIT_LIGHT * (if isPass then 0.6 else 1), Tune.HIT_RANGE, Tune.HIT_LIGHT_SECONDS)
	local normal = ray.Wall
	if not isPass and normal then burst("Splat", Tune.SPLAT, at + normal * 0.05, normal, 1.4) end
	local onHit = freezeFx.OnHit
	if onHit then onHit(at, isPass or ray.IsBody) end
end

-- How wide each ribbon of a ray `age` seconds old is (shares of its rest width): punched out as it lands, settling,
-- then collapsing as its square, each ribbon GOES of the way through the collapse.
local function widthOf(name: string, age: number): number
	if age < Tune.RAY_REACH then return Tune.OVERSHOOT end
	local held = age - Tune.RAY_REACH
	if held < Tune.RAY_HOLD then return Tune.OVERSHOOT + (1 - Tune.OVERSHOOT) * held / Tune.RAY_HOLD end
	local goes = Tune.GOES[name] or 1
	local left = 1 - (held - Tune.RAY_HOLD) / (Tune.RAY_FADE * goes)
	if left <= 0 then return 0 end
	return left * left
end

-- One ray this frame: its end shooting out (eased), the cracks it has reached, its neck and its widths. False once it
-- is gone.
local function stepRay(ray: TRay, now: number): boolean
	local age = now - ray.Born
	if age >= Tune.RAY_REACH + Tune.RAY_HOLD + Tune.RAY_FADE then
		releaseRay(ray)
		return false
	end
	local reach = math.clamp(age / Tune.RAY_REACH, 0, 1)
	reach = 1 - (1 - reach) * (1 - reach)
	local tip = ray.Length * reach
	while ray.NextPass <= #ray.Passes and ray.Passes[ray.NextPass] <= tip do
		local along = ray.Passes[ray.NextPass]
		ray.NextPass += 1
		if along > 0 and along < ray.Length - 0.5 then crack(ray, ray.From + ray.Unit * along, true) end
	end
	if reach >= 1 and ray.NextPass <= #ray.Passes + 1 then
		ray.NextPass = #ray.Passes + 2
		if ray.IsBody or ray.Wall then crack(ray, ray.From + ray.Unit * ray.Length, false) end
	end
	local muzzle = ray.Muzzle
	local start = if muzzle and muzzle.Parent then muzzle.WorldPosition else ray.From
	-- The whole ray runs from the muzzle as it is now to where the shot stopped, so it stays on the gun and pivots about
	-- its end: a neck following the muzzle onto a rest left where the shot was fired met it at a corner.
	local stop = ray.From + ray.Unit * ray.Length
	local offset = stop - start
	local span = offset.Magnitude
	local way = if span > 1e-3 then offset / span else ray.Unit
	local shown = span * reach
	local neck = math.min(Tune.NECK_REACH * (if ray.IsClose then 0.6 else 1), span * 0.4, shown)
	ray.Start.WorldPosition = start
	ray.Mid.WorldPosition = start + way * neck
	ray.End.WorldPosition = start + way * shown

	-- The neck and the rest are cloned from the same templates, so they share names.
	for name, ribbon in ray.Near do
		local far = ray.Far[name]
		local full = Tune.WIDTHS[name] * ray.Width * widthOf(name, age)
		ribbon.Width0 = full * Tune.NECK
		ribbon.Width1 = full
		far.Width0 = full
		far.Width1 = full
		-- A textured neck ends on a whole repeat of its texture, so the pattern runs on into the rest unbroken.
		local repeatLength = neckTextures[name]
		if repeatLength and neck > 0.05 then
			local fitted = neck / math.max(1, math.round(neck / repeatLength))
			if math.abs(ribbon.TextureLength - fitted) > 1e-3 then ribbon.TextureLength = fitted end
		end
		local isOn = full > 0.005
		if ribbon.Enabled ~= isOn then
			ribbon.Enabled = isOn
			far.Enabled = isOn
		end
	end
	return true
end

-- ============================== Chilled bodies ==============================

-- The ground frame of the body `entity` now, nil when it is gone; and whether it is parked off this client's view.
local function hostFrame(entity: any): (CFrame?, boolean)
	if not EnemyWorld:contains(entity) or not EnemyWorld:has(entity, Tags.Enemy) then return nil, false end
	local frame = EnemyWorld:get(entity, Components.CFrame)
	if not frame then return nil, false end
	if math.abs(frame.Position.X) > Tune.PARKED_X then return nil, true end
	return frame, false
end

-- A body's chest over its feet, its height and its radius.
local function shapeOf(entity: any): (number, number, number)
	local aim = EnemyWorld:get(entity, Components.AimShape)
	if not aim then return Tune.CHEST, Tune.HEIGHT, Tune.RADIUS end
	return aim.x, aim.y, aim.z
end

-- `instanceId` is chilled `share` of the way through until `untilAt` on the enemy clock, or frozen through until then
-- (`isThrough`, brittle): DebuffsController's or RangeController's word.
function freezeFx.Chilled(instanceId: number, share: number, untilAt: number, isThrough: boolean, enemyNow: number)
	local entity = EnemyWorldRef:Search(instanceId)
	if not entity then return end
	local body = bodies[instanceId]
	if not body then
		local chest, height, radius = shapeOf(entity)
		local ground = hostFrame(entity) or CFrame.identity
		body = {
			Entity = entity,
			Level = 0,
			Until = 0,
			FrozenUntil = 0,
			FrozenAt = 0,
			Carrier = nil,
			Mode = "",
			Rate = -1,
			Case = nil,
			Ground = ground,
			Height = height,
			Radius = radius,
			Chest = ground.Position + UP * chest,
		}
		bodies[instanceId] = body
	end
	local found = body :: TBody
	found.Entity = entity
	if not isThrough then
		-- After a freeze the chill builds again from nothing (DebuffsService's respite).
		found.Level = share
		found.Until = math.max(found.Until, untilAt)
		return
	end
	local isNew = enemyNow >= found.FrozenUntil
	found.FrozenUntil = untilAt
	found.Level = 1
	found.Until = untilAt
	if not isNew then return end
	found.FrozenAt = os.clock()
	local ground = hostFrame(entity)
	if not ground then return end
	local feet = ground.Position + UP * 0.2
	burst("Freeze", Tune.FREEZE, feet, UP, math.clamp(found.Height / Tune.HEIGHT, 0.7, 1.6))
	flash(feet + UP * found.Height * 0.5, Tune.FREEZE_LIGHT, Tune.FREEZE_RANGE, Tune.HIT_LIGHT_SECONDS * 1.4)
	local onFreeze = freezeFx.OnFreeze
	if onFreeze then onFreeze(feet) end
end

-- Whether `instanceId` is frozen through now (brittle): killed now, it shatters.
function freezeFx.IsFrozen(instanceId: number, enemyNow: number): boolean
	local body = bodies[instanceId]
	return body ~= nil and enemyNow < body.FrozenUntil
end

local function newBodyCarrier(): TCarrier
	local part = plainPart("FreezeChill", Vector3.one * 0.2)
	part.Parent = parentFolder()
	return newCarrier(part, { "Chill", "Frozen" }, CFrame.identity, false, nil)
end

local function dropCarrier(body: TBody)
	local carrier = body.Carrier
	if not carrier then return end
	body.Carrier = nil
	body.Mode = ""
	body.Rate = -1
	setRates(carrier, "Chill", 0)
	setRates(carrier, "Frozen", 0)
	spareCarriers[#spareCarriers + 1] = carrier
end

-- A piece of ice let go where it is, thrown `velocity`, tumbling and falling, gone after DEBRIS_LIFE.
local function fling(part: BasePart, velocity: Vector3)
	if #debris >= Tune.DEBRIS then
		local oldest = table.remove(debris, 1) :: TDebris
		dropIce(oldest.Part)
	end
	debris[#debris + 1] = {
		Part = part,
		Velocity = velocity,
		Spin = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1)).Unit
			* Tune.DEBRIS_SPIN,
		Age = 0,
		Floor = floorUnder(part.Position),
		Size = part.Size,
	}
end

-- The body's case let go: thrown off it when it shatters at `center`, dropped where it is when it thaws.
local function dropCase(body: TBody, center: Vector3?)
	local case = body.Case
	if not case then return end
	body.Case = nil
	for _, part in case do
		local velocity = Vector3.new(random:NextNumber(-2, 2), random:NextNumber(0, 3), random:NextNumber(-2, 2))
		if center then
			local away = part.Position - center
			away = Vector3.new(away.X, 0, away.Z)
			away = if away.Magnitude > 1e-3 then away.Unit else Vector3.xAxis
			velocity = away * Tune.DEBRIS_OUT * random:NextNumber(0.6, 1.2)
				+ UP * Tune.DEBRIS_UP * random:NextNumber(0.6, 1.2)
			-- Burst, the case comes off in pieces smaller than it was whole.
			part.Size *= Tune.SHATTER_PIECE
		end
		fling(part, velocity)
	end
end

-- The case's pieces where the body stands now, grown `grow` of the way.
local function placeCase(body: TBody, grow: number)
	local case = body.Case
	if not case then return end
	local r, h = body.Radius, body.Height
	for index, piece in CASE do
		local part = case[index]
		local at = piece.At
		local size = piece.Size
		local full = Vector3.new(size.X * r, size.Y * h, size.Z * r)
		local grown = full * (0.3 + 0.7 * grow)
		if part.Size ~= grown then part.Size = grown end
		part.CFrame = body.Ground
			* CFrame.new(at.X * r, at.Y * h - full.Y * (1 - grow) * 0.3, at.Z * r)
			* CFrame.Angles(math.rad(piece.Tilt.X), 0, math.rad(piece.Tilt.Y))
	end
end

local function newCase(): { BasePart }
	local case = table.create(#CASE)
	for index = 1, #CASE do
		local part = icePart()
		-- The block round the feet a shade deeper, so it reads as a block and not a glow.
		part.Color = if index == 1 then ICE_DEEP else ICE_COLOR
		part.Transparency = 0.3
		part.Parent = parentFolder()
		case[index] = part
	end
	return case
end

-- The chilled bodies: the nearest to the camera carry mist and snow by how far they are chilled, or glints and steam
-- frozen, the nearest frozen cased in ice; the rest, and those thawed, give theirs back.
local function stepBodies(enemyNow: number, now: number, rateScale: number)
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local range = Tune.CHILL_RANGE * rateScale
	table.clear(ranked)
	for instanceId, body in bodies do
		local isChilled = enemyNow < body.Until or enemyNow < body.FrozenUntil
		local ground, isParked = hostFrame(body.Entity)
		if not ground or not isChilled then
			-- Thawed where it stands: the ice cracks off.
			if ground and body.FrozenUntil > 0 and enemyNow >= body.FrozenUntil and body.Case then
				burst("Thaw", Tune.THAW, body.Chest, UP)
				local onThaw = freezeFx.OnThaw
				if onThaw then onThaw(body.Chest) end
			end
			dropCase(body, nil)
			dropCarrier(body)
			if isParked then continue end
			bodies[instanceId] = nil
			continue
		end
		local chest = shapeOf(body.Entity)
		body.Ground = ground
		body.Chest = ground.Position + UP * chest
		if enemyNow < body.FrozenUntil then
			local seen = lastSeen[instanceId]
			if seen then
				seen.Chest, seen.At = body.Chest, now
			else
				lastSeen[instanceId] = { Chest = body.Chest, Height = body.Height, At = now }
			end
		end
		local distance = (body.Chest - eye).Magnitude
		if distance > range then
			dropCase(body, nil)
			dropCarrier(body)
			continue
		end
		rankDistance[body] = distance
		ranked[#ranked + 1] = body
	end
	table.sort(ranked, isNearer)

	local most = math.max(1, math.round(Tune.MOST_CHILLED * rateScale))
	local cases = math.max(1, math.round(Tune.MOST_CASED * rateScale))
	local cased = 0
	for index, body in ranked do
		if index > most then
			dropCase(body, nil)
			dropCarrier(body)
			continue
		end
		local isFrozen = enemyNow < body.FrozenUntil
		local carrier = body.Carrier or table.remove(spareCarriers) or newBodyCarrier()
		body.Carrier = carrier
		carrier.Part.CFrame = CFrame.new(body.Chest)
		local mode = if isFrozen then "Frozen" else "Chill"
		local rate = if isFrozen
			then 1
			else math.round((Tune.CHILL_LEAST + (1 - Tune.CHILL_LEAST) * body.Level) * 10) / 10
		if mode ~= body.Mode or rate ~= body.Rate then
			setRates(carrier, if isFrozen then "Chill" else "Frozen", 0)
			setRates(carrier, mode, rate * rateScale)
			body.Mode, body.Rate = mode, rate
		end
		if isFrozen and cased < cases then
			cased += 1
			if not body.Case then body.Case = newCase() end
			placeCase(body, math.clamp((now - body.FrozenAt) / Tune.CASE_GROW, 0, 1))
		elseif body.Case then
			dropCase(body, nil)
		end
	end
	table.clear(rankDistance)
end

-- ============================== Shatters ==============================

-- The body `instanceId` killed frozen (EnemiesController and RangeController ask IsFrozen first): it bursts into ice at
-- its chest, its case flung off in pieces, frost left on the floor under it. Drawn once, whichever comes first, the
-- kill or the server's shards.
function freezeFx.Shatter(instanceId: number)
	local now = os.clock()
	if shattered[instanceId] and now - shattered[instanceId] < Tune.SHATTER_MEMORY then return end
	local body = bodies[instanceId]
	local seen = lastSeen[instanceId]
	local chest, height
	if body then
		chest, height = body.Chest, body.Height
	elseif seen then
		chest, height = seen.Chest, seen.Height
	else
		return
	end
	shattered[instanceId] = now

	local size = math.clamp(height / Tune.HEIGHT, 0.7, 1.6)
	burst("Shatter", Tune.SHATTER, chest, UP, size)
	local floor = floorUnder(chest)
	if chest.Y - floor < height then burst("Rime", Tune.RIME, Vector3.new(chest.X, floor + 0.05, chest.Z), UP, size) end
	flash(chest, Tune.SHATTER_LIGHT, Tune.SHATTER_RANGE, Tune.SHATTER_LIGHT_SECONDS)
	if body then
		-- Never cased (far, or one of many): it still comes apart in ice.
		if not body.Case then
			body.Case = newCase()
			body.FrozenAt = now - Tune.CASE_GROW
			placeCase(body, 1)
		end
		dropCase(body, chest)
		dropCarrier(body)
		bodies[instanceId] = nil
	end
	local onShatter = freezeFx.OnShatter
	if onShatter then onShatter(chest) end
end

local function newShard(): TShard
	local part = neonPart("FreezeShard", Tune.SHARD_SIZE, CORE_COLOR, 1)
	local tail = CFrame.fromMatrix(Vector3.new(0, 0, Tune.SHARD_SIZE.Z * 0.3), Vector3.xAxis, Vector3.zAxis)
	local carrier = newCarrier(part, { "Shard" }, tail, false, 0.3)
	return {
		Part = part,
		Carrier = carrier,
		From = Vector3.zero,
		To = function()
			return nil
		end,
		Last = Vector3.zero,
		Born = 0,
		Seconds = 0,
	}
end

-- A shatter from `fromId` into each of `toIds` (Enemies.DebuffBurst with the Chill's number): it shatters if it has not
-- yet, and a shard of ice flies from it into each, cracking on it.
function freezeFx.Shards(fromId: number, toIds: { number })
	freezeFx.Shatter(fromId)
	local fromEntity = EnemyWorldRef:Search(fromId)
	local seen = lastSeen[fromId]
	local from: Vector3? = nil
	if fromEntity then
		local ground = hostFrame(fromEntity)
		if ground then from = ground.Position + UP * (shapeOf(fromEntity)) end
	end
	if not from and seen then from = seen.Chest end

	for _, toId in toIds do
		local toEntity = EnemyWorldRef:Search(toId)
		if not toEntity then continue end
		local target = toEntity
		local function toPoint(): Vector3?
			local ground = hostFrame(target)
			if not ground then return nil end
			return ground.Position + UP * (shapeOf(target))
		end
		local to = toPoint()
		if not to then continue end
		local start = from or to
		if #shards >= Tune.SHARDS or (start - to).Magnitude < 0.5 then
			burst("Hit", Tune.HIT, to, UP, 0.8)
			continue
		end
		local shard = table.remove(spareShards) or newShard()
		shard.From, shard.To, shard.Last = start, toPoint, to
		shard.Born = os.clock()
		shard.Seconds = math.min((start - to).Magnitude / Tune.SHARD_SPEED, Tune.SHARD_MOST_SECONDS)
		shard.Part.Transparency = 0
		shard.Part.CFrame = CFrame.lookAt(start, to)
		shard.Part.Parent = parentFolder()
		setRates(shard.Carrier, "Shard", 1)
		setStreak(shard.Carrier, true)
		shards[#shards + 1] = shard
		local onShard = freezeFx.OnShard
		if onShard then onShard(to, shard.Seconds) end
	end
end

local function stepShard(shard: TShard, now: number): boolean
	local to = shard.To() or shard.Last
	shard.Last = to
	local share = math.clamp((now - shard.Born) / math.max(shard.Seconds, 1e-3), 0, 1)
	if share >= 1 then
		local way = to - shard.From
		local back = if way.Magnitude > 1e-3 then -way.Unit else UP
		burst("Hit", Tune.HIT, to, back, 0.8)
		flash(to, Tune.HIT_LIGHT * 0.7, Tune.HIT_RANGE, Tune.HIT_LIGHT_SECONDS)
		setRates(shard.Carrier, "Shard", 0)
		setStreak(shard.Carrier, false)
		shard.Part.Transparency = 1
		shard.Part.CFrame = CFrame.new(0, -10000, 0)
		spareShards[#spareShards + 1] = shard
		return false
	end
	local at = shard.From:Lerp(to, share)
	if (to - at).Magnitude > 1e-3 then shard.Part.CFrame = CFrame.lookAt(at, to) end
	return true
end

local function stepDebris(piece: TDebris, dt: number): boolean
	piece.Age += dt
	if piece.Age >= Tune.DEBRIS_LIFE then
		dropIce(piece.Part)
		return false
	end
	piece.Velocity -= UP * Tune.DEBRIS_GRAVITY * dt
	local frame = piece.Part.CFrame
	local at = frame.Position + piece.Velocity * dt
	local half = piece.Size.Y * 0.35
	if at.Y - half < piece.Floor then
		at = Vector3.new(at.X, piece.Floor + half, at.Z)
		-- One bounce, then it slides to a stop on the floor.
		piece.Velocity =
			Vector3.new(piece.Velocity.X * 0.5, -piece.Velocity.Y * Tune.DEBRIS_BOUNCE, piece.Velocity.Z * 0.5)
		if math.abs(piece.Velocity.Y) < 2 then
			piece.Velocity = Vector3.new(piece.Velocity.X * 0.6, 0, piece.Velocity.Z * 0.6)
		end
		piece.Spin *= 0.5
	end
	local spin = piece.Spin * dt
	local left = Tune.DEBRIS_LIFE - piece.Age
	if left < Tune.DEBRIS_FADE then piece.Part.Size = piece.Size * math.max(left / Tune.DEBRIS_FADE, 0.05) end
	piece.Part.CFrame = CFrame.new(at) * CFrame.Angles(spin.X, spin.Y, spin.Z) * frame.Rotation
	return true
end

-- ============================== Each frame ==============================

-- Each frame, after everything shot that frame. `enemyNow` is the enemy clock the chills run on.
function freezeFx.Step(enemyNow: number)
	local now = os.clock()
	local dt = math.min(now - lastStep, 0.1)
	lastStep = now
	local rateScale = GraphicsQualityController.Scale()
	for owner, charge in charges do
		if not stepCharge(charge, now, rateScale) then endCharge(owner) end
	end
	for index = #rays, 1, -1 do
		if stepRay(rays[index], now) then continue end
		table.remove(rays, index)
	end
	if next(bodies) ~= nil then stepBodies(enemyNow, now, rateScale) end
	for index = #shards, 1, -1 do
		if stepShard(shards[index], now) then continue end
		shards[index] = shards[#shards]
		shards[#shards] = nil
	end
	for index = #debris, 1, -1 do
		if stepDebris(debris[index], dt) then continue end
		table.remove(debris, index)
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
	for instanceId, seen in lastSeen do
		if now - seen.At > Tune.SHATTER_MEMORY then lastSeen[instanceId] = nil end
	end
	for instanceId, at in shattered do
		if now - at > Tune.SHATTER_MEMORY then shattered[instanceId] = nil end
	end
	kitLayers.EndFrame(kit)
end

-- A new run: every charge, ray, chilled body, case, shard and piece of ice out goes, drawing nothing.
function freezeFx.Clear()
	for _, ray in rays do
		releaseRay(ray)
	end
	table.clear(rays)
	for owner in charges do
		endCharge(owner)
	end
	for _, body in bodies do
		local case = body.Case
		body.Case = nil
		for _, part in case or {} do
			dropIce(part)
		end
		dropCarrier(body)
	end
	table.clear(bodies)
	for _, shard in shards do
		setRates(shard.Carrier, "Shard", 0)
		setStreak(shard.Carrier, false)
		shard.Part.Transparency = 1
		spareShards[#spareShards + 1] = shard
	end
	table.clear(shards)
	for _, piece in debris do
		dropIce(piece.Part)
	end
	table.clear(debris)
	table.clear(lastSeen)
	table.clear(shattered)
end

return freezeFx
