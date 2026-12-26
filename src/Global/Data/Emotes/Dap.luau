local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Kane and Doc's (Rescue Bravo), got with the four of them out. Only who raises the hand has to own it.
local data: TData.TEmote = {
	Id = EEmotesIds.Dap,
	Name = "Dap",
	Enabled = true,
	Title = "DAP",
	Rarity = "Mythic",
	Description = "Raise your hand and dap up whoever comes. Once in a long while it is a SUPER DAP.",
	Icon = EIcons.EmoteDap,
	Kind = "Pair",
	CanWalk = true,
	Seconds = 2.6,
	From = { Kind = "Mission", Mission = "Bravo" },
	Goal = "RESCUE BRAVO",
	LetGo = "LET GO OF {key} TO DAP",
}

return table.freeze(data)
