-- Headless check of the black market (BlackMarketCore, PlanBlackMarket.md): the pool and each weapon's shard price,
-- each rarity's odds worked out exactly against many windows rolled, the guarantees (the longest stretch without a
-- Mythic or a Legendary, how often one is put in), how often each weapon shows up, how often a player who checks a few
-- times a day sees a Mythic, and restocks for players who own most of the pool.
-- Run from the repo root:
--   lune run tools/lune/blackmarket.luau "$PWD" [windows]
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local BlackMarketCore = H.require("ReplicatedStorage/GlobalShared/Core/BlackMarketCore")
local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
local AbilitiesCore = H.require("ReplicatedStorage/GlobalShared/Core/AbilitiesCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local ShardsCore = H.require("ReplicatedStorage/GlobalShared/Core/ShardsCore")
local ERarities = H.require("ReplicatedStorage/Types/Enums/ERarities")

local WINDOWS = tonumber(process.args[2]) or 200000
-- The first window rolled: about now (2026-12), so the seeds are the size the game uses.
local FIRST_WINDOW = 985000
-- Half hours a day, and how many of them a player who "checks a few times a day" looks at.
local WINDOWS_A_DAY = 48
local CHECKS = { 1, 3, 6, 12 }

local NAMES = {}
for name, rarity in ERarities do
	NAMES[rarity] = name
end

local function pct(value: number): string
	return string.format("%5.1f%%", value * 100)
end

-- No price may ask for more of a type than a player can hold (ShardsCore.MaxHeld): it could never be paid.
local overCap = {}
local function checkCap(costs, what: string)
	for _, cost in costs or {} do
		local most = ShardsCore.MaxHeld(cost.Shard)
		if cost.Amount > most then
			table.insert(
				overCap,
				string.format("%s asks %d %s, over the cap of %d", what, cost.Amount, cost.Shard.Name, most)
			)
		end
	end
end
for _, gun in DataCore.Weapons.Every do
	if gun.IsBlackMarket then checkCap(BlackMarketCore.PriceOf(gun), gun.Name) end
	for level = 1, 5 do
		checkCap(LoadoutCore.UpgradeShards(gun, level), `{gun.Name} level {level + 1}`)
	end
end
for _, class in DataCore.Classes.Every do
	for level = 1, 5 do
		checkCap(AbilitiesCore.UpgradeShards(class, level), `{class.Name} level {level + 1}`)
	end
end
if #overCap > 0 then error("Shard prices over their cap:\n" .. table.concat(overCap, "\n")) end
print("Every shard price is under its type's cap.")

print(string.format("The pool: %d weapons.", #BlackMarketCore.Pool))
print("tier  rarity      weapon             Gems    shards")
for _, gun in BlackMarketCore.Pool do
	local costs = {}
	for _, cost in BlackMarketCore.PriceOf(gun) do
		costs[#costs + 1] = string.format("%d %s", cost.Amount, cost.Shard.Name)
	end
	print(
		string.format("%-5d %-11s %-18s %-7d %s", gun.Tier, gun.Rarity, gun.Name, gun.Price, table.concat(costs, ", "))
	)
end

-- The weapons sold only here: every one of them has a Robux price, under a class bundle's.
print("\nsold only here, for Robux at any time")
for _, gun in BlackMarketCore.Pool do
	if not gun.IsBlackMarket then
		assert(ERarities[gun.Rarity] < ERarities.Epic, `{gun.Name} is {gun.Rarity} and still sold for Gems`)
		continue
	end
	local robux = BlackMarketCore.ROBUX[gun.Name]
	assert(robux, `{gun.Name} is sold only here with no Robux price`)
	assert(table.find(BlackMarketCore.Exclusive, gun), `{gun.Name} is not on the ALL page`)
	print(
		string.format(
			"  %-18s %-10s %4d Robux%s",
			gun.Name,
			gun.Rarity,
			robux.Price,
			if robux.Product == 0 then " (no product)" else ""
		)
	)
end

-- Left out: what a player can buy for Gems that is not here, and why.
for tier = 1, LoadoutCore.TIERS do
	for _, gun in LoadoutCore.ByTier[tier] do
		if gun.Price == 0 or table.find(BlackMarketCore.Pool, gun) then continue end
		local why = if gun.Bundle
			then "a bundle's"
			elseif gun.IsPlus then "Plus"
			elseif gun.IsDailyPrize then "the daily prize"
			elseif gun.IsFreeReward then "the free reward"
			elseif gun.Achievement then `an achievement's, {gun.Achievement}`
			else "NO SHARD PRICE (BlackMarketCore.KINDS, or a kind switched off)"
		print(string.format("  not sold: %s (%s)", gun.Name, why))
	end
end

-- The same window rolls the same six every time.
local first = BlackMarketCore.Stock(FIRST_WINDOW)
local again = BlackMarketCore.Stock(FIRST_WINDOW + 1)
again = BlackMarketCore.Stock(FIRST_WINDOW)
for index, gun in first do
	assert(again[index] == gun, "a window rolled two stocks")
end

local counts = {}
local any = {}
local seen = {}
local mythicWindows = table.create(WINDOWS, false)
-- By guaranteed rarity: the last window that held one, and the longest stretch between two.
local lastHeld: { [number]: number } = {}
local longest: { [number]: number } = {}
for offset = 0, WINDOWS - 1 do
	local stock = BlackMarketCore.Stock(FIRST_WINDOW + offset)
	assert(#stock == BlackMarketCore.COCOONS, "a stock short of six")
	local held = {}
	for cocoon, gun in stock do
		assert(not held[gun], "a weapon twice in one stock")
		if cocoon <= LoadoutCore.TIERS then assert(gun.Tier == cocoon, "a tier's cocoon with another tier's weapon") end
		held[gun] = true
		local rarity = ERarities[gun.Rarity]
		counts[rarity] = (counts[rarity] or 0) + 1
		seen[gun.Name] = (seen[gun.Name] or 0) + 1
	end
	local rarities = {}
	for gun in held do
		rarities[ERarities[gun.Rarity]] = true
	end
	for rarity in rarities do
		any[rarity] = (any[rarity] or 0) + 1
	end
	mythicWindows[offset + 1] = rarities[ERarities.Mythic] == true
	for rarity in BlackMarketCore.GUARANTEED do
		if rarities[rarity] then
			local gap = offset - (lastHeld[rarity] or offset)
			longest[rarity] = math.max(longest[rarity] or 0, gap)
			lastHeld[rarity] = offset
		end
	end
end

-- The guarantees: never longer than their stretch, and how often the roll needed one.
print("\nguarantees: the longest stretch between stocks holding one, and the share of windows given one")
for rarity, every in BlackMarketCore.GUARANTEED do
	assert((longest[rarity] or math.huge) <= every, `{NAMES[rarity]} missing longer than {every} windows`)
	print(
		string.format(
			"  %-10s at most %d apart: longest %d, a stock holds one %s (its own roll %s)",
			NAMES[rarity],
			every,
			longest[rarity],
			pct((any[rarity] or 0) / WINDOWS),
			pct(BlackMarketCore.Odds().Any[rarity])
		)
	)
end

-- The countdowns: the stock GuaranteedIn names holds the rarity, and so does one of those up to it.
for offset = 0, 2000 do
	local window = FIRST_WINDOW + offset
	for rarity, every in BlackMarketCore.GUARANTEED do
		local ahead = BlackMarketCore.GuaranteedIn(window, rarity)
		assert(ahead >= 1 and ahead <= every, "GuaranteedIn past the guarantee")
		local isHeld = false
		for step = 1, ahead do
			for _, gun in BlackMarketCore.Stock(window + step) do
				if ERarities[gun.Rarity] == rarity then isHeld = true end
			end
		end
		assert(isHeld, "GuaranteedIn named a time with none by it")
	end
end

local odds = BlackMarketCore.Odds()
-- Rolled with the guarantees: a Legendary and a Mythic show up more than their own roll's odds.
print(string.format("\nodds: worked out (the roll alone) | rolled over %d windows (with the guarantees)", WINDOWS))
print("rarity      a cocoon            a stock holds one")
for rarity = ERarities.Uncommon, ERarities.Mythic do
	print(
		string.format(
			"%-11s %s | %s     %s | %s",
			NAMES[rarity],
			pct(odds.Each[rarity]),
			pct((counts[rarity] or 0) / (WINDOWS * BlackMarketCore.COCOONS)),
			pct(odds.Any[rarity]),
			pct((any[rarity] or 0) / WINDOWS)
		)
	)
end

print("\neach weapon: the share of windows it is in")
for _, gun in BlackMarketCore.Pool do
	print(string.format("  %-18s %-10s %s", gun.Name, gun.Rarity, pct((seen[gun.Name] or 0) / WINDOWS)))
end

-- A player who looks at `checks` half hours a day spread over it: the share of days they see a Mythic in at least one.
print("\na day's checks spread evenly: the share of days a Mythic is in at least one")
local days = WINDOWS // WINDOWS_A_DAY
for _, checks in CHECKS do
	local hit = 0
	for day = 0, days - 1 do
		for check = 0, checks - 1 do
			if mythicWindows[day * WINDOWS_A_DAY + check * (WINDOWS_A_DAY // checks) + 1] then
				hit += 1
				break
			end
		end
	end
	print(string.format("  %2d a day: %s", checks, pct(hit / days)))
end

-- Restocks: a player owning all but a few still gets a stock of what is left, never an owned one.
print("\nrestocks")
for _, left in { #BlackMarketCore.Pool, 10, 6, 3, 1, 0 } do
	local owned = {}
	for index, gun in BlackMarketCore.Pool do
		if index > left then owned[gun.Name] = 2 end
	end
	local names = BlackMarketCore.RestockNames(12345 + left, owned)
	for _, name in names do
		assert(not owned[name], "a restock rolled an owned weapon")
	end
	assert(#names == math.min(left, BlackMarketCore.COCOONS), "a restock short of what is left")
	assert(BlackMarketCore.CanRestock(owned) == (left > 0), "CanRestock wrong")
	local restockOdds = BlackMarketCore.Odds(owned)
	local cells = {}
	for rarity = ERarities.Uncommon, ERarities.Mythic do
		cells[#cells + 1] = string.format("%s %s", NAMES[rarity], pct(restockOdds.Each[rarity]))
	end
	print(string.format("  %2d left: %s | %s", left, table.concat(names, ", "), table.concat(cells, "  ")))
end

-- The clock.
assert(BlackMarketCore.WindowAt(1800 * 7 + 5) == 7 and BlackMarketCore.SecondsLeft(1800 * 7 + 5) == 1795)
print("\nall checks passed")
