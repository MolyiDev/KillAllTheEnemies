local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.GoblinPurse,
	Name = "Coin Bag",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicGoblinPurse,
	ModelName = "GoblinPurse",
	Description = "Each cleared wave, the Gold you hold earns {n}% interest, capped",
	PercentScale = 100,
	Kind = "Purse",
	Numbers = {
		Value = 0.03,
		PerCopy = 0.02,
		Cap = 300,
		CapPerCopy = 200,
	},
}

return table.freeze(data)
