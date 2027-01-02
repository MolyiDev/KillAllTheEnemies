-- The dragons' fire as it is seen, one flame for all of them, in the house fire (houseFire, VFX.md 101): the breath, white-hot
-- only at the mouth it leaves (a player's or a dragon's: Breath), swept with whatever carries it, rolling out where it
-- meets the floor; the floor burning on after it, charred, licking and dying to embers (Lay); the bodies alight, and the
-- flames that leap from one to the next (Alight, Leap). However much burns, what is thrown is bounded, and so are the
-- parts. Nothing of it is cleared or cut: a fire that ends burns out. The kit is DragonFireFx (Assets/effects/dragonfire);
-- without it the fire still burns, made here. It plays no sound: its owner's cues go by what it draws.
--
-- A HOST STANDS STILL UNTIL THE LAST IT THREW IS DEAD (Rested). The engine draws a whole emitter before or behind another
-- by where its part stands now, not by where its particles are: one that went on to the next fire each frame took the cubes
-- over the last with it, and they blinked (ten fires: 1,978 changes of order a second). And no two emitters in one place
-- share a ZOffset (setApart): the engine has no order for those.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local blasts = require(script.Parent.blasts)
local burstLayers = require(script.Parent.burstLayers)
local floorMap = require(script.Parent.floorMap)
local fxBudget = require(script.Parent.fxBudget)
local heldFx = require(script.Parent.heldFx)
local houseFire = require(script.Parent.houseFire)
local kitLayers = require(script.Parent.kitLayers)
local voxels = require(script.Parent.voxels)
local worldParams = require(script.Parent.worldParams)
local DragonFireCore = require(ReplicatedStorage.GlobalShared.Core.DragonFireCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local dragonFireFx = {}

-- Where the body with an id is drawn (its ground frame) and its shape (chest height, height, half width), set by the kind
-- that owns them (AbilityController/Bodies).
dragonFireFx.FrameOf = nil :: ((id: number) -> CFrame?)?
dragonFireFx.ShapeOf = nil :: ((id: number) -> vector?)?

-- What else of the dragons' throws what dies in it its own way (the tornado): asked first, with where the body is; the point
-- it is thrown from, how hard and how high, or nil.
dragonFireFx.Sources = {} :: { [string]: (point: Vector3) -> (Vector3?, number, number) }

-- Where a character (by its id) breathes from instead of its own chest: a dragon's jaws, looking along the flame, with its
-- reach and width. Written by whoever draws the dragon, as Fires.SetSource is on the server.
dragonFireFx.Mouths = {} :: { [number]: { Frame: () -> CFrame, Reach: number, Width: number } }

local KIT = "DragonFireFx"
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local Flame = houseFire.Flame

local Tune = table.freeze({
	-- By tier (low, medium, high): a stream is thrown in bursts of GATHER at once (one or two are never thinned: fxBudget),
	-- its pixels BIGGER as they are fewer, and THIN of what it asks.
	GATHER = table.freeze({ 5, 4, 3 }) :: { number },
	BIGGER = table.freeze({ 1.6, 1.2, 1 }) :: { number },
	THIN = table.freeze({ 0.47, 0.8, 1 }) :: { number },
	-- A hose's stream goes out nearly pixel by pixel: in lumps it is a string of balls.
	HOSE_GATHER = table.freeze({ 2, 1, 1 }) :: { number },
	-- Bodies flaring up (as they catch from a leap, as they die) in a second, at most, by tier.
	FLARES = table.freeze({ 5, 6, 7 }) :: { number },
	-- The flame gets to its reach in FLIGHT seconds; its pixels are PIXEL of its reach big there. LANES of it side by side make
	-- its width: it is a fan, never a cone that fills the view. A second: its fire, its deep twin and its white heart.
	FLIGHT = 0.34,
	PIXEL = 0.112,
	LANES = 3,
	LANE_SPREAD = 5,
	CLOSE_SPREAD = 3.2,
	-- A player's flame (Breath's `arc`): it gets there in HOSE_FLIGHT, leaves in a burst once the chest has filled
	-- (DragonFireCore's DRAW_IN: motes drawn in, a light swelling), and coughs once COUGH after it is cut off.
	HOSE_FLIGHT = 0.4,
	-- Its stream is a narrow one down the middle of what is dealt: from behind, a cone is a ball. The width it deals lies on the
	-- floor under it, one strip of fire that runs out from the caster's feet in ROAD_SECONDS and off after the last of it.
	HOSE_SPREAD = 3.6,
	HOSE_FAN = 0.62,
	-- Narrow, it is as solid with this share of the pixels.
	HOSE_THIN = 0.74,
	ROAD_SECONDS = 0.15,
	ROAD_OFF = 0.55,
	ROAD_UP = 0.16,
	GATHER_MOTES = 130,
	GATHER_LIGHT = 0.3,
	COUGH = 0.36,
	-- Cut off, it ends as a fire does: the mouth thins over THINS, where it lands burns down over BURNS once the last of it is
	-- there, its light over DIMS; over its way EMBERS and SMOKES (a second, for a reach of LONG) are let go for LINGERS, and it
	-- is done with after GONE. A mouth nobody carries on goes as it went, no faster than DRIFT.
	THINS = 0.26,
	BURNS = 0.5,
	DIMS = 0.55,
	EMBERS = 70,
	SMOKES = 9,
	LINGERS = 0.6,
	LONG = 24,
	GONE = 1.1,
	DRIFT = 90,
	-- Its head rolls on over the floor from where it lands: CURLS wheels of fire this big across (of its reach), turning
	-- this often a second, each going out CURL_OUT studs in CURL_SECONDS and beginning again.
	CURLS = 2,
	CURL_SIZE = 0.075,
	CURL_TURNS = 1.9,
	CURL_OUT = 6.5,
	CURL_SECONDS = 0.62,
	CURL_FIRE = 30,
	CURL_SHADE = 10,
	-- It splashes up off the bodies it hits, one after another this often a second, and off a wall that stops it.
	SPLASHES = 14,
	SPLASH = 5,
	SPLASH_POOL = table.freeze({ 2, 4, 7 }) :: { number },
	CURL_POOL = table.freeze({ 2, 4, 6 }) :: { number },
	WALL_SPLASH = 170,
	FIRE = 215,
	SHADE = 70,
	HEART = 95,
	-- Of the look's heat: a glow each few studs of it.
	GLOW = 900,
	-- Where it meets the floor it stands up, rolls to both sides and runs on (a second), in a box as wide as this share of it.
	FOOT = 74,
	FOOT_SHADE = 38,
	ROLL = 44,
	FOOT_SHARE = 0.62,
	-- What is in its way is looked for this often, and its length written again once it is this much another.
	LOOK_SECONDS = 0.08,
	LENGTH_STEP = 0.1,
	-- Its light rides it at this share of its length.
	LIGHT_AT = 0.42,
	LIGHT = 0.34,
	LIGHT_RANGE = 26,
	-- A floor burning: thrown over each as many a second as this for a radius of 5, no more than MOST over all of them; it
	-- catches in a burst, and over its last DYING seconds only embers are left.
	LICK = 11,
	LICK_SHADE = 4,
	LICK_MOST = 150,
	-- By tier: fires are thrown each from a bed of its own up to BEDS of them; past that those side by side share one, as wide
	-- as they lie, while no more of it than BED_WASTE of theirs lies between them. BED_HOSTS counts those still burning out where
	-- a bed was. A bed that grew or shrank by less than BED_STEP keeps its box.
	BEDS = table.freeze({ 4, 5, 6 }) :: { number },
	BED_HOSTS = table.freeze({ 10, 13, 17 }) :: { number },
	BED_STEP = 1.5,
	BED_WASTE = 0.7,
	-- Out, a fire still throws embers for this long.
	LICK_AFTER = 0.4,
	CATCH = 4,
	DYING = 1.5,
	-- Put out (the tornado drinks it), it does so over this.
	OUT = 0.6,
	-- Its char stays this long after it, fading over the last of it.
	CHAR_AFTER = 1.1,
	CHAR_FADE = 0.7,
	CHAR_CLEAR = 0.12,
	-- The picture is this much wider than the fire's reach: its rim is ragged.
	PLATE = 2.3,
	-- Its glow breathes this fast (radians a second) by this much, in steps too small to be seen as steps.
	BREATHES = 3.1,
	BREATHES_BY = 0.09,
	FADE_STEPS = 80,
	PLATES = 90,
	-- One light goes with the floor's fires, over the middle of those near the view.
	FLOOR_LIGHT = 0.24,
	FLOOR_RANGE = 34,
	-- Bodies alight: as many at once as BODY_HOSTS (by tier) wear a whole flame, BODY of it a second; BODY_REST goes over all
	-- the others. Only on those within BODY_STUDS.
	BODY = 21,
	BODY_REST = 12,
	BODY_HOSTS = table.freeze({ 2, 3, 4 }) :: { number },
	-- By tier: as many hosts as there are for those, for BODY_REST's and for the thrown, those burning out counted.
	BODY_POOL = table.freeze({ 6, 10, 16 }) :: { number },
	BODY_STUDS = 95,
	-- A burn dies down over its last seconds.
	BODY_DYING = 0.5,
	-- What dies burning is thrown out of the fire this hard (1 at a blast's middle) and this high.
	DEATH_FORCE = 0.42,
	DEATH_LIFT = 0.75,
	CHAR_COLOR = Color3.fromRGB(58, 42, 36),
	-- A body that died is still one of the fire's for this long: its fall may be asked for after it.
	DIED = 0.1,
	-- Thrown bodies that burn as they fly, for this long.
	THROWN = 10,
	THROWN_SECONDS = 1.1,
	-- A flame leaping from body to body.
	LEAP_SPEED = 34,
	LEAP_LEAST = 0.16,
	LEAP_MOST = 0.36,
	LEAP_RISE = 0.3,
	LEAP_OVER = 1.5,
	LEAPS = table.freeze({ 4, 7, 9 }) :: { number },
	LEAP_POOL = table.freeze({ 6, 10, 13 }) :: { number },
	LEAP_RATE = 34,
})

local ON_FLOOR = {
	Under = true,
	Ring = true,
	Echo = true,
	Wash = true,
	Scorch = true,
	Core = true,
	Bloom = true,
	Afterglow = true,
}

-- An unseen box that throws: its emitters by name. FreeAt: when the last it threw is dead; IsHeld: somebody still throws
-- from it.
export type THost = {
	Part: BasePart,
	Emitters: { [string]: ParticleEmitter },
	Size: Vector3,
	FreeAt: number,
	IsHeld: boolean,
}
export type TPool = { Make: () -> THost, Hosts: { THost } }
type TBreath = {
	Mouth: () -> CFrame,
	Reach: number,
	Width: number,
	-- Its host, one lane an attachment, and the box where it meets the floor.
	Host: THost,
	Foot: THost,
	-- The wheels of its head and what each is owed, and the splashes, each thrown from a host at rest.
	Curls: TPool,
	CurlOwed: { number },
	Splashes: TPool,
	-- The one that stands along a wall while a wall is what stops it.
	WallSplash: THost?,
	-- How big its cubes are at their biggest.
	Pixel: number,
	-- The strip on the floor and its two ends; nil until the kit is in the place.
	Road: Beam?,
	RoadFrom: Attachment,
	RoadTo: Attachment,
	Light: PointLight,
	Lamp: BasePart,
	-- How far it goes before something stops it, as last looked and as last written on the emitters.
	Open: number,
	Written: number,
	LookAt: number,
	Age: number,
	IsClose: boolean,
	-- How high over the straight line it is thrown (0: straight), the pull that brings it down for that, and its speed.
	Arc: number,
	Fall: number,
	Speed: number,
	HasOpened: boolean,
	SplashAt: number,
	NextSplash: number,
	-- What stopped it short: the wall's way out, or nil.
	Wall: Vector3?,
	-- The floor's height under its mouth.
	Foot0: number,
	-- Cut off: when it coughs (its Age), and since when.
	CutAt: number,
	-- Whether whoever breathes it still says where its mouth is; if not, where that last was and how fast it went.
	IsCarried: boolean,
	Last: CFrame?,
	Drift: Vector3,
	-- What hangs along its way once it is over, and how bright it was as it was cut off.
	After: THost,
	Shone: number,
	CoughAt: number?,
	-- Where its end lies on the floor, when it has one.
	End: Vector3?,
}
type TFloor = {
	At: Vector3,
	Radius: number,
	Until: number,
	-- Over how long before that it dies down.
	Dying: number,
	Since: number,
	Plate: BasePart?,
	Char: Decal?,
	Ember: Decal?,
	-- As last written.
	CharClear: number,
	EmberClear: number,
	Seed: number,
	Bed: TBed?,
}
-- What the flames of one fire, or of a few side by side, are thrown from: a box from Low to High. IsLoose: it is to be
-- as wide as that, and still stands as it was.
type TBed = { Host: THost, Fires: { TFloor }, Low: Vector3, High: Vector3, IsLoose: boolean }
type TLeap = { Host: THost, From: Vector3, Id: number, To: Vector3, Age: number, Seconds: number, Last: Vector3 }

local kit = heldFx.Kit(kitLayers.New(ON_FLOOR))
-- (a burst's copy stands still until it is burnt out too)
kitLayers.KeepApart(kit)
local random = Random.new()
local folder: Folder? = nil
local clock = 0
local now = 0
-- Every emitter made here with the sizes it was made with, for a change of tier, and what each stream is owed.
local sizes: { [ParticleEmitter]: NumberSequence } = {}
local debts: { [ParticleEmitter]: number } = {}

local breaths: { [any]: TBreath } = {}
local spareBreaths: { TBreath } = {}
-- Cut off, burning out.
local ending: { TBreath } = {}
local floors: { [number]: TFloor } = {}
local floorCount = 0
local sparePlates: { BasePart } = {}
local plateCount = 0
local beds: { TBed } = {}
local floorLight: PointLight? = nil
local floorLamp: BasePart? = nil

local alight: { [number]: number } = {}
local alightOrder: { number } = {}
-- The bodies that wear a whole flame and what each is thrown from, and what all the others are owed.
local burning: { { Id: number, Host: THost } } = {}
local hasHost: { [number]: true } = {}
local restOwed = 0
local nextBody = 0
local thrown: { { Body: any, Age: number, Host: THost? } } = {}
local leaps: { TLeap } = {}

local function smooth(x: number): number
	local u = math.clamp(x, 0, 1)
	return u * u * (3 - 2 * u)
end

local function tier(): number
	return GraphicsQualityController.Tier()
end

local function parentFolder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "DragonFire"
	made.Parent = Workspace
	folder = made
	return made
end

dragonFireFx.Folder = parentFolder

local function unseen(name: string, size: Vector3): BasePart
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

local function grown(size: NumberSequence, by: number): NumberSequence
	if by == 1 then return size end
	local keys = table.create(#size.Keypoints)
	for index, key in size.Keypoints do
		keys[index] = NumberSequenceKeypoint.new(key.Time, key.Value * by, key.Envelope * by)
	end
	return NumberSequence.new(keys)
end

-- An emitter `dress`ed in the house fire under `parent`, its voxel painted at once and its size the tier's.
local function newEmitter(parent: Instance, name: string, dress: (ParticleEmitter) -> ()): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.Rate = 0
	dress(emitter)
	voxels.Paint(emitter)
	sizes[emitter] = emitter.Size
	emitter.Size = grown(emitter.Size, Tune.BIGGER[tier()])
	emitter.Parent = parent
	heldFx.Add(emitter)
	return emitter
end

-- `emitter` made anew at `size` times what it was made with (a flame as long as its reach).
local function setSize(emitter: ParticleEmitter, size: NumberSequence)
	local whole = grown(size, voxels.Grown(emitter))
	sizes[emitter] = whole
	emitter.Size = grown(whole, Tune.BIGGER[tier()])
end

dragonFireFx.SetSize = setSize

GraphicsQualityController.OnChanged:Connect(function()
	for emitter, size in sizes do
		emitter.Size = grown(size, Tune.BIGGER[tier()])
	end
end)

-- `asked` more of a stream: saved up and thrown GATHER at a time.
local function stream(emitter: ParticleEmitter, asked: number, at: Vector3?, lump: number?): boolean
	local level = tier()
	local owed = (debts[emitter] or 0) + asked * Tune.THIN[level]
	local gather = lump or Tune.GATHER[level]
	if owed < gather then
		debts[emitter] = owed
		return false
	end
	local whole = math.floor(owed)
	debts[emitter] = owed - whole
	fxBudget.Emit(emitter, whole, at)
	return true
end

-- As much of a stream as has to be owed before a lump of it is thrown.
local function lumpOf(): number
	local level = tier()
	return Tune.GATHER[level] / Tune.THIN[level]
end

local function burstOf(emitter: ParticleEmitter, count: number, at: Vector3?)
	fxBudget.Emit(emitter, count * Tune.THIN[tier()], at)
end

-- ============================== The one fire ==============================
-- The Electric Guitar's (its kit's `Ablaze`, guitarFx.Blaze; VFX.md 59, 101, 143): studded cubes of every size going gold,
-- orange, red while solid, bigger ones among them, round points of light thrown wider and living longer, and a soft heat
-- behind it all. Its numbers against a cube's own size, so it burns the same at a dragon's.
local EMBER_SHEET = "rbxassetid://132236971406861"
local SOFT = "rbxassetid://131076345923453"
local GUITAR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Flame.Yellow),
	ColorSequenceKeypoint.new(0.1, Flame.Amber),
	ColorSequenceKeypoint.new(0.3, Flame.Orange),
	ColorSequenceKeypoint.new(0.62, Flame.Red),
	ColorSequenceKeypoint.new(1, Flame.Deep),
})
-- The burn's on a body (flareFx's `Flames`, VFX.md 75).
local BURNING = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Flame.Hot),
	ColorSequenceKeypoint.new(0.1, Color3.fromRGB(255, 204, 78)),
	ColorSequenceKeypoint.new(0.32, Color3.fromRGB(255, 128, 34)),
	ColorSequenceKeypoint.new(0.72, Color3.fromRGB(214, 62, 22)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(142, 34, 16)),
})
local POINT_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Flame.Hot),
	ColorSequenceKeypoint.new(0.15, Color3.fromRGB(255, 232, 112)),
	ColorSequenceKeypoint.new(0.5, Flame.Amber),
	ColorSequenceKeypoint.new(1, Flame.Red),
})
-- They dim once as they hang and glow up again, slowly: the Guitar's blink twice, and a floor of them flickered.
local POINT_BLINK = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.25, 0.05),
	NumberSequenceKeypoint.new(0.5, 0.35),
	NumberSequenceKeypoint.new(0.75, 0.1),
	NumberSequenceKeypoint.new(1, 1),
})
local HEAT_COLOR = ColorSequence.new(Flame.Orange, Flame.Red)

-- How it is mixed, for something a dragon's size: how unlike each other its cubes are; for each cube so many points and so much
-- heat, and how clear that is; how big the breath's cubes are, how strong the wall it lands in, and how much bigger those down its
-- middle are.
local Look = table.freeze({
	Mixed = 0.42,
	Points = 0.08,
	Heat = 0.04,
	HeatClear = 0.78,
	Big = 1.12,
	Wall = 1.15,
	Core = 1.45,
})
dragonFireFx.Look = Look

local function cubeSize(size: number): NumberSequence
	local mixed = size * Look.Mixed
	return NumberSequence.new({
		-- (it opens over its first frames: born at half its size and the brightest there, each was a flash)
		NumberSequenceKeypoint.new(0, size * 0.16, mixed * 0.16),
		NumberSequenceKeypoint.new(0.1, size * 0.68, mixed * 0.68),
		NumberSequenceKeypoint.new(0.3, size, mixed),
		NumberSequenceKeypoint.new(1, 0),
	})
end

-- Cubes on `emitter`, flying as `fire` says.
local function cubes(emitter: ParticleEmitter, fire: houseFire.TFire)
	houseFire.Tongue(emitter, fire)
	emitter.Size = cubeSize(fire.Size)
	emitter.Color = GUITAR
end
dragonFireFx.Cubes = cubes

local twin = houseFire.Shade

-- The bigger, slower cubes among them.
function dragonFireFx.Flame(emitter: ParticleEmitter, fire: houseFire.TFire, isBall: boolean?)
	local big = table.clone(fire)
	big.Size = fire.Size * 0.5
	if isBall then big.Spread = 180 end
	cubes(emitter, big)
end

-- The points of light that go with a stream of cubes `size` big.
local function points(emitter: ParticleEmitter, size: number)
	local point = math.clamp(size * 0.27, 0.2, 0.85)
	emitter.Texture = EMBER_SHEET
	emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
	emitter.FlipbookMode = Enum.ParticleFlipbookMode.Loop
	emitter.FlipbookFramerate = NumberRange.new(18, 30)
	emitter.FlipbookStartRandom = true
	emitter.FlipbookBlendFrames = false
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, point),
		NumberSequenceKeypoint.new(0.7, point * 0.77),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Color = POINT_COLOR
	emitter.Transparency = POINT_BLINK
	emitter.LightEmission = 0.85
	emitter.LightInfluence = 0
	emitter.Brightness = 2.6
	emitter.ZOffset = 0.3
end

-- The heat behind them: a soft glow with no edge.
local function heat(emitter: ParticleEmitter, size: number)
	emitter.Texture = SOFT
	emitter.Size = NumberSequence.new(size, size * 1.2)
	emitter.Color = HEAT_COLOR
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, Look.HeatClear),
		NumberSequenceKeypoint.new(0.7, Look.HeatClear + 0.03),
		NumberSequenceKeypoint.new(1, 1),
	})
	-- Colour laid over what is behind it, hardly light added to it: added, orange on this sky is white.
	emitter.LightEmission = 0.25
	emitter.LightInfluence = 0
	-- Behind every cube of its fire, never a veil over them.
	emitter.ZOffset = -3
end

local function biggest(size: NumberSequence): number
	local most = 0
	for _, key in size.Keypoints do
		most = math.max(most, key.Value)
	end
	return most
end

dragonFireFx.Points = points
dragonFireFx.Heat = heat
dragonFireFx.NewEmitter = newEmitter

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	kit.Templates = if effects then effects:FindFirstChild(KIT) else nil
	return kit.Templates
end

-- Throws `counts` of the kit's `name` at `at` (+Y along `up`), grown to `size`.
function dragonFireFx.Burst(name: string, counts: { [string]: number }, at: Vector3, up: Vector3?, size: number?)
	local found = templates()
	if not found or not found:FindFirstChild(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	for layer, count in counts do
		burstLayers.Emit(layers, layer, count)
	end
end

-- The kit's Beam or part `name`, nil until the kit is in the place.
function dragonFireFx.Template(name: string): Instance?
	local found = templates()
	return if found then found:FindFirstChild(name) else nil
end

local hostCount = 0
-- No two of `emitters` at one ZOffset: what shared one keeps the engine's own rule, the smaller over the bigger. A hair for
-- the host itself too, for two of them side by side.
local function setApart(emitters: { [string]: ParticleEmitter })
	hostCount += 1
	local hair = hostCount % 8 * 0.0025
	local names = {}
	for name in emitters do
		names[#names + 1] = name
	end
	table.sort(names, function(a, b)
		local first, second = emitters[a], emitters[b]
		if first.ZOffset ~= second.ZOffset then return first.ZOffset < second.ZOffset end
		local big, small = biggest(first.Size), biggest(second.Size)
		if big ~= small then return big > small end
		return a < b
	end)
	local last = -math.huge
	for _, name in names do
		last = math.max(emitters[name].ZOffset, last + 0.02)
		emitters[name].ZOffset = last + hair
	end
end

-- An unseen box throwing `fires` (each a dressing of an emitter), its owner's to place and to feed (Feed).
function dragonFireFx.NewHost(name: string, size: Vector3, fires: { [string]: (ParticleEmitter) -> () }): THost
	local part = unseen(name, size)
	local emitters = {}
	for key, dress in fires do
		emitters[key] = newEmitter(part, key, function(emitter)
			dress(emitter)
			emitter.Shape = Enum.ParticleEmitterShape.Box
			emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		end)
	end
	-- Whatever throws its cubes has their points and their heat.
	local fire = emitters.Fire
	if fire and fire.Speed.Max < 60 then
		local cube = biggest(sizes[fire])
		local function boxed(emitter: ParticleEmitter)
			emitter.EmissionDirection = fire.EmissionDirection
			emitter.Shape = Enum.ParticleEmitterShape.Box
			emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		end
		emitters.Points = newEmitter(part, "Points", function(emitter)
			points(emitter, cube)
			boxed(emitter)
			local spread = math.max(fire.SpreadAngle.X * 1.5, 35)
			emitter.SpreadAngle = Vector2.new(spread, spread)
			emitter.Lifetime = NumberRange.new(fire.Lifetime.Max, fire.Lifetime.Max * 1.5)
			emitter.Speed = NumberRange.new(fire.Speed.Min + 1.5, fire.Speed.Max * 1.5 + 2)
			emitter.Acceleration = Vector3.new(0, math.max(fire.Acceleration.Y * 0.6, 4), 0)
			emitter.Drag = fire.Drag * 0.8
		end)
		emitters.Heat = newEmitter(part, "Heat", function(emitter)
			heat(emitter, math.clamp(cube * 3.2, 2, 11))
			boxed(emitter)
			emitter.Lifetime = NumberRange.new(0.35, 0.5)
			emitter.Speed = NumberRange.new(0, 1)
		end)
	end
	-- (every other smoke of the game leaves turned any way: all the same way up, its puffs are copies)
	for _, emitter in emitters do
		if emitter.Texture == houseFire.Sprites.PUFF then emitter.Rotation = NumberRange.new(0, 360) end
	end
	setApart(emitters)
	part.Parent = parentFolder()
	return { Part = part, Emitters = emitters, Size = size, FreeAt = 0, IsHeld = false }
end

function dragonFireFx.NewPool(make: () -> THost): TPool
	return { Make = make, Hosts = {} }
end

-- One of `pool` with nothing of its own in the air, to be placed and fed; nil while all `most` of them have. One fed over
-- many frames is held (IsHeld) until its owner is done with it.
function dragonFireFx.Rested(pool: TPool, most: number): THost?
	for _, host in pool.Hosts do
		if host.IsHeld or host.FreeAt > clock then continue end
		-- (what it threw out of view has not aged, and would come along)
		for _, emitter in host.Emitters do
			emitter:Clear()
		end
		return host
	end
	if #pool.Hosts >= most then return nil end
	local host = pool.Make()
	pool.Hosts[#pool.Hosts + 1] = host
	return host
end
local rested = dragonFireFx.Rested

local function place(host: THost, frame: CFrame, size: Vector3?)
	host.Part.CFrame = frame
	if not size or (size - host.Size).Magnitude < 0.05 * host.Size.Magnitude then return end
	host.Size = size
	host.Part.Size = size
end
dragonFireFx.Place = place

-- `host` threw from `emitter`: it is not free until that is dead.
local function busy(host: THost, emitter: ParticleEmitter)
	host.FreeAt = math.max(host.FreeAt, clock + emitter.Lifetime.Max)
end

-- `asked` more from `host`'s `name`: a stream, or all at once with `isBurst`.
function dragonFireFx.Feed(host: THost, name: string, asked: number, isBurst: boolean?)
	local emitter = host.Emitters[name]
	if not emitter then return end
	local at = host.Part.Position
	if isBurst then
		burstOf(emitter, asked, at)
		busy(host, emitter)
	elseif stream(emitter, asked, at) then
		busy(host, emitter)
	end
	if name ~= "Fire" or not host.Emitters.Points then return end
	local lights, glow = host.Emitters.Points, host.Emitters.Heat
	if stream(lights, asked * Look.Points, at, 1) then busy(host, lights) end
	if stream(glow, asked * Look.Heat, at, 1) then busy(host, glow) end
end
local feed = dragonFireFx.Feed

local function newLight(name: string, range: number): (BasePart, PointLight)
	local part = unseen(name, Vector3.one * 0.2)
	local light = Instance.new("PointLight")
	light.Color = Flame.Amber
	light.Range = range
	light.Brightness = 0
	light.Shadows = false
	light.Parent = part
	part.Parent = parentFolder()
	return part, light
end
dragonFireFx.NewLight = newLight

-- Lights left behind by what is over: down from as bright as they were, in their own time.
local dimming: { [PointLight]: { From: number, Age: number, Seconds: number } } = {}
function dragonFireFx.Dim(light: PointLight, seconds: number)
	local from = light.Brightness
	if from > 0 then dimming[light] = { From = from, Age = 0, Seconds = seconds } end
end

-- Its owner lights it again.
function dragonFireFx.Undim(light: PointLight)
	dimming[light] = nil
end

local function stepLights(dt: number)
	for light, one in dimming do
		one.Age += dt
		light.Brightness = one.From * (1 - smooth(one.Age / one.Seconds))
		if one.Age >= one.Seconds then dimming[light] = nil end
	end
end

-- The floor under `at`, or nil.
local function floorUnder(at: Vector3, up: number, reach: number): (Vector3?, Vector3)
	local found, normal = floorMap.Under(at + UP * up, reach, worldParams())
	return found, normal
end
dragonFireFx.FloorUnder = floorUnder

-- ============================== The breath ==============================

-- A flame's pixels over their flight: a spark at the mouth, whole two thirds out, and burnt away at its end.
local function flameSize(pixel: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, pixel * 0.36, pixel * 0.08),
		NumberSequenceKeypoint.new(0.25, pixel * 0.72, pixel * 0.16),
		NumberSequenceKeypoint.new(0.66, pixel, pixel * 0.24),
		NumberSequenceKeypoint.new(0.88, pixel * 0.72, pixel * 0.2),
		NumberSequenceKeypoint.new(1, 0),
	})
end

-- A hose's: a tight jet as it leaves the mouth, bigger and bigger along its way: seen from behind it is told over the front
-- row by that. No two alike, or they close up into one block.
local function hoseSize(pixel: number): NumberSequence
	local mixed = Look.Mixed * 0.8
	local function at(time: number, size: number): NumberSequenceKeypoint
		return NumberSequenceKeypoint.new(time, pixel * size, pixel * size * mixed)
	end
	return NumberSequence.new({
		at(0, 0.2),
		at(0.08, 0.34),
		at(0.3, 0.8),
		at(0.75, 1.4),
		NumberSequenceKeypoint.new(1, 0),
	})
end

-- In the caster's own eyes: thin until it is well away from them.
local function closeSize(pixel: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, pixel * 0.09, pixel * 0.03),
		NumberSequenceKeypoint.new(0.12, pixel * 0.2, pixel * 0.06),
		NumberSequenceKeypoint.new(0.45, pixel * 0.75, pixel * 0.24),
		NumberSequenceKeypoint.new(0.8, pixel * 1.15, pixel * 0.36),
		NumberSequenceKeypoint.new(1, 0),
	})
end

-- It is seen from behind over the front row, so by its far half: gold by a fifth of the way, orange through its middle, red only as
-- it is spent.
local HOSE_RAMP = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 226, 120)),
	ColorSequenceKeypoint.new(0.05, Flame.Yellow),
	ColorSequenceKeypoint.new(0.2, Flame.Amber),
	ColorSequenceKeypoint.new(0.5, Flame.Orange),
	ColorSequenceKeypoint.new(0.86, Flame.Red),
	ColorSequenceKeypoint.new(1, Flame.Deep),
})
-- Under the voxels' own: this many laid over each other at that are one white ball.
local HOSE_BRIGHTNESS = 1.35
-- What each flame emitter was dressed with, for one that is a hose no more.
local brightnesses: { [ParticleEmitter]: number } = {}

local FORWARD = Enum.NormalId.Front
local LANE = {
	Size = 1,
	Life = NumberRange.new(0.3),
	Speed = NumberRange.new(100),
	Spread = 5,
	Direction = FORWARD,
	Rise = 2,
	Drag = 0.4,
}
local FOOT =
	{ Size = 2.6, Life = NumberRange.new(0.32, 0.6), Speed = NumberRange.new(5, 14), Spread = 30, Rise = 13, Drag = 2 }

local CURL = {
	Size = 2.4,
	Life = NumberRange.new(0.26, 0.44),
	Speed = NumberRange.new(1, 4),
	Spread = 20,
	Direction = FORWARD,
	Rise = 5,
	Drag = 2,
}
local SPLASH = {
	Size = 1.9,
	Life = NumberRange.new(0.26, 0.5),
	Speed = NumberRange.new(16, 30),
	Spread = 28,
	Rise = -14,
	Drag = 1.6,
}

local AFTER = {
	Size = 0.55,
	Life = NumberRange.new(0.5, 1.1),
	Speed = NumberRange.new(1, 5),
	Spread = 60,
	Rise = 3,
	Drag = 1.4,
}

-- The box a splash off a body leaves; off a wall it is as wide as the flame.
local BODY_SPLASH = Vector3.new(1.8, 1.4, 0.6)

local function footSizes(host: THost, size: number, names: { string })
	for _, name in names do
		setSize(
			host.Emitters[name],
			NumberSequence.new({
				NumberSequenceKeypoint.new(0, size * 0.5, size * 0.15),
				NumberSequenceKeypoint.new(0.25, size, size * 0.25),
				NumberSequenceKeypoint.new(0.7, size * 0.7, size * 0.2),
				NumberSequenceKeypoint.new(1, 0),
			})
		)
	end
end

local FOOT_FIRES = { "Fire", "Shade", "Roll" }
local CURL_FIRES = { "Fire", "Shade" }

-- Its wheels' and splashes' cubes against its own.
local function sizeCurl(breath: TBreath, host: THost)
	footSizes(host, breath.Pixel * 0.62, CURL_FIRES)
end
local function sizeSplash(breath: TBreath, host: THost)
	local isThick = breath.Arc > 0 and not breath.IsClose
	footSizes(host, breath.Pixel * (if isThick then 0.85 else 0.6), CURL_FIRES)
end

local function newSplash(): THost
	return dragonFireFx.NewHost("BreathSplash", BODY_SPLASH, {
		Fire = function(emitter)
			cubes(emitter, SPLASH)
			emitter.Color = GUITAR
		end,
		Shade = function(emitter)
			twin(emitter, SPLASH)
		end,
	})
end

local function newCurl(): THost
	return dragonFireFx.NewHost("BreathCurl", Vector3.new(6, 0.8, 0.8), {
		Fire = function(emitter)
			cubes(emitter, CURL)
		end,
		Shade = function(emitter)
			twin(emitter, CURL)
		end,
	})
end

-- What of a breath is drawn over what, from the back. Its lanes leave 0.16 of a stud apart and it swings, so each stands
-- further from the next than that: by their places alone they changed about as it swept.
local BREATH_ORDER = table.freeze({
	Glow = -3,
	Smoke = -1.4,
	Shade = -0.85,
	Fire = 0,
	Heart = 0.45,
	Points = 0.7,
	Motes = 0.9,
})
local LANE_APART = 0.2

local function newBreath(): TBreath
	local host: THost =
		{ Part = unseen("Breath", Vector3.one * 0.4), Emitters = {}, Size = Vector3.one, FreeAt = 0, IsHeld = true }
	for lane = 1, Tune.LANES do
		local mouth = Instance.new("Attachment")
		mouth.Name = `Lane{lane}`
		mouth.Parent = host.Part
		host.Emitters[`Fire{lane}`] = newEmitter(mouth, "Fire", function(emitter)
			cubes(emitter, LANE)
		end)
		host.Emitters[`Shade{lane}`] = newEmitter(mouth, "Shade", function(emitter)
			twin(emitter, LANE)
		end)
	end
	host.Emitters.Heart = newEmitter(host.Part, "Heart", function(emitter)
		cubes(emitter, LANE)
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 140)),
			ColorSequenceKeypoint.new(0.4, Flame.Yellow),
			ColorSequenceKeypoint.new(1, Flame.Amber),
		})
	end)
	host.Emitters.Smoke = newEmitter(host.Part, "Smoke", function(emitter)
		houseFire.Soot(emitter, 2.4)
	end)
	-- Down its length with the cubes: points of light among them and a soft glow under them.
	host.Emitters.Points = newEmitter(host.Part, "Points", function(emitter)
		points(emitter, 3)
		emitter.EmissionDirection = FORWARD
	end)
	host.Emitters.Glow = newEmitter(host.Part, "Glow", function(emitter)
		heat(emitter, 4)
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9),
			NumberSequenceKeypoint.new(0.12, Look.HeatClear - 0.14),
			NumberSequenceKeypoint.new(0.75, Look.HeatClear - 0.06),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.EmissionDirection = FORWARD
	end)
	host.Emitters.Motes = newEmitter(host.Part, "Motes", function(emitter)
		cubes(emitter, {
			Size = 0.5,
			Life = NumberRange.new(0.1, 0.16),
			Speed = NumberRange.new(-26, -16),
			Spread = 70,
			Direction = FORWARD,
			Rise = 0,
			Drag = 0,
		})
		emitter.Color = GUITAR
	end)
	for name, emitter in host.Emitters do
		local lane = tonumber(string.match(name, "%d$"))
		emitter.ZOffset = BREATH_ORDER[string.gsub(name, "%d", "")] + (if lane then (lane - 2) * LANE_APART else 0)
	end
	host.Part.Parent = parentFolder()

	local foot = dragonFireFx.NewHost("BreathFoot", Vector3.new(8, 0.8, 3), {
		Fire = function(emitter)
			cubes(emitter, FOOT)
			emitter.Color = GUITAR
		end,
		Shade = function(emitter)
			twin(emitter, FOOT)
		end,
		Roll = function(emitter)
			local roll = table.clone(FOOT)
			roll.Speed, roll.Spread, roll.Direction, roll.Rise, roll.Drag = NumberRange.new(18, 34), 34, FORWARD, 8, 3
			cubes(emitter, roll)
			emitter.Color = GUITAR
		end,
		Soot = function(emitter)
			houseFire.Soot(emitter, 4)
			emitter.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.62),
				NumberSequenceKeypoint.new(0.5, 0.78),
				NumberSequenceKeypoint.new(1, 1),
			})
		end,
	})
	local after = dragonFireFx.NewHost("BreathAfter", Vector3.new(2, 1.5, 8), {
		Ember = function(emitter)
			cubes(emitter, AFTER)
			emitter.Color = GUITAR
		end,
		Soot = function(emitter)
			houseFire.Soot(emitter, 2.6)
			emitter.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.2, 0.72),
				NumberSequenceKeypoint.new(1, 1),
			})
		end,
	})
	local lamp, light = newLight("BreathLight", Tune.LIGHT_RANGE)
	local roadFrom, roadTo = Instance.new("Attachment"), Instance.new("Attachment")
	roadFrom.Parent, roadTo.Parent = lamp, lamp
	local breath: TBreath
	breath = {
		Mouth = function()
			return CFrame.identity
		end,
		Reach = 0,
		Width = 0,
		Host = host,
		Foot = foot,
		Curls = dragonFireFx.NewPool(function()
			local curl = newCurl()
			sizeCurl(breath, curl)
			return curl
		end),
		CurlOwed = table.create(Tune.CURLS, 0),
		Splashes = dragonFireFx.NewPool(function()
			local splash = newSplash()
			sizeSplash(breath, splash)
			return splash
		end),
		WallSplash = nil,
		Pixel = 1,
		Road = nil,
		RoadFrom = roadFrom,
		RoadTo = roadTo,
		Light = light,
		Lamp = lamp,
		Open = 0,
		Written = 0,
		LookAt = 0,
		Age = 0,
		IsClose = false,
		Arc = 0,
		Fall = 0,
		Speed = 100,
		HasOpened = false,
		SplashAt = 0,
		NextSplash = 0,
		Wall = nil,
		Foot0 = 0,
		CutAt = 0,
		IsCarried = false,
		Last = nil,
		Drift = Vector3.zero,
		After = after,
		Shone = 0,
		CoughAt = nil,
		End = nil,
	}

	return breath
end

-- The flame's flight written for how far it goes now.
local function writeLength(breath: TBreath, open: number)
	breath.Written = open
	local life = math.max(open / breath.Reach * (if breath.Arc > 0 then Tune.HOSE_FLIGHT else Tune.FLIGHT), 0.05)
	for name, emitter in breath.Host.Emitters do
		if name == "Smoke" or name == "Motes" then continue end
		local share = if name ~= "Heart" then 1 elseif breath.Arc > 0 then 0.24 else 0.42
		-- (a hose's burn out all along it: old and young side by side, red among the gold)
		local least = if breath.Arc > 0 and name ~= "Glow" then 0.6 else 0.86
		emitter.Lifetime = NumberRange.new(life * share * least, life * share)
	end
end

local function shapeBreath(breath: TBreath, reach: number, width: number, isClose: boolean, arc: number)
	breath.Reach, breath.Width, breath.IsClose, breath.Arc = reach, width, isClose, arc
	local isHose = arc > 0
	local flight = if isHose then Tune.HOSE_FLIGHT else Tune.FLIGHT
	-- Thrown up by what the fall takes back: over the straight line by `arc` at its middle, on it at its reach.
	local fall = 8 * arc / flight ^ 2
	local speed = math.sqrt((reach / flight) ^ 2 + (fall * flight / 2) ^ 2)
	breath.Fall, breath.Speed = fall, speed
	local pixel = reach * Tune.PIXEL * (if isClose then 0.8 else 1) * (if arc > 0 then 0.8 * Look.Big else 1)
	-- In the caster's own eyes it stays thin at the root.
	local isThick = isHose and not isClose
	local flame = if isThick then hoseSize(pixel) elseif isHose then closeSize(pixel) else flameSize(pixel)
	local heart = if isThick
		then hoseSize(pixel * 0.62)
		elseif isHose then closeSize(pixel * 0.8)
		else flameSize(pixel * 0.62)
	local spread = if isClose then Tune.CLOSE_SPREAD elseif isHose then Tune.HOSE_SPREAD else Tune.LANE_SPREAD
	-- The lanes stand so the outer ones' edges, with half a pixel, are the width that is dealt.
	local edge = math.deg(math.atan2(math.max(width / 2 - pixel * 0.35, 0.5), reach))
	local out = if isHose then edge * Tune.HOSE_FAN else math.max(edge - spread, 0)
	for name, emitter in breath.Host.Emitters do
		if name == "Smoke" or name == "Motes" then continue end
		local isHeart = name == "Heart"
		local mouth0 = emitter.Parent :: Instance
		if name == "Glow" then
			-- As wide as the stream is by then.
			local wide = pixel * (if isClose then 1 else 2)
			sizes[emitter] = NumberSequence.new({
				NumberSequenceKeypoint.new(0, wide * 0.3),
				NumberSequenceKeypoint.new(0.3, wide * 1.05),
				NumberSequenceKeypoint.new(1, wide * 2.5),
			})
			emitter.Size = sizes[emitter]
		elseif name == "Points" then
			local point = math.clamp(pixel * 0.27, 0.12, 0.85)
			sizes[emitter] = NumberSequence.new({
				-- (one before the lens is a white sheet)
				NumberSequenceKeypoint.new(0, point * (if isClose then 0.1 else 1)),
				NumberSequenceKeypoint.new(0.7, point * 0.77),
				NumberSequenceKeypoint.new(1, 0),
			})
			emitter.Size = sizes[emitter]
		else
			-- The middle lane is the mass of it: fewer, bigger lumps.
			local isMiddle = isThick and (mouth0.Name == "Lane2")
			setSize(emitter, if isHeart then heart elseif isMiddle then grown(flame, Look.Core) else flame)
		end
		emitter.Speed = NumberRange.new(speed * 0.95, speed * 1.03)
		emitter.SpreadAngle = Vector2.new(spread, spread) * (if isHeart then 0.8 else 1)
		emitter.Acceleration = UP * (if isHose then -fall else LANE.Rise)
		emitter.Drag = if isHose then 0 else LANE.Drag
		local mouth = emitter.Parent
		if not isHeart and mouth and mouth:IsA("Attachment") then
			if string.sub(name, 1, 4) == "Fire" then
				emitter.Color = if isHose then HOSE_RAMP else houseFire.RAMP
				local dressed = brightnesses[emitter] or emitter.Brightness
				brightnesses[emitter] = dressed
				emitter.Brightness = if isHose then HOSE_BRIGHTNESS else dressed
			end
			local lane = tonumber(string.sub(mouth.Name, 5)) or 1
			local turn = if Tune.LANES > 1 then (lane - 1) / (Tune.LANES - 1) * 2 - 1 else 0
			mouth.CFrame = CFrame.new(if isHose then turn * 0.16 else 0, 0, 0)
				* CFrame.Angles(0, math.rad(-turn * out), 0)
		end
	end
	-- A hose's far end is small, as far as it is.
	footSizes(breath.Foot, pixel * (if isHose then 1.45 else 1.1), FOOT_FIRES)
	-- Where a hose lands it stands up as a wall, over the heads between: that is what tells how far it goes.
	local rise = breath.Foot.Emitters.Fire
	rise.Speed = if isHose then NumberRange.new(10, 34 + 6 * Look.Wall) else FOOT.Speed
	rise.Lifetime = if isHose then NumberRange.new(0.35, 0.75) else FOOT.Life
	rise.SpreadAngle = if isHose then Vector2.new(15, 15) else Vector2.new(FOOT.Spread, FOOT.Spread)
	breath.Pixel = pixel
	for _, curl in breath.Curls.Hosts do
		sizeCurl(breath, curl)
	end
	for _, splash in breath.Splashes.Hosts do
		sizeSplash(breath, splash)
	end
	breath.Light.Range = math.clamp(reach * 0.8, 18, 48)
	breath.Written = -1
end

-- Its mouth turned up by what the arc takes back.
local function lifted(breath: TBreath, frame: CFrame): CFrame
	if breath.Arc <= 0 then return frame end
	local way = frame.LookVector * (breath.Reach / Tune.HOSE_FLIGHT) + UP * (breath.Fall * Tune.HOSE_FLIGHT / 2)
	return CFrame.lookAt(frame.Position, frame.Position + way)
end

-- It opens: a belch of it, all at once.
local function open(breath: TBreath, frame: CFrame)
	breath.HasOpened = true
	-- The lanes out of step, or they fire as one.
	for lane = 1, Tune.LANES do
		debts[breath.Host.Emitters[`Fire{lane}`]] = lane / Tune.LANES
		debts[breath.Host.Emitters[`Shade{lane}`]] = lane / Tune.LANES
	end
	place(breath.Host, lifted(breath, frame))
	writeLength(breath, breath.Reach)
	for lane = 1, Tune.LANES do
		burstOf(breath.Host.Emitters[`Fire{lane}`], 9, frame.Position)
		burstOf(breath.Host.Emitters[`Shade{lane}`], 3, frame.Position)
	end
	burstOf(breath.Host.Emitters.Heart, 14, frame.Position)
	if breath.Arc <= 0 then return end
	-- Thrown out round the mouth as it breaks out.
	dragonFireFx.Burst("Burst", { Core = 1, Sparks = 9 }, frame.Position + frame.LookVector, frame.LookVector, 0.42)
	dragonFireFx.Burst("Dust", { Dust = 2 }, frame.Position - UP * 4.3, frame.LookVector * FLAT + UP * 0.05, 1.2)
end

-- `key` breathes fire from `mouth` (its place and the way it looks, asked every frame) `reach` studs, `width` wide there,
-- until BreathEnd: the same flame at any size. Asked again, it goes on from the new mouth. `isClose`: out of the local
-- player's own mouth in first person, held low and thin under the crosshair. With an `arc` it is a player's: the chest draws
-- in for DragonFireCore's DRAW_IN, then a jet leaves that widens along its way, sags by that much, piles up where it lands,
-- rolls on over the floor and splashes up off what it hits.
function dragonFireFx.Breath(
	key: any,
	mouth: () -> CFrame,
	reach: number,
	width: number,
	isClose: boolean?,
	arc: number?
)
	local breath = breaths[key]
	local isNew = breath == nil
	local high = arc or 0
	if not breath then
		breath = table.remove(spareBreaths) or newBreath()
		breaths[key] = breath
		breath.Age = 0
		breath.LookAt = 0
		breath.End = nil
		breath.Wall = nil
		breath.Open = reach
		breath.HasOpened = false
		breath.SplashAt = 0
		breath.CoughAt = nil
		breath.Last, breath.Drift, breath.Shone = nil, Vector3.zero, 0
	end
	breath.Mouth = mouth
	if
		isNew
		or breath.Reach ~= reach
		or breath.Width ~= width
		or breath.IsClose ~= (isClose == true)
		or breath.Arc ~= high
	then
		shapeBreath(breath, reach, width, isClose == true, high)
	end
	if isNew and high <= 0 then open(breath, mouth()) end
end

-- It is over, and burns out by itself. `isCarried`: its mouth goes on being told (the caster's own head) until it has.
function dragonFireFx.BreathEnd(key: any, isCarried: boolean?)
	local breath = breaths[key]
	if not breath then return end
	breaths[key] = nil
	breath.CutAt, breath.IsCarried = breath.Age, isCarried == true
	breath.Shone = breath.Light.Brightness
	breath.CoughAt = if breath.Arc > 0 and breath.HasOpened then breath.Age + Tune.COUGH else nil
	-- (any other mouth smokes at once)
	if not breath.CoughAt and breath.HasOpened and not breath.IsClose then burstOf(breath.Host.Emitters.Smoke, 3) end
	ending[#ending + 1] = breath
end

-- The strip under the hose, from `from` to `to` (shares of its length): as wide everywhere as what is dealt there.
local function layRoad(breath: TBreath, from: number, to: number)
	local road = breath.Road
	if not road then
		local template = dragonFireFx.Template("Road")
		if not template or not template:IsA("Beam") then return end
		road = template:Clone()
		road.Attachment0, road.Attachment1 = breath.RoadFrom, breath.RoadTo
		road.Parent = breath.Lamp
		breath.Road = road
	end
	local strip = road :: Beam
	local ends = breath.End
	local frame = breath.Mouth()
	local flat = frame.LookVector * FLAT
	if not ends or flat.Magnitude < 1e-3 or to - from < 0.02 then
		if strip.Enabled then strip.Enabled = false end
		return
	end
	local start = Vector3.new(frame.Position.X, breath.Foot0, frame.Position.Z)
	local finish = start + flat.Unit * breath.Open
	finish = Vector3.new(finish.X, ends.Y, finish.Z)
	local a, b = start:Lerp(finish, from) + UP * Tune.ROAD_UP, start:Lerp(finish, to) + UP * Tune.ROAD_UP
	local along = (b - a).Unit
	local side = along:Cross(UP).Unit
	breath.RoadFrom.WorldCFrame = CFrame.fromMatrix(a, along, side)
	breath.RoadTo.WorldCFrame = CFrame.fromMatrix(b, along, side)
	strip.Width0 = DragonFireCore.HalfWidth(breath.Open * from, breath.Reach, breath.Width) * 2
	strip.Width1 = DragonFireCore.HalfWidth(breath.Open * to, breath.Reach, breath.Width) * 2
	if not strip.Enabled then strip.Enabled = true end
end

-- Whether `key` breathes now, and where its flame ends on the floor.
function dragonFireFx.IsBreathing(key: any): (boolean, Vector3?)
	local breath = breaths[key]
	return breath ~= nil, if breath then breath.End else nil
end

-- The hose's head: wheels of fire rolling forward from where it lands, one after another.
local function stepCurls(breath: TBreath, ends: Vector3, flat: Vector3, across: number, dt: number, share: number)
	local radius = breath.Reach * Tune.CURL_SIZE
	local side = CFrame.lookAt(Vector3.zero, flat)
	local lump = lumpOf()
	for index, owed in breath.CurlOwed do
		local turn = breath.Age / Tune.CURL_SECONDS + index / Tune.CURLS
		local out = turn % 1
		local strong = math.sin(math.pi * math.min(out * 1.15, 1)) ^ 0.6
		-- (owed no more than two lumps, for when every one of them is still burning out)
		owed = math.min(owed + Tune.CURL_FIRE / Tune.CURLS * strong * share * dt, lump * 2)
		local curl = if owed >= lump then rested(breath.Curls, Tune.CURL_POOL[tier()]) else nil
		breath.CurlOwed[index] = if curl then 0 else owed
		if not curl then continue end
		local angle = (breath.Age * Tune.CURL_TURNS + index * 0.37) * 2 * math.pi
		-- Its top goes forward, as a wheel's does; it grows as it leaves and is spent at its end.
		local big = radius * (0.65 + 0.5 * out)
		local at = ends
			+ flat * ((out - 0.35) * Tune.CURL_OUT + math.sin(angle) * big)
			+ UP * (big * 0.9 + math.cos(angle) * big)
		place(curl, CFrame.new(at) * side, Vector3.new(across, 0.8, 0.8))
		feed(curl, "Fire", owed)
		feed(curl, "Shade", owed * Tune.CURL_SHADE / Tune.CURL_FIRE)
	end
end

-- Off the bodies it hits, each in its turn, thrown up and back off the side it hit them on; off a wall, all along it.
local function stepSplash(breath: TBreath, at: Vector3, look: Vector3, dt: number)
	local wall = breath.Wall
	local along0 = breath.WallSplash
	if wall then
		local splash = along0 or rested(breath.Splashes, Tune.SPLASH_POOL[tier()])
		if not splash then return end
		splash.IsHeld, breath.WallSplash = true, splash
		local spot = at + look * (breath.Open - 0.5)
		place(
			splash,
			CFrame.new(spot) * CFrame.fromMatrix(Vector3.zero, wall:Cross(UP).Unit, UP),
			Vector3.new(DragonFireCore.HalfWidth(breath.Open, breath.Reach, breath.Width) * 1.3, 2.4, 0.6)
		)
		feed(splash, "Fire", Tune.WALL_SPLASH * dt)
		feed(splash, "Shade", Tune.WALL_SPLASH * 0.4 * dt)
		return
	elseif along0 then
		along0.IsHeld, breath.WallSplash = false, nil
	end
	local frameOf, shapeOf = dragonFireFx.FrameOf, dragonFireFx.ShapeOf
	local count = #alightOrder
	if not frameOf or count == 0 or breath.Age < breath.SplashAt then return end
	local flat = (look * FLAT).Unit
	-- A few looks a time, past those out of it.
	for _ = 1, math.min(count, 12) do
		breath.NextSplash = breath.NextSplash % count + 1
		local id = alightOrder[breath.NextSplash]
		local frame = frameOf(id)
		if not frame then continue end
		local offset = (frame.Position - at) * FLAT
		local along = offset:Dot(flat)
		if along < 1 or along > breath.Open then continue end
		local half = DragonFireCore.HalfWidth(along, breath.Reach, breath.Width)
		if (offset - flat * along).Magnitude > half + 1 then continue end
		local splash = rested(breath.Splashes, Tune.SPLASH_POOL[tier()])
		if not splash then return end
		breath.SplashAt = breath.Age + 1 / Tune.SPLASHES
		local shape = if shapeOf then shapeOf(id) else nil
		local tall, thick = if shape then shape.y else 5, if shape then shape.z else 1
		local spot = frame.Position - flat * (thick + 0.4) + UP * (tall * 0.8)
		-- Up, leaning back the way it came and to the side it hit.
		local up = (UP - flat * 0.35 + flat:Cross(UP) * random:NextNumber(-0.5, 0.5)).Unit
		place(splash, CFrame.fromMatrix(spot, flat:Cross(UP).Unit, up), BODY_SPLASH)
		feed(splash, "Fire", Tune.SPLASH, true)
		feed(splash, "Shade", Tune.SPLASH * 0.4, true)
		return
	end
end

-- Where its mouth is: as it is told, or on as it last went.
local function mouthNow(breath: TBreath, dt: number, isOver: boolean): CFrame
	local last = breath.Last
	if isOver and not breath.IsCarried and last then
		local on = last + breath.Drift * dt
		breath.Last = on
		return on
	end
	local frame = breath.Mouth()
	if last and dt > 0 then
		local drift = (frame.Position - last.Position) / dt
		if drift.Magnitude <= Tune.DRIFT then breath.Drift = breath.Drift:Lerp(drift, 0.4) end
	end
	breath.Last = frame
	return frame
end

-- `gone`: how long ago it was cut off.
local function stepBreath(breath: TBreath, dt: number, gone: number?)
	breath.Age += dt
	local frame = mouthNow(breath, dt, gone ~= nil)
	local at, look = frame.Position, frame.LookVector
	local isHose = breath.Arc > 0
	local filling = if isHose then breath.Age / DragonFireCore.Breath.DRAW_IN else 1
	if filling < 1 then
		-- The chest fills: light, and what is about it drawn in.
		place(breath.Host, frame)
		stream(breath.Host.Emitters.Motes, Tune.GATHER_MOTES * dt, at)
		breath.Lamp.CFrame = CFrame.new(at + look * 0.6)
		breath.Light.Brightness = Tune.GATHER_LIGHT * smooth(filling)
		return
	end
	if not breath.HasOpened then open(breath, frame) end
	place(breath.Host, lifted(breath, frame))
	if breath.Age >= breath.LookAt then
		breath.LookAt = breath.Age + Tune.LOOK_SECONDS
		local hit, length = sightCast(at, look * breath.Reach, worldParams())
		breath.Open = math.clamp(length, 1.5, breath.Reach)
		breath.Wall = if hit and math.abs(hit.Normal.Y) < 0.6 then hit.Normal else nil
		local tip = at + look * (breath.Open * 0.94)
		breath.End = floorUnder(tip, 2, 9)
		if isHose then
			local under = floorUnder(at, 1, 9)
			breath.Foot0 = if under then under.Y else at.Y - 3.4
		end
	end
	local length = breath.Open
	if math.abs(length - breath.Written) > math.max(breath.Written, 1) * Tune.LENGTH_STEP then
		writeLength(breath, length)
	end

	-- Over, its mouth thins first; what is on its way still lands, and burns down there.
	local travels = if isHose then Tune.HOSE_FLIGHT else Tune.FLIGHT
	local leaves = if gone then 1 - smooth(gone / Tune.THINS) else 1
	local burns = if gone then 1 - smooth((gone - travels * 0.7) / Tune.BURNS) else 1
	-- Shorter, it is as thick with fewer.
	local share = (0.45 + 0.55 * length / breath.Reach) * (if isHose then Tune.HOSE_THIN else 1) * leaves * dt
	local emitters = breath.Host.Emitters
	local lump = if isHose then Tune.HOSE_GATHER[tier()] else nil
	for lane = 1, Tune.LANES do
		stream(emitters[`Fire{lane}`], Tune.FIRE / Tune.LANES * share, at, lump)
		stream(emitters[`Shade{lane}`], Tune.SHADE / Tune.LANES * share * (if isHose then 1.5 else 1), at, lump)
	end
	stream(emitters.Points, Tune.FIRE * Look.Points * share, at, 1)
	stream(emitters.Glow, Tune.GLOW * Look.Heat * share, at, 1)
	stream(emitters.Heart, Tune.HEART * (if breath.IsClose or isHose then 0.6 else 1) * leaves * dt, at)

	local ends = breath.End
	local flight = if isHose then Tune.HOSE_FLIGHT + DragonFireCore.Breath.DRAW_IN else Tune.FLIGHT * 0.7
	local flat = look * FLAT
	if breath.Age > flight and flat.Magnitude > 1e-3 then
		local across = DragonFireCore.HalfWidth(length, breath.Reach, breath.Width) * 2 * Tune.FOOT_SHARE
		if ends then
			local foot = (if isHose then 1.25 * Look.Wall else 1) * burns
			place(
				breath.Foot,
				CFrame.new(ends + UP * 0.5) * CFrame.lookAt(Vector3.zero, flat),
				Vector3.new(across, 0.8, math.max(breath.Reach * 0.16, 2))
			)
			feed(breath.Foot, "Fire", Tune.FOOT * foot * dt)
			feed(breath.Foot, "Shade", Tune.FOOT_SHADE * 0.5 * burns * dt)
			feed(breath.Foot, "Roll", Tune.ROLL * (if isHose then 0.4 else 1) * burns * dt)
			feed(breath.Foot, "Soot", 7 * dt)
			if isHose and not breath.Wall then stepCurls(breath, ends, flat.Unit, across, dt, burns) end
		end
		if isHose and leaves > 0.3 then stepSplash(breath, at, look, dt) end
	end

	breath.Lamp.CFrame = CFrame.new(at + look * (length * Tune.LIGHT_AT) + UP)
	if gone then
		breath.Light.Brightness = breath.Shone * (1 - smooth(gone / Tune.DIMS))
		-- The strip runs off after the last of the flame.
		if isHose then layRoad(breath, smooth(gone / Tune.ROAD_OFF), 1) end
		if gone > Tune.LINGERS or flat.Magnitude < 1e-3 then return end
		-- What hangs over its way: the last cubes go out one by one, and a little smoke.
		local many = math.min(length / Tune.LONG, 1.4) * math.sin(math.pi * math.min(gone / Tune.LINGERS, 1)) * dt
		local tall = math.max(length * 0.06, 0.4)
		place(
			breath.After,
			CFrame.lookAt(at + look * (length * (if breath.IsClose then 0.68 else 0.52)), at + look * length),
			Vector3.new(
				DragonFireCore.HalfWidth(length * 0.5, breath.Reach, breath.Width) * 0.9,
				tall,
				length * (if breath.IsClose then 0.6 else 0.9)
			)
		)
		feed(breath.After, "Ember", Tune.EMBERS * many)
		feed(breath.After, "Soot", Tune.SMOKES * many)
		return
	end
	if isHose then layRoad(breath, 0, math.min((breath.Age - DragonFireCore.Breath.DRAW_IN) / Tune.ROAD_SECONDS, 1)) end
	local flicker = 0.9 + 0.1 * math.sin(clock * 27) * math.sin(clock * 11.3)
	breath.Light.Brightness = Tune.LIGHT
		* smooth((breath.Age - (if isHose then DragonFireCore.Breath.DRAW_IN * 0.5 else 0)) / 0.08)
		* flicker
		* (if breath.IsClose then 0.7 else 1)
end

-- Those cut off: each goes on until nothing of it is seen.
local function stepEnding(dt: number)
	for index = #ending, 1, -1 do
		local breath = ending[index]
		local gone = breath.Age - breath.CutAt
		if not breath.HasOpened then
			-- Cut off with the chest still filling: only its light was there.
			breath.Age += dt
			breath.Light.Brightness = breath.Shone * (1 - smooth(gone / Tune.THINS))
		else
			stepBreath(breath, dt, gone)
		end
		local cough = breath.CoughAt
		if cough and breath.Age >= cough then
			breath.CoughAt = nil
			local frame = breath.Last or breath.Mouth()
			writeLength(breath, breath.Reach * 0.24)
			burstOf(breath.Host.Emitters.Fire2, 7, frame.Position)
			burstOf(breath.Host.Emitters.Shade2, 4, frame.Position)
			-- (never before the lens)
			if not breath.IsClose then burstOf(breath.Host.Emitters.Smoke, 6, frame.Position) end
		end
		if gone < Tune.GONE then continue end
		table.remove(ending, index)
		breath.Light.Brightness = 0
		if breath.Road and breath.Road.Enabled then breath.Road.Enabled = false end
		local along = breath.WallSplash
		if along then
			along.IsHeld, breath.WallSplash = false, nil
		end
		spareBreaths[#spareBreaths + 1] = breath
	end
end

-- ============================== The floor ==============================

local LICK = {
	Size = 3.8,
	Life = NumberRange.new(0.45, 0.9),
	Speed = NumberRange.new(4, 11),
	Spread = 18,
	Rise = 12,
	Drag = 1.7,
}

local function newLickHost(): THost
	return dragonFireFx.NewHost("FloorFlames", Vector3.new(8, 0.6, 8), {
		Fire = function(emitter)
			cubes(emitter, LICK)
			emitter.Color = GUITAR
		end,
		Shade = function(emitter)
			twin(emitter, LICK)
		end,
		Ember = function(emitter)
			cubes(emitter, {
				Size = 0.6,
				Life = NumberRange.new(0.6, 1.2),
				Speed = NumberRange.new(1, 5),
				Spread = 40,
				Rise = 5,
				Drag = 1.2,
			})
			emitter.Color = GUITAR
		end,
		Soot = function(emitter)
			houseFire.Soot(emitter, 3)
			emitter.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.7),
				NumberSequenceKeypoint.new(0.5, 0.82),
				NumberSequenceKeypoint.new(1, 1),
			})
		end,
	})
end

local bedPool = dragonFireFx.NewPool(newLickHost)

-- The square of the floor `floor` throws from, by its corners.
local function squareOf(floor: TFloor): (Vector3, Vector3)
	local half = FLAT * (floor.Radius * 0.75)
	return floor.At + UP * 0.4 - half, floor.At + UP * 0.4 + half
end

local function areaOf(low: Vector3, high: Vector3): number
	return (high.X - low.X) * (high.Z - low.Z)
end

-- How much of one bed over `bed` and the square from `low` to `high` would lie outside both, a step of the floor between them
-- counting as much more; math.huge when that is too much of it.
local function waste(bed: TBed, low: Vector3, high: Vector3): number
	local own = areaOf(bed.Low, bed.High) + areaOf(low, high)
	local more = areaOf(bed.Low:Min(low), bed.High:Max(high)) - own + math.abs(bed.Low.Y - low.Y) * 100
	return if more <= own * Tune.BED_WASTE then more else math.huge
end

local function placeBed(bed: TBed)
	local size = bed.High - bed.Low
	place(bed.Host, CFrame.new((bed.Low + bed.High) / 2), Vector3.new(size.X, 0.6 + size.Y, size.Z))
	bed.IsLoose = false
end

-- `bed` is to throw from `low` to `high`.
local function widen(bed: TBed, low: Vector3, high: Vector3)
	if (bed.Low - low).Magnitude + (high - bed.High).Magnitude > Tune.BED_STEP then bed.IsLoose = true end
	bed.Low, bed.High = low, high
end

local function dropBed(bed: TBed)
	bed.Host.IsHeld = false
	local index = table.find(beds, bed)
	if index then table.remove(beds, index) end
end

local function newBed(floor: TFloor, low: Vector3, high: Vector3)
	local host = rested(bedPool, Tune.BED_HOSTS[tier()])
	if not host then return end
	host.IsHeld = true
	local bed: TBed = { Host = host, Fires = { floor }, Low = low, High = high, IsLoose = false }
	floor.Bed = bed
	beds[#beds + 1] = bed
	placeBed(bed)
end

-- `floor` throws from a bed of its own, or with those nearest it once there are enough.
local function giveBed(floor: TFloor)
	local low, high = squareOf(floor)
	-- (a few over, which are drawn together at leisure: mergeBeds)
	if #beds < Tune.BEDS[tier()] + 3 then newBed(floor, low, high) end
	if floor.Bed then return end

	local best: TBed? = nil
	local least = math.huge
	for _, bed in beds do
		local more = waste(bed, low, high)
		if more < least then
			best, least = bed, more
		end
	end
	if not best then
		newBed(floor, low, high)
		return
	end
	floor.Bed = best
	best.Fires[#best.Fires + 1] = floor
	widen(best, best.Low:Min(low), best.High:Max(high))
end

local function leaveBed(floor: TFloor)
	local bed = floor.Bed
	if not bed then return end
	floor.Bed = nil
	table.remove(bed.Fires, table.find(bed.Fires, floor))
	if #bed.Fires == 0 then
		dropBed(bed)
		return
	end
	-- What still burns of it is all it throws from.
	local low, high = squareOf(bed.Fires[1])
	for index = 2, #bed.Fires do
		local from, to = squareOf(bed.Fires[index])
		low, high = low:Min(from), high:Max(to)
	end
	widen(bed, low, high)
end

-- One step a frame at the most: the two beds that lie best side by side become one while there are more than there should be,
-- and one that has grown goes on from a host at rest, laid as wide as it is; the old one burns out where it stands.
local function mergeBeds()
	local level = tier()
	if #beds > Tune.BEDS[level] then
		local first: TBed?, second: TBed? = nil, nil
		local least = math.huge
		for index, bed in beds do
			for other = index + 1, #beds do
				local more = waste(bed, beds[other].Low, beds[other].High)
				if more < least then
					first, second, least = bed, beds[other], more
				end
			end
		end
		if first and second then
			for _, floor in second.Fires do
				floor.Bed = first
				first.Fires[#first.Fires + 1] = floor
			end
			widen(first, first.Low:Min(second.Low), first.High:Max(second.High))
			dropBed(second)
		end
	end
	for _, bed in beds do
		if not bed.IsLoose then continue end
		local host = rested(bedPool, Tune.BED_HOSTS[level])
		if not host then return end
		bed.Host.IsHeld, host.IsHeld = false, true
		bed.Host = host
		placeBed(bed)
		return
	end
end

-- What only passed has an id of its own, under the server's.
local singed = 0

local function takePlate(): BasePart?
	local spare = table.remove(sparePlates)
	if spare then return spare end
	local template = dragonFireFx.Template("FloorFire")
	if not template or not template:IsA("BasePart") or plateCount >= Tune.PLATES then return nil end
	plateCount += 1
	local plate = template:Clone()
	plate.Parent = parentFolder()
	return plate
end

local function dropFloor(id: number, floor: TFloor)
	floors[id] = nil
	floorCount -= 1
	leaveBed(floor)
	local plate = floor.Plate
	if not plate then return end
	plate.CFrame = CFrame.new(0, -400, 0)
	if floor.Char then floor.Char.Transparency = 1 end
	if floor.Ember then floor.Ember.Transparency = 1 end
	sparePlates[#sparePlates + 1] = plate
end

-- The floor at `at` burns, `radius` round it, for `seconds` from now, as fire `id` (one told again burns on).
function dragonFireFx.Lay(id: number, at: Vector3, radius: number, seconds: number)
	local floor = floors[id]
	if floor then
		floor.Until, floor.Dying = now + seconds, Tune.DYING
		local isWider = radius > floor.Radius
		if isWider then floor.Radius = radius end
		if not floor.Bed then
			giveBed(floor)
		elseif isWider then
			local low, high = squareOf(floor)
			widen(floor.Bed, floor.Bed.Low:Min(low), floor.Bed.High:Max(high))
		end
		if not isWider then return end
		local plate = floor.Plate
		if plate then plate.Size = Vector3.new(radius * Tune.PLATE, 0.05, radius * Tune.PLATE) end
		return
	end

	local plate = takePlate()
	local seed = random:NextNumber(0, math.pi * 2)
	floor = {
		At = at,
		Radius = radius,
		Until = now + seconds,
		Dying = Tune.DYING,
		Since = now,
		Plate = plate,
		Char = if plate then plate:FindFirstChild("Char") :: Decal? else nil,
		Ember = if plate then plate:FindFirstChild("Ember") :: Decal? else nil,
		CharClear = 1,
		EmberClear = 1,
		Seed = seed,
		Bed = nil,
	}
	floors[id] = floor
	floorCount += 1
	if plate then
		local _, normal = floorUnder(at, 2, 6)
		plate.Size = Vector3.new(radius * Tune.PLATE, 0.05, radius * Tune.PLATE)
		-- Each a hair over the last, so two that cross are never in one plane.
		plate.CFrame = kitLayers.Aimed(at + normal * (0.02 + (id % 24) * 0.004), normal)
			* CFrame.Angles(0, math.floor(seed * 2) * math.pi / 2, 0)
	end
	-- It catches.
	if seconds > 0 then
		giveBed(floor)
		if floor.Bed then feed(floor.Bed.Host, "Fire", Tune.CATCH * radius / 5, true) end
		return
	end
	-- What fire only passed over flares once, and has no bed.
	local host = rested(bedPool, Tune.BED_HOSTS[tier()])
	if not host then return end
	place(host, CFrame.new(at + UP * 0.4), Vector3.new(radius * 1.5, 0.6, radius * 1.5))
	feed(host, "Fire", Tune.CATCH * radius / 5, true)
	feed(host, "Ember", 2 * radius / 5, true)
end

-- Fire has only passed over the floor at `at`: it flares there and leaves its char.
function dragonFireFx.Singe(at: Vector3, radius: number)
	singed -= 1
	dragonFireFx.Lay(singed, at, radius, 0)
end

-- The burning floor nearest `from` (nil: none), and how many of them burn within `reach` of it: what its bed is heard by.
function dragonFireFx.FloorNear(from: Vector3, reach: number): (Vector3?, number)
	local nearest: Vector3? = nil
	local best, count = math.huge, 0
	for _, floor in floors do
		if floor.Until <= now then continue end
		local distance = (floor.At - from).Magnitude
		if distance < reach then
			count += 1
		end
		if distance >= best then continue end
		best, nearest = distance, floor.At
	end
	return nearest, count
end

-- Fire `id` goes out, from as strong as it burns now: its char is left a moment.
function dragonFireFx.PutOut(id: number)
	local floor = floors[id]
	if not floor or floor.Until <= now then return end
	local strong = math.min((floor.Until - now) / floor.Dying, 1)
	if (floor.Until - now) <= Tune.OUT * strong then return end
	floor.Until, floor.Dying = now + Tune.OUT * strong, Tune.OUT
end

-- A decal's clearness in steps, written only as it changes.
local function fade(decal: Decal?, asked: number, was: number): number
	local step = math.round(asked * Tune.FADE_STEPS) / Tune.FADE_STEPS
	if step ~= was and decal then decal.Transparency = step end
	return step
end

-- What the fires of each bed ask for, summed: how much of them there is over a fire's square for their size, how strong.
local function feedBeds(dt: number)
	mergeBeds()
	local each = Tune.LICK * dt * math.min(Tune.LICK_MOST / (Tune.LICK * floorCount), 1)
	for index = #beds, 1, -1 do
		local bed = beds[index]
		local flames, embers, soot = 0, 0, 0
		for at = #bed.Fires, 1, -1 do
			local floor = bed.Fires[at]
			local left = floor.Until - now
			if left <= -Tune.LICK_AFTER then
				leaveBed(floor)
				continue
			end
			local size = floor.Radius / 5
			local strong = smooth(left / floor.Dying) * (0.75 + 0.25 * smooth(1 - (now - floor.Since) / 0.8))
			flames += size ^ 1.4 * strong
			embers += size * (1.25 - strong)
			soot += size
		end
		local host = bed.Host
		feed(host, "Fire", each * flames)
		feed(host, "Shade", each * Tune.LICK_SHADE / Tune.LICK * flames)
		feed(host, "Ember", each * 0.32 * embers)
		feed(host, "Soot", each * 0.035 * soot)
	end
end

local function stepFloors(dt: number)
	for id, floor in floors do
		local left = floor.Until - now
		if left < -Tune.CHAR_AFTER then
			dropFloor(id, floor)
			continue
		end
		if left > 0 and not floor.Bed then giveBed(floor) end
		local born = now - floor.Since
		local dying = smooth(left / floor.Dying)
		local breath = 0.06 + Tune.BREATHES_BY / 2 * math.sin(now * Tune.BREATHES + floor.Seed * 5)
		local ember = 1 - math.min(smooth(born / 0.12), 0.22 + 0.78 * dying) * (0.74 - breath)
		if left <= 0 then ember = 1 - 0.22 * (0.74 - breath) * math.max(1 + left / 0.5, 0) end
		floor.EmberClear = fade(floor.Ember, ember, floor.EmberClear)
		local char = Tune.CHAR_CLEAR + (1 - Tune.CHAR_CLEAR) * (1 - smooth(born / 0.1))
		if left < 0 then char = math.max(char, 1 - smooth((left + Tune.CHAR_AFTER) / Tune.CHAR_FADE)) end
		floor.CharClear = fade(floor.Char, char, floor.CharClear)
	end

	local lamp, light = floorLamp, floorLight
	if floorCount == 0 then
		if light and light.Brightness ~= 0 then light.Brightness = 0 end
		return
	end
	feedBeds(dt)

	if not lamp or not light then
		lamp, light = newLight("FloorLight", Tune.FLOOR_RANGE)
		floorLamp, floorLight = lamp, light
	end
	local focus = Workspace.CurrentCamera.Focus.Position
	local sum, weight = Vector3.zero, 0
	for _, floor in floors do
		local left = floor.Until - now
		if left <= 0 then continue end
		local near = smooth(left / floor.Dying) / (1 + ((floor.At - focus) / 30).Magnitude ^ 2)
		sum += floor.At * near
		weight += near
	end
	local shown = 0
	if weight > 0.02 then
		shown = Tune.FLOOR_LIGHT * math.min(weight * 1.2, 1) * (0.94 + 0.06 * math.sin(clock * 5.3))
		local to = sum / weight + UP * 7
		local from = (lamp :: BasePart).Position
		local isFar = (to - from).Magnitude > 60
		-- It slides from fire to fire, never jumps.
		local lampPart = lamp :: BasePart
		lampPart.CFrame = CFrame.new(if isFar then to else from:Lerp(to, 1 - math.exp(-dt * 6)))
	end
	(light :: PointLight).Brightness = shown
end

-- ============================== The bodies ==============================

-- The burn's own fire (flareFx.Burning): thrown round the chest and carried up over the body; its cubes half as big again, or a
-- crowd hides them, and borne up till they stand over the head.
local BODY = {
	Size = 1.2,
	Life = NumberRange.new(0.4, 0.65),
	Speed = NumberRange.new(3, 6),
	Spread = 180,
	Rise = 26,
	Drag = 4,
}
local BODY_BOX = Vector3.new(0.8, 1, 0.8)

local function newBodyHost(name: string): THost
	return dragonFireFx.NewHost(name, BODY_BOX, {
		Fire = function(emitter)
			cubes(emitter, BODY)
			emitter.Color = BURNING
			emitter.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, BODY.Size, BODY.Size * 0.15),
				NumberSequenceKeypoint.new(0.6, BODY.Size * 0.8, BODY.Size * 0.15),
				NumberSequenceKeypoint.new(1, 0),
			})
		end,
		Shade = function(emitter)
			twin(emitter, BODY)
		end,
	})
end

local bodyPool = dragonFireFx.NewPool(function()
	return newBodyHost("BodyFlames")
end)

-- The bodies with these ids burn for `seconds` more.
function dragonFireFx.Alight(ids: { number }, seconds: number)
	for _, id in ids do
		if not alight[id] then alightOrder[#alightOrder + 1] = id end
		alight[id] = math.max(alight[id] or 0, now + seconds)
	end
end

local flares, flaresAt = 0, 0
-- Whether one more body may flare up now: a crowd dying at once is not a flare each.
local function mayFlare(): boolean
	local most = Tune.FLARES[tier()]
	flares = math.min(flares + (clock - flaresAt) * most, most * 0.4)
	flaresAt = clock
	if flares < 1 then return false end
	flares -= 1
	return true
end

function dragonFireFx.IsAlight(id: number): boolean
	local untilAt = alight[id]
	return untilAt ~= nil and untilAt > now
end

-- Body `id` went down: its fire goes with it, once it has been seen to fall (its ids are used again on the range).
function dragonFireFx.Died(id: number, at: Vector3)
	if not dragonFireFx.IsAlight(id) then return end
	alight[id] = now + Tune.DIED
	if mayFlare() then dragonFireFx.Burst("Burning", { Flames = 4, Embers = 2, Smoke = 1 }, at, UP, 1) end
end

local function forgetBody(index: number)
	alight[alightOrder[index]] = nil
	alightOrder[index] = alightOrder[#alightOrder]
	alightOrder[#alightOrder] = nil
end

-- The flames of thrown body `index` are over.
local function letFall(index: number)
	local one = table.remove(thrown, index)
	if one and one.Host then one.Host.IsHeld = false end
end

local function thrownBurning(body: any)
	if #thrown >= Tune.THROWN then letFall(1) end
	thrown[#thrown + 1] = { Body = body, Age = 0, Host = nil }
end

-- (charred as the Guitar's and the Fireball's dead are: darker, a crowd of them put out the fire they fly through)
-- What a death in this fire looks like: thrown off burning, charred, breaking into burnt bricks.
local BURN: blasts.TBurn = table.freeze({ AshColor = Flame.Burnt, OnThrown = thrownBurning, Brick = Tune.CHAR_COLOR })
dragonFireFx.BURN = BURN

-- The host's flame on body `id`: over its lower half, rising, no wider than it.
local function flameOn(host: THost, id: number, frame: CFrame, asked: number)
	local shapeOf = dragonFireFx.ShapeOf
	local shape = if shapeOf then shapeOf(id) else nil
	local tall, half = if shape then shape.y else 5, if shape then shape.z else 1
	-- A body bigger than most is burning all over, not at one point of it.
	local more = math.max(tall / 5, 1)
	place(host, frame * CFrame.new(0, tall * 0.62, 0), BODY_BOX * (more * 2.4 - 1.4))
	feed(host, "Fire", asked * math.max(half, 1))
	feed(host, "Shade", asked * 0.34)
end

-- The next of the `count` alight that wears no whole flame and is near enough to be seen: its id and where it is.
local function nextBare(frameOf: (id: number) -> CFrame?, count: number, tries: number): (number?, CFrame?)
	local focus = Workspace.CurrentCamera.Focus.Position
	local reach = Tune.BODY_STUDS * fxBudget.Scale()
	for _ = 1, math.min(count, tries) do
		nextBody = nextBody % count + 1
		local id = alightOrder[nextBody]
		local frame = if hasHost[id] then nil else frameOf(id)
		if frame and (frame.Position - focus).Magnitude <= reach then return id, frame end
	end
	return nil, nil
end

local function stepAlight(frameOf: (id: number) -> CFrame?, count: number, dt: number)
	local level = tier()
	-- A host stays with one body while it burns, so its flame is one flame from the feet to over its head; then it burns out
	-- where that body was, and another takes the next that has none.
	for index = #burning, 1, -1 do
		local one = burning[index]
		local frame = if dragonFireFx.IsAlight(one.Id) then frameOf(one.Id) else nil
		if not frame then
			hasHost[one.Id] = nil
			one.Host.IsHeld = false
			table.remove(burning, index)
			continue
		end
		flameOn(one.Host, one.Id, frame, Tune.BODY * smooth((alight[one.Id] - now) / Tune.BODY_DYING + 0.15) * dt)
	end
	while #burning < Tune.BODY_HOSTS[level] do
		local id, frame = nextBare(frameOf, count, 6)
		local host = if id then rested(bodyPool, Tune.BODY_POOL[level]) else nil
		if not id or not frame or not host then break end
		host.IsHeld, hasHost[id] = true, true
		burning[#burning + 1] = { Id = id, Host = host }
		flameOn(host, id, frame, Tune.BODY * dt)
	end

	-- A lick here and there on all the rest says they burn too.
	if count <= #burning then return end
	local lump = lumpOf()
	restOwed = math.min(restOwed + Tune.BODY_REST * dt, lump * 2)
	if restOwed < lump then return end
	local id, frame = nextBare(frameOf, count, 6)
	local host = if id then rested(bodyPool, Tune.BODY_POOL[level]) else nil
	if not id or not frame or not host then return end
	flameOn(host, id, frame, restOwed)
	restOwed = 0
end

local function stepBodies(dt: number)
	for index = #alightOrder, 1, -1 do
		if alight[alightOrder[index]] <= now then forgetBody(index) end
	end
	local count = #alightOrder
	local frameOf = dragonFireFx.FrameOf
	if frameOf and (count > 0 or #burning > 0) then stepAlight(frameOf, count, dt) end

	for index = #thrown, 1, -1 do
		local one = thrown[index]
		one.Age += dt
		if one.Age >= Tune.THROWN_SECONDS then
			letFall(index)
			continue
		end
		local host = one.Host or rested(bodyPool, Tune.BODY_POOL[tier()])
		if not host then continue end
		host.IsHeld, one.Host = true, host
		place(host, CFrame.new(one.Body.center), BODY_BOX)
		feed(host, "Fire", 15 * (1 - one.Age / Tune.THROWN_SECONDS) * dt)
		feed(host, "Shade", 5 * dt)
	end
end

-- ============================== The leaps ==============================

local TAIL =
	{ Size = 1.9, Life = NumberRange.new(0.18, 0.4), Speed = NumberRange.new(0, 3), Spread = 180, Rise = 7, Drag = 3 }

local leapPool = dragonFireFx.NewPool(function()
	return dragonFireFx.NewHost("Leap", Vector3.new(0.7, 0.7, 1), {
		Fire = function(emitter)
			cubes(emitter, TAIL)
		end,
		Shade = function(emitter)
			twin(emitter, TAIL)
		end,
	})
end)

-- A flame leaps from `from` (a body's feet, where it burnt up) onto the body `id`.
function dragonFireFx.Leap(from: Vector3, id: number)
	local frameOf = dragonFireFx.FrameOf
	local frame = if frameOf then frameOf(id) else nil
	if not frame then return end
	local start, to = from + UP * 3.4, frame.Position + UP * 4.2
	if #leaps >= Tune.LEAPS[tier()] then return end
	local host = rested(leapPool, Tune.LEAP_POOL[tier()])
	if not host then return end
	host.IsHeld = true
	local length = (to - start).Magnitude
	leaps[#leaps + 1] = {
		Host = host,
		From = start,
		Id = id,
		To = to,
		Age = 0,
		Seconds = math.clamp(length / Tune.LEAP_SPEED, Tune.LEAP_LEAST, Tune.LEAP_MOST),
		Last = start,
	}
end

-- A body catches: it flares up from the feet.
local function flare(at: Vector3)
	if mayFlare() then dragonFireFx.Burst("Burning", { Flames = 5, Embers = 1 }, at, UP, 1) end
end

local function stepLeaps(dt: number)
	local frameOf = dragonFireFx.FrameOf
	for index = #leaps, 1, -1 do
		local leap = leaps[index]
		leap.Age += dt
		local frame = if frameOf then frameOf(leap.Id) else nil
		if frame then leap.To = frame.Position + UP * 4.2 end
		local share = math.min(leap.Age / leap.Seconds, 1)
		-- Over the heads between them, or it is lost in the crowd.
		local rise = Tune.LEAP_OVER + (leap.To - leap.From).Magnitude * Tune.LEAP_RISE
		local at = leap.From:Lerp(leap.To, share) + UP * (4 * rise * share * (1 - share))
		local path = at - leap.Last
		if path.Magnitude > 0.05 then
			place(
				leap.Host,
				CFrame.lookAt(leap.Last + path / 2, at),
				Vector3.new(0.7, 0.7, math.max(math.round(path.Magnitude * 2) / 2, 0.5))
			)
			feed(leap.Host, "Fire", Tune.LEAP_RATE * dt)
			feed(leap.Host, "Shade", Tune.LEAP_RATE * 0.35 * dt)
		end
		leap.Last = at
		if share < 1 then continue end
		leaps[index] = leaps[#leaps]
		leaps[#leaps] = nil
		leap.Host.IsHeld = false
		flare(leap.To - UP * 3.8)
	end
end

-- ============================== A frame ==============================

-- Every fire goes out: a new run.
function dragonFireFx.Clear()
	for id in floors do
		dragonFireFx.PutOut(id)
	end
	for key in breaths do
		dragonFireFx.BreathEnd(key)
	end
	table.clear(alight)
	table.clear(alightOrder)
	for _, one in burning do
		one.Host.IsHeld = false
	end
	table.clear(burning)
	table.clear(hasHost)
	while thrown[1] do
		letFall(1)
	end
end

-- Once a frame on the match's clock: its time and the game seconds since the last.
function dragonFireFx.Step(at: number, dt: number)
	-- The match's clock starts again with each run: what burns goes on by the new one.
	if at < now - 1 then
		local back = at - now
		for _, floor in floors do
			floor.Until += back
			floor.Since += back
		end
		for id, untilAt in alight do
			alight[id] = untilAt + back
		end
	end
	now = at
	clock += dt
	if dt > 0 then
		for _, breath in breaths do
			stepBreath(breath, dt)
		end
		stepEnding(dt)
		stepFloors(dt)
		stepBodies(dt)
		stepLeaps(dt)
		stepLights(dt)
	end
	kitLayers.EndFrame(kit)
end

-- What dies alight, or in a breath or on a burning floor, dies of this fire (EnemiesController asks as a body falls).
blasts.OfBody = function(id: number, point: Vector3): (Vector3?, number, blasts.TBurn?, number)
	if not dragonFireFx.IsAlight(id) then return nil, 0, nil, 1 end
	for _, source in dragonFireFx.Sources do
		local from, force, lift = source(point)
		-- (not charred: that is a Highlight, drawn over all the light they fly through; a crowd of them was a brown wall)
		if from then return from, force, nil, lift end
	end
	-- Out of the nearest breath, else off its feet a little to any side.
	for _, breath in breaths do
		local frame = breath.Mouth()
		if (point - frame.Position).Magnitude > breath.Reach * 1.2 then continue end
		return frame.Position, Tune.DEATH_FORCE, BURN, Tune.DEATH_LIFT
	end
	local turn = random:NextNumber(0, math.pi * 2)
	return point + Vector3.new(math.cos(turn), -0.5, math.sin(turn)) * 3, Tune.DEATH_FORCE * 0.6, BURN, Tune.DEATH_LIFT
end

return dragonFireFx
