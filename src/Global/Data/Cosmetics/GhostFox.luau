local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.GhostFox,
	Name = "Ghost Fox",
	Enabled = false,
	Place = "Movement",
	Rarity = "Mythic",
	Description = "Ride a fox made of ghost fire. It gallops, leaps and burns its prints into the ground.",
	Movement = "GhostFox",
	Animal = "GhostFox",
	OverAccessories = true,
	Picture = EIcons.GhostFox,
}

return table.freeze(data)
