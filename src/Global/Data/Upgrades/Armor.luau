-- Every blow taken is cut by the sum, capped at UpgradesCore.MAX_ARMOR.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local data: TData.TUpgrade = {
	Id = EUpgradesIds.Armor,
	Name = "Armor",
	Enabled = true,
	Icon = EIcons.UpgradeArmor,
	Value = 0.06,
	PotionValue = 0.14,
	MaxLevel = 2,
	Description = "Take {n}% less damage",
	PercentScale = 100,
}

return table.freeze(data)
