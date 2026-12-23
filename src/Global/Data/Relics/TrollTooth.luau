local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.TrollTooth,
	Name = "Big Tooth",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicTrollTooth,
	ModelName = "TrollTooth",
	Description = "+{n}% damage",
	PercentScale = 100,
	Stats = {
		{ Stat = "Damage", Value = 0.08, PerCopy = 0.08 },
	},
}

return table.freeze(data)
