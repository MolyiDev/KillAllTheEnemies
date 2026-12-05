local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.GraveGrasp,
	Kind = "GraveGrasp",
	Name = "Grave Grasp",
	Description = "A giant skeleton hand claws out of the ground, hunts down the biggest crowd and smashes it flat. What it crushes is dragged under and leaves a pile of bones.",
	Icon = EIcons.AbilityGraveGrasp,
	Cost = 50,
	CostStep = 8,
	Cooldown = 12,
	Range = 60,
	Radius = 7,
	Duration = 3,
	Speed = 30,
	Damage = 160,
	Levels = {
		{ { Stat = "Damage", Label = "SMASH DAMAGE", Value = 210 } },
		{ { Stat = "Radius", Label = "HAND SIZE", Value = 8.2 } },
		{ { Stat = "Damage", Label = "SMASH DAMAGE", Value = 280 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 9.5 } },
		{
			{ Stat = "Damage", Label = "SMASH DAMAGE", Value = 380 },
			{ Stat = "Radius", Label = "HAND SIZE", Value = 9.5 },
		},
	},
}

return table.freeze(data)
