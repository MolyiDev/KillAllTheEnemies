local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Decoy's own (GlobalShared/Utils/decoyPose), got the first time a player's doll does it.
local data: TData.TEmote = {
	Id = EEmotesIds.Dab,
	Name = "Dab",
	Enabled = true,
	Title = "DAB",
	Rarity = "Uncommon",
	Description = "Hit them with it. Best right after a boss falls.",
	Icon = EIcons.EmoteDab,
	Kind = "Solo",
	Dance = "Dab",
	CanWalk = false,
	Seconds = 1.7,
	From = { Kind = "Achievement", Achievement = "Dab" },
	Goal = "SEE YOUR DECOY DO IT",
	LetGo = "LET GO OF {key} TO DAB",
}

return table.freeze(data)
