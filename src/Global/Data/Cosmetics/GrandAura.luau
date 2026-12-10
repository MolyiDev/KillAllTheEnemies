local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The aura of whoever is #1 on a MOST KILLS board and a HIGHEST WAVE board at once, given with its crown
-- (LeaderboardService).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.GrandAura,
	Name = "Grand Aura",
	Enabled = true,
	Place = "Aura",
	Rarity = "Mythic",
	Description = "Light pulled into the body faster and faster under a halo, then let go in a column of light and a burst of stars. Only the player at the top of both boards wears it.",
	Aura = "Both",
	Picture = EIcons.AuraGrand,
	Leaderboard = "Both",
	-- auraPaint's Both families: the violet light, then the pink stars and runes.
	Colors = { "Light", "Stars" },
}

return table.freeze(data)
