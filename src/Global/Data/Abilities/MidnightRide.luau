local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.MidnightRide,
	Kind = "MidnightRide",
	Name = "Midnight Ride",
	Icon = EIcons.AbilityMidnightRide,
	Description = "Fly your broom over the team. The first pass heals teammates and defenses to full, then your trail rains healing. Potion Toss throws two with no cooldown.",
	ChargeKills = 66,
	Range = 0,
	Speed = 34,
	Radius = 12,
	Duration = 8,
	Heal = 12,
	EmpoweredCooldown = 0.4,
	Levels = {
		{ { Stat = "Duration", Label = "RIDE TIME", Value = 9 } },
		{ { Stat = "Heal", Label = "SPARK HEALING", Value = 16 } },
		{ { Stat = "ChargeKills", Label = "ABILITY KILLS TO FILL", Value = 60 } },
		{
			{ Stat = "Duration", Label = "RIDE TIME", Value = 10 },
			{ Stat = "Radius", Label = "SPARK REACH", Value = 15 },
		},
		{
			{ Stat = "Heal", Label = "SPARK HEALING", Value = 22 },
			{ Stat = "ChargeKills", Label = "ABILITY KILLS TO FILL", Value = 58 },
		},
	},
}

return table.freeze(data)
