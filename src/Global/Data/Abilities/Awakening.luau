local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.Awakening,
	Kind = "Awakening",
	Name = "Awakening",
	Icon = EIcons.AbilityAwakening,
	Description = "Statues crash down until 4 stand, then all of them wake and swoop onto the biggest crowds. Stone Ward is free and lands at once.",
	ChargeKills = 90,
	Range = 70,
	Radius = 11,
	Duration = 10,
	Damage = 340,
	EmpoweredCooldown = 0.5,
	Levels = {
		{ { Stat = "Damage", Label = "SWOOP DAMAGE", Value = 480 } },
		{ { Stat = "Duration", Label = "AWAKE TIME", Value = 12 } },
		{ { Stat = "ChargeKills", Label = "ABILITY KILLS TO FILL", Value = 72 } },
		{
			{ Stat = "Damage", Label = "SWOOP DAMAGE", Value = 560 },
			{ Stat = "Radius", Label = "SWOOP SIZE", Value = 13 },
		},
		{
			{ Stat = "Damage", Label = "SWOOP DAMAGE", Value = 620 },
			{ Stat = "ChargeKills", Label = "ABILITY KILLS TO FILL", Value = 68 },
		},
	},
}

return table.freeze(data)
