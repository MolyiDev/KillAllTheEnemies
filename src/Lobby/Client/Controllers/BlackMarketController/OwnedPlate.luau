--!nonstrict
-- An owned weapon's card. Its slab: the tick and OWNED on a dark plate, level and as big as the slab it takes over from,
-- so a row of cards keeps one line along its foot; quiet, for it is nothing to press; as a weapon is handed over it pops
-- onto its place and the light crosses it. Its face (Face): the card goes dark, out of play, its rarity left to its tag.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette

local OwnedPlate = {}

local POP = 0.34
local POP_FROM = 0.7
local SHEEN = 0.6

-- `size` in px at 1080 and its word's; `fall` and `struck` as Stamp.FromMoment gives them. `props` places it by its
-- middle.
function OwnedPlate.Build(
	size: Vector2,
	textSize: number,
	fall: () -> number,
	struck: (seconds: number) -> number,
	props: { [any]: any }
): Frame
	return Components.DarkPlate({}, {
		Name = "Owned",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		Visible = function()
			return fall() >= 1
		end,
		ZIndex = 5,
		props,
		create("UIScale")({
			Scale = function()
				return POP_FROM + (1 - POP_FROM) * Motion.OutBack(struck(POP))
			end,
		}),
		create("Frame")({
			Name = "Row",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 10),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Components.Picture(EIcons.Check, {
				Name = "Tick",
				LayoutOrder = 1,
				Size = Components.PictureBox(textSize),
				ImageColor3 = Palette.Green,
				ZIndex = 4,
			}),
			create("TextLabel")({
				Name = "Word",
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, textSize + 4),
				BackgroundTransparency = 1,
				FontFace = Theme.Font.Display,
				TextSize = textSize,
				TextColor3 = Palette.Green,
				Text = "OWNED",
				ZIndex = 4,
			}),
		}),
		Components.Sheen(function(): number
			return struck(SHEEN)
		end, 6, size.X / size.Y),
	})
end

-- The face an owned card wears in place of its rarity's: a card in its rarity's colour asks to be bought, so one owned is
-- the plate every screen draws for what is out of play (UI.md, "The three states must differ in KIND"). It swaps, never
-- lies over the other: the faces are glass, and the rarity showed through. `dim` is 0 to 1, how far the card has gone
-- over; drawn only while it is more than 0, a CanvasGroup only while it crosses. `rise` and `isClosed` are the card's
-- brackets, which it carries once the card's own are gone.
function OwnedPlate.Face(dim: () -> number, rise: () -> number, isClosed: () -> boolean): Frame
	return create("Frame")({
		Name = "OwnedFace",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			return dim() > 0.001
		end,
		ZIndex = 2,
		Components.FadeGroup("Face", dim, { Size = UDim2.fromScale(1, 1) }, {
			Components.DarkPlate({
				Brackets = rise,
				BracketsClosed = isClosed,
				-- The card's own, so the brackets do not change as it goes over.
				BracketTransparency = 0.65,
				BracketLength = 23,
			}, { Name = "Plate", Size = UDim2.fromScale(1, 1) }),
		}),
	})
end

return OwnedPlate
