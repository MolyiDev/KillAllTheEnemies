local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.GraveGrasp,
	Kind = "GraveGrasp",
	Name = "Grave Grasp",
	Description = "A giant skeleton hand claws out of the ground and smashes the biggest crowd flat, leaving a pile of bones.",
	Icon = EIcons.AbilityGraveGrasp,
	Cost = 50,
	CostStep = 5,
	Cooldown = 9,
	Range = 60,
	Radius = 8.5,
	Duration = 3,
	Speed = 30,
	Damage = 255,
	Levels = {
		{ { Stat = "Damage", Label = "SMASH DAMAGE", Value = 320 } },
		{ { Stat = "Radius", Label = "HAND SIZE", Value = 9.5 } },
		{ { Stat = "Damage", Label = "SMASH DAMAGE", Value = 470 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 7.5 } },
		{
			{ Stat = "Damage", Label = "SMASH DAMAGE", Value = 570 },
			{ Stat = "Radius", Label = "HAND SIZE", Value = 10.5 },
		},
	},
}

return table.freeze(data)
