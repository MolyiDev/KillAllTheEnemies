-- What the crystal giant throws, sheds, lights and breaks: lava off him in gouts, runs and drips, the rock of his back, the wave of his
-- roar, his eyes and Heart, crystal off his club, and his end. Its bursts are coreGiantLayers' (the house's fire for his lava, violet for
-- the living crystal alone). His pool, its crust and his way under the floor are coreGiantPool's, the floor that jumps coreGiantFloor's;
-- coreGiantShow says when and where. In the house look (VFX.md 30, 44, 51, 68, 69). Step is called once a frame, after his bones are posed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local giantScenes = require(ReplicatedStorage.Shared.Utils.giantScenes)
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local trexFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.trexFx)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local lavaTouch = require(script.Parent.lavaTouch)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantLava = require(script.Parent.coreGiantLava)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local creatureFx = require(script.Parent.creatureFx)
local deepLamps = require(script.Parent.deepLamps)
local dinoFx = require(script.Parent.dinoFx)
local shatteredBurst = require(script.Parent.shatteredBurst)
local Gleam = require(script.Parent.storyScene.Gleam)
local Ray = require(script.Parent.storyScene.Ray)
local giantLens = require(script.Parent.giantLens)
local Jets = require(script.Parent.storyScene.Jets)
local Waves = require(script.Parent.storyScene.Waves)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local coreGiantFx = {}

local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local Flame = houseFire.Flame
local ROCK = coreGiantLayers.ROCK
local FLICKER = coreGiantLayers.Flicker
local UP = Vector3.yAxis
-- Neon burns a tone brighter than it is painted.
local LAVA_LIGHT = Color3.fromRGB(255, 136, 52)
local VIOLET_LIGHT = Color3.fromRGB(170, 96, 255)

local Tune = table.freeze({
	-- Nothing of a small burst past this from what the camera looks at.
	SEEN = 200,
	-- A gout: a lump of lava on an arc, a string of cubes behind it.
	GOUTS = 12,
	GOUT_FALL = 62,
	LOB = 3.4,
	-- Its lump's size over its width; how many cubes are strung behind it.
	LUMP = 1.5,
	STRUNG = 5,
	-- Nearer to the player's eye than this his blocks are thrown small, and no lava flies within LUMP_CLEAR of it.
	BLOCKS_CLEAR = 46,
	LUMP_CLEAR = 13,
	CLOUDS_NEAR = 0.28,
	DROPS_CLEAR = 64,
	-- Drips off him: how many places at once, how often each.
	DRIPS = 7,
	DRIP_RATE = 7,
	-- His light: the pool's under him while he stands, his Heart's (at rest, bare, and what a beat adds), a blow's most (VFX.md 86).
	POOL_LIGHT = 0.3,
	POOL_RANGE = 44,
	HEART_LIGHT = 0.14,
	HEART_BARE = 0.24,
	HEART_BEAT = 0.11,
	HEART_RANGE = 30,
	-- How much of both he has in a scene.
	SCENE_SHARE = 0.35,
	FLASH_MOST = 0.8,
	LIGHT_STEP = 0.02,
	-- A front of his roar: from the pool's edge to here, dust off the floor every STEP studs of it at this many places round.
	FRONT_FROM = 13,
	FRONT_TO = 62,
	-- (a layer has six emitters, and one fired twice in a frame draws one burst: five a step, one step a frame.)
	FRONT_STEP = 4,
	-- Nothing of it this near the eye.
	FRONT_CLEAR = 20,
	-- Nor much of it between the eye and him: this near (cosine) to the way to the eye, from this share of the way on.
	FRONT_ASIDE = 0.93,
	FRONT_ASIDE_FROM = 0.4,
	FRONT_ROUND = 5,
	FRONT_SPEED = 110,
	FRONT_EVERY = 0.5,
	-- The roar: a wave out of him this often, this fast, this many ways round.
	ROAR_EVERY = 0.24,
	ROAR_SPEED = 62,
	ROAR_WAYS = 14,
	-- A ray of his: how long, how narrow at its root, and how it is drawn back in; and the last ones, all at once.
	RAY_LONG = 91,
	RAY_TAPER = 0.3,
	RAY_BACK = 0.3,
	-- How far one may lean to the lens. One that goes up higher than this stands so many studs behind where it comes out of and leans away: he is dark before it.
	RAY_NEARS = 0.08,
	RAY_BEHIND_FROM = 0.28,
	RAY_BEHIND = 15,
	RAY_LEANS = 0.18,
	-- How much of his own turning about they take: all of it, and they close up into one sheaf as he throws himself back.
	RAY_FOLLOWS = 0.3,
	RAY_LAST_LONG = 130,
	RAY_CLOSES = 0.85,
	GLEAM_TINT = Color3.fromRGB(176, 92, 255),
	-- The sparks off each eye: how many a second, how big against the T-Rex's own, how fast.
	SPARKS = 9,
	SPARK_SIZE = 0.42,
	SPARK_SPEED = NumberRange.new(2.4, 4.6),
	GLEAM_HEART = Color3.fromRGB(248, 238, 255),
	BREATH_FIRE = Color3.fromRGB(255, 120, 24),
	BREATH_VIOLET = Color3.fromRGB(160, 72, 255),
	-- A lid over one of his eyes, in his head's frame (his left).
	LID = Vector3.new(1.9, 1.3, 1.95),
	LID_AT = Vector3.new(2.53, 2.17, 3.36),
	LID_COLOR = Color3.fromRGB(22, 17, 28),
	LID_FADES = 1.6,
	-- In a scene: his rocks this much smaller, and his crystal's splinters, shares of the one he throws.
	PEBBLE = 0.42,
	SHARDS = table.freeze({ 0.16, 0.22, 0.3 }),
	-- His voice at a lens (storyScene's Jets and Waves): a wave each so often, how it grows, and how it is paced.
	VOICE = table.freeze({
		Size = 2.7,
		Rate = 1.6,
		Clear = 8,
		Open = table.freeze({ 40, 66 }),
		Brow = 0.08,
		Shrink = 0.88,
	}),
	-- When his body pushes it on, as shares of it, and how fast that is spent.
	PUSHES = table.freeze({ 0 }),
	PUSH_GOES = 7,
	-- How much of the roof lets go of itself through it in a scene.
	ROAR_LITTLE = 0.3,
	WAVES = 4,
	WAVE_EVERY = 0.16,
	WAVE_SECONDS = 0.42,
	-- In a scene no lava hangs nearer the lens than this.
	LENS_CLEAR = 8,
	-- And no stone is thrown by it nearer than this.
	ROCK_CLEAR = 15,
	-- What a roar into the lens spits, of its usual.
	ROAR_SCENE = 0.5,
	-- The roof sheds at spots this far apart as a wave gets there.
	SHED_STEP = 17,
	SHED_LEAST = 14,
	SHED_REACH = 62,
	ROOF_LOOK = 80,
	PIECES = 72,
	-- A splash: ropes of cubes thrown up round what breaks out, falling at this; how many at once on High, and how fast they lean out.
	TONGUES = 28,
	TONGUE_FALL = 74,
	TONGUE_OUT = 11,
	-- The wall of lava round him as he breaks out: from this many places, so many a second from each.
	WALL_WAYS = 10,
	-- How big a puff out of his chest is.
	SMOKE = 9,
	WALL_RATE = 22,
})

-- A splash's rope, by size, count and share of its speed. IsHigh: on High alone (a burst of two is never thinned: fxBudget).
local TONGUE_LAYERS = table.freeze({
	table.freeze({ Name = "Foot", Size = 2.7, Spread = 9, Count = 2, From = 0.3, To = 0.62, IsHigh = true }),
	table.freeze({ Name = "Body", Size = 1.9, Spread = 5, Count = 4, From = 0.5, To = 0.92, IsHigh = false }),
	table.freeze({ Name = "Tips", Size = 1.15, Spread = 4, Count = 3, From = 0.86, To = 1.08, IsHigh = false }),
})

-- A place on him: its Offset in the bone's own frame, and how wide the lava runs there.
export type TSpot = { Bone: string, Offset: Vector3, Width: number? }
-- A lump of lava on its arc: a great cube and the smaller ones strung out behind it. Busy until what it threw last is dead.
type TGout = { Host: Attachment, Head: ParticleEmitter, Tail: ParticleEmitter, FreeAt: number }
type TDrip = { Spot: TSpot, Emitter: ParticleEmitter, Host: Attachment }
type TLamp = { Light: PointLight, Host: Attachment, Lit: number }
type TShed = { From: Vector3, At: number }
-- A front of his roar on its way out: how far it is, and how far its dust has been thrown.
type TFront = { At: Vector3, From: number, Thrown: number, Turn: number, IsOverLava: boolean }
type TRoar = {
	Mouth: () -> (Vector3?, Vector3?),
	Floor: Vector3,
	EndsAt: number,
	NextAt: number,
	FrontAt: number,
	Count: number,
	From: number,
	IsOverLava: boolean,
	WaveAt: number,
}
type TChurn = { Part: Part, Lava: ParticleEmitter, Embers: ParticleEmitter }
type TJets = { Part: Part, Emitters: { ParticleEmitter } }
type TWays = { Part: Part, Blown: { ParticleEmitter }, Rolls: { ParticleEmitter } }
type TWall = { Hosts: { Attachment }, Emitters: { ParticleEmitter }, EndsAt: number }
type TRake = {
	Host: Attachment,
	Near: Attachment,
	Far: Attachment,
	Trail: Trail,
	Emitters: { ParticleEmitter },
	Hand: (() -> (Vector3?, Vector3?))?,
	EndsAt: number,
	Last: Vector3?,
	SlabAt: Vector3,
}
-- One rope of a splash: cubes thrown one way at many speeds (TONGUE_LAYERS), so that they stand over one another from the lava to its tip.
type TTongue = { Host: Attachment, Layers: { ParticleEmitter }, FreeAt: number }
type TRoof = { Host: Attachment, Dust: ParticleEmitter, Grit: ParticleEmitter }

local boneOf: ((name: string) -> CFrame?)? = nil
-- His lava's top at the middle of his pool.
local surface = Vector3.zero
local clock = 0
local random = Random.new()
local gouts: { TGout } = {}
local drips: { TDrip } = {}
local dripsUntil = 0
local ringedAt = -1
local pieces = thrownPieces.NewPool("CoreGiantPieces", Tune.PIECES)
pieces.Landed = thrownPieces.BrickLanded
local rocks: { BasePart } = {}
local flash: TLamp? = nil
local flashFrom, flashSeconds, flashPeak, flashRange = 0, 1, 0, 0
local poolLamp: TLamp? = nil
local poolLit, poolWants = 0, 0
local heartLamp: TLamp? = nil
local roar: TRoar? = nil
local fronts: { TFront } = {}
local jets: TJets? = nil
local ways: TWays? = nil
local sheds: { TShed } = {}
local roof: TRoof? = nil
local churn: TChurn? = nil
local wall: TWall? = nil
local tongues: { TTongue } = {}
local rake: TRake? = nil
-- Where he is on his way under the floor, while he is, and when that last threw.
local wayAt: Vector3? = nil
local passedAt = 0
local wasStill = false
local leakSpots: { TSpot }? = nil
local leakFrom, leakSeconds, leakedAt = 0, 1, 0

-- His light breaks out in the violet of his crystals, not in the fire of his Heart.
local function isRayViolet(): boolean
	return giantScenes.LIGHT.Rays == "Violet"
end

-- In a scene the lens is right by him, and in the fight what he breaks may be by the player's eye: what is a block from across the pool is a square there.
local SMALL: { [string]: string } = {
	Lava = "FireChips",
	Skin = "RockChips",
	Chunks = "Splinters",
	Violet = "VioletChips",
	VioletShade = "VioletChips",
}
-- And a cloud by the eye hides the fight, as many blocks flying at it do: fewer of these.
local CLOUDS: { [string]: true } = {
	Dust = true,
	Soot = true,
	Press = true,
	VioletChips = true,
	FireChips = true,
	FireStreaks = true,
	FireBars = true,
}
local function small(list: { { any } }): { { any } }
	local made: { { any } }, at: { [string]: number } = {}, {}
	for _, row in list do
		local name = SMALL[row[1]] or row[1]
		-- One layer is fired once a frame.
		local known = at[name]
		if known then
			made[known][2] += row[2]
			continue
		end
		table.insert(made, { name, row[2] })
		at[name] = #made
	end
	return made
end

local STONE = Color3.fromRGB(150, 74, 255)

-- A knock of the view; in a scene its lens has its own, and the game lays this over it.
local function shake(at: Vector3, strength: number, felt: number)
	if not giantLens.IsOn() then creatureFx.Shake(at, strength, felt) end
end

-- In the fight and by the player's eye: a drop on its string, drawn for across the pool, is half the view tall there, and lava is studded voxels (VFX.md 105).
local function isByEye(at: Vector3): boolean
	return not giantLens.IsOn() and (at - nearView.Eye()).Magnitude < Tune.DROPS_CLEAR
end

local function burst(at: Vector3, direction: Vector3?, list: { { any } })
	if not creatureFx.IsNear(at, Tune.SEEN) then return end
	if giantLens.IsOn() then
		coreGiantLayers.Throw(at, direction, small(list))
		return
	end
	if (at - nearView.Eye()).Magnitude >= Tune.BLOCKS_CLEAR then
		coreGiantLayers.Throw(at, direction, list)
		return
	end
	local near = small(list)
	for _, row in near do
		if CLOUDS[row[1]] then row[2] = math.round(row[2] * Tune.CLOUDS_NEAR) end
	end
	coreGiantLayers.Throw(at, direction, near)
end

local function pointOf(spot: TSpot): Vector3?
	local bone = if boneOf then boneOf(spot.Bone) else nil
	return if bone then bone * spot.Offset else nil
end

-- His dust is the map's floor's, out past his shelf round `at`, as that is seen: its own colour in the map's light, a little paler so that it shows over it.
local function tintDust(at: Vector3)
	local seenOf: { Color3 } = {}
	for index = 1, 12 do
		local turn = index * math.pi / 6
		local color, ground = creatureFx.FloorAt(at + Vector3.new(math.cos(turn) * 42, 5, math.sin(turn) * 42))
		if ground then table.insert(seenOf, color) end
	end
	-- The one most of them are nearest to: a patch of moss is not its floor.
	local floor, least = nil, math.huge
	for _, color in seenOf do
		local off = 0
		for _, other in seenOf do
			off += math.abs(color.R - other.R) + math.abs(color.G - other.G) + math.abs(color.B - other.B)
		end
		if off < least then
			floor, least = color, off
		end
	end
	if not floor then return end
	local light = Lighting.Ambient:Lerp(Lighting.ColorShift_Top, 0.5)
	local most = math.max(light.R, light.G, light.B, 0.01)
	local seen = Color3.new(floor.R * light.R / most, floor.G * light.G / most, floor.B * light.B / most)
	coreGiantLayers.Tint(floor:Lerp(seen, 0.35))
end

-- Whose bones it reads, and where he stands: called as he comes.
function coreGiantFx.SetBody(bones: (name: string) -> CFrame?, at: Vector3)
	boneOf = bones
	surface = at
	coreGiantGround.SetPool(at.Y)
	coreGiantLava.SetBody(bones)
	tintDust(at)
	wayAt = nil
end

-- ============================== Light ==============================

local function newLamp(name: string, color: Color3, range: number): TLamp
	local host = creatureFx.NewHost(name)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = 0
	light.Shadows = false
	light.Enabled = false
	light.Parent = host
	return { Light = light, Host = host, Lit = 0 }
end

local function shine(lamp: TLamp, at: Vector3, bright: number)
	local lit = math.round(bright / Tune.LIGHT_STEP) * Tune.LIGHT_STEP
	if lit > 0 then lamp.Host.WorldPosition = at end
	if lit == lamp.Lit then return end
	lamp.Light.Brightness = lit
	if (lit > 0) ~= (lamp.Lit > 0) then deepLamps.Turn(lamp.Light, lit > 0) end
	lamp.Lit = lit
end

-- A blow's light on the world, gone in `seconds`.
function coreGiantFx.Flash(at: Vector3, bright: number, range: number, seconds: number, isViolet: boolean?)
	if not creatureFx.IsNear(at, Tune.SEEN) or fxBudget.Share() <= 0.4 then return end
	local lamp = flash or newLamp("CoreGiantFlash", LAVA_LIGHT, range)
	flash = lamp
	lamp.Host.WorldPosition = at
	lamp.Light.Color = if isViolet then VIOLET_LIGHT else LAVA_LIGHT
	flashPeak, flashFrom, flashSeconds, flashRange = math.min(bright, Tune.FLASH_MOST), clock, seconds, range
end

-- How bright his pool lights him and the floor round it (0 to 1), gone over to within half a second.
function coreGiantFx.PoolLight(share: number)
	poolWants = share
end

local function stepLights(dt: number)
	local lamp = flash
	if lamp and flashPeak > 0 then
		local u = math.clamp((clock - flashFrom) / flashSeconds, 0, 1)
		lamp.Light.Range = flashRange * (1 + 0.3 * u)
		shine(lamp, lamp.Host.WorldPosition, flashPeak * (1 - u) * (1 - u))
		if u >= 1 then flashPeak = 0 end
	end
	if poolWants == 0 and poolLit < 0.005 then
		if poolLamp then shine(poolLamp, surface, 0) end
		return
	end
	local under = poolLamp or newLamp("CoreGiantPoolLight", LAVA_LIGHT, Tune.POOL_RANGE)
	poolLamp = under
	poolLit += (poolWants - poolLit) * (1 - math.exp(-7 * dt))
	local breath = 1 + 0.1 * math.sin(clock * 5.3) * math.sin(clock * 3.1)
	-- One lamp: his pool's, or on its way with him.
	local lit = Tune.POOL_LIGHT * poolLit * breath * (if giantLens.IsOn() then Tune.SCENE_SHARE else 1)
	shine(under, (wayAt or surface) + UP * 5, lit)
end

-- ============================== Lava ==============================

-- Lava runs off him for about `seconds`: down his body ("Body") or his open hand's arm ("Arm"), or down `bone` alone.
function coreGiantFx.Pour(set: string, seconds: number, bone: string?)
	coreGiantLava.Pour(set, seconds, bone)
end

-- `emitter`'s cubes `size` big: written anew, they keep what the voxel's sheet is drawn bigger by.
local function lumpSize(emitter: ParticleEmitter, size: number): NumberSequence
	return coreGiantLava.Sizes(math.round(size * 4) / 4 * voxels.Grown(emitter))
end

local function buildGout(): TGout
	local host = burstHost.New("CoreGiantGout")
	local head = coreGiantLava.Cubes("Head", host, Tune.LUMP, 0, Tune.GOUT_FALL)
	local tail = coreGiantLava.Cubes("Tail", host, 1, 2.5, Tune.GOUT_FALL)
	return { Host = host, Head = head, Tail = tail, FreeAt = 0 }
end

-- Whether what leaves `at` at `velocity`, falling at `fall` for `seconds`, comes nearer the eye than it may: a cube of lava there is a wall before it.
local function passesEye(at: Vector3, velocity: Vector3, fall: number, seconds: number): boolean
	local camera = Workspace.CurrentCamera
	if not camera then return false end
	local isScene = giantLens.IsOn()
	local eye = if isScene then camera.CFrame.Position else nearView.Eye()
	local clear = if isScene then math.max(Tune.LENS_CLEAR, giantLens.Clear) else Tune.LUMP_CLEAR
	for step = 0, 6 do
		local age = seconds * step / 6
		if (at + velocity * age - UP * 0.5 * fall * age * age - eye).Magnitude < clear then return true end
	end
	return false
end

-- How long until what leaves `high` over its floor at `up` studs a second is down on it.
local function flightOf(high: number, up: number, fall: number): number
	return (up + math.sqrt(math.max(up * up + 2 * fall * high, 0))) / fall
end

-- Out of `at` at `velocity`, `wide`, down on `floor` and splashing there. False: none was free.
local function throwGout(at: Vector3, velocity: Vector3, wide: number, floor: number): boolean
	for slot = 1, Tune.GOUTS do
		local gout = gouts[slot] or buildGout()
		gouts[slot] = gout
		if clock < gout.FreeAt then continue end
		local seconds = flightOf(at.Y - floor, velocity.Y, Tune.GOUT_FALL)
		if passesEye(at, velocity, Tune.GOUT_FALL, seconds) then return true end
		local speed = velocity.Magnitude
		local way = velocity / math.max(speed, 1e-3)
		local side = way:Cross(if math.abs(way.Y) > 0.99 then Vector3.xAxis else UP).Unit
		burstHost.Place(gout.Host, CFrame.fromMatrix(at, side, way))
		-- It lands whole: it lives a little past the floor.
		local lasts = seconds * 1.25
		local head, tail = gout.Head, gout.Tail
		head.Size = lumpSize(head, wide * Tune.LUMP)
		tail.Size = lumpSize(tail, wide * 0.85)
		head.Speed, head.Lifetime = NumberRange.new(speed), NumberRange.new(lasts)
		tail.Speed, tail.Lifetime = NumberRange.new(speed * 0.74, speed * 0.97), NumberRange.new(lasts * 0.8, lasts)
		gout.FreeAt = clock + lasts
		fxBudget.Emit(head, 1, at)
		fxBudget.Emit(tail, Tune.STRUNG, at)
		local lands = at + velocity * Vector3.new(seconds, 0, seconds)
		creatureFx.Later(seconds, function()
			burst(Vector3.new(lands.X, floor + 0.3, lands.Z), UP, { { "Splash", math.round(3 + 2 * wide) } })
		end)
		return true
	end
	return false
end

-- `count` lumps of lava thrown out of `at` (from up to `reach` round it), out at up to `out` and up at up to `up` studs a second, each
-- with its string of cubes behind it.
function coreGiantFx.Gouts(at: Vector3, count: number, out: number, up: number, reach: number)
	if not creatureFx.IsNear(at, Tune.SEEN) then return end
	if isByEye(at) then
		shatteredBurst.Splash(at, reach, count * 3)
		return
	end
	local turn = random:NextNumber(0, 2 * math.pi)
	for _ = 1, math.round(count * math.max(fxBudget.Share(), 0.4)) do
		turn += 2.4
		local around = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local velocity = around * out * random:NextNumber(0.45, 1) + UP * up * random:NextNumber(0.7, 1)
		-- A few heavy ones among small ones.
		local wide = 0.8 + 1.3 * random:NextNumber() ^ 2
		if not throwGout(at + around * reach * random:NextNumber(0.4, 1), velocity, wide, surface.Y) then return end
	end
end

-- One great lump of it from `from`, down at `at` in `seconds`.
function coreGiantFx.Lob(from: Vector3, at: Vector3, seconds: number)
	if not creatureFx.IsNear(from, Tune.SEEN) then return end
	throwGout(from, (at - from) / seconds + UP * Tune.GOUT_FALL * seconds / 2, Tune.LOB, at.Y)
end

local function buildDrip(): TDrip
	local host = burstHost.New("CoreGiantDrip")
	local emitter = creatureFx.NewEmitter("Drip", SPRITES.BLOCK, host)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.SpreadAngle = Vector2.new(9, 9)
	emitter.Lifetime = NumberRange.new(0.5, 0.75)
	emitter.Speed = NumberRange.new(0.5, 3)
	emitter.Acceleration = Vector3.new(0, -58, 0)
	emitter.Size = numbers({ 0, 0.4, 0.2, 0.95, 0.8, 0.75, 1, 0 })
	emitter.Color = coreGiantLayers.Ramps.Lava
	emitter.LightEmission = 0.4
	emitter.Brightness = 1.5
	return { Spot = { Bone = "Root", Offset = Vector3.zero }, Emitter = emitter, Host = host }
end

-- Drops of lava let go off him at `spots` for `seconds`.
function coreGiantFx.Drip(spots: { TSpot }, seconds: number)
	for index = 1, math.min(#spots, Tune.DRIPS) do
		local drip = drips[index] or buildDrip()
		drips[index] = drip
		drip.Spot = spots[index]
		drip.Emitter.Rate = Tune.DRIP_RATE * fxBudget.Share()
		drip.Emitter.Enabled = true
	end
	dripsUntil = clock + seconds
end

local function stepDrips()
	if dripsUntil == 0 then return end
	local isOver = clock >= dripsUntil
	for _, drip in drips do
		local at = pointOf(drip.Spot)
		if at then burstHost.PlaceAt(drip.Host, at) end
		if isOver or not at then drip.Emitter.Enabled = false end
	end
	if isOver then dripsUntil = 0 end
end

local function buildChurn(wide: number): TChurn
	local part = dinoFx.HiddenPart("CoreGiantChurn", Vector3.new(wide, 0.2, wide * 0.8))
	local lava = creatureFx.NewEmitter("Churn", SPRITES.BLOCK, part)
	lava.EmissionDirection = Enum.NormalId.Top
	lava.SpreadAngle = Vector2.new(20, 20)
	lava.Lifetime = NumberRange.new(0.45, 0.8)
	lava.Speed = NumberRange.new(5, 13)
	lava.Acceleration = Vector3.new(0, -26, 0)
	lava.Size = numbers({ 0, 0.5, 0.35, 1.5, 0.7, 1.1, 1, 0 })
	lava.Color = houseFire.LATE_RAMP
	lava.LightEmission = 0.4
	lava.Brightness = 1.5
	local embers = creatureFx.NewEmitter("Embers", SPRITES.BLOCK, part)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.SpreadAngle = Vector2.new(25, 25)
	embers.Lifetime = NumberRange.new(2, 3.4)
	embers.Speed = NumberRange.new(5, 11)
	embers.Acceleration = Vector3.new(0, 2, 0)
	embers.Drag = 0.5
	embers.Size = numbers({ 0, 0.45, 0.7, 0.36, 1, 0 })
	embers.Transparency = FLICKER
	embers.Color = houseFire.RAMP
	embers.LightEmission = 0.8
	part.Parent = Workspace.Terrain
	return { Part = part, Lava = lava, Embers = embers }
end

-- The lava working round him where he stands in it, over `wide` studs: `share` 0 still, 1 as he stands, more as he moves.
function coreGiantFx.Churn(share: number, wide: number)
	if share <= 0 and not churn then return end
	local made = churn or buildChurn(wide)
	churn = made
	made.Part.CFrame = CFrame.new(surface + UP * 0.1)
	made.Lava.Rate = 26 * share * fxBudget.Share()
	made.Embers.Rate = 9 * math.min(share, 1.4) * fxBudget.Share()
	made.Lava.Enabled = share > 0
	made.Embers.Enabled = share > 0
end

local function buildWall(): TWall
	local hosts, list = {}, {}
	for index = 1, Tune.WALL_WAYS do
		local way = burstHost.New("CoreGiantWall")
		hosts[index] = way
		-- Two of the lava to one of its skin.
		local isSkin = index % 3 == 0
		local lava = creatureFx.NewEmitter("Wall", SPRITES.BLOCK, way)
		lava.EmissionDirection = Enum.NormalId.Top
		lava.SpreadAngle = Vector2.new(11, 11)
		lava.Lifetime = NumberRange.new(1, 1.5)
		lava.Speed = NumberRange.new(34, 64)
		lava.Acceleration = Vector3.new(0, -66, 0)
		lava.Size = numbers({ 0, 1.5, 0.2, 3.1, 0.7, 2.3, 1, 0.6 })
		lava.Color = if isSkin then ramp(Flame.Burnt, ROCK.Deep) else coreGiantLayers.Ramps.Lava
		lava.LightEmission = if isSkin then 0 else 0.35
		lava.Brightness = if isSkin then 1 else 1.4
		list[index] = lava
	end
	return { Hosts = hosts, Emitters = list, EndsAt = 0 }
end

-- A wall of lava thrown up all round `at`, `reach` out, for `seconds`; `fast`: how many times as fast as his rising throws it (its height goes by the square of it).
function coreGiantFx.Wall(at: Vector3, reach: number, seconds: number, fast: number?)
	if not creatureFx.IsNear(at, Tune.SEEN) then return end
	local made = wall or buildWall()
	wall = made
	made.EndsAt = clock + seconds
	for index, lava in made.Emitters do
		burstHost.Place(
			made.Hosts[index],
			CFrame.new(at)
				* CFrame.Angles(0, index / Tune.WALL_WAYS * 2 * math.pi, 0)
				* CFrame.new(0, 0, -reach)
				* CFrame.Angles(-0.2, 0, 0)
		)
		lava.Rate = Tune.WALL_RATE * fxBudget.Share()
		lava.Speed = NumberRange.new(34 * (fast or 1), 64 * (fast or 1))
		lava.Enabled = true
	end
end

local function stepWall()
	local made = wall
	if not made or made.EndsAt == 0 or clock < made.EndsAt then return end
	made.EndsAt = 0
	for _, lava in made.Emitters do
		lava.Enabled = false
	end
end

local function buildTongue(): TTongue
	local host = burstHost.New("CoreGiantTongue")
	local layers = table.create(#TONGUE_LAYERS)
	for index, layer in TONGUE_LAYERS do
		layers[index] = coreGiantLava.Cubes(layer.Name, host, layer.Size, layer.Spread, Tune.TONGUE_FALL)
	end
	return { Host = host, Layers = layers, FreeAt = 0 }
end

-- Lava thrown up in a crown of `count` ropes round `at`, `reach` out, at `up` studs a second: what a great thing breaking out of it, or going
-- under, leaves of its surface. Each climbs, leans out, strings out into cubes and falls back.
function coreGiantFx.Splash(at: Vector3, reach: number, count: number, up: number)
	if not creatureFx.IsNear(at, Tune.SEEN) then return end
	if isByEye(at) then
		shatteredBurst.Splash(at, reach, count * 4)
		return
	end
	local isHigh = fxBudget.Share() >= 1
	local left = math.round(count * math.max(fxBudget.Share(), 0.5))
	local step = 2 * math.pi / left
	local turn = random:NextNumber(0, step)
	for slot = 1, Tune.TONGUES do
		if left <= 0 then return end
		local tongue = tongues[slot] or buildTongue()
		tongues[slot] = tongue
		if clock < tongue.FreeAt then continue end
		left -= 1
		turn += step * random:NextNumber(0.75, 1.25)
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local foot = at - UP * 0.3 + out * reach * random:NextNumber(0.85, 1.1)
		local own = up * random:NextNumber(0.62, 1.08)
		local velocity = UP * own + out * Tune.TONGUE_OUT
		local seconds = 2 * own / Tune.TONGUE_FALL
		if passesEye(foot, velocity, Tune.TONGUE_FALL, seconds) then continue end
		burstHost.Place(tongue.Host, CFrame.fromMatrix(foot, UP:Cross(out), velocity.Unit))
		tongue.FreeAt = clock + seconds * 1.1
		for index, layer in TONGUE_LAYERS do
			if layer.IsHigh and not isHigh then continue end
			local emitter = tongue.Layers[index]
			emitter.Speed = NumberRange.new(own * layer.From, own * layer.To)
			-- (Down in the lava again by the end of it: what is under is not seen.)
			emitter.Lifetime = NumberRange.new(seconds * layer.To * 0.9, seconds * layer.To * 1.1)
			fxBudget.Emit(emitter, layer.Count, foot)
		end
		local lands = foot + out * Tune.TONGUE_OUT * seconds
		creatureFx.Later(seconds, function()
			burst(lands + UP * 0.5, UP, { { "Splash", 2 } })
		end)
	end
end

-- ============================== Rock ==============================

local function rockParts(): { BasePart }
	if #rocks > 0 then return rocks end
	for index, size in { Vector3.new(1.2, 1, 1), Vector3.new(1.8, 1.4, 1.6), Vector3.new(2.6, 2, 2.2) } do
		local rock = dinoFx.HiddenPart(`Rock{index}`, size)
		rock.Transparency = 0
		rock.Material = Enum.Material.Plastic
		rock.MaterialVariant = "Studs"
		rock.Color = ROCK.Full
		rocks[index] = rock
	end
	return rocks
end

local pebbles: { BasePart } = {}
local function pebbleParts(): { BasePart }
	if #pebbles == 0 then
		for index, rock in rockParts() do
			local pebble = rock:Clone()
			pebble.Size = rock.Size * Tune.PEBBLE
			pebbles[index] = pebble
		end
	end
	return pebbles
end

-- His own crystal, small: the one he throws, as splinters.
local shards: { BasePart } = {}
local function shardParts(): { BasePart }
	if #shards > 0 then return shards end
	local models = ReplicatedStorage.Models:FindFirstChild("CoreGiant")
	local whole = if models then models:FindFirstChild("CrystalSpear") else nil
	if not whole or not whole:IsA("BasePart") then return pebbleParts() end
	for index, size in Tune.SHARDS do
		local shard = whole:Clone()
		shard.Name = `Shard{index}`
		shard.Size = whole.Size * size
		shard.Transparency = 0
		shard.Anchored, shard.CanCollide, shard.CanQuery, shard.CanTouch, shard.CastShadow =
			false, false, false, false, false
		shards[index] = shard
	end
	return shards
end

-- `count` rocks in `colors` thrown out of `at`, out at `out` and up at `up` studs a second at most, over a floor at `floor`.
local function throwRocks(colors: { Color3 }, at: Vector3, count: number, out: number, up: number, floor: number)
	local templates = rockParts()
	-- In a scene: pebbles, and splinters of his own crystal.
	if giantLens.IsOn() then templates = if colors[1] == STONE then shardParts() else pebbleParts() end
	for index = 1, thrownPieces.Allowed(pieces, math.round(count * dinoFx.SolidShare()), creatureFx.DistanceTo(at)) do
		local turn = random:NextNumber(0, 2 * math.pi)
		thrownPieces.Throw(
			pieces,
			templates[index % #templates + 1],
			if templates == shards and #shards > 0 then nil else colors[random:NextInteger(1, #colors)],
			at + random:NextUnitVector() * 1.2,
			giantLens.Past(
				at,
				Vector3.new(math.cos(turn), 0, math.sin(turn)) * out * random:NextNumber(0.4, 1)
					+ UP * up * random:NextNumber(0.5, 1),
				Tune.ROCK_CLEAR
			),
			floor
		)
	end
end
local STONES = { STONE, Color3.fromRGB(96, 34, 190), Color3.fromRGB(206, 160, 255) }
local ROCKS = { ROCK.Full, ROCK.Deep, Color3.fromRGB(90, 78, 82) }

-- The rock over his back let go: at each of `spots`, chunks that tumble down off him, dust behind them.
function coreGiantFx.Shed(spots: { Vector3 }, size: number)
	-- A few a frame: a layer has six emitters, and one fired twice in a frame draws one of its bursts.
	for index, spot in spots do
		creatureFx.Later(math.floor((index - 1) / 4) * 0.05, function()
			burst(spot, UP, { { "Dust", math.round(3 * size) }, { "Grit", math.round(5 * size) } })
			throwRocks(ROCKS, spot, math.round(3 * size), 9, 10, surface.Y)
		end)
	end
end

-- ============================== His rise ==============================

-- A blow from under his pool at `at`, `hard` 0 to 1: light and spray out of the cracks round it, up to `reach` out.
function coreGiantFx.Under(at: Vector3, hard: number, reach: number)
	for _ = 1, 3 do
		local turn, far = random:NextNumber(0, 2 * math.pi), math.sqrt(random:NextNumber()) * reach
		burst(at + Vector3.new(math.cos(turn) * far, 0.6, math.sin(turn) * far), UP, {
			{ "Splash", math.round(3 + 4 * hard) },
			{ "Embers", math.round(1 + 3 * hard) },
			{ "Pool", 1 },
		})
	end
	shake(at, 0.35 + 0.8 * hard, 90)
end

-- The pool he is on his way to: every blow from under it harder (`hard` 0 to 1), its lava standing up out of the cracks.
function coreGiantFx.Boil(at: Vector3, hard: number, reach: number)
	coreGiantFx.Under(at, 0.3 + 0.7 * hard, reach * 0.8)
	coreGiantFx.Splash(at, reach * 0.55, math.round(2 + 3 * hard), 20 + 22 * hard)
end

-- His hand out of the lava at `at`.
function coreGiantFx.HandOut(at: Vector3)
	-- (The lava it lifts is lavaTouch's.)
	burst(at, UP, { { "FireStreaks", 5 }, { "Embers", 5 }, { "FireGlow", 1 } })
	coreGiantFx.Flash(at + UP * 4, 0.4, 40, 0.5)
	shake(at, 0.8, 90)
end

-- A hand flat on the floor at `at`, `size` 1 the first and hardest: the floor's dust pressed out from under it, lava off the hand, and
-- with `isClub` splinters off his club.
function coreGiantFx.Palm(at: Vector3, color: Color3, size: number, isClub: boolean?)
	lavaTouch.Told(at, 7)
	burst(at + UP * 0.8, UP, {
		{ "Dust", math.round(9 * size) },
		{ "Grit", math.round(14 * size) },
		{ "Splash", math.round(9 * size) },
		{ "FireStreaks", math.round(6 * size) },
		{ "FireBars", math.round(5 * size) },
		{ "Splinters", if isClub then math.round(12 * size) else 0 },
		{ "VioletBars", if isClub then 4 else 0 },
	})
	-- One ring a frame, whichever lands first: its throws are one set, and fired twice in a frame they draw once (his hand set down as his
	-- crystal lands).
	if ringedAt ~= clock and not isByEye(at) then
		ringedAt = clock
		creatureFx.Ring("RingSoot", math.round(3 * size), at + UP * 0.6, 1.5)
	end
	throwRocks({ color, color:Lerp(Color3.new(), 0.2) }, at + UP, math.round(7 * size), 20, 30, at.Y)
	coreGiantFx.Flash(at + UP * 3, 0.45 * size, 38, 0.3)
	shake(at, 2 * size, 100)
end

-- The floor giving under a hand that carries him, at `at`: no blow, so no ring and no light of its own.
function coreGiantFx.Lean(at: Vector3, color: Color3)
	burst(at + UP * 0.6, UP, {
		{ "Dust", 1 },
		{ "Grit", 9 },
		{ "Splash", 5 },
	})
	throwRocks({ color, color:Lerp(Color3.new(), 0.2) }, at + UP * 0.6, 3, 9, 14, at.Y)
	coreGiantFx.Gouts(at, 5, 8, 16, 4)
end

-- All of him out of it: the biggest burst of his fight, a wall of lava round him (`reach` out) and him coming up through the middle.
function coreGiantFx.Break(at: Vector3, reach: number)
	-- This is the whole answer to it: from him only what hangs on him and drips.
	lavaTouch.Told(at, reach, 1)
	for index = 1, 4 do
		local turn = index * math.pi / 2 + 0.6
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		burst(at + out * reach * 0.55 + UP, UP + out * 0.35, {
			{ "Lava", 14 },
			{ "Skin", 9 },
			{ "FireStreaks", 6 },
		})
	end
	coreGiantFx.Wall(at + UP * 0.3, reach * 0.72, 0.4)
	burst(at + UP * 2, UP, {
		{ "FireCore", 1 },
		{ "FireBars", 10 },
		{ "FireGlow", 2 },
		{ "Embers", 14 },
		{ "Soot", 5 },
	})
	coreGiantFx.Gouts(at + UP, 8, 24, 58, reach * 0.7)
	coreGiantFx.Flash(at + UP * 8, 0.8, 70, 0.9)
	shake(at, 3, 130)
end

-- ============================== His roar ==============================

local function buildJets(): TJets
	local part = dinoFx.HiddenPart("CoreGiantJets", Vector3.one * 0.2)
	local list = {}
	-- A hollow cone (VFX.md 132): out of the jaws and past the lens on every side, the middle clear.
	for index = 1, 10 do
		local way = Instance.new("Attachment")
		local lean = if index % 2 == 0 then 0.42 else 0.72
		way.CFrame = CFrame.Angles(0, 0, index / 10 * 2 * math.pi) * CFrame.Angles(lean, 0, 0)
		way.Parent = part
		local spit = creatureFx.NewEmitter("Spit", SPRITES.BLOCK, way)
		spit.EmissionDirection = Enum.NormalId.Front
		spit.SpreadAngle = Vector2.new(9, 9)
		spit.Lifetime = NumberRange.new(0.35, 0.6)
		spit.Speed = NumberRange.new(38, 66)
		spit.Drag = 2
		spit.Acceleration = Vector3.new(0, -14, 0)
		spit.Size = numbers({ 0, 0.9, 0.3, 1.4, 0.8, 0.8, 1, 0 })
		spit.Color = houseFire.LATE_RAMP
		spit.LightEmission = 0.5
		spit.Brightness = 1.4
		list[index] = spit
	end
	part.Parent = Workspace.Terrain
	return { Part = part, Emitters = list }
end

local function buildWays(): TWays
	local part = dinoFx.HiddenPart("CoreGiantRoar", Vector3.one * 0.2)
	local blown, rolls = {}, {}
	for index = 1, Tune.ROAR_WAYS do
		local turn = CFrame.Angles(0, index / Tune.ROAR_WAYS * 2 * math.pi, 0)
		-- Embers that were rising, taken by the air and bent flat.
		local high = Instance.new("Attachment")
		high.CFrame = turn * CFrame.new(0, 7, -9)
		high.Parent = part
		local ember = creatureFx.NewEmitter("Blown", SPRITES.BLOCK, high)
		ember.EmissionDirection = Enum.NormalId.Top
		ember.SpreadAngle = Vector2.new(28, 28)
		ember.Lifetime = NumberRange.new(0.8, 1.25)
		ember.Speed = NumberRange.new(9, 20)
		ember.Acceleration = turn.LookVector * 62 - UP * 9
		ember.Size = numbers({ 0, 0.55, 0.7, 0.5, 1, 0 })
		ember.Color = houseFire.RAMP
		ember.LightEmission = 0.8
		blown[index] = ember
		-- Dust rolled out along the floor on the front of it.
		local low = Instance.new("Attachment")
		low.CFrame = turn * CFrame.new(0, 0.9, -11)
		low.Parent = part
		local dust = creatureFx.NewEmitter("Roll", SPRITES.PUFF, low)
		dust.EmissionDirection = Enum.NormalId.Front
		dust.SpreadAngle = Vector2.new(13, 3)
		dust.Lifetime = NumberRange.new(0.75, 1.05)
		dust.Speed = NumberRange.new(Tune.ROAR_SPEED * 0.8, Tune.ROAR_SPEED)
		dust.Drag = 1.6
		dust.Size = numbers({ 0, 1.4, 0.3, 2.8, 1, 3.8 })
		dust.Transparency = numbers({ 0, 0.35, 0.5, 0.6, 1, 1 })
		dust.LightEmission = 0
		coreGiantLayers.Dusty(dust)
		rolls[index] = dust
	end
	part.Parent = Workspace.Terrain
	return { Part = part, Blown = blown, Rolls = rolls }
end

local function buildRoof(): TRoof
	local host = burstHost.New("CoreGiantRoof")
	local dust = creatureFx.NewEmitter("Dust", SPRITES.PUFF, host)
	dust.EmissionDirection = Enum.NormalId.Bottom
	dust.SpreadAngle = Vector2.new(70, 70)
	dust.Lifetime = NumberRange.new(1.4, 2.2)
	dust.Speed = NumberRange.new(3, 11)
	dust.Drag = 1.2
	dust.Acceleration = Vector3.new(0, -17, 0)
	dust.Size = numbers({ 0, 2, 0.4, 5, 1, 7.5 })
	dust.Transparency = numbers({ 0, 0.45, 0.5, 0.65, 1, 1 })
	coreGiantLayers.Dusty(dust)
	local grit = creatureFx.NewEmitter("Grit", SPRITES.BLOCK, host)
	grit.EmissionDirection = Enum.NormalId.Bottom
	grit.SpreadAngle = Vector2.new(32, 32)
	grit.Lifetime = NumberRange.new(1, 1.35)
	grit.Speed = NumberRange.new(1, 12)
	grit.Acceleration = Vector3.new(0, -64, 0)
	grit.Size = numbers({ 0, 1.1, 0.85, 0.9, 1, 0 })
	grit.Color = ramp(ROCK.Pale, ROCK.Full, ROCK.Deep)
	return { Host = host, Dust = dust, Grit = grit }
end

-- He roars out of `mouth` (where, and which way) for `seconds` over `floor`: a wave of air out of him again and again, what hangs in it
-- bent flat, dust rolled along the floor, and the roof letting go of itself as each gets there.
-- `isOverLava`: no floor is left under him, and no dust to roll.
function coreGiantFx.Roar(mouth: () -> (Vector3?, Vector3?), floor: Vector3, seconds: number, isOverLava: boolean?)
	roar = {
		IsOverLava = isOverLava == true,
		Mouth = mouth,
		Floor = floor,
		EndsAt = clock + seconds,
		NextAt = clock,
		FrontAt = clock,
		Count = 0,
		From = clock,
		WaveAt = clock,
	}
	local at, way = mouth()
	if at and way then
		if not giantLens.IsOn() then
			-- Seen from right before him, down over his chin: nothing passes his eyes.
			local out = if creatureFx.IsEntrance() then (way * 0.4 - UP).Unit else way
			burst(at, out, { { "FireBars", 12 }, { "FireGlow", 1 }, { "FireStreaks", 6 }, { "Embers", 6 } })
		end
		coreGiantFx.Flash(at + way * 3, 0.7, 60, 0.7)
	end
	table.clear(sheds)
	for x = -4, 4 do
		for z = -4, 4 do
			local off = Vector3.new(x + random:NextNumber(-0.4, 0.4), 0, z + random:NextNumber(-0.4, 0.4))
				* Tune.SHED_STEP
			local far = off.Magnitude
			if far < Tune.SHED_LEAST or far > Tune.SHED_REACH then continue end
			if
				random:NextNumber()
				> (0.25 + 0.5 * fxBudget.Share()) * (if giantLens.IsOn() then Tune.ROAR_LITTLE else 1)
			then
				continue
			end
			local when = 0.1 + far / Tune.ROAR_SPEED + random:NextNumber(0, seconds * 0.6)
			table.insert(sheds, { From = floor + off, At = clock + when })
		end
	end
end

-- One front of it let go at `floor`: streaks of air off him at every height, and the pool's lava blown out over its edge.
local function letFront(floor: Vector3, isOverLava: boolean)
	table.insert(fronts, {
		At = floor,
		From = clock,
		Thrown = Tune.FRONT_FROM - Tune.FRONT_STEP,
		Turn = 0,
		IsOverLava = isOverLava,
	})
	for index = 1, 6 do
		local turn = (index + random:NextNumber(-0.4, 0.4)) * 2 * math.pi / 6
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		burst(floor + out * 11 + UP * random:NextNumber(2, 15), out, { { "Gust", 6 } })
	end
	coreGiantFx.Splash(floor, Tune.FRONT_FROM * 0.86, 7, 27)
	shake(floor, 2.2, 140)
end

local function stepFronts()
	local eye = nearView.Eye()
	for at = #fronts, 1, -1 do
		local front = fronts[at]
		local reach = Tune.FRONT_FROM + (clock - front.From) * Tune.FRONT_SPEED
		if front.Thrown + Tune.FRONT_STEP > reach then continue end
		front.Thrown += Tune.FRONT_STEP
		if front.Thrown > Tune.FRONT_TO then
			table.remove(fronts, at)
			continue
		end
		-- Each step's between the last one's.
		front.Turn += 0.5 + random:NextNumber(-0.12, 0.12)
		local toEye = (eye - front.At) * Vector3.new(1, 0, 1)
		local far = toEye.Magnitude
		for index = 1, Tune.FRONT_ROUND do
			local turn = (index + front.Turn) * 2 * math.pi / Tune.FRONT_ROUND
			local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
			local over = front.At + out * front.Thrown + UP * 4
			-- It breaks round who looks at it, never over their view of him.
			local isAcross = out:Dot(toEye) > Tune.FRONT_ASIDE * far
				and front.Thrown > Tune.FRONT_ASIDE_FROM * far
				and front.Thrown < far
			if isAcross or (over - eye).Magnitude < Tune.FRONT_CLEAR then continue end
			local _, floor = coreGiantGround.At(over)
			if floor then
				burst(
					floor + UP * 0.6,
					(out + UP * 0.2).Unit,
					if front.IsOverLava
						then { { "Splash", 2 }, { "Embers", 2 } }
						else { { "Press", if giantLens.IsOn() then 0 else 5 }, { "Grit", 1 } }
				)
			end
		end
	end
end

-- His voice out of his mouth at a lens: the Queens' jets in the fire of his throat, and thin waves of air. Its silk is hers.
local JET_PAINTS: { [string]: ColorSequence } = {
	Streak = ramp(Color3.fromRGB(255, 236, 190), Color3.fromRGB(255, 150, 40), Color3.fromRGB(214, 58, 10)),
	Breath = ramp(Color3.fromRGB(255, 190, 110), Color3.fromRGB(170, 84, 60)),
	Spit = ramp(Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 84, 14)),
}
local WAVE_COLORS = { Color3.fromRGB(255, 214, 160), Color3.fromRGB(255, 92, 20) }
local voice: Jets.TJets? = nil
local waves: { Waves.TWave } = {}
local rings: { Waves.TRing } = {}
local waveIndex = 0

local function callOut(running: TRoar, at: Vector3, way: Vector3, dt: number)
	local blown = voice
	if not blown then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		local kit = if effects then effects:FindFirstChild("SpiderFx") else nil
		local screech = if kit then kit:FindFirstChild("Screech") else nil
		if not screech then return end
		blown = Jets.New(Tune.VOICE, screech, Workspace.Terrain, nil, JET_PAINTS)
		voice = blown
	end
	local since, left = clock - running.From, running.EndsAt - clock
	-- One voice, hardest as it starts, and cut.
	local gone, pushed = since / (running.EndsAt - running.From), 0
	for index, push in Tune.PUSHES do
		if gone >= push then pushed = (0.4 + 0.12 * index) * math.exp((push - gone) * Tune.PUSH_GOES) end
	end
	local swell = 0.72 + pushed
	local hard = math.min(since / 0.12, 1) * math.min(left / 0.12, 1) * swell
	Jets.Step(blown, at, way, hard, dt)
	if clock < running.WaveAt or left < 0.2 then return end
	running.WaveAt = clock + Tune.WAVE_EVERY
	waveIndex = waveIndex % Tune.WAVES + 1
	local wave = waves[waveIndex]
	if not wave then
		wave = Waves.New(Workspace.Terrain)
		waves[waveIndex] = wave
	end
	local ring = Waves.Ring({
		T = clock,
		Seconds = Tune.WAVE_SECONDS,
		At = at,
		Way = way,
		From = 1.4,
		To = 14 + 7 * hard,
		Bright = 0.6,
		Thick = 0.55,
		Drift = 7,
		Square = 2.3,
		Colors = WAVE_COLORS,
	}, wave)
	Waves.Place(ring, at + way * 2, way)
	rings[waveIndex] = ring
end

local function stepWaves()
	for _, ring in rings do
		if not ring.IsOver then Waves.Step(ring, clock) end
	end
end

local function stepRoar(dt: number)
	stepFronts()
	local running = roar
	if not running then return end
	local made, round = jets or buildJets(), ways or buildWays()
	jets, ways = made, round
	local at, way = running.Mouth()
	local isOver = clock >= running.EndsAt or not at or not way
	local camera = Workspace.CurrentCamera
	local isScene = giantLens.IsOn() and camera ~= nil
	local isNear = (isScene or creatureFx.IsEntrance()) and camera ~= nil
	-- In a scene its hollow middle is on the lens itself, and it is the house's voice; in an entrance with none, what would
	-- cross his brow is not spat at all.
	if at and isNear then way = (camera.CFrame.Position - at).Unit end
	if at and way then made.Part.CFrame = CFrame.lookAlong(at, way) end
	if running.Count == 0 or isOver then
		for _, spit in made.Emitters do
			spit.Rate = 11 * fxBudget.Share() * (if isNear then Tune.ROAR_SCENE else 1)
			local lean = (spit.Parent :: Attachment).CFrame.LookVector.Y
			spit.Enabled = not isOver and not isScene and (not isNear or lean < 0.1)
		end
	end
	if isOver then
		roar = nil
		return
	end
	if isScene and at and way then callOut(running, at, way, dt) end
	if clock >= running.FrontAt then
		-- In a scene the one it starts with: the place does not rain through it.
		running.FrontAt += if isScene then math.huge else Tune.FRONT_EVERY
		letFront(running.Floor, running.IsOverLava)
	end
	if clock < running.NextAt then return end
	running.NextAt = clock + Tune.ROAR_EVERY
	running.Count += 1
	round.Part.CFrame = CFrame.new(running.Floor)
	local grains = if isScene then 1 else 3
	for index = 1, Tune.ROAR_WAYS do
		-- Half of them a wave, the next takes the rest.
		if (index + running.Count) % 2 == 0 then
			fxBudget.Emit(round.Blown[index], grains, running.Floor)
		elseif not running.IsOverLava then
			fxBudget.Emit(round.Rolls[index], grains, running.Floor)
		end
	end
	shake(running.Floor, 1.5, 140)
end

local function stepSheds()
	for index = #sheds, 1, -1 do
		local shed = sheds[index]
		if clock < shed.At then continue end
		table.remove(sheds, index)
		local result = sightCast(shed.From + UP * 4, UP * Tune.ROOF_LOOK)
		if not result then continue end
		local over = roof or buildRoof()
		roof = over
		burstHost.PlaceAt(over.Host, result.Position - UP * 0.5)
		-- What falls is seen from under it: its budget is the floor's there.
		fxBudget.Emit(over.Dust, 4, shed.From)
		fxBudget.Emit(over.Grit, 6, shed.From)
		local color = result.Instance.Color
		throwRocks({ color, color:Lerp(Color3.new(), 0.25) }, result.Position - UP, 1, 4, 0, shed.From.Y)
		-- One place a frame: the one emitter draws one burst.
		return
	end
end

-- ============================== His eyes and his Heart ==============================

-- His eyes catch light at `eyes`, looking `way`.
function coreGiantFx.Eyes(eyes: { Vector3 }, way: Vector3)
	for _, eye in eyes do
		burst(eye + way * 0.6, way, { { "VioletCore", 1 }, { "VioletBars", 4 } })
	end
	if eyes[1] then coreGiantFx.Flash(eyes[1] + way * 4, 0.3, 26, 0.4, true) end
end

-- His eyes are one mesh: one of them is out under a lid of its own, dark, that fills its socket. `isLeft`: his left.
local lids: { [boolean]: BasePart } = {}
local lidGoes: { [boolean]: { From: number, To: number, At: number, Seconds: number } } = {}
function coreGiantFx.Lid(isLeft: boolean, isOver: boolean, seconds: number)
	local lid = lids[isLeft]
	if not lid then
		if not isOver then return end
		lid = dinoFx.HiddenPart("CoreGiantLid", Tune.LID)
		lid.Color = Tune.LID_COLOR
		lid.Material = Enum.Material.SmoothPlastic
		lid.Parent = Workspace.Terrain
		lids[isLeft] = lid
	end
	-- It dies down under it, and lights through it.
	local from = 1 - lid.Transparency
	lidGoes[isLeft] = { From = from, To = if isOver then 1 else 0, At = clock, Seconds = seconds }
	if seconds > 0 then return end
	lid.Transparency = if isOver then 0 else 1
	-- Open at once, it has no way left to go: the next giant shown may have no such head to lay it on.
	if not isOver then lidGoes[isLeft] = nil end
end

local function stepLids()
	for isLeft, lid in lids do
		local goes = lidGoes[isLeft]
		if not goes then continue end
		local u = if goes.Seconds > 0 then math.min((clock - goes.At) / goes.Seconds, 1) else 1
		-- An eye's light goes fast at first and lingers.
		local over = goes.From + (goes.To - goes.From) * (1 - (1 - u) ^ Tune.LID_FADES)
		local clear = 1 - math.round(over * 24) / 24
		if math.abs(lid.Transparency - clear) > 1e-4 then lid.Transparency = clear end
		if u >= 1 and goes.To == 0 then lidGoes[isLeft] = nil end
		local head = if boneOf then boneOf("Head") else nil
		if head then lid.CFrame = head * CFrame.new(Tune.LID_AT * Vector3.new(if isLeft then 1 else -1, 1, 1)) end
	end
end

-- Something is on its way under the crust, at `at` now: its light through the seams, and a stone that hops on it.
function coreGiantFx.Comes(at: Vector3, doesHop: boolean)
	burst(at + UP * 0.4, UP, { { "Pool", 2 }, { "Embers", 2 } })
	if doesHop then throwRocks(ROCKS, at + UP, 1, 1.5, 15, surface.Y) end
end

-- His Heart lights for the first time, behind its cage: the core's own fire, and the crystal round it ringing.
function coreGiantFx.HeartLit(heart: Vector3, way: Vector3)
	burst(heart + way, way, {
		{ "FireCore", 1 },
		{ "FireGlow", 2 },
		{ "FireBars", 12 },
		{ "FireStreaks", 9 },
		{ "Embers", 14 },
		{ "Glints", 6 },
	})
	coreGiantFx.Flash(heart + way * 3, 0.6, 46, 0.7)
	shake(heart, 0.9, 90)
end

-- One beat of it, `strength` 0 to 1 (how much of his health is gone); bare in his Stagger, it throws its light and its fire.
function coreGiantFx.HeartBeat(heart: Vector3, way: Vector3, strength: number, isBare: boolean)
	if not isBare then
		if strength > 0.4 then burst(heart + way, way, { { "Embers", 2 } }) end
		return
	end
	burst(heart + way, way, { { "FireGlow", 1 }, { "FireBars", 4 }, { "Splash", 4 }, { "Embers", 4 } })
	coreGiantFx.Flash(heart + way * 4, 0.35, 34, 0.35)
end

-- Its lamp at `heart`, `beat` 0 to 1 how hard it beats now, `strength` as HeartBeat's; nil puts it out.
function coreGiantFx.HeartLight(heart: Vector3?, beat: number, strength: number, isBare: boolean)
	local lamp = heartLamp
	if not heart or fxBudget.Share() <= 0.4 then
		if lamp then shine(lamp, surface, 0) end
		return
	end
	local made = lamp or newLamp("CoreGiantHeart", LAVA_LIGHT, Tune.HEART_RANGE)
	heartLamp = made
	local rest = (if isBare then Tune.HEART_BARE else Tune.HEART_LIGHT) * (0.7 + 0.3 * strength)
	-- In a scene the scene lights him: his Heart alone turned all his stone brown.
	local share = if giantLens.IsOn() then Tune.SCENE_SHARE else 1
	shine(made, heart, (rest + Tune.HEART_BEAT * beat) * share)
end

-- A bullet strikes him at `at`, thrown back along `out`; `on` what it struck ("Rock", "Crystal", "Heart"), `size` 1 a rifle's. Rock
-- chips and throws a spark; crystal rings, a pixel of its own light and splinters; the Heart spits its fire.
function coreGiantFx.Hit(at: Vector3, out: Vector3, on: string, size: number)
	if on == "Heart" then
		burst(
			at,
			out,
			{ { "FireHit", 1 }, { "HitSparks", 6 }, { "FireChips", math.round(6 * size) }, { "FireBars", 2 } }
		)
	elseif on == "Crystal" then
		burst(at, out, { { "VioletHit", 1 }, { "VioletChips", math.round(5 * size) }, { "Glints", 1 } })
	else
		burst(at, out, { { "RockHit", 1 }, { "RockChips", math.round(4 * size) }, { "HitSparks", 3 } })
	end
end

-- ============================== His blows ==============================

-- His club into the floor at `at`: crystal struck off it, and the crack's first lava thrown.
function coreGiantFx.Club(at: Vector3, color: Color3, size: number)
	coreGiantFx.Palm(at, color, size, true)
	burst(at + UP, UP, {
		{ "VioletCore", 1 },
		{ "VioletStreaks", math.round(9 * size) },
		{ "Violet", math.round(9 * size) },
		{ "Lava", math.round(8 * size) },
		{ "Soot", 3 },
	})
	-- The floor's dust and grit pressed out from under it all round, low and fast.
	for index = 1, 5 do
		local turn = (index + random:NextNumber(-0.2, 0.2)) * math.pi / 2.5
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		burst(
			at + out * 4 + UP * 0.5,
			(out + UP * 0.28).Unit,
			{ { "Press", math.round(3 * size) }, { "Grit", if index < 5 then math.round(5 * size) else 0 } }
		)
	end
	throwRocks({ color, color:Lerp(Color3.new(), 0.25), ROCK.Full }, at + UP, math.round(6 * size), 16, 34, at.Y)
	coreGiantFx.Splash(at, 3.4, math.round(6 * size), 34)
	coreGiantFx.Flash(at + UP * 3, 0.7 * size, 50, 0.45)
	shake(at, 3.2 * size, 120)
end

-- One length of the crack opening at `at`: every one throws, every other stands a tongue of lava up.
function coreGiantFx.CrackOut(at: Vector3, along: Vector3, index: number)
	burst(at + UP * 0.3, UP + along * 0.4, {
		{ "Splash", 4 },
		{ "Grit", 3 },
		{ if index % 2 == 0 then "FireStreaks" else "Embers", 2 },
		{ "Splinters", 2 },
	})
	if index % 2 == 0 then coreGiantFx.Splash(at, 0.4, 1, 30) end
	local color = coreGiantGround.At(at + UP * 2)
	if index % 3 == 0 then throwRocks({ color, color:Lerp(Color3.new(), 0.25) }, at + UP, 1, 12, 26, at.Y) end
end

local function buildRake(): TRake
	local host = burstHost.New("CoreGiantRake")
	local grit = creatureFx.NewEmitter("Grit", SPRITES.BLOCK, host)
	grit.SpreadAngle = Vector2.new(48, 48)
	grit.EmissionDirection = Enum.NormalId.Front
	grit.Lifetime = NumberRange.new(0.5, 0.85)
	grit.Speed = NumberRange.new(16, 42)
	grit.Acceleration = Vector3.new(0, -60, 0)
	grit.Size = numbers({ 0, 0.9, 0.8, 0.7, 1, 0 })
	grit.LightEmission = 0
	local dust = creatureFx.NewEmitter("Dust", SPRITES.PUFF, host)
	dust.SpreadAngle = Vector2.new(40, 40)
	dust.EmissionDirection = Enum.NormalId.Front
	dust.Lifetime = NumberRange.new(0.7, 1.1)
	dust.Speed = NumberRange.new(10, 26)
	dust.Drag = 3
	dust.Size = numbers({ 0, 2, 0.3, 4.6, 1, 6.4 })
	dust.Transparency = numbers({ 0, 0.35, 0.5, 0.6, 1, 1 })
	coreGiantLayers.Dusty(dust)
	local sparks = creatureFx.NewEmitter("Sparks", SPRITES.BLOCK, host)
	sparks.SpreadAngle = Vector2.new(34, 34)
	sparks.EmissionDirection = Enum.NormalId.Front
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Squash = numbers({ 0, -2.8, 1, -1 })
	sparks.Lifetime = NumberRange.new(0.2, 0.34)
	sparks.Speed = NumberRange.new(48, 90)
	sparks.Drag = 3
	sparks.Size = numbers({ 0, 1, 1, 0.2 })
	sparks.Color = coreGiantLayers.Ramps.Violet
	sparks.LightEmission = 1
	sparks.Brightness = 1.6
	local near, far = creatureFx.NewHost("CoreGiantRakeNear"), creatureFx.NewHost("CoreGiantRakeFar")
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = near, far
	trail.Color = ramp(coreGiantLayers.VIOLET.Hue, coreGiantLayers.VIOLET.Hue, coreGiantLayers.VIOLET.Deep)
	trail.LightEmission = 0.85
	trail.LightInfluence = 0
	trail.Transparency = numbers({ 0, 0.1, 0.45, 0.45, 1, 1 })
	trail.WidthScale = numbers({ 0, 1, 1, 0.15 })
	trail.Lifetime = 0.17
	trail.MinLength = 0.4
	trail.Enabled = false
	trail.Parent = Workspace.Terrain
	return {
		Host = host,
		Near = near,
		Far = far,
		Trail = trail,
		Emitters = { grit, dust, sparks },
		Hand = nil,
		EndsAt = 0,
		Last = nil,
		SlabAt = Vector3.zero,
	}
end
local RAKE_RATES = { 85, 26, 34 }

-- His hand dragged over the floor for `seconds`: `hand` says every frame where its heel and its fingers' ends are. What it scrapes up goes
-- ahead of it, the floor stands up in slabs behind it, and light comes off its crystal.
function coreGiantFx.Rake(hand: () -> (Vector3?, Vector3?), seconds: number)
	local made = rake or buildRake()
	rake = made
	made.Hand = hand
	made.EndsAt = clock + seconds
	made.Last = nil
end

local function stepRake()
	local made = rake
	local hand = if made then made.Hand else nil
	if not made or not hand then return end
	local near, far = hand()
	local isOver = clock >= made.EndsAt or not near or not far
	if near and far then
		local at = near:Lerp(far, 0.5)
		local last = made.Last
		made.Last = at
		-- Off his fingers' ends alone: a streak, not a pane.
		made.Near.WorldPosition, made.Far.WorldPosition = near:Lerp(far, 0.62), far
		if last and (at - last).Magnitude > 0.02 then
			local way = ((at - last) * Vector3.new(1, 0, 1)).Unit
			local color, floor = coreGiantGround.At(at + UP * 3)
			local down = floor or at
			burstHost.Place(made.Host, CFrame.lookAlong(down + UP * 0.8 + way * 2, way + UP * 0.45))
			if not made.Trail.Enabled and not isOver then
				made.Emitters[1].Color = ramp(color, color:Lerp(Color3.new(), 0.45))
				for index, emitter in made.Emitters do
					emitter.Rate = RAKE_RATES[index] * fxBudget.Share()
					emitter.Enabled = true
				end
				made.Trail:Clear()
				made.Trail.Enabled = true
			end
			if floor and (down - made.SlabAt).Magnitude > 4.5 then
				made.SlabAt = down
				local rubble = creatureFx.Rubble()
				brokenFloor.Push(
					creatureFx.Slabs(),
					rubble[random:NextInteger(2, #rubble)],
					color,
					down - way * 3,
					down - way * 9 + UP * 7,
					0,
					0.45
				)
			end
		end
	end
	if not isOver then return end
	made.Hand = nil
	made.Trail.Enabled = false
	for _, emitter in made.Emitters do
		emitter.Enabled = false
	end
end

-- A crystal of his catches the light at `at`.
function coreGiantFx.Glint(at: Vector3)
	burst(at, UP, { { "VioletCore", 1 }, { "VioletBars", 2 }, { "Glints", 2 } })
end

local smoke: { Host: Attachment, Soot: ParticleEmitter }? = nil

-- What burnt in him smokes out of `at`, `way` he looks: a breath of it, the house fire's soot.
function coreGiantFx.Smokes(at: Vector3, way: Vector3)
	if not creatureFx.IsNear(at, Tune.SEEN) then return end
	local made = smoke
	if not made then
		local host = burstHost.New("CoreGiantSmoke")
		local soot = houseFire.Soot(creatureFx.NewEmitter("Soot", SPRITES.PUFF, host), Tune.SMOKE)
		made = { Host = host, Soot = soot }
		smoke = made
	end
	local to = made :: { Host: Attachment, Soot: ParticleEmitter }
	burstHost.PlaceAt(to.Host, at)
	fxBudget.Emit(to.Soot, 5, at)
	burst(at, UP + way * 0.6, { { "Embers", 3 } })
end

-- A crystal of his broken off at `at`, or bursting: `size` 1 the one he throws.
function coreGiantFx.Shatter(at: Vector3, out: Vector3, size: number)
	burst(at, out, {
		{ "VioletCore", 1 },
		{ "VioletBars", math.round(7 * size) },
		{ "VioletStreaks", math.round(5 * size) },
		{ "Chunks", math.round(4 * size) },
		{ "Violet", math.round(8 * size) },
		{ "VioletShade", math.round(5 * size) },
		{ "Splinters", math.round(10 * size) },
		{ "Glints", math.round(5 * size) },
	})
end

-- The thrown crystal struck into the floor at `at`, come along `way`.
function coreGiantFx.SpearLands(at: Vector3, way: Vector3, color: Color3)
	coreGiantFx.Shatter(at + UP, UP - way * 0.5, 1)
	coreGiantFx.Palm(at, color, 0.8)
	coreGiantFx.Flash(at + UP * 3, 0.6, 40, 0.35, true)
end

-- Lava let out of the hole it made.
function coreGiantFx.WellOut(at: Vector3, radius: number)
	burst(at + UP * 0.5, UP, { { "Lava", 9 }, { "Skin", 4 }, { "Splash", 8 }, { "Embers", 6 } })
	coreGiantFx.Splash(at, radius * 0.35, 6, 34)
	coreGiantFx.Flash(at + UP * 3, 0.4, 34, 0.6)
end

-- Lava thrown up out of the floor and gone again: nothing of it stays lying.
function coreGiantFx.Geyser(at: Vector3)
	burst(at + UP * 0.4, UP, { { "Lava", 4 }, { "Skin", 2 }, { "Splash", 5 }, { "Embers", 3 }, { "Dust", 2 } })
end

-- ============================== Under, and up again ==============================

-- He goes down into it at `at`, `reach` wide: it stands up round him and falls in after him.
function coreGiantFx.Sink(at: Vector3, reach: number)
	coreGiantFx.Wall(at + UP * 0.3, reach * 0.6, 0.18)
	burst(at + UP, UP, { { "Splash", 12 }, { "FireStreaks", 6 }, { "FireGlow", 1 }, { "Embers", 8 } })
	coreGiantFx.Flash(at + UP * 6, 0.5, 50, 0.6)
	shake(at, 1.6, 110)
end

-- He begins to circle his pool under its crust.
function coreGiantFx.Circles()
	wasStill = false
	poolWants = 0.6
	if poolLamp then poolLamp.Light.Color = VIOLET_LIGHT end
end

-- Where he is under the crust as he circles, `share` of the way to where he stops: his light under him, the lava pushed up through its cracks. As he
-- stops it heaves there, and goes on boiling: that is the side.
function coreGiantFx.Circling(at: Vector3, share: number, isStill: boolean)
	wayAt = at
	poolWants = 0.6 + 0.6 * share
	if isStill and not wasStill then coreGiantFx.Boil(at, 1, 4.5) end
	wasStill = isStill
	if clock < passedAt then return end
	passedAt = clock + 0.06
	burst(at + UP * 2, UP, { { "Violet", if isStill then 6 else 3 }, { "Splash", if isStill then 4 else 1 } })
end

-- Out of it: the light is his pool's again.
function coreGiantFx.Arrived()
	wayAt = nil
	if poolLamp then poolLamp.Light.Color = LAVA_LIGHT end
end

-- ============================== His end ==============================

-- It breaks out of him at `at`, thrown `out`: fire from inside, rock off him, crystal with it.
-- `isBefore`: it goes off between him and who looks at him, and no streak of it runs over his face.
function coreGiantFx.Burst(at: Vector3, out: Vector3, size: number, isBefore: boolean?)
	local light = if isRayViolet() then "Violet" else "Fire"
	-- Its light always; what falls again only where a scene does not keep the air before his face.
	local loose = if giantLens.Clear > 0 then 0 else 1
	burst(at, out, {
		{ `{light}Core`, 1 },
		{ `{light}Bars`, math.round(9 * size) },
		{ `{light}Streaks`, if isBefore then 0 else math.round(9 * size) },
		{ if isRayViolet() then "Violet" else "Lava", math.round(7 * size) * loose },
		{ `{light}Glow`, 1 },
		{ if isRayViolet() then "Glints" else "Embers", math.round(9 * size) * loose },
		{ "Splinters", math.round(9 * size) * loose },
		{ "Dust", 4 * loose },
	})
	throwRocks(ROCKS, at, math.round(5 * size) * loose, 24, 22, surface.Y)
	coreGiantFx.Flash(at + out * 3, 0.6 * size, 54, 0.45, isRayViolet())
	shake(at, 1.9 * size, 130)
end

-- The Heart itself: all of his light let go at once, up through his open ribs, and every crystal on him with it.
function coreGiantFx.HeartBursts(heart: Vector3, crystals: { Vector3 })
	-- In a scene away from the lens, and without the pictures of blocks: one that drifts by it is a slab before him (its stones are giantChunks').
	local isScene = giantLens.IsOn()
	local away = UP
	if isScene then
		local back = (heart - Workspace.CurrentCamera.CFrame.Position) * Vector3.new(1, 0, 1)
		if back.Magnitude > 0.1 then away = (UP + back.Unit * 1.1).Unit end
	end
	burst(heart, away, {
		{ "FireCore", 1 },
		{ "VioletCore", 1 },
		{ "FireBars", 22 },
		{ "VioletBars", 14 },
		{ "FireStreaks", 18 },
		{ if isRayViolet() then "Violet" else "Lava", 8 },
		{ if isRayViolet() then "VioletGlow" else "FireGlow", 2 },
		{ "Chunks", if isScene then 0 else 3 },
		{ "Splinters", 16 },
		{ "Embers", 24 },
		{ "Glints", 16 },
		{ "Soot", 7 },
	})
	coreGiantFx.Gouts(heart, 10, 30, 52, 2)
	coreGiantFx.Flash(heart + UP * 4, 0.8, 90, 1.1, isRayViolet())
	shake(heart, 4, 160)
	for index, at in crystals do
		creatureFx.Later(0.04 + index * 0.045, function()
			coreGiantFx.Shatter(at, UP + (at - heart) * 0.12, 0.8)
		end)
	end
end

-- What his light is as it breaks out of him: the core's colour, its paint, its halo.
local RAYS = table.freeze({
	Fire = { Color3.new(1, 1, 1), Color3.fromRGB(255, 176, 48), Color3.fromRGB(255, 70, 0) },
	Violet = { Color3.new(1, 1, 1), Color3.fromRGB(255, 200, 255), Color3.fromRGB(200, 74, 255) },
})
-- Where one goes: degrees round where it comes out of, as he is seen from ahead (0 his left, 90 up), studs of paint, and how much of a whole one's length.
export type TRayWay = { Turn: number, Thick: number, Long: number }
-- Way: as it broke out, and OwnWay the same in the frame of the bone it is on: it is thrown about with him, by a share. GoesAt: from when it is drawn back in. IsBehind: it stands behind him.
type TOut = {
	Ray: Ray.TRay,
	Spot: TSpot,
	Way: Vector3,
	OwnWay: Vector3,
	Thick: number,
	Long: number,
	Born: number,
	Own: number,
	GoesAt: number?,
	IsLast: boolean,
	IsBehind: boolean,
}
local rays: { TOut } = {}
local freeRays: { Ray.TRay } = {}
-- `ground`: his own frame. What goes up leans away from who looks at him, the rest a little to them.
local function newRay(spot: TSpot, ground: CFrame, to: TRayWay, isLast: boolean): Vector3?
	local bone = if boneOf then boneOf(spot.Bone) else nil
	if not bone then return nil end
	local turn = math.rad(to.Turn)
	local isBehind = math.sin(turn) > Tune.RAY_BEHIND_FROM
	local way = ground:VectorToWorldSpace(
		Vector3.new(math.cos(turn), math.sin(turn), if isBehind then -Tune.RAY_LEANS else Tune.RAY_NEARS).Unit
	)
	local ray = table.remove(freeRays) or Ray.New(if isRayViolet() then RAYS.Violet else RAYS.Fire)
	table.insert(rays, {
		Ray = ray,
		Spot = spot,
		Way = way,
		OwnWay = bone:VectorToObjectSpace(way),
		Thick = to.Thick,
		Long = to.Long,
		Born = clock,
		Own = random:NextNumber(0, 6),
		GoesAt = nil,
		IsLast = isLast,
		IsBehind = isBehind,
	})
	return way
end

-- One ray of his light breaks out of `spot` and stays till it is drawn back in.
function coreGiantFx.Ray(spot: TSpot, ground: CFrame, to: TRayWay)
	local way = newRay(spot, ground, to, false)
	local at = pointOf(spot)
	-- Of one that stands behind him nothing is thrown before him.
	if not at or not way or rays[#rays].IsBehind then return end
	local light = if isRayViolet() then "Violet" else "Fire"
	burst(at + way * 2, way, { { `{light}Streaks`, 5 }, { `{light}Chips`, 6 }, { "Glints", 2 } })
end

-- They are drawn back in, one after another over `seconds`.
function coreGiantFx.RaysBack(seconds: number)
	for index, ray in rays do
		ray.GoesAt = clock + seconds * (index - 1) / #rays
	end
end

-- He bursts: each of `along` opens at once and closes to a hair.
function coreGiantFx.RaysBurst(spot: TSpot, ground: CFrame, along: { TRayWay })
	for _, to in along do
		newRay(spot, ground, to, true)
	end
end

-- In a scene a ray keeps off the lens, however he is thrown, and one that stands behind him stays there. And how thick it is still seen: one that points at the
-- lens is a pane, not a ray.
local function clearWay(ray: TOut, at: Vector3, way: Vector3): (Vector3, Vector3, number)
	local back = (Workspace.CurrentCamera.CFrame.Position - at).Unit
	local toward = way:Dot(back)
	local flat = way - back * toward
	local share = flat.Magnitude
	local from = if ray.IsBehind then at - back * Tune.RAY_BEHIND else at
	if share < 0.05 then return from, way, 0 end
	toward = math.clamp(toward, -0.5, if ray.IsBehind then -Tune.RAY_LEANS else Tune.RAY_NEARS)
	return from, flat / share * math.sqrt(1 - toward * toward) + back * toward, math.min(share / 0.4, 1)
end

local function stepRays()
	for index = #rays, 1, -1 do
		local ray = rays[index]
		local at, bone = pointOf(ray.Spot), if boneOf then boneOf(ray.Spot.Bone) else nil
		local since = clock - ray.Born
		local wide, long = ray.Thick, Tune.RAY_LONG * ray.Long
		local isOver = not at or not bone
		if ray.IsLast then
			local u = since / Tune.RAY_CLOSES
			isOver = isOver or u >= 1
			wide *= (1 - math.min(u, 1)) ^ 1.4
			long = Tune.RAY_LAST_LONG * ray.Long
		else
			-- Out at twice its width, settling, and never still.
			wide *= math.min(since / 0.03, 1) * (1 + 1.3 * math.exp(-since / 0.09))
			wide *= 1 + 0.16 * math.sin(since * 31 + ray.Own) + 0.1 * math.sin(since * 53 + ray.Own * 2)
			long *= math.min(since / 0.07, 1)
			local goesAt = ray.GoesAt
			local back = if goesAt then math.clamp((clock - goesAt) / Tune.RAY_BACK, 0, 1) else 0
			isOver = isOver or back >= 1
			wide *= 1 - back
			long *= (1 - back) ^ 1.5
		end
		if isOver or not at or not bone then
			Ray.Show(ray.Ray, Vector3.zero, Vector3.zero, 0, 1)
			table.insert(freeRays, ray.Ray)
			table.remove(rays, index)
			continue
		end
		local way = ray.Way:Lerp(bone:VectorToWorldSpace(ray.OwnWay), Tune.RAY_FOLLOWS).Unit
		if giantLens.IsOn() then
			local from, clear, seen = clearWay(ray, at, way)
			at, way = from, clear
			wide *= seen
		end
		Ray.Show(ray.Ray, at, at + way * long, wide, Tune.RAY_TAPER)
	end
end

-- An eye of his at `spot` catches the light: `size` studs of star, `turned` degrees along its slant.
type TLit = { Part: Part, Spot: TSpot, Until: number }
local gleams: { TLit } = {}
function coreGiantFx.Gleam(spot: TSpot, size: number, seconds: number, turned: number)
	local at = pointOf(spot)
	if not at then return end
	local part = dinoFx.HiddenPart("CoreGiantGleam", Vector3.one * 0.1)
	part.CFrame = CFrame.new(at)
	part.Parent = Workspace.Terrain
	Gleam.Light(Gleam.New(part, {
		Size = size,
		Seconds = seconds,
		Front = 3,
		Sparks = 0,
		Tint = Tune.GLEAM_TINT,
		Heart = Tune.GLEAM_HEART,
		Turned = turned,
	}))
	table.insert(gleams, { Part = part, Spot = spot, Until = clock + seconds + 0.1 })
	coreGiantFx.Flash(at, 0.3, 26, seconds, true)
end

local function stepGleams()
	for index = #gleams, 1, -1 do
		local gleam = gleams[index]
		local at = pointOf(gleam.Spot)
		if clock < gleam.Until and at then
			gleam.Part.CFrame = CFrame.new(at)
			continue
		end
		gleam.Part:Destroy()
		table.remove(gleams, index)
	end
end

-- Small sparks come off his eyes for as long as they burn, in a scene: the T-Rex's off his. `spots`: his left and his right; nil: no more.
type TEyeShed = { Part: BasePart, Emitter: ParticleEmitter, Spot: TSpot, IsLeft: boolean, Owed: number }
local eyeSheds: { TEyeShed } = {}
function coreGiantFx.EyesBurn(spots: { TSpot }?)
	for _, shed in eyeSheds do
		shed.Part:Destroy()
	end
	table.clear(eyeSheds)
	for index, spot in spots or {} do
		local emitter = trexFx.Emitter("Glare", "Trail")
		if not emitter then return end
		local part = dinoFx.HiddenPart("CoreGiantEyeSparks", Vector3.one * 0.1)
		part.Parent = Workspace.Terrain
		emitter.Enabled = false
		emitter.Color = ColorSequence.new(Tune.GLEAM_HEART, Tune.GLEAM_TINT)
		local keys = {}
		for at, key in emitter.Size.Keypoints do
			keys[at] = NumberSequenceKeypoint.new(key.Time, key.Value * Tune.SPARK_SIZE, key.Envelope * Tune.SPARK_SIZE)
		end
		emitter.Size = NumberSequence.new(keys)
		emitter.EmissionDirection = Enum.NormalId.Front
		emitter.Speed, emitter.SpreadAngle = Tune.SPARK_SPEED, Vector2.new(14, 14)
		emitter.Lifetime, emitter.Drag, emitter.ZOffset = NumberRange.new(0.4, 0.8), 1.2, 0
		emitter.Parent = part
		table.insert(eyeSheds, { Part = part, Emitter = emitter, Spot = spot, IsLeft = index == 1, Owed = 0 })
	end
end

local function stepEyeSheds(dt: number)
	if #eyeSheds == 0 then return end
	if not giantLens.IsOn() then
		coreGiantFx.EyesBurn(nil)
		return
	end
	for _, shed in eyeSheds do
		-- One that is out, or dying down, sheds none.
		local lid = lids[shed.IsLeft]
		if lid and lid.Transparency < 0.75 then continue end
		local at, bone = pointOf(shed.Spot), if boneOf then boneOf(shed.Spot.Bone) else nil
		if not at or not bone then continue end
		shed.Owed += Tune.SPARKS * dt
		local count = math.floor(shed.Owed)
		if count == 0 then continue end
		shed.Owed -= count
		local side = if shed.IsLeft then 1 else -1
		local way = bone:VectorToWorldSpace(Vector3.new(side * 0.8, 0.55, 0.1))
		local from = at + bone:VectorToWorldSpace(Vector3.new(side * 0.7, 0.2, 0.4))
		shed.Part.CFrame = CFrame.lookAlong(from, way)
		fxBudget.Emit(shed.Emitter, count, from)
	end
end

-- All the light there is is breathed in at `spot` over `seconds`, as the T-Rex breathes his in: motes, air and what lies on the floor.
function coreGiantFx.BreatheIn(spot: TSpot, seconds: number)
	trexFx.Painted(if isRayViolet() then Tune.BREATH_VIOLET else Tune.BREATH_FIRE, function()
		trexFx.Inhale(function()
			local bone = if boneOf then boneOf(spot.Bone) else nil
			-- In round his head from behind it, where a scene keeps the air before his face.
			local way = if giantLens.Clear > 0 then -Vector3.zAxis else Vector3.zAxis
			return pointOf(spot), if bone then bone:VectorToWorldSpace(way) else nil
		end, seconds, if giantLens.Clear > 0 then nil else surface, ROCK.Full)
	end)
end

-- It opens him: rock and crystal off him every way.
function coreGiantFx.Opens(heart: Vector3)
	throwRocks(STONES, heart + UP * 5, 16, 58, 44, surface.Y)
end

-- He comes down over his pool's edge with all his weight, his chin at `at`: rock thrown up along him, dust out from under, and lava over the edge.
function coreGiantFx.Topples(at: Vector3, way: Vector3)
	local side = way:Cross(UP)
	-- Out to both sides of him: nothing between his face and who looks at it.
	for step = 1, 4 do
		local off = side * (if step % 2 == 0 then 19 + step else -19 - step)
		local spot = at + off + way * (step - 2) * 3
		creatureFx.Later((step - 1) * 0.03, function()
			burst(spot + UP, (UP + off.Unit * 0.7).Unit, { { "Dust", 7 }, { "Grit", 8 } })
			throwRocks(ROCKS, spot + UP, 5, 22, 26, surface.Y)
		end)
	end
	-- The lava further out still, and away from the middle.
	for _, off in { side * 25, side * -25 } do
		burst(at + off + UP, (UP * 1.4 + off.Unit).Unit, { { "Lava", 9 }, { "Splash", 6 } })
		coreGiantFx.Splash(at + off, 4, 4, 32)
	end
	shake(at, 4, 160)
end

-- The last of his light on its way out of him at `spots`, thinning over `seconds`.
function coreGiantFx.Leak(spots: { TSpot }, seconds: number)
	leakFrom, leakSeconds, leakSpots, leakedAt = clock, seconds, spots, clock
end

local function stepLeak()
	local spots = leakSpots
	if not spots then return end
	local u = (clock - leakFrom) / leakSeconds
	if u >= 1 then
		leakSpots = nil
		return
	end
	if clock < leakedAt then return end
	leakedAt = clock + 0.06 + 0.2 * u
	local at = pointOf(spots[random:NextInteger(1, #spots)])
	if at then burst(at, UP, { { "Embers", 3 }, { if u < 0.5 then "Splash" else "Dust", 1 } }) end
end

-- A pull of lava up into his mouth at `mouth` from the lava's top at `floor`, from all round under it.
function coreGiantFx.Gulp(mouth: Vector3, floor: number)
	for index = 1, 4 do
		local turn = index * math.pi / 2 + random:NextNumber(0, 1)
		local from = Vector3.new(mouth.X + math.cos(turn) * 4.5, floor + 0.3, mouth.Z + math.sin(turn) * 4.5)
		burst(from, (mouth - from).Unit, { { "Draw", 4 } })
	end
end

-- The lava's edge creeping out at `at`.
function coreGiantFx.EdgeCreeps(at: Vector3)
	burst(at, UP, { { "Splash", 1 }, { "Embers", 1 }, { "Soot", if random:NextNumber() < 0.25 then 1 else 0 } })
end

-- His Heart's last beat, under his pool's crust at `at`: light up through its seams, and one thread of embers let go of.
function coreGiantFx.LastBeat(at: Vector3)
	poolWants = 0.8
	burst(at + UP * 0.3, UP, { { "Embers", 9 }, { "Pool", 1 } })
	shake(at, 0.5, 90)
end

-- It freezes: steam and soot off the pool as it goes dark.
function coreGiantFx.Quench(at: Vector3, reach: number)
	for index = 1, 3 do
		local turn = index * 2.1
		burst(
			at + Vector3.new(math.cos(turn), 0.05, math.sin(turn)) * reach * 0.5,
			UP,
			{ { "Soot", 3 }, { "Embers", 3 } }
		)
	end
end

-- ============================== Wiring ==============================

-- All it is made of built ahead of the fight, a piece a call: true once it is.
function coreGiantFx.Warm(): boolean
	if not coreGiantLayers.Warm() then return false end
	if not coreGiantLava.Warm() then return false end
	if #gouts < Tune.GOUTS then
		table.insert(gouts, buildGout())
		return false
	end
	if #tongues < Tune.TONGUES then
		table.insert(tongues, buildTongue())
		return false
	end
	wall = wall or buildWall()
	jets = jets or buildJets()
	ways = ways or buildWays()
	roof = roof or buildRoof()
	return thrownPieces.Warm(pieces, rockParts())
end

-- His moves let go: what still pours stops, what is out lives out its life, and no eye stays shut.
function coreGiantFx.LetGo()
	coreGiantFx.Lid(true, false, 0)
	coreGiantFx.Lid(false, false, 0)
	if roar then roar.EndsAt = clock end
	table.clear(fronts)
	if rake then rake.EndsAt = clock end
	leakSpots = nil
	if dripsUntil > 0 then dripsUntil = clock end
	coreGiantLava.LetGo()
end

-- Once a frame, `dt` of the enemies' time.
function coreGiantFx.Step(dt: number)
	clock += dt
	thrownPieces.Step(pieces, creatureFx.Pace())
	if dt <= 0 then return end
	coreGiantLava.Step(dt)
	stepDrips()
	stepWall()
	stepRoar(dt)
	stepWaves()
	stepRake()
	stepLeak()
	stepSheds()
	stepLids()
	stepRays()
	stepGleams()
	stepEyeSheds(dt)
	stepLights(dt)
end

return coreGiantFx
