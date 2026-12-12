local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.DragonHoard,
	Name = "Dragon Hoard",
	Enabled = true,
	Rarity = ERarities.Epic,
	Icon = EIcons.RelicDragonHoard,
	Description = "+%d%% damage for every 1,000 Gold you hold, up to 40%%",
	PercentScale = 100,
	Kind = "Hoard",
	Numbers = {
		Value = 0.01,
		PerCopy = 0.005,
		Every = 1000,
		Cap = 0.4,
	},
}

return table.freeze(data)
