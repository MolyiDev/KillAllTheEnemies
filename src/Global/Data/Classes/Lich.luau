-- The Lich bundle's class (PlanAbilities.md): kills crowds through the dead. Doom marks the big one, Grasp kills a crowd
-- and leaves bones, Corpse Lance turns them into spikes, Doomsday dooms a line and guards the Lich.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CorpseLance = require(ReplicatedStorage.Data.Abilities.CorpseLance)
local GraveGrasp = require(ReplicatedStorage.Data.Abilities.GraveGrasp)
local Doomsday = require(ReplicatedStorage.Data.Abilities.Doomsday)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local data: TData.TClass = {
	Id = EClassesIds.Lich,
	Name = "Lich",
	Rarity = "Mythic",
	Icon = EIcons.ClassLich,
	Abilities = { CorpseLance, GraveGrasp },
	Ultimate = Doomsday,
	Passive = {
		Name = "Doom",
		Description = "The toughest monster near you takes more damage.",
		Icon = EIcons.PassiveDoom,
		Kind = "Doom",
	},
	Bundle = "Lich Bundle",
	Marks = { "LichCrown" },
	Aura = "Lich Aura",
}

return table.freeze(data)
