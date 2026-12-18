local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Lich's floating crown (EquipmentWearController/Crown): owned with the class.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.LichCrown,
	Name = "Lich Crown",
	Enabled = true,
	Place = "Head",
	Rarity = "Mythic",
	Description = "A crown of bone that floats over the head and drinks the soul of every kill.",
	ModelName = "LichCrown",
	Material = "Metal",
	Icon = EIcons.LookLichCrown,
	Colors = { "Bone", "Iron", "Gold", "Soul" },
	Glow = "Soul",
	Class = "Lich",
	OverAccessories = true,
}

return table.freeze(data)
