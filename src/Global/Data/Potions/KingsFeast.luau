local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.KingsFeast,
	Name = "King's Cup",
	Enabled = true,
	Shards = { EShardsIds.Heavy, EShardsIds.Boss },
	Icon = EIcons.PotionKingsFeast,
	Description = "A boss's own cup. Kills heal you and fill your pockets, your gun fires faster, your ultimate fills sooner.",
}

return table.freeze(data)
