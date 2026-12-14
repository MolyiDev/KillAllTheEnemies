local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.VaultGuard,
	Name = "Vault Guard",
	Enabled = true,
	Energies = { EEnemiesIds.SarcophagusGuard, EEnemiesIds.TRex },
	Description = "Tastes of old coins. Armored up, a bigger cut of every kill, and a quicker ultimate.",
}

return table.freeze(data)
