local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- What casts, or raises the dead.
local data: TData.TShard = {
	Id = EShardsIds.Magic,
	Name = "Magic",
	Enabled = true,
	Upgrades = { EUpgradesIds.Haste },
	Cost = 5,
	Color = Color3.fromRGB(255, 46, 139),
	Face = EEnemiesIds.CursedPriest,
	Icon = EIcons.ShardMagic,
}

return table.freeze(data)
