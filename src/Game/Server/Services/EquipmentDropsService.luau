-- The equipment a boss drops (TData.TEquipment.Drop): as one dies, every player in the match rolls each piece it drops
-- that they do not own yet, on its own chance times their boss drop luck (the DropLuck passive). A piece won is theirs
-- at once and shown to them where they stand (Equipment.Dropped). Each player's fights against each boss are counted
-- (TProfile.BossFights): the first time a boss falls with them it drops one of its pieces they lack for sure, and a
-- boss's Mythics are promised by the MYTHIC_PROMISE-th fight.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local EnemiesService = require(script.Parent.EnemiesService)
local passives = require(script.Parent.Parent.Utils.passives)
local unsavedRun = require(script.Parent.Parent.Utils.unsavedRun)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkEquipment = NetworkMeta.Server.Equipment

-- The fight against one boss by which its Mythics drop for sure, if none has yet.
local MYTHIC_PROMISE = 60

local EquipmentDropsService = {}

local random = Random.new()
-- os.clock each player's won pieces are shown until, one card after another.
local shownUntil: { [Player]: number } = {}

-- The os.clock the last piece `player` won is shown until on their screen (0 for none).
function EquipmentDropsService.ShownUntil(player: Player): number
	return shownUntil[player] or 0
end

local function give(player: Player, item: TData.TEquipment): boolean
	if not EquipmentService.Grant(player, item) then return false end
	ServerNetworkEquipment.Dropped.Fire(player, item.Id)
	shownUntil[player] = math.max(shownUntil[player] or 0, os.clock()) + EquipmentCore.DROP_SHOW_SECONDS
	return true
end

-- Counts this fight against `enemyData` for `player` and returns how many there have been, this one with them; 0
-- when their profile is not open.
local function countFight(player: Player, enemyData: TData.TEnemy): number
	local fights = 0
	DatabaseService.Update(player, function(profile)
		local counts = profile.BossFights or {}
		fights = (counts[enemyData.Name] or 0) + 1
		counts[enemyData.Name] = fights
		profile.BossFights = counts
		return true
	end)

	return fights
end

-- One of `drops` `player` lacks, picked by their chances; nil when they have them all.
local function pickLacking(player: Player, drops: { TData.TEquipment }): TData.TEquipment?
	local profile = DatabaseService.Get(player)
	if not profile then return nil end
	local save = EquipmentCore.SaveOf(profile.Equipment)

	local total = 0
	for _, item in drops do
		if not EquipmentCore.IsOwned(save, item) then
			total += (item.Drop :: TData.TEquipmentDrop).Chance
		end
	end
	if total <= 0 then return nil end

	local roll = random:NextNumber() * total
	for _, item in drops do
		if EquipmentCore.IsOwned(save, item) then continue end
		roll -= (item.Drop :: TData.TEquipmentDrop).Chance
		if roll <= 0 then return item end
	end

	return nil
end

-- Rolls each of `drops` for `player`, then keeps the boss's promises. A piece they own already is won for nothing:
-- there is no second copy.
local function roll(player: Player, enemyData: TData.TEnemy, drops: { TData.TEquipment })
	local fights = countFight(player, enemyData)
	if fights == 0 then return end
	local luck = 1 + passives.Get(player, "DropLuck")

	local wonAny = false
	for _, item in drops do
		local drop = item.Drop
		if not drop or random:NextNumber() >= drop.Chance * luck then continue end
		if give(player, item) then wonAny = true end
	end

	if fights == 1 and not wonAny then
		local item = pickLacking(player, drops)
		if item then give(player, item) end
	end
	if fights < MYTHIC_PROMISE then return end
	for _, item in drops do
		if item.Rarity == "Mythic" then give(player, item) end
	end
end

EquipmentDropsService.OnPlayerDisconnected = function(player: Player)
	shownUntil[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

EnemiesService.OnEnemyDied:Connect(function(_, enemyData: TData.TEnemy)
	if unsavedRun.IsOn then return end
	-- The pieces switched off (SwitchesCore) are left out: the promises below are kept with the others, or at a later
	-- fight.
	local drops = {}
	for _, item in EquipmentCore.DropsOf(enemyData.Id) do
		if SwitchesCore.IsOn("Equipment", item.Name) then table.insert(drops, item) end
	end
	if #drops == 0 then return end
	for _, player in Players:GetPlayers() do
		roll(player, enemyData, drops)
	end
end)

return Ignis.Register(EquipmentDropsService)
