-- Pays prizes (PrizesCore) into a profile: the one place that knows what each kind of prize changes. Called inside the
-- caller's DatabaseService.Update, on the draft it hands over, so a prize and whatever else the write records (a
-- claim, a receipt) are saved together; the caller sends its own answer and syncs afterwards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local BoxesCore = require(ReplicatedStorage.GlobalShared.Core.BoxesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TProfile = require(ReplicatedStorage.Types.TProfile)

export type TContext = {
	-- PolicyService restricts paid random items for this player and these prizes were paid for: a spin or a brew is
	-- paid as ShopCore.RANDOM_ITEM_GEMS each instead. Prizes nobody paid for (a level's free row) are never restricted.
	IsRandomRestricted: boolean?,
	-- Paid for with Robux: a snack is then counted as bought, and never turned away for there being too many.
	IsPaid: boolean?,
}

-- What a grant paid. Gems: all of them, refunds and stand-ins included. Refund: the Gems paid for things held already
-- (a gun or a class owned, a slot past the last). GunIds: the guns given, for the loadout's sync. Prizes: what was paid,
-- merged, Gems paid in place of a thing counted as Gems.
export type TPaid = {
	Gems: number,
	Xp: number,
	Refund: number,
	GunIds: { number },
	Prizes: { PrizesCore.TPrize },
}

local prizes = {}

-- Adds XP as the level plate counts it, levelling up past what each level takes (PrizesCore.XpOf).
function prizes.AddXp(profile: TProfile.TProfile, amount: number)
	profile.Xp += amount
	while profile.Xp >= PrizesCore.XpOf(profile.Level) do
		profile.Xp -= PrizesCore.XpOf(profile.Level)
		profile.Level += 1
	end
end

function prizes.Grant(profile: TProfile.TProfile, list: { PrizesCore.TPrize }, context: TContext?): TPaid
	local isRestricted = context ~= nil and context.IsRandomRestricted == true
	local gems, xp, refund = 0, 0, 0
	local gunIds = {}
	local given: { PrizesCore.TPrize } = {}

	for _, prize in list do
		local kind = prize.Kind
		local amount = prize.Amount or 0
		if kind == "Gems" then
			gems += amount
		elseif kind == "Xp" then
			xp += amount
		elseif kind == "Spins" or kind == "Brews" then
			if isRestricted then
				gems += amount * ShopCore.RANDOM_ITEM_GEMS
				continue
			end
			if kind == "Spins" then
				local spins = profile.Spins or { Day = 0, Used = 0, Bought = 0 }
				spins.Bought += amount
				profile.Spins = spins
			else
				local mutation = profile.Mutation or PotionsCore.Empty()
				mutation.BrewsBought = (mutation.BrewsBought or 0) + amount
				profile.Mutation = mutation
			end
			table.insert(given, prize)
		elseif kind == "Snacks" then
			if isRestricted then
				gems += amount * BoxesCore.SNACK_GEMS
				continue
			end
			local snacks = profile.Snacks or BoxesCore.NoSnacks()
			local taken = BoxesCore.AddSnacks(snacks, amount, context ~= nil and context.IsPaid == true)
			profile.Snacks = snacks
			gems += (amount - taken) * BoxesCore.SNACK_GEMS
			if taken > 0 then table.insert(given, PrizesCore.Snacks(taken)) end
		elseif kind == "Shards" then
			-- Never past the most of its type they may hold: what does not fit is lost, as a drop's is.
			local shard = ShardsCore.ByName[prize.Name :: string]
			local mutation = profile.Mutation or PotionsCore.Empty()
			local added = ShardsCore.Give(mutation.Energy, shard, amount, ShopCore.MaxShards(profile, shard))
			profile.Mutation = mutation
			if added > 0 then table.insert(given, PrizesCore.Shards(shard.Name, added)) end
		elseif kind == "PotionSlot" then
			local mutation = profile.Mutation or PotionsCore.Empty()
			if mutation.HasGemSlot then
				local instead = prize.GemsIfOwned or 0
				gems += instead
				refund += instead
				continue
			end
			mutation.HasGemSlot = true
			profile.Mutation = mutation
			table.insert(given, prize)
		elseif kind == "OutfitSlots" then
			for _ = 1, amount do
				if EquipmentService.OpenOutfitSlot(profile, prize.IsReward) then continue end
				local slotGems = ShopCore.RobuxToGems(EquipmentCore.OUTFIT_SLOT_ROBUX)
				gems += slotGems
				refund += slotGems
			end
			table.insert(given, prize)
		elseif kind == "EmoteSlots" then
			-- EmotesService sends the wheel as its layout changes.
			for _ = 1, amount do
				local save = profile.Emotes or {}
				local isOpened = if prize.IsReward then EmotesCore.OpenReward(save) else EmotesCore.Open(save)
				if isOpened then
					profile.Emotes = save
					continue
				end
				local slotGems = ShopCore.RobuxToGems(EmotesCore.SLOT_ROBUX)
				gems += slotGems
				refund += slotGems
			end
			table.insert(given, prize)
		elseif kind == "Gun" then
			local gun = LoadoutCore.ByName[prize.Name :: string]
			if LoadoutCore.LevelOf(profile.Loadout.Owned, gun) then
				local instead = prize.GemsIfOwned or gun.Price
				gems += instead
				refund += instead
				continue
			end
			profile.Loadout.Owned[gun.Name] = 1
			if prize.IsEquipped then profile.Loadout.Equipped[tostring(gun.Tier)] = gun.Name end
			table.insert(gunIds, gun.Id)
			table.insert(given, prize)
		elseif kind == "Class" then
			-- EquipmentService gives the class's looks as the profile's class count changes.
			local class = DataCore.Classes.ById[prize.ClassId :: number]
			if not AbilitiesCore.GiveClass(profile, class) then
				-- The Human has no price.
				local instead = prize.GemsIfOwned or class.Price or 0
				gems += instead
				refund += instead
				continue
			end
			table.insert(given, prize)
		elseif kind == "Equipment" then
			-- A piece has no Gems price, so one held already is nothing more, unless the prize says what it pays then.
			-- EquipmentService sends the new one.
			local instead = prize.GemsIfOwned
			local save = profile.Equipment
			if instead and save and EquipmentCore.IsOwned(save, EquipmentCore.ByName[prize.Name :: string]) then
				gems += instead
				refund += instead
				continue
			end
			EquipmentService.GivePiece(profile, prize.Name :: string)
			table.insert(given, prize)
		elseif kind == "Cosmetic" then
			local instead = prize.GemsIfOwned
			local save = profile.Equipment
			if instead and save and save.CosmeticsOwned and save.CosmeticsOwned[prize.Name :: string] then
				gems += instead
				refund += instead
				continue
			end
			EquipmentService.GiveCosmetic(profile, prize.Name :: string)
			table.insert(given, prize)
		elseif kind == "Emote" then
			local save = profile.Emotes or {}
			local granted = save.Granted or {}
			granted[prize.Name :: string] = true
			save.Granted = granted
			profile.Emotes = save
			table.insert(given, prize)
		end
	end

	profile.Gems += gems
	if xp > 0 then prizes.AddXp(profile, xp) end

	local counted = {}
	if gems > 0 then table.insert(counted, PrizesCore.Gems(gems)) end
	if xp > 0 then table.insert(counted, PrizesCore.Xp(xp)) end

	return {
		Gems = gems,
		Xp = xp,
		Refund = refund,
		GunIds = gunIds,
		Prizes = PrizesCore.Merge({ counted, given }),
	}
end

return table.freeze(prizes)
