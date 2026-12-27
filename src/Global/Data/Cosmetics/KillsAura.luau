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
	Description = "A heart of rage that beats: spikes of light stab out of the body, a red ring bursts across the floor, and embers fly out and snap back in. Only the player with the most kills in a run wears it.",
	Aura = "Kills",
	Picture = EIcons.AuraKills,
	Leaderboard = "Kills",
	-- auraPaint's Kills families: the glow and the ring, then the embers, the spikes and the static.
	Colors = { "Glow", "Embers" },
}

return table.freeze(data)
