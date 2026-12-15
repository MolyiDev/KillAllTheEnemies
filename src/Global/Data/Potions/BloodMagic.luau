local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.BloodMagic,
	Name = "Blood Magic",
	Enabled = true,
	Shards = { EShardsIds.Heavy, EShardsIds.Magic },
	Description = "Drink it cold. Kills that heal you, and abilities back sooner.",
}

return table.freeze(data)
