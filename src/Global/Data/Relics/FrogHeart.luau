local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.FrogHeart,
	Name = "Frog Heart",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicFrogHeart,
	ModelName = "FrogHeart",
	Description = "+{n} max health",
	PercentScale = 1,
	Stats = {
		{ Stat = "MaxHealth", Value = 20, PerCopy = 20 },
	},
}

return table.freeze(data)
