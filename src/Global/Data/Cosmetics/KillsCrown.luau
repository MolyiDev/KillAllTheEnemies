local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The red crown of whoever is #1 on a MOST KILLS board (LeaderboardService).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.KillsCrown,
	Name = "Kills Crown",
	Enabled = true,
	Place = "Head",
	Rarity = "Mythic",
	Description = "Burning stones in a crown of red thorns. Only the player with the most kills in a run wears it.",
	ModelName = "ChampionCrownKills",
	Material = "Metal",
	Icon = EIcons.LookChampionCrownKills,
	Colors = { "Metal", "Stones", "Inlay", "Beads" },
	Leaderboard = "Kills",
}

return table.freeze(data)
