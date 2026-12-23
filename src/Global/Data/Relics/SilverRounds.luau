local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.SilverRounds,
	Name = "Silver Bullets",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicSilverRounds,
	ModelName = "SilverRounds",
	Description = "+{n}% damage to monsters at full health. Ammo: one held at a time",
	PercentScale = 100,
	Stats = {
		{ Stat = "FreshDamage", Value = 0.6, PerCopy = 0.3 },
	},
	Slot = "Ammo",
}

return table.freeze(data)
