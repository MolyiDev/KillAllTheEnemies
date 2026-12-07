-- Each player's equipment (TProfile.Equipment, EquipmentCore) in both places: the lobby's classes screen puts pieces
-- in their slots (EQUIPMENT) and picks what each slot is drawn as (COSMETICS: a look, or bare), a match's bosses give
-- pieces (EquipmentDropsService), bundles give cosmetics (ShopService), a cosmetic's colour slots are repainted
-- (COLORS: a swatch a slot, any but a slot's own colour needing the pass), and every client draws what each player
-- shows (Equipment.Worn, EquipmentWearController). A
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
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkEquipment = NetworkMeta.Server.Equipment
local ClientNetworkEquipment = NetworkMeta.Client.Equipment

local PIECES = DataCore.Equipment.ById

local EquipmentService = {}

-- Each loaded player's worn piece Ids, the look Ids drawn on them and what those are painted, as everybody last heard
-- them, and the same as one string to compare.
local sent: {
	[Player]: {
		Worn: { number },
		Drawn: { number },
		Class: number,
		AreMarksShown: boolean,
		Paints: { number },
		Key: string,
	},
} =
	{}
-- What each player's worn pieces add to each stat, worked out on the first ask and forgotten when their profile
-- changes: a match asks on every blow dealt and taken.
local totals: { [Player]: { [string]: number } } = {}
-- The pieces each player wears, shown or not, worked out on the first ask and forgotten with the totals: a new list
-- is a new outfit (the server's Utils/passives keeps a weapon's shaped record by it).
local wornPieces: { [Player]: { TData.TEquipment } } = {}
-- How many pieces and cosmetics each loaded player owned when their equipment was last sent: a profile change that
-- gives one from anywhere (a shop bundle, a code) sends it again.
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

-- The pieces and cosmetics `save` holds by name (the everybody's pieces are in no save).
local function countOwned(save: TProfile.TEquipmentSave): number
	local count = 0
	for _ in save.Owned do
		count += 1
	end
	for _ in save.CosmeticsOwned or {} do
		count += 1
	end

	return count
end

-- Sends the player's whole equipment (Equipment.Sync): after each of the screen's requests, and after anything else
-- that gives them a piece or a cosmetic.
function EquipmentService.Sync(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local save = EquipmentCore.SaveOf(profile.Equipment)

	local owned, ownedLooks = {}, {}
	for _, item in EquipmentCore.All do
		if EquipmentCore.IsOwned(save, item) then table.insert(owned, item.Id) end
	end
	for _, look in EquipmentCore.Looks do
		if look.Cosmetic and EquipmentCore.OwnsLook(save, look) then table.insert(ownedLooks, look.Id) end
	end
	local slotCount = #EquipmentCore.LOOK_SLOTS
	local equipped, looks = table.create(slotCount), table.create(slotCount)
	local hidden, overlaid = 0, 0
	for index, slot in EquipmentCore.LOOK_SLOTS do
		local item = EquipmentCore.EquippedOf(save, slot)
		equipped[index] = if item then item.Id else 0
		local look = EquipmentCore.LookOf(save, slot)
		looks[index] = if look then look.Id else 0
		if EquipmentCore.IsSlotHidden(save, slot) then
			hidden += 2 ^ (index - 1)
		end
		if EquipmentCore.IsOverlaid(save, slot) then
			overlaid += 2 ^ (index - 1)
		end
	end
	local paints = {}
	for _, look in EquipmentCore.Looks do
		for _, swatch in EquipmentCore.PaintOf(save, look) do
			table.insert(paints, swatch)
		end
	end

	ownedCounts[player] = countOwned(save)
	ServerNetworkEquipment.Sync.Fire(player, owned, ownedLooks, equipped, looks, hidden, overlaid, paints)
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

-- Gives `player` `cosmetic` for good (the console's `gear cosmetic`). With `isWorn`, its slot is drawn as it too.
-- Returns whether anything changed.
function EquipmentService.GrantCosmetic(player: Player, cosmetic: TData.TCosmetic, isWorn: boolean?): boolean
	local hasChanged = change(player, function(save)
		local owned = save.CosmeticsOwned or {}
		local cosmetics = save.Cosmetics or {}
		local isNew = owned[cosmetic.Name] ~= true
		local isPutOn = isWorn == true and cosmetics[cosmetic.Slot] ~= cosmetic.Name
		if not isNew and not isPutOn then return false end
		owned[cosmetic.Name] = true
		save.CosmeticsOwned = owned
		if isPutOn then
			cosmetics[cosmetic.Slot] = cosmetic.Name
			save.Cosmetics = cosmetics
			save.Hidden[cosmetic.Slot] = nil
		end
		return true
	end)
	if hasChanged then EquipmentService.Sync(player) end

	return hasChanged
end

-- Puts `aura` on `save`'s Aura slot when the slot draws none and the save owns it: what a class or a crown comes with
-- is brought along, never over an aura picked. Returns whether it did.
local function bringAura(save: TProfile.TEquipmentSave, aura: EquipmentCore.TLook?): boolean
	if not aura or EquipmentCore.DrawnOf(save, "Aura") or not EquipmentCore.OwnsLook(save, aura) then return false end
	local cosmetics = save.Cosmetics or {}
	cosmetics.Aura = aura.Name
	save.Cosmetics = cosmetics
	save.Hidden.Aura = nil
	return true
end

-- Takes `aura` off `save`'s Aura slot if it is the look there: what a class or a crown brought goes with it. Returns
-- whether it did.
local function dropAura(save: TProfile.TEquipmentSave, aura: EquipmentCore.TLook?): boolean
	local cosmetics = save.Cosmetics
	if not aura or not cosmetics or cosmetics.Aura ~= aura.Name then return false end
	cosmetics.Aura = nil
	return true
end

-- `player`'s class changed from `old` to `new` (ClassesService): the aura the old one came with (TClass.Aura) leaves
-- the Aura slot if it is the look there (dropAura), and the new one's is brought (bringAura).
function EquipmentService.ChangeClassAura(player: Player, old: TData.TClass?, new: TData.TClass)
	local oldAura = if old and old.Aura then EquipmentCore.LookByName[old.Aura] else nil
	local newAura = if new.Aura then EquipmentCore.LookByName[new.Aura] else nil
	if not oldAura and not newAura then return end

	local hasChanged = change(player, function(save)
		local isTakenOff = dropAura(save, oldAura)
		local isBrought = bringAura(save, newAura)
		return isTakenOff or isBrought
	end)
	if hasChanged then EquipmentService.Sync(player) end
end

-- Gives `player` `cosmetic` until `heldUntil` (os.time()), its slot drawn as it when it is new to them. A hold they
-- have already is written on only once less than `heldUntil - slack` of it is left. Returns whether it is new to them.
-- Read off the cached profile first: a #1 is checked at every board read, and a write copies the whole profile.
-- Nothing yields between the read and the write, and the owned count changing sends the equipment (OnProfileChanged).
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
		if isNew then
			local cosmetics = draft.Cosmetics or {}
			cosmetics[cosmetic.Slot] = name
			draft.Cosmetics = cosmetics
			draft.Hidden[cosmetic.Slot] = nil
		end
		return true
	end)

	return isNew
end

-- Takes `cosmetic` back from `player` once their hold on it has run out by `now` (os.time(); one never held has), its
-- slot left with no look if it was drawn as it. Read off the cached profile first, as HoldCosmetic.
function EquipmentService.ReleaseCosmetic(player: Player, cosmetic: TData.TCosmetic, now: number)
	local profile = DatabaseService.Get(player)
	local save = EquipmentCore.SaveOf(if profile then profile.Equipment else nil)
	local name = cosmetic.Name
	local owned, holds = save.CosmeticsOwned, save.CosmeticsHeldUntil
	if not owned or not owned[name] or (holds and (holds[name] or 0) > now) then return end

	change(player, function(draft)
		local ownedNow = draft.CosmeticsOwned :: { [string]: boolean }
		local holdsNow, cosmetics = draft.CosmeticsHeldUntil, draft.Cosmetics
		ownedNow[name] = nil
		if holdsNow then holdsNow[name] = nil end
		if cosmetics and cosmetics[cosmetic.Slot] == name then cosmetics[cosmetic.Slot] = nil end
		return true
	end)
end

-- The Ids of the pieces `save` wears, which count whatever is drawn (every client shapes everybody's weapons by them:
-- PassivesCore.Shape); the look Ids drawn on the avatar in slot order, an overlaid cosmetic's piece after it; and the
-- swatches the drawn looks are painted, a colour slot each in the same order.
local function wornOf(save: TProfile.TEquipmentSave): ({ number }, { number }, { number })
	local worn, drawn, paints = {}, {}, {}
	local function draw(look: EquipmentCore.TLook)
		table.insert(drawn, look.Id)
		for _, swatch in EquipmentCore.PaintOf(save, look) do
			table.insert(paints, swatch)
		end
	end
	for _, slot in EquipmentCore.LOOK_SLOTS do
		local item = EquipmentCore.EquippedOf(save, slot)
		if item then table.insert(worn, item.Id) end
		local look = EquipmentCore.DrawnOf(save, slot)
		if look then draw(look) end
		local under = EquipmentCore.DrawnUnder(save, slot)
		if under then draw(under) end
	end

	return worn, drawn, paints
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
	local worn, drawn, paints = wornOf(EquipmentCore.SaveOf(profile.Equipment))
	local class = profile.SelectedClass
	local classData = DataCore.Classes.ById[class]
	local hiddenMarks = profile.HiddenMarks
	local areMarksShown = not (classData and hiddenMarks and hiddenMarks[classData.Name])
	local key =
		`{table.concat(worn, ",")}/{table.concat(drawn, ",")}/{class}/{areMarksShown}/{table.concat(paints, ",")}`
	local last = sent[player]
	if last and last.Key == key then return end
	sent[player] =
		{ Worn = worn, Drawn = drawn, Class = class, AreMarksShown = areMarksShown, Paints = paints, Key = key }
	ServerNetworkEquipment.Worn.FireAll(player, worn, drawn, class, areMarksShown, paints)
	if not last or last.Class ~= class then sizeBody(player, class) end
end

-- The aura slot `slot`'s look comes with (EquipmentCore.AuraOf: a crown's), nil for none.
local function auraOfSlot(save: TProfile.TEquipmentSave, slot: string): EquipmentCore.TLook?
	local look = EquipmentCore.LookOf(save, slot)
	return if look then EquipmentCore.AuraOf(look) else nil
end

-- Sets `look` as its slot's look and draws the slot again: a crown it replaces takes its aura, and a crown brings its
-- own (bringAura).
local function putOnLook(save: TProfile.TEquipmentSave, look: EquipmentCore.TLook)
	local slot = look.Slot
	dropAura(save, auraOfSlot(save, slot))
	local cosmetics = save.Cosmetics or {}
	cosmetics[slot] = look.Name
	save.Cosmetics = cosmetics
	save.Hidden[slot] = nil
	bringAura(save, EquipmentCore.AuraOf(look))
end

-- Takes slot `slot`'s look off (it draws what it holds again), a crown taking its aura.
local function takeOffLook(save: TProfile.TEquipmentSave, slot: string)
	local cosmetics = save.Cosmetics
	if not cosmetics then return end
	dropAura(save, auraOfSlot(save, slot))
	cosmetics[slot] = nil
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
		ServerNetworkEquipment.Worn.Fire(
			player,
			other,
			last.Worn,
			last.Drawn,
			last.Class,
			last.AreMarksShown,
			last.Paints
		)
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
-- A piece equipped is seen (the user's, 2026-12-07): a look that would replace it leaves the slot and a slot drawn bare
-- is shown again (a crown that leaves takes its aura); a look worn over it (OVERLAP) stays, as the piece is drawn under
-- it.
ClientNetworkEquipment.Equip.On(function(player: Player, itemId: number)
	local item = PIECES[itemId]
	if item then
		change(player, function(save)
			if not EquipmentCore.IsOwned(save, item) or EquipmentCore.IsEquipped(save, item) then return false end
			local slot = item.Slot
			save.Equipped[slot] = item.Name
			save.Hidden[slot] = nil
			if not EquipmentCore.IsOverlaid(save, slot) then takeOffLook(save, slot) end
			return true
		end)
	end

	EquipmentService.Sync(player)
end)

-- The slot's look stays: it is drawn whatever the slot holds.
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

ClientNetworkEquipment.Show.On(function(player: Player, slotNumber: number, isShown: boolean)
	local slot = EquipmentCore.LOOK_SLOTS[slotNumber]
	if slot then
		change(player, function(save)
			if EquipmentCore.IsSlotHidden(save, slot) ~= isShown then return false end
			save.Hidden[slot] = if isShown then nil else true
			return true
		end)
	end

	EquipmentService.Sync(player)
end)

-- A look picked is shown: a hidden slot is drawn again. A crown brings its aura and takes it as it leaves.
ClientNetworkEquipment.Cosmetic.On(function(player: Player, slotNumber: number, lookId: number)
	local slot = EquipmentCore.LOOK_SLOTS[slotNumber]
	local look = EquipmentCore.LookById[lookId]
	if slot and (lookId == 0 or look) then
		change(player, function(save)
			local cosmetics = save.Cosmetics or {}
			if not look then
				if cosmetics[slot] == nil then return false end
				takeOffLook(save, slot)
				return true
			end
			if look.Slot ~= slot or not EquipmentCore.OwnsLook(save, look) then return false end
			if cosmetics[slot] == look.Name and not EquipmentCore.IsSlotHidden(save, slot) then return false end
			putOnLook(save, look)
			return true
		end)
	end

	EquipmentService.Sync(player)
end)

-- Overlaid or not is the look's own (TEquipmentSave.Overlaid), so it stays with it when another look is picked;
-- overlaid, it is put on (a hidden slot is drawn again, a crown bringing its aura and one it replaces taking its own),
-- as WEAR does. Any look can be: a cosmetic or a piece's own (the Spider Legs' over the Rex Legs the slot holds), but an
-- aura: its slot holds nothing to draw under it.
ClientNetworkEquipment.Overlap.On(function(player: Player, lookId: number, isOverlaid: boolean)
	local look = EquipmentCore.LookById[lookId]
	if look and EquipmentCore.CanOverlap(look.Slot) then
		change(player, function(save)
			if not EquipmentCore.OwnsLook(save, look) then return false end
			local slot = look.Slot
			local cosmetics = save.Cosmetics or {}
			local overlaid = save.Overlaid or {}
			local isPutOn = isOverlaid and (cosmetics[slot] ~= look.Name or EquipmentCore.IsSlotHidden(save, slot))
			if (overlaid[look.Name] == true) == isOverlaid and not isPutOn then return false end
			overlaid[look.Name] = if isOverlaid then true else nil
			save.Overlaid = overlaid
			if isPutOn then putOnLook(save, look) end
			return true
		end)
	end

	EquipmentService.Sync(player)
end)

-- A swatch a slot, every one valid and the count the look's own; any but a slot's own colour needs the pass, so a
-- player without it can still take a look back to its own colours. A look painted all its own colours keeps no entry.
ClientNetworkEquipment.Paint.On(function(player: Player, lookId: number, picks: { number })
	local look = EquipmentCore.LookById[lookId]
	local slots = if look then EquipmentCore.ColorSlotsOf(look) else {}
	local isValid = look ~= nil and #slots > 0 and #picks == #slots
	for _, swatch in picks do
		if not ColorsCore.IsValid(swatch) then isValid = false end
	end
	local isPlain = ColorsCore.IsPlain(picks)
	local profile = DatabaseService.Get(player)
	local canPaint = isPlain or (profile ~= nil and ShopCore.HasPass(profile, ColorsCore.PASS))
	if look and isValid and canPaint then
		change(player, function(save)
			if not EquipmentCore.OwnsLook(save, look) then return false end
			local colors = save.Colors or {}
			local names = table.create(#picks)
			for index, swatch in picks do
				names[index] = ColorsCore.SaveName(swatch)
			end
			local was = colors[look.Name]
			local new = if isPlain then nil else names
			if was == nil and new == nil then return false end
			if was and new and table.concat(was, ",") == table.concat(new, ",") then return false end
			colors[look.Name] = new
			save.Colors = colors
			return true
		end)
	end

	EquipmentService.Sync(player)
end)

return Ignis.Register(EquipmentService)
