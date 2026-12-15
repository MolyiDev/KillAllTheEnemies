--!nonstrict
-- What stands in a buy slab's place once its weapon is owned: the tick and OWNED on a dark plate, level and as big as
-- the slab it takes over from, so a row of cards keeps one line along its foot. Quiet, for it is nothing to press. As a
-- weapon is handed over it pops onto its place and the light crosses it.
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

return OwnedPlate
