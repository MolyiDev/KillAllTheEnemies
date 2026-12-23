local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.GhoulEye,
	Name = "Monster Eye",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicGhoulEye,
	ModelName = "GhoulEye",
	Description = "+{n}% crit chance",
	PercentScale = 100,
	Stats = {
		{ Stat = "CritChance", Value = 0.08, PerCopy = 0.06 },
	},
}

return table.freeze(data)
