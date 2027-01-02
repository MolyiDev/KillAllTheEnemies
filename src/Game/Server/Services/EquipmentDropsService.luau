-- The equipment a boss drops (TData.TEquipment.Drop): as one dies, every player in the match rolls each piece it drops
-- that they do not own yet, on its own chance times their boss drop luck (the DropLuck passive and the Luck pass). A
-- piece won is theirs at once and shown to them where they stand (Equipment.Dropped). Each player's fights against each
-- boss are counted (TProfile.BossFights): the first time a boss falls with them it drops one of its pieces they lack
-- for sure, and so does the last of EquipmentCore.SURE in a row that gave nothing new (TProfile.BossDry; the equipment
-- screen says how many are left). Another version of a boss (TEnemy.VersionOf) drops the boss's, under the boss's
-- promise, and its own piece besides, to whoever lacks it (EquipmentCore.VersionDropsOf). A completed mission rolls for
-- one of its own pieces (TEquipment.MissionChance, times the Luck pass's luck) as a pod takes a player home, shown on
-- the EXTRACTED panel rather than here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local ShopService = require(ServerScriptService.GlobalServer.Services.ShopService)
local EnemiesService = require(script.Parent.EnemiesService)
local passives = require(script.Parent.Parent.Utils.passives)
local unsavedRun = require(script.Parent.Parent.Utils.unsavedRun)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkEquipment = NetworkMeta.Server.Equipment

local EquipmentDropsService = {}

local random = Random.new()
-- The players whose next completed mission gives a piece for sure (the console's `mission armor`).
local isSure: { [Player]: true } = {}
-- os.clock each player's won pieces are shown until, one card after another.
local shownUntil: { [Player]: number } = {}

-- The os.clock the last piece `player` won is shown until on their screen (0 for none).
function EquipmentDropsService.ShownUntil(player: Player): number
	return shownUntil[player] or 0
end

-- What the Luck pass multiplies a piece's chance by for `player` (1 without it, or where paid random items are
-- restricted).
local function passLuckOf(player: Player): number
	local profile = DatabaseService.Get(player)
	return if profile then ShopCore.Luck(profile, ShopService.IsRandomRestricted(player)) else 1
end

-- Rolls a completed mission's piece for `player` and gives it to them: the piece's Id, 0 for none. Only the pieces they
-- lack are in it, each on its own chance. Shown by the EXTRACTED panel (Cutscenes.Extracted), so no card goes up.
function EquipmentDropsService.RollMission(player: Player): number
	if unsavedRun.IsOn then return 0 end
	local profile = DatabaseService.Get(player)
	if not profile then return 0 end
	local save = EquipmentCore.SaveOf(profile.Equipment)
	local lacking = {}
	local chance = 0
	for _, item in EquipmentCore.MISSION_PIECES do
		if not SwitchesCore.IsOn("Equipment", item.Name) or EquipmentCore.IsOwned(save, item) then continue end
		table.insert(lacking, item)
		chance += item.MissionChance :: number
	end

	-- A sure one is rolled among the pieces' own chances alone; the Luck pass makes each piece that many times as likely.
	local roll = if isSure[player] then random:NextNumber() * chance else random:NextNumber() / passLuckOf(player)
	local item = EquipmentCore.MissionPieceAt(lacking, roll)
	isSure[player] = nil
	if not item or not EquipmentService.Grant(player, item) then return 0 end

	return item.Id
end

-- The console's `mission armor`: `player`'s next completed mission gives one of the pieces they lack for sure.
function EquipmentDropsService.MakeSure(player: Player)
	isSure[player] = true
end

local function give(player: Player, item: TData.TEquipment): boolean
	if not EquipmentService.Grant(player, item) then return false end
	ServerNetworkEquipment.Dropped.Fire(player, item.Id)
	shownUntil[player] = math.max(shownUntil[player] or 0, os.clock()) + EquipmentCore.DROP_SHOW_SECONDS
	return true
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

-- What each boss piece's chance is multiplied by for `player`: the passive and the pass added, so together they never
-- multiply each other.
local function luckOf(player: Player): number
	return passLuckOf(player) + passives.Get(player, "DropLuck")
end

-- Counts this fight against `enemyData` for `player`: and, when `isDry`, one more in a row that gave nothing new while
-- a piece was lacking. Another version of a boss counts as the boss, and under its own name besides (EXTINCT asks for
-- the Crystal T-Rex alone).
local function countFight(player: Player, enemyData: TData.TEnemy, isDry: boolean)
	local name = DataCore.Enemies.ById[DataCore.KindOf(enemyData.Id)].Name
	DatabaseService.Update(player, function(profile)
		local fights, dry = profile.BossFights or {}, profile.BossDry or {}
		fights[name] = (fights[name] or 0) + 1
		if enemyData.VersionOf then fights[enemyData.Name] = (fights[enemyData.Name] or 0) + 1 end
		dry[name] = if isDry then (dry[name] or 0) + 1 else nil
		profile.BossFights, profile.BossDry = fights, dry
		return true
	end)
end

-- Rolls each of `drops` for `player`, then keeps the boss's promise (EquipmentCore.SureIn): a new piece on the first
-- kill, and never more than so many kills without one. A piece they own already is won for nothing: there is no second
-- copy.
local function roll(player: Player, enemyData: TData.TEnemy, drops: { TData.TEquipment })
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local sureIn = EquipmentCore.SureIn(profile, enemyData.Id)
	local luck = luckOf(player)

	local wonAny = false
	for _, item in drops do
		local drop = item.Drop
		if not drop or random:NextNumber() >= drop.Chance * luck then continue end
		if give(player, item) then wonAny = true end
	end

	if sureIn == 1 and not wonAny then
		local item = pickLacking(player, drops)
		if item then wonAny = give(player, item) end
	end
	countFight(player, enemyData, not wonAny and sureIn > 0)
end

-- `drops` without the pieces switched off (SwitchesCore): the promises are kept with the others, or at a later fight.
local function switchedOn(drops: { TData.TEquipment }): { TData.TEquipment }
	local on = {}
	for _, item in drops do
		if SwitchesCore.IsOn("Equipment", item.Name) then table.insert(on, item) end
	end
	return on
end

EquipmentDropsService.OnPlayerDisconnected = function(player: Player)
	shownUntil[player] = nil
	isSure[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

EnemiesService.OnEnemyDied:Connect(function(_, enemyData: TData.TEnemy)
	if unsavedRun.IsOn then return end
	local drops = switchedOn(EquipmentCore.DropsOf(DataCore.KindOf(enemyData.Id)))
	local own = switchedOn(EquipmentCore.VersionDropsOf(enemyData.Id))
	for _, player in Players:GetPlayers() do
		-- The version's own is shown first: it is what the fight was for.
		for _, item in own do
			give(player, item)
		end
		if #drops > 0 then
			roll(player, enemyData, drops)
		elseif enemyData.IsBoss then
			-- One that drops nothing (the giants) is a boss fought all the same.
			countFight(player, enemyData, false)
		end
	end
end)

return Ignis.Register(EquipmentDropsService)
