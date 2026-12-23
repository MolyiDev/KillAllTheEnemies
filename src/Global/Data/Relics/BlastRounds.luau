local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.BlastRounds,
	Name = "Boom Bullets",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicBlastRounds,
	ModelName = "BlastRounds",
	Description = "Your hits burst for {n}% of the hit around where they land. Ammo: one held at a time",
	PercentScale = 100,
	Kind = "BlastRounds",
	Numbers = {
		Value = 0.25,
		PerCopy = 0.15,
		Radius = 6,
		Cooldown = 0.15,
	},
	Slot = "Ammo",
}

return table.freeze(data)
