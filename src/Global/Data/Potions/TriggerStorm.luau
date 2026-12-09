local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.TriggerStorm,
	Name = "Trigger Storm",
	Enabled = true,
	Energies = { EEnemiesIds.Fast, EEnemiesIds.Exploding },
	Description = "Crackles on the tongue. Hit harder and never stop moving.",
}

return table.freeze(data)
