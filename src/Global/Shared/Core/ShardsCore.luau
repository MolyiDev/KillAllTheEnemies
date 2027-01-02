-- What things cost in shards, the same on every side: which types each weapon and class asks for, how many of a type a
-- price in Gems comes to, and taking them. The black market sells weapons for them (BlackMarketCore), and the last two
-- levels of a weapon or an ability ask for some beside their Gems (LoadoutCore, AbilitiesCore).
-- Makes no engine object at load: tools/lune loads it bare.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- One type of shards a price asks for (its Name keys TMutation.Energy) and how many.
export type TCost = { Shard: TData.TShard, Amount: number }
-- A press a screen has sent and not heard back of, with the shards it was priced at.
export type TAsk = { Shards: { TCost }? }

-- Shards of each type a player gets for each Gem a run pays them: a party of two to wave 40 on the Baseplate
-- (tools/lune/run.luau 2 40, its last table; Balance.md, the black market). Measure again after a drop chance, a spawn
-- weight, an IntroRound, the boss order or a wave's Gems changes.
local SHARDS_PER_GEM = table.freeze({
	[EShardsIds.Basic] = 0.083,
	[EShardsIds.Fast] = 0.0592,
	[EShardsIds.Explosive] = 0.0271,
	[EShardsIds.Heavy] = 0.0354,
	[EShardsIds.Armored] = 0.0269,
	[EShardsIds.Magic] = 0.0325,
	[EShardsIds.Boss] = 0.0026,
} :: { [number]: number })
-- Shards take this share of the time Gems would from the runs alone, which are about a quarter of a player's Gems and
-- all of their shards: a weapon Gems do not buy takes about twice what Gems do at its price, and one the weapons screen
-- sells for Gems too about three times, as shards come in beside the Gems and would buy that whole shelf for nothing
-- (tools/lune/economy.luau; Balance.md section 16).
local TIME_SHARE = 0.5
local TIME_SHARE_ALSO_FOR_GEMS = 0.75
-- The most of each type held without the Double Shards pass, so shards never stack for ever (the user's, 2026-12-18; a
-- new type needs one): about twice the dearest thing the type buys (the Eye Book's 1,100 Basic;
-- tools/lune/blackmarket.luau fails on a price over its cap), and each in proportion to SHARDS_PER_GEM, so every type
-- takes as many runs to fill (25,000 Gems' worth).
local MAX_HELD = table.freeze({
	[EShardsIds.Basic] = 2000,
	[EShardsIds.Fast] = 1500,
	[EShardsIds.Explosive] = 700,
	[EShardsIds.Heavy] = 900,
	[EShardsIds.Armored] = 700,
	[EShardsIds.Magic] = 800,
	[EShardsIds.Boss] = 60,
} :: { [number]: number })

local ShardsCore = {}

ShardsCore.ByName = {} :: { [string]: TData.TShard }
for _, shard in DataCore.Shards.All do
	ShardsCore.ByName[shard.Name] = shard
end

-- The two horde types each weapon asks for, always the same two, so a player can save for it ahead. A starter has none:
-- it is raised for Gems all the way. A weapon never sold for shards asks for at least as many as its tier's Mythic for
-- its levels, so its two are picked for how many they come to as well as for what it is (the Shark Launcher's two
-- commonest types make it the dearest of all).
ShardsCore.GUN_KINDS = table.freeze({
	["UZI"] = { EShardsIds.Basic, EShardsIds.Fast },
	["Revolver"] = { EShardsIds.Basic, EShardsIds.Heavy },
	["Knight Sword"] = { EShardsIds.Heavy, EShardsIds.Fast },
	["Twin Pistols"] = { EShardsIds.Fast, EShardsIds.Basic },
	["Twin SMGs"] = { EShardsIds.Fast, EShardsIds.Explosive },
	["Twin Miniguns"] = { EShardsIds.Fast, EShardsIds.Heavy },
	["Drum Sticks"] = { EShardsIds.Magic, EShardsIds.Heavy },
	["Fireball"] = { EShardsIds.Explosive, EShardsIds.Magic },
	["Hand Crossbow"] = { EShardsIds.Fast, EShardsIds.Armored },
	["Spatula"] = { EShardsIds.Heavy, EShardsIds.Basic },
	["Flare Gun"] = { EShardsIds.Explosive, EShardsIds.Fast },
	["Potion Flask"] = { EShardsIds.Magic, EShardsIds.Basic },
	["Slime Blaster"] = { EShardsIds.Magic, EShardsIds.Basic },
	["SMG"] = { EShardsIds.Fast, EShardsIds.Basic },
	["Mace"] = { EShardsIds.Heavy, EShardsIds.Basic },
	["Pump Shotgun"] = { EShardsIds.Heavy, EShardsIds.Armored },
	["Auto Shotgun"] = { EShardsIds.Heavy, EShardsIds.Explosive },
	["Whip"] = { EShardsIds.Fast, EShardsIds.Heavy },
	["Boombox"] = { EShardsIds.Magic, EShardsIds.Armored },
	["Dice Cup"] = { EShardsIds.Magic, EShardsIds.Basic },
	["Frog Launcher"] = { EShardsIds.Explosive, EShardsIds.Basic },
	["AK-47"] = { EShardsIds.Basic, EShardsIds.Armored },
	["Spear"] = { EShardsIds.Basic, EShardsIds.Fast },
	["Yo-Yo"] = { EShardsIds.Fast, EShardsIds.Basic },
	["Boxing Gloves"] = { EShardsIds.Heavy, EShardsIds.Armored },
	["Frying Pan"] = { EShardsIds.Heavy, EShardsIds.Basic },
	["Katana"] = { EShardsIds.Fast, EShardsIds.Armored },
	["Vacuum"] = { EShardsIds.Magic, EShardsIds.Heavy },
	["Lawn Mower"] = { EShardsIds.Heavy, EShardsIds.Fast },
	["Jackhammer"] = { EShardsIds.Explosive, EShardsIds.Heavy },
	["Scythe"] = { EShardsIds.Magic, EShardsIds.Heavy },
	["Sniper"] = { EShardsIds.Fast, EShardsIds.Explosive },
	["SCAR"] = { EShardsIds.Armored, EShardsIds.Fast },
	["Grenade Launcher"] = { EShardsIds.Explosive, EShardsIds.Heavy },
	["Freeze Ray"] = { EShardsIds.Magic, EShardsIds.Fast },
	["Lightning Staff"] = { EShardsIds.Magic, EShardsIds.Explosive },
	["Electric Guitar"] = { EShardsIds.Heavy, EShardsIds.Magic },
	["Boulder"] = { EShardsIds.Armored, EShardsIds.Basic },
	["Heavy Sniper"] = { EShardsIds.Armored, EShardsIds.Explosive },
	["Machine Gun"] = { EShardsIds.Basic, EShardsIds.Heavy },
	["Rocket Launcher"] = { EShardsIds.Explosive, EShardsIds.Heavy },
	["Harpoon Gun"] = { EShardsIds.Heavy, EShardsIds.Armored },
	["Laser Cannon"] = { EShardsIds.Explosive, EShardsIds.Armored },
	["Eye Book"] = { EShardsIds.Magic, EShardsIds.Basic },
	["Giant Hands"] = { EShardsIds.Heavy, EShardsIds.Magic },
	["Double Axe"] = { EShardsIds.Heavy, EShardsIds.Basic },
	["Skull Staff"] = { EShardsIds.Magic, EShardsIds.Basic },
	["Dragon Claw"] = { EShardsIds.Heavy, EShardsIds.Basic },
	["Shark Launcher"] = { EShardsIds.Fast, EShardsIds.Basic },
} :: { [string]: { number } })
-- The one type each class's abilities ask for. The free class has none.
ShardsCore.CLASS_KINDS = table.freeze({
	["Witch"] = { EShardsIds.Magic },
	["Mandrake"] = { EShardsIds.Basic },
	["Gargoyle"] = { EShardsIds.Armored },
	["Minotaur"] = { EShardsIds.Heavy },
	["Lich"] = { EShardsIds.Magic },
	["Slime"] = { EShardsIds.Basic },
	["Dragon"] = { EShardsIds.Explosive },
} :: { [string]: { number } })

local function round(amount: number): number
	if amount < 10 then return math.max(math.round(amount), 1) end
	-- Hundreds past 999: a card writes 1.8K, so a price it cannot write would read as less than it costs.
	local step = if amount < 100 then 5 elseif amount < 1000 then 10 else 100
	return math.round(amount / step) * step
end

-- The share of its Gems' time `gun`'s shards take.
function ShardsCore.TimeShare(gun: TData.TGun): number
	return if gun.IsBlackMarket or gun.Bundle then TIME_SHARE else TIME_SHARE_ALSO_FOR_GEMS
end

-- `gems` in shards of each of `ids`' types, at `share` of the time they take. `least`: no type asks for fewer. nil when
-- one of the types is off: a price nobody could pay.
function ShardsCore.Price(gems: number, ids: { number }, share: number, least: number?): { TCost }?
	local costs = table.create(#ids)
	for index, id in ids do
		local shard = DataCore.Shards.ById[id]
		if not shard.Enabled then return nil end
		local amount = round(gems * SHARDS_PER_GEM[id] * share)
		costs[index] = table.freeze({ Shard = shard, Amount = math.max(amount, least or 0) })
	end

	return table.freeze(costs)
end

-- The most of `shard`'s type a player may hold without the Double Shards pass. A grant asks ShopCore.MaxShards, which
-- counts the pass; a price is held to this one, so nobody needs the pass to pay it.
function ShardsCore.MaxHeld(shard: TData.TShard): number
	return MAX_HELD[shard.Id]
end

-- Puts `amount` more of `shard` in `energy` (TMutation.Energy, by shard type Name), inside its write, never past
-- `most` (ShopCore.MaxShards); what a save already held over it stays. Returns how many went in.
function ShardsCore.Give(energy: { [string]: number }, shard: TData.TShard, amount: number, most: number): number
	local held = energy[shard.Name] or 0
	local room = most - held
	if amount <= 0 or room <= 0 then return 0 end
	local added = math.min(amount, room)
	energy[shard.Name] = held + added

	return added
end

-- Whether `energy` (TMutation.Energy, by shard type Name) holds `costs`.
local function canPay(energy: { [string]: number }, costs: { TCost }): boolean
	for _, cost in costs do
		if (energy[cost.Shard.Name] or 0) < cost.Amount then return false end
	end

	return true
end

-- Takes `costs` out of `profile`, inside its write. False, with nothing taken, when it does not hold them all.
function ShardsCore.Take(profile: TProfile.TProfile, costs: { TCost }): boolean
	local mutation = profile.Mutation
	if not mutation or not canPay(mutation.Energy, costs) then return false end

	local held: { [string]: number? } = mutation.Energy
	for _, cost in costs do
		local left = mutation.Energy[cost.Shard.Name] - cost.Amount
		held[cost.Shard.Name] = if left > 0 then left else nil
	end

	return true
end

-- The shards of type `shardId` left out of those a screen holds (`held`, by shard type Id) once `asks` have taken theirs.
function ShardsCore.Left(held: { [number]: number }, shardId: number, asks: { TAsk }?): number
	local left = held[shardId] or 0
	for _, ask in asks or {} do
		for _, cost in ask.Shards or {} do
			if cost.Shard.Id == shardId then
				left -= cost.Amount
			end
		end
	end

	return left
end

-- What a screen asks before a press: whether the shards `held` there cover `costs` (nil for none) past what `asks` owe.
function ShardsCore.Covers(held: { [number]: number }, costs: { TCost }?, asks: { TAsk }?): boolean
	for _, cost in costs or {} do
		if ShardsCore.Left(held, cost.Shard.Id, asks) < cost.Amount then return false end
	end

	return true
end

return table.freeze(ShardsCore)
