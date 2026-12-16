-- The black market's rules, the same on the server, the lobby's and the AFK world's clients and the Game place
-- (PlanBlackMarket.md): the weapons it sells, the six in stock each half hour, worked out from the clock on every side
-- so the stock is never sent, a restock's roll for one buyer, each rarity's odds, and each weapon's price in shards.
-- Makes no engine object at load: tools/lune loads it bare.
--
-- A weapon switched off live (SwitchesCore) is never in stock: another hangs in its cocoon, worked out from the clock as
-- the rest is, and the other five stay as they were. Every side knows the switches, so every side still finds the same
-- six; while a change travels the server, which has it first, refuses what it no longer sells.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(script.Parent.DataCore)
local LoadoutCore = require(script.Parent.LoadoutCore)
local SwitchesCore = require(script.Parent.SwitchesCore)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

type TGun = TData.TGun
-- A window's roll before any guarantee, and the rarities it holds (ERarities value -> true).
type TRolled = { Stock: { TGun }, Held: { [number]: boolean } }

-- One type of shards a price asks for (its Name keys TMutation.Energy) and how many.
export type TCost = { Shard: TData.TShard, Amount: number }
-- Each rarity (ERarities value) as a cocoon holds it, 0 to 1: Each, the chance in one cocoon; Any, the chance that a
-- stock holds at least one.
export type TOdds = { Each: { [number]: number }, Any: { [number]: number } }

local BlackMarketCore = {}

BlackMarketCore.WINDOW_SECONDS = 1800
-- One cocoon for each loadout tier, in tier order, then this many from any tier.
BlackMarketCore.ANY_COCOONS = 2
BlackMarketCore.COCOONS = LoadoutCore.TIERS + BlackMarketCore.ANY_COCOONS
-- A buy pressed as the half hour turns still finds the stock it was pressed on, for this long (seconds).
BlackMarketCore.BUY_GRACE_SECONDS = 5
-- The restock's product (0: not on sale yet) and its price in Robux, shown on its button.
BlackMarketCore.RESTOCK_PRODUCT = EProducts.MarketRestock
BlackMarketCore.RESTOCK_PRICE = 39
-- What a weapon sold only here costs in Robux at any time, and its product (0: not on sale yet), by its Name. A weapon
-- is kept for good, so the dearest stays under a class bundle (Balance.md section 16). A disabled one keeps its row for
-- the day it is switched on. The price is the product's own: change both.
BlackMarketCore.ROBUX = table.freeze({
	["Fireball"] = { Price = 49, Product = EProducts.MarketFireball },
	["Hand Crossbow"] = { Price = 79, Product = EProducts.MarketHandCrossbow },
	["Spatula"] = { Price = 99, Product = EProducts.MarketSpatula },
	["Whip"] = { Price = 129, Product = EProducts.MarketWhip },
	["Boombox"] = { Price = 149, Product = EProducts.MarketBoombox },
	["Dice Cup"] = { Price = 199, Product = EProducts.MarketDiceCup },
	["Freeze Ray"] = { Price = 299, Product = EProducts.MarketFreezeRay },
	["Lightning Staff"] = { Price = 349, Product = EProducts.MarketLightningStaff },
	["Electric Guitar"] = { Price = 449, Product = EProducts.MarketElectricGuitar },
	["Harpoon Gun"] = { Price = 499, Product = EProducts.MarketHarpoonGun },
	["Laser Cannon"] = { Price = 649, Product = EProducts.MarketLaserCannon },
	["Eye Book"] = { Price = 799, Product = EProducts.MarketEyeBook },
} :: { [string]: { Price: number, Product: number } })

-- Each weapon's weight in a cocoon's pick, by its rarity: so an Uncommon is always likelier than a Rare, however many
-- of each a tier holds. A rarity with no weight is never sold here (the starters' Common).
local WEIGHTS = table.freeze({
	[ERarities.Uncommon] = 40,
	[ERarities.Rare] = 25,
	[ERarities.Epic] = 18,
	[ERarities.Legendary] = 11,
	[ERarities.Mythic] = 6,
} :: { [number]: number })
local RARITY_COUNT = 6

-- What each weapon asks for, besides a Legendary's or Mythic's boss shards: two horde types, always the same two, so a
-- player can save for the one they want before it shows up. A weapon not listed here is not sold here.
local KINDS = table.freeze({
	["UZI"] = { EShardsIds.Basic, EShardsIds.Fast },
	["Revolver"] = { EShardsIds.Basic, EShardsIds.Heavy },
	["Multi Pistol"] = { EShardsIds.Fast, EShardsIds.Explosive },
	["Fireball"] = { EShardsIds.Explosive, EShardsIds.Magic },
	["Hand Crossbow"] = { EShardsIds.Fast, EShardsIds.Armored },
	["Spatula"] = { EShardsIds.Heavy, EShardsIds.Basic },
	["SMG"] = { EShardsIds.Fast, EShardsIds.Basic },
	["Pump Shotgun"] = { EShardsIds.Heavy, EShardsIds.Armored },
	["Auto Shotgun"] = { EShardsIds.Heavy, EShardsIds.Explosive },
	["Whip"] = { EShardsIds.Fast, EShardsIds.Heavy },
	["Boombox"] = { EShardsIds.Magic, EShardsIds.Armored },
	["Dice Cup"] = { EShardsIds.Magic, EShardsIds.Basic },
	["AK-47"] = { EShardsIds.Basic, EShardsIds.Armored },
	["Sniper"] = { EShardsIds.Fast, EShardsIds.Explosive },
	["Grenade Launcher"] = { EShardsIds.Explosive, EShardsIds.Heavy },
	["Freeze Ray"] = { EShardsIds.Magic, EShardsIds.Fast },
	["Lightning Staff"] = { EShardsIds.Magic, EShardsIds.Explosive },
	["Electric Guitar"] = { EShardsIds.Heavy, EShardsIds.Magic },
	["Heavy Sniper"] = { EShardsIds.Armored, EShardsIds.Explosive },
	["Machine Gun"] = { EShardsIds.Basic, EShardsIds.Heavy },
	["Harpoon Gun"] = { EShardsIds.Heavy, EShardsIds.Armored },
	["Laser Cannon"] = { EShardsIds.Explosive, EShardsIds.Armored },
	["Eye Book"] = { EShardsIds.Magic, EShardsIds.Basic },
} :: { [string]: { number } })
-- The rarities that also ask for boss shards.
local IS_BOSS_PRICED =
	table.freeze({ [ERarities.Legendary] = true, [ERarities.Mythic] = true } :: { [number]: boolean })
-- Shards of each type a player gets for each Gem a run pays them: a party of two to wave 40 on the Baseplate
-- (tools/lune/run.luau 2 40, its last table; Balance.md, the black market). Measure again after a drop chance, a spawn
-- weight, an IntroRound, the boss order or a wave's Gems changes.
local SHARDS_PER_GEM = table.freeze({
	[EShardsIds.Basic] = 0.083,
	[EShardsIds.Fast] = 0.0592,
	[EShardsIds.Explosive] = 0.0271,
	[EShardsIds.Heavy] = 0.0354,
	[EShardsIds.Armored] = 0.0269,
	[EShardsIds.Magic] = 0.0325,
	[EShardsIds.Boss] = 0.0026,
} :: { [number]: number })
-- A weapon's shards take this share of the time its Gems take: the other way to a weapon, never the cheap one.
local TIME_SHARE = 0.85
-- Mixed into every window's seed, so the stock is not the same roll as anything else seeded by the clock.
local SALT = 0x5bd1e995
-- Everybody's stock holds a weapon of each of these rarities at least once in this many half hours: a stretch that
-- would run longer without one has one put into its last window's any-tier cocoon. A rarity's odds alone leave it out
-- of 8 stocks running 1 time in 12 (a Mythic) and of 4 running 1 time in 10 (a Legendary).
local GUARANTEED = table.freeze({
	[ERarities.Mythic] = 8,
	[ERarities.Legendary] = 4,
} :: { [number]: number })
BlackMarketCore.GUARANTEED = GUARANTEED
-- The rarer first, so it takes the any-tier cocoon of the lower rarity and the other is put beside it.
local GUARANTEE_ORDER = table.freeze({ ERarities.Mythic, ERarities.Legendary })
-- How far back a window looks for the last stock whose own roll held a guaranteed rarity: none in 96 running (a
-- Mythic, about 1 in 10^13) puts none in.
local LOOKBACK = 96
-- Mixed into the seed of the weapon a guarantee puts in, apart from the window's own roll.
local GUARANTEE_SALT = 0x27d4eb2f
-- Mixed into the seed of the weapon that stands in for one switched off.
local STAND_IN_SALT = 0x165667b1
-- Windows kept rolled (a guarantee looks back over the ones before it), dropped all at once past this many.
local CACHED_WINDOWS = 512

-- Every weapon sold here, by tier then price then Id: a Gems weapon anybody can buy, or one sold only here
-- (TGun.IsBlackMarket), with a price in shards of enabled types.
BlackMarketCore.Pool = {} :: { TGun }
-- The weapons sold only here, in the same order: each for Robux at any time, in stock or not.
BlackMarketCore.Exclusive = {} :: { TGun }

local prices: { [string]: { TCost } } = {}
-- Each window's roll before any guarantee, and its stock after.
local natural: { [number]: TRolled } = {}
local naturalCount = 0
local final: { [number]: { TGun } } = {}
local finalCount = 0
-- Each window's stock with what is switched off stood in for, for the switches as they were at `liveVersion`.
local live: { [number]: { TGun } } = {}
local liveVersion = 0

local function roundShards(amount: number): number
	if amount < 10 then return math.max(math.round(amount), 1) end
	-- Hundreds past 999: a card writes 1.8K, so a price it cannot write would read as less than it costs.
	local step = if amount < 100 then 5 elseif amount < 1000 then 10 else 100
	return math.round(amount / step) * step
end

-- nil when a type it asks for is off: a price nobody can pay.
local function priceOf(gun: TGun): { TCost }?
	local kinds = KINDS[gun.Name]
	if not kinds then return nil end
	local ids = table.clone(kinds)
	if IS_BOSS_PRICED[ERarities[gun.Rarity]] then ids[#ids + 1] = EShardsIds.Boss end

	local costs = table.create(#ids)
	for index, id in ids do
		local shard = DataCore.Shards.ById[id]
		if not shard.Enabled then return nil end
		costs[index] = { Shard = shard, Amount = roundShards(gun.Price * SHARDS_PER_GEM[id] * TIME_SHARE) }
	end

	return table.freeze(costs)
end

local function isSold(gun: TGun): boolean
	if gun.IsBlackMarket then return true end
	return gun.Price > 0 and not gun.Bundle and not gun.IsPlus and not gun.IsDailyPrize and not gun.IsFreeReward
end

for tier = 1, LoadoutCore.TIERS do
	for _, gun in LoadoutCore.ByTier[tier] do
		if not isSold(gun) or not WEIGHTS[ERarities[gun.Rarity]] then continue end
		local costs = priceOf(gun)
		if not costs then continue end
		prices[gun.Name] = costs
		table.insert(BlackMarketCore.Pool, gun)
		if gun.IsBlackMarket and BlackMarketCore.ROBUX[gun.Name] then table.insert(BlackMarketCore.Exclusive, gun) end
	end
end
table.freeze(BlackMarketCore.Pool)
table.freeze(BlackMarketCore.Exclusive)

-- The half hour `serverSeconds` (Workspace:GetServerTimeNow(), the same on every side) is in.
function BlackMarketCore.WindowAt(serverSeconds: number): number
	return serverSeconds // BlackMarketCore.WINDOW_SECONDS
end

-- Seconds from `serverSeconds` to the next restock.
function BlackMarketCore.SecondsLeft(serverSeconds: number): number
	return BlackMarketCore.WINDOW_SECONDS - serverSeconds % BlackMarketCore.WINDOW_SECONDS
end

-- Whether `gun` may hang in a cocoon or be sold now.
local function isOn(gun: TGun): boolean
	return SwitchesCore.IsOn("Weapons", gun.Name)
end

-- `gun`'s price in shards, nil when it is not sold here.
function BlackMarketCore.PriceOf(gun: TGun): { TCost }?
	return prices[gun.Name]
end

-- Whether `gun`, one sold only here, may be bought for Robux now (SwitchesCore): never asked of a receipt.
function BlackMarketCore.IsForRobux(gun: TGun): boolean
	local robux = BlackMarketCore.ROBUX[gun.Name]
	return robux ~= nil
		and isOn(gun)
		and SwitchesCore.IsSystemOn(ESystems.BlackMarket)
		and SwitchesCore.IsProductOn(robux.Product)
end

-- Whether `energy` (TMutation.Energy, by shard type Name) holds `gun`'s price.
function BlackMarketCore.CanPay(energy: { [string]: number }, gun: TGun): boolean
	local costs = prices[gun.Name]
	if not costs then return false end
	for _, cost in costs do
		if (energy[cost.Shard.Name] or 0) < cost.Amount then return false end
	end

	return true
end

-- A 32-bit xorshift, not the engine's Random: the same numbers here and under lune (whose Random is a stand-in), so a
-- window's stock is worked out offline exactly as the game rolls it.
local function nextState(state: number): number
	state = bit32.bxor(state, bit32.lshift(state, 13))
	state = bit32.bxor(state, bit32.rshift(state, 17))
	return bit32.bxor(state, bit32.lshift(state, 5))
end

local function newState(seed: number): number
	local state = bit32.bxor((seed * 2654435761) % 4294967296, SALT)
	if state == 0 then state = SALT end
	for _ = 1, 4 do
		state = nextState(state)
	end
	return state
end

-- The rarity of the weapon picked by `roll` in [0, 1) among those `counts` (ERarities value -> weapons left) holds,
-- each weapon at its rarity's weight; nil when it holds none. The weapon is then one of that rarity's evenly.
local function rarityOf(counts: { number }, roll: number): number?
	local total = 0
	for rarity, count in counts do
		total += count * (WEIGHTS[rarity] or 0)
	end
	if total == 0 then return nil end

	local pick = roll * total
	local last
	for rarity, count in counts do
		local weight = count * (WEIGHTS[rarity] or 0)
		if weight == 0 then continue end
		last = rarity
		pick -= weight
		if pick < 0 then return rarity end
	end

	return last
end

-- Six weapons out of `pool` (in Pool's order), never one twice: one of each tier, or of any tier where a tier has
-- none left, then ANY_COCOONS of any tier. Fewer when the pool runs out.
local function roll(pool: { TGun }, seed: number): { TGun }
	local state = newState(seed)
	local isPicked: { [TGun]: boolean } = {}
	local stock = table.create(BlackMarketCore.COCOONS)
	local counts = table.create(RARITY_COUNT, 0)
	local candidates = {}

	for cocoon = 1, BlackMarketCore.COCOONS do
		local tier = if cocoon <= LoadoutCore.TIERS then cocoon else nil
		for rarity = 1, RARITY_COUNT do
			counts[rarity] = 0
		end
		for _, gun in pool do
			if isPicked[gun] or (tier and gun.Tier ~= tier) then continue end
			local rarity = ERarities[gun.Rarity]
			counts[rarity] += if WEIGHTS[rarity] then 1 else 0
		end

		state = nextState(state)
		local rarity = rarityOf(counts, state / 4294967296)
		if not rarity and tier then
			-- The tier has nothing left (a restock of a player owning it all): this cocoon is of any tier.
			for _, gun in pool do
				if isPicked[gun] then continue end
				local other = ERarities[gun.Rarity]
				counts[other] += if WEIGHTS[other] then 1 else 0
			end
			tier = nil
			rarity = rarityOf(counts, state / 4294967296)
		end
		if not rarity then break end

		table.clear(candidates)
		for _, gun in pool do
			if isPicked[gun] or ERarities[gun.Rarity] ~= rarity or (tier and gun.Tier ~= tier) then continue end
			candidates[#candidates + 1] = gun
		end

		state = nextState(state)
		local gun = candidates[state % #candidates + 1]
		isPicked[gun] = true
		stock[cocoon] = gun
	end

	return stock
end

-- Each window's roll before any guarantee, and the rarities it holds (ERarities value -> true), kept for the windows
-- asked of lately: a window's guarantee looks back at the ones before it.
local function naturalOf(window: number): TRolled
	local known = natural[window]
	if known then return known end
	if naturalCount >= CACHED_WINDOWS then
		table.clear(natural)
		naturalCount = 0
	end

	local stock = roll(BlackMarketCore.Pool, window)
	local held: { [number]: boolean } = {}
	for _, gun in stock do
		held[ERarities[gun.Rarity]] = true
	end
	local rolled: TRolled = { Stock = stock, Held = held }
	natural[window] = rolled
	naturalCount += 1
	return rolled
end

-- Whether window `window` is where a stretch without `rarity` would run past its guarantee: counted from the last
-- window whose own roll held one, every `every`th window after it holds one put in.
local function isOwed(window: number, rarity: number, every: number): boolean
	if naturalOf(window).Held[rarity] then return false end
	for back = 1, LOOKBACK do
		if naturalOf(window - back).Held[rarity] then return back % every == 0 end
	end
	return false
end

-- Puts a weapon of `rarity` into the any-tier cocoon of `stock` holding the lower rarity and not already put in, so a
-- guarantee never takes out the other guaranteed rarity's only weapon.
local function putIn(stock: { TGun }, rarity: number, seed: number, isKept: { [number]: boolean })
	local candidates = {}
	for _, gun in BlackMarketCore.Pool do
		if ERarities[gun.Rarity] == rarity and not table.find(stock, gun) then candidates[#candidates + 1] = gun end
	end
	if #candidates == 0 then return end

	local at = nil
	for cocoon = LoadoutCore.TIERS + 1, #stock do
		if isKept[cocoon] then continue end
		if not at or ERarities[stock[cocoon].Rarity] < ERarities[stock[at].Rarity] then at = cocoon end
	end
	if not at then return end

	local state = newState(bit32.bxor(seed, GUARANTEE_SALT))
	stock[at] = candidates[state % #candidates + 1]
	isKept[at] = true
end

-- What hangs in cocoon `cocoon` of `stock` in place of `gun`, switched off: one of its rarity and tier, else of its
-- rarity (what a guarantee promised), else of its tier, else any, never one `stock` holds. nil with nothing left.
local function standIn(stock: { TGun }, gun: TGun, seed: number): TGun?
	for _, isAsked in
		{
			function(other: TGun): boolean
				return other.Rarity == gun.Rarity and other.Tier == gun.Tier
			end,
			function(other: TGun): boolean
				return other.Rarity == gun.Rarity
			end,
			function(other: TGun): boolean
				return other.Tier == gun.Tier
			end,
			function(): boolean
				return true
			end,
		}
	do
		local candidates = {}
		for _, other in BlackMarketCore.Pool do
			if isOn(other) and isAsked(other) and not table.find(stock, other) then
				candidates[#candidates + 1] = other
			end
		end
		if #candidates > 0 then return candidates[newState(bit32.bxor(seed, STAND_IN_SALT)) % #candidates + 1] end
	end

	return nil
end

-- Window `window`'s six by the clock alone, whatever is switched off.
local function clockStock(window: number): { TGun }
	local known = final[window]
	if known then return known end
	if finalCount >= CACHED_WINDOWS then
		table.clear(final)
		finalCount = 0
	end

	local rolled = table.clone(naturalOf(window).Stock)
	local isKept: { [number]: boolean } = {}
	for _, rarity in GUARANTEE_ORDER do
		if isOwed(window, rarity, GUARANTEED[rarity]) then putIn(rolled, rarity, window + rarity, isKept) end
	end

	local stock = table.freeze(rolled)
	final[window] = stock
	finalCount += 1
	return stock
end

-- Window `window`'s six, the same for everybody: a weapon a player owns stays in its cocoon (marked owned), and one
-- switched off is stood in for (standIn), fewer than six only when nothing is left to. Back on, it hangs there again.
function BlackMarketCore.Stock(window: number): { TGun }
	local stock = clockStock(window)
	if next(SwitchesCore.Off("Weapons")) == nil then return stock end
	if liveVersion ~= SwitchesCore.Version then
		liveVersion = SwitchesCore.Version
		table.clear(live)
	end
	local known = live[window]
	if known then return known end

	local hung = table.clone(stock)
	for cocoon = #hung, 1, -1 do
		local gun = hung[cocoon]
		if isOn(gun) then continue end
		local other = standIn(hung, gun, window * BlackMarketCore.COCOONS + cocoon)
		if other then
			hung[cocoon] = other
		else
			table.remove(hung, cocoon)
		end
	end
	table.freeze(hung)
	live[window] = hung
	return hung
end

-- How many half hours after window `window` everybody's stock is sure to hold a weapon of `rarity` (one of
-- GUARANTEED's) by: its stretch counted from the last stock up to `window` that held one. Any stock before then may
-- hold one by its own roll, and the stretch starts again from it. 0 while every weapon of `rarity` is switched off: none
-- is promised.
function BlackMarketCore.GuaranteedIn(window: number, rarity: number): number
	local isPromised = false
	for _, gun in BlackMarketCore.Pool do
		if ERarities[gun.Rarity] == rarity and isOn(gun) then isPromised = true end
	end
	if not isPromised then return 0 end

	local every = GUARANTEED[rarity]
	-- A stretch is never longer than `every`, so the last stock holding one is at most `every` - 1 back.
	for back = 0, every - 1 do
		for _, gun in BlackMarketCore.Stock(window - back) do
			if ERarities[gun.Rarity] == rarity then return every - back end
		end
	end
	return 1
end

local function unowned(owned: { [string]: number }): { TGun }
	local pool = {}
	for _, gun in BlackMarketCore.Pool do
		if not owned[gun.Name] and isOn(gun) then pool[#pool + 1] = gun end
	end
	return pool
end

-- A restock's six for one buyer, from a seed of the server's, skipping every weapon `owned` holds (TProfile's
-- Loadout.Owned): its Names, to keep in TProfile.BlackMarket, so buying one of them never rolls the rest again.
function BlackMarketCore.RestockNames(seed: number, owned: { [string]: number }): { string }
	local stock = roll(unowned(owned), seed)
	local names = table.create(#stock)
	for index, gun in stock do
		names[index] = gun.Name
	end

	return names
end

-- What `profile` finds in window `window`: its own restock while it lasts, everybody's stock otherwise. A restocked
-- weapon taken out of the data or switched off since is left out.
function BlackMarketCore.StockOf(profile: TProfile.TProfile, window: number): { TGun }
	local own = profile.BlackMarket
	if not own or own.Window ~= window then return BlackMarketCore.Stock(window) end
	local stock = table.create(#own.Stock)
	for _, name in own.Stock do
		local gun = LoadoutCore.ByName[name]
		if gun and gun.Enabled and prices[name] and isOn(gun) then stock[#stock + 1] = gun end
	end

	return stock
end

-- Whether a restock would find anything for a player owning `owned`.
function BlackMarketCore.CanRestock(owned: { [string]: number }): boolean
	for _, gun in BlackMarketCore.Pool do
		if not owned[gun.Name] and isOn(gun) then return true end
	end
	return false
end

-- Every way the roll can go, worked out exactly: a branch for each rarity a cocoon can pick and, while a cocoon of
-- one tier is still to come, for each tier an any-tier pick can take its weapon from.
local function oddsOf(pool: { TGun }): TOdds
	local counts: { { number } } = table.create(LoadoutCore.TIERS)
	for tier = 1, LoadoutCore.TIERS do
		counts[tier] = table.create(RARITY_COUNT, 0)
	end
	for _, gun in pool do
		local rarity = ERarities[gun.Rarity]
		if WEIGHTS[rarity] then
			counts[gun.Tier][rarity] += 1
		end
	end

	local each = table.create(RARITY_COUNT, 0)
	local any = table.create(RARITY_COUNT, 0)
	local held = table.create(RARITY_COUNT, 0)
	local filled = 0
	local function visit(cocoon: number, chance: number)
		if cocoon > BlackMarketCore.COCOONS then
			for rarity, count in held do
				if count > 0 then
					any[rarity] += chance
				end
			end
			return
		end

		local tier = if cocoon <= LoadoutCore.TIERS then cocoon else nil
		local open = table.create(RARITY_COUNT, 0)
		local total = 0
		if tier then
			for rarity, count in counts[tier] do
				open[rarity] = count
				total += count * (WEIGHTS[rarity] or 0)
			end
		end
		if total == 0 then
			tier = nil
			for rarity = 1, RARITY_COUNT do
				local count = 0
				for _, tierCounts in counts do
					count += tierCounts[rarity]
				end
				open[rarity] = count
				total += count * (WEIGHTS[rarity] or 0)
			end
		end
		if total == 0 then
			visit(BlackMarketCore.COCOONS + 1, chance)
			return
		end

		filled += chance
		local isTierLater = cocoon < LoadoutCore.TIERS
		for rarity, count in open do
			local weight = WEIGHTS[rarity]
			if count == 0 or not weight then continue end
			local rarityChance = chance * count * weight / total
			each[rarity] += rarityChance
			held[rarity] += 1
			for from = 1, LoadoutCore.TIERS do
				local left = counts[from][rarity]
				if left == 0 or (tier and from ~= tier) then continue end
				-- Past the tier cocoons only how many are left counts, not which tier: one branch does for all.
				local share = if tier or isTierLater then left / count else 1
				counts[from][rarity] -= 1
				visit(cocoon + 1, rarityChance * share)
				counts[from][rarity] += 1
				if not tier and not isTierLater then break end
			end
			held[rarity] -= 1
		end
	end

	visit(1, 1)
	for rarity, chance in each do
		each[rarity] = if filled > 0 then chance / filled else 0
	end

	return { Each = each, Any = any }
end

local everybodyOdds: TOdds? = nil
local everybodyOddsVersion = 0

-- Each rarity's odds in everybody's stock, or with `owned` (TProfile's Loadout.Owned) in a restock's.
function BlackMarketCore.Odds(owned: { [string]: number }?): TOdds
	if owned then return oddsOf(unowned(owned)) end
	if not everybodyOdds or everybodyOddsVersion ~= SwitchesCore.Version then
		everybodyOdds = oddsOf(unowned({}))
		everybodyOddsVersion = SwitchesCore.Version
	end
	return everybodyOdds :: TOdds
end

return table.freeze(BlackMarketCore)
