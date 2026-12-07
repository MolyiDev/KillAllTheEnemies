-- The placing class (PlanAbilities.md, Gargoyle): kills crowds through its statues. Stone Ward drops one as a wall,
-- Shatter makes every one of them a turret for a moment, Awakening sends them all swooping onto the crowd. Every player
-- of it wears stone wings and flies on them (Passives/StoneHeart's client). Its icons are still to draw: Human's emblem
-- stands in until they are, and its cards draw the statue.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Awakening = require(ReplicatedStorage.Data.Abilities.Awakening)
local Shatter = require(ReplicatedStorage.Data.Abilities.Shatter)
local StoneWard = require(ReplicatedStorage.Data.Abilities.StoneWard)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local data: TData.TClass = {
	Id = EClassesIds.Gargoyle,
	Name = "Gargoyle",
	Rarity = "Epic",
	Icon = EIcons.ClassHuman,
	Abilities = { StoneWard, Shatter },
	Ultimate = Awakening,
	Marks = { "GargoyleWings" },
	Passive = {
		Name = "Stone Heart",
		Description = "Monsters that bite you or your statues break their teeth on stone and slow down.",
		Icon = EIcons.ClassHuman,
		Kind = "StoneHeart",
	},
}

return table.freeze(data)
