-- The run's upgrade cards as the balance tools count them (run.luau, score.luau): what a hand of them adds by a wave.
--   local Cards = require("./cards")(H)
-- The share of picks taken while the upgrade pod is hot (one rarity higher, UpgradesCore.RarityAt): it lands among the
-- players, so most are. An estimate, not measured.
local HOT_SHARE = 0.7
-- A hand of three out of ten different cards shows Damage or Fire Rate this often: 1 - C(8,3) / C(10,3).
local GUNNER_SHARE = 1 - 56 / 120

return function(H)
	local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
	local UpgradesCore = H.require("ReplicatedStorage/GlobalShared/Core/UpgradesCore")
	local EUpgradesIds = H.require("ReplicatedStorage/Types/Enums/Data/EUpgradesIds")
	local ERarities = H.require("ReplicatedStorage/Types/Enums/ERarities")

	-- The average of UpgradesCore's rarity multipliers by its weights (kept in step with RARITY_WEIGHTS there), each card
	-- taken HOT_SHARE of the time one rarity higher.
	local function averageOf(shift: number): number
		local function at(rarity: number): number
			return UpgradesCore.MULTIPLIERS[math.min(rarity + shift, ERarities.Mythic)]
		end
		return (
			450 * at(ERarities.Common)
			+ 250 * at(ERarities.Uncommon)
			+ 150 * at(ERarities.Rare)
			+ 100 * at(ERarities.Epic)
			+ 40 * at(ERarities.Legendary)
			+ 10 * at(ERarities.Mythic)
		) / 1000
	end
	local AVERAGE_RARITY = averageOf(0) * (1 - HOT_SHARE) + averageOf(1) * HOT_SHARE

	local UPGRADES = DataCore.Upgrades.ById
	local UPGRADE_COUNT = #DataCore.Upgrades.All

	-- What `picks` picks of a card add up to, at the average rarity (UpgradesCore.Amount).
	local function cardSum(upgradeId: number, picks: number): number
		local data = UPGRADES[upgradeId]
		return data.Value * UpgradesCore.PICK_SCALE * AVERAGE_RARITY * math.min(picks, data.MaxLevel)
	end

	local Cards = {}

	-- The cards picked before wave `round` is fought: UpgradesCore.HANDS_PER_POD hands every UpgradesCore.WAVES_PER_POD
	-- waves, picked at the pod (a boss's after its fall).
	function Cards.By(round: number): number
		return (round - 1) // UpgradesCore.WAVES_PER_POD * UpgradesCore.HANDS_PER_POD
	end

	-- (damage, fire rate, armor) a hand adds after `cards` cards: no card ever adds damage; every card picked as often as
	-- any other; Damage or Fire Rate whenever a hand shows one.
	Cards.HANDS = {
		{
			Name = "none",
			Of = function(_: number)
				return 0, 0, 0
			end,
		},
		{
			Name = "average",
			Of = function(cards: number)
				local each = cards / UPGRADE_COUNT
				return cardSum(EUpgradesIds.Damage, each),
					cardSum(EUpgradesIds.FireRate, each),
					cardSum(EUpgradesIds.Armor, each)
			end,
		},
		{
			Name = "gunner",
			Of = function(cards: number)
				local each = cards * GUNNER_SHARE / 2
				return cardSum(EUpgradesIds.Damage, each), cardSum(EUpgradesIds.FireRate, each), 0
			end,
		},
	}
	Cards.AVERAGE = Cards.HANDS[2]

	return Cards
end
