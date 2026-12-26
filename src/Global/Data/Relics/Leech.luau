local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.Leech,
	Name = "Hungry Worm",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicLeech,
	ModelName = "Leech",
	Description = "Kills heal {n} health, up to twice a second",
	PercentScale = 1,
	Stats = {
		{ Stat = "Lifesteal", Value = 1, PerCopy = 1 },
	},
}

return table.freeze(data)
