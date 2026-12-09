local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.GoldRush,
	Name = "Gold Rush",
	Enabled = true,
	Energies = { EEnemiesIds.Fast, EEnemiesIds.TRex },
	Description = "Bubbles like a jackpot. Quicker feet, more gold, and your ultimate sooner.",
}

return table.freeze(data)
