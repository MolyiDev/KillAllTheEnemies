local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.Decoy,
	Kind = "Decoy",
	Name = "Decoy",
	Icon = EIcons.AbilityDecoy,
	Description = "Throw a blow-up copy of yourself. Nearby enemies swarm it, and it pops in their faces.",
	Cost = 40,
	CostStep = 16,
	CostStepGrowth = 4,
	Cooldown = 14,
	Range = 45,
	Radius = 32,
	Duration = 6,
	Blows = 12,
	FlightSeconds = 0.5,
	Damage = 100,
	BlastRadius = 12,
	Levels = {
		{ { Stat = "Damage", Label = "POP DAMAGE", Value = 140 } },
		{
			{ Stat = "Radius", Label = "LURE RANGE", Value = 40 },
			{ Stat = "Blows", Label = "BLOWS", Value = 18 },
		},
		{
			{ Stat = "Damage", Label = "POP DAMAGE", Value = 190 },
			{ Stat = "BlastRadius", Label = "BLAST SIZE", Value = 15 },
		},
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 11 } },
		{
			{ Stat = "Damage", Label = "POP DAMAGE", Value = 250 },
			{ Stat = "Radius", Label = "LURE RANGE", Value = 44 },
		},
	},
}

return table.freeze(data)
