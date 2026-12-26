-- One prize, the same wherever something is given (a shop offer's contents, a level, a daily reward, a spin, a code, the
-- AFK world, a order, the free rewards, an invite): what it is and how much, made by this module's constructors, which
-- check that the thing named exists. GlobalServer.Utils.prizes pays a list of them into a profile; a new kind of prize
-- is added here and there, once.
--
-- XP is counted as the level plate counts it ("62 / 100"): a level takes PrizesCore.XpOf(level), so a prize of 15 XP
-- fills the bar by 15 of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)

export type TKind =
	"Gems"
	| "Xp"
	| "Spins"
	| "Snacks"
	| "Brews"
	| "Gun"
	| "Class"
	| "Equipment"
	| "Cosmetic"
	| "Emote"
	| "OutfitSlots"
	| "EmoteSlots"

-- Amount for a counted kind (Gems, Xp, Spins, Snacks, Brews, OutfitSlots, EmoteSlots); Name for a gun, piece, cosmetic or emote; ClassId for a
-- class. A thing held already pays GemsIfOwned instead (a gun or a class with none set: its price; else nothing).
-- IsEquipped puts a gun given in its tier's slot, as a gun bought is. A piece or a cosmetic is never put on by being given:
-- its receipt's EQUIP does it, or the classes screen.
export type TPrize = {
	Kind: TKind,
	Amount: number?,
	Name: string?,
	ClassId: number?,
	GemsIfOwned: number?,
	IsEquipped: boolean?,
}

local PrizesCore = {}

-- What each of the first levels takes. From SLOWS_AFTER on each takes XP_CLIMB more than the one before it, up to
-- XP_MOST, so a level stays worth telling (a regular player went up six a day for ever); LevelRewardsCore pays each by
-- what it took, so an hour's rewards stay where they were (Balance.md section 12).
PrizesCore.XP_PER_LEVEL = 100
local SLOWS_AFTER = 20
local XP_CLIMB = 5
local XP_MOST = 300

-- The XP that takes a player from `level` to the next.
function PrizesCore.XpOf(level: number): number
	return math.min(PrizesCore.XP_PER_LEVEL + XP_CLIMB * math.max(level - SLOWS_AFTER, 0), XP_MOST)
end

-- Where `xp` into `level` stands, as a level and the share of the next one (12.4), whichever levels it runs over: more
-- than the level takes (XP still pouring in), or under 0 (the profile's less what is still in the air).
function PrizesCore.LevelPoint(level: number, xp: number): number
	while xp < 0 and level > 1 do
		level -= 1
		xp += PrizesCore.XpOf(level)
	end
	while xp >= PrizesCore.XpOf(level) do
		xp -= PrizesCore.XpOf(level)
		level += 1
	end
	return level + math.max(xp, 0) / PrizesCore.XpOf(level)
end

-- Where the level bar's fill starts and ends (0 to 1) as `amount` lands on `xp` into `level`: at the bar's end when it
-- runs over the level. What the pieces of flying XP are aimed by.
function PrizesCore.BarSpan(level: number, xp: number, amount: number): (number, number)
	local before, after = PrizesCore.LevelPoint(level, xp), PrizesCore.LevelPoint(level, xp + amount)
	return before % 1, if math.floor(after) > math.floor(before) then 1 else after % 1
end

function PrizesCore.Gems(amount: number): TPrize
	return { Kind = "Gems", Amount = amount }
end

function PrizesCore.Xp(amount: number): TPrize
	return { Kind = "Xp", Amount = amount }
end

-- Daily spins kept to use later.
function PrizesCore.Spins(count: number): TPrize
	return { Kind = "Spins", Amount = count }
end

-- BOX SNACKS, each an opening of any cosmetic box (BoxesCore).
function PrizesCore.Snacks(count: number): TPrize
	return { Kind = "Snacks", Amount = count }
end

-- Mutation Lab brews kept to use later.
function PrizesCore.Brews(count: number): TPrize
	return { Kind = "Brews", Amount = count }
end

function PrizesCore.OutfitSlots(count: number): TPrize
	return { Kind = "OutfitSlots", Amount = count }
end

function PrizesCore.EmoteSlots(count: number): TPrize
	return { Kind = "EmoteSlots", Amount = count }
end

function PrizesCore.Gun(name: string, gemsIfOwned: number?, isEquipped: boolean?): TPrize
	assert(LoadoutCore.ByName[name], `PrizesCore: no gun named {name}`)
	return { Kind = "Gun", Name = name, GemsIfOwned = gemsIfOwned, IsEquipped = isEquipped }
end

function PrizesCore.Class(classId: number): TPrize
	assert(DataCore.Classes.ById[classId], `PrizesCore: no class {classId}`)
	return { Kind = "Class", ClassId = classId }
end

-- A piece of equipment, by its Name.
function PrizesCore.Equipment(name: string): TPrize
	assert(EquipmentCore.ByName[name], `PrizesCore: no piece of equipment named {name}`)
	return { Kind = "Equipment", Name = name }
end

-- A cosmetic (Data/Cosmetics), by its Name.
function PrizesCore.Cosmetic(name: string): TPrize
	local look = EquipmentCore.LookByName[name]
	assert(look and look.Cosmetic, `PrizesCore: no cosmetic named {name}`)
	return { Kind = "Cosmetic", Name = name }
end

-- An emote of the wheel (Data/Emotes), by its Name.
function PrizesCore.Emote(name: string): TPrize
	for _, emote in DataCore.Emotes.Every do
		if emote.Name == name then return { Kind = "Emote", Name = name } end
	end
	error(`PrizesCore: no emote named {name}`)
end

-- Whether a prize of `kind` is a paid random item where PolicyService restricts them (the shop pays it as Gems there).
function PrizesCore.IsRandom(kind: TKind): boolean
	return kind == "Spins" or kind == "Snacks" or kind == "Brews"
end

-- Whether a prize of `kind` is counted (has an Amount, and two of it add up to one).
function PrizesCore.IsCounted(kind: TKind): boolean
	return kind == "Gems"
		or kind == "Xp"
		or kind == "Spins"
		or kind == "Snacks"
		or kind == "Brews"
		or kind == "OutfitSlots"
		or kind == "EmoteSlots"
end

-- How much of `kind` the list gives.
function PrizesCore.AmountOf(prizes: { TPrize }, kind: TKind): number
	local amount = 0
	for _, prize in prizes do
		if prize.Kind == kind then
			amount += prize.Amount or 0
		end
	end

	return amount
end

-- The lists as one: counted kinds added up, in the order each kind first shows; the rest kept as they are.
function PrizesCore.Merge(lists: { { TPrize } }): { TPrize }
	local merged: { TPrize } = {}
	local count = 0
	local counted: { [TKind]: TPrize } = {}
	for _, list in lists do
		for _, prize in list do
			if not PrizesCore.IsCounted(prize.Kind) then
				count += 1
				merged[count] = prize
				continue
			end
			local sum = counted[prize.Kind]
			if sum then
				sum.Amount = (sum.Amount or 0) + (prize.Amount or 0)
				continue
			end
			sum = { Kind = prize.Kind, Amount = prize.Amount or 0 }
			counted[prize.Kind] = sum
			count += 1
			merged[count] = sum
		end
	end

	return merged
end

return table.freeze(PrizesCore)
