local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.KingsFeast,
	Name = "King's Feast",
	Enabled = true,
	Shards = { EShardsIds.Heavy, EShardsIds.Boss },
	Description = "A boss's own cup. Kills heal you and fill your pockets, your gun fires faster, your ultimate fills sooner.",
}

return table.freeze(data)
