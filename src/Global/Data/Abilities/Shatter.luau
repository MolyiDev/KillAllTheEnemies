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
	Cost = 30,
	CostStep = 3,
	Cooldown = 6.5,
	Range = 30,
	Radius = 0,
	Duration = 0,
	Damage = 145,
	Shards = 8,
	Levels = {
		{ { Stat = "Damage", Label = "SHARD DAMAGE", Value = 160 } },
		{ { Stat = "Shards", Label = "SHARDS", Value = 9 } },
		{ { Stat = "Damage", Label = "SHARD DAMAGE", Value = 175 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 5.5 } },
		{ { Stat = "Damage", Label = "SHARD DAMAGE", Value = 185 } },
	},
}

return table.freeze(data)
