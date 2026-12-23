local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.BullRush,
	Kind = "BullRush",
	Name = "Bull Rush",
	Description = "Charge head down, piling monsters onto your horns, and slam the whole heap down when you stop. Press again to stop early.",
	Icon = EIcons.AbilityBullRush,
	Cost = 30,
	CostStep = 12,
	CostStepGrowth = 3,
	Cooldown = 12,
	Range = 80,
	Radius = 4,
	Duration = 2,
	Speed = 40,
	Damage = 80,
	Levels = {
		{ { Stat = "Damage", Label = "HEAP DAMAGE", Value = 130 } },
		{
			{ Stat = "Duration", Label = "CHARGE TIME", Value = 2.5 },
			{ Stat = "Radius", Label = "HEAP WIDTH", Value = 5.5 },
		},
		{ { Stat = "Damage", Label = "HEAP DAMAGE", Value = 200 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 9 } },
		{
			{ Stat = "Damage", Label = "HEAP DAMAGE", Value = 300 },
			{ Stat = "Duration", Label = "CHARGE TIME", Value = 3 },
		},
	},
}

return table.freeze(data)
