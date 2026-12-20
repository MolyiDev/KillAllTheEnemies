local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The aura of whoever is #1 on a TOP DONATORS board, all time, the week's or the day's (LeaderboardService), its only prize.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.MoneyAura,
	Name = "Money Aura",
	Enabled = true,
	Place = "Aura",
	Rarity = "Mythic",
	Description = "Banknotes rain around you, coins flip off your hands and jingle at your feet, and a fountain of gold bursts over your head. Only the player who gave the most to the game, of all time, this week or today, wears it.",
	Aura = "Donations",
	Picture = EIcons.AuraMoney,
	Leaderboard = "Donations",
	-- auraPaint's Donations families: the gold coins and glints, then the green banknotes.
	Colors = { "Gold", "Notes" },
}

return table.freeze(data)
