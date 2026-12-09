local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.LeechVolley,
	Name = "Leech Volley",
	Enabled = true,
	Energies = { EEnemiesIds.Fast, EEnemiesIds.Slammer },
	Description = "Sour and sharp. Quicker feet, and every kill heals you.",
}

return table.freeze(data)
