local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.CorpseLance,
	Kind = "CorpseLance",
	Name = "Corpse Lance",
	Description = "A ring of bone spears the nearest monsters and throws them back Stunned for 2 seconds. Every bone pile adds spikes that hunt the Doomed one.",
	Icon = EIcons.AbilityCorpseLance,
	Cost = 30,
	CostStep = 5,
	Cooldown = 8,
	-- How far round the Lich, and round each pile of bones (gathered from anywhere), the volley's spikes hunt; the
	-- ring's reach and how many bodies it spears.
	Range = 50,
	Radius = 0,
	BlastRadius = 16,
	Blows = 10,
	Duration = 6,
	Damage = 88,
	Levels = {
		{ { Stat = "Damage", Label = "SPIKE DAMAGE", Value = 116 } },
		{ { Stat = "BlastRadius", Label = "RING SIZE", Value = 19 } },
		{ { Stat = "Damage", Label = "SPIKE DAMAGE", Value = 168 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 5.5 } },
		{
			{ Stat = "Damage", Label = "SPIKE DAMAGE", Value = 228 },
			{ Stat = "Blows", Label = "RING SPIKES", Value = 14 },
		},
	},
}

return table.freeze(data)
