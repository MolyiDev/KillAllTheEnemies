--!nonstrict
-- The notice that a player's save was damaged and repaired: a panel in the middle of the screen over everything, the
-- warning, what happened and what to do, and HOLD TO CLOSE, the only way out (no EXIT, no B, no press on the dim: a
-- hold is what makes sure it was seen). No line inset round the panel. It comes forward out of the dim as the settings'
-- confirm does, the warning throws one ring, the words and the slab drop in after it (ScreenMotion).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local HoldButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HoldButton)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- Px at 1080, from the panel's top left corner.
local Layout = table.freeze({
	SIZE = Vector2.new(720, 470),
	WARNING = Vector2.new(360, 84),
	WARNING_SIZE = 96,
	TITLE_Y = 158,
	TITLE_SIZE = 40,
	BODY = Vector2.new(40, 196),
	BODY_SIZE = Vector2.new(640, 110),
	BODY_TEXT_SIZE = 24,
	-- A primary slab's 72 px face (78 with its rim), its word letter spaced, the key it is held by beside it.
	HOLD = Vector2.new(360, 384),
	HOLD_SIZE = Vector2.new(460, 78),
	HOLD_TEXT = 30,
	HOLD_TRACKING = 3,
	KEY = 38,
	KEY_GAP = 16,
	-- The room round the panel inside the group that fades it, for its glow and brackets (a CanvasGroup clips).
	MARGIN = 48,
})

local Timing = table.freeze({
	-- The window comes forward from a little small and goes back a little small, fading on the clock both ways.
	OPEN = 0.28,
	FADE = 0.2,
	FROM_SCALE = 0.94,
	CLOSE = 0.2,
	TO_SCALE = 0.97,
	-- Darker than a screen's: nothing behind it is to be read while it is up.
	DIM = 0.7,
	-- The warning lands from small and throws its one ring; the words and the slab drop in after it.
	WARNING_DELAY = 0.06,
	WARNING = 0.3,
	WARNING_FROM = 0.7,
	RING_DELAY = 0.2,
	RING = 0.55,
	RING_GROW = 30,
	TITLE_DELAY = 0.1,
	BODY_DELAY = 0.16,
	HOLD_DELAY = 0.24,
	WORDS = 0.3,
	DROP = ScreenMotion.Timing.PIECE_DROP,
	-- The slab catches the light as it lands.
	SHEEN_DELAY = 0.4,
	SHEEN = ScreenMotion.Timing.SHEEN,
	-- How much bigger the slab is held full.
	SWELL = 0.03,
	-- Every gesture of an open or a shut is over by now.
	SETTLED = 1.2,
})

-- The warning's gold, as its picture's.
local WARNING = Color3.fromRGB(255, 190, 60)
-- Broken by hand: left to wrap, a line ended on one word.
local BODY_TEXT = "Part of your save was damaged, so we repaired it.\n"
	.. "Something may be missing, but we kept a backup:\n"
	.. "tell a developer and they can put it back."

local SaveNoticeUI = {}

SaveNoticeUI.LEAVE_SECONDS = Timing.CLOSE + 0.05

-- HOLD TO CLOSE: the pink slab, the key it is held by (none on a touch screen), filling white as it is held.
local function holdSlab(state: Types.TState, landed: () -> number): TextButton
	local hold = state.Hold
	return create("TextButton")({
		Name = "Hold",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.HOLD.X, Layout.HOLD.Y),
		Size = UDim2.fromOffset(Layout.HOLD_SIZE.X, Layout.HOLD_SIZE.Y),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		ZIndex = 2,
		HoldButton.Pointer(hold),
		create("UIScale")({
			Scale = function()
				return 1 + Timing.SWELL * hold.Fill()
			end,
		}),
		Components.Slab({
			Kind = "Pink",
			Brackets = function()
				return hold.Fill()
			end,
			GlowTransparency = function()
				return 0.6 - 0.3 * hold.Fill()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Components.Sheen(landed, 4),
			create("Frame")({
				Name = "Content",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 5,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, Layout.KEY_GAP),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Components.WordKey(Enum.KeyCode.Space, { LayoutOrder = 1, ZIndex = 5 }),
				Components.PadGlyph(Enum.KeyCode.ButtonA, Layout.KEY, { LayoutOrder = 1, ZIndex = 5 }),
				Lettered.Tracked({
					Text = "HOLD TO CLOSE",
					Size = Layout.HOLD_TEXT,
					Tracking = Layout.HOLD_TRACKING,
					Color = Components.SlabColor("Pink"),
					Name = "Word",
					LayoutOrder = 2,
					ZIndex = 5,
				}),
			}),
			HoldButton.Face(hold, state.Now, Palette.White, 3),
		}),
		HoldButton.Ring(hold, state.Now, Palette.Pink),
	}) :: TextButton
end

-- The screen's pieces, built once.
function SaveNoticeUI.Build(state: Types.TState): { Instance }
	-- Seconds since it was opened or shut, held once every gesture is over.
	local elapsed = derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), Timing.SETTLED)
	end)
	local shown = derive(function(): number
		if state.IsOpen() then return Motion.Out(Progress(elapsed(), 0, Timing.FADE)) end
		return 1 - Progress(elapsed(), 0, Timing.CLOSE)
	end)
	-- 0 to 1 as a piece's own gesture runs after it opens; all done while it shuts.
	local function since(delay: number, seconds: number): number
		if not state.IsOpen() then return 1 end
		return Progress(elapsed(), delay, seconds)
	end
	-- Px a piece that drops in a beat after the window still stands off its place (above it), and how faded.
	local function dropping(delay: number): number
		return -math.round(Timing.DROP * (1 - Motion.Decelerate(since(delay, Timing.WORDS))))
	end
	local function faded(delay: number): number
		if not state.IsOpen() then return 1 - shown() end
		return 1 - Motion.Out(since(delay, Timing.WORDS))
	end
	local landed = derive(function(): number
		return since(Timing.SHEEN_DELAY, Timing.SHEEN)
	end)

	local warning = create("Frame")({
		Name = "Warning",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.WARNING.X, Layout.WARNING.Y),
		Size = UDim2.fromOffset(Layout.WARNING_SIZE, Layout.WARNING_SIZE),
		BackgroundTransparency = 1,
		ZIndex = 2,
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local grow = 2 * Timing.RING_GROW * Motion.Out(since(Timing.RING_DELAY, Timing.RING))
				return UDim2.new(0.8, grow, 0.8, grow)
			end,
			BackgroundTransparency = 1,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke")({
				Color = WARNING,
				Thickness = 2,
				Transparency = function()
					if not state.IsOpen() then return 1 end
					return Lerp(0.2, 1, Motion.Out(since(Timing.RING_DELAY, Timing.RING)))
				end,
			}),
		}),
		Components.Picture(EIcons.Warning, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Components.PictureBox(Layout.WARNING_SIZE),
			ImageTransparency = function()
				return faded(Timing.WARNING_DELAY)
			end,
			create("UIScale")({
				Scale = function()
					return Lerp(Timing.WARNING_FROM, 1, Motion.OutBack(since(Timing.WARNING_DELAY, Timing.WARNING)))
				end,
			}),
		}),
	})

	local window = create("Frame")({
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 2,
		create("UIScale")({
			Scale = function()
				if state.IsOpen() then
					return Lerp(Timing.FROM_SCALE, 1, Motion.Decelerate(Progress(elapsed(), 0, Timing.OPEN)))
				end
				return Lerp(1, Timing.TO_SCALE, Motion.Accelerate(Progress(elapsed(), 0, Timing.CLOSE)))
			end,
		}),
		create("CanvasGroup")({
			Name = "Chrome",
			Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
			Size = UDim2.new(1, 2 * Layout.MARGIN, 1, 2 * Layout.MARGIN),
			BackgroundTransparency = 1,
			GroupTransparency = function()
				return 1 - shown()
			end,
			Components.Panel({ Brackets = true, Tall = true, HasInsetLine = false }, {
				Name = "Panel",
				Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
				Size = UDim2.new(1, -2 * Layout.MARGIN, 1, -2 * Layout.MARGIN),
			}),
		}),
		warning,
		-- Words fade by their own ink; the slab, built of many pieces, fades in a group. The title slides in from the
		-- left as every title does (ScreenMotion.Title).
		Lettered.Words({
			Name = "Title",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local slide = ScreenMotion.Title(state.IsOpen(), elapsed(), Timing.TITLE_DELAY)
				return UDim2.fromOffset(Layout.SIZE.X / 2 + math.round(slide), Layout.TITLE_Y)
			end,
			Size = Layout.TITLE_SIZE,
			MaxWidth = Layout.SIZE.X - 40,
			Color = Palette.Gold,
			Text = "YOUR SAVE WAS REPAIRED",
			ZIndex = 2,
			TextTransparency = function()
				return faded(Timing.TITLE_DELAY)
			end,
		}),
		create("TextLabel")({
			Name = "Body",
			Position = function()
				return UDim2.fromOffset(Layout.BODY.X, Layout.BODY.Y + dropping(Timing.BODY_DELAY))
			end,
			Size = UDim2.fromOffset(Layout.BODY_SIZE.X, Layout.BODY_SIZE.Y),
			BackgroundTransparency = 1,
			FontFace = Font.DisplayBold,
			TextSize = Layout.BODY_TEXT_SIZE,
			TextColor3 = Palette.Lavender,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			Text = BODY_TEXT,
			ZIndex = 2,
			TextTransparency = function()
				return faded(Timing.BODY_DELAY)
			end,
		}),
		create("CanvasGroup")({
			Name = "HoldGroup",
			Position = function()
				return UDim2.fromOffset(-Layout.MARGIN, dropping(Timing.HOLD_DELAY) - Layout.MARGIN)
			end,
			Size = UDim2.new(1, 2 * Layout.MARGIN, 1, 2 * Layout.MARGIN),
			BackgroundTransparency = 1,
			ZIndex = 3,
			GroupTransparency = function()
				return faded(Timing.HOLD_DELAY)
			end,
			create("Frame")({
				Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
				Size = UDim2.new(1, -2 * Layout.MARGIN, 1, -2 * Layout.MARGIN),
				BackgroundTransparency = 1,
				holdSlab(state, landed),
			}),
		}),
	})

	return {
		-- Modal: in first person the engine holds the mouse at the centre unless a visible button says otherwise. A
		-- press on it does nothing: the hold is the only way out.
		create("TextButton")({
			Name = "Dim",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Modal = true,
			Selectable = false,
			Text = "",
			BackgroundTransparency = function()
				return 1 - Timing.DIM * shown()
			end,
		}),
		create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			ZIndex = 2,
			create("UIScale")({ Scale = state.Scale }),
			window,
		}),
	}
end

return SaveNoticeUI
