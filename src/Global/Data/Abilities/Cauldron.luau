local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.Cauldron,
	Kind = "Cauldron",
	Name = "Cauldron",
	Icon = EIcons.AbilityCauldron,
	Description = "A bubbling cauldron crashes down where you aim. Teammates and defenses in its ring heal, and monsters that wander in are boiled and spat back out.",
	Cost = 60,
	CostStep = 15,
	Cooldown = 18,
	Range = 40,
	Radius = 14,
	Duration = 10,
	Heal = 10,
	Damage = 31,
	BlastRadius = 7,
	Levels = {
		{ { Stat = "Heal", Label = "HEALING", Value = 13 } },
		{ { Stat = "Radius", Label = "RING SIZE", Value = 16 } },
		{
			{ Stat = "Duration", Label = "BOIL TIME", Value = 12 },
			{ Stat = "Damage", Label = "BOIL DAMAGE", Value = 40 },
		},
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 14 } },
		{
			{ Stat = "Heal", Label = "HEALING", Value = 17 },
			{ Stat = "Radius", Label = "RING SIZE", Value = 18 },
		},
	},
}

return table.freeze(data)
