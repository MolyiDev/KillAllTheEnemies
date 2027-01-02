-- The loadout's rules, the same on both sides: one gun a tier, the starters owned by everybody, a gun's level and what
-- the next one costs and adds. The profile keeps guns by Name (TProfile.Loadout); the wire carries their Ids.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

type TLoadout = typeof((({} :: any) :: TProfile.TProfile).Loadout)

local Tune = table.freeze({
	-- Each level past the first adds this share of the gun's base damage.
	DAMAGE_PER_LEVEL = 0.1,
	-- The first upgrade costs this share of the gun's price, each one after it GROWTH times the one before; a starter
	-- is priced as STARTER_PRICES, by its tier (two thirds of the tier's first paid gun: raised to the top it is worth
	-- about that gun, so it costs about what that gun does). Rounded to ROUND_TO Gems.
	UPGRADE_SHARE = 0.12,
	UPGRADE_GROWTH = 1.5,
	STARTER_PRICES = { 500, 1500, 2700, 8000 },
	ROUND_TO = 25,
	-- The levels that ask for shards beside their Gems, by the level they reach: this share of the gun's price in
	-- shards (ShardsCore). Balance.md section 16.
	SHARD_SHARES = { [5] = 0.1, [6] = 0.2 } :: { [number]: number },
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

-- What each level asks for in shards, gun -> the level it reaches -> its costs. Worked out once, so a screen reading
-- one sees the same table until it changes.
local shardCosts: { [TData.TGun]: { [number]: { ShardsCore.TCost } } } = {}

-- Whether `gun` is one Gems buy: never a free starter, nor one kept for a bundle, the daily rewards, Plus members, the
-- free rewards, an achievement or the black market alone. Whether it is on sale now is SwitchesCore's.
function LoadoutCore.IsForGems(gun: TData.TGun): boolean
	return gun.Price > 0
		and not gun.Bundle
		and not gun.IsDailyPrize
		and not gun.IsPlus
		and not gun.IsFreeReward
		and not gun.IsBlackMarket
		and not gun.Achievement
end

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
-- (GunsCore.Look). The gold one is owned with the donation that gives them all.
function LoadoutCore.OwnsLook(loadout: TLoadout, gun: TData.TGun, look: number): boolean
	if look == 0 then return true end
	local skin = if gun.Skins then gun.Skins[look] else nil
	if skin and skin.IsGold then return loadout.HasGold == true end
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

-- Gems from `level` to the next one of something worth `price` Gems. The class abilities level on the same curve
-- (AbilitiesCore).
function LoadoutCore.LevelCost(price: number, level: number): number
	local cost = price * Tune.UPGRADE_SHARE * Tune.UPGRADE_GROWTH ^ (level - 1)
	return math.max(Tune.ROUND_TO, math.round(cost / Tune.ROUND_TO) * Tune.ROUND_TO)
end

-- Gems from `level` to the next one, nil at the top.
function LoadoutCore.UpgradeCost(gun: TData.TGun, level: number): number?
	if level >= LoadoutCore.MAX_LEVEL then return nil end
	return LoadoutCore.LevelCost(if gun.Price > 0 then gun.Price else Tune.STARTER_PRICES[gun.Tier], level)
end

-- The shards from `level` to the next one, over its Gems: nil for a level that asks for none, as every level of a
-- starter does.
function LoadoutCore.UpgradeShards(gun: TData.TGun, level: number): { ShardsCore.TCost }?
	return if shardCosts[gun] then shardCosts[gun][level + 1] else nil
end

-- Whether any gun's level after `level` asks for shards.
function LoadoutCore.HasShards(level: number): boolean
	return Tune.SHARD_SHARES[level + 1] ~= nil
end

-- `worth` Gems in shards of `kinds`, as each level that asks for shards asks for them, by the level it reaches. The
-- class abilities share it (AbilitiesCore). `least`: the fewest the whole price could be, each level asking its share.
function LoadoutCore.LevelShards(
	worth: number,
	kinds: { number },
	timeShare: number,
	least: number?
): { [number]: { ShardsCore.TCost } }
	local byLevel: { [number]: { ShardsCore.TCost } } = {}
	for level, share in Tune.SHARD_SHARES do
		local costs = ShardsCore.Price(worth, kinds, timeShare * share, (least or 0) * share)
		if costs then byLevel[level] = costs end
	end

	return table.freeze(byLevel)
end

-- What a gun's every blow is times at `level`, in a run and on the range alike.
function LoadoutCore.DamageScale(level: number): number
	return 1 + Tune.DAMAGE_PER_LEVEL * (level - 1)
end

-- A whole shot's damage at `level`.
function LoadoutCore.Damage(gun: TData.TGun, level: number): number
	return gun.Damage * LoadoutCore.DamageScale(level)
end

function LoadoutCore.DamagePerSecond(gun: TData.TGun, level: number): number
	return LoadoutCore.Damage(gun, level) / gun.FireInterval
end

-- Shots a minute.
function LoadoutCore.FireRate(gun: TData.TGun): number
	return 60 / gun.FireInterval
end

for _, gun in DataCore.Weapons.Every do
	local kinds = ShardsCore.GUN_KINDS[gun.Name]
	if kinds then shardCosts[gun] = LoadoutCore.LevelShards(gun.Price, kinds, ShardsCore.TimeShare(gun)) end
end

return table.freeze(LoadoutCore)
