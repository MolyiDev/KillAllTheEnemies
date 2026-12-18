local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.BigBite,
	Kind = "BigBite",
	Name = "Big Bite",
	Icon = EIcons.AbilityBigBite,
	Description = "Roots burst out of the floor, hook every monster around your aim and drag them into a knot, then a giant mouth bursts up and swallows them whole. Whatever lives is spat out into a slowing swamp.",
	Cost = 35,
	CostStep = 10,
	Cooldown = 12,
	Range = 60,
	-- Its area 1.3 times what it was since the crowd stands spaced (2026-12-14), so it takes as many.
	Radius = 15.6,
	Duration = 4,
	Damage = 180,
	BossShare = 0.04,
	Levels = {
		{ { Stat = "Damage", Label = "BITE DAMAGE", Value = 220 } },
		{ { Stat = "Radius", Label = "BITE SIZE", Value = 16.9 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 10 } },
		{
			{ Stat = "Damage", Label = "BITE DAMAGE", Value = 290 },
			{ Stat = "Radius", Label = "BITE SIZE", Value = 18.2 },
		},
		{
			{ Stat = "Damage", Label = "BITE DAMAGE", Value = 350 },
			{ Stat = "Duration", Label = "SWAMP TIME", Value = 6 },
		},
	},
}

return table.freeze(data)
