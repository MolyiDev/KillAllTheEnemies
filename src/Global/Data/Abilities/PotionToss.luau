local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.PotionToss,
	Kind = "PotionToss",
	Name = "Potion Toss",
	Icon = EIcons.AbilityPotionToss,
	Description = "Lob a heart of healing potion at the teammate, monster or defense you aim at, at your own feet to heal yourself, or at the most hurt teammate near you. It smashes in sparkles, heals everyone and everything around it, most right where it lands, and burns every monster there.",
	Cost = 35,
	CostStep = 8,
	Cooldown = 6,
	Range = 70,
	-- Its area 1.3 times what it was since the crowd stands spaced (2026-12-14), so it takes as many.
	Radius = 9.1,
	Duration = 0,
	Heal = 35,
	Damage = 78,
	BlastRadius = 10.4,
	EmpoweredCooldown = 0.4,
	Levels = {
		{ { Stat = "Heal", Label = "HEALING", Value = 45 } },
		{
			{ Stat = "Range", Label = "THROW RANGE", Value = 85 },
			{ Stat = "Damage", Label = "SPLASH DAMAGE", Value = 95 },
		},
		{ { Stat = "Heal", Label = "HEALING", Value = 55 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 4.5 } },
		{
			{ Stat = "Heal", Label = "HEALING", Value = 70 },
			{ Stat = "Damage", Label = "SPLASH DAMAGE", Value = 110 },
			{ Stat = "BlastRadius", Label = "SPLASH SIZE", Value = 13 },
		},
	},
}

return table.freeze(data)
