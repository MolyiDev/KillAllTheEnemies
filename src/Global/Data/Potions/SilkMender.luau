local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.SilkMender,
	Name = "Silk Mender",
	Enabled = true,
	Energies = { EEnemiesIds.Basic, EEnemiesIds.SpiderQueen },
	Description = "Sticky and sweet. You mend as you fight, shoot faster, and your abilities come back sooner.",
}

return table.freeze(data)
