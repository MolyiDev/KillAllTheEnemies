-- The run's weapon pads (WeaponPadService, WeaponPadController; PlanMonetization.md section 6): which last-tier weapon
-- one offers a player for this run alone, for Robux, and its prompt. A pad's weapon comes at the top loadout level
-- (WeaponService), and it only ever offers one better than the one the player climbs to at the level they have it:
-- dearer in the lobby AND stronger as measured (POWER), never one they own. Nothing better, no pad. Makes no engine
-- object at load: tools/lune loads it bare.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local TData = require(ReplicatedStorage.Types.TData)

type TGun = TData.TGun

local WeaponPadCore = {}

-- Its prompt (PromptController draws it by this name): pressed from within REACH studs, held HOLD seconds.
WeaponPadCore.PROMPT = "WeaponPad"
WeaponPadCore.REACH = 9
-- With a pod's prompts reaching near it (the upgrade pod's, a rest's pod), it reaches only NEAR_REACH, about the pad
-- itself, and is the one pressed there (the client's padPrompt).
WeaponPadCore.NEAR_REACH = 5
WeaponPadCore.HOLD = 0.6
-- A weapon left unbought gives its place to the next better one every this many waves.
WeaponPadCore.CLIMB_WAVES = 5

-- Whatever weapon is on it, a pad sells one product at one price, the product's own (79 Robux; the user's, 2026-12-15):
-- each better weapon it climbs to is the better deal. Which weapon a purchase is for is kept by the server
-- (WeaponPadService's picks).
WeaponPadCore.PRODUCT = EProducts.RunWeapon
-- The rarities a pad never offers: the starter and the first step over it are no "OP!".
local TOO_PLAIN = table.freeze({ Common = true, Uncommon = true } :: { [string]: boolean })

-- An offer is at least this many times as strong as the player's own weapon, so nobody pays for one that feels the same.
local BETTER = 1.05

-- Each last-tier weapon's score in tools/lune/guns.luau at its first and its top loadout level (2026-12-28): copy them
-- again after changing one of these guns, the waves' health or which monsters come on waves 23 to 45, or a pad can sell
-- a weaker weapon as a better one. One with no score is never offered.
WeaponPadCore.POWER = table.freeze({
	["Minigun"] = { First = 4.52, Top = 6.45 },
	["Heavy Sniper"] = { First = 5.36, Top = 6.51 },
	["Machine Gun"] = { First = 5.67, Top = 7.81 },
	["Rocket Launcher"] = { First = 7.00, Top = 8.46 },
	["Harpoon Gun"] = { First = 7.42, Top = 8.59 },
	["Laser Cannon"] = { First = 7.68, Top = 10.45 },
	["Eye Book"] = { First = 8.42, Top = 9.70 },
	["Double Axe"] = { First = 9.66, Top = 11.07 },
	["Skull Staff"] = { First = 9.55, Top = 11.67 },
	["Shark Launcher"] = { First = 10.74, Top = 12.97 },
} :: { [string]: { First: number, Top: number } })

-- How strong `gun` is at loadout `level`; nil with no score.
function WeaponPadCore.PowerOf(gun: TGun, level: number): number?
	local power = WeaponPadCore.POWER[gun.Name]
	if not power then return nil end
	return power.First + (power.Top - power.First) * (level - 1) / (LoadoutCore.MAX_LEVEL - 1)
end

-- The weapons on sale, cheapest in the lobby first and the weaker first of two at one price.
local onSale: { TGun } = {}
for _, gun in LoadoutCore.ByTier[LoadoutCore.TIERS] do
	if WeaponPadCore.POWER[gun.Name] and not TOO_PLAIN[gun.Rarity] then table.insert(onSale, gun) end
end
table.sort(onSale, function(a: TGun, b: TGun): boolean
	if a.Price ~= b.Price then return a.Price < b.Price end
	return WeaponPadCore.POWER[a.Name].Top < WeaponPadCore.POWER[b.Name].Top
end)
WeaponPadCore.OnSale = table.freeze(onSale)

-- What a pad can offer a player whose ladder ends on `top` and who owns `owned` (the profile's Loadout.Owned), in the
-- order it climbs through them: none switched off (SwitchesCore).
function WeaponPadCore.Offers(top: TGun, owned: { [string]: number }): { TGun }
	local offers = {}
	-- One they climb to without owning it came off a pad.
	local power = WeaponPadCore.PowerOf(top, LoadoutCore.LevelOf(owned, top) or LoadoutCore.MAX_LEVEL)
	if not power then return offers end
	for _, gun in onSale do
		if gun == top or gun.Price < top.Price then continue end
		if WeaponPadCore.POWER[gun.Name].Top < power * BETTER then continue end
		if LoadoutCore.LevelOf(owned, gun) or not SwitchesCore.IsOn("Weapons", gun.Name) then continue end
		table.insert(offers, gun)
	end
	return offers
end

-- The one of `offers` on the pad on wave `round`, `since` the wave its climb began (the run's first, or the last one
-- bought on); nil with none.
function WeaponPadCore.OfferAt(offers: { TGun }, round: number, since: number): TGun?
	local climbed = math.max(round - since, 0) // WeaponPadCore.CLIMB_WAVES
	return offers[math.min(climbed + 1, #offers)]
end

return table.freeze(WeaponPadCore)
