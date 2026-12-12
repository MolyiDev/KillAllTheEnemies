local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.GoblinCoin,
	Name = "Goblin Coin",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicGoblinCoin,
	Description = "Gold jackpots on kills come %d%% more often",
	PercentScale = 100,
	Stats = {
		{ Stat = "JackpotChance", Value = 0.5, PerCopy = 0.25 },
	},
}

return table.freeze(data)
