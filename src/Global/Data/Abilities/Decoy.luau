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
	-- Dear to cast early: at a cheap start its lure made the free class the safest in the first waves (Balance.md 15).
	Cost = 55,
	CostStep = 16,
	CostStepGrowth = 4,
	Cooldown = 14,
	Range = 45,
	-- Lure and blast grown since the crowd stands spaced (2026-12-14: 32 and 12 before), so a pop takes as many.
	Radius = 44,
	Duration = 6,
	Blows = 12,
	FlightSeconds = 0.5,
	Damage = 100,
	BlastRadius = 18,
	Levels = {
		{ { Stat = "Damage", Label = "POP DAMAGE", Value = 130 } },
		{
			{ Stat = "Radius", Label = "LURE RANGE", Value = 55 },
			{ Stat = "Blows", Label = "BLOWS", Value = 18 },
		},
		{
			{ Stat = "Damage", Label = "POP DAMAGE", Value = 165 },
			{ Stat = "BlastRadius", Label = "BLAST SIZE", Value = 22 },
		},
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 11 } },
		{
			{ Stat = "Damage", Label = "POP DAMAGE", Value = 200 },
			{ Stat = "Radius", Label = "LURE RANGE", Value = 60 },
		},
	},
}

return table.freeze(data)
