local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Decoy's own (GlobalShared/Utils/decoyPose), got the first time a player's doll does it.
local data: TData.TEmote = {
	Id = EEmotesIds.SixSeven,
	Name = "67",
	Enabled = true,
	Title = "67",
	Rarity = "Uncommon",
	Description = "Weigh it up. Six. Seven. Faster and faster.",
	Icon = EIcons.EmoteSixSeven,
	Kind = "Solo",
	Dance = "SixSeven",
	CanWalk = false,
	Seconds = 600,
	From = { Kind = "Achievement", Achievement = "SixSeven" },
	Goal = "SEE YOUR DECOY DO IT",
	LetGo = "LET GO OF {key} FOR 67",
}

return table.freeze(data)
