-- Headless check of what the run's weapon pads offer (Game/Shared/Core/WeaponPadCore): for a player climbing to each
-- last-tier weapon at its first and its top level, owning nothing else and owning the Skull Staff too, the weapons the
-- pads go through, every CLIMB_WAVES waves; all at one price, each at the top level. Fails when an offer is owned, no
-- dearer or measured no stronger than the player's own at the level they have it, when a last-tier weapon has no score,
-- or when a score is not the one score.luau measures now (SCORES=0 skips that: it takes half a minute). Run from the
-- repo root after changing a last-tier gun, its price, the waves' health or WeaponPadCore:
--   lune run tools/lune/pads.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
local Core = H.require("ReplicatedStorage/Shared/Core/WeaponPadCore")
local Score = require("./score")(H, require("./crowd")(H))

-- A copied score may be this far from the one measured.
local SLACK = 0.03

local lastTier = LoadoutCore.ByTier[LoadoutCore.TIERS]
for _, gun in lastTier do
	local power = assert(Core.POWER[gun.Name], `{gun.Name} has no score in WeaponPadCore.POWER`)
	if process.env.SCORES == "0" then continue end
	for level, copied in { [1] = power.First, [LoadoutCore.MAX_LEVEL] = power.Top } do
		local score = Score.Of(Score.Shape(gun, level))
		local isSame = math.abs(score / copied - 1) <= SLACK
		assert(isSame, string.format("%s at level %d scores %.2f, not the %.2f copied", gun.Name, level, score, copied))
	end
end

for _, extra in { {}, { ["Skull Staff"] = 1 } } do
	print(if next(extra) then "-- owning the Skull Staff too" else "-- owning only what they hold")
	for _, top in lastTier do
		for _, level in { 1, LoadoutCore.MAX_LEVEL } do
			local owned = table.clone(extra)
			owned[top.Name] = level
			local offers = Core.Offers(top, owned)
			local words = {}
			for step, gun in offers do
				assert(not owned[gun.Name], `{gun.Name} offered to its owner`)
				assert(gun.Price >= top.Price, `{gun.Name} is cheaper than {top.Name}`)
				local offered, own = Core.PowerOf(gun, LoadoutCore.MAX_LEVEL), Core.PowerOf(top, level)
				assert(offered > own, `{gun.Name} is no stronger than {top.Name} at level {level}`)
				local round = 1 + (step - 1) * Core.CLIMB_WAVES
				assert(Core.OfferAt(offers, round, 1) == gun, "the climb skips one")
				table.insert(words, string.format("wave %d %s x%.2f", round, gun.Name, offered / own))
			end
			local named = `{top.Name} {level}`
			print(string.format("%-18s %s", named, if #words > 0 then table.concat(words, ", ") else "no pad"))
		end
	end
end
print("ok")
