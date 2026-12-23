local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.EelSpine,
	Name = "Zap Bones",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicEelSpine,
	ModelName = "EelSpine",
	Description = "Your hits arc lightning to {n} nearby monsters for 30% of the hit",
	PercentScale = 1,
	Kind = "Arc",
	Numbers = {
		Value = 2,
		PerCopy = 1,
		Most = 8,
		Share = 0.3,
		Radius = 12,
		Cooldown = 0.2,
	},
}

return table.freeze(data)
