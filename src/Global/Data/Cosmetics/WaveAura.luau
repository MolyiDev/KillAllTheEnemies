local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The aura of whoever is #1 on a HIGHEST WAVE board, given with its crown (LeaderboardService).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.WaveAura,
	Name = "Wave Aura",
	Enabled = true,
	Place = "Aura",
	Rarity = "Mythic",
	Description = "Swells rising round the body in sets, each set throwing a splash up round it, bubbles and spray off it. Only the player who reached the highest wave wears it.",
	Aura = "Wave",
	Picture = EIcons.AuraWave,
	Leaderboard = "Wave",
	-- auraPaint's Wave families: the spray and foam, then the deep sea and its smoke.
	Colors = { "Spray", "Sea" },
}

return table.freeze(data)
