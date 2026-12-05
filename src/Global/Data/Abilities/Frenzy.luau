local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.Frenzy,
	Kind = "Frenzy",
	Name = "Frenzy",
	Description = "Leap into the air and land a giant, smashing a crater. For 10 seconds you hit harder and wider, take less damage and your abilities come right back.",
	Icon = EIcons.AbilityFrenzy,
	ChargeKills = 90,
	Range = 40,
	Radius = 16,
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
		{ { Stat = "Damage", Label = "LANDING DAMAGE", Value = 550 } },
		{ { Stat = "ChargeKills", Label = "CHARGE", Value = 75 } },
		{
			{ Stat = "Duration", Label = "LASTS", Value = 12.5 },
			{ Stat = "Radius", Label = "CRATER SIZE", Value = 20 },
		},
		{
			{ Stat = "Damage", Label = "LANDING DAMAGE", Value = 750 },
			{ Stat = "ChargeKills", Label = "CHARGE", Value = 65 },
		},
	},
}

return table.freeze(data)
