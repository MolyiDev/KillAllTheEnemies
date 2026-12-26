-- The actions a player can bind keys to (KeybindsCore). Each value is the name its keys are saved under in
-- TProfile.Settings.Keybinds and sent as over the wire: a saved key, so never renamed or reused.
return table.freeze({
	Fire = "Fire",
	Aim = "Aim",
	Jump = "Jump",
	AbilityOne = "AbilityOne",
	AbilityTwo = "AbilityTwo",
	Ultimate = "Ultimate",
	UpgradeWeapon = "UpgradeWeapon",
	UpgradeHealth = "UpgradeHealth",
	SkipWave = "SkipWave",
	AutoSkip = "AutoSkip",
	PreviousGun = "PreviousGun",
	NextGun = "NextGun",
	GunOne = "GunOne",
	GunTwo = "GunTwo",
	GunThree = "GunThree",
	GunFour = "GunFour",
	ShoulderLock = "ShoulderLock",
	Zoom = "Zoom",
	-- Held: the emote wheel; tapped: the last emote again.
	Emotes = "Emotes",
	SkipScene = "SkipScene",
	Squad = "Squad",
	-- The bought abilities' slots, in order: from the trader robot's stall, cast at once. (UseChargeFour to UseChargeNine
	-- were saved until 2026-12-26: names not to be used again.)
	UseCharge = "UseCharge",
	UseChargeTwo = "UseChargeTwo",
	UseChargeThree = "UseChargeThree",
})
