local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.ThornCollar,
	Name = "Thorn Collar",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicThornCollar,
	Description = "When you're hurt, monsters around you take %dx the blow",
	PercentScale = 1,
	Kind = "Thorns",
	Numbers = {
		Value = 3,
		PerCopy = 2,
		Radius = 10,
	},
}

return table.freeze(data)
