local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The blue crown of whoever is #1 on a HIGHEST WAVE board (LeaderboardService).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.WaveCrown,
	Name = "Wave Crown",
	Enabled = true,
	Place = "Head",
	Rarity = "Mythic",
	Description = "Tall blue stones in a crown of spikes, for outlasting wave after wave. Only the player who reached the highest wave wears it.",
	ModelName = "ChampionCrownWave",
	Material = "Metal",
	Icon = EIcons.LookChampionCrownWave,
	Colors = { "Metal", "Stones", "Inlay", "Beads" },
	Leaderboard = "Wave",
}

return table.freeze(data)
