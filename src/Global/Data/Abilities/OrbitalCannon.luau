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
	-- Its levels add little to the beam and more to bosses (Balance.md section 15): a beam much longer or wider than
	-- this fills its own next charge, and the free class ran ahead of every other.
	Levels = {
		{ { Stat = "Duration", Label = "LASTS", Value = 8.5 } },
		{ { Stat = "BossShare", Label = "BOSS DAMAGE", Value = 0.003 } },
		{ { Stat = "ChargeKills", Label = "ABILITY KILLS TO FILL", Value = 105 } },
		{ { Stat = "Radius", Label = "BEAM SIZE", Value = 8.5 } },
		{ { Stat = "BossShare", Label = "BOSS DAMAGE", Value = 0.004 } },
	},
}

return table.freeze(data)
