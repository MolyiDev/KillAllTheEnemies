-- How each difficulty (MapsCore.DIFFICULTIES) is drawn, wherever it is: its picture (Assets/ui/rendered/difficulty_*,
-- one skull growing meaner) and its colour.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(script.Parent.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local Palette = Theme.Palette

local DifficultyLook = {}

DifficultyLook.PICTURES = table.freeze({
	Normal = EIcons.SkullPlain,
	Hard = EIcons.SkullHorned,
	Nightmare = EIcons.SkullDemon,
	Hell = EIcons.SkullBurning,
})
DifficultyLook.COLORS = table.freeze({
	Normal = Palette.Green,
	Hard = Palette.Gold,
	Nightmare = Color3.fromRGB(176, 132, 255),
	Hell = Color3.fromRGB(255, 84, 96),
})

return DifficultyLook
