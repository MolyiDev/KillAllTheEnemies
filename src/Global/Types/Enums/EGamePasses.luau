-- Game pass ids, by the Name the profile keeps it under (TProfile.Entitlements, ShopCore.OFFERS). 0 means not created
-- yet: its offer is hidden.
return table.freeze({
	DoubleGems = 2036078508,
	DoubleXp = 2037002480,
	DoubleShards = 2129548507,
	ExtraSpin = 2037986450,
	Vip = 2036606478,
	Luck = 2093323733,
	-- The Mutation Lab's: a third potion slot, and one more free brew a day.
	PotionSlot = 2093623746,
	ExtraBrew = 2093359773,
	-- The level rewards' premium row (LevelRewardsCore.PASS), owned for good: buying it late pays every premium reward
	-- already passed.
	LevelPass = 2108227587,
	-- Every swatch for repainting cosmetics (ColorsCore.PASS).
	Colors = 2108415804,
	-- The cosmetic boxes' AUTO SKIP.
	BoxSkip = 2134132503,
	-- One-time bundles, sold as passes so they show on the game's store page too.
	StarterPack = 2093335657,
	ArsenalBundle = 2092963531,
	MinotaurBundle = 2108251656,
	LichBundle = 2107970739,
	-- 0 until tools/shop/create_bundles.py makes them: meanwhile drawn only on the shop's bench and in Studio
	-- (Parts.IsShown).
	GargoyleBundle = 2123683300,
	BogMonsterBundle = 2126662825,
	WitchBundle = 2113485430,
	-- The store's exclusive weapon, on a card of its own.
	SharkLauncher = 2113346669,
})
