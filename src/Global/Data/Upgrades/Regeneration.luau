-- Added to the health a resting body gets back each second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local data: TData.TUpgrade = {
	Id = EUpgradesIds.Regeneration,
	Name = "Regeneration",
	Enabled = true,
	Icon = EIcons.UpgradeRegeneration,
	Value = 2,
	PotionValue = 6,
	MaxLevel = 2,
	Description = "Heal {n} more health a second",
	PercentScale = 1,
}

return table.freeze(data)
