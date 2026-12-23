-- Headless check of the cosmetic boxes' numbers (PlanCosmeticBoxes.md): what a box costs to reach a Legendary, a picked
-- item and all of it, under a few rules, and what three players have of two boxes after 30, 60, 90 and 180 days. Nothing
-- of it is in the game yet: the rules are the tables here. The Gems a day are tools/lune/economy.luau's (the casual's:
-- the same tool at half an hour a day), solo on Normal, no Robux.
--   lune run tools/lune/cosmetic_boxes.luau
local TIERS = { "Common", "Rare", "Epic", "Legendary" }
local COUNTS = { Common = 11, Rare = 7, Epic = 4, Legendary = 2 }
local PRICE = 4000
local ROLLS = 20000
local LIVES = 4000

-- Promise: a Legendary at the latest every this many openings, while there is one left.
local RULES = {
	{ Name = "60/28/10/2, by the 20th", Weights = { 60, 28, 10, 2 }, Promise = 20 },
	{ Name = "60/28/10/2, every 12", Weights = { 60, 28, 10, 2 }, Promise = 12 },
	{ Name = "56/28/12/4, every 12", Weights = { 56, 28, 12, 4 }, Promise = 12 },
	{ Name = "56/28/12/4, no promise", Weights = { 56, 28, 12, 4 }, Promise = 99 },
	{ Name = "50/30/14/6, every 10", Weights = { 50, 30, 14, 6 }, Promise = 10 },
}
local PICKED = RULES[3]

-- The smallest first version: one box of 12.
local SMALL = { Common = 5, Rare = 4, Epic = 2, Legendary = 1 }
local SMALL_RULE = { Name = "12 items, by the 8th", Weights = { 56, 28, 12, 4 }, Promise = 8 }
-- The shelf's prices by tier.
local SHELF = { Common = 6000, Rare = 12000, Epic = 25000, Legendary = 60000 }

-- Gems a day on days 1-7, 8-28 and after.
local PLAYERS = {
	{ Name = "casual (30 min)", Gems = { 2520, 3705, 3863 } },
	{ Name = "regular (1 h)", Gems = { 4576, 5697, 5822 } },
	{ Name = "good (1 h)", Gems = { 5651, 6728, 6928 } },
}
-- The power a player uses (one gun a tier and one class, levelled) and everything Gems sell with the lab's slot; and the
-- share of a day's Gems that goes to boxes before the first, between the two, and after.
local POWER_USED, POWER_ALL = 123000, 379275
local SHARES = { 0.2, 0.6, 1 }

math.randomseed(7)

-- The order one box's items come out in, as tiers.
local function open(rule, counts: { [string]: number }?): { string }
	local left = table.clone(counts or COUNTS)
	local out = {}
	local since = 0
	for index = 1, left.Common + left.Rare + left.Epic + left.Legendary do
		since += 1
		local total = 0
		for t, tier in TIERS do
			if left[tier] > 0 then
				total += rule.Weights[t]
			end
		end
		local picked
		if since >= rule.Promise and left.Legendary > 0 then
			picked = "Legendary"
		else
			local roll = math.random() * total
			for t, tier in TIERS do
				if left[tier] == 0 then continue end
				picked = tier
				roll -= rule.Weights[t]
				if roll < 0 then break end
			end
		end
		if picked == "Legendary" then since = 0 end
		left[picked] -= 1
		out[index] = picked
	end
	return out
end

local function at(list: { number }, share: number): number
	return list[math.max(1, math.ceil(#list * share))]
end

print(`Openings of one box of 24 at {PRICE} Gems, no duplicates ({ROLLS} boxes a rule)`)
print(
	"rule                       1st Legendary: mean, half by, 9 in 10 by, at the promise | 2nd: mean | a picked item, mean openings: C  R  E  L"
)
for _, rule in RULES do
	local first, second = {}, 0
	local promised = 0
	local named = { Common = 0, Rare = 0, Epic = 0, Legendary = 0 }
	for roll = 1, ROLLS do
		local seen = 0
		for index, tier in open(rule) do
			named[tier] += index / COUNTS[tier]
			if tier ~= "Legendary" then continue end
			seen += 1
			if seen == 1 then
				first[roll] = index
				if index == rule.Promise then
					promised += 1
				end
			else
				second += index
			end
		end
	end
	local sum = 0
	for _, index in first do
		sum += index
	end
	table.sort(first)
	print(
		string.format(
			"%-26s %5.1f %4d %4d %5.0f%% | %5.1f | %5.1f %5.1f %5.1f %5.1f",
			rule.Name,
			sum / ROLLS,
			at(first, 0.5),
			at(first, 0.9),
			promised / ROLLS * 100,
			second / ROLLS,
			named.Common / ROLLS,
			named.Rare / ROLLS,
			named.Epic / ROLLS,
			named.Legendary / ROLLS
		)
	)
end

do
	local firsts, sum, promised = {}, 0, 0
	for roll = 1, ROLLS do
		firsts[roll] = table.find(open(SMALL_RULE, SMALL), "Legendary")
		sum += firsts[roll]
		if firsts[roll] == SMALL_RULE.Promise then
			promised += 1
		end
	end
	table.sort(firsts)
	print(
		`{SMALL_RULE.Name}: the Legendary after {string.format("%.1f", sum / ROLLS)} on average, half by {at(
			firsts,
			0.5
		)}, {math.round(promised / ROLLS * 100)}% at the promise; all of it {12 * PRICE} Gems`
	)
	local whole = 0
	for tier, count in COUNTS do
		whole += count * SHELF[tier]
	end
	print(`The same 24 on the shelf: {whole} Gems, {string.format("%.1f", whole / (24 * PRICE))} times the box`)
end

local function gemsOn(player, day: number): number
	return player.Gems[if day <= 7 then 1 elseif day <= 28 then 2 else 3]
end

-- One player's boxes with `boxes` boxes of 24 to open one after another, the first opening free: the day of the first
-- Legendary, of each box finished, and the openings by day 30, 60, 90 and 180.
local function live(player, rule, price: number, boxes: number)
	local order = {}
	for _ = 1, boxes do
		for _, tier in open(rule) do
			table.insert(order, tier)
		end
	end
	local purse, power, opened = price, 0, 0
	local result = { Done = {}, By = {}, Power = nil, Spare = 0 }
	for day = 1, 720 do
		local gems = gemsOn(player, day)
		local share = if power < POWER_USED then SHARES[1] elseif power < POWER_ALL then SHARES[2] else SHARES[3]
		if opened >= #order then share = 0 end
		purse += gems * share
		power += gems * (1 - share)
		if power >= POWER_USED and not result.Used then result.Used = day end
		while purse >= price and opened < #order do
			purse -= price
			opened += 1
			if order[opened] == "Legendary" and not result.First then result.First = day end
			if opened % 24 == 0 then result.Done[opened / 24] = day end
		end
		if day == 30 or day == 60 or day == 90 or day == 180 then result.By[day] = opened end
	end
	return result
end

local function median(list: { number }): number
	table.sort(list)
	return at(list, 0.5)
end

for _, price in { 3000, 4000, 5000 } do
	print(
		`\nTwo boxes of 24 at {price} Gems, {PICKED.Name}, the first opening free; {SHARES[1] * 100}% of a day's Gems to boxes until the power they use is bought, {SHARES[2] * 100}% until all of it is, then all`
	)
	print(
		"player            Gems a day | power they use by | 1st Legendary: half by, 9 in 10 by | opened by day 30, 60, 90, 180 | box 1 whole, both whole"
	)
	for _, player in PLAYERS do
		local firsts, ones, twos, used = {}, {}, {}, 0
		local by = { [30] = {}, [60] = {}, [90] = {}, [180] = {} }
		for index = 1, LIVES do
			local life = live(player, PICKED, price, 2)
			firsts[index] = life.First or 999
			ones[index] = life.Done[1] or 999
			twos[index] = life.Done[2] or 999
			used = life.Used
			for day, list in by do
				list[index] = life.By[day]
			end
		end
		local half = median(firsts)
		print(
			string.format(
				"%-17s %6d     | day %-13d | day %-3d day %-22d | %4d %4d %4d %4d            | day %d, day %d",
				player.Name,
				player.Gems[3],
				used,
				half,
				at(firsts, 0.9),
				median(by[30]),
				median(by[60]),
				median(by[90]),
				median(by[180]),
				median(ones),
				median(twos)
			)
		)
	end
end

print("\nWhat a new box asks of a month's Gems (30 days after the first month), at 4,000")
for _, player in PLAYERS do
	local month = player.Gems[3] * 30
	print(
		string.format(
			"%-17s earns %6d a month | 24 new items %3.0f%% of it | 12 new items %3.0f%%",
			player.Name,
			month,
			24 * PRICE / month * 100,
			12 * PRICE / month * 100
		)
	)
end
print(
	`\nRobux for all 24 at the packs' rates (25.3 to 38 Gems a Robux): {math.round(24 * PRICE / 38)} to {math.round(
		24 * PRICE / 25.3
	)}; one opening {math.round(PRICE / 38)} to {math.round(PRICE / 25.3)}`
)
