local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.KingsFeast,
	Name = "King's Feast",
	Enabled = true,
	Energies = { EEnemiesIds.Slammer, EEnemiesIds.TRex },
	Description = "The Bone Tyrant's own cup. Kills heal you, fill your pockets and charge your ultimate.",
}

return table.freeze(data)
