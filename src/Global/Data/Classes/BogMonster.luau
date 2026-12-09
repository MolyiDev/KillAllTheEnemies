-- The builder (PlanAbilities.md, Mandrake): carries the team by growing a garden. Spitter Pod plants turrets that
-- monsters bite, fed Gold to grow; Big Bite drags a crowd into a giant mouth; Overgrowth mends every pod and doubles
-- its spitting. Rare, so no passive. Every player of it wears a spitter pod on each shoulder
-- (EquipmentWearController/Spitters). Its icons are still to draw: Human's emblem stands in until they are, and its
-- cards draw the pod.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BigBite = require(ReplicatedStorage.Data.Abilities.BigBite)
local Overgrowth = require(ReplicatedStorage.Data.Abilities.Overgrowth)
local SpitterPod = require(ReplicatedStorage.Data.Abilities.SpitterPod)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local data: TData.TClass = {
	Id = EClassesIds.BogMonster,
	Name = "Mandrake",
	Enabled = true,
	Rarity = "Rare",
	Price = 8000,
	Icon = EIcons.ClassHuman,
	Abilities = { BigBite, SpitterPod },
	Ultimate = Overgrowth,
	Looks = { "Spitter Shoulders" },
}

return table.freeze(data)
