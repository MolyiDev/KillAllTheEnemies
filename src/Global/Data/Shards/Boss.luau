local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- Every boss, whichever it is.
local data: TData.TShard = {
	Id = EShardsIds.Boss,
	Name = "Boss",
	Enabled = true,
	Upgrades = { EUpgradesIds.FireRate, EUpgradesIds.Greed, EUpgradesIds.Overcharge },
	Cost = 2,
	Color = Color3.fromRGB(255, 193, 59),
	Face = EEnemiesIds.TRex,
}

return table.freeze(data)
