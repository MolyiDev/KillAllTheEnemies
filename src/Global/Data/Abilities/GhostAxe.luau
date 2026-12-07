local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.GhostAxe,
	Kind = "GhostAxe",
	Name = "Ghost Axe",
	Description = "A giant ghost axe rises over you and grows. Press again to slam it early, or let it crush everything at full size.",
	Icon = EIcons.AbilityGhostAxe,
	Cost = 55,
	CostStep = 8,
	Cooldown = 13,
	Range = 24,
	Radius = 6,
	Duration = 1.5,
	Damage = 180,
	Levels = {
		{ { Stat = "Damage", Label = "SLAM DAMAGE", Value = 240 } },
		{
			{ Stat = "Range", Label = "AXE SIZE", Value = 28 },
			{ Stat = "Cooldown", Label = "COOLDOWN", Value = 11 },
		},
		{ { Stat = "Damage", Label = "SLAM DAMAGE", Value = 320 } },
		{ { Stat = "Range", Label = "AXE SIZE", Value = 32 } },
		{
			{ Stat = "Damage", Label = "SLAM DAMAGE", Value = 480 },
			{ Stat = "Cooldown", Label = "COOLDOWN", Value = 8 },
		},
	},
}

return table.freeze(data)
