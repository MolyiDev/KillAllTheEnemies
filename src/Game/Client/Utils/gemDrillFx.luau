-- The Gem Drill's effects (drillFx, at its size and in the Gems' blue): what gemDrillShow throws off it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local drillFx = require(script.Parent.drillFx)
local drillTune = require(ReplicatedStorage.Shared.Utils.drillTune)

export type TRunner = drillFx.TRunner

return drillFx.New({
	Name = "GemDrill",
	Scale = drillTune.SCALE,
	Ore = {
		Pale = Color3.fromRGB(214, 250, 255),
		Hue = Color3.fromRGB(80, 205, 255),
		Deep = Color3.fromRGB(26, 84, 170),
		Dark = Color3.fromRGB(14, 36, 80),
	},
	Bricks = 1,
})
