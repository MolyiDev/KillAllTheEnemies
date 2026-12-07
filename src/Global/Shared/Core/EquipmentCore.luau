-- The equipment's rules, the same on both sides: one piece a slot, the EarlyUnlock pieces owned by everybody and worn
-- until a slot is emptied by hand, what the worn pieces and a whole set add, and how each piece's numbers and origin
-- are written. What a slot is drawn as is its own choice: the piece it holds, a look (any owned piece of that slot or
-- an owned cosmetic, Data/Cosmetics, whatever the slot holds; a cosmetic can be worn over the piece, both drawn) or
-- nothing; only the piece it holds counts. The Aura is a look slot no piece fills: an aura cosmetic or nothing. The
-- profile keeps pieces and cosmetics by Name (TProfile.Equipment); the wire carries piece Ids and look Ids (TLook.Id).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ColorsCore = require(script.Parent.ColorsCore)
local DataCore = require(script.Parent.DataCore)
local PassivesCore = require(script.Parent.PassivesCore)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

type TEquipment = TData.TEquipment
type TSave = TProfile.TEquipmentSave

-- Something a slot can be drawn as: a piece's own look, or a cosmetic.
export type TLook = {
	-- The wire's: the piece's Id, or LOOK_IDS past the cosmetic's Id.
	Id: number,
	-- The profile's key: the piece's or the cosmetic's Name, never the same for two looks.
	Name: string,
	Slot: TData.TLookSlot,
	Rarity: TData.TRarity,
	-- "" for an aura, which has no model (TCosmetic.Picture is its card's).
	ModelName: string,
	-- The piece it is the look of, or the cosmetic it is: one of the two.
	Piece: TEquipment?,
	Cosmetic: TData.TCosmetic?,
}

local EquipmentCore = {}

-- Seconds a dropped piece's card is up on its winner's screen (EquipmentDropController): the upgrade hands a boss held
-- back wait for it (UpgradesService).
EquipmentCore.DROP_SHOW_SECONDS = 4.6
EquipmentCore.SLOTS = table.freeze({ "Head", "Torso", "Legs", "Accessory" } :: { TData.TEquipmentSlot })
-- The slots a look is drawn in, the pieces' first (an index here is a slot's number on the wire, the same as in SLOTS
-- for those four), then the Aura, which only cosmetics fill.
EquipmentCore.LOOK_SLOTS = table.freeze({ "Head", "Torso", "Legs", "Accessory", "Aura" } :: { TData.TLookSlot })
-- The slots a set fills: a set is whole with one of its pieces in each, whatever the accessory.
EquipmentCore.SET_SLOTS = table.freeze({ "Head", "Torso", "Legs" } :: { TData.TEquipmentSlot })
-- The sets, by the key a piece names (TEquipment.Set): what one of its pieces in every slot adds on top of theirs.
-- One stat each, a stat no single piece gives, or none and a Text saying how the set ties its pieces' tricks together
-- (TricksCore.SETS): the equipment screen writes either on one row.
EquipmentCore.SETS = table.freeze({
	Tyrant = table.freeze({
		Name = "Tyrant",
		Stats = table.freeze({}),
		Text = "STOMPS REGROW SHIELD, 2X ROARS",
	}),
	Brood = table.freeze({
		Name = "Brood",
		Stats = table.freeze({}),
		Text = "IMPALE EVERY 12, POISON STABS, SILK UNDER",
	}),
}) :: { [string]: TData.TEquipmentSet }
-- A save with nothing in it: what a profile holds before its first change.
EquipmentCore.EMPTY = table.freeze({
	Owned = table.freeze({}),
	Equipped = table.freeze({}),
	Hidden = table.freeze({}),
}) :: TSave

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
for _, item in EquipmentCore.All do
	EquipmentCore.ByName[item.Name] = item
	table.insert(EquipmentCore.BySlot[item.Slot], item)
	if item.EarlyUnlock and not EquipmentCore.Starters[item.Slot] then EquipmentCore.Starters[item.Slot] = item end
end
-- A cosmetic's look Id is its own past this, so one byte names a piece's look or a cosmetic: both stay under it.
EquipmentCore.LOOK_IDS = 128
-- Every look in the order the COSMETICS tab deals them: by rarity, then by slot, the pieces' before the cosmetics'.
EquipmentCore.Looks = {} :: { TLook }
EquipmentCore.LooksBySlot = {} :: { [string]: { TLook } }
EquipmentCore.LookById = {} :: { [number]: TLook }
EquipmentCore.LookByName = {} :: { [string]: TLook }
-- Each piece's own look, by the piece's Id.
EquipmentCore.LookOfPiece = {} :: { [number]: TLook }
for _, item in EquipmentCore.All do
	assert(item.Id < EquipmentCore.LOOK_IDS, `EquipmentCore: piece Id {item.Id} past LOOK_IDS`)
	local look: TLook = table.freeze({
		Id = item.Id,
		Name = item.Name,
		Slot = item.Slot,
		Rarity = item.Rarity,
		ModelName = item.ModelName,
		Piece = item,
	})
	table.insert(EquipmentCore.Looks, look)
	EquipmentCore.LookOfPiece[item.Id] = look
end
for _, cosmetic in DataCore.Cosmetics.All do
	assert(cosmetic.Id < EquipmentCore.LOOK_IDS, `EquipmentCore: cosmetic Id {cosmetic.Id} past LOOK_IDS`)
	assert(not EquipmentCore.ByName[cosmetic.Name], `EquipmentCore: cosmetic {cosmetic.Name} has a piece's Name`)
	assert(
		(cosmetic.Slot == "Aura") == (cosmetic.Aura ~= nil),
		`EquipmentCore: {cosmetic.Name}: the Aura slot holds auras, and only it`
	)
	table.insert(
		EquipmentCore.Looks,
		table.freeze({
			Id = EquipmentCore.LOOK_IDS + cosmetic.Id,
			Name = cosmetic.Name,
			Slot = cosmetic.Slot,
			Rarity = cosmetic.Rarity,
			ModelName = cosmetic.ModelName or "",
			Cosmetic = cosmetic,
		}) :: TLook
	)
end
table.sort(EquipmentCore.Looks, function(a: TLook, b: TLook): boolean
	if a.Rarity ~= b.Rarity then return ERarities[a.Rarity] < ERarities[b.Rarity] end
	if a.Slot ~= b.Slot then return slotIndex(a.Slot) < slotIndex(b.Slot) end
	return a.Id < b.Id
end)
for _, slot in EquipmentCore.LOOK_SLOTS do
	EquipmentCore.LooksBySlot[slot] = {}
end
for _, look in EquipmentCore.Looks do
	EquipmentCore.LookById[look.Id] = look
	EquipmentCore.LookByName[look.Name] = look
	table.insert(EquipmentCore.LooksBySlot[look.Slot], look)
end
for _, class in DataCore.Classes.All do
	local aura = if class.Aura then EquipmentCore.LookByName[class.Aura] else nil
	assert(not class.Aura or (aura and aura.Slot == "Aura"), `EquipmentCore: {class.Name}'s Aura names no aura`)
end
-- Each leaderboard prize's aura (TCosmetic.Leaderboard), by the stat: a crown brings its board's.
local leaderboardAuras: { [string]: TLook } = {}
for _, look in EquipmentCore.LooksBySlot.Aura do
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
local NO_DROPS: { TEquipment } = table.freeze({})
local NO_COLORS: { string } = table.freeze({})
local NO_BONUSES: { TData.TEquipmentBonus } = table.freeze({})
local IS_SET_SLOT: { [string]: true } = {}
for _, slot in EquipmentCore.SET_SLOTS do
	IS_SET_SLOT[slot] = true
end

table.freeze(EquipmentCore.All)
table.freeze(EquipmentCore.ByName)
table.freeze(EquipmentCore.BySlot)
table.freeze(EquipmentCore.Starters)
table.freeze(EquipmentCore.Looks)
table.freeze(EquipmentCore.LooksBySlot)
table.freeze(EquipmentCore.LookById)
table.freeze(EquipmentCore.LookByName)
table.freeze(EquipmentCore.LookOfPiece)

-- The most MaxHealth worn pieces can add together: the best of each slot, and the best a set adds.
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
local mostSetHealth = 0
for _, set in EquipmentCore.SETS do
	for _, bonus in set.Stats do
		if bonus.Stat == "MaxHealth" then mostSetHealth = math.max(mostSetHealth, bonus.Value) end
	end
end
EquipmentCore.MOST_MAX_HEALTH += mostSetHealth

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

-- Whether the save draws slot `slot` bare (what it holds still counts).
function EquipmentCore.IsSlotHidden(save: TSave, slot: string): boolean
	return save.Hidden[slot] == true
end

-- Whether the save owns `look`: a piece's with the piece, a cosmetic once given.
function EquipmentCore.OwnsLook(save: TSave, look: TLook): boolean
	if look.Piece then return EquipmentCore.IsOwned(save, look.Piece) end
	local owned = save.CosmeticsOwned
	return owned ~= nil and owned[look.Name] == true
end

-- The look slot `slot` is set to, whatever it holds; nil when it has none, or names one the save no longer owns or the
-- data no longer has (then the slot draws what it holds).
function EquipmentCore.LookOf(save: TSave, slot: string): TLook?
	local name = if save.Cosmetics then save.Cosmetics[slot] else nil
	local look = if name then EquipmentCore.LookByName[name] else nil
	if not look or look.Slot ~= slot or not EquipmentCore.OwnsLook(save, look) then return nil end
	return look
end

-- The aura `look` comes with, put on with it when no aura is (EquipmentService): a leaderboard crown's is its board's.
-- Nil for none.
function EquipmentCore.AuraOf(look: TLook): TLook?
	local board = if look.Cosmetic and look.Slot ~= "Aura" then look.Cosmetic.Leaderboard else nil
	return if board then leaderboardAuras[board] else nil
end

-- Whether slot `slot`'s look (a cosmetic or another piece's own) is worn over what the slot holds
-- (TEquipmentSave.Overlaid): both are drawn.
function EquipmentCore.IsOverlaid(save: TSave, slot: string): boolean
	local look = EquipmentCore.LookOf(save, slot)
	local overlaid = save.Overlaid
	return look ~= nil and overlaid ~= nil and overlaid[look.Name] == true
end

-- Whether a look can be worn over what slot `slot` holds (OVERLAP): only in a piece's slot, as the Aura holds none.
function EquipmentCore.CanOverlap(slot: string): boolean
	return table.find(EquipmentCore.SLOTS, slot :: any) ~= nil
end

-- The colour slots `look` can be repainted (TCosmetic.Colors or the piece's TEquipment.Colors, the COLORS pass): none
-- for one that cannot be.
function EquipmentCore.ColorSlotsOf(look: TLook): { string }
	local owner = look.Cosmetic or look.Piece
	return if owner and owner.Colors then owner.Colors else NO_COLORS
end

-- What `save` paints each of `look`'s colour slots, a swatch's wire id a slot (ColorsCore.ORIGINAL: its own colour).
function EquipmentCore.PaintOf(save: TSave, look: TLook): { number }
	local slots = EquipmentCore.ColorSlotsOf(look)
	local saved = if save.Colors then save.Colors[look.Name] else nil
	local picks = table.create(#slots, ColorsCore.ORIGINAL)
	for index in slots do
		picks[index] = ColorsCore.IdOf(if saved then saved[index] else nil)
	end

	return picks
end

-- What slot `slot` is drawn as on the avatar: nothing when it is hidden, its look, else the piece it holds in its own
-- look (nil for none). An overlaid look has the piece's own under it too (DrawnUnder).
function EquipmentCore.DrawnOf(save: TSave, slot: string): TLook?
	if EquipmentCore.IsSlotHidden(save, slot) then return nil end
	local look = EquipmentCore.LookOf(save, slot)
	if look then return look end
	local item = EquipmentCore.EquippedOf(save, slot)

	return if item then EquipmentCore.LookOfPiece[item.Id] else nil
end

-- The look drawn under slot `slot`'s overlaid look (IsOverlaid): the piece it holds in its own look; nil when it is
-- hidden, holds nothing, its look replaces the piece or is the piece's own (drawn once).
function EquipmentCore.DrawnUnder(save: TSave, slot: string): TLook?
	if EquipmentCore.IsSlotHidden(save, slot) or not EquipmentCore.IsOverlaid(save, slot) then return nil end
	local item = EquipmentCore.EquippedOf(save, slot)
	local under = if item then EquipmentCore.LookOfPiece[item.Id] else nil
	if under == EquipmentCore.LookOf(save, slot) then return nil end

	return under
end

-- The set `pieces` (the worn ones, at most one a slot) make whole: one of its pieces in every one of SET_SLOTS. Nil
-- otherwise.
function EquipmentCore.WholeSet(pieces: { TEquipment }): TData.TEquipmentSet?
	local name: string? = nil
	local count = 0
	for _, item in pieces do
		if not IS_SET_SLOT[item.Slot] then continue end
		if not item.Set or (name and item.Set ~= name) then return nil end
		name = item.Set
		count += 1
	end
	if not name or count < #EquipmentCore.SET_SLOTS then return nil end

	return EquipmentCore.SETS[name]
end

-- What `pieces` (the worn ones, at most one a slot) add to `stat` together, a whole set's own on top; 0 with none.
function EquipmentCore.StatOfPieces(pieces: { TEquipment }, stat: TData.TEquipmentStat): number
	local total = 0
	for _, item in pieces do
		for _, bonus in item.Stats do
			if bonus.Stat == stat then
				total += bonus.Value
			end
		end
	end

	local set = EquipmentCore.WholeSet(pieces)
	for _, bonus in if set then set.Stats else NO_BONUSES do
		if bonus.Stat == stat then
			total += bonus.Value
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

-- The pieces the enemy of data Id `enemyId` drops, the rarest first; empty for one that drops none.
function EquipmentCore.DropsOf(enemyId: number): { TEquipment }
	return dropsByEnemy[enemyId] or NO_DROPS
end

-- Who hands a piece out, in capitals: the boss that drops it, or nil for a piece everybody has.
function EquipmentCore.SourceOf(item: TEquipment): string?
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
})

-- Where `cosmetic` comes from, as the COSMETICS tab's ? says it: `bundle` is the title of the offer that gives it, nil
-- for none (ShopCore, which requires this module, works it out).
function EquipmentCore.CosmeticFrom(cosmetic: TData.TCosmetic, bundle: string?): string
	local board = cosmetic.Leaderboard
	if board then return `Worn by {CROWN_FOR[board]}, and for a day after losing the spot.` end
	if bundle then return `Comes with the {bundle}.` end
	return "Not obtainable yet."
end

-- Where a piece comes from, as the screen's ? says it.
function EquipmentCore.WhereFrom(item: TEquipment): string
	if item.EarlyUnlock then return "Every player starts with one." end
	local drop = item.Drop
	local source = EquipmentCore.SourceOf(item)
	if not drop or not source then return "Not obtainable yet." end
	return `Drops from the {source} ({math.round(drop.Chance * 100)}% chance).`
end

return table.freeze(EquipmentCore)
