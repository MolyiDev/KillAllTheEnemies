local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.PotionToss,
	Kind = "PotionToss",
	Name = "Potion Toss",
	Description = "Lob a heart of healing potion at the teammate or monster you aim at, or the most hurt teammate near you. It smashes in sparkles, heals your teammate and burns every monster around it.",
	Cost = 35,
	CostStep = 8,
	Cooldown = 6,
	Range = 70,
	Radius = 7,
	Duration = 0,
	Heal = 35,
	Damage = 40,
	BlastRadius = 8,
	EmpoweredCooldown = 0.4,
	Levels = {
		{ { Stat = "Heal", Label = "HEALING", Value = 45 } },
		{
			{ Stat = "Range", Label = "THROW RANGE", Value = 85 },
			{ Stat = "Damage", Label = "SPLASH DAMAGE", Value = 55 },
		},
		{ { Stat = "Heal", Label = "HEALING", Value = 55 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 4.5 } },
		{
			{ Stat = "Heal", Label = "HEALING", Value = 70 },
			{ Stat = "Damage", Label = "SPLASH DAMAGE", Value = 80 },
			{ Stat = "BlastRadius", Label = "SPLASH SIZE", Value = 10 },
		},
	},
}

return table.freeze(data)
