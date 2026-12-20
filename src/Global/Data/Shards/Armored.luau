local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- What walks behind a shield or under plates.
local data: TData.TShard = {
	Id = EShardsIds.Armored,
	Name = "Armored",
	Enabled = true,
	Upgrades = { EUpgradesIds.Armor },
	Cost = 4,
	Color = Color3.fromRGB(158, 186, 217),
	Face = EEnemiesIds.SarcophagusGuard,
	Icon = EIcons.ShardArmored,
}

return table.freeze(data)
