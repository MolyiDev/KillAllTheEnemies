--!nonstrict
-- One head tag (UIMatt.md, Player Head Tag) in the gloss look, on his drawn rect of 448 x 178 px scaled to the
-- billboard: the class's card, the username, the class's slab in its rarity's colour (and VIP's), and three chips: the
-- level, the trophies (runs that set a new best wave) and the deaths. Every gesture runs on the tag's own clock
-- (UiClock.Motion), written only while one plays, so a tag at rest costs nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TextSizeBoost = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextSizeBoost)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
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
	Trophies: number,
	Deaths: number,
	-- Not on the tag: the player list (PlayerListController) reads it off the same figures.
	Gems: number,
}

export type TTag = {
	Frame: Frame,
	-- Deals the tag in, as it appears: `isFirst` counts its figures up from nothing as well.
	Arrive: (isFirst: boolean) -> (),
	-- The light crosses the tag (and VIP), as it does every few seconds at rest.
	Sweep: () -> (),
}

-- His drawn rects in px: the tag, the class card, the name, the class's and VIP's slabs, the chips; the LEVEL UP
-- banner on the panel's top edge.
local Layout = table.freeze({
	SIZE = Vector2.new(448, 178),
	-- Round the tag inside the billboard, for its brackets, its shade and the banner over its top edge.
	ROOM = 40,
	CARD = Vector2.new(22, 22),
	CARD_SIZE = 96,
	CARD_GLYPH = 62,
	NAME = Vector2.new(136, 20),
	NAME_SIZE = Vector2.new(290, 40),
	NAME_TEXT = 36,
	TAGS = Vector2.new(136, 70),
	TAG_HEIGHT = 32,
	TAG_TEXT = 18,
	TAG_TRACKING = 1,
	TAG_PADDING = 14,
	TAG_GAP = 8,
	CHIP_Y = 126,
	CHIP_LEFTS = { 22, 159, 296 },
	CHIP_SIZE = Vector2.new(130, 36),
	CHIP_GLYPH_X = 22,
	CHIP_GLYPH = 22,
	CHIP_TEXT_LEFT = 41,
	CHIP_TEXT = 21,
	BANNER_SIZE = Vector2.new(184, 36),
	-- How far over the panel's top edge the banner's middle stands, so it clears the name under it.
	BANNER_RISE = 6,
	BANNER_TEXT = 22,
	BANNER_TRACKING = 2,
})

local Timing = table.freeze({
	-- Dealt in as every screen's content is (ScreenMotion): the card grows in and flashes as it lands, the name slides in
	-- from the left, the slabs grow in, the chips one after another left to right counting up, then the light crosses
	-- the panel.
	CARD_AT = 0.04,
	NAME_AT = 0.1,
	TAGS_AT = 0.16,
	TAG_STEP = 0.05,
	CHIPS_AT = 0.24,
	CHIP_STEP = 0.06,
	GROW = ScreenMotion.Timing.DEAL,
	LANDING_FLASH = 0.45,
	SHEEN_AT = 0.42,
	SHEEN = ScreenMotion.Timing.SHEEN,
	-- VIP's light crosses it this long after the panel's.
	VIP_SHEEN_LAG = 0.22,
	-- A figure that changes rolls from its old value onto its new one.
	ROLL = 0.6,
	-- A punch: it swells to PUNCH over the first POP_RISE of POP, then settles with no wobble.
	POP = 0.42,
	POP_RISE = 0.14,
	PUNCH = 0.2,
	-- A chip swells less: its neighbours stand 7 px off.
	CHIP_PUNCH = 0.08,
	FLASH = 0.5,
	-- One ring off what changed, in its own shape (UI.md, "One ring").
	RING = 0.6,
	RING_REACH = 30,
	-- The level gained: motes off the chip, the panel's edge lit gold, and LEVEL UP dropped onto the panel's top edge,
	-- held, then lifted away as every piece leaves.
	MOTES = 0.85,
	MOTE_FALL = 16,
	EDGE = 1.4,
	BANNER_AT = 0.06,
	BANNER_IN = 0.32,
	BANNER_HOLD = 1.6,
	BANNER_OUT = ScreenMotion.Timing.OUT,
	BANNER_DROP = ScreenMotion.Timing.PIECE_DROP,
	BANNER_LIFT = ScreenMotion.Timing.LIFT,
	BANNER_SHEEN_AT = 0.3,
	-- How long after a gesture's stamp its clock still runs.
	LEVEL_UP = 2.4,
	ARRIVAL = 1.2,
})

-- The chips' and the class card's corner (Components' cards), which their flashes and echoes take.
local CORNER = 6

local Colors = table.freeze({
	CHIP_TINT = 0.32,
	CHIP_GLOW = 0.8,
	CARD_TINT = 0.5,
	CARD_GLOW = 0.62,
	SLAB_GLOW = 0.62,
})

-- A class's slab in its rarity's colour (Theme.Rarities' accents, as Components' gloss kinds).
local KINDS = table.freeze({
	Common = "Steel",
	Uncommon = "Go",
	Rare = "Violet",
	Epic = "Pink",
	Legendary = "Gold",
	Mythic = "Red",
})

type TMote = { Direction: Vector2, Start: Vector2, Reach: number, Size: number, Delay: number }

-- The burst a level throws off its chip: the same picture every time. Each starts outside the chip's glow and leaves
-- along the line from its middle, falling a little as it slows.
local MOTES: { TMote } = table.create(14)
do
	local random = Random.new(41)
	local half = Layout.CHIP_SIZE / 2
	for index = 1, 14 do
		local angle = (index + random:NextNumber(-0.35, 0.35)) / 14 * 2 * math.pi
		local direction = Vector2.new(math.cos(angle), math.sin(angle))
		local toEdge =
			math.min(half.X / math.max(math.abs(direction.X), 1e-3), half.Y / math.max(math.abs(direction.Y), 1e-3))
		MOTES[index] = table.freeze({
			Direction = direction,
			Start = direction * (toEdge + 12),
			Reach = random:NextNumber(36, 70),
			Size = random:NextInteger(4, 7),
			Delay = random:NextNumber(0, 0.06),
		})
	end

	table.freeze(MOTES)
end

local Tag = {}

-- The tag's whole box with its room, in px: what the billboard's UIScale fits into it.
Tag.BOX = Layout.SIZE + Vector2.new(2 * Layout.ROOM, 2 * Layout.ROOM)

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

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 4,
		props,
	})
end

-- A wash over a card's face, in its corner (an overlay takes the piece's corner), `strength` 0 to 1.
local function wash(strength: () -> number, color: Color3?): Frame
	return create("Frame")({
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color or Palette.White,
		BorderSizePixel = 0,
		ZIndex = 5,
		Visible = derive(function(): boolean
			return strength() > 0.01
		end),
		BackgroundTransparency = function()
			return 1 - 0.7 * strength()
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, CORNER) }),
	})
end

-- One outline of a piece's own shape growing off it as `t` runs 0 to 1, fading as it goes; `middle` and `size` place
-- the piece in the tag's box.
local function ring(t: () -> number, middle: Vector2, size: Vector2, color: any): Frame
	return create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(middle.X, middle.Y),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Visible = derive(function(): boolean
			local at = t()
			return at > 0 and at < 1
		end),
		Size = function()
			local grown = math.round(Timing.RING_REACH * Out(t()))
			return UDim2.fromOffset(size.X + 2 * grown, size.Y + 2 * grown)
		end,
		-- The piece's own corner however far it has grown, so the echo is its shape: a corner growing with the ring read
		-- as a rounder shape than the chip (the user, 2026-12-01).
		create("UICorner")({ CornerRadius = UDim.new(0, CORNER) }),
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

type TSlab = {
	Name: string,
	Order: number,
	-- Components.Slab's Kind, or a source of one.
	Kind: any,
	Word: () -> string,
	-- Scales it in, 0 to 1.
	Grown: () -> number,
	-- The light's travel across it.
	Sheen: () -> number,
	IsShown: (() -> boolean)?,
}

-- A slab in the tags' row, as wide as its word.
local function slab(spec: TSlab): Frame
	local word = spec.Word
	return create("Frame")({
		Name = spec.Name,
		LayoutOrder = spec.Order,
		Size = function()
			return UDim2.fromOffset(wordWidth(word())() + 2 * Layout.TAG_PADDING, Layout.TAG_HEIGHT)
		end,
		BackgroundTransparency = 1,
		Visible = spec.IsShown,
		ZIndex = 3,
		-- The slab hangs off a pin at the holder's middle, so it grows from there.
		create("Frame")({
			Name = "Middle",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = spec.Grown }),
			Components.Slab({ Kind = spec.Kind, GlowTransparency = Colors.SLAB_GLOW }, {
				Name = "Slab",
				Size = UDim2.fromScale(1, 1),
				Components.Sheen(spec.Sheen, 5),
				-- vide unparents the old word itself, and it holds no connections, so it is not destroyed here.
				derive(function()
					local shown = word()
					return vide.untrack(function()
						return Components.Tracked(shown, Layout.TAG_TEXT, Layout.TAG_TRACKING, Font.Display, {
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
						})
					end)
				end),
			}),
		}),
	})
end

type TChip = {
	-- 1 to 3, left to right.
	Index: number,
	Picture: string,
	Color: Color3,
	TextColor: Color3,
	Text: () -> string,
	-- Scales it in, 0 to 1.
	Grown: () -> number,
	-- What a change does to it, 0 to 1: a punch (none for a loss) and a flash.
	Swell: (() -> number)?,
	Flash: () -> number,
}

-- A chip along the bottom: its picture and its figure on a card in its colour.
local function chip(spec: TChip): Frame
	local size = Layout.CHIP_SIZE
	local grown = spec.Grown
	local swell = spec.Swell
	local flash = spec.Flash
	local textColor = spec.TextColor
	return create("Frame")({
		Name = spec.Picture,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.CHIP_LEFTS[spec.Index] + size.X / 2, Layout.CHIP_Y + size.Y / 2),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		create("UIScale")({
			Scale = if swell
				then function()
					return grown() * (1 + Timing.CHIP_PUNCH * swell())
				end
				else grown,
		}),
		Components.Card({
			Accent = spec.Color,
			Tint = Colors.CHIP_TINT,
			Edge = 2,
			GlowTransparency = function()
				return Motion.Lerp(Colors.CHIP_GLOW, 0.25, flash())
			end,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Components.Picture(spec.Picture, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, Layout.CHIP_GLYPH_X, 0.5, 0),
				Size = Components.PictureBox(Layout.CHIP_GLYPH),
				ZIndex = 4,
			}),
			label({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, Layout.CHIP_TEXT_LEFT, 0.5, 0),
				Size = UDim2.fromOffset(size.X - Layout.CHIP_TEXT_LEFT - 8, Layout.CHIP_TEXT),
				TextSize = Layout.CHIP_TEXT,
				TextColor3 = function()
					return textColor:Lerp(Palette.White, 0.7 * flash())
				end,
				Text = spec.Text,
			}),
			wash(flash, spec.Color:Lerp(Palette.White, 0.6)),
		}),
	})
end

-- The tag of `name`, showing `public` (a source; nil until the server has said) and VIP beside the class while
-- `isVip`. Sized SIZE plus ROOM all round, held by its middle. Drawn at rest until it is told to Arrive.
function Tag.Build(name: string, public: () -> TPublic?, isVip: () -> boolean): TTag
	local now = source(UiClock.Now())
	local stir = UiClock.Motion(now)
	-- Each gesture's stamp on the tag's clock.
	local arrivedAt = source(-math.huge)
	local isCounting = source(false)
	local sweptAt = source(-math.huge)
	local levelAt = source(-math.huge)
	local trophyAt = source(-math.huge)
	local deathAt = source(-math.huge)
	local classAt = source(-math.huge)
	local vipAt = source(-math.huge)
	-- Where each changed figure rolls from, and since when.
	local rollFrom = { Level = 0, Trophies = 0, Deaths = 0 }
	local rollAt = { Level = levelAt, Trophies = trophyAt, Deaths = deathAt }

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
	local kind = derive(function(): string
		local current = class()
		return if current then KINDS[current.Rarity] or "Steel" else "Steel"
	end)
	local className = derive(function(): string
		local current = class()
		return if current then string.upper(current.Name) else ""
	end)

	-- What changed since the last figures, each its own gesture. The first figures are no change: nothing plays on load.
	local last: TPublic? = nil
	local wasVip: boolean? = nil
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
			if figures.Trophies ~= before.Trophies then
				rollFrom.Trophies = before.Trophies
				play(trophyAt, Timing.POP + Timing.RING)
			end
			if figures.Deaths ~= before.Deaths then
				rollFrom.Deaths = before.Deaths
				play(deathAt, Timing.ROLL)
			end
			if figures.ClassId ~= before.ClassId then play(classAt, Timing.POP + Timing.RING) end
		end)
	end)
	vide.effect(function()
		local current = isVip()
		vide.untrack(function()
			if wasVip == false and current then play(vipAt, Timing.GROW + Timing.SHEEN) end
			wasVip = current
		end)
	end)

	-- 0 to 1: a piece dealt in from `at` after the arrival.
	local function dealt(at: number): () -> number
		return track(arrivedAt, Timing.GROW, at, Decelerate)
	end
	-- A figure as drawn: counted up from nothing as the tag first arrives (from its chip's deal), rolled from where it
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
	local function chipAt(index: number): number
		return Timing.CHIPS_AT + (index - 1) * Timing.CHIP_STEP
	end

	local room = Layout.ROOM
	local chipSize = Layout.CHIP_SIZE
	-- A chip's middle in the tag's box, for what leaves it.
	local function chipMiddle(index: number): Vector2
		return Vector2.new(room + Layout.CHIP_LEFTS[index] + chipSize.X / 2, room + Layout.CHIP_Y + chipSize.Y / 2)
	end

	-- The level gained: the chip punches and flashes, a ring and motes leave it, the panel's edge is lit gold and LEVEL UP
	-- drops onto the panel's top edge.
	local levelPop = track(levelAt, Timing.POP, nil, pop)
	local levelFlash = track(levelAt, Timing.FLASH, nil, flashed)
	local edgeLit = track(levelAt, Timing.EDGE, nil, function(t: number): number
		if t <= 0 or t >= 1 then return 0 end
		return 1 - Accelerate(t)
	end)
	local bannerIn = track(levelAt, Timing.BANNER_IN, Timing.BANNER_AT, Decelerate)
	local bannerOut =
		track(levelAt, Timing.BANNER_OUT, Timing.BANNER_AT + Timing.BANNER_IN + Timing.BANNER_HOLD, Accelerate)
	local isBannerUp = derive(function(): boolean
		return bannerIn() > 0 and bannerOut() < 1
	end)
	local bannerSheen = track(levelAt, Timing.SHEEN, Timing.BANNER_AT + Timing.BANNER_SHEEN_AT)
	local trophyPop = track(trophyAt, Timing.POP, nil, pop)
	local trophyFlash = track(trophyAt, Timing.FLASH, nil, flashed)
	local deathFlash = track(deathAt, Timing.FLASH, nil, flashed)
	local classPop = track(classAt, Timing.POP, nil, pop)
	-- The card lit as it lands on arrival, and as a class is picked.
	local landingFlash = track(arrivedAt, Timing.LANDING_FLASH, Timing.CARD_AT + Timing.GROW * 0.6, flashed)
	local classFlash = track(classAt, Timing.FLASH, nil, flashed)
	local cardFlash = derive(function(): number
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
	-- The slabs: the class's punched with its card; VIP grown in as it is bought, its light just after the panel's or
	-- across it as it is bought.
	local classTagDealt = dealt(Timing.TAGS_AT)
	local classTagGrown = derive(function(): number
		return classTagDealt() * (1 + Timing.PUNCH * classPop())
	end)
	local vipDealt = dealt(Timing.TAGS_AT + Timing.TAG_STEP)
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

	local level = figure("Level", chipAt(1))
	local trophies = figure("Trophies", chipAt(2))
	local deaths = figure("Deaths", chipAt(3))
	local function written(value: () -> number, prefix: string?): () -> string
		return derive(function(): string
			if not public() then return if prefix then `{prefix}-` else "-" end
			local text = Components.Commas(value())
			return if prefix then prefix .. text else text
		end)
	end

	local cardGrown = dealt(Timing.CARD_AT)
	local panel = Components.Panel({
		Brackets = function(): number
			return math.max(levelPop(), edgeLit() * 0.5)
		end,
		Stroke = function(): Color3
			return Palette.EdgePink:Lerp(Palette.Gold, edgeLit())
		end,
	}, {
		Name = "Panel",
		Position = UDim2.fromOffset(room, room),
		Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
		create("Frame")({
			Name = "ClassCard",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.CARD.X + Layout.CARD_SIZE / 2, Layout.CARD.Y + Layout.CARD_SIZE / 2),
			Size = UDim2.fromOffset(Layout.CARD_SIZE, Layout.CARD_SIZE),
			BackgroundTransparency = 1,
			ZIndex = 3,
			create("UIScale")({
				Scale = function()
					return cardGrown() * (1 + Timing.PUNCH * classPop())
				end,
			}),
			Components.Card({
				Accent = accent,
				Tint = Colors.CARD_TINT,
				Edge = 3,
				GlowTransparency = function()
					return Motion.Lerp(Colors.CARD_GLOW, 0.2, cardFlash())
				end,
			}, {
				Name = "Card",
				Size = UDim2.fromScale(1, 1),
				Components.Picture(function()
					local current = class()
					return if current then current.Icon else EIcons.Helmet
				end, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = Components.PictureBox(Layout.CARD_GLYPH),
					ZIndex = 4,
				}),
				wash(cardFlash),
			}),
		}),
		label({
			Name = "Name",
			Position = function()
				return UDim2.fromOffset(Layout.NAME.X + nameSlide(), Layout.NAME.Y)
			end,
			Size = UDim2.fromOffset(Layout.NAME_SIZE.X, Layout.NAME_SIZE.Y),
			TextScaled = true,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTransparency = function()
				return 1 - nameShown()
			end,
			Text = string.upper(name),
			create("UITextSizeConstraint")({ MaxTextSize = Layout.NAME_TEXT }),
		}),
		create("Frame")({
			Name = "Tags",
			Position = UDim2.fromOffset(Layout.TAGS.X, Layout.TAGS.Y),
			Size = UDim2.fromOffset(Layout.NAME_SIZE.X, Layout.TAG_HEIGHT),
			BackgroundTransparency = 1,
			ZIndex = 3,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Layout.TAG_GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			slab({
				Name = "ClassTag",
				Order = 1,
				Kind = kind,
				Word = className,
				Grown = classTagGrown,
				Sheen = sheen,
				IsShown = function(): boolean
					return class() ~= nil
				end,
			}),
			slab({
				Name = "VipTag",
				Order = 2,
				Kind = "Gold",
				Word = function(): string
					return "VIP"
				end,
				Grown = vipGrown,
				Sheen = vipSheen,
				IsShown = isVip,
			}),
		}),
		chip({
			Index = 1,
			Picture = EIcons.Rank,
			Color = Palette.Gold,
			TextColor = Palette.Gold,
			Text = written(level, "LV "),
			Grown = dealt(chipAt(1)),
			Swell = levelPop,
			Flash = levelFlash,
		}),
		chip({
			Index = 2,
			Picture = EIcons.Star,
			Color = Palette.Gold,
			TextColor = Palette.Gold,
			Text = written(trophies),
			Grown = dealt(chipAt(2)),
			Swell = trophyPop,
			Flash = trophyFlash,
		}),
		chip({
			Index = 3,
			Picture = EIcons.Skull,
			Color = Palette.Pink,
			TextColor = Palette.White,
			Text = written(deaths),
			Grown = dealt(chipAt(3)),
			Flash = deathFlash,
		}),
		Components.Sheen(sheen, 6, Layout.SIZE.X / Layout.SIZE.Y),
	})

	-- Over the panel: the rings, the motes and the banner, which reach past the pieces they leave.
	local motes = table.create(#MOTES)
	local levelMiddle = chipMiddle(1)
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

	local cardMiddle =
		Vector2.new(room + Layout.CARD.X + Layout.CARD_SIZE / 2, room + Layout.CARD.Y + Layout.CARD_SIZE / 2)
	local effects = create("Frame")({
		Name = "Effects",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		ring(track(levelAt, Timing.RING), levelMiddle, chipSize, Palette.Gold),
		ring(track(trophyAt, Timing.RING), chipMiddle(2), chipSize, Palette.Gold),
		ring(track(classAt, Timing.RING), cardMiddle, Vector2.new(Layout.CARD_SIZE, Layout.CARD_SIZE), accent),
		motes,
	})

	local banner = create("Frame")({
		Name = "LevelUp",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local drop = Timing.BANNER_DROP * (1 - bannerIn()) + Timing.BANNER_LIFT * bannerOut()
			return UDim2.fromOffset(room + Layout.SIZE.X / 2, room - Layout.BANNER_RISE - math.round(drop))
		end,
		Size = UDim2.fromOffset(Layout.BANNER_SIZE.X, Layout.BANNER_SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		-- At scale 0 its edges still draw a pixel.
		Visible = isBannerUp,
		create("UIScale")({
			Scale = function()
				return bannerIn() * (1 - bannerOut())
			end,
		}),
		Components.Slab({ Kind = "Gold", Marks = true, GlowTransparency = 0.35 }, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Components.Sheen(bannerSheen, 5, Layout.BANNER_SIZE.X / Layout.BANNER_SIZE.Y),
			Components.Tracked("LEVEL UP", Layout.BANNER_TEXT, Layout.BANNER_TRACKING, Font.Display, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
			}),
		}),
	})

	local frame = create("Frame")({
		Name = "Tag",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Tag.BOX.X, Tag.BOX.Y),
		BackgroundTransparency = 1,
		panel,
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
