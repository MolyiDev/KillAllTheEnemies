local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.TurtleShell,
	Name = "Turtle Shell",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicTurtleShell,
	ModelName = "TurtleShell",
	Description = "Blocks one blow every {n} seconds",
	PercentScale = 1,
	Kind = "Shell",
	Recharges = true,
	Numbers = {
		Value = 20,
		PerCopy = -2,
		Most = 8,
	},
}

return table.freeze(data)
