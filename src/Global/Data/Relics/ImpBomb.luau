local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.ImpBomb,
	Name = "Evil Bomb",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicImpBomb,
	ModelName = "ImpBomb",
	Description = "Kills have a {n}% chance to explode for half the monster's health",
	PercentScale = 100,
	Kind = "Bomb",
	Numbers = {
		Value = 0.1,
		PerCopy = 0.05,
		Most = 0.7,
		Share = 0.5,
		Radius = 8,
	},
}

return table.freeze(data)
