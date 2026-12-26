local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Shadow boxing, a HUSS on every punch (Bodies/Dances).
local data: TData.TEmote = {
	Id = EEmotesIds.Huss,
	Name = "Huss",
	Enabled = true,
	Title = "HUSS",
	Rarity = "Epic",
	Description = "Everybody is out partying. You are not.",
	Icon = EIcons.EmoteHuss,
	Kind = "Solo",
	Dance = "Huss",
	CanWalk = false,
	Seconds = 600,
	From = { Kind = "Achievement", Achievement = "WhileTheyPartied" },
	Goal = "CLEAR 5 HARD WAVES UNHIT",
	LetGo = "LET GO OF {key} TO LOCK IN",
}

return table.freeze(data)
