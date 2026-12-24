-- The Mutation Lab's part of a match (PotionsCore): the shards kills drop, and the potions each player drinks as a run
-- starts. A kill drops a shard of its type (TEnemy.Shard) for its killer on its own chance; a boss's drops for everybody
-- in the match, each on their own roll, two at a time with the Double Shards pass (ShopCore.ShardsPerDrop), and none of a
-- type held to its cap (ShopCore.MaxShards). A drop is told to its player at once (Mutation.EnergyDropped) and gathered
-- in memory, written every FLUSH_SECONDS and once more as the player leaves, since a nuke can drop a dozen in one frame
-- and a profile write clones the whole profile.
--
-- A potion drunk adds its effects to the run upgrades' sums (upgradeStats), so every service that reads an upgrade
-- reads the potion too, from the run's start. It is used up by one match (a Mythic by two), counted only once the player
-- reaches the wave after SPEND_AFTER_ROUNDS: leaving or falling before that keeps it. One off the trader's table
-- (StallService) adds the same way on top, and is taken off the sums again as the next stall comes (DrinkTreat).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EnemiesService = require(script.Parent.EnemiesService)
local RoundService = require(script.Parent.RoundService)
local UpgradesService = require(script.Parent.UpgradesService)
local upgradeStats = require(script.Parent.Parent.Utils.upgradeStats)
local unsavedRun = require(script.Parent.Parent.Utils.unsavedRun)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkMutation = NetworkMeta.Server.Mutation

local FLUSH_SECONDS = 3
local SPEND_AFTER_ROUNDS = 5

local MutationService = {}

local random = Random.new()
-- Per player: shards dropped and not written yet, by shard type.
local pending: { [Player]: { [TData.TShard]: number } } = {}
local nextFlushAt = 0
-- Per player: the Ids of the potions drunk this run and not spent yet.
local unspent: { [Player]: { number } } = {}
-- Per player: what the trader's potion they drank last added (DrinkTreat), until it wears off.
local treats: { [Player]: { PotionsCore.TEffect } } = {}
local potionsByName: { [string]: TData.TPotion } = {}
for _, potion in DataCore.Potions.Every do
	potionsByName[potion.Name] = potion
end

-- `player` drinks what is in their slots: its effects go on the run's sums, and the match it costs is spent later
-- (spendAll). Called for a friend who comes into a running match; once a run, so their potions never add twice.
function MutationService.Drink(player: Player)
	if unspent[player] or not SwitchesCore.IsSystemOn(ESystems.MutationLab) then return end
	local profile = DatabaseService.Get(player)
	local mutation = if profile then profile.Mutation else nil
	if not mutation then return end

	local ids: { number }, recipeIds: { number }, rarities: { number } = {}, {}, {}
	local count = 0
	for _, potion in mutation.Potions do
		local data = potionsByName[potion.Name]
		if not data or not table.find(mutation.Equipped, potion.Id) then continue end
		-- Switched off: not drunk, so not used up.
		if not SwitchesCore.IsOn("Potions", data.Name) then continue end
		local rarity = (ERarities :: any)[potion.Rarity] or ERarities.Common
		-- Through SetStat so the client is told: it works its ultimate's kills, cooldowns and prices from its own sums.
		for _, effect in PotionsCore.Effects(data, rarity) do
			local sum = upgradeStats.Get(player, effect.Upgrade) + effect.Amount
			UpgradesService.SetStat(player, effect.Upgrade, sum)
		end
		count += 1
		ids[count] = potion.Id
		recipeIds[count] = data.Id
		rarities[count] = rarity
	end

	if count == 0 then return end
	unspent[player] = ids
	ServerNetworkMutation.Drunk.Fire(player, recipeIds, rarities)
end

-- `effects` on `player`'s sums, `sign` 1, or off them again, -1.
local function addEffects(player: Player, effects: { PotionsCore.TEffect }, sign: number)
	for _, effect in effects do
		-- Rounded: off again it leaves nothing behind, not a sliver a "more than none" check would find.
		local sum = upgradeStats.Get(player, effect.Upgrade) + sign * effect.Amount
		UpgradesService.SetStat(player, effect.Upgrade, math.round(sum * 1e6) / 1e6)
	end
end

-- The trader's potion `player` drank wears off.
local function endTreat(player: Player)
	local effects = treats[player]
	if not effects then return end
	treats[player] = nil
	addEffects(player, effects, -1)
end

-- `player` drinks a potion off the trader's table: `effects` on their sums until EndTreats. One at a time.
function MutationService.DrinkTreat(player: Player, effects: { PotionsCore.TEffect })
	endTreat(player)
	treats[player] = effects
	addEffects(player, effects, 1)
end

-- Every trader's potion wears off: the next stall is here.
function MutationService.EndTreats()
	for player in treats do
		endTreat(player)
	end
end

-- Every player drinks what is in their slots (Drink). Called as a run starts, after the run upgrades are cleared (a
-- trader's potion of the run before went with them).
function MutationService.DrinkAll(players: { Player })
	table.clear(unspent)
	table.clear(treats)
	for _, player in players do
		MutationService.Drink(player)
	end
end

-- Each potion drunk this run loses a match, and one with none left goes from the lab.
local function spendAll()
	for player, ids in unspent do
		DatabaseService.Update(player, function(profile)
			local mutation = profile.Mutation
			if not mutation then return false end
			local isChanged = false
			for index = #mutation.Potions, 1, -1 do
				local potion = mutation.Potions[index]
				if not table.find(ids, potion.Id) then continue end
				isChanged = true
				potion.Matches -= 1
				if potion.Matches > 0 then continue end
				table.remove(mutation.Potions, index)
				local slot = table.find(mutation.Equipped, potion.Id)
				if slot then table.remove(mutation.Equipped, slot) end
			end
			return isChanged
		end, { "Mutation" })
	end

	table.clear(unspent)
end

local function drop(player: Player, shard: TData.TShard, at: vector)
	local counts = pending[player]
	local waiting = if counts then counts[shard] or 0 else 0
	-- A profile not loaded yet holds none and has no pass: the flush caps what it drops.
	local held, most, perDrop = 0, ShardsCore.MaxHeld(shard), 1
	local profile = DatabaseService.Get(player)
	if profile then
		held = if profile.Mutation then profile.Mutation.Energy[shard.Name] or 0 else 0
		most, perDrop = ShopCore.MaxShards(profile, shard), ShopCore.ShardsPerDrop(profile)
	end
	local count = math.min(perDrop, most - held - waiting)
	if count <= 0 then return end

	if not counts then
		counts = {}
		pending[player] = counts
	end
	counts[shard] = waiting + count
	-- One a shard: each pops out of the body and is counted as it lands.
	for _ = 1, count do
		ServerNetworkMutation.EnergyDropped.Fire(player, shard.Id, Vector3.new(at.x, at.y, at.z))
	end
end

-- Kept when the profile is not open, so it goes in with the next flush.
local function flush(player: Player)
	local counts = pending[player]
	if not counts then return end
	local isWritten = DatabaseService.Update(player, function(profile)
		local mutation = profile.Mutation or PotionsCore.Empty()
		for shard, amount in counts do
			ShardsCore.Give(mutation.Energy, shard, amount, ShopCore.MaxShards(profile, shard))
		end
		profile.Mutation = mutation
		AnalyticsEventsService.SetSource(profile, EEconomySources.Kill)
		return true
	end, { "Mutation" })

	if isWritten then pending[player] = nil end
end

MutationService.OnPlayerDisconnected = function(player: Player)
	flush(player)
	pending[player] = nil
	unspent[player] = nil
	treats[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now < nextFlushAt or next(pending) == nil then return end
	nextFlushAt = now + FLUSH_SECONDS
	for player in pending do
		flush(player)
	end
end)

RoundService.OnRoundStarted:Connect(function(round: number)
	if round > SPEND_AFTER_ROUNDS then spendAll() end
end)

EnemiesService.OnEnemyDied:Connect(function(position: vector, enemy: TData.TEnemy, killer: Player?)
	local dropped = enemy.Shard
	local shard = PotionsCore.ShardOf(enemy)
	if not dropped or not shard or unsavedRun.IsOn then return end
	if not enemy.IsBoss then
		if killer and random:NextNumber() < dropped.Chance then drop(killer, shard, position) end
		return
	end

	for _, player in Players:GetPlayers() do
		if random:NextNumber() < dropped.Chance then drop(player, shard, position) end
	end
end)

return Ignis.Register(MutationService)
