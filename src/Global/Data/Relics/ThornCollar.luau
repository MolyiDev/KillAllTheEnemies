local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.ThornCollar,
	Name = "Spiky Collar",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicThornCollar,
	ModelName = "ThornCollar",
	Description = "When you're hurt, monsters around you lose {n}% of their health",
	PercentScale = 100,
	Kind = "Thorns",
	Numbers = {
		Value = 0.15,
		PerCopy = 0.1,
		Most = 0.6,
		BossShare = 0.005,
		-- The players' hurt window (CharacterService): one answer a blow taken.
		Cooldown = 0.35,
		Radius = 10,
	},
}

return table.freeze(data)
