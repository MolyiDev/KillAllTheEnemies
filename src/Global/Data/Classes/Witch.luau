-- The team's medic (PlanAbilities.md): what she makes, the others use. Potion Toss heals the one who needs it, the
-- Cauldron holds the team round one spot, and Midnight Ride heals everyone to full and rains healing as she flies.
-- The Starter Pack's class. Its icons are still to draw: Human's emblem stands in until they are.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Cauldron = require(ReplicatedStorage.Data.Abilities.Cauldron)
local MidnightRide = require(ReplicatedStorage.Data.Abilities.MidnightRide)
local PotionToss = require(ReplicatedStorage.Data.Abilities.PotionToss)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local data: TData.TClass = {
	Id = EClassesIds.Witch,
	Name = "Witch",
	Rarity = "Uncommon",
	Icon = EIcons.ClassHuman,
	Abilities = { PotionToss, Cauldron },
	Ultimate = MidnightRide,
	Bundle = "Starter Pack",
}

return table.freeze(data)
