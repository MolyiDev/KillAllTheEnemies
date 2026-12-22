-- Donations: Robux given to the game for nothing in it but a place on the TOP DONATORS board (LeaderboardsCore's
-- Donations stat) and, for its #1 of all time, the Money Aura. Each tier is a developer product (EProducts), granted by
-- LeaderboardService into the profile's Donations in the receipt's one write, and the boards are posted from those
-- figures (each keeping the most posted), so a receipt Roblox sends again never counts twice.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

export type TTier = {
	-- What the donor is called for it, on its receipt: the donor title it gives (TitlesCore, goal Donated at Robux),
	-- in capitals. The donate screen draws that title itself.
	Name: string,
	Robux: number,
	ProductId: number,
	Picture: string,
	-- Its card's look on the donate screen and its receipt's (Theme.Rarities' keys): the rarity ladder, so each step up
	-- reads as one.
	Rarity: TData.TRarity,
}

local DonationsCore = {}

-- Cheapest first, each ten times the last (the genre's ladder, up to a million for the race to #1): the donate screen
-- climbs them in this order. A ProductId of 0 is a tier not on Roblox yet: its card
-- shows but cannot be pressed.
DonationsCore.TIERS = table.freeze({
	table.freeze({
		Name = "SUPPORTER",
		Robux = 10,
		ProductId = EProducts.Donate10,
		Picture = EIcons.DonateBill,
		Rarity = "Common",
	}),
	table.freeze({
		Name = "BIG FAN",
		Robux = 100,
		ProductId = EProducts.Donate100,
		Picture = EIcons.DonateBills,
		Rarity = "Uncommon",
	}),
	table.freeze({
		Name = "PATRON",
		Robux = 1000,
		ProductId = EProducts.Donate1000,
		Picture = EIcons.DonateStack,
		Rarity = "Rare",
	}),
	table.freeze({
		Name = "HIGH ROLLER",
		Robux = 10000,
		ProductId = EProducts.Donate10000,
		Picture = EIcons.DonateStacks,
		Rarity = "Epic",
	}),
	table.freeze({
		Name = "TYCOON",
		Robux = 100000,
		ProductId = EProducts.Donate100000,
		Picture = EIcons.DonateCase,
		Rarity = "Legendary",
	}),
	table.freeze({
		Name = "BILLIONAIRE",
		Robux = 1000000,
		ProductId = EProducts.Donate1000000,
		Picture = EIcons.DonateHoard,
		Rarity = "Mythic",
	}),
} :: { TTier })

-- The look every donor owns, by its cosmetic's Name (Data/Cosmetics/DonorShades, TCosmetic.IsDonor).
DonationsCore.SHADES = "Donor Shades"
-- Robux given in all that put every gun's gold skin in a donor's hands (TProfile.Loadout.HasGold).
DonationsCore.GOLD_ROBUX = 10000

DonationsCore.ByProduct = {} :: { [number]: TTier }
for _, tier in DonationsCore.TIERS do
	if tier.ProductId ~= 0 then DonationsCore.ByProduct[tier.ProductId] = tier end
end
table.freeze(DonationsCore.ByProduct)

-- The tier a donation of `robux` is (the dearest it reaches), and its place on the ladder from 1.
function DonationsCore.TierOf(robux: number): (TTier, number)
	local index = 1
	for each, tier in DonationsCore.TIERS do
		if tier.Robux <= robux then index = each end
	end

	return DonationsCore.TIERS[index], index
end

-- The tier `robux` given in all has reached (its index), 0 under the smallest: the bill worn, the titles owned.
function DonationsCore.ReachedOf(robux: number): number
	if robux < DonationsCore.TIERS[1].Robux then return 0 end
	local _, index = DonationsCore.TierOf(robux)
	return index
end

-- Whether `donations` make their owner a donor (the smallest tier given at least): what the Donor Shades are owned for.
function DonationsCore.IsDonor(donations: TProfile.TDonations?): boolean
	return donations ~= nil and DonationsCore.ReachedOf(donations.Robux) > 0
end

-- What `donations` hold for `period` at `time`: all of it, or this week's or today's (0 once that period is over).
function DonationsCore.Of(donations: TProfile.TDonations?, period: LeaderboardsCore.TPeriod, time: number): number
	if not donations then return 0 end
	if period == "AllTime" then return donations.Robux end
	if period == "Weekly" then
		return if donations.Week == OrdersCore.Period("Weekly", time) then donations.WeekRobux else 0
	end

	return if donations.Day == OrdersCore.Period("Daily", time) then donations.DayRobux else 0
end

-- `donations` with `robux` more given at `time`, a week's or a day's count starting again in a new period.
function DonationsCore.Added(donations: TProfile.TDonations?, robux: number, time: number): TProfile.TDonations
	local week, day = OrdersCore.Period("Weekly", time), OrdersCore.Period("Daily", time)
	return {
		Robux = DonationsCore.Of(donations, "AllTime", time) + robux,
		Week = week,
		WeekRobux = DonationsCore.Of(donations, "Weekly", time) + robux,
		Day = day,
		DayRobux = DonationsCore.Of(donations, "Daily", time) + robux,
	}
end

return table.freeze(DonationsCore)
