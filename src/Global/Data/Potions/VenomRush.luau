local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.VenomRush,
	Name = "Venom Rush",
	Enabled = true,
	Energies = { EEnemiesIds.Exploding, EEnemiesIds.SpiderQueen },
	Description = "Burns all the way. Bullets bite harder and fly faster, and your abilities never rest.",
}

return table.freeze(data)
