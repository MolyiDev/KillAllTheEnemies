local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.Leech,
	Name = "Leech",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicLeech,
	Description = "Heal %d health a kill",
	PercentScale = 1,
	Stats = {
		{ Stat = "Lifesteal", Value = 2, PerCopy = 2 },
	},
}

return table.freeze(data)
