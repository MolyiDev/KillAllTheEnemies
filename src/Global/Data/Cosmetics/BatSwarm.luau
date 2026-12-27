local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.BatSwarm,
	Name = "Bat Swarm",
	Enabled = true,
	Place = "Aura",
	Rarity = "Epic",
	Description = "Nine bats that flutter around you, hang off your arms and burst out in a cloud.",
	Aura = "Bats",
	Picture = EIcons.BatSwarm,
}

return table.freeze(data)
