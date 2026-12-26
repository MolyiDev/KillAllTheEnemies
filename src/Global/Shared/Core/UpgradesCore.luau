-- The rules of the run upgrades, pure so both sides agree without being told and the numbers can be checked in lune:
-- what a card adds, how a hand of three is dealt, what a redeal costs, the upgrade pod's times, and what the ability and
-- walk cards make of the numbers they change. UpgradesService deals and applies them; the client reads the same tables
-- for what a card says, what its HUD shows and when the pod does what.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)

export type TCard = { Id: number, Level: number, Rarity: number }

local UpgradesCore = {}

UpgradesCore.HAND_SIZE = 3
-- Every this many waves' kills owe each player HANDS_PER_POD hands, and the pod brings them, so a player picks them all
-- from it in a row (the user, 2026-12-11: two upgrades every five waves).
UpgradesCore.WAVES_PER_POD = 5
UpgradesCore.HANDS_PER_POD = 2
-- A squad taking its time is owed them sooner: after this many game seconds of waves since the last were owed, with no
-- pod out or owed, no boss and no rest, whichever comes first (Balance.md section 9, "The boss at any wave").
UpgradesCore.POD_EVERY_SECONDS = 120
-- A card adds this many times its upgrade's Value (2.5), and its MaxLevel is as many times fewer (Data/Upgrades, by
-- hand): the run's cards add up to what a hand every wave did, so every boss and gun step measured against them stands
-- (Balance.md section 9).
UpgradesCore.PICK_SCALE = UpgradesCore.WAVES_PER_POD / UpgradesCore.HANDS_PER_POD
-- Game seconds of the pod: from its call to its landing (its floor warning) and from its landing to its doors open (the
-- first pick taken).
UpgradesCore.POD_FALL_SECONDS = 2.6
UpgradesCore.POD_OPEN_SECONDS = 2.2
-- Its heat (HotSeconds): a pick while it is hot is every card one rarity higher (the rush into the crowd is
-- the gamble). It lasts the run in plus a hand's read and pick for each hand it brings, 11 s for a pod's usual two, so
-- a pod held back (a boss, an event) with more is as fair; counted to POD_MOST_HANDS at most.
UpgradesCore.POD_HOT_BASE_SECONDS = 3
UpgradesCore.POD_HOT_HAND_SECONDS = 4
UpgradesCore.POD_MOST_HANDS = 12
-- Game seconds it stays down cooled past its longest heat before the rest is picked for whoever has not.
UpgradesCore.POD_COOL_SECONDS = 25
-- Seconds after the last hand is picked before it takes off, so the last card's flight is seen.
UpgradesCore.POD_LEAVE_SECONDS = 1.6
-- Studs (flat, from its middle) a player picks from: a little past its prompts' own reach (upgradePodShow's
-- PROMPT_REACH, 17.5 out at most), so a press at their edge is never refused.
UpgradesCore.POD_REACH = 18
-- Studs across its foot: the nav grid's wall and the floor that must be clear to land on.
UpgradesCore.POD_RADIUS = 5
-- Its dome: raised as its power comes on (game seconds after it lands), DOME_RADIUS studs round its middle, so every
-- player picking at its open ramps (12.5 studs out) and their third-person camera (12.5 studs behind) fit inside with
-- a clear view of the cards. No monster comes in, and nobody inside is hurt or hurts anything outside
-- (GlobalShared/Utils/domes): a pick costs fight time, never health.
UpgradesCore.POD_DOME_SECONDS = 1.35
UpgradesCore.POD_DOME_RADIUS = 28
-- Gold the first redeal of a hand costs; each one after costs this much more.
UpgradesCore.REROLL_PRICE = 50
-- Armor never takes off more than this share of a blow.
UpgradesCore.MAX_ARMOR = 0.6
-- Lifesteal heals for this many kills a second at most, whatever each heals: an ultimate's 25 at once gave the whole bar
-- back, and a run through the crowd at wave 29 healed all it lost (Balance.md section 9). Its two descriptions
-- (Data/Upgrades/Lifesteal, Data/Relics/Leech) say the number: change them together.
UpgradesCore.LIFESTEAL_KILLS = 2
-- Discount never takes off more than this share of an ability's price.
UpgradesCore.MAX_DISCOUNT = 0.5
-- Speed never adds more than this share to the walk (22 to 30.8 studs a second): the boss warnings are measured
-- against a 22 stud/s player, and the fastest enemy already runs 20.
UpgradesCore.MAX_SPEED = 0.4

-- A rarer card is the same upgrade with more of it. The rarity is rolled for each card as it is dealt.
UpgradesCore.MULTIPLIERS = table.freeze({
	[ERarities.Common] = 1,
	[ERarities.Uncommon] = 1.1,
	[ERarities.Rare] = 1.25,
	[ERarities.Epic] = 1.5,
	[ERarities.Legendary] = 2,
	[ERarities.Mythic] = 3,
})
local RARITY_WEIGHTS = table.freeze({
	{ Rarity = ERarities.Common, Weight = 450 },
	{ Rarity = ERarities.Uncommon, Weight = 250 },
	{ Rarity = ERarities.Rare, Weight = 150 },
	{ Rarity = ERarities.Epic, Weight = 100 },
	{ Rarity = ERarities.Legendary, Weight = 40 },
	{ Rarity = ERarities.Mythic, Weight = 10 },
})
local RARITY_WEIGHT_TOTAL = 0
for _, entry in RARITY_WEIGHTS do
	RARITY_WEIGHT_TOTAL += entry.Weight
end

-- What a card of `data` at `rarity` adds to its stat: PICK_SCALE of its Value (a potion's effects add the Value
-- itself).
function UpgradesCore.Amount(data: TData.TUpgrade, rarity: number): number
	return data.Value * UpgradesCore.PICK_SCALE * (UpgradesCore.MULTIPLIERS[rarity] or 1)
end

-- The card's line: its own amount, as the player reads it. A client passes its translation (UI/Translate's T), which
-- gets the line with its gap, before the amount goes in.
function UpgradesCore.Describe(data: TData.TUpgrade, rarity: number, translate: ((string) -> string)?): string
	local line = if translate then translate(data.Description) else data.Description
	local amount = math.floor(UpgradesCore.Amount(data, rarity) * data.PercentScale + 0.5)
	return (string.gsub(line, "{n}", tostring(amount)))
end

-- An ability's cooldown after Haste: divided, so it shortens less with each pick and never reaches 0.
function UpgradesCore.Cooldown(seconds: number, haste: number): number
	return seconds / (1 + haste)
end

-- An ability's gold price after Discount, in whole gold as the HUD shows it.
function UpgradesCore.Cost(gold: number, discount: number): number
	return math.floor(gold * (1 - math.min(discount, UpgradesCore.MAX_DISCOUNT)) + 0.5)
end

-- The charge an ultimate needs after Overcharge, in whole kills (TAbility.ChargeKills).
function UpgradesCore.ChargeKills(kills: number, overcharge: number): number
	return math.ceil(kills / (1 + overcharge))
end

-- What the body's walk is multiplied by after Speed.
function UpgradesCore.WalkScale(speed: number): number
	return 1 + math.min(speed, UpgradesCore.MAX_SPEED)
end

-- Gold the next redeal of a hand costs, after `rerolls` of it.
function UpgradesCore.RerollPrice(rerolls: number): number
	return UpgradesCore.REROLL_PRICE * (rerolls + 1)
end

-- A card's rarity in a hot pod: one higher, Mythic at most.
function UpgradesCore.Hot(rarity: number): number
	return math.min(rarity + 1, ERarities.Mythic)
end

-- Game seconds from its landing to its cooling for a player standing at it, for a pod bringing `hands` (the most any one
-- player has on it as it is called). Each player's own adds their walk to it (UpgradesService).
function UpgradesCore.HotSeconds(hands: number): number
	return UpgradesCore.POD_HOT_BASE_SECONDS
		+ UpgradesCore.POD_HOT_HAND_SECONDS * math.clamp(hands, 1, UpgradesCore.POD_MOST_HANDS)
end

-- The rarity a card is taken at, `podAge` game seconds after its pod landed, hot for its first `hotSeconds`.
function UpgradesCore.RarityAt(rarity: number, podAge: number, hotSeconds: number): number
	return if podAge < hotSeconds then UpgradesCore.Hot(rarity) else rarity
end

-- `roll` is in [0, 1).
function UpgradesCore.RollRarity(roll: number): number
	local pick = roll * RARITY_WEIGHT_TOTAL
	for _, entry in RARITY_WEIGHTS do
		pick -= entry.Weight
		if pick < 0 then return entry.Rarity end
	end

	return ERarities.Common
end

-- A hand of up to HAND_SIZE different upgrades for a player at `levels` (by upgrade id), fewer when fewer are left
-- under their MaxLevel and not switched off (SwitchesCore), and none when all are. `shown` is the hand a redeal replaces: its upgrades are not dealt
-- again while enough others are left. A first hand (no `shown`) always holds one the player already has, when there
-- is one to hold, so a hand is never three strangers.
function UpgradesCore.Deal(
	all: { TData.TUpgrade },
	levels: { [number]: number },
	shown: { TCard }?,
	random: Random
): { TCard }
	local pool: { TData.TUpgrade } = {}
	local held: { TData.TUpgrade } = {}
	for _, data in all do
		if (levels[data.Id] or 0) >= data.MaxLevel or not SwitchesCore.IsOn("Upgrades", data.Name) then continue end
		held[#held + 1] = data
		local wasShown = false
		if shown then
			for _, card in shown do
				if card.Id == data.Id then wasShown = true end
			end
		end
		if not wasShown then pool[#pool + 1] = data end
	end

	local count = math.min(UpgradesCore.HAND_SIZE, #held)
	if #pool < count then pool = held end

	local hand: { TCard } = table.create(count)
	local function take(index: number)
		local data = table.remove(pool, index) :: TData.TUpgrade
		-- Anywhere in the hand, so the kept one is not always the first card.
		table.insert(hand, random:NextInteger(1, #hand + 1), {
			Id = data.Id,
			Level = (levels[data.Id] or 0) + 1,
			Rarity = UpgradesCore.RollRarity(random:NextNumber()),
		})
	end

	if not shown then
		local owned = {}
		for index, data in pool do
			if (levels[data.Id] or 0) > 0 then owned[#owned + 1] = index end
		end
		if #owned > 0 then take(owned[random:NextInteger(1, #owned)]) end
	end

	while #hand < count do
		take(random:NextInteger(1, #pool))
	end

	return hand
end

return UpgradesCore
