local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TEmote = {
	Id = EEmotesIds.Wave,
	Name = "Wave",
	Enabled = true,
	Title = "WAVE",
	Rarity = "Common",
	Description = "Say hi.",
	Icon = EIcons.EmoteWave,
	Kind = "Solo",
	CanWalk = true,
	Seconds = 2.2,
	From = { Kind = "Everybody" },
	Goal = "",
	LetGo = "LET GO OF {key} TO WAVE",
}

return table.freeze(data)
