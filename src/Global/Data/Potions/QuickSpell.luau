local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.QuickSpell,
	Name = "Quick Spell",
	Enabled = true,
	Shards = { EShardsIds.Fast, EShardsIds.Magic },
	Description = "Fizzes on the tongue. Quicker feet, quicker abilities.",
}

return table.freeze(data)
