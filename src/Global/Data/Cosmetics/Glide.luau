local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Lich bundle's glide (BodyPoseController.Glide; ShopCore's LichBundle), which only it gives.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.Glide,
	Name = "Glide",
	Enabled = true,
	Place = "Movement",
	Rarity = "Mythic",
	Description = "Float a hand over the ground instead of walking, silent as the dead.",
	Movement = "Glide",
	Picture = EIcons.ClassLich,
}

return table.freeze(data)
