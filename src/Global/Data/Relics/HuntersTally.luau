local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.HuntersTally,
	Name = "Hunter's Tally",
	Enabled = true,
	Rarity = ERarities.Epic,
	Icon = EIcons.RelicHuntersTally,
	Description = "+%d%% damage for every 500 kills this run",
	PercentScale = 100,
	Kind = "Tally",
	Numbers = {
		Value = 0.01,
		PerCopy = 0.005,
		Every = 500,
	},
}

return table.freeze(data)
