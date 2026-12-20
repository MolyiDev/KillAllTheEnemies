-- The chests' look by rarity, drawn through huntPieces for the treasure hunt and the Crystal Siege: each chest's grade
-- (the numbers of its moves, effects and sounds, each rarity past the one under it) and what it rolls for itself, so
-- no two open alike (VFX.md 97, Assets/sounds/Review/Chests). Every emitter is the chest's own, so chests opening
-- together never share one, and a stream is thrown a few a frame, never through an emitter's Rate.
-- `Assets/effects/chest` films it through this module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local fxLater = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxLater)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)

local chestFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
	PUFF = "rbxassetid://137289777881204",
})

local WHITE = Color3.new(1, 1, 1)
local EVENTS = "Events"
local UP = Vector3.yAxis

-- A colour's ramp (VFX.md 51): pale, hue, a deep tone and what it cools to.
type TRamp = { Pale: Color3, Hue: Color3, Deep: Color3, Cool: Color3 }
local function ramp(pale: Color3, hue: Color3, deep: Color3, cool: Color3): TRamp
	return table.freeze({ Pale = pale, Hue = hue, Deep = deep, Cool = cool })
end
-- The coins' amber (huntFx's Gold), and each rarity's (Theme.Rarities' accents, SiegeCore.STEP_COLORS); the
-- Legendary's blue is its enamel and the Gems'.
local GOLD = ramp(
	Color3.fromRGB(255, 246, 196),
	Color3.fromRGB(255, 196, 40),
	Color3.fromRGB(214, 112, 10),
	Color3.fromRGB(110, 50, 8)
)
local VIOLET = ramp(
	Color3.fromRGB(228, 210, 255),
	Color3.fromRGB(160, 96, 255),
	Color3.fromRGB(92, 40, 196),
	Color3.fromRGB(40, 16, 92)
)
local PINK = ramp(
	Color3.fromRGB(255, 214, 240),
	Color3.fromRGB(255, 72, 196),
	Color3.fromRGB(176, 20, 120),
	Color3.fromRGB(80, 8, 58)
)
local BLUE = ramp(
	Color3.fromRGB(214, 232, 255),
	Color3.fromRGB(74, 146, 255),
	Color3.fromRGB(28, 64, 182),
	Color3.fromRGB(12, 24, 82)
)
-- The Mythic Chest's hell (chestHoleFx's fire): an ember's orange cooling to the deep red, and its scales' crimson
-- (Theme's Mythic).
local EMBER = ramp(
	Color3.fromRGB(255, 228, 176),
	Color3.fromRGB(255, 112, 40),
	Color3.fromRGB(196, 36, 28),
	Color3.fromRGB(84, 12, 16)
)
local CRIMSON = ramp(
	Color3.fromRGB(255, 204, 208),
	Color3.fromRGB(230, 60, 72),
	Color3.fromRGB(148, 20, 40),
	Color3.fromRGB(60, 8, 20)
)
-- The dust a slam throws off the floor, lit as the floor is.
local DUST = table.freeze({ Color3.fromRGB(170, 160, 146), Color3.fromRGB(120, 112, 102) })

-- A chest's numbers, each rarity past the one under it. Seconds unless named.
export type TGrade = {
	-- Its burst's colours past its gold heart, and its light's colour and reach.
	Accents: { TRamp },
	Light: Color3,
	Range: number,
	-- The rattle: built over Build (its last Breath a hush, the lid slammed shut and the body trembling), the beat
	-- speeding from Hz to HzEnd, the lid lifting Lid degrees a knock, the lock Lock, the handles Handle, the body Hop
	-- studs and Roll degrees; Float studs off the floor at its height, dropped through the hush. Tease: the chance its
	-- lid jumps open once on the way and slams shut.
	Build: number,
	Breath: number,
	Hz: number,
	HzEnd: number,
	Lid: number,
	Lock: number,
	Handle: number,
	Hop: number,
	Roll: number,
	Float: number,
	Tease: number,
	-- The pop: the lid thrown at PopHz, a hop of PopHop studs, a roll of PopRoll degrees, a twist of Twist about its
	-- up, its handles swinging Swing. Burst: its counts against the Wooden Chest's; Size its sizes.
	PopHz: number,
	PopHop: number,
	PopRoll: number,
	Twist: number,
	Swing: number,
	Burst: number,
	Size: number,
	-- Rays out of the seam a knock; pixels drawn in a second at the full build; rings on the pop; shockwaves over the
	-- floor; shards thrown; confetti; pixels rising a second while it stands open.
	Seam: number,
	Gather: number,
	Rings: number,
	Waves: number,
	Shards: number,
	Confetti: number,
	Motes: number,
	-- How long it stands open before it sinks.
	Hold: number,
	-- The camera's shake against the Wooden Chest's, and a lens punch in degrees for a watcher near it.
	Shake: number,
	Punch: number,
	-- Its sounds (Sounds.Events). BuildCue under its whole rattle, played as it comes up: its beat is the pop, cut to
	-- the chest's wait (SiegeCore.CHEST_OPENS: change them together). KnockCue on each knock as its lid lands, TeaseCue
	-- as its lid teases (its slam baked TEASE_SECONDS in; "" for the Wooden, which never teases), OpenCue as it pops.
	-- The build and the opening are played by whoever runs the chest (the hunt, the siege); the rest here. "" plays
	-- nothing: the Mythic Chest's are the stall's (Sounds.Stall, on its clips).
	BuildCue: string,
	KnockCue: string,
	TeaseCue: string,
	OpenCue: string,
}

local GRADES: { [string]: TGrade } = table.freeze({
	WoodenChest = table.freeze({
		Accents = { GOLD },
		Light = GOLD.Hue,
		Range = 22,
		Build = 0.8,
		Breath = 0,
		Hz = 7,
		HzEnd = 7,
		Lid = 9,
		Lock = 26,
		Handle = 18,
		Hop = 0.1,
		Roll = 4.5,
		Float = 0,
		Tease = 0,
		PopHz = 3.4,
		PopHop = 0.5,
		PopRoll = 3,
		Twist = 0,
		Swing = 40,
		Burst = 1,
		Size = 1,
		Seam = 0,
		Gather = 0,
		Rings = 1,
		Waves = 0,
		Shards = 0,
		Confetti = 0,
		Motes = 3,
		Hold = 3.4,
		Shake = 1,
		Punch = 0,
		BuildCue = "HuntRattle",
		KnockCue = "ChestKnock",
		TeaseCue = "",
		OpenCue = "ChestWoodenOpen",
	}),
	RareChest = table.freeze({
		Accents = { VIOLET },
		Light = VIOLET.Hue,
		Range = 26,
		Build = 1.05,
		Breath = 0.12,
		Hz = 7,
		HzEnd = 8.5,
		Lid = 12,
		Lock = 30,
		Handle = 22,
		Hop = 0.14,
		Roll = 5.5,
		Float = 0,
		Tease = 0.3,
		PopHz = 3.8,
		PopHop = 0.7,
		PopRoll = 4,
		Twist = 4,
		Swing = 50,
		Burst = 1.45,
		Size = 1.2,
		Seam = 3,
		Gather = 0,
		Rings = 2,
		Waves = 0,
		Shards = 0,
		Confetti = 0,
		Motes = 7,
		Hold = 3.6,
		Shake = 1.5,
		Punch = 1.5,
		BuildCue = "ChestRareBuild",
		KnockCue = "ChestKnock",
		TeaseCue = "ChestRareTease",
		OpenCue = "ChestRareOpen",
	}),
	EpicChest = table.freeze({
		Accents = { PINK },
		Light = PINK.Hue,
		Range = 30,
		Build = 1.45,
		Breath = 0.2,
		Hz = 6.5,
		HzEnd = 9.5,
		Lid = 15,
		Lock = 34,
		Handle = 26,
		Hop = 0.18,
		Roll = 6.5,
		Float = 0.9,
		Tease = 0.55,
		PopHz = 4.2,
		PopHop = 0.8,
		PopRoll = 5,
		Twist = 6,
		Swing = 58,
		Burst = 2,
		Size = 1.45,
		Seam = 4,
		Gather = 60,
		Rings = 2,
		Waves = 1,
		Shards = 10,
		Confetti = 0,
		Motes = 11,
		Hold = 3.9,
		Shake = 2.2,
		Punch = 2.5,
		BuildCue = "ChestEpicBuild",
		KnockCue = "ChestKnock",
		TeaseCue = "ChestEpicTease",
		OpenCue = "ChestEpicOpen",
	}),
	LegendaryChest = table.freeze({
		Accents = { GOLD, BLUE },
		Light = GOLD.Hue,
		Range = 36,
		Build = 2,
		Breath = 0.24,
		Hz = 6,
		HzEnd = 10,
		Lid = 18,
		Lock = 38,
		Handle = 30,
		Hop = 0.22,
		Roll = 7,
		Float = 2.4,
		Tease = 0.65,
		PopHz = 4.6,
		PopHop = 0.9,
		PopRoll = 6,
		Twist = 8,
		Swing = 66,
		Burst = 2.7,
		Size = 1.8,
		Seam = 6,
		Gather = 110,
		Rings = 3,
		Waves = 2,
		Shards = 18,
		Confetti = 70,
		Motes = 16,
		Hold = 4.4,
		Shake = 3.2,
		Punch = 4,
		BuildCue = "ChestLegendaryBuild",
		KnockCue = "ChestKnock",
		TeaseCue = "ChestLegendaryTease",
		OpenCue = "ChestLegendaryOpen",
	}),
	-- The trader robot's Mythic Chest (StallController's ChestShow), a step past the Legendary in its hell's colours.
	MythicChest = table.freeze({
		Accents = { GOLD, EMBER, CRIMSON },
		Light = EMBER.Hue,
		Range = 40,
		Build = 2,
		Breath = 0.26,
		Hz = 6,
		HzEnd = 10.5,
		Lid = 20,
		Lock = 42,
		Handle = 34,
		Hop = 0.25,
		Roll = 7.5,
		Float = 2.4,
		Tease = 0.7,
		PopHz = 5,
		PopHop = 1,
		PopRoll = 7,
		Twist = 9,
		Swing = 72,
		Burst = 3.4,
		Size = 2.1,
		Seam = 7,
		Gather = 140,
		Rings = 3,
		Waves = 2,
		Shards = 24,
		Confetti = 80,
		Motes = 20,
		Hold = 4.6,
		Shake = 4,
		Punch = 4.5,
		BuildCue = "",
		KnockCue = "",
		TeaseCue = "",
		OpenCue = "",
	}),
})

-- The Wooden Chest's pop (what huntFx's OPEN was), each count grown by a grade's Burst.
local POP = table.freeze({ Bars = 7, Rays = 16, Pops = 8, Glints = 22 })

local Tune = table.freeze({
	-- Each open's counts are its grade's times one in this range; its rattle's beat times one in RATTLE_VARY.
	BURST_VARY = NumberRange.new(0.85, 1.2),
	RATTLE_VARY = NumberRange.new(0.9, 1.1),
	-- A tease comes this share of the way through the build.
	TEASE_AT = NumberRange.new(0.4, 0.65),
	-- A ring after the first comes this much later than the one before it, this much bigger.
	RING_DELAY = 0.07,
	RING_GROWTH = 0.28,
	-- The pop's staged beats: shards, the second wave, the confetti and its second throw.
	SHARDS_DELAY = 0.03,
	WAVE_DELAY = 0.12,
	CONFETTI_DELAY = 0.08,
	CONFETTI_AGAIN = 0.42,
	-- Shards: out at OUT and up at LIFT studs a second, grown with the chest's size; at most SHARDS alive.
	SHARD_OUT = NumberRange.new(9, 20),
	SHARD_LIFT = NumberRange.new(20, 38),
	SHARDS = 48,
	-- What the pixels drawn in reach from: a sphere this wide at the Wooden Chest's size, each crossing to the mouth in
	-- GATHER_SECONDS and going out there. The stream stops that long before the chest opens, so the last ray lands in
	-- it as it pops: stopped any later, the rays still flying were lost under the pop and read as cut off (the user).
	GATHER_WIDE = 12,
	GATHER_SECONDS = 0.46,
	-- The stream thins to nothing over this long before it stops, so the last rays trickle in rather than all going at
	-- once: cut off, every ray still showing was behind the chest a fifth of a second later (the user).
	GATHER_TAPER = 0.25,
	-- A knock's sound plays as its lid lands, this share of a knock after the strike (huntPieces' KICK_UP: change them
	-- together), unless that is within KNOCK_SLACK of the pop; none within KNOCK_GAP of the last, from any chest (a
	-- fast cue never stacks on itself).
	KICK_UP = 0.55,
	KNOCK_SLACK = 0.03,
	KNOCK_GAP = 0.08,
})

-- What a chest rolled for itself as it was made: its beat's speed and phase, the seed its knocks and wanders are
-- drawn from, the way it rolls and twists, its counts, when its lid teases (a share of the build, or nil), and which of
-- its two flourishes it throws.
export type TVary = {
	Hz: number,
	Phase: number,
	Seed: number,
	Side: number,
	Twist: number,
	Hop: number,
	Burst: number,
	TeaseAt: number?,
	Flourish: number,
}

-- One chest's look: its grade and roll, its mouth on its root and its feet on the floor, its emitters by name (the
-- gather's among them) and each accent layer's names, the beats its pop owes, the knock it last leaked on.
export type TState = {
	Grade: TGrade,
	Vary: TVary,
	Mouth: Attachment,
	Feet: Attachment,
	Emitters: { [string]: ParticleEmitter },
	Layers: TLayers,
	Calls: fxLater.TCalls,
	-- Its clock as last stepped, to hang a knock's sound on.
	Clock: number,
	LastKnock: number,
	-- What its streams owe (fractions of a particle carried frame to frame), and whether its motes are rising.
	GatherOwed: number,
	MotesOwed: number,
	IsRising: boolean,
}

-- An accent layer's emitter names, one an accent ("Seam" -> "Seam1", "Seam2"), made once a grade: never built again
-- a knock or a mote.
type TLayers = { [string]: { string } }
local ACCENT_LAYERS = table.freeze({ "Rays", "Pops", "Glints", "Fountain", "Seam", "Motes" })

type TTemplate = { Mouth: Attachment, Feet: Attachment, Gather: Part?, Layers: TLayers }

local templates: { [string]: TTemplate } = {}
local random = Random.new()
-- Every emitter on a chest, run at the match's scale: a stopped match holds what it threw where it is.
local particles = scaledEmitters.New()
local shards = thrownPieces.NewPool("ChestShards", Tune.SHARDS)
local shardTemplates: { BasePart } = {}
-- When the last knock's sound played (os.clock), for KNOCK_GAP across every chest.
local lastKnockAt = -math.huge

local function numbers(points: { number }, scale: number?): NumberSequence
	local by = scale or 1
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[(i + 1) // 2] = NumberSequenceKeypoint.new(points[i], points[i + 1] * by)
	end
	return NumberSequence.new(keys)
end

local function colors(...: Color3): ColorSequence
	local list = { ... }
	local keys = table.create(#list)
	for i, color in list do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), color)
	end
	return ColorSequence.new(keys)
end

local function newEmitter(name: string, texture: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == Sprites.BLOCK then voxels.Dress(emitter) end
	if texture == Sprites.PUFF then houseFire.Sheet(emitter) end
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = parent
	return emitter
end

-- ============================== Its emitters, built once a grade

-- The gold heart every chest pops with (huntFx's OPEN, grown with `size`): a white-hot core, first-frame bars and the
-- glow left behind it.
local function buildHeart(mouth: Attachment, size: number)
	local core = newEmitter("Core", Sprites.BLOCK, mouth)
	core.Lifetime = NumberRange.new(0.1, 0.12)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 6, 1, 0 }, size)
	core.Color = colors(WHITE, GOLD.Pale, GOLD.Hue)
	core.LightEmission = 1
	core.Brightness = 2

	local bars = newEmitter("Bars", Sprites.BLOCK, mouth)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.Squash = numbers({ 0, -3.8, 1, -3.8 })
	bars.Lifetime = NumberRange.new(0.045, 0.07)
	bars.Speed = NumberRange.new(80 * size, 130 * size)
	bars.Drag = 14
	bars.Size = numbers({ 0, 1.2, 1, 0.8 }, math.sqrt(size))
	bars.Color = colors(WHITE, GOLD.Pale, GOLD.Hue)
	bars.LightEmission = 1
	bars.Brightness = 2

	local afterglow = newEmitter("Afterglow", Sprites.SOFT, mouth)
	afterglow.Lifetime = NumberRange.new(0.45 * size, 0.55 * size)
	afterglow.Speed = NumberRange.new(0)
	afterglow.Size = numbers({ 0, 10, 1, 18 }, size)
	afterglow.Transparency = numbers({ 0, 0.45, 1, 1 })
	afterglow.Color = colors(GOLD.Pale, GOLD.Hue, GOLD.Deep)
	afterglow.LightEmission = 1
	afterglow.ZOffset = -0.5

	-- The tease's and the hush's small flash at the seam.
	local flick = newEmitter("Flick", Sprites.SOFT, mouth)
	flick.Lifetime = NumberRange.new(0.16, 0.2)
	flick.Speed = NumberRange.new(0)
	flick.Size = numbers({ 0, 3, 1, 6 }, size)
	flick.Transparency = numbers({ 0, 0.3, 1, 1 })
	flick.Color = colors(GOLD.Pale, GOLD.Hue)
	flick.LightEmission = 1
end

-- An accent's layers (ACCENT_LAYERS), suffixed `i`: rays and pops past the edge, a twinkle left hanging, a fountain of
-- it, the seam's leaks, and its pixels rising while it stands open.
local function buildAccent(mouth: Attachment, i: number, color: TRamp, size: number)
	-- Shafts of light out of the mouth, upward: they open, hold and die where they stop.
	local rays = newEmitter(`Rays{i}`, Sprites.BLOCK, mouth)
	rays.Orientation = Enum.ParticleOrientation.VelocityParallel
	rays.EmissionDirection = Enum.NormalId.Top
	rays.SpreadAngle = Vector2.new(70, 70)
	rays.Squash = numbers({ 0, -2.8, 1, -2.8 })
	rays.Lifetime = NumberRange.new(0.18 * math.sqrt(size), 0.28 * math.sqrt(size))
	rays.Speed = NumberRange.new(30 * size, 48 * size)
	rays.Drag = 9
	rays.Size = numbers({ 0, 1.1, 1, 0.5 }, math.sqrt(size))
	rays.Transparency = numbers({ 0, 0.25, 1, 1 })
	rays.Color = colors(color.Pale, color.Hue)
	rays.LightEmission = 1
	rays.Brightness = 2

	-- Big pixels thrown past the edge that go off there after the heart is gone.
	local pops = newEmitter(`Pops{i}`, Sprites.BLOCK, mouth)
	pops.EmissionDirection = Enum.NormalId.Top
	pops.SpreadAngle = Vector2.new(80, 80)
	pops.Lifetime = NumberRange.new(0.55, 0.8)
	pops.Speed = NumberRange.new(36 * math.sqrt(size), 60 * math.sqrt(size))
	pops.Drag = 5
	pops.Size = numbers({ 0, 0, 0.39, 0, 0.4, 2.2, 0.7, 1.2, 1, 0 }, math.sqrt(size))
	pops.Color = colors(WHITE, color.Hue, color.Deep)
	pops.LightEmission = 0.5
	pops.Brightness = 1.4

	-- A twinkle left hanging and drifting up.
	local glints = newEmitter(`Glints{i}`, Sprites.BLOCK, mouth)
	glints.Lifetime = NumberRange.new(0.7 * math.sqrt(size), 1.3 * math.sqrt(size))
	glints.Speed = NumberRange.new(8 * math.sqrt(size), 22 * math.sqrt(size))
	glints.Drag = 3
	glints.Acceleration = Vector3.new(0, 5, 0)
	glints.Size = numbers({ 0, 0.7, 1, 0.7 })
	glints.Transparency = numbers({ 0, 0, 0.2, 0.7, 0.4, 0, 0.6, 0.8, 0.8, 0.1, 1, 1 })
	glints.Color = colors(color.Pale, color.Hue)
	glints.LightEmission = 1
	glints.Brightness = 1.5

	-- A fountain of it thrown straight up out of the heap (a flourish).
	local fountain = newEmitter(`Fountain{i}`, Sprites.BLOCK, mouth)
	fountain.EmissionDirection = Enum.NormalId.Top
	fountain.SpreadAngle = Vector2.new(12, 12)
	fountain.Lifetime = NumberRange.new(0.9, 1.4)
	fountain.Speed = NumberRange.new(30 * math.sqrt(size), 52 * math.sqrt(size))
	fountain.Drag = 2.2
	fountain.Acceleration = Vector3.new(0, -26, 0)
	fountain.Size = numbers({ 0, 0.8, 0.6, 0.6, 1, 0 })
	fountain.Transparency = numbers({ 0, 0, 0.5, 0.1, 0.7, 0.6, 1, 1 })
	fountain.RotSpeed = NumberRange.new(-200, 200)
	fountain.Rotation = NumberRange.new(0, 360)
	fountain.Color = colors(WHITE, color.Pale, color.Hue)
	fountain.LightEmission = 1
	fountain.Brightness = 1.6

	-- Light leaking out of the seam on a knock: short bars out flat round the lid's line, gone at once.
	local seam = newEmitter(`Seam{i}`, Sprites.BLOCK, mouth)
	seam.Orientation = Enum.ParticleOrientation.VelocityParallel
	seam.EmissionDirection = Enum.NormalId.Front
	seam.SpreadAngle = Vector2.new(6, 100)
	seam.Squash = numbers({ 0, -3, 1, -3 })
	seam.Lifetime = NumberRange.new(0.1, 0.16)
	seam.Speed = NumberRange.new(26, 40)
	seam.Drag = 10
	seam.Size = numbers({ 0, 0.7, 1, 0.3 }, math.sqrt(size))
	seam.Color = colors(WHITE, color.Pale, color.Hue)
	seam.LightEmission = 1
	seam.Brightness = 2

	-- Pixels rising off the heap while it stands open, winking.
	local motes = newEmitter(`Motes{i}`, Sprites.BLOCK, mouth)
	motes.EmissionDirection = Enum.NormalId.Top
	motes.SpreadAngle = Vector2.new(40, 40)
	motes.Lifetime = NumberRange.new(1, 1.7)
	motes.Speed = NumberRange.new(1.5, 4.5)
	motes.Drag = 0.6
	motes.Acceleration = Vector3.new(0, 2.5, 0)
	motes.Size = numbers({ 0, 0, 0.15, 0.5, 0.8, 0.4, 1, 0 })
	motes.Transparency = numbers({ 0, 0, 0.3, 0.1, 0.45, 0.7, 0.6, 0, 1, 0.4 })
	motes.Color = colors(color.Pale, color.Hue)
	motes.LightEmission = 1
	motes.Brightness = 1.5
end

-- The pop's square rings, flat, most of their growth in their first quarter, each after the first bigger and in the
-- next accent. Half see-through and about the mound's size at the Wooden Chest's: solid and 18 across it flooded the
-- floor (the hunt's first film). A fat ring is a solid shape: half light in the deep tone, or over a bright floor it
-- burns white.
local function buildRings(mouth: Attachment, grade: TGrade)
	for k = 1, grade.Rings do
		local color = grade.Accents[(k - 1) % #grade.Accents + 1]
		local ring = newEmitter(`Ring{k}`, Sprites.FATFRAME, mouth)
		ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		ring.EmissionDirection = Enum.NormalId.Top
		ring.SpreadAngle = Vector2.zero
		ring.Speed = NumberRange.new(0.01)
		ring.Lifetime = NumberRange.new(0.38 + 0.05 * (k - 1), 0.42 + 0.05 * (k - 1))
		ring.Size = numbers({ 0, 1, 0.25, 10, 1, 13 }, math.sqrt(grade.Size) * (1 + Tune.RING_GROWTH * (k - 1)))
		ring.Transparency = numbers({ 0, 0.3 + 0.12 * (k - 1), 0.6, 0.65, 1, 1 })
		ring.Color = colors(color.Hue, color.Deep)
		ring.LightEmission = 0.5
		ring.Brightness = 1.3
	end
end

-- What lands on the floor under it: the shockwave, the dust a slam throws, the light that holds it up.
local function buildFeet(feet: Attachment, grade: TGrade)
	local size = grade.Size
	local last = grade.Accents[#grade.Accents]
	local wave = newEmitter("Wave", Sprites.FATFRAME, feet)
	wave.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	wave.EmissionDirection = Enum.NormalId.Top
	wave.SpreadAngle = Vector2.zero
	wave.Speed = NumberRange.new(0.01)
	wave.Lifetime = NumberRange.new(0.5, 0.55)
	wave.Size = numbers({ 0, 3, 0.2, 16, 1, 21 }, math.sqrt(size))
	wave.Transparency = numbers({ 0, 0.55, 0.5, 0.78, 1, 1 })
	wave.Color = colors(last.Pale, last.Hue, last.Deep)
	wave.LightEmission = 0.5
	wave.Brightness = 1.2

	local wash = newEmitter("Wash", Sprites.SOFT, feet)
	wash.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	wash.EmissionDirection = Enum.NormalId.Top
	wash.SpreadAngle = Vector2.zero
	wash.Speed = NumberRange.new(0.01)
	wash.Lifetime = NumberRange.new(0.6, 0.7)
	wash.Size = numbers({ 0, 5, 0.3, 12, 1, 15 }, math.sqrt(size))
	wash.Transparency = numbers({ 0, 0.65, 1, 1 })
	wash.Color = colors(last.Hue, last.Deep, last.Cool)
	wash.LightEmission = 0.8

	-- A pulse of its light on the floor under it on each knock while it hangs off the floor: what holds it up.
	local lift = newEmitter("Lift", Sprites.SOFT, feet)
	lift.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	lift.EmissionDirection = Enum.NormalId.Top
	lift.SpreadAngle = Vector2.zero
	lift.Speed = NumberRange.new(0.01)
	lift.Lifetime = NumberRange.new(0.32, 0.38)
	lift.Size = numbers({ 0, 4, 1, 8 }, math.sqrt(size))
	lift.Transparency = numbers({ 0, 0.55, 1, 1 })
	lift.Color = colors(last.Pale, last.Hue, last.Deep)
	lift.LightEmission = 1

	-- Dust stirred off the floor under it as it hangs, low and slow.
	local stir = newEmitter("Stir", Sprites.PUFF, feet)
	stir.EmissionDirection = Enum.NormalId.Top
	stir.SpreadAngle = Vector2.new(80, 80)
	stir.Lifetime = NumberRange.new(0.5, 0.8)
	stir.Speed = NumberRange.new(3, 7)
	stir.Drag = 3
	stir.Acceleration = Vector3.new(0, 1.5, 0)
	stir.Size = numbers({ 0, 0.6, 0.5, 1.4, 1, 1.8 }, math.sqrt(size))
	stir.Transparency = numbers({ 0, 0.5, 0.6, 0.7, 1, 1 })
	stir.Rotation = NumberRange.new(0, 360)
	stir.RotSpeed = NumberRange.new(-30, 30)
	stir.Color = colors(DUST[1], DUST[2])
	stir.LightInfluence = 1

	local dust = newEmitter("Dust", Sprites.PUFF, feet)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.SpreadAngle = Vector2.new(88, 88)
	dust.Lifetime = NumberRange.new(0.6, 0.95)
	dust.Speed = NumberRange.new(10 * size, 18 * size)
	dust.Drag = 5
	dust.Acceleration = Vector3.new(0, 2, 0)
	dust.Size = numbers({ 0, 1.1, 0.4, 2.4, 1, 3 }, math.sqrt(size))
	dust.Transparency = numbers({ 0, 0.2, 0.6, 0.45, 1, 1 })
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-40, 40)
	dust.Color = colors(DUST[1], DUST[2])
	dust.LightInfluence = 1

	if grade.Confetti <= 0 then return end
	-- Confetti thrown high out of the mouth, fluttering down (its squash flips it as it turns): one emitter a colour,
	-- its first three accents' (white for a third it lacks).
	local accents = grade.Accents
	for index = 1, 3 do
		local accent = accents[index]
		local color = if accent then accent.Hue else WHITE
		local confetti = newEmitter(`Confetti{index}`, Sprites.BLOCK, feet)
		confetti.EmissionDirection = Enum.NormalId.Top
		confetti.SpreadAngle = Vector2.new(32, 32)
		confetti.Lifetime = NumberRange.new(2.2, 3.2)
		confetti.Speed = NumberRange.new(38, 62)
		confetti.Drag = 1.7
		confetti.Acceleration = Vector3.new(0, -16, 0)
		confetti.Size = numbers({ 0, 0.55, 0.85, 0.5, 1, 0 })
		confetti.Squash =
			numbers({ 0, 0.8, 0.12, -0.8, 0.25, 0.8, 0.37, -0.8, 0.5, 0.8, 0.62, -0.8, 0.75, 0.8, 1, -0.8 })
		confetti.Rotation = NumberRange.new(0, 360)
		confetti.RotSpeed = NumberRange.new(-260, 260)
		confetti.Color = ColorSequence.new(color)
		confetti.LightEmission = 0.3
		confetti.Brightness = 1.3
	end
end

-- The pixels drawn in toward it as it builds: born on a sphere round its mouth, flying in.
local function buildGather(grade: TGrade): Part?
	if grade.Gather <= 0 then return nil end
	local wide = Tune.GATHER_WIDE * grade.Size
	local part = Instance.new("Part")
	part.Name = "Gather"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * wide
	part.Transparency = 1
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	local color = grade.Accents[#grade.Accents]
	local gather = newEmitter("Gather", Sprites.BLOCK, part)
	gather.Shape = Enum.ParticleEmitterShape.Sphere
	gather.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	gather.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	gather.SpreadAngle = Vector2.zero
	gather.Orientation = Enum.ParticleOrientation.VelocityParallel
	-- One life and one speed: each crosses its radius in exactly its life, so it goes out at the mouth, never short of
	-- it nor through and out the far side.
	gather.Lifetime = NumberRange.new(Tune.GATHER_SECONDS)
	gather.Speed = NumberRange.new(wide / 2 / Tune.GATHER_SECONDS)
	gather.Squash = numbers({ 0, -0.6, 1, -1.2 })
	-- Fading in off the sphere and out into the mouth, never popping off where it ends.
	gather.Size = numbers({ 0, 0.5, 0.3, 1, 0.8, 0.8, 1, 0.15 })
	gather.Transparency = numbers({ 0, 1, 0.2, 0, 0.75, 0, 1, 1 })
	gather.Color = colors(color.Hue, color.Pale, WHITE)
	gather.LightEmission = 1
	gather.Brightness = 1.6
	return part
end

local function templateOf(name: string): TTemplate
	local found = templates[name]
	if found then return found end
	local grade = GRADES[name] or GRADES.WoodenChest
	local mouth = Instance.new("Attachment")
	mouth.Name = "ChestMouth"
	buildHeart(mouth, grade.Size)
	for i, color in grade.Accents do
		buildAccent(mouth, i, color, grade.Size)
	end
	buildRings(mouth, grade)
	local feet = Instance.new("Attachment")
	feet.Name = "ChestFeet"
	buildFeet(feet, grade)
	local layers: TLayers = {}
	for _, layer in ACCENT_LAYERS do
		local names = table.create(#grade.Accents)
		for i in grade.Accents do
			names[i] = `{layer}{i}`
		end
		layers[layer] = table.freeze(names)
	end
	local made = { Mouth = mouth, Feet = feet, Gather = buildGather(grade), Layers = table.freeze(layers) }
	templates[name] = made
	return made
end

-- ============================== Shards

-- Shards of its glow, built once, smallest first (thrownPieces' templates).
local function shardParts(): { BasePart }
	if #shardTemplates > 0 then return shardTemplates end
	for i, size in { Vector3.new(0.5, 0.5, 0.5), Vector3.new(0.8, 0.4, 0.55), Vector3.new(0.45, 0.9, 0.45) } do
		local shard = Instance.new("Part")
		shard.Name = `Shard{i}`
		shard.Size = size
		shard.Material = Enum.Material.Neon
		shard.Anchored = true
		shard.CanCollide = false
		shard.CanQuery = false
		shard.CanTouch = false
		shard.CastShadow = false
		shardTemplates[i] = shard
	end
	return shardTemplates
end

local function throwShards(state: TState, count: number)
	local camera = Workspace.CurrentCamera
	local from = state.Mouth.WorldPosition
	local distance = if camera then (camera.CFrame.Position - from).Magnitude else 0
	local parts = shardParts()
	local accents = state.Grade.Accents
	local grow = math.sqrt(state.Grade.Size)
	local floor = state.Feet.WorldPosition.Y
	for index = 1, thrownPieces.Allowed(shards, count, distance) do
		local turn = random:NextNumber(-math.pi, math.pi)
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local color = accents[(index - 1) % #accents + 1]
		thrownPieces.Throw(
			shards,
			parts[random:NextInteger(1, #parts)],
			if random:NextNumber() < 0.3 then color.Pale else color.Hue,
			from + out * random:NextNumber(0, 1),
			out * random:NextNumber(Tune.SHARD_OUT.Min, Tune.SHARD_OUT.Max) * grow
				+ UP * random:NextNumber(Tune.SHARD_LIFT.Min, Tune.SHARD_LIFT.Max) * grow,
			floor
		)
	end
end

-- ============================== Its moments

local function emit(state: TState, name: string, count: number)
	local emitter = state.Emitters[name]
	if not emitter or count <= 0 then return end
	fxBudget.Emit(emitter, math.max(math.round(count), 1))
end

-- Each accent's `layer` (ACCENT_LAYERS), `count` split over them.
local function emitAccents(state: TState, layer: string, count: number)
	local names = state.Layers[layer]
	local share = count / #names
	for _, name in names do
		emit(state, name, share)
	end
end

-- A stream of `name` at `rate` a second for `dt`, owed fractions carried in `owed`: thrown a few a frame, never by
-- an emitter's Rate (writing Rate wiped every particle still flying in the films: the rays all went at once).
-- Returns what is still owed.
local function stream(state: TState, name: string, rate: number, dt: number, owed: number): number
	local due = owed + rate * dt
	local count = math.floor(due)
	if count > 0 then emit(state, name, count) end
	return due - count
end

-- The grade of chest `name` (the Wooden Chest's for one not listed).
function chestFx.GradeOf(name: string): TGrade
	return GRADES[name] or GRADES.WoodenChest
end

-- The look of chest `name` on its `root` (placed at its foot each frame), its mouth `mouth` studs over it, standing on
-- the floor at `feet`: its mouth's emitters cloned onto the root, its floor's left on the floor (the chest hangs off
-- it), and its own roll. Let go with the root's model (Destroying).
function chestFx.New(name: string, root: BasePart, mouth: number, feet: Vector3): TState
	local grade = chestFx.GradeOf(name)
	local template = templateOf(name)
	local mouthAt = template.Mouth:Clone()
	mouthAt.Position = Vector3.new(0, mouth, 0)
	mouthAt.Parent = root
	local feetAt = template.Feet:Clone()
	feetAt.Position = feet
	feetAt.Parent = Workspace.Terrain

	local emitters: { [string]: ParticleEmitter } = {}
	local owned: { ParticleEmitter } = {}
	for _, holder in { mouthAt, feetAt } do
		for _, emitter in holder:GetChildren() do
			if not emitter:IsA("ParticleEmitter") then continue end
			emitters[emitter.Name] = emitter
			owned[#owned + 1] = emitter
			scaledEmitters.Add(particles, emitter)
			-- Copied in the frame its template was built, it is still the flat square.
			voxels.Dress(emitter)
		end
	end
	if template.Gather then
		local part = template.Gather:Clone()
		part.CFrame = root.CFrame * CFrame.new(0, mouth, 0)
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = root, part
		weld.C0 = CFrame.new(0, mouth, 0)
		weld.Parent = part
		part.Parent = root
		local found = part:FindFirstChildWhichIsA("ParticleEmitter")
		if found then
			emitters.Gather = found
			owned[#owned + 1] = found
			scaledEmitters.Add(particles, found)
			voxels.Dress(found)
		end
	end
	root.Destroying:Once(function()
		for _, emitter in owned do
			scaledEmitters.Remove(particles, emitter)
		end
		feetAt:Destroy()
	end)

	local rattle = Tune.RATTLE_VARY
	local phase = random:NextNumber()
	return {
		Grade = grade,
		Vary = {
			Hz = random:NextNumber(rattle.Min, rattle.Max),
			Phase = phase,
			Seed = phase * 97,
			Side = if random:NextNumber() < 0.5 then -1 else 1,
			Twist = (if random:NextNumber() < 0.5 then -1 else 1) * random:NextNumber(0.6, 1),
			Hop = random:NextNumber(0.85, 1.15),
			Burst = random:NextNumber(Tune.BURST_VARY.Min, Tune.BURST_VARY.Max),
			TeaseAt = if random:NextNumber() < grade.Tease
				then random:NextNumber(Tune.TEASE_AT.Min, Tune.TEASE_AT.Max)
				else nil,
			Flourish = random:NextInteger(1, 2),
		},
		Mouth = mouthAt,
		Feet = feetAt,
		Emitters = emitters,
		Layers = template.Layers,
		Calls = {},
		Clock = 0,
		LastKnock = -1,
		GatherOwed = 0,
		MotesOwed = 0,
		IsRising = false,
	}
end

local function playKnock(state: TState)
	local cue = state.Grade.KnockCue
	if cue == "" then return end
	local now = os.clock()
	if now - lastKnockAt < Tune.KNOCK_GAP then return end
	lastKnockAt = now
	SoundsCore.PlayWorldNamed(EVENTS, cue, state.Mouth.WorldPosition)
end

-- One frame of its rattle, `untilOpen` seconds before it opens: `build` 0 to 1, `knock` the count of knocks so far (-1
-- in the hush). Its rays are drawn in faster as it builds, on through the hush, until the last of them will land as
-- it opens; light leaks out of its seam on each new knock, harder as it builds.
function chestFx.Rattle(state: TState, build: number, knock: number, untilOpen: number, dt: number)
	if state.Emitters.Gather then
		local left = math.clamp((untilOpen - Tune.GATHER_SECONDS) / Tune.GATHER_TAPER, 0, 1)
		local rate = state.Grade.Gather * build * build * left
		state.GatherOwed = if rate > 0 then stream(state, "Gather", rate, dt, state.GatherOwed) else 0
	end
	if knock < 0 or knock == state.LastKnock then return end
	state.LastKnock = knock
	-- Heard as its lid lands (huntPieces' KICK_UP of a knock after the strike), never under the pop.
	local grade = state.Grade
	local landsIn = Tune.KICK_UP / ((grade.Hz + (grade.HzEnd - grade.Hz) * build) * state.Vary.Hz)
	if landsIn < untilOpen - Tune.KNOCK_SLACK then
		fxLater.Add(state.Calls, state.Clock + landsIn, function()
			playKnock(state)
		end)
	end
	if build < 0.2 then return end
	emitAccents(state, "Seam", grade.Seam * build)
	if grade.Float <= 0 then return end
	emit(state, "Lift", 1)
	if knock % 2 == 0 then emit(state, "Stir", 1) end
end

-- Its lid jumps open once on the way and slams shut: a flash and a spray out of the seam.
function chestFx.Tease(state: TState)
	local cue = state.Grade.TeaseCue
	if cue ~= "" then SoundsCore.PlayWorldNamed(EVENTS, cue, state.Mouth.WorldPosition) end
	emit(state, "Flick", 1)
	emitAccents(state, "Seam", state.Grade.Seam * 2)
	emitAccents(state, "Glints", 4)
end

-- It pops open at `clock` (its owner's): the gold heart and its accents' rays, rings and sparks, its flourish, then
-- the staged beats (shards, waves, confetti), and its pixels rising until it sinks.
function chestFx.Pop(state: TState, clock: number)
	local grade, vary = state.Grade, state.Vary
	local burst = grade.Burst * vary.Burst
	state.IsRising = true

	emit(state, "Core", 1)
	emit(state, "Afterglow", 1)
	emit(state, "Bars", POP.Bars * burst)
	emitAccents(state, "Rays", POP.Rays * burst)
	emitAccents(state, "Pops", POP.Pops * burst)
	emitAccents(state, "Glints", POP.Glints * burst)
	-- The rarer chest's flourish: one of two, rolled as it was made (the Legendary throws both): a fountain of its
	-- colours straight up, or its rings one after another.
	local isFountain = grade.Rings >= 3 or (grade.Rings >= 2 and vary.Flourish == 1)
	local rings = if grade.Rings >= 3 or vary.Flourish == 2 then grade.Rings else 1
	if isFountain then emitAccents(state, "Fountain", 14 * burst) end
	emit(state, "Ring1", 1)
	for ring = 2, rings do
		fxLater.Add(state.Calls, clock + Tune.RING_DELAY * (ring - 1), function()
			emit(state, `Ring{ring}`, 1)
		end)
	end
	if grade.Waves > 0 then
		emit(state, "Wave", 1)
		emit(state, "Wash", 1)
		emit(state, "Dust", 5 * grade.Size)
		for wave = 2, grade.Waves do
			fxLater.Add(state.Calls, clock + Tune.WAVE_DELAY * (wave - 1), function()
				emit(state, "Wave", 1)
			end)
		end
	end
	if grade.Shards > 0 then
		fxLater.Add(state.Calls, clock + Tune.SHARDS_DELAY, function()
			throwShards(state, grade.Shards * vary.Burst)
		end)
	end
	if grade.Confetti > 0 then
		local each = grade.Confetti * vary.Burst / 3
		fxLater.Add(state.Calls, clock + Tune.CONFETTI_DELAY, function()
			for index = 1, 3 do
				emit(state, `Confetti{index}`, each * 0.65)
			end
		end)
		fxLater.Add(state.Calls, clock + Tune.CONFETTI_AGAIN, function()
			for index = 1, 3 do
				emit(state, `Confetti{index}`, each * 0.35)
			end
		end)
	end
end

-- Its pixels stop rising as it starts to sink.
function chestFx.Sink(state: TState)
	state.IsRising = false
end

-- One frame of it at `clock`, `dt` on: its pop's beats now due, and while it stands open its motes, taken in turn over
-- its accents.
function chestFx.Step(state: TState, clock: number, dt: number)
	state.Clock = clock
	if #state.Calls > 0 then fxLater.Step(state.Calls, clock) end
	if not state.IsRising then return end
	local names = state.Layers.Motes
	local due = state.MotesOwed + state.Grade.Motes * dt
	local count = math.floor(due)
	state.MotesOwed = due - count
	for index = 1, count do
		emit(state, names[(index - 1) % #names + 1], 1)
	end
end

-- Once a frame, at `scale` (the match's clock): its particles and its shards.
function chestFx.StepFrame(scale: number)
	scaledEmitters.Set(particles, scale)
	thrownPieces.Step(shards, scale)
end

return chestFx
