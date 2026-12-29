--!nonstrict
-- A title's words as its look draws them (TitlesCore.TLook), wherever one is shown: the head tags, the locker's rows
-- and its avatar's head, the unlock toast, the achievements' stage, the shop's chips. Under the letters a soft glow
-- (wide strokes in the glow's colour, breathing with Pulse: strokes, as a text's glow, UIShadow's Text mode, is not on
-- everywhere), the letters in their colour or ramp (travelling with Flow) lined with ink, a light running through them
-- now and then (Shine), each letter bobbing or stuttering on its own (Wave, Flicker), the word tearing (Glitch), the
-- medal it was won with before it (Crest), and what drifts round the word (Particles). A particle never travels more
-- than REACH of the text size past the word's box, and every one fades in and out with no speed at either end, so a
-- holder leaving that room round the word never cuts one off.
--
-- Every motion is a function of the caller's clock, so a title moves only while somebody writes it: a panel not drawn,
-- a tag out of sight or a graphics tier that keeps the UI still passes a clock that stands, and the title is drawn as it
-- is at that moment. `IsAnimated` false fades the particles and the light out (LIVE_FADE).
--
-- The root is the word itself in clear ink, sized to it (AutomaticSize): every layer fills it at Scale, so it never
-- feeds the size back, and the particles live in a holder of their own for the same reason.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local Medal = require(script.Parent.Medal)
local Theme = require(script.Parent.Theme)
local TitleInk = require(script.Parent.TitleInk)
local Twinkle = require(script.Parent.Twinkle)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(script.Parent.UiClock)

local create = vide.create
local derive = vide.derive
local source = vide.source

-- Shares of the text size, and seconds.
local Tune = table.freeze({
	-- The ink round a letter (Theme.INK_SHARE's share, a touch heavier on a title's display faces).
	INK = 0.08,
	INK_MIN = 1.5,
	-- The glow breathes this much over PULSE when the look pulses.
	PULSE = 1.7,
	PULSE_DEPTH = 0.14,
	-- A travelling ramp is sampled at this many points across the word.
	FLOW_KEYS = 9,
	-- The light through the letters: every SHINE_EVERY (or the look's own ShineEvery), crossing in SHINE_CROSS, its
	-- band this wide (of the word).
	SHINE_EVERY = 3.6,
	SHINE_CROSS = 0.75,
	SHINE_BAND = 0.09,
	SHINE_STRENGTH = 0.15,
	-- Wave: each letter rises and falls this share of the size, a wave crossing the word every WAVE seconds, each
	-- letter this far behind the one before (radians).
	WAVE_HEIGHT = 0.08,
	WAVE = 1.5,
	WAVE_LAG = 0.55,
	-- Flicker: a letter's chance a tick of going dim, the ticks a second, and how dim.
	FLICKER_TICKS = 14,
	FLICKER_CHANCE = 0.035,
	FLICKER_DIM = 0.7,
	-- Glitch: the word torn into GLITCH_SLICES for GLITCH of every GLITCH_EVERY seconds, each slice thrown sideways
	-- anew GLITCH_TICKS times a second by up to GLITCH_THROW of the size. Two ghosts of it stand GLITCH_REST to
	-- either side (so a title that stands is told by them too), thrown GLITCH_GHOST out while it tears.
	GLITCH_EVERY = 1.9,
	GLITCH = 0.42,
	GLITCH_TICKS = 15,
	GLITCH_SLICES = 4,
	GLITCH_THROW = 0.2,
	GLITCH_REST = 0.12,
	GLITCH_GHOST = 0.16,
	GLITCH_FADE = 0.45,
	-- The crest: its height against the letters', and the gap after it (of its height).
	CREST = 1.95,
	CREST_GAP = 0.16,
	CREST_HALO = 0.5,
	-- A sparkle lights over this share of its life (the rest it is out), and is put out under TWINKLE_FLOOR, as the
	-- Gems counter's is; its arms as thick for their length as the counter's (3 px for 34).
	TWINKLE = 0.35,
	TWINKLE_FLOOR = 0.12,
	TWINKLE_WIDTH = 3 / 34,
	-- The light and the particles fade in or out over this as the title starts or stops moving (seconds).
	LIVE_FADE = 0.35,
})

-- The glow: strokes from the widest and faintest in, each its width (a share of the size), its transparency at rest and
-- how far toward white, so the light falls off away from the letters rather than ending in an edge.
local GLOWS = table.freeze({
	table.freeze({ Width = 0.36, Transparency = 0.9, White = 0 }),
	table.freeze({ Width = 0.22, Transparency = 0.8, White = 0.1 }),
	table.freeze({ Width = 0.11, Transparency = 0.55, White = 0.3 }),
})

-- What drifts round the word, each kind: how many, each one's life (s), size (a share of the text size) and its colour
-- off the glow (a share toward white). A sparkle is the Gems counter's twinkle (UI/Twinkle), white, its arm Size of the
-- text, lit for TWINKLE of its life. IsBehind: under the letters, which it is seen coming out from, where the rest drift
-- over them.
local PARTICLES = table.freeze({
	Sparkle = table.freeze({ Count = 4, Life = 2.4, Size = 0.7, White = 1 }),
	Embers = table.freeze({ Count = 9, Life = 1.3, Size = 0.09, White = 0.25 }),
	Bubbles = table.freeze({ Count = 6, Life = 2.2, Size = 0.16, White = 0.55 }),
	Wisps = table.freeze({ Count = 5, Life = 2.6, Size = 0.32, White = 0.35 }),
	-- Squares of fire licking up from behind the letters, cooling as they go (FLAMES).
	Flames = table.freeze({ Count = 40, Life = 0.85, Size = 0.17, White = 0, IsBehind = true }),
	Snow = table.freeze({ Count = 11, Life = 2.8, Size = 0.085, White = 0.8 }),
	-- Cut stones going round the word, behind it and before it (FACETS).
	Orbit = table.freeze({ Count = 7, Life = 6, Size = 0.19, White = 0 }),
	-- Chips of every rarity's colour tossed off the top of the letters.
	Confetti = table.freeze({ Count = 14, Life = 1.7, Size = 0.13, White = 0, IsBehind = true }),
	-- Banknotes and coins in turn, raining down past the word and turning over as they fall (CASH): a donor's.
	Cash = table.freeze({ Count = 12, Life = 2.2, Size = 0.32, White = 0 }),
})
-- A flame's colour through its life, hot to soot: it cools while it is solid, and is gone dark.
local FLAMES = table.freeze({
	table.freeze({ At = 0, Color = Color3.fromRGB(255, 244, 170) }),
	table.freeze({ At = 0.3, Color = Color3.fromRGB(255, 190, 48) }),
	table.freeze({ At = 0.62, Color = Color3.fromRGB(255, 92, 24) }),
	table.freeze({ At = 1, Color = Color3.fromRGB(120, 14, 20) }),
})
local FACETS = table.freeze({
	Color3.fromRGB(150, 232, 255),
	Color3.fromRGB(255, 160, 226),
	Color3.fromRGB(255, 226, 140),
})
-- Cash's money, the Money Aura's: a note's face, its pale paper edge and its deep tone edge on; a coin's gold, its rim.
-- A face turned from the eye darkens toward its deep tone, so the turn reads as a turn and not a squeeze.
local CASH = table.freeze({
	Note = Color3.fromRGB(96, 214, 100),
	Paper = Color3.fromRGB(214, 255, 190),
	NoteDeep = Color3.fromRGB(24, 112, 52),
	Coin = Color3.fromRGB(255, 204, 52),
	Rim = Color3.fromRGB(178, 104, 14),
	CoinDeep = Color3.fromRGB(150, 80, 10),
	-- Turns over each life, and how far a note leans as it sways.
	SPINS = 2.5,
	LEAN = 24,
})
local CONFETTI = table.freeze({
	Theme.Palette.Steel,
	Theme.Rarities.Uncommon.Accent,
	Theme.Rarities.Rare.Accent,
	Theme.Rarities.Epic.Accent,
	Theme.Rarities.Legendary.Accent,
	Theme.Rarities.Mythic.Accent,
})
-- The two ghosts of a word that glitches, left and right.
local GHOSTS = table.freeze({ Color3.fromRGB(60, 240, 255), Color3.fromRGB(255, 50, 150) })

export type TSpec = {
	Title: TitlesCore.TTitle,
	TextSize: number,
	-- Seconds: where the look's motion is. One that stands draws it still.
	Clock: () -> number,
	-- Whether the light and the particles show (a still tier, a tag far off: false).
	IsAnimated: (() -> boolean)?,
	-- 0 to 1, laid over every layer.
	Transparency: (() -> number)?,
	-- 1 at a gesture (worn, unlocked), falling away: the letters lit white.
	Flash: (() -> number)?,
	-- The words in place of the title's own (a story's long one).
	Text: string?,
	-- Without its crest, where its medal stands beside it already.
	IsBare: boolean?,
}

-- How big a title is drawn for a caller's text size, so a rarity reads by its size and no face reads bigger for being
-- tall or long: its letters' height (TitleInk's Core) CORE of the size at EPIC, its whole width at most WIDTH of the
-- size there, both times its rarity's share. QUARTERMASTER (a long, wide Epic) read bigger than Warlord (a short
-- blackletter Legendary) when each was drawn at the caller's size (the user, 2026-12-13).
local SIZING = table.freeze({
	CORE = 0.6,
	WIDTH = 7,
	Rarity = table.freeze({
		Common = 0.82,
		Uncommon = 0.88,
		Rare = 0.94,
		Epic = 1,
		Legendary = 1.1,
		Mythic = 1.2,
	}),
})

local TitleText = {}

-- How far past the word's box a particle may go, of the text size: room a holder leaves round a title it does not want
-- cut off.
TitleText.REACH = 0.4

-- The words a title is drawn with, in the player's language (measured, and cut into letters for some looks: the
-- labels keep the engine's own translation off).
function TitleText.Words(entry: TitlesCore.TTitle): string
	return Translate.T(if entry.Look.IsTitleCase then entry.Name else string.upper(entry.Name))
end

function TitleText.FontOf(look: TitlesCore.TLook): Font
	local weight = (Enum.FontWeight :: any)[look.Weight or "Bold"] or Enum.FontWeight.Bold
	return Font.new(`rbxasset://fonts/families/{look.Font}.json`, weight)
end

-- The TextSize `entry` is drawn at for a caller's `textSize` (SIZING): what its box's height is laid out for.
function TitleText.DrawnSize(entry: TitlesCore.TTitle, textSize: number): number
	local ink = TitleInk[entry.Id]
	local share = SIZING.Rarity[entry.Rarity] or 1
	if not ink then return math.round(textSize * share) end
	local fit = math.min(SIZING.CORE * 100 / ink.Core, SIZING.WIDTH * 100 / ink.Width)
	return math.round(textSize * share * fit)
end

-- How far the middle of `entry`'s letters stands under its box's, in px at a TextSize of 100.
local function inkMiddle(entry: TitlesCore.TTitle): number
	local ink = TitleInk[entry.Id]
	return if ink then ink.Middle else 0
end

-- The height of `entry`'s crest for a caller's `textSize`, and the room it takes before the word; 0 without one.
local function crestOf(entry: TitlesCore.TTitle, textSize: number, isBare: boolean?): (number, number)
	if not entry.Look.Crest or isBare then return 0, 0 end
	local height = math.round(textSize * SIZING.CORE * (SIZING.Rarity[entry.Rarity] or 1) * Tune.CREST)
	return height, height + math.round(height * Tune.CREST_GAP)
end

-- Each title's width at each size, in design px, measured once (a guess until the measure is back).
local widths: { [string]: vide.Source<number> } = {}

-- How wide `entry` is drawn for a caller's `textSize`, its crest included, in design px: a source, for a box that fits
-- it.
function TitleText.Width(entry: TitlesCore.TTitle, textSize: number, isBare: boolean?): () -> number
	local words = TitleText.Words(entry)
	-- By the words drawn, not the title: one measured before the translator came keeps the English width.
	local key = `{entry.Id}|{words}@{textSize}@{isBare == true}`
	local width = widths[key]
	if width then return width end
	local drawn = TitleText.DrawnSize(entry, textSize)
	local _, room = crestOf(entry, textSize, isBare)
	width = vide.source(room + math.ceil((utf8.len(words) or #words) * drawn * 0.72))
	widths[key] = width
	task.spawn(function()
		local params = Instance.new("GetTextBoundsParams")
		params.Font = TitleText.FontOf(entry.Look)
		params.Size = drawn
		params.Text = words
		local isMeasured, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
		params:Destroy()
		if isMeasured then width(room + math.ceil(bounds.X)) end
	end)
	return width
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- 0 to 1 and back over `t` 0 to 1 (0 outside).
local function bump(t: number): number
	if t <= 0 or t >= 1 then return 0 end
	return math.sin(math.pi * t)
end

-- A particle's strength through its life `u`: in over the first `rampIn` of it, out over the rest, with no speed at
-- either end (a linear fade's last frames read as a snap).
local function eased(u: number, rampIn: number): number
	return smooth(math.clamp(u / rampIn, 0, 1)) * smooth(math.clamp((1 - u) / (1 - rampIn), 0, 1))
end

-- The look's colour `x` along its ramp: a travelling ramp wraps round, a standing one holds its ends.
local function sample(colors: { Color3 }, x: number, isCyclic: boolean): Color3
	local count = #colors
	if count == 1 then return colors[1] end
	if isCyclic then
		local along = (x % 1) * count
		local index = math.floor(along)
		return colors[index % count + 1]:Lerp(colors[(index + 1) % count + 1], smooth(along - index))
	end
	local along = math.clamp(x, 0, 1) * (count - 1)
	local index = math.min(math.floor(along), count - 2)
	return colors[index + 1]:Lerp(colors[index + 2], smooth(along - index))
end

-- The ink round the letters: the look's, else a near black of its first colour.
local function inkOf(look: TitlesCore.TLook): Color3
	if look.Ink then return look.Ink end
	return look.Colors[1]:Lerp(Color3.new(0, 0, 0), 0.86)
end

-- A flame's colour `u` (0 to 1) through its life.
local function flameAt(u: number): Color3
	for index = 2, #FLAMES do
		local before, after = FLAMES[index - 1], FLAMES[index]
		if u <= after.At then return before.Color:Lerp(after.Color, (u - before.At) / (after.At - before.At)) end
	end

	return FLAMES[#FLAMES].Color
end

local function standingRamp(colors: { Color3 }): ColorSequence
	local keys = table.create(#colors)
	for index, color in colors do
		keys[index] = ColorSequenceKeypoint.new((index - 1) / (#colors - 1), color)
	end
	return ColorSequence.new(keys)
end

-- A deterministic 0 to 1 off two whole numbers.
local function hash(a: number, b: number): number
	local value = math.sin(a * 12.9898 + b * 78.233) * 43758.5453
	return value - math.floor(value)
end

-- One copy of the word filling the root.
local function layer(
	name: string,
	font: Font,
	size: number,
	words: string,
	zIndex: number,
	props: { [any]: any }
): TextLabel
	return create("TextLabel")({
		AutoLocalize = false,
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = font,
		TextSize = size,
		Text = words,
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = zIndex,
		props,
	})
end

-- One of what drifts round the word drawn at `textSize`; `shown` (0 to 1) is how much of it the title draws now. An
-- Orbit's stone is two, one a side of the letters: `isFar` the one seen while it goes round behind them.
local function particle(
	kind: string,
	index: number,
	spec: TSpec,
	textSize: number,
	glow: Color3,
	shown: () -> number,
	isFar: boolean?
): Frame
	local tune = PARTICLES[kind]
	local seed = spec.Title.Id * 31 + index * 7
	local size = math.max(2, math.round(textSize * tune.Size * (0.75 + 0.5 * hash(seed, 1))))
	local life = tune.Life * (0.8 + 0.4 * hash(seed, 2))
	local phase = hash(seed, 3)
	local x0 = 0.04 + 0.92 * hash(seed, 4)
	local color = glow:Lerp(Color3.new(1, 1, 1), tune.White)
	local clock = spec.Clock

	-- How many lives it has run: the whole part says which life (a new place each time round), the rest how far through.
	local along = derive(function(): number
		return clock() / life + phase
	end)

	-- Its place (x a share of the word's width; y and its drift in px) and its strength, `along` its lives.
	local function placed(lives: number): (number, number, number, number)
		local u = lives % 1
		local round = math.floor(lives)
		local x = (x0 + 0.37 * round) % 1
		local sway = hash(seed, round)
		if kind == "Sparkle" then
			-- On a letter's top or bottom corner, still, lit for the first TWINKLE of its life.
			local y = if sway < 0.5 then 0.18 else 0.82
			local lit = bump(u / Tune.TWINKLE)
			return x, y * textSize, 0, if lit < Tune.TWINKLE_FLOOR then 0 else lit
		elseif kind == "Embers" then
			-- Off the top of the letters, rising and drifting, cooling out before REACH over the word.
			local rise = textSize * (0.15 + 0.5 * u)
			local drift = textSize * 0.2 * (sway - 0.5) * u + textSize * 0.05 * math.sin(u * 9 + seed)
			return x, textSize * 0.25 - rise, drift, eased(u, 0.15)
		elseif kind == "Bubbles" then
			-- From behind the letters' foot, up past their top, wobbling, fading as they go.
			local rise = textSize * 1.05 * u
			local wobble = textSize * 0.08 * math.sin(u * 11 + seed)
			return x, textSize * 0.9 - rise, wobble, eased(u, 0.2)
		elseif kind == "Flames" then
			-- Born behind the letters, out over their top in tongues, some taller, solid until it has gone dark.
			local tongue = 0.5 + 0.5 * math.sin(x * 19 + clock() * 2.3)
			local rise = textSize * (0.34 + 0.2 * tongue + 0.18 * sway) * (1 - (1 - u) ^ 1.6)
			local drift = textSize * 0.06 * math.sin(u * 7 + seed)
			local lit = smooth(math.clamp(u / 0.1, 0, 1)) * smooth(math.clamp((1 - u) / 0.3, 0, 1))
			return x, textSize * 0.33 - rise, drift, lit
		elseif kind == "Snow" then
			-- Down past the letters, slow, each on a sway of its own.
			local fall = textSize * (1.35 * u - 0.2)
			local drift = textSize * 0.14 * math.sin(u * 5 + seed) + textSize * 0.2 * (u - 0.5)
			return x, fall, drift, eased(u, 0.25)
		elseif kind == "Cash" then
			-- From over the word down past its foot, swaying, each on a drift of its own: never past REACH either end.
			local fall = textSize * (1.7 * u - 0.35)
			local drift = textSize * 0.16 * math.sin(u * 4 + seed) + textSize * 0.18 * (sway - 0.5)
			return x, fall, drift, eased(u, 0.2)
		elseif kind == "Confetti" then
			-- Tossed off the top, slowing as it goes out to the side, and hanging.
			local out = 1 - math.exp(-3.2 * u)
			local rise = textSize * (0.3 + 0.35 * hash(seed, round + 9)) * out - textSize * 0.12 * u * u
			return x, textSize * 0.3 - rise, textSize * 0.7 * (sway - 0.5) * out, eased(u, 0.1)
		end
		-- Wisps: slow, rising off the word and sideways, growing as they fade.
		local rise = textSize * 0.55 * u
		local drift = textSize * 0.3 * (sway - 0.5) * u
		return x, textSize * 0.35 - rise, drift, math.sin(math.pi * u) * 0.6
	end

	local isOn = derive(function(): boolean
		return shown() > 0.01
	end)
	if kind == "Orbit" then
		-- Evenly spaced round one ring, so it turns as one thing; its near side passes before the word's foot.
		local angle = derive(function(): number
			return 2 * math.pi * (clock() / tune.Life + index / tune.Count)
		end)
		local stone = FACETS[index % #FACETS + 1]
		local side = math.max(3, math.round(textSize * tune.Size * (0.8 + 0.4 * hash(seed, 1))))
		return create("Frame")({
			Name = "Facet",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local a = angle()
				local across, near = math.cos(a), math.sin(a)
				return UDim2.new(
					0.5 + 0.5 * across,
					math.round(textSize * 0.22 * across),
					0.5,
					math.round(textSize * (0.46 * near + 0.1 * across))
				)
			end,
			Size = UDim2.fromOffset(side, side),
			Rotation = 45,
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			-- Its near side is lit and the far one stands back, behind the letters.
			BackgroundTransparency = function()
				return 1 - (0.72 + 0.28 * math.sin(angle())) * shown()
			end,
			Visible = function()
				return isOn() and (math.sin(angle()) < 0) == (isFar == true)
			end,
			create("UIGradient")({
				Rotation = 45,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, stone:Lerp(Color3.new(1, 1, 1), 0.75)),
					ColorSequenceKeypoint.new(0.49, stone:Lerp(Color3.new(1, 1, 1), 0.45)),
					ColorSequenceKeypoint.new(0.51, stone),
					ColorSequenceKeypoint.new(1, stone:Lerp(Color3.new(0, 0, 0), 0.25)),
				}),
			}),
		})
	end
	-- Where it is now (placed), worked out once a step for whatever reads it.
	local workedAt, nowX, nowY, nowDrift, nowLit = -math.huge, 0, 0, 0, 0
	local function work()
		local lives = along()
		if lives == workedAt then return end
		workedAt = lives
		nowX, nowY, nowDrift, nowLit = placed(lives)
	end
	local function strength(): number
		work()
		return nowLit
	end
	local function alpha(): number
		return 1 - strength() * shown()
	end
	local function position(): UDim2
		work()
		return UDim2.new(nowX, math.round(nowDrift), 0, math.round(nowY))
	end

	if kind == "Sparkle" then
		local arm = size
		return Twinkle.Build(
			function(): number
				return if isOn() then strength() * shown() else 0
			end,
			arm,
			arm * Tune.TWINKLE_WIDTH,
			{
				Name = "Sparkle",
				Position = position,
				ZIndex = 9,
			}
		)
	end

	if kind == "Wisps" then
		-- A soft light with no edge: a clear frame's feathered shadow (a shadow is cast under a see-through frame too).
		return create("Frame")({
			Name = "Wisp",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = position,
			Size = function()
				local grown = math.round(size * 0.5 * (0.6 + 0.8 * (along() % 1)))
				return UDim2.fromOffset(grown, grown)
			end,
			BackgroundTransparency = 1,
			Visible = isOn,
			ZIndex = 1,
			create("UIShadow")({
				BlurRadius = UDim.new(0, size),
				Color = color,
				Offset = UDim2.new(),
				Spread = UDim2.new(),
				Transparency = function()
					return 1 - 0.7 * strength() * shown()
				end,
			}),
		})
	end

	if kind == "Flames" then
		return create("Frame")({
			Name = "Flame",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = position,
			Size = function()
				local side = math.max(2, math.round(size * (1 - 0.65 * (along() % 1))))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundColor3 = function()
				return flameAt(along() % 1)
			end,
			BorderSizePixel = 0,
			BackgroundTransparency = alpha,
			Visible = isOn,
		})
	end

	if kind == "Confetti" then
		local spin = if index % 2 == 0 then 1 else -1
		return create("Frame")({
			Name = "Chip",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = position,
			Size = UDim2.fromOffset(size, size),
			Rotation = function()
				return spin * 200 * (along() % 1)
			end,
			BackgroundColor3 = CONFETTI[index % #CONFETTI + 1],
			BorderSizePixel = 0,
			BackgroundTransparency = alpha,
			Visible = isOn,
		})
	end

	if kind == "Cash" then
		-- Every other one a note, 2 to 1, the rest coins; its width is the cosine of its turn, so it turns over in depth.
		local isNote = index % 2 == 0
		local coin = math.max(2, math.round(size * 0.7))
		local full = if isNote then Vector2.new(size, math.max(2, math.round(size * 0.5))) else Vector2.new(coin, coin)
		local face = if isNote then CASH.Note else CASH.Coin
		local deep = if isNote then CASH.NoteDeep else CASH.CoinDeep
		local spin = if index % 3 == 0 then -1 else 1
		local turn = derive(function(): number
			return math.cos(2 * math.pi * (CASH.SPINS * (along() % 1) * spin + phase))
		end)
		return create("Frame")({
			Name = if isNote then "Note" else "Coin",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = position,
			Size = function()
				return UDim2.fromOffset(math.max(1, math.round(full.X * math.abs(turn()))), full.Y)
			end,
			Rotation = if isNote
				then function(): number
					return CASH.LEAN * math.sin(2 * math.pi * (along() % 1) + seed)
				end
				else 0,
			BackgroundColor3 = function()
				local t = turn()
				-- Its back a little darker than its face, both darkening edge on; in eighths, so most steps write the
				-- colour it already has, which the engine skips.
				local shade = 0.65 * (1 - math.abs(t)) + (if t < 0 then 0.15 else 0)
				return face:Lerp(deep, math.round(shade * 8) / 8)
			end,
			BorderSizePixel = 0,
			BackgroundTransparency = alpha,
			Visible = isOn,
			ZIndex = 9,
			if isNote then nil else create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke")({
				Color = if isNote then CASH.Paper else CASH.Rim,
				Thickness = 1,
				Transparency = function()
					return if full.X * math.abs(turn()) < 3 then 1 else alpha()
				end,
			}),
		})
	end

	-- Embers and Snow, small squares, and Bubbles, rings.
	local isRing = kind == "Bubbles"
	return create("Frame")({
		Name = kind,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		BackgroundTransparency = if isRing then 1 else alpha,
		Visible = isOn,
		ZIndex = 9,
		create("UICorner")({ CornerRadius = UDim.new(if isRing then 0.5 else 0.2, 0) }),
		if isRing then create("UIStroke")({ Color = color, Thickness = 1.5, Transparency = alpha }) else nil,
	})
end

-- The word as `spec.Title`'s look draws it. `props` places the root (its AnchorPoint, Position, ZIndex).
function TitleText.Build(spec: TSpec, props: { [any]: any }?): TextLabel
	local entry = spec.Title
	local look = entry.Look
	local words = if spec.Text then Translate.T(spec.Text) else TitleText.Words(entry)
	local font = TitleText.FontOf(look)
	local size = TitleText.DrawnSize(entry, spec.TextSize)
	local clock = spec.Clock
	local colors = look.Colors
	local isFlowing = look.Flow ~= nil and #colors > 1
	local flow = look.Flow or 1
	local isLetters = look.Wave == true or look.Flicker == true
	local glow = look.Glow
	local ink = inkOf(look)
	local seed = entry.Id
	local transparency = spec.Transparency or function(): number
		return 0
	end
	local shown = function(): number
		return 1 - transparency()
	end
	local isAnimated = spec.IsAnimated or function(): boolean
		return true
	end
	-- How much of the light and the particles is drawn (0 to 1): they fade in and out over LIVE_FADE as IsAnimated
	-- changes (a head tag the camera leaves behind), on the UI's clock, never in one frame. Held where they stand while
	-- they fade, the caller's clock having stopped.
	local alive = source(if vide.untrack(isAnimated) then 1 else 0)
	if look.Particles or look.Shine then
		local isFading = false
		vide.effect(function()
			local wanted = if isAnimated() then 1 else 0
			if isFading or vide.untrack(alive) == wanted then return end
			isFading = true
			local last = UiClock.Now()
			UiClock.Wake(function(now: number): boolean
				local target = if vide.untrack(isAnimated) then 1 else 0
				local current = vide.untrack(alive)
				local step = (now - last) / Tune.LIVE_FADE
				last = now
				local value = if target > current
					then math.min(current + step, target)
					else math.max(current - step, target)
				alive(value)
				isFading = value ~= target
				return isFading
			end)
		end)
	end
	local lively = function(): number
		return shown() * alive()
	end

	local layers = {}

	-- The glow under it, breathing with Pulse.
	if glow then
		local breath = if look.Pulse
			then derive(function(): number
				return Tune.PULSE_DEPTH * math.sin(2 * math.pi * clock() / Tune.PULSE)
			end)
			else function(): number
				return 0
			end
		for index, ring in GLOWS do
			local rest = ring.Transparency
			table.insert(
				layers,
				-- Only its stroke draws: a text's stroke is drawn whatever the text's own transparency.
				layer(`Glow{index}`, font, size, words, index, {
					TextTransparency = 1,
					create("UIStroke")({
						Color = glow:Lerp(Color3.new(1, 1, 1), ring.White),
						Thickness = math.max(2, size * ring.Width),
						LineJoinMode = Enum.LineJoinMode.Round,
						Transparency = function()
							return 1 - (1 - math.clamp(rest - breath() * (1 - rest), 0, 1)) * shown()
						end,
					}),
				})
			)
		end
	end

	local flash = spec.Flash
	-- Whether the word is torn now (Glitch), and the tick it is torn anew at: 0 for whole.
	local torn = if look.Glitch
		then derive(function(): number
			local t = (clock() + seed * 0.31) % Tune.GLITCH_EVERY
			return if t < Tune.GLITCH and alive() > 0 then math.floor(clock() * Tune.GLITCH_TICKS) + 1 else 0
		end)
		else nil
	local inkStroke = function()
		return create("UIStroke")({
			Color = ink,
			Thickness = math.max(Tune.INK_MIN, size * Tune.INK),
			LineJoinMode = Enum.LineJoinMode.Round,
			Transparency = transparency,
		})
	end

	if isLetters then
		-- Each letter its own label, its colour off the ramp where it stands, moving on its own.
		local count = utf8.len(words) or #words
		local letters = {}
		local index = 0
		for _, code in utf8.codes(words) do
			index += 1
			local at = (index - 0.5) / count
			local letterIndex = index
			local color = derive(function(): Color3
				local base = if isFlowing then sample(colors, at - clock() / flow, true) else sample(colors, at, false)
				local lit = if flash then flash() else 0
				return if lit > 0 then base:Lerp(Color3.new(1, 1, 1), 0.85 * lit) else base
			end)
			local dim = if look.Flicker
				then derive(function(): number
					local tick = math.floor(clock() * Tune.FLICKER_TICKS)
					return if hash(tick, letterIndex + seed * 13) < Tune.FLICKER_CHANCE then Tune.FLICKER_DIM else 0
				end)
				else function(): number
					return 0
				end
			local lift = if look.Wave
				then derive(function(): number
					local phase = 2 * math.pi * clock() / Tune.WAVE - letterIndex * Tune.WAVE_LAG
					return math.round(-size * Tune.WAVE_HEIGHT * math.sin(phase))
				end)
				else function(): number
					return 0
				end
			letters[index] = create("Frame")({
				Name = `Letter{index}`,
				LayoutOrder = index,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, size),
				BackgroundTransparency = 1,
				create("TextLabel")({
					AutoLocalize = false,
					AutomaticSize = Enum.AutomaticSize.X,
					Position = function()
						return UDim2.fromOffset(0, lift())
					end,
					Size = UDim2.fromOffset(0, size),
					BackgroundTransparency = 1,
					FontFace = font,
					TextSize = size,
					Text = utf8.char(code),
					TextColor3 = color,
					TextTransparency = function()
						return 1 - (1 - dim()) * shown()
					end,
					ZIndex = 5,
					inkStroke(),
				}),
			})
		end
		table.insert(
			layers,
			create("Frame")({
				Name = "Letters",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 5,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				letters,
			})
		)
	else
		local function ramp(): UIGradient?
			if #colors == 1 then return nil end
			local keys = Tune.FLOW_KEYS
			return create("UIGradient")({
				Color = if isFlowing
					then function()
						local shift = clock() / flow
						local points = table.create(keys)
						for key = 1, keys do
							local x = (key - 1) / (keys - 1)
							points[key] = ColorSequenceKeypoint.new(x, sample(colors, x - shift, true))
						end
						return ColorSequence.new(points)
					end
					else standingRamp(colors),
			})
		end
		table.insert(
			layers,
			layer("Fill", font, size, words, 5, {
				TextColor3 = if #colors == 1 then colors[1] else Color3.new(1, 1, 1),
				TextTransparency = transparency,
				Visible = if torn
					then function()
						return torn() == 0
					end
					else nil,
				ramp(),
				inkStroke(),
			})
		)
		if torn then
			for index, color in GHOSTS do
				local way = if index == 1 then -1 else 1
				table.insert(
					layers,
					layer(`Ghost{index}`, font, size, words, 4, {
						Position = function()
							local tick = torn()
							local out = if tick == 0
								then Tune.GLITCH_REST
								else Tune.GLITCH_GHOST * (0.3 + 0.7 * hash(tick, index))
							return UDim2.fromOffset(math.round(way * math.max(size * out, 1)), 0)
						end,
						TextColor3 = color,
						TextTransparency = function()
							return 1 - (1 - Tune.GLITCH_FADE) * shown()
						end,
					})
				)
			end
			-- The word cut across into slices, each seen through a window of its own, thrown its own way.
			local slices = Tune.GLITCH_SLICES
			local pad = math.ceil(size * (Tune.GLITCH_THROW + Tune.INK))
			for index = 1, slices do
				table.insert(
					layers,
					create("Frame")({
						Name = `Slice{index}`,
						Position = UDim2.new(0, -pad, (index - 1) / slices, 0),
						Size = UDim2.new(1, 2 * pad, 1 / slices, 0),
						BackgroundTransparency = 1,
						ClipsDescendants = true,
						Visible = function()
							return torn() ~= 0
						end,
						ZIndex = 5,
						layer("Torn", font, size, words, 5, {
							Position = function()
								local throw = (hash(torn(), index * 7) - 0.5) * 2 * Tune.GLITCH_THROW * size
								return UDim2.new(0, pad + math.round(throw), 1 - index, 0)
							end,
							Size = UDim2.new(1, -2 * pad, slices, 0),
							TextTransparency = transparency,
							ramp(),
							inkStroke(),
						}),
					})
				)
			end
		end
		if flash then
			table.insert(
				layers,
				layer("Flash", font, size, words, 7, {
					Visible = derive(function(): boolean
						return flash() > 0.01
					end),
					TextTransparency = function()
						return 1 - 0.85 * flash() * shown()
					end,
				})
			)
		end
	end

	-- The light running through the letters now and then: a white copy of the word seen through a narrow band.
	if look.Shine then
		local cross = derive(function(): number
			local along = (clock() + seed * 0.53) % (look.ShineEvery or Tune.SHINE_EVERY)
			return if along < Tune.SHINE_CROSS then along / Tune.SHINE_CROSS else -1
		end)
		local band = Tune.SHINE_BAND
		table.insert(
			layers,
			layer("Shine", font, size, words, 8, {
				Visible = derive(function(): boolean
					return alive() > 0 and cross() >= 0
				end),
				TextTransparency = function()
					return 1 - (1 - Tune.SHINE_STRENGTH) * lively()
				end,
				create("UIGradient")({
					Rotation = 15,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.5 - band, 1),
						NumberSequenceKeypoint.new(0.5, 0),
						NumberSequenceKeypoint.new(0.5 + band, 1),
						NumberSequenceKeypoint.new(1, 1),
					}),
					Offset = function()
						local t = cross()
						return Vector2.new(-0.7 + 1.4 * math.max(t, 0), 0)
					end,
				}),
			})
		)
	end

	if look.Particles then
		local tune = PARTICLES[look.Particles]
		local function drifting(isFar: boolean?): Frame
			local motes = table.create(tune.Count)
			for index = 1, tune.Count do
				motes[index] = particle(look.Particles, index, spec, size, glow or colors[1], lively, isFar)
			end
			return create("Frame")({
				Name = "Particles",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = if isFar or tune.IsBehind then 4 else 9,
				motes,
			})
		end
		table.insert(layers, drifting())
		if look.Particles == "Orbit" then table.insert(layers, drifting(true)) end
	end

	-- The medal before it, in room the root keeps clear: every other layer fills what is left, the word itself.
	local crest, room = crestOf(entry, spec.TextSize, spec.IsBare)
	if look.Crest and crest > 0 then
		table.insert(layers, create("UIPadding")({ PaddingLeft = UDim.new(0, room) }))
		table.insert(
			layers,
			Medal.Crest({
				Size = crest,
				Accent = Theme.Rarities[entry.Rarity].Accent,
				Picture = look.Crest,
				Transparency = transparency,
				Halo = function(): number
					local breath = math.sin(2 * math.pi * clock() / Tune.PULSE)
					local lit = if flash then flash() else 0
					return math.min(Tune.CREST_HALO * (0.75 + 0.25 * breath) + lit, 1)
				end,
			}, {
				-- On the middle of the letters, not of their box: each font sets its own at another height in it.
				Position = UDim2.new(0, crest / 2 - room, 0.5, math.round(inkMiddle(entry) * size / 100)),
				ZIndex = 6,
			})
		)
	end

	return create("TextLabel")({
		AutoLocalize = false,
		Name = "Title",
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		FontFace = font,
		TextSize = size,
		Text = words,
		TextTransparency = 1,
		layers,
		props,
	})
end

return TitleText
