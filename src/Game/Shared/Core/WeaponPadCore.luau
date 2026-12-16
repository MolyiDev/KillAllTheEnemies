-- The run's weapon pads (WeaponPadService, WeaponPadController; PlanMonetization.md section 6): which last-tier weapon
-- one offers a player for this run alone, for Robux, and its prompt. It only ever offers a weapon better than the one
-- the player climbs to: dearer in the lobby AND stronger as measured (POWER), never one they own. Nothing better, no
-- pad. Makes no engine object at load: tools/lune loads it bare.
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
WeaponPadCore.HOLD = 0.6
-- A weapon left unbought gives its place to the next better one every this many waves.
WeaponPadCore.CLIMB_WAVES = 5

-- Whatever weapon is on it, a pad sells one product at one price, the product's own (79 Robux; the user's, 2026-12-15):
-- each better weapon it climbs to is the better deal. Which weapon a purchase is for is kept by the server
-- (WeaponPadService's picks).
WeaponPadCore.PRODUCT = EProducts.RunWeapon
-- The rarities a pad never offers: the starter and the first step over it are no "OP!".
local TOO_PLAIN = table.freeze({ Common = true, Uncommon = true } :: { [string]: boolean })

-- Each last-tier weapon's score in tools/lune/guns.luau (2026-12-15): copy them again after changing one of these guns
-- or PassivesCore.CROWD_AREA, or a pad can sell a weaker weapon as a better one. One with no score is never offered.
WeaponPadCore.POWER = table.freeze({
	["Minigun"] = 4.67,
	["Heavy Sniper"] = 5.09,
	["Machine Gun"] = 6.15,
	["Rocket Launcher"] = 6.38,
	["Harpoon Gun"] = 6.87,
	["Laser Cannon"] = 6.51,
	["Eye Book"] = 7.14,
	["Skull Staff"] = 7.15,
	["Double Axe"] = 7.6,
	["Shark Launcher"] = 8.94,
} :: { [string]: number })

-- The weapons on sale, cheapest in the lobby first and the weaker first of two at one price.
local onSale: { TGun } = {}
for _, gun in LoadoutCore.ByTier[LoadoutCore.TIERS] do
	if WeaponPadCore.POWER[gun.Name] and not TOO_PLAIN[gun.Rarity] then table.insert(onSale, gun) end
end
table.sort(onSale, function(a: TGun, b: TGun): boolean
	if a.Price ~= b.Price then return a.Price < b.Price end
	return WeaponPadCore.POWER[a.Name] < WeaponPadCore.POWER[b.Name]
end)
WeaponPadCore.OnSale = table.freeze(onSale)

-- What a pad can offer a player whose ladder ends on `top` and who owns `owned` (the profile's Loadout.Owned), in the
-- order it climbs through them: none switched off (SwitchesCore).
function WeaponPadCore.Offers(top: TGun, owned: { [string]: number }): { TGun }
	local offers = {}
	local power = WeaponPadCore.POWER[top.Name]
	if not power then return offers end
	for _, gun in onSale do
		if gun == top or gun.Price < top.Price or WeaponPadCore.POWER[gun.Name] <= power then continue end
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
