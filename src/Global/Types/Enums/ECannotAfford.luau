-- What a player pressed to buy and could not pay for, as the client tells it (Analytics.CannotAfford, a u8) and the
-- analytics name it. Never reuse a number.
return table.freeze({
	-- Gems, or shards at the black market.
	Weapon = 1,
	WeaponLevel = 2,
	MarketWeapon = 3,
	Class = 4,
	AbilityLevel = 5,
	PotionSlot = 6,
	-- The run's Gold.
	RunWeapon = 7,
	RunHealth = 8,
	RunAbility = 9,
	Reroll = 10,
	Chest = 11,
	-- The trader robot's stall: a good on it, and its dice.
	Stall = 12,
	StallDice = 13,
})
