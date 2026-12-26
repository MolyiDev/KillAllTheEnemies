-- Every piece of the Animal Box on a card of its own (BoxAnimals; the pictures: Assets/ui/cosmetic_boxes/pictures.py), and under each as
-- small as the box's own list draws it. The Mythic's three pieces stand after it, under the places they are worn in. Nothing here is in the game.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UI = StarterPlayer.StarterPlayerScripts.GlobalClient.UI
local vide = require(ReplicatedStorage.Packages.vide)
local Stories = ReplicatedStorage:WaitForChild("UiStories")
local BoxAnimals = require(Stories.BoxAnimals)
local Mock = require(Stories.BoxMock)
local Components = require(UI.Components)
local Lettered = require(UI.Lettered)
local Theme = require(UI.Theme)

local create = vide.create
local Palette = Theme.Palette
local CENTRE = Vector2.new(0.5, 0.5)
local ROWS = { 4, 6, 6 }
local CARD = Vector2.new(278, 318)
local GAP = 26
local SMALL = 84

return {
	vide = vide,
	-- feed.py's own two, neither read.
	controls = { Moment = { "Film", "Rest" }, Prize = { "Cards" } },
	story = function()
		local shown = { BoxAnimals.Items[1] }
		table.move(BoxAnimals.Pieces, 1, #BoxAnimals.Pieces, 2, shown)
		table.move(BoxAnimals.Items, 2, #BoxAnimals.Items, #shown + 1, shown)
		local cards, index = {}, 0
		for row, count in ROWS do
			local wide = count * CARD.X + (count - 1) * GAP
			for column = 1, count do
				index += 1
				local piece = shown[index]
				local accent = Theme.Rarities[piece.Rarity].Accent
				local isPart = row == 1 and column > 1
				cards[index] = Components.Card({ Accent = accent, Tint = 0.35, Band = 50, GlowTransparency = 0.7 }, {
					Name = piece.Name,
					AnchorPoint = CENTRE,
					Position = UDim2.fromOffset(
						960 - wide / 2 + (column - 0.5) * CARD.X + (column - 1) * GAP,
						186 + (row - 1) * (CARD.Y + 36)
					),
					Size = UDim2.fromOffset(CARD.X, CARD.Y),
					Mock.Picture(piece, {
						AnchorPoint = CENTRE,
						Position = UDim2.fromOffset(CARD.X / 2, 138),
						Size = UDim2.fromOffset(212 * piece.Wide, 212 * piece.Wide),
						ZIndex = 4,
					}),
					Lettered.Words({
						Name = "Name",
						AnchorPoint = CENTRE,
						Position = UDim2.new(0.5, 0, 1, -26),
						Text = piece.Name,
						Size = 30,
						Color = accent,
						MaxWidth = CARD.X - 24,
						ZIndex = 5,
					}),
					if isPart
						then Components.Tag(
							{ Accent = Palette.Gold, Text = piece.Kind, IsInk = true, Height = 36, TextSize = 24 },
							{ AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0), ZIndex = 8 }
						)
						else nil,
				})
			end
		end
		-- As small as the box's list draws them, at the first row's sides.
		local small = {}
		for place, piece in BoxAnimals.Items do
			local side = if place <= 7 then 0 else 1
			local step = if side == 0 then place - 1 else place - 8
			small[place] = Mock.Picture(piece, {
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset((if side == 0 then 62 else 1662) + (step % 3) * 98, 80 + (step // 3) * 100),
				Size = UDim2.fromOffset(SMALL, SMALL),
				ZIndex = 4,
			})
		end
		local state = Mock.State(math.huge)
		return create("Frame")({
			Name = "Sheet",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(20, 14, 38),
			BorderSizePixel = 0,
			Mock.Mount(state, {
				IsBare = true,
				HasNoPill = true,
				Step = function() end,
				Jolt = function(): number
					return 0
				end,
				Content = { cards, small },
			}),
		})
	end,
}
