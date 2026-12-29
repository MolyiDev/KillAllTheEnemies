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
	Description = "Squares of light rise around you three at a time, wave after wave, and small ones float off them. Only the player who reached the highest wave wears it.",
	Aura = "Wave",
	Picture = EIcons.AuraWave,
	Leaderboard = "Wave",
	-- auraPaint's Wave families: the bright squares, then the deep blue glow behind the body.
	Colors = { "Squares", "Glow" },
}

return table.freeze(data)
