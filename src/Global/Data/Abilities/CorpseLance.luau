local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.CorpseLance,
	Kind = "CorpseLance",
	Name = "Corpse Lance",
	Description = "Spikes of bone burst out of the ground around you and out of every pile of bones near you, and hunt the Doomed one first.",
	Icon = EIcons.AbilityCorpseLance,
	Cost = 40,
	CostStep = 8,
	Cooldown = 8,
	Range = 50,
	Radius = 25,
	Duration = 6,
	Damage = 65,
	Levels = {
		{ { Stat = "Damage", Label = "SPIKE DAMAGE", Value = 90 } },
		{ { Stat = "Radius", Label = "GATHER RANGE", Value = 32 } },
		{ { Stat = "Damage", Label = "SPIKE DAMAGE", Value = 120 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 6 } },
		{
			{ Stat = "Damage", Label = "SPIKE DAMAGE", Value = 190 },
			{ Stat = "Radius", Label = "GATHER RANGE", Value = 40 },
		},
	},
}

return table.freeze(data)
