local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.Shatter,
	Kind = "Shatter",
	Name = "Shatter",
	Icon = EIcons.AbilityShatter,
	Description = "You and every statue of yours burst open, blasting stone shards into the monsters around you, even while your statues fly.",
	Cost = 40,
	CostStep = 10,
	Cooldown = 8,
	Range = 30,
	Radius = 0,
	Duration = 0,
	Damage = 70,
	Shards = 5,
	Levels = {
		{ { Stat = "Damage", Label = "SHARD DAMAGE", Value = 85 } },
		{ { Stat = "Shards", Label = "SHARDS", Value = 7 } },
		{ { Stat = "Damage", Label = "SHARD DAMAGE", Value = 100 } },
		{
			{ Stat = "Cooldown", Label = "COOLDOWN", Value = 6 },
			{ Stat = "Shards", Label = "SHARDS", Value = 9 },
		},
		{ { Stat = "Damage", Label = "SHARD DAMAGE", Value = 130 } },
	},
}

return table.freeze(data)
