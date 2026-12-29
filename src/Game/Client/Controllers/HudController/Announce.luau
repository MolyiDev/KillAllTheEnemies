--!nonstrict
-- The squad's announcement, under the wave plate, drawn in one of two ways.
-- What somebody did (NUKE ALL, HEAL ALL and REVIVE, which they paid for; or came into the run): a BurstCard, its picture
-- slammed down over its light, then who and what. The nuke's counts its kills up as the blast rolls out
-- (EnemiesCore.NUKE_SECONDS). A join is the same card small and at its lowest power: it is news, not a moment.
-- What an event did (a treasure body's on, down with its loot counted up, or gone; the Cursed Totem's; a panel's end): a
-- flat banner in the event's colour. It lands hard (a white face, one ring thrown off it, the glyph punched in), holds
-- while the light runs across it, and leaves by fading and shrinking.
-- An event's banner and its bar are one thing (the user, 2026-12-10): the banner that announces an event flies up into
-- its bar as the bar comes on (FlyIntoBar), and at the event's end the bar flies back down into the banner that says
-- how it ended (FromBar); both flights are drawn here, over the bar (BossBar's EVENT_* times).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local BossBar = require(script.Parent.BossBar)
local EventCard = require(script.Parent.EventCard)
local EventKinds = require(script.Parent.EventKinds)
local EventPanel = require(script.Parent.EventPanel)
local Types = require(script.Parent.Types)
local bannerMoment = require(script.Parent.bannerMoment)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- In px at 1080: how far under the boss strip (or the bar it grew into) the banner stands, its size and its pieces
-- from its left edge. Its width is its words' and counts' own, between WIDTH_LEAST and WIDTH_MOST.
local Layout = table.freeze({
	-- Straight under it (the user, 2026-12-10: the banner and the bar are one thing, so the space between went): the
	-- two sets of brackets (6 px out each) 12 px apart.
	GAP = 24,
	-- Its brackets' 6 px out, kept clear of the countdown's square as the bar's edge is (clearOfSquare).
	BRACKETS = 6,
	HEIGHT = 84,
	-- The least keeps a short banner from looking stubby under its bar; the most keeps its brackets clear of the
	-- ability column on a 4:3 screen, the narrowest (a longer line is cut short). Five digits of Gold and three of Gems
	-- under the longest words come to about 686.
	WIDTH_LEAST = 420,
	WIDTH_MOST = 700,
	-- Room round the banner inside the group that fades it, for its glow and brackets (a CanvasGroup clips).
	MARGIN = 64,
	GLYPH = Vector2.new(50, 42),
	PICTURE_SIZE = 56,
	TEXT_LEFT = 96,
	-- Room past a line's measure: on a small screen a letter is drawn in whole px, and a line measured to the px was
	-- cut short (SHOOT THE...).
	TEXT_SLACK = 1.1,
	-- Between the longer line and the right edge.
	TEXT_RIGHT = 28,
	NAME_TOP = 15,
	NAME_SIZE = 20,
	WORDS_TOP = 39,
	WORDS_SIZE = 30,
})

local Timing = table.freeze({
	-- It arrives a little large and settles, with no overshoot; it leaves a little small. It is never faded in: its
	-- first frame is its white one, and at any less than solid that is a grey one.
	IN = 0.22,
	IN_SCALE = 1.2,
	OUT = 0.28,
	OUT_SCALE = 0.94,
	-- The white the face is born at, and the one ring thrown off the banner: how far it grows, in px.
	FLASH = 0.32,
	RING = 0.5,
	RING_GROWTH = 44,
	-- The glyph is punched in: this large, back to its size a little past it.
	GLYPH = 0.38,
	GLYPH_SCALE = 1.7,
	-- The light across the face, once the banner has settled.
	SHEEN_DELAY = 0.3,
	SHEEN = 0.7,
	-- The count's last number lands with a swell.
	COUNT_PUNCH = 0.28,
	COUNT_PUNCH_SCALE = 0.16,
})

-- The flights between the banner and an event's bar, px at 1080 and seconds (their lengths are BossBar's).
local Morph = table.freeze({
	-- Into the bar: a short dip away from it, squeezed and whitening (the wind-up), then away faster and faster into
	-- the bar (a slam, not a glide). The dip takes this share of the flight, this far.
	DIP = 0.15,
	DIP_PX = 12,
	DIP_SQUEEZE = 0.05,
	-- Its words are gone by this share of the flight.
	WORDS = 0.25,
	-- At its fastest it is this much taller and this much narrower, along its travel.
	STRETCH = 0.5,
	NARROW = 0.14,
	-- Echoes trailing it, each this many seconds behind the one before, this solid.
	ECHO_STEP = 0.028,
	ECHO_SOLID = { 0.4, 0.2 },
	-- On its way out of the bar it draws in to this share of the picture it becomes (EventCard).
	SEAT = Vector2.new(0.8, 0.62),
	-- Its glyph flies apart on a bow to the bar's tag, out by this share of its trip, landing this big.
	BOW = 0.3,
	GLYPH_LANDED = 30,
	-- The landing on the bar: a white strike that squashes, a ring thrown off it, and chips thrown out of its edges.
	STRIKE = 0.32,
	SQUASH = 0.35,
	RING = 0.5,
	RING_REACH = 30,
	CHIPS = 16,
	CHIP_LIFE = 0.65,
	CHIP_DRAG = 7,
	CHIP_GRAVITY = 260,
})

-- A deed's card, in px at 1080 of its top left corner: its picture breaks out over its top edge.
type TBurstLayout = {
	-- How far its top edge stands under the strip or the bar (its picture's top clear of it), and under the countdown's
	-- square (its header is what stands under that; the picture is beside it).
	UnderBar: number,
	UnderSquare: number,
	Height: number,
	-- Its width is its words', between these. The most is the banner's: clear of the items' strip on a 4:3 screen.
	WidthLeast: number,
	WidthMost: number,
	Picture: number,
	PictureAt: Vector2,
	HeaderAt: Vector2,
	-- The words' left end; who did it and what, each by its middle's height and at its size with no count beside them
	-- (Kills.SHARE of it with one); and what is kept clear at the right end.
	WordsX: number,
	NameY: number,
	NameText: number,
	WordsY: number,
	WordsText: number,
	Right: number,
}

local Big: TBurstLayout = table.freeze({
	UnderBar = 32,
	UnderSquare = 10,
	Height = 112,
	WidthLeast = 400,
	WidthMost = 712,
	Picture = 150,
	PictureAt = Vector2.new(74, 51),
	HeaderAt = Vector2.new(154, 1),
	WordsX = 160,
	NameY = 45,
	NameText = 52,
	WordsY = 85,
	WordsText = 32,
	Right = 24,
})

local Small: TBurstLayout = table.freeze({
	UnderBar = 26,
	UnderSquare = 10,
	Height = 66,
	WidthLeast = 220,
	WidthMost = 560,
	Picture = 84,
	PictureAt = Vector2.new(44, 31),
	HeaderAt = Vector2.zero,
	WordsX = 96,
	NameY = 22,
	NameText = 28,
	WordsY = 48,
	WordsText = 22,
	Right = 20,
})

-- The nuke's kills: the biggest thing on its card, a column at its right end.
local Kills = table.freeze({
	SECONDS = EnemiesCore.NUKE_SECONDS,
	LABEL = Translate.Mark("KILLED"),
	TEXT = 74,
	Y = 46,
	LABEL_TEXT = 24,
	LABEL_Y = 93,
	-- Between the words and the column, and how big the words are beside it.
	GAP = 26,
	SHARE = 0.78,
	-- The last number lands white and cools.
	COOL = 0.35,
})

-- A sound strikes on the frame the nuke, the heal and the revive go off: the picture is down with it.
local STRUCK_FALL = 0.05
-- Kept clear between a deed's header and its card's right end, px.
local HEADER_RIGHT = 14

-- A deed's card: its picture, colour, header (nil: none) and words, and how much it throws (an ERarities number).
type TDeed = {
	Icon: string,
	Accent: Color3,
	Header: string?,
	-- The header's word is ink on its colour, not white.
	IsInk: boolean,
	Words: string,
	Power: number,
	-- Its count is the kills.
	IsCounted: boolean,
	Fall: number,
	IsSmall: boolean,
}

local DEEDS: { [string]: TDeed } = table.freeze({
	Nuke = table.freeze({
		Icon = EIcons.Bomb,
		Accent = Palette.Gold,
		Header = Translate.Mark("NUKE ALL"),
		IsInk = true,
		Words = Translate.Mark("NUKED ALL ENEMIES"),
		Power = ERarities.Legendary,
		IsCounted = true,
		Fall = STRUCK_FALL,
		IsSmall = false,
	}),
	Heal = table.freeze({
		Icon = EIcons.Potion,
		Accent = Palette.Green,
		Header = Translate.Mark("HEAL ALL"),
		IsInk = true,
		Words = Translate.Mark("HEALED ALL PLAYERS"),
		Power = ERarities.Legendary,
		IsCounted = false,
		Fall = STRUCK_FALL,
		IsSmall = false,
	}),
	-- The results' REVIVE: the squad back up and the crowd thrown away.
	Revive = table.freeze({
		Icon = EIcons.Revive,
		Accent = Palette.Pink,
		Header = Translate.Mark("REVIVE"),
		IsInk = false,
		Words = Translate.Mark("REVIVED THE SQUAD"),
		Power = ERarities.Legendary,
		IsCounted = false,
		Fall = STRUCK_FALL,
		IsSmall = false,
	}),
	-- A new player's own (NewcomerCore): up again where they fell, once a run.
	FreeRevive = table.freeze({
		Icon = EIcons.Revive,
		Accent = Palette.Green,
		Header = Translate.Mark("FREE REVIVE"),
		IsInk = true,
		Words = Translate.Mark("GETS A SECOND CHANCE"),
		Power = ERarities.Legendary,
		IsCounted = false,
		Fall = STRUCK_FALL,
		IsSmall = false,
	}),
	-- Rescue Bravo's four, whole again (MissionsController.OnReunited).
	Bravo = table.freeze({
		Icon = EIcons.DapUp,
		Accent = Color3.fromRGB(89, 191, 255),
		Header = Translate.Mark("RESCUE BRAVO"),
		IsInk = true,
		Words = Translate.Mark("IS BACK TOGETHER!"),
		Power = ERarities.Mythic,
		IsCounted = false,
		Fall = STRUCK_FALL,
		IsSmall = false,
	}),
	-- Two players' lucky daps, on the blast (GlobalClient/Utils/luckyDap): the Name is both of theirs.
	DapSuper = table.freeze({
		-- The dap's own until its lucky ones' pictures are in EIcons.
		Icon = (EIcons :: any).DapSuper or EIcons.DapUp,
		Accent = Palette.Gold,
		Header = Translate.Mark("SUPER DAP"),
		IsInk = true,
		Words = Translate.Mark("HIT A 1 IN 100 DAP!"),
		Power = ERarities.Legendary,
		IsCounted = false,
		Fall = STRUCK_FALL,
		IsSmall = false,
	}),
	DapMega = table.freeze({
		Icon = (EIcons :: any).DapMega or EIcons.DapUp,
		Accent = Theme.Rarities.Mythic.Accent,
		Header = Translate.Mark("SUPER MEGA INCREDIBLE DAP"),
		IsInk = false,
		Words = Translate.Mark("HIT A 1 IN 1,000 DAP!"),
		Power = ERarities.Mythic,
		IsCounted = false,
		Fall = STRUCK_FALL,
		IsSmall = false,
	}),
	-- A friend came into the run.
	Joined = table.freeze({
		Icon = EIcons.AddFriend,
		Accent = Palette.Green,
		IsInk = true,
		Words = Translate.Mark("JOINED THE SQUAD"),
		Power = ERarities.Common,
		IsCounted = false,
		Fall = BurstCard.Timing.FALL,
		IsSmall = true,
	}),
})

local Announce = {}

-- How long a banner is up, start to gone: the HUD's clock runs that long for it.
Announce.SECONDS = BossBar.BANNER_SECONDS
-- How long the flight into an event's bar and its landing run: the HUD's clock runs that long for it.
Announce.INTO_BAR_SECONDS = BossBar.EVENT_FLIGHT_IN + Morph.CHIP_LIFE

-- An event's bar has just come on (BossBar stamped it): the banner `kind` announcing it, if it is still up and not yet
-- leaving, flies into it now instead of fading. Returns whether it did.
function Announce.FlyIntoBar(state: Types.THudState, kind: string, now: number): boolean
	local announce = state.Announce
	if announce.Kind() ~= kind or announce.FromBar() then return false end
	local age = now - announce.At()
	if age < 0 or age >= Announce.SECONDS - Timing.OUT then return false end
	announce.LeftAt(now)
	return true
end

-- Puts up the banner `kind` born out of an event's fallen bar: the bar holds its word, flies down and opens into it.
-- Returns when the banner lands (its own arrival).
function Announce.FromBar(state: Types.THudState, kind: string, name: string, count: number, now: number): number
	local at = now + BossBar.EVENT_LIFT + BossBar.EVENT_FLIGHT_OUT
	local announce = state.Announce
	announce.Kind(kind)
	announce.Name(name)
	announce.Count(count)
	announce.Second(0)
	announce.At(at)
	announce.LeftAt(-math.huge)
	announce.FromBar(true)
	return at
end

-- One line of the banner's words.
local function line(top: number, size: number, props: { [any]: any }): TextLabel
	return create("TextLabel")({
		Position = UDim2.fromOffset(Layout.TEXT_LEFT, top),
		Size = UDim2.new(1, -Layout.TEXT_LEFT - Layout.TEXT_RIGHT, 0, size),
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextSize = size,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 2,
		-- Translated by the caller, as the banner measured it.
		AutoLocalize = false,
		props,
	})
end

-- ============================== The flights ==============================

-- One chip thrown out of the bar by the banner's landing: where on the bar it leaves from (x a share of its half
-- width, which edge), its speed in px a second, its size and spin, and how far toward white it is lifted.
type TChip = {
	Along: number,
	IsTop: boolean,
	Velocity: Vector2,
	Size: number,
	Spin: number,
	Lift: number,
}

-- A rect drawn this frame: its middle (x from the screen's centre) and size, in px at 1080.
type TRect = { Centre: Vector2, Size: Vector2 }

-- Where a flight is this frame: its panel, how white it is and how much of its colour covers its face, its words'
-- solidity, its glyph and its echoes. nil while nothing flies.
type TFlight = {
	Rect: TRect,
	White: number,
	Tint: number,
	Words: number,
	Glyph: TRect,
	GlyphShown: number,
	Echoes: { TRect? },
	Accent: Color3,
}

-- The banner's panel `t` (0 to 1) of the way into the bar: a dip away from it, then faster and faster into it,
-- stretched along its way as it speeds up. Also returns how far it has gone (0 to 1) and the dip (0 to 1 and back).
local function intoBar(from: TRect, to: TRect, t: number): (TRect, number, number)
	local dip = Motion.Bump(math.clamp(t / Morph.DIP, 0, 1))
	local u = math.clamp((t - Morph.DIP) / (1 - Morph.DIP), 0, 1)
	local k = u ^ 1.5
	local away = (from.Centre - to.Centre).Unit
	local size = from.Size:Lerp(to.Size, k)
	return {
		Centre = from.Centre:Lerp(to.Centre, k) + away * (Morph.DIP_PX * dip),
		Size = Vector2.new(
			size.X * (1 - Morph.NARROW * u) * (1 + 0.6 * Morph.DIP_SQUEEZE * dip),
			size.Y * (1 + Morph.STRETCH * u) * (1 - Morph.DIP_SQUEEZE * dip)
		),
	},
		k,
		dip
end

-- The bar's panel `t` (0 to 1) of the way out to the banner: away at once, gentle onto it, stretched while fast.
local function outOfBar(from: TRect, to: TRect, t: number): (TRect, number)
	local k = Motion.Decelerate(t)
	local speed = (1 - t) * (1 - t)
	local size = from.Size:Lerp(to.Size, k)
	return {
		Centre = from.Centre:Lerp(to.Centre, k),
		Size = Vector2.new(size.X * (1 - Morph.NARROW * speed), size.Y * (1 + Morph.STRETCH * speed)),
	},
		k
end

-- A point `k` of the way along a bow from `from` to `to`, out to the left by BOW of the trip.
local function bowed(from: Vector2, to: Vector2, k: number): Vector2
	local trip = to - from
	local side = Vector2.new(-trip.Y, trip.X).Unit
	if side.X > 0 then side = -side end
	local control = (from + to) / 2 + side * (trip.Magnitude * Morph.BOW)
	local a = from:Lerp(control, k)
	return a:Lerp(control:Lerp(to, k), k)
end

local function place(rect: TRect?): UDim2
	if not rect then return UDim2.new() end
	return UDim2.new(0.5, math.round(rect.Centre.X), 0, math.round(rect.Centre.Y))
end

local function sizeOf(rect: TRect?): UDim2
	if not rect then return UDim2.new() end
	return UDim2.fromOffset(math.round(rect.Size.X), math.round(rect.Size.Y))
end

-- The name line in the player's language: a body's or an event's, in its kind's sentence when it has one.
local function nameText(look: EventKinds.TKind, name: string): string
	local words = Translate.T(string.upper(name))
	return if look.Named then Translate.F(look.Named, { name = words }) else words
end

-- The two flights between the banner and an event's bar, over both. `bannerRect` is where the banner stands (its
-- middle and size), `barDrop` how far the event's bar stands lowered.
local function flights(
	state: Types.THudState,
	kind: () -> EventKinds.TKind,
	bannerRect: () -> TRect,
	barDrop: () -> number,
	seat: () -> (Vector2, number)
): Frame
	local announce = state.Announce
	-- Derived, so the chips' many bindings share one rect a frame.
	local barRect = derive(function(): TRect
		local corner = BossBar.FILL_CORNER
		local size = BossBar.FILL_SIZE
		return {
			Centre = Vector2.new(corner.X + size.X / 2, BossBar.TOP + barDrop() + corner.Y + size.Y / 2),
			Size = size,
		}
	end)
	local tagMiddle = function(): Vector2
		return BossBar.TAG_MIDDLE + Vector2.new(0, BossBar.TOP + barDrop())
	end
	local glyphOf = function(rect: TRect, scale: number): Vector2
		return rect.Centre + (Layout.GLYPH - rect.Size / scale / 2) * scale
	end

	-- Seconds since the banner landed in the bar (its stamps read before the clock, so a banner at rest reads none).
	local landedAge = derive(function(): number?
		local leftAt = announce.LeftAt()
		if leftAt < announce.At() then return nil end
		local age = state.Now() - leftAt - BossBar.EVENT_FLIGHT_IN
		return if age >= 0 and age < Morph.CHIP_LIFE then age else nil
	end)

	local flight = derive(function(): TFlight?
		local leftAt, at, isFromBar = announce.LeftAt(), announce.At(), announce.FromBar()
		local isInto = leftAt >= at
		if not isInto and not isFromBar then return nil end
		local now = state.Now()
		local seconds = if isInto then BossBar.EVENT_FLIGHT_IN else BossBar.EVENT_FLIGHT_OUT
		local startedAt = if isInto then leftAt else at - seconds
		local t = (now - startedAt) / seconds
		if t < 0 or t >= 1 then return nil end

		local look = kind()
		local bar = barRect()
		local banner = bannerRect()
		-- Out, it is how the event went: the bar draws in on the place of its picture and is it (EventCard).
		local side = 0
		if not isInto then
			local middle, pictureSide = seat()
			side = pictureSide
			banner = { Centre = middle, Size = Vector2.new(side * Morph.SEAT.X, side * Morph.SEAT.Y) }
		end
		local echoes = table.create(#Morph.ECHO_SOLID)
		for index in Morph.ECHO_SOLID do
			local behind = t - index * Morph.ECHO_STEP / seconds
			if behind <= 0 then continue end
			echoes[index] = if isInto then (intoBar(banner, bar, behind)) else (outOfBar(bar, banner, behind))
		end
		if isInto then
			local rect, k, dip = intoBar(banner, bar, t)
			local glyphSize = Lerp(Layout.PICTURE_SIZE, Morph.GLYPH_LANDED, k) * (1 + 0.25 * dip)
			return {
				Rect = rect,
				White = 0.5 * dip + 0.6 * k * k,
				Tint = 0.9 * k ^ 0.6,
				Words = 1 - math.clamp(t / Morph.WORDS, 0, 1),
				Glyph = {
					Centre = bowed(glyphOf(banner, 1), tagMiddle(), k),
					Size = Vector2.new(glyphSize, glyphSize),
				},
				GlyphShown = 1 - math.clamp((k - 0.8) / 0.2, 0, 1),
				Echoes = echoes,
				Accent = look.Accent,
			}
		end

		local rect, k = outOfBar(bar, banner, t)
		local glyphSize = Lerp(Morph.GLYPH_LANDED, side * Morph.SEAT.X, k * k)
		return {
			Rect = rect,
			White = math.max(0.5 * (1 - math.clamp(t / 0.3, 0, 1)), 0.95 * t * t * t),
			Tint = 0.9,
			Words = 0,
			Glyph = { Centre = bowed(tagMiddle(), banner.Centre, k), Size = Vector2.new(glyphSize, glyphSize) },
			GlyphShown = 1,
			Echoes = echoes,
			Accent = look.Accent,
		}
	end)

	-- Derived: the flight changes every frame, its colour never mid-flight.
	local accent = derive(function(): Color3
		local now = flight()
		return if now then now.Accent else kind().Accent
	end)

	local echoes = {}
	for index, solid in Morph.ECHO_SOLID do
		echoes[index] = create("Frame")({
			Name = "Echo" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			ZIndex = 2,
			BackgroundColor3 = accent,
			BackgroundTransparency = 1 - solid,
			Visible = function()
				local now = flight()
				return now ~= nil and now.Echoes[index] ~= nil
			end,
			Position = function()
				local now = flight()
				return place(if now then now.Echoes[index] else nil)
			end,
			Size = function()
				local now = flight()
				return sizeOf(if now then now.Echoes[index] else nil)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
		})
	end

	local function words(top: number, size: number, color: () -> Color3, text: () -> string): TextLabel
		return create("TextLabel")({
			Position = UDim2.fromOffset(Layout.TEXT_LEFT, top),
			Size = function()
				return UDim2.fromOffset(bannerRect().Size.X - Layout.TEXT_LEFT - Layout.TEXT_RIGHT, size)
			end,
			BackgroundTransparency = 1,
			FontFace = Font.Display,
			TextSize = size,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 7,
			TextColor3 = color,
			-- Translated by the caller, as the banner measured it.
			AutoLocalize = false,
			Text = text,
			TextTransparency = function()
				local now = flight()
				return if now then 1 - now.Words else 1
			end,
		})
	end

	-- Chips thrown out of the bar's edges by the landing: the same throw every landing, evenly along the bar and
	-- jittered so it has no gaps and no pattern (UI.md 5j, Bursts).
	local random = Random.new(41)
	local chips = table.create(Morph.CHIPS)
	for index = 1, Morph.CHIPS do
		local isTop = index % 2 == 1
		local spread = math.rad(random:NextNumber(-38, 38))
		local speed = random:NextNumber(320, 700)
		local chip: TChip = {
			Along = ((index - 0.5) / Morph.CHIPS * 2 - 1) * 0.92 + random:NextNumber(-0.04, 0.04),
			IsTop = isTop,
			Velocity = Vector2.new(math.sin(spread), if isTop then -math.cos(spread) else math.cos(spread)) * speed,
			Size = random:NextNumber(6, 11),
			Spin = random:NextNumber(-900, 900),
			Lift = random:NextNumber(0.15, 0.7),
		}
		chips[index] = create("Frame")({
			Name = "Chip",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			ZIndex = 5,
			BackgroundColor3 = function()
				return accent():Lerp(Palette.White, chip.Lift)
			end,
			Visible = function()
				return landedAge() ~= nil
			end,
			Position = function()
				local age = landedAge()
				if not age then return UDim2.new() end
				local bar = barRect()
				local origin = bar.Centre
					+ Vector2.new(chip.Along * bar.Size.X / 2, (if chip.IsTop then -1 else 1) * bar.Size.Y / 2)
				local flown = chip.Velocity * ((1 - math.exp(-Morph.CHIP_DRAG * age)) / Morph.CHIP_DRAG)
				local at = origin + flown + Vector2.new(0, 0.5 * Morph.CHIP_GRAVITY * age * age)
				return UDim2.new(0.5, math.round(at.X), 0, math.round(at.Y))
			end,
			Size = function()
				local age = landedAge() or 0
				local born = Motion.OutBack(math.clamp(age / 0.08, 0, 1))
				local side = math.max(math.round(chip.Size * born * (1 - 0.5 * age / Morph.CHIP_LIFE)), 1)
				return UDim2.fromOffset(side, side)
			end,
			Rotation = function()
				local age = landedAge() or 0
				return chip.Spin * (1 - math.exp(-2 * age)) / 2
			end,
			BackgroundTransparency = function()
				local age = landedAge() or 0
				return math.clamp((age / Morph.CHIP_LIFE - 0.6) / 0.4, 0, 1)
			end,
		})
	end

	return create("Frame")({
		Name = "Flights",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 7,
		echoes,
		Components.Panel({ Stroke = accent, Glow = accent, GlowTransparency = 0.45, HasInsetLine = false }, {
			Name = "Flying",
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 3,
			ClipsDescendants = true,
			Visible = function()
				return flight() ~= nil
			end,
			Position = function()
				local now = flight()
				return place(if now then now.Rect else nil)
			end,
			Size = function()
				local now = flight()
				return sizeOf(if now then now.Rect else nil)
			end,
			words(Layout.NAME_TOP, Layout.NAME_SIZE, accent, function()
				return nameText(kind(), announce.Name())
			end),
			words(Layout.WORDS_TOP, Layout.WORDS_SIZE, function()
				return Palette.White
			end, function()
				return Translate.T(kind().Words)
			end),
			create("Frame")({
				Name = "Tint",
				Size = UDim2.fromScale(1, 1),
				BorderSizePixel = 0,
				ZIndex = 8,
				BackgroundColor3 = accent,
				BackgroundTransparency = function()
					local now = flight()
					return if now then 1 - now.Tint else 1
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
			create("Frame")({
				Name = "White",
				Size = UDim2.fromScale(1, 1),
				BorderSizePixel = 0,
				ZIndex = 9,
				BackgroundColor3 = Palette.White,
				BackgroundTransparency = function()
					local now = flight()
					return if now then 1 - now.White else 1
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
		}),
		-- The landing: the bar struck white past its edges, and a ring thrown off it.
		create("Frame")({
			Name = "Strike",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			ZIndex = 4,
			BackgroundColor3 = Palette.White,
			Visible = function()
				return landedAge() ~= nil
			end,
			Position = function()
				return place(barRect())
			end,
			Size = function()
				local age = landedAge() or Morph.STRIKE
				local k = Motion.Fade(age, 0, Morph.STRIKE)
				local size = barRect().Size
				return UDim2.fromOffset(math.round(size.X + 16 * k), math.round(size.Y * (1 + Morph.SQUASH * k)))
			end,
			BackgroundTransparency = function()
				local k = Motion.Fade(landedAge() or Morph.STRIKE, 0, Morph.STRIKE)
				return 1 - 0.9 * k * k
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
		}),
		create("Frame")({
			Name = "LandRing",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 1,
			Visible = function()
				return landedAge() ~= nil
			end,
			Position = function()
				return place(barRect())
			end,
			Size = function()
				local p = Progress(landedAge() or Morph.RING, 0, Morph.RING)
				local grown = math.round(Morph.RING_REACH * Motion.Out(p))
				local size = barRect().Size
				return UDim2.fromOffset(size.X + 2 * grown, size.Y + 2 * grown)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({
				Thickness = 2,
				Color = accent,
				Transparency = function()
					return 1 - 0.85 * Motion.Fade(landedAge() or Morph.RING, 0, Morph.RING)
				end,
			}),
		}),
		chips,
		Components.Picture(function()
			return kind().Icon
		end, {
			Name = "Glyph",
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 6,
			Visible = function()
				return flight() ~= nil
			end,
			Position = function()
				local now = flight()
				return place(if now then now.Glyph else nil)
			end,
			Size = function()
				local now = flight()
				return Components.PictureBox(if now then math.round(now.Glyph.Size.X) else 0)
			end,
			ImageTransparency = function()
				local now = flight()
				return if now then 1 - now.GlyphShown else 1
			end,
		}),
	})
end

-- One of the two sizes of a deed's card, hidden while the other or an event's banner is up. `barBottom` and
-- `clearOfSquare` are Announce.Build's. Returns it, and its bottom edge while it stands, 0 otherwise.
local function deedCard(
	state: Types.THudState,
	layout: TBurstLayout,
	isSmall: boolean,
	barBottom: () -> number,
	clearOfSquare: () -> number
): (() -> any, () -> number)
	local announce = state.Announce
	-- The last deed of this size stays drawn while something else is up.
	local last: TDeed = if isSmall then DEEDS.Joined else DEEDS.Nuke
	local moment = bannerMoment(state, function(kind: string): boolean
		local own = DEEDS[kind]
		return own ~= nil and own.IsSmall == isSmall
	end)
	local isMine, clock, at, elapsed, isStanding =
		moment.IsMine, moment.Clock, moment.At, moment.Elapsed, moment.IsStanding
	local deed = derive(function(): TDeed
		if isMine() then last = DEEDS[announce.Kind()] or last end
		return last
	end)
	local accent = function(): Color3
		return deed().Accent
	end
	local fall = function(): number
		return deed().Fall
	end
	local isInk = function(): boolean
		return deed().IsInk
	end

	-- A player's name as it is, never translated.
	local name = derive(function(): string
		return if isMine() then string.upper(announce.Name()) else ""
	end)
	local words = derive(function(): string
		return Translate.T(deed().Words)
	end)
	local isCounted = derive(function(): boolean
		return deed().IsCounted
	end)
	local killsWidth = derive(function(): number
		if not isCounted() then return 0 end
		-- Every number it counts up through has at most its digits.
		local number = TextFit.Width(string.rep("0", #tostring(announce.Count())), Kills.TEXT)
		local widest =
			math.max(number * (1 + Timing.COUNT_PUNCH_SCALE), TextFit.Width(Translate.T(Kills.LABEL), Kills.LABEL_TEXT))
		return math.ceil(widest)
	end)
	-- What the words cannot have: their left end, the kills and the right end.
	local taken = derive(function(): number
		local kills = killsWidth()
		return layout.WordsX + layout.Right + (if kills > 0 then kills + Kills.GAP else 0)
	end)
	local share = function(): number
		return if isCounted() then Kills.SHARE else 1
	end
	local width = derive(function(): number
		local widest = share()
			* math.max(TextFit.Width(name(), layout.NameText), TextFit.Width(words(), layout.WordsText))
		-- A long header ends on the card, never past its corner.
		local header = deed().Header
		local headed = if header
			then layout.HeaderAt.X + BurstCard.HeaderWidth({
				Text = function(): string
					return header
				end,
				IsInk = isInk,
				Accent = accent,
			}) + HEADER_RIGHT
			else 0
		return math.clamp(math.max(taken() + math.ceil(widest), headed), layout.WidthLeast, layout.WidthMost)
	end)
	local wordsRoom = derive(function(): number
		return width() - taken()
	end)

	local burst: BurstCard.TBurst = {
		Clock = clock,
		At = at,
		Fall = fall,
		StrikeAt = derive(function(): number
			return at() + fall()
		end),
		Accent = accent,
		Power = if isSmall
			then DEEDS.Joined.Power
			else function(): number
				return deed().Power
			end,
		Picture = layout.Picture,
		PictureAt = layout.PictureAt,
	}
	local top = derive(function(): number
		return math.round(math.max(barBottom() + layout.UnderBar, clearOfSquare() + layout.UnderSquare))
	end)

	local function kills(slid: (step: number) -> (() -> number, () -> number)): Frame
		local slide, fade = slid(0)
		local landed = derive(function(): number
			return Progress(elapsed(), Kills.SECONDS, Timing.COUNT_PUNCH)
		end)
		-- In tenths, as every lettered word cools: each step repaints the letters' gradients.
		local hot = derive(function(): number
			if elapsed() < Kills.SECONDS then return 0 end
			return math.ceil(Motion.Fade(elapsed(), Kills.SECONDS, Kills.COOL) * 10) / 10
		end)
		return create("Frame")({
			Name = "Kills",
			AnchorPoint = Vector2.new(1, 0),
			Position = function()
				return UDim2.fromOffset(width() - layout.Right + slide(), 0)
			end,
			Size = function()
				return UDim2.new(0, killsWidth(), 1, 0)
			end,
			BackgroundTransparency = 1,
			Visible = isCounted,
			ZIndex = 4,
			Lettered.Words({
				Name = "Count",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, Kills.Y),
				Size = Kills.TEXT,
				Color = function(): Color3
					return accent():Lerp(Palette.White, hot())
				end,
				IsVerbatim = true,
				TextTransparency = fade,
				Text = derive(function(): string
					return tostring(math.round(announce.Count() * Motion.Out(Progress(elapsed(), 0, Kills.SECONDS))))
				end),
				create("UIScale")({
					Scale = function()
						return 1 + Timing.COUNT_PUNCH_SCALE * Motion.Bump(landed())
					end,
				}),
			}),
			create("TextLabel")({
				Name = "Label",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, Kills.LABEL_Y),
				Size = UDim2.new(1, 0, 0, Kills.LABEL_TEXT),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = Kills.LABEL_TEXT,
				TextColor3 = Sentence.Color,
				TextTransparency = fade,
				-- Measured by killsWidth.
				AutoLocalize = false,
				Text = function()
					return Translate.T(Kills.LABEL)
				end,
			}),
		})
	end

	local function build(): Frame
		return create("Frame")({
			Name = if isSmall then "Joined" else "Deed",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = function()
				return UDim2.new(0.5, 0, 0, top() + math.round(BurstCard.Dip(burst)))
			end,
			Size = function()
				return UDim2.fromOffset(width(), layout.Height)
			end,
			BackgroundTransparency = 1,
			ZIndex = 6,
			Visible = isStanding,
			BurstCard.Build({
				Name = "Announce",
				Burst = burst,
				Size = function(): Vector2
					return Vector2.new(width(), layout.Height)
				end,
				LeaveAt = function(): number
					return Announce.SECONDS - Timing.OUT
				end,
				LeaveSeconds = function(): number
					return Timing.OUT
				end,
				HeaderAt = layout.HeaderAt,
				Header = if isSmall
					then nil
					else {
						Text = function(): string
							return deed().Header or ""
						end,
						Accent = accent,
						IsInk = function(): boolean
							return deed().IsInk
						end,
					},
				Content = function(fade: () -> number)
					return BurstCard.Icon(function(): string
						return deed().Icon
					end, fade)
				end,
				Words = function(slid)
					local nameSlide, nameFade = slid(0)
					local wordsSlide, wordsFade = slid(1)
					return {
						-- A long name shrinks to its room about its left middle.
						Lettered.Words({
							Name = "Name",
							AnchorPoint = Vector2.new(0, 0.5),
							Position = function()
								return UDim2.fromOffset(layout.WordsX + nameSlide(), layout.NameY)
							end,
							Size = layout.NameText,
							Color = accent,
							IsVerbatim = true,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextTransparency = nameFade,
							ZIndex = 4,
							Text = name,
							create("UIScale")({
								Scale = function()
									return math.min(
										share(),
										wordsRoom() / math.max(TextFit.Width(name(), layout.NameText), 1)
									)
								end,
							}),
						}),
						create("TextLabel")({
							Name = "Words",
							-- Sentence's look by hand: its Props, nested, would win over the size and the one line set here.
							BackgroundTransparency = 1,
							FontFace = Sentence.Font,
							TextColor3 = Sentence.Color,
							AutoLocalize = false,
							TextXAlignment = Enum.TextXAlignment.Left,
							AnchorPoint = Vector2.new(0, 0.5),
							Position = function()
								return UDim2.fromOffset(layout.WordsX + wordsSlide(), layout.WordsY)
							end,
							Size = function()
								return UDim2.fromOffset(wordsRoom(), layout.WordsText + 4)
							end,
							TextTransparency = wordsFade,
							TextSize = function()
								local fitted = wordsRoom() / math.max(TextFit.Width(words(), layout.WordsText), 1)
								return math.floor(layout.WordsText * math.min(share(), fitted) + 0.01)
							end,
							ZIndex = 4,
							Text = words,
						}),
						if isSmall then nil else kills(slid),
					}
				end,
			}),
		})
	end

	return Kept.Later(build, isMine),
		function(): number
			return if isStanding() then top() + layout.Height + Layout.BRACKETS else 0
		end
end

-- From Wave.Build: `barDrop` is how far an event's bar stands lowered (the flights go to and from it), `barBottom` the
-- boss strip's or bar's bottom edge now and `clearOfSquare` the highest the countdown's square leaves free, so the
-- banner stands straight under the strip and steps down with it, or out of the square's way while a countdown runs.
-- Returns the banner, and its bottom edge (its brackets') while it stands, 0 otherwise.
function Announce.Build(
	state: Types.THudState,
	barDrop: () -> number,
	barBottom: () -> number,
	clearOfSquare: () -> number
): (Frame, () -> number)
	local announce = state.Announce
	local bigCard, bigBottom = deedCard(state, Big, false, barBottom, clearOfSquare)
	local smallCard, smallBottom = deedCard(state, Small, true, barBottom, clearOfSquare)
	local eventCards, eventBottom, eventSeat = EventCard.Build(state, nameText, barBottom, clearOfSquare)
	-- The last kind shown stays drawn while nothing is up, so the banner never changes under its own fade.
	local kind = function()
		return EventKinds[announce.Kind()] or EventKinds.GoldOn
	end
	local accent = function(): Color3
		return kind().Accent
	end
	local isEvents = derive(function(): boolean
		return EventKinds[announce.Kind()] ~= nil
	end)
	-- Seconds since it went up, held at SECONDS once it is gone: the HUD's clock also runs for other pieces (a
	-- prompted item breathes every frame), and held, nothing below is worked out again for them. Below 0 for one still
	-- to be born out of a bar.
	local elapsed = derive(function(): number
		return math.min(state.Now() - announce.At(), Announce.SECONDS)
	end)
	-- It flew into an event's bar: gone at once, the flight carrying its look.
	local hasLeft = derive(function(): boolean
		local leftAt = announce.LeftAt()
		return leftAt >= announce.At() and state.Now() >= leftAt
	end)
	-- 0 gone, 1 up.
	local shown = function(): number
		return 1 - Motion.Accelerate(Progress(elapsed(), Announce.SECONDS - Timing.OUT, Timing.OUT))
	end
	local width = derive(function(): number
		local name = EventPanel.Width(nameText(kind(), announce.Name()), Layout.NAME_SIZE)
		local words = EventPanel.Width(Translate.T(kind().Words), Layout.WORDS_SIZE)
		local fitted = Layout.TEXT_LEFT + math.ceil(math.max(name, words) * Layout.TEXT_SLACK) + Layout.TEXT_RIGHT
		return math.clamp(fitted, Layout.WIDTH_LEAST, Layout.WIDTH_MOST)
	end)
	-- Its middle: straight under the strip or the bar, and under the countdown's square while one runs.
	local centreY = function(): number
		return math.round(math.max(barBottom() + Layout.GAP, clearOfSquare() + Layout.BRACKETS) + Layout.HEIGHT / 2)
	end
	-- Where it stands, for its flights. One that flew into the bar flies from where it last stood: the bar grows down
	-- over that place as it flies.
	local leftFromY = centreY()
	local bannerRect = function(): TRect
		local y = if announce.LeftAt() >= announce.At() then leftFromY else centreY()
		return { Centre = Vector2.new(0, y), Size = Vector2.new(width(), Layout.HEIGHT) }
	end

	local function isStanding(): boolean
		local t = elapsed()
		return isEvents() and not EventCard.Owns(announce.Kind()) and t >= 0 and t < Announce.SECONDS and not hasLeft()
	end
	local function bottom(): number
		if isStanding() then return centreY() + Layout.HEIGHT / 2 + Layout.BRACKETS end
		return math.max(bigBottom(), smallBottom(), eventBottom())
	end

	local function openingBanner(): Frame
		return create("Frame")({
			Name = "Announce",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local y = centreY()
				if not hasLeft() then leftFromY = y end
				return UDim2.new(0.5, 0, 0, y)
			end,
			Size = function()
				return UDim2.fromOffset(width(), Layout.HEIGHT)
			end,
			BackgroundTransparency = 1,
			ZIndex = 6,
			Visible = isStanding,
			create("UIScale")({
				Scale = function()
					local t = elapsed()
					local arriving = Lerp(Timing.IN_SCALE, 1, Motion.Decelerate(Progress(t, 0, Timing.IN)))
					local leaving = Lerp(
						1,
						Timing.OUT_SCALE,
						Motion.Accelerate(Progress(t, Announce.SECONDS - Timing.OUT, Timing.OUT))
					)
					return arriving * leaving
				end,
			}),
			-- One ring: the banner's outline thrown off it as it lands, growing by pixels and thinning out.
			create("Frame")({
				Name = "Ring",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				Size = function()
					local grown = math.round(Timing.RING_GROWTH * Motion.Out(Progress(elapsed(), 0, Timing.RING)))
					return UDim2.new(1, grown * 2, 1, grown * 2)
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
				create("UIStroke")({
					Thickness = 2,
					Color = accent,
					Transparency = function()
						return 1 - 0.9 * Motion.Fade(elapsed(), 0, Timing.RING)
					end,
				}),
			}),
			create("CanvasGroup")({
				Name = "Banner",
				Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
				Size = UDim2.new(1, Layout.MARGIN * 2, 1, Layout.MARGIN * 2),
				BackgroundTransparency = 1,
				GroupTransparency = function()
					return 1 - shown()
				end,
				Components.Panel({
					Stroke = accent,
					Glow = accent,
					GlowTransparency = 0.45,
					Brackets = true,
					-- No banner draws the line inset round the face (the user's, 2026-12-10 and 2026-12-16).
					HasInsetLine = false,
				}, {
					Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
					Size = UDim2.new(1, -Layout.MARGIN * 2, 1, -Layout.MARGIN * 2),
					Components.Picture(function()
						return kind().Icon
					end, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromOffset(Layout.GLYPH.X, Layout.GLYPH.Y),
						Size = Components.PictureBox(Layout.PICTURE_SIZE),
						ZIndex = 2,
						create("UIScale")({
							Scale = function()
								return Lerp(Timing.GLYPH_SCALE, 1, Motion.OutBack(Progress(elapsed(), 0, Timing.GLYPH)))
							end,
						}),
					}),
					line(Layout.NAME_TOP, Layout.NAME_SIZE, {
						TextColor3 = accent,
						Text = function()
							return nameText(kind(), announce.Name())
						end,
					}),
					line(Layout.WORDS_TOP, Layout.WORDS_SIZE, {
						TextColor3 = Palette.White,
						Text = function()
							return Translate.T(kind().Words)
						end,
					}),
					-- Born white: the banner's own first frame is its brightest.
					create("Frame")({
						Name = "Flash",
						Size = UDim2.fromScale(1, 1),
						BackgroundColor3 = Palette.White,
						BorderSizePixel = 0,
						ZIndex = 4,
						BackgroundTransparency = function()
							local left = Motion.Fade(elapsed(), 0, Timing.FLASH)
							return 1 - 0.95 * left * left
						end,
						create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
					}),
					create("Frame")({
						Name = "SheenWindow",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						ClipsDescendants = true,
						ZIndex = 3,
						Components.Sheen(function()
							return Progress(elapsed(), Timing.SHEEN_DELAY, Timing.SHEEN)
						end, 3),
					}),
				}),
			}),
		})
	end

	return create("Frame")({
		Name = "Announcements",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Kept.Later(openingBanner, isEvents),
		bigCard,
		smallCard,
		eventCards,
		Kept.Later(function()
			return flights(state, kind, bannerRect, barDrop, eventSeat)
		end, isEvents),
	}),
		bottom
end

return Announce
