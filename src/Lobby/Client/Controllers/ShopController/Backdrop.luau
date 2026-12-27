--!nonstrict
-- What a shop card's face is painted with on the Art looks (Parts.Looks.Art), in the game's brick style: a gradient of
-- the card's own colour, and over it the look's pieces, every one drawn once (Assets/ui/shop/backdrops/make.py,
-- brew.py, passes.py) and moved here: textures, a sunburst, a sight, a spun wheel, a stirred whirlpool, smoke, pieces
-- rising or falling, glints. Themes, the look the game draws, gives each offer pieces fitting what it sells; the
-- bench's other looks lay one set on every card. Over all of it, a soft shade on the words' side and a band of light
-- crossing every few seconds. Its clock runs on Heartbeat only while the card is in the window, as Showcase's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local create = vide.create
local source = vide.source
local derive = vide.derive
local effect = vide.effect
local cleanup = vide.cleanup

local Backdrop = {}

-- The pictures, by name (Assets/ui/shop/backdrops/make.py, brew.py, passes.py). The ones Themes draws are uploaded by
-- upload.py beside them, which writes their ids here; the bench's other looks' are not (the story points every one at
-- its local file).
Backdrop.IMAGES = {
	Glow = "rbxassetid://99450679306141",
	Rays = "rbxassetid://109443653906084",
	Sight = "rbxassetid://82828682455534",
	Bolted = "rbxassetid://90469160474064",
	Bricks = "",
	Tread = "",
	Dots = "rbxassetid://76934709619036",
	Glint = "rbxassetid://124628620088862",
	BrewSmoke = "rbxassetid://77966157878740",
	BrewSwirl = "rbxassetid://129294756254768",
	-- The passes' (passes.py).
	Quilt = "rbxassetid://136227171321080",
	QuiltShine = "rbxassetid://80246642789223",
	Chevrons = "rbxassetid://71411339304590",
	Clovers = "rbxassetid://73388671779909",
	Wedges = "rbxassetid://98394622497919",
	Shafts = "rbxassetid://71281523867213",
	-- The live shows' stud floor (Stage/Show; Assets/ui/shop/backdrops/show.py's show_floor.png).
	ShowFloor = "rbxassetid://78474286143192",
	-- The Shark Launcher's (sea.py), on the bench until one look is picked: not uploaded.
	SeaCaustics = "",
	SeaShafts = "",
	SeaWaves = "",
	SeaSilhouette = "",
	SeaTeeth = "",
}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new()
local INK = Color3.fromRGB(12, 8, 26)
local GOLD = Color3.fromRGB(255, 200, 70)
local GOLD_PALE = Color3.fromRGB(255, 232, 160)

-- A set of pieces: Gradient ("Deep" or "Duo"), Tile and Tiles (one or a list of TTile), Rays, Sight (turning round
-- the thing on show), Scan, Confetti, Glints (how many), pieces that Rise or Fall ({ Kind "Square" or "Picture",
-- Picture or Pictures taken in turn, Count, Speed, Size, Sway, Color or Colors taken in turn }), Smoke, Spiral (an IMAGES name stirred behind the thing on show), Turns
-- (a list of TTurn), Flash (a glow bursting as a spin lands), Silhouette (a shark passing far behind: TPasser), Waves (a
-- list of TWave: the sea's blocky surface, the last one over the thing on show).
type TSet = { [string]: any }
-- A tiled picture over the whole face: Size a side or a Vector2 (Tall: as tall as the face, sliding sideways only),
-- Strength its alpha, Drift (px a second), Tint (a share of white over the accent, or a colour; none leaves an
-- overlay's white and black as they are), Wave ({ Every, Seconds, Rotation, Width }: shown only where a band of light
-- passing over it every Every seconds is).
type TTile = { [string]: any }
-- A picture turned round the thing on show: Size (times the face's height; Fill: the face's longest side 2.2 times),
-- Alpha, Tint, Over (deg), Mode ("Stir": at Turn times the stirring's pace, in strokes; "Spin": spun up and coasting
-- to a stop every SPIN_EVERY, Turn times its way).
type TTurn = { [string]: any }

-- A shark's silhouette crossing the deep behind everything every Every seconds over Seconds: Alpha, Height (a share of
-- the face's), Y (its middle, a share), Tint (a colour: the deep's dark).
type TPasser = { [string]: any }
-- A strip of blocky waves across the face (SeaWaves, its sea filled in under it): Top (its crest row's top, a share of
-- the face), Speed (px a second, sliding), Bob (px up and down), Period (s), Tint (a share of white over the accent, or
-- a colour), IsFront (drawn over the thing on show, so what dives in goes under it), From (where across it starts, a
-- share of the face, fading in from there: a front wave kept off the words), Sway (px either way it rocks instead of
-- sliding).
type TWave = { [string]: any }

local MOTES = table.freeze({ Kind = "Square", Count = 10, Speed = 26, Size = 7, Sway = 6 })
local DOTS = table.freeze({ Image = "Dots", Size = 256, Strength = 0.55, Drift = Vector2.new(-6, -10) })

-- The looks laid on every card alike.
local LOOKS: { [string]: TSet } = table.freeze({
	Bolted = { Tile = { Image = "Bolted", Size = 40, Strength = 0.9 }, Sight = "Spin", Rise = MOTES },
	Rays = { Gradient = "Duo", Rays = true, Rise = MOTES },
	BoltedRays = { Gradient = "Duo", Tile = { Image = "Bolted", Size = 40, Strength = 0.7 }, Rays = true, Rise = MOTES },
	Tread = { Tile = { Image = "Tread", Size = 48, Strength = 0.8 }, Rise = MOTES },
	Bricks = { Tile = { Image = "Bricks", Size = 64, Strength = 0.75 }, Rise = MOTES },
	-- A field of dots of every size thrown almost at random, glints popping over it.
	Sparkle = { Tile = DOTS, Glints = 5 },
})

local BREWING = table.freeze({ Gradient = "Duo", Spiral = "BrewSwirl", Smoke = true })

-- The COLORS pass's swatches that read on its dark face, rising as paint chips.
local SWATCH_CHIPS = {}
for _, name in { "Red", "Orange", "Yellow", "Lime", "Mint", "Cyan", "Sky", "Lavender", "Magenta", "Pink" } do
	for _, swatch in ColorsCore.SWATCHES do
		if swatch.Name == name then table.insert(SWATCH_CHIPS, swatch.Color) end
	end
end
table.freeze(SWATCH_CHIPS)

-- Every shard type's own picture.
local SHARDS = {}
for index, shard in DataCore.Shards.All do
	SHARDS[index] = shard.Icon
end
table.freeze(SHARDS)

-- Themes: pieces of its own for each offer, its family's where it has none (the Sparkle the user liked, 2026-12-05).
local THEMES: { [string]: TSet } = table.freeze({
	-- A present being opened: the sunburst, confetti bursting out of the crate, glints round it.
	StarterPack = { Gradient = "Duo", Rays = true, Confetti = true, Glints = 3 },
	-- The armoury: the bolted wall and its sight, a scanner's line passing down.
	ArsenalBundle = {
		Tile = { Image = "Bolted", Size = 40, Strength = 0.9 },
		Sight = true,
		Scan = true,
	},
	-- Gems: the dot field glinting; the biggest pack with the sunburst behind it.
	Gems = { Tile = DOTS, Glints = 4 },
	-- Box Snacks: the gems' dot field glinting, clean bones tumbling down through it, more of them the bigger the pack,
	-- the biggest with the sunburst behind.
	Snacks3 = {
		Tile = DOTS,
		Fall = {
			Kind = "Picture",
			Picture = EIcons.CleanBone,
			Count = 7,
			Speed = 58,
			Size = 58,
			Sway = 12,
			Tumbles = true,
		},
		Glints = 3,
	},
	Snacks8 = {
		Tile = DOTS,
		Fall = {
			Kind = "Picture",
			Picture = EIcons.CleanBone,
			Count = 10,
			Speed = 64,
			Size = 60,
			Sway = 12,
			Tumbles = true,
		},
		Glints = 4,
	},
	Snacks17 = {
		Tile = DOTS,
		Fall = {
			Kind = "Picture",
			Picture = EIcons.CleanBone,
			Count = 13,
			Speed = 70,
			Size = 62,
			Sway = 12,
			Tumbles = true,
		},
		Glints = 4,
	},
	Snacks38 = {
		Gradient = "Duo",
		Rays = true,
		Tile = DOTS,
		Fall = {
			Kind = "Picture",
			Picture = EIcons.CleanBone,
			Count = 16,
			Speed = 78,
			Size = 64,
			Sway = 12,
			Tumbles = true,
		},
		Glints = 5,
	},
	GemsMega = { Gradient = "Duo", Rays = true, Tile = DOTS, Glints = 5 },
	-- Double Gems: the gems' dot field with gems falling through it.
	DoubleGems = {
		Tile = DOTS,
		Fall = { Kind = "Picture", Picture = EIcons.Gem, Count = 8, Speed = 60, Size = 28, Sway = 14 },
	},
	-- Double Shards: the dot field with a shard of every type falling through it.
	DoubleShards = {
		Tile = DOTS,
		Fall = {
			Kind = "Picture",
			Pictures = SHARDS,
			Count = 10,
			Speed = 60,
			Size = 32,
			Sway = 14,
		},
	},
	-- The passes' own, from what each is about (the user's picks, 2026-12-05). VIP: a padded wall buttoned with studs,
	-- a gold shine passing over its puffs.
	Vip = {
		Gradient = "Deep",
		Tiles = {
			{ Image = "Quilt", Size = 72, Strength = 0.95 },
			{
				Image = "QuiltShine",
				Size = 72,
				Strength = 1,
				Tint = GOLD_PALE,
				Wave = { Every = 3.2, Seconds = 1.5, Rotation = 20, Width = 0.22 },
			},
		},
		Glints = 3,
	},
	-- Double XP: rank chevrons climbing, a wave of light running up through them twice as often as anything else.
	DoubleXp = {
		Gradient = "Deep",
		Tiles = {
			{ Image = "Chevrons", Size = 48, Strength = 0.32, Drift = Vector2.new(0, -34), Tint = 0.6 },
			{
				Image = "Chevrons",
				Size = 48,
				Strength = 1,
				Drift = Vector2.new(0, -34),
				Tint = 0.85,
				Wave = { Every = 1.6, Seconds = 0.9, Rotation = -90, Width = 0.28 },
			},
		},
		Glints = 2,
	},
	-- Double Luck: a field of four-leaf clovers drifting, a gold shimmer running through them now and then.
	Luck = {
		Gradient = "Deep",
		Tiles = {
			{ Image = "Clovers", Size = 256, Strength = 0.42, Drift = Vector2.new(10, -14), Tint = 0.55 },
			{
				Image = "Clovers",
				Size = 256,
				Strength = 1,
				Drift = Vector2.new(10, -14),
				Tint = GOLD_PALE,
				Wave = { Every = 3, Seconds = 1.4, Rotation = 35, Width = 0.22 },
			},
		},
		Glints = 4,
	},
	-- Premium Rewards: light falling from above in slanted shafts, two layers sliding past each other, gold motes
	-- rising.
	LevelPass = {
		Gradient = "Deep",
		Tiles = {
			{ Image = "Shafts", Size = 560, Tall = true, Strength = 0.5, Drift = Vector2.new(14, 0), Tint = GOLD_PALE },
			{ Image = "Shafts", Size = 400, Tall = true, Strength = 0.35, Drift = Vector2.new(-22, 0), Tint = 0.8 },
		},
		Rise = { Kind = "Square", Count = 10, Speed = 30, Size = 6, Sway = 8, Color = GOLD_PALE },
		Glints = 3,
	},
	-- Extra Daily Spin: the wheel's face as a blur behind the picture, spun up and coasting to a stop with a settle, a
	-- burst of light as it lands (the user's pick, 2026-12-05: the bulbs chasing round the card drew the eye to nothing
	-- worth it).
	ExtraSpin = {
		Gradient = "Duo",
		Turns = { { Image = "Wedges", Size = 2.1, Alpha = 0.34, Tint = 0.55, Mode = "Spin", Turn = 1 } },
		Flash = true,
		Glints = 3,
	},
	-- The lab's: brewing smoke over the cauldron being stirred, a whirlpool turning in strokes behind the picture (the
	-- user's pick, 2026-12-05, over bubbles, puffs, steam, a potion's surface and foam).
	PotionSlot = BREWING,
	ExtraBrew = BREWING,
	-- Colors: paint chips of every swatch rising through the dot field, glints popping over it.
	Colors = {
		Gradient = "Deep",
		Tile = DOTS,
		Rise = { Kind = "Square", Count = 14, Speed = 30, Size = 14, Sway = 8, Colors = SWATCH_CHIPS },
		Glints = 3,
	},
	-- The slots: the dot field with what goes in one falling through it.
	OutfitSlot = {
		Tile = DOTS,
		Fall = { Kind = "Picture", Picture = EIcons.Hanger, Count = 7, Speed = 50, Size = 32, Sway = 14 },
	},
	EmoteSlot = {
		Tile = DOTS,
		Fall = { Kind = "Picture", Picture = EIcons.Emotes, Count = 7, Speed = 50, Size = 32, Sway = 14 },
	},
	-- The Shark Launcher's card, one look a bench variant (Parts.Looks.Shark; Cards.Shark draws the teeth and every
	-- beat of the stage). The deep: caustic light rippling over the sea floor and shafts falling from the surface, a
	-- shark's shadow passing far behind, motes drifting up.
	SharkDeep = {
		Gradient = "Deep",
		Tiles = {
			{ Image = "SeaShafts", Size = 620, Tall = true, Strength = 0.4, Drift = Vector2.new(10, 0), Tint = 0.75 },
			{ Image = "SeaCaustics", Size = 300, Strength = 0.3, Drift = Vector2.new(14, -6), Tint = 0.7 },
			{ Image = "SeaCaustics", Size = 190, Strength = 0.18, Drift = Vector2.new(-9, 5), Tint = 0.8 },
		},
		Silhouette = {
			Every = 9.5,
			Seconds = 7,
			Alpha = 0.3,
			Height = 0.42,
			Y = 0.58,
			Tint = Color3.fromRGB(4, 20, 34),
		},
		Rise = { Kind = "Square", Count = 14, Speed = 22, Size = 6, Sway = 10 },
		Glints = 2,
	},
	-- The surface: open sky over a sea of blocky waves rolling past at their own paces, the nearest over the
	-- launcher's flight, so the shark dives into the water; sun glints on it.
	SharkSurface = {
		Gradient = "Deep",
		Tiles = {
			{ Image = "SeaShafts", Size = 700, Tall = true, Strength = 0.22, Drift = Vector2.new(-6, 0), Tint = 0.9 },
		},
		Waves = {
			{ Top = 0.5, Speed = 14, Bob = 3, Period = 3.4, Tint = 0.35 },
			{ Top = 0.66, Speed = -24, Bob = 4, Period = 2.9, Tint = 0.15 },
			{
				Top = 0.74,
				Speed = 40,
				Bob = 5,
				Period = 2.3,
				Tint = Color3.fromRGB(16, 150, 190),
				IsFront = true,
				From = 0.36,
				Sway = 26,
			},
		},
		Glints = 4,
	},
	-- The jaws: the card is the inside of the shark's mouth, a dark throat glowing deep red (its rows of teeth snap on
	-- every shot, Cards.Shark), embers of its glow rising.
	SharkJaws = {
		Gradient = "Duo",
		Tiles = {
			{ Image = "SeaCaustics", Size = 260, Strength = 0.1, Drift = Vector2.new(6, -12), Tint = 0.6 },
		},
		Rise = { Kind = "Square", Count = 12, Speed = 30, Size = 7, Sway = 8, Color = Color3.fromRGB(255, 150, 140) },
		Glints = 2,
	},
	-- A gun Roblox Plus members get free (the Plus card): the sunburst behind it, glints popping and motes rising
	-- through it, the prize it is.
	PlusGun = { Gradient = "Duo", Rays = true, Rise = MOTES, Glints = 4 },
	-- The receipts that sell nothing, painted on their cards only. A friend's join paid: the present opened, as the
	-- Starter Pack's.
	Invite = { Gradient = "Duo", Rays = true, Confetti = true, Glints = 3 },
	-- A donation's thanks: the sunburst, confetti thrown and glints all over, a present given.
	Donation = { Gradient = "Duo", Rays = true, Confetti = true, Glints = 6 },
	-- A champion's crown: the sunburst, gold dust rising and glints all over.
	Crown = {
		Gradient = "Duo",
		Rays = true,
		Rise = { Kind = "Square", Count = 12, Speed = 34, Size = 7, Sway = 8, Color = GOLD_PALE },
		Glints = 5,
	},
})

local Timing = table.freeze({
	-- A band of light crosses the card every SWEEP_EVERY seconds, taking SWEEP.
	SWEEP_EVERY = 5.5,
	SWEEP = 1.1,
	-- A glow's breath (s a cycle) and how far it swells.
	BREATH = 3.2,
	BREATH_SWELL = 0.08,
	-- The sunburst: the Showcase's Rays made the card's size, two fans turning against each other (deg a second), the
	-- back one half a ray over so they shimmer where they cross, both spinning in as the card comes in.
	RAYS_TURN = 5,
	RAYS_BACK_TURN = -3,
	RAYS_PITCH = 360 / 16,
	RAYS_SPIN_IN = 70,
	-- The sight's slow turn round the thing on show.
	SIGHT_TURN = -2,
	-- The scanner's line every SCAN_EVERY s taking SCAN.
	SCAN_EVERY = 3.4,
	SCAN = 1.3,
	-- Confetti: a burst every CONFETTI_EVERY s, each piece living CONFETTI_LIFE s under CONFETTI_GRAVITY px/s².
	CONFETTI_EVERY = 3.2,
	CONFETTI_LIFE = 1.7,
	CONFETTI_GRAVITY = 760,
	CONFETTI_COUNT = 26,
	-- A glint: every GLINT_EVERY s each one pops somewhere new for GLINT s.
	GLINT_EVERY = 2.6,
	GLINT = 0.7,
	-- Smoke's banks rise (px a second).
	SMOKE_RISE = 30,
	-- The stirring: its turn (deg a second) and each stroke's push (deg over STIR_STROKE s).
	STIR_TURN = 26,
	STIR_PUSH = 22,
	STIR_STROKE = 2.4,
	-- A spin: spun up over SPIN_UP s, coasting SPIN_COAST s to a stop SPIN_DEG on, every SPIN_EVERY s; the burst as it
	-- lands takes SPIN_FLASH s.
	SPIN_EVERY = 4.6,
	SPIN_UP = 0.5,
	SPIN_COAST = 3,
	SPIN_DEG = 360,
	SPIN_FLASH = 0.6,
	-- The deep's passing shark's swim: its tail's beat (deg either way, beats a second) and its rise and fall (px).
	PASSER_WAG = 3,
	PASSER_RATE = 0.9,
	PASSER_BOB = 10,
	-- A cheer (a receipt landing): the glow swells this share and the sunburst this share, brighter, over CHEER s.
	CHEER = 0.7,
	CHEER_GLOW = 0.6,
	CHEER_RAYS = 0.14,
})

-- A number in [0, 1) from two, the same every time: where a glint or a confetti piece goes on each round.
local function hash(a: number, b: number): number
	local x = math.sin(a * 12.9898 + b * 78.233) * 43758.5453
	return x - math.floor(x)
end

-- The face's colour under the pieces: Deep (the accent full at the top, dark at the foot) or Duo (dark on the words'
-- side, the accent full on the other): the user's picks, 2026-12-05.
local function gradientOf(kind: string?, accent: Color3): ColorSequence
	if kind == "Duo" then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, accent:Lerp(INK, 0.82)),
			ColorSequenceKeypoint.new(0.45, accent:Lerp(BLACK, 0.45)),
			ColorSequenceKeypoint.new(1, accent:Lerp(WHITE, 0.05)),
		})
	end

	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, accent:Lerp(WHITE, 0.06)),
		ColorSequenceKeypoint.new(0.55, accent:Lerp(BLACK, 0.45)),
		ColorSequenceKeypoint.new(1, accent:Lerp(BLACK, 0.78)),
	})
end

-- What a card's backdrop is handed: its look (the story's Art list), its offer's name and section (which theme it
-- takes), its accent, its card's size and edge, its way in and whether it moves.
export type TSpec = {
	Look: string,
	Offer: string,
	Section: string,
	Accent: () -> Color3,
	Size: Vector2,
	Edge: number,
	Shown: () -> number,
	IsActive: () -> boolean,
	-- Where the thing on show stands (px on the card): the glow's, the sight's and the sunburst's middle.
	Center: Vector2,
	-- The words are on the right (a pack's or a pass's picture on the left): the shade comes from that side.
	IsShadeRight: boolean?,
	-- The thing on show is in the middle with its words under it (a receipt's card): the shade comes up from the foot
	-- and glints pop anywhere.
	IsCentered: boolean?,
	-- When it last cheered (UiClock time): the glow bursts and the sunburst kicks round.
	CheeredAt: (() -> number)?,
}

-- What every piece is built against: the card's face size, the thing on show's place on it, the clock, its way in.
type TContext = {
	Spec: TSpec,
	Size: Vector2,
	Center: Vector2,
	Now: () -> number,
	Shown: () -> number,
	-- 0 to 1 and back over a cheer, 0 at rest.
	Cheer: () -> number,
}

local function setOf(spec: TSpec): TSet
	if spec.Look ~= "Themes" then return LOOKS[spec.Look] or LOOKS.Bolted end

	return THEMES[spec.Offer] or THEMES[spec.Section] or THEMES.Gems
end

-- ============================== GROUND ==============================

-- The gradient's turn: Deep runs top to foot; Duo away from the words' side, or upright, dark at the foot, on a card
-- with the thing on show in its middle (a receipt's).
local function rotationOf(kind: string?, spec: TSpec): number
	if kind ~= "Duo" then return 90 end
	if spec.IsCentered then return 270 end

	return if spec.IsShadeRight then 180 else 0
end

local function fill(ctx: TContext, set: TSet): Frame
	local spec = ctx.Spec
	return create("Frame")({
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = function()
			return 1 - ctx.Shown()
		end,
		BorderSizePixel = 0,
		create("UIGradient")({
			Color = function()
				return gradientOf(set.Gradient, spec.Accent())
			end,
			Rotation = rotationOf(set.Gradient, spec),
		}),
	})
end

-- A tile's colour: a share of white over the accent, a colour of its own, or none (an overlay's white and black).
local function tintOf(ctx: TContext, tint: any): Color3
	if typeof(tint) == "Color3" then return tint end
	if type(tint) == "number" then return ctx.Spec.Accent():Lerp(WHITE, tint) end

	return WHITE
end

-- Where a band of light passing over a tile is (its UIGradient's Offset), or off the tile between passes.
local function waveAt(ctx: TContext, wave): Vector2
	local t = (ctx.Now() % wave.Every) / wave.Seconds
	if t >= 1 then return Vector2.new(3, 3) end
	local reach = (0.5 + wave.Width) * 1.25
	local along = -reach + 2 * reach * Motion.Out(t)
	local angle = math.rad(wave.Rotation)
	return Vector2.new(math.cos(angle), math.sin(angle)) * along
end

-- A picture tiled over the whole face (drifting where it says), a little stronger at the foot; or, with a Wave, shown
-- only where a band of light passing over it is, so the light runs through the picture's own lines.
local function tile(ctx: TContext, tex: TTile): ImageLabel
	local side = if typeof(tex.Size) == "Vector2" then tex.Size else Vector2.new(tex.Size, tex.Size)
	if tex.Tall then side = Vector2.new(side.X, ctx.Size.Y) end
	local drift = tex.Drift
	local wave = tex.Wave
	local gradient
	if wave then
		local w = wave.Width
		gradient = create("UIGradient")({
			Rotation = wave.Rotation,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5 - w, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.5 + w, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Offset = function()
				return waveAt(ctx, wave)
			end,
		})
	elseif not tex.Tall then
		gradient = create("UIGradient")({
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.45),
				NumberSequenceKeypoint.new(1, 0),
			}),
		})
	end

	return create("ImageLabel")({
		Name = "Texture",
		-- Rides the Position's Scale: an Offset is a whole pixel, and a drift moves a fraction of one a frame, which in
		-- an Offset waits and then jumps (UI.md, "Engine facts found here").
		Position = function()
			if not drift then return UDim2.new() end
			local at = drift * ctx.Now()
			local x = at.X % side.X - side.X
			local y = if tex.Tall then 0 else at.Y % side.Y - side.Y
			return UDim2.fromScale(x / ctx.Size.X, y / ctx.Size.Y)
		end,
		Size = if drift then UDim2.new(1, side.X, 1, if tex.Tall then 0 else side.Y) else UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = Backdrop.IMAGES[tex.Image],
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(side.X, side.Y),
		ImageColor3 = function()
			return tintOf(ctx, tex.Tint)
		end,
		ImageTransparency = function()
			return 1 - tex.Strength * ctx.Shown()
		end,
		ZIndex = 3,
		gradient,
	})
end

-- The sunburst's two fans behind the thing on show, each the card's longest side twice over so its rays run off every
-- edge, as strong as the first round's Starter Pack picture the user liked (2026-12-05).
local function rays(ctx: TContext): { Instance }
	local diameter = math.max(ctx.Size.X, ctx.Size.Y) * 2.2
	local fans = {
		{ Turn = Timing.RAYS_BACK_TURN, Over = Timing.RAYS_PITCH / 2, Alpha = 0.16, Spin = -1 },
		{ Turn = Timing.RAYS_TURN, Over = 0, Alpha = 0.34, Spin = 1 },
	}
	local built = {}
	for index, fan in fans do
		built[index] = create("ImageLabel")({
			Name = `Rays{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(ctx.Center.X, ctx.Center.Y),
			BackgroundTransparency = 1,
			Image = Backdrop.IMAGES.Rays,
			ImageColor3 = function()
				return ctx.Spec.Accent():Lerp(WHITE, 0.55)
			end,
			Size = function()
				local d = math.round(diameter * (1 + Timing.CHEER_RAYS * ctx.Cheer()))
				return UDim2.fromOffset(d, d)
			end,
			ImageTransparency = function()
				return 1 - math.min(fan.Alpha * (1 + ctx.Cheer()), 1) * ctx.Shown()
			end,
			Rotation = function()
				local spinIn = Timing.RAYS_SPIN_IN * (1 - Motion.Decelerate(ctx.Shown()))
				return fan.Over + fan.Turn * ctx.Now() + fan.Spin * spinIn
			end,
			ZIndex = 2,
		})
	end

	return built
end

-- The glow round the thing on show, breathing.
local function glow(ctx: TContext): ImageLabel
	local diameter = 1.2 * ctx.Size.Y
	return create("ImageLabel")({
		Name = "Glow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(ctx.Center.X, ctx.Center.Y),
		Size = function()
			local swell = 1
				+ Timing.BREATH_SWELL * math.sin(2 * math.pi * ctx.Now() / Timing.BREATH)
				+ Timing.CHEER_GLOW * ctx.Cheer()
			local d = math.round(diameter * swell)
			return UDim2.fromOffset(d, d)
		end,
		BackgroundTransparency = 1,
		Image = Backdrop.IMAGES.Glow,
		ImageColor3 = function()
			return ctx.Spec.Accent():Lerp(WHITE, 0.2 + 0.5 * ctx.Cheer())
		end,
		ImageTransparency = function()
			return 1 - math.min(0.55 + 0.45 * ctx.Cheer(), 1) * ctx.Shown()
		end,
		ZIndex = 4,
	})
end

-- ============================== LIGHT ==============================

-- A scanner's line passing down the card, a glow trailing it.
local function scan(ctx: TContext): Frame
	return create("Frame")({
		Name = "Scan",
		AnchorPoint = Vector2.new(0, 1),
		Position = function()
			local t = math.clamp((ctx.Now() % Timing.SCAN_EVERY) / Timing.SCAN, 0, 1)
			return UDim2.fromOffset(0, math.round(-20 + (ctx.Size.Y + 100) * t))
		end,
		Size = UDim2.new(1, 0, 0, 80),
		BackgroundColor3 = function()
			return ctx.Spec.Accent():Lerp(WHITE, 0.6)
		end,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Visible = function()
			return ctx.Now() % Timing.SCAN_EVERY < Timing.SCAN
		end,
		ZIndex = 4,
		create("UIGradient")({
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.9, 0.82),
				NumberSequenceKeypoint.new(0.97, 0.3),
				NumberSequenceKeypoint.new(1, 0.3),
			}),
		}),
	})
end

-- The sight's rings turning slowly round the thing on show.
local function sight(ctx: TContext): ImageLabel
	local big = ctx.Size.Y * 1.7
	return create("ImageLabel")({
		Name = "Sight",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(ctx.Center.X, ctx.Center.Y),
		Size = UDim2.fromOffset(big, big),
		BackgroundTransparency = 1,
		Image = Backdrop.IMAGES.Sight,
		ImageColor3 = function()
			return ctx.Spec.Accent():Lerp(WHITE, 0.5)
		end,
		ImageTransparency = function()
			return 1 - 0.5 * ctx.Shown()
		end,
		Rotation = function()
			return Timing.SIGHT_TURN * ctx.Now()
		end,
		ZIndex = 4,
	})
end

-- ============================== BREW ==============================

-- Soft smoke rising off the brew: two banks sliding up at their own speeds and swaying, thickest at the foot.
local function smoke(ctx: TContext): { Instance }
	local banks = {
		{ Side = 360, Rise = Timing.SMOKE_RISE, Alpha = 0.8, Sway = 18 },
		{ Side = 250, Rise = Timing.SMOKE_RISE * 1.6, Alpha = 0.55, Sway = -12 },
	}
	local built = {}
	for index, bank in banks do
		local side = bank.Side
		built[index] = create("ImageLabel")({
			Name = `Smoke{index}`,
			-- On the Position's Scale, as a tile's drift is: whole pixels step.
			Position = function()
				local now = ctx.Now()
				local x = bank.Sway * math.sin(now * 0.7 + index) - side
				local y = -((bank.Rise * now) % side)
				return UDim2.fromScale(x / ctx.Size.X, y / ctx.Size.Y)
			end,
			Size = UDim2.new(1, side * 2, 1, side),
			BackgroundTransparency = 1,
			Image = Backdrop.IMAGES.BrewSmoke,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(side, side),
			ImageColor3 = function()
				return ctx.Spec.Accent():Lerp(WHITE, 0.6)
			end,
			ImageTransparency = function()
				return 1 - bank.Alpha * ctx.Shown()
			end,
			ZIndex = 3,
			create("UIGradient")({
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.75),
					NumberSequenceKeypoint.new(0.6, 0.25),
					NumberSequenceKeypoint.new(1, 0),
				}),
			}),
		})
	end

	return built
end

-- How far a spin has gone (deg) and how long since it last landed (s; below 0 while it turns): spun up over SPIN_UP,
-- coasting to a stop over SPIN_COAST at the speed it was spun up to, settling back a hair as it lands.
local function spun(now: number): (number, number)
	local n = math.floor(now / Timing.SPIN_EVERY)
	local into = now - n * Timing.SPIN_EVERY
	-- The coast starts as fast as the spin-up ends: Decelerate's first slope is 3, a square's last is 2.
	local up = Timing.SPIN_DEG / (1 + 2 / 3 * Timing.SPIN_COAST / Timing.SPIN_UP)
	local since = into - Timing.SPIN_UP - Timing.SPIN_COAST
	local angle
	if into < Timing.SPIN_UP then
		angle = up * (into / Timing.SPIN_UP) ^ 2
	elseif since < 0 then
		angle = up + (Timing.SPIN_DEG - up) * Motion.Decelerate((into - Timing.SPIN_UP) / Timing.SPIN_COAST)
	else
		angle = Timing.SPIN_DEG - 4 * Motion.Swing(since / 0.7)
	end

	return n * Timing.SPIN_DEG + angle, since
end

-- A picture turned behind the thing on show, stirred in strokes as the brew is, or spun.
local function turn(ctx: TContext, piece: TTurn): ImageLabel
	local diameter = if piece.Fill then math.max(ctx.Size.X, ctx.Size.Y) * 2.2 else ctx.Size.Y * piece.Size
	return create("ImageLabel")({
		Name = `Turn{piece.Image}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(ctx.Center.X, ctx.Center.Y),
		Size = UDim2.fromOffset(diameter, diameter),
		BackgroundTransparency = 1,
		Image = Backdrop.IMAGES[piece.Image],
		ImageColor3 = function()
			return tintOf(ctx, piece.Tint)
		end,
		ImageTransparency = function()
			return 1 - piece.Alpha * ctx.Shown()
		end,
		Rotation = function()
			local now = ctx.Now()
			local spinIn = Timing.RAYS_SPIN_IN * (1 - Motion.Decelerate(ctx.Shown()))
			local angle
			if piece.Mode == "Spin" then
				angle = (spun(now)) * piece.Turn
			else
				local stroke = now / Timing.STIR_STROKE
				local push = Timing.STIR_PUSH * (math.floor(stroke) + Motion.Decelerate(stroke % 1))
				angle = (Timing.STIR_TURN * now + push) * piece.Turn
			end
			return (piece.Over or 0) + angle + spinIn
		end,
		ZIndex = 2,
	})
end

-- The cauldron being stirred: a whirlpool behind the thing on show, two layers turning the same way at their own
-- speeds, pushed on in strokes, spinning in as the card comes in.
local function spiral(ctx: TContext, image: string): { Instance }
	return {
		turn(ctx, { Image = image, Fill = true, Alpha = 0.2, Tint = 0.55, Mode = "Stir", Turn = 0.6, Over = 15 }),
		turn(ctx, { Image = image, Fill = true, Alpha = 0.42, Tint = 0.55, Mode = "Stir", Turn = 1 }),
	}
end

-- A burst of light round the thing on show as a spin lands: the soft glow swelling and gone.
local function flash(ctx: TContext): ImageLabel
	local diameter = ctx.Size.Y * 1.6
	return create("ImageLabel")({
		Name = "Flash",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(ctx.Center.X, ctx.Center.Y),
		Size = function()
			local _, since = spun(ctx.Now())
			local d = math.round(diameter * (0.5 + 1.4 * Motion.Out(math.clamp(since / Timing.SPIN_FLASH, 0, 1))))
			return UDim2.fromOffset(d, d)
		end,
		BackgroundTransparency = 1,
		Image = Backdrop.IMAGES.Glow,
		ImageColor3 = function()
			return ctx.Spec.Accent():Lerp(WHITE, 0.85)
		end,
		ImageTransparency = function()
			local _, since = spun(ctx.Now())
			return 1 - Motion.Bump(since / Timing.SPIN_FLASH) * ctx.Shown()
		end,
		ZIndex = 4,
	})
end

-- ============================== PIECES ==============================

-- Glints popping in turn, each somewhere new on the picture's side every round, swelling, turning and gone.
local function glints(ctx: TContext, count: number): { Instance }
	local built = {}
	local isRight = ctx.Spec.IsShadeRight == true
	local isCentered = ctx.Spec.IsCentered == true
	for index = 1, count do
		local offset = index / count
		local function round(): (number, number)
			local t = ctx.Now() / Timing.GLINT_EVERY + offset
			local n = math.floor(t)
			return n, (t - n) * Timing.GLINT_EVERY
		end
		built[index] = create("ImageLabel")({
			Name = `Glint{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local n = round()
				local x = if isCentered
					then 0.06 + 0.88 * hash(n, index)
					elseif isRight then 0.04 + 0.5 * hash(n, index)
					else 0.45 + 0.52 * hash(n, index)
				return UDim2.fromScale(x, 0.12 + 0.76 * hash(index, n))
			end,
			Size = function()
				local _, into = round()
				local d = math.round((22 + 26 * hash(index * 7, 1)) * Motion.Bump(into / Timing.GLINT))
				return UDim2.fromOffset(d, d)
			end,
			Rotation = function()
				local _, into = round()
				return 90 * into / Timing.GLINT
			end,
			BackgroundTransparency = 1,
			Image = Backdrop.IMAGES.Glint,
			ImageTransparency = function()
				return 1 - ctx.Shown()
			end,
			ZIndex = 5,
		})
	end

	return built
end

-- Confetti bursting out of the thing on show every few seconds: squares flung up, tumbling and falling.
local function confetti(ctx: TContext): { Instance }
	local colors = { GOLD, WHITE, Color3.fromRGB(255, 80, 150), Color3.fromRGB(90, 200, 255) }
	local built = {}
	for index = 1, Timing.CONFETTI_COUNT do
		local function flight(): (number, number)
			local t = ctx.Now() / Timing.CONFETTI_EVERY
			local n = math.floor(t)
			return n, (t - n) * Timing.CONFETTI_EVERY
		end
		built[index] = create("Frame")({
			Name = `Confetti{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local n, s = flight()
				local vx = (hash(index, n) - 0.5) * 560
				local vy = -260 - 260 * hash(n, index)
				local x = ctx.Center.X + vx * s
				local y = ctx.Center.Y + vy * s + Timing.CONFETTI_GRAVITY * s * s / 2
				return UDim2.fromOffset(math.round(x), math.round(y))
			end,
			Size = UDim2.fromOffset(8 + index % 3 * 3, 6 + index % 2 * 4),
			Rotation = function()
				local _, s = flight()
				return (index * 47) % 360 + 400 * s * (if index % 2 == 0 then 1 else -1)
			end,
			BackgroundColor3 = colors[index % #colors + 1],
			BackgroundTransparency = function()
				local _, s = flight()
				if s > Timing.CONFETTI_LIFE then return 1 end
				local away = math.clamp((s - Timing.CONFETTI_LIFE + 0.35) / 0.35, 0, 1)
				return math.max(away, 1 - ctx.Shown())
			end,
			BorderSizePixel = 0,
			ZIndex = 5,
		})
	end

	return built
end

-- Pieces rising (or falling: `isFalling`) through the card, each on its own lane and phase: squares swelling in and
-- shrinking away, pictures (gems, coins, clovers, arrows) rocking a little as they go.
local function drift(ctx: TContext, pieces, isFalling: boolean): { Instance }
	local built = {}
	local travel = ctx.Size.Y + pieces.Size * 2 + 20
	for index = 1, pieces.Count do
		local lane = (index * 0.6180339) % 1
		local phase = (index * 0.7548777) % 1
		local scale = 0.7 + 0.6 * hash(index, 9)
		local pace = 0.8 + 0.4 * hash(index, 4)
		local function along(): number
			return (ctx.Now() * pieces.Speed * pace / travel + phase) % 1
		end
		local props: { [string]: any } = {
			Name = `Piece{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local t = along()
				local x = lane * ctx.Size.X + pieces.Sway * math.sin(ctx.Now() * 1.3 + index)
				local y = if isFalling then -pieces.Size + t * travel else ctx.Size.Y + pieces.Size - t * travel
				return UDim2.fromOffset(math.round(x), math.round(y))
			end,
			ZIndex = 5,
		}
		if pieces.Kind == "Picture" then
			props.Size = Components.PictureBox(math.round(pieces.Size * scale))
			-- Tumbles: end over end as it goes, each its own way and pace, in place of the rocking.
			local turns = (if index % 2 == 0 then -1 else 1) * (55 + 70 * hash(index, 12))
			props.Rotation = function()
				if pieces.Tumbles then return ctx.Now() * turns + index * 73 end
				return 18 * math.sin(ctx.Now() * 1.7 + index * 2)
			end
			props.ImageTransparency = function()
				local t = along()
				return math.max(1 - ctx.Shown(), 1 - math.min(t / 0.12, (1 - t) / 0.12, 1))
			end
			local picture = if pieces.Pictures then pieces.Pictures[index % #pieces.Pictures + 1] else pieces.Picture
			built[index] = Components.Picture(picture, props)
		else
			props.Size = function()
				local d = math.round(pieces.Size * scale * Motion.Bump(along()))
				return UDim2.fromOffset(d, d)
			end
			local own = if pieces.Colors then pieces.Colors[index % #pieces.Colors + 1] else pieces.Color
			props.BackgroundColor3 = function()
				return own or ctx.Spec.Accent():Lerp(WHITE, 0.65)
			end
			props.BackgroundTransparency = function()
				return 0.15 + 0.85 * (1 - ctx.Shown())
			end
			props.BorderSizePixel = 0
			built[index] = create("Frame")(props)
		end
	end

	return built
end

-- ============================== SEA ==============================

-- The silhouette picture's width over its height (sea.py's sea_silhouette.png, 493 x 196).
local SILHOUETTE_ASPECT = 493 / 196

-- A shark's shadow crossing the deep, left to right, far behind the thing on show: eased in and out of each pass,
-- rocking a little as it swims.
local function passer(ctx: TContext, pass: TPasser): ImageLabel
	local tall = math.round(ctx.Size.Y * pass.Height)
	local wide = math.round(tall * SILHOUETTE_ASPECT)
	local function share(): number
		local t = (ctx.Now() % pass.Every) / pass.Seconds
		return if t < 1 then t else -1
	end
	return create("ImageLabel")({
		Name = "Passer",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local t = share()
			if t < 0 then return UDim2.fromOffset(-wide, 0) end
			local x = -wide / 2 + (ctx.Size.X + wide) * t
			local y = ctx.Size.Y * pass.Y + Timing.PASSER_BOB * math.sin(ctx.Now() * 0.8)
			-- On the Position's Scale: a slow glide in whole pixels steps.
			return UDim2.fromScale(x / ctx.Size.X, y / ctx.Size.Y)
		end,
		Size = UDim2.fromOffset(wide, tall),
		Rotation = function()
			return Timing.PASSER_WAG * math.sin(2 * math.pi * Timing.PASSER_RATE * ctx.Now())
		end,
		BackgroundTransparency = 1,
		Image = Backdrop.IMAGES.SeaSilhouette,
		ImageColor3 = pass.Tint,
		ImageTransparency = function()
			local t = share()
			if t < 0 then return 1 end
			local edge = math.min(t / 0.15, (1 - t) / 0.15, 1)
			return 1 - pass.Alpha * edge * ctx.Shown()
		end,
		ZIndex = 3,
	})
end

-- A strip of the sea's blocky waves sliding across, bobbing, with its water filled in under it: the picture's size
-- (sea.py's sea_waves.png), the grey of its foot (the water under it is the strip's colour that dark), and how far a
-- strip starting part way across stays clear before it fades in (px).
local WAVE = Vector2.new(256, 96)
local WAVE_BODY = 0.47
local WAVE_FADE = 140
local function wave(ctx: TContext, strip: TWave): Frame
	local top = math.round(ctx.Size.Y * strip.Top)
	local from = strip.From or 0
	local width = ctx.Size.X * (1 - from)
	-- A strip that starts part way across fades in over its first px, and sways (Sway px either way) instead of
	-- sliding: a slide would carry its fade along with the picture.
	local sway = strip.Sway or 0
	local function fade(): UIGradient?
		if from <= 0 then return nil end
		local share = WAVE_FADE / (width + 2 * sway)
		return create("UIGradient")({
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(share, 1),
				NumberSequenceKeypoint.new(math.min(share * 2.4, 0.9), 0),
				NumberSequenceKeypoint.new(1, 0),
			}),
		})
	end
	local function color(): Color3
		return tintOf(ctx, strip.Tint)
	end
	return create("Frame")({
		Name = "Wave",
		Position = function()
			local bob = strip.Bob * math.sin(2 * math.pi * ctx.Now() / strip.Period)
			return UDim2.fromScale(from, (top + bob) / ctx.Size.Y)
		end,
		Size = UDim2.new(1 - from, 0, 0, ctx.Size.Y - top + 2 * strip.Bob + 2),
		BackgroundTransparency = 1,
		ClipsDescendants = from > 0,
		ZIndex = 3,
		create("ImageLabel")({
			Name = "Crests",
			-- On the Position's Scale, as a tile's drift is.
			Position = function()
				local x = if sway > 0
					then sway * (math.sin(2 * math.pi * ctx.Now() / strip.Period * 0.6) - 1)
					else (strip.Speed * ctx.Now()) % WAVE.X - WAVE.X
				return UDim2.fromScale(x / width, 0)
			end,
			Size = UDim2.new(1, if sway > 0 then 2 * sway else WAVE.X, 0, WAVE.Y),
			BackgroundTransparency = 1,
			Image = Backdrop.IMAGES.SeaWaves,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(WAVE.X, WAVE.Y),
			ImageColor3 = color,
			ImageTransparency = function()
				return 1 - ctx.Shown()
			end,
			ZIndex = 3,
			fade(),
		}),
		create("Frame")({
			Name = "Water",
			Position = UDim2.fromOffset(0, WAVE.Y - 1),
			Size = UDim2.new(1, 0, 1, -WAVE.Y + 1),
			BackgroundColor3 = function()
				return color():Lerp(BLACK, 1 - WAVE_BODY)
			end,
			BackgroundTransparency = function()
				return 1 - ctx.Shown()
			end,
			BorderSizePixel = 0,
			ZIndex = 3,
			fade(),
		}),
	})
end

-- ============================== BUILD ==============================

-- The words' side: a shade from the left (or the right, or up from the foot on a centred card), so the title and
-- chips read on anything.
local function shade(ctx: TContext): Frame
	if ctx.Spec.IsCentered then
		return create("Frame")({
			Name = "Shade",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(8, 6, 18),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = 5,
			create("UIGradient")({
				Rotation = 90,
				Transparency = function()
					local away = 1 - ctx.Shown()
					return NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.6, 0.92 + 0.08 * away),
						NumberSequenceKeypoint.new(1, 0.5 + 0.5 * away),
					})
				end,
			}),
		})
	end

	return create("Frame")({
		Name = "Shade",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(8, 6, 18),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 5,
		create("UIGradient")({
			Rotation = if ctx.Spec.IsShadeRight then 180 else 0,
			Transparency = function()
				local away = 1 - ctx.Shown()
				return NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.35 + 0.65 * away),
					NumberSequenceKeypoint.new(0.38, 0.75 + 0.25 * away),
					NumberSequenceKeypoint.new(0.6, 1),
					NumberSequenceKeypoint.new(1, 0.85 + 0.15 * away),
				})
			end,
		}),
	})
end

-- The band of light across the card.
local function sweep(ctx: TContext): Frame
	return create("Frame")({
		Name = "Sweep",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local t = math.clamp(((ctx.Now() + 1.2) % Timing.SWEEP_EVERY) / Timing.SWEEP, 0, 1)
			return UDim2.fromOffset(math.round(-200 + (ctx.Size.X + 400) * Motion.Decelerate(t)), ctx.Size.Y / 2)
		end,
		Size = UDim2.fromOffset(170, ctx.Size.Y * 2),
		Rotation = 18,
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 5,
		create("UIGradient")({
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0.86),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
end

-- A share of the card's face, clipped to it.
local function layer(name: string, size: Vector2, edge: number, zIndex: number, children: { any }): Frame
	return create("Frame")({
		Name = name,
		Position = UDim2.fromOffset(edge, edge),
		Size = UDim2.fromOffset(size.X - 2 * edge, size.Y - 2 * edge),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = zIndex,
		children,
	})
end

-- The backdrop's layers: behind everything on the face, what passes over the thing on show, and what passes over the
-- cards inside a card.
function Backdrop.Build(spec: TSpec): { Instance }
	local set = setOf(spec)
	local now = source(0)
	local cheeredAt = spec.CheeredAt
	local cheer = if cheeredAt
		then derive(function(): number
			local at = cheeredAt()
			if at == -math.huge then return 0 end
			-- Read so it is worked out again each frame the card moves; the stamp is UiClock time.
			now()
			return Motion.Bump((UiClock.Now() - at) / Timing.CHEER)
		end)
		else function(): number
			return 0
		end
	local ctx: TContext = {
		Spec = spec,
		Size = spec.Size - Vector2.one * 2 * spec.Edge,
		Center = spec.Center - Vector2.one * spec.Edge,
		Now = now,
		Shown = spec.Shown,
		Cheer = cheer,
	}

	-- Bottom to top: the ground, its light, the brew, the words' shade.
	local back = { fill(ctx, set) }
	if set.Rays then table.insert(back, rays(ctx)) end
	if set.Spiral then table.insert(back, spiral(ctx, set.Spiral)) end
	for _, piece in set.Turns or {} do
		table.insert(back, turn(ctx, piece))
	end
	if set.Tile then table.insert(back, tile(ctx, set.Tile)) end
	for _, tex in set.Tiles or {} do
		table.insert(back, tile(ctx, tex))
	end
	if set.Smoke then table.insert(back, smoke(ctx)) end
	if set.Silhouette then table.insert(back, passer(ctx, set.Silhouette)) end
	for _, strip in set.Waves or {} do
		if not strip.IsFront then table.insert(back, wave(ctx, strip)) end
	end
	table.insert(back, glow(ctx))
	if set.Flash then table.insert(back, flash(ctx)) end
	if set.Sight then table.insert(back, sight(ctx)) end
	table.insert(back, shade(ctx))
	-- Over the cards in a card (the Arsenal's guns), under the words.
	local over = {}
	if set.Scan then table.insert(over, scan(ctx)) end
	for _, strip in set.Waves or {} do
		if strip.IsFront then table.insert(over, wave(ctx, strip)) end
	end

	local front = {}
	if set.Rise then table.insert(front, drift(ctx, set.Rise, false)) end
	-- What tumbles is big enough to hide things: behind the thing on show.
	if set.Fall then table.insert(if set.Fall.Tumbles then back else front, drift(ctx, set.Fall, true)) end
	if set.Confetti then table.insert(front, confetti(ctx)) end
	if set.Glints then table.insert(front, glints(ctx, set.Glints)) end
	table.insert(front, sweep(ctx))

	local connection: RBXScriptConnection? = nil
	effect(function()
		if spec.IsActive() then
			if connection then return end
			local started = UiClock.Now() - now()
			connection = RunService.Heartbeat:Connect(frameLabel("ShopController.Backdrop", function()
				now(UiClock.Now() - started)
			end))
		elseif connection then
			connection:Disconnect()
			connection = nil
		end
	end)
	cleanup(function()
		if connection then connection:Disconnect() end
	end)

	return {
		layer("Backdrop", spec.Size, spec.Edge, 2, back),
		layer("BackdropFront", spec.Size, spec.Edge, 3, front),
		layer("BackdropOver", spec.Size, spec.Edge, 4, over),
	}
end

return Backdrop
