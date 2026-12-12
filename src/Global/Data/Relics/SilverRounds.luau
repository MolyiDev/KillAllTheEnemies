local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.SilverRounds,
	Name = "Silver Rounds",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicSilverRounds,
	Description = "+%d%% damage to monsters at full health. Ammo: one held at a time",
	PercentScale = 100,
	Stats = {
		{ Stat = "FreshDamage", Value = 0.25, PerCopy = 0.15 },
	},
	Slot = "Ammo",
}

return table.freeze(data)
