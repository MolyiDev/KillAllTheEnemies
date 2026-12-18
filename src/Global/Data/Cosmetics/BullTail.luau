local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Minotaur's own tail, dropping from the rump: owned with the class.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.BullTail,
	Name = "Bull Tail",
	Enabled = true,
	Place = "Extra",
	Rarity = "Legendary",
	Description = "A long bull's tail that lashes at every kill.",
	ModelName = "BullTail",
	Material = "Cloth",
	Icon = EIcons.LookBullTail,
	Colors = { "Tail", "Tuft", "Metal" },
	Class = "Minotaur",
	OverAccessories = true,
}

return table.freeze(data)
