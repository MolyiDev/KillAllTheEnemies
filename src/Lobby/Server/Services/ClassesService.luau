-- The classes screen's requests: raising a class ability a level with Gems (TProfile.AbilityLevels, AbilitiesCore), and
-- wearing an owned class (TProfile.SelectedClass). Every request is answered, a refused one too, so the screen waiting
-- on it always hears back: an upgrade with the player's levels (Classes.Sync), a class with the one worn
-- (Classes.Equipped).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkClasses = NetworkMeta.Server.Classes
local ClientNetworkClasses = NetworkMeta.Client.Classes

local ClassesService = {}

-- Sends every class's ability levels and whether it is owned (Classes.Sync).
function ClassesService.Sync(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end

	local classes = table.create(#DataCore.Classes.All)
	for index, class in DataCore.Classes.All do
		classes[index] = {
			Class = class.Id,
			Levels = AbilitiesCore.SlotLevels(profile.AbilityLevels, class),
			Owned = table.find(profile.OwnedClasses, class.Id) ~= nil,
		}
	end

	ServerNetworkClasses.Sync.Fire(player, classes)
end

-- Sends the class the player wears (Classes.Equipped).
function ClassesService.SyncEquipped(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	ServerNetworkClasses.Equipped.Fire(player, profile.SelectedClass)
end

-- Sends the classes whose marks the player draws off (Classes.MarksHidden).
function ClassesService.SyncMarks(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end

	local hiddenMarks = profile.HiddenMarks or {}
	local hidden = {}
	for _, class in DataCore.Classes.All do
		if hiddenMarks[class.Name] then table.insert(hidden, class.Id) end
	end

	ServerNetworkClasses.MarksHidden.Fire(player, hidden)
end

ClassesService.OnDataLoaded = function(player: Player)
	ClassesService.Sync(player)
	ClassesService.SyncEquipped(player)
	ClassesService.SyncMarks(player)
end :: TPlayerEvents.OnDataLoaded

-- No character needed: the levels are the player's own, changed from the menu whatever their body is doing. Each check
-- is made again inside the write, on the profile as it is then.
ClientNetworkClasses.Upgrade.On(function(player: Player, classId: number, slot: number)
	local class = DataCore.Classes.ById[classId]
	local ability = if class then AbilitiesCore.AbilityAt(class, slot) else nil
	if class and ability then
		DatabaseService.Update(player, function(profile)
			if not table.find(profile.OwnedClasses, class.Id) then return false end
			local level = AbilitiesCore.LevelOf(profile.AbilityLevels, class, ability)
			local cost = AbilitiesCore.UpgradeCost(level)
			if not cost or profile.Gems < cost then return false end
			profile.Gems -= cost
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
-- it and tells every client its marks, HeadTagService its tag). A class's aura comes and goes with it.
ClientNetworkClasses.Equip.On(function(player: Player, classId: number)
	local class = DataCore.Classes.ById[classId]
	if class then
		local oldId = 0
		local hasChanged = DatabaseService.Update(player, function(profile)
			if profile.SelectedClass == class.Id or not table.find(profile.OwnedClasses, class.Id) then return false end
			oldId = profile.SelectedClass
			profile.SelectedClass = class.Id
			return true
		end)
		if hasChanged then EquipmentService.ChangeClassAura(player, DataCore.Classes.ById[oldId], class) end
	end

	ClassesService.SyncEquipped(player)
	-- The shooting range's abilities are the new class's (AbilityService.Sync).
	AbilityService.Sync(player)
end)

-- No character needed, as for Equip: every client hears the marks drawn or not as the profile changes
-- (EquipmentService's Worn).
ClientNetworkClasses.ShowMarks.On(function(player: Player, classId: number, isShown: boolean)
	local class = DataCore.Classes.ById[classId]
	if class and AbilitiesCore.HasMarks(class) then
		DatabaseService.Update(player, function(profile)
			if not table.find(profile.OwnedClasses, class.Id) then return false end
			local hidden = profile.HiddenMarks or {}
			if (hidden[class.Name] ~= true) == isShown then return false end
			hidden[class.Name] = if isShown then nil else true
			profile.HiddenMarks = hidden
			return true
		end)
	end

	ClassesService.SyncMarks(player)
end)

return Ignis.Register(ClassesService)
