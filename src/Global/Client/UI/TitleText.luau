--!nonstrict
-- A title's words as its look draws them (TitlesCore.TLook), wherever one is shown: the head tags, the locker's rows
-- and its avatar's head, the unlock toast, the shop's chips. Under the letters a soft glow (two wide strokes in the glow's colour, breathing with
-- Pulse: wide strokes, as a text's glow, UIShadow's Text mode, is not on everywhere), the letters in their colour or ramp (travelling with Flow) lined with ink, a light running through them now
-- and then (Shine), each letter bobbing or stuttering on its own (Wave, Flicker), and what drifts round the word
-- (Particles). A particle never travels more than REACH of the text size past the word's box, and every one fades in
-- and out with no speed at either end, so a holder leaving that room round the word never cuts one off.
--
-- Every motion is a function of the caller's clock, so a title moves only while somebody writes it: a panel not drawn,
-- a tag out of sight or a graphics tier that keeps the UI still passes a clock that stands, and the title is drawn as it
-- is at that moment. `IsAnimated` false fades the particles and the light out (LIVE_FADE).
--
-- The root is the word itself in clear ink, sized to it (AutomaticSize): every layer fills it at Scale, so it never
-- feeds the size back, and the particles live in a holder of their own for the same reason.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local TitleInk = require(script.Parent.TitleInk)
local Twinkle = require(script.Parent.Twinkle)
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
	-- The light through the letters: every SHINE_EVERY, crossing in SHINE_CROSS, its band this wide (of the word).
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
-- text, lit for TWINKLE of its life.
local PARTICLES = table.freeze({
	Sparkle = table.freeze({ Count = 4, Life = 2.4, Size = 0.7, White = 1 }),
	Embers = table.freeze({ Count = 9, Life = 1.3, Size = 0.09, White = 0.25 }),
	Bubbles = table.freeze({ Count = 6, Life = 2.2, Size = 0.16, White = 0.55 }),
	Wisps = table.freeze({ Count = 5, Life = 2.6, Size = 0.32, White = 0.35 }),
})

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

-- The words a title is drawn with.
function TitleText.Words(entry: TitlesCore.TTitle): string
	return if entry.Look.IsTitleCase then entry.Name else string.upper(entry.Name)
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

-- Each title's width at each size, in design px, measured once (a guess until the measure is back).
local widths: { [string]: vide.Source<number> } = {}

-- How wide `entry` is drawn for a caller's `textSize`, in design px: a source, for a box that fits it.
function TitleText.Width(entry: TitlesCore.TTitle, textSize: number): () -> number
	local key = `{entry.Id}@{textSize}`
	local width = widths[key]
	if width then return width end
	local words = TitleText.Words(entry)
	local drawn = TitleText.DrawnSize(entry, textSize)
	width = vide.source(math.ceil((utf8.len(words) or #words) * drawn * 0.72))
	widths[key] = width
	task.spawn(function()
		local params = Instance.new("GetTextBoundsParams")
		params.Font = TitleText.FontOf(entry.Look)
		params.Size = drawn
		params.Text = words
		local isMeasured, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
		params:Destroy()
		if isMeasured then width(math.ceil(bounds.X)) end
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

-- One of what drifts round the word drawn at `textSize`; `shown` (0 to 1) is how much of it the title draws now.
local function particle(
	kind: string,
	index: number,
	spec: TSpec,
	textSize: number,
	glow: Color3,
	shown: () -> number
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
		end
		-- Wisps: slow, rising off the word and sideways, growing as they fade.
		local rise = textSize * 0.55 * u
		local drift = textSize * 0.3 * (sway - 0.5) * u
		return x, textSize * 0.35 - rise, drift, math.sin(math.pi * u) * 0.6
	end

	local isOn = derive(function(): boolean
		return shown() > 0.01
	end)
	local function strength(): number
		local _, _, _, lit = placed(along())
		return lit
	end
	local function alpha(): number
		return 1 - strength() * shown()
	end
	local function position(): UDim2
		local x, y, dx = placed(along())
		return UDim2.new(x, math.round(dx), 0, math.round(y))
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

	-- Embers, small squares, and Bubbles, rings.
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
	local words = spec.Text or TitleText.Words(entry)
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
		local gradient = nil
		if #colors > 1 then
			local keys = Tune.FLOW_KEYS
			gradient = create("UIGradient")({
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
				gradient,
				inkStroke(),
			})
		)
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
			local along = (clock() + seed * 0.53) % Tune.SHINE_EVERY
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
		local motes = table.create(tune.Count)
		for index = 1, tune.Count do
			motes[index] = particle(look.Particles, index, spec, size, glow or colors[1], lively)
		end
		table.insert(
			layers,
			create("Frame")({
				Name = "Particles",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 9,
				motes,
			})
		)
	end

	return create("TextLabel")({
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
