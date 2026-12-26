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
	CostStep = 6,
	Cooldown = 9,
	Range = 80,
	Radius = 5.5,
	Duration = 2,
	Speed = 40,
	Damage = 140,
	Levels = {
		{ { Stat = "Damage", Label = "HEAP DAMAGE", Value = 210 } },
		{
			{ Stat = "Duration", Label = "CHARGE TIME", Value = 2.5 },
			{ Stat = "Radius", Label = "HEAP WIDTH", Value = 7 },
		},
		{ { Stat = "Damage", Label = "HEAP DAMAGE", Value = 320 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 7 } },
		{
			{ Stat = "Damage", Label = "HEAP DAMAGE", Value = 500 },
			{ Stat = "Duration", Label = "CHARGE TIME", Value = 3 },
		},
	},
}

return table.freeze(data)
