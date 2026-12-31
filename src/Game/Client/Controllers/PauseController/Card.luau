-- The PAUSED card (PauseController): the pause mark, PAUSED and who holds the match, on a panel over the crosshair. It
-- reads `state` and decides nothing. Laid out at 1080 from the screen's middle: the caller scales it (`scale`) by the
-- HUD's scale.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TextSizeBoost = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextSizeBoost)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- Px at 1080.
local Layout = table.freeze({
	-- The card's middle as a share of the screen's height: over the crosshair, well under the wave plate.
	MIDDLE_SHARE = 0.36,
	-- Its height; its width is its words' (Card.Measure) and the air round them.
	HEIGHT = 132,
	-- Room round the card inside the group that fades it, for its glow, brackets and ring (a CanvasGroup clips).
	MARGIN = 48,
	PICTURE = 76,
	PICTURE_X = 66,
	TEXT_X = 124,
	-- Past the widest line, as much air as the mark has on its left (PICTURE_X - PICTURE / 2), and a little more for
	-- the brackets' bend.
	RIGHT = 34,
	TITLE_TOP = 22,
	TITLE = 44,
	LINE_TOP = 78,
	LINE = 22,
})

-- Seconds, each from the hold starting or ending.
local Timing = table.freeze({
	-- It grows in from IN_SCALE and fades in, with no overshoot; it leaves a little small.
	IN = 0.22,
	IN_SCALE = 0.6,
	OUT = 0.28,
	OUT_SCALE = 0.94,
	-- One white flash on the face and one ring thrown off it as it lands, then one light across it.
	FLASH = 0.32,
	RING = 0.5,
	RING_GROWTH = 28,
	SHEEN_DELAY = 0.25,
	SHEEN = 0.7,
})
local RING_LINE = 3

export type TState = {
	Now: () -> number,
	IsHeld: () -> boolean,
	-- UiClock stamps of the hold starting and ending.
	HeldAt: () -> number,
	ReleasedAt: () -> number,
	-- Who holds it, as the card says.
	Line: () -> string,
	-- The widest of PAUSED and the line, px at 1080 (Card.Measure).
	TextWidth: () -> number,
}

local Card = {}

Card.Timing = Timing
-- A usual name's line, px at 1080: the card's words where a measure fails, and what its sheen is leaned for.
Card.USUAL_TEXT_WIDTH = 330
-- How long the card moves after the hold starts or ends.
Card.MOTION_SECONDS = math.max(Timing.IN, Timing.OUT, Timing.FLASH, Timing.RING, Timing.SHEEN_DELAY + Timing.SHEEN)

-- The width `line` (in the player's language) and PAUSED take, px at 1080: the widest of the two, so the card ends where its words do. Yields.
function Card.Measure(line: string): number
	local boost = TextSizeBoost()
	local params = Instance.new("GetTextBoundsParams")
	params.Width = 0
	params.Font = Font.Display
	params.Text = Translate.T("PAUSED")
	params.Size = Layout.TITLE - boost
	local title = TextService:GetTextBoundsAsync(params).X
	params.Font = Font.Bold
	params.Text = line
	params.Size = Layout.LINE - boost

	return math.ceil(math.max(title, TextService:GetTextBoundsAsync(params).X))
end

-- How far in the card is, 0 to 1.
local function presence(state: TState): number
	local t = state.Now()
	if state.IsHeld() then return Motion.Out(Progress(t, state.HeldAt(), Timing.IN)) end
	return 1 - Motion.Out(Progress(t, state.ReleasedAt(), Timing.OUT))
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		props,
	})
end

-- Since the hold started, 0 to 1 over `seconds` (after `delay`); 1 once it has ended.
local function since(state: TState, seconds: number, delay: number?): number
	return if state.IsHeld() then Progress(state.Now(), state.HeldAt(), seconds, delay) else 1
end

local function ring(state: TState): Frame
	return create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Size = function()
			local grow = math.round(Timing.RING_GROWTH * Motion.Out(since(state, Timing.RING)))
			return UDim2.new(1, 2 * grow, 1, 2 * grow)
		end,
		ZIndex = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
		create("UIStroke")({
			Color = Palette.Lavender,
			Thickness = RING_LINE,
			Transparency = function()
				local t = since(state, Timing.RING)
				return if t <= 0 or t >= 1 then 1 else Lerp(0.15, 1, t)
			end,
		}),
	})
end

local function width(state: TState): number
	return Layout.TEXT_X + state.TextWidth() + Layout.RIGHT
end

local function card(state: TState): Frame
	return create("Frame")({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			return UDim2.fromOffset(width(state), Layout.HEIGHT)
		end,
		BackgroundTransparency = 1,
		create("UIScale")({
			Scale = function()
				return Lerp(if state.IsHeld() then Timing.IN_SCALE else Timing.OUT_SCALE, 1, presence(state))
			end,
		}),
		ring(state),
		Components.Panel({ Brackets = true, HasInsetLine = false }, {
			Name = "Panel",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 1,
			Lettered.Picture({
				Picture = EIcons.Pause,
				Longest = Layout.PICTURE,
				LetterSize = Layout.TITLE,
				Color = Palette.Lavender,
				IsLetter = true,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, Layout.PICTURE_X, 0.5, 0),
				ZIndex = 4,
			}),
			Lettered.Words({
				Name = "Title",
				Position = UDim2.fromOffset(Layout.TEXT_X, Layout.TITLE_TOP),
				Text = "PAUSED",
				Size = Layout.TITLE,
				Color = Palette.Lavender,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 5,
			}),
			label({
				Name = "Line",
				Position = UDim2.fromOffset(Layout.TEXT_X, Layout.LINE_TOP),
				Size = UDim2.new(1, -Layout.TEXT_X, 0, Layout.LINE + 6),
				FontFace = Font.Bold,
				TextSize = Layout.LINE,
				TextColor3 = Palette.Lavender,
				TextTruncate = Enum.TextTruncate.AtEnd,
				-- Built in the player's language, a name in it.
				AutoLocalize = false,
				Text = state.Line,
				ZIndex = 5,
			}),
			-- The sheen takes one aspect: a usual card's, as a few degrees off on another is not seen.
			Components.Sheen(function()
				return since(state, Timing.SHEEN, Timing.SHEEN_DELAY)
			end, 6, (Layout.TEXT_X + Card.USUAL_TEXT_WIDTH + Layout.RIGHT) / Layout.HEIGHT),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 7,
				BackgroundTransparency = function()
					local left = 1 - since(state, Timing.FLASH)
					return 1 - 0.7 * left * left
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			}),
		}),
	})
end

-- The card's root, full screen at 1080 under `scale` (a UIScale the caller sizes).
function Card.Build(state: TState, scale: UIScale): Frame
	return create("Frame")({
		Name = "Root",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		scale,
		Components.FadeGroup("Fade", function(): number
			return presence(state)
		end, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, Layout.MIDDLE_SHARE),
			Size = function()
				return UDim2.fromOffset(width(state) + 2 * Layout.MARGIN, Layout.HEIGHT + 2 * Layout.MARGIN)
			end,
		}, { card(state) }),
	})
end

return Card
