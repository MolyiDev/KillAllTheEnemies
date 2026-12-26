-- Where a potion's opened pictures (EIcons.Potion<Name>Open, Empty and Stopper) have their mouth, their stopper's middle and
-- their drink's top and foot, 0 to 1 of the picture, by its closed picture's name. Written by
-- Assets/ui/potions_taken/lay.py --ship from the models: never edited by hand.
export type TPlaces = { Mouth: Vector2, Stopper: Vector2, Top: number, Foot: number }
local places: { [string]: TPlaces } = {
	PotionArchmage = {
		Mouth = Vector2.new(0.7457, 0.2935),
		Stopper = Vector2.new(0.8203, 0.3877),
		Top = 0.0693,
		Foot = 0.6416,
	},
	PotionBloodMagic = {
		Mouth = Vector2.new(0.4568, 0.1821),
		Stopper = Vector2.new(0.4497, 0.1377),
		Top = 0.252,
		Foot = 0.6465,
	},
	PotionBloodroot = {
		Mouth = Vector2.new(0.5308, 0.3357),
		Stopper = Vector2.new(0.5425, 0.2373),
		Top = 0.4219,
		Foot = 0.8486,
	},
	PotionBoneWard = {
		Mouth = Vector2.new(0.5002, 0.2676),
		Stopper = Vector2.new(0.479, 0.2368),
		Top = 0.3838,
		Foot = 0.8203,
	},
	PotionBountyHunter = {
		Mouth = Vector2.new(0.4989, 0.2708),
		Stopper = Vector2.new(0.4995, 0.2178),
		Top = 0.3135,
		Foot = 0.8721,
	},
	PotionGoldRush = {
		Mouth = Vector2.new(0.4781, 0.1521),
		Stopper = Vector2.new(0.478, 0.124),
		Top = 0.1025,
		Foot = 0.6836,
	},
	PotionGoldenPulse = {
		Mouth = Vector2.new(0.5, 0.1415),
		Stopper = Vector2.new(0.5, 0.127),
		Top = 0.3984,
		Foot = 0.7754,
	},
	PotionHealingHex = {
		Mouth = Vector2.new(0.5, 0.1504),
		Stopper = Vector2.new(0.5, 0.1436),
		Top = 0.2803,
		Foot = 0.7725,
	},
	PotionHexBomb = {
		Mouth = Vector2.new(0.4946, 0.3231),
		Stopper = Vector2.new(0.5493, 0.2344),
		Top = 0.3281,
		Foot = 0.8408,
	},
	PotionIronHide = {
		Mouth = Vector2.new(0.5, 0.2041),
		Stopper = Vector2.new(0.5, 0.1694),
		Top = 0.5039,
		Foot = 0.8193,
	},
	PotionJuggernaut = {
		Mouth = Vector2.new(0.4584, 0.3504),
		Stopper = Vector2.new(0.5396, 0.2539),
		Top = 0.3496,
		Foot = 0.7559,
	},
	PotionKingsFeast = {
		Mouth = Vector2.new(0.4996, 0.3628),
		Stopper = Vector2.new(0.4995, 0.248),
		Top = 0.3721,
		Foot = 0.6885,
	},
	PotionLeechVolley = {
		Mouth = Vector2.new(0.8521, 0.4135),
		Stopper = Vector2.new(0.8608, 0.4033),
		Top = 0.3838,
		Foot = 0.7695,
	},
	PotionQuickSpell = {
		Mouth = Vector2.new(0.7698, 0.4912),
		Stopper = Vector2.new(0.7861, 0.4741),
		Top = 0.0713,
		Foot = 0.9004,
	},
	PotionRuneArmor = {
		Mouth = Vector2.new(0.4813, 0.2878),
		Stopper = Vector2.new(0.561, 0.2466),
		Top = 0.4619,
		Foot = 0.8662,
	},
	PotionSecondWind = {
		Mouth = Vector2.new(0.4767, 0.1988),
		Stopper = Vector2.new(0.479, 0.1831),
		Top = 0.291,
		Foot = 0.7852,
	},
	PotionSteelRush = {
		Mouth = Vector2.new(0.4654, 0.2912),
		Stopper = Vector2.new(0.4653, 0.2046),
		Top = 0.3545,
		Foot = 0.7002,
	},
	PotionTriggerStorm = {
		Mouth = Vector2.new(0.4476, 0.1901),
		Stopper = Vector2.new(0.5151, 0.1675),
		Top = 0.2217,
		Foot = 0.8301,
	},
	PotionUndyingFury = {
		Mouth = Vector2.new(0.5298, 0.2447),
		Stopper = Vector2.new(0.5298, 0.2241),
		Top = 0.4404,
		Foot = 0.7676,
	},
	PotionVampiresKiss = {
		Mouth = Vector2.new(0.5031, 0.3752),
		Stopper = Vector2.new(0.4951, 0.2979),
		Top = 0.5254,
		Foot = 0.8398,
	},
	PotionVaultGuard = {
		Mouth = Vector2.new(0.5, 0.402),
		Stopper = Vector2.new(0.5, 0.3003),
		Top = 0.4111,
		Foot = 0.8369,
	},
}

return table.freeze(places)
