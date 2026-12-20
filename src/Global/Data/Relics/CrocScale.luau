local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.CrocScale,
	Name = "Croc Scale",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicCrocScale,
	Description = "Take {n}% less damage",
	PercentScale = 100,
	Stats = {
		{ Stat = "Armor", Value = 0.08, PerCopy = 0.06 },
	},
}

return table.freeze(data)
