-- What a console command gives a player to keep, or takes back, as changes to their profile's draft (DatabaseService.Update),
-- for every command that does either in both places. Each answers how many things changed. Equipment, cosmetics and the
-- store's offers are their own services' to change (EquipmentService, ShopService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local savedThings = {}

-- Every one of a kind, as a command's word for it.
savedThings.ALL = "all"

-- Each of `collection` that `word` (an ids enum's key, lowercased) names: every one for "all".
function savedThings.Named(ids: any, collection: any, word: string): { any }
	local found = {}
	for key, id in ids :: { [string]: number } do
		if word ~= savedThings.ALL and string.lower(key) ~= word then continue end
		local data = collection.ById[id]
		if data then table.insert(found, data) end
	end

	return found
end

function savedThings.GunsNamed(word: string): { TData.TGun }
	return savedThings.Named(EWeaponsIds, DataCore.Weapons, word)
end

function savedThings.ClassesNamed(word: string): { TData.TClass }
	return savedThings.Named(EClassesIds, DataCore.Classes, word)
end

-- Owns `guns` at the top level.
function savedThings.GiveGuns(profile: TProfile.TProfile, guns: { TData.TGun }): number
	local owned = profile.Loadout.Owned
	local given = 0
	for _, gun in guns do
		if owned[gun.Name] == LoadoutCore.MAX_LEVEL then continue end
		owned[gun.Name] = LoadoutCore.MAX_LEVEL
		given += 1
	end

	return given
end

-- Owns `guns` at `level` (1 to LoadoutCore.MAX_LEVEL), lower than they were too. A starter at 1 is only everybody's.
function savedThings.SetGunLevels(profile: TProfile.TProfile, guns: { TData.TGun }, level: number): number
	local owned = profile.Loadout.Owned
	local changed = 0
	for _, gun in guns do
		local saved = if gun.Price == 0 and level == 1 then nil else level
		if owned[gun.Name] == saved then continue end
		owned[gun.Name] = saved
		changed += 1
	end

	return changed
end

-- A starter is everybody's: it only loses its levels. Out of the tier it was picked for, and off the back.
function savedThings.TakeGuns(profile: TProfile.TProfile, guns: { TData.TGun }): number
	local loadout = profile.Loadout
	local taken = 0
	for _, gun in guns do
		if not loadout.Owned[gun.Name] then continue end
		loadout.Owned[gun.Name] = nil
		taken += 1
		if gun.Price == 0 then continue end
		local tier = tostring(gun.Tier)
		if loadout.Equipped[tier] == gun.Name then loadout.Equipped[tier] = nil end
		if loadout.Shown == gun.Name then loadout.Shown = nil end
	end

	return taken
end

-- Owns `classes` with every ability at the top level.
function savedThings.GiveClasses(profile: TProfile.TProfile, classes: { TData.TClass }): number
	local levels = profile.AbilityLevels or {}
	local given = 0
	for _, class in classes do
		local isChanged = false
		if not table.find(profile.OwnedClasses, class.Id) then
			table.insert(profile.OwnedClasses, class.Id)
			isChanged = true
		end
		for slot = 1, #class.Abilities + 1 do
			local key = AbilitiesCore.LevelKey(class, AbilitiesCore.AbilityAt(class, slot) :: TData.TAbility)
			if levels[key] == AbilitiesCore.MAX_LEVEL then continue end
			levels[key] = AbilitiesCore.MAX_LEVEL
			isChanged = true
		end
		if isChanged then
			given += 1
		end
	end
	profile.AbilityLevels = levels

	return given
end

-- Owns `classes` with every ability at `level` (1 to AbilitiesCore.MAX_LEVEL), lower than they were too. Level 1 is
-- not saved (AbilitiesCore.LevelOf).
function savedThings.SetClassLevels(profile: TProfile.TProfile, classes: { TData.TClass }, level: number): number
	local levels = profile.AbilityLevels or {}
	local saved = if level > 1 then level else nil
	local changed = 0
	for _, class in classes do
		local isChanged = false
		if not table.find(profile.OwnedClasses, class.Id) then
			table.insert(profile.OwnedClasses, class.Id)
			isChanged = true
		end
		for slot = 1, #class.Abilities + 1 do
			local key = AbilitiesCore.LevelKey(class, AbilitiesCore.AbilityAt(class, slot) :: TData.TAbility)
			if levels[key] == saved then continue end
			levels[key] = saved
			isChanged = true
		end
		if isChanged then
			changed += 1
		end
	end
	profile.AbilityLevels = if next(levels) then levels else nil

	return changed
end

-- Owns `class` and plays it. Returns the class played before, nil when it was this one already.
function savedThings.PlayClass(profile: TProfile.TProfile, class: TData.TClass): number?
	AbilitiesCore.GiveClass(profile, class)
	local before = profile.SelectedClass
	if before == class.Id then return nil end
	profile.SelectedClass = class.Id

	return before
end

-- With its abilities' levels; the Human is everybody's, and whoever played a class taken is the Human again.
function savedThings.TakeClasses(profile: TProfile.TProfile, classes: { TData.TClass }): number
	local levels = profile.AbilityLevels or {}
	local taken = 0
	for _, class in classes do
		local at = table.find(profile.OwnedClasses, class.Id)
		if not at or class.Id == EClassesIds.Human then continue end
		table.remove(profile.OwnedClasses, at)
		for slot = 1, #class.Abilities + 1 do
			levels[AbilitiesCore.LevelKey(class, AbilitiesCore.AbilityAt(class, slot) :: TData.TAbility)] = nil
		end
		if profile.SelectedClass == class.Id then profile.SelectedClass = EClassesIds.Human end
		taken += 1
	end
	profile.AbilityLevels = if next(levels) then levels else nil

	return taken
end

-- Owns every gun's gold skin, as a donation of DonationsCore.GOLD_ROBUX does. The guns stay in the looks they are held in.
function savedThings.GiveGold(profile: TProfile.TProfile): number
	if profile.Loadout.HasGold then return 0 end
	profile.Loadout.HasGold = true

	return 1
end

-- Owns every title without its goal. They count as told, or the lobby would toast them one by one.
function savedThings.GiveTitles(profile: TProfile.TProfile): number
	local titles: TProfile.TTitles = profile.Titles or {}
	local granted, toasted = titles.Granted or {}, titles.Toasted or {}
	local given = 0
	for _, entry in TitlesCore.TITLES do
		if TitlesCore.Owns(profile, entry) then continue end
		granted[entry.Name] = true
		toasted[entry.Name] = true
		given += 1
	end
	if given == 0 then return 0 end
	titles.Granted, titles.Toasted = granted, toasted
	profile.Titles = titles

	return given
end

-- `amount` more of each of `shards`, never past its cap (ShopCore.MaxShards), or that many fewer (below 0), never under
-- none. Returns how many changed in all.
function savedThings.AddShards(profile: TProfile.TProfile, shards: { TData.TShard }, amount: number): number
	local mutation = profile.Mutation or PotionsCore.Empty()
	local moved = 0
	for _, shard in shards do
		if amount > 0 then
			moved += ShardsCore.Give(mutation.Energy, shard, amount, ShopCore.MaxShards(profile, shard))
			continue
		end
		local before = mutation.Energy[shard.Name] or 0
		local after = math.max(before + amount, 0)
		mutation.Energy[shard.Name] = after
		moved += before - after
	end
	if moved > 0 then profile.Mutation = mutation end

	return moved
end

-- Puts a potion of `recipe` at `rarity` in `mutation` and counts the recipe found. Returns the new potion's Id, or 0
-- with nothing put in when its bag is full (PotionsCore.BagRoom).
function savedThings.AddPotion(mutation: TProfile.TMutation, recipe: TData.TPotion, rarity: number): number
	if PotionsCore.BagRoom(mutation.BagSlots or 0, #mutation.Potions) <= 0 then return 0 end
	local id = mutation.NextId
	mutation.NextId += 1
	table.insert(mutation.Potions, {
		Id = id,
		Name = recipe.Name,
		Rarity = PotionsCore.RARITY_NAMES[rarity],
		Matches = PotionsCore.MatchesOf(rarity),
	})

	local found = mutation.Found[recipe.Name]
	if found then
		found.Brewed += 1
	else
		mutation.Found[recipe.Name] = { Brewed = 1, IsNew = true }
	end

	return id
end

-- Takes up to `count` potions of `recipe` (of `rarity` only, an ERarities key, or of any for nil), the newest first, out
-- of the slots they are drunk from too.
function savedThings.TakePotions(
	profile: TProfile.TProfile,
	recipe: TData.TPotion,
	rarity: string?,
	count: number
): number
	local mutation = profile.Mutation
	if not mutation then return 0 end
	local taken = 0
	for index = #mutation.Potions, 1, -1 do
		if taken >= count then break end
		local potion = mutation.Potions[index]
		if potion.Name ~= recipe.Name or (rarity and potion.Rarity ~= rarity) then continue end
		table.remove(mutation.Potions, index)
		local slot = table.find(mutation.Equipped, potion.Id)
		if slot then table.remove(mutation.Equipped, slot) end
		taken += 1
	end

	return taken
end

-- `levels` fewer, never under 1; the XP into the one they were on is kept.
function savedThings.TakeLevels(profile: TProfile.TProfile, levels: number): number
	local before = profile.Level
	profile.Level = math.max(before - levels, 1)

	return before - profile.Level
end

-- Fills the unpaid orders on `kind`'s current board (the one in `slot`, or every one) to their goal and pays them, as a
-- match would. Returns the orders it paid.
function savedThings.FinishOrders(
	profile: TProfile.TProfile,
	userId: number,
	kind: OrdersCore.TBoardKind,
	slot: number?
): { OrdersCore.TOrder }
	local board = OrdersCore.Current(profile.Orders, kind, userId, os.time())
	for index, name in board.Names do
		local order = OrdersCore.ByName[name]
		if (slot and index ~= slot) or not order or board.Claimed[index] then continue end
		board.Progress[index] = order.Goal
	end
	profile.Orders[kind] = board

	local finished = OrdersCore.TakeReady(board)
	if #finished == 0 then return finished end
	local paying = table.create(#finished)
	for index, order in finished do
		paying[index] = order.Prizes
	end
	prizes.Grant(profile, PrizesCore.Merge(paying))

	return finished
end

-- Starts orders on `kind`'s current board over (the one in `slot`, or every one): nothing done, and paid again when
-- they are. What they paid is kept.
function savedThings.ResetOrders(
	profile: TProfile.TProfile,
	userId: number,
	kind: OrdersCore.TBoardKind,
	slot: number?
): number
	local board = OrdersCore.Current(profile.Orders, kind, userId, os.time())
	local reset = 0
	for index in board.Names do
		if slot and index ~= slot then continue end
		if (board.Progress[index] or 0) == 0 and not board.Claimed[index] then continue end
		board.Progress[index] = 0
		board.Claimed[index] = false
		-- The lobby's screen replays what happened since it was last seen: nothing has.
		if board.Seen then board.Seen[index] = 0 end
		reset += 1
	end
	profile.Orders[kind] = board

	return reset
end

return savedThings
