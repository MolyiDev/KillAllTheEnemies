--!nonstrict
-- A title just won, on a toast in the surprise gift's place on the right (one of them is up at a time): a card in the
-- title's rarity under NEW TITLE, the title drawn as its look draws it, what it took, WEAR and an X, and how many more
-- came with it. It slides in from the right edge with one flash and one ring as NEW TITLE stamps onto its top edge; the
-- title stamps down onto it from big, lit white as it lands and cooling into its own colours, the rest dealt round it,
-- and the light crosses WEAR; its time drains along its foot. WEAR lifts it away with a flash, swelling as it fades; the
-- X, its time running out and standing aside slide it back out. Nothing is decided here: the controller asks for the
-- wear.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
-- The party invite card's bar track.
local BAR_TRACK = Color3.fromRGB(58, 50, 86)

-- Px at 1080: the card from the screen's top right (its right edge as the gift's, the same place: only one is up), the
-- rest from the card's top left.
local Layout = table.freeze({
	CARD = Vector2.new(38, 520),
	SIZE = Vector2.new(392, 150),
	-- NEW TITLE, a header stamp (UI/Stamp) on the middle of the top edge: clear of the card's corner brackets and the X.
	TAG = Vector2.new(196, 0),
	-- The title's middle and size, shrunk to fit inside the X and the card's other edge.
	TITLE = Vector2.new(196, 54),
	TITLE_TEXT = 40,
	TITLE_WIDTH = 300,
	-- What it took, under it: TextScaled in its box, so a phone's Text Size never grows it past the box.
	LINE_Y = 88,
	LINE_TEXT = 20,
	-- WEAR on the bottom right, +N MORE on the bottom left, standing on the same line as WEAR's foot.
	WEAR = Vector2.new(322, 120),
	WEAR_SIZE = Vector2.new(112, 32),
	WEAR_TEXT = 20,
	MORE = Vector2.new(20, 136),
	MORE_TEXT = 20,
	-- The caps' foot stands this far over the label's: the line's room for descenders.
	MORE_DROP = 3,
	-- Its time, draining along the foot of the face from one side to the other, inside the card's edge (its rim and
	-- edge, 4 px), its ends rounded as the face's corners are.
	BAR_INSET = 4,
	BAR_HEIGHT = 4,
	CLOSE = Vector2.new(368, 24),
	CLOSE_SIZE = 28,
	CLOSE_BAR = Vector2.new(11, 2),
	MARGIN = 70,
	PAD_KEY = 20,
})

-- The card lands this long after it starts coming in: its flash, its ring and its header's stamp.
local LAND_SECONDS = 0.3

local Gesture = table.freeze({
	-- In, as the gift's: from TRAVEL px out, decelerating, then one flash and one ring as it lands.
	IN = 0.42,
	TRAVEL = 140,
	LAND = LAND_SECONDS,
	FLASH = 0.2,
	FLASH_PEAK = 0.6,
	RING = 0.5,
	RING_GROW = 26,
	DEAL = 0.32,
	FROM = 0.6,
	SLIDE = 18,
	LINE_DELAY = 0.5,
	WEAR_DELAY = 0.56,
	-- NEW TITLE lands with the card (its flash and ring); the light crosses WEAR as the title's own light dies.
	TAG_DELAY = LAND_SECONDS - Stamp.LANDS_AFTER,
	SHEEN_DELAY = 1.05,
	SHEEN = 0.7,
	-- The title stamps down from STAMP_FROM over STAMP, in by STAMP_FADE of it, then punches PUNCH and is lit white,
	-- cooling over LIT.
	TITLE_DELAY = 0.3,
	STAMP = 0.16,
	STAMP_FROM = 1.8,
	STAMP_FADE = 0.4,
	PUNCH = 0.12,
	PUNCH_SECONDS = 0.32,
	LIT = 0.7,
	-- Out: WEAR swells it as it fades; the X and standing aside slide it back out.
	WORN = 0.3,
	WORN_SWELL = 0.08,
	OUT = 0.24,
	LAPSE = 8,
	HURRY = 3,
})

local Toast = {}

Toast.ARRIVE_SECONDS = Gesture.TITLE_DELAY + Gesture.STAMP + Gesture.LIT
Toast.LEAVE_SECONDS = math.max(Gesture.OUT, Gesture.WORN, Gesture.FLASH)
-- The title lands this long after the toast starts coming in: the controller sounds it then.
Toast.STAMP_SECONDS = Gesture.TITLE_DELAY + Gesture.STAMP
Toast.LAPSE_SECONDS = Gesture.LAPSE
-- The highest it reaches on the 1080 page (its ring, its tag), for what shares the right of the screen with it.
Toast.TOP = Layout.CARD.Y - math.max(Gesture.RING_GROW, Stamp.Timing.FROM * Stamp.HeaderLook.HEIGHT / 2 - Layout.TAG.Y)
-- The pad's button for WEAR while it is up (the gift toast's, which is never up with it).
Toast.PAD_KEY = Enum.KeyCode.ButtonL2

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 5,
		props,
	})
end

local function motionOf(state: Types.TToastState): (() -> number, () -> number, () -> number, () -> number)
	local elapsed = derive(function(): number
		return state.Now() - state.ShownAt()
	end)
	local left = derive(function(): number
		return state.Now() - state.GoneAt()
	end)
	local isWorn = derive(function(): boolean
		return state.Answer() == "Wear"
	end)
	local isUp = derive(function(): boolean
		return state.GoneAt() < state.ShownAt()
	end)
	local shown = derive(function(): number
		if isUp() then return Motion.Out(Progress(elapsed(), 0, Gesture.IN)) end
		return 1 - Progress(left(), 0, if isWorn() then Gesture.WORN else Gesture.OUT)
	end)
	local away = derive(function(): number
		if isUp() then return 1 - Motion.Decelerate(Progress(elapsed(), 0, Gesture.IN)) end
		if isWorn() then return 0 end
		return Motion.Accelerate(Progress(left(), 0, Gesture.OUT))
	end)
	local swell = derive(function(): number
		if isUp() or not isWorn() then return 0 end
		return Gesture.WORN_SWELL * Motion.Decelerate(Progress(left(), 0, Gesture.WORN))
	end)

	return shown, away, swell, elapsed
end

local function dealtOf(elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return Motion.Decelerate(Progress(elapsed(), delay, Gesture.DEAL))
	end)
end

local function wearButton(actions: Types.TToastActions, elapsed, isUp): TextButton
	local hand = Hand.React("Operate")
	local size = Layout.WEAR_SIZE
	local dealt = dealtOf(elapsed, Gesture.WEAR_DELAY)
	local call = derive(function(): number
		local t = Progress(elapsed(), Gesture.SHEEN_DELAY, Gesture.SHEEN)
		return if t > 0 and t < 1 then t else 1
	end)

	return Components.Button({
		Name = "Wear",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.WEAR.X, Layout.WEAR.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Interactable = isUp,
		Activated = function()
			hand.Commit()
			actions.Wear()
		end,
		hand.Events,
		Components.PadGlyph(Toast.PAD_KEY, Layout.PAD_KEY, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(1, 0),
			ZIndex = 8,
		}),
		create("UIScale")({
			Scale = function()
				return (Gesture.FROM + (1 - Gesture.FROM) * dealt()) * hand.Scale()
			end,
		}),
		Components.Slab({
			Kind = "Go",
			GlowTransparency = function()
				return 0.6 - 0.3 * math.max(hand.Light(), Motion.Bump(call()))
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 5,
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(Hand.Sheen(hand, call), 3, size.X / size.Y),
			Lettered.Tracked({
				Text = "WEAR",
				Size = Layout.WEAR_TEXT,
				Tracking = 2,
				Color = Components.SlabColor("Go"),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				ZIndex = 6,
			}),
		}),
	}) :: TextButton
end

local function closeButton(actions: Types.TToastActions, elapsed, isUp): TextButton
	local hand = Hand.React("Operate")
	local dealt = dealtOf(elapsed, Gesture.WEAR_DELAY)
	local size = Layout.CLOSE_SIZE

	local function bar(rotation: number): Frame
		return create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.CLOSE_BAR.X, Layout.CLOSE_BAR.Y),
			Rotation = function()
				return rotation + 90 * hand.Rise()
			end,
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 11,
		})
	end

	return Components.Button({
		Name = "Close",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.CLOSE.X, Layout.CLOSE.Y),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Interactable = isUp,
		Activated = function()
			hand.Commit()
			actions.Close()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return math.max(dealt() * hand.Scale(), 0.01)
			end,
		}),
		Components.Slab({
			Kind = "Pink",
			GlowTransparency = function()
				return 0.6 - 0.2 * hand.Light()
			end,
		}, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 10,
			bar(45),
			bar(-45),
		}),
	}) :: TextButton
end

local function timeBar(elapsed: () -> number): Frame
	local inset = Layout.BAR_INSET
	local size = Vector2.new(Layout.SIZE.X - 2 * inset, Layout.BAR_HEIGHT)
	local left = derive(function(): number
		return math.clamp(1 - elapsed() / Gesture.LAPSE, 0, 1)
	end)

	return create("Frame")({
		Name = "Track",
		Position = UDim2.fromOffset(inset, Layout.SIZE.Y - inset - size.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = BAR_TRACK,
		BorderSizePixel = 0,
		ZIndex = 4,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		create("Frame")({
			Name = "Fill",
			Size = function()
				return UDim2.fromOffset(math.round(size.X * left()), size.Y)
			end,
			BackgroundColor3 = function()
				local hurry = Gesture.HURRY / Gesture.LAPSE
				return Palette.Pink:Lerp(Palette.Gold, math.min(left() / hurry, 1))
			end,
			BorderSizePixel = 0,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		}),
	})
end

-- The title stamping down: drawn anew for each title shown, its clock the toast's.
local function stampedTitle(state: Types.TToastState, elapsed: () -> number): Frame
	local stamp = derive(function(): number
		local t = elapsed()
		if t < Gesture.TITLE_DELAY then return -1 end
		return Progress(t, Gesture.TITLE_DELAY, Gesture.STAMP)
	end)
	local punch = derive(function(): number
		return Motion.Bump((elapsed() - Gesture.TITLE_DELAY - Gesture.STAMP) / Gesture.PUNCH_SECONDS)
	end)
	local lit = derive(function(): number
		local t = elapsed() - Gesture.TITLE_DELAY - Gesture.STAMP
		if t < 0 then return 0 end
		local left = 1 - Progress(t, 0, Gesture.LIT)
		return left * left
	end)

	return create("Frame")({
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.TITLE.X, Layout.TITLE.Y),
		Size = UDim2.fromOffset(Layout.TITLE_WIDTH, Layout.TITLE_TEXT),
		BackgroundTransparency = 1,
		ZIndex = 6,
		create("UIScale")({
			Scale = function()
				local t = stamp()
				if t < 0 then return Gesture.STAMP_FROM end
				return Gesture.STAMP_FROM - (Gesture.STAMP_FROM - 1) * t * t + Gesture.PUNCH * punch()
			end,
		}),
		derive(function()
			local entry = TitlesCore.ById[state.Title()]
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
						Clock = state.Now,
						Flash = lit,
						Transparency = function()
							local t = stamp()
							return if t < 0 then 1 else 1 - math.min(t / Gesture.STAMP_FADE, 1)
						end,
					}, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						ZIndex = 6,
					}),
				})
			end)
		end),
	})
end

function Toast.Build(state: Types.TToastState, actions: Types.TToastActions): ScreenGui
	local shown, away, swell, elapsed = motionOf(state)
	local isUp = derive(function(): boolean
		return state.GoneAt() < state.ShownAt()
	end)
	local landed = derive(function(): number
		local t = elapsed()
		return if t < Gesture.LAND then 1 else Progress(t, Gesture.LAND, Gesture.FLASH)
	end)
	local ringed = derive(function(): number
		return Progress(elapsed(), Gesture.LAND, Gesture.RING)
	end)
	local wornFlash = derive(function(): number
		if state.Answer() ~= "Wear" then return 1 end
		return Progress(state.Now(), state.GoneAt(), Gesture.FLASH)
	end)
	local entry = derive(function(): TitlesCore.TTitle?
		return TitlesCore.ById[state.Title()]
	end)
	local rarity = derive(function()
		local current = entry()
		return Theme.Rarities[if current then current.Rarity else "Common"]
	end)
	local accent = derive(function(): Color3
		return rarity().Accent
	end)
	local size = Layout.SIZE
	local margin = Layout.MARGIN
	local tagFall, tagStruck = Stamp.FromMoment(elapsed, function(): number?
		return Gesture.TAG_DELAY
	end)
	local lineDealt = dealtOf(elapsed, Gesture.LINE_DELAY)

	local cardFrame = Components.Card({
		Accent = accent,
		Tint = 0.3,
		Brackets = true,
		GlowTransparency = 0.6,
	}, {
		Name = "Card",
		Position = UDim2.fromOffset(margin, margin),
		Size = UDim2.fromOffset(size.X, size.Y),
		ZIndex = 3,
		Stamp.Build({
			IsHeader = true,
			Accent = accent,
			IsInk = function(): boolean
				return rarity().IsInk == true
			end,
			Text = function(): string
				return `NEW {rarity().Text} TITLE`
			end,
			Fall = tagFall,
			Struck = tagStruck,
			ZIndex = 7,
		}, {
			Position = UDim2.fromOffset(Layout.TAG.X, Layout.TAG.Y),
		}),
		stampedTitle(state, elapsed),
		label({
			Name = "Line",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(Layout.TITLE.X + math.round(Gesture.SLIDE * (1 - lineDealt())), Layout.LINE_Y)
			end,
			Size = UDim2.fromOffset(size.X - 40, Layout.LINE_TEXT),
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			FontFace = Font.DisplayBold,
			TextColor3 = Palette.Lavender,
			TextTransparency = function()
				return 1 - lineDealt()
			end,
			Text = function()
				local current = entry()
				return if current then TitlesCore.DescriptionOf(current) else ""
			end,
		}),
		label({
			Name = "More",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromOffset(Layout.MORE.X, Layout.MORE.Y + Layout.MORE_DROP),
			Size = UDim2.fromOffset(180, Layout.MORE_TEXT),
			TextSize = Layout.MORE_TEXT,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			TextColor3 = Palette.Gold,
			TextTransparency = function()
				return 1 - lineDealt()
			end,
			Visible = function()
				return state.More() > 0
			end,
			AutoLocalize = false,
			Text = function()
				return Translate.F("+{count} MORE", { count = state.More() })
			end,
		}),
		wearButton(actions, elapsed, isUp),
		timeBar(elapsed),
		closeButton(actions, elapsed, isUp),
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			Visible = function()
				return landed() < 1 or wornFlash() < 1
			end,
			BackgroundTransparency = function()
				local t = math.min(landed(), wornFlash())
				return 1 - Gesture.FLASH_PEAK * (1 - t) * (1 - t)
			end,
			ZIndex = 9,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		}),
	})

	local ring = create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local grow = math.round(Gesture.RING_GROW * Motion.Decelerate(ringed()))
			return UDim2.fromOffset(size.X + 2 * grow, size.Y + 2 * grow)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return ringed() > 0 and ringed() < 1
		end,
		ZIndex = 2,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
		create("UIStroke")({ Color = accent, Thickness = 2, Transparency = ringed }),
	})

	return create("ScreenGui")({
		Name = "TitleToast",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- Over the lobby's HUD, under its screens (5): it stands aside while one is up.
		DisplayOrder = 4,
		Enabled = function()
			return shown() > 0
		end,
		create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5),
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = state.Scale }),
			create("Frame")({
				Name = "Holder",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.fromOffset(
						1920 - (state.RightMargin() or Layout.CARD.X) - size.X / 2 + math.round(Gesture.TRAVEL * away()),
						Layout.CARD.Y + size.Y / 2
					)
				end,
				Size = UDim2.fromOffset(size.X + 2 * margin, size.Y + 2 * margin),
				BackgroundTransparency = 1,
				Interactable = isUp,
				create("UIScale")({
					Scale = function()
						return 1 + swell()
					end,
				}),
				Components.FadeGroup("Content", shown, { Size = UDim2.fromScale(1, 1) }, {
					cardFrame,
					ring,
				}),
			}),
		}),
	})
end

return Toast
