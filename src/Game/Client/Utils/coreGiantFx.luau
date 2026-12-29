-- What the crystal giant throws, sheds, lights and breaks: lava off him in gouts, runs and drips, the rock of his back, the wave of his
-- roar, his eyes and Heart, crystal off his club, and his end. Its bursts are coreGiantLayers' (the house's fire for his lava, violet for
-- the living crystal alone). His pool, its crust and his way under the floor are coreGiantPool's, the floor that jumps coreGiantFloor's;
-- coreGiantShow says when and where. In the house look (VFX.md 30, 44, 51, 68, 69). Step is called once a frame, after his bones are posed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantLava = require(script.Parent.coreGiantLava)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local creatureFx = require(script.Parent.creatureFx)
local deepLamps = require(script.Parent.deepLamps)
local dinoFx = require(script.Parent.dinoFx)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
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
	-- A gout: a lump of lava on an arc with its tail behind it.
	GOUTS = 9,
	GOUT_EXTENT = 5,
	GOUT_FALL = 62,
	LOB = 3.4,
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
	-- The roof sheds at spots this far apart as a wave gets there.
	SHED_STEP = 17,
	SHED_LEAST = 14,
	SHED_REACH = 62,
	ROOF_LOOK = 80,
	PIECES = 72,
	-- A splash: tongues of lava stood up round what breaks out, falling at this; how many at once on High, and how fast they lean out.
	TONGUES = 28,
	TONGUE_FALL = 74,
	TONGUE_OUT = 11,
	TONGUE_WIDE = 1.5,
	-- It is all out of the lava after this share of its flight, its end thrown up this much as fast as its tip.
	TONGUE_LONG = 0.22,
	TONGUE_LAST = 0.72,
	-- The wall of lava round him as he breaks out: from this many places, so many a second from each.
	WALL_WAYS = 10,
	WALL_RATE = 22,
})

-- A place on him: its Offset in the bone's own frame, and how wide the lava runs there.
export type TSpot = { Bone: string, Offset: Vector3, Width: number? }
type TGout = {
	Beam: Beam,
	Foot: Attachment,
	Head: Attachment,
	At: Vector3,
	Velocity: Vector3,
	Wide: number,
	Floor: number,
	Born: number,
	Stage: ColorSequence?,
	IsOut: boolean,
}
type TDrip = { Spot: TSpot, Emitter: ParticleEmitter, Host: Attachment }
type TLamp = { Light: PointLight, Host: Attachment, Lit: number }
type TShed = { From: Vector3, At: number }
-- A front of his roar on its way out: how far it is, and how far its dust has been thrown.
type TFront = { At: Vector3, From: number, Thrown: number, Turn: number }
type TRoar = {
	Mouth: () -> (Vector3?, Vector3?),
	Floor: Vector3,
	EndsAt: number,
	NextAt: number,
	FrontAt: number,
	Count: number,
}
type TChurn = { Part: Part, Lava: ParticleEmitter, Embers: ParticleEmitter }
type TJets = { Part: Part, Emitters: { ParticleEmitter } }
type TWays = { Part: Part, Blown: { ParticleEmitter }, Rolls: { ParticleEmitter } }
type TWall = { Part: Part, Emitters: { ParticleEmitter }, EndsAt: number }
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
type TTongue = {
	Beam: Beam,
	Foot: Attachment,
	Tip: Attachment,
	At: Vector3,
	Out: Vector3,
	Up: number,
	From: number,
	Wide: number,
	Stage: ColorSequence?,
	IsUp: boolean,
}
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

local function burst(at: Vector3, direction: Vector3?, list: { { any } })
	if creatureFx.IsNear(at, Tune.SEEN) then coreGiantLayers.Throw(at, direction, list) end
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
	coreGiantLava.SetBody(bones, at.Y, function(where)
		burst(where, UP, { { "Splash", 2 } })
	end, function(where)
		burst(where, UP, { { "Drop", 1 } })
	end)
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
	shine(under, (wayAt or surface) + UP * 5, Tune.POOL_LIGHT * poolLit * breath)
end

-- ============================== Lava ==============================

-- Lava runs off him for about `seconds`: down his body ("Body") or his open hand's arm ("Arm"), or down `bone` alone.
function coreGiantFx.Pour(set: string, seconds: number, bone: string?)
	coreGiantLava.Pour(set, seconds, bone)
end

local function buildGout(): TGout
	local foot, head = creatureFx.NewHost("CoreGiantGoutTail"), creatureFx.NewHost("CoreGiantGout")
	local beam = coreGiantLava.NewBeam("CoreGiantGout", foot, head, coreGiantLava.DROP)
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.FaceCamera = true
	beam.Segments = 1
	return {
		Beam = beam,
		Foot = foot,
		Head = head,
		At = Vector3.zero,
		Velocity = Vector3.zero,
		Wide = 1,
		Floor = 0,
		Born = 0,
		Stage = nil,
		IsOut = false,
	}
end

-- `count` lumps of lava thrown out of `at` (from up to `reach` round it), out at up to `out` and up at up to `up` studs a second, each
-- with its tail behind it.
function coreGiantFx.Gouts(at: Vector3, count: number, out: number, up: number, reach: number)
	if not creatureFx.IsNear(at, Tune.SEEN) then return end
	local left = math.round(count * math.max(fxBudget.Share(), 0.4))
	local turn = random:NextNumber(0, 2 * math.pi)
	for slot = 1, Tune.GOUTS do
		if left <= 0 then return end
		local gout = gouts[slot] or buildGout()
		gouts[slot] = gout
		if gout.IsOut then continue end
		left -= 1
		turn += 2.4
		local around = Vector3.new(math.cos(turn), 0, math.sin(turn))
		gout.At = at + around * reach * random:NextNumber(0.4, 1)
		gout.Velocity = around * out * random:NextNumber(0.45, 1) + UP * up * random:NextNumber(0.7, 1)
		-- A few heavy ones among small ones.
		gout.Wide = 0.8 + 1.3 * random:NextNumber() ^ 2
		gout.Beam.Width0, gout.Beam.Width1 = gout.Wide, gout.Wide
		gout.IsOut, gout.Floor, gout.Born = true, surface.Y, clock
	end
end

-- One great lump of it from `from`, down at `at` in `seconds`.
function coreGiantFx.Lob(from: Vector3, at: Vector3, seconds: number)
	if not creatureFx.IsNear(from, Tune.SEEN) then return end
	for slot = 1, Tune.GOUTS do
		local gout = gouts[slot] or buildGout()
		gouts[slot] = gout
		if gout.IsOut then continue end
		gout.At = from
		gout.Velocity = (at - from) / seconds + UP * Tune.GOUT_FALL * seconds / 2
		gout.Wide = Tune.LOB
		gout.Beam.Width0, gout.Beam.Width1 = gout.Wide, gout.Wide
		gout.IsOut, gout.Floor, gout.Born = true, at.Y, clock
		return
	end
end

local function stepGouts(dt: number)
	local eye, reach = nearView.Eye(), nearView.Reach(Tune.GOUT_EXTENT)
	for _, gout in gouts do
		if not gout.IsOut then continue end
		gout.Velocity -= UP * Tune.GOUT_FALL * dt
		gout.At += gout.Velocity * dt
		local at = gout.At
		if at.Y <= gout.Floor and gout.Velocity.Y < 0 then
			gout.IsOut = false
			gout.Beam.Enabled = false
			burst(Vector3.new(at.X, gout.Floor + 0.3, at.Z), UP, { { "Splash", 4 } })
			continue
		end
		-- Its string behind it, longer the faster it goes; round as it hangs at its top.
		local speed = gout.Velocity.Magnitude
		local tail = gout.Velocity / math.max(speed, 1) * -gout.Wide * (1.5 + math.min(speed * 0.03, 1.9))
		tail = coreGiantLava.Tail(at, tail, gout.Wide, eye)
		gout.Head.WorldPosition = at
		gout.Foot.WorldPosition = at + tail
		local stage = coreGiantLava.Cooled((clock - gout.Born) * 0.5)
		if stage ~= gout.Stage then
			gout.Stage = stage
			gout.Beam.Color = stage
		end
		gout.Beam.Enabled = (at - eye).Magnitude > reach
	end
end

local function buildDrip(): TDrip
	local host = creatureFx.NewHost("CoreGiantDrip")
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
		if at then drip.Host.WorldPosition = at end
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
	local part = dinoFx.HiddenPart("CoreGiantWall", Vector3.one * 0.2)
	local list = {}
	for index = 1, Tune.WALL_WAYS do
		local way = Instance.new("Attachment")
		way.CFrame = CFrame.Angles(0, index / Tune.WALL_WAYS * 2 * math.pi, 0)
			* CFrame.new(0, 0, -1)
			* CFrame.Angles(-0.2, 0, 0)
		way.Parent = part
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
	part.Parent = Workspace.Terrain
	return { Part = part, Emitters = list, EndsAt = 0 }
end

-- A wall of lava thrown up all round `at`, `reach` out, for `seconds`.
function coreGiantFx.Wall(at: Vector3, reach: number, seconds: number)
	if not creatureFx.IsNear(at, Tune.SEEN) then return end
	local made = wall or buildWall()
	wall = made
	made.Part.CFrame = CFrame.new(at)
	made.EndsAt = clock + seconds
	for index, lava in made.Emitters do
		(lava.Parent :: Attachment).Position = CFrame.Angles(0, index / Tune.WALL_WAYS * 2 * math.pi, 0)
			:VectorToWorldSpace(Vector3.new(0, 0, -reach))
		lava.Rate = Tune.WALL_RATE * fxBudget.Share()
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
	local foot, tip = creatureFx.NewHost("CoreGiantTongue"), creatureFx.NewHost("CoreGiantTongueTip")
	local beam = coreGiantLava.NewBeam("CoreGiantTongue", foot, tip, coreGiantLava.DROP)
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.FaceCamera = true
	beam.Segments = 5
	return {
		Beam = beam,
		Foot = foot,
		Tip = tip,
		At = Vector3.zero,
		Out = Vector3.zAxis,
		Up = 0,
		From = 0,
		Wide = 1,
		Stage = nil,
		IsUp = false,
	}
end

-- The lava stood up in a crown of `count` tongues round `at`, `reach` out, thrown up at `up` studs a second: what a great thing breaking
-- out of it, or going under, leaves of its surface. Each climbs, leans out, thins and falls back.
function coreGiantFx.Splash(at: Vector3, reach: number, count: number, up: number)
	if not creatureFx.IsNear(at, Tune.SEEN) then return end
	local left = math.round(count * math.max(fxBudget.Share(), 0.35))
	local step = 2 * math.pi / left
	local turn = random:NextNumber(0, step)
	for slot = 1, Tune.TONGUES do
		if left <= 0 then return end
		local tongue = tongues[slot] or buildTongue()
		tongues[slot] = tongue
		if tongue.IsUp then continue end
		left -= 1
		turn += step * random:NextNumber(0.75, 1.25)
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		tongue.At = at - UP * 0.3 + out * reach * random:NextNumber(0.85, 1.1)
		tongue.Out = out
		tongue.Up = up * random:NextNumber(0.62, 1.08)
		tongue.From = clock + random:NextNumber(0, 0.09)
		tongue.Wide = math.min(reach * step, Tune.TONGUE_WIDE) * random:NextNumber(0.75, 1.15)
		tongue.IsUp = true
	end
end

local function stepTongues()
	local eye = nearView.Eye()
	for _, tongue in tongues do
		if not tongue.IsUp then continue end
		local age = clock - tongue.From
		if age <= 0 then continue end
		local high = tongue.Up * age - 0.5 * Tune.TONGUE_FALL * age * age
		local whole = 2 * tongue.Up / Tune.TONGUE_FALL
		if age >= whole then
			tongue.IsUp = false
			tongue.Beam.Enabled = false
			burst(tongue.At + tongue.Out * Tune.TONGUE_OUT * age + UP * 0.5, UP, { { "Splash", 3 } })
			continue
		end
		local u = age / whole
		local out = tongue.Out * Tune.TONGUE_OUT
		local tip = tongue.At + out * age + UP * high
		-- Its end stays in the lava until all of it is out, then flies the same way after it, slower: a rope of it, never a hoop.
		local late = math.max(age - whole * Tune.TONGUE_LONG, 0)
		local up = tongue.Up * Tune.TONGUE_LAST
		local foot = tongue.At + out * late + UP * math.max(up * late - 0.5 * Tune.TONGUE_FALL * late * late, 0)
		local rising = (out + UP * (up - Tune.TONGUE_FALL * late)).Unit
		local going = (out + UP * (tongue.Up - Tune.TONGUE_FALL * age)).Unit
		local tail = coreGiantLava.Tail(tip, foot - tip, tongue.Wide, eye)
		local isEndOn = tail ~= foot - tip
		foot = tip + tail
		local long = if isEndOn then 0 else tail.Magnitude
		tongue.Foot.WorldCFrame = CFrame.fromMatrix(foot, rising, rising:Cross(UP:Cross(tongue.Out)))
		tongue.Tip.WorldCFrame = CFrame.fromMatrix(tip, going, going:Cross(UP:Cross(tongue.Out)))
		local beam = tongue.Beam
		beam.CurveSize0 = long / 3
		beam.CurveSize1 = long / 3
		-- Its head heavy and its string thin (its picture), all of it colder as it goes.
		beam.Width0 = tongue.Wide
		beam.Width1 = tongue.Wide * (1 - 0.35 * u)
		local stage = coreGiantLava.Cooled(0.1 + 0.75 * u * u)
		if stage ~= tongue.Stage then
			tongue.Stage = stage
			beam.Color = stage
		end
		beam.Enabled = true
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

-- `count` rocks in `colors` thrown out of `at`, out at `out` and up at `up` studs a second at most, over a floor at `floor`.
local function throwRocks(colors: { Color3 }, at: Vector3, count: number, out: number, up: number, floor: number)
	local templates = rockParts()
	for index = 1, thrownPieces.Allowed(pieces, math.round(count * dinoFx.SolidShare()), creatureFx.DistanceTo(at)) do
		local turn = random:NextNumber(0, 2 * math.pi)
		thrownPieces.Throw(
			pieces,
			templates[index % #templates + 1],
			colors[random:NextInteger(1, #colors)],
			at + random:NextUnitVector() * 1.2,
			Vector3.new(math.cos(turn), 0, math.sin(turn)) * out * random:NextNumber(0.4, 1)
				+ UP * up * random:NextNumber(0.5, 1),
			floor
		)
	end
end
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
	creatureFx.Shake(at, 0.35 + 0.8 * hard, 90)
end

-- The pool he is on his way to: every blow from under it harder (`hard` 0 to 1), its lava standing up out of the cracks.
function coreGiantFx.Boil(at: Vector3, hard: number, reach: number)
	coreGiantFx.Under(at, 0.3 + 0.7 * hard, reach * 0.8)
	coreGiantFx.Splash(at, reach * 0.55, math.round(2 + 3 * hard), 20 + 22 * hard)
end

-- His hand out of the lava at `at`.
function coreGiantFx.HandOut(at: Vector3)
	burst(at, UP, { { "Lava", 15 }, { "Skin", 8 }, { "FireStreaks", 5 }, { "Embers", 5 }, { "FireGlow", 1 } })
	coreGiantFx.Splash(at, 3.6, 6, 38)
	coreGiantFx.Gouts(at, 4, 14, 44, 3)
	coreGiantFx.Flash(at + UP * 4, 0.4, 40, 0.5)
	creatureFx.Shake(at, 0.8, 90)
end

-- A hand flat on the floor at `at`, `size` 1 the first and hardest: the floor's dust pressed out from under it, lava off the hand, and
-- with `isClub` splinters off his club.
function coreGiantFx.Palm(at: Vector3, color: Color3, size: number, isClub: boolean?)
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
	if ringedAt ~= clock then
		ringedAt = clock
		creatureFx.Ring("RingSoot", math.round(3 * size), at + UP * 0.6, 1.5)
	end
	throwRocks({ color, color:Lerp(Color3.new(), 0.2) }, at + UP, math.round(7 * size), 20, 30, at.Y)
	coreGiantFx.Flash(at + UP * 3, 0.45 * size, 38, 0.3)
	creatureFx.Shake(at, 2 * size, 100)
end

-- All of him out of it: the biggest burst of his fight, a wall of lava round him (`reach` out) and him coming up through the middle.
function coreGiantFx.Break(at: Vector3, reach: number)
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
	coreGiantFx.Splash(at, reach * 0.8, 11, 37)
	burst(at + UP * 2, UP, {
		{ "FireCore", 1 },
		{ "FireBars", 10 },
		{ "FireGlow", 2 },
		{ "Embers", 14 },
		{ "Soot", 5 },
	})
	coreGiantFx.Gouts(at + UP, 8, 24, 58, reach * 0.7)
	coreGiantFx.Flash(at + UP * 8, 0.8, 70, 0.9)
	creatureFx.Shake(at, 3, 130)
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
	local host = creatureFx.NewHost("CoreGiantRoof")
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
function coreGiantFx.Roar(mouth: () -> (Vector3?, Vector3?), floor: Vector3, seconds: number)
	roar = { Mouth = mouth, Floor = floor, EndsAt = clock + seconds, NextAt = clock, FrontAt = clock, Count = 0 }
	local at, way = mouth()
	if at and way then
		burst(at, way, { { "FireBars", 12 }, { "FireGlow", 1 }, { "FireStreaks", 6 }, { "Embers", 6 } })
		coreGiantFx.Flash(at + way * 3, 0.7, 60, 0.7)
	end
	table.clear(sheds)
	for x = -4, 4 do
		for z = -4, 4 do
			local off = Vector3.new(x + random:NextNumber(-0.4, 0.4), 0, z + random:NextNumber(-0.4, 0.4))
				* Tune.SHED_STEP
			local far = off.Magnitude
			if far < Tune.SHED_LEAST or far > Tune.SHED_REACH then continue end
			if random:NextNumber() > 0.25 + 0.5 * fxBudget.Share() then continue end
			local when = 0.1 + far / Tune.ROAR_SPEED + random:NextNumber(0, seconds * 0.6)
			table.insert(sheds, { From = floor + off, At = clock + when })
		end
	end
end

-- One front of it let go at `floor`: streaks of air off him at every height, and the pool's lava blown out over its edge.
local function letFront(floor: Vector3)
	table.insert(fronts, { At = floor, From = clock, Thrown = Tune.FRONT_FROM - Tune.FRONT_STEP, Turn = 0 })
	for index = 1, 6 do
		local turn = (index + random:NextNumber(-0.4, 0.4)) * 2 * math.pi / 6
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		burst(floor + out * 11 + UP * random:NextNumber(2, 15), out, { { "Gust", 6 } })
	end
	coreGiantFx.Splash(floor, Tune.FRONT_FROM * 0.86, 7, 27)
	creatureFx.Shake(floor, 2.2, 140)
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
		for index = 1, Tune.FRONT_ROUND do
			local turn = (index + front.Turn) * 2 * math.pi / Tune.FRONT_ROUND
			local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
			local over = front.At + out * front.Thrown + UP * 4
			-- It breaks round who looks at it, never over their view of him.
			local to = (eye - front.At) * Vector3.new(1, 0, 1)
			local isAcross = out:Dot(to) > Tune.FRONT_ASIDE * to.Magnitude
				and front.Thrown > Tune.FRONT_ASIDE_FROM * to.Magnitude
				and front.Thrown < to.Magnitude
			if isAcross or (over - eye).Magnitude < Tune.FRONT_CLEAR then continue end
			local _, floor = coreGiantGround.At(over)
			if floor then burst(floor + UP * 0.6, (out + UP * 0.2).Unit, { { "Press", 5 }, { "Grit", 1 } }) end
		end
	end
end

local function stepRoar()
	stepFronts()
	local running = roar
	if not running then return end
	local made, round = jets or buildJets(), ways or buildWays()
	jets, ways = made, round
	local at, way = running.Mouth()
	local isOver = clock >= running.EndsAt or not at or not way
	if at and way then made.Part.CFrame = CFrame.lookAlong(at, way) end
	if running.Count == 0 or isOver then
		for _, spit in made.Emitters do
			spit.Rate = 11 * fxBudget.Share()
			spit.Enabled = not isOver
		end
	end
	if isOver then
		roar = nil
		return
	end
	if clock >= running.FrontAt then
		running.FrontAt += Tune.FRONT_EVERY
		letFront(running.Floor)
	end
	if clock < running.NextAt then return end
	running.NextAt = clock + Tune.ROAR_EVERY
	running.Count += 1
	round.Part.CFrame = CFrame.new(running.Floor)
	for index = 1, Tune.ROAR_WAYS do
		-- Half of them a wave, the next takes the rest.
		if (index + running.Count) % 2 == 0 then
			fxBudget.Emit(round.Blown[index], 3, running.Floor)
		else
			fxBudget.Emit(round.Rolls[index], 3, running.Floor)
		end
	end
	creatureFx.Shake(running.Floor, 1.5, 140)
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
		over.Host.WorldPosition = result.Position - UP * 0.5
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
		burst(eye + way * 0.6, way, { { "VioletCore", 1 }, { "VioletBars", 4 }, { "Glints", 3 } })
	end
	if eyes[1] then coreGiantFx.Flash(eyes[1] + way * 4, 0.3, 26, 0.4, true) end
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
	creatureFx.Shake(heart, 0.9, 90)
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
	shine(made, heart, rest + Tune.HEART_BEAT * beat)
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
	creatureFx.Shake(at, 3.2 * size, 120)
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
	local host = creatureFx.NewHost("CoreGiantRake")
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
			made.Host.WorldCFrame = CFrame.lookAlong(down + UP * 0.8 + way * 2, way + UP * 0.45)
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
	coreGiantFx.Splash(at, reach * 0.85, 12, 40)
	coreGiantFx.Wall(at + UP * 0.3, reach * 0.6, 0.18)
	burst(at + UP, UP, { { "Splash", 12 }, { "FireStreaks", 6 }, { "FireGlow", 1 }, { "Embers", 8 } })
	coreGiantFx.Flash(at + UP * 6, 0.5, 50, 0.6)
	creatureFx.Shake(at, 1.6, 110)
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
function coreGiantFx.Burst(at: Vector3, out: Vector3, size: number)
	burst(at, out, {
		{ "FireCore", 1 },
		{ "FireBars", math.round(9 * size) },
		{ "FireStreaks", math.round(9 * size) },
		{ "Lava", math.round(7 * size) },
		{ "FireGlow", 1 },
		{ "Embers", math.round(9 * size) },
		{ "Splinters", math.round(9 * size) },
		{ "Dust", 4 },
	})
	throwRocks(ROCKS, at, math.round(5 * size), 24, 22, surface.Y)
	coreGiantFx.Flash(at + out * 3, 0.6 * size, 54, 0.45)
	creatureFx.Shake(at, 1.9 * size, 130)
end

-- The Heart itself: all of his light let go at once, up through his open ribs, and every crystal on him with it.
function coreGiantFx.HeartBursts(heart: Vector3, crystals: { Vector3 })
	burst(heart, UP, {
		{ "FireCore", 1 },
		{ "VioletCore", 1 },
		{ "FireBars", 22 },
		{ "VioletBars", 14 },
		{ "FireStreaks", 18 },
		{ "Lava", 20 },
		{ "FireGlow", 2 },
		{ "Chunks", 10 },
		{ "Embers", 24 },
		{ "Soot", 7 },
	})
	coreGiantFx.Gouts(heart, 10, 30, 52, 2)
	coreGiantFx.Flash(heart + UP * 4, 0.8, 90, 1.1)
	creatureFx.Shake(heart, 4, 160)
	for index, at in crystals do
		creatureFx.Later(0.04 + index * 0.045, function()
			coreGiantFx.Shatter(at, UP + (at - heart) * 0.12, 0.8)
		end)
	end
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

-- A crown of his crystals into the lava at `at` as he falls.
function coreGiantFx.CrownFalls(at: Vector3)
	coreGiantFx.Splash(at, 3.2, 5, 36)
	burst(at + UP, UP, { { "Violet", 8 }, { "Splash", 7 }, { "VioletStreaks", 4 }, { "Soot", 2 } })
end

-- The lava's edge creeping out at `at`.
function coreGiantFx.EdgeCreeps(at: Vector3)
	burst(at, UP, { { "Splash", 1 }, { "Embers", 1 }, { "Soot", if random:NextNumber() < 0.25 then 1 else 0 } })
end

-- His Heart's last beat, under his pool's crust at `at`: light up through its seams, and one thread of embers let go of.
function coreGiantFx.LastBeat(at: Vector3)
	poolWants = 0.8
	burst(at + UP * 0.3, UP, { { "Embers", 9 }, { "Pool", 1 } })
	creatureFx.Shake(at, 0.5, 90)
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
	coreGiantLayers.Throw(Vector3.zero, nil, {})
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

-- His moves let go: what still pours stops, what is out lives out its life.
function coreGiantFx.LetGo()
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
	thrownPieces.Step(pieces, TimeCore.TimeScale)
	if dt <= 0 then return end
	coreGiantLava.Step(dt)
	stepGouts(dt)
	stepDrips()
	stepWall()
	stepTongues()
	stepRoar()
	stepRake()
	stepLeak()
	stepSheds()
	stepLights(dt)
end

return coreGiantFx
