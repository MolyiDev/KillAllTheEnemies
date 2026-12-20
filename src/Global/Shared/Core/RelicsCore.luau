-- The relics' rules both sides share (PlanRelics.md): what a relic's numbers come to at a number of copies, what a
-- holding adds to each passive (the server's Utils/relicsHeld and the client's Utils/wornEquipment sum it the same
-- way), a relic rolled by rarity, and its line.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(script.Parent.DataCore)
local SwitchesCore = require(script.Parent.SwitchesCore)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)

type TRelic = TData.TRelic

export type TOdds = { { Rarity: number, Weight: number } }

-- How a relic came to its holder, on the wire (Relics.Held): a sync is told silently (nothing sounds on load).
export type THow = number

local RelicsCore = {}

RelicsCore.HOW = table.freeze({
	Synced = 0,
	Found = 1,
	Console = 2,
	-- Picked up off the floor: it flies out of where it lay, and counts as no find (it was found once already).
	Grabbed = 3,
	-- Thrown on the floor: a copy fewer.
	Dropped = 4,
	-- Sold into the trader robot's shredder: a copy fewer.
	Sold = 5,
})

-- How far from a relic lying on the floor its GRAB prompt reaches, in studs (the server allows a little more, for a
-- body still moving as it asks).
RelicsCore.GRAB_REACH = 9

-- The treasure hunt's Wooden Chest: the worst chest, the free one (PlanRelics.md section 5).
RelicsCore.HUNT_ODDS = table.freeze({
	{ Rarity = ERarities.Common, Weight = 90 },
	{ Rarity = ERarities.Rare, Weight = 10 },
}) :: TOdds

-- Each chest's relic, by chest (1 Wooden, 2 Rare, 3 Epic, 4 Legendary: the Crystal Siege's steps), at the chest's own
-- rarity with a chance of the next (PlanEvents.md section 12).
RelicsCore.CHEST_ODDS = table.freeze({
	RelicsCore.HUNT_ODDS,
	table.freeze({ { Rarity = ERarities.Rare, Weight = 85 }, { Rarity = ERarities.Epic, Weight = 15 } }) :: TOdds,
	table.freeze({ { Rarity = ERarities.Epic, Weight = 85 }, { Rarity = ERarities.Legendary, Weight = 15 } }) :: TOdds,
	table.freeze({ { Rarity = ERarities.Legendary, Weight = 100 } }) :: TOdds,
})

-- A find out of a chest's mouth (relicShow), game seconds: it hangs FOUND_HANG by its rarity, rarer longer, and
-- FOUND_AROUND goes to its rise before and its take after (relicShow's RISE, and its DIP_SECONDS, THROW_SECONDS, HOLD
-- and PULL). A chest's ward stands until it lands (ChestsService.Ward).
RelicsCore.FOUND_HANG = table.freeze({
	[ERarities.Common] = 1.6,
	[ERarities.Uncommon] = 1.8,
	[ERarities.Rare] = 2,
	[ERarities.Epic] = 2.3,
	[ERarities.Legendary] = 2.7,
	[ERarities.Mythic] = 3,
})
RelicsCore.FOUND_AROUND = 1.28

-- Game seconds from a chest's pop to its find landing on its taker, for the rarest `odds` can roll.
function RelicsCore.FoundSeconds(odds: TOdds): number
	local hang = 0
	for _, entry in odds do
		hang = math.max(hang, RelicsCore.FOUND_HANG[entry.Rarity] or 0)
	end
	return RelicsCore.FOUND_AROUND + hang
end

-- The most copies of one relic the wire carries (a u8).
RelicsCore.MOST_COPIES = 255

-- `base` with one copy, `perCopy` more for each copy after it, never past `most` (in `perCopy`'s direction). 0 with no
-- copy.
function RelicsCore.Amount(base: number, perCopy: number, copies: number, most: number?): number
	if copies <= 0 then return 0 end
	local amount = base + perCopy * (copies - 1)
	if not most then return amount end

	return if perCopy >= 0 then math.min(amount, most) else math.max(amount, most)
end

-- A kind's number at `copies`: its Numbers' Value, PerCopy and Most.
function RelicsCore.Number(relic: TRelic, copies: number): number
	local numbers = relic.Numbers
	if not numbers then return 0 end
	return RelicsCore.Amount(numbers.Value or 0, numbers.PerCopy or 0, copies, numbers.Most)
end

-- What `copies` of each relic (by id) add to each passive, into `out` (cleared), which is returned.
function RelicsCore.Sum(copies: { [number]: number }, out: { [TData.TPassive]: number }): { [TData.TPassive]: number }
	table.clear(out)
	local byId = DataCore.Relics.ById
	for id, count in copies do
		local relic = byId[id]
		local stats = if relic then relic.Stats else nil
		if not stats then continue end
		for _, stat in stats do
			out[stat.Stat] = (out[stat.Stat] or 0) + RelicsCore.Amount(stat.Value, stat.PerCopy, count, stat.Most)
		end
	end

	return out
end

-- The number a relic's line shows at `copies`: its first stat's amount, else its kind's.
local function shown(relic: TRelic, copies: number): number
	local stats = relic.Stats
	local first = if stats then stats[1] else nil
	local amount = if first
		then RelicsCore.Amount(first.Value, first.PerCopy, copies, first.Most)
		else RelicsCore.Number(relic, copies)
	return amount * relic.PercentScale
end

-- A number as a line shows it: whole, or to one place where it has one.
local function written(value: number): string
	local rounded = math.round(value * 10) / 10
	if rounded == math.floor(rounded) then return tostring(math.floor(rounded)) end
	return string.format("%.1f", rounded)
end

-- `relic`'s line at `copies` (at least one), in a client's translation when it passes one (UpgradesCore.Describe's).
function RelicsCore.Describe(relic: TRelic, copies: number, translate: ((string) -> string)?): string
	local number = written(shown(relic, math.max(copies, 1)))
	local line = if translate then translate(relic.Description) else relic.Description
	return (string.gsub(line, "{n}", number))
end

-- Whether a relic may be given now: one of DataCore's All and not switched off (SwitchesCore).
local function isGiven(relic: TRelic): boolean
	return SwitchesCore.IsOn("Relics", relic.Name)
end

-- Whether any relic may be given now: with every one switched off, a chest has nothing to sell.
function RelicsCore.HasAny(): boolean
	for _, relic in DataCore.Relics.All do
		if isGiven(relic) then return true end
	end
	return false
end

-- Any relic of `rarity` that may be given, nil with none.
local function anyOf(rarity: number, random: Random): TRelic?
	local all = DataCore.Relics.All
	local count = 0
	for _, relic in all do
		if relic.Rarity == rarity and isGiven(relic) then
			count += 1
		end
	end
	if count == 0 then return nil end

	local index = random:NextInteger(1, count)
	for _, relic in all do
		if relic.Rarity ~= rarity or not isGiven(relic) then continue end
		index -= 1
		if index == 0 then return relic end
	end

	return nil
end

-- A relic rolled on `odds` from what players can get (isGiven): a rarity by weight, then any relic of it; a rarity with
-- none falls to the next one down that has some, or with none under it the next one up. Nil with no relic at all.
function RelicsCore.Roll(odds: TOdds, random: Random): TRelic?
	local total = 0
	for _, entry in odds do
		total += entry.Weight
	end
	if total <= 0 then return nil end

	local pick = random:NextNumber() * total
	local rarity = odds[#odds].Rarity
	for _, entry in odds do
		pick -= entry.Weight
		if pick <= 0 then
			rarity = entry.Rarity
			break
		end
	end

	for wanted = rarity, ERarities.Common, -1 do
		local relic = anyOf(wanted, random)
		if relic then return relic end
	end
	for wanted = rarity + 1, ERarities.Mythic do
		local relic = anyOf(wanted, random)
		if relic then return relic end
	end

	return nil
end

return table.freeze(RelicsCore)
