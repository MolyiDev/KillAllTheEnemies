local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.BouncePad,
	Kind = "BouncePad",
	Name = "Bounce Pad",
	Description = "Slap a slime pad down under the crowd and fling them sky high. They splat on whoever they land on. Jump on it yourself to bounce away.",
	Icon = EIcons.AbilityBouncePad,
	Cost = 45,
	CostStep = 10,
	Cooldown = 11,
	Range = 55,
	Radius = 7.5,
	Duration = 6,
	Damage = 70,
	BlastRadius = 5,
	Levels = {
		{ { Stat = "Duration", Label = "LASTS", Value = 7 } },
		{ { Stat = "Damage", Label = "SPLAT DAMAGE", Value = 84 } },
		{ { Stat = "Radius", Label = "PAD SIZE", Value = 9 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 9 } },
		{ { Stat = "Damage", Label = "SPLAT DAMAGE", Value = 94 }, { Stat = "Duration", Label = "LASTS", Value = 8 } },
	},
}

return table.freeze(data)
