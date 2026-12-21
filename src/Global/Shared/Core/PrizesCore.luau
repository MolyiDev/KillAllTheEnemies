-- One prize, the same wherever something is given (a shop offer's contents, a level, a daily reward, a spin, a code, the
-- AFK world, a order, the free rewards, an invite): what it is and how much, made by this module's constructors, which
-- check that the thing named exists. GlobalServer.Utils.prizes pays a list of them into a profile; a new kind of prize
-- is added here and there, once.
--
-- XP is counted as the level plate counts it: XP_PER_LEVEL a level (the plate's "62 / 100"), so a prize of 15 XP fills
-- the bar by 15.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)

export type TKind = "Gems" | "Xp" | "Spins" | "Brews" | "Gun" | "Class" | "Equipment" | "Cosmetic" | "OutfitSlots"

-- Amount for a counted kind (Gems, Xp, Spins, Brews, OutfitSlots); Name for a gun, piece or cosmetic; ClassId for a
-- class. A thing held already pays GemsIfOwned instead (a gun or a class with none set: its price; else nothing).
-- IsEquipped puts a gun given in its tier's slot, as a gun bought is, and a piece of equipment on in a slot with none or
-- everybody's own (never over one that was won).
export type TPrize = {
	Kind: TKind,
	Amount: number?,
	Name: string?,
	ClassId: number?,
	GemsIfOwned: number?,
	IsEquipped: boolean?,
}

local PrizesCore = {}

PrizesCore.XP_PER_LEVEL = 100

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

-- Mutation Lab brews kept to use later.
function PrizesCore.Brews(count: number): TPrize
	return { Kind = "Brews", Amount = count }
end

function PrizesCore.OutfitSlots(count: number): TPrize
	return { Kind = "OutfitSlots", Amount = count }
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
function PrizesCore.Equipment(name: string, isEquipped: boolean?): TPrize
	assert(EquipmentCore.ByName[name], `PrizesCore: no piece of equipment named {name}`)
	return { Kind = "Equipment", Name = name, IsEquipped = isEquipped }
end

-- A cosmetic (Data/Cosmetics), by its Name.
function PrizesCore.Cosmetic(name: string): TPrize
	local look = EquipmentCore.LookByName[name]
	assert(look and look.Cosmetic, `PrizesCore: no cosmetic named {name}`)
	return { Kind = "Cosmetic", Name = name }
end

-- Whether a prize of `kind` is a paid random item where PolicyService restricts them (the shop pays it as Gems there).
function PrizesCore.IsRandom(kind: TKind): boolean
	return kind == "Spins" or kind == "Brews"
end

-- Whether a prize of `kind` is counted (has an Amount, and two of it add up to one).
function PrizesCore.IsCounted(kind: TKind): boolean
	return kind == "Gems" or kind == "Xp" or kind == "Spins" or kind == "Brews" or kind == "OutfitSlots"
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
