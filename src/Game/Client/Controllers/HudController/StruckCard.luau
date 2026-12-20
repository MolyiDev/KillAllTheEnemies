--!nonstrict
-- The match's big notice (an achievement finished, a difficulty opened): the orders' notice (OrderToast) made bigger
-- and rarer, in the same corner and the same queue. Its card slides in with its emblem still dull, breaking out of the
-- card's end; the emblem is struck, bursting out with rays turning behind it, a ring and chips thrown off it, and the
-- card takes its colour; what is on the card's strip flashes after it.
--
-- It runs off the notice's own clock (state.Order), so it waits under a boss's scene as an order's does.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Medal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Medal)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local OrderLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.OrderLook)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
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
	Kicker: () -> string,
	Title: () -> string,
	-- The strike's sound (SoundsCore.PlayUINamed).
	Sound: { string },
	-- What is struck, EMBLEM px a side, from its Moment.
	Emblem: (moment: TMoment) -> any,
	-- What lies on the strip; `flash` is each piece's, 1 as it is lit to 0, in order.
	Strip: (flash: (order: number) -> number) -> any,
}

-- In px at 1080: the card's place (an order's, its foot on the same line) and size, the emblem's middle and width,
-- and the words from the card's top left.
local Layout = table.freeze({
	LEFT = 40,
	-- On a touch screen an order's place is under the thumb on the stick: the card's middle stands this far left of
	-- the screen's, clear of the Gold counter, and past the stick wherever the screen is wide enough.
	TOUCH_FROM_MIDDLE = 470,
	TOP = 864,
	SIZE = Vector2.new(540, 136),
	EMBLEM = Vector2.new(86, 68),
	EMBLEM_SIZE = 178,
	RAYS = 430,
	WORDS_X = 188,
	KICKER_Y = 14,
	KICKER_TEXT = 21,
	TITLE_Y = 40,
	TITLE_SIZE = Vector2.new(336, 38),
	TITLE_TEXT = 36,
	STRIP_Y = 88,
	STRIP_HEIGHT = 34,
	STRIP_PAD = 12,
	STRIP_ITEM = 27,
})

-- Seconds from the card's start: in as an order's, then the emblem draws in over WIND and is struck at STRIKE.
local Timing = table.freeze({
	SLIDE = 0.34,
	STRIKE = 0.86,
	WIND = 0.14,
	DRAWN = 0.84,
	BURST = 1.42,
	SETTLE = 0.34,
	FLASH = 0.45,
	MARK = 0.2,
	RING = 0.55,
	RING_REACH = 84,
	RAYS_IN = 0.4,
	-- The rays stay this long after the strike, then go with no hurry.
	RAYS_STAY = 2.6,
	RAYS_OUT = 0.8,
	RAYS_TURN = 12,
	DIP = 6,
	DIP_SECONDS = 0.2,
	ITEMS_AFTER = 0.28,
	ITEM_STEP = 0.1,
	ITEM_FLASH = 0.35,
	LEAVE = 0.3,
	HOLD = 5.4,
	SHORT_HOLD = 3.2,
})
local AWAY = Layout.LEFT + Layout.SIZE.X + 80
local TOUCH_AWAY = 1200
local CHIPS = 16
local Chip = table.freeze({ SIZE_MIN = 7, SIZE_MAX = 14, SPEED = 900, DRAG = 4.2, FALL = 240, SPIN = 300, LIFE = 0.9 })
-- The card's colour until the strike, a medal not earned's on the lobby's wall.
local LOCKED = Color3.fromRGB(96, 80, 152)

local StruckCard = {}

-- For what is drawn in it: the emblem's side, the strip's height and a picture on it.
StruckCard.EMBLEM = Layout.EMBLEM_SIZE
StruckCard.STRIP_HEIGHT = Layout.STRIP_HEIGHT
StruckCard.STRIP_ITEM = Layout.STRIP_ITEM
-- How long a card stays past its strike: shorter while another waits behind it.
StruckCard.HOLD = Timing.HOLD
StruckCard.SHORT_HOLD = Timing.SHORT_HOLD

-- A card's whole life, for one held `hold` seconds past its strike.
function StruckCard.Seconds(hold: number): number
	return Timing.STRIKE + hold + Timing.LEAVE
end

-- 1 at `at`, gone `length` later with no overshoot.
local function punch(now: number, at: number, length: number): number
	local t = (now - at) / length
	if t < 0 or t > 1 then return 0 end
	return (1 - t) * (1 - t)
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 5,
		props,
	})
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

	local rays = derive(function(): number
		local t = since()
		return Progress(t, 0, Timing.RAYS_IN) * (1 - Progress(t, Timing.RAYS_STAY, Timing.RAYS_OUT))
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
		if t >= 0 then return 1 + (Timing.BURST - 1) * (1 - Motion.Decelerate(math.clamp(t / Timing.SETTLE, 0, 1))) end
		return 1 - (1 - Timing.DRAWN) * Motion.Out(math.clamp((t + Timing.WIND) / Timing.WIND, 0, 1))
	end)

	return create("Frame")({
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local dip = Timing.DIP * punch(since(), 0, Timing.DIP_SECONDS)
			local y = Layout.TOP + Layout.SIZE.Y / 2 + math.round(dip)
			if Pad.IsTouch() then
				return UDim2.new(0.5, -Layout.TOUCH_FROM_MIDDLE - math.round(TOUCH_AWAY * away()), 0, y)
			end
			return UDim2.fromOffset(Layout.LEFT + Layout.SIZE.X / 2 - math.round(AWAY * away()), y)
		end,
		Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
		BackgroundTransparency = 1,
		Visible = isShown,
		-- Behind the card: the light the emblem throws.
		create("ImageLabel")({
			Name = "Rays",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.EMBLEM.X, Layout.EMBLEM.Y),
			Size = function()
				local side = math.round(Layout.RAYS * (0.5 + 0.5 * Motion.Decelerate(rays())))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundTransparency = 1,
			Image = Icons.SHOWCASE,
			ImageRectOffset = Icons.ShowcaseCells.Rays.Offset,
			ImageRectSize = Icons.ShowcaseCells.Rays.Size,
			ImageColor3 = function()
				return accent():Lerp(Palette.White, 0.25)
			end,
			ImageTransparency = function()
				return 1 - 0.75 * rays()
			end,
			Rotation = function()
				return since() * Timing.RAYS_TURN
			end,
			Visible = function()
				return rays() > 0
			end,
			ZIndex = 1,
		}),
		Components.Card({
			Accent = cardAccent,
			GlowTransparency = function()
				return (if isStruck() then 0.45 else 0.7) - 0.45 * punch(since(), 0, Timing.FLASH)
			end,
			Tint = 0.34,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
			Components.Sheen(function(): number
				return Progress(since(), 0.08, 0.6)
			end, 4, Layout.SIZE.X / Layout.SIZE.Y),
			label({
				Name = "Kicker",
				Position = UDim2.fromOffset(Layout.WORDS_X, Layout.KICKER_Y),
				Size = UDim2.fromOffset(Layout.TITLE_SIZE.X, Layout.KICKER_TEXT),
				TextSize = TextFit.Fit(spec.Kicker, Layout.KICKER_TEXT, Layout.TITLE_SIZE.X),
				TextColor3 = function()
					return Palette.Lavender:Lerp(
						accent():Lerp(Palette.White, 0.3),
						Progress(elapsed(), Timing.STRIKE, Timing.MARK)
					)
				end,
				-- Built by its owner in the player's language (a rarity in a sentence).
				AutoLocalize = false,
				Text = spec.Kicker,
			}),
			label({
				Name = "Title",
				Position = UDim2.fromOffset(Layout.WORDS_X, Layout.TITLE_Y),
				Size = UDim2.fromOffset(Layout.TITLE_SIZE.X, Layout.TITLE_SIZE.Y),
				TextScaled = true,
				Text = spec.Title,
				create("UITextSizeConstraint")({ MaxTextSize = Layout.TITLE_TEXT }),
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
					return punch(since(), Timing.ITEMS_AFTER + Timing.ITEM_STEP * (order - 1), Timing.ITEM_FLASH)
				end),
			}),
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
			Name = "Emblem",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.EMBLEM.X, Layout.EMBLEM.Y),
			Size = UDim2.fromOffset(Layout.EMBLEM_SIZE, Layout.EMBLEM_SIZE),
			BackgroundTransparency = 1,
			ZIndex = 9,
			create("UIScale")({ Scale = emblemScale }),
			spec.Emblem({
				Since = since,
				IsStruck = isStruck,
				-- Up the last of the way as the card comes to rest.
				Rise = function(): number
					return Motion.Out(Progress(elapsed(), Timing.SLIDE * 0.6, Timing.STRIKE - Timing.SLIDE * 0.6))
				end,
				Flash = function(): number
					return punch(since(), 0, Timing.FLASH)
				end,
			}),
		}),
	})
end

return StruckCard
