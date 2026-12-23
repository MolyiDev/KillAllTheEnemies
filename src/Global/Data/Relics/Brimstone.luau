local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.Brimstone,
	Name = "Toxic Crystal",
	Enabled = true,
	Rarity = ERarities.Epic,
	Icon = EIcons.RelicBrimstone,
	ModelName = "Brimstone",
	Description = "Monsters you set on fire are poisoned too. With 2, monsters you poison catch fire too",
	PercentScale = 1,
	Kind = "Brimstone",
	Numbers = {
		Value = 1,
		PerCopy = 1,
	},
}

return table.freeze(data)
