-- The builder (PlanAbilities.md, Mandrake): carries the team by growing a garden. Spitter Pod plants turrets that
-- monsters bite, fed Gold to grow; Big Bite drags a crowd into a giant mouth; Overgrowth mends every pod and doubles
-- its spitting. Rare, so no passive. Every player of it wears a spitter pod on each shoulder
-- (EquipmentWearController/Spitters). Its cards draw the pod.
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
	Icon = EIcons.ClassMandrake,
	Abilities = { BigBite, SpitterPod },
	Ultimate = Overgrowth,
	Looks = { "Spitter Shoulders", "Toad Ride" },
}

return table.freeze(data)
