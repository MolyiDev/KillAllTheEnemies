local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.QueensHoard,
	Name = "Queen's Hoard",
	Enabled = true,
	Energies = { EEnemiesIds.TRex, EEnemiesIds.SpiderQueen },
	Description = "Bone and silk in one cup. More gold, a faster gun, and your abilities and ultimate always ready.",
}

return table.freeze(data)
