local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The big and the muscled.
local data: TData.TShard = {
	Id = EShardsIds.Heavy,
	Name = "Heavy",
	Enabled = true,
	Upgrades = { EUpgradesIds.Lifesteal },
	Cost = 4,
	Color = Color3.fromRGB(140, 90, 255),
	Face = EEnemiesIds.Slammer,
	Icon = EIcons.ShardHeavy,
}

return table.freeze(data)
