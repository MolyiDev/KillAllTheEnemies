--!nonstrict
-- The offer card's and the receipt's particles (Popup, Receipt), in what it sells's own theme: a field of square motes
-- over the whole screen (embers rising for a gun that burns, frost falling for one that freezes, a bundle's or a
-- pass's in its colours, as its shop card is painted), a burst thrown off a card's edge as it lands, and another off a
-- button or a line that cheers. Square pixels, the house look; every one fades in and out smoothly, never blinks, and
-- moves on its card's own clock, which runs while it leaves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)

local create = vide.create
local Palette = Theme.Palette

-- How a theme's motes move. Way: "Rise" or "Fall" across the screen; Speed and Sway (px a second, px) ranges; Size a
-- range in px; Count over the field; Flicker makes them pulse as embers do; Spin turns them as confetti; Colors one is
-- picked a mote; Alpha the strongest a mote shows.
export type TTheme = {
	Way: "Rise" | "Fall",
	Speed: Vector2,
	Sway: Vector2,
	Size: Vector2,
	Count: number,
	Colors: { Color3 },
	Alpha: number,
	Flicker: boolean?,
	Spin: boolean?,
}

-- The COLORS pass's swatches that read on the dark, as its card's paint chips.
local SWATCH_CHIPS = {}
for _, name in { "Red", "Orange", "Yellow", "Lime", "Mint", "Cyan", "Sky", "Lavender", "Magenta", "Pink" } do
	for _, swatch in ColorsCore.SWATCHES do
		if swatch.Name == name then table.insert(SWATCH_CHIPS, swatch.Color) end
	end
end
table.freeze(SWATCH_CHIPS)

local EMBERS = table.freeze({
	Color3.fromRGB(255, 176, 64),
	Color3.fromRGB(255, 120, 40),
	Color3.fromRGB(255, 222, 130),
	Color3.fromRGB(240, 80, 40),
})

local GOLD_PALE = Color3.fromRGB(255, 232, 160)
local GEM_PALE = Color3.fromRGB(150, 230, 255)
local GREEN_PALE = Color3.fromRGB(170, 255, 200)
local PINK_PALE = Color3.fromRGB(255, 160, 205)
local VIOLET_PALE = Color3.fromRGB(190, 160, 255)

-- Ways of moving several themes share, each in its own colours. A present opened: confetti falling and turning.
local CONFETTI: TTheme = table.freeze({
	Way = "Fall",
	Speed = Vector2.new(70, 130),
	Sway = Vector2.new(14, 30),
	Size = Vector2.new(10, 21),
	Count = 50,
	Colors = { Palette.Pink, Palette.Gold, Palette.Green, Theme.Color.Gem, Palette.Violet },
	Alpha = 0.95,
	Spin = true,
})
-- Gems falling and turning, glinting.
local GEM_SHOWER: TTheme = table.freeze({
	Way = "Fall",
	Speed = Vector2.new(60, 130),
	Sway = Vector2.new(6, 18),
	Size = Vector2.new(7, 17),
	Count = 50,
	Colors = {},
	Alpha = 0.9,
	Flicker = true,
	Spin = true,
})
-- Dust rising slowly and shimmering.
local DUST: TTheme = table.freeze({
	Way = "Rise",
	Speed = Vector2.new(30, 70),
	Sway = Vector2.new(8, 22),
	Size = Vector2.new(5, 14),
	Count = 46,
	Colors = {},
	Alpha = 0.9,
	Flicker = true,
})
-- Bubbles rising slowly and wavering.
local BUBBLES: TTheme = table.freeze({
	Way = "Rise",
	Speed = Vector2.new(25, 60),
	Sway = Vector2.new(18, 40),
	Size = Vector2.new(7, 18),
	Count = 40,
	Colors = {},
	Alpha = 0.8,
})
-- Sparks flying up hot.
local SPARKS: TTheme = table.freeze({
	Way = "Rise",
	Speed = Vector2.new(60, 130),
	Sway = Vector2.new(6, 18),
	Size = Vector2.new(6, 15),
	Count = 48,
	Colors = {},
	Alpha = 0.9,
	Flicker = true,
})

-- `base` in `colors`.
local function recolored(base: TTheme, colors: { Color3 }): TTheme
	local theme = table.clone(base)
	theme.Colors = colors
	return table.freeze(theme)
end

local Motes = {}

-- The themes, by a damage kind (a gun's first) or an offer's Name.
Motes.THEMES = table.freeze({
	Fire = {
		Way = "Rise",
		Speed = Vector2.new(55, 120),
		Sway = Vector2.new(8, 24),
		Size = Vector2.new(6, 16),
		Count = 48,
		Colors = EMBERS,
		Alpha = 0.95,
		Flicker = true,
	},
	Ice = {
		Way = "Fall",
		Speed = Vector2.new(30, 70),
		Sway = Vector2.new(14, 34),
		Size = Vector2.new(8, 19),
		Count = 54,
		Colors = { Palette.White, Color3.fromRGB(190, 230, 255), Color3.fromRGB(150, 205, 255) },
		Alpha = 0.85,
	},
	Poison = {
		Way = "Rise",
		Speed = Vector2.new(35, 80),
		Sway = Vector2.new(10, 26),
		Size = Vector2.new(8, 19),
		Count = 40,
		Colors = { Color3.fromRGB(150, 240, 90), Color3.fromRGB(90, 200, 70), Color3.fromRGB(210, 255, 140) },
		Alpha = 0.8,
	},
	Lightning = {
		Way = "Rise",
		Speed = Vector2.new(70, 150),
		Sway = Vector2.new(4, 12),
		Size = Vector2.new(4, 13),
		Count = 44,
		Colors = { Color3.fromRGB(150, 220, 255), Palette.White, Color3.fromRGB(170, 140, 255) },
		Alpha = 0.9,
		Flicker = true,
	},
	-- The Minotaur's: rage, sparks in its pink and gold flying up hot.
	MinotaurBundle = {
		Way = "Rise",
		Speed = Vector2.new(70, 140),
		Sway = Vector2.new(6, 18),
		Size = Vector2.new(6, 16),
		Count = 46,
		Colors = { Palette.Pink, Palette.Gold, Color3.fromRGB(255, 150, 190) },
		Alpha = 0.9,
		Flicker = true,
	},
	-- The Dragon's: embers off its fire, quick and winking, orange through gold to red.
	DragonBundle = {
		Way = "Rise",
		Speed = Vector2.new(60, 130),
		Sway = Vector2.new(8, 24),
		Size = Vector2.new(6, 16),
		Count = 46,
		Colors = { Color3.fromRGB(255, 122, 40), Palette.Gold, Color3.fromRGB(230, 60, 48) },
		Alpha = 0.9,
		Flicker = true,
	},
	-- The Lich's: souls, slow green motes drifting up and wavering.
	LichBundle = {
		Way = "Rise",
		Speed = Vector2.new(25, 55),
		Sway = Vector2.new(20, 44),
		Size = Vector2.new(8, 18),
		Count = 40,
		Colors = { Palette.Green, Color3.fromRGB(170, 255, 200), Color3.fromRGB(90, 220, 160) },
		Alpha = 0.8,
	},
	-- The Gargoyle's: stone grit and amber sparks thrown up off a blow, rising slowly and tumbling.
	GargoyleBundle = {
		Way = "Rise",
		Speed = Vector2.new(40, 90),
		Sway = Vector2.new(8, 22),
		Size = Vector2.new(6, 15),
		Count = 42,
		Colors = { Palette.Gold, Color3.fromRGB(255, 168, 56), Color3.fromRGB(176, 172, 166) },
		Alpha = 0.85,
		Flicker = true,
	},
	-- The Mandrake's: bubbles of sap and spores rising out of the bog, slow and wavering, a toadstool's magenta
	-- among them.
	BogMonsterBundle = {
		Way = "Rise",
		Speed = Vector2.new(28, 62),
		Sway = Vector2.new(14, 34),
		Size = Vector2.new(7, 17),
		Count = 42,
		Colors = { Color3.fromRGB(186, 255, 62), Color3.fromRGB(120, 200, 70), Palette.Violet },
		Alpha = 0.8,
	},
	-- The Witch's: the Healing Potion's sparkles, rose and gold, drifting up and twinkling.
	WitchBundle = {
		Way = "Rise",
		Speed = Vector2.new(30, 70),
		Sway = Vector2.new(12, 30),
		Size = Vector2.new(6, 15),
		Count = 44,
		Colors = { Color3.fromRGB(255, 84, 108), Palette.Gold, Color3.fromRGB(255, 190, 210) },
		Alpha = 0.85,
		Flicker = true,
	},
	-- The Slime's: bubbles of slime, big, slow and few, blue with the violet of its pad.
	SlimeBundle = {
		Way = "Rise",
		Speed = Vector2.new(24, 54),
		Sway = Vector2.new(14, 32),
		Size = Vector2.new(9, 20),
		Count = 36,
		Colors = { Color3.fromRGB(64, 186, 255), Color3.fromRGB(150, 230, 255), Palette.Violet },
		Alpha = 0.8,
	},
	-- The Shark Launcher's, one a look of its card (Parts.SHARK). The deep: motes of the sea drifting up slowly and
	-- wavering, pale in its teal.
	SharkDeep = {
		Way = "Rise",
		Speed = Vector2.new(22, 50),
		Sway = Vector2.new(18, 40),
		Size = Vector2.new(6, 15),
		Count = 44,
		Colors = { Color3.fromRGB(150, 235, 245), Palette.White, Color3.fromRGB(60, 205, 225) },
		Alpha = 0.75,
	},
	-- The surface: spray thrown up off the waves and coming down, white and sea blue.
	SharkSurface = {
		Way = "Fall",
		Speed = Vector2.new(80, 150),
		Sway = Vector2.new(6, 18),
		Size = Vector2.new(6, 14),
		Count = 46,
		Colors = { Palette.White, Color3.fromRGB(170, 225, 255), Color3.fromRGB(40, 170, 240) },
		Alpha = 0.85,
		Flicker = true,
	},
	-- The jaws: the throat's red glow rising as embers, chips of tooth among them.
	SharkJaws = {
		Way = "Rise",
		Speed = Vector2.new(50, 110),
		Sway = Vector2.new(6, 18),
		Size = Vector2.new(6, 15),
		Count = 44,
		Colors = { Color3.fromRGB(255, 110, 110), Color3.fromRGB(250, 240, 220), Color3.fromRGB(230, 60, 72) },
		Alpha = 0.85,
		Flicker = true,
	},
	-- A present opened: confetti falling and turning.
	StarterPack = CONFETTI,
	-- The armoury: steel-white and violet sparks rising slowly.
	ArsenalBundle = {
		Way = "Rise",
		Speed = Vector2.new(35, 75),
		Sway = Vector2.new(6, 16),
		Size = Vector2.new(6, 14),
		Count = 40,
		Colors = { Palette.Violet, Palette.White, Palette.Steel },
		Alpha = 0.8,
	},
	-- Gems (every pack, by its section): a shower of gems, falling and turning, glinting as they go.
	Gems = recolored(GEM_SHOWER, { Theme.Color.Gem, Palette.White, GEM_PALE, Palette.Violet }),
	DoubleGems = recolored(GEM_SHOWER, { Theme.Color.Gem, Palette.Pink, Palette.White, GEM_PALE }),
	-- Box Snacks (every pack): crumbs falling and turning, bone, glaze and ham.
	Snacks = recolored(GEM_SHOWER, {
		Color3.fromRGB(250, 238, 210),
		Color3.fromRGB(255, 176, 84),
		Color3.fromRGB(206, 92, 58),
		Palette.White,
	}),
	-- The passes, each as its card is painted. VIP: gold dust rising and shimmering.
	Vip = recolored(DUST, { Palette.Gold, GOLD_PALE, Palette.White }),
	-- Double XP: rank sparks climbing fast.
	DoubleXp = {
		Way = "Rise",
		Speed = Vector2.new(90, 170),
		Sway = Vector2.new(3, 10),
		Size = Vector2.new(5, 14),
		Count = 46,
		Colors = { Palette.Violet, VIOLET_PALE, Palette.White },
		Alpha = 0.9,
	},
	-- Double Shards: a shower of every type's colour.
	DoubleShards = recolored(GEM_SHOWER, { Palette.Pink, Palette.Green, Palette.Violet, Palette.Gold, Palette.White }),
	-- Double Luck: green and gold drifting up, shimmering.
	Luck = {
		Way = "Rise",
		Speed = Vector2.new(30, 65),
		Sway = Vector2.new(14, 30),
		Size = Vector2.new(6, 16),
		Count = 44,
		Colors = { Palette.Green, GREEN_PALE, GOLD_PALE },
		Alpha = 0.85,
		Flicker = true,
	},
	-- Premium Rewards: light motes rising out of the shafts, gold and pink.
	LevelPass = recolored(DUST, { GOLD_PALE, Palette.Pink, Palette.White }),
	-- Extra Daily Spin: a prize won, confetti.
	ExtraSpin = CONFETTI,
	-- The lab's: bubbles off the brew, rising slowly and wavering.
	PotionSlot = recolored(BUBBLES, { Palette.Pink, PINK_PALE, Palette.White }),
	ExtraBrew = recolored(BUBBLES, { Palette.Violet, VIOLET_PALE, Palette.Green }),
	-- Colors: paint chips of every colour rising and turning.
	Colors = {
		Way = "Rise",
		Speed = Vector2.new(35, 75),
		Sway = Vector2.new(8, 20),
		Size = Vector2.new(8, 18),
		Count = 46,
		Colors = SWATCH_CHIPS,
		Alpha = 0.9,
		Spin = true,
	},
	-- A friend's join paid (a receipt's): confetti, as a present opened.
	Invite = CONFETTI,
	-- A champion's crown (a receipt's): sparks in its board's colour and gold flying up.
	CrownKills = recolored(SPARKS, { Color3.fromRGB(255, 59, 85), Palette.Gold, Color3.fromRGB(255, 150, 160) }),
	CrownWave = recolored(SPARKS, { Color3.fromRGB(56, 216, 255), Palette.Gold, Palette.White }),
	CrownBoth = recolored(SPARKS, { Color3.fromRGB(163, 92, 255), Palette.Gold, Palette.White }),
	CrownDonations = recolored(SPARKS, { Palette.Gold, GOLD_PALE, Palette.White }),
	-- A donation's thanks (a receipt's): confetti in the hearts' pink and the gold.
	Donation = recolored(CONFETTI, { Palette.Pink, PINK_PALE, Palette.Gold, Palette.White }),
	-- Anything else: its accent rising.
	Default = {
		Way = "Rise",
		Speed = Vector2.new(40, 90),
		Sway = Vector2.new(8, 20),
		Size = Vector2.new(6, 16),
		Count = 40,
		Colors = { Palette.Violet, Palette.White },
		Alpha = 0.8,
	},
} :: { [string]: TTheme })

local Look = table.freeze({
	-- The field: wider than his 1920 so a wide screen is filled too, and run past the top and bottom by MARGIN so a
	-- mote turns round off the screen.
	FIELD = Vector2.new(2800, 1080),
	MARGIN = 40,
	-- A mote's own breath: its alpha drifts between ALPHA_LOW and 1 of its strongest.
	ALPHA_LOW = 0.35,
	-- A burst: its count, its throw (px a second, the range), its drag (a second), its fall (px a second²: light, so
	-- the throw carries it), how long each lives, and how far outside the edge it is born (past the card's glow).
	BURST = 44,
	THROW = Vector2.new(280, 1100),
	DRAG = 3.4,
	GRAVITY = 70,
	LIFE = Vector2.new(0.9, 1.5),
	BORN_OUT = 26,
	-- Its fan off the edge's outward line, in degrees either way.
	FAN = 55,
	-- Each leaves up to this late, so the edge throws a scatter and never a line of them at once.
	STAGGER = 0.16,
	-- A burst mote fades in over this, then out on the square of what is left, and shrinks to this share.
	BURST_IN = 0.06,
	BURST_SHRINK = 0.55,
})

-- A burst: when it is thrown (UiClock time) and the rect it is thrown off (its top left and size, in his 1920 x 1080),
-- with how many sparks (BURST when nil) and how far it throws them (a share of THROW, 1 when nil).
export type TBurst = { At: () -> number, Position: Vector2, Size: Vector2, Count: number?, Throw: number? }

local function lerp(range: Vector2, t: number): number
	return range.X + (range.Y - range.X) * t
end

-- The field of motes over the whole screen. `shown` 0 to 1 fades it in and out with the card.
local function field(theme: TTheme, clock: () -> number, shown: () -> number, random: Random): { Instance }
	local width, height, margin = Look.FIELD.X, Look.FIELD.Y, Look.MARGIN
	local span = height + 2 * margin
	local isRising = theme.Way == "Rise"
	local motes = table.create(theme.Count)
	for index = 1, theme.Count do
		local x0 = (random:NextNumber() - 0.5) * width
		local y0 = random:NextNumber() * span
		local speed = lerp(theme.Speed, random:NextNumber())
		local sway = lerp(theme.Sway, random:NextNumber())
		local swayRate = 0.5 + random:NextNumber()
		local phase = random:NextNumber() * math.pi * 2
		local size = math.round(lerp(theme.Size, random:NextNumber() ^ 1.6))
		local color = theme.Colors[random:NextInteger(1, #theme.Colors)]
		local breathRate = 0.6 + random:NextNumber() * 1.2
		local spinRate = (random:NextNumber() - 0.5) * 360
		motes[index] = create("Frame")({
			Name = "Mote",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local t = clock()
				local along = (y0 + speed * t) % span
				local y = if isRising then height + margin - along else along - margin
				return UDim2.new(0.5, math.round(x0 + sway * math.sin(swayRate * t + phase)), 0, math.round(y))
			end,
			Size = UDim2.fromOffset(size, size),
			Rotation = if theme.Spin
				then function()
					return spinRate * clock() + phase * 57
				end
				else 0,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			BackgroundTransparency = function()
				local t = clock()
				local breath = Look.ALPHA_LOW + (1 - Look.ALPHA_LOW) * (0.5 + 0.5 * math.sin(breathRate * t + phase))
				if theme.Flicker then
					breath *= 0.7 + 0.3 * math.sin(11 * t + phase * 3)
				end
				return 1 - theme.Alpha * breath * shown()
			end,
		})
	end

	return motes
end

-- One burst's motes, thrown off its rect's edge outward against drag, falling lightly, fading and shrinking away.
local function burst(theme: TTheme, spec: TBurst, clock: () -> number, random: Random): { Instance }
	local count = spec.Count or Look.BURST
	local throw = spec.Throw or 1
	local motes = table.create(count)
	local perimeter = 2 * (spec.Size.X + spec.Size.Y)
	-- Seconds since it was thrown, held before and after it (a derive that stops changing), so its sparks work nothing
	-- out on the frames it is not in the air.
	local since = vide.derive(function(): number
		return math.clamp(clock() - spec.At(), -1, Look.LIFE.Y + Look.STAGGER)
	end)
	for index = 1, count do
		-- A point along the edge, spread evenly round it with a little jitter, and its outward line.
		local along = ((index - 1 + random:NextNumber() * 0.8) / count) * perimeter
		local at, normal
		if along < spec.Size.X then
			at, normal = Vector2.new(along, 0), Vector2.new(0, -1)
		elseif along < spec.Size.X + spec.Size.Y then
			at, normal = Vector2.new(spec.Size.X, along - spec.Size.X), Vector2.new(1, 0)
		elseif along < 2 * spec.Size.X + spec.Size.Y then
			at, normal = Vector2.new(2 * spec.Size.X + spec.Size.Y - along, spec.Size.Y), Vector2.new(0, 1)
		else
			at, normal = Vector2.new(0, perimeter - along), Vector2.new(-1, 0)
		end
		local angle = math.rad((random:NextNumber() * 2 - 1) * Look.FAN)
		local direction = Vector2.new(
			normal.X * math.cos(angle) - normal.Y * math.sin(angle),
			normal.X * math.sin(angle) + normal.Y * math.cos(angle)
		)
		local origin = spec.Position + at + normal * Look.BORN_OUT - Vector2.new(960, 0)
		local reach = throw * lerp(Look.THROW, random:NextNumber()) / Look.DRAG
		local life = lerp(Look.LIFE, random:NextNumber())
		local size = lerp(theme.Size, random:NextNumber()) * 1.4
		local color = theme.Colors[random:NextInteger(1, #theme.Colors)]
		local fall = if theme.Way == "Rise" then -Look.GRAVITY else Look.GRAVITY
		local late = random:NextNumber() * Look.STAGGER
		local age = function(): number
			return since() - late
		end
		motes[index] = create("Frame")({
			Name = "Spark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Visible = function()
				local t = age()
				return t >= 0 and t < life
			end,
			Position = function()
				local t = math.clamp(age(), 0, life)
				local travel = reach * (1 - math.exp(-Look.DRAG * t))
				local x = origin.X + direction.X * travel
				local y = origin.Y + direction.Y * travel + 0.5 * fall * t * t
				return UDim2.new(0.5, math.round(x), 0, math.round(y))
			end,
			Size = function()
				local u = math.clamp(age() / life, 0, 1)
				local side = math.max(math.round(size * (1 - (1 - Look.BURST_SHRINK) * u)), 2)
				return UDim2.fromOffset(side, side)
			end,
			Rotation = if theme.Spin
				then function()
					return 360 * age() + index * 37
				end
				else 0,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			BackgroundTransparency = function()
				local t = age()
				local into = math.clamp(t / Look.BURST_IN, 0, 1)
				local left = 1 - math.clamp(t / life, 0, 1)
				return 1 - theme.Alpha * into * left * left
			end,
		})
	end

	return motes
end

-- The theme for a gun (its first damage kind) or an offer (its Name, else its section's: every Gem pack's).
function Motes.ThemeOf(key: string, section: string?): TTheme
	return Motes.THEMES[key] or (if section then Motes.THEMES[section] else nil) or Motes.THEMES.Default
end

-- The field's motes alone, for a full-screen layer of the caller's (a receipt's stands behind its card).
function Motes.Field(theme: TTheme, clock: () -> number, shown: () -> number): { Instance }
	return field(theme, clock, shown, Random.new(7))
end

-- The bursts' sparks alone, for a full-screen layer of the caller's over what they are thrown off.
function Motes.Bursts(theme: TTheme, clock: () -> number, bursts: { TBurst }): { { Instance } }
	local random = Random.new(11)
	local pieces = table.create(#bursts)
	for index, spec in bursts do
		pieces[index] = burst(theme, spec, clock, random)
	end

	return pieces
end

-- The field and the bursts, in one layer over the card, `clock` the card's (UiClock time), `shown` its fade.
function Motes.Build(theme: TTheme, clock: () -> number, shown: () -> number, bursts: { TBurst }): Frame
	local random = Random.new(7)
	local pieces = { field(theme, clock, shown, random) }
	for _, spec in bursts do
		table.insert(pieces, burst(theme, spec, clock, random))
	end

	return create("Frame")({
		Name = "Motes",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 8,
		pieces,
	})
end

return Motes
