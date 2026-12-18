local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The purple crown of whoever is #1 on a MOST KILLS board and a HIGHEST WAVE board at once (LeaderboardService).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.GrandCrown,
	Name = "Grand Crown",
	Enabled = true,
	Place = "Head",
	Rarity = "Mythic",
	Description = "A floating jewel over a crown of purple fire. Only the player at the top of both boards wears it.",
	ModelName = "ChampionCrownBoth",
	Material = "Metal",
	Icon = EIcons.LookChampionCrownBoth,
	Colors = { "Metal", "Stones", "Inlay", "Beads" },
	Leaderboard = "Both",
}

return table.freeze(data)
