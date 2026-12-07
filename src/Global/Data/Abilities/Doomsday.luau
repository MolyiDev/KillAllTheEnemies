local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.Doomsday,
	Kind = "Doomsday",
	Name = "Doomsday",
	Description = "Storm clouds roll in and two giant skeletons rise and hunt monsters on their own. Fire a ray you can sweep across the field that Dooms all it touches, and Corpse Lance has no cooldown.",
	Icon = EIcons.AbilityDoomsday,
	ChargeKills = 100,
	Range = 60,
	Radius = 7,
	Duration = 10,
	Damage = 300,
	GuardDamage = 160,
	EmpoweredCooldown = 0.6,
	Levels = {
		{ { Stat = "Duration", Label = "GUARD TIME", Value = 11.5 } },
		{
			{ Stat = "Damage", Label = "RAY DAMAGE", Value = 420 },
			{ Stat = "GuardDamage", Label = "GUARD DAMAGE", Value = 190 },
		},
		{ { Stat = "ChargeKills", Label = "CHARGE", Value = 85 } },
		{
			{ Stat = "Duration", Label = "GUARD TIME", Value = 13 },
			{ Stat = "Radius", Label = "RAY WIDTH", Value = 9 },
		},
		{
			{ Stat = "Damage", Label = "RAY DAMAGE", Value = 600 },
			{ Stat = "GuardDamage", Label = "GUARD DAMAGE", Value = 240 },
			{ Stat = "ChargeKills", Label = "CHARGE", Value = 75 },
		},
	},
}

return table.freeze(data)
