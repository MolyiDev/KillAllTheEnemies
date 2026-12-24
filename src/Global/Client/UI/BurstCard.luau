--!nonstrict
-- Something happened, told by its picture: the picture slams down and pops, light bursts from behind it (rays, one ring,
-- chips), and a card shoots out from behind it, white-hot and cooling, with what it is and what it does. One look and one
-- gesture for every announcement with a picture (HudController/Toast's relics, upgrades and weapons, the squad's banners,
-- a finished order, the lobby's offers), bigger the rarer it is. A prize worth stopping for is UI/Reveal's.
--
-- **The picture is the only thing that slams.** What stands beside it comes quietly after its pop, and never over it: the
-- header unrolls along the card's top edge from the picture's side (the user, 2026-12-23: stamped on, it fell over
-- the icon and took the moment from it), the words slide in from the left as every title does.
--
-- Drawing only, on its owner's clock; nothing of it takes a press. `Build` is the whole card. An owner whose card comes
-- in its own way (slides in from the screen's side) draws its own and takes the pieces: Behind, Picture, Front, Header,
-- Slid, each timed from the same strike.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hang = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hang)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress

local Timing = table.freeze({
	-- The picture falls onto its place from FALL_FROM of its size, and lands: the strike everything below is timed from.
	FALL = 0.15,
	FALL_FROM = 2.3,
	FALL_FADE = 0.06,
	-- It lands squashed to SQUASH of its size, pops out of it to PEAK and settles (Pop); the card dips under it (Dip).
	SQUASH = 0.8,
	PEAK = 1.3,
	-- The pop's pace: it is at its peak about this long after the strike, and home in six of it.
	POP = 0.085,
	DIP = 9,
	DIP_SECONDS = 0.22,
	FLASH = 0.32,
	GLOW = 0.6,
	RING = 0.55,
	CHIPS = 0.9,
	-- The card shoots out from behind the picture, white at its front, and cools.
	UNROLL = 0.24,
	HEAT = 0.34,
	SHEEN = 0.42,
	SHEEN_SECONDS = 0.6,
	-- From the strike: the words, STEP apart; the header, once the picture has popped.
	WORDS = 0.06,
	STEP = 0.06,
	HEADER = 0.18,
	HEADER_SECONDS = 0.28,
	-- While it stays: the rays turn (degrees a second, the second fan the other way) and the picture hangs over them.
	RAYS_IN = 0.3,
	RAYS_KICK = 0.36,
	RAYS_TURN = 14,
	RAYS_BACK = -9,
	-- Its rise and its tilt are on their own clocks (seconds a round), both from a standstill at the strike, so it is
	-- already on its way up as its pop settles; the tilt's grows over SWAY_IN.
	SWAY = 2.8,
	SWAY_RISE = 8,
	SWAY_TILT = 3.7,
	SWAY_DEG = 2.4,
	SWAY_IN = 1.4,
	-- Leaving, all of it together, as every screen does.
	LIFT = 14,
})

-- The lengths below are a picture PICTURE px a side's; a smaller one's are its share of them.
local PICTURE = 176
local SHADOW = 9
-- The light the picture throws along the card's face, from its left end.
local WASH = 420

-- How much each rarity throws, by its ERarities number: chips, how strong its flash of light is, its rays' size and how
-- strong they are.
type TPower = { Chips: number, Glow: number, Rays: number, Alpha: number }
local POWER: { TPower } = table.freeze({
	table.freeze({ Chips = 10, Glow = 0.4, Rays = 330, Alpha = 0.5 }),
	table.freeze({ Chips = 13, Glow = 0.5, Rays = 350, Alpha = 0.6 }),
	table.freeze({ Chips = 17, Glow = 0.6, Rays = 370, Alpha = 0.68 }),
	table.freeze({ Chips = 22, Glow = 0.7, Rays = 395, Alpha = 0.76 }),
	table.freeze({ Chips = 28, Glow = 0.85, Rays = 420, Alpha = 0.86 }),
	table.freeze({ Chips = 34, Glow = 1, Rays = 445, Alpha = 0.95 }),
})
local MOST_CHIPS = 34

type TChip = { X: number, Y: number, Size: number, Late: number, Color: number }
-- The chips' throw, the same every time: a picture, not a roll, dealt round the circle by the golden angle.
local THROW: { TChip } = table.create(MOST_CHIPS)
do
	local random = Random.new(23)
	for index = 1, MOST_CHIPS do
		local angle = index * 2.39996 + random:NextNumber(-0.2, 0.2)
		local reach = random:NextNumber(0.55, 1)
		THROW[index] = {
			X = math.cos(angle) * reach * 215,
			Y = math.sin(angle) * reach * 165,
			Size = random:NextInteger(6, 13),
			Late = random:NextNumber(0, 0.05),
			Color = random:NextNumber(),
		}
	end
end

local BurstCard = {}

BurstCard.Timing = Timing
-- The room round a card with a picture of PICTURE px, inside the group that fades it (a CanvasGroup clips the rays, the
-- chips and the glow): a smaller picture's is its share (BurstCard.RoomOf).
BurstCard.ROOM = 230

function BurstCard.RoomOf(picture: number): number
	return math.ceil(BurstCard.ROOM * picture / PICTURE)
end

-- A burst: what every piece reads. Times are seconds on `Clock`; places and sizes px of the frame the pieces are put in.
export type TBurst = {
	Clock: () -> number,
	-- When the card came, and how long after that its picture lands (Timing.FALL; about 0 where a sound strikes at once).
	At: () -> number,
	Fall: () -> number,
	-- When it is struck: At + Fall, or later (struck again while it is up).
	StrikeAt: () -> number,
	Accent: () -> Color3,
	-- How much it throws, as an ERarities number. One that is always the same makes only the chips it throws.
	Power: number | () -> number,
	-- Nothing was won: it lands with no light, ring or chips (nil: never). Always so, none of them is made.
	IsQuiet: (boolean | () -> boolean)?,
	-- The picture's side and its middle.
	Picture: number,
	PictureAt: Vector2,
}

export type THeader = {
	-- Its strong word and the quiet one beside it (nil: one word alone), source words (translated here).
	Text: () -> string,
	Kind: (() -> string)?,
	-- Whether the strong word is ink on its colour (a rarity's IsInk).
	IsInk: () -> boolean,
	Accent: () -> Color3,
	Height: number?,
	TextSize: number?,
}

export type TCard = {
	Name: string,
	Burst: TBurst,
	-- The card's size; its width may follow its words.
	Size: Vector2 | () -> Vector2,
	-- When it leaves, seconds after At, and how long that takes.
	LeaveAt: () -> number,
	LeaveSeconds: () -> number,
	-- Its header (nil: none), its left end and its middle's height on the card (1: across its top edge).
	Header: THeader?,
	HeaderAt: Vector2,
	-- The picture's own pieces, filling its frame, `fade` their transparency.
	Content: (fade: () -> number) -> any,
	-- What stands on the card, placed on its Size, over the rays; `slid(step)` is a row's way in (Slid).
	Words: (slid: (step: number) -> (() -> number, () -> number)) -> any,
	-- What stands over everything (a count on the picture's foot), over ZIndex 9.
	Over: any?,
}

-- 1 at `at` falling to 0 over `seconds`, fast then slow; 0 before it.
function BurstCard.Struck(now: number, at: number, seconds: number): number
	local t = now - at
	if t < 0 or t >= seconds then return 0 end
	local k = 1 - t / seconds
	return k * k
end
local struck = BurstCard.Struck

-- A picture struck: its size by the seconds since, from `from` of it up to `peak` and home to 1. One curve all the way (a
-- critically damped spring let go with a kick), so nothing in it starts, stops or turns in a frame: made of a squash, a
-- punch and a rest joined end to end, it read as linear and came down in a snap (the user, 2026-12-23).
function BurstCard.Pop(from: number, peak: number): (since: number) -> number
	local low, high = 0, 100
	-- The kick that takes it to `peak`, found by halving: the peak grows with it.
	for _ = 1, 40 do
		local kick = (low + high) / 2
		local at = Timing.POP - (from - 1) / kick
		local reached = 1 + (from - 1 + kick * at) * math.exp(-at / Timing.POP)
		if reached < peak then
			low = kick
		else
			high = kick
		end
	end

	return function(since: number): number
		if since <= 0 then return from end
		if since > 12 * Timing.POP then return 1 end
		return 1 + (from - 1 + high * since) * math.exp(-since / Timing.POP)
	end
end
local pop = BurstCard.Pop(Timing.SQUASH, Timing.PEAK)

-- A picture hung over its light (UI/Hang): `side` px, its middle on `at`, floating from `since` 0 (seconds from its strike).
function BurstCard.Hung(since: () -> number, at: Vector2, side: number, zIndex: number, pieces: any): Frame
	return Hang.Build({
		Name = "Picture",
		At = at,
		Side = side,
		Since = since,
		Rise = Timing.SWAY_RISE * side / PICTURE,
		RiseSeconds = Timing.SWAY,
		Tilt = Timing.SWAY_DEG,
		TiltSeconds = Timing.SWAY_TILT,
		TiltIn = Timing.SWAY_IN,
		ZIndex = zIndex,
	}, pieces)
end

-- Px the card is knocked down by the strike: add it to its Y.
function BurstCard.Dip(burst: TBurst): number
	return Timing.DIP * struck(burst.Clock(), burst.StrikeAt(), Timing.DIP_SECONDS)
end

-- A row of words' way in, `step` of them after the first: px to add to its X, and its transparency.
function BurstCard.Slid(burst: TBurst, step: number): (() -> number, () -> number)
	local function since(): number
		return burst.Clock() - burst.At() - burst.Fall()
	end
	local at = Timing.WORDS + Timing.STEP * step
	return derive(function(): number
		return math.round(ScreenMotion.Title(true, since(), at))
	end),
		derive(function(): number
			return 1 - ScreenMotion.Shown(true, since(), at)
		end)
end

local function isQuiet(burst: TBurst): boolean
	local quiet = burst.IsQuiet
	return if type(quiet) == "function" then quiet() else quiet == true
end

local function powerOf(burst: TBurst): TPower
	local power = burst.Power
	return POWER[if type(power) == "function" then power() else power] or POWER[1]
end

local function sprite(burst: TBurst, cell: string, props: { [any]: any }): ImageLabel
	local at = Icons.ShowcaseCells[cell]
	return create("ImageLabel")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(burst.PictureAt.X, burst.PictureAt.Y),
		BackgroundTransparency = 1,
		Image = Icons.SHOWCASE,
		ImageRectOffset = at.Offset,
		ImageRectSize = at.Size,
		props,
	})
end

-- 0 to 1: how far in the light behind the picture is.
local function litOf(burst: TBurst): () -> number
	return derive(function(): number
		if isQuiet(burst) then return 0 end
		return Motion.Decelerate(Progress(burst.Clock(), burst.At() + burst.Fall(), Timing.RAYS_IN))
	end)
end

-- The light behind the picture: two fans of rays turning against each other and a soft heart, over the card (ZIndex 3
-- and 4), and the strike's flash of its colour round it all, under the card (1).
function BurstCard.Behind(burst: TBurst): { Instance }
	if burst.IsQuiet == true then return {} end

	local share = burst.Picture / PICTURE
	local lit = litOf(burst)
	local power = derive(function(): TPower
		return powerOf(burst)
	end)
	local function elapsed(): number
		return burst.Clock() - burst.At()
	end
	local function hit(seconds: number): number
		return if isQuiet(burst) then 0 else struck(burst.Clock(), burst.StrikeAt(), seconds)
	end
	local function fan(name: string, props: { [any]: any }): ImageLabel
		return sprite(burst, "Rays", {
			Name = name,
			Visible = function()
				return lit() > 0
			end,
			ZIndex = 3,
			props,
		})
	end

	return {
		sprite(burst, "Glow", {
			Name = "Glow",
			Size = UDim2.fromOffset(620 * share, 620 * share),
			ImageColor3 = burst.Accent,
			ImageTransparency = function()
				return 1 - power().Glow * hit(Timing.GLOW)
			end,
			ZIndex = 1,
		}),
		fan("RaysBack", {
			Size = function()
				local side = math.round(share * power().Rays * 0.8 * (0.5 + 0.5 * lit()))
				return UDim2.fromOffset(side, side)
			end,
			ImageColor3 = Palette.White,
			ImageTransparency = function()
				return 1 - 0.5 * power().Alpha * lit()
			end,
			Rotation = function()
				return 11 + Timing.RAYS_BACK * elapsed()
			end,
		}),
		fan("Rays", {
			Size = function()
				local side = math.round(share * power().Rays * (0.5 + 0.5 * lit() + 0.16 * hit(Timing.RAYS_KICK)))
				return UDim2.fromOffset(side, side)
			end,
			ImageColor3 = function()
				return burst.Accent():Lerp(Palette.White, 0.3)
			end,
			ImageTransparency = function()
				return 1 - power().Alpha * lit()
			end,
			Rotation = function()
				return Timing.RAYS_TURN * elapsed() - 60 * (1 - lit())
			end,
		}),
		sprite(burst, "Glow", {
			Name = "Heart",
			Size = UDim2.fromOffset(250 * share, 250 * share),
			ImageColor3 = function()
				return burst.Accent():Lerp(Palette.White, 0.55)
			end,
			ImageTransparency = function()
				return 1 - 0.8 * lit()
			end,
			ZIndex = 4,
		}),
	}
end

-- What the strike throws: one ring, wider the rarer it is, and the chips, under the words (ZIndex 5), and the white flash
-- over the picture (9).
function BurstCard.Front(burst: TBurst): { Instance }
	if burst.IsQuiet == true then return {} end

	local share = burst.Picture / PICTURE
	local power = derive(function(): TPower
		return powerOf(burst)
	end)
	local function since(after: number, seconds: number): number
		return if isQuiet(burst) then 0 else Progress(burst.Clock(), burst.StrikeAt() + after, seconds)
	end
	local grown = derive(function(): number
		return since(0, Timing.RING)
	end)
	local pieces: { Instance } = {
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(burst.PictureAt.X, burst.PictureAt.Y),
			Size = function()
				local from = 0.6 * burst.Picture
				local side = math.round(from + (share * power().Rays * 0.95 - from) * Motion.Decelerate(grown()))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return grown() > 0 and grown() < 1
			end,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0, 10) }),
			create("UIStroke")({
				Color = function()
					return burst.Accent():Lerp(Palette.White, 0.45)
				end,
				Thickness = math.max(3, math.round(6 * share)),
				Transparency = grown,
			}),
		}),
		sprite(burst, "Glow", {
			Name = "Flash",
			Size = UDim2.fromOffset(300 * share, 300 * share),
			ImageColor3 = Palette.White,
			ImageTransparency = function()
				if isQuiet(burst) then return 1 end
				return 1 - struck(burst.Clock(), burst.StrikeAt(), Timing.FLASH)
			end,
			ZIndex = 9,
		}),
	}

	local most = if type(burst.Power) == "number" then powerOf(burst).Chips else MOST_CHIPS
	for index = 1, most do
		local chip = THROW[index]
		local flown = derive(function(): number
			if index > power().Chips then return 0 end
			return since(chip.Late, Timing.CHIPS)
		end)
		pieces[#pieces + 1] = create("Frame")({
			Name = "Chip",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				-- Born at the picture's rim, thrown against drag, then falling a little.
				local t = flown()
				local out = 0.34 + 0.66 * (1 - math.exp(-5 * t))
				return UDim2.fromOffset(
					math.round(burst.PictureAt.X + share * chip.X * out),
					math.round(burst.PictureAt.Y + share * (chip.Y * out + 60 * t * t))
				)
			end,
			Size = function()
				local side = math.round(math.max(5, share * chip.Size) * (1 - flown() ^ 3))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundColor3 = function()
				if chip.Color < 0.5 then return burst.Accent():Lerp(Palette.White, 0.25) end
				return if chip.Color < 0.8 then Palette.White else Palette.Gold
			end,
			BorderSizePixel = 0,
			Visible = function()
				return flown() > 0 and flown() < 1
			end,
			ZIndex = 5,
		})
	end
	return pieces
end

-- The picture: falls, lands squashed, pops, then hangs over its light. `content` fills it, `fade` its transparency
-- (ZIndex 8).
function BurstCard.Picture(burst: TBurst, content: (fade: () -> number) -> any): Frame
	local clock = burst.Clock
	local fade = derive(function(): number
		return 1 - Progress(clock(), burst.At(), Timing.FALL_FADE)
	end)
	-- From its landing: struck again while it is up, it pops again and floats on.
	local landed = derive(function(): number
		return clock() - burst.At() - burst.Fall()
	end)

	return BurstCard.Hung(landed, burst.PictureAt, burst.Picture, 8, {
		create("UIScale")({
			Scale = derive(function(): number
				local fallen = Progress(clock(), burst.At(), burst.Fall())
				if fallen < 1 then return Motion.Lerp(Timing.FALL_FROM, Timing.SQUASH, Motion.Accelerate(fallen)) end
				return pop(clock() - burst.StrikeAt())
			end),
		}),
		content(fade),
	})
end

-- An EIcons picture (or a source of one) as a burst's content, dark under it so it stands off the card and its rays.
function BurstCard.Icon(name: string | () -> string?, fade: () -> number): { Instance }
	return {
		Components.Picture(name, {
			Name = "Shadow",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, SHADOW),
			Size = UDim2.fromScale(1, 1),
			ImageColor3 = Color3.new(),
			ImageTransparency = function()
				return Motion.Lerp(0.55, 1, fade())
			end,
		}),
		Components.Picture(name, {
			Name = "Icon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			ImageTransparency = fade,
			ZIndex = 2,
		}),
	}
end

local HEADER_HEIGHT, HEADER_TEXT = 34, 21

-- Px one half of a header takes: its words, a little over (TextFit measures wide), and its height round them.
local function halfWidth(words: string, header: THeader): number
	return math.ceil(
		TextFit.Width(Translate.T(words), header.TextSize or HEADER_TEXT) + (header.Height or HEADER_HEIGHT)
	)
end

-- Px a header is drawn wide, open: a card that must hold it reads this.
function BurstCard.HeaderWidth(header: THeader): number
	return halfWidth(header.Text(), header) + (if header.Kind then halfWidth(header.Kind(), header) else 0)
end

-- A card's header, unrolled along its edge from its left end once the picture has popped, as the card itself is: `opened`
-- 0 to 1 (HeaderOf's, or its owner's). `at` is its left end's middle: put it clear of the picture, and nothing of it is
-- ever over it. Its words stand still as it opens (slid out of a slot, they were cut in mid-air).
function BurstCard.Header(header: THeader, opened: () -> number, at: Vector2, zIndex: number?): Frame
	local height = header.Height or HEADER_HEIGHT
	local textSize = header.TextSize or HEADER_TEXT
	local kind = header.Kind
	-- Each half's width is given, not automatic: the engine draws nothing of an AutomaticSize frame while its middle is
	-- outside its clip, so the plates came after their words.
	local textWidth = derive(function(): number
		return halfWidth(header.Text(), header)
	end)
	local kindWidth = if kind
		then derive(function(): number
			return halfWidth(kind(), header)
		end)
		else nil
	local function width(): number
		return textWidth() + (if kindWidth then kindWidth() else 0)
	end

	return create("Frame")({
		Name = "Header",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(at.X, at.Y),
		Size = function()
			return UDim2.fromOffset(math.round(width() * opened()), height)
		end,
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Visible = function()
			return opened() > 0
		end,
		ZIndex = zIndex or 7,
		(if kind then Components.TagPair else Components.Tag)({
			Accent = header.Accent,
			Text = header.Text,
			Kind = kind,
			IsInk = header.IsInk,
			Height = height,
			TextSize = textSize,
			Width = textWidth,
			KindWidth = kindWidth,
		}),
	})
end

-- How far out a burst's header is.
function BurstCard.HeaderOf(burst: TBurst): () -> number
	return derive(function(): number
		local at = burst.At() + burst.Fall() + Timing.HEADER
		return Motion.Decelerate(Progress(burst.Clock(), at, Timing.HEADER_SECONDS))
	end)
end

-- The heat over a card's whole face as it is struck, `heat` 1 to 0: white cooling through its own colour (white alone
-- fading over the dark face went grey).
function BurstCard.Heat(accent: () -> Color3, heat: () -> number, zIndex: number?): Frame
	return create("Frame")({
		Name = "Heat",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = function()
			return accent():Lerp(Palette.White, heat() ^ 0.7)
		end,
		BorderSizePixel = 0,
		BackgroundTransparency = function()
			return 1 - 0.95 * heat() ^ 0.75
		end,
		Visible = function()
			return heat() > 0
		end,
		ZIndex = zIndex or 6,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
	})
end

-- The light a picture throws along a card's face, `reach` px of it from the left end: for the card's own frame.
function BurstCard.Wash(accent: () -> Color3, reach: number): Frame
	return create("Frame")({
		Name = "WashClip",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 4,
		create("Frame")({
			Name = "Wash",
			Position = UDim2.fromOffset(3, 3),
			Size = UDim2.new(0, math.round(reach), 1, -6),
			BackgroundColor3 = function()
				return accent():Lerp(Palette.White, 0.15)
			end,
			BorderSizePixel = 0,
			create("UIGradient")({
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.35),
					NumberSequenceKeypoint.new(0.45, 0.78),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		}),
	})
end

-- The whole card, for a frame of its Size: its owner places it (adding BurstCard.Dip to its Y).
function BurstCard.Build(card: TCard): { Instance }
	local burst = card.Burst
	local clock, accent = burst.Clock, burst.Accent
	local size = card.Size
	local room = BurstCard.RoomOf(burst.Picture)
	local elapsed = derive(function(): number
		return clock() - burst.At()
	end)
	local leaving = derive(function(): number
		return Progress(elapsed(), card.LeaveAt(), card.LeaveSeconds())
	end)
	-- The fade is even: on the lift's own curve most of it went in the last two frames, and read as a snap.
	local shown = derive(function(): number
		return if elapsed() > 0 then 1 - leaving() else 0
	end)
	local unrolled = derive(function(): number
		return Motion.Decelerate(Progress(elapsed(), burst.Fall(), Timing.UNROLL))
	end)
	local heat = derive(function(): number
		return if isQuiet(burst) then 0 else struck(clock(), burst.StrikeAt(), Timing.HEAT)
	end)
	local isOut = derive(function(): boolean
		return unrolled() > 0
	end)
	-- As far out as the card has come from behind the picture. Its words are a layer of their own over the rays and the
	-- chips, which would streak them.
	local faceSize = derive(function(): UDim2
		local full = if type(size) == "function" then size() else size
		local from = burst.PictureAt.X
		return UDim2.fromOffset(math.round(from + (full.X - from) * unrolled()), full.Y)
	end)
	local whole = if type(size) == "function" then vide.untrack(size) else size

	return Components.FadeGroup(card.Name, shown, {
		Position = UDim2.fromOffset(-room, -room),
		Size = UDim2.new(1, 2 * room, 1, 2 * room),
	}, {
		create("Frame")({
			Name = "Stage",
			Position = function()
				return UDim2.fromOffset(room, room - math.round(Timing.LIFT * Motion.Accelerate(leaving())))
			end,
			Size = UDim2.new(1, -2 * room, 1, -2 * room),
			BackgroundTransparency = 1,
			Components.Card({
				Accent = accent,
				GlowTransparency = function()
					return 0.45 - 0.4 * heat()
				end,
				Tint = 0.16,
				Wide = true,
			}, {
				Name = "Card",
				Size = faceSize,
				Visible = isOut,
				ZIndex = 2,
				BurstCard.Wash(accent, WASH * burst.Picture / PICTURE),
			}),
			create("Frame")({
				Name = "Words",
				Size = faceSize,
				Visible = isOut,
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 6,
				card.Words(function(step: number)
					return BurstCard.Slid(burst, step)
				end),
				Components.Sheen(function(): number
					return Progress(clock(), burst.StrikeAt() + Timing.SHEEN, Timing.SHEEN_SECONDS)
				end, 5, whole.X / whole.Y),
				BurstCard.Heat(accent, heat),
			}),
			BurstCard.Behind(burst),
			BurstCard.Front(burst),
			BurstCard.Picture(burst, card.Content),
			if card.Header then BurstCard.Header(card.Header, BurstCard.HeaderOf(burst), card.HeaderAt) else nil,
			card.Over,
		}),
	})
end

return BurstCard
