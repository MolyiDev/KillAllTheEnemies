--!nonstrict
-- The match's big notice (an achievement finished, a difficulty opened): the orders' notice (OrderToast) made bigger
-- and rarer, in the same corner and the same queue. Its card slides in with its emblem still dull, breaking out of the
-- card's end; the emblem is struck, bursting out with rays turning behind it, a ring and chips thrown off it, and the
-- card and its title take its colour; once the emblem has settled the card's header unrolls along its top edge, clear of
-- the emblem, as every announcement's does (UI/BurstCard), and what is on the card's strip flashes.
--
-- It runs off the notice's own clock (state.Order), so it waits under a boss's scene as an order's does.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Medal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Medal)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local OrderLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.OrderLook)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress

export type TMoment = {
	-- Seconds since the strike, negative before it.
	Since: () -> number,
	IsStruck: () -> boolean,
	-- 0 to 1 as the card comes to rest, before the strike.
	Rise: () -> number,
	-- 1 at the strike to 0.
	Flash: () -> number,
}

export type TSpec = {
	Name: string,
	-- Whether the notice up is this card's.
	IsMine: () -> boolean,
	-- Its colour once struck.
	Accent: () -> Color3,
	-- Its header, what it is (BurstCard.THeader): a strong word and the quiet one beside it, and whether the strong one is
	-- ink on its colour.
	Header: () -> string,
	HeaderKind: () -> string,
	IsInk: () -> boolean,
	Title: () -> string,
	-- The strike's sound (SoundsCore.PlayUINamed).
	Sound: { string },
	-- What is struck, EMBLEM px a side, from its Moment.
	Emblem: (moment: TMoment) -> any,
	-- What lies on the strip, and how wide that is (px, STRIP_ROOM at most); `flash` is each piece's, 1 as it is lit to 0,
	-- in order.
	-- How much it throws, as an ERarities number.
	Power: () -> number,
	StripWidth: () -> number,
	Strip: (flash: (order: number) -> number) -> any,
}

-- In px at 1080: the card's place (an order's, its foot on the same line) and size, the emblem's middle and width,
-- the header's left end and the words from the card's top left. A card is as wide as the widest of
-- its header, its title and its strip, between LEAST and WIDEST.
local Layout = table.freeze({
	LEFT = 40,
	-- On a touch screen an order's place is under the thumb on the stick: the card's right end stands this far left of
	-- the screen's middle, clear of the bought abilities' row (200), and the card past the stick wherever the screen is
	-- wide enough.
	TOUCH_FROM_MIDDLE = 224,
	TOP = 864,
	LEAST = 400,
	WIDEST = 620,
	HEIGHT = 136,
	EMBLEM = Vector2.new(86, 68),
	EMBLEM_SIZE = 178,
	-- How far the emblem's light runs along the face.
	WASH = 330,
	-- Clear of the emblem at rest (its right corner is at 163).
	HEADER_AT = Vector2.new(182, 1),
	HEADER_HEIGHT = 34,
	HEADER_TEXT = 21,
	WORDS_X = 188,
	WORDS_RIGHT = 18,
	TITLE_Y = 51,
	TITLE_TEXT = 44,
	STRIP_Y = 83,
	STRIP_HEIGHT = 38,
	STRIP_PAD = 12,
	STRIP_ITEM = 30,
	STRIP_TEXT = 24,
})
local TITLE_ROOM = Layout.WIDEST - Layout.WORDS_X - Layout.WORDS_RIGHT

-- Seconds from the card's start: in as an order's, then the emblem draws in over WIND and is struck at STRIKE.
local Timing = table.freeze({
	SLIDE = 0.34,
	STRIKE = 0.86,
	WIND = 0.14,
	DRAWN = 0.84,
	BURST = 1.36,
	FLASH = 0.45,
	MARK = 0.2,
	RING = 0.55,
	RING_REACH = 84,
	-- The header, from the strike: the emblem is down from its burst by then.
	HEADER = 0.24,
	HEADER_SECONDS = 0.28,
	DIP = 6,
	DIP_SECONDS = 0.2,
	ITEMS_AFTER = 0.28,
	ITEM_STEP = 0.1,
	ITEM_FLASH = 0.35,
	LEAVE = 0.3,
	HOLD = 5.4,
	SHORT_HOLD = 3.2,
})
local emblemPop = BurstCard.Pop(Timing.DRAWN, Timing.BURST)
local AWAY = Layout.LEFT + Layout.WIDEST + 80
local TOUCH_AWAY = 1200
local CHIPS = 16
local Chip = table.freeze({ SIZE_MIN = 7, SIZE_MAX = 14, SPEED = 900, DRAG = 4.2, FALL = 240, SPIN = 300, LIFE = 0.9 })
-- The card's colour until the strike, a medal not earned's on the lobby's wall.
local LOCKED = Color3.fromRGB(96, 80, 152)

local StruckCard = {}

-- For what is drawn in it: the emblem's side, the strip's height and widest, and a picture and words on it.
StruckCard.EMBLEM = Layout.EMBLEM_SIZE
StruckCard.STRIP_HEIGHT = Layout.STRIP_HEIGHT
StruckCard.STRIP_ROOM = Layout.WIDEST - Layout.WORDS_X - Layout.WORDS_RIGHT - 2 * Layout.STRIP_PAD
StruckCard.STRIP_ITEM = Layout.STRIP_ITEM
StruckCard.STRIP_TEXT = Layout.STRIP_TEXT
-- How long a card stays past its strike: shorter while another waits behind it.
StruckCard.HOLD = Timing.HOLD
StruckCard.SHORT_HOLD = Timing.SHORT_HOLD

-- A card's whole life, for one held `hold` seconds past its strike.
function StruckCard.Seconds(hold: number): number
	return Timing.STRIKE + hold + Timing.LEAVE
end

-- One square chip thrown off the emblem's rim as it is struck.
local function chip(since: () -> number, accent: () -> Color3, index: number): Frame
	local size = Chip.SIZE_MIN + (Chip.SIZE_MAX - Chip.SIZE_MIN) * (((index * 37) % 10) / 10)
	local speed = Chip.SPEED * (0.5 + 0.5 * (((index * 59) % 10) / 10))
	local angle = (index + 0.3 * (index % 3)) / CHIPS * math.pi * 2
	local isOut = derive(function(): boolean
		local t = since()
		return t >= 0 and t < Chip.LIFE
	end)

	return create("Frame")({
		Name = "Chip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(math.round(size), math.round(size)),
		BackgroundColor3 = function()
			return accent():Lerp(Palette.White, if index % 3 == 0 then 0.75 else 0.3)
		end,
		BorderSizePixel = 0,
		ZIndex = 8,
		Visible = isOut,
		Position = function()
			local t = math.max(since(), 0)
			local out = Layout.EMBLEM_SIZE * 0.53 + speed / Chip.DRAG * (1 - math.exp(-Chip.DRAG * t))
			return UDim2.fromOffset(
				math.round(Layout.EMBLEM.X + math.cos(angle) * out),
				math.round(Layout.EMBLEM.Y + math.sin(angle) * out + Chip.FALL * t * t)
			)
		end,
		Rotation = function()
			return math.max(since(), 0) * Chip.SPIN * (if index % 2 == 0 then 1 else -1)
		end,
		BackgroundTransparency = function()
			return math.clamp((since() / Chip.LIFE - 0.45) / 0.55, 0, 1)
		end,
	})
end

-- The card, up while its IsMine says so.
function StruckCard.Build(state: Types.THudState, spec: TSpec): Frame
	local notice = state.Order
	-- Seconds into the card, held at its end so a card gone reads as gone; not read while the notice is another's.
	local elapsed = derive(function(): number
		if not spec.IsMine() then return 0 end
		return math.clamp(notice.Clock() - notice.At(), 0, StruckCard.Seconds(notice.Hold()))
	end)
	local since = derive(function(): number
		return elapsed() - Timing.STRIKE
	end)
	local leaveAt = derive(function(): number
		return Timing.STRIKE + notice.Hold()
	end)
	local away = derive(function(): number
		local t = elapsed()
		if t >= leaveAt() then return Motion.Accelerate(Progress(t, leaveAt(), Timing.LEAVE)) end
		return 1 - Motion.Decelerate(Progress(t, 0, Timing.SLIDE))
	end)
	local isStruck = derive(function(): boolean
		return since() >= 0 and spec.IsMine()
	end)
	local accent = spec.Accent
	local cardAccent = derive(function(): Color3
		return LOCKED:Lerp(accent(), Progress(elapsed(), Timing.STRIKE, Timing.MARK))
	end)
	local isShown = derive(function(): boolean
		return spec.IsMine() and elapsed() > 0
	end)

	vide.effect(function()
		local shown = isShown()
		vide.untrack(function()
			if shown then uiSounds.Play("Deal") end
		end)
	end)
	vide.effect(function()
		local isOn = isStruck()
		vide.untrack(function()
			if isOn then SoundsCore.PlayUINamed(spec.Sound[1], spec.Sound[2]) end
		end)
	end)

	-- What the shared light reads: seconds into the card, struck at STRIKE.
	local burst: BurstCard.TBurst = {
		Clock = elapsed,
		At = function(): number
			return Timing.STRIKE
		end,
		Fall = function(): number
			return 0
		end,
		StrikeAt = function(): number
			return Timing.STRIKE
		end,
		Accent = accent,
		Power = spec.Power,
		Picture = Layout.EMBLEM_SIZE,
		PictureAt = Layout.EMBLEM,
	}
	local heat = derive(function(): number
		return BurstCard.Struck(elapsed(), Timing.STRIKE, BurstCard.Timing.HEAT)
	end)
	local ring = derive(function(): number
		return Progress(since(), 0, Timing.RING)
	end)
	local chips = {}
	for index = 1, CHIPS do
		chips[index] = chip(since, accent, index)
	end
	local emblemScale = derive(function(): number
		local t = since()
		if t >= 0 then return emblemPop(t) end
		return 1 - (1 - Timing.DRAWN) * Motion.Out(math.clamp((t + Timing.WIND) / Timing.WIND, 0, 1))
	end)

	local header: BurstCard.THeader = {
		Text = spec.Header,
		Kind = spec.HeaderKind,
		IsInk = spec.IsInk,
		Accent = accent,
		Height = Layout.HEADER_HEIGHT,
		TextSize = Layout.HEADER_TEXT,
	}
	local headerWidth = derive(function(): number
		return BurstCard.HeaderWidth(header)
	end)
	local width = derive(function(): number
		local headerEnd = Layout.HEADER_AT.X + headerWidth()
		local strip = Layout.WORDS_X + 2 * Layout.STRIP_PAD + spec.StripWidth()
		local title = Layout.WORDS_X + TextFit.Width(Translate.T(spec.Title()), Layout.TITLE_TEXT)
		local widest = math.max(headerEnd, strip, title)
		return math.clamp(math.ceil(widest) + Layout.WORDS_RIGHT, Layout.LEAST, Layout.WIDEST)
	end)
	-- A longer language's header is drawn smaller past the widest card.
	local headerFit = derive(function(): number
		return math.min(1, (Layout.WIDEST - Layout.WORDS_RIGHT - Layout.HEADER_AT.X) / headerWidth())
	end)
	local opened = derive(function(): number
		return Motion.Decelerate(Progress(since(), Timing.HEADER, Timing.HEADER_SECONDS))
	end)

	return create("Frame")({
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local dip = Timing.DIP * BurstCard.Struck(since(), 0, Timing.DIP_SECONDS)
			local y = Layout.TOP + Layout.HEIGHT / 2 + math.round(dip)
			local half = math.round(width() / 2)
			if Pad.IsTouch() then
				return UDim2.new(0.5, -Layout.TOUCH_FROM_MIDDLE - half - math.round(TOUCH_AWAY * away()), 0, y)
			end
			return UDim2.fromOffset(Layout.LEFT + half - math.round(AWAY * away()), y)
		end,
		Size = function()
			return UDim2.fromOffset(width(), Layout.HEIGHT)
		end,
		BackgroundTransparency = 1,
		Visible = isShown,
		Components.Card({
			Accent = cardAccent,
			GlowTransparency = function()
				return (if isStruck() then 0.45 else 0.7) - 0.45 * BurstCard.Struck(since(), 0, Timing.FLASH)
			end,
			-- As dark as the family's: on a face in its own colour the light over it was lost.
			Tint = 0.16,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
			create("Frame")({
				Name = "Lit",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				Visible = isStruck,
				BurstCard.Wash(accent, Layout.WASH),
			}),
		}),
		-- The light the emblem throws, over the card's face and under its words, as every announcement's (the user: behind
		-- the panel it only stuck out round its edges).
		BurstCard.Behind(burst),
		-- A layer of its own over the rays, which would streak the words.
		create("Frame")({
			Name = "Words",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 6,
			Components.Sheen(function(): number
				return Progress(since(), 0.08, 0.6)
			end, 4, Layout.LEAST / Layout.HEIGHT),
			-- White on the dull card, taking its colour from the strike.
			Lettered.Words({
				Name = "Title",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.WORDS_X, Layout.TITLE_Y),
				Size = Layout.TITLE_TEXT,
				Color = cardAccent,
				Clock = since,
				SlamAt = function(): number
					return 0
				end,
				IsHeld = true,
				MaxWidth = TITLE_ROOM,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
				Text = spec.Title,
			}),
			create("Frame")({
				Name = "Strip",
				Position = UDim2.fromOffset(Layout.WORDS_X, Layout.STRIP_Y),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.STRIP_HEIGHT),
				BackgroundColor3 = OrderLook.PLAQUE_FACE,
				BackgroundTransparency = 0.1,
				BorderSizePixel = 0,
				ZIndex = 4,
				create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
				create("UIPadding")({
					PaddingLeft = UDim.new(0, Layout.STRIP_PAD),
					PaddingRight = UDim.new(0, Layout.STRIP_PAD),
				}),
				create("UIListLayout")({ FillDirection = Enum.FillDirection.Horizontal }),
				spec.Strip(function(order: number): number
					return BurstCard.Struck(
						since(),
						Timing.ITEMS_AFTER + Timing.ITEM_STEP * (order - 1),
						Timing.ITEM_FLASH
					)
				end),
			}),
			BurstCard.Heat(accent, heat, 6),
		}),
		Medal.Ring({
			Side = function()
				return Layout.EMBLEM_SIZE + 2 * Timing.RING_REACH * Motion.Out(ring())
			end,
			Line = 5,
			Color = function()
				return accent():Lerp(Palette.White, 0.45)
			end,
			Transparency = function()
				return if ring() > 0 then 0.05 + 0.95 * ring() else 1
			end,
		}, {
			Position = UDim2.fromOffset(Layout.EMBLEM.X, Layout.EMBLEM.Y),
			ZIndex = 7,
		}),
		chips,
		create("Frame")({
			Name = "HeaderFit",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.HEADER_AT.X, Layout.HEADER_AT.Y),
			Size = UDim2.new(),
			BackgroundTransparency = 1,
			ZIndex = 9,
			create("UIScale")({ Scale = headerFit }),
			BurstCard.Header(header, opened, Vector2.zero),
		}),
		BurstCard.Hung(since, Layout.EMBLEM, Layout.EMBLEM_SIZE, 10, {
			create("UIScale")({ Scale = emblemScale }),
			spec.Emblem({
				Since = since,
				IsStruck = isStruck,
				-- Up the last of the way as the card comes to rest.
				Rise = function(): number
					return Motion.Out(Progress(elapsed(), Timing.SLIDE * 0.6, Timing.STRIKE - Timing.SLIDE * 0.6))
				end,
				Flash = function(): number
					return BurstCard.Struck(since(), 0, Timing.FLASH)
				end,
			}),
		}),
	})
end

return StruckCard
