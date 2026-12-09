local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.BountyHunter,
	Name = "Bounty Hunter",
	Enabled = true,
	Energies = { EEnemiesIds.Exploding, EEnemiesIds.TRex },
	Description = "Bitter, then golden. Bullets hurt more, kills pay more, your ultimate fills faster.",
}

return table.freeze(data)
