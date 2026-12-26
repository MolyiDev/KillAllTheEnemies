-- What the Mandrake's abilities draw with (podFx and biteFx over this): their kit's bursts, a blow on the floor in
-- the house look (a square ring, the floor broken up and its bricks thrown, a light), thorns spat at bodies and seeds
-- thrown. The look is on templates at ReplicatedStorage.Effects.BogFx, a place instance, not Rojo, made by
-- Assets/effects/bog. A template the place lacks is skipped, so this ships before it is in it. The seed is
-- ReplicatedStorage.Models.Bog.Seed.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.brokenFloor)
local builtAhead = require(script.Parent.builtAhead)
local fxPaint = require(script.Parent.fxPaint)
local burstLayers = require(script.Parent.burstLayers)
local fxLater = require(script.Parent.fxLater)
local kitLayers = require(script.Parent.kitLayers)
local thrownPieces = require(script.Parent.thrownPieces)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local bogFx = {}

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "BogFx"
local UP = Vector3.yAxis

-- The kit's colours its lights take (make_bog_effects_rbxmx.py's): the bog's sap, and its white-hot.
bogFx.SAP = Color3.fromRGB(186, 255, 62)
-- Where body `id`'s chest is drawn (the place's bodies), for the thorns that follow one.
bogFx.BodyChest = nil :: ((id: number) -> Vector3?)?
bogFx.HOT = Color3.fromRGB(236, 255, 190)
-- The overgrown giant's sap (its kits' gold).
bogFx.GOLD = Color3.fromRGB(255, 200, 70)

local Tune = table.freeze({
	SIZES = { 0.35, 0.5, 0.75, 1, 1.25, 1.5, 2, 3 },
	-- Its shockwave: the kit's `Ring`, baked to RING_DRAWN studs of reach, drawn at RING_STEPS steps of it.
	RING = {
		Under = NumberRange.new(1, 1),
		Wash = NumberRange.new(1, 1),
		Shock = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
	},
	RING_DRAWN = 7,
	RING_STEPS = 8,
	DUST_PUFFS = 9,
	DUST_FLAT = { Dust = NumberRange.new(1, 1) },
	CRUMBS_AT = 0.36,
	RING_CRUMBS = { Pixels = NumberRange.new(1, 2), Shade = NumberRange.new(0, 1) },
	-- Bursts laid for later wait in a list of at most LATER, LATER_A_FRAME of them thrown a frame, none over
	-- LATER_RANGE studs from the camera.
	LATER = 200,
	LATER_A_FRAME = 20,
	LATER_RANGE = 170,
	-- The floor it breaks and its bricks (gargoyleFx's numbers).
	SLABS = 200,
	SLAB_RANGE = 150,
	BRICKS = 40,
	BRICK_OUT = NumberRange.new(10, 22),
	BRICK_LIFT = NumberRange.new(18, 34),
	-- A light: this bright (times its strength), this far, gone in LIGHT_SECONDS, LIGHTS at once.
	LIGHT_BRIGHTNESS = 0.48,
	LIGHT_RANGE = 24,
	LIGHT_SECONDS = 0.4,
	LIGHT_SPREAD = 0.45,
	LIGHT_UP = 2,
	LIGHT_REACH = 120,
	LIGHTS = 5,
	FLOOR_LOOK_UP = 5,
	FLOOR_SEARCH = 40,
	FLOOR_COLOR = Color3.fromRGB(200, 190, 170),
	-- A thorn: a pale spike THORN_SIZE big with the kit's `Thorn` ribbon behind it, flown nearly straight (THORN_ARC
	-- studs high at its middle); none drawn over THORN_RANGE studs from the camera (its blow still lands).
	THORN_SIZE = Vector3.new(0.22, 0.22, 1.15),
	THORN_COLOR = Color3.fromRGB(243, 232, 191),
	-- An overgrown pod's thorn is gold on a gold ribbon; the giant's the same, GIANT_THORN times bigger.
	GOLD_COLOR = Color3.fromRGB(255, 212, 87),
	GIANT_THORN = 2.4,
	-- A glob: a ball of the giant's glowing sap GLOB_SIZE across on the `GlobTrail` ribbon (CHARGE.FULL: the ball its
	-- bud filled).
	GLOB_SIZE = 3.4,
	GLOB_COLOR = Color3.fromRGB(255, 224, 58),
	-- A bud's ball filling (the Freeze Ray's charge, in sap): a hot core in an amber shell SHELL times as big, swelling
	-- from SEED to FULL studs as it fills, spinning faster (SPIN to SPIN_MORE radians a second), shivering SHIVER of
	-- its size by the end. At each share in NOTCHES it takes a step: a ring of pixels thrown off and the ball jumping
	-- POP of its size, gone over POP_SECONDS; over its last HUSH seconds it draws in HUSH_SHRINK. Full and not thrown
	-- yet it throbs at PULSE_HZ. Its light grows to LIGHT bright, LIGHT_RANGE. Its `Charge` template's layers run at
	-- RATES times how full it is. Streaks of sap whirl into it: each STREAK_FLIGHT seconds from STREAK_OUT studs round
	-- it (STREAK_RISE over or under it), turning STREAK_TURN radians on the way, one every STREAK_EVERY seconds (the
	-- first to the last), at most STREAKS in the air.
	CHARGE = {
		SEED = 0.4,
		FULL = 3.4,
		SHELL = 1.55,
		SHELL_CLEAR = 0.5,
		SPIN = 2,
		SPIN_MORE = 7,
		SHIVER = 0.06,
		SHIVER_HZ = 21,
		NOTCHES = { 0.4, 0.75 },
		POP = 0.3,
		POP_SECONDS = 0.16,
		HUSH = 0.08,
		HUSH_SHRINK = 0.3,
		PULSE = 0.1,
		PULSE_HZ = 6,
		LIGHT = 0.35,
		LIGHT_RANGE = 24,
		RATES = { Halo = 30, Crackle = 36, Drips = 6, Motes = 18 },
		STREAK_FLIGHT = 0.32,
		STREAK_OUT = Vector2.new(3.5, 5.5),
		STREAK_RISE = Vector2.new(-1.5, 3),
		STREAK_TURN = 2.4,
		STREAK_EVERY = Vector2.new(0.08, 0.025),
		STREAK_SIZE = 0.3,
		STREAK_LIFE = 0.14,
		STREAKS = 24,
		CORE_COLOR = Color3.fromRGB(255, 244, 186),
		SHELL_COLOR = Color3.fromRGB(255, 166, 36),
		NOTCH = { Core = NumberRange.new(1, 1), Pixels = NumberRange.new(8, 12) },
		LAUNCH = {
			Core = NumberRange.new(1, 1),
			Bars = NumberRange.new(5, 7),
			Spray = NumberRange.new(8, 12),
			Drops = NumberRange.new(4, 6),
			Petals = NumberRange.new(3, 5),
			Mist = NumberRange.new(1, 2),
		},
		FIZZLE = { Drops = NumberRange.new(8, 12), Mist = NumberRange.new(2, 3) },
	},
	THORN_ARC = 0.5,
	THORN_RANGE = 200,
	THORN_HIT = {
		Core = NumberRange.new(1, 1),
		Splash = NumberRange.new(3, 5),
		Splinters = NumberRange.new(2, 4),
		Pixels = NumberRange.new(3, 5),
		Shade = NumberRange.new(1, 2),
		Drops = NumberRange.new(1, 3),
	},
	-- A thorn far from the camera lands with fewer of them.
	THORN_HIT_FAR = 70,
	THORN_HIT_SMALL = { Core = NumberRange.new(1, 1), Splash = NumberRange.new(1, 2), Pixels = NumberRange.new(1, 2) },
	-- A seed: turning SEED_SPIN times a second about its length on its way, point first.
	SEED_SPIN = 2.2,
})

-- A thorn, a seed or a glob in flight: its part, ribbon, where from and to, its span and
-- age (below 0 it waits its turn), how high it arcs, and what is called as it lands.
-- What flies: a seed, a thorn of a pod (plain), of an overgrown pod (gold) or of the giant, or a glob of sap.
export type TFlightKind = "Seed" | "Plain" | "Gold" | "Giant" | "Glob"

type TFlight = {
	Part: BasePart?,
	Trail: Trail?,
	Kind: TFlightKind,
	From: Vector3,
	-- The body it follows (its chest asked each frame through BodyChest: a body moves), or nil; where it goes: that
	-- body's chest as last seen, or a fixed spot.
	BodyId: number?,
	Target: Vector3,
	Last: Vector3,
	Seconds: number,
	Age: number,
	Arc: number,
	OnLand: ((at: Vector3, way: Vector3) -> ())?,
}

-- A streak of sap whirling into a filling ball.
type TStreak = { Part: BasePart, Trail: Trail?, Angle: number, Out: number, Rise: number, Born: number }
-- A bud's ball of sap filling: where its bud is (asked each frame), how long it fills and since when, its two balls,
-- its `Charge` layers and light, its streaks, its steps, and how full its look was last written.
type TCharge = {
	BudOf: () -> Vector3?,
	Seconds: number,
	Born: number,
	Core: BasePart,
	Shell: BasePart,
	Layers: TLayers?,
	Light: PointLight?,
	Streaks: { TStreak },
	NextStreakAt: number,
	Steps: number,
	PoppedAt: number,
	Spin: number,
	SpunAt: number,
	Filled: number,
	Center: Vector3,
}
type TBall = { Core: BasePart, Shell: BasePart, Layers: TLayers?, Light: PointLight? }

type TLater =
	{ Name: string, Counts: { [string]: NumberRange }, At: Vector3, Up: Vector3, Size: number, ThrowAt: number }
type TLight = { Holder: Attachment, Light: PointLight, From: number, Peak: number, Seconds: number }

local kit = kitLayers.New({
	Pool = true,
	Under = true,
	Wash = true,
	Shock = true,
	Echo = true,
	Swamp = true,
	Rim = true,
})
local slabs = brokenFloor.NewPool("BogSlabs", Tune.SLABS)
local bricks = thrownPieces.NewPool("BogBricks", Tune.BRICKS)
bricks.Landed = thrownPieces.BrickLanded
local floorParams: RaycastParams? = nil
local rubble: { BasePart } = {}
local debris: { BasePart } = {}
local laters: { TLater } = {}
local calls: fxLater.TCalls = {}
local lights: { TLight } = {}
local partsFolder: Folder? = nil
local flights: { TFlight } = {}
local charges: { [any]: TCharge } = {}
local spareBalls: { TBall } = {}
local spareStreaks: { BasePart } = {}
local streakCount = 0
local spares: { [string]: { BasePart } } = { Seed = {}, Plain = {}, Gold = {}, Giant = {}, Glob = {} }
-- At most this many of a kind in the air: the oldest lands at once past it.
local CAPS: { [TFlightKind]: number } = { Seed = 24, Plain = 90, Gold = 90, Giant = 24, Glob = 6 }
local trailOf: { [BasePart]: Trail } = {}
-- From the seed's own origin to its part (its Pivot, read once).
local seedUnpivot = CFrame.identity
-- Its -Y (its point) turned onto a facing's look.
local POINT_FIRST = CFrame.Angles(math.pi / 2, 0, 0)
local steppedAt = -1
local lastStepAt = -1
local random = Random.new()
-- Where it draws: the world its parts are in, the camera its distances are measured from, and a flat floor at a height
-- in its colour instead of the arena's (nil: the Workspace's own).
local drawnIn = {
	Root = Workspace :: WorldRoot,
	Camera = nil :: Camera?,
	Floor = nil :: number?,
	FloorColor = Tune.FLOOR_COLOR,
}

local function eye(): Vector3
	return (drawnIn.Camera or Workspace.CurrentCamera).CFrame.Position
end

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

-- What the slabs, the bricks and Floor stand on; nil is Workspace.Arena. The lobby's range names its own hall.
function bogFx.SetFloorParams(params: RaycastParams?)
	floorParams = params
	slabs.Params = params
	bricks.FloorParams = params
end

-- Draws in `root` from now on (a copy of this module required for a show's viewport, with podFx and biteFx over it:
-- its WorldModel), its distances measured from `camera`, standing on a flat floor at `floor` in `floorColor`: no light
-- is made there (a viewport draws none) and its bricks land silent. Never called on the game's own copy.
function bogFx.SetWorld(root: WorldRoot, camera: Camera, floor: number, floorColor: Color3)
	drawnIn.Root, drawnIn.Camera, drawnIn.Floor, drawnIn.FloorColor = root, camera, floor, floorColor
	slabs.Parts.Parent = root
	slabs.FlatFloor = floor
	bricks.Parts.Parent = root
	bricks.FlatFloor = floor
	bricks.Landed = nil
end

-- Where the camera its distances are measured from is (the Workspace's, or SetWorld's).
function bogFx.Eye(): Vector3
	return eye()
end

-- The kit's template `name`, or nil while the place lacks it.
function bogFx.Template(name: string): Instance?
	local folder = templates()
	return if folder then folder:FindFirstChild(name) else nil
end

-- Where this kit's own parts live: outside Workspace.Arena and outside every character.
function bogFx.Folder(): Folder
	local found = partsFolder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "BogFx"
	made.Parent = drawnIn.Root
	partsFolder = made
	return made
end

-- The one of SIZES nearest `size`.
function bogFx.Sized(size: number): number
	local best, bestOff = 1, math.huge
	for _, candidate in Tune.SIZES do
		local off = math.abs(candidate - size)
		if off < bestOff then
			best, bestOff = candidate, off
		end
	end
	return best
end

-- Runs `run` (calls of this kit's, for the Spitter Shoulders' painted sap: EquipmentWearController/Spitters) with the
-- copies it hands out in `paint` (nil: as authored). The abilities' never are.
function bogFx.Painted(paint: fxPaint.TPaint?, run: () -> ())
	kitLayers.Painted(kit, paint, run)
end

-- Throws template `name` at `at` (+Y along `up`), each layer as many as `counts` says, grown to `size` (one of SIZES).
function bogFx.Burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	if not bogFx.Template(name) then return end
	local layers: TLayers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- Template `name` thrown `delay` seconds from now (0: this frame's line, past what one frame can throw of it).
function bogFx.Later(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3,
	size: number,
	delay: number
)
	if #laters >= Tune.LATER then return end
	if (at - eye()).Magnitude > Tune.LATER_RANGE then return end
	laters[#laters + 1] = { Name = name, Counts = counts, At = at, Up = up, Size = size, ThrowAt = os.clock() + delay }
end

-- `run` called `delay` seconds from now (os.clock), from the frame's Step.
function bogFx.After(delay: number, run: () -> ())
	fxLater.Add(calls, os.clock() + delay, run)
end

-- The floor under `at` and its colour, or `at` and a plain floor's over none.
function bogFx.Floor(at: Vector3): (Vector3, Color3)
	local flat = drawnIn.Floor
	if flat then return Vector3.new(at.X, flat, at.Z), drawnIn.FloorColor end
	local result = sightCast(at + UP * Tune.FLOOR_LOOK_UP, -UP * (Tune.FLOOR_LOOK_UP + Tune.FLOOR_SEARCH), floorParams)
	if not result then return at, Tune.FLOOR_COLOR end
	local hit = result.Instance
	return result.Position, if hit:IsA("BasePart") then hit.Color else Tune.FLOOR_COLOR
end

local function partsOf(name: string, into: { BasePart }): { BasePart }
	if #into > 0 and into[1].Parent then return into end
	table.clear(into)
	local found = bogFx.Template(name)
	if not found then return into end
	for _, child in found:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
	table.sort(into, function(a, b)
		return a.Name < b.Name
	end)
	return into
end

-- The floor broken up in a ring round `at` out to `radius`, standing `hold` seconds.
function bogFx.Crater(at: Vector3, radius: number, hold: number)
	local chunks = partsOf("Rubble", rubble)
	if #chunks == 0 then return end
	if (at - eye()).Magnitude > Tune.SLAB_RANGE then return end
	local floor, color = bogFx.Floor(at)
	brokenFloor.Crater(slabs, chunks, floor, color, radius, hold, {})
end

-- One slab of the floor pushed up at `at`, leaning off `away` (a drag's furrow), `delay` from now for `hold` seconds.
function bogFx.Slab(at: Vector3, facing: Vector3, delay: number, hold: number)
	local chunks = partsOf("Rubble", rubble)
	if #chunks == 0 then return end
	if (at - eye()).Magnitude > Tune.SLAB_RANGE then return end
	local _, color = bogFx.Floor(at)
	brokenFloor.Push(slabs, chunks[random:NextInteger(1, math.min(#chunks, 6))], color, at, facing, delay, hold)
end

-- `count` of the floor's bricks thrown out of `at` (on the floor), all round it.
function bogFx.Bricks(at: Vector3, count: number)
	local thrown = partsOf("Debris", debris)
	if #thrown == 0 then return end
	local _, color = bogFx.Floor(at)
	local distance = (at - eye()).Magnitude
	for _ = 1, thrownPieces.Allowed(bricks, count, distance) do
		local turn = random:NextNumber(-math.pi, math.pi)
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		thrownPieces.Throw(
			bricks,
			thrown[random:NextInteger(1, #thrown)],
			color,
			at + out * random:NextNumber(0, 2) + UP * 0.6,
			out * random:NextNumber(Tune.BRICK_OUT.Min, Tune.BRICK_OUT.Max)
				+ UP * random:NextNumber(Tune.BRICK_LIFT.Min, Tune.BRICK_LIFT.Max),
			at.Y
		)
	end
end

local function takeLight(): TLight
	local oldest: TLight? = nil
	for _, light in lights do
		if not light.Light.Enabled then return light end
		if not oldest or light.From < oldest.From then oldest = light end
	end
	if oldest and #lights >= Tune.LIGHTS then return oldest end

	local holder = Instance.new("Attachment")
	holder.Name = "BogLight"
	holder.Parent = Workspace.Terrain
	local made = Instance.new("PointLight")
	made.Shadows = false
	made.Parent = holder
	local light: TLight = { Holder = holder, Light = made, From = 0, Peak = 0, Seconds = Tune.LIGHT_SECONDS }
	lights[#lights + 1] = light
	return light
end

-- A light at `at` in `color` (sap when nil) for `seconds`, `strength` of a full blow's.
function bogFx.Flash(at: Vector3, strength: number, color: Color3?, seconds: number?)
	if drawnIn.Root ~= Workspace then return end
	if (at - eye()).Magnitude > Tune.LIGHT_REACH then return end
	local now = os.clock()
	local light = takeLight()
	light.Holder.WorldPosition = at + UP * Tune.LIGHT_UP
	light.Light.Color = color or bogFx.SAP
	light.Light.Range = Tune.LIGHT_RANGE
	light.Light.Brightness = Tune.LIGHT_BRIGHTNESS * strength
	light.Light.Enabled = true
	light.From, light.Peak, light.Seconds = now, Tune.LIGHT_BRIGHTNESS * strength, seconds or Tune.LIGHT_SECONDS
end

-- A shockwave on the floor from `at` out to `radius`: the kit's square ring and its echo, `delay` from now, its dust
-- thrown flat and its edge ending as pixels. `isGold`: the giant's gold ring.
function bogFx.Shock(at: Vector3, radius: number, delay: number?, isGold: boolean?)
	local share = math.floor(radius / Tune.RING_DRAWN * Tune.RING_STEPS) / Tune.RING_STEPS
	if share <= 0 then return end
	local wait = delay or 0
	bogFx.Later(if isGold then "RingGold" else "Ring", Tune.RING, at, UP, share, wait)
	for index = 1, Tune.DUST_PUFFS do
		local angle = (index + random:NextNumber()) / Tune.DUST_PUFFS * 2 * math.pi
		local way = Vector3.new(math.cos(angle), 0.05, math.sin(angle))
		bogFx.Later("DustFlat", Tune.DUST_FLAT, at + UP * 0.8, way, share, wait + 0.04)
	end
	local half = Tune.RING_DRAWN * share * 0.7071
	for edge = 0, 3 do
		for step = -1, 1 do
			local along = step * half * 0.62 + random:NextNumber(-0.5, 0.5)
			local offset = if edge == 0
				then Vector3.new(along, 0, half)
				elseif edge == 1 then Vector3.new(along, 0, -half)
				elseif edge == 2 then Vector3.new(half, 0, along)
				else Vector3.new(-half, 0, along)
			bogFx.Later("RingCrumbs", Tune.RING_CRUMBS, at + offset + UP * 0.3, UP, 1, wait + Tune.CRUMBS_AT)
		end
	end
end

-- ================================================================ A bud's ball of sap

local function neonBall(name: string, color: Color3): BasePart
	local made = Instance.new("Part")
	made.Name = name
	made.Shape = Enum.PartType.Ball
	made.Size = Vector3.one
	made.Color = color
	made.Material = Enum.Material.Neon
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	return made
end

local function takeBall(): TBall
	local spare = table.remove(spareBalls)
	if spare then return spare end
	local charge = Tune.CHARGE
	local template = bogFx.Template("Charge")
	local layers = if template then kitLayers.CopyOf(kit, template) else nil
	local light: PointLight? = nil
	if layers then
		local made = Instance.new("PointLight")
		made.Color = charge.SHELL_COLOR
		made.Brightness = 0
		made.Shadows = false
		made.Parent = layers.Attachment
		light = made
	end
	return {
		Core = neonBall("ChargeCore", charge.CORE_COLOR),
		Shell = neonBall("ChargeShell", charge.SHELL_COLOR),
		Layers = layers,
		Light = light,
	}
end

local function setRates(layers: TLayers?, share: number)
	if not layers then return end
	for name, rate in Tune.CHARGE.RATES :: { [string]: number } do
		local emitter = layers.Emitters[name]
		if not emitter then continue end
		emitter.Rate = rate * share
		emitter.Enabled = share > 0
	end
end

local function dropStreak(streak: TStreak)
	if streak.Trail then streak.Trail.Enabled = false end
	streak.Part.Parent = nil
	spareStreaks[#spareStreaks + 1] = streak.Part
	streakCount -= 1
end

local function takeStreak(): (BasePart, Trail?)
	local part = table.remove(spareStreaks)
	if part then return part, part:FindFirstChildWhichIsA("Trail") end
	local charge = Tune.CHARGE
	local made = neonBall("ChargeStreak", charge.CORE_COLOR)
	made.Size = Vector3.one * charge.STREAK_SIZE
	local template = bogFx.Template("GlobTrail")
	if not template or not template:IsA("Trail") then return made, nil end
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0.12, 0, 0), Vector3.new(-0.12, 0, 0)
	a.Parent, b.Parent = made, made
	local trail = template:Clone()
	trail.Lifetime = charge.STREAK_LIFE
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Parent = made
	return made, trail
end

-- `key`'s ball given back: its balls, layers and streaks to their pools.
function bogFx.EndCharge(key: any)
	local charge = charges[key]
	if not charge then return end
	charges[key] = nil
	for _, streak in charge.Streaks do
		dropStreak(streak)
	end
	setRates(charge.Layers, 0)
	if charge.Light then charge.Light.Brightness = 0 end
	charge.Core.Parent = nil
	charge.Shell.Parent = nil
	spareBalls[#spareBalls + 1] =
		{ Core = charge.Core, Shell = charge.Shell, Layers = charge.Layers, Light = charge.Light }
end

-- A ball of sap filling for `seconds` at the bud `budOf` hands back each frame (nil: it is gone), `key` its own: full,
-- it throbs there until thrown (Release) or given up (Fizzle).
function bogFx.Charge(key: any, budOf: () -> Vector3?, seconds: number)
	bogFx.EndCharge(key)
	local ball = takeBall()
	ball.Core.Parent = bogFx.Folder()
	ball.Shell.Parent = bogFx.Folder()
	local now = os.clock()
	charges[key] = {
		BudOf = budOf,
		Seconds = math.max(seconds, 0.05),
		Born = now,
		Core = ball.Core,
		Shell = ball.Shell,
		Layers = ball.Layers,
		Light = ball.Light,
		Streaks = {},
		NextStreakAt = now,
		Steps = 0,
		PoppedAt = -math.huge,
		Spin = 0,
		SpunAt = now,
		Filled = -1,
		Center = budOf() or Vector3.zero,
	}
end

-- `key`'s ball let go along `way`: a burst at its bud; where it was, to throw the glob from (nil when none filled).
function bogFx.Release(key: any, way: Vector3): Vector3?
	local charge = charges[key]
	if not charge then return nil end
	local center = charge.Center
	bogFx.EndCharge(key)
	bogFx.Burst("Launch", Tune.CHARGE.LAUNCH, center, way, 1.25)
	bogFx.Flash(center, 0.9, Tune.GOLD_COLOR, 0.3)
	return center
end

-- `key`'s ball given up with nothing to throw at: it runs out of its bud.
function bogFx.Fizzle(key: any)
	local charge = charges[key]
	if not charge then return end
	local center = charge.Center
	bogFx.EndCharge(key)
	bogFx.Burst("Fizzle", Tune.CHARGE.FIZZLE, center, UP, 1)
end

-- One ball this frame: swelling and spinning on its bud, its steps, its breath held before it is full, streaks whirling
-- into it. False once its bud is gone.
local function stepCharge(charge: TCharge, now: number): boolean
	local tune = Tune.CHARGE
	local center = charge.BudOf()
	if not center then return false end
	charge.Center = center
	local age = now - charge.Born
	local share = math.clamp(age / charge.Seconds, 0, 1)

	local step = charge.Steps + 1
	if tune.NOTCHES[step] and share >= tune.NOTCHES[step] then
		charge.Steps = step
		charge.PoppedAt = now
		bogFx.Burst("ChargeNotch", tune.NOTCH, center, UP, if step == 1 then 0.75 else 1)
	end

	local size = tune.SEED + (tune.FULL - tune.SEED) * share ^ 0.7
	local pop = math.clamp(1 - (now - charge.PoppedAt) / tune.POP_SECONDS, 0, 1)
	size *= 1 + tune.POP * pop * pop
	if share < 1 then
		local hush = math.clamp((age - (charge.Seconds - tune.HUSH)) / tune.HUSH, 0, 1)
		size *= 1 - tune.HUSH_SHRINK * hush
	else
		size *= 1 + tune.PULSE * math.sin((age - charge.Seconds) * tune.PULSE_HZ * 2 * math.pi)
	end
	local shiver = tune.SHIVER * share * size * math.sin(now * tune.SHIVER_HZ * 2 * math.pi)
	charge.Spin += (now - charge.SpunAt) * tune.SPIN * (1 + (tune.SPIN_MORE - 1) * share)
	charge.SpunAt = now
	local turned = CFrame.new(center + Vector3.new(shiver, shiver * 0.6, 0))
		* CFrame.Angles(charge.Spin * 0.7, charge.Spin, 0)
	charge.Core.Size = Vector3.one * size
	charge.Core.CFrame = turned
	charge.Shell.Size = Vector3.one * size * tune.SHELL
	charge.Shell.CFrame = turned
	local layers = charge.Layers
	if layers then layers.Attachment.WorldPosition = center end
	-- its shell's see-through, light and layers' rates follow the fill in twentieths, written only when they step (and
	-- never again once it is full)
	local filled = math.round(share * 20) / 20
	if filled ~= charge.Filled then
		charge.Filled = filled
		charge.Shell.Transparency = tune.SHELL_CLEAR + (1 - tune.SHELL_CLEAR) * (1 - filled) * 0.5
		local light = charge.Light
		if light then
			light.Brightness = tune.LIGHT * filled
			light.Range = tune.LIGHT_RANGE * (0.5 + 0.5 * filled)
		end
		setRates(layers, 0.3 + 0.7 * filled)
	end

	if now >= charge.NextStreakAt and age + tune.STREAK_FLIGHT <= charge.Seconds and streakCount < tune.STREAKS then
		local every = tune.STREAK_EVERY
		charge.NextStreakAt = now + every.X + (every.Y - every.X) * share
		local part, trail = takeStreak()
		part.Parent = bogFx.Folder()
		if trail then
			trail:Clear()
			trail.Enabled = true
		end
		streakCount += 1
		charge.Streaks[#charge.Streaks + 1] = {
			Part = part,
			Trail = trail,
			Angle = random:NextNumber(0, 2 * math.pi),
			Out = random:NextNumber(tune.STREAK_OUT.X, tune.STREAK_OUT.Y),
			Rise = random:NextNumber(tune.STREAK_RISE.X, tune.STREAK_RISE.Y),
			Born = now,
		}
	end
	for index = #charge.Streaks, 1, -1 do
		local streak = charge.Streaks[index]
		local u = (now - streak.Born) / tune.STREAK_FLIGHT
		if u >= 1 then
			dropStreak(streak)
			table.remove(charge.Streaks, index)
			continue
		end
		-- closing in slow at first, faster as it nears, whirling round
		local close = 1 - u * u
		local angle = streak.Angle + tune.STREAK_TURN * u
		streak.Part.CFrame = CFrame.new(
			center
				+ Vector3.new(
					math.cos(angle) * streak.Out * close,
					streak.Rise * close,
					math.sin(angle) * streak.Out * close
				)
		)
	end
	return true
end

-- ================================================================ Thorns and seeds

local function newThorn(kind: TFlightKind): BasePart
	local scale = if kind == "Giant" then Tune.GIANT_THORN else 1
	local isPlain = kind == "Plain"
	local made = Instance.new("Part")
	made.Name = "Thorn"
	made.Size = Tune.THORN_SIZE * scale
	made.Color = if isPlain then Tune.THORN_COLOR else Tune.GOLD_COLOR
	made.Material = if isPlain then Enum.Material.SmoothPlastic else Enum.Material.Neon
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	local template = bogFx.Template(if isPlain then "Thorn" else "ThornGold")
	if template and template:IsA("Trail") then
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(0.14 * scale, 0, 0.5 * scale), Vector3.new(-0.14 * scale, 0, 0.5 * scale)
		a.Parent, b.Parent = made, made
		local trail = template:Clone()
		trail.Attachment0, trail.Attachment1 = a, b
		trail.Parent = made
		trailOf[made] = trail
	end
	return made
end

local function newGlob(): BasePart
	local made = Instance.new("Part")
	made.Name = "Glob"
	made.Shape = Enum.PartType.Ball
	made.Size = Vector3.one * Tune.GLOB_SIZE
	made.Color = Tune.GLOB_COLOR
	made.Material = Enum.Material.Neon
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	local template = bogFx.Template("GlobTrail")
	if template and template:IsA("Trail") then
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(0.8, 0, 0), Vector3.new(-0.8, 0, 0)
		a.Parent, b.Parent = made, made
		local trail = template:Clone()
		trail.Attachment0, trail.Attachment1 = a, b
		trail.Parent = made
		trailOf[made] = trail
	end
	return made
end

local function newSeed(): BasePart?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local folder = if models then models:FindFirstChild("Bog") else nil
	local model = if folder then folder:FindFirstChild("Seed") else nil
	local part = if model then model:FindFirstChildWhichIsA("MeshPart") else nil
	if not part then return nil end
	local made = part:Clone()
	local pivot = made:FindFirstChild("Pivot")
	local seedPivot = if pivot and pivot:IsA("Attachment") then pivot.CFrame else CFrame.identity
	seedUnpivot = seedPivot:Inverse()
	local template = bogFx.Template("SeedTrail")
	if template and template:IsA("Trail") then
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		local inverse = seedPivot.Position
		a.Position, b.Position = inverse + Vector3.new(0.3, 0.9, 0), inverse + Vector3.new(-0.3, 0.9, 0)
		a.Parent, b.Parent = made, made
		local trail = template:Clone()
		trail.Attachment0, trail.Attachment1 = a, b
		trail.Parent = made
		trailOf[made] = trail
	end
	return made
end

local function land(index: number, at: Vector3)
	local flight = flights[index]
	flights[index] = flights[#flights]
	flights[#flights] = nil
	local trail = flight.Trail
	if trail then trail.Enabled = false end
	local part = flight.Part
	if part then
		part.Parent = nil
		local pool = spares[flight.Kind]
		pool[#pool + 1] = part
	end
	local way = at - flight.Last
	local onLand = flight.OnLand
	if onLand then onLand(at, if way.Magnitude > 1e-3 then way.Unit else -UP) end
end

local function start(
	kind: TFlightKind,
	from: Vector3,
	bodyId: number?,
	target: Vector3,
	delay: number,
	seconds: number,
	arc: number,
	onLand: ((at: Vector3, way: Vector3) -> ())?
)
	local count = 0
	for _, flight in flights do
		if flight.Kind == kind then
			count += 1
		end
	end
	if count >= CAPS[kind] then
		for index, flight in flights do
			if flight.Kind == kind then
				land(index, flight.Last)
				break
			end
		end
	end
	flights[#flights + 1] = {
		Part = nil,
		Trail = nil,
		Kind = kind,
		From = from,
		BodyId = bodyId,
		Target = target,
		Last = from,
		Seconds = math.max(seconds, 0.03),
		Age = -delay,
		Arc = arc,
		OnLand = onLand,
	}
end

builtAhead.Add("BogFx", slabs, bricks, function()
	return partsOf("Rubble", rubble), partsOf("Debris", debris)
end)

-- A thorn of `kind` (Plain, Gold or Giant) spat from `from` `delay` seconds from now at body `bodyId`, flown to its chest
-- (BodyChest, asked each frame; `target` until it answers, and where it was last once it does not) in `seconds`;
-- `onLand` called where it goes in. Too far from the camera nothing is drawn or called: its hit would be too.
function bogFx.Thorn(
	from: Vector3,
	bodyId: number,
	target: Vector3,
	delay: number,
	seconds: number,
	onLand: ((at: Vector3, way: Vector3) -> ())?,
	kind: TFlightKind?
)
	if (from - eye()).Magnitude > Tune.THORN_RANGE then return end
	start(kind or "Plain", from, bodyId, target, delay, seconds, Tune.THORN_ARC, onLand)
end

-- A glob of sap lobbed from `from` onto `at` in `seconds`, `arc` studs over the straight way at its middle; `onLand`
-- called where it lands.
function bogFx.Glob(
	from: Vector3,
	at: Vector3,
	seconds: number,
	arc: number,
	onLand: ((at: Vector3, way: Vector3) -> ())?
)
	start("Glob", from, nil, at, 0, seconds, arc, onLand)
end

-- A seed thrown from `from` to `at` (on the floor) in `seconds`, arcing `arc` studs high, point first and turning about
-- its length; `onLand` called as its point goes in.
function bogFx.Seed(
	from: Vector3,
	at: Vector3,
	seconds: number,
	arc: number,
	onLand: ((at: Vector3, way: Vector3) -> ())?
)
	start("Seed", from, nil, at, 0, seconds, arc, onLand)
end

-- A thorn going into a body at `at`, flying along `way`.
function bogFx.ThornHit(at: Vector3, way: Vector3)
	local isFar = (at - eye()).Magnitude > Tune.THORN_HIT_FAR
	bogFx.Later("ThornHit", if isFar then Tune.THORN_HIT_SMALL else Tune.THORN_HIT, at, way, 1, 0)
end

local function launch(flight: TFlight)
	local kind = flight.Kind
	local part: BasePart?
	if kind == "Seed" then
		part = table.remove(spares.Seed) or newSeed()
	elseif kind == "Glob" then
		part = table.remove(spares.Glob) or newGlob()
	else
		part = table.remove(spares[kind]) or newThorn(kind :: TFlightKind)
	end
	if not part then return end
	part.CFrame = CFrame.new(flight.From)
	part.Parent = bogFx.Folder()
	flight.Part = part
	local trail = trailOf[part]
	if trail then
		trail:Clear()
		trail.Enabled = true
	end
	flight.Trail = trail
end

local function stepFlights(dt: number)
	local chestOf = bogFx.BodyChest
	for index = #flights, 1, -1 do
		local flight = flights[index]
		flight.Age += dt
		if flight.Age < 0 then continue end
		if not flight.Part then launch(flight) end
		local bodyId = flight.BodyId
		local chest = if bodyId and chestOf then chestOf(bodyId) else nil
		if chest then flight.Target = chest end
		local target = flight.Target
		local share = math.min(flight.Age / flight.Seconds, 1)
		if share >= 1 then
			land(index, target)
			continue
		end
		local at = flight.From:Lerp(target, share) + UP * (flight.Arc * 4 * share * (1 - share))
		local way = at - flight.Last
		local part = flight.Part
		if part then
			local facing = if way.Magnitude > 1e-3 then CFrame.lookAt(at, at + way) else CFrame.new(at)
			if flight.Kind == "Seed" then
				-- point first: its -Y along the way, turning about its length (a drill's flutes)
				local spin = CFrame.Angles(0, flight.Age * Tune.SEED_SPIN * 2 * math.pi, 0)
				part.CFrame = facing * POINT_FIRST * spin * seedUnpivot
			else
				part.CFrame = facing
			end
		end
		flight.Last = at
	end
end

-- ================================================================ The frame

-- Once a frame, whichever of the kinds calls it first: `timeScale` is the match's.
function bogFx.Step(timeScale: number)
	local frame = time()
	if frame == steppedAt then return end
	steppedAt = frame

	local now = os.clock()
	if lastStepAt < 0 then lastStepAt = now end
	kitLayers.SetTimeScale(kit, timeScale)
	brokenFloor.Step(slabs, timeScale)
	stepFlights((now - lastStepAt) * timeScale)
	for key, charge in charges do
		if not stepCharge(charge, now) then bogFx.EndCharge(key) end
	end
	thrownPieces.Step(bricks, timeScale)
	for _, light in lights do
		if not light.Light.Enabled then continue end
		local left = 1 - (now - light.From) / light.Seconds
		if left <= 0 then
			light.Light.Enabled = false
		else
			light.Light.Brightness = light.Peak * left * left
			light.Light.Range = Tune.LIGHT_RANGE * (1 + Tune.LIGHT_SPREAD * (1 - left))
		end
	end
	fxLater.Step(calls, now)
	local thrown = 0
	for index = #laters, 1, -1 do
		local due = laters[index]
		if now < due.ThrowAt then continue end
		if thrown >= Tune.LATER_A_FRAME then break end
		thrown += 1
		laters[index] = laters[#laters]
		laters[#laters] = nil
		bogFx.Burst(due.Name, due.Counts, due.At, due.Up, due.Size)
	end
	kitLayers.EndFrame(kit)
	lastStepAt = now
end

return bogFx
