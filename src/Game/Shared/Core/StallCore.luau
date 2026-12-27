-- The trader robot's stall at the rest after a boss (PlanMonetization.md section 8, StallService), both sides: where its
-- pieces stand, what its stands hold, what each good costs in run Gold at the rest's wave, the dice's climbing price,
-- what a relic sells for, and the Mythic Chest's three goods and their odds. Pure numbers and functions, so a client
-- prices and places everything from the few things the server sends.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local ChestsCore = require(ReplicatedStorage.Shared.Core.ChestsCore)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)

local StallCore = {}

StallCore.Tune = table.freeze({
	-- The rest lasts this long while the stall stands in it (RestCore.SECONDS without it).
	REST_SECONDS = 90,
	-- How many of each good one player may buy in a rest: every player sees the same stock and buys their own copies.
	STOCK = 2,
	-- Prices in waves of one player's Gold at the rest's wave (ChestsCore.WaveGold), rounded to PRICE_STEP: a relic by
	-- its rarity at a chest's price for it (a Wooden chest is 0.75 waves for a Common, a gamble at the same price), an
	-- upgrade card by its rarity, an ability by the charge. A relic's climbs past wave 40 as a chest's does
	-- (ChestsCore.RelicClimb): with one of the two left behind, everybody buys there.
	RELIC_WAVES = table.freeze({
		[ERarities.Common] = 0.75,
		[ERarities.Uncommon] = 1.1,
		[ERarities.Rare] = 1.65,
		[ERarities.Epic] = 3,
		[ERarities.Legendary] = 5.25,
		[ERarities.Mythic] = 8,
	}),
	CARD_WAVES = table.freeze({
		[ERarities.Common] = 1,
		[ERarities.Uncommon] = 1.2,
		[ERarities.Rare] = 1.5,
		[ERarities.Epic] = 2.2,
		[ERarities.Legendary] = 3.5,
		[ERarities.Mythic] = 6,
	}),
	ABILITY_WAVES = 1.5,
	PRICE_STEP = 5,
	-- The dice: DICE_WAVES waves for its first roll in a rest, DICE_CLIMB times the last for each after, DICE_ROLLS a
	-- rest at most (a saver gets a better counter, never a picked one).
	DICE_WAVES = 1,
	DICE_CLIMB = 2,
	DICE_ROLLS = 3,
	-- A relic sells for this share of its RELIC_WAVES, without the late climb, or one bought early would sell late for
	-- several times what it cost.
	SELL_SHARE = 0.5,
	-- The relics on the counter, by rarity (each a different relic).
	RELIC_ODDS = table.freeze({
		{ Rarity = ERarities.Common, Weight = 55 },
		{ Rarity = ERarities.Rare, Weight = 30 },
		{ Rarity = ERarities.Epic, Weight = 12 },
		{ Rarity = ERarities.Legendary, Weight = 3 },
	}) :: RelicsCore.TOdds,
	-- The stall's BUY prompt (F, a pad's L3), held HOLD seconds, is on the good the player looks nearest to of those within
	-- REACH studs of the body (flat, from the good's pad), or within LOOK_REACH when looked straight at: in first person nobody
	-- stands against the counter (the user's, 2026-12-23). The server allows LOOK_REACH and ASK_SLACK more. Goods on two
	-- counters stand over twice REACH apart (Layout, and each map's own Stall), so whoever is at one is never asked about
	-- another (the user's, 2026-12-22).
	REACH = 5.5,
	LOOK_REACH = 10,
	HOLD = 0.3,
	ASK_SLACK = 4,
	-- The Mythic Chest's prompt, held longer: it opens a purchase. Its reach is flat from its hole's middle, so it is
	-- pressed from the floor round the hole (half 8.4 wide), never only from over it.
	CHEST_REACH = 13,
	CHEST_HOLD = 0.6,
	-- The sell corner's ring: standing within SELL_RING studs of its middle, the squad screen's relics sell (the
	-- user's, 2026-12-18: wider than its first 3.2).
	SELL_RING = 4.8,
	-- A relic sold (both sides' one timeline, from the sale): thrown into the hopper over SELL_THROW, chewed down into
	-- the rollers over SELL_SHRED, then its Gold poured out of the chute over SELL_POUR. The shredder's sound
	-- (Sounds.Stall.Shredder, on GOOBER's Sad) bites at the landing and spits Gold about SELL_SHRED after it.
	SELL_THROW = 0.9,
	SELL_SHRED = 0.7,
	SELL_POUR = 0.55,
})

local Tune = StallCore.Tune

-- The stands, by their number on the wire.
StallCore.EStands = table.freeze({
	Relics = 1,
	Cards = 2,
	Abilities = 3,
	Potions = 4,
})
StallCore.RELICS = 6
StallCore.CARDS = 4
StallCore.ABILITIES = 4
StallCore.POTIONS = 4
-- Each stand's pads, in order: the counter's middle pad is the dice's, three relics either side of it; the potion
-- table's first is its front one, then round by its left.
StallCore.PADS = table.freeze({ 7, 4, 4, 4 })
-- A table's potion is free, one a player a rest, and lasts until the next stall: all of this rarity.
StallCore.POTION_RARITY = ERarities.Common
StallCore.DICE_PAD = 4

StallCore.PRODUCT = EProducts.MythicChest
-- The prompts' names (PromptController draws them).
StallCore.PROMPT = "StallGood"
StallCore.DICE_PROMPT = "StallDice"
StallCore.CHEST_PROMPT = "StallChest"

-- The stall's pieces, by their names in a map's Stall folder (ServerStorage.Maps.<Map>.Stall: the user places each by
-- hand, its pivot its foot's middle, its front along the pivot's LookVector) and the order the wire carries them in.
-- SellRing is optional: the floor ring a player stands in to sell, RING_OUT in front of the shredder without one.
StallCore.PIECES = table.freeze({
	"TraderRobot",
	"Counter",
	"CardStand",
	"AbilityStand",
	"Shredder",
	"MythicChest",
	"ChestHole",
	"SellRing",
	"PotionTable",
})
StallCore.EPieces = table.freeze({
	TraderRobot = 1,
	Counter = 2,
	CardStand = 3,
	AbilityStand = 4,
	Shredder = 5,
	MythicChest = 6,
	ChestHole = 7,
	SellRing = 8,
	PotionTable = 9,
})

-- Where everything stands on a map without a Stall folder, in studs on the stall's own frame (its middle on the floor,
-- its front toward the horseshoe's opening, where the squad comes from; x right, z toward its back), after the user's
-- layout (Assets/models/TraderRobot/concepts/round4/layout) and the models' sizes: the counter across the back with
-- the robot hovering behind it, the card stand to the left of a player facing it and the ability stand to the right,
-- each splaying about 15 degrees out and clear of the counter's front corner, the potion table on the middle line
-- between them (every two counters' goods over 11 studs apart: Tune.REACH); the Mythic Chest behind the robot facing away, its contrary; the shredder out past the opening on the
-- middle line, in line with the robot and facing it (the user's, on Fossil Dig, 2026-12-18).
StallCore.Layout = table.freeze({
	COUNTER = Vector3.new(0, 0, 6),
	CARDS = Vector3.new(20.75, 0, -2),
	ABILITIES = Vector3.new(-20.75, 0, -2),
	POTIONS = Vector3.new(0, 0, -6.75),
	-- The way each side stand's front faces.
	CARDS_FACE = Vector3.new(-0.966, 0, -0.259),
	ABILITIES_FACE = Vector3.new(0.966, 0, -0.259),
	ROBOT = Vector3.new(0, 3, 11.5),
	-- Far enough back that the chest's spread wings (19 studs across) clear the robot's back.
	CHEST = Vector3.new(0, 3, 21.5),
	HOLE = Vector3.new(0, 0, 21.5),
	-- The shredder well out past the opening (the user's, 2026-12-18: further from the stands).
	SHREDDER = Vector3.new(0, 0, -29),
	-- The sell ring's middle this far in front of the shredder's (its edge just past the chute's tray); on the
	-- shredder's own frame, where a relic is dropped
	-- into its hopper and where its Gold comes out (the model's points).
	RING_OUT = 7.8,
	DROP_IN = Vector3.new(0, 4.82, 0),
	COINS_OUT = Vector3.new(0, 0.57, -2.75),
	-- A stand's pads: PITCH apart along it, their goods at GOOD over its middle line (a stand's own frame: up, and
	-- toward its back), their price tags at TAG toward its front (the models' tag hinges).
	PITCH = 3,
	GOOD = Vector3.new(0, 3.1, 0.25),
	TAG = Vector3.new(0, 3.05, -2.04),
	-- The potion table's pads: their goods this far out from its middle, each facing out its own side, this high.
	TABLE_OUT = 1.65,
	TABLE_TOP = 2.25,
	-- The stands' sizes (the models'): long, high, deep.
	COUNTER_SIZE = Vector3.new(23.3, 3.46, 4.3),
	STAND_SIZE = Vector3.new(14.3, 3.46, 4.3),
	TABLE_SIZE = Vector3.new(6.6, 2.6, 6.6),
	SHREDDER_SIZE = Vector3.new(4.7, 4.2, 5.1),
	-- The floor the stall needs: the horseshoe, the robot and the chest in one box, and the shredder's corner apart.
	BODY_MIDDLE = Vector3.new(0, 0, 6),
	BODY_SIZE = Vector3.new(51, 9, 33),
	CORNER_MIDDLE = Vector3.new(0, 0, -24),
	CORNER_SIZE = Vector3.new(10, 5, 16),
})
local Layout = StallCore.Layout

-- Every piece's frame (StallCore.PIECES' order) for a stall standing at `frame` (its middle on the floor, its front
-- toward the opening) on a map that places none.
function StallCore.PiecesAt(frame: CFrame): { CFrame }
	local function facing(offset: Vector3, toward: Vector3): CFrame
		local at = frame:PointToWorldSpace(offset)
		local look = frame:PointToWorldSpace(toward)
		return CFrame.lookAt(at, Vector3.new(look.X, at.Y, look.Z))
	end
	local function along(offset: Vector3, way: Vector3): CFrame
		return facing(offset, offset + way)
	end
	local shredder = facing(Layout.SHREDDER, Layout.COUNTER)
	return {
		frame * CFrame.new(Layout.ROBOT),
		frame * CFrame.new(Layout.COUNTER),
		along(Layout.CARDS, Layout.CARDS_FACE),
		along(Layout.ABILITIES, Layout.ABILITIES_FACE),
		shredder,
		frame * CFrame.new(Layout.CHEST) * CFrame.Angles(0, math.pi, 0),
		frame * CFrame.new(Layout.HOLE),
		shredder * CFrame.new(0, 0, -Layout.RING_OUT),
		frame * CFrame.new(Layout.POTIONS),
	}
end

-- A stand's frame among `pieces`: the counter, the card stand, the ability stand or the potion table.
function StallCore.StandFrame(pieces: { CFrame }, stand: number): CFrame
	local EPieces = StallCore.EPieces
	if stand == StallCore.EStands.Relics then return pieces[EPieces.Counter] end
	if stand == StallCore.EStands.Potions then return pieces[EPieces.PotionTable] end
	return if stand == StallCore.EStands.Cards then pieces[EPieces.CardStand] else pieces[EPieces.AbilityStand]
end

-- Which way pad `pad` of `stand` faces on the stand's own frame: the stand's front, or its own side of the table.
function StallCore.PadTurn(stand: number, pad: number): CFrame
	if stand ~= StallCore.EStands.Potions then return CFrame.identity end
	return CFrame.Angles(0, (pad - 1) * math.pi / 2, 0)
end

-- Where pad `pad` of `stand`'s good stands (its foot on the deck, facing out), on the stand's own frame: pad 1 at its -X
-- end (a player's right as they face it), as the models number their pads and tags; the table's round it.
function StallCore.PadFrame(stand: number, pad: number): CFrame
	if stand == StallCore.EStands.Potions then
		return StallCore.PadTurn(stand, pad) * CFrame.new(0, Layout.TABLE_TOP, -Layout.TABLE_OUT)
	end
	local along = Layout.PITCH * (pad - (StallCore.PADS[stand] + 1) / 2)
	return CFrame.new(along, Layout.GOOD.Y, Layout.GOOD.Z)
end

function StallCore.GoodAt(pieces: { CFrame }, stand: number, pad: number): Vector3
	return (StallCore.StandFrame(pieces, stand) * StallCore.PadFrame(stand, pad)).Position
end

-- The counter's pad a relic `index` (1 to RELICS) stands on: three either side of the dice.
function StallCore.RelicPad(index: number): number
	return if index < StallCore.DICE_PAD then index else index + 1
end

-- The relic index on the counter's pad `pad`, nil for the dice's.
function StallCore.RelicIndex(pad: number): number?
	if pad == StallCore.DICE_PAD then return nil end
	return if pad < StallCore.DICE_PAD then pad else pad - 1
end

local function priced(round: number, waves: number): number
	local price = ChestsCore.WaveGold(round) * waves
	return math.max(math.floor(price / Tune.PRICE_STEP + 0.5) * Tune.PRICE_STEP, Tune.PRICE_STEP)
end

function StallCore.RelicPrice(round: number, relic: TData.TRelic): number
	local waves = Tune.RELIC_WAVES[relic.Rarity] or Tune.RELIC_WAVES[ERarities.Common]
	return priced(round, waves * ChestsCore.RelicClimb(round))
end

function StallCore.CardPrice(round: number, rarity: number): number
	return priced(round, Tune.CARD_WAVES[rarity] or Tune.CARD_WAVES[ERarities.Common])
end

function StallCore.AbilityPrice(round: number): number
	return priced(round, Tune.ABILITY_WAVES)
end

-- The dice's next roll after `rolls` this rest, nil once they are spent.
function StallCore.DicePrice(round: number, rolls: number): number?
	if rolls >= Tune.DICE_ROLLS then return nil end
	return priced(round, Tune.DICE_WAVES * Tune.DICE_CLIMB ^ rolls)
end

-- What a copy of `relic` sells for at the rest of wave `round`.
function StallCore.SellPrice(round: number, relic: TData.TRelic): number
	return priced(round, (Tune.RELIC_WAVES[relic.Rarity] or 1) * Tune.SELL_SHARE)
end

-- The abilities the stall may sell: every class's own (never an ultimate), of classes players can have.
StallCore.ABILITIES_SOLD = (function(): { TData.TAbility }
	local list = {}
	for _, class in DataCore.Classes.All do
		for _, ability in class.Abilities do
			table.insert(list, ability)
		end
	end
	return table.freeze(list)
end)()

-- ============================== The potion table

-- What spawns the most: a recipe of rarer types is worth more (Balance.md section 19).
local COMMON_SHARDS = table.freeze({ [EShardsIds.Basic] = true, [EShardsIds.Fast] = true } :: { [number]: true })

-- The potions one table may hold together, so nobody's free pick is simply the best one: those of one common type and
-- one rarer, and those of two rarer. Never the bosses' (better on purpose, and they bring Gold).
StallCore.POTION_POOLS = (function(): { { TData.TPotion } }
	local pools: { { TData.TPotion } } = { {}, {} }
	for _, potion in DataCore.Potions.All do
		local common, isBoss = 0, false
		for _, shard in potion.Shards do
			if COMMON_SHARDS[shard] then
				common += 1
			end
			if shard == EShardsIds.Boss then isBoss = true end
		end
		if isBoss or common > 1 then continue end
		table.insert(pools[if common == 1 then 1 else 2], potion)
	end
	for _, pool in pools do
		assert(#pool >= StallCore.POTIONS, "[StallCore] too few potions for a table")
		table.freeze(pool)
	end
	return table.freeze(pools)
end)()

-- The potions' places in a player's bought list, after everything else's.
StallCore.POTION_SLOTS = StallCore.RELICS + StallCore.CARDS + StallCore.ABILITIES

-- Whether the player whose `bought` list this is has had their potion off this stall's table.
function StallCore.HasDrunk(bought: { number }): boolean
	for pad = 1, StallCore.POTIONS do
		if (bought[StallCore.POTION_SLOTS + pad] or 0) > 0 then return true end
	end
	return false
end

function StallCore.PotionEffects(potion: TData.TPotion): { PotionsCore.TEffect }
	return PotionsCore.Effects(potion, StallCore.POTION_RARITY)
end

-- ============================== The Mythic Chest

-- Its three goods, their odds lettered under its price on the stall: the first a relic of EPIC_ODDS (at least one
-- Epic or better), each other a one-use ability ABILITY_SHARE of the time (its charge; a relic when the slot is full)
-- and else a relic of GOOD_ODDS. Never a Common: none of them is a dud.
StallCore.Chest = table.freeze({
	GOODS = 3,
	ABILITY_SHARE = 0.35,
	EPIC_ODDS = table.freeze({
		{ Rarity = ERarities.Epic, Weight = 75 },
		{ Rarity = ERarities.Legendary, Weight = 25 },
	}) :: RelicsCore.TOdds,
	GOOD_ODDS = table.freeze({
		{ Rarity = ERarities.Rare, Weight = 60 },
		{ Rarity = ERarities.Epic, Weight = 30 },
		{ Rarity = ERarities.Legendary, Weight = 10 },
	}) :: RelicsCore.TOdds,
	-- Bought, it plays its own clips (Animations.md 66) on both sides' clocks: a backflip that sets off GO seconds in
	-- (its Take's Go), FLY seconds on its way, a BRAKE over its buyer, then its Open, which pops POP seconds in; its
	-- goods are spat out of its mouth one at a time, the first SPIT_AT after the pop, SPIT_GAP apart, each SPIT into
	-- its Spit (the clip's event). It hangs AHEAD studs before its buyer, its foot HOVER over their root, facing them;
	-- its mouth MOUTH over its foot.
	GO = 0.67,
	FLY = 1.1,
	BRAKE = 0.9,
	POP = 2.0,
	SPIT_AT = 0.9,
	SPIT_GAP = 0.7,
	SPIT = 0.1,
	AHEAD = 9,
	HOVER = 0.5,
	MOUTH = 3.5,
	-- It pays as it pops: GOLD_WAVES waves of the rest's Gold (ChestsCore.WaveGold), poured out of its mouth, and GEMS
	-- Gems (granted with the receipt: what Robux paid for is saved with it), thrown up out of it.
	GOLD_WAVES = 4,
	GEMS = 250,
})

-- Seconds from the chest's purchase to its `index`th good coming out of its mouth (the server's grant, the client's
-- Spit).
function StallCore.ChestGoodAt(index: number): number
	local chest = StallCore.Chest
	return chest.GO + chest.FLY + chest.BRAKE + chest.POP + chest.SPIT_AT + (index - 1) * chest.SPIT_GAP + chest.SPIT
end

-- Seconds from the chest's purchase to its pop, when it pays its Gold and Gems.
function StallCore.ChestPayAt(): number
	local chest = StallCore.Chest
	return chest.GO + chest.FLY + chest.BRAKE + chest.POP
end

-- The Gold the chest pours at the rest of wave `round`.
function StallCore.ChestGold(round: number): number
	return priced(round, StallCore.Chest.GOLD_WAVES)
end

-- `look` laid flat, as a unit (`fallback`'s when it is straight up or down, then the x axis).
function StallCore.FlatWay(look: Vector3, fallback: Vector3?): Vector3
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 1e-3 then return flat.Unit end
	if fallback then return StallCore.FlatWay(fallback) end
	return Vector3.xAxis
end

-- Where the bought chest hangs for a buyer whose root stands at `root`, toward the flat `way` they look (their camera's:
-- the chest is shown to them, wherever their body faces): its pivot (its foot's middle) AHEAD studs out that way and
-- HOVER over their root, facing them. Both sides place it so: the client draws it, the server brings its goods out of
-- its mouth (MOUTH over the pivot).
function StallCore.ChestHang(root: Vector3, way: Vector3): CFrame
	local chest = StallCore.Chest
	local at = root + way * chest.AHEAD + Vector3.yAxis * chest.HOVER
	return CFrame.lookAt(at, Vector3.new(root.X, at.Y, root.Z))
end

-- Each rarity's name by its number, for the odds' words.
local RARITY_NAMES: { [number]: string } = {}
for name, value in ERarities :: { [string]: number } do
	RARITY_NAMES[value] = name
end

-- Each good's chances in words, for the odds shown before it is bought: (what, its chance in percent). An ability's is
-- what is rolled; with the slot full it is a relic instead.
function StallCore.ChestOdds(): { { Name: string, Percent: number } }
	local chest = StallCore.Chest
	local relicShare = 1 - chest.ABILITY_SHARE
	local function total(odds: RelicsCore.TOdds): number
		local sum = 0
		for _, entry in odds do
			sum += entry.Weight
		end
		return sum
	end
	-- Of the three goods: one of EPIC_ODDS, two that are each a relic of GOOD_ODDS or an ability.
	local byRarity: { [number]: number } = {}
	local epicTotal = total(chest.EPIC_ODDS)
	for _, entry in chest.EPIC_ODDS do
		byRarity[entry.Rarity] = (byRarity[entry.Rarity] or 0) + entry.Weight / epicTotal
	end
	local goodTotal = total(chest.GOOD_ODDS)
	for _, entry in chest.GOOD_ODDS do
		byRarity[entry.Rarity] = (byRarity[entry.Rarity] or 0)
			+ (chest.GOODS - 1) * relicShare * entry.Weight / goodTotal
	end
	local list = {}
	for rarity = ERarities.Rare, ERarities.Mythic do
		local share = byRarity[rarity]
		if not share then continue end
		table.insert(list, {
			Name = `{RARITY_NAMES[rarity]} relic`,
			Percent = math.floor(share / chest.GOODS * 1000 + 0.5) / 10,
		})
	end
	table.insert(list, {
		Name = "One-use ability",
		Percent = math.floor((chest.GOODS - 1) * chest.ABILITY_SHARE / chest.GOODS * 1000 + 0.5) / 10,
	})
	return list
end

return table.freeze(StallCore)
