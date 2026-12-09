-- The starting class: no powers, so its power is gadgets. Decoy clumps the crowd, Foam Cannon locks it, Orbital Cannon
-- deletes it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Decoy = require(ReplicatedStorage.Data.Abilities.Decoy)
local FoamCannon = require(ReplicatedStorage.Data.Abilities.FoamCannon)
local OrbitalCannon = require(ReplicatedStorage.Data.Abilities.OrbitalCannon)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local data: TData.TClass = {
	Id = EClassesIds.Human,
	Name = "Human",
	Enabled = true,
	Rarity = "Common",
	Icon = EIcons.ClassHuman,
	Abilities = { Decoy, FoamCannon },
	Ultimate = OrbitalCannon,
}

return table.freeze(data)
