local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- What whoever joins a COPY ME plays, from where its player is in it: nobody's own, on no wheel.
local data: TData.TEmote = {
	Id = EEmotesIds.CopyThem,
	Name = "Copy Them",
	Enabled = false,
	Title = "COPY ME",
	Rarity = "Epic",
	Description = "Do what the little Decoy does.",
	Icon = EIcons.EmoteCopyMe,
	Kind = "Solo",
	Dance = "CopyThem",
	CanWalk = false,
	Seconds = 9,
	From = { Kind = "Everybody" },
	Goal = "",
	LetGo = "",
}

return table.freeze(data)
