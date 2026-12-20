local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The pixel shades every player who has donated wears (LeaderboardService gives them with the first donation, and to
-- whoever donated before they existed as they load). One pair for every donor, never a colour a tier.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.DonorShades,
	Name = "Donor Shades",
	Enabled = true,
	Place = "Head",
	Rarity = "Legendary",
	Description = "Pixel shades with a glint in each lens. Only players who have donated to the game wear them.",
	ModelName = "DonorShades",
	Material = "Metal",
	Icon = EIcons.LookDonorShades,
	Colors = { "Frame", "Lenses" },
	IsDonor = true,
	-- Glasses, worn over the avatar's own hats and hair.
	OverAccessories = true,
}

return table.freeze(data)
