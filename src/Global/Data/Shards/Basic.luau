local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The bulk of every horde.
local data: TData.TShard = {
	Id = EShardsIds.Basic,
	Name = "Basic",
	Enabled = true,
	Upgrades = { EUpgradesIds.Regeneration },
	Cost = 10,
	Color = Color3.fromRGB(51, 217, 128),
	Face = EEnemiesIds.Basic,
	Icon = EIcons.ShardBasic,
}

return table.freeze(data)
