local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TEmote = {
	Id = EEmotesIds.Floss,
	Name = "Floss",
	Enabled = true,
	Title = "FLOSS",
	Rarity = "Rare",
	Description = "The one everybody still knows. Dance beside somebody and you are on the same beat.",
	Icon = EIcons.EmoteFloss,
	Kind = "Solo",
	Dance = "Floss",
	CanWalk = false,
	Seconds = 600,
	From = { Kind = "Level", Level = 10 },
	Goal = "REACH LEVEL 10",
	LetGo = "LET GO OF {key} TO FLOSS",
}

return table.freeze(data)
