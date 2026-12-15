local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.OrbitalCannon,
	Kind = "OrbitalCannon",
	Name = "Orbital Cannon",
	Icon = EIcons.AbilityOrbitalCannon,
	Description = "Call down a beam from orbit. It burns through the crowd and hunts down bosses.",
	ChargeKills = 110,
	Range = 140,
	Radius = 8,
	-- Faster and longer since the crowd stands spaced (2026-12-14: 16 studs a second for 4 s before), its size kept:
	-- it sweeps about three times the floor, so it burns through as much of the crowd.
	Duration = 8,
	TargetSeconds = 1,
	Speed = 22,
	TickSeconds = 0.2,
	BossShare = 0.002,
	Levels = {
		{ { Stat = "Duration", Label = "LASTS", Value = 9.5 } },
		{ { Stat = "Radius", Label = "BEAM SIZE", Value = 10 } },
		{ { Stat = "ChargeKills", Label = "CHARGE", Value = 95 } },
		{
			{ Stat = "Duration", Label = "LASTS", Value = 11 },
			{ Stat = "BossShare", Label = "BOSS DAMAGE", Value = 0.003 },
		},
		{
			{ Stat = "Radius", Label = "BEAM SIZE", Value = 12 },
			{ Stat = "ChargeKills", Label = "CHARGE", Value = 96 },
		},
	},
}

return table.freeze(data)
