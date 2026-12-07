--!nonstrict
-- The offer card's particles (Popup), in what it sells's own theme: a field of square motes over the whole screen
-- (embers rising for a gun that burns, frost falling for one that freezes, a bundle's in its colours), a burst thrown
-- off the card's edge as it lands, and another off a button that cheers. Square pixels, the house look; every one
-- fades in and out smoothly, never blinks, and moves on the card's own clock (PopupClock), which runs while it leaves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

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

local EMBERS = table.freeze({
	Color3.fromRGB(255, 176, 64),
	Color3.fromRGB(255, 120, 40),
	Color3.fromRGB(255, 222, 130),
	Color3.fromRGB(240, 80, 40),
})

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
	-- A present opened: confetti falling and turning.
	StarterPack = {
		Way = "Fall",
		Speed = Vector2.new(70, 130),
		Sway = Vector2.new(14, 30),
		Size = Vector2.new(10, 21),
		Count = 50,
		Colors = { Palette.Pink, Palette.Gold, Palette.Green, Theme.Color.Gem, Palette.Violet },
		Alpha = 0.95,
		Spin = true,
	},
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

-- A burst: when it is thrown (UiClock time) and the rect it is thrown off (its top left and size, in his 1920 x 1080).
export type TBurst = { At: () -> number, Position: Vector2, Size: Vector2 }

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
	local motes = table.create(Look.BURST)
	local perimeter = 2 * (spec.Size.X + spec.Size.Y)
	-- Seconds since it was thrown, held before and after it (a derive that stops changing), so its sparks work nothing
	-- out on the frames it is not in the air.
	local since = vide.derive(function(): number
		return math.clamp(clock() - spec.At(), -1, Look.LIFE.Y + Look.STAGGER)
	end)
	for index = 1, Look.BURST do
		-- A point along the edge, spread evenly round it with a little jitter, and its outward line.
		local along = ((index - 1 + random:NextNumber() * 0.8) / Look.BURST) * perimeter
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
		local reach = lerp(Look.THROW, random:NextNumber()) / Look.DRAG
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

-- The theme for a gun (its first damage kind) or an offer (its Name).
function Motes.ThemeOf(key: string): TTheme
	return Motes.THEMES[key] or Motes.THEMES.Default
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
