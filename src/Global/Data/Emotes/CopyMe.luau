local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- A little Decoy thrown, that goes from pose to pose. Whoever is near may join (CopyThem).
local data: TData.TEmote = {
	Id = EEmotesIds.CopyMe,
	Name = "Copy Me",
	Enabled = true,
	Title = "COPY ME",
	Rarity = "Epic",
	Description = "Throw a little Decoy. Whatever it does, everybody near can do too.",
	Icon = EIcons.EmoteCopyMe,
	Kind = "Solo",
	Dance = "CopyMe",
	Joins = EEmotesIds.CopyThem,
	CanWalk = false,
	Seconds = 9,
	From = { Kind = "Achievement", Achievement = "MonkeySee" },
	Goal = "WAVE 20 AS 4, NO DOWNS",
	LetGo = "LET GO OF {key} TO THROW",
}

return table.freeze(data)
