-- Headless check of what the run's weapon pads offer (Game/Shared/Core/WeaponPadCore): for a player climbing to each
-- last-tier weapon, owning nothing else and owning the Skull Staff too, the weapons the pads go through, every
-- CLIMB_WAVES waves; all at one price. Fails when an offer is owned, no dearer or measured no stronger than what they
-- climb to, or when a last-tier weapon has no score. Run from the repo root after changing a last-tier gun, its price
-- or WeaponPadCore:
--   lune run tools/lune/pads.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
local Core = H.require("ReplicatedStorage/Shared/Core/WeaponPadCore")

for _, gun in LoadoutCore.ByTier[LoadoutCore.TIERS] do
	assert(Core.POWER[gun.Name], `{gun.Name} has no score in WeaponPadCore.POWER: run tools/lune/guns.luau`)
end
for _, extra in { {}, { ["Skull Staff"] = 1 } } do
	print(if next(extra) then "-- owning the Skull Staff too" else "-- owning only what they hold")
	for _, top in LoadoutCore.ByTier[LoadoutCore.TIERS] do
		local owned = table.clone(extra)
		owned[top.Name] = 1
		local offers = Core.Offers(top, owned)
		local words = {}
		for step, gun in offers do
			assert(not owned[gun.Name], `{gun.Name} offered to its owner`)
			assert(gun.Price >= top.Price, `{gun.Name} is cheaper than {top.Name}`)
			assert(Core.POWER[gun.Name] > Core.POWER[top.Name], `{gun.Name} is no stronger than {top.Name}`)
			local round = 1 + (step - 1) * Core.CLIMB_WAVES
			assert(Core.OfferAt(offers, round, 1) == gun, "the climb skips one")
			table.insert(words, `wave {round} {gun.Name} ({gun.Rarity})`)
		end
		print(string.format("%-16s %s", top.Name, if #words > 0 then table.concat(words, ", ") else "no pad"))
	end
end
print("ok")
