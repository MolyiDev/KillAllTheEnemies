local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- What runs or flies at you.
local data: TData.TShard = {
	Id = EShardsIds.Fast,
	Name = "Fast",
	Enabled = true,
	Upgrades = { EUpgradesIds.Speed },
	Cost = 6,
	Color = Color3.fromRGB(89, 191, 255),
	Face = EEnemiesIds.Fast,
	Icon = EIcons.ShardFast,
}

return table.freeze(data)
