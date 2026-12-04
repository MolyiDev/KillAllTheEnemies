-- The equipment's rules, the same on both sides: one piece a slot, the EarlyUnlock pieces owned by everybody and worn
-- until a slot is emptied by hand, what the worn pieces and a whole set add, and how each piece's numbers and origin
-- are written. What a slot is drawn as is its own choice: the piece it holds, a cosmetic (any owned piece of that slot,
-- in any owned look of it) or nothing; only the piece it holds counts. The profile keeps pieces and skins by Name
-- (TProfile.Equipment); the wire carries piece Ids and look numbers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(script.Parent.DataCore)
local PassivesCore = require(script.Parent.PassivesCore)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

type TEquipment = TData.TEquipment
type TSave = TProfile.TEquipmentSave

local EquipmentCore = {}

-- Seconds a dropped piece's card is up on its winner's screen (EquipmentDropController): the upgrade hands a boss held
-- back wait for it (UpgradesService).
EquipmentCore.DROP_SHOW_SECONDS = 4.6
EquipmentCore.SLOTS = table.freeze({ "Head", "Torso", "Legs", "Accessory" } :: { TData.TEquipmentSlot })
-- The slots a set fills: a set is whole with one of its pieces in each, whatever the accessory.
EquipmentCore.SET_SLOTS = table.freeze({ "Head", "Torso", "Legs" } :: { TData.TEquipmentSlot })
-- The sets, by the key a piece names (TEquipment.Set): what one of its pieces in every slot adds on top of theirs.
-- One stat each, a stat no single piece gives, or none and a Text saying how the set ties its pieces' tricks together
-- (TricksCore.SETS): the equipment screen writes either on one row.
EquipmentCore.SETS = table.freeze({
	Berserk = table.freeze({
		Name = "Berserk",
		Stats = table.freeze({ table.freeze({ Stat = "Damage", Value = 0.15 }) }),
	}),
	Mage = table.freeze({ Name = "Mage", Stats = table.freeze({ table.freeze({ Stat = "Haste", Value = 0.25 }) }) }),
	Tyrant = table.freeze({
		Name = "Tyrant",
		Stats = table.freeze({}),
		Text = "STOMPS REGROW SHIELD, 2X ROARS",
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
	return table.find(EquipmentCore.SLOTS, slot :: any) or 0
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
-- Each piece's looks by the skin's Name: the piece's record drawn as that skin (Look).
local skinned: { [TEquipment]: { [string]: TEquipment } } = {}
-- The most looks a piece has, its own counted: the screen builds that many swatches.
EquipmentCore.MOST_LOOKS = 1
for _, item in EquipmentCore.All do
	local looks = {}
	skinned[item] = looks
	for _, skin in item.Skins or {} do
		local worn = table.clone(item)
		worn.ModelName = skin.ModelName
		worn.Skin = skin.Name
		looks[skin.Name] = table.freeze(worn)
	end
	EquipmentCore.MOST_LOOKS = math.max(EquipmentCore.MOST_LOOKS, 1 + #(item.Skins or {}))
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
local NO_BONUSES: { TData.TEquipmentBonus } = table.freeze({})
local IS_SET_SLOT: { [string]: true } = {}
for _, slot in EquipmentCore.SET_SLOTS do
	IS_SET_SLOT[slot] = true
end

table.freeze(EquipmentCore.All)
table.freeze(EquipmentCore.ByName)
table.freeze(EquipmentCore.BySlot)
table.freeze(EquipmentCore.Starters)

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

-- `item` in its look number `look`: 0 is the piece itself, 1 on are its Skins in order (the wire and the equipment
-- screen name a look by this number, a profile by the skin's Name: CosmeticKey). The record differs only in what is
-- drawn: its Id, Name and every number are the piece's, so never compare one with a piece.
function EquipmentCore.Look(item: TEquipment, look: number): TEquipment
	local skin = if item.Skins then item.Skins[look] else nil
	return (if skin then skinned[item][skin.Name] else nil) or item
end

-- Whether the save owns `item`'s look number `look`: 0 is the piece's own, everybody's who has the piece.
function EquipmentCore.OwnsLook(save: TSave, item: TEquipment, look: number): boolean
	if look == 0 then return true end
	local skin = if item.Skins then item.Skins[look] else nil
	local owned = if save.SkinsOwned then save.SkinsOwned[item.Name] else nil
	return skin ~= nil and owned ~= nil and owned[skin.Name] == true
end

-- How a save names `item` in its look number `look` as a slot's cosmetic: its Name, then its skin's after a slash.
function EquipmentCore.CosmeticKey(item: TEquipment, look: number): string
	local skin = if item.Skins then item.Skins[look] else nil
	return if skin then `{item.Name}/{skin.Name}` else item.Name
end

-- The cosmetic slot `slot` is drawn as, and its look number; nil when it has none, or names a piece or a skin the save
-- no longer owns or the data no longer has (then the slot draws what it holds). A slot holding nothing has none: a
-- cosmetic only dresses a piece worn.
function EquipmentCore.CosmeticOf(save: TSave, slot: string): (TEquipment?, number)
	local key = if save.Cosmetics then save.Cosmetics[slot] else nil
	if not key or not EquipmentCore.EquippedOf(save, slot) then return nil, 0 end
	local name, skinName = string.match(key, "^(.-)/(.+)$")
	local item = EquipmentCore.ByName[name or key]
	if not item or item.Slot ~= slot or not EquipmentCore.IsOwned(save, item) then return nil, 0 end
	if not skinName then return item, 0 end
	for look, skin in item.Skins or {} do
		if skin.Name == skinName then
			if not EquipmentCore.OwnsLook(save, item, look) then break end
			return item, look
		end
	end

	return nil, 0
end

-- What slot `slot` is drawn as on the avatar, and in which look: nothing when it is hidden, its cosmetic, else the
-- piece it holds in its own look (nil for none).
function EquipmentCore.DrawnOf(save: TSave, slot: string): (TEquipment?, number)
	if EquipmentCore.IsSlotHidden(save, slot) then return nil, 0 end
	local cosmetic, look = EquipmentCore.CosmeticOf(save, slot)
	if cosmetic then return cosmetic, look end

	return EquipmentCore.EquippedOf(save, slot), 0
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

-- Where a piece comes from, as the screen's ? says it.
function EquipmentCore.WhereFrom(item: TEquipment): string
	if item.EarlyUnlock then return "Every player starts with one." end
	local drop = item.Drop
	local source = EquipmentCore.SourceOf(item)
	if not drop or not source then return "Not obtainable yet." end
	return `Drops from the {source} ({math.round(drop.Chance * 100)}% chance).`
end

return table.freeze(EquipmentCore)
