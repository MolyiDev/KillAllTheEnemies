local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.Shatter,
	Kind = "Shatter",
	Name = "Shatter",
	Icon = EIcons.AbilityShatter,
	Description = "You and every statue of yours burst, blasting stone shards into the monsters around, even while your statues fly.",
	Cost = 40,
	CostStep = 5,
	Cooldown = 7,
	Range = 30,
	Radius = 0,
	Duration = 0,
	Damage = 80,
	Shards = 5,
	Levels = {
		{ { Stat = "Damage", Label = "SHARD DAMAGE", Value = 100 } },
		{ { Stat = "Shards", Label = "SHARDS", Value = 7 } },
		{ { Stat = "Damage", Label = "SHARD DAMAGE", Value = 115 } },
		{
			{ Stat = "Cooldown", Label = "COOLDOWN", Value = 6 },
			{ Stat = "Shards", Label = "SHARDS", Value = 9 },
		},
		{ { Stat = "Damage", Label = "SHARD DAMAGE", Value = 140 } },
	},
}

return table.freeze(data)
