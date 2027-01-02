-- What both sides agree on about classes and their abilities: which class a player has, which ability a slot is, its
-- level and what each level costs and sets, and the maths the server decides by and the caster's own client draws
-- ahead with. The profile keeps levels by class and ability Name (TProfile.AbilityLevels); the wire carries slots.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local CLASSES = DataCore.Classes.ById

local AbilitiesCore = {}

-- The class every player has until they pick another.
AbilitiesCore.DEFAULT_CLASS = EClassesIds.Human
AbilitiesCore.MAX_LEVEL = 6
-- The highest level a class just got can start at (StartLevel). The two after it ask for shards, so they are always
-- earned on the class itself.
AbilitiesCore.HEAD_START = 4
-- What an ability is worth, for its levels' cost (UpgradeCost): a share of its class's price, at least LEVEL_LEAST.
local LEVEL_SHARE = 0.1
local LEVEL_LEAST = 500
-- The shards of an ability's last two levels (UpgradeShards): a class's abilities ask between them for what a weapon of
-- its price would, at a weapon Gems do not buy's share of the time, and never for less than if that whole price were
-- this many (5 then 10 at its two levels: the Witch's would be 2 and 4).
local SHARD_TIME_SHARE = 0.5
local SHARD_LEAST = 50

-- Every class in the order a list shows them: by rarity, then by Id.
AbilitiesCore.ClassesByRarity = table.clone(DataCore.Classes.All) :: { TData.TClass }
table.sort(AbilitiesCore.ClassesByRarity, function(a: TData.TClass, b: TData.TClass): boolean
	if a.Rarity ~= b.Rarity then return ERarities[a.Rarity] < ERarities[b.Rarity] end
	return a.Id < b.Id
end)
table.freeze(AbilitiesCore.ClassesByRarity)

-- What a level of any ability of a class asks for in shards, class -> the level it reaches -> its costs.
local shardCosts: { [TData.TClass]: { [number]: { ShardsCore.TCost } } } = {}
for _, class in DataCore.Classes.Every do
	local kinds = ShardsCore.CLASS_KINDS[class.Name]
	if not kinds then continue end
	local worth = (class.Price or 0) / (#class.Abilities + 1)
	shardCosts[class] = LoadoutCore.LevelShards(worth, kinds, SHARD_TIME_SHARE, SHARD_LEAST)
end

-- The bought abilities' slots: one from the trader robot's stall each (any class's, each copy cast once and never for
-- Gold), its copies stacked in its slot up to MOST_COPIES, in the order they were bought, the last copy cast closing
-- its gap. On the wire the first is CHARGED_SLOT, past any class's slots, and the next ones follow it (ChargeIndex).
-- Three different ones at most (the user's, 2026-12-26: a choice, and a row a phone has room for under the Gold).
AbilitiesCore.CHARGED_SLOT = 9
AbilitiesCore.MOST_CHARGES = 3
AbilitiesCore.MOST_COPIES = 99
-- A charge cast is held off the next one this long: a double press spends one.
AbilitiesCore.CHARGE_GAP = 0.6

-- Each class's own abilities by their record (never its ultimate), for an ability cast outside its class's slots.
local ownerOf: { [TData.TAbility]: TData.TClass } = {}
for _, class in DataCore.Classes.Every do
	for _, ability in class.Abilities do
		ownerOf[ability] = class
	end
end

-- Each class a level's reward gives (TClass.LevelPrize), by that level.
AbilitiesCore.PrizeAtLevel = {} :: { [number]: TData.TClass }
for _, class in DataCore.Classes.All do
	local level = class.LevelPrize
	if not level then continue end
	assert(not AbilitiesCore.PrizeAtLevel[level], `AbilitiesCore: two classes at level {level}`)
	AbilitiesCore.PrizeAtLevel[level] = class
end
table.freeze(AbilitiesCore.PrizeAtLevel)

-- Each ability's copy at each level above the first, made on first ask.
local leveled: { [TData.TAbility]: { [number]: TData.TAbility } } = {}

-- The slot on the wire that casts the bought ability at `index` (1 the first), and back (nil for a class's slot).
function AbilitiesCore.ChargeSlot(index: number): number
	return AbilitiesCore.CHARGED_SLOT + index - 1
end

function AbilitiesCore.ChargeIndex(slot: number): number?
	local index = slot - AbilitiesCore.CHARGED_SLOT + 1
	return if index >= 1 and index <= AbilitiesCore.MOST_CHARGES then index else nil
end

-- Whether a player holding `abilities` (its bought slots, `counts` copies in each) has room for one more of the ability
-- `abilityId`: on its stack, or in a free slot.
function AbilitiesCore.HasRoomFor(abilities: { TData.TAbility }, counts: { number }, abilityId: number): boolean
	for index, bought in abilities do
		if bought.Id == abilityId then return (counts[index] or 0) < AbilitiesCore.MOST_COPIES end
	end
	return #abilities < AbilitiesCore.MOST_CHARGES
end

-- The class `classId` names, or the default for an id with no class (a profile saved before classes: 0).
function AbilitiesCore.ClassOf(classId: number?): TData.TClass
	return CLASSES[classId or 0] or CLASSES[AbilitiesCore.DEFAULT_CLASS]
end

-- The class a player who picked `classId` (TProfile.SelectedClass) plays: theirs, or the default while it is switched
-- off (SwitchesCore). The pick stays theirs and is back with the switch.
function AbilitiesCore.PlayedClass(classId: number?): TData.TClass
	local class = AbilitiesCore.ClassOf(classId)
	return if SwitchesCore.IsHeldOn("Classes", class.Name) then class else CLASSES[AbilitiesCore.DEFAULT_CLASS]
end

-- What `class` is sold for in Gems: nil for one everybody has and for a prize (TClass.LevelPrize), whose Price is only
-- its worth. Whatever sells a class, or says it can be bought, asks this.
function AbilitiesCore.GemsPrice(class: TData.TClass): number?
	return if class.LevelPrize then nil else class.Price
end

-- The class whose (non-ultimate) ability `ability` is, nil for an ultimate.
function AbilitiesCore.OwnerOf(ability: TData.TAbility): TData.TClass?
	return ownerOf[ability]
end

-- The ultimate's slot: the one after the abilities.
function AbilitiesCore.UltimateSlot(class: TData.TClass): number
	return #class.Abilities + 1
end

function AbilitiesCore.AbilityAt(class: TData.TClass, slot: number): TData.TAbility?
	if slot == #class.Abilities + 1 then return class.Ultimate end
	return class.Abilities[slot]
end

-- The profile's key for `ability`'s level.
function AbilitiesCore.LevelKey(class: TData.TClass, ability: TData.TAbility): string
	return `{class.Name}.{ability.Name}`
end

-- `ability`'s level. `levels` is the profile's AbilityLevels, nil until the first upgrade; an ability never upgraded
-- is not in it and is level 1.
function AbilitiesCore.LevelOf(levels: { [string]: number }?, class: TData.TClass, ability: TData.TAbility): number
	if not levels then return 1 end
	return levels[AbilitiesCore.LevelKey(class, ability)] or 1
end

-- Each slot's level, the ultimate last.
function AbilitiesCore.SlotLevels(levels: { [string]: number }?, class: TData.TClass): { number }
	local count = #class.Abilities + 1
	local slotLevels = table.create(count)
	for slot = 1, count do
		slotLevels[slot] = AbilitiesCore.LevelOf(levels, class, AbilitiesCore.AbilityAt(class, slot) :: TData.TAbility)
	end

	return slotLevels
end

-- The level `class`'s abilities start at for a player who gets it now: the average of the best of the other classes in
-- `owned` (TProfile.OwnedClasses), rounded down, at most HEAD_START. A dearer class is never a step down from the one
-- played until then (Balance.md section 15).
function AbilitiesCore.StartLevel(owned: { number }, levels: { [string]: number }?, class: TData.TClass): number
	local best = 1
	for _, classId in owned do
		local other = CLASSES[classId]
		if not other or other == class then continue end
		local slotLevels = AbilitiesCore.SlotLevels(levels, other)
		local sum = 0
		for _, level in slotLevels do
			sum += level
		end
		best = math.max(best, sum // #slotLevels)
	end

	return math.min(best, AbilitiesCore.HEAD_START)
end

-- Gives `class` to `profile`, inside its write, its abilities at StartLevel (one saved higher stays). False, with
-- nothing changed, when it is owned already. Every way a player gets a class goes through here.
function AbilitiesCore.GiveClass(profile: TProfile.TProfile, class: TData.TClass): boolean
	if table.find(profile.OwnedClasses, class.Id) then return false end
	local start = AbilitiesCore.StartLevel(profile.OwnedClasses, profile.AbilityLevels, class)
	table.insert(profile.OwnedClasses, class.Id)
	-- Level 1 is not saved (LevelOf).
	if start == 1 then return true end

	local levels = profile.AbilityLevels or {}
	for slot, level in AbilitiesCore.SlotLevels(levels, class) do
		if level >= start then continue end
		levels[AbilitiesCore.LevelKey(class, AbilitiesCore.AbilityAt(class, slot) :: TData.TAbility)] = start
	end
	profile.AbilityLevels = levels

	return true
end

-- Gems from `level` to the next one of any of `class`'s abilities, nil at the top: on the guns' curve, each ability
-- worth LEVEL_SHARE of its class (all three to the top cost about half the class again), and at least LEVEL_LEAST, the
-- free class's.
function AbilitiesCore.UpgradeCost(class: TData.TClass, level: number): number?
	if level >= AbilitiesCore.MAX_LEVEL then return nil end
	return LoadoutCore.LevelCost(math.max((class.Price or 0) * LEVEL_SHARE, LEVEL_LEAST), level)
end

-- The shards from `level` to the next one of any of `class`'s abilities, over its Gems: nil for a level that asks for
-- none, as every level of the free class's does.
function AbilitiesCore.UpgradeShards(class: TData.TClass, level: number): { ShardsCore.TCost }?
	return if shardCosts[class] then shardCosts[class][level + 1] else nil
end

-- Run Gold `ability`'s next cast costs after `casts` paid ones this run, before Discount: each cast adds its step, and
-- each adds CostStepGrowth to the step (50, step 20, growth 5: 50, 70, 95, 125, 160).
function AbilitiesCore.CastCost(ability: TData.TAbility, casts: number): number
	local step = ability.CostStep or 0
	local growth = ability.CostStepGrowth or 0
	return (ability.Cost or 0) + casts * step + growth * casts * (casts - 1) / 2
end

-- `ability` as it is at `level`: every stat its levels up to that one set, over its own. Frozen and shared.
function AbilitiesCore.AtLevel(ability: TData.TAbility, level: number): TData.TAbility
	if level <= 1 then return ability end
	local byLevel = leveled[ability]
	if not byLevel then
		byLevel = {}
		leveled[ability] = byLevel
	end
	local cached = byLevel[level]
	if cached then return cached end

	local copy = table.clone(ability) :: any
	for index = 1, math.min(level - 1, #ability.Levels) do
		for _, step in ability.Levels[index] do
			copy[step.Stat] = step.Value
		end
	end

	local made: TData.TAbility = table.freeze(copy)
	byLevel[level] = made
	return made
end

-- `aim` brought within `range` flat studs of `origin`, at its own height.
function AbilitiesCore.ClampAim(origin: Vector3, aim: Vector3, range: number): Vector3
	local flat = Vector3.new(aim.X - origin.X, 0, aim.Z - origin.Z)
	local distance = flat.Magnitude
	if distance <= range then return aim end

	local reached = origin + flat * (range / distance)
	return Vector3.new(reached.X, aim.Y, reached.Z)
end

-- One step of a beam: from `position` toward `aim` across the floor, no faster than `speed`. It takes the
-- aim's height, since it stands on whatever floor is under it.
function AbilitiesCore.Chase(position: Vector3, aim: Vector3, speed: number, dt: number): Vector3
	local flat = Vector3.new(aim.X - position.X, 0, aim.Z - position.Z)
	local distance = flat.Magnitude
	local step = speed * dt
	if distance <= step then return aim end

	local reached = position + flat * (step / distance)
	return Vector3.new(reached.X, aim.Y, reached.Z)
end

return AbilitiesCore
