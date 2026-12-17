local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.Awakening,
	Kind = "Awakening",
	Name = "Awakening",
	Icon = EIcons.AbilityAwakening,
	Description = "Statues crash down around you until 4 stand, then every one tears free of its plinth, eyes blazing, and swoops onto the thickest crowds. Stone Ward is free and lands at once.",
	ChargeKills = 103,
	Range = 70,
	Radius = 11,
	Duration = 10,
	Damage = 260,
	EmpoweredCooldown = 0.5,
	Levels = {
		{ { Stat = "Damage", Label = "SWOOP DAMAGE", Value = 320 } },
		{ { Stat = "Duration", Label = "AWAKE TIME", Value = 12 } },
		{ { Stat = "ChargeKills", Label = "CHARGE", Value = 95 } },
		{
			{ Stat = "Damage", Label = "SWOOP DAMAGE", Value = 420 },
			{ Stat = "Radius", Label = "SWOOP SIZE", Value = 13 },
		},
		{
			{ Stat = "Damage", Label = "SWOOP DAMAGE", Value = 460 },
			{ Stat = "ChargeKills", Label = "CHARGE", Value = 76 },
		},
	},
}

return table.freeze(data)
