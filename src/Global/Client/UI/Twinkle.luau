--!strict
-- The light catching something: a four-point white twinkle (the Gems counter's, the titles' sparkles), one look
-- wherever it is drawn. Its arms taper to nothing at both ends and thin as they shorten, so it goes out as a line and
-- never as a dot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

local create = vide.create

local Twinkle = {}

-- Each arm's opacity along it: clear at both ends, whole at its middle.
local TAPER = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(1, 1),
})

-- `amount` 0 to 1 (0 hides it), its arms `arm` px long and `width` px wide at 1. `props` places it (its middle is its
-- AnchorPoint) and may set its ZIndex.
function Twinkle.Build(amount: () -> number, arm: number, width: number, props: { [any]: any }): Frame
	local arms = table.create(2)
	for index = 1, 2 do
		local isAcross = index == 1
		arms[index] = create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local shown = amount()
				local length = math.round(arm * shown)
				local thick = math.max(1, math.round(width * shown))
				return if isAcross then UDim2.fromOffset(length, thick) else UDim2.fromOffset(thick, length)
			end,
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			create("UIGradient")({ Rotation = if isAcross then 0 else 90, Transparency = TAPER }),
		})
	end

	return create("Frame")({
		Name = "Twinkle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(arm, arm),
		BackgroundTransparency = 1,
		Visible = function()
			return amount() > 0
		end,
		props,
		arms,
	})
end

return Twinkle
