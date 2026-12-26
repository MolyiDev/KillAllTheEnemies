local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.Frenzy,
	Kind = "Frenzy",
	Name = "Frenzy",
	Description = "Leap and land a giant, smashing a crater. For 10 seconds you hit harder and wider, take less damage and your abilities come right back.",
	Icon = EIcons.AbilityFrenzy,
	ChargeKills = 44,
	Range = 40,
	-- Its area 1.3 times what it was since the crowd stands spaced (2026-12-14), so it takes as many.
	Radius = 20.8,
	Duration = 10,
	FlightSeconds = 0.9,
	Damage = 400,
	Size = 2,
	BonusHealth = 0.5,
	BlowsTaken = 0.6,
	BonusDamage = 0.5,
	-- The weapon in a giant's hands is Size times as long: its reach and its blasts go with it.
	BonusArea = 1,
	EmpoweredCooldown = 3,
	Levels = {
		{ { Stat = "Duration", Label = "LASTS", Value = 11 } },
		{ { Stat = "Damage", Label = "LANDING DAMAGE", Value = 600 } },
		{ { Stat = "ChargeKills", Label = "ABILITY KILLS TO FILL", Value = 38 } },
		{
			{ Stat = "Duration", Label = "LASTS", Value = 13 },
			{ Stat = "Radius", Label = "CRATER SIZE", Value = 26 },
		},
		{
			{ Stat = "Damage", Label = "LANDING DAMAGE", Value = 850 },
			{ Stat = "ChargeKills", Label = "ABILITY KILLS TO FILL", Value = 36 },
		},
	},
}

return table.freeze(data)
