-- Each player's equipment (TProfile.Equipment, EquipmentCore) in both places: the lobby's classes screen puts pieces
-- in their slots (EQUIPMENT) and dresses the avatar (COSMETICS, the locker: what each look slot draws, painted and
-- moved, and saved outfits), a match's bosses give pieces (EquipmentDropsService), bundles give cosmetics
-- (ShopService), a class gives its own parts (ClassLooks) and puts on what it comes with, and every
-- client draws what each player wears (Equipment.Worn, EquipmentWearController). A match reads what the worn pieces
-- add (StatOf), whatever is drawn.
-- **Nothing given is put on by itself but what a class comes with**: it is kept as New (TEquipmentSave), which the classes
-- screen leads to and marks until it has shown it, and its receipt offers EQUIP (Equipment.PutOn).
-- Every request is answered with the player's pieces (Equipment.Sync) or looks (Equipment.Looks), a refused one too, so
-- the screen waiting on it always hears back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(script.Parent.AnalyticsEventsService)
local DatabaseService = require(script.Parent.DatabaseService)
local PurchasesService = require(script.Parent.PurchasesService)
local VisitsService = require(script.Parent.VisitsService)
local bodySize = require(script.Parent.Parent.Utils.bodySize)
local passTrials = require(script.Parent.Parent.Utils.passTrials)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TrialsCore = require(ReplicatedStorage.GlobalShared.Core.TrialsCore)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkEquipment = NetworkMeta.Server.Equipment
local ClientNetworkEquipment = NetworkMeta.Client.Equipment
local ServerNetworkShop = NetworkMeta.Server.Shop

type TSave = TProfile.TEquipmentSave
type TLook = EquipmentCore.TLook

local EGuide = EquipmentCore.EGuide
local EGuideTold = EquipmentCore.EGuideTold
local PIECES = DataCore.Equipment.ById
-- Only the lobby places have the locker: a Game client would queue every Equipment.Looks it never listens to.
local HAS_LOCKER = game.PlaceId ~= EPlaceIds.Game

-- The save of somebody who wears nothing: every slot emptied by hand, as one never picked holds everybody's own piece.
local BARE = DatabaseService.DeepClone(EquipmentCore.EMPTY) :: TSave
for _, slot in EquipmentCore.SLOTS do
	BARE.Equipped[slot] = ""
end
table.freeze(BARE.Equipped)
table.freeze(BARE)

local EquipmentService = {}

-- Each loaded player's worn piece Ids, the look Ids drawn on them and how those are painted and moved, as everybody
-- last heard them, and the same as one string to compare.
local sent: {
	[Player]: {
		Worn: { number },
		Drawn: { number },
		Class: number,
		Looks: { number },
		Key: string,
	},
} =
	{}
-- What each player's worn pieces add to each stat, worked out on the first ask and forgotten when their profile
-- changes: a match asks on every blow dealt and taken.
local totals: { [Player]: { [string]: number } } = {}
-- The pieces each player wears, worked out on the first ask and forgotten with the totals: a new list is a new outfit
-- (the server's Utils/passives keeps a weapon's shaped record by it).
local wornPieces: { [Player]: { TData.TEquipment } } = {}
-- How many pieces and cosmetics, and how many classes, each loaded player owned when their equipment was last sent: a
-- profile change that gives one from anywhere (a shop bundle, a code) sends it again, and a new class gives its looks.
local ownedCounts: { [Player]: number } = {}
local classCounts: { [Player]: number } = {}
-- The unseen looks each loaded player was last told of, as one string to compare.
local unseenKeys: { [Player]: string } = {}
-- Whether nobody wears anything of theirs (SetBare).
local isBare = false

-- What `profile`'s player wears here: their save, or nothing while everybody is bare. Only for what is worn, drawn
-- and told: what they own, and every write, is their own save's.
local function wornSaveOf(profile: TProfile.TProfile): TSave
	return if isBare then BARE else EquipmentCore.SaveOf(profile.Equipment)
end

-- The pieces `save` wears that count and are drawn: none switched off (SwitchesCore). What the save says is worn stays,
-- so a piece is back on its player with its switch. Never filter EquipmentCore's own reading of a save instead: the
-- locker writes back what it reads (EquipmentCore.Wear, ForgetUndrawn), and a look read as none loses its slot and paint.
local function countedOf(save: TSave): { TData.TEquipment }
	local pieces = {}
	for _, item in EquipmentCore.WornOf(save) do
		if SwitchesCore.IsHeldOn("Equipment", item.Name) then table.insert(pieces, item) end
	end

	return pieces
end

-- Whether `look` is drawn: its piece, or the cosmetic it is, not switched off.
local function isDrawable(look: TLook): boolean
	local piece = look.Piece
	return if piece
		then SwitchesCore.IsHeldOn("Equipment", piece.Name)
		else SwitchesCore.IsHeldOn("Cosmetics", look.Name)
end

-- The pieces `player` wears, one a slot that holds one; none while their profile is not open.
function EquipmentService.WornOf(player: Player): { TData.TEquipment }
	local known = wornPieces[player]
	if known then return known end
	local profile = DatabaseService.Get(player)
	if not profile then return {} end

	known = table.freeze(countedOf(wornSaveOf(profile)))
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

	total = EquipmentCore.StatOfPieces(EquipmentService.WornOf(player), stat)
	if not known then
		known = {}
		totals[player] = known
	end
	known[stat] = total
	return total
end

-- The pieces and cosmetics `save` holds by name (the everybody's pieces are in no save).
local function countOwned(save: TSave): number
	local count = 0
	for _ in save.Owned do
		count += 1
	end
	for _ in save.CosmeticsOwned or {} do
		count += 1
	end

	return count
end

-- Tells the player which of the looks they own the classes screen has not shown yet (Equipment.Unseen), when that has
-- changed. Before Sync and Looks: the grids those build again deal the new ones first.
local function sendUnseen(player: Player, save: TSave)
	if not HAS_LOCKER then return end
	local ids = {}
	for name in save.New or {} do
		local look = EquipmentCore.LookByName[name]
		if look and isDrawable(look) and EquipmentCore.OwnsLook(save, look) then table.insert(ids, look.Id) end
	end
	table.sort(ids)
	local key = table.concat(ids, ",")
	if (unseenKeys[player] or "") == key then return end
	unseenKeys[player] = key
	ServerNetworkEquipment.Unseen.Fire(player, ids)
end

-- Sends the player's pieces (Equipment.Sync): after each request about pieces, and after anything else that gives one.
function EquipmentService.Sync(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local save = EquipmentCore.SaveOf(profile.Equipment)

	local owned = {}
	for _, item in EquipmentCore.All do
		if EquipmentCore.IsOwned(save, item) then table.insert(owned, item.Id) end
	end
	local worn = wornSaveOf(profile)
	local equipped = table.create(#EquipmentCore.SLOTS)
	for index, slot in EquipmentCore.SLOTS do
		local item = EquipmentCore.EquippedOf(worn, slot)
		equipped[index] = if item then item.Id else 0
	end

	ownedCounts[player] = countOwned(save)
	local sureIn = table.create(#EquipmentCore.DROPPERS)
	for index, enemyId in EquipmentCore.DROPPERS do
		sureIn[index] = EquipmentCore.SureIn(profile, enemyId)
	end
	ServerNetworkEquipment.Sync.Fire(player, owned, equipped, sureIn, EquipmentCore.GuideOf(save))
end

-- Sends the player's looks (Equipment.Looks): after each of the locker's requests, and after anything else that gives
-- one or changes what is worn.
function EquipmentService.SyncLooks(player: Player)
	local profile = DatabaseService.Get(player)
	if not HAS_LOCKER or not profile then return end
	local save = EquipmentCore.SaveOf(profile.Equipment)

	local ownedIds, owned = {}, {}
	for _, look in EquipmentCore.HeldLooks do
		if not EquipmentCore.OwnsLook(save, look) then continue end
		table.insert(owned, look)
		if look.Cosmetic then table.insert(ownedIds, look.Id) end
	end
	local dress = {}
	EquipmentCore.PackDress(EquipmentCore.DressOf(save), dress)
	local looks = {}
	EquipmentCore.PackLooks(owned, function(look)
		return EquipmentCore.PaintOf(save, look)
	end, function(look)
		return EquipmentCore.AdjustOf(save, look)
	end, looks)
	local outfits = {}
	for index = 1, EquipmentCore.OUTFITS do
		local isOpen = EquipmentCore.IsOutfitOpen(save, index)
		local outfit = if isOpen and save.Outfits then save.Outfits[tostring(index)] else nil
		table.insert(outfits, if outfit then 2 elseif isOpen then 1 else 0)
		if outfit then EquipmentCore.PackDress(EquipmentCore.DressOfOutfit(save, outfit), outfits) end
	end

	ServerNetworkEquipment.Looks.Fire(player, ownedIds, dress, looks, outfits)
end

-- Changes `player`'s save through `mutate` (on a clone of it), which returns false to change nothing. Returns whether
-- it changed. The checks are made inside, on the profile as it is then.
local function change(player: Player, mutate: (save: TSave, profile: TProfile.TProfile) -> boolean): boolean
	return DatabaseService.Update(player, function(profile)
		-- The draft is a deep clone already; a profile with no save yet starts from an empty one.
		local save = profile.Equipment or DatabaseService.DeepClone(EquipmentCore.EMPTY)
		if not mutate(save, profile) then return false end
		profile.Equipment = save
		return true
	end)
end

-- Whether `save` may wear `look`, for a rule that puts one on of itself.
local function canWearIn(save: TSave): (TLook) -> boolean
	return function(look: TLook): boolean
		return EquipmentCore.OwnsLook(save, look)
	end
end

-- Marks piece or cosmetic `name`, just given to `save`, as not shown by the classes screen yet; or, shown, worn or taken
-- back, as not new any more. Returns whether it changed.
local function setNew(save: TSave, name: string, isNew: boolean): boolean
	local new = save.New or {}
	if (new[name] == true) == isNew then return false end
	new[name] = if isNew then true else nil
	save.New = if next(new) then new else nil
	return true
end

-- The slot of `dress` that another leaderboard's prize holds where `look`, one too, goes: a #1 of two boards wears one
-- crown at a time unless they stack them by hand. Nil for none.
local function rivalSlot(dress: EquipmentCore.TDress, look: TLook): string?
	if not (look.Cosmetic and look.Cosmetic.Leaderboard) then return nil end
	for _, slot in EquipmentCore.SlotsOf[look.Place] do
		local worn = EquipmentCore.LookById[dress.Slots[slot] or 0]
		if worn and worn.Cosmetic and worn.Cosmetic.Leaderboard then return slot end
	end

	return nil
end

-- Puts `look` on in `save`, asked for by its player: in the place of another leaderboard's prize, else in an empty slot
-- of its place, else its place's first; nothing when it is drawn already. Returns whether it did.
local function putOn(save: TSave, look: TLook): boolean
	local dress = EquipmentCore.DressOf(save)
	if EquipmentCore.SlotWith(dress.Slots, look.Id) then return false end
	EquipmentCore.PutOn(dress, look, rivalSlot(dress, look), canWearIn(save))
	EquipmentCore.Wear(save, dress)
	return true
end

-- Puts `item`, owned, on in its slot of `save`. A piece equipped is seen (PlanCosmetics.md): a save still drawing what its
-- pieces are (no look slot set by hand) follows the new piece of itself; a dressed one has the new piece's look put where
-- the old piece's was drawn, else into an empty slot of its place, else left undrawn. The old piece's look goes with it,
-- even with the new one's drawn already.
local function equip(save: TSave, item: TData.TEquipment)
	local old = EquipmentCore.EquippedOf(save, item.Slot)
	local dress = EquipmentCore.DressOf(save)
	save.Equipped[item.Slot] = item.Name
	if not save.Looks then
		-- Its look follows it in: the old piece's goes, and forgets its paint.
		EquipmentCore.ForgetUndrawn(save)
		return
	end

	local look = EquipmentCore.LookOfPiece[item.Id]
	local oldSlot = if old then EquipmentCore.SlotWith(dress.Slots, EquipmentCore.LookOfPiece[old.Id].Id) else nil
	local slot = oldSlot or EquipmentCore.EmptySlotOf(dress.Slots, look.Place)
	if oldSlot then EquipmentCore.TakeOff(dress, oldSlot) end
	if slot and not EquipmentCore.SlotWith(dress.Slots, look.Id) then
		EquipmentCore.PutOn(dress, look, slot, canWearIn(save))
	end
	EquipmentCore.Wear(save, dress)
end

-- Takes `look` off whatever slot of `save` draws it. Returns whether one did.
local function takeOffDrawn(save: TSave, look: TLook): boolean
	local dress = EquipmentCore.DressOf(save)
	local slot = EquipmentCore.SlotWith(dress.Slots, look.Id)
	if not slot then return false end
	EquipmentCore.TakeOff(dress, slot)
	EquipmentCore.Wear(save, dress)
	return true
end

-- Takes `item` out of its slot of `save`, and its look off whatever slot draws it: one left on read as a piece that could
-- not be taken off. COSMETICS can still put the look back on alone.
local function takeOut(save: TSave, item: TData.TEquipment)
	-- The slot first: a save never dressed by hand draws what it holds, so its look is gone with it and only its paint is
	-- left to forget, and the save goes on following its pieces.
	if EquipmentCore.IsEquipped(save, item) then save.Equipped[item.Slot] = "" end
	if not takeOffDrawn(save, EquipmentCore.LookOfPiece[item.Id]) then EquipmentCore.ForgetUndrawn(save) end
end

-- Gives `player` `item` for good. Returns whether it is new to them.
function EquipmentService.Grant(player: Player, item: TData.TEquipment): boolean
	local isNew = change(player, function(save)
		if EquipmentCore.IsOwned(save, item) then return false end
		save.Owned[item.Name] = true
		setNew(save, item.Name, true)
		return true
	end)
	if not isNew then return false end

	EquipmentService.Sync(player)
	EquipmentService.SyncLooks(player)
	return true
end

-- Takes `item` back from `player` (the console's `take gear`), off their body too. Returns whether they had it; a piece
-- everybody has (EarlyUnlock) is never taken.
function EquipmentService.Take(player: Player, item: TData.TEquipment): boolean
	local isTaken = change(player, function(save)
		if not save.Owned[item.Name] then return false end
		takeOut(save, item)
		save.Owned[item.Name] = nil
		setNew(save, item.Name, false)
		return true
	end)
	if not isTaken then return false end

	EquipmentService.Sync(player)
	EquipmentService.SyncLooks(player)
	return true
end

-- Takes `cosmetic` back from `player` (the console's `take cosmetic`), off their body too. Returns whether they had it.
function EquipmentService.TakeCosmetic(player: Player, cosmetic: TData.TCosmetic): boolean
	local look = EquipmentCore.LookByName[cosmetic.Name]
	local isTaken = change(player, function(save)
		local owned, holds = save.CosmeticsOwned, save.CosmeticsHeldUntil
		if not owned or not owned[cosmetic.Name] then return false end
		if look then takeOffDrawn(save, look) end
		owned[cosmetic.Name] = nil
		if holds then holds[cosmetic.Name] = nil end
		setNew(save, cosmetic.Name, false)
		return true
	end)
	if not isTaken then return false end

	EquipmentService.SyncLooks(player)
	return true
end

-- Gives `player` `cosmetic` for good (the console's `gear cosmetic`). With `isWorn`, it is put on too (its place's
-- first slot when none is empty). Returns whether anything changed.
function EquipmentService.GrantCosmetic(player: Player, cosmetic: TData.TCosmetic, isWorn: boolean?): boolean
	local look = EquipmentCore.LookByName[cosmetic.Name]
	local hasChanged = change(player, function(save)
		local owned = save.CosmeticsOwned or {}
		local isNew = owned[cosmetic.Name] ~= true
		owned[cosmetic.Name] = true
		save.CosmeticsOwned = owned
		local isPutOn = isWorn == true and look ~= nil and putOn(save, look)
		return isNew or isPutOn
	end)
	if hasChanged then EquipmentService.SyncLooks(player) end

	return hasChanged
end

-- Gives `player` every piece and cosmetic in the game for good, in one write and with none put on. A champion's crowns and
-- auras are left out: the next read of the boards takes them back from whoever is not #1 (ReleaseCosmetic). Returns how
-- many were new; the owned count changing sends them (OnProfileChanged).
function EquipmentService.GrantAll(player: Player): number
	local given = 0
	change(player, function(save)
		for _, item in DataCore.Equipment.All do
			if EquipmentCore.IsOwned(save, item) then continue end
			save.Owned[item.Name] = true
			given += 1
		end
		local owned = save.CosmeticsOwned or {}
		for _, cosmetic in DataCore.Cosmetics.All do
			if cosmetic.Leaderboard or owned[cosmetic.Name] then continue end
			owned[cosmetic.Name] = true
			given += 1
		end
		save.CosmeticsOwned = owned
		return given > 0
	end)

	return given
end

-- Gives the looks every class of `classIds` is owned with (EquipmentCore.ClassLooks) to `save` (a draft) that it
-- lacks, or with `isCheck` only says whether it lacks any (a cached save is frozen). Returns whether it lacked any.
local function giveClassLooks(save: TSave, classIds: { number }, isCheck: boolean?): boolean
	local owned = save.CosmeticsOwned or {}
	local hasGiven = false
	for _, classId in classIds do
		local class = DataCore.Classes.ById[classId]
		for _, look in if class then EquipmentCore.ClassLooks(class) else {} do
			if owned[look.Name] then continue end
			if isCheck then return true end
			owned[look.Name] = true
			hasGiven = true
		end
	end
	if hasGiven then save.CosmeticsOwned = owned end

	return hasGiven
end

-- `player`'s class changed from `old` to `new` (ClassesService): what the old one came with (TClass.Looks) leaves
-- the slot it is in while still on, unless the new one comes with it too, and what the new one comes with and they own
-- goes into an empty slot of its place (a movement into the Movement slot when it is the plain walk).
function EquipmentService.ChangeClass(player: Player, old: TData.TClass?, new: TData.TClass)
	local hasChanged = change(player, function(save)
		local dress = EquipmentCore.DressOf(save)
		if not EquipmentCore.ChangeClass(dress, old, new, canWearIn(save)) then return false end
		EquipmentCore.Wear(save, dress)
		return true
	end)
	if hasChanged then EquipmentService.SyncLooks(player) end
end

-- Gives `player` `cosmetic` until `heldUntil` (os.time()), never put on. A hold they have already is
-- written on only once less than `heldUntil - slack` of it is left. Returns whether it is new to them. Read off the
-- cached profile first: a #1 is checked at every board read, and a write copies the whole profile. Nothing yields
-- between the read and the write, and the owned count changing sends the equipment (OnProfileChanged).
function EquipmentService.HoldCosmetic(
	player: Player,
	cosmetic: TData.TCosmetic,
	heldUntil: number,
	slack: number
): boolean
	local profile = DatabaseService.Get(player)
	if not profile then return false end
	local save = EquipmentCore.SaveOf(profile.Equipment)
	local name = cosmetic.Name
	local isNew = not (save.CosmeticsOwned and save.CosmeticsOwned[name])
	local held = if save.CosmeticsHeldUntil then save.CosmeticsHeldUntil[name] or 0 else 0
	if not isNew and held >= heldUntil - slack then return false end

	change(player, function(draft)
		local owned = draft.CosmeticsOwned or {}
		local holds = draft.CosmeticsHeldUntil or {}
		owned[name] = true
		holds[name] = heldUntil
		draft.CosmeticsOwned = owned
		draft.CosmeticsHeldUntil = holds
		if isNew then setNew(draft, name, true) end
		return true
	end)

	return isNew
end

-- Takes `cosmetic` back from `player` once their hold on it has run out by `now` (os.time(); one never held has), off
-- the slot that drew it. Read off the cached profile first, as HoldCosmetic.
function EquipmentService.ReleaseCosmetic(player: Player, cosmetic: TData.TCosmetic, now: number)
	local profile = DatabaseService.Get(player)
	local save = EquipmentCore.SaveOf(if profile then profile.Equipment else nil)
	local name = cosmetic.Name
	local owned, holds = save.CosmeticsOwned, save.CosmeticsHeldUntil
	if not owned or not owned[name] or (holds and (holds[name] or 0) > now) then return end

	local look = EquipmentCore.LookByName[name]
	change(player, function(draft)
		if look then takeOffDrawn(draft, look) end
		local ownedNow = draft.CosmeticsOwned :: { [string]: boolean }
		local holdsNow = draft.CosmeticsHeldUntil
		ownedNow[name] = nil
		if holdsNow then holdsNow[name] = nil end
		setNew(draft, name, false)
		return true
	end)
end

-- Puts cosmetic `name` into `profile`'s equipment (a bundle's: ShopService).
function EquipmentService.GiveCosmetic(profile: TProfile.TProfile, name: string)
	local save = profile.Equipment or DatabaseService.DeepClone(EquipmentCore.EMPTY)
	local owned = save.CosmeticsOwned or {}
	if not owned[name] then setNew(save, name, true) end
	owned[name] = true
	save.CosmeticsOwned = owned
	profile.Equipment = save
end

-- Puts piece `name` into `profile`'s equipment (a prize's: prizes.Grant).
function EquipmentService.GivePiece(profile: TProfile.TProfile, name: string)
	local save = profile.Equipment or DatabaseService.DeepClone(EquipmentCore.EMPTY)
	if not EquipmentCore.IsOwned(save, EquipmentCore.ByName[name]) then setNew(save, name, true) end
	save.Owned[name] = true
	profile.Equipment = save
end

-- Whether `player`'s paint and ADJUST are drawn and may be changed: the STYLE pass (ShopCore's "Colors") held, or tried
-- (the game's own day of it, TrialsCore, or Roblox's session). What is kept without either (from a trial now over, or
-- ADJUST from before it needed the pass) stays in the save, drawn in the looks' own colours and at rest until the pass
-- is bought.
local function canStyle(player: Player, profile: TProfile.TProfile): boolean
	if ShopCore.HasPass(profile, ColorsCore.PASS) or passTrials.Has(player, ColorsCore.PASS) then return true end
	return TrialsCore.IsOn(TrialsCore.Of(profile, ColorsCore.PASS), os.time())
end

-- The same for a gun's paint (GunPaintService).
EquipmentService.CanStyle = canStyle

-- The Ids of the pieces `save` wears, which count whatever is drawn (every client shapes everybody's weapons by them:
-- PassivesCore.Shape); the look Ids drawn on the avatar (DrawnList); and how those are painted and moved (PackLooks: in
-- their own colours and at rest unless `isStyled`).
local function wornOf(save: TSave, isStyled: boolean): ({ number }, { number }, { number })
	local worn = {}
	for _, item in countedOf(save) do
		table.insert(worn, item.Id)
	end
	local slots = {}
	for slot, look in EquipmentCore.DrawnOf(save) do
		if isDrawable(look) then slots[slot] = look end
	end
	-- Looked over again: what a movement brings (TCosmetic.Brings) is in no slot.
	local list = {}
	for _, look in EquipmentCore.SeenOf(EquipmentCore.DrawnList(slots)) do
		if isDrawable(look) then table.insert(list, look) end
	end
	local drawn = table.create(#list)
	for index, look in list do
		drawn[index] = look.Id
	end
	local looks = {}
	EquipmentCore.PackLooks(list, function(look)
		if not isStyled then return table.create(#EquipmentCore.ColorSlotsOf(look), ColorsCore.OWN) end
		return EquipmentCore.PaintOf(save, look)
	end, function(look)
		if not isStyled then return EquipmentCore.RestAdjust() end
		return EquipmentCore.AdjustOf(save, look)
	end, looks)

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
	local worn, drawn, looks = wornOf(wornSaveOf(profile), canStyle(player, profile))
	local class = AbilitiesCore.PlayedClass(if isBare then nil else profile.SelectedClass).Id
	local key = `{table.concat(worn, ",")}/{table.concat(drawn, ",")}/{class}/{table.concat(looks, ",")}`
	local last = sent[player]
	if last and last.Key == key then return end
	sent[player] = { Worn = worn, Drawn = drawn, Class = class, Looks = looks, Key = key }
	ServerNetworkEquipment.Worn.FireAll(player, worn, drawn, class, looks)
	if not last or last.Class ~= class then sizeBody(player, class) end
end

-- Gives the looks of every class `player` owns that their save lacks (a class got from anywhere: a bundle, the
-- console), once their class count changes.
local function followClasses(player: Player, profile: TProfile.TProfile)
	local count = #profile.OwnedClasses
	if classCounts[player] == count then return end
	classCounts[player] = count
	if not giveClassLooks(EquipmentCore.SaveOf(profile.Equipment), profile.OwnedClasses, true) then return end
	change(player, function(save, draft)
		return giveClassLooks(save, draft.OwnedClasses)
	end)
end

-- Tells everybody again how `player` is drawn, after whether their paint shows changed outside their profile (the
-- COLORS pass's trial heard of). One not announced yet is told as their profile loads (OnDataLoaded).
function EquipmentService.Redraw(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile or sent[player] == nil then return end
	broadcast(player, profile)
end

-- What each player wears worked out again and told to everybody, after something outside their profiles changed it.
local function retellAll()
	table.clear(totals)
	table.clear(wornPieces)
	for player in sent do
		local profile = DatabaseService.Get(player)
		if profile then broadcast(player, profile) end
	end
end

-- Takes everything off everybody (the tutorial's run), or puts their own back on: no equipment, cosmetic, aura or
-- movement, none of their stats, and the default class's body. Everybody's own first piece goes too: the commander
-- tears that headset off in the opening. A first join can own things (a pass gives its bundle to an empty save). No
-- save changes.
function EquipmentService.SetBare(isOn: boolean)
	if isBare == isOn then return end
	isBare = isOn
	retellAll()
	for player in sent do
		EquipmentService.Sync(player)
	end
end

-- Sends `player` everything again after their equipment was rewritten from outside (the console's `gear clear`), the
-- looks of their classes given back first.
function EquipmentService.Reload(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	classCounts[player] = nil
	followClasses(player, profile)
	EquipmentService.Sync(player)
	EquipmentService.SyncLooks(player)
end

-- Opens one more outfit slot in `profile` (a draft being written): the next one sold, or with `isReward` the next one
-- kept for a level's reward. False with every such slot open already. The locker hears of it through SyncLooks.
function EquipmentService.OpenOutfitSlot(profile: TProfile.TProfile, isReward: boolean?): boolean
	local save: TSave = profile.Equipment or DatabaseService.DeepClone(EquipmentCore.EMPTY)
	if isReward then
		local opened = save.OutfitRewards or 0
		if opened >= #EquipmentCore.REWARD_OUTFITS then return false end
		save.OutfitRewards = opened + 1
	else
		if EquipmentCore.OutfitsLeftToBuy(save) == 0 then return false end
		save.OutfitSlots = (save.OutfitSlots or 0) + 1
	end
	profile.Equipment = save

	return true
end

-- An outfit slot opens once the purchase dialog has closed, so the locker's padlock breaks in front of the player.
-- One past the last (a gift or a bundle opened it while the dialog was up) pays its worth in Gems, as a bundle's does:
-- Roblox never refunds a receipt that is declined.
local function grantOutfitSlot(player: Player, profile: TProfile.TProfile): (boolean, (() -> ())?)
	if EquipmentService.OpenOutfitSlot(profile) then
		return true,
			function()
				EquipmentService.SyncLooks(player)
				-- One bought on the shop's card has its receipt there; the shop drops one bought here.
				ServerNetworkShop.Granted.Fire(player, ShopCore.IndexOf.OutfitSlot, "", 0)
			end
	end

	local gems = ShopCore.RobuxToGems(EquipmentCore.OUTFIT_SLOT_ROBUX)
	profile.Gems += gems
	AnalyticsEventsService.SetSource(profile, EEconomySources.Robux, "OutfitSlot")

	return true, function()
		ServerNetworkShop.Undelivered.Fire(player, EProducts.OutfitSlot, gems)
	end
end

EquipmentService.OnStart = function()
	if HAS_LOCKER then PurchasesService.Register(EProducts.OutfitSlot, grantOutfitSlot, true) end
end

-- Whoever beat a version of a boss before its piece was in the game (or while it was switched off) is given it.
local function giveVersionPieces(save: TSave, profile: TProfile.TProfile): boolean
	local fights = profile.BossFights
	if not fights then return false end
	local hasGiven = false
	for _, item in EquipmentCore.VERSION_PIECES do
		local enemy = DataCore.Enemies.ById[(item.Drop :: TData.TEquipmentDrop).Enemy]
		if not fights[enemy.Name] or EquipmentCore.IsOwned(save, item) then continue end
		if not SwitchesCore.IsOn("Equipment", item.Name) then continue end
		save.Owned[item.Name] = true
		setNew(save, item.Name, true)
		hasGiven = true
	end

	return hasGiven
end

EquipmentService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	followClasses(player, profile)
	change(player, giveVersionPieces)
	-- A save from before a look taken off forgot its paint (EquipmentCore.Wear), read once its class looks are given.
	change(player, EquipmentCore.ForgetUndrawn)
	profile = DatabaseService.Get(player) :: TProfile.TProfile
	sendUnseen(player, EquipmentCore.SaveOf(profile.Equipment))
	EquipmentService.Sync(player)
	EquipmentService.SyncLooks(player)

	-- Told even when it is none: a client sets the first word it hears for a player straight on
	-- (EquipmentWearController), so every client must hear it before any change.
	broadcast(player, profile)
	for other, last in sent do
		if other == player or other.Parent ~= Players then continue end
		ServerNetworkEquipment.Worn.Fire(player, other, last.Worn, last.Drawn, last.Class, last.Looks)
	end
end :: TPlayerEvents.OnDataLoaded

-- The looks `save` owns among `lookIds`, a client's list, each once; none for a list longer than there are looks, which no
-- screen sends and would be searched whole for every look.
local function ownedAmong(save: TSave, lookIds: { number }): { TLook }
	local looks = {}
	if #lookIds > #EquipmentCore.HeldLooks then return looks end
	for _, look in EquipmentCore.HeldLooks do
		if table.find(lookIds, look.Id) and EquipmentCore.OwnsLook(save, look) then table.insert(looks, look) end
	end

	return looks
end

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
	classCounts[player] = nil
	unseenKeys[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

-- A switch changed what players carry (in a match, as its run starts): what each wears is worked out and told again.
SwitchesCore.ObserveHeld(retellAll)

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile)
	totals[player] = nil
	wornPieces[player] = nil
	-- A write before the profile is announced is told by OnDataLoaded.
	if sent[player] == nil then return end
	followClasses(player, profile)
	broadcast(player, profile)
	local save = EquipmentCore.SaveOf(profile.Equipment)
	sendUnseen(player, save)
	if countOwned(save) == ownedCounts[player] then return end
	EquipmentService.Sync(player)
	EquipmentService.SyncLooks(player)
end)

-- The handlers need no character: the equipment is the player's own, changed from the menu whatever their body is
-- doing. A change is a look and a choice, not a grant, so the next save carries it.
ClientNetworkEquipment.Equip.On(function(player: Player, itemId: number)
	local item = PIECES[itemId]
	if item and item.Enabled and SwitchesCore.IsOn("Equipment", item.Name) then
		change(player, function(save)
			if not EquipmentCore.IsOwned(save, item) or EquipmentCore.IsEquipped(save, item) then return false end
			equip(save, item)
			setNew(save, item.Name, false)
			return true
		end)
	end

	EquipmentService.Sync(player)
	EquipmentService.SyncLooks(player)
end)

-- A receipt's EQUIP: each look owned and not switched off, a piece into its slot too. Every one is looked over, so one
-- refused (a crown lost meanwhile) leaves the rest.
ClientNetworkEquipment.PutOn.On(function(player: Player, lookIds: { number })
	change(player, function(save)
		local hasChanged = false
		for _, look in ownedAmong(save, lookIds) do
			local item = look.Piece
			if not SwitchesCore.IsOn(if item then "Equipment" else "Cosmetics", look.Name) then continue end
			if not item then
				hasChanged = putOn(save, look) or hasChanged
			elseif not EquipmentCore.IsEquipped(save, item) then
				equip(save, item)
				hasChanged = true
			end
			hasChanged = setNew(save, look.Name, false) or hasChanged
		end
		return hasChanged
	end)

	EquipmentService.Sync(player)
	EquipmentService.SyncLooks(player)
end)

-- No answer: the screen keeps its marks up while it is open, and the change is told by Unseen.
ClientNetworkEquipment.Seen.On(function(player: Player, lookIds: { number })
	change(player, function(save)
		local hasChanged = false
		for _, look in ownedAmong(save, lookIds) do
			hasChanged = setNew(save, look.Name, false) or hasChanged
		end
		return hasChanged
	end)
end)

ClientNetworkEquipment.Unequip.On(function(player: Player, itemId: number)
	local item = PIECES[itemId]
	if item then
		change(player, function(save)
			if not EquipmentCore.IsEquipped(save, item) then return false end
			takeOut(save, item)
			return true
		end)
	end

	EquipmentService.Sync(player)
	EquipmentService.SyncLooks(player)
end)

-- GOOBER's lesson, a step on (EquipmentCore.EGuideTold): taught, his prize is given, once and only to whoever wears a boss's
-- piece by then; its prize shown, or skipped, it is over for good. One skipped before its prize leaves without it.
ClientNetworkEquipment.Guide.On(function(player: Player, told: number)
	local hasChanged = change(player, function(save)
		local stage = EquipmentCore.GuideOf(save)
		local isEnding = (told == EGuideTold.Over and stage == EGuide.Prize)
			or (told == EGuideTold.Skipped and stage ~= EGuide.None)
		if isEnding then
			save.Guide = "Done"
			return true
		end
		if told ~= EGuideTold.Taught or stage ~= EGuide.Look then return false end

		local prize = EquipmentCore.LookByName[EquipmentCore.LESSON_PRIZE].Cosmetic :: TData.TCosmetic
		if not prize.Enabled or not SwitchesCore.IsOn("Cosmetics", prize.Name) then
			-- With none to give there is nothing left to teach.
			save.Guide = "Done"
			return true
		end
		save.Guide = "Given"
		local owned = save.CosmeticsOwned or {}
		owned[prize.Name] = true
		save.CosmeticsOwned = owned
		setNew(save, prize.Name, true)
		return true
	end)

	-- A refused one is answered too: the page waits on it.
	EquipmentService.SyncLooks(player)
	EquipmentService.Sync(player)
	if not hasChanged then return end
	if told == EGuideTold.Taught then
		VisitsService.Note(player, "First boss piece: lesson done")
	elseif told == EGuideTold.Skipped then
		VisitsService.Note(player, "First boss piece: lesson skipped")
	end
end)

-- Every look owned and in its place, every paint and value valid, and any paint but a look's own colours, any ADJUST off
-- its rest, or what is saved already only with the STYLE pass or its trial, so a player without either can still take a
-- look back to its own colours and place and change the rest (EquipmentCore.CanWear).
ClientNetworkEquipment.Dress.On(function(player: Player, bytes: { number })
	local dress = EquipmentCore.UnpackDress(bytes, 1)
	local profile = DatabaseService.Get(player)
	local hasPass = profile ~= nil and canStyle(player, profile)
	change(player, function(save)
		if not EquipmentCore.CanWear(save, dress, hasPass) then return false end
		-- Nothing switched off is put on; one worn already stays in the save, undrawn.
		local worn = EquipmentCore.DressOf(save).Slots
		for _, look in EquipmentCore.DressLooks(dress) do
			if not isDrawable(look) and not EquipmentCore.SlotWith(worn, look.Id) then return false end
		end
		EquipmentCore.Wear(save, dress)
		return true
	end)

	EquipmentService.SyncLooks(player)
end)

-- Never needs the STYLE pass: a look's own colours are free. Outfits keep their own (TOutfit.Colors).
ClientNetworkEquipment.ClearColors.On(function(player: Player)
	change(player, function(save)
		if not save.Colors then return false end
		save.Colors = nil
		return true
	end)

	EquipmentService.SyncLooks(player)
end)

-- What is worn now, as the save keeps it, becomes outfit `index`, in a slot that is open.
ClientNetworkEquipment.SaveOutfit.On(function(player: Player, index: number)
	if index >= 1 and index == math.floor(index) then
		change(player, function(save)
			if not EquipmentCore.IsOutfitOpen(save, index) then return false end
			local outfits = save.Outfits or {}
			outfits[tostring(index)] = EquipmentCore.OutfitOf(EquipmentCore.DressOf(save))
			save.Outfits = outfits
			return true
		end)
	end

	EquipmentService.SyncLooks(player)
end)

-- Outfit `index` emptied; its slot stays open (bought slots are never taken back).
ClientNetworkEquipment.DeleteOutfit.On(function(player: Player, index: number)
	change(player, function(save)
		local outfits = save.Outfits
		local key = tostring(index)
		if not outfits or not outfits[key] then return false end
		outfits[key] = nil
		save.Outfits = if next(outfits) then outfits else nil
		return true
	end)

	EquipmentService.SyncLooks(player)
end)

return Ignis.Register(EquipmentService)
