-- The body walks faster by the sum, capped at UpgradesCore.MAX_SPEED: TimeController writes the WalkSpeed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local data: TData.TUpgrade = {
	Id = EUpgradesIds.Speed,
	Name = "Speed",
	Enabled = true,
	Icon = EIcons.UpgradeSpeed,
	Value = 0.05,
	PotionValue = 0.08,
	MaxLevel = 2,
	Description = "Move {n}% faster",
	PercentScale = 100,
}

return table.freeze(data)
