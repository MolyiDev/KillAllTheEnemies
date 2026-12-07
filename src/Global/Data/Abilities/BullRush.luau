local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.BullRush,
	Kind = "BullRush",
	Name = "Bull Rush",
	Description = "Charge head down. Monsters pile up on your horns, and the whole heap is slammed down when you stop. Press again to stop and roar.",
	Icon = EIcons.AbilityBullRush,
	Cost = 45,
	CostStep = 12,
	CostStepGrowth = 3,
	Cooldown = 12,
	Range = 80,
	Radius = 4,
	Duration = 2,
	Speed = 40,
	Damage = 60,
	Levels = {
		{ { Stat = "Damage", Label = "HEAP DAMAGE", Value = 95 } },
		{
			{ Stat = "Duration", Label = "CHARGE TIME", Value = 2.5 },
			{ Stat = "Radius", Label = "HEAP WIDTH", Value = 5.5 },
		},
		{ { Stat = "Damage", Label = "HEAP DAMAGE", Value = 140 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 9 } },
		{
			{ Stat = "Damage", Label = "HEAP DAMAGE", Value = 240 },
			{ Stat = "Duration", Label = "CHARGE TIME", Value = 3 },
		},
	},
}

return table.freeze(data)
