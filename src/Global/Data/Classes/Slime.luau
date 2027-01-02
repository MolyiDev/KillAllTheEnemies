-- The first class a new player buys (PlanAbilities.md): cheap, cute and good with a crowd. A ball that splits, a pad
-- that throws monsters at each other, and a giant slime that swallows them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SlimeBall = require(ReplicatedStorage.Data.Abilities.SlimeBall)
local BouncePad = require(ReplicatedStorage.Data.Abilities.BouncePad)
local GiantSlime = require(ReplicatedStorage.Data.Abilities.GiantSlime)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TClass = {
	Id = EClassesIds.Slime,
	Name = "Slime",
	Enabled = true,
	Rarity = "Common",
	Price = 1500,
	Icon = EIcons.ClassSlime,
	Abilities = { SlimeBall, BouncePad },
	Ultimate = GiantSlime,
	Looks = { "Slime Hat" },
}

return table.freeze(data)
