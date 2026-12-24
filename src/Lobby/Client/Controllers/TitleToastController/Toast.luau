--!nonstrict
-- A title just won, on a toast in the offers' place on the right (one of them is up at a time), in the announcements'
-- family (UI/BurstCard): the card slides in from the right edge, and the title itself is the picture: it falls onto the
-- card's middle from big, lit white as it lands and cooling into its own colours, over rays as strong as it is rare.
-- What it is (its rarity, NEW TITLE, how many more came with it), what it took, WEAR and the X follow quietly. It comes,
-- waits and goes as every toast does (UI/ToastParts). Nothing is decided here: the controller asks for the wear.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
local ToastParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ToastParts)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local Types = require(script.Parent.Types)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress

-- Px at 1080: the card from the screen's top right (its right edge and its foot the offers': only one is up), the rest
-- from the card's top left. It is as wide as the widest of its title, its header and its row, between LEAST and WIDEST.
local Layout = table.freeze({
	CARD = Vector2.new(38, 520),
	-- Near the 392 it was before the family's look: at up to 580 it took too much of the lobby's right side (the user).
	LEAST = 380,
	WIDEST = 450,
	HEIGHT = 158,
	-- The title's middle and size, shrunk to stay inside the X and as far in from the other end; the burst behind it is a
	-- picture's of BURST px.
	TITLE_Y = 56,
	TITLE_TEXT = 50,
	TITLE_SIDE = 60,
	BURST = 150,
	-- The header's left end on the top edge, and the gap to the +N MORE beside it.
	HEADER_X = 12,
	HEADER_GAP = 4,
	HEADER_HEIGHT = 28,
	HEADER_TEXT = 20,
	-- Kept clear at the top edge's right end, for the X under it.
	TOP_RIGHT = 50,
	-- The row: what it took on the left, WEAR on the right.
	ROW_Y = 120,
	LINE_X = 20,
	LINE_HEIGHT = 52,
	LINE_GAP = 14,
	WEAR = Vector2.new(128, 44),
	WEAR_TEXT = 26,
	WEAR_RIGHT = 14,
})

-- Seconds. The title is down at the offers' strike; WEAR and the X grow in BUTTON after it, +N MORE unrolls MORE after
-- the header; the light crosses WEAR once, at SHEEN_DELAY, as the title's own light dies (LIT).
local Gesture = table.freeze({
	BUTTON = 0.1,
	MORE = 0.12,
	SHEEN_DELAY = 1.05,
	SHEEN = 0.7,
	LIT = 0.7,
})
local STRIKE = ToastParts.OFFER_STRIKE
local WORDS_MOST = Layout.WIDEST - Layout.LINE_X - Layout.LINE_GAP - Layout.WEAR.X - Layout.WEAR_RIGHT

local Toast = {}

Toast.ARRIVE_SECONDS = math.max(ToastParts.OFFER_ARRIVE, STRIKE + Gesture.LIT)
Toast.LEAVE_SECONDS = ToastParts.LEAVE_SECONDS
-- The title lands this long after the toast starts coming in: the controller sounds it then.
Toast.STAMP_SECONDS = STRIKE
Toast.LAPSE_SECONDS = ToastParts.Timing.LAPSE
-- The highest it reaches on the 1080 page (its rays), for what shares the right of the screen with it.
Toast.TOP = ToastParts.OFFER_TOP
Toast.PAD_KEY = ToastParts.PAD_KEY

local LINE_LOOK = table.clone(Sentence.Props)
-- Roblox's own words, as every description of a title.
LINE_LOOK.AutoLocalize = nil
LINE_LOOK.RichText = false

-- The title, drawn anew for each title shown, filling the falling frame's middle.
local function titleWords(state: Types.TToastState, elapsed: () -> number, room: () -> number): () -> any
	local lit = derive(function(): number
		return BurstCard.Struck(elapsed(), STRIKE, Gesture.LIT)
	end)

	return derive(function()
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
						return math.min(1, room() / math.max(width(), 1))
					end,
				}),
				TitleText.Build({
					Title = entry,
					TextSize = Layout.TITLE_TEXT,
					Clock = state.Now,
					Flash = lit,
					Transparency = function()
						return 1 - Progress(elapsed(), STRIKE - BurstCard.Timing.FALL, BurstCard.Timing.FALL_FADE)
					end,
				}, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ZIndex = 6,
				}),
			})
		end)
	end)
end

function Toast.Build(state: Types.TToastState, actions: Types.TToastActions): ScreenGui
	local motion = ToastParts.MotionOf(state, "Wear")
	local elapsed = motion.Elapsed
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
	local line = derive(function(): string
		local current = entry()
		return if current then TitlesCore.DescriptionOf(current) else ""
	end)
	local header: BurstCard.THeader = {
		Text = function(): string
			return rarity().Text
		end,
		Kind = function(): string
			return "NEW TITLE"
		end,
		IsInk = function(): boolean
			return rarity().IsInk == true
		end,
		Accent = accent,
		Height = Layout.HEADER_HEIGHT,
		TextSize = Layout.HEADER_TEXT,
	}
	local more: BurstCard.THeader = {
		Text = function(): string
			return Translate.F("+{count} MORE", { count = math.max(state.More(), 1) })
		end,
		IsInk = function(): boolean
			return true
		end,
		Accent = function(): Color3
			return Palette.Gold
		end,
		Height = Layout.HEADER_HEIGHT,
		TextSize = Layout.HEADER_TEXT,
	}
	local moreX = derive(function(): number
		return Layout.HEADER_X + BurstCard.HeaderWidth(header) + Layout.HEADER_GAP
	end)
	local hasMore = derive(function(): boolean
		return state.More() > 0
	end)
	local size = derive(function(): Vector2
		local current = entry()
		local title = if current then TitleText.Width(current, Layout.TITLE_TEXT)() else 0
		local top = moreX() + (if hasMore() then BurstCard.HeaderWidth(more) else 0) + Layout.TOP_RIGHT
		local beyond = Layout.LINE_X + Layout.LINE_GAP + Layout.WEAR.X + Layout.WEAR_RIGHT
		local widest = math.max(title + 2 * Layout.TITLE_SIDE, top)
		local words = Sentence.Width(Translate.T(line()), WORDS_MOST, state.Scale(), widest - beyond)
		widest = math.max(widest, words + beyond)
		return Vector2.new(math.clamp(math.ceil(widest), Layout.LEAST, Layout.WIDEST), Layout.HEIGHT)
	end)
	local lineRoom = derive(function(): number
		return size().X - Layout.LINE_X - Layout.LINE_GAP - Layout.WEAR.X - Layout.WEAR_RIGHT
	end)

	local middle = Vector2.new(Layout.BURST / 2, Layout.BURST / 2)
	local margin = BurstCard.RoomOf(Layout.BURST)
	-- Placed on a frame of its own over the card's middle, wherever that is: a card's width follows its title.
	local burst = ToastParts.BurstOf(state, accent, function(): number
		local current = entry()
		return ERarities[if current then current.Rarity else "Common"]
	end, Layout.BURST, middle)
	local heat = derive(function(): number
		local taken = 1 - motion.TakenFlash()
		return math.max(0.8 * BurstCard.Struck(elapsed(), STRIKE, BurstCard.Timing.HEAT), 0.6 * taken * taken)
	end)
	local opened = BurstCard.HeaderOf(burst)
	local moreOpened = derive(function(): number
		if not hasMore() then return 0 end
		local from = STRIKE + BurstCard.Timing.HEADER + Gesture.MORE
		return Motion.Decelerate(Progress(elapsed(), from, BurstCard.Timing.HEADER_SECONDS))
	end)
	local wearDealt = ToastParts.Dealt(elapsed, STRIKE + Gesture.BUTTON)
	local lineSlide, lineFade = BurstCard.Slid(burst, 0)
	local titleRoom = function(): number
		return size().X - 2 * Layout.TITLE_SIDE
	end

	-- The burst's pieces, standing on the title's middle. Two layers: its light under the words, its strike over them.
	local function onTitle(name: string, zIndex: number, pieces: any): Frame
		return create("Frame")({
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, Layout.TITLE_Y),
			Size = UDim2.fromOffset(Layout.BURST, Layout.BURST),
			BackgroundTransparency = 1,
			ZIndex = zIndex,
			pieces,
		})
	end

	local stage = create("Frame")({
		Name = "Stage",
		-- Its right end stands still, whatever its width.
		Position = function()
			local x = margin + Layout.WIDEST - size().X
			return UDim2.fromOffset(x, margin + math.round(BurstCard.Dip(burst)))
		end,
		Size = function()
			return UDim2.fromOffset(size().X, size().Y)
		end,
		BackgroundTransparency = 1,
		ZIndex = 3,
		Components.Card({
			Accent = accent,
			Tint = 0.3,
			Wide = true,
			GlowTransparency = function()
				return 0.6 - 0.4 * heat()
			end,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
		}),
		onTitle("Light", 3, BurstCard.Behind(burst)),
		create("Frame")({
			Name = "Words",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 6,
			create("TextLabel")({
				Name = "Line",
				LINE_LOOK,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = function()
					return UDim2.fromOffset(Layout.LINE_X + lineSlide(), Layout.ROW_Y)
				end,
				Size = function()
					return UDim2.fromOffset(
						Sentence.Wrap(Translate.T(line()), lineRoom(), state.Scale()),
						Layout.LINE_HEIGHT
					)
				end,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextSize = derive(function(): number
					return Sentence.Size(Translate.T(line()), lineRoom(), 2, 20, state.Scale())
				end),
				TextTransparency = lineFade,
				ZIndex = 4,
				Text = line,
			}),
			-- Held by the card's right end.
			create("Frame")({
				Name = "RightEnd",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.new(0, Layout.WIDEST, 1, 0),
				BackgroundTransparency = 1,
				ZIndex = 10,
				ToastParts.Button({
					Name = "Wear",
					Text = "WEAR",
					Center = Vector2.new(Layout.WIDEST - Layout.WEAR_RIGHT - Layout.WEAR.X / 2, Layout.ROW_Y),
					Size = Layout.WEAR,
					TextSize = Layout.WEAR_TEXT,
					Dealt = wearDealt,
					-- Once, as the title's own light dies.
					Call = function(): number
						local t = Progress(elapsed(), Gesture.SHEEN_DELAY, Gesture.SHEEN)
						return if t > 0 and t < 1 then t else 1
					end,
					IsUp = motion.IsUp,
					Press = actions.Wear,
					Reach = 12,
				}),
				ToastParts.Close(Layout.WIDEST, wearDealt, motion.IsUp, actions.Close),
			}),
			ToastParts.TimeBar(size, elapsed),
			BurstCard.Heat(accent, heat, 12),
		}),
		onTitle("Strike", 7, {
			BurstCard.Front(burst),
			BurstCard.Picture(burst, function()
				return titleWords(state, elapsed, titleRoom)
			end),
		}),
		BurstCard.Header(header, opened, Vector2.new(Layout.HEADER_X, 1), 8),
		create("Frame")({
			Name = "More",
			Position = function()
				return UDim2.fromOffset(moreX(), 1)
			end,
			Size = UDim2.new(),
			BackgroundTransparency = 1,
			ZIndex = 8,
			BurstCard.Header(more, moreOpened, Vector2.zero, 8),
		}),
	})

	return ToastParts.Screen({
		Name = "TitleToast",
		State = state,
		Motion = motion,
		At = Layout.CARD,
		CardSize = Vector2.new(Layout.WIDEST, Layout.HEIGHT),
		Margin = margin,
		Card = stage,
	})
end

return Toast
