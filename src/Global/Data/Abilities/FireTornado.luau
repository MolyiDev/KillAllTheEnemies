local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.FireTornado,
	Kind = "FireTornado",
	Name = "Fire Tornado",
	Description = "Beat your wings into a fire tornado that hunts the crowd, grows with every fire it crosses, then explodes.",
	Icon = EIcons.AbilityFireTornado,
	Cost = 60,
	CostStep = 12,
	Cooldown = 13,
	Range = 60,
	Radius = 8,
	Duration = 5,
	-- A blow's, four a second on what is in it; a fall out of it and its blast are times this.
	Damage = 18,
	BlastRadius = 16,
	Levels = {
		{ { Stat = "Damage", Label = "DAMAGE", Value = 24 } },
		{ { Stat = "Duration", Label = "LASTS", Value = 6 } },
		{ { Stat = "Damage", Label = "DAMAGE", Value = 31 }, { Stat = "Radius", Label = "SIZE", Value = 9.5 } },
		{ { Stat = "Damage", Label = "DAMAGE", Value = 46 } },
		{
			{ Stat = "Cooldown", Label = "COOLDOWN", Value = 11 },
			{ Stat = "BlastRadius", Label = "EXPLOSION SIZE", Value = 20 },
		},
	},
}

return table.freeze(data)
