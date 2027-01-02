-- Developer product ids (GDD 19). 0 means not created yet: its offer is hidden and its handler never runs.
return table.freeze({
	-- Back up on the results, once the whole squad is down: the held run goes on. The run's first; each one after is
	-- the next of ReviveRun2 to 5, and every one past the fifth is 5 (RunProductsCore.REVIVES): 29, 49, 69, 99, 129 Robux.
	Revive = 3734217095,
	ReviveRun2 = 3748281323,
	ReviveRun3 = 3748281357,
	ReviveRun4 = 3748281390,
	ReviveRun5 = 3748281420,
	-- A downed player back up now during a run, bought by them (the HUD's REVIVE), 9 Robux.
	QuickRevive = 3736735611,
	-- CHARGE NOW under the HUD's ultimate: its meter full at once during a run, 9 Robux.
	ChargeUltimate = 3736778238,
	-- The results' DOUBLE YOUR GEMS, by how many Gems the run earned (RunProductsCore.DOUBLE_GEMS): 11, 22, 33, 99,
	-- 249, 499 and 999 Robux.
	DoubleGemsSmall = 3734217097,
	DoubleGemsMedium = 3734217103,
	DoubleGemsLarge = 3734217105,
	DoubleGemsHuge = 3748281444,
	DoubleGemsGiant = 3748281489,
	DoubleGemsMega = 3748281506,
	DoubleGemsUltra = 3748281522,
	-- The run's weapon pads: the weapon on the pad, for one run only, whichever it is (WeaponPadCore): 79 Robux.
	RunWeapon = 3746553157,
	-- The trader robot's Mythic Chest at the rest after a boss (StallCore): three things for this run, relics and
	-- one-use abilities, at least one Epic or better. A paid random item: offered only where those are allowed
	-- (ShopService.IsRandomRestricted).
	MythicChest = 3747575815,
	-- The HUD's money packs: 1,000 and 99,999 run Gold.
	GoldPackSmall = 3734121483,
	GoldPackLarge = 3734121486,
	-- The lobby's daily spins once the free ones are used: one, three or five more, cheaper a spin the more
	-- (SpinsCore.PRODUCTS, SpinsCore.PRICES).
	ExtraSpin = 3734872550,
	ExtraSpin3 = 3735766103,
	ExtraSpin5 = 3735766115,
	-- The Mutation Lab's BREW once the brews are used up: one, three, five or ten more, kept until brewed, cheaper a
	-- brew the more (PotionsCore.BREW_PRODUCTS, PotionsCore.BREW_PRICES).
	ExtraBrew = 3735423324,
	ExtraBrew3 = 3735766124,
	ExtraBrew5 = 3735766137,
	ExtraBrew10 = 3735766152,
	-- The black market's RESTOCK: six new cocoons for the buyer alone until the half hour ends (BlackMarketCore). A paid
	-- random item: offered only where those are allowed (ShopService.IsRandomRestricted).
	MarketRestock = 3746040718,
	-- The weapons sold only at the black market, for Robux at any time (BlackMarketCore.ROBUX).
	MarketFireball = 3746121171,
	MarketHandCrossbow = 3746121320,
	MarketSpatula = 3746121326,
	MarketWhip = 3746121327,
	MarketBoombox = 3746121328,
	MarketDiceCup = 3746121329,
	MarketFreezeRay = 3746121330,
	MarketLightningStaff = 3746121331,
	MarketElectricGuitar = 3746121333,
	MarketHarpoonGun = 3746121337,
	MarketLaserCannon = 3746121338,
	MarketEyeBook = 3746121342,
	MarketBoxingGloves = 3756776312,
	MarketKatana = 3756776337,
	MarketVacuum = 3756776376,
	MarketJackhammer = 3756776420,
	MarketTwinSmgs = 3757789846,
	MarketTwinMiniguns = 3757789869,
	MarketDrumSticks = 3757789896,
	-- A mission of the story opened before its level, once the one before it is finished (MissionsCore.ROBUX): 49, 49
	-- and 99 Robux.
	MissionDrill = 3751511972,
	MissionBravo = 3751512192,
	MissionTRex = 3751512241,
	-- Donations to the game, for a place on TOP DONATORS and, for the #1 of all time, the Money Aura
	-- (DonationsCore.TIERS): 10, 100, 1,000, 10,000, 100,000 and 1,000,000 Robux.
	Donate10 = 3748271204,
	Donate100 = 3748271233,
	Donate1000 = 3748271253,
	Donate10000 = 3748271278,
	Donate100000 = 3748271329,
	Donate1000000 = 3748271362,
	-- One more outfit slot in the lobby's locker (EquipmentCore.OUTFITS), bought again for each, 49 Robux.
	OutfitSlot = 3741757709,
	-- One more slot on the emote wheel (EmotesCore.SLOTS), bought again for each, 49 Robux
	-- (tools/shop/create_emote_slot.py).
	EmoteSlot = 3751760154,
	-- The HUD's buy-all items: heal and revive the whole squad (29 Robux), kill every enemy alive, a boss too (49).
	HealAll = 3734121481,
	NukeAll = 3734121479,
	-- The lobby's shop (ShopCore.OFFERS): Gem packs, and a gift copy of every offer
	-- (the same price, granted to the player picked in the gift list; a game pass cannot be bought for somebody else).
	GemsSmall = 3735378619,
	GemsMedium = 3735378711,
	GemsLarge = 3735378727,
	GemsHuge = 3735378746,
	GemsMega = 3735378761,
	-- BOX SNACKS, in packs, and each pack for somebody else (tools/shop/create_snacks.py).
	Snacks3 = 3753198071,
	Snacks8 = 3753198120,
	Snacks17 = 3753198156,
	Snacks38 = 3753198194,
	GiftSnacks3 = 3753198093,
	GiftSnacks8 = 3753198139,
	GiftSnacks17 = 3753198173,
	GiftSnacks38 = 3753198207,
	GiftGemsSmall = 3735378878,
	GiftGemsMedium = 3735378902,
	GiftGemsLarge = 3735378923,
	GiftGemsHuge = 3735378944,
	GiftGemsMega = 3735378953,
	-- Sold for a few days a player (ShopCore.STARTER_SECONDS), so a product: a pass stays for sale on the game's page.
	StarterPack = 3749520600,
	GiftStarterPack = 3735379100,
	GiftArsenalBundle = 3735379120,
	GiftMinotaurBundle = 3739919416,
	GiftLichBundle = 3740362909,
	GiftGargoyleBundle = 3746624794,
	GiftBogMonsterBundle = 3746818880,
	GiftWitchBundle = 3741946964,
	GiftDragonBundle = 3757391618,
	GiftSlimeBundle = 3757391660,
	GiftSharkLauncher = 3741498231,
	GiftDoubleGems = 3735379234,
	GiftDoubleXp = 3735379262,
	GiftDoubleShards = 3749585674,
	GiftExtraSpin = 3735379280,
	GiftVip = 3735379313,
	GiftLuck = 3735379332,
	GiftPotionSlot = 3735413162,
	GiftExtraBrew = 3735413177,
	GiftLevelPass = 3739864146,
	GiftColors = 3741012386,
	GiftBoxSkip = 3753198240,
	-- One more slot of the locker or the emote wheel, and the black market's weapons, for somebody else
	-- (tools/shop/create_gifts.py).
	GiftOutfitSlot = 3752259374,
	GiftEmoteSlot = 3752259417,
	GiftMarketFireball = 3752259441,
	GiftMarketHandCrossbow = 3752259481,
	GiftMarketSpatula = 3752259513,
	GiftMarketWhip = 3752259546,
	GiftMarketBoombox = 3752259583,
	GiftMarketDiceCup = 3752259609,
	GiftMarketFreezeRay = 3752259646,
	GiftMarketLightningStaff = 3752259679,
	GiftMarketElectricGuitar = 3752259712,
	GiftMarketHarpoonGun = 3752259739,
	GiftMarketLaserCannon = 3752259770,
	GiftMarketEyeBook = 3752259802,
	GiftMarketBoxingGloves = 3756776466,
	GiftMarketKatana = 3756776519,
	GiftMarketVacuum = 3756776565,
	GiftMarketJackhammer = 3756776622,
	GiftMarketTwinSmgs = 3757789918,
	GiftMarketTwinMiniguns = 3757789945,
	GiftMarketDrumSticks = 3757789971,
})
