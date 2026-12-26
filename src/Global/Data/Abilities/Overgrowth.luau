local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.Overgrowth,
	Kind = "Overgrowth",
	Name = "Overgrowth",
	Icon = EIcons.AbilityOvergrowth,
	Description = "A giant Spitter Pod erupts where you aim and rains thorns and swamp on the crowd. Your pods heal, grow and spit harder, and Spitter Pods are free.",
	ChargeKills = 180,
	Range = 40,
	Radius = 7,
	BlastRadius = 10,
	Duration = 12,
	Damage = 30,
	Health = 1500,
	EmpoweredCooldown = 0.35,
	Levels = {
		{ { Stat = "Damage", Label = "THORN DAMAGE", Value = 36 } },
		{ { Stat = "Duration", Label = "GIANT TIME", Value = 14 } },
		{
			{ Stat = "Health", Label = "GIANT HEALTH", Value = 2000 },
			{ Stat = "ChargeKills", Label = "ABILITY KILLS TO FILL", Value = 120 },
		},
		{
			{ Stat = "Damage", Label = "THORN DAMAGE", Value = 44 },
			{ Stat = "Radius", Label = "GLOB SIZE", Value = 8 },
		},
		{
			{ Stat = "Duration", Label = "GIANT TIME", Value = 16 },
			{ Stat = "ChargeKills", Label = "ABILITY KILLS TO FILL", Value = 108 },
		},
	},
}

return table.freeze(data)
