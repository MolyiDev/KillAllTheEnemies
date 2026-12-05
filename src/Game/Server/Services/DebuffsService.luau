-- The debuffs on the bodies (TData.TDebuff, DebuffsCore): a hit with marks (a weapon's own, or what its holder's pieces
-- lay on its kind: PassivesCore.Shape) lays them (Mark), and they are dealt on the enemy clock from here: a burn's and a
-- poison's ticks one DamageMultiple a caster and figure, a curse's and a chill's extra damage taken through
-- Components.Vulnerable (EnemiesService multiplies every blow by it), a full shock's strike, an execute, a chilled
-- body's shatter. Each debuff is credited to whoever laid it. The bodies' subscribers are told each debuff laid
-- (Enemies.Debuffed) for its tint, and each strike and shatter (Enemies.DebuffBurst).
--
-- A strike, a shatter and a tick carry no marks, so no debuff ever sets off another: a chain is one deep.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local AOIService = require(script.Parent.AOIService)
local EnemiesService = require(script.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local DebuffsCore = require(ReplicatedStorage.GlobalShared.Core.DebuffsCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkEnemies = Network.Server.Enemies

local Tune = DebuffsCore.Tune
local IDS = DebuffsCore.IDS
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

type TEntity = jecs.Entity<any>

-- What is on one body. Each debuff keeps who laid it last, to credit its damage and kills.
type TState = {
	BurnDps: number,
	BurnUntil: number,
	BurnCaster: TEntity?,
	PoisonStacks: number,
	PoisonShare: number,
	PoisonUntil: number,
	PoisonCaster: TEntity?,
	Chill: number,
	ChillUntil: number,
	BrittleUntil: number,
	RespiteUntil: number,
	ChillCaster: TEntity?,
	Shock: number,
	ShockStored: number,
	ShockUntil: number,
	Curse: number,
	CurseUntil: number,
	-- What Components.Vulnerable was last set to (1 for none).
	Vulnerable: number,
}

local STATE_STUB: TState = table.freeze({
	BurnDps = 0,
	BurnUntil = 0,
	BurnCaster = nil,
	PoisonStacks = 0,
	PoisonShare = 0,
	PoisonUntil = 0,
	PoisonCaster = nil,
	Chill = 0,
	ChillUntil = 0,
	BrittleUntil = 0,
	RespiteUntil = 0,
	ChillCaster = nil,
	Shock = 0,
	ShockStored = 0,
	ShockUntil = 0,
	Curse = 0,
	CurseUntil = 0,
	Vulnerable = 1,
}) :: any

-- A full shock or a shatter, dealt on the next step (never inside the blow or the kill that set it off).
type TBurst = {
	Debuff: TData.TDebuff,
	Caster: TEntity?,
	From: TEntity?,
	FromId: number,
	At: vector,
	Damage: number,
	Radius: number,
	Most: number,
}

local DebuffsService = {}

local states: { [TEntity]: TState } = {}
local bursts: { TBurst } = {}
-- The list bursts are dealt from while new ones queue on the other (swapped each step that has any).
local dealing: { TBurst } = {}
local nextTickAt = 0

-- Scratch: the bodies a mark was laid on, those a hit leaves to execute and who, a burst's candidates and targets, a
-- tick's groups (caster, then figure, to the bodies) and the instance ids told.
local laid: { TEntity } = {}
local toExecute: { TEntity } = {}
local executeCasters: { TEntity? } = {}
local one: { TEntity } = table.create(1)
local candidates: { TEntity } = {}
local candidateDistances: { [TEntity]: number } = {}
local targets: { TEntity } = {}
local ids: { number } = {}
local perPlayer: { [Player]: { number } } = {}
local groups: { [TEntity]: { [number]: { TEntity } } } = {}
local listPool: { { TEntity } } = {}

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

local function stateOf(enemyEntity: TEntity): TState
	local state = states[enemyEntity]
	if not state then
		state = table.clone(STATE_STUB)
		states[enemyEntity] = state
	end
	return state
end

-- Sets Components.Vulnerable from the body's curse and its chill, when it changed.
local function setVulnerable(enemyEntity: TEntity, state: TState, now: number)
	local vulnerable = DebuffsCore.Vulnerable(state.Curse, now < state.BrittleUntil)
	if vulnerable == state.Vulnerable then return end
	state.Vulnerable = vulnerable
	if vulnerable == 1 then
		EnemyWorld:remove(enemyEntity, Components.Vulnerable)
	else
		EnemyWorld:set(enemyEntity, Components.Vulnerable, vulnerable)
	end
end

-- Tells the subscribers of `enemyEntities` that `debuff` is on them for `seconds` more.
local function tell(debuff: TData.TDebuff, enemyEntities: { TEntity }, seconds: number)
	table.clear(ids)
	for _, enemyEntity in enemyEntities do
		local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
		if instanceId then ids[#ids + 1] = instanceId end
	end
	if #ids == 0 then return end

	AOIService.BuildSubscribedPerPlayerLists(ids, perPlayer)
	for player, list in perPlayer do
		ServerNetworkEnemies.Debuffed.Fire(player, list, IDS[debuff], seconds)
	end
	AOIService.ReleasePerPlayerLists(perPlayer)
end

-- Lays `mark` from `caster` on `enemyEntity` hit for `blow`. Returns whether it was laid.
local function lay(
	caster: TEntity,
	mark: TData.TDebuffMark,
	enemyEntity: TEntity,
	enemyData: TData.TEnemy,
	blow: number,
	seconds: number,
	now: number
): boolean
	local debuff = mark.Debuff
	if debuff == "Execute" then
		if enemyData.IsBoss then return false end
		local health = EnemyWorld:get(enemyEntity, Components.CurrentHealth)
		local maxHealth = EnemyWorld:get(enemyEntity, Components.MaxHealth)
		if not health or not maxHealth or health > maxHealth * mark.Strength then return false end
		toExecute[#toExecute + 1] = enemyEntity
		executeCasters[#toExecute] = caster
		return true
	end

	local state = stateOf(enemyEntity)
	if debuff == "Burn" then
		local dps = blow * mark.Strength
		if now >= state.BurnUntil or dps >= state.BurnDps then
			state.BurnDps = dps
			state.BurnCaster = caster
		end
		state.BurnUntil = math.max(state.BurnUntil, now + seconds)
	elseif debuff == "Poison" then
		if now >= state.PoisonUntil then state.PoisonStacks = 0 end
		state.PoisonStacks = math.min(state.PoisonStacks + 1, Tune.POISON_MAX_STACKS)
		state.PoisonShare = math.max(if now >= state.PoisonUntil then 0 else state.PoisonShare, mark.Strength)
		state.PoisonUntil = now + seconds
		state.PoisonCaster = caster
	elseif debuff == "Chill" then
		if enemyData.IsBoss or now < state.RespiteUntil then return false end
		state.Chill = (if now >= state.ChillUntil then 0 else state.Chill) + mark.Strength
		state.ChillUntil = now + seconds
		state.ChillCaster = caster
		one[1] = enemyEntity
		if state.Chill < 1 then
			EnemyMovementService.Slow(one, DebuffsCore.ChillSlow(state.Chill), seconds)
			return true
		end
		state.Chill = 0
		state.ChillUntil = 0
		state.BrittleUntil = now + Tune.BRITTLE_SECONDS
		state.RespiteUntil = state.BrittleUntil + Tune.CHILL_RESPITE
		setVulnerable(enemyEntity, state, now)
	elseif debuff == "Shock" then
		if now >= state.ShockUntil then
			state.Shock = 0
			state.ShockStored = 0
		end
		state.Shock += mark.Strength
		state.ShockStored += blow
		state.ShockUntil = now + seconds
		if state.Shock >= 1 then
			local position = EnemyWorld:get(enemyEntity, Components.Position)
			if position then
				table.insert(bursts, {
					Debuff = "Shock",
					Caster = caster,
					From = enemyEntity,
					FromId = EnemyWorld:get(enemyEntity, Components.InstanceId) or 0,
					At = position,
					Damage = state.ShockStored * Tune.SHOCK_SHARE,
					Radius = Tune.SHOCK_RADIUS,
					Most = Tune.SHOCK_MOST,
				})
			end
			state.Shock = 0
			state.ShockStored = 0
		end
	elseif debuff == "Curse" then
		if now >= state.CurseUntil then state.Curse = 0 end
		state.Curse = math.min(state.Curse + math.max(math.floor(mark.Strength + 0.5), 1), Tune.CURSE_MAX_STACKS)
		state.CurseUntil = now + seconds
		setVulnerable(enemyEntity, state, now)
	end

	return true
end

-- Lays `marks` from `caster` on `enemyEntities`, hit for `blow` each and lasting `duration` times their time, the dead
-- passed over; then executes what an Execute mark left under its share.
local function layAll(
	caster: TEntity,
	marks: { TData.TDebuffMark },
	enemyEntities: { TEntity },
	blow: number,
	duration: number
)
	local now = TimeCore.EnemyClock
	for _, mark in marks do
		local seconds = DebuffsCore.Seconds(mark) * duration
		table.clear(laid)
		for _, enemyEntity in enemyEntities do
			if not EnemyWorld:contains(enemyEntity) then continue end
			local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
			if enemyData and lay(caster, mark, enemyEntity, enemyData, blow, seconds, now) then
				laid[#laid + 1] = enemyEntity
			end
		end
		if #laid > 0 and mark.Debuff ~= "Execute" then tell(mark.Debuff, laid, seconds) end
	end

	-- Each executed in its layer's name.
	for index, enemyEntity in toExecute do
		one[1] = enemyEntity
		local health = if EnemyWorld:contains(enemyEntity)
			then EnemyWorld:get(enemyEntity, Components.CurrentHealth)
			else nil
		if health then EnemiesService.KillMultiple(executeCasters[index], one, health) end
	end
	table.clear(toExecute)
	table.clear(executeCasters)
end

-- Lays the marks of `gun` (as its holder holds it: PassivesCore.Shape, its Duration passive on their time) from
-- `caster` on `enemyEntities`, hit for `blow` each: called after the blow is dealt. A gun with no marks lays nothing.
function DebuffsService.Mark(caster: TEntity, gun: TData.TGun, enemyEntities: { TEntity }, blow: number)
	local marks = gun.Marks
	if not marks then return end
	layAll(caster, marks, enemyEntities, blow, PassivesCore.Duration(gun))
end

-- Lays one debuff from the console (`debuff`): `mark` on `enemyEntities`, as a blow of `blow` would.
function DebuffsService.Lay(caster: TEntity, mark: TData.TDebuffMark, enemyEntities: { TEntity }, blow: number)
	layAll(caster, { mark }, enemyEntities, blow, 1)
end

-- Keeps a curse of at least `stacks` on `enemyEntities` for `seconds` more (a mark held on a body: the Lich's Doom, a
-- Doomsday's line). Set, never added to, so a mark held look after look does not climb; it takes nothing off a curse
-- a weapon stacked higher.
function DebuffsService.HoldCurse(enemyEntities: { TEntity }, stacks: number, seconds: number)
	local now = TimeCore.EnemyClock
	table.clear(laid)
	for _, enemyEntity in enemyEntities do
		if not EnemyWorld:contains(enemyEntity) then continue end
		local state = stateOf(enemyEntity)
		if now >= state.CurseUntil then state.Curse = 0 end
		state.Curse = math.max(state.Curse, math.min(stacks, Tune.CURSE_MAX_STACKS))
		state.CurseUntil = math.max(state.CurseUntil, now + seconds)
		setVulnerable(enemyEntity, state, now)
		laid[#laid + 1] = enemyEntity
	end

	if #laid > 0 then tell("Curse", laid, seconds) end
end

-- A full shock or a shatter: the nearest bodies round where it went off (never the body it went from) take its damage.
local function deal(burst: TBurst)
	local at = burst.At
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.x, at.z, burst.Radius, collect)
	table.clear(targets)
	for _, enemyEntity in candidates do
		if enemyEntity == burst.From then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local offset = position - at
		candidateDistances[enemyEntity] = offset.x * offset.x + offset.z * offset.z
		targets[#targets + 1] = enemyEntity
	end
	table.sort(targets, function(a: TEntity, b: TEntity): boolean
		return candidateDistances[a] < candidateDistances[b]
	end)
	for index = #targets, burst.Most + 1, -1 do
		targets[index] = nil
	end
	table.clear(candidateDistances)
	if #targets == 0 then return end

	table.clear(ids)
	for _, enemyEntity in targets do
		ids[#ids + 1] = EnemyWorld:get(enemyEntity, Components.InstanceId) or 0
	end
	-- Told before the damage, so a body it kills is still known to the clients drawing it; each subscriber hears the
	-- whole burst, the bodies it does not hold left for it to pass over.
	local debuffId = IDS[burst.Debuff]
	AOIService.BuildSubscribedPerPlayerLists(ids, perPlayer)
	for player in perPlayer do
		ServerNetworkEnemies.DebuffBurst.Fire(player, debuffId, burst.FromId, ids)
	end
	AOIService.ReleasePerPlayerLists(perPlayer)
	EnemiesService.DamageMultiple(burst.Caster, targets, burst.Damage)
end

-- Adds `enemyEntity` to `caster`'s group for `figure` this tick.
local function group(caster: TEntity?, figure: number, enemyEntity: TEntity)
	if not caster or figure <= 0 then return end
	local byFigure = groups[caster]
	if not byFigure then
		byFigure = {}
		groups[caster] = byFigure
	end
	local list = byFigure[figure]
	if not list then
		list = table.remove(listPool) or {}
		byFigure[figure] = list
	end
	list[#list + 1] = enemyEntity
end

-- One tick: each burning and poisoned body's damage, and every debuff run out let go.
local function tick(now: number)
	-- A body gone is out of `states` already (OnEnemyRemoving).
	for enemyEntity, state in states do
		if now < state.BurnUntil then group(state.BurnCaster, state.BurnDps * Tune.TICK, enemyEntity) end
		if now < state.PoisonUntil then
			local maxHealth = EnemyWorld:get(enemyEntity, Components.MaxHealth) or 0
			local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
			local share = if enemyData and enemyData.IsBoss then Tune.POISON_BOSS_SHARE else 1
			local figure = state.PoisonShare * state.PoisonStacks * maxHealth * share * Tune.TICK
			group(state.PoisonCaster, figure, enemyEntity)
		end
		if now >= state.CurseUntil then state.Curse = 0 end
		setVulnerable(enemyEntity, state, now)
	end

	for caster, byFigure in groups do
		for figure, list in byFigure do
			EnemiesService.DamageMultiple(caster, list, figure, false, true)
			table.clear(list)
			table.insert(listPool, list)
		end
		table.clear(byFigure)
	end
	table.clear(groups)
end

-- A body chilled through and killed shatters, on the next step.
EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: TEntity, isKilled: boolean?)
	local state = states[enemyEntity]
	if not state then return end
	states[enemyEntity] = nil
	if not isKilled or TimeCore.EnemyClock >= state.BrittleUntil then return end
	local position = EnemyWorld:get(enemyEntity, Components.Position)
	local maxHealth = EnemyWorld:get(enemyEntity, Components.MaxHealth)
	if not position or not maxHealth then return end
	table.insert(bursts, {
		Debuff = "Chill",
		Caster = state.ChillCaster,
		From = enemyEntity,
		FromId = EnemyWorld:get(enemyEntity, Components.InstanceId) or 0,
		At = position,
		Damage = maxHealth * Tune.SHATTER_SHARE,
		Radius = Tune.SHATTER_RADIUS,
		Most = Tune.SHATTER_MOST,
	})
end)

RunService.Heartbeat:Connect(function()
	if TimeCore.IsPaused then return end
	local now = TimeCore.EnemyClock

	-- Taken off the list first: a burst's kills can queue a shatter of their own for the next step.
	if #bursts > 0 then
		bursts, dealing = dealing, bursts
		for _, burst in dealing do
			deal(burst)
		end
		table.clear(dealing)
	end

	-- A new run starts the clock again, far under the last tick's.
	if now < nextTickAt and nextTickAt - now <= Tune.TICK then return end
	nextTickAt = now + Tune.TICK
	tick(now)
end)

return Ignis.Register(DebuffsService)
