-- The daily spins' rules, the same on both sides (SpinsService decides, SpinsController shows): two free spins a UTC
-- day, more bought with Robux (PRODUCTS), up to MAX_COUNT spun at once, each landing on one of eight prizes drawn by weight.
-- The reel shows them in this order, over and over; the server draws which one it stops on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local luckyOdds = require(ReplicatedStorage.GlobalShared.Utils.luckyOdds)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- A prize: Gems, XP as the level plate counts it (PrizesCore.XpOf) or a BOX SNACK, and how often it is drawn against the
-- others. `IsJackpot` is the rare one, drawn in his violet and celebrated harder. `IsLucky`: the Luck pass makes it
-- that many times as likely (ShopCore.Luck).
export type TPrize = {
	Kind: "Gems" | "Xp" | "Snacks",
	Amount: number,
	Weight: number,
	IsJackpot: boolean?,
	IsLucky: boolean?,
}

local SpinsCore = {}

SpinsCore.FREE_PER_DAY = 2
-- How many one SPIN turns (its count menu, a reel each), what that many cost as set on their products (a pack is
-- cheaper a spin, as the Gem packs give more a Robux: about +8% and +15% more spins for the Robux), and the products
-- (0: not on sale yet).
SpinsCore.COUNTS = table.freeze({ 1, 3, 5 })
SpinsCore.PRICES = table.freeze({
	[1] = 9,
	[3] = 25,
	[5] = 39,
} :: { [number]: number })
SpinsCore.PRODUCTS = table.freeze({
	[1] = EProducts.ExtraSpin,
	[3] = EProducts.ExtraSpin3,
	[5] = EProducts.ExtraSpin5,
} :: { [number]: number })
SpinsCore.MAX_COUNT = 5

-- The reel's order, left to right as it rests (his seven cards: the violet one first, the blue ones fourth and last; then
-- the snack, which the Luck pass leaves alone as it does everything of the cosmetic boxes).
-- Weights are percent.
SpinsCore.PRIZES = table.freeze({
	table.freeze({ Kind = "Gems", Amount = 2500, Weight = 2, IsJackpot = true, IsLucky = true }),
	table.freeze({ Kind = "Gems", Amount = 100, Weight = 22 }),
	table.freeze({ Kind = "Gems", Amount = 200, Weight = 14 }),
	table.freeze({ Kind = "Xp", Amount = 50, Weight = 8, IsLucky = true }),
	table.freeze({ Kind = "Gems", Amount = 400, Weight = 8, IsLucky = true }),
	table.freeze({ Kind = "Gems", Amount = 50, Weight = 26 }),
	table.freeze({ Kind = "Xp", Amount = 25, Weight = 18 }),
	table.freeze({ Kind = "Snacks", Amount = 1, Weight = 2 }),
} :: { TPrize })

-- Free spins left on UTC day `today` for a player with `spins` (nil: never spun), out of `perDay` (FREE_PER_DAY plus
-- what the passes add).
function SpinsCore.FreeLeft(spins: TProfile.TSpins?, today: number, perDay: number): number
	if not spins or spins.Day ~= today then return perDay end
	return math.max(perDay - spins.Used, 0)
end

-- Each prize's chance, 0 to 1, in PRIZES' order: what Draw draws by and what the screen shows (Roblox asks for every
-- outcome's odds before a paid spin).
function SpinsCore.Chances(luck: number): { number }
	return luckyOdds.Chances(SpinsCore.PRIZES, luck)
end

-- A prize's index in PRIZES, drawn by weight, the lucky ones `luck` times as likely.
function SpinsCore.Draw(random: Random, luck: number): number
	return luckyOdds.Pick(SpinsCore.PRIZES, luck, random:NextNumber())
end

-- The prize the reel's slot `slot` holds: they repeat along the reel, slot 1 holding the first.
function SpinsCore.PrizeAt(slot: number): number
	return (slot - 1) % #SpinsCore.PRIZES + 1
end

return table.freeze(SpinsCore)
