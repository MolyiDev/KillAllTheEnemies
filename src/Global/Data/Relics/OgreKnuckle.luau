local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.OgreKnuckle,
	Name = "Spiked Fist",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicOgreKnuckle,
	ModelName = "OgreKnuckle",
	Description = "+{n}% damage to bosses",
	PercentScale = 100,
	Stats = {
		{ Stat = "BossDamage", Value = 0.15, PerCopy = 0.1 },
	},
}

return table.freeze(data)
