-- Each player's equipment (TProfile.Equipment, EquipmentCore) in both places: the lobby's equipment screen puts pieces
-- in their slots and picks what each slot is drawn as (a cosmetic, or bare), a match's bosses give pieces
-- (EquipmentDropsService), and every client draws what each player shows (Equipment.Worn, EquipmentWearController). A
-- match reads what the worn pieces add (StatOf), whatever is drawn.
-- Every request is answered with the player's whole equipment (Equipment.Sync), a refused one too, so the screen
-- waiting on it always hears back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(script.Parent.DatabaseService)
local bodySize = require(script.Parent.Parent.Utils.bodySize)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkEquipment = NetworkMeta.Server.Equipment
local ClientNetworkEquipment = NetworkMeta.Client.Equipment

local PIECES = DataCore.Equipment.ById

local EquipmentService = {}

-- Each loaded player's worn piece Ids, the pieces drawn on them and the look of each as everybody last heard them, and
-- the same as one string to compare.
local sent: { [Player]: { Worn: { number }, Drawn: { number }, Looks: { number }, Class: number, Key: string } } = {}
-- What each player's worn pieces add to each stat, worked out on the first ask and forgotten when their profile
-- changes: a match asks on every blow dealt and taken.
local totals: { [Player]: { [string]: number } } = {}
-- The pieces each player wears, shown or not, worked out on the first ask and forgotten with the totals: a new list
-- is a new outfit (the server's Utils/passives keeps a weapon's shaped record by it).
local wornPieces: { [Player]: { TData.TEquipment } } = {}
-- How many pieces each loaded player owned when their equipment was last sent: a profile change that gives one from
-- anywhere (a shop bundle, a code) sends it again.
local ownedCounts: { [Player]: number } = {}

-- The pieces `player` wears, one a slot that holds one, shown or not; none while their profile is not open.
function EquipmentService.WornOf(player: Player): { TData.TEquipment }
	local known = wornPieces[player]
	if known then return known end
	local profile = DatabaseService.Get(player)
	if not profile then return {} end

	known = table.freeze(EquipmentCore.WornOf(EquipmentCore.SaveOf(profile.Equipment)))
	wornPieces[player] = known
	return known
end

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

-- The pieces `save` holds by name (the everybody's ones are in no save).
local function countOwned(save: TProfile.TEquipmentSave): number
	local count = 0
	for _ in save.Owned do
		count += 1
	end

	return count
end

-- Sends the player's whole equipment (Equipment.Sync): after each of the screen's requests, and after anything else
-- that gives them a piece.
function EquipmentService.Sync(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local save = EquipmentCore.SaveOf(profile.Equipment)

	local owned, ownedLooks = {}, {}
	for _, item in EquipmentCore.All do
		if not EquipmentCore.IsOwned(save, item) then continue end
		local has = 0
		for look in item.Skins or {} do
			if EquipmentCore.OwnsLook(save, item, look) then
				has += 2 ^ (look - 1)
			end
		end
		table.insert(owned, item.Id)
		table.insert(ownedLooks, has)
	end
	local slotCount = #EquipmentCore.SLOTS
	local equipped, cosmetics, cosmeticLooks = table.create(slotCount), table.create(slotCount), table.create(slotCount)
	local hidden = 0
	for index, slot in EquipmentCore.SLOTS do
		local item = EquipmentCore.EquippedOf(save, slot)
		equipped[index] = if item then item.Id else 0
		local cosmetic, look = EquipmentCore.CosmeticOf(save, slot)
		cosmetics[index] = if cosmetic then cosmetic.Id else 0
		cosmeticLooks[index] = look
		if EquipmentCore.IsSlotHidden(save, slot) then
			hidden += 2 ^ (index - 1)
		end
	end

	ownedCounts[player] = countOwned(save)
	ServerNetworkEquipment.Sync.Fire(player, owned, ownedLooks, equipped, cosmetics, cosmeticLooks, hidden)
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

-- Gives `player` `item`'s look number `look` (one of its skins) and draws its slot as the piece in it, or as the piece
-- in its own look for 0, while the slot holds a piece (a cosmetic only dresses a piece worn). False when the piece has
-- no such look, is not owned, or nothing changed. Only the console asks for this (`gear skin`): no skin is sold or
-- given yet.
function EquipmentService.GiveLook(player: Player, item: TData.TEquipment, look: number): boolean
	local skin = if item.Skins then item.Skins[look] else nil
	if look ~= 0 and not skin then return false end

	local key = EquipmentCore.CosmeticKey(item, look)
	local hasChanged = change(player, function(save)
		if not EquipmentCore.IsOwned(save, item) then return false end
		local cosmetics = save.Cosmetics or {}
		local isPutOn = EquipmentCore.EquippedOf(save, item.Slot) ~= nil and cosmetics[item.Slot] ~= key
		if not isPutOn and EquipmentCore.OwnsLook(save, item, look) then return false end
		if isPutOn then
			cosmetics[item.Slot] = key
			save.Cosmetics = cosmetics
		end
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

-- The Ids of the pieces `save` wears, which count whatever is drawn (every client shapes everybody's weapons by them:
-- PassivesCore.Shape); and of the pieces drawn on the avatar in slot order, with the look each is drawn in.
local function wornOf(save: TProfile.TEquipmentSave): ({ number }, { number }, { number })
	local worn, drawn, looks = {}, {}, {}
	for _, slot in EquipmentCore.SLOTS do
		local item = EquipmentCore.EquippedOf(save, slot)
		if item then table.insert(worn, item.Id) end
		local shown, look = EquipmentCore.DrawnOf(save, slot)
		if not shown then continue end
		table.insert(drawn, shown.Id)
		table.insert(looks, look)
	end

	return worn, drawn, looks
end

-- The body `player`'s class gives them (TClass.BodySize: the Minotaur's a little bigger), on the character they have
-- now. The class is part of what a player wears, so it is sized here: as the profile loads, as a character does, and
-- when the class changes.
local function sizeBody(player: Player, classId: number)
	local character = player.Character
	local class = DataCore.Classes.ById[classId]
	if not character or not class then return end
	bodySize.Set(character, class.BodySize or 1)
end

local function broadcast(player: Player, profile: TProfile.TProfile)
	local worn, drawn, looks = wornOf(EquipmentCore.SaveOf(profile.Equipment))
	local class = profile.SelectedClass
	local key = `{table.concat(worn, ",")}/{table.concat(drawn, ",")}/{table.concat(looks, ",")}/{class}`
	local last = sent[player]
	if last and last.Key == key then return end
	sent[player] = { Worn = worn, Drawn = drawn, Looks = looks, Class = class, Key = key }
	ServerNetworkEquipment.Worn.FireAll(player, worn, drawn, looks, class)
	if not last or last.Class ~= class then sizeBody(player, class) end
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
		ServerNetworkEquipment.Worn.Fire(player, other, last.Worn, last.Drawn, last.Looks, last.Class)
	end
end :: TPlayerEvents.OnDataLoaded

-- A new body (a spawn, a revive) is its class's size from the start; one loaded before its profile is sized as the
-- profile opens (broadcast).
EquipmentService.OnCharacterAdded = function(character)
	local player = Players:GetPlayerFromCharacter(character)
	local last = if player then sent[player] else nil
	if player and last then sizeBody(player, last.Class) end
end :: TCharacterEvents.OnCharacterAdded

EquipmentService.OnPlayerDisconnected = function(player: Player)
	sent[player] = nil
	totals[player] = nil
	wornPieces[player] = nil
	ownedCounts[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile)
	totals[player] = nil
	wornPieces[player] = nil
	-- A write before the profile is announced is told by OnDataLoaded.
	if sent[player] == nil then return end
	broadcast(player, profile)
	if countOwned(EquipmentCore.SaveOf(profile.Equipment)) ~= ownedCounts[player] then EquipmentService.Sync(player) end
end)

-- The handlers need no character: the equipment is the player's own, changed from the menu whatever their body is
-- doing. A change is a look and a choice, not a grant, so the next save carries it.
ClientNetworkEquipment.Equip.On(function(player: Player, itemId: number)
	local item = PIECES[itemId]
	if item then
		change(player, function(save)
			if not EquipmentCore.IsOwned(save, item) or EquipmentCore.IsEquipped(save, item) then return false end
			save.Equipped[item.Slot] = item.Name
			-- An empty COSMETICS slot takes the piece put in: the look stays when another piece is equipped there later.
			if not EquipmentCore.CosmeticOf(save, item.Slot) and not EquipmentCore.IsSlotHidden(save, item.Slot) then
				local cosmetics = save.Cosmetics or {}
				cosmetics[item.Slot] = item.Name
				save.Cosmetics = cosmetics
			end
			return true
		end)
	end

	EquipmentService.Sync(player)
end)

-- The slot's cosmetic goes with the piece: a cosmetic only dresses a piece worn.
ClientNetworkEquipment.Unequip.On(function(player: Player, itemId: number)
	local item = PIECES[itemId]
	if item then
		change(player, function(save)
			if not EquipmentCore.IsEquipped(save, item) then return false end
			save.Equipped[item.Slot] = ""
			if save.Cosmetics then save.Cosmetics[item.Slot] = nil end
			return true
		end)
	end

	EquipmentService.Sync(player)
end)

ClientNetworkEquipment.Show.On(function(player: Player, slotNumber: number, isShown: boolean)
	local slot = EquipmentCore.SLOTS[slotNumber]
	if slot then
		change(player, function(save)
			if EquipmentCore.IsSlotHidden(save, slot) ~= isShown then return false end
			save.Hidden[slot] = if isShown then nil else true
			return true
		end)
	end

	EquipmentService.Sync(player)
end)

-- A look picked is shown: a hidden slot is drawn again. A slot holding nothing takes no cosmetic.
ClientNetworkEquipment.Cosmetic.On(function(player: Player, slotNumber: number, itemId: number, look: number)
	local slot = EquipmentCore.SLOTS[slotNumber]
	local item = PIECES[itemId]
	if slot and (itemId == 0 or item) then
		change(player, function(save)
			local cosmetics = save.Cosmetics or {}
			if not item then
				if cosmetics[slot] == nil then return false end
				cosmetics[slot] = nil
				save.Cosmetics = cosmetics
				return true
			end
			if item.Slot ~= slot or not EquipmentCore.IsOwned(save, item) then return false end
			if not EquipmentCore.EquippedOf(save, slot) then return false end
			if not EquipmentCore.OwnsLook(save, item, look) then return false end
			local key = EquipmentCore.CosmeticKey(item, look)
			if cosmetics[slot] == key and not EquipmentCore.IsSlotHidden(save, slot) then return false end
			cosmetics[slot] = key
			save.Cosmetics = cosmetics
			save.Hidden[slot] = nil
			return true
		end)
	end

	EquipmentService.Sync(player)
end)

return Ignis.Register(EquipmentService)
