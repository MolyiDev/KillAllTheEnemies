local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.GhoulEye,
	Name = "Ghoul Eye",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicGhoulEye,
	Description = "+%d%% crit chance",
	PercentScale = 100,
	Stats = {
		{ Stat = "CritChance", Value = 0.06, PerCopy = 0.04 },
	},
}

return table.freeze(data)
