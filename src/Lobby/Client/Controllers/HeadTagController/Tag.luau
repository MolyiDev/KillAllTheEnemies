--!nonstrict
-- One head tag with nothing behind it, so the world shows round it and the title has the room (the user's pick of four
-- mock-ups, 2026-12-13): the title worn on top, under it the class's shield, the username, an owner's or a YouTuber's
-- mark, VIP's slab and a donor's bill in one row, and under that the level, the kills and the best wave reached (the
-- leaderboards' marks for each), all lined in ink. The title moves on its own clock, which the controller writes while
-- the tag is near and drawn (TitleText); every gesture runs on the tag's own clock (UiClock.Motion), written only while
-- one plays, so a tag at rest costs nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TextSizeBoost = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextSizeBoost)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local DonationsCore = require(ReplicatedStorage.GlobalShared.Core.DonationsCore)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local NameMarksCore = require(ReplicatedStorage.GlobalShared.Core.NameMarksCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Decelerate = Motion.Decelerate
local Accelerate = Motion.Accelerate
local Out = Motion.Out

-- What a tag shows of a player, from Profile.Public.
export type TPublic = {
	Level: number,
	ClassId: number,
	-- Every monster they have killed, and the highest wave they have reached on any map.
	Kills: number,
	BestWave: number,
	-- Not on the tag: the player list (PlayerListController) reads it off the same figures.
	Gems: number,
	-- The title worn (TitlesCore's Id), 0 for none.
	Title: number,
}

export type TTag = {
	Frame: Frame,
	-- Deals the tag in, as it appears: `isFirst` counts its figures up from nothing as well.
	Arrive: (isFirst: boolean) -> (),
	-- The light crosses the class's shield (and VIP), as it does every few seconds at rest.
	Sweep: () -> (),
}

-- In px of the tag's box (BOX), from its top left. Sizes as the reference's: the class's mark a name and a half tall,
-- the figures as big as the name.
local Layout = table.freeze({
	BOX = Vector2.new(640, 270),
	-- The title's middle, its size (TitleText's, before its rarity's), the widest it is drawn.
	TITLE_Y = 44,
	TITLE_TEXT = 60,
	TITLE_WIDTH = 580,
	-- The row of the class's shield, the name and VIP, centred: its middle, the shield, the gaps, the name's size and
	-- the widest it is drawn (shrunk to fit past it).
	ROW_Y = 128,
	CLASS = 78,
	ROW_GAP = 14,
	NAME_TEXT = 46,
	NAME_WIDTH = 400,
	-- VIP's slab after the name, near the name's height so it reads as much a part of the row.
	TAG_HEIGHT = 46,
	TAG_TEXT = 28,
	TAG_TRACKING = 2,
	TAG_PADDING = 14,
	-- An owner's or a YouTuber's mark, straight after the name, lined in ink; the name gives up its room when long.
	MARK = 56,
	-- A donor's bill (their tier's picture) after VIP, lined in ink as the figures' marks are, a little taller than the
	-- name so the notes read.
	DONOR = 58,
	DONOR_LETTERS = 40,
	-- The figures' row: each in a slot of its own (its middle STAT_STEP from the next), its mark then its number.
	STATS_Y = 218,
	STAT_STEP = 196,
	STAT_SLOT = Vector2.new(186, 56),
	STAT_TEXT = 40,
	STAT_ICON = 52,
	STAT_GAP = 8,
	-- LEVEL UP, dropped onto the title (which dims under it).
	BANNER_SIZE = Vector2.new(184, 36),
	BANNER_TEXT = 22,
	BANNER_TRACKING = 2,
})

local Timing = table.freeze({
	-- Dealt in as every screen's content is (ScreenMotion): the shield lands and flashes, the name slides in from the
	-- left, the title stamps down, the figures one after another left to right counting up, then the light crosses the
	-- shield.
	CLASS_AT = 0.04,
	NAME_AT = 0.1,
	TAG_AT = 0.16,
	TITLE_AT = 0.13,
	STATS_AT = 0.22,
	STAT_STEP = 0.06,
	GROW = ScreenMotion.Timing.DEAL,
	LANDING_FLASH = 0.45,
	SHEEN_AT = 0.42,
	SHEEN = ScreenMotion.Timing.SHEEN,
	-- VIP's light crosses it this long after the shield's.
	VIP_SHEEN_LAG = 0.22,
	-- A figure that changes rolls from its old value onto its new one.
	ROLL = 0.6,
	-- A punch: it swells to PUNCH over the first POP_RISE of POP, then settles with no wobble.
	POP = 0.42,
	POP_RISE = 0.14,
	PUNCH = 0.2,
	FLASH = 0.5,
	-- One echo off what changed: the shield's own shape, a ring off the bill (UI.md, "One ring").
	RING = 0.6,
	RING_REACH = 30,
	-- The level gained: motes off its figure, the light across the shield, and LEVEL UP dropped onto the title,
	-- held, then lifted away as every piece leaves.
	MOTES = 0.85,
	MOTE_FALL = 16,
	BANNER_AT = 0.06,
	BANNER_IN = 0.32,
	BANNER_HOLD = 1.6,
	BANNER_OUT = ScreenMotion.Timing.OUT,
	BANNER_DROP = ScreenMotion.Timing.PIECE_DROP,
	BANNER_LIFT = ScreenMotion.Timing.LIFT,
	BANNER_SHEEN_AT = 0.3,
	-- The title: one put on stamps down from TITLE_FROM, lit white and punched as it lands; one taken off fades in
	-- TITLE_OUT; LEVEL UP over it dims it this much.
	TITLE_STAMP = 0.16,
	TITLE_FROM = 1.5,
	-- In by this share of the stamp.
	TITLE_FADE = 0.4,
	TITLE_LIT = 0.6,
	TITLE_OUT = 0.25,
	TITLE_UNDER_BANNER = 0.85,
	-- How long after a gesture's stamp its clock still runs.
	LEVEL_UP = 2.4,
	ARRIVAL = 1.2,
	TITLE = 0.9,
})

-- How see-through VIP's slab's glow is.
local SLAB_GLOW = 0.62

type TMote = { Direction: Vector2, Start: Vector2, Reach: number, Size: number, Delay: number }

-- The burst a level throws off its figure: the same picture every time. Each starts outside the slot and leaves along
-- the line from its middle, falling a little as it slows.
local MOTES: { TMote } = table.create(14)
do
	local random = Random.new(41)
	local half = Layout.STAT_SLOT / 2
	for index = 1, 14 do
		local angle = (index + random:NextNumber(-0.35, 0.35)) / 14 * 2 * math.pi
		local direction = Vector2.new(math.cos(angle), math.sin(angle))
		local toEdge =
			math.min(half.X / math.max(math.abs(direction.X), 1e-3), half.Y / math.max(math.abs(direction.Y), 1e-3))
		MOTES[index] = table.freeze({
			Direction = direction,
			Start = direction * (toEdge * 0.6 + 8),
			Reach = random:NextNumber(36, 70),
			Size = random:NextInteger(4, 7),
			Delay = random:NextNumber(0, 0.06),
		})
	end

	table.freeze(MOTES)
end

local Tag = {}

-- The tag's whole box in px: what the billboard's UIScale fits into it.
Tag.BOX = Layout.BOX
-- How far down the box its lowest piece (the figures) reaches, in px: the billboard stands that clear of the head.
Tag.FOOT = Layout.STATS_Y + Layout.STAT_SLOT.Y / 2

-- Each word's width as Components.Tracked draws it on a slab, in design px: measured once a word for every tag.
local wordWidths: { [string]: vide.Source<number> } = {}

local function wordWidth(word: string): vide.Source<number>
	local width = wordWidths[word]
	if width then return width end
	-- Near enough to draw with until the measure is back.
	width = source(math.ceil(utf8.len(word) * Layout.TAG_TEXT * 0.78))
	wordWidths[word] = width
	task.spawn(function()
		local params = Instance.new("GetTextBoundsParams")
		params.Font = Font.Display
		params.Size = math.max(1, Layout.TAG_TEXT - TextSizeBoost())
		local sum = 0
		local count = 0
		-- Tracked lays each letter out alone, so each is measured alone.
		for _, code in utf8.codes(word) do
			params.Text = utf8.char(code)
			local isMeasured, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
			if not isMeasured then
				params:Destroy()
				return
			end
			sum += bounds.X
			count += 1
		end
		params:Destroy()
		width(math.ceil(sum + Layout.TAG_TRACKING * math.max(count - 1, 0)))
	end)
	return width
end

-- Each name's width in Font.Display at a size, in design px: measured once for every tag.
local textWidths: { [string]: vide.Source<number> } = {}

local function measured(text: string, size: number): vide.Source<number>
	local key = `{size}:{text}`
	local width = textWidths[key]
	if width then return width end
	-- Near enough to draw with until the measure is back.
	width = source(math.ceil((utf8.len(text) or #text) * size * 0.72))
	textWidths[key] = width
	task.spawn(function()
		local params = Instance.new("GetTextBoundsParams")
		params.Font = Font.Display
		params.Size = math.max(1, size - TextSizeBoost())
		params.Text = text
		local isMeasured, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
		params:Destroy()
		if isMeasured then width(math.ceil(bounds.X) + 2) end
	end)
	return width
end

-- 0 to 1 and back: swells fast, then settles onto nothing with no wobble.
local function pop(t: number): number
	if t <= 0 or t >= 1 then return 0 end
	if t < Timing.POP_RISE then return Out(t / Timing.POP_RISE) end
	local fall = (t - Timing.POP_RISE) / (1 - Timing.POP_RISE)
	return (1 - fall) * (1 - fall)
end

-- 1 at its stamp, falling away fast.
local function flashed(t: number): number
	if t <= 0 or t >= 1 then return 0 end
	return (1 - t) * (1 - t)
end

-- A picture's white twin over it (build.py's WHITE pictures), `strength` 0 to 1: what lights a picture that has no
-- plate to flash. `extras` go on its label.
local function twin(name: string, picture: () -> string?, strength: () -> number, extras: { [any]: any }): ImageLabel
	return Components.Picture(picture, {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Visible = derive(function(): boolean
			return strength() > 0.01
		end),
		ImageTransparency = function()
			return 1 - strength()
		end,
		extras,
	})
end

-- One outline growing off a square piece `side` px wide, from its middle, as `t` runs 0 to 1, fading as it goes.
local function ring(t: () -> number, side: number, color: Color3): Frame
	return create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Visible = derive(function(): boolean
			local at = t()
			return at > 0 and at < 1
		end),
		Size = function()
			local grown = side + 2 * math.round(Timing.RING_REACH * Out(t()))
			return UDim2.fromOffset(grown, grown)
		end,
		-- One corner however far it has grown: a corner growing with the ring read as a rounder shape than the piece
		-- (the user, 2026-12-01).
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
		create("UIStroke")({
			Thickness = 2,
			Color = color,
			Transparency = function()
				local left = 1 - t()
				return 1 - 0.85 * left * left
			end,
		}),
	})
end

-- VIP's gold slab, as wide as its word: grown in from its middle by `grown` (0 to 1), `sheen` its light's travel.
local function vipSlab(grown: () -> number, sheen: () -> number, isShown: () -> boolean): Frame
	return create("Frame")({
		Name = "VipTag",
		Size = function()
			return UDim2.fromOffset(wordWidth("VIP")() + 2 * Layout.TAG_PADDING, Layout.TAG_HEIGHT)
		end,
		BackgroundTransparency = 1,
		Visible = isShown,
		ZIndex = 3,
		-- The slab hangs off a pin at the holder's middle, so it grows from there.
		create("Frame")({
			Name = "Middle",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = grown }),
			Components.Slab({ Kind = "Gold", GlowTransparency = SLAB_GLOW }, {
				Name = "Slab",
				Size = UDim2.fromScale(1, 1),
				Components.Sheen(sheen, 5),
				Lettered.Tracked({
					Text = "VIP",
					Size = Layout.TAG_TEXT,
					Tracking = Layout.TAG_TRACKING,
					Color = Components.SlabColor("Gold"),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ZIndex = 4,
				}),
			}),
		}),
	})
end

-- A number short enough for its slot: 9,999 in full, then 48.2K, 1.25M.
local function short(value: number): string
	if value < 10000 then return Components.Commas(value) end
	if value < 1000000 then
		local thousands = math.floor(value / 100) / 10
		return `{if thousands >= 100 then math.floor(thousands) else thousands}K`
	end
	local millions = math.floor(value / 10000) / 100
	return `{millions}M`
end

type TStat = {
	-- 1 to 3, left to right.
	Index: number,
	Picture: string,
	Color: Color3,
	Text: () -> string,
	-- Scales it in, 0 to 1.
	Grown: () -> number,
	-- The tag's clock and when the figure last changed: its number slams in, cooling from white.
	Clock: () -> number,
	ChangedAt: () -> number,
}

-- A figure under the name: its mark and its number lettered in its colour, standing in the air, centred in its slot.
local function stat(spec: TStat): Frame
	local slot = Layout.STAT_SLOT
	local grown = spec.Grown
	return create("Frame")({
		Name = spec.Picture,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.BOX.X / 2 + (spec.Index - 2) * Layout.STAT_STEP, Layout.STATS_Y),
		Size = UDim2.fromOffset(slot.X, slot.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		create("UIScale")({
			Scale = function()
				return math.max(grown(), 0.01)
			end,
		}),
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, Layout.STAT_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Lettered.Picture({
			LayoutOrder = 1,
			Picture = spec.Picture,
			Longest = Layout.STAT_ICON,
			LetterSize = Layout.STAT_TEXT,
			Color = spec.Color,
			ZIndex = 4,
		}),
		Lettered.Words({
			LayoutOrder = 2,
			Text = spec.Text,
			-- A number (1.2K), never translated.
			IsVerbatim = true,
			Size = Layout.STAT_TEXT,
			Color = spec.Color,
			Clock = spec.Clock,
			SlamAt = spec.ChangedAt,
			ZIndex = 4,
		}),
	})
end

-- The tag of `name`, showing `public` (a source; nil until the server has said), after the name the `mark` they wear
-- (nil for none), VIP while `isVip` and the bill of the donation tier `donorTier` has reached (0 for none), its title
-- moving on `titleClock` (seconds; one that stands draws it still) and its light and particles while `isTitleLive`.
-- Sized BOX, held by its middle. Drawn at rest until it is told to Arrive.
function Tag.Build(
	name: string,
	public: () -> TPublic?,
	isVip: () -> boolean,
	mark: () -> NameMarksCore.TMark?,
	donorTier: () -> number,
	titleClock: () -> number,
	isTitleLive: () -> boolean
): TTag
	local now = source(UiClock.Now())
	local stir = UiClock.Motion(now)
	-- Each gesture's stamp on the tag's clock.
	local arrivedAt = source(-math.huge)
	local isCounting = source(false)
	local sweptAt = source(-math.huge)
	local levelAt = source(-math.huge)
	local killsAt = source(-math.huge)
	local waveAt = source(-math.huge)
	local classAt = source(-math.huge)
	local vipAt = source(-math.huge)
	local donorAt = source(-math.huge)
	local donorNewAt = source(-math.huge)
	local titleAt = source(-math.huge)
	-- The title last worn, drawn on while one taken off fades.
	local lastTitle = 0
	-- Where each changed figure rolls from, and since when.
	local rollFrom = { Level = 0, Kills = 0, BestWave = 0 }
	local rollAt = { Level = levelAt, Kills = killsAt, BestWave = waveAt }

	-- Stamps a gesture and runs the clock `seconds` past it. The clock is written at once, so the first frame drawn
	-- after a stamp already shows its start.
	local function play(stamp: (number) -> any, seconds: number): number
		local at = UiClock.Now()
		now(at)
		stamp(at)
		stir(at + seconds)
		return at
	end
	local function since(stamp: () -> number, seconds: number, delay: number?): number
		return Progress(now(), stamp(), seconds, delay)
	end
	-- `shape` of a gesture's progress as a source. The clock runs for every gesture on the tag, so each is derived: it
	-- stays put at rest and wakes only what reads it while its own gesture plays.
	local function track(
		stamp: () -> number,
		seconds: number,
		delay: number?,
		shape: ((number) -> number)?
	): () -> number
		return derive(function(): number
			local t = Progress(now(), stamp(), seconds, delay)
			return if shape then shape(t) else t
		end)
	end

	local class = derive(function()
		local figures = public()
		return if figures then DataCore.Classes.ById[figures.ClassId] else nil
	end)
	local accent = derive(function(): Color3
		local current = class()
		local look = if current then Theme.Rarities[current.Rarity] else nil
		return if look then look.Accent else Palette.Grey
	end)

	-- What changed since the last figures, each its own gesture. The first figures are no change: nothing plays on load.
	local last: TPublic? = nil
	local wasVip: boolean? = nil
	local wasTier: number? = nil
	vide.effect(function()
		local figures = public()
		vide.untrack(function()
			local before = last
			last = figures
			if not before or not figures then return end
			if figures.Level > before.Level then
				rollFrom.Level = before.Level
				local at = play(levelAt, Timing.LEVEL_UP)
				sweptAt(at + Timing.BANNER_AT)
			end
			if figures.Kills ~= before.Kills then
				rollFrom.Kills = before.Kills
				play(killsAt, Timing.POP + Timing.ROLL)
			end
			if figures.BestWave ~= before.BestWave then
				rollFrom.BestWave = before.BestWave
				play(waveAt, Timing.POP + Timing.ROLL)
			end
			if figures.ClassId ~= before.ClassId then play(classAt, Timing.POP + Timing.RING) end
			if figures.Title ~= before.Title then
				if before.Title ~= 0 then lastTitle = before.Title end
				local at = play(titleAt, Timing.TITLE)
				if figures.Title ~= 0 then sweptAt(at + Timing.TITLE_STAMP) end
			end
		end)
	end)
	vide.effect(function()
		local current = isVip()
		vide.untrack(function()
			if wasVip == false and current then play(vipAt, Timing.GROW + Timing.SHEEN) end
			wasVip = current
		end)
	end)
	-- A first donation made in this lobby grows the bill in as VIP's slab is; a tier climbed punches it, a ring off it.
	-- The first read plays nothing.
	vide.effect(function()
		local current = donorTier()
		vide.untrack(function()
			if wasTier == 0 and current > 0 then
				play(donorNewAt, Timing.GROW + Timing.RING)
				donorAt(donorNewAt())
			elseif wasTier ~= nil and current > wasTier then
				play(donorAt, Timing.POP + Timing.RING)
			end
			wasTier = current
		end)
	end)

	-- 0 to 1: a piece dealt in from `at` after the arrival.
	local function dealt(at: number): () -> number
		return track(arrivedAt, Timing.GROW, at, Decelerate)
	end
	-- A figure as drawn: counted up from nothing as the tag first arrives (from its slot's deal), rolled from where it
	-- stood when it changes, itself otherwise.
	local function figure(key: string, countAt: number): () -> number
		return derive(function(): number
			local figures = public()
			if not figures then return 0 end
			local value = figures[key]
			local rolled = since(rollAt[key], Timing.ROLL)
			if rolled < 1 then return math.round(Motion.Lerp(rollFrom[key], value, Out(rolled))) end
			if isCounting() then
				return math.round(value * Out(since(arrivedAt, ScreenMotion.Timing.COUNT, countAt)))
			end
			return value
		end)
	end
	local function statAt(index: number): number
		return Timing.STATS_AT + (index - 1) * Timing.STAT_STEP
	end
	-- A figure's slot's middle in the box, for what leaves it.
	local function statMiddle(index: number): Vector2
		return Vector2.new(Layout.BOX.X / 2 + (index - 2) * Layout.STAT_STEP, Layout.STATS_Y)
	end

	-- The level gained: LEVEL UP drops onto the title.
	local bannerIn = track(levelAt, Timing.BANNER_IN, Timing.BANNER_AT, Decelerate)
	local bannerOut =
		track(levelAt, Timing.BANNER_OUT, Timing.BANNER_AT + Timing.BANNER_IN + Timing.BANNER_HOLD, Accelerate)
	local isBannerUp = derive(function(): boolean
		return bannerIn() > 0 and bannerOut() < 1
	end)
	local bannerSheen = track(levelAt, Timing.SHEEN, Timing.BANNER_AT + Timing.BANNER_SHEEN_AT)
	local classPop = track(classAt, Timing.POP, nil, pop)
	local donorPop = track(donorAt, Timing.POP, nil, pop)
	-- The shield lit as it lands on arrival, and as a class is picked.
	local landingFlash = track(arrivedAt, Timing.LANDING_FLASH, Timing.CLASS_AT + Timing.GROW * 0.6, flashed)
	local classFlash = track(classAt, Timing.FLASH, nil, flashed)
	local shieldFlash = derive(function(): number
		return math.max(0.6 * landingFlash(), classFlash())
	end)
	local sheen = track(sweptAt, Timing.SHEEN)
	-- The name comes in as every title does (ScreenMotion.Title), on the arrival's clock.
	local nameSlide = derive(function(): number
		return math.round(ScreenMotion.Title(true, now() - arrivedAt(), Timing.NAME_AT))
	end)
	local nameShown = derive(function(): number
		return ScreenMotion.Shown(true, now() - arrivedAt(), Timing.NAME_AT)
	end)
	-- VIP grown in as it is bought, its light just after the shield's or across it as it is bought.
	local vipDealt = dealt(Timing.TAG_AT)
	local vipBought = track(vipAt, Timing.GROW)
	local vipGrown = derive(function(): number
		local bought = vipBought()
		return if bought < 1 then Decelerate(bought) else vipDealt()
	end)
	local vipBoughtSheen = track(vipAt, Timing.SHEEN, Timing.GROW * 0.6)
	local vipSweptSheen = track(sweptAt, Timing.SHEEN, Timing.VIP_SHEEN_LAG)
	local vipSheen = derive(function(): number
		local bought = vipBoughtSheen()
		return if bought > 0 and bought < 1 then bought else vipSweptSheen()
	end)

	-- The bill dealt in after VIP, grown from nothing the first time its tier is reached, punched as it climbs.
	local donorDealtIn = dealt(Timing.TAG_AT + 0.04)
	local donorBought = track(donorNewAt, Timing.GROW)
	local donorDealt = derive(function(): number
		local bought = donorBought()
		return if bought < 1 then Decelerate(bought) else donorDealtIn()
	end)
	local donorPicture = derive(function(): string
		local tier = DonationsCore.TIERS[math.max(donorTier(), 1)]
		return tier.Picture
	end)

	local level = figure("Level", statAt(1))
	local kills = figure("Kills", statAt(2))
	local bestWave = figure("BestWave", statAt(3))
	local function written(value: () -> number, format: (number) -> string): () -> string
		return derive(function(): string
			if not public() then return "-" end
			return format(value())
		end)
	end

	-- The row centred on the tag, from the name's measured width (held to NAME_WIDTH) and VIP's while it shows.
	local nameWidth = measured(string.upper(name), Layout.NAME_TEXT)
	local vipWidth = wordWidth("VIP")
	-- Grows with the slab, so the row slides over to centre itself as VIP is bought.
	local function vipRoom(): number
		if not isVip() then return 0 end
		return (Layout.ROW_GAP + vipWidth() + 2 * Layout.TAG_PADDING) * vipGrown()
	end
	local function donorRoom(): number
		if donorTier() <= 0 then return 0 end
		return (Layout.ROW_GAP + Layout.DONOR) * donorDealt()
	end
	-- Theirs for the whole visit: dealt in with the tag, and no gesture of its own.
	local markDealt = dealt(Timing.TAG_AT)
	local function markRoom(): number
		if not mark() then return 0 end
		return (Layout.ROW_GAP + Layout.MARK) * markDealt()
	end
	local function nameShownWidth(): number
		local room = if mark() then Layout.NAME_WIDTH - Layout.ROW_GAP - Layout.MARK else Layout.NAME_WIDTH
		return math.min(nameWidth(), room)
	end
	local function rowLeft(): number
		local width = Layout.CLASS + Layout.ROW_GAP + nameShownWidth() + markRoom() + vipRoom() + donorRoom()
		return math.round(Layout.BOX.X / 2 - width / 2)
	end
	-- Where what stands after the name starts.
	local function nameEnd(): number
		return rowLeft() + Layout.CLASS + Layout.ROW_GAP + nameShownWidth() + Layout.ROW_GAP
	end
	local shieldGrown = dealt(Timing.CLASS_AT)

	local classPicture = derive(function(): string
		local current = class()
		return if current then current.Icon else EIcons.Helmet
	end)
	local classWhite = derive(function(): string?
		return (EIcons :: { [string]: string })[`{classPicture()}White`]
	end)
	local classEcho = track(classAt, Timing.RING)

	-- The class's shield on no plate. Its flash, its light and its echo as a class is picked are its white twin's, so
	-- each has the shield's own shape.
	local shield = create("Frame")({
		Name = "Class",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(rowLeft() + Layout.CLASS / 2, Layout.ROW_Y)
		end,
		Size = UDim2.fromOffset(Layout.CLASS, Layout.CLASS),
		BackgroundTransparency = 1,
		ZIndex = 3,
		create("UIScale")({
			Scale = function()
				return math.max(shieldGrown() * (1 + Timing.PUNCH * classPop()), 0.01)
			end,
		}),
		twin("Echo", classWhite, function(): number
			return 0.6 * flashed(classEcho())
		end, {
			Size = function()
				return Components.PictureBox(Layout.CLASS + 2 * math.round(Timing.RING_REACH * Out(classEcho())))
			end,
			ImageColor3 = accent,
			ZIndex = 3,
		}),
		Lettered.Picture({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Picture = classPicture,
			Longest = Layout.CLASS,
			LetterSize = Layout.NAME_TEXT,
			Color = accent,
			ZIndex = 4,
		}),
		twin("Flash", classWhite, function(): number
			return 0.7 * shieldFlash()
		end, { Size = Components.PictureBox(Layout.CLASS), ZIndex = 6 }),
		Components.PictureSheen(classWhite, sheen, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Components.PictureBox(Layout.CLASS),
			ZIndex = 7,
		}),
	})

	-- Lettered in the class's rarity's colour, as the shield's block beside it; shrunk past NAME_WIDTH by its measure.
	local nameLabel = create("Frame")({
		Name = "Name",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			return UDim2.fromOffset(rowLeft() + Layout.CLASS + Layout.ROW_GAP + nameSlide(), Layout.ROW_Y)
		end,
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIScale")({
			Scale = function()
				return nameShownWidth() / math.max(nameWidth(), 1)
			end,
		}),
		Lettered.Words({
			Text = string.upper(name),
			-- The player's name, never translated.
			IsVerbatim = true,
			Size = Layout.NAME_TEXT,
			Color = accent,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTransparency = function()
				return 1 - nameShown()
			end,
			ZIndex = 4,
		}),
	})

	-- Built for who wears one alone: few do.
	local markHolder = vide.show(mark, function()
		local icon = (vide.untrack(mark) :: NameMarksCore.TMark).Icon
		return create("Frame")({
			Name = "Mark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(nameEnd() + Layout.MARK / 2, Layout.ROW_Y)
			end,
			Size = UDim2.fromOffset(Layout.MARK, Layout.MARK),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					return math.max(markDealt(), 0.01)
				end,
			}),
			Lettered.Picture({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Picture = icon,
				Longest = Layout.MARK,
				LetterSize = Layout.DONOR_LETTERS,
				Color = Palette.Pink,
				ZIndex = 4,
			}),
			-- The light crosses it with VIP's.
			Components.PictureSheen(`{icon}White`, vipSweptSheen, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Components.PictureBox(Layout.MARK),
				ZIndex = 7,
			}),
		})
	end)

	local vip = vipSlab(vipGrown, vipSheen, isVip)
	local vipHolder = create("Frame")({
		Name = "Vip",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			return UDim2.fromOffset(nameEnd() + markRoom(), Layout.ROW_Y)
		end,
		Size = function()
			return UDim2.fromOffset(vipWidth() + 2 * Layout.TAG_PADDING, Layout.TAG_HEIGHT)
		end,
		BackgroundTransparency = 1,
		ZIndex = 4,
		vip,
	})

	local donorHolder = create("Frame")({
		Name = "Donor",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(nameEnd() + markRoom() + vipRoom() + Layout.DONOR / 2, Layout.ROW_Y)
		end,
		Size = UDim2.fromOffset(Layout.DONOR, Layout.DONOR),
		BackgroundTransparency = 1,
		Visible = function()
			return donorTier() > 0
		end,
		ZIndex = 4,
		create("UIScale")({
			Scale = function()
				return math.max(donorDealt() * (1 + Timing.PUNCH * donorPop()), 0.01)
			end,
		}),
		Lettered.Picture({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Picture = donorPicture,
			Longest = Layout.DONOR,
			LetterSize = Layout.DONOR_LETTERS,
			Color = Palette.Green,
			ZIndex = 4,
		}),
		ring(track(donorAt, Timing.RING), Layout.DONOR, Palette.Green),
	})

	local stats = {
		stat({
			Index = 1,
			Picture = EIcons.Rank,
			Color = Palette.Gold,
			Text = written(level, Components.Commas),
			Grown = dealt(statAt(1)),
			Clock = now,
			ChangedAt = levelAt,
		}),
		stat({
			Index = 2,
			Picture = EIcons.Skull,
			Color = LeaderboardsCore.ACCENTS.Kills,
			Text = written(kills, short),
			Grown = dealt(statAt(2)),
			Clock = now,
			ChangedAt = killsAt,
		}),
		stat({
			Index = 3,
			Picture = EIcons.WaveFlag,
			Color = Palette.Green,
			Text = written(bestWave, Components.Commas),
			Grown = dealt(statAt(3)),
			Clock = now,
			ChangedAt = waveAt,
		}),
	}

	-- Over the pieces: the level's motes, which reach past the figure they leave.
	local motes = table.create(#MOTES)
	local levelMiddle = statMiddle(1)
	for index, mote in MOTES do
		local life = track(levelAt, Timing.MOTES, mote.Delay)
		motes[index] = create("Frame")({
			Name = "Mote",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local t = life()
				local where = levelMiddle + mote.Start + mote.Direction * mote.Reach * Decelerate(t)
				return UDim2.fromOffset(math.round(where.X), math.round(where.Y + Timing.MOTE_FALL * t * t))
			end,
			Size = UDim2.fromOffset(mote.Size, mote.Size),
			BackgroundColor3 = if index % 3 == 0 then Palette.White else Palette.Gold,
			BorderSizePixel = 0,
			ZIndex = 7,
			Visible = derive(function(): boolean
				local t = life()
				return t > 0 and t < 1
			end),
			BackgroundTransparency = function()
				local t = life()
				return 1 - math.min(t / 0.08, 1) * (1 - t) ^ 1.5
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		})
	end

	local effects = create("Frame")({
		Name = "Effects",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 5,
		motes,
	})

	local banner = create("Frame")({
		Name = "LevelUp",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local drop = Timing.BANNER_DROP * (1 - bannerIn()) + Timing.BANNER_LIFT * bannerOut()
			return UDim2.fromOffset(Layout.BOX.X / 2, Layout.TITLE_Y - math.round(drop))
		end,
		Size = UDim2.fromOffset(Layout.BANNER_SIZE.X, Layout.BANNER_SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 6,
		-- At scale 0 its edges still draw a pixel.
		Visible = isBannerUp,
		create("UIScale")({
			Scale = function()
				return bannerIn() * (1 - bannerOut())
			end,
		}),
		Components.Slab({ Kind = "Gold", GlowTransparency = 0.35 }, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Components.Sheen(bannerSheen, 5, Layout.BANNER_SIZE.X / Layout.BANNER_SIZE.Y),
			Lettered.Tracked({
				Text = "LEVEL UP",
				Size = Layout.BANNER_TEXT,
				Tracking = Layout.BANNER_TRACKING,
				Color = Components.SlabColor("Gold"),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				ZIndex = 4,
			}),
		}),
	})

	-- The title on top: the one worn, or the one taken off while it fades.
	local titleDealt = dealt(Timing.TITLE_AT)
	local drawnTitle = derive(function(): number
		local figures = public()
		local worn = if figures then figures.Title else 0
		if worn ~= 0 then return worn end
		return if since(titleAt, Timing.TITLE_OUT) < 1 then lastTitle else 0
	end)
	local titleStamp = derive(function(): number
		local figures = public()
		if not figures or figures.Title == 0 then return 1 end
		return since(titleAt, Timing.TITLE_STAMP)
	end)
	local titleLit = derive(function(): number
		local figures = public()
		if not figures or figures.Title == 0 then return 0 end
		local t = now() - titleAt() - Timing.TITLE_STAMP
		if t < 0 then return 0 end
		local left = 1 - Progress(t, 0, Timing.TITLE_LIT)
		return left * left
	end)
	local titleGone = derive(function(): number
		local figures = public()
		if figures and figures.Title ~= 0 then return 0 end
		return since(titleAt, Timing.TITLE_OUT)
	end)
	-- Dimmed under LEVEL UP while it stands over it.
	local underBanner = derive(function(): number
		return Timing.TITLE_UNDER_BANNER * bannerIn() * (1 - bannerOut())
	end)
	local title = create("Frame")({
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.BOX.X / 2, Layout.TITLE_Y),
		Size = UDim2.fromOffset(Layout.TITLE_WIDTH, Layout.TITLE_TEXT),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIScale")({
			Scale = function()
				local t = titleStamp()
				local stamp = Timing.TITLE_FROM - (Timing.TITLE_FROM - 1) * t * t
				return math.max(stamp * (0.6 + 0.4 * titleDealt()), 0.01)
			end,
		}),
		derive(function()
			local entry = TitlesCore.ById[drawnTitle()]
			if not entry then return nil end
			return vide.untrack(function()
				local width = TitleText.Width(entry, Layout.TITLE_TEXT)
				return create("Frame")({
					Name = "Fit",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					create("UIScale")({
						Scale = function()
							return math.min(1, Layout.TITLE_WIDTH / math.max(width(), 1))
						end,
					}),
					TitleText.Build({
						Title = entry,
						TextSize = Layout.TITLE_TEXT,
						Clock = titleClock,
						IsAnimated = isTitleLive,
						Flash = titleLit,
						Transparency = function()
							local stamp = titleStamp()
							local fadeIn = if stamp < 1 then math.min(stamp / Timing.TITLE_FADE, 1) else titleDealt()
							return 1 - fadeIn * (1 - titleGone()) * (1 - underBanner())
						end,
					}, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
					}),
				})
			end)
		end),
	})

	local frame = create("Frame")({
		Name = "Tag",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.BOX.X, Layout.BOX.Y),
		BackgroundTransparency = 1,
		shield,
		nameLabel,
		markHolder,
		vipHolder,
		donorHolder,
		stats,
		title,
		effects,
		banner,
	})

	return {
		Frame = frame,
		Arrive = function(isFirst: boolean)
			isCounting(isFirst)
			local at = play(arrivedAt, Timing.ARRIVAL)
			sweptAt(at + Timing.SHEEN_AT)
		end,
		Sweep = function()
			play(sweptAt, Timing.SHEEN + Timing.VIP_SHEEN_LAG)
		end,
	}
end

return Tag
