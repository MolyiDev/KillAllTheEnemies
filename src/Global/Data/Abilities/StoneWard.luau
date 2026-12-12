local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.StoneWard,
	Kind = "StoneWard",
	Name = "Stone Ward",
	Icon = EIcons.AbilityStoneWard,
	Description = "A gargoyle statue crashes down where you aim, smashing the monsters under it out of the way, and stands guard as a wall they have to chew through.",
	Cost = 30,
	CostStep = 8,
	CostStepGrowth = 1,
	Cooldown = 5,
	Range = 60,
	Radius = 0,
	BlastRadius = 9,
	Duration = 0,
	Damage = 70,
	Health = 300,
	FlightSeconds = 0.55,
	EmpoweredDrop = 0.2,
	Levels = {
		{ { Stat = "Health", Label = "STATUE HEALTH", Value = 400 } },
		{ { Stat = "Damage", Label = "LANDING DAMAGE", Value = 100 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 4 } },
		{
			{ Stat = "Health", Label = "STATUE HEALTH", Value = 550 },
			{ Stat = "Damage", Label = "LANDING DAMAGE", Value = 140 },
		},
		{
			{ Stat = "Health", Label = "STATUE HEALTH", Value = 700 },
			{ Stat = "Damage", Label = "LANDING DAMAGE", Value = 180 },
		},
	},
}

return table.freeze(data)
