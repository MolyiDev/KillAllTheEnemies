local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.MidnightRide,
	Kind = "MidnightRide",
	Name = "Midnight Ride",
	Icon = EIcons.AbilityMidnightRide,
	Description = "Mount your broom and fly over the team. Your first pass heals everyone and every defense to full, your trail rains healing sparks on teammates and defenses below, and Potion Toss has no cooldown and throws two bottles.",
	ChargeKills = 80,
	Range = 0,
	Speed = 34,
	Radius = 12,
	Duration = 8,
	Heal = 12,
	EmpoweredCooldown = 0.4,
	Levels = {
		{ { Stat = "Duration", Label = "RIDE TIME", Value = 9 } },
		{ { Stat = "Heal", Label = "SPARK HEALING", Value = 16 } },
		{ { Stat = "ChargeKills", Label = "CHARGE", Value = 72 } },
		{
			{ Stat = "Duration", Label = "RIDE TIME", Value = 10 },
			{ Stat = "Radius", Label = "SPARK REACH", Value = 15 },
		},
		{
			{ Stat = "Heal", Label = "SPARK HEALING", Value = 22 },
			{ Stat = "ChargeKills", Label = "CHARGE", Value = 65 },
		},
	},
}

return table.freeze(data)
