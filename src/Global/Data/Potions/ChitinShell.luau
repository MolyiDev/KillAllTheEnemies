local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.ChitinShell,
	Name = "Chitin Shell",
	Enabled = true,
	Energies = { EEnemiesIds.SarcophagusGuard, EEnemiesIds.SpiderQueen },
	Description = "Crunchy going down. A harder shell, a faster trigger, and abilities back sooner.",
}

return table.freeze(data)
