local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Decoy's own (GlobalShared/Utils/decoyPose), got the first time a player's doll dances it.
local data: TData.TEmote = {
	Id = EEmotesIds.Gangnam,
	Name = "Gangnam Style",
	Enabled = true,
	Title = "GANGNAM STYLE",
	Rarity = "Uncommon",
	Description = "Ride it, rope it, kick it. Dance beside somebody and you are on the same beat.",
	Icon = EIcons.EmoteGangnam,
	Kind = "Solo",
	Dance = "Gangnam",
	CanWalk = false,
	Seconds = 600,
	From = { Kind = "Achievement", Achievement = "GangnamStyle" },
	Goal = "SEE YOUR DECOY DO IT",
	LetGo = "LET GO OF {key} TO DANCE",
}

return table.freeze(data)
