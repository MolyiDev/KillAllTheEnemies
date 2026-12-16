-- The loadout's rules, the same on both sides: one gun a tier, the starters owned by everybody, a gun's level and what
-- the next one costs and adds. The profile keeps guns by Name (TProfile.Loadout); the wire carries their Ids.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

type TLoadout = typeof((({} :: any) :: TProfile.TProfile).Loadout)

local Tune = table.freeze({
	-- Each level past the first adds this share of the gun's base damage.
	DAMAGE_PER_LEVEL = 0.1,
	-- The first upgrade costs this share of the gun's price, each one after it GROWTH times the one before; a starter
	-- is priced as STARTER_PRICE. Rounded to ROUND_TO Gems.
	UPGRADE_SHARE = 0.12,
	UPGRADE_GROWTH = 1.5,
	STARTER_PRICE = 500,
	ROUND_TO = 25,
})

local LoadoutCore = {}

LoadoutCore.TIERS = 4
LoadoutCore.MAX_LEVEL = 6

-- Each tier's guns, its starter first and the rest cheapest first: the order the screen deals them in. Enabled ones
-- only (DataCore.All).
LoadoutCore.ByTier = {} :: { [number]: { TData.TGun } }
-- Each tier's free gun, the one it holds until another is equipped.
LoadoutCore.Starters = {} :: { [number]: TData.TGun }
-- Every gun by Name, disabled ones too: a saved name and the console still find it.
LoadoutCore.ByName = {} :: { [string]: TData.TGun }

for tier = 1, LoadoutCore.TIERS do
	LoadoutCore.ByTier[tier] = {}
end
for _, gun in DataCore.Weapons.Every do
	LoadoutCore.ByName[gun.Name] = gun
end
for _, gun in DataCore.Weapons.All do
	table.insert(LoadoutCore.ByTier[gun.Tier], gun)
	if gun.Price == 0 then LoadoutCore.Starters[gun.Tier] = gun end
end
for _, guns in LoadoutCore.ByTier do
	table.sort(guns, function(a: TData.TGun, b: TData.TGun): boolean
		if a.Price ~= b.Price then return a.Price < b.Price end
		return a.Id < b.Id
	end)
end
table.freeze(LoadoutCore.ByTier)
table.freeze(LoadoutCore.Starters)
table.freeze(LoadoutCore.ByName)

-- A gun's level, nil when it is not owned. `owned` is the profile's Name -> level; a starter nobody upgraded is not in
-- it and is level 1.
function LoadoutCore.LevelOf(owned: { [string]: number }, gun: TData.TGun): number?
	local level = owned[gun.Name]
	if level then return level end
	return if gun.Price == 0 then 1 else nil
end

-- `gun` as a tier picked for it holds it: itself, or the tier's starter while it is switched off (SwitchesCore).
function LoadoutCore.HeldOf(gun: TData.TGun): TData.TGun
	return if SwitchesCore.IsHeldOn("Weapons", gun.Name) then gun else LoadoutCore.Starters[gun.Tier]
end

-- The gun a tier is played with: its pick (PickedOf), or its starter while that is switched off.
function LoadoutCore.EquippedOf(equipped: { [string]: string }, tier: number): TData.TGun
	return LoadoutCore.HeldOf(LoadoutCore.PickedOf(equipped, tier))
end

-- The gun the player picked for a tier. `equipped` is the profile's tier ("1".."4") -> Name; a tier never picked holds
-- its starter, and so does one holding a disabled gun (TGun.Enabled): no screen, range or run shows it, the console's
-- `gun` alone.
function LoadoutCore.PickedOf(equipped: { [string]: string }, tier: number): TData.TGun
	local name = equipped[tostring(tier)]
	local gun = if name then LoadoutCore.ByName[name] else nil
	return if gun and gun.Tier == tier and gun.Enabled then gun else LoadoutCore.Starters[tier]
end

-- Whether the loadout owns `gun`'s look number `look`: 0 is the gun's own, everybody's; 1 on are its skins in order
-- (GunsCore.Look).
function LoadoutCore.OwnsLook(loadout: TLoadout, gun: TData.TGun, look: number): boolean
	if look == 0 then return true end
	local skin = if gun.Skins then gun.Skins[look] else nil
	local owned = if loadout.SkinsOwned then loadout.SkinsOwned[gun.Name] else nil
	return skin ~= nil and owned ~= nil and owned[skin.Name] == true
end

-- The look `gun` is held in: the number of the skin the loadout names for it, 0 for its own. A skin no longer owned,
-- or no longer in the data, is not held.
function LoadoutCore.LookOf(loadout: TLoadout, gun: TData.TGun): number
	local name = if loadout.Skins then loadout.Skins[gun.Name] else nil
	if not name then return 0 end
	for look, skin in gun.Skins or {} do
		if skin.Name == name then return if LoadoutCore.OwnsLook(loadout, gun, look) then look else 0 end
	end

	return 0
end

-- Gems from `level` to the next one of something bought for `price` Gems (0: free, priced as a starter). The class
-- abilities level on the same curve (AbilitiesCore).
function LoadoutCore.LevelCost(price: number, level: number): number
	local base = if price > 0 then price else Tune.STARTER_PRICE
	local cost = base * Tune.UPGRADE_SHARE * Tune.UPGRADE_GROWTH ^ (level - 1)
	return math.max(Tune.ROUND_TO, math.round(cost / Tune.ROUND_TO) * Tune.ROUND_TO)
end

-- Gems from `level` to the next one, nil at the top.
function LoadoutCore.UpgradeCost(gun: TData.TGun, level: number): number?
	if level >= LoadoutCore.MAX_LEVEL then return nil end
	return LoadoutCore.LevelCost(gun.Price, level)
end

-- A whole shot's damage at `level`.
function LoadoutCore.Damage(gun: TData.TGun, level: number): number
	return gun.Damage * (1 + Tune.DAMAGE_PER_LEVEL * (level - 1))
end

function LoadoutCore.DamagePerSecond(gun: TData.TGun, level: number): number
	return LoadoutCore.Damage(gun, level) / gun.FireInterval
end

-- Shots a minute.
function LoadoutCore.FireRate(gun: TData.TGun): number
	return 60 / gun.FireInterval
end

return table.freeze(LoadoutCore)
