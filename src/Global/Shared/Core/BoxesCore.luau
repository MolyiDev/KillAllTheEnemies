-- The cosmetic boxes' rules (PlanCosmeticBoxes.md 5), the same on both sides: BoxesService draws by them, the box's
-- screen shows them. A prize is drawn by its rarity (ODDS), every prize of a rarity as likely, owned or not. One
-- already owned pays Gems back (BACK) and fills the bar twice as fast.
--
-- Two promises. The bar: a Legendary is sure within BAR openings of the last (an owned prize counts as two). The path:
-- every MYTHIC_EVERY-th Legendary is the Mythic instead, until it is owned. A Mythic drawn by luck empties neither.
-- Once everything in a box is owned it opens no more: no opening can only give Gems back.
--
-- An opening is paid in BOX SNACKS while any is held (as many boxes as they open, up to the number asked), and in Gems
-- only once there is none: never both in one press.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- One opening's outcome. Prize: its place in the box's Prizes. Looks: the cosmetics given (Names), none for one owned
-- already, which paid Back Gems.
export type TResult = {
	Prize: number,
	Looks: { string },
	Back: number,
}

-- What a press buys: so many boxes, for so many snacks or so many Gems.
export type TCost = {
	Count: number,
	Snacks: number,
	Gems: number,
}

local BoxesCore = {}

-- How many boxes one press opens (the screen's list).
BoxesCore.COUNTS = table.freeze({ 1, 5, 10 })
BoxesCore.MAX_COUNT = 10

-- Percent.
BoxesCore.ODDS = table.freeze({
	Common = 62,
	Rare = 28,
	Epic = 8.9,
	Legendary = 1,
	Mythic = 0.1,
} :: { [string]: number })
-- The Gems a prize owned already pays.
BoxesCore.BACK = table.freeze({
	Common = 100,
	Rare = 250,
	Epic = 750,
	Legendary = 2500,
	Mythic = 10000,
} :: { [string]: number })

BoxesCore.BAR = 100
local FILL_NEW, FILL_OWNED = 1, 2
BoxesCore.MYTHIC_EVERY = 5

-- The most snacks free ones may bring a player to: one more is paid as SNACK_GEMS. Bought ones are always kept.
BoxesCore.MAX_SNACKS = 50
BoxesCore.SNACK_GEMS = 1000

function BoxesCore.NoSnacks(): TProfile.TSnacks
	return { Free = 0, Bought = 0 }
end

function BoxesCore.Empty(): TProfile.TBoxSave
	return { Openings = 0, Fill = 0, Stars = 0 }
end

-- The snacks that open a box for this player: where paid random items are restricted, only those nobody paid for.
function BoxesCore.SnacksOf(snacks: TProfile.TSnacks?, isRestricted: boolean): number
	if not snacks then return 0 end
	return snacks.Free + (if isRestricted then 0 else snacks.Bought)
end

-- Adds `amount` to `snacks`, and returns how many went in.
function BoxesCore.AddSnacks(snacks: TProfile.TSnacks, amount: number, isPaid: boolean): number
	if isPaid then
		snacks.Bought += amount
		return amount
	end

	local taken = math.clamp(BoxesCore.MAX_SNACKS - snacks.Free - snacks.Bought, 0, amount)
	snacks.Free += taken
	return taken
end

-- Takes `amount`, no more than SnacksOf, out of `snacks`: the bought ones first, as those are what a player could no
-- longer use somewhere paid random items are restricted; and there, only the free ones.
function BoxesCore.TakeSnacks(snacks: TProfile.TSnacks, amount: number, isRestricted: boolean)
	local bought = if isRestricted then 0 else math.min(snacks.Bought, amount)
	snacks.Bought -= bought
	snacks.Free -= amount - bought
end

-- What `asked` boxes take from somebody holding `snacks` (SnacksOf) and `gems`, nil when they cannot be opened.
function BoxesCore.CostOf(box: TData.TBox, asked: number, snacks: number, gems: number, isRestricted: boolean): TCost?
	local count = math.min(asked, snacks // box.Snacks)
	if count > 0 then return { Count = count, Snacks = count * box.Snacks, Gems = 0 } end
	-- Gems are sold for Robux, so they open nothing where paid random items are restricted.
	if isRestricted or asked < 1 or gems < asked * box.Price then return nil end

	return { Count = asked, Snacks = 0, Gems = asked * box.Price }
end

local cosmetics: { [string]: TData.TCosmetic } = {}
for _, cosmetic in DataCore.Cosmetics.Every do
	cosmetics[cosmetic.Name] = cosmetic
end
for _, box in DataCore.Boxes.Every do
	for _, prize in box.Prizes do
		assert(BoxesCore.ODDS[prize.Rarity], `BoxesCore: {box.Name}'s {prize.Name} has no odds for {prize.Rarity}`)
		for _, name in prize.Looks do
			assert(cosmetics[name], `BoxesCore: {box.Name} gives {name}, no cosmetic`)
		end
	end
end

-- Whether `box` is there to open: out for players, or kept from them but tried out, in Studio and the test places.
function BoxesCore.IsOut(box: TData.TBox): boolean
	if not box.Enabled and not RunService:IsStudio() and not EPlaceIds.IsTest then return false end
	return SwitchesCore.IsOn("Boxes", box.Name)
end

-- Whether any box is there for players now: with none, nobody is told of snacks, given or sold any.
function BoxesCore.HasOut(): boolean
	for _, box in DataCore.Boxes.Every do
		if BoxesCore.IsOut(box) then return true end
	end
	return false
end

-- The looks of each of the box's prizes that can be given now, none for a prize that is out: one of its looks is kept
-- from players or switched off (for a prize of one look a win, all of them are). A box tried out before it is out gives
-- every one.
function BoxesCore.LooksOf(box: TData.TBox): { { string } }
	local lists = table.create(#box.Prizes)
	local isAll = not box.Enabled
	for index, prize in box.Prizes do
		local looks = {}
		for _, name in prize.Looks do
			if isAll or (cosmetics[name].Enabled and SwitchesCore.IsOn("Cosmetics", name)) then
				table.insert(looks, name)
			end
		end
		lists[index] = if prize.IsOneLook or #looks == #prize.Looks then looks else {}
	end

	return lists
end

-- The looks of `looks` that `owned` (TEquipmentSave.CosmeticsOwned) has not.
local function missing(looks: { string }, owned: { [string]: boolean }): { string }
	local left = {}
	for _, name in looks do
		if not owned[name] then table.insert(left, name) end
	end
	return left
end

-- Whether nothing in the box is left to win (one with nothing to give has nothing left either).
function BoxesCore.IsComplete(looks: { { string } }, owned: { [string]: boolean }): boolean
	for _, list in looks do
		if #missing(list, owned) > 0 then return false end
	end
	return true
end

-- Openings to a sure Legendary at the most, the next one counted.
function BoxesCore.LeftToLegendary(save: TProfile.TBoxSave): number
	return math.max(BoxesCore.BAR - save.Fill, 1)
end

-- Each prize's chance in the next opening, 0 to 1, in the box's order, all of them adding up to 1: what Open draws by
-- and what the screen shows (Roblox asks for every outcome's odds before a paid opening, a promise's change included).
-- `looks`: LooksOf's. A rarity with nothing to give leaves its share to the rest.
function BoxesCore.Chances(
	box: TData.TBox,
	looks: { { string } },
	save: TProfile.TBoxSave,
	owned: { [string]: boolean }
): { number }
	local counts: { [string]: number } = {}
	local hasMythicLeft = false
	for index, prize in box.Prizes do
		if #looks[index] == 0 then continue end
		counts[prize.Rarity] = (counts[prize.Rarity] or 0) + 1
		if prize.Rarity == "Mythic" and #missing(looks[index], owned) > 0 then hasMythicLeft = true end
	end

	local weights: { [string]: number } = {}
	local isSure = counts.Legendary ~= nil and save.Fill >= BoxesCore.BAR - FILL_NEW
	local total = 0
	for rarity in counts do
		local weight = if isSure then (if rarity == "Legendary" then 1 else 0) else BoxesCore.ODDS[rarity]
		weights[rarity] = weight
		total += weight
	end
	-- The last star: whatever would be a Legendary is the Mythic.
	if hasMythicLeft and counts.Legendary and save.Stars >= BoxesCore.MYTHIC_EVERY - 1 then
		weights.Mythic += weights.Legendary
		weights.Legendary = 0
	end

	local chances = table.create(#box.Prizes, 0)
	for index, prize in box.Prizes do
		if #looks[index] == 0 then continue end
		chances[index] = weights[prize.Rarity] / total / counts[prize.Rarity]
	end

	return chances
end

-- Opens one, and moves `save`'s counts on. The caller gives the looks and pays the Gems, before the next.
function BoxesCore.Open(
	box: TData.TBox,
	looks: { { string } },
	save: TProfile.TBoxSave,
	owned: { [string]: boolean },
	random: Random
): TResult
	local roll = random:NextNumber()
	local drawn = 0
	for index, chance in BoxesCore.Chances(box, looks, save, owned) do
		if chance <= 0 then continue end
		-- The last with a chance takes what rounding leaves of the roll.
		drawn = index
		roll -= chance
		if roll < 0 then break end
	end

	local prize = box.Prizes[drawn]
	local given = missing(looks[drawn], owned)
	if prize.IsOneLook and #given > 1 then given = { given[random:NextInteger(1, #given)] } end
	local isOwned = #given == 0

	local wasLastStar = save.Stars >= BoxesCore.MYTHIC_EVERY - 1
	save.Openings += 1
	if prize.Rarity == "Legendary" then
		save.Fill = 0
		-- With the Mythic owned the path is walked: it stays full.
		save.Stars = math.min(save.Stars + 1, BoxesCore.MYTHIC_EVERY - 1)
	elseif prize.Rarity == "Mythic" and wasLastStar and not isOwned then
		save.Fill = 0
		save.Stars = 0
	else
		save.Fill = math.min(save.Fill + (if isOwned then FILL_OWNED else FILL_NEW), BoxesCore.BAR)
	end

	return {
		Prize = drawn,
		Looks = given,
		Back = if isOwned then BoxesCore.BACK[prize.Rarity] else 0,
	}
end

return table.freeze(BoxesCore)
