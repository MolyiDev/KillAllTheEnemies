local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- What blows up.
local data: TData.TShard = {
	Id = EShardsIds.Explosive,
	Name = "Explosive",
	Enabled = true,
	Upgrades = { EUpgradesIds.Damage },
	Cost = 8,
	Color = Color3.fromRGB(255, 58, 42),
	Face = EEnemiesIds.Exploding,
	Icon = EIcons.ShardExplosive,
}

return table.freeze(data)
