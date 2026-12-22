-- The weapons screen's purchases (TProfile.Loadout, LoadoutCore): buying a gun with Gems, claiming one Roblox Plus
-- members get for free, putting an owned one in its tier in one of its owned looks, raising one a level (the last two
-- for shards as well: MutationService sends what is left of them as the profile changes), and wearing
-- one on the back (BackGunService tells everybody). Every request is answered with the player's whole loadout
-- (Loadout.Sync), a refused one too, so the screen waiting on it always hears back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local BackGunService = require(script.Parent.BackGunService)
local RangeService = require(script.Parent.RangeService)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local ShopService = require(ServerScriptService.GlobalServer.Services.ShopService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local LobbyTutorialCore = require(ReplicatedStorage.Shared.Core.LobbyTutorialCore)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkLoadout = NetworkMeta.Server.Loadout
local ClientNetworkLoadout = NetworkMeta.Client.Loadout

local LoadoutService = {}

-- Whether each player owned the gold skins at their last Sync.
local hadGold: { [Player]: boolean } = {}

-- Sends the player's whole loadout (Loadout.Sync): after each of the screen's requests, and after anything else that
-- gives him a gun.
function LoadoutService.Sync(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end

	local loadout = profile.Loadout
	local owned, levels, looks, ownedLooks = {}, {}, {}, {}
	local count = 0
	for _, gun in DataCore.Weapons.All do
		local level = LoadoutCore.LevelOf(loadout.Owned, gun)
		if not level then continue end
		local has = 0
		for look in gun.Skins or {} do
			if LoadoutCore.OwnsLook(loadout, gun, look) then
				has += 2 ^ (look - 1)
			end
		end
		count += 1
		owned[count] = gun.Id
		levels[count] = level
		looks[count] = LoadoutCore.LookOf(loadout, gun)
		ownedLooks[count] = has
	end

	local equipped = table.create(LoadoutCore.TIERS)
	for tier = 1, LoadoutCore.TIERS do
		-- The pick, switched off or not: the screen knows the switches too, and tells its player which are off.
		equipped[tier] = LoadoutCore.PickedOf(profile.Loadout.Equipped, tier).Id
	end

	hadGold[player] = loadout.HasGold == true
	local shown = BackGunService.ShownOf(profile)
	ServerNetworkLoadout.Sync.Fire(player, owned, levels, equipped, if shown then shown.Id else 0, looks, ownedLooks)
end

-- Whether `gun` may be bought, claimed, levelled or put on now: in the game, and not switched off (SwitchesCore).
local function isOffered(gun: TData.TGun): boolean
	return gun.Enabled and SwitchesCore.IsOn("Weapons", gun.Name)
end

-- Gives `player` `gun`'s look number `look` (one of its skins) and holds the gun in it, or holds it in its own
-- again for 0. False when the gun has no such look, is not owned, or nothing changed. Only the console asks for this
-- (`weapons skin`): the gold is given with a donation (LeaderboardService), and no other skin is sold or given yet.
function LoadoutService.GiveLook(player: Player, gun: TData.TGun, look: number): boolean
	local skin = if gun.Skins then gun.Skins[look] else nil
	if look ~= 0 and not skin then return false end

	local hasChanged = DatabaseService.Update(player, function(profile)
		local loadout = profile.Loadout
		if not LoadoutCore.LevelOf(loadout.Owned, gun) then return false end
		if LoadoutCore.LookOf(loadout, gun) == look and LoadoutCore.OwnsLook(loadout, gun, look) then return false end
		local skins = loadout.Skins or {}
		skins[gun.Name] = if skin then skin.Name else nil
		loadout.Skins = skins
		if skin and skin.IsGold then
			loadout.HasGold = true
		elseif skin then
			local ownedSkins = loadout.SkinsOwned or {}
			local ofGun = ownedSkins[gun.Name] or {}
			ofGun[skin.Name] = true
			ownedSkins[gun.Name] = ofGun
			loadout.SkinsOwned = ownedSkins
		end
		return true
	end)
	if hasChanged then RangeService.LookChanged(player) end

	return hasChanged == true
end

-- A weapon switched off leaves the range's hands for its tier's starter, and comes back with its switch.
SwitchesCore.ObserveHeld(function()
	for _, player in Players:GetPlayers() do
		RangeService.LoadoutChanged(player)
	end
end)

-- A donation that gives the gold skins opens them on the weapons screen at once.
DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile)
	local sent = hadGold[player]
	if sent ~= nil and sent ~= (profile.Loadout.HasGold == true) then LoadoutService.Sync(player) end
end)

LoadoutService.OnPlayerDisconnected = function(player: Player)
	hadGold[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

LoadoutService.OnDataLoaded = function(player: Player)
	LoadoutService.Sync(player)
end :: TPlayerEvents.OnDataLoaded

-- The handlers need no character: the loadout is the player's own, changed from the menu whatever his body is doing.
-- Each check is made again inside the write, on the profile as it is then.
ClientNetworkLoadout.Buy.On(function(player: Player, gunId: number)
	local gun = DataCore.Weapons.ById[gunId]
	-- A gun kept for a shop bundle (TGun.Bundle), the daily rewards (TGun.IsDailyPrize), Plus members (TGun.IsPlus),
	-- the free rewards (TGun.IsFreeReward) or the black market alone (TGun.IsBlackMarket) is never sold for Gems, nor
	-- is a disabled one.
	local hasBought = gun ~= nil
		and isOffered(gun)
		and gun.Bundle == nil
		and not gun.IsDailyPrize
		and not gun.IsPlus
		and not gun.IsFreeReward
		and not gun.IsBlackMarket
		and DatabaseService.Update(player, function(profile)
			if LoadoutCore.LevelOf(profile.Loadout.Owned, gun) then return false end
			-- The tutorial's gift costs nothing.
			local price = LobbyTutorialCore.PriceOf(profile, gun)
			if profile.Gems < price then return false end
			profile.Gems -= price
			AnalyticsEventsService.SetSource(profile, EEconomySources.Weapon, gun.Name)
			profile.Loadout.Owned[gun.Name] = 1
			profile.Loadout.Equipped[tostring(gun.Tier)] = gun.Name
			return true
		end)

	if hasBought then RangeService.LoadoutChanged(player) end
	LoadoutService.Sync(player)
end)

-- A gun Roblox Plus members get for free, claimed by a member: kept for good once claimed, as a gun bought is.
ClientNetworkLoadout.Claim.On(function(player: Player, gunId: number)
	local gun = DataCore.Weapons.ById[gunId]
	local hasClaimed = gun ~= nil
		and isOffered(gun)
		and gun.IsPlus == true
		and ShopService.IsPlusMember(player)
		and DatabaseService.Update(player, function(profile)
			if LoadoutCore.LevelOf(profile.Loadout.Owned, gun) then return false end
			profile.Loadout.Owned[gun.Name] = 1
			profile.Loadout.Equipped[tostring(gun.Tier)] = gun.Name
			return true
		end)

	if hasClaimed then RangeService.LoadoutChanged(player) end
	LoadoutService.Sync(player)
end)

ClientNetworkLoadout.Equip.On(function(player: Player, gunId: number, look: number)
	local gun = DataCore.Weapons.ById[gunId]
	local hasEquipped = gun ~= nil
		and isOffered(gun)
		and DatabaseService.Update(player, function(profile)
			local loadout = profile.Loadout
			if not LoadoutCore.LevelOf(loadout.Owned, gun) then return false end
			if not LoadoutCore.OwnsLook(loadout, gun, look) then return false end
			local isHeld = LoadoutCore.PickedOf(loadout.Equipped, gun.Tier) == gun
			local isInLook = LoadoutCore.LookOf(loadout, gun) == look
			if isHeld and isInLook then return false end
			-- A starter is what an empty tier holds, so putting one back is clearing the tier.
			loadout.Equipped[tostring(gun.Tier)] = if gun.Price == 0 then nil else gun.Name
			if not isInLook then
				local skins = loadout.Skins or {}
				skins[gun.Name] = if look == 0 then nil else (gun.Skins :: { TData.TGunSkin })[look].Name
				loadout.Skins = skins
			end
			return true
		end)

	if hasEquipped then
		RangeService.LoadoutChanged(player)
		RangeService.LookChanged(player)
	end
	LoadoutService.Sync(player)
end)

ClientNetworkLoadout.Upgrade.On(function(player: Player, gunId: number)
	local gun = DataCore.Weapons.ById[gunId]
	if gun and isOffered(gun) then
		DatabaseService.Update(player, function(profile)
			local level = LoadoutCore.LevelOf(profile.Loadout.Owned, gun)
			if not level then return false end
			local cost = LoadoutCore.UpgradeCost(gun, level)
			if not cost or profile.Gems < cost then return false end
			-- Last of the checks: it takes them.
			local shards = LoadoutCore.UpgradeShards(gun, level)
			if shards and not ShardsCore.Take(profile, shards) then return false end
			profile.Gems -= cost
			AnalyticsEventsService.SetSource(profile, EEconomySources.WeaponLevel, gun.Name)
			profile.Loadout.Owned[gun.Name] = level + 1
			return true
		end)
	end

	LoadoutService.Sync(player)
end)

-- 0 takes the gun off the back.
ClientNetworkLoadout.Show.On(function(player: Player, gunId: number)
	local gun = DataCore.Weapons.ById[gunId]
	if (gun and isOffered(gun)) or gunId == 0 then
		DatabaseService.Update(player, function(profile)
			if gun and not LoadoutCore.LevelOf(profile.Loadout.Owned, gun) then return false end
			local name = if gun then gun.Name else nil
			if profile.Loadout.Shown == name then return false end
			profile.Loadout.Shown = name
			return true
		end)
	end

	LoadoutService.Sync(player)
end)

return Ignis.Register(LoadoutService)
