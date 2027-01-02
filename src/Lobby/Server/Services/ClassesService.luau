-- The classes screen's requests: buying a class with Gems (AbilitiesCore.GemsPrice, TProfile.OwnedClasses), raising a class ability
-- a level with Gems, the last two with shards as well (TProfile.AbilityLevels, AbilitiesCore; MutationService sends
-- what is left of them), and wearing an owned class (TProfile.SelectedClass). Every
-- request is answered, a refused one too, so the screen waiting on it always hears back: a purchase or an upgrade with
-- the player's levels (Classes.Sync), a class with the one worn (Classes.Equipped).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local LobbyTutorialCore = require(ReplicatedStorage.Shared.Core.LobbyTutorialCore)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkClasses = NetworkMeta.Server.Classes
local ClientNetworkClasses = NetworkMeta.Client.Classes

local ClassesService = {}

-- Sends every class's ability levels and whether it is owned (Classes.Sync): one not owned at the levels it would start
-- at now (AbilitiesCore.StartLevel), so its screen shows the head start before it is bought.
function ClassesService.Sync(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end

	local classes = table.create(#DataCore.Classes.All)
	for index, class in DataCore.Classes.All do
		local isOwned = table.find(profile.OwnedClasses, class.Id) ~= nil
		local levels = AbilitiesCore.SlotLevels(profile.AbilityLevels, class)
		if not isOwned then
			local start = AbilitiesCore.StartLevel(profile.OwnedClasses, profile.AbilityLevels, class)
			for slot, level in levels do
				levels[slot] = math.max(level, start)
			end
		end
		classes[index] = { Class = class.Id, Levels = levels, Owned = isOwned }
	end

	ServerNetworkClasses.Sync.Fire(player, classes)
end

-- Whether `class` may be bought, raised or put on now: in the game, and not switched off (SwitchesCore).
local function isOffered(class: TData.TClass): boolean
	return class.Enabled and SwitchesCore.IsOn("Classes", class.Name)
end

-- Sends the class the player picked (Classes.Equipped), switched off or not: the screen knows the switches too, and
-- tells its player they play Human meanwhile.
function ClassesService.SyncEquipped(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	ServerNetworkClasses.Equipped.Fire(player, profile.SelectedClass)
end

-- The shooting range plays the class a player has now.
SwitchesCore.ObserveHeld(function()
	for _, player in Players:GetPlayers() do
		if DatabaseService.Get(player) then AbilityService.Sync(player) end
	end
end)

-- A class got from anywhere: bought here, or in a bundle or a gift, which this screen never asked for.
DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile, old: TProfile.TProfile?)
	if old and #profile.OwnedClasses ~= #old.OwnedClasses then ClassesService.Sync(player) end
end)

ClassesService.OnDataLoaded = function(player: Player)
	ClassesService.Sync(player)
	ClassesService.SyncEquipped(player)
end :: TPlayerEvents.OnDataLoaded

-- No character needed: the classes are the player's own, changed from the menu whatever their body is doing. Each check
-- is made again inside the write, on the profile as it is then. EquipmentService gives the class's own looks as the
-- profile changes.
ClientNetworkClasses.Buy.On(function(player: Player, classId: number)
	local class = DataCore.Classes.ById[classId]
	local price = if class and isOffered(class) then AbilitiesCore.GemsPrice(class) else nil
	local isBought = class ~= nil
		and price ~= nil
		and DatabaseService.Update(player, function(profile)
			if profile.Gems < price or not AbilitiesCore.GiveClass(profile, class) then return false end
			profile.Gems -= price
			AnalyticsEventsService.SetSource(profile, EEconomySources.Class, class.Name)
			return true
		end)

	-- One bought is answered as the profile changes (OnProfileChanged): a second Sync could be taken for the answer to a
	-- level asked for after it.
	if not isBought then ClassesService.Sync(player) end
end)

-- No character needed, as for Buy. Each check is made again inside the write, on the profile as it is then.
ClientNetworkClasses.Upgrade.On(function(player: Player, classId: number, slot: number)
	local class = DataCore.Classes.ById[classId]
	local ability = if class and isOffered(class) then AbilitiesCore.AbilityAt(class, slot) else nil
	if class and ability then
		DatabaseService.Update(player, function(profile)
			if not table.find(profile.OwnedClasses, class.Id) then return false end
			local level = AbilitiesCore.LevelOf(profile.AbilityLevels, class, ability)
			local cost = AbilitiesCore.UpgradeCost(class, level)
			-- The tutorial's gift costs nothing.
			if cost and LobbyTutorialCore.IsLevelFree(profile, class, slot) then cost = 0 end
			if not cost or profile.Gems < cost then return false end
			-- Last of the checks: it takes them.
			local shards = AbilitiesCore.UpgradeShards(class, level)
			if shards and not ShardsCore.Take(profile, shards) then return false end
			profile.Gems -= cost
			AnalyticsEventsService.SetSource(profile, EEconomySources.AbilityLevel, ability.Name)
			local levels = profile.AbilityLevels or {}
			levels[AbilitiesCore.LevelKey(class, ability)] = level + 1
			profile.AbilityLevels = levels
			return true
		end)
	end

	ClassesService.Sync(player)
	-- The shooting range's abilities take the new level (AbilityService.Sync).
	AbilityService.Sync(player)
end)

-- No character needed, as for Upgrade: the body there is takes the class as the profile changes (EquipmentService sizes
-- it and tells every client, HeadTagService its tag). The looks a class comes with come and go with it.
ClientNetworkClasses.Equip.On(function(player: Player, classId: number)
	local class = DataCore.Classes.ById[classId]
	if class and isOffered(class) then
		local oldId = 0
		local hasChanged = DatabaseService.Update(player, function(profile)
			if profile.SelectedClass == class.Id or not table.find(profile.OwnedClasses, class.Id) then return false end
			oldId = profile.SelectedClass
			profile.SelectedClass = class.Id
			return true
		end)
		if hasChanged then EquipmentService.ChangeClass(player, DataCore.Classes.ById[oldId], class) end
	end

	ClassesService.SyncEquipped(player)
	-- The shooting range's abilities are the new class's (AbilityService.Sync).
	AbilityService.Sync(player)
end)

return Ignis.Register(ClassesService)
