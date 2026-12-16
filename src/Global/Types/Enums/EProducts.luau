-- Developer product ids (GDD 19). 0 means not created yet: its offer is hidden and its handler never runs.
return table.freeze({
	-- Back up on the results, once the whole squad is down: the held run goes on (67 Robux).
	Revive = 3734217095,
	-- A downed player back up now during a run, bought by them (the HUD's REVIVE), 9 Robux.
	QuickRevive = 3736735611,
	-- CHARGE NOW under the HUD's ultimate: its meter full at once during a run, 19 Robux.
	ChargeUltimate = 3736778238,
	-- The results' DOUBLE YOUR GEMS, by how many Gems the run earned (Shared/Utils/doubleGems): 11, 22 and 33 Robux.
	DoubleGemsSmall = 3734217097,
	DoubleGemsMedium = 3734217103,
	DoubleGemsLarge = 3734217105,
	-- The run's weapon pads: the weapon on the pad, for one run only, whichever it is (WeaponPadCore): 79 Robux.
	RunWeapon = 3746553157,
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
	-- One more outfit slot in the lobby's locker (EquipmentCore.OUTFITS), bought again for each, 49 Robux.
	OutfitSlot = 3741757709,
	-- The HUD's buy-all items: heal and revive the whole squad, kill every enemy alive.
	HealAll = 3734121481,
	NukeAll = 3734121479,
	-- The lobby's shop (ShopCore.OFFERS): Gem packs, and a gift copy of every offer
	-- (the same price, granted to the player picked in the gift list; a game pass cannot be bought for somebody else).
	GemsSmall = 3735378619,
	GemsMedium = 3735378711,
	GemsLarge = 3735378727,
	GemsHuge = 3735378746,
	GemsMega = 3735378761,
	GiftGemsSmall = 3735378878,
	GiftGemsMedium = 3735378902,
	GiftGemsLarge = 3735378923,
	GiftGemsHuge = 3735378944,
	GiftGemsMega = 3735378953,
	GiftStarterPack = 3735379100,
	GiftArsenalBundle = 3735379120,
	GiftMinotaurBundle = 3739919416,
	GiftLichBundle = 3740362909,
	GiftGargoyleBundle = 3746624794,
	GiftBogMonsterBundle = 3746818880,
	GiftWitchBundle = 3741946964,
	GiftSharkLauncher = 3741498231,
	GiftDoubleGems = 3735379234,
	GiftDoubleXp = 3735379262,
	GiftExtraSpin = 3735379280,
	GiftVip = 3735379313,
	GiftLuck = 3735379332,
	GiftPotionSlot = 3735413162,
	GiftExtraBrew = 3735413177,
	GiftLevelPass = 3739864146,
	GiftColors = 3741012386,
})
