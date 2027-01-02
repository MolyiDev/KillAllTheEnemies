-- The equipment's rules, the same on both sides: one piece a slot, the EarlyUnlock pieces owned by everybody and worn
-- until a slot is emptied by hand, what the worn pieces and a whole set add, and how each piece's numbers and origin
-- are written. What is drawn is apart from what counts (the cosmetics locker, PlanCosmetics.md): each look slot
-- (LOOK_SLOTS, by body place) draws an owned look of its place, a piece's own or a cosmetic (Data/Cosmetics: a class's
-- own parts and movement, a bundle's, a champion's), painted (the COLORS pass, ColorsCore) and moved (ADJUST) by the
-- look. The profile keeps pieces and looks by Name (TProfile.Equipment); the wire carries piece Ids and look Ids
-- (TLook.Id), a look's paint and adjustment packed into bytes (PackLooks).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ColorsCore = require(script.Parent.ColorsCore)
local DataCore = require(script.Parent.DataCore)
local PassivesCore = require(script.Parent.PassivesCore)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

type TEquipment = TData.TEquipment
type TSave = TProfile.TEquipmentSave

-- Something a look slot can draw: a piece's own look, or a cosmetic.
export type TLook = {
	-- The wire's: the piece's Id, or LOOK_IDS past the cosmetic's Id.
	Id: number,
	-- The profile's key: the piece's or the cosmetic's Name, never the same for two looks.
	Name: string,
	Place: TData.TLookPlace,
	Rarity: TData.TRarity,
	-- "" for an aura or a movement, which have no model of their own (TCosmetic.Picture is the card's).
	ModelName: string,
	-- Nil for one with no model.
	Material: TData.TWornMaterial?,
	-- Its render (TEquipment.Icon, TCosmetic.Icon), what a card draws: nil for an aura or a movement with no prop.
	Icon: string?,
	-- The piece it is the look of, or the cosmetic it is: one of the two.
	Piece: TEquipment?,
	Cosmetic: TData.TCosmetic?,
}

-- A whole look as the locker edits it and the wire carries it (PackDress): what each look slot draws (a look Id, 0 for
-- none), and how each of those is painted (a paint a colour slot) and adjusted (ADJUSTS' values), by look Id.
export type TDress = {
	Slots: { [string]: number },
	Paints: { [number]: { ColorsCore.TPaint } },
	Adjusts: { [number]: { number } },
}

local EquipmentCore = {}

-- Seconds a dropped piece is shown on its winner's screen (EquipmentDropController's reveal, 4.3 s at the most, a Mythic's):
-- the upgrade hands a boss held back wait for it (UpgradesService).
EquipmentCore.DROP_SHOW_SECONDS = 4.6
EquipmentCore.SLOTS = table.freeze({ "Head", "Torso", "Legs", "Accessory" } :: { TData.TEquipmentSlot })
-- The places a look is worn, in the locker rail's order, and the look slots of each: HEAD and EXTRAS three, the
-- others one. LOOK_SLOTS is every slot in that order: an index there is a slot's number on the wire.
EquipmentCore.PLACES = table.freeze({ "Head", "Torso", "Legs", "Extra", "Aura", "Movement" } :: { TData.TLookPlace })
EquipmentCore.SlotsOf = table.freeze({
	Head = table.freeze({ "Head1", "Head2", "Head3" }),
	Torso = table.freeze({ "Torso" }),
	Legs = table.freeze({ "Legs" }),
	Extra = table.freeze({ "Extra1", "Extra2", "Extra3" }),
	Aura = table.freeze({ "Aura" }),
	Movement = table.freeze({ "Movement" }),
}) :: { [string]: { string } }
EquipmentCore.LOOK_SLOTS = {} :: { string }
EquipmentCore.PlaceOf = {} :: { [string]: TData.TLookPlace }
for _, place in EquipmentCore.PLACES do
	for _, slot in EquipmentCore.SlotsOf[place] do
		table.insert(EquipmentCore.LOOK_SLOTS, slot)
		EquipmentCore.PlaceOf[slot] = place :: TData.TLookPlace
	end
end
table.freeze(EquipmentCore.LOOK_SLOTS)
table.freeze(EquipmentCore.PlaceOf)
-- A look slot a save never set draws the piece this equipment slot holds, in its own look: a new player sees what they
-- wear until they dress themselves.
EquipmentCore.FOLLOWS = table.freeze({ Head1 = "Head", Torso = "Torso", Legs = "Legs", Extra1 = "Accessory" })
-- ADJUST (a look moved where it sits, to take it out of another it goes through): its values in their saved order
-- (Spread came last: never reorder them), each 0 to 100 with REST its own place, and how far 0 or 100 takes it (studs
-- at an avatar's own size, degrees about the body's up, a share of its size; Spread moves a look's left and right pieces
-- apart, a pair of horns or of wings, by that many studs each). Reach enough to lift a hat over the Rex Skull (the user,
-- 2026-12-08: 0.75 studs of height was not). Only a look worn on the head or as an extra is moved.
EquipmentCore.ADJUSTS = table.freeze({ "Height", "Forward", "Sideways", "Turn", "Size", "Spread" })
EquipmentCore.ADJUST_REST = 50
EquipmentCore.ADJUST_REACH =
	table.freeze({ Height = 2.5, Forward = 1.5, Sideways = 1.5, Turn = 60, Size = 0.6, Spread = 1 })
-- How many saved looks a player can keep (OUTFITS): the first slot is everybody's, REWARD_OUTFITS' only their level's
-- reward opens (LevelRewardsCore), first to last, and the rest are bought one at a time, in order, each the same
-- developer product (EProducts.OutfitSlot) at the Robux set on it.
EquipmentCore.OUTFITS = 9
EquipmentCore.FREE_OUTFITS = 1
EquipmentCore.OUTFIT_SLOT_ROBUX = 49
EquipmentCore.REWARD_OUTFITS = table.freeze({
	table.freeze({ Slot = 2, Level = 10 }),
	table.freeze({ Slot = 3, Level = 50 }),
})
local SOLD_OUTFITS = EquipmentCore.OUTFITS - EquipmentCore.FREE_OUTFITS - #EquipmentCore.REWARD_OUTFITS
-- The slots a boss's set fills. A set is a collection (one boss's pieces, one look), never a bonus: pieces are picked
-- one by one for how somebody plays (the user's, 2026-12-22).
EquipmentCore.SET_SLOTS = table.freeze({ "Head", "Torso", "Legs" } :: { TData.TEquipmentSlot })
-- The kills of a boss without a new piece by which the next one is sure (its first kill always gives one), by the
-- boss's data Id: counted in TProfile.BossDry, told on the screen (SureIn).
EquipmentCore.SURE = table.freeze({
	[EEnemiesIds.SpiderQueen] = 15,
	[EEnemiesIds.TRex] = 25,
} :: { [number]: number })
-- Where a player is with GOOBER's lesson on their first piece from a boss (EquipmentController/Guide): the piece still to be
-- put on, on with its look still to be told apart from its power, or taught with his prize still to be put on. The wire's
-- (Equipment.Sync).
EquipmentCore.EGuide = table.freeze({ None = 0, Owed = 1, Look = 2, Prize = 3 })
-- What the client tells of it (Equipment.Guide): taught, which gives the prize; its prize shown, which ends it; or skipped.
EquipmentCore.EGuideTold = table.freeze({ Taught = 1, Over = 2, Skipped = 3 })
-- The cosmetic it gives, by Name (Data/Cosmetics/GooberHead): nothing else does.
EquipmentCore.LESSON_PRIZE = "GOOBER's Head"
-- A save with nothing in it: what a profile holds before its first change.
EquipmentCore.EMPTY = table.freeze({
	Owned = table.freeze({}),
	Equipped = table.freeze({}),
}) :: TSave

-- Every piece by Name, disabled ones too (TEquipment.Enabled): a save and the console still find it. The lists below
-- (All, BySlot, Looks, LooksByPlace, a class's and a boss's) hold enabled pieces and cosmetics only.
EquipmentCore.ByName = {} :: { [string]: TEquipment }
-- Every piece in the order the screen deals them: by rarity, a set's pieces together, then by slot, then by Id.
EquipmentCore.All = table.clone(DataCore.Equipment.All) :: { TEquipment }
-- Each slot's pieces in that order, and the EarlyUnlock piece a slot holds until it is emptied by hand.
EquipmentCore.BySlot = {} :: { [string]: { TEquipment } }
EquipmentCore.Starters = {} :: { [string]: TEquipment }

local function slotIndex(slot: string): number
	return table.find(EquipmentCore.LOOK_SLOTS, slot :: any) or 0
end

table.sort(EquipmentCore.All, function(a: TEquipment, b: TEquipment): boolean
	if a.Rarity ~= b.Rarity then return ERarities[a.Rarity] < ERarities[b.Rarity] end
	if a.Set ~= b.Set then return (a.Set or "") < (b.Set or "") end
	if a.Slot ~= b.Slot then return slotIndex(a.Slot) < slotIndex(b.Slot) end
	return a.Id < b.Id
end)
for _, slot in EquipmentCore.SLOTS do
	EquipmentCore.BySlot[slot] = {}
end
for _, item in DataCore.Equipment.Every do
	EquipmentCore.ByName[item.Name] = item
end
for _, item in EquipmentCore.All do
	table.insert(EquipmentCore.BySlot[item.Slot], item)
	if item.EarlyUnlock and not EquipmentCore.Starters[item.Slot] then EquipmentCore.Starters[item.Slot] = item end
end
-- A cosmetic's look Id is its own past this, so one byte names a piece's look or a cosmetic: both stay under it.
EquipmentCore.LOOK_IDS = 128
-- Every look in the order the locker deals them: by rarity, then by place, the pieces' before the cosmetics'.
EquipmentCore.Looks = {} :: { TLook }
-- Looks, then the cosmetics kept from players: what a save may hold, for whoever reads an owner's looks.
EquipmentCore.HeldLooks = {} :: { TLook }
EquipmentCore.LooksByPlace = {} :: { [string]: { TLook } }
EquipmentCore.LookById = {} :: { [number]: TLook }
EquipmentCore.LookByName = {} :: { [string]: TLook }
-- Each piece's own look, by the piece's Id.
EquipmentCore.LookOfPiece = {} :: { [number]: TLook }
-- The looks each class's players own with it (TCosmetic.Class), by the class's Name.
local classLooks: { [string]: { TLook } } = {}
local PLACE_OF_PIECE: { [string]: TData.TLookPlace } =
	table.freeze({ Head = "Head", Torso = "Torso", Legs = "Legs", Accessory = "Extra" }) :: any
local function placeIndex(place: string): number
	return table.find(EquipmentCore.PLACES, place :: any) or 0
end
for _, item in DataCore.Equipment.Every do
	assert(item.Id < EquipmentCore.LOOK_IDS, `EquipmentCore: piece Id {item.Id} past LOOK_IDS`)
	local look: TLook = table.freeze({
		Id = item.Id,
		Name = item.Name,
		Place = PLACE_OF_PIECE[item.Slot],
		Rarity = item.Rarity,
		ModelName = item.ModelName,
		Material = item.Material,
		Icon = item.Icon,
		Piece = item,
	})
	EquipmentCore.LookById[look.Id] = look
	EquipmentCore.LookByName[look.Name] = look
	EquipmentCore.LookOfPiece[item.Id] = look
	if item.Enabled then table.insert(EquipmentCore.Looks, look) end
end
local keptLooks: { TLook } = {}
for _, cosmetic in DataCore.Cosmetics.Every do
	assert(cosmetic.Id < EquipmentCore.LOOK_IDS, `EquipmentCore: cosmetic Id {cosmetic.Id} past LOOK_IDS`)
	assert(not EquipmentCore.ByName[cosmetic.Name], `EquipmentCore: cosmetic {cosmetic.Name} has a piece's Name`)
	assert(
		(cosmetic.Place == "Aura") == (cosmetic.Aura ~= nil),
		`EquipmentCore: {cosmetic.Name}: the Aura place holds auras, and only it`
	)
	assert(
		(cosmetic.Place == "Movement") == (cosmetic.Movement ~= nil),
		`EquipmentCore: {cosmetic.Name}: the Movement place holds movements, and only it`
	)
	local look: TLook = table.freeze({
		Id = EquipmentCore.LOOK_IDS + cosmetic.Id,
		Name = cosmetic.Name,
		Place = cosmetic.Place,
		Rarity = cosmetic.Rarity,
		ModelName = cosmetic.ModelName or "",
		Material = cosmetic.Material,
		Icon = cosmetic.Icon,
		Cosmetic = cosmetic,
	})
	EquipmentCore.LookById[look.Id] = look
	EquipmentCore.LookByName[look.Name] = look
	if not cosmetic.Enabled then
		table.insert(keptLooks, look)
		continue
	end
	table.insert(EquipmentCore.Looks, look)
	local class = cosmetic.Class
	if class then
		classLooks[class] = classLooks[class] or {}
		table.insert(classLooks[class], look)
	end
end
table.sort(EquipmentCore.Looks, function(a: TLook, b: TLook): boolean
	if a.Rarity ~= b.Rarity then return ERarities[a.Rarity] < ERarities[b.Rarity] end
	if a.Place ~= b.Place then return placeIndex(a.Place) < placeIndex(b.Place) end
	return a.Id < b.Id
end)
table.move(EquipmentCore.Looks, 1, #EquipmentCore.Looks, 1, EquipmentCore.HeldLooks)
table.move(keptLooks, 1, #keptLooks, #EquipmentCore.HeldLooks + 1, EquipmentCore.HeldLooks)
for _, place in EquipmentCore.PLACES do
	EquipmentCore.LooksByPlace[place] = {}
end
for _, look in EquipmentCore.Looks do
	table.insert(EquipmentCore.LooksByPlace[look.Place], look)
end
for _, look in EquipmentCore.LookById do
	local brings = if look.Cosmetic then look.Cosmetic.Brings else nil
	assert(not brings or EquipmentCore.LookByName[brings], `EquipmentCore: {look.Name} brings no look`)
end
for _, class in DataCore.Classes.Every do
	for _, name in class.Looks or {} do
		assert(EquipmentCore.LookByName[name], `EquipmentCore: {class.Name} comes with no look {name}`)
	end
end
local classNames: { [string]: true } = {}
for _, class in DataCore.Classes.Every do
	classNames[class.Name] = true
end
for class, looks in classLooks do
	assert(classNames[class], `EquipmentCore: a cosmetic's Class {class} names no class`)
	table.freeze(looks)
end
-- Each leaderboard prize's aura (TCosmetic.Leaderboard), by the stat: a crown brings its board's.
local leaderboardAuras: { [string]: TLook } = {}
for _, look in EquipmentCore.LooksByPlace.Aura do
	local board = if look.Cosmetic then look.Cosmetic.Leaderboard else nil
	if board then leaderboardAuras[board] = look end
end
-- Every piece some boss drops, by the boss's data Id, the rarest first (the order the boss bar lists them).
local dropsByEnemy: { [number]: { TEquipment } } = {}
for _, item in EquipmentCore.All do
	local drop = item.Drop
	if not drop then continue end
	local list = dropsByEnemy[drop.Enemy]
	if not list then
		list = {}
		dropsByEnemy[drop.Enemy] = list
	end
	table.insert(list, item)
end
for _, list in dropsByEnemy do
	table.sort(list, function(a: TEquipment, b: TEquipment): boolean
		local chanceA, chanceB = (a.Drop :: TData.TEquipmentDrop).Chance, (b.Drop :: TData.TEquipmentDrop).Chance
		if chanceA ~= chanceB then return chanceA < chanceB end
		return a.Id < b.Id
	end)
	table.freeze(list)
end
-- The bosses that promise a new piece (SURE), by data Id in order: the wire's order (Equipment.Sync).
EquipmentCore.DROPPERS = {} :: { number }
for enemyId in EquipmentCore.SURE do
	table.insert(EquipmentCore.DROPPERS, enemyId)
end
table.sort(EquipmentCore.DROPPERS)
table.freeze(EquipmentCore.DROPPERS)
-- Every piece a completed mission may give (TEquipment.MissionChance), in slot order: what the mission map's prizes and
-- the EXTRACTED panel's roll show.
EquipmentCore.MISSION_PIECES = {} :: { TEquipment }
for _, item in EquipmentCore.All do
	if item.MissionChance then table.insert(EquipmentCore.MISSION_PIECES, item) end
end
table.sort(EquipmentCore.MISSION_PIECES, function(a: TEquipment, b: TEquipment): boolean
	local slots = EquipmentCore.SLOTS
	return (table.find(slots, a.Slot) or 0) < (table.find(slots, b.Slot) or 0)
end)
table.freeze(EquipmentCore.MISSION_PIECES)
local NO_DROPS: { TEquipment } = table.freeze({})
-- The pieces another version of a boss gives besides the boss's own (its Drop names the version), and the whole of what it
-- drops, its own first: by the version's data Id.
local versionDrops: { [number]: { TEquipment } } = {}
local versionWhole: { [number]: { TEquipment } } = {}
-- Every piece a version of a boss gives.
EquipmentCore.VERSION_PIECES = {} :: { TEquipment }
for enemyId, own in dropsByEnemy do
	local kindId = DataCore.KindOf(enemyId)
	if kindId == enemyId then continue end
	local whole = table.clone(own)
	for _, item in dropsByEnemy[kindId] or NO_DROPS do
		table.insert(whole, item)
	end
	for _, item in own do
		table.insert(EquipmentCore.VERSION_PIECES, item)
	end
	versionDrops[enemyId] = own
	versionWhole[enemyId] = table.freeze(whole)
end
table.freeze(EquipmentCore.VERSION_PIECES)
local NO_LOOKS: { TLook } = table.freeze({})
local NO_COLORS: { string } = table.freeze({})

table.freeze(EquipmentCore.All)
table.freeze(EquipmentCore.ByName)
table.freeze(EquipmentCore.BySlot)
table.freeze(EquipmentCore.Starters)
table.freeze(EquipmentCore.Looks)
table.freeze(EquipmentCore.HeldLooks)
table.freeze(EquipmentCore.LooksByPlace)
table.freeze(EquipmentCore.LookById)
table.freeze(EquipmentCore.LookByName)
table.freeze(EquipmentCore.LookOfPiece)

-- The most MaxHealth worn pieces can add together: the best of each slot.
EquipmentCore.MOST_MAX_HEALTH = 0
for _, slot in EquipmentCore.SLOTS do
	local best = 0
	for _, item in EquipmentCore.BySlot[slot] do
		for _, bonus in item.Stats do
			if bonus.Stat == "MaxHealth" then best = math.max(best, bonus.Value) end
		end
	end
	EquipmentCore.MOST_MAX_HEALTH += best
end

-- A profile's save, or the empty one when it has none yet.
function EquipmentCore.SaveOf(save: TSave?): TSave
	return save or EquipmentCore.EMPTY
end

function EquipmentCore.IsOwned(save: TSave, item: TEquipment): boolean
	return item.EarlyUnlock == true or save.Owned[item.Name] == true
end

-- The piece a slot holds, nil for none. A slot never picked holds its EarlyUnlock piece; one emptied by hand holds "".
function EquipmentCore.EquippedOf(save: TSave, slot: string): TEquipment?
	local name = save.Equipped[slot]
	if name == "" then return nil end
	local item = if name then EquipmentCore.ByName[name] else EquipmentCore.Starters[slot]
	if not item or item.Slot ~= slot or not EquipmentCore.IsOwned(save, item) then return nil end
	return item
end

function EquipmentCore.IsEquipped(save: TSave, item: TEquipment): boolean
	return EquipmentCore.EquippedOf(save, item.Slot) == item
end

-- Where the owner of `save` is with the lesson (EGuide): everybody who holds a boss's piece is taught once. One who put it on
-- by themselves (a receipt's EQUIP) starts at its look.
function EquipmentCore.GuideOf(save: TSave): number
	if save.Guide == "Done" then return EquipmentCore.EGuide.None end
	if save.Guide == "Given" then return EquipmentCore.EGuide.Prize end
	local ownsOne = false
	for _, item in EquipmentCore.All do
		if not item.Drop or not EquipmentCore.IsOwned(save, item) then continue end
		if EquipmentCore.IsEquipped(save, item) then return EquipmentCore.EGuide.Look end
		ownsOne = true
	end

	return if ownsOne then EquipmentCore.EGuide.Owed else EquipmentCore.EGuide.None
end

-- The look place a piece's look is worn in: its slot's, the Accessory's an Extra.
function EquipmentCore.PlaceOfPiece(slot: TData.TEquipmentSlot): TData.TLookPlace
	return PLACE_OF_PIECE[slot]
end

-- Whether the save owns `look`: a piece's with the piece, a cosmetic once given (a class's own with the class:
-- ClassLooks).
function EquipmentCore.OwnsLook(save: TSave, look: TLook): boolean
	if look.Piece then return EquipmentCore.IsOwned(save, look.Piece) end
	local owned = save.CosmeticsOwned
	return owned ~= nil and owned[look.Name] == true
end

-- The looks a player of `class` owns with it (TCosmetic.Class: its own parts), given as the class is.
function EquipmentCore.ClassLooks(class: TData.TClass): { TLook }
	return classLooks[class.Name] or NO_LOOKS
end

-- What look slot `slot` draws: the look set on it while it is owned and of the slot's place; a slot never set, the
-- piece it follows (FOLLOWS) in its own look. Nil for none.
function EquipmentCore.LookIn(save: TSave, slot: string): TLook?
	local names = save.Looks
	local name = if names then names[slot] else nil
	if name == nil then
		local follows = EquipmentCore.FOLLOWS[slot]
		local item = if follows then EquipmentCore.EquippedOf(save, follows) else nil
		return if item then EquipmentCore.LookOfPiece[item.Id] else nil
	end
	local look = EquipmentCore.LookByName[name]
	if not look or look.Place ~= EquipmentCore.PlaceOf[slot] or not EquipmentCore.OwnsLook(save, look) then
		return nil
	end

	return look
end

-- What each look slot draws, by slot (none missing): a look in two (one set, one followed) only in its first.
function EquipmentCore.DrawnOf(save: TSave): { [string]: TLook }
	local drawn: { [string]: TLook } = {}
	local seen: { [TLook]: true } = {}
	for _, slot in EquipmentCore.LOOK_SLOTS do
		local look = EquipmentCore.LookIn(save, slot)
		if not look or seen[look] then continue end
		seen[look] = true
		drawn[slot] = look
	end

	return drawn
end

-- The looks `slots` (slot -> look) draw on a body, in slot order, then what its movement brings while no slot wears it
-- (TCosmetic.Brings: Gargoyle Flight's wings), but over wings of its own (HasWings).
function EquipmentCore.DrawnList(slots: { [string]: TLook }): { TLook }
	local list = {}
	for _, slot in EquipmentCore.LOOK_SLOTS do
		local look = slots[slot]
		if look then table.insert(list, look) end
	end

	local movement = slots.Movement
	local brings = if movement and movement.Cosmetic then movement.Cosmetic.Brings else nil
	local brought = if brings then EquipmentCore.LookByName[brings] else nil
	if not brought or table.find(list, brought) then return list end
	-- A body with wings of its own flies on those.
	for _, look in list do
		if look.Cosmetic and look.Cosmetic.HasWings then return list end
	end
	table.insert(list, brought)

	return list
end

-- How a body drawing `looks` moves (the first movement among them), nil for the plain walk.
function EquipmentCore.MovementOf(looks: { TLook }): TData.TMovement?
	for _, look in looks do
		local movement = if look.Cosmetic then look.Cosmetic.Movement else nil
		if movement then return movement :: TData.TMovement end
	end

	return nil
end

-- The aura `look` comes with, put on with it when no aura is: a leaderboard crown's is its board's. Nil for none.
function EquipmentCore.AuraOf(look: TLook): TLook?
	local board = if look.Cosmetic and look.Place ~= "Aura" then look.Cosmetic.Leaderboard else nil
	return if board then leaderboardAuras[board] else nil
end

-- Whether `look` hides the avatar's own accessories where it is worn (a helm over the hats and hair): a part of the
-- body (OverAccessories: horns, a tail, wings) or a headset is worn with them.
function EquipmentCore.Covers(look: TLook): boolean
	local owner = look.Cosmetic or look.Piece
	return not (owner and owner.OverAccessories)
end

-- How far up `look` draws its wearer's own head, into its screen (TCosmetic.HeadLift); nil for any that is no head.
function EquipmentCore.LiftOf(look: TLook): number?
	return if look.Cosmetic then look.Cosmetic.HeadLift else nil
end

-- Those of `looks` that are seen: a head closed all round (TCosmetic.HeadLift) hides every other look of the head, which
-- would come out through it. They stay worn. `looks` itself when nothing is hidden.
function EquipmentCore.SeenOf(looks: { TLook }): { TLook }
	local closed: TLook? = nil
	for _, look in looks do
		if EquipmentCore.LiftOf(look) then closed = look end
	end
	if not closed then return looks end

	local seen = {}
	for _, look in looks do
		if look == closed or look.Place ~= "Head" then table.insert(seen, look) end
	end
	return seen
end

-- The Animal Box look `look` is (TCosmetic.Animal: Utils/animalBox draws it, not a model of its own), nil for any other.
function EquipmentCore.AnimalOf(look: TLook): string?
	return if look.Cosmetic then look.Cosmetic.Animal else nil
end

-- The colour slots `look` can be repainted (TCosmetic.Colors or the piece's TEquipment.Colors, the COLORS pass): none
-- for one that cannot be.
function EquipmentCore.ColorSlotsOf(look: TLook): { string }
	local owner = look.Cosmetic or look.Piece
	return if owner and owner.Colors then owner.Colors else NO_COLORS
end

-- The paint of `look`'s glowing slot (TCosmetic.Glow, or its piece's TEquipment.Glow) among `paints`, which the effects
-- it throws follow; nil for a look with no glow or one in its own colour.
function EquipmentCore.GlowOf(look: TLook, paints: { ColorsCore.TPaint }?): ColorsCore.TPaint?
	local owner = look.Cosmetic or look.Piece
	local glow = if owner then owner.Glow else nil
	if not glow or not paints then return nil end
	local slot = table.find(EquipmentCore.ColorSlotsOf(look), glow)
	local paint = if slot then paints[slot] else nil

	return if paint and paint.Top then paint else nil
end

-- `count` colour slots' paints from their saved codes (TSave.Colors, TOutfit.Colors), ColorsCore.OWN where none.
local function decodePaints(codes: { string }?, count: number): { ColorsCore.TPaint }
	local paints = table.create(count, ColorsCore.OWN)
	for index = 1, count do
		paints[index] = ColorsCore.Decode(if codes then codes[index] else nil)
	end

	return paints
end

-- How `save` paints each of `look`'s colour slots (ColorsCore.OWN: its own colour).
function EquipmentCore.PaintOf(save: TSave, look: TLook): { ColorsCore.TPaint }
	return decodePaints(if save.Colors then save.Colors[look.Name] else nil, #EquipmentCore.ColorSlotsOf(look))
end

-- Whether `paints` on `look` are paint `save` keeps already: as it is worn, or in one of its outfits (TOutfit.Colors).
-- Kept paint goes back on without the STYLE pass (from a trial that is over: drawn in the looks' own colours until it is
-- bought), so an outfit made during the trial can still be worn (CanWear).
function EquipmentCore.IsKeptPaint(save: TSave, look: TLook, paints: { ColorsCore.TPaint }): boolean
	if ColorsCore.SamePaints(paints, EquipmentCore.PaintOf(save, look)) then return true end
	for _, outfit in save.Outfits or {} do
		local codes = if outfit.Colors then outfit.Colors[look.Name] else nil
		if codes and ColorsCore.SamePaints(paints, decodePaints(codes, #paints)) then return true end
	end

	return false
end

-- Whether `look` can be moved where it sits (ADJUST): one with a model, worn on the head or as an extra.
function EquipmentCore.CanAdjust(look: TLook): boolean
	return look.ModelName ~= "" and (look.Place == "Head" or look.Place == "Extra")
end

-- ADJUST's values at rest: `look` where its model puts it.
function EquipmentCore.RestAdjust(): { number }
	return table.create(#EquipmentCore.ADJUSTS, EquipmentCore.ADJUST_REST)
end

-- How `save` moves `look` (ADJUSTS' values in order); at rest when it never moved it.
function EquipmentCore.AdjustOf(save: TSave, look: TLook): { number }
	local saved = if save.Adjust then save.Adjust[look.Name] else nil
	local values = EquipmentCore.RestAdjust()
	if not saved then return values end
	for index in values do
		local value = saved[index]
		if type(value) == "number" then values[index] = math.clamp(math.round(value), 0, 100) end
	end

	return values
end

-- Whether ADJUST's `values` are the ones `kept` holds (a saved list, or nil for a look never moved), a value it lacks
-- being at rest.
function EquipmentCore.SameAdjust(values: { number }, kept: { number }?): boolean
	for index in EquipmentCore.ADJUSTS do
		local value = if kept and type(kept[index]) == "number" then kept[index] else EquipmentCore.ADJUST_REST
		if values[index] ~= value then return false end
	end

	return true
end

-- Whether ADJUST's `values` on `look` are kept by `save` already: as it is worn, or in one of its outfits (TOutfit.Adjust).
-- As IsKeptPaint: kept values go back on without the STYLE pass (drawn at rest until it is bought), so an outfit made
-- during a trial can still be worn (CanWear).
function EquipmentCore.IsKeptAdjust(save: TSave, look: TLook, values: { number }): boolean
	if EquipmentCore.SameAdjust(values, if save.Adjust then save.Adjust[look.Name] else nil) then return true end
	for _, outfit in save.Outfits or {} do
		local kept = if outfit.Adjust then outfit.Adjust[look.Name] else nil
		if kept and EquipmentCore.SameAdjust(values, kept) then return true end
	end

	return false
end

-- Whether ADJUST's `values` leave a look where its model puts it.
function EquipmentCore.IsAtRest(values: { number }): boolean
	for _, value in values do
		if value ~= EquipmentCore.ADJUST_REST then return false end
	end

	return true
end

-- Where ADJUST's `values` put a look, in its body attachment's space (Y up, -Z the body's front) on a body `scale`
-- times an avatar's size, how many times its own size it is drawn, and how far (studs) each of its side pieces moves
-- out to its side (equipmentPieces' Side).
function EquipmentCore.AdjustFrame(values: { number }, scale: number): (CFrame, number, number)
	local reach = EquipmentCore.ADJUST_REACH
	local function share(index: number): number
		return ((values[index] or EquipmentCore.ADJUST_REST) - EquipmentCore.ADJUST_REST) / EquipmentCore.ADJUST_REST
	end
	local offset = Vector3.new(share(3) * reach.Sideways, share(1) * reach.Height, -share(2) * reach.Forward)

	local turn = CFrame.Angles(0, math.rad(share(4) * reach.Turn), 0)
	return CFrame.new(offset * scale) * turn, 1 + share(5) * reach.Size, share(6) * reach.Spread * scale
end

-- Appends how `looks` are painted and moved to `into` (u8s), look by look: its paint (ColorsCore.Pack) when it has
-- colour slots, then its ADJUST values when it can be adjusted. UnpackLooks reads it back given the same looks.
function EquipmentCore.PackLooks(
	looks: { TLook },
	paintOf: (TLook) -> { ColorsCore.TPaint },
	adjustOf: (TLook) -> { number },
	into: { number }
)
	for _, look in looks do
		if #EquipmentCore.ColorSlotsOf(look) > 0 then ColorsCore.Pack(paintOf(look), into) end
		if not EquipmentCore.CanAdjust(look) then continue end
		for _, value in adjustOf(look) do
			table.insert(into, math.clamp(math.round(value), 0, 100))
		end
	end
end

-- Reads PackLooks' bytes for `looks` from `bytes` at `at`: each look's paint and ADJUST values by look Id (none for one
-- that has none), and the index after them.
function EquipmentCore.UnpackLooks(
	looks: { TLook },
	bytes: { number },
	at: number
): ({ [number]: { ColorsCore.TPaint } }, { [number]: { number } }, number)
	local paints, adjusts = {}, {}
	for _, look in looks do
		local count = #EquipmentCore.ColorSlotsOf(look)
		if count > 0 then
			paints[look.Id], at = ColorsCore.Unpack(bytes, at, count)
		end
		if not EquipmentCore.CanAdjust(look) then continue end
		local values = table.create(#EquipmentCore.ADJUSTS)
		for index in EquipmentCore.ADJUSTS do
			values[index] = math.clamp(bytes[at] or EquipmentCore.ADJUST_REST, 0, 100)
			at += 1
		end
		adjusts[look.Id] = values
	end

	return paints, adjusts, at
end

-- The looks `dress` draws, slot by slot in LOOK_SLOTS' order (none for an empty slot), then what its movement brings
-- (DrawnList: Gargoyle Flight's wings), so a brought look is painted and moved as saved wherever the dress is drawn.
function EquipmentCore.DressLooks(dress: TDress): { TLook }
	local slots = {}
	for _, slot in EquipmentCore.LOOK_SLOTS do
		local look = EquipmentCore.LookById[dress.Slots[slot] or 0]
		if look then slots[slot] = look end
	end

	return EquipmentCore.DrawnList(slots)
end

-- Appends `dress` to `into` (u8s): a look Id a slot in LOOK_SLOTS' order (0 for none), then how each of those is
-- painted and moved (PackLooks). UnpackDress reads it back.
function EquipmentCore.PackDress(dress: TDress, into: { number })
	for _, slot in EquipmentCore.LOOK_SLOTS do
		table.insert(into, dress.Slots[slot] or 0)
	end
	EquipmentCore.PackLooks(EquipmentCore.DressLooks(dress), function(look)
		return dress.Paints[look.Id] or table.create(#EquipmentCore.ColorSlotsOf(look), ColorsCore.OWN)
	end, function(look)
		return dress.Adjusts[look.Id] or EquipmentCore.RestAdjust()
	end, into)
end

-- Reads PackDress' bytes from `bytes` at `at`: the dress (a slot naming no look is empty) and the index after it.
function EquipmentCore.UnpackDress(bytes: { number }, at: number): (TDress, number)
	local slots = {}
	for _, slot in EquipmentCore.LOOK_SLOTS do
		local look = EquipmentCore.LookById[bytes[at] or 0]
		slots[slot] = if look then look.Id else 0
		at += 1
	end
	local dress: TDress = { Slots = slots, Paints = {}, Adjusts = {} }
	dress.Paints, dress.Adjusts, at = EquipmentCore.UnpackLooks(EquipmentCore.DressLooks(dress), bytes, at)

	return dress, at
end

-- Drops the paint of every look `save` no longer draws (Wear's rule, for a change made without a dress: a piece
-- equipped where its look follows it). Returns whether any went.
function EquipmentCore.ForgetUndrawn(save: TSave): boolean
	local colors = save.Colors
	if not colors then return false end
	local drawn: { [string]: true } = {}
	for _, look in EquipmentCore.DrawnList(EquipmentCore.DrawnOf(save)) do
		drawn[look.Name] = true
	end

	local isForgotten = false
	for name in colors do
		if drawn[name] then continue end
		colors[name] = nil
		isForgotten = true
	end
	if not next(colors) then save.Colors = nil end
	return isForgotten
end

-- What `save` draws as a dress: each slot's look (LookIn, a followed piece's too) and how each is painted and moved.
function EquipmentCore.DressOf(save: TSave): TDress
	local dress: TDress = { Slots = {}, Paints = {}, Adjusts = {} }
	for slot, look in EquipmentCore.DrawnOf(save) do
		dress.Slots[slot] = look.Id
	end
	for _, look in EquipmentCore.DressLooks(dress) do
		if #EquipmentCore.ColorSlotsOf(look) > 0 then dress.Paints[look.Id] = EquipmentCore.PaintOf(save, look) end
		if EquipmentCore.CanAdjust(look) then dress.Adjusts[look.Id] = EquipmentCore.AdjustOf(save, look) end
	end

	return dress
end

-- Whether `save` may wear `dress`: every look owned and in a slot of its place, none in two slots, every paint and
-- ADJUST value valid, and any paint other than a look's own colours or ADJUST off its rest only with the STYLE pass or its
-- trial (`hasPass`), or as `save` keeps it already: what a trial that is over left stays as it was, and only new paint
-- or a new move needs the pass.
function EquipmentCore.CanWear(save: TSave, dress: TDress, hasPass: boolean): boolean
	local seen: { [number]: true } = {}
	for slot, lookId in dress.Slots do
		if lookId == 0 then continue end
		local look = EquipmentCore.LookById[lookId]
		local place = EquipmentCore.PlaceOf[slot]
		if not look or not place or look.Place ~= place or seen[lookId] then return false end
		if not EquipmentCore.OwnsLook(save, look) then return false end
		seen[lookId] = true
	end
	for lookId, paints in dress.Paints do
		local look = EquipmentCore.LookById[lookId]
		if not look or #paints ~= #EquipmentCore.ColorSlotsOf(look) then return false end
		for _, paint in paints do
			if not ColorsCore.IsValidPaint(paint) then return false end
		end
		if not hasPass and not ColorsCore.IsAllOwn(paints) and not EquipmentCore.IsKeptPaint(save, look, paints) then
			return false
		end
	end
	for lookId, values in dress.Adjusts do
		local look = EquipmentCore.LookById[lookId]
		if not look or not EquipmentCore.CanAdjust(look) or #values ~= #EquipmentCore.ADJUSTS then return false end
		for _, value in values do
			if value ~= math.floor(value) or value < 0 or value > 100 then return false end
		end
		if
			not hasPass
			and not EquipmentCore.IsAtRest(values)
			and not EquipmentCore.IsKeptAdjust(save, look, values)
		then
			return false
		end
	end

	return true
end

-- Writes `dress` into `save` (checked first: CanWear): every slot set by hand from now on, and each look it draws
-- painted and moved as it says (its own colours and its rest kept as no entry). Its paints are the only ones kept: a
-- look taken off forgets its colours (ForgetUndrawn), so only a worn look's card is ever drawn painted, live.
function EquipmentCore.Wear(save: TSave, dress: TDress)
	local names = {}
	for _, slot in EquipmentCore.LOOK_SLOTS do
		local look = EquipmentCore.LookById[dress.Slots[slot] or 0]
		names[slot] = if look then look.Name else ""
	end
	save.Looks = names

	local colors = {}
	for _, look in EquipmentCore.DressLooks(dress) do
		local paints = dress.Paints[look.Id]
		if not paints or ColorsCore.IsAllOwn(paints) then continue end
		local codes = table.create(#paints)
		for index, paint in paints do
			codes[index] = ColorsCore.Encode(paint)
		end
		colors[look.Name] = codes
	end
	save.Colors = if next(colors) then colors else nil

	local adjusts = save.Adjust or {}
	for lookId, values in dress.Adjusts do
		local look = EquipmentCore.LookById[lookId]
		if look then adjusts[look.Name] = if EquipmentCore.IsAtRest(values) then nil else table.clone(values) end
	end
	save.Adjust = if next(adjusts) then adjusts else nil
end

-- How many outfit slots `save` has open: the free ones, those levels opened and those bought.
function EquipmentCore.OutfitSlotsOf(save: TSave): number
	return EquipmentCore.FREE_OUTFITS
		+ math.min(save.OutfitRewards or 0, #EquipmentCore.REWARD_OUTFITS)
		+ math.min(save.OutfitSlots or 0, SOLD_OUTFITS)
end

-- The level whose reward opens outfit slot `index`, nil for one that is everybody's or sold.
function EquipmentCore.OutfitLevelOf(index: number): number?
	for _, reward in EquipmentCore.REWARD_OUTFITS do
		if reward.Slot == index then return reward.Level end
	end

	return nil
end

function EquipmentCore.IsOutfitOpen(save: TSave, index: number): boolean
	if index < 1 or index > EquipmentCore.OUTFITS then return false end
	if index <= EquipmentCore.FREE_OUTFITS then return true end
	-- Its place among those sold.
	local place = index - EquipmentCore.FREE_OUTFITS
	for order, reward in EquipmentCore.REWARD_OUTFITS do
		if reward.Slot == index then return order <= (save.OutfitRewards or 0) end
		if reward.Slot < index then
			place -= 1
		end
	end

	return place <= (save.OutfitSlots or 0)
end

-- The outfit slot for sale with those of `open` open: the first closed one that no level opens, nil for none left.
function EquipmentCore.NextOutfitForSale(open: { [number]: boolean }): number?
	for index = 1, EquipmentCore.OUTFITS do
		if not open[index] and not EquipmentCore.OutfitLevelOf(index) then return index end
	end

	return nil
end

-- How many outfit slots are left to buy.
function EquipmentCore.OutfitsLeftToBuy(save: TSave): number
	return math.max(SOLD_OUTFITS - (save.OutfitSlots or 0), 0)
end

-- Puts right the outfit slots of a save from before some were kept for the levels (2026-12-29), in place: `claimed` of
-- REWARD_OUTFITS were opened by levels already claimed, counted among those sold then; more bought than are sold now open
-- the levels' own; and an outfit left in a closed slot moves to an open empty one. Whether anything changed.
function EquipmentCore.SettleOutfits(save: TSave, claimed: number): boolean
	local bought, opened = save.OutfitSlots or 0, save.OutfitRewards or 0
	local missing = math.max(claimed - opened, 0)
	local sold = math.max(bought - missing, 0)
	local spare = math.max(sold - SOLD_OUTFITS, 0)
	local hasChanged = missing + spare > 0
	if hasChanged then
		save.OutfitRewards = math.min(opened + missing + spare, #EquipmentCore.REWARD_OUTFITS)
		save.OutfitSlots = sold - spare
	end

	local outfits = save.Outfits
	if not outfits then return hasChanged end
	for from = 1, EquipmentCore.OUTFITS do
		local outfit = outfits[tostring(from)]
		if not outfit or EquipmentCore.IsOutfitOpen(save, from) then continue end
		for to = 1, EquipmentCore.OUTFITS do
			if outfits[tostring(to)] or not EquipmentCore.IsOutfitOpen(save, to) then continue end
			outfits[tostring(to)], outfits[tostring(from)] = outfit, nil
			hasChanged = true
			break
		end
	end

	return hasChanged
end

-- `dress` as an outfit is saved (TOutfit: by Name).
function EquipmentCore.OutfitOf(dress: TDress): TProfile.TOutfit
	local outfit: TProfile.TOutfit = { Looks = {} }
	for _, slot in EquipmentCore.LOOK_SLOTS do
		local look = EquipmentCore.LookById[dress.Slots[slot] or 0]
		outfit.Looks[slot] = if look then look.Name else ""
	end

	local colors, adjusts = {}, {}
	for _, look in EquipmentCore.DressLooks(dress) do
		local paints = dress.Paints[look.Id]
		if paints and not ColorsCore.IsAllOwn(paints) then
			local codes = table.create(#paints)
			for index, paint in paints do
				codes[index] = ColorsCore.Encode(paint)
			end
			colors[look.Name] = codes
		end
		local values = dress.Adjusts[look.Id]
		if values and not EquipmentCore.IsAtRest(values) then adjusts[look.Name] = table.clone(values) end
	end
	outfit.Colors = if next(colors) then colors else nil
	outfit.Adjust = if next(adjusts) then adjusts else nil

	return outfit
end

-- The dress outfit `outfit` is, as `save` can wear it now: a look it no longer owns left out (its slot empty).
function EquipmentCore.DressOfOutfit(save: TSave, outfit: TProfile.TOutfit): TDress
	local dress: TDress = { Slots = {}, Paints = {}, Adjusts = {} }
	for _, slot in EquipmentCore.LOOK_SLOTS do
		local look = EquipmentCore.LookByName[outfit.Looks[slot] or ""]
		local isWearable = look ~= nil
			and look.Place == EquipmentCore.PlaceOf[slot]
			and EquipmentCore.OwnsLook(save, look)
		dress.Slots[slot] = if look and isWearable then look.Id else 0
	end

	for _, look in EquipmentCore.DressLooks(dress) do
		local count = #EquipmentCore.ColorSlotsOf(look)
		if count > 0 then
			dress.Paints[look.Id] = decodePaints(if outfit.Colors then outfit.Colors[look.Name] else nil, count)
		end
		if EquipmentCore.CanAdjust(look) then
			local saved = if outfit.Adjust then outfit.Adjust[look.Name] else nil
			local values = EquipmentCore.RestAdjust()
			for index in values do
				local value = if saved then saved[index] else nil
				if type(value) == "number" then values[index] = math.clamp(math.round(value), 0, 100) end
			end
			dress.Adjusts[look.Id] = values
		end
	end

	return dress
end

-- The first empty look slot of `place` in `slots` (slot -> look Id, 0 or nil for none), nil when every one is taken.
function EquipmentCore.EmptySlotOf(slots: { [string]: number }, place: string): string?
	for _, slot in EquipmentCore.SlotsOf[place] or {} do
		if (slots[slot] or 0) == 0 then return slot end
	end

	return nil
end

-- Puts `look` on in `dress`: in `slot` (one of its place's) if given, else the first empty slot of its place, else its
-- place's first (what was there taken off); out of any other slot it was in (one copy of a look at a time). A crown
-- brings its aura (AuraOf) onto an empty Aura slot when `canWear` says it may; a crown it replaces takes its own off.
-- Returns the slot it went in.
function EquipmentCore.PutOn(dress: TDress, look: TLook, slot: string?, canWear: (TLook) -> boolean): string
	local slots = dress.Slots
	local at = slot or EquipmentCore.EmptySlotOf(slots, look.Place) or EquipmentCore.SlotsOf[look.Place][1]
	local was = EquipmentCore.SlotWith(slots, look.Id)
	if was then slots[was] = 0 end
	local replaced = EquipmentCore.LookById[slots[at] or 0]
	if replaced then EquipmentCore.TakeOff(dress, at) end
	slots[at] = look.Id

	local aura = EquipmentCore.AuraOf(look)
	if aura and (slots.Aura or 0) == 0 and canWear(aura) then slots.Aura = aura.Id end
	return at
end

-- Empties look slot `slot` in `dress`; the aura its crown brought (AuraOf) goes with it while still on.
function EquipmentCore.TakeOff(dress: TDress, slot: string)
	local slots = dress.Slots
	local look = EquipmentCore.LookById[slots[slot] or 0]
	slots[slot] = 0
	local aura = if look then EquipmentCore.AuraOf(look) else nil
	if aura and slots.Aura == aura.Id then slots.Aura = 0 end
end

-- `dress` as a change of class from `old` to `new` leaves it: what the old one came with (TClass.Looks) taken off while
-- still on, unless the new one comes with it too, and what the new one comes with that `canWear` allows put into an
-- empty slot of its place (a movement into the Movement slot while it is the plain walk). Returns whether it changed.
function EquipmentCore.ChangeClass(
	dress: TDress,
	old: TData.TClass?,
	new: TData.TClass,
	canWear: (TLook) -> boolean
): boolean
	local newLooks: { [string]: true } = {}
	for _, name in new.Looks or {} do
		newLooks[name] = true
	end

	local isChanged = false
	for _, name in if old then old.Looks or {} else {} do
		local look = EquipmentCore.LookByName[name]
		local slot = if look and not newLooks[name] then EquipmentCore.SlotWith(dress.Slots, look.Id) else nil
		if not slot then continue end
		EquipmentCore.TakeOff(dress, slot)
		isChanged = true
	end
	for _, name in new.Looks or {} do
		local look = EquipmentCore.LookByName[name]
		if not look or not canWear(look) or EquipmentCore.SlotWith(dress.Slots, look.Id) then continue end
		local slot = EquipmentCore.EmptySlotOf(dress.Slots, look.Place)
		if not slot then continue end
		EquipmentCore.PutOn(dress, look, slot, canWear)
		isChanged = true
	end

	return isChanged
end

-- A copy of `dress` another can change without changing it.
function EquipmentCore.CloneDress(dress: TDress): TDress
	local paints, adjusts = {}, {}
	for lookId, list in dress.Paints do
		paints[lookId] = table.clone(list)
	end
	for lookId, values in dress.Adjusts do
		adjusts[lookId] = table.clone(values)
	end

	return { Slots = table.clone(dress.Slots), Paints = paints, Adjusts = adjusts }
end

-- A dress that wears nothing.
function EquipmentCore.EmptyDress(): TDress
	return { Slots = {}, Paints = {}, Adjusts = {} }
end

-- The look slot in `slots` drawing look `lookId`, nil for none.
function EquipmentCore.SlotWith(slots: { [string]: number }, lookId: number): string?
	for _, slot in EquipmentCore.LOOK_SLOTS do
		if slots[slot] == lookId then return slot end
	end

	return nil
end

-- What `pieces` (the worn ones, at most one a slot) add to `stat` together, 0 with none.
function EquipmentCore.StatOfPieces(pieces: { TEquipment }, stat: TData.TEquipmentStat): number
	local total = 0
	for _, item in pieces do
		for _, bonus in item.Stats do
			if bonus.Stat == stat then
				total += bonus.Value
			end
		end
	end

	return total
end

-- The debuffs `pieces` lay on their wearer's hits, by kind of weapon (PassivesCore.Shape); nil for none.
function EquipmentCore.MarksOfPieces(pieces: { TEquipment }): { TData.TEquipmentMark }?
	local marks: { TData.TEquipmentMark }? = nil
	for _, item in pieces do
		for _, mark in item.Marks or {} do
			marks = marks or {}
			table.insert(marks :: { TData.TEquipmentMark }, mark)
		end
	end

	return marks
end

-- The pieces the save wears, one a slot that holds one, shown or not.
function EquipmentCore.WornOf(save: TSave): { TEquipment }
	local pieces = table.create(#EquipmentCore.SLOTS)
	for _, slot in EquipmentCore.SLOTS do
		local item = EquipmentCore.EquippedOf(save, slot)
		if item then table.insert(pieces, item) end
	end

	return pieces
end

-- What the save's worn pieces add to `stat` together; 0 with none.
function EquipmentCore.StatOf(save: TSave, stat: TData.TEquipmentStat): number
	return EquipmentCore.StatOfPieces(EquipmentCore.WornOf(save), stat)
end

-- A bonus as a stat row writes it: the number, then its words.
function EquipmentCore.StatText(bonus: TData.TEquipmentBonus): (string, string)
	return PassivesCore.Text(bonus.Stat, bonus.Value)
end

-- The pieces the enemy of data Id `enemyId` drops, the rarest first; empty for one that drops none. Another version of a
-- boss (TEnemy.VersionOf) drops the boss's, after any of its own (VersionDropsOf).
function EquipmentCore.DropsOf(enemyId: number): { TEquipment }
	return versionWhole[enemyId] or dropsByEnemy[DataCore.KindOf(enemyId)] or NO_DROPS
end

-- The pieces the version of a boss of data Id `enemyId` alone gives (the Crystal T-Rex's heart, the red Queen's eggs): sure on
-- its first kill, apart from the boss's own promise. Empty for the boss itself, and for a version with none.
function EquipmentCore.VersionDropsOf(enemyId: number): { TEquipment }
	return versionDrops[enemyId] or NO_DROPS
end

-- How many more kills of the boss of data Id `enemyId` bring `profile` a new piece for sure: 1 before the first, 0 once
-- they hold every piece it drops (or for one that promises none). A version's own piece is no part of it: it is always sure.
function EquipmentCore.SureIn(profile: TProfile.TProfile, enemyId: number): number
	local kindId = DataCore.KindOf(enemyId)
	local most = EquipmentCore.SURE[kindId]
	local enemy = DataCore.Enemies.ById[kindId]
	if not most or not enemy then return 0 end
	local save = EquipmentCore.SaveOf(profile.Equipment)
	local isLacking = false
	for _, item in EquipmentCore.DropsOf(kindId) do
		if not EquipmentCore.IsOwned(save, item) then isLacking = true end
	end
	if not isLacking then return 0 end
	if not profile.BossFights or not profile.BossFights[enemy.Name] then return 1 end
	local dry = if profile.BossDry then profile.BossDry[enemy.Name] or 0 else 0
	return math.max(most - dry, 1)
end

-- The piece `roll` (0 to 1) of a completed mission gives: each of `pieces` on its own MissionChance, side by side, so
-- one at most; nil for none. A piece not among them (owned already, switched off) leaves its share to nobody.
function EquipmentCore.MissionPieceAt(pieces: { TEquipment }, roll: number): TEquipment?
	for _, item in pieces do
		roll -= item.MissionChance or 0
		if roll < 0 then return item end
	end

	return nil
end

-- Who hands a piece out, in capitals: the boss that drops it, MISSIONS for one they give, or nil for a piece everybody
-- has.
function EquipmentCore.SourceOf(item: TEquipment): string?
	if item.MissionChance then return "MISSIONS" end
	local drop = item.Drop
	local enemy = if drop then DataCore.Enemies.ById[drop.Enemy] else nil
	return if enemy then string.upper(enemy.Name) else nil
end

-- What each champion's prize (TCosmetic.Leaderboard: its crown and its aura) is worn for, as the COSMETICS tab's ?
-- says it.
local CROWN_FOR = table.freeze({
	Kills = "the #1 of MOST KILLS (all time, weekly or daily)",
	Wave = "the #1 of HIGHEST WAVE (all time, weekly or daily)",
	Both = "whoever is #1 of MOST KILLS and of HIGHEST WAVE at once",
	Donations = "the #1 of TOP DONATORS (all time, weekly or daily)",
})

-- Where `cosmetic` comes from, as the COSMETICS tab's ? says it: `bundle` is the title of the offer that gives it, nil
-- for none (ShopCore, which requires this module, works it out).
function EquipmentCore.CosmeticFrom(cosmetic: TData.TCosmetic, bundle: string?): string
	local board = cosmetic.Leaderboard
	if board then return `Worn by {CROWN_FOR[board]}, and for a day after losing the spot.` end
	if cosmetic.Name == EquipmentCore.LESSON_PRIZE then
		return "GOOBER's gift to whoever learns how equipment works, with their first piece from a boss."
	end
	if cosmetic.IsDonor then return "Every player who donates to the game gets them, from 10 Robux." end
	if cosmetic.ForDoing then return "Given with an achievement and never sold." end
	if cosmetic.IsDailyPrize then return "A prize of the daily rewards, never sold." end
	if bundle then return `Comes with the {bundle}.` end
	return "Not obtainable yet."
end

-- Where a piece comes from, as the screen's ? says it: `bundle` is the title of the offer that gives it, nil for none.
-- `translate` (the client's Translate.T) puts it in the player's language; nil, English.
function EquipmentCore.WhereFrom(item: TEquipment, bundle: string?, translate: ((string) -> string)?): string
	local function T(text: string): string
		return if translate then translate(text) else text
	end
	local function F(template: string, values: { [string]: string | number }): string
		return (string.gsub(T(template), "{(%w+)}", values :: any))
	end

	if item.EarlyUnlock then return T("Every player starts with one.") end
	if item.IsDailyPrize then return T("A prize of the daily rewards, never sold.") end
	if item.MissionChance then
		return F(
			"Completing any mission can give it ({chance}% chance).",
			{ chance = math.round(item.MissionChance * 100) }
		)
	end
	if bundle then return F("Comes with the {bundle}.", { bundle = bundle }) end
	local drop = item.Drop
	local source = EquipmentCore.SourceOf(item)
	if not drop or not source then return T("Not obtainable yet.") end
	return F(
		"Drops from the {source} ({chance}% chance).",
		{ source = T(source), chance = math.round(drop.Chance * 100) }
	)
end

return table.freeze(EquipmentCore)
