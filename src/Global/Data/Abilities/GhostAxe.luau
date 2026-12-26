local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TAbility = {
	Id = EAbilitiesIds.GhostAxe,
	Kind = "GhostAxe",
	Name = "Ghost Axe",
	Description = "A ghost axe rises over you and grows. Press again to slam it early, or let it crush everything at full size.",
	Icon = EIcons.AbilityGhostAxe,
	Cost = 40,
	CostStep = 4,
	Cooldown = 11,
	Range = 30,
	Radius = 7.5,
	Duration = 1.5,
	Damage = 370,
	Levels = {
		{ { Stat = "Damage", Label = "SLAM DAMAGE", Value = 460 } },
		{
			{ Stat = "Range", Label = "AXE SIZE", Value = 34 },
			{ Stat = "Cooldown", Label = "COOLDOWN", Value = 9 },
		},
		{ { Stat = "Damage", Label = "SLAM DAMAGE", Value = 640 } },
		{ { Stat = "Range", Label = "AXE SIZE", Value = 38 } },
		{
			{ Stat = "Damage", Label = "SLAM DAMAGE", Value = 900 },
			{ Stat = "Cooldown", Label = "COOLDOWN", Value = 7 },
		},
	},
}

return table.freeze(data)
