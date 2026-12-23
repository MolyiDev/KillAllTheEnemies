local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.DragonHoard,
	Name = "Dragon Gold",
	Enabled = true,
	Rarity = ERarities.Epic,
	Icon = EIcons.RelicDragonHoard,
	ModelName = "DragonHoard",
	Description = "+{n}% damage for every 1,000 Gold you hold, up to 60%",
	PercentScale = 100,
	Kind = "Hoard",
	Numbers = {
		Value = 0.02,
		PerCopy = 0.01,
		Every = 1000,
		Cap = 0.6,
	},
}

return table.freeze(data)
