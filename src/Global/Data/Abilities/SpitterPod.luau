local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.SpitterPod,
	Kind = "SpitterPod",
	Name = "Spitter Pod",
	Icon = EIcons.AbilitySpitterPod,
	Description = "Toss a seed that sprouts a snapping plant, spitting thorns at monsters near it. Aim at your pod to feed it Gold: it grows and spits more.",
	Cost = 30,
	CostStep = 8,
	CostStepGrowth = 1,
	Cooldown = 1,
	Range = 55,
	Radius = 34,
	Duration = 0,
	Damage = 18,
	Health = 90,
	FlightSeconds = 0.5,
	EmpoweredDrop = 0.15,
	Levels = {
		{ { Stat = "Damage", Label = "THORN DAMAGE", Value = 20 } },
		{ { Stat = "Radius", Label = "SPIT RANGE", Value = 38 } },
		{ { Stat = "Damage", Label = "THORN DAMAGE", Value = 21 } },
		{ { Stat = "Radius", Label = "SPIT RANGE", Value = 40 } },
		{
			{ Stat = "Damage", Label = "THORN DAMAGE", Value = 23 },
			{ Stat = "Radius", Label = "SPIT RANGE", Value = 42 },
		},
	},
}

return table.freeze(data)
