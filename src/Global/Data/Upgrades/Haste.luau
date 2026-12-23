-- Every ability's cooldown is divided by one plus the sum (UpgradesCore.Cooldown), on both sides.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local data: TData.TUpgrade = {
	Id = EUpgradesIds.Haste,
	Name = "Haste",
	Enabled = true,
	Icon = EIcons.UpgradeHaste,
	Value = 0.08,
	PotionValue = 0.12,
	MaxLevel = 2,
	Description = "Abilities recharge {n}% faster",
	PercentScale = 100,
}

return table.freeze(data)
