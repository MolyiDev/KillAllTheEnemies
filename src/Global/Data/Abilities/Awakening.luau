local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.Awakening,
	Kind = "Awakening",
	Name = "Awakening",
	Description = "Your statues' eyes blaze, they tear free of their plinths and swoop onto the thickest crowds. Stone Ward is free and lands at once.",
	ChargeKills = 90,
	Range = 70,
	Radius = 11,
	Duration = 10,
	Damage = 260,
	EmpoweredCooldown = 0.5,
	Levels = {
		{ { Stat = "Damage", Label = "SWOOP DAMAGE", Value = 320 } },
		{ { Stat = "Duration", Label = "AWAKE TIME", Value = 12 } },
		{ { Stat = "ChargeKills", Label = "CHARGE", Value = 78 } },
		{
			{ Stat = "Damage", Label = "SWOOP DAMAGE", Value = 420 },
			{ Stat = "Radius", Label = "SWOOP SIZE", Value = 13 },
		},
		{
			{ Stat = "Damage", Label = "SWOOP DAMAGE", Value = 460 },
			{ Stat = "ChargeKills", Label = "CHARGE", Value = 75 },
		},
	},
}

return table.freeze(data)
