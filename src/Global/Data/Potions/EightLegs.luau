local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.EightLegs,
	Name = "Eight Legs",
	Enabled = true,
	Energies = { EEnemiesIds.Fast, EEnemiesIds.SpiderQueen },
	Description = "Fizzes on the tongue. Quicker feet, quicker hands, quicker abilities.",
}

return table.freeze(data)
