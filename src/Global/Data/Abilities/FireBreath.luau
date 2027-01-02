local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.FireBreath,
	Kind = "FireBreath",
	Name = "Fire Breath",
	Description = "Breathe fire where you look while you keep shooting. The floor burns where it passed.",
	Icon = EIcons.AbilityFireBreath,
	Cost = 50,
	CostStep = 9,
	Cooldown = 9,
	Range = 34,
	Radius = 5,
	Duration = 2.6,
	AngleDeg = 34,
	-- A blow's, one every fifth of a second (DragonFireCore.Breath).
	Damage = 24,
	Levels = {
		{ { Stat = "Damage", Label = "DAMAGE", Value = 31 } },
		{ { Stat = "Range", Label = "RANGE", Value = 40 } },
		{ { Stat = "Duration", Label = "LASTS", Value = 3.2 } },
		{ { Stat = "Damage", Label = "DAMAGE", Value = 44 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 7.5 }, { Stat = "AngleDeg", Label = "WIDTH", Value = 42 } },
	},
}

return table.freeze(data)
