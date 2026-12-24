-- Kill the T-Rex (PlanMissions.md, "Mission 4's fight"): remade in crystal, he ambushes the squad while the waves go on.
-- Each stage is one ambush for one piece of his armor, in BossesCore.ARMOR's order: he tears out of the floor near them,
-- makes that piece's attack over and over, and shooting him anywhere cracks it. Not cracked in time he goes under, keeps
-- the damage and comes back a wave later (ComesBack). Nothing stops for him, so he keeps out of everything else's way: he
-- comes with no event, upgrade pod or boss on or due, holds them off while he is out, and goes under as a boss's way
-- fills (himself, as a rule: RoundService waits for his body to be gone).
--
-- The mission is done as he first falls, never by the cracks: he comes at the boss's time whatever is cracked, wearing it
-- (OnArriving), and at every boss's time after, so it cannot hang. Where he cannot come at all
-- (switched off live, no model in the place) the boss that came in his place finishes it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local BossIntroService = require(script.Parent.Parent.Parent.BossIntroService)
local BossService = require(script.Parent.Parent.Parent.BossService)
local EconomyService = require(script.Parent.Parent.Parent.EconomyService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local EventsService = require(script.Parent.Parent.Parent.EventsService)
local Shares = require(script.Parent.Parent.Parent.EventsService.Shares)
local RoundService = require(script.Parent.Parent.Parent.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local StoryScenesCore = require(ReplicatedStorage.Shared.Core.StoryScenesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local Foot = require(script.Parent.Parent.Parent.Parent.Utils.navFoot)
local arenaMap = require(script.Parent.Parent.Parent.Parent.Utils.arenaMap)
local mapRoom = require(script.Parent.Parent.Parent.Parent.Utils.mapRoom)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkMissions = NetworkMeta.Server.Missions

local REX = DataCore.Enemies.ById[EEnemiesIds.CrystalTRex]
-- A crack pays what one of the run's events does (RoundCore.GetTreasurePot, Balance.md section 9), split by who shot him.
local GOLD_ZOMBIE = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local PRIZE = if GOLD_ZOMBIE then GOLD_ZOMBIE.Treasure else nil
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()
local PIECES = #BossesCore.ARMOR

local Tune = table.freeze({
	-- How long he can be shot before he goes under.
	SECONDS = 15,
	-- A piece's health at wave 1 for one player on Normal: with the waves' own growth, within SECONDS for a player on the
	-- ladder's free guns (tools/lune/trexmission.luau). Times this by difficulty (MapsCore.DIFFICULTIES).
	HEALTH = 475,
	DIFFICULTY = table.freeze({ 1, 1.15, 1.3, 1.5 }),
	-- Where he comes: SPAWN_MIN to SPAWN_MAX studs from a standing player and CLEAR_STUDS from every one, facing the
	-- nearest; SPAWN_TRIES floors tried, the one with the most room taken.
	SPAWN_MIN_STUDS = 28,
	SPAWN_MAX_STUDS = 60,
	CLEAR_STUDS = 24,
	SPAWN_TRIES = 30,
	-- His body in his own frame (x to his left, z ahead): the floor it needs, within FLOOR_MATCH of the middle's and not
	-- walled, and the box over it nothing of the map stands in, LIFT over the floor.
	FLOOR_X = table.freeze({ -7, 0, 7 }),
	FLOOR_Z = table.freeze({ -22, -11, 0, 11, 22 }),
	FLOOR_MATCH = 2.5,
	FLOOR_OPEN = 3,
	ROOM = Vector3.new(14, 12, 44),
	ROOM_LIFT = 3,
	-- The share of that floor he asks for, and what he settles for after this many tries refused (a crowded corner).
	ROOM_WANTED = 0.95,
	ROOM_LEAST = 0.6,
	EASES_AFTER = 20,
	-- The floor held off whatever else lands while he is out.
	HOLD_STUDS = 26,
	-- The piece's health is sent at most this often.
	HEALTH_SECONDS = 0.1,
})

local HOLD_KEY = "TRexAmbush"
-- What a piece's share reads as he goes under with it whole (Missions.CrystalHealth).
local GONE = -1

type TAmbush = {
	Entity: jecs.Entity<any>,
	Piece: number,
	At: vector,
	Health: number,
	MaxHealth: number,
	-- He is on his way under, cracked or not: only his body is waited for.
	IsLeaving: boolean,
	SentShare: number,
}

local TRex = {}

TRex.Name = "TRex"
TRex.Without = nil :: string?
TRex.ComesBack = 1

local ambush: TAmbush? = nil
local cracked = 0
-- What is left of the next piece's health, kept from one ambush to the next (0 to 1).
local left = 1
local isSlain = false
local refusals = 0
local healthAccumulator = 0
-- The console cracked it: nobody is paid.
local isUnpaid = false

-- Whether he can come at all in this place as things stand.
local function canCome(): boolean
	return REX ~= nil and REX.Enabled and SwitchesCore.IsEnemyOn(REX) and EnemiesCore.HasModel(REX)
end

local function stateOf(count: number): number
	local state = BossesCore.ARMOR_WHOLE
	for piece = 1, count do
		state = BossesCore.WithArmor(state, piece, BossesCore.ARMOR_CRACKED)
	end
	return state
end

-- Everything that would come on top of him waits, the boss himself too, or may come again.
local function holdOthers(isHeld: boolean)
	EventsService.HoldForMission(isHeld)
	RoundService.HoldBossArrival(isHeld, HOLD_KEY)
	if not isHeld then mapRoom.Free(HOLD_KEY) end
end

-- The nearest standing player to `at` (flat), and how far; nil with nobody standing.
local function nearestTo(at: vector): (Vector3?, number)
	local nearest: Vector3?, nearestSq = nil, math.huge
	for _, root in CharactersQuery do
		local feet = root.Position
		local dx, dz = feet.X - at.x, feet.Z - at.z
		local distanceSq = dx * dx + dz * dz
		if distanceSq < nearestSq then
			nearest, nearestSq = feet, distanceSq
		end
	end

	return nearest, math.sqrt(nearestSq)
end

-- The share of the floor his body needs that is there for him at `at` turned `yaw`.
local function roomOf(at: vector, yaw: number): number
	local sin, cos = math.sin(yaw), math.cos(yaw)
	local found = 0
	for _, x in Tune.FLOOR_X do
		for _, z in Tune.FLOOR_Z do
			local pointX, pointZ = at.x + cos * x + sin * z, at.z - sin * x + cos * z
			local y = ArenaCore.GetFloorY(pointX, pointZ, at.y + Tune.FLOOR_MATCH)
			if not y or math.abs(y - at.y) > Tune.FLOOR_MATCH then continue end
			if Foot.IsOpen(vector.create(pointX, y, pointZ), Tune.FLOOR_OPEN) then
				found += 1
			end
		end
	end

	return found / (#Tune.FLOOR_X * #Tune.FLOOR_Z)
end

-- Where he comes up and the way he faces; nil with nobody standing or no room near them.
local function pickSpot(): (vector?, number)
	local wanted = if refusals >= Tune.EASES_AFTER then Tune.ROOM_LEAST else Tune.ROOM_WANTED
	local best: vector?, bestYaw, bestRoom = nil, 0, 0
	for _ = 1, Tune.SPAWN_TRIES do
		local at = RoundService.PickSpawnPosition(Tune.SPAWN_MIN_STUDS, Tune.SPAWN_MAX_STUDS)
		if not at then break end
		local target, away = nearestTo(at)
		if not target or away < Tune.CLEAR_STUDS then continue end
		local yaw = math.atan2(target.X - at.x, target.Z - at.z)
		local room = roomOf(at, yaw)
		if room < wanted or room <= bestRoom then continue end
		if not mapRoom.IsClear(at, Tune.ROOM, Tune.ROOM_LIFT, yaw) then continue end
		best, bestYaw, bestRoom = at, yaw, room
		if room >= 1 then break end
	end

	return best, bestYaw
end

local function healthNow(): number
	local scale = RoundCore.GetSummonHealthScale(math.max(RoundService.Round, 1), math.max(#Players:GetPlayers(), 1))
	local index = table.find(MapsCore.DIFFICULTIES, RoundService.Difficulty) or 1
	return Tune.HEALTH * scale * (Tune.DIFFICULTY[index] or 1)
end

-- Pays the crack to who shot him, by their part of it, and tells everybody.
local function payCrack(piece: number, at: vector, damage: { [Player]: number })
	local takers: { Player }, golds: { number } = {}, {}
	if PRIZE and not isUnpaid then
		local pot = RoundCore.GetTreasurePot(PRIZE, math.max(RoundService.Round, 1), #Players:GetPlayers())
		for player, amount in Shares.ByDamage(pot, damage, nil) do
			if amount <= 0 then continue end
			EconomyService.AddGold(player, amount, EEconomySources.Event)
			table.insert(takers, player)
			table.insert(golds, amount)
		end
	end
	ServerNetworkMissions.CrystalBroken.FireAll(piece, at :: any, takers, golds, piece >= PIECES, 0)
end

-- He starts under (BossService.BeginAmbush's OnEnded).
local function onEnded(one: TAmbush, isCracked: boolean, healthLeft: number, damage: { [Player]: number })
	if one ~= ambush or one.IsLeaving then return end
	one.IsLeaving = true
	if not isCracked then
		left = math.clamp(healthLeft / one.MaxHealth, 0, 1)
		ServerNetworkMissions.CrystalHealth.FireAll(one.Piece, GONE)
		return
	end

	cracked = one.Piece
	left = 1
	payCrack(one.Piece, EnemyWorld:get(one.Entity, Components.Position) or one.At, damage)
end

-- His body is gone: the events, the pod and the boss may come.
local function release()
	ambush = nil
	isUnpaid = false
	holdOthers(false)
end

-- ============================== A stage (MissionsService/Types)

-- How many pieces of his armor are cracked.
function TRex.Done(): number
	return cracked
end

function TRex.IsWon(): boolean
	return isSlain
end

-- Lets him ambush the squad for piece `index` now. Returns whether he did, and if not, why.
function TRex.Start(index: number): (boolean, string?)
	if ambush then return false, "he is out." end
	if not canCome() then return false, "he is switched off, or his model is not in the place." end
	if RoundService.State ~= RoundService.ERoundState.Fighting then return false, "no wave is being fought." end
	if EventsService.IsBusy() then return false, "an event or the upgrade pod is on or due." end
	local at, yaw = pickSpot()
	if not at then
		refusals += 1
		return false, "no room was found for him."
	end
	if not RoundService.MakeRoom(1) then return false, "the crowd is at its cap." end

	local maxHealth = healthNow()
	-- A hair at least: a piece all but cracked still asks for a shot.
	local health = math.max(maxHealth * left, 1)
	local _, damageScale = RoundCore.GetScales(math.max(RoundService.Round, 1))
	local entity: jecs.Entity<any>? = nil
	entity = BossService.BeginAmbush({
		At = at,
		Yaw = yaw,
		Piece = index,
		State = stateOf(cracked),
		Health = health,
		MaxHealth = maxHealth,
		DamageScale = damageScale,
		Seconds = Tune.SECONDS,
		OnEnded = function(isCracked: boolean, healthLeft: number, damage: { [Player]: number })
			local one = ambush
			if one and one.Entity == entity then onEnded(one, isCracked, healthLeft, damage) end
		end,
	})
	if not entity then return false, "he could not come up there." end

	ambush = {
		Entity = entity,
		Piece = index,
		At = at,
		Health = health,
		MaxHealth = maxHealth,
		IsLeaving = false,
		SentShare = left,
	}
	refusals = 0
	-- From this frame on: a wave's kills could call the pod or fill the boss's way in between.
	holdOthers(true)
	mapRoom.Hold(HOLD_KEY, at, Tune.HOLD_STUDS)
	ServerNetworkMissions.CrystalHealth.FireAll(index, left)
	return true
end

function TRex.IsOn(): boolean
	return ambush ~= nil
end

function TRex.Settles(): number
	return 0
end

function TRex.SendState(player: Player)
	local one = ambush
	if not one or one.IsLeaving then return end
	ServerNetworkMissions.CrystalHealth.Fire(player, one.Piece, one.SentShare)
end

function TRex.Step(_: number, dt: number)
	local one = ambush
	if not one then return end
	if not EnemyWorld:contains(one.Entity) then
		-- Taken off with no word (the console's `wave` clears every body): what he had taken stays taken.
		onEnded(one, false, one.Health, {})
		release()
		return
	end
	if one.IsLeaving then return end
	one.Health = EnemyWorld:get(one.Entity, Components.CurrentHealth) or one.Health
	if RoundService.IsBossTime() then
		BossService.EndAmbush(one.Entity)
		return
	end

	healthAccumulator += dt
	if healthAccumulator < Tune.HEALTH_SECONDS then return end
	healthAccumulator = 0
	local share = math.clamp(one.Health / one.MaxHealth, 0, 1)
	if share == one.SentShare then return end
	one.SentShare = share
	ServerNetworkMissions.CrystalHealth.FireAll(one.Piece, share)
end

-- A blow that cracks him and pays nobody, one a player could have dealt, so he goes as he does for one. Returns whether it
-- landed: he takes none while he is still coming up.
local function crack(one: TAmbush): boolean
	isUnpaid = true
	local isDealt = EnemiesService.Damage(nil, one.Entity, one.MaxHealth * 10) ~= nil
	isUnpaid = isDealt
	return isDealt
end

-- The console's end of it: the piece cracks.
function TRex.Sink()
	local one = ambush
	if one and not one.IsLeaving then crack(one) end
end

-- The console's `mission crack`: the piece he is out with cracks, or while he is up as the boss, his next one breaks off.
-- Returns what it did, nil with him not there.
function TRex.Crack(): string?
	local one = ambush
	if one and not one.IsLeaving then
		local word = string.lower(BossesCore.ARMOR[one.Piece])
		return if crack(one) then `His {word} cracks.` else "He is still coming up: again in a second."
	end

	local armor = if REX and REX.Boss then REX.Boss.Armor else nil
	if not armor then return nil end
	for entity, data: TData.TEnemy in EnemyWorld:query(Components.Data):with(Tags.Boss) do
		if data.Id ~= EEnemiesIds.CrystalTRex or EnemyWorld:has(entity, Tags.Ambush) then continue end
		local health = EnemyWorld:get(entity, Components.CurrentHealth) or 0
		local most = EnemyWorld:get(entity, Components.MaxHealth) or 1
		for piece, line in armor.Lines do
			if health <= most * line then continue end
			local isDealt = EnemiesService.Damage(nil, entity, health - most * line + 1) ~= nil
			return if isDealt
				then `His {string.lower(BossesCore.ARMOR[piece])} breaks.`
				else "Nothing hurts him right now: again in a moment."
		end
		return "His armor is off: only his heart is left."
	end

	return nil
end

-- The stall is set up off the ground he comes out of and falls on: his bones lie there until he comes back.
function TRex.Lay()
	arenaMap.MoveStall(StoryScenesCore.ShopBy(RoundService.MapName) or Vector3.zero)
end

function TRex.Reset()
	arenaMap.MoveStall(Vector3.zero)
	local one = ambush
	if one then
		one.IsLeaving = true
		release()
		if EnemyWorld:contains(one.Entity) then EnemiesService.Remove(one.Entity, true) end
	end
	cracked, left, refusals = 0, 1, 0
	isSlain = false
end

-- He comes as the boss in what the squad cracked of him; back from the dead, in armor made whole again.
BossIntroService.OnArriving:Connect(function(enemyEntity: jecs.Entity<any>, enemyData: TData.TEnemy)
	if enemyData.Id ~= EEnemiesIds.CrystalTRex or cracked == 0 or isSlain then return end
	EnemiesService.SetState(enemyEntity, stateOf(cracked))
end)

EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>, isKilled: boolean)
	if not isKilled or EnemyWorld:has(enemyEntity, Tags.Ambush) then return end
	local data = EnemyWorld:get(enemyEntity, Components.Data)
	if not data or not data.IsBoss then return end
	if data.Id == EEnemiesIds.CrystalTRex or not canCome() then isSlain = true end
end)

return TRex
