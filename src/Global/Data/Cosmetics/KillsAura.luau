local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The aura of whoever is #1 on a MOST KILLS board, given with its crown (LeaderboardService).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.KillsAura,
	Name = "Kills Aura",
	Slot = "Aura",
	Rarity = "Mythic",
	Description = "Blood fire off the body and both hands. Only the player with the most kills in a run wears it.",
	Aura = "Kills",
	Picture = EIcons.SkullBurning,
	Leaderboard = "Kills",
	-- auraPaint's Kills families: the blood fire, then the embers.
	Colors = { "Fire", "Embers" },
}

return table.freeze(data)
