local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.FoamCannon,
	Kind = "FoamCannon",
	Name = "Foam Cannon",
	Icon = EIcons.AbilityFoamCannon,
	Description = "Spray a cone of foam that locks enemies in place. Foamed enemies take more damage.",
	Cost = 50,
	CostStep = 6,
	Cooldown = 11,
	Range = 30,
	Radius = 0,
	Duration = 4.5,
	AngleDeg = 60,
	DamageTaken = 1.6,
	Levels = {
		{ { Stat = "Duration", Label = "HOLD", Value = 5.5 } },
		{
			{ Stat = "AngleDeg", Label = "SPRAY WIDTH", Value = 80 },
			{ Stat = "Range", Label = "RANGE", Value = 36 },
		},
		{ { Stat = "DamageTaken", Label = "EXTRA DAMAGE", Value = 1.7 } },
		{
			{ Stat = "Duration", Label = "HOLD", Value = 7 },
			{ Stat = "Cooldown", Label = "COOLDOWN", Value = 9 },
		},
		{
			{ Stat = "DamageTaken", Label = "EXTRA DAMAGE", Value = 1.8 },
			{ Stat = "Range", Label = "RANGE", Value = 42 },
		},
	},
}

return table.freeze(data)
