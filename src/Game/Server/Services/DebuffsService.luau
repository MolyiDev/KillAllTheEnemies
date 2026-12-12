-- The debuffs on the bodies (TData.TDebuff, DebuffsCore): a hit with marks (a weapon's own, or what its holder's pieces
-- lay on its kind: PassivesCore.Shape) lays them (Mark), and they are dealt on the enemy clock from here: a burn's and a
-- poison's ticks one DamageMultiple a caster and figure, a curse's and a chill's extra damage taken through
-- Components.Vulnerable (EnemiesService multiplies every blow by it), a full shock's strike, an execute, a chilled
-- body's shatter. Each debuff is credited to whoever laid it. The bodies' subscribers are told each debuff laid
-- (Enemies.Debuffed) for its tint, and each strike, shatter and fire caught or passed on (Enemies.DebuffBurst).
--
-- A strike, a shatter and a tick carry no marks, so no debuff ever sets off another: a chain is one deep. A fire that
-- travels (a Burn's Catch and Spread) is the same fire on another body, its time never renewed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local AOIService = require(script.Parent.AOIService)
local EnemiesService = require(script.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local passives = require(script.Parent.Parent.Utils.passives)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local DebuffsCore = require(ReplicatedStorage.GlobalShared.Core.DebuffsCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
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
	-- The burning fire's reach (TDebuffMark.Catch, Spread), 0 for a fire that stays on its body.
	BurnCatch: number,
	BurnSpread: number,
	PoisonStacks: number,
	PoisonShare: number,
	PoisonUntil: number,
	PoisonCaster: TEntity?,
	-- The enemy clock this poison was first laid at (kept while it is kept up): how long it has stood (PoisonRamp).
	PoisonSince: number,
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
	BurnCatch = 0,
	BurnSpread = 0,
	PoisonStacks = 0,
	PoisonShare = 0,
	PoisonUntil = 0,
	PoisonCaster = nil,
	PoisonSince = 0,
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

-- A full shock, a shatter or a fire passed on, dealt on the next step (never inside the blow or the kill that set it
-- off). A fire passed on is `Fire`, the state of the body that died burning: its damage, caster, reach and time left.
type TBurst = {
	Debuff: TData.TDebuff,
	Caster: TEntity?,
	From: TEntity?,
	FromId: number,
	At: vector,
	Damage: number,
	Radius: number,
	Most: number,
	Fire: TState?,
}

local DebuffsService = {}

-- (caster, debuff, enemyEntities, blow) A debuff was laid on these bodies (alive, each laid on) as a blow of `blow`
-- would, whoever laid it and however (a weapon's marks, the console, a relic's). The list is reused: copy what is
-- kept, and laying again inside a listener empties it.
DebuffsService.OnLaid = Signal.new()
-- (at, caster of its fire or nil, the fire's damage a second, caster of its poison or nil, the poison's share) A body
-- died burning or poisoned (a Flea Jar's). Fired as it is removed: whatever answers it is dealt on a later step.
DebuffsService.OnAfflictedDied = Signal.new()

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
-- A chill's bodies by the level each is told at (tellChill).
local chillLevels: { [number]: { TEntity } } = {}
-- What each caster's poison is grown by at its longest this tick (PoisonRamp), so a crowd asks once a caster.
local rampOf: { [TEntity]: number } = {}
-- A tick's catches, gathered over the states and laid after them (laying adds to `states`): from, then the caught.
local catchFrom: { TEntity } = {}
local catchTo: { TEntity } = {}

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

-- Tells the subscribers of `enemyEntities` that `debuff` is on them at `level` (DebuffsCore.ChillLevel) for `seconds`
-- more.
local function tell(debuff: TData.TDebuff, enemyEntities: { TEntity }, seconds: number, level: number?)
	table.clear(ids)
	for _, enemyEntity in enemyEntities do
		local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
		if instanceId then ids[#ids + 1] = instanceId end
	end
	if #ids == 0 then return end

	AOIService.BuildSubscribedPerPlayerLists(ids, perPlayer)
	for player, list in perPlayer do
		ServerNetworkEnemies.Debuffed.Fire(player, list, IDS[debuff], level or 0, seconds)
	end
	AOIService.ReleasePerPlayerLists(perPlayer)
end

-- Tells a chill laid on `enemyEntities` a level at a time, so a client draws each as far frozen as it is: a body
-- chilled through is told brittle for as long as it is.
local function tellChill(enemyEntities: { TEntity }, seconds: number, now: number)
	for _, enemyEntity in enemyEntities do
		local state = states[enemyEntity]
		if not state then continue end
		local level = if now < state.BrittleUntil then DebuffsCore.THROUGH else DebuffsCore.ChillLevel(state.Chill)
		local list = chillLevels[level]
		if not list then
			list = {}
			chillLevels[level] = list
		end
		list[#list + 1] = enemyEntity
	end

	for level, list in chillLevels do
		tell("Chill", list, if level == DebuffsCore.THROUGH then Tune.BRITTLE_SECONDS else seconds, level)
		table.clear(list)
	end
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
		local isOut = now >= state.BurnUntil
		if isOut or dps >= state.BurnDps then
			state.BurnDps = dps
			state.BurnCaster = caster
		end
		state.BurnCatch = math.max(if isOut then 0 else state.BurnCatch, mark.Catch or 0)
		state.BurnSpread = math.max(if isOut then 0 else state.BurnSpread, mark.Spread or 0)
		state.BurnUntil = math.max(state.BurnUntil, now + seconds)
	elseif debuff == "Poison" then
		if now >= state.PoisonUntil then
			state.PoisonStacks = 0
			state.PoisonSince = now
		end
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
		-- Frozen through it walks its slowest while it is brittle.
		EnemyMovementService.Slow(one, DebuffsCore.ChillSlow(1), Tune.BRITTLE_SECONDS)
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
		if #laid == 0 or mark.Debuff == "Execute" then continue end
		if mark.Debuff == "Chill" then
			tellChill(laid, seconds, now)
		else
			tell(mark.Debuff, laid, seconds)
		end
		DebuffsService.OnLaid:Fire(caster, mark.Debuff, laid, blow)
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

-- Lights a travelling fire (a Burn mark with a Spread) of `gun` on `enemyEntities` BEFORE its blow of `blow`, unseen:
-- a body the blow kills then dies burning and passes it on (OnEnemyRemoving). Mark after the blow lays it again, the
-- same fire, and tells it.
function DebuffsService.Prime(caster: TEntity, gun: TData.TGun, enemyEntities: { TEntity }, blow: number)
	local marks = gun.Marks
	if not marks then return end
	local now = TimeCore.EnemyClock
	for _, mark in marks do
		if mark.Debuff ~= "Burn" or not mark.Spread then continue end
		local seconds = DebuffsCore.Seconds(mark) * PassivesCore.Duration(gun)
		for _, enemyEntity in enemyEntities do
			local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
			if enemyData then lay(caster, mark, enemyEntity, enemyData, blow, seconds, now) end
		end
	end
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

-- Whether `enemyEntity` burns now.
local function isBurning(enemyEntity: TEntity, now: number): boolean
	local state = states[enemyEntity]
	return state ~= nil and now < state.BurnUntil
end

-- `enemyEntity` catches the fire burning in `fire` (a burning body's state, or a dead one's its burst kept): the same
-- fire, its damage, caster, reach and the time it has left.
local function catchFire(enemyEntity: TEntity, fire: TState)
	local state = stateOf(enemyEntity)
	state.BurnDps = fire.BurnDps
	state.BurnCaster = fire.BurnCaster
	state.BurnUntil = fire.BurnUntil
	state.BurnCatch = fire.BurnCatch
	state.BurnSpread = fire.BurnSpread
end

-- Tells `fromId`'s fire caught or passed on to `targets` (their ids in `ids`): the leap drawn, and their tint.
local function tellFire(fromId: number, untilAt: number, now: number)
	AOIService.BuildSubscribedPerPlayerLists(ids, perPlayer)
	for player, list in perPlayer do
		ServerNetworkEnemies.DebuffBurst.Fire(player, IDS.Burn, fromId, list)
		ServerNetworkEnemies.Debuffed.Fire(player, list, IDS.Burn, 0, untilAt - now)
	end
	AOIService.ReleasePerPlayerLists(perPlayer)
end

-- A fire passed on from a body that died burning: the nearest body within its Spread that is not burning catches it,
-- with the time it has left.
local function pass(burst: TBurst)
	local now = TimeCore.EnemyClock
	local fire = burst.Fire
	if not fire or now >= fire.BurnUntil then return end
	local at = burst.At
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.x, at.z, burst.Radius, collect)
	local nearest, best = nil, burst.Radius * burst.Radius
	for _, enemyEntity in candidates do
		if enemyEntity == burst.From or isBurning(enemyEntity, now) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local offset = position - at
		local distanceSq = offset.x * offset.x + offset.z * offset.z
		if distanceSq <= best then
			nearest, best = enemyEntity, distanceSq
		end
	end
	if not nearest then return end

	catchFire(nearest, fire)
	table.clear(ids)
	ids[1] = EnemyWorld:get(nearest, Components.InstanceId) or 0
	tellFire(burst.FromId, fire.BurnUntil, now)
end

-- Each burning body with a Catch sets alight the bodies that close to it that are not burning (gathered first: laying
-- adds to `states`), told a burning body at a time.
local function catchFires(now: number)
	table.clear(catchFrom)
	table.clear(catchTo)
	for enemyEntity, state in states do
		if state.BurnCatch <= 0 or now >= state.BurnUntil then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local reach = state.BurnCatch
		table.clear(candidates)
		EnemiesSpatialHash:QueryRadiusAsPoints(position.x, position.z, reach, collect)
		for _, other in candidates do
			if other == enemyEntity or isBurning(other, now) then continue end
			local feet = EnemyWorld:get(other, Components.Position)
			if not feet then continue end
			local offset = feet - position
			if offset.x * offset.x + offset.z * offset.z > reach * reach then continue end
			catchFrom[#catchFrom + 1] = enemyEntity
			catchTo[#catchTo + 1] = other
		end
	end
	if #catchTo == 0 then return end

	-- Each burning body's catches are side by side in the lists: laid and told a body at a time.
	local index = 1
	while index <= #catchTo do
		local from = catchFrom[index]
		local fire = states[from]
		table.clear(ids)
		while index <= #catchTo and catchFrom[index] == from do
			local other = catchTo[index]
			-- Caught by an earlier body this tick: one fire a body.
			if not isBurning(other, now) then
				catchFire(other, fire)
				ids[#ids + 1] = EnemyWorld:get(other, Components.InstanceId) or 0
			end
			index += 1
		end
		if #ids > 0 then tellFire(EnemyWorld:get(from, Components.InstanceId) or 0, fire.BurnUntil, now) end
	end
end

-- A full shock or a shatter: the nearest bodies round where it went off (never the body it went from) take its damage.
local function deal(burst: TBurst)
	if burst.Debuff == "Burn" then
		pass(burst)
		return
	end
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

-- What `caster`'s PoisonRamp passive grows a poison to at its longest (1 for none), asked once a tick.
local function rampFor(caster: TEntity): number
	local known = rampOf[caster]
	if known then return known end
	local player = getPlayerFromCharacterEntity(caster)
	local ramp = 1 + (if player then passives.Get(player, "PoisonRamp") else 0)
	rampOf[caster] = ramp
	return ramp
end

-- One tick: each burning and poisoned body's damage, and every debuff run out let go.
local function tick(now: number)
	catchFires(now)
	table.clear(rampOf)
	-- A body gone is out of `states` already (OnEnemyRemoving).
	for enemyEntity, state in states do
		if now < state.BurnUntil then group(state.BurnCaster, state.BurnDps * Tune.TICK, enemyEntity) end
		if now < state.PoisonUntil then
			local maxHealth = EnemyWorld:get(enemyEntity, Components.MaxHealth) or 0
			local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
			local share = if enemyData and enemyData.IsBoss then Tune.POISON_BOSS_SHARE else 1
			local figure = state.PoisonShare * state.PoisonStacks * maxHealth * share * Tune.TICK
			local caster = state.PoisonCaster
			local ramp = if caster then rampFor(caster) else 1
			if ramp ~= 1 then
				local grown = math.min((now - state.PoisonSince) / Tune.POISON_RAMP_SECONDS, 1)
				-- A few steps, so a crowd's figures still share a volley each.
				figure *= 1 + (ramp - 1) * math.floor(grown * 4) / 4
			end
			group(caster, figure, enemyEntity)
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

-- A body chilled through and killed shatters, and one killed burning with a Spread passes its fire on, on the next step.
EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: TEntity, isKilled: boolean?)
	local state = states[enemyEntity]
	if not state then return end
	states[enemyEntity] = nil
	if not isKilled then return end
	local now = TimeCore.EnemyClock
	local position = EnemyWorld:get(enemyEntity, Components.Position)
	if not position then return end
	local wasBurning = now < state.BurnUntil
	local wasPoisoned = now < state.PoisonUntil
	if wasBurning or wasPoisoned then
		DebuffsService.OnAfflictedDied:Fire(
			position,
			if wasBurning then state.BurnCaster else nil,
			state.BurnDps,
			if wasPoisoned then state.PoisonCaster else nil,
			state.PoisonShare
		)
	end
	if state.BurnSpread > 0 and now < state.BurnUntil then
		table.insert(bursts, {
			Debuff = "Burn",
			Caster = state.BurnCaster,
			From = enemyEntity,
			FromId = EnemyWorld:get(enemyEntity, Components.InstanceId) or 0,
			At = position,
			Damage = state.BurnDps,
			Radius = state.BurnSpread,
			Most = 1,
			Fire = state,
		})
	end
	local maxHealth = EnemyWorld:get(enemyEntity, Components.MaxHealth)
	if now >= state.BrittleUntil or not maxHealth then return end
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
