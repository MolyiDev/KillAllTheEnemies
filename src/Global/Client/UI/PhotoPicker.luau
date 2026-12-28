--!nonstrict
-- What SHARE opens (UI/PhotoOffer): the two pictures the squad's photo can be shared as, side by side, each one button
-- as wide as its picture (SquadPrint.Spread: the old print, or the moment whole), and EXIT. It is built as it opens and
-- gone once it has left. In a ScreenGui of its caller's, over the results.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local SquadPrint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SquadPrint)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local create = vide.create
local Palette = Theme.Palette

-- Px at 1080, from the screen's middle.
local Layout = table.freeze({
	-- A picture's width: this share of the screen's, to a most. Its shape is the screen's, as it is shared.
	SHARE = 0.42,
	MOST = 860,
	GAP = 60,
	-- The pictures' middle, the title over them, and each one's plate under it.
	PICTURES_Y = -40,
	TITLE_GAP = 72,
	TITLE_TEXT = 54,
	PLATE = Vector2.new(330, 76),
	PLATE_GAP = 32,
	PLATE_TEXT = 32,
	EDGE = 4,
	-- What the world is dimmed to under it.
	DIM = 0.75,
	-- Room round a picture and its plate in the group that fades them, for their brackets, glow and rise.
	MARGIN = 60,
})

local SHARE_TITLE = Translate.Mark("SHARE YOUR PHOTO")
local SAVE_TITLE = Translate.Mark("SAVE YOUR PHOTO")

type TPick = {
	-- What it is, and its button's name (the pad's).
	Kind: SquadPrint.TKind,
	Name: string,
	Word: string,
	Side: number,
}
local PICKS: { TPick } = {
	{ Kind = "Old", Name = "OldPhoto", Word = Translate.Mark("OLD PHOTO"), Side = -1 },
	{ Kind = "Full", Name = "FullPicture", Word = Translate.Mark("FULL PICTURE"), Side = 1 },
}

export type TPicker = {
	IsOpen: () -> boolean,
	-- Seconds since it opened or shut.
	Elapsed: () -> number,
	-- The screen's width in px at 1080.
	Width: () -> number,
	MayShare: () -> boolean,
	-- The commander for the pictures (Utils/squadFigure), copied for each.
	Figure: () -> Model?,
	Pick: (kind: SquadPrint.TKind) -> (),
	Close: () -> (),
}

local PhotoPicker = {}

-- How wide a piece of the scene is drawn in a picture at the most, for whoever holds them ready (HeldPictures).
PhotoPicker.PIECE_WIDTH = math.ceil(Layout.MOST / #SquadPrint.SCENE)

local function card(spec: TPicker, pick: TPick, size: Vector2, ratio: number): TextButton
	local hand = Hand.React("Take", spec.IsOpen)
	local sheet = create("Frame")({
		Name = "Sheet",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}) :: Frame
	local picture = SquadPrint.Spread(sheet, ratio, pick.Kind)
	local figure = vide.untrack(spec.Figure)
	if figure then SquadPrint.Figure(picture, figure:Clone()) end

	return Components.Button({
		Name = pick.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y + Layout.PLATE_GAP + Layout.PLATE.Y),
		BackgroundTransparency = 1,
		Activated = function()
			if not spec.IsOpen() then return end
			hand.Commit()
			spec.Pick(pick.Kind)
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		create("Frame")({
			Name = "Picture",
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundColor3 = Palette.Ink,
			BorderSizePixel = 0,
			ZIndex = 2,
			sheet,
			create("UIStroke")({
				Color = Palette.Ink,
				Thickness = Layout.EDGE,
			}),
			Hand.WashLayer(hand, 6),
			Components.Brackets(nil, 0.35, 26),
		}),
		create("Frame")({
			Name = "Plate",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromOffset(Layout.PLATE.X, Layout.PLATE.Y),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Components.Panel({ Brackets = true, HasInsetLine = false }, {
				Name = "Face",
				Size = UDim2.fromScale(1, 1),
				Lettered.Words({
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = Layout.PLATE_TEXT,
					Color = Palette.Lavender,
					MaxWidth = Layout.PLATE.X - 40,
					Text = pick.Word,
					ZIndex = 4,
				}),
				Hand.WashLayer(hand, 3, 4),
			}),
		}),
	}) :: TextButton
end

local function content(spec: TPicker): Frame
	-- As it is when it opens: a window reshaped under it keeps the pictures' shape until the next time.
	local wide = vide.untrack(spec.Width)
	local ratio = wide / Theme.DESIGN_HEIGHT
	local width = math.min(math.round(wide * Layout.SHARE), Layout.MOST)
	local size = Vector2.new(width, math.round(width / ratio))
	local whole = size + Vector2.new(0, Layout.PLATE_GAP + Layout.PLATE.Y)
	-- `child`, `box` large, its middle at `at` from the screen's, coming in from `delay`.
	local function piece(name: string, child: Instance, box: Vector2, at: Vector2, delay: number): { Instance }
		return Components.FadeGroup(name, function(): number
			return ScreenMotion.Shown(spec.IsOpen(), spec.Elapsed(), delay)
		end, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local drop = ScreenMotion.Drop(spec.IsOpen(), spec.Elapsed(), delay)
				return UDim2.new(0.5, at.X, 0.5, at.Y + math.round(drop))
			end,
			Size = UDim2.fromOffset(box.X + 2 * Layout.MARGIN, box.Y + 2 * Layout.MARGIN),
			ZIndex = 2,
		}, { child })
	end

	local cards = {}
	for index, pick in PICKS do
		cards[index] = piece(
			pick.Name,
			card(spec, pick, size, ratio),
			whole,
			Vector2.new(
				pick.Side * (width + Layout.GAP) / 2,
				Layout.PICTURES_Y + (Layout.PLATE_GAP + Layout.PLATE.Y) / 2
			),
			index * ScreenMotion.Timing.PANEL_STAGGER
		)
	end

	return create("Frame")({
		Name = "Picker",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		piece(
			"Title",
			Lettered.Words({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Layout.TITLE_TEXT,
				Color = Palette.White,
				Text = function(): string
					return if spec.MayShare() then SHARE_TITLE else SAVE_TITLE
				end,
			}),
			Vector2.new(2 * width, Layout.TITLE_TEXT),
			Vector2.new(0, Layout.PICTURES_Y - size.Y / 2 - Layout.TITLE_GAP),
			0
		),
		cards,
		-- On his 1920, in the screen's middle.
		create("Frame")({
			Name = "Page",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromOffset(1920, Theme.DESIGN_HEIGHT),
			BackgroundTransparency = 1,
			ExitButton.Build(function(): number
				return ScreenMotion.Gone(spec.IsOpen(), spec.Elapsed())
			end, spec.Close),
		}),
	})
end

-- For a parent as large as the screen, laid out at 1080 tall.
function PhotoPicker.Build(spec: TPicker): { any }
	local isUp = vide.derive(function(): boolean
		return spec.IsOpen() or spec.Elapsed() < ScreenMotion.LEAVE_SECONDS
	end)

	return {
		create("TextButton")({
			Name = "Dim",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			BackgroundTransparency = function()
				return 1 - Layout.DIM * ScreenMotion.Shown(spec.IsOpen(), spec.Elapsed())
			end,
			Activated = spec.Close,
		}),
		vide.show(isUp, function()
			return content(spec)
		end),
	}
end

return PhotoPicker
