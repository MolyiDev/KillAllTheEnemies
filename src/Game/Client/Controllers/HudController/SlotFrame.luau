--!nonstrict
-- The hotbar's white frame round a slot in hand, as he drew it (UIMatt.md, Round Money and Hotbar): one piece for the
-- gun's slot and the bought abilities' slots after it (Hotbar, Charges).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local create = vide.create

local SlotFrame = {}

-- A white frame standing `outset` px off the slot's edge (its echo grows it). `props` are the frame's own; `outset` and
-- `transparency` may be sources.
function SlotFrame.Round(outset: any, transparency: any, props: { [any]: any }): Frame
	return create("Frame")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Size = function()
			local reach = 2 * math.round(if type(outset) == "function" then outset() else outset)
			return UDim2.new(1, reach, 1, reach)
		end,
		create("UIStroke")({
			Color = Theme.Palette.White,
			Thickness = 2,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = transparency,
		}),
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		props,
	})
end

return SlotFrame
