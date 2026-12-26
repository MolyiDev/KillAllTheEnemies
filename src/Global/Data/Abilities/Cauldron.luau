local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.Cauldron,
	Kind = "Cauldron",
	Name = "Cauldron",
	Icon = EIcons.AbilityCauldron,
	Description = "Drop a bubbling cauldron where you aim. It heals teammates and defenses in its ring and boils monsters that wander in.",
	Cost = 60,
	CostStep = 15,
	Cooldown = 18,
	Range = 40,
	Radius = 14,
	Duration = 10,
	Heal = 10,
	Damage = 114,
	BlastRadius = 7,
	Levels = {
		{ { Stat = "Heal", Label = "HEALING", Value = 13 } },
		{ { Stat = "Radius", Label = "RING SIZE", Value = 16 } },
		{
			{ Stat = "Duration", Label = "BOIL TIME", Value = 12 },
			{ Stat = "Damage", Label = "BOIL DAMAGE", Value = 128 },
		},
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 14 } },
		{
			{ Stat = "Heal", Label = "HEALING", Value = 17 },
			{ Stat = "Radius", Label = "RING SIZE", Value = 18 },
		},
	},
}

return table.freeze(data)
