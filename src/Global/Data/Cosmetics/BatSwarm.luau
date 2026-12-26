local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.BatSwarm,
	Name = "Bat Swarm",
	Enabled = false,
	Place = "Aura",
	Rarity = "Epic",
	Description = "Nine bats that flutter around you, hang off your arms and burst out in a cloud.",
	Aura = "Bats",
}

return table.freeze(data)
