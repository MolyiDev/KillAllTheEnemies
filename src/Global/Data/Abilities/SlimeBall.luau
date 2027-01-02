local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.SlimeBall,
	Kind = "SlimeBall",
	Name = "Slime Ball",
	Description = "Throw a happy ball of slime. Each time it hits, it splits in two, and each half jumps at the next monster: two, four, eight, pop!",
	Icon = EIcons.AbilitySlimeBall,
	Cost = 30,
	CostStep = 6,
	Cooldown = 6,
	Range = 60,
	Radius = 4,
	Duration = 0,
	Damage = 36,
	Levels = {
		{ { Stat = "Damage", Label = "DAMAGE", Value = 43 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 5 } },
		{ { Stat = "Damage", Label = "DAMAGE", Value = 50 } },
		{ { Stat = "Damage", Label = "DAMAGE", Value = 54 }, { Stat = "Radius", Label = "SPLAT SIZE", Value = 5 } },
		{ { Stat = "Damage", Label = "DAMAGE", Value = 58 }, { Stat = "Cooldown", Label = "COOLDOWN", Value = 4 } },
	},
}

return table.freeze(data)
