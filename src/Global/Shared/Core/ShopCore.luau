-- The shop's catalog and its rules, the same on both sides (ShopService grants, ShopController shows): every offer,
-- what it holds and costs, and what the passes add. A pass or a bundle is kept in the profile by its Name
-- (TProfile.Entitlements), whether it was bought here, on the game's page, or given.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local BoxesCore = require(ReplicatedStorage.GlobalShared.Core.BoxesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local EGamePasses = require(ReplicatedStorage.Types.Enums.EGamePasses)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- One thing an offer gives: a prize (PrizesCore). Spins and brews are paid random items: where they are restricted each
-- is paid as RANDOM_ITEM_GEMS instead. A class's bundle gives the class, which is bought with Gems as well (TClass.Price).
export type TContent = PrizesCore.TPrize

-- Market: a black market weapon, on no card of the shop (ShopCore.GIFTS).
export type TSection = "Featured" | "Bundles" | "Gems" | "Snacks" | "Passes" | "Market"

export type TOffer = {
	Name: string,
	Section: TSection,
	-- The words on its card, his two lines for a class bundle (the second in the accent).
	Title: string,
	Subtitle: string?,
	-- What the store page and the pass's row say.
	Description: string,
	Robux: number,
	-- A developer product to buy it for oneself, 0 for a pass.
	ProductId: number,
	-- A game pass, 0 for a product. Owned for good once bought. An offer with both (the Starter Pack) is sold by its
	-- product and held as a pass is; its old pass, off sale, still counts for whoever bought it.
	GamePassId: number,
	-- The developer product that buys it for somebody else.
	GiftProductId: number,
	Contents: { TContent },
	-- The class a class bundle is themed on (its show, its receipt), which its Contents give as well.
	Class: number?,
	-- A paid random item (the daily spins): never offered where PolicyService restricts them.
	IsRandomItem: boolean?,
	-- Bought for oneself, it is granted by the service it belongs to (EquipmentService, EmotesService,
	-- BlackMarketService), which shows it opening on its own screen; ShopService grants only its gift.
	HasOwnGrant: boolean?,
}

local ShopCore = {}

-- What VIP adds to the Gems and the XP a run pays, on top of what DOUBLE GEMS and DOUBLE XP make of them.
ShopCore.VIP_GEMS = 0.2
ShopCore.VIP_XP = 0.2
-- What each Roblox friend playing in the same run adds to the Gems it pays (the lobby's queue shows it beforehand).
ShopCore.FRIEND_GEMS = 0.1
-- How many times as likely the Luck pass makes a lucky spin prize (SpinsCore), a lucky potion rarity (PotionsCore) and
-- each piece a boss drops (EquipmentDropsService).
ShopCore.LUCK = 2
-- The Gems a spin or a brew in a bundle is paid as where paid random items are restricted, and what it counts for in
-- a bundle's worth. The level rewards' premium row pays the same (LevelRewardsCore).
ShopCore.RANDOM_ITEM_GEMS = 150
-- The passes a Roblox free trial unlocks for the session it lasts (GlobalServer/Utils/passTrials), never saved. Only a pass
-- whose benefit is read live belongs here; any other pass's trial gives nothing, so keep it off on Roblox.
ShopCore.TRIALS = table.freeze({
	Colors = true,
} :: { [string]: boolean })

-- Whether offers not made on Roblox yet (their ids 0) are on show: never to players, but to us in Studio and in the test
-- copies, so one can be looked at before its pass exists (a purchase of it does nothing).
ShopCore.SHOWS_UNMADE = RunService:IsStudio() or EPlaceIds.IsTest

-- The offer sold for a few days a player (TProfile.StarterEndsAt), counted from the first lobby after their first match:
-- before it they cannot tell what is in it, so it is on show with no deadline (the lobby's badge has its price). A deadline shown is a real one: past it the shop, its card, its gift and the
-- lobby's badge (StarterPackController) are all gone.
ShopCore.STARTER = "StarterPack"
ShopCore.STARTER_SECONDS = 5 * 86400

-- What the lobby's badge offers once the Starter Pack is held or over, one a day (ShopCore.BundleOn).
ShopCore.BADGE_BUNDLES = table.freeze({
	"WitchBundle",
	"MinotaurBundle",
	"SharkLauncher",
	"BogMonsterBundle",
	"LichBundle",
	"ArsenalBundle",
	"GargoyleBundle",
})

local gems = PrizesCore.Gems
local class = PrizesCore.Class
local piece = PrizesCore.Equipment
local cosmetic = PrizesCore.Cosmetic
local spins = PrizesCore.Spins
local brews = PrizesCore.Brews
local outfitSlots = PrizesCore.OutfitSlots
local emoteSlots = PrizesCore.EmoteSlots

-- A gun the shop sells: never one kept for another way of getting it.
local function gun(name: string, isEquipped: boolean?): TContent
	local data = LoadoutCore.ByName[name]
	assert(data, `ShopCore: no gun named {name}`)
	assert(not data.IsDailyPrize, `ShopCore: {name} is the daily rewards' prize`)
	assert(not data.IsPlus, `ShopCore: {name} is Roblox Plus members' own`)
	assert(not data.IsFreeReward, `ShopCore: {name} is the free rewards' prize`)
	assert(not data.Achievement, `ShopCore: {name} is an achievement's prize`)
	return PrizesCore.Gun(name, nil, isEquipped)
end

local function pass(
	name: string,
	title: string,
	robux: number,
	description: string,
	isRandom: boolean?,
	contents: { TContent }?
): TOffer
	return {
		Name = name,
		Section = "Passes",
		Title = title,
		Description = description,
		Robux = robux,
		ProductId = 0,
		GamePassId = (EGamePasses :: any)[name],
		GiftProductId = (EProducts :: any)[`Gift{name}`],
		Contents = contents or {},
		IsRandomItem = isRandom,
	}
end

-- One more slot of something that holds only so many, bought again for each.
local function slot(name: string, title: string, robux: number, description: string, content: TContent): TOffer
	return {
		Name = name,
		Section = "Passes",
		Title = title,
		Description = description,
		Robux = robux,
		ProductId = (EProducts :: any)[name],
		GamePassId = 0,
		GiftProductId = (EProducts :: any)[`Gift{name}`],
		Contents = { content },
		HasOwnGrant = true,
	}
end

local function commas(value: number): string
	local text = tostring(math.floor(value))
	while true do
		local next, count = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
		text = next
		if count == 0 then return text end
	end
end

-- The smallest Gem pack, and the Gems a Robux buys in it: what a bundle's saving and a pack's bonus are measured against.
local SMALL_PACK_GEMS = 2500
local SMALL_PACK_ROBUX = 99
local BASE_GEMS_PER_ROBUX = SMALL_PACK_GEMS / SMALL_PACK_ROBUX

local function gemPack(name: string, amount: number, robux: number): TOffer
	return {
		Name = name,
		Section = "Gems",
		Title = `{commas(amount)} GEMS`,
		Description = `{commas(amount)} Gems to spend in the lobby on guns, abilities and more.`,
		Robux = robux,
		ProductId = (EProducts :: any)[name],
		GamePassId = 0,
		GiftProductId = (EProducts :: any)[`Gift{name}`],
		Contents = { gems(amount) },
	}
end

-- The smallest pack of BOX SNACKS, what the others' bonus is measured against.
local SMALL_PACK_SNACKS = 3
local SMALL_SNACKS_ROBUX = 99

-- A paid random item: what a snack opens is drawn (BoxesCore).
local function snackPack(count: number, robux: number): TOffer
	local name = `Snacks{count}`
	return {
		Name = name,
		Section = "Snacks",
		Title = `{count} BOX SNACKS`,
		Description = `{count} Box Snacks. Each one opens any cosmetic box.`,
		Robux = robux,
		ProductId = (EProducts :: any)[name],
		GamePassId = 0,
		GiftProductId = (EProducts :: any)[`Gift{name}`],
		Contents = { PrizesCore.Snacks(count) },
		IsRandomItem = true,
	}
end

-- In the order the screen shows them, section by section.
ShopCore.OFFERS = table.freeze({
	-- The store's exclusive weapon (PlanWeapons.md section 5), on a card of its own over the class bundles: the Shark
	-- Launcher and 5,000 Gems (the user's, 2026-12-08).
	{
		Name = "SharkLauncher",
		Section = "Featured",
		Title = "SHARK",
		Subtitle = "LAUNCHER",
		Description = "Grants the following:\n- Shark Launcher\n- Riptide title\n- 5,000 Gems",
		Robux = 799,
		ProductId = 0,
		GamePassId = EGamePasses.SharkLauncher,
		GiftProductId = EProducts.GiftSharkLauncher,
		Contents = { gun("Shark Launcher"), gems(5000) },
	},
	-- A monster's bundle (PlanEquipment.md section 6): its class, its weapon, its accessory, its movement (the look seen
	-- the most, which only the bundle gives: PlanCosmetics.md section 8) and about 2,000 Gems; the Lich's its aura as
	-- well. The class is also bought with Gems, and the bundle gives it too (the user's, 2026-12-09).
	{
		Name = "MinotaurBundle",
		Section = "Featured",
		Title = "MINOTAUR",
		Subtitle = "BUNDLE",
		Description = "Grants the following:\n- Minotaur class\n- Double Axe\n- Trophy Belt\n- Stampede\n- Warlord title\n- 2,000 Gems",
		Robux = 849,
		ProductId = 0,
		GamePassId = EGamePasses.MinotaurBundle,
		GiftProductId = EProducts.GiftMinotaurBundle,
		Class = EClassesIds.Minotaur,
		Contents = {
			class(EClassesIds.Minotaur),
			gun("Double Axe"),
			piece("Trophy Belt"),
			cosmetic("Stampede"),
			gems(2000),
		},
	},
	-- The Dragon's: its class is the level 250 prize as well, sold for nothing else (the user's, 2026-12-31). Its pass and the Slime's
	-- are made, off sale until the publish that has them (PlanEquipment.md section 6).
	{
		Name = "DragonBundle",
		Section = "Featured",
		Title = "DRAGON",
		Subtitle = "BUNDLE",
		Description = "Grants the following:\n- Dragon class\n- Dragon Claw\n- Dragon's Hoard\n- Dragon Flight\n- Dragon Ride\n- Firestarter title\n- 2,000 Gems",
		Robux = 999,
		ProductId = 0,
		GamePassId = EGamePasses.DragonBundle,
		GiftProductId = EProducts.GiftDragonBundle,
		Class = EClassesIds.Dragon,
		Contents = {
			class(EClassesIds.Dragon),
			gun("Dragon Claw"),
			piece("Dragon's Hoard"),
			cosmetic("Dragon Flight"),
			cosmetic("Dragon Ride"),
			gems(2000),
		},
	},
	{
		Name = "LichBundle",
		Section = "Featured",
		Title = "LICH",
		Subtitle = "BUNDLE",
		Description = "Grants the following:\n- Lich class\n- Skull Staff\n- Phylactery\n- Glide\n- Lich Aura\n- Deathless title\n- 2,000 Gems",
		Robux = 899,
		ProductId = 0,
		GamePassId = EGamePasses.LichBundle,
		GiftProductId = EProducts.GiftLichBundle,
		Class = EClassesIds.Lich,
		Contents = {
			class(EClassesIds.Lich),
			gun("Skull Staff"),
			piece("Phylactery"),
			cosmetic("Glide"),
			cosmetic("Lich Aura"),
			gems(2000),
		},
	},
	-- The Gargoyle's (PlanEquipment.md section 6): its accessory is still open; its price is a step under the Minotaur's, as
	-- an Epic class. tools/shop/create_bundles.py makes a bundle's pass and gift from what stands here, and it is hidden
	-- until its ids are in.
	{
		Name = "GargoyleBundle",
		Section = "Featured",
		Title = "GARGOYLE",
		Subtitle = "BUNDLE",
		Description = "Grants the following:\n- Gargoyle class\n- Boulder\n- Stone Wings\n- Gargoyle Flight\n- Stoneheart title\n- 2,000 Gems",
		Robux = 799,
		ProductId = 0,
		GamePassId = EGamePasses.GargoyleBundle,
		GiftProductId = EProducts.GiftGargoyleBundle,
		Class = EClassesIds.Gargoyle,
		Contents = {
			class(EClassesIds.Gargoyle),
			gun("Boulder"),
			cosmetic("Stone Wings"),
			cosmetic("Gargoyle Flight"),
			gems(2000),
		},
	},
	-- The Mandrake's, as the Gargoyle's: its accessory is still open and its ids are made the same way. Its price
	-- stands between the Witch's and the Gargoyle's, as its class and its gun do (the user's, 2026-12-16).
	{
		Name = "BogMonsterBundle",
		Section = "Featured",
		Title = "MANDRAKE",
		Subtitle = "BUNDLE",
		Description = "Grants the following:\n- Mandrake class\n- Frog Launcher\n- Toad Ride\n- Swamp King title\n- 2,000 Gems",
		Robux = 649,
		ProductId = 0,
		GamePassId = EGamePasses.BogMonsterBundle,
		GiftProductId = EProducts.GiftBogMonsterBundle,
		Class = EClassesIds.BogMonster,
		Contents = {
			class(EClassesIds.BogMonster),
			gun("Frog Launcher"),
			cosmetic("Toad Ride"),
			gems(2000),
		},
	},
	-- The Witch's: the only way to the Potion Flask and Broom Ride, as every class bundle is to its own. 399 (499 until
	-- 2026-12-22, the user's): its class and gun are the cheapest, and every bundle gives the same Gems (Balance.md 18).
	{
		Name = "WitchBundle",
		Section = "Featured",
		Title = "WITCH",
		Subtitle = "BUNDLE",
		Description = "Grants the following:\n- Witch class\n- Potion Flask\n- Broom Ride\n- Hexmaster title\n- 2,000 Gems",
		Robux = 399,
		ProductId = 0,
		GamePassId = EGamePasses.WitchBundle,
		GiftProductId = EProducts.GiftWitchBundle,
		Class = EClassesIds.Witch,
		Contents = {
			class(EClassesIds.Witch),
			gun("Potion Flask"),
			cosmetic("Broom Ride"),
			gems(2000),
		},
	},
	-- The Slime's: the cheap one, so no movement in it (the user's, 2026-12-31), and the Gems every bundle gives. 199: what it
	-- gives is worth 222 Robux of Gems, and at 249 it asked more than that with no ride of its own (Balance.md 18).
	{
		Name = "SlimeBundle",
		Section = "Featured",
		Title = "SLIME",
		Subtitle = "BUNDLE",
		Description = "Grants the following:\n- Slime class\n- Slime Blaster\n- Splatmaster title\n- 2,000 Gems",
		Robux = 199,
		ProductId = 0,
		GamePassId = EGamePasses.SlimeBundle,
		GiftProductId = EProducts.GiftSlimeBundle,
		Class = EClassesIds.Slime,
		Contents = {
			class(EClassesIds.Slime),
			gun("Slime Blaster"),
			gems(2000),
		},
	},
	-- The way in, once (the user's, 2026-12-09 and 21): a head start across the game and nothing a bundle sells, so no
	-- bundle loses to it. The lobby's tutorial has given a tier 1 gun, so this one is a later tier's and the one every
	-- player knows, its accessory is its own and worn from the next run's first wave (both put on as it is bought), the
	-- Gems are the first class's, and spins, brews and an outfit slot send the player into the other screens. Bought
	-- before 2026-12-21 it held the Revolver, before 2026-12-09 the Potion Flask and Broom Ride, which its buyers keep.
	{
		Name = "StarterPack",
		Section = "Bundles",
		Title = "STARTER PACK",
		Description = "Grants the following, once:\n- AK-47\n- Mini GOOBER\n- 6,000 Gems\n- 3 Daily Spins\n- 3 Mutation Lab Brews\n- 1 Outfit Slot",
		Robux = 99,
		ProductId = EProducts.StarterPack,
		GamePassId = EGamePasses.StarterPack,
		GiftProductId = EProducts.GiftStarterPack,
		Contents = {
			gun("AK-47", true),
			piece("Mini GOOBER"),
			gems(6000),
			spins(3),
			brews(3),
			outfitSlots(1),
		},
	},
	{
		Name = "ArsenalBundle",
		Section = "Bundles",
		Title = "ARSENAL BUNDLE",
		Description = "Grants the following:\n- Twin Pistols\n- Auto Shotgun\n- Grenade Launcher\n- Harpoon Gun\n- Quartermaster title",
		Robux = 599,
		ProductId = 0,
		GamePassId = EGamePasses.ArsenalBundle,
		GiftProductId = EProducts.GiftArsenalBundle,
		-- One of every tier, each a step past the Gems ladder's plain guns, the last an Epic (the Harpoon Gun, in the Laser
		-- Cannon's place since 2026-12-06: PlanWeapons.md section 3).
		Contents = { gun("Twin Pistols"), gun("Auto Shotgun"), gun("Grenade Launcher"), gun("Harpoon Gun") },
	},
	gemPack("GemsSmall", SMALL_PACK_GEMS, SMALL_PACK_ROBUX),
	gemPack("GemsMedium", 7000, 249),
	gemPack("GemsLarge", 15000, 499),
	gemPack("GemsHuge", 33000, 999),
	gemPack("GemsMega", 95000, 2499),
	snackPack(SMALL_PACK_SNACKS, SMALL_SNACKS_ROBUX),
	snackPack(8, 249),
	snackPack(17, 499),
	snackPack(38, 999),
	pass(
		"Vip",
		"VIP",
		349,
		"2,500 Gems at once, a VIP tag over your head and in chat, 20% more Gems and XP from every run, one more free daily spin and one more daily brew in the Mutation Lab.",
		nil,
		{ gems(2500) }
	),
	-- In pairs, as the screen lays them two to a row.
	pass(
		"DoubleGems",
		"DOUBLE GEMS",
		249,
		"Permanently double every Gem a run pays. Daily and weekly orders are not doubled."
	),
	pass(
		"DoubleXp",
		"DOUBLE XP",
		199,
		"Permanently double every XP a run pays. Daily and weekly orders are not doubled."
	),
	pass("DoubleShards", "DOUBLE SHARDS", 249, "Permanently double every shard a kill drops, and hold twice as many."),
	pass(
		"Luck",
		"DOUBLE LUCK",
		199,
		"2x odds: 2,500 Gem spin 2% to 4%, Epic+ potions 15% to 30%, boss and mission equipment.",
		true
	),
	pass("ExtraSpin", "EXTRA DAILY SPIN", 99, "One more free daily spin, every day.", true),
	pass("ExtraBrew", "EXTRA DAILY BREW", 129, "One more free brew in the Mutation Lab, every day.", true),
	pass(
		"PotionSlot",
		"EXTRA POTION SLOT",
		249,
		"One more potion slot in the Mutation Lab: drink one more potion every match."
	),
	-- Drawn across the row while the small passes would come out odd (Parts.WidePass).
	pass(
		"LevelPass",
		"PREMIUM REWARDS",
		499,
		"A second, bigger reward on every level, and every one you have already passed."
	),
	-- STYLE PASS, Name "Colors" (ColorsCore.PASS: the save, the pass and its gift keep the old key): every swatch for
	-- repainting cosmetics and ADJUST for moving them. A slot's own colour and a look's rest are free.
	pass("Colors", "STYLE PASS", 199, "Paint your looks any color, every part its own, and move, turn and size them."),
	-- AUTO SKIP on the box's screen: everything out at once. It touches no odds.
	pass(
		"BoxSkip",
		"AUTO SKIP",
		99,
		"Cosmetic boxes open at once: up to ten prizes with no wait. A Legendary still gets its whole show.",
		true
	),
	-- On a card of the shop as well as on their own screens: there the last slot open takes its price away, and with it
	-- the only place to give one from.
	slot(
		"OutfitSlot",
		"OUTFIT SLOT",
		EquipmentCore.OUTFIT_SLOT_ROBUX,
		"One more slot to save a whole outfit in, forever.",
		outfitSlots(1)
	),
	slot(
		"EmoteSlot",
		"EMOTE SLOT",
		EmotesCore.SLOT_ROBUX,
		"One more slot on your emote wheel, forever.",
		emoteSlots(1)
	),
} :: { TOffer })

-- What `robux` buys in the smallest Gem pack: a gift that cannot be held is paid as this.
function ShopCore.RobuxToGems(robux: number): number
	return math.floor(robux * BASE_GEMS_PER_ROBUX)
end

-- Everything one player can buy for another, and the list the network's offer indexes are in: the shop's offers first, in
-- their order, then the black market's weapons, given from their own cards there. One owned by the time it arrives is
-- paid as the Robux it cost.
ShopCore.GIFTS = table.clone(ShopCore.OFFERS) :: { TOffer }
for _, weapon in BlackMarketCore.Exclusive do
	local robux = BlackMarketCore.ROBUX[weapon.Name]
	table.insert(ShopCore.GIFTS, {
		Name = weapon.Name,
		Section = "Market",
		Title = string.upper(weapon.Name),
		Description = "",
		Robux = robux.Price,
		ProductId = robux.Product,
		GamePassId = 0,
		GiftProductId = robux.Gift,
		Contents = { PrizesCore.Gun(weapon.Name, ShopCore.RobuxToGems(robux.Price)) },
		HasOwnGrant = true,
	})
end
table.freeze(ShopCore.GIFTS)

ShopCore.ByName = {} :: { [string]: TOffer }
-- An offer's index in GIFTS, as the network names it.
ShopCore.IndexOf = {} :: { [string]: number }
-- A developer product's offer, and whether it is the gift copy.
ShopCore.ByProduct = {} :: { [number]: { Offer: TOffer, IsGift: boolean } }
ShopCore.ByPass = {} :: { [number]: TOffer }
for index, offer in ShopCore.GIFTS do
	assert(not ShopCore.ByName[offer.Name], `ShopCore: two offers named {offer.Name}`)
	ShopCore.ByName[offer.Name] = offer
	ShopCore.IndexOf[offer.Name] = index
	if offer.ProductId ~= 0 then ShopCore.ByProduct[offer.ProductId] = { Offer = offer, IsGift = false } end
	if offer.GiftProductId ~= 0 then ShopCore.ByProduct[offer.GiftProductId] = { Offer = offer, IsGift = true } end
	if offer.GamePassId ~= 0 then ShopCore.ByPass[offer.GamePassId] = offer end
end
table.freeze(ShopCore.ByName)
table.freeze(ShopCore.IndexOf)
table.freeze(ShopCore.ByProduct)
table.freeze(ShopCore.ByPass)

-- The system each of these passes is for: with it switched off the pass would be bought for nothing.
local NEEDS = table.freeze({
	ExtraSpin = ESystems.DailySpins,
	PotionSlot = ESystems.MutationLab,
	ExtraBrew = ESystems.MutationLab,
	LevelPass = ESystems.LevelRewards,
	EmoteSlot = ESystems.Emotes,
} :: { [string]: string })

-- What only a cosmetic box makes use of: not sold with no box out.
local BOX_PASS = "BoxSkip"

-- Passes Roblox itself has off sale, by offer Name: its prompt would only fail. Written by the lobby's client as it asks
-- for the prices (ShopController), so it is empty on the server.
ShopCore.OffSale = {} :: { [string]: boolean }

-- Whether `offer` stays in the profile once got: a pass or a bundle. A class bundle with no pass yet is kept as well: the
-- console gives it.
function ShopCore.IsKept(offer: TOffer): boolean
	return offer.GamePassId ~= 0 or offer.Class ~= nil
end

-- Whether `offer`, the only way to something, is not made on Roblox yet: no list shows that something to a player who
-- lacks it.
function ShopCore.IsHeldBack(offer: TOffer?): boolean
	if not offer or ShopCore.SHOWS_UNMADE then return false end
	return offer.GamePassId == 0 and offer.ProductId == 0
end

-- Whether `offer` may be sold now (SwitchesCore): not switched off itself, nor anything it gives, nor the system it is
-- for. Asked before a prompt only: an offer paid for, here or on the game's page, is granted whatever this says.
function ShopCore.IsOnSale(offer: TOffer): boolean
	if ShopCore.OffSale[offer.Name] or not SwitchesCore.IsOn("Products", offer.Name) then return false end
	-- A product sold on another screen is switched off by its own name (MarketFireball).
	if not SwitchesCore.IsProductOn(offer.ProductId) then return false end
	local needed = if offer.Section == "Market" then ESystems.BlackMarket else NEEDS[offer.Name]
	if needed and not SwitchesCore.IsSystemOn(needed) then return false end
	if (offer.Section == "Snacks" or offer.Name == BOX_PASS) and not BoxesCore.HasOut() then return false end
	for _, content in offer.Contents do
		local name = content.Name
		if content.Kind == "Class" then
			if not SwitchesCore.IsOn("Classes", DataCore.Classes.ById[content.ClassId :: number].Name) then
				return false
			end
		elseif name and content.Kind == "Gun" then
			if not SwitchesCore.IsOn("Weapons", name) then return false end
		elseif name and content.Kind == "Equipment" then
			if not SwitchesCore.IsOn("Equipment", name) then return false end
		elseif name and content.Kind == "Cosmetic" then
			if not SwitchesCore.IsOn("Cosmetics", name) then return false end
		end
	end

	return true
end

-- The offer that is the only way to a bundle's own gun (TGun.Bundle), or nil.
function ShopCore.BundleOf(gunName: string): TOffer?
	local data = LoadoutCore.ByName[gunName]
	if not data or not data.Bundle then return nil end
	for _, offer in ShopCore.OFFERS do
		for _, content in offer.Contents do
			if content.Kind == "Gun" and content.Name == gunName then return offer end
		end
	end

	return nil
end

-- The weapon wave 100's boss gives for every mission and difficulty (FINAL BOSS): nowhere while the waves past 20 are not.
local function waitsForDeep(gunName: string): boolean
	local weapon = LoadoutCore.ByName[gunName]
	return weapon ~= nil and weapon.Achievement == "FinalBoss" and not MapsCore.HasDeep()
end

-- Whether gun `gunName` comes only with a bundle not made yet (IsHeldBack), or with what the game does not have yet: no
-- list, loan, pad, range or draw gives it to a player who lacks it. The console's commands do not ask.
function ShopCore.IsGunHeldBack(gunName: string): boolean
	return ShopCore.IsHeldBack(ShopCore.BundleOf(gunName)) or waitsForDeep(gunName)
end

-- The offer that is the only way to a piece of equipment no boss drops (a bundle's accessory), or nil.
function ShopCore.PieceBundleOf(pieceName: string): TOffer?
	local data = EquipmentCore.ByName[pieceName]
	if not data or data.Drop or data.EarlyUnlock then return nil end
	for _, offer in ShopCore.OFFERS do
		for _, content in offer.Contents do
			if content.Kind == "Equipment" and content.Name == pieceName then return offer end
		end
	end

	return nil
end

-- The offer that gives cosmetic `name`, or nil.
function ShopCore.CosmeticBundleOf(name: string): TOffer?
	for _, offer in ShopCore.OFFERS do
		for _, content in offer.Contents do
			if content.Kind == "Cosmetic" and content.Name == name then return offer end
		end
	end

	return nil
end

-- Whether offer `name` is over for a player whose Starter Pack ends at `endsAt` (0 while its clock has not started), at
-- `now`, both os.time(). A purchase that went through is granted whatever this says.
function ShopCore.IsOver(name: string, endsAt: number, now: number): boolean
	return name == ShopCore.STARTER and endsAt > 0 and now >= endsAt
end

-- The bundle of the day at `now` (os.time(), the days UTC's) out of those `isOffered` says a player may be offered, each
-- in its turn: nil when there is none.
function ShopCore.BundleOn(now: number, isOffered: (offer: TOffer) -> boolean): TOffer?
	local offers = {}
	for _, name in ShopCore.BADGE_BUNDLES do
		local offer = ShopCore.ByName[name]
		if isOffered(offer) then table.insert(offers, offer) end
	end
	if #offers == 0 then return nil end
	return offers[now // 86400 % #offers + 1]
end

-- What an offer is called in one line: MINOTAUR BUNDLE, STARTER PACK.
function ShopCore.FullTitle(offer: TOffer): string
	return if offer.Subtitle then `{offer.Title} {offer.Subtitle}` else offer.Title
end

-- Whether `offer` gives paid random items (spins, brews, snacks) a restricted player is paid in Gems instead.
function ShopCore.HasRandomContent(offer: TOffer): boolean
	for _, content in offer.Contents do
		if PrizesCore.IsRandom(content.Kind) then return true end
	end

	return false
end

-- Whether a game pass or a one-time bundle is in the profile.
function ShopCore.HasPass(profile: TProfile.TProfile, name: string): boolean
	return profile.Entitlements[name] == true
end

-- Whether there is an end to how many of `offer` a profile takes (IsOwned): never for Gems.
function ShopCore.IsLimited(offer: TOffer): boolean
	return ShopCore.IsKept(offer) or offer.HasOwnGrant == true or offer.Section == "Snacks"
end

-- How many of `kind` the offers `waiting` hold.
local function amountIn(waiting: { TOffer }?, kind: string): number
	local amount = 0
	for _, offer in waiting or {} do
		for _, content in offer.Contents do
			if content.Kind == kind then
				amount += content.Amount or 0
			end
		end
	end

	return amount
end

-- Whether `offer` can give this profile nothing more: a pass held, a slot of which every one sold is open, a market
-- weapon owned, or a pack of snacks that would take them past the most they may hold (one paid for all the same is
-- granted). `waiting`: gifts paid for that are not in the profile yet, counted as if they were.
function ShopCore.IsOwned(profile: TProfile.TProfile, offer: TOffer, waiting: { TOffer }?): boolean
	if not ShopCore.IsLimited(offer) then return false end
	local isWaiting = waiting ~= nil and table.find(waiting, offer) ~= nil
	if ShopCore.IsKept(offer) then return isWaiting or ShopCore.HasPass(profile, offer.Name) end

	local content = offer.Contents[1]
	if offer.Section == "Snacks" then
		local held = BoxesCore.SnacksOf(profile.Snacks, false) + amountIn(waiting, "Snacks")
		return held + (content.Amount :: number) > BoxesCore.MAX_SNACKS
	elseif content.Kind == "OutfitSlots" then
		local left = EquipmentCore.OutfitsLeftToBuy(EquipmentCore.SaveOf(profile.Equipment))
		return left <= amountIn(waiting, "OutfitSlots")
	elseif content.Kind == "EmoteSlots" then
		return EmotesCore.LeftToBuy(profile.Emotes) <= amountIn(waiting, "EmoteSlots")
	end
	return isWaiting or LoadoutCore.LevelOf(profile.Loadout.Owned, LoadoutCore.ByName[content.Name :: string]) ~= nil
end

-- Everything an offer gives, counted in Gems (a gun or a class at its price, a spin or a brew at RANDOM_ITEM_GEMS, an
-- slot at its Robux in the smallest Gem pack). A piece of equipment has no price, and a pack of snacks is told by its
-- bonus alone (SnacksBonus).
function ShopCore.GemsWorth(offer: TOffer): number
	local worth = 0
	for _, content in offer.Contents do
		if content.Kind == "Gems" then
			worth += content.Amount :: number
		elseif content.Kind == "Gun" then
			worth += LoadoutCore.ByName[content.Name :: string].Price
		elseif content.Kind == "Class" then
			worth += DataCore.Classes.ById[content.ClassId :: number].Price or 0
		elseif content.Kind == "Spins" or content.Kind == "Brews" then
			worth += (content.Amount :: number) * ShopCore.RANDOM_ITEM_GEMS
		elseif content.Kind == "OutfitSlots" then
			worth += (content.Amount :: number) * ShopCore.RobuxToGems(EquipmentCore.OUTFIT_SLOT_ROBUX)
		elseif content.Kind == "EmoteSlots" then
			worth += (content.Amount :: number) * ShopCore.RobuxToGems(EmotesCore.SLOT_ROBUX)
		end
	end

	return worth
end

-- What an offer's worth would cost in the smallest Gem pack, in Robux.
function ShopCore.WorthRobux(offer: TOffer): number
	return ShopCore.GemsWorth(offer) / BASE_GEMS_PER_ROBUX
end

-- How much cheaper an offer is than its worth in the smallest Gem pack, 0 to 1. A Gem pack's is its bonus over that
-- pack instead (negative here, so the screen words it as a bonus).
function ShopCore.Saving(offer: TOffer): number
	local worthRobux = ShopCore.WorthRobux(offer)
	if worthRobux <= 0 then return 0 end
	return 1 - offer.Robux / worthRobux
end

-- The share more Gems than the smallest pack gives for the same Robux.
function ShopCore.GemsBonus(offer: TOffer): number
	local amount = offer.Contents[1].Amount :: number
	return amount / (offer.Robux * BASE_GEMS_PER_ROBUX) - 1
end

-- The share more snacks than the smallest pack gives for the same Robux.
function ShopCore.SnacksBonus(offer: TOffer): number
	local amount = offer.Contents[1].Amount :: number
	return amount / offer.Robux * (SMALL_SNACKS_ROBUX / SMALL_PACK_SNACKS) - 1
end

-- What the Gems a run pays are multiplied by.
function ShopCore.RunGemsScale(profile: TProfile.TProfile): number
	local scale = if ShopCore.HasPass(profile, "DoubleGems") then 2 else 1
	if ShopCore.HasPass(profile, "Vip") then
		scale += ShopCore.VIP_GEMS * scale
	end
	return scale
end

function ShopCore.RunXpScale(profile: TProfile.TProfile): number
	local scale = if ShopCore.HasPass(profile, "DoubleXp") then 2 else 1
	if ShopCore.HasPass(profile, "Vip") then
		scale += ShopCore.VIP_XP * scale
	end
	return scale
end

-- How many shards a kill's drop gives. The count, never the drop's chance: a multiplier as Double Gems is, not luck sold.
function ShopCore.ShardsPerDrop(profile: TProfile.TProfile): number
	return if ShopCore.HasPass(profile, "DoubleShards") then 2 else 1
end

-- The most of `shard`'s type this player may hold. It grows with what a drop gives, so a type takes as many runs to
-- fill with the pass as without.
function ShopCore.MaxShards(profile: TProfile.TProfile, shard: TData.TShard): number
	return ShardsCore.MaxHeld(shard) * ShopCore.ShardsPerDrop(profile)
end

-- The free daily spins the passes add. Nothing where paid random items are restricted: there a pass's spin would be
-- a random prize bought with Robux.
function ShopCore.ExtraFreeSpins(profile: TProfile.TProfile, isRandomRestricted: boolean): number
	if isRandomRestricted then return 0 end
	local extra = 0
	if ShopCore.HasPass(profile, "ExtraSpin") then
		extra += 1
	end
	if ShopCore.HasPass(profile, "Vip") then
		extra += 1
	end
	return extra
end

function ShopCore.Luck(profile: TProfile.TProfile, isRandomRestricted: boolean): number
	if isRandomRestricted or not ShopCore.HasPass(profile, "Luck") then return 1 end
	return ShopCore.LUCK
end

return table.freeze(ShopCore)
