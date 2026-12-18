local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.CorpseLance,
	Kind = "CorpseLance",
	Name = "Corpse Lance",
	Description = "A ring of bone bursts out of the ground around you, spearing the nearest monsters and throwing them back Stunned for 2 seconds. Every pile of bones on the field adds spikes that hunt the Doomed one.",
	Icon = EIcons.AbilityCorpseLance,
	Cost = 30,
	CostStep = 8,
	Cooldown = 8,
	-- How far round the Lich, and round each pile of bones (gathered from anywhere), the volley's spikes hunt; the
	-- ring's reach and how many bodies it spears.
	Range = 50,
	Radius = 0,
	BlastRadius = 16,
	Blows = 10,
	Duration = 6,
	Damage = 65,
	Levels = {
		{ { Stat = "Damage", Label = "SPIKE DAMAGE", Value = 90 } },
		{ { Stat = "BlastRadius", Label = "RING SIZE", Value = 19 } },
		{ { Stat = "Damage", Label = "SPIKE DAMAGE", Value = 120 } },
		{ { Stat = "Cooldown", Label = "COOLDOWN", Value = 6 } },
		{
			{ Stat = "Damage", Label = "SPIKE DAMAGE", Value = 210 },
			{ Stat = "Blows", Label = "RING SPIKES", Value = 14 },
		},
	},
}

return table.freeze(data)
