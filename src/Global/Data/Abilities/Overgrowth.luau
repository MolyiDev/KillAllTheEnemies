local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.Overgrowth,
	Kind = "Overgrowth",
	Name = "Overgrowth",
	Icon = EIcons.AbilityOvergrowth,
	Description = "A giant Spitter Pod erupts where you aim, slamming the monsters round it away, then rains huge thorns and globs of swamp on them. Every pod of yours is healed, grows and turns fiery, spitting faster and harder, and Spitter Pods are free.",
	ChargeKills = 150,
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
			{ Stat = "ChargeKills", Label = "CHARGE", Value = 125 },
		},
		{
			{ Stat = "Damage", Label = "THORN DAMAGE", Value = 44 },
			{ Stat = "Radius", Label = "GLOB SIZE", Value = 8 },
		},
		{
			{ Stat = "Duration", Label = "GIANT TIME", Value = 16 },
			{ Stat = "ChargeKills", Label = "CHARGE", Value = 108 },
		},
	},
}

return table.freeze(data)
