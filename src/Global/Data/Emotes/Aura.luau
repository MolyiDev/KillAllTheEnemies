local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Off the floor, arms crossed, for as long as its player stays up there.
local data: TData.TEmote = {
	Id = EEmotesIds.Aura,
	Name = "Aura",
	Enabled = true,
	Title = "AURA",
	Rarity = "Epic",
	Description = "Off the floor, arms crossed. +1000 for just being there.",
	Icon = EIcons.EmoteAura,
	Kind = "Solo",
	Dance = "Aura",
	CanWalk = false,
	Seconds = 600,
	From = { Kind = "Achievement", Achievement = "InfiniteAura" },
	Goal = "BEAT A HARD BOSS UNHIT",
	LetGo = "LET GO OF {key} TO FLOAT",
}

return table.freeze(data)
