local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.DragonForm,
	Kind = "DragonForm",
	Name = "Dragon Form",
	Description = "Leap into the crowd and turn into a dragon. Burn a road of fire from the air, then fight on with Fire Breath for free.",
	Icon = EIcons.AbilityDragonForm,
	ChargeKills = 48,
	Range = 95,
	Radius = 14,
	Duration = 14,
	Damage = 360,
	BlastRadius = 20,
	BonusHealth = 0.75,
	BlowsTaken = 0.3,
	EmpoweredCooldown = 0.5,
	Levels = {
		{ { Stat = "Duration", Label = "LASTS", Value = 16 } },
		{ { Stat = "Damage", Label = "DAMAGE", Value = 460 } },
		{
			{ Stat = "Damage", Label = "DAMAGE", Value = 600 },
			{ Stat = "ChargeKills", Label = "ABILITY KILLS TO FILL", Value = 42 },
		},
		{ { Stat = "Duration", Label = "LASTS", Value = 18 }, { Stat = "Radius", Label = "FIRE WIDTH", Value = 17 } },
		{
			{ Stat = "Damage", Label = "DAMAGE", Value = 860 },
			{ Stat = "ChargeKills", Label = "ABILITY KILLS TO FILL", Value = 38 },
		},
	},
}

return table.freeze(data)
