local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.HuntersTally,
	Name = "Kill Counter",
	Enabled = true,
	Rarity = ERarities.Epic,
	Icon = EIcons.RelicHuntersTally,
	ModelName = "HuntersTally",
	Description = "+{n}% damage for every 500 kills this run",
	PercentScale = 100,
	Kind = "Tally",
	Numbers = {
		Value = 0.04,
		PerCopy = 0.025,
		Every = 500,
	},
}

return table.freeze(data)
