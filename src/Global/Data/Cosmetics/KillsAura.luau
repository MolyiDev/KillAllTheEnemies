local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The aura of whoever is #1 on a MOST KILLS board, given with its crown (LeaderboardService).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.KillsAura,
	Name = "Kills Aura",
	Enabled = true,
	Place = "Aura",
	Rarity = "Mythic",
	Description = "A heart of rage that beats, stabbing spikes of light out of the body and thorns out of the floor, blood dripping into a pool. Only the player with the most kills in a run wears it.",
	Aura = "Kills",
	Picture = EIcons.SkullBurning,
	Leaderboard = "Kills",
	-- auraPaint's Kills families: the blood, then the rage crackling round it.
	Colors = { "Blood", "Rage" },
}

return table.freeze(data)
