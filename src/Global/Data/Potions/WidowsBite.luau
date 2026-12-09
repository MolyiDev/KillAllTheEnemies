local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.WidowsBite,
	Name = "Widow's Bite",
	Enabled = true,
	Energies = { EEnemiesIds.Slammer, EEnemiesIds.SpiderQueen },
	Description = "Drink it cold. A faster gun, kills that heal you, and abilities back sooner.",
}

return table.freeze(data)
