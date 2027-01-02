local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.GiantSlime,
	Kind = "GiantSlime",
	Name = "Giant Slime",
	Description = "Ride a giant slime that swallows monsters and grows, then bursts into little slimes that hunt the rest. Slime Ball is free meanwhile.",
	Icon = EIcons.AbilityGiantSlime,
	ChargeKills = 60,
	Range = 0,
	Radius = 9,
	Duration = 8,
	Speed = 27,
	Damage = 160,
	BlastRadius = 20,
	EmpoweredCooldown = 1.1,
	Levels = {
		{ { Stat = "Duration", Label = "LASTS", Value = 9 } },
		{ { Stat = "Damage", Label = "BURST DAMAGE", Value = 210 } },
		{ { Stat = "ChargeKills", Label = "ABILITY KILLS TO FILL", Value = 52 } },
		{ { Stat = "Duration", Label = "LASTS", Value = 10 }, { Stat = "Radius", Label = "SIZE", Value = 10.5 } },
		{
			{ Stat = "Damage", Label = "BURST DAMAGE", Value = 280 },
			{ Stat = "ChargeKills", Label = "ABILITY KILLS TO FILL", Value = 50 },
		},
	},
}

return table.freeze(data)
