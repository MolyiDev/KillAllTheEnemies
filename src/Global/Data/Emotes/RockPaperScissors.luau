local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Kane and Doc's game in the tutorial's quiet evening.
local data: TData.TEmote = {
	Id = EEmotesIds.RockPaperScissors,
	Name = "Rock Paper Scissors",
	Enabled = true,
	Title = "ROCK, PAPER, SCISSORS",
	Rarity = "Uncommon",
	Description = "Hold a fist out and play whoever comes. Somebody always wins.",
	Icon = EIcons.EmoteRps,
	Kind = "Pair",
	CanWalk = true,
	Seconds = 2.4,
	From = { Kind = "Level", Level = 5 },
	Goal = "REACH LEVEL 5",
	LetGo = "LET GO OF {key} TO PLAY",
}

return table.freeze(data)
