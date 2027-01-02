-- The prize at the end of the road (PlanAbilities.md): given at level 250, never sold for Gems. Everything it does is
-- fire, and fire feeds fire: the breath leaves it on the floor, the tornado grows in it, Wildfire spreads it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FireBreath = require(ReplicatedStorage.Data.Abilities.FireBreath)
local FireTornado = require(ReplicatedStorage.Data.Abilities.FireTornado)
local DragonForm = require(ReplicatedStorage.Data.Abilities.DragonForm)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TClass = {
	Id = EClassesIds.Dragon,
	Name = "Dragon",
	Enabled = true,
	Rarity = "Mythic",
	Price = 40000,
	LevelPrize = 250,
	Icon = EIcons.ClassDragon,
	Abilities = { FireBreath, FireTornado },
	Ultimate = DragonForm,
	-- (The two movements are its bundle's: the first owned goes on, as CLASSES shows it: the ride is picked in COSMETICS.)
	Looks = { "Dragon Wings", "Dragon Tail", "Dragon Chest", "Dragon Flight", "Dragon Ride" },
	Passive = {
		Name = "Wildfire",
		Description = "Monsters that die in your fire pass it on.",
		Icon = EIcons.PassiveSceneWildfire,
		Kind = "Wildfire",
		Scene = EIcons.PassiveSceneWildfire,
	},
}

return table.freeze(data)
