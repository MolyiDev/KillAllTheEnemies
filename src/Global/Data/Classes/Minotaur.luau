-- The Minotaur (PlanAbilities.md): carries the team by moving the crowd. Bull Rush packs it into a clump,
-- the Ghost Axe crushes it, and Frenzy's leap lands on the next one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BullRush = require(ReplicatedStorage.Data.Abilities.BullRush)
local GhostAxe = require(ReplicatedStorage.Data.Abilities.GhostAxe)
local Frenzy = require(ReplicatedStorage.Data.Abilities.Frenzy)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local data: TData.TClass = {
	Id = EClassesIds.Minotaur,
	Name = "Minotaur",
	Enabled = true,
	Rarity = "Legendary",
	Price = 20000,
	Icon = EIcons.ClassMinotaur,
	Abilities = { BullRush, GhostAxe },
	Ultimate = Frenzy,
	Passive = {
		Name = "Horns",
		Description = "Shove aside every monster you walk into.",
		Icon = EIcons.PassiveHorns,
		Kind = "Horns",
		Scene = EIcons.PassiveSceneHorns,
	},
	Looks = { "Horns", "Bull Tail", "Stampede" },
	BodySize = 1.12,
}

return table.freeze(data)
