local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.GoldenPulse,
	Name = "Golden Pulse",
	Enabled = true,
	Energies = { EEnemiesIds.Basic, EEnemiesIds.TRex },
	Description = "Glitters going down. You heal as you fight, kills pay more, your ultimate fills faster.",
}

return table.freeze(data)
