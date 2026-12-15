local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.HexBomb,
	Name = "Hex Bomb",
	Enabled = true,
	Shards = { EShardsIds.Explosive, EShardsIds.Magic },
	Description = "Burns all the way. Bullets bite harder, and your abilities never rest.",
}

return table.freeze(data)
