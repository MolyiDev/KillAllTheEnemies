-- The enemy lifecycle on the server: spawn, damage, kill, remove. The ECS row in EnemyWorld is the enemy; its record in
-- EnemiesCore.EnemiesSpatialHash is where it is; clients are told by id, and only those subscribed to that body
-- (AOIService). Game layers hook in through the signals: OnEnemyDied for Gold and loot, OnEnemyKilled for the round.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local AOIService = require(script.Parent.AOIService)
local ConfigsCore = require(ReplicatedStorage.GlobalShared.Core.ConfigsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local BannerCore = require(ReplicatedStorage.Shared.Core.BannerCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local IdGenerator = require(ReplicatedStorage.GlobalShared.Utils.IdGenerator)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local passives = require(script.Parent.Parent.Utils.passives)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local EConfigKeys = require(ReplicatedStorage.Types.Enums.EConfigKeys)
local EGenerator = require(ReplicatedStorage.Types.Enums.EGenerator)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkEnemies = Network.Server.Enemies
local ServerNetworkBosses = Network.Server.Bosses

local ENEMIES = DataCore.Enemies.ById
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local EnemiesImmuneQuery = EnemyWorld:query(Components.Immunity):with(Tags.Enemy):cached()
local EnemiesQuery = EnemyWorld:query(Tags.Enemy):cached()
local DataIdQuery = EnemyWorld:query(Components.DataId):with(Tags.Enemy):cached()
local FrontQuery = EnemyWorld:query(Components.Position, Components.MaxHealth):with(Tags.Enemy):cached()
local BossQuery = EnemyWorld:query(Components.DataId, Components.CurrentHealth, Components.MaxHealth)
	:with(Tags.Boss)
	:without(Tags.Ambush)
	:cached()
local StandingQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()

-- A fresh body cannot be hurt for this long, so a blast on the spawn point does not delete it before anyone saw it.
local ENEMY_IMMUNITY_TIME = 0.35
local AOI_TICK_SECONDS = 0.25
local BOSS_BAR_SECONDS = 0.1
-- A body climbing out of the floor is let go this long before its Spawn clip ends (EnemiesCore's).
local RISE_WALKS_EARLY = EnemiesCore.RISE_WALKS_EARLY
-- A body going under the floor (Burrow) is held this long past its sink, so it is still held when it comes up.
local BURROW_HOLD_SPARE = 0.5
-- A shield's spark goes out at most this often: a minigun on it is a stream of sparks, not a flood of events.
local SHIELD_HIT_SECONDS = 0.08
-- u16 on the wire; 0 is never handed out.
local IdEntityGen = IdGenerator.new(EGenerator.EnemyEntities, 1, 65535)

-- The monsters standing, and beside them what is part of the map (TEnemy.IsScenery): never in the cap or the counts.
local enemyCount = 0
local sceneryCount = 0
local aoiAccumulator = 0
local bossBarAccumulator = 0
local isBossBarDirty = false
-- The health each player has taken off the boss now up, for their part of its bar. A new boss starts it over.
local bossDamage: { [Player]: number } = {}
-- The health each player has taken off each ambushing boss standing (Tags.Ambush), which has no bar.
local ambushDamage: { [jecs.Entity<any>]: { [Player]: number } } = {}
-- The health bars of teammates each player has healed under that boss (1: one whole bar), for their chest.
local bossHealing: { [Player]: number } = {}
-- The blasts rolling (KillAll, ReviveBlast): where each was set off, the GameClock it started at, who is paid, its
-- speed (studs a second), how long it rolls before it takes the rest, and whether it spares what is no monster of the
-- crowd (a boss, a prop, a treasure body) and throws its kills whole instead of blowing them apart. Dap: a lucky dap's
-- (DapBlast), a revive's for the crowd that strikes the bosses it reaches too, each once. Wounded: the giants it has reached.
type TDapFront = { IsMega: boolean, Second: jecs.Entity<any>?, Struck: { [jecs.Entity<any>]: true } }
type TFront = {
	Origin: vector,
	StartedAt: number,
	Inflictor: jecs.Entity<any>?,
	Speed: number,
	Seconds: number,
	IsRevive: boolean,
	Dap: TDapFront?,
	Wounded: { [jecs.Entity<any>]: true },
}
local fronts: { TFront } = {}
-- A mega dap is throwing a boss out of the map: its kill waits for no ending scene.
local isLaunching = false
local shieldHitAt = 0
-- Above 0 while blows are dealt at full share (FullShare): a body's HitShare is not laid on them.
local fullShareDepth = 0
-- What each creature's body is in (SetState): its kind's number, told to whoever is shown it.
local states: { [jecs.Entity<any>]: number } = {}
-- What CreaturesService is told of its bodies (BindCreatures).
type TCreatureHooks = {
	Spawned: (enemyEntity: jecs.Entity<any>, enemyData: TData.TEnemy) -> (),
	Hurt: (
		enemyEntity: jecs.Entity<any>,
		enemyData: TData.TEnemy,
		inflictorEntity: jecs.Entity<any>?,
		landed: number
	) -> (),
	-- Whether a killing blow leaves it standing, at 1 health (a mine set off by it). Asked in the middle of a volley: it
	-- may note it, never deal a blow.
	Dying: (enemyEntity: jecs.Entity<any>, enemyData: TData.TEnemy, inflictorEntity: jecs.Entity<any>?) -> boolean,
}
local creatureHooks: TCreatureHooks? = nil
-- Whoever takes a kill before it pays (AddKillTaker).
local killTakers: { (jecs.Entity<any>, TData.TEnemy?, vector?, Player?) -> boolean } = {}

-- Scratch, reused so the batched paths allocate nothing per call.
local reusableKilledEntities: { jecs.Entity<any> } = {}
local reusableKilledIds: { number } = {}
local reusableDamagedIds: { number } = {}
local reusableToRemove: { jecs.Entity<any> } = {}
local reusableGiants: { jecs.Entity<any> } = {}
-- The bodies a volley left out of its first figure, by what their blow is multiplied by (scaleOf), one table of lists
-- a call deep: a kill's listeners may deal a volley of their own before the first is done.
local scaledByDepth: { { [number]: { jecs.Entity<any> } } } = {}
local scaledDepth = 0
local scaledListPool: { { jecs.Entity<any> } } = {}
local reusablePlayers: { Player } = {}
-- Act's and Kill's own: a kind tells of its body (Act) or takes another out (Remove) from inside a kill's OnEnemyRemoving,
-- which would refill the list that kill is still to send to.
local actPlayers: { Player } = {}
local killPlayers: { Player } = {}
local reusableHolders: { Player } = {}
local reusablePerPlayer: { [Player]: { number } } = {}

local EnemiesService = {}

EnemiesService.MAX_ALIVE = EnemiesCore.MAX_ALIVE

-- A killing blow worth this many times the body's max health pulverizes it (the kill events' overkill flag).
local OVERKILL_DAMAGE_RATIO = 4
-- The most a rolling blast (TFront) takes in one step.
local FRONT_KILLS_A_STEP = 14
-- A blast that kills everything takes this share of the health a giant of the great pool has, and never him.
local GIANT_NUKE_SHARE = 0.25
EnemiesService.OVERKILL_DAMAGE_RATIO = OVERKILL_DAMAGE_RATIO

-- (killerPlayer?, killCount), once per Kill / KillMultiple call that put down a body that pays (no Tags.Cursed, not
-- taken: AddKillTaker): the kills counted, the ultimate's charge.
EnemiesService.OnEnemyKilled = Signal.new()
-- (position, enemyData, killerPlayer?), once per BODY a player put down: the Gold and loot hook. Not on a removal, nor
-- for a body with Tags.Cursed or a kill taken (AddKillTaker), which pays nothing at all.
EnemiesService.OnEnemyDied = Signal.new()
-- (enemyEntity, inflictorEntity?, isKilled), after a blow an event's body (TEnemy.Treasure or IsProp) survives, its
-- health already taken (a treasure's spills, the damage share on its bar: EventsService), and with isKilled for the
-- blow that puts it down, before its row goes and its health untouched (who broke the Cursed Totem, whose kill
-- OnEnemyDied never names: Tags.Cursed). Never fired for any other body.
EnemiesService.OnEventHit = Signal.new()
-- (enemyEntity, isKilled), just before a body's row goes, for whoever keeps per-body state (EnemyAttacksService):
-- isKilled when a blow put it down, not a removal.
EnemiesService.OnEnemyRemoving = Signal.new()
-- (enemyEntity, inflictorEntity?), for a blow refused because its player stood out of the body's reach
-- (TEnemy.HitReach, the treasure hunt's mounds: EventsService/Kinds/Hunt tells the player to come nearer). Never fired
-- for a body without one.
EnemiesService.OnOutOfReach = Signal.new()
-- (player, enemyEntity), a body standing already has just been told to a player (Enemies.Added sent): whoever has more of
-- it to tell tells them now (BossService, the crystals a boss left in the floor).
EnemiesService.OnShownLate = Signal.new()
-- (enemyEntity, inflictorEntity?, damage) -> whether the blow that puts a boss down waits (StoryScenesService, whose
-- scene plays before the kill): it stays up, and whoever holds it deals the same kill later, this answering false. Asked
-- twice for a volley, so it answers the same for one it holds already. Nothing in it may yield.
EnemiesService.HoldDeath =
	nil :: ((enemyEntity: jecs.Entity<any>, inflictorEntity: jecs.Entity<any>?, damage: number) -> boolean)?

-- A hit the body survives drops the swing it was winding up and holds the next one off for HitStunTime, carried
-- as a NEGATIVE AttackWindup: that is already the countdown a finished attack recovers through, so the stagger needs
-- no component and no branch in the movement update. A ground warning is never dropped: EnemyAttacksService resolves
-- it anyway, so its caster stays on it rather than walking away from where it lands.
local function stagger(enemyEntity: jecs.Entity<any>, enemyData: TData.TEnemy)
	if enemyData.IsBoss or enemyData.IsUnstoppable then return end
	local windup = EnemyWorld:get(enemyEntity, Components.AttackWindup)
	if not windup then return end
	if windup > 0 then
		local windingUp = enemyData.Attacks[EnemyWorld:get(enemyEntity, Components.AttackIndex) :: number]
		-- Nothing winding up is a body climbing out of the floor (Spawn's RiseSeconds): its clip plays through.
		if not windingUp or windingUp.Kind ~= "Melee" then return end
	end

	local stunTime = enemyData.HitStunTime
	if not stunTime then
		if windup > 0 then EnemyWorld:set(enemyEntity, Components.AttackWindup, 0) end
		return
	end

	EnemyWorld:set(enemyEntity, Components.AttackWindup, math.min(windup, -stunTime))
end

-- A blow on a shielded boss lands on its shield: nothing is taken, everybody sees the shield take it.
local function hitShield(enemyEntity: jecs.Entity<any>)
	local now = os.clock()
	if now - shieldHitAt < SHIELD_HIT_SECONDS then return end
	shieldHitAt = now
	local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
	if instanceId then ServerNetworkBosses.ShieldHit.FireAll(instanceId) end
end

local function getInflictorId(inflictorEntity: jecs.Entity<any>?): number
	if not inflictorEntity or not World:contains(inflictorEntity) then return 0 end
	return World:get(inflictorEntity, Components.InstanceId) or 0
end

local function getKillerPlayer(inflictorEntity: jecs.Entity<any>?): Player?
	if not inflictorEntity or not World:contains(inflictorEntity) then return nil end
	return getPlayerFromCharacterEntity(inflictorEntity)
end

-- What every blow of `inflictorEntity` is multiplied by, what one on a boss is on top, and what one on a body still at
-- full health is on top: its player's Damage, BossDamage and FreshDamage passives (the cards, potions, equipment and
-- relics). They are on every blow the player deals, whatever deals it (a gun, an ability, a turret in its owner's
-- name), so they are laid on here, where they all land, and on nothing else.
local function scalesOf(inflictorEntity: jecs.Entity<any>?): (number, number, number)
	local player = getKillerPlayer(inflictorEntity)
	if not player then return 1, 1, 1 end
	return 1 + passives.Get(player, "Damage"),
		1 + passives.Get(player, "BossDamage"),
		1 + passives.Get(player, "FreshDamage")
end

-- Whether a blow on a body only a player near it can hurt (TEnemy.HitReach) is refused: its player stands farther (flat)
-- than `reach`, or nobody's it is. A refusal is told (OnOutOfReach).
local function isOutOfReach(inflictorEntity: jecs.Entity<any>?, enemyEntity: jecs.Entity<any>, reach: number): boolean
	local root = if inflictorEntity and World:contains(inflictorEntity)
		then World:get(inflictorEntity, Components.HumanoidRootPart)
		else nil
	local position = EnemyWorld:get(enemyEntity, Components.Position)
	if root and position then
		local at = root.Position
		local dx, dz = at.X - position.x, at.Z - position.z
		if dx * dx + dz * dz <= reach * reach then return false end
	end

	EnemiesService.OnOutOfReach:Fire(enemyEntity, inflictorEntity)
	return true
end

-- Where the blow's player stands (a gun's, an ability's, a turret's in its owner's name), for a body that guards its
-- front (TEnemy.FrontGuard); nil for a blow from nobody.
local function fromOf(inflictorEntity: jecs.Entity<any>?): vector?
	if not inflictorEntity or not World:contains(inflictorEntity) then return nil end
	local root = World:get(inflictorEntity, Components.HumanoidRootPart)
	return if root then root.Position :: any else nil
end

-- What a body that guards its front takes of a blow from `from`: its FrontGuard share when `from` is ahead of it
-- (EnemiesCore.FRONT_GUARD_COS), all of it otherwise.
local function guardOf(enemyEntity: jecs.Entity<any>, guard: number, from: vector?): number
	if not from then return 1 end
	local position = EnemyWorld:get(enemyEntity, Components.Position)
	local yaw = EnemyWorld:get(enemyEntity, Components.Yaw)
	if not position or not yaw then return 1 end
	local dx, dz = from.x - position.x, from.z - position.z
	local length = math.sqrt(dx * dx + dz * dz)
	if length < 1e-3 then return 1 end
	local facing = (math.sin(yaw) * dx + math.cos(yaw) * dz) / length
	return if facing >= EnemiesCore.FRONT_GUARD_COS then guard else 1
end

-- The dome the blow's player stands in, if any: from inside one, a blow lands on no body outside it (domes).
local function shelterOf(inflictorEntity: jecs.Entity<any>?): domes.TDome?
	if not inflictorEntity or not domes.IsAny() or not World:contains(inflictorEntity) then return nil end
	local root = World:get(inflictorEntity, Components.HumanoidRootPart)
	return if root then domes.Around(root.Position) else nil
end

-- Whether a blow from inside `shelter` is kept off `enemyEntity`: it stands outside.
local function isWalledOff(shelter: domes.TDome, enemyEntity: jecs.Entity<any>): boolean
	local position = EnemyWorld:get(enemyEntity, Components.Position)
	return not position or not domes.Holds(shelter, position)
end

-- What a blow on this body is multiplied by: set in foam (Brittle), its debuffs (Vulnerable), its share of a blow
-- (HitShare) unless the blow is dealt at full share (FullShare), its guarded front against a blow from `from`
-- (FrontGuard), on a boss `bossScale`, and at full health (`health` its health now) `freshScale`.
local function scaleOf(
	enemyEntity: jecs.Entity<any>,
	enemyData: TData.TEnemy,
	bossScale: number,
	freshScale: number,
	health: number,
	from: vector?
): number
	local brittle, vulnerable, share =
		EnemyWorld:get(enemyEntity, Components.Brittle, Components.Vulnerable, Components.HitShare)
	local scale = (brittle or 1) * (vulnerable or 1)
	local guard = enemyData.FrontGuard
	if guard then
		scale *= guardOf(enemyEntity, guard, from)
	end
	if share and fullShareDepth == 0 then
		scale *= share
	end
	if enemyData.IsBoss then
		scale *= bossScale
	end
	if freshScale ~= 1 and health >= (EnemyWorld:get(enemyEntity, Components.MaxHealth) or math.huge) then
		scale *= freshScale
	end

	return scale
end

-- What a blow of `damage` from `inflictorEntity` lands as, Damage card and equipment included: WeaponService asks it
-- to know whether a bullet will pulverize a body before dealing it (an overkill gives the bullet its pierce back).
function EnemiesService.LandedDamage(inflictorEntity: jecs.Entity<any>?, damage: number): number
	local damageScale = scalesOf(inflictorEntity)
	return damage * damageScale
end

-- What the boosts of whoever `inflictorEntity` is multiply their blow on `enemyEntity` by: their Damage card and equipment,
-- and on a boss what they have against one. For a blow worked out from what they have dealt, which has them in already.
function EnemiesService.BoostOn(inflictorEntity: jecs.Entity<any>?, enemyEntity: jecs.Entity<any>): number
	local damageScale, bossScale = scalesOf(inflictorEntity)
	local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
	return if enemyData and enemyData.IsBoss then damageScale * bossScale else damageScale
end

-- `taker` hears every kill before it pays (a cursed body's too) and answers whether it takes it: a kill taken pays
-- nothing, as a cursed body's does (no OnEnemyDied, no OnEnemyKilled, out of a volley's count), and is the taker's to
-- pay (the Crystal Siege's souls, paid by contribution at its end). Nothing in it may yield.
function EnemiesService.AddKillTaker(taker: (
	enemyEntity: jecs.Entity<any>,
	enemyData: TData.TEnemy?,
	position: vector?,
	killerPlayer: Player?
) -> boolean)
	table.insert(killTakers, taker)
end

-- Whether some taker takes this kill (AddKillTaker).
local function isKillTaken(
	enemyEntity: jecs.Entity<any>,
	enemyData: TData.TEnemy?,
	position: vector?,
	killerPlayer: Player?
): boolean
	for _, taker in killTakers do
		if taker(enemyEntity, enemyData, position, killerPlayer) then return true end
	end
	return false
end

-- Every blow dealt between FullShare(true) and FullShare(false) lands whole on a body that takes only a share of
-- others (Components.HitShare): the Crystal Siege's turrets on its rush. Calls nest; nothing between them may yield.
function EnemiesService.FullShare(isOn: boolean)
	fullShareDepth = math.max(fullShareDepth + (if isOn then 1 else -1), 0)
end

local function isDeathHeld(enemyEntity: jecs.Entity<any>, inflictorEntity: jecs.Entity<any>?, damage: number): boolean
	-- An ambushing boss never dies: not by a nuke either.
	if EnemyWorld:has(enemyEntity, Tags.Ambush) then return true end
	if isLaunching then return false end
	local hold = EnemiesService.HoldDeath
	return hold ~= nil and EnemyWorld:has(enemyEntity, Tags.Boss) and hold(enemyEntity, inflictorEntity, damage)
end

-- `landed` is what the blow took off, never past what the boss had left, so the parts add up to its bar.
local function creditBoss(inflictorEntity: jecs.Entity<any>?, enemyEntity: jecs.Entity<any>, landed: number)
	local player = getKillerPlayer(inflictorEntity)
	if EnemyWorld:has(enemyEntity, Tags.Ambush) then
		if not player then return end
		local taken = ambushDamage[enemyEntity] or {}
		taken[player] = (taken[player] or 0) + landed
		ambushDamage[enemyEntity] = taken
		return
	end
	isBossBarDirty = true
	if not player then return end
	bossDamage[player] = (bossDamage[player] or 0) + landed
end

-- What a blow of `damage` takes off a boss at `health`: no more than what is left above its next phase (HealthStop).
local function bossTakes(enemyEntity: jecs.Entity<any>, health: number, damage: number): number
	local stop = EnemyWorld:get(enemyEntity, Components.HealthStop)
	return if stop then math.min(damage, math.max(health - stop, 0)) else damage
end

function EnemiesService.GetCount(): number
	return enemyCount
end

-- How many of type `dataId` stand: counted over the crowd, so only for a rare question.
function EnemiesService.CountOf(dataId: number): number
	local count = 0
	for _, id in DataIdQuery do
		if id == dataId then
			count += 1
		end
	end

	return count
end

-- What a draw from `pool` that came out as `enemyData` brings on: it, or the pool's commonest type while as many of it
-- stand as may (TEnemy.MostAlive).
function EnemiesService.Room(enemyData: TData.TEnemy?, pool: { TData.TEnemy }): TData.TEnemy?
	local most = if enemyData then enemyData.MostAlive else nil
	if not enemyData or not most or EnemiesService.CountOf(enemyData.Id) < most then return enemyData end
	local commonest = enemyData
	for _, other in pool do
		if other.SpawnWeight > commonest.SpawnWeight then commonest = other end
	end

	return commonest
end

-- Whether any body stands at all, the map's own (TEnemy.IsScenery) too: there is something to tell the clients of.
function EnemiesService.HasBodies(): boolean
	return enemyCount + sceneryCount > 0
end

-- The health each player took off the boss now up, or the last one, until the next comes (its parts add up to its bar):
-- read, never kept or written.
function EnemiesService.BossDamage(): { [Player]: number }
	return bossDamage
end

-- The health each player took off ambushing boss `enemyEntity` (BossService.BeginAmbush) so far.
function EnemiesService.AmbushDamage(enemyEntity: jecs.Entity<any>): { [Player]: number }
	return ambushDamage[enemyEntity] or {}
end

-- `healer` gave back `share` of a teammate's whole health bar, really missing (abilitiesArena): counted while a boss is
-- up, beside its damage and never in it, so nobody else's part of it moves.
function EnemiesService.CreditBossHeal(healer: Player, share: number)
	local isUp = false
	for _ in BossQuery do
		isUp = true
	end
	if not isUp then return end
	bossHealing[healer] = (bossHealing[healer] or 0) + share
end

-- The bars each player healed under the boss BossDamage is about: read, never kept or written.
function EnemiesService.BossHealing(): { [Player]: number }
	return bossHealing
end

function EnemiesService.HasRoom(): boolean
	return enemyCount < EnemiesService.MAX_ALIVE
end

-- The form a body comes with, as the wire says it (Enemies.Added): 0 none, a creature's its state.
local function formOf(enemyEntity: jecs.Entity<any>): number
	local state = states[enemyEntity]
	if state then return state end
	return if EnemyWorld:has(enemyEntity, Tags.Banner) then BannerCore.FORM else 0
end

-- The facing (Components.Yaw) from `position` to the nearest standing player, flat; 0 with none. A body comes on
-- facing it and holds it through its climb out of the floor (enemiesUpdate): from 0 most turned a quarter or more on
-- their first tick, in sight.
local function yawToNearest(position: vector): number
	local nearestSq = math.huge
	local yaw = 0
	for _, root in StandingQuery do
		local at = root.Position
		local dx, dz = at.X - position.x, at.Z - position.z
		local flatSq = dx * dx + dz * dz
		if flatSq >= nearestSq then continue end
		nearestSq = flatSq
		yaw = math.atan2(dx, dz)
	end

	return yaw
end

-- Spawns one body at `position` (its feet), with `form` (BannerCore.FORM: the Banner Bearer's standard), climbing out of
-- the floor if its type does, unless `isUp`: standing there already (a scene has shown it come out). Refuses past
-- MAX_ALIVE: callers hold their spawns, they do not drop them (RoundService). Returns the instance id and entity, or
-- nothing when refused.
function EnemiesService.Spawn(
	dataId: number,
	position: vector,
	healthScale: number?,
	damageScale: number?,
	speedScale: number?,
	form: number?,
	isUp: boolean?
): (number?, jecs.Entity<any>?)
	local enemyData = ENEMIES[dataId]
	if not enemyData then return nil, nil end
	if enemyCount >= EnemiesService.MAX_ALIVE and not enemyData.IsScenery then return nil, nil end

	-- Skip any id still in use: recycling a live id would silently steal its body on every client.
	local instanceId = IdEntityGen:Generate()
	while EnemyWorldRef:Search(instanceId) do
		instanceId = IdEntityGen:Generate()
	end

	local collisionSize = enemyData.CollisionSize
	local radius = math.max(collisionSize.X, collisionSize.Z)
	local halfExtents = vector.create(collisionSize.X / 2, collisionSize.Y / 2, collisionSize.Z / 2)
	local maxHealth = enemyData.BaseMaxHealth * (healthScale or 1)
	local enemy = EnemyWorldRef:EntityRef(instanceId)
	-- A body that climbs out of the floor winds up nothing for its rise (attack 0): it stands, unstaggered, and starts
	-- no attack until its Spawn clip is out of the floor and settling (enemiesUpdate holds a wind-up's walk; stagger
	-- skips it).
	local rise = if isUp then nil else enemyData.RiseSeconds

	-- Every enemy carries the same set, so the whole crowd shares one archetype and every per-tick write in the
	-- movement update is a plain column store. Immunity leaves on its own timer; Boss is set once at spawn.
	jecs.bulk_insert(EnemyWorld, enemy, {
		Components.Position,
		Components.Velocity,
		Components.Force,
		Components.Radius,
		Components.HalfExtents,
		Components.AimShape,
		Components.Mass,
		Components.AttackWindup,
		Components.AttackIndex,
		Components.AttackCount,
		Components.MaxHealth,
		Components.CurrentHealth,
		Components.Damage,
		Components.MovementSpeed,
		Components.Yaw,
		Components.InstanceId,
		Components.DataId,
		Components.Data,
		Components.Immunity,
		Tags.Enemy,
	}, {
		position,
		vector.zero,
		vector.zero,
		radius,
		halfExtents,
		EnemiesCore.AimShape(enemyData),
		enemyData.Mass,
		if rise then math.max(rise - RISE_WALKS_EARLY, 0.1) else 0,
		if rise then 0 else 1,
		0,
		maxHealth,
		maxHealth,
		enemyData.BaseDamage * (damageScale or 1),
		enemyData.BaseMovementSpeed * (speedScale or 1),
		yawToNearest(position),
		instanceId,
		enemyData.Id,
		enemyData,
		ENEMY_IMMUNITY_TIME,
	})
	if enemyData.IsBoss then
		EnemyWorld:add(enemy, Tags.Boss)
		isBossBarDirty = true
		table.clear(bossDamage)
		table.clear(bossHealing)
	end
	if enemyData.AimPieces then EnemyWorld:set(enemy, Components.AimPieces, enemyData.AimPieces) end
	if enemyData.IsAimMagnet then EnemyWorld:add(enemy, Tags.AimMagnet) end
	if form == BannerCore.FORM then EnemyWorld:add(enemy, Tags.Banner) end

	if enemyData.IsScenery then
		EnemyWorld:add(enemy, Tags.Scenery)
		sceneryCount += 1
	else
		enemyCount += 1
	end
	EnemiesSpatialHash:AddAABB(enemy, position, halfExtents)
	-- Before it is told of, so a state its kind gives it goes with it.
	if enemyData.IsCreature and creatureHooks then creatureHooks.Spawned(enemy, enemyData) end
	table.clear(reusablePlayers)
	local view = EnemiesCore.ViewSphere(enemyData)
	AOIService.GetVisiblePlayersInto(position.x, position.y + view.x, position.z, view.y, reusablePlayers)
	for _, player in reusablePlayers do
		AOIService.Subscribe(player, instanceId)
	end

	if #reusablePlayers > 0 then
		ServerNetworkEnemies.Added.FireList(
			reusablePlayers,
			instanceId,
			dataId,
			position :: any,
			not isUp,
			formOf(enemy)
		)
	end

	return instanceId, enemy
end

-- Takes a body out without a death: no clip, no credit. `signal` false when the caller tells clients itself.
function EnemiesService.Remove(enemyEntity: jecs.Entity<any>, signal: boolean): number?
	local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
	if not instanceId then return nil end

	EnemiesService.OnEnemyRemoving:Fire(enemyEntity, not signal)
	if EnemyWorld:has(enemyEntity, Tags.Boss) then isBossBarDirty = true end
	if EnemyWorld:has(enemyEntity, Tags.Scenery) then
		sceneryCount -= 1
	else
		enemyCount -= 1
	end
	EnemiesSpatialHash:Remove(enemyEntity)
	if signal then
		table.clear(reusablePlayers)
		AOIService.PopSubscribedPlayersInto(instanceId, reusablePlayers)
		if #reusablePlayers > 0 then ServerNetworkEnemies.Removed.FireList(reusablePlayers, instanceId) end
	else
		AOIService.OnEnemyRemoved(instanceId)
	end

	states[enemyEntity] = nil
	ambushDamage[enemyEntity] = nil
	EnemyWorldRef:Nuke(instanceId, enemyEntity)
	return instanceId
end

-- CreaturesService hears of its bodies here, as it requires this.
function EnemiesService.BindCreatures(hooks: TCreatureHooks)
	creatureHooks = hooks
end

-- Tells `enemyEntity`'s subscribers (everybody with `isForAll`, whether they hold it or not) that it did `act`
-- (ECreatureActs); what `at`, `to`, `seconds` and `other` (a u16) say is the act's.
function EnemiesService.Act(
	enemyEntity: jecs.Entity<any>,
	act: number,
	at: vector?,
	to: vector?,
	seconds: number?,
	other: number?,
	isForAll: boolean?
)
	local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
	if not instanceId then return end
	local from: any = at or EnemyWorld:get(enemyEntity, Components.Position) or vector.zero
	local toward: any = to or from
	if isForAll then
		ServerNetworkEnemies.Acted.FireAll(instanceId, act, from, toward, seconds or 0, other or 0)
		return
	end

	table.clear(actPlayers)
	AOIService.GetSubscribedPlayersInto(instanceId, actPlayers)
	if #actPlayers == 0 then return end
	ServerNetworkEnemies.Acted.FireList(actPlayers, instanceId, act, from, toward, seconds or 0, other or 0)
end

-- What a creature's body is in (1 to 255; 0 its plain self), told to its subscribers now and to whoever is shown it
-- later (Enemies.Added's form), so a body walked up to is drawn as it is.
function EnemiesService.SetState(enemyEntity: jecs.Entity<any>, state: number)
	if (states[enemyEntity] or 0) == state or not EnemyWorld:contains(enemyEntity) then return end
	states[enemyEntity] = if state == 0 then nil else state
	EnemiesService.Act(enemyEntity, ECreatureActs.State, nil, nil, 0, state)
end

function EnemiesService.GetState(enemyEntity: jecs.Entity<any>): number
	return states[enemyEntity] or 0
end

-- Takes a body under the floor where it stands, to come up elsewhere (Resurface): it is held still `seconds` and
-- more, as a body climbing out is (attack 0), and every client holding it sinks it in.
function EnemiesService.Burrow(enemyEntity: jecs.Entity<any>, seconds: number)
	local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
	if not instanceId then return end
	EnemyWorld:set(enemyEntity, Components.AttackWindup, seconds + BURROW_HOLD_SPARE)
	EnemyWorld:set(enemyEntity, Components.AttackIndex, 0)

	EnemiesService.Act(enemyEntity, ECreatureActs.Burrow, nil, nil, seconds)
end

-- Brings a body up out of the floor at `position` (its feet), as a spawn comes on: the same body, its health and all,
-- climbing out to everyone who sees the spot and gone for those who held it and do not. `isUp`: standing there at once,
-- with no climb (moved under a scene that hides the crowd).
function EnemiesService.Resurface(enemyEntity: jecs.Entity<any>, position: vector, isUp: boolean?)
	local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
	local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
	if not instanceId or not enemyData then return end
	local rise = if isUp then nil else enemyData.RiseSeconds
	EnemyWorld:set(enemyEntity, Components.Position, position)
	EnemyWorld:set(enemyEntity, Components.Velocity, vector.zero)
	EnemyWorld:set(enemyEntity, Components.Force, vector.zero)
	EnemyWorld:set(enemyEntity, Components.AttackWindup, if rise then math.max(rise - RISE_WALKS_EARLY, 0.1) else 0)
	EnemyWorld:set(enemyEntity, Components.AttackIndex, if rise then 0 else 1)
	EnemyWorld:set(enemyEntity, Components.Yaw, yawToNearest(position))
	EnemyWorld:set(enemyEntity, Components.Immunity, ENEMY_IMMUNITY_TIME)
	EnemiesSpatialHash:Update(enemyEntity, position)

	-- Dropped by all first, so each client shown it again gets it fresh: an absolute position, not a delta.
	table.clear(reusableHolders)
	AOIService.PopSubscribedPlayersInto(instanceId, reusableHolders)
	table.clear(reusablePlayers)
	local view = EnemiesCore.ViewSphere(enemyData)
	AOIService.GetVisiblePlayersInto(position.x, position.y + view.x, position.z, view.y, reusablePlayers)
	for _, player in reusablePlayers do
		AOIService.Subscribe(player, instanceId)
	end
	if #reusablePlayers > 0 then
		local form = formOf(enemyEntity)
		ServerNetworkEnemies.Added.FireList(reusablePlayers, instanceId, enemyData.Id, position :: any, not isUp, form)
	end
	for _, player in reusableHolders do
		if table.find(reusablePlayers, player) then continue end
		ServerNetworkEnemies.Removed.Fire(player, instanceId)
	end
end

-- A player came into view of a body that already existed: tell them about it.
local function onNewlySubscribed(player: Player, instanceId: number)
	local entity = EnemyWorldRef:Search(instanceId)
	if not entity then return end
	local dataId = EnemyWorld:get(entity, Components.DataId)
	local position = EnemyWorld:get(entity, Components.Position)
	if not dataId or not position then return end
	ServerNetworkEnemies.Added.Fire(player, instanceId, dataId, position :: any, false, formOf(entity))
	EnemiesService.OnShownLate:Fire(player, entity)
end

-- A body just spawned, shown climbing out of the floor (isArriving) to every player not shown it yet, wherever their
-- camera was as it came up: a scene's dead, whose rise the camera cuts to after they are raised.
local function onArrivalSubscribed(player: Player, instanceId: number)
	local entity = EnemyWorldRef:Search(instanceId)
	if not entity then return end
	local dataId = EnemyWorld:get(entity, Components.DataId)
	local position = EnemyWorld:get(entity, Components.Position)
	if not dataId or not position then return end
	ServerNetworkEnemies.Added.Fire(player, instanceId, dataId, position :: any, true, formOf(entity))
end

function EnemiesService.ShowArrivalToEveryone(instanceId: number)
	AOIService.SubscribeEveryone(instanceId, onArrivalSubscribed)
end

-- Shows one body to every player who has not been shown it, wherever it is: a boss and its guards, which the whole
-- party fights.
function EnemiesService.ShowBodyToEveryone(instanceId: number)
	AOIService.SubscribeEveryone(instanceId, onNewlySubscribed)
end

-- Shows every body to every player who has not been shown it, wherever it is. Only for a handful (RoundService's
-- last few of a wave): every one shown takes a Highlight slot on every client.
function EnemiesService.ShowToEveryone()
	for enemyEntity in EnemiesQuery do
		local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
		if instanceId then AOIService.SubscribeEveryone(instanceId, onNewlySubscribed) end
	end
end

function EnemiesService.ClearAll()
	table.clear(reusableToRemove)
	for enemyEntity in EnemiesQuery do
		reusableToRemove[#reusableToRemove + 1] = enemyEntity
	end

	for _, enemyEntity in reusableToRemove do
		EnemiesService.Remove(enemyEntity, true)
	end

	table.clear(reusableToRemove)
	enemyCount, sceneryCount = 0, 0
	table.clear(fronts)
	EnemiesSpatialHash:Reset()
	AOIService.Reset()
end

-- The client plays the attack's clip. Every subscriber, since a wind-up is the telegraph.
function EnemiesService.SignalAttackStarted(enemyEntity: jecs.Entity<any>, attackIndex: number)
	local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
	if not instanceId then return end
	table.clear(reusablePlayers)
	AOIService.GetSubscribedPlayersInto(instanceId, reusablePlayers)
	if #reusablePlayers > 0 then
		ServerNetworkEnemies.AttackStarted.FireList(reusablePlayers, instanceId, attackIndex)
	end
end

function EnemiesService.Kill(inflictorEntity: jecs.Entity<any>?, enemyEntity: jecs.Entity<any>, damage: number)
	-- Read before Remove tears the row down.
	local position = EnemyWorld:get(enemyEntity, Components.Position)
	local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
	local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
	local maxHealth = EnemyWorld:get(enemyEntity, Components.MaxHealth)
	if not instanceId or isDeathHeld(enemyEntity, inflictorEntity, damage) then return end
	local isCursed = EnemyWorld:has(enemyEntity, Tags.Cursed)
	if enemyData and (enemyData.Treasure or enemyData.IsProp) then
		EnemiesService.OnEventHit:Fire(enemyEntity, inflictorEntity, true)
	end
	local killerPlayer = getKillerPlayer(inflictorEntity)
	-- Asked before the row goes (a taker reads the body); a taken kill pays nothing, as a cursed one.
	if isKillTaken(enemyEntity, enemyData, position, killerPlayer) then isCursed = true end
	table.clear(killPlayers)
	AOIService.PopSubscribedPlayersInto(instanceId, killPlayers)
	EnemiesService.Remove(enemyEntity, false)

	if #killPlayers > 0 then
		local isOverkill = maxHealth ~= nil and damage >= maxHealth * OVERKILL_DAMAGE_RATIO
		ServerNetworkEnemies.Killed.FireList(
			killPlayers,
			getInflictorId(inflictorEntity),
			instanceId,
			damage,
			isOverkill
		)
	end

	-- A cursed body's kill pays nothing (Tags.Cursed), nor a taken one (AddKillTaker).
	if isCursed then return end
	if killerPlayer and position and enemyData then
		EnemiesService.OnEnemyDied:Fire(position, enemyData, killerPlayer)
	end
	EnemiesService.OnEnemyKilled:Fire(killerPlayer, 1)
end

-- `isCrit`: the blow was a gun's crit (WeaponService), which the clients draw harder. Returns how many of the kills pay
-- (a cursed body's never does: Tags.Cursed).
function EnemiesService.KillMultiple(
	inflictorEntity: jecs.Entity<any>?,
	enemyEntities: { jecs.Entity<any> },
	damage: number,
	isCrit: boolean?
): number
	local killerPlayer = getKillerPlayer(inflictorEntity)
	table.clear(reusableKilledIds)
	-- One damage figure for the whole volley, so one overkill answer, measured against the toughest body it killed: a
	-- blast through a line of weaklings and one heavy only pulverizes if it would have pulverized the heavy.
	local toughestMaxHealth = 0
	for _, enemyEntity in enemyEntities do
		if not EnemyWorld:contains(enemyEntity) then continue end
		local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
		if not instanceId or isDeathHeld(enemyEntity, inflictorEntity, damage) then continue end
		reusableKilledIds[#reusableKilledIds + 1] = instanceId
		toughestMaxHealth = math.max(toughestMaxHealth, EnemyWorld:get(enemyEntity, Components.MaxHealth) or 0)
	end

	if #reusableKilledIds == 0 then return 0 end
	AOIService.PopSubscribedPlayersMultiple(reusableKilledIds, reusablePerPlayer)

	local killedCount = 0
	for _, enemyEntity in enemyEntities do
		if not EnemyWorld:contains(enemyEntity) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if isDeathHeld(enemyEntity, inflictorEntity, damage) then continue end
		local isCursed = EnemyWorld:has(enemyEntity, Tags.Cursed)
		if enemyData and (enemyData.Treasure or enemyData.IsProp) then
			EnemiesService.OnEventHit:Fire(enemyEntity, inflictorEntity, true)
		end
		if isKillTaken(enemyEntity, enemyData, position, killerPlayer) then isCursed = true end
		if not EnemiesService.Remove(enemyEntity, false) or isCursed then continue end
		killedCount += 1
		if killerPlayer and position and enemyData then
			EnemiesService.OnEnemyDied:Fire(position, enemyData, killerPlayer)
		end
	end

	local inflictorId = getInflictorId(inflictorEntity)
	local isOverkill = toughestMaxHealth > 0 and damage >= toughestMaxHealth * OVERKILL_DAMAGE_RATIO
	for player, ids in reusablePerPlayer do
		ServerNetworkEnemies.KilledMultiple.Fire(player, inflictorId, ids, damage, isOverkill, isCrit == true)
	end
	AOIService.ReleasePerPlayerLists(reusablePerPlayer)
	if killedCount > 0 then EnemiesService.OnEnemyKilled:Fire(killerPlayer, killedCount) end
	return killedCount
end

-- The Nuke All product: a blast rolls out from `origin` (EnemiesCore.NUKE_SPEED) and kills every body it reaches,
-- immune ones and bosses too, each blown apart; once it has run NUKE_SECONDS everything still alive goes with it. The
-- bodies round `origin` die on the next step. A second one while the first rolls rolls beside it.
function EnemiesService.KillAll(inflictorEntity: jecs.Entity<any>?, origin: vector)
	table.insert(fronts, {
		Origin = origin,
		StartedAt = TimeCore.GameClock,
		Inflictor = inflictorEntity,
		Speed = EnemiesCore.NUKE_SPEED,
		Seconds = EnemiesCore.NUKE_SECONDS,
		IsRevive = false,
		Wounded = {},
	})
end

-- Whether a blast is rolling out over the crowd (KillAll, ReviveBlast, DapBlast).
function EnemiesService.IsBlastRolling(): boolean
	return #fronts > 0
end

-- A body of a squad revived on the results stands: a blast rolls out from `origin` (EnemiesCore.REVIVE_BLAST_SPEED)
-- and kills every monster of the crowd it reaches, thrown whole, each paid to `inflictorEntity` as a kill of theirs;
-- once it has run REVIVE_BLAST_SECONDS the rest of the crowd goes with it. A boss, a prop and a treasure body are
-- spared: the fight and the events go on.
function EnemiesService.ReviveBlast(inflictorEntity: jecs.Entity<any>?, origin: vector)
	table.insert(fronts, {
		Origin = origin,
		StartedAt = TimeCore.GameClock,
		Inflictor = inflictorEntity,
		Speed = EnemiesCore.REVIVE_BLAST_SPEED,
		Seconds = EnemiesCore.REVIVE_BLAST_SECONDS,
		IsRevive = true,
		Wounded = {},
	})
end

-- A lucky dap's blast (EmotesService) rolls out from `origin` and throws the crowd as a revive's does. A super one takes
-- EmotesCore.BOSS_SHARE off each boss it reaches; a mega one kills it in one hit, thrown out of the map with no ending
-- scene, its kill paid as any. Both dappers are credited.
function EnemiesService.DapBlast(
	inflictorEntity: jecs.Entity<any>?,
	secondEntity: jecs.Entity<any>?,
	origin: vector,
	isMega: boolean
)
	table.insert(fronts, {
		Origin = origin,
		StartedAt = TimeCore.GameClock,
		Inflictor = inflictorEntity,
		Speed = EmotesCore.BLAST_SPEED,
		Seconds = EmotesCore.BLAST_SECONDS,
		IsRevive = true,
		Wounded = {},
		Dap = { IsMega = isMega, Second = secondEntity, Struck = {} },
	})
end

-- Takes `amount` off a boss as `inflictorEntity`'s work, multiplied by nothing: what was shot off something of his (a giant's hand),
-- and a giant's share of a blast that would kill any other. Never past its next phase; one it would kill is killed.
function EnemiesService.Wound(inflictorEntity: jecs.Entity<any>?, enemyEntity: jecs.Entity<any>, amount: number)
	if not EnemyWorld:contains(enemyEntity) then return end
	local health = EnemyWorld:get(enemyEntity, Components.CurrentHealth)
	local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
	if not health or not instanceId or amount <= 0 then return end
	local taken = math.min(bossTakes(enemyEntity, health, amount), health)
	if taken <= 0 then return end
	creditBoss(inflictorEntity, enemyEntity, taken)
	if taken >= health then
		EnemiesService.Kill(inflictorEntity, enemyEntity, taken)
		return
	end
	EnemyWorld:set(enemyEntity, Components.CurrentHealth, health - taken)
	table.clear(reusablePlayers)
	AOIService.GetSubscribedPlayersInto(instanceId, reusablePlayers)
	if #reusablePlayers > 0 then
		ServerNetworkEnemies.Damaged.FireList(reusablePlayers, getInflictorId(inflictorEntity), instanceId, taken)
	end
end

-- Gives a body `amount` of its health back, up to its maximum (a boss that has finished a player).
function EnemiesService.Heal(enemyEntity: jecs.Entity<any>, amount: number)
	if not EnemyWorld:contains(enemyEntity) then return end
	local health = EnemyWorld:get(enemyEntity, Components.CurrentHealth)
	local maxHealth = EnemyWorld:get(enemyEntity, Components.MaxHealth)
	if not health or not maxHealth then return end
	EnemyWorld:set(enemyEntity, Components.CurrentHealth, math.min(health + amount, maxHealth))
	isBossBarDirty = true
end

-- Whether a killing blow leaves it standing: an ambushing boss, or a creature whose kind keeps it up
-- (TCreatureHooks.Dying).
local function outlives(
	enemyEntity: jecs.Entity<any>,
	enemyData: TData.TEnemy,
	inflictorEntity: jecs.Entity<any>?
): boolean
	if EnemyWorld:has(enemyEntity, Tags.Ambush) then return true end
	if not enemyData.IsCreature or not creatureHooks then return false end
	return creatureHooks.Dying(enemyEntity, enemyData, inflictorEntity)
end

-- One blow on one body. `damage` is the server's figure, never the client's. Returns what landed, or nothing when
-- it did not (gone, immune).
function EnemiesService.Damage(
	inflictorEntity: jecs.Entity<any>?,
	enemyEntity: jecs.Entity<any>,
	damage: number
): number?
	if not EnemyWorld:contains(enemyEntity) then return nil end
	if EnemyWorld:has(enemyEntity, Components.Immunity) then return nil end
	if EnemyWorld:has(enemyEntity, Tags.Shielded) then
		hitShield(enemyEntity)
		return nil
	end
	local currentHealth = EnemyWorld:get(enemyEntity, Components.CurrentHealth)
	local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
	if not currentHealth or not enemyData then return nil end
	local reach = enemyData.HitReach
	if reach and isOutOfReach(inflictorEntity, enemyEntity, reach) then return nil end
	local shelter = shelterOf(inflictorEntity)
	if shelter and isWalledOff(shelter, enemyEntity) then return nil end

	local damageScale, bossScale, freshScale = scalesOf(inflictorEntity)
	damage *= damageScale * scaleOf(
		enemyEntity,
		enemyData,
		bossScale,
		freshScale,
		currentHealth,
		fromOf(inflictorEntity)
	)
	local taken = damage
	if enemyData.IsBoss then
		taken = bossTakes(enemyEntity, currentHealth, damage)
		creditBoss(inflictorEntity, enemyEntity, math.min(taken, currentHealth))
	end
	currentHealth -= taken
	if currentHealth <= 0 and outlives(enemyEntity, enemyData, inflictorEntity) then currentHealth = 1 end
	if currentHealth <= 0 then
		EnemiesService.Kill(inflictorEntity, enemyEntity, damage)
		return damage
	end

	EnemyWorld:set(enemyEntity, Components.CurrentHealth, currentHealth)
	stagger(enemyEntity, enemyData)
	if enemyData.Treasure or enemyData.IsProp then
		EnemiesService.OnEventHit:Fire(enemyEntity, inflictorEntity, false)
	end
	if enemyData.IsCreature and creatureHooks then
		creatureHooks.Hurt(enemyEntity, enemyData, inflictorEntity, damage)
	end
	-- A kind may have taken it out for what the blow did.
	if not EnemyWorld:contains(enemyEntity) then return damage end
	local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId) :: number
	table.clear(reusablePlayers)
	AOIService.GetSubscribedPlayersInto(instanceId, reusablePlayers)
	if #reusablePlayers > 0 then
		ServerNetworkEnemies.Damaged.FireList(reusablePlayers, getInflictorId(inflictorEntity), instanceId, damage)
	end

	return damage
end

-- The creatures a volley hurt and left standing, told to their kinds (BindCreatures) once it is through.
local hurtCreatures: { jecs.Entity<any> } = {}

local function tellHurt(inflictorEntity: jecs.Entity<any>?, damage: number)
	local hooks = creatureHooks
	local told = hurtCreatures
	hurtCreatures = {}
	if not hooks then return end
	for _, enemyEntity in told do
		if not EnemyWorld:contains(enemyEntity) then continue end
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if enemyData then hooks.Hurt(enemyEntity, enemyData, inflictorEntity, damage) end
	end
end

-- One figure on many bodies: one event for the survivors and one for the dead per player. A body whose blow is
-- multiplied (scaleOf) is left out into `scaled`, by its multiplier, unless `scaled` is nil (DamageMultiple gives each
-- multiplier its own figure). Returns how many of its kills pay (KillMultiple). `isTick`: a blow that staggers nothing.
local function damageBatch(
	inflictorEntity: jecs.Entity<any>?,
	enemyEntities: { jecs.Entity<any> },
	damage: number,
	scaled: { [number]: { jecs.Entity<any> } }?,
	bossScale: number,
	freshScale: number,
	isCrit: boolean,
	isTick: boolean
): number
	table.clear(reusableKilledEntities)
	table.clear(reusableDamagedIds)
	local shelter = shelterOf(inflictorEntity)
	local from = if scaled then fromOf(inflictorEntity) else nil

	for _, enemyEntity in enemyEntities do
		if not EnemyWorld:contains(enemyEntity) then continue end
		if shelter and isWalledOff(shelter, enemyEntity) then continue end
		if EnemyWorld:has(enemyEntity, Components.Immunity) then continue end
		if EnemyWorld:has(enemyEntity, Tags.Shielded) then
			hitShield(enemyEntity)
			continue
		end
		local currentHealth = EnemyWorld:get(enemyEntity, Components.CurrentHealth)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not currentHealth or not enemyData then continue end
		local reach = enemyData.HitReach
		if reach and isOutOfReach(inflictorEntity, enemyEntity, reach) then continue end
		local scale = if scaled then scaleOf(enemyEntity, enemyData, bossScale, freshScale, currentHealth, from) else 1
		if scale ~= 1 and scaled then
			local list = scaled[scale]
			if not list then
				list = table.remove(scaledListPool) or {}
				scaled[scale] = list
			end
			list[#list + 1] = enemyEntity
			continue
		end
		local taken = damage
		if enemyData.IsBoss then
			taken = bossTakes(enemyEntity, currentHealth, damage)
			creditBoss(inflictorEntity, enemyEntity, math.min(taken, currentHealth))
		end

		currentHealth -= taken
		if currentHealth <= 0 and outlives(enemyEntity, enemyData, inflictorEntity) then currentHealth = 1 end
		if currentHealth <= 0 then
			reusableKilledEntities[#reusableKilledEntities + 1] = enemyEntity
			continue
		end
		EnemyWorld:set(enemyEntity, Components.CurrentHealth, currentHealth)
		if not isTick then stagger(enemyEntity, enemyData) end
		if enemyData.Treasure or enemyData.IsProp then
			EnemiesService.OnEventHit:Fire(enemyEntity, inflictorEntity, false)
		end
		-- Told once the volley is through: a kind that deals a blow of its own in here would refill these lists.
		if enemyData.IsCreature and creatureHooks then hurtCreatures[#hurtCreatures + 1] = enemyEntity end
		reusableDamagedIds[#reusableDamagedIds + 1] = EnemyWorld:get(enemyEntity, Components.InstanceId) :: number
	end

	local killCount = if #reusableKilledEntities > 0
		then EnemiesService.KillMultiple(inflictorEntity, reusableKilledEntities, damage, isCrit)
		else 0
	if #reusableDamagedIds > 0 then
		AOIService.BuildSubscribedPerPlayerLists(reusableDamagedIds, reusablePerPlayer)
		local inflictorId = getInflictorId(inflictorEntity)
		for player, ids in reusablePerPlayer do
			ServerNetworkEnemies.DamagedMultiple.Fire(player, inflictorId, ids, damage, isCrit)
		end

		AOIService.ReleasePerPlayerLists(reusablePerPlayer)
	end

	if #hurtCreatures > 0 then tellHurt(inflictorEntity, damage) end

	return killCount
end

-- One blow on many bodies (a cleave, a blast, a turret's volley). One event for the survivors and one for the
-- dead per player, however many it caught; those whose blow is multiplied (scaleOf: in foam, a debuff, a boss) take
-- it times their multiplier as a volley of their own, one a multiplier, since a volley carries one figure. Returns how
-- many of its kills pay (a cursed body's never does, so the axe's heal counts only these). `isCrit`: a gun's crit
-- (WeaponService), already in `damage`, which the clients draw harder. `isTick`: damage over time (a poison puddle's),
-- which staggers nothing: a body standing in it a while would never land a blow.
function EnemiesService.DamageMultiple(
	inflictorEntity: jecs.Entity<any>?,
	enemyEntities: { jecs.Entity<any> },
	damage: number,
	isCrit: boolean?,
	isTick: boolean?
): number
	local damageScale, bossScale, freshScale = scalesOf(inflictorEntity)
	damage *= damageScale
	local crit = isCrit == true
	local tick = isTick == true
	scaledDepth += 1
	local scaled = scaledByDepth[scaledDepth]
	if not scaled then
		scaled = {}
		scaledByDepth[scaledDepth] = scaled
	end

	local killCount = damageBatch(inflictorEntity, enemyEntities, damage, scaled, bossScale, freshScale, crit, tick)
	for scale, list in scaled do
		killCount += damageBatch(inflictorEntity, list, damage * scale, nil, bossScale, freshScale, crit, tick)
		table.clear(list)
		table.insert(scaledListPool, list)
	end
	table.clear(scaled)
	scaledDepth -= 1

	return killCount
end

-- The boss bar is the round's, so it goes to everybody whether or not the body is in view, with the two biggest parts.
local function sendBossBar()
	for _, dataId, health, maxHealth in BossQuery do
		local first: Player?, second: Player? = nil, nil
		local firstDamage, secondDamage = 0, 0
		for player, damage in bossDamage do
			if damage > firstDamage then
				second, secondDamage = first, firstDamage
				first, firstDamage = player, damage
			elseif damage > secondDamage then
				second, secondDamage = player, damage
			end
		end

		ServerNetworkEnemies.BossHealth.FireAll(
			dataId,
			math.max(health, 0),
			maxHealth,
			if first then first.UserId else 0,
			firstDamage,
			if second then second.UserId else 0,
			secondDamage
		)
		return
	end

	ServerNetworkEnemies.BossHealth.FireAll(0, 0, 0, 0, 0, 0, 0)
end

-- Whether a blast that kills everything only wounds this body: a giant of the great pool, by GIANT_NUKE_SHARE of what he has, or
-- something of his.
local function isGiants(enemyEntity: jecs.Entity<any>): boolean
	local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
	return enemyData ~= nil and enemyData.IsFixed == true
end

-- What a revive's blast leaves standing: a boss, and what is no monster of the crowd (a prop, a treasure body).
local function isSpared(enemyEntity: jecs.Entity<any>): boolean
	if EnemyWorld:has(enemyEntity, Tags.Boss) then return true end
	local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
	return enemyData ~= nil and (enemyData.IsProp == true or enemyData.Treasure ~= nil)
end

-- One step of a blast: every body its front has passed (flat distance, so a deck over the blast goes with the floor
-- under it) in one volley. A nuke's blow is worth an overkill on the toughest of them; a revive's only kills, so its
-- bodies are thrown whole. True once it has run its course.
local function stepFront(front: TFront): boolean
	local elapsed = TimeCore.GameClock - front.StartedAt
	local isOver = elapsed >= front.Seconds
	local reach = elapsed * front.Speed
	local reachSq = reach * reach
	local origin = front.Origin
	local isRevive = front.IsRevive
	local count = 0
	local toughestMaxHealth = 0
	local isMore = false

	table.clear(reusableToRemove)
	for enemyEntity, position, maxHealth in FrontQuery do
		if not isOver then
			local offset = position - origin
			if offset.x * offset.x + offset.z * offset.z > reachSq then continue end
		end
		if isRevive and isSpared(enemyEntity) then continue end
		if isGiants(enemyEntity) then
			reusableGiants[#reusableGiants + 1] = enemyEntity
			continue
		end
		-- The rest on the next step: what is left past its reach, or behind a long one, never goes in one frame.
		if count >= FRONT_KILLS_A_STEP then
			isMore = true
			break
		end
		count += 1
		reusableToRemove[count] = enemyEntity
		toughestMaxHealth = math.max(toughestMaxHealth, maxHealth)
	end

	if count > 0 then
		local damage = if isRevive then toughestMaxHealth else toughestMaxHealth * OVERKILL_DAMAGE_RATIO
		EnemiesService.KillMultiple(front.Inflictor, reusableToRemove, damage)
	end
	table.clear(reusableToRemove)
	-- Past the query: a wound writes what it reads. Each once a blast.
	for _, enemyEntity in reusableGiants do
		if front.Wounded[enemyEntity] then continue end
		front.Wounded[enemyEntity] = true
		if not EnemyWorld:has(enemyEntity, Tags.Boss) then continue end
		EnemiesService.Wound(
			front.Inflictor,
			enemyEntity,
			(EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) * GIANT_NUKE_SHARE
		)
	end
	table.clear(reusableGiants)

	return isOver and not isMore
end

-- One boss a lucky dap's front has reached. An ambushing one never dies, by this neither: it is sent off as by any blow.
local function dapBoss(front: TFront, dap: TDapFront, enemyEntity: jecs.Entity<any>)
	local health = EnemyWorld:get(enemyEntity, Components.CurrentHealth)
	local maxHealth = EnemyWorld:get(enemyEntity, Components.MaxHealth)
	local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
	if not health or not maxHealth or not instanceId then return end
	local taken = health
	-- A giant stands in his pool to the waist: nothing throws him out of it, so a mega takes twice a super's.
	local isRooted = isGiants(enemyEntity)
	if not dap.IsMega or isRooted then
		taken = math.min(maxHealth * EmotesCore.BOSS_SHARE * (if dap.IsMega then 2 else 1), health)
		-- Past the phase it is held above, never past the one after: a quarter is as far apart as they stand.
		local stop = EnemyWorld:get(enemyEntity, Components.HealthStop)
		if stop then taken = math.min(taken, math.max(health - (stop - maxHealth * EmotesCore.BOSS_SHARE), 0)) end
	end
	local second = dap.Second
	if second and not World:contains(second) then second = nil end
	creditBoss(front.Inflictor, enemyEntity, if second then taken / 2 else taken)
	if second then creditBoss(second, enemyEntity, taken / 2) end

	if taken >= health and not EnemyWorld:has(enemyEntity, Tags.Ambush) then
		isLaunching = dap.IsMega and not isRooted
		EnemiesService.Kill(front.Inflictor, enemyEntity, maxHealth)
		isLaunching = false
		return
	end
	EnemyWorld:set(enemyEntity, Components.CurrentHealth, math.max(health - taken, 1))
	isBossBarDirty = true
	table.clear(reusablePlayers)
	AOIService.GetSubscribedPlayersInto(instanceId, reusablePlayers)
	if #reusablePlayers > 0 then
		ServerNetworkEnemies.Damaged.FireList(reusablePlayers, getInflictorId(front.Inflictor), instanceId, taken)
	end
end

local reusableBosses: { jecs.Entity<any> } = {}

local function stepDap(front: TFront, dap: TDapFront)
	local elapsed = TimeCore.GameClock - front.StartedAt
	local reach = elapsed * front.Speed
	table.clear(reusableBosses)
	for enemyEntity, position in FrontQuery do
		if dap.Struck[enemyEntity] or not EnemyWorld:has(enemyEntity, Tags.Boss) then continue end
		local offset = position - front.Origin
		if elapsed < front.Seconds and offset.x * offset.x + offset.z * offset.z > reach * reach then continue end
		table.insert(reusableBosses, enemyEntity)
	end
	for _, enemyEntity in reusableBosses do
		dap.Struck[enemyEntity] = true
		dapBoss(front, dap, enemyEntity)
	end
end

local function stepFronts()
	for index = #fronts, 1, -1 do
		local front = fronts[index]
		if front.Dap then stepDap(front, front.Dap) end
		if stepFront(front) and fronts[index] == front then table.remove(fronts, index) end
	end
end

-- The boss bar goes out only as it changes: a friend coming into a boss fight is sent it on the next tick.
EnemiesService.OnPlayerConnected = function()
	isBossBarDirty = true
end :: TPlayerEvents.OnPlayerConnected

EnemiesService.OnPlayerDisconnected = function(player: Player)
	bossDamage[player] = nil
	bossHealing[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

-- A live lever to shed load (Enemies.MaxAlive in MainConfig.json). It can only lower the cap: EnemiesCore.MAX_ALIVE is
-- a ceiling the clients are built for, not a default. Bodies already alive stay; spawns wait until the count drops.
ConfigsCore.Observe(EConfigKeys.Enemies, function(config)
	local maxAlive = if type(config) == "table" then tonumber(config.MaxAlive) else nil
	EnemiesService.MAX_ALIVE = if maxAlive
		then math.clamp(math.floor(maxAlive), 0, EnemiesCore.MAX_ALIVE)
		else EnemiesCore.MAX_ALIVE
end)

RunService.Heartbeat:Connect(function(dt: number)
	if TimeCore.IsPaused then return end

	-- Game time, not enemy time: a freeze must not trap fresh bodies in their immunity.
	local gameDt = TimeCore.GetDeltaTime(dt)
	for enemyEntity, immunity in EnemiesImmuneQuery do
		immunity -= gameDt
		if immunity <= 0 then
			EnemyWorld:remove(enemyEntity, Components.Immunity)
		else
			EnemyWorld:set(enemyEntity, Components.Immunity, immunity)
		end
	end

	stepFronts()

	aoiAccumulator += dt
	if aoiAccumulator >= AOI_TICK_SECONDS then
		aoiAccumulator = 0
		AOIService.Tick(onNewlySubscribed)
	end

	bossBarAccumulator += dt
	if isBossBarDirty and bossBarAccumulator >= BOSS_BAR_SECONDS then
		bossBarAccumulator = 0
		isBossBarDirty = false
		sendBossBar()
	end
end)

return Ignis.Register(EnemiesService)
