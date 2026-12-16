local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Minotaur bundle's run (BodyPoseController.Stampede; ShopCore's MinotaurBundle), which only it gives.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.Stampede,
	Name = "Stampede",
	Enabled = true,
	Place = "Movement",
	Rarity = "Legendary",
	Description = "Run like a bull. Every step stamps a hoof print into the ground.",
	Movement = "Stampede",
	-- Until its own picture is in the atlas (Assets/ui/rendered/stampede.png).
	Picture = EIcons.ClassMinotaur,
}

return table.freeze(data)
