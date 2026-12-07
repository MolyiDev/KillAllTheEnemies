local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The aura of whoever is #1 on a MOST KILLS board and a HIGHEST WAVE board at once, given with its crown
-- (LeaderboardService).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.GrandAura,
	Name = "Grand Aura",
	Slot = "Aura",
	Rarity = "Mythic",
	Description = "An overlord's purple fire over a seal of runes. Only the player at the top of both boards wears it.",
	Aura = "Both",
	Picture = EIcons.Trophy,
	Leaderboard = "Both",
	-- auraPaint's Both families: the violet fire, then the pink runes and motes.
	Colors = { "Fire", "Runes" },
}

return table.freeze(data)
