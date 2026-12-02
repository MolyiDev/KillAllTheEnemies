-- Each player's equipment (TProfile.Equipment, EquipmentCore) in both places: the lobby's equipment screen puts pieces
-- in their slots and on or off the avatar, a match's bosses give pieces (EquipmentDropsService), and every client draws
-- what each player wears (Equipment.Worn, EquipmentWearController). A match reads what the worn pieces add (StatOf).
-- Every request is answered with the player's whole equipment (Equipment.Sync), a refused one too, so the screen
-- waiting on it always hears back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(script.Parent.DatabaseService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkEquipment = NetworkMeta.Server.Equipment
local ClientNetworkEquipment = NetworkMeta.Client.Equipment

local PIECES = DataCore.Equipment.ById

local EquipmentService = {}

-- Each loaded player's worn and shown piece Ids and the look of each as everybody last heard them, and the same as
-- one string to compare.
local sent: { [Player]: { Worn: { number }, Looks: { number }, Key: string } } = {}
-- What each player's worn pieces add to each stat, worked out on the first ask and forgotten when their profile
-- changes: a match asks on every blow dealt and taken.
local totals: { [Player]: { [string]: number } } = {}

-- What the pieces `player` wears add to `stat`, a whole set's own with them; 0 while their profile is not open.
function EquipmentService.StatOf(player: Player, stat: TData.TEquipmentStat): number
	local known = totals[player]
	local total = if known then known[stat] else nil
	if total then return total end
	local profile = DatabaseService.Get(player)
	if not profile then return 0 end

	total = EquipmentCore.StatOf(EquipmentCore.SaveOf(profile.Equipment), stat)
	if not known then
		known = {}
		totals[player] = known
	end
	known[stat] = total
	return total
end

-- Sends the player's whole equipment (Equipment.Sync): after each of the screen's requests, and after anything else
-- that gives them a piece.
function EquipmentService.Sync(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local save = EquipmentCore.SaveOf(profile.Equipment)

	local owned, hidden, looks, ownedLooks = {}, {}, {}, {}
	for _, item in EquipmentCore.All do
		if not EquipmentCore.IsShown(save, item) then table.insert(hidden, item.Id) end
		if not EquipmentCore.IsOwned(save, item) then continue end
		local has = 0
		for look in item.Skins or {} do
			if EquipmentCore.OwnsLook(save, item, look) then
				has += 2 ^ (look - 1)
			end
		end
		table.insert(owned, item.Id)
		table.insert(looks, EquipmentCore.LookOf(save, item))
		table.insert(ownedLooks, has)
	end
	local equipped = table.create(#EquipmentCore.SLOTS)
	for index, slot in EquipmentCore.SLOTS do
		local item = EquipmentCore.EquippedOf(save, slot)
		equipped[index] = if item then item.Id else 0
	end

	ServerNetworkEquipment.Sync.Fire(player, owned, equipped, hidden, looks, ownedLooks)
end

-- Changes `player`'s save through `mutate` (on a clone of it), which returns false to change nothing. Returns whether
-- it changed. The checks are made inside, on the profile as it is then.
local function change(player: Player, mutate: (save: TProfile.TEquipmentSave) -> boolean): boolean
	return DatabaseService.Update(player, function(profile)
		-- The draft is a deep clone already; a profile with no save yet starts from an empty one.
		local save = profile.Equipment or DatabaseService.DeepClone(EquipmentCore.EMPTY)
		if not mutate(save) then return false end
		profile.Equipment = save
		return true
	end)
end

-- Gives `player` `item` for good. Returns whether it is new to them.
function EquipmentService.Grant(player: Player, item: TData.TEquipment): boolean
	local isNew = change(player, function(save)
		if EquipmentCore.IsOwned(save, item) then return false end
		save.Owned[item.Name] = true
		return true
	end)
	if not isNew then return false end

	EquipmentService.Sync(player)
	return true
end

-- Gives `player` `item`'s look number `look` (one of its skins) and wears the piece in it, or wears it in its own
-- again for 0. False when the piece has no such look, is not owned, or nothing changed. Only the console asks for
-- this (`gear skin`): no skin is sold or given yet.
function EquipmentService.GiveLook(player: Player, item: TData.TEquipment, look: number): boolean
	local skin = if item.Skins then item.Skins[look] else nil
	if look ~= 0 and not skin then return false end

	local hasChanged = change(player, function(save)
		if not EquipmentCore.IsOwned(save, item) then return false end
		if EquipmentCore.LookOf(save, item) == look and EquipmentCore.OwnsLook(save, item, look) then return false end
		local skins = save.Skins or {}
		skins[item.Name] = if skin then skin.Name else nil
		save.Skins = skins
		if skin then
			local ownedSkins = save.SkinsOwned or {}
			local ofPiece = ownedSkins[item.Name] or {}
			ofPiece[skin.Name] = true
			ownedSkins[item.Name] = ofPiece
			save.SkinsOwned = ownedSkins
		end
		return true
	end)
	if hasChanged then EquipmentService.Sync(player) end

	return hasChanged
end

-- The Ids of the pieces `save` wears and shows, in slot order, and the look each is worn in.
local function wornOf(save: TProfile.TEquipmentSave): ({ number }, { number })
	local worn, looks = {}, {}
	for _, slot in EquipmentCore.SLOTS do
		local item = EquipmentCore.EquippedOf(save, slot)
		if not item or not EquipmentCore.IsShown(save, item) then continue end
		table.insert(worn, item.Id)
		table.insert(looks, EquipmentCore.LookOf(save, item))
	end

	return worn, looks
end

local function broadcast(player: Player, profile: TProfile.TProfile)
	local worn, looks = wornOf(EquipmentCore.SaveOf(profile.Equipment))
	local key = `{table.concat(worn, ",")}/{table.concat(looks, ",")}`
	local last = sent[player]
	if last and last.Key == key then return end
	sent[player] = { Worn = worn, Looks = looks, Key = key }
	ServerNetworkEquipment.Worn.FireAll(player, worn, looks)
end

EquipmentService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	EquipmentService.Sync(player)

	-- Told even when it is none: a client sets the first word it hears for a player straight on
	-- (EquipmentWearController), so every client must hear it before any change.
	broadcast(player, profile)
	for other, last in sent do
		if other == player or other.Parent ~= Players then continue end
		ServerNetworkEquipment.Worn.Fire(player, other, last.Worn, last.Looks)
	end
end :: TPlayerEvents.OnDataLoaded

EquipmentService.OnPlayerDisconnected = function(player: Player)
	sent[player] = nil
	totals[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile)
	totals[player] = nil
	-- A write before the profile is announced is told by OnDataLoaded.
	if sent[player] == nil then return end
	broadcast(player, profile)
end)

-- The handlers need no character: the equipment is the player's own, changed from the menu whatever their body is
-- doing. A change is a look and a choice, not a grant, so the next save carries it.
ClientNetworkEquipment.Equip.On(function(player: Player, itemId: number, look: number)
	local item = PIECES[itemId]
	if item then
		change(player, function(save)
			if not EquipmentCore.IsOwned(save, item) or not EquipmentCore.OwnsLook(save, item, look) then
				return false
			end
			local isWorn = EquipmentCore.IsEquipped(save, item)
			local isInLook = EquipmentCore.LookOf(save, item) == look
			if isWorn and isInLook then return false end
			save.Equipped[item.Slot] = item.Name
			if not isInLook then
				local skins = save.Skins or {}
				skins[item.Name] = if look == 0 then nil else (item.Skins :: { TData.TEquipmentSkin })[look].Name
				save.Skins = skins
			end
			return true
		end)
	end

	EquipmentService.Sync(player)
end)

ClientNetworkEquipment.Unequip.On(function(player: Player, itemId: number)
	local item = PIECES[itemId]
	if item then
		change(player, function(save)
			if not EquipmentCore.IsEquipped(save, item) then return false end
			save.Equipped[item.Slot] = ""
			return true
		end)
	end

	EquipmentService.Sync(player)
end)

ClientNetworkEquipment.Show.On(function(player: Player, itemId: number, isShown: boolean)
	local item = PIECES[itemId]
	if item then
		change(player, function(save)
			if not EquipmentCore.IsOwned(save, item) or EquipmentCore.IsShown(save, item) == isShown then
				return false
			end
			save.Hidden[item.Name] = if isShown then nil else true
			return true
		end)
	end

	EquipmentService.Sync(player)
end)

return Ignis.Register(EquipmentService)
