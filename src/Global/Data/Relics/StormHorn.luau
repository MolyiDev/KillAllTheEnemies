local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.StormHorn,
	Name = "Thunder Horn",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicStormHorn,
	ModelName = "StormHorn",
	Description = "Your Ultimate fills {n}% faster",
	PercentScale = 100,
	Stats = {
		{ Stat = "UltimateCharge", Value = 0.1, PerCopy = 0.08 },
	},
}

return table.freeze(data)
