local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.OrbitalCannon,
	Kind = "OrbitalCannon",
	Name = "Orbital Cannon",
	Description = "Call down a beam from orbit. It burns through the crowd and hunts down bosses.",
	ChargeKills = 80,
	Range = 140,
	Radius = 8,
	Duration = 6,
	TargetSeconds = 1,
	Speed = 16,
	TickSeconds = 0.2,
	BossShare = 0.002,
	Levels = {
		{ { Stat = "Duration", Label = "LASTS", Value = 7.5 } },
		{ { Stat = "Radius", Label = "BEAM SIZE", Value = 10 } },
		{ { Stat = "ChargeKills", Label = "CHARGE", Value = 65 } },
		{
			{ Stat = "Duration", Label = "LASTS", Value = 9 },
			{ Stat = "BossShare", Label = "BOSS DAMAGE", Value = 0.003 },
		},
		{
			{ Stat = "Radius", Label = "BEAM SIZE", Value = 12 },
			{ Stat = "ChargeKills", Label = "CHARGE", Value = 55 },
		},
	},
}

return table.freeze(data)
