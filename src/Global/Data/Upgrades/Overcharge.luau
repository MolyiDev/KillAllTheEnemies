-- The ultimate needs its kills divided by one plus the sum (UpgradesCore.ChargeKills), on both sides.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local data: TData.TUpgrade = {
	Id = EUpgradesIds.Overcharge,
	Name = "Overcharge",
	Enabled = true,
	Icon = EIcons.UpgradeOvercharge,
	Value = 0.1,
	PotionValue = 0.15,
	MaxLevel = 2,
	Description = "Ultimate charges {n}% faster",
	PercentScale = 100,
}

return table.freeze(data)
