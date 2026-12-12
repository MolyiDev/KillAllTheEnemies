-- Drives the crowd: every TimeCore.FIXED_DT it tells NavService where the characters stand, runs enemiesUpdate over
-- the whole crowd, and streams each player the positions inside his camera.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local AOIService = require(script.Parent.AOIService)
local CharacterService = require(script.Parent.CharacterService)
local DefenseService = require(script.Parent.DefenseService)
local EnemiesService = require(script.Parent.EnemiesService)
local EnemyAttacksService = require(script.Parent.EnemyAttacksService)
local NavService = require(script.Parent.NavService)
local enemiesUpdate = require(ServerScriptService.Server.Utils.enemiesUpdate)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EnemyPacker = require(ReplicatedStorage.Shared.Packers.EnemyPacker)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkEnemies = Network.Server.Enemies

-- The order here is the order enemiesUpdate destructures. Immunity is not in it: a fresh body walks.
local WalkQuery = EnemyWorld:query(
	Components.Position,
	Components.Velocity,
	Components.Force,
	Components.Radius,
	Components.HalfExtents,
	Components.Mass,
	Components.AttackWindup,
	Components.AttackCount,
	Components.MovementSpeed,
	Components.Yaw,
	Components.InstanceId,
	Components.Data
)
	:with(Tags.Enemy)
	:without(Tags.Submerged)
	:cached()

local FrozenQuery = EnemyWorld:query(Components.InstanceId, Components.Position, Components.Yaw, Components.Data)
	:with(Tags.Enemy)
	:cached()

-- Only a character every client knows (it has its InstanceId) and alive can be a target.
local CharactersQuery = World:query(Components.HumanoidRootPart, Components.Humanoid, Components.InstanceId)
	:with(Tags.Character, Tags.Alive)
	:cached()

-- Targets are led by this much of their velocity, so a crowd meets a runner ahead.
local TARGET_LEAD_SECONDS = 1 / 6
-- A shove is spent a tick at a time: this share of what is left, until under PUSH_REST studs are. Counted in ticks,
-- not seconds, so a shove travels the same distance wherever in a tick it lands.
local PUSH_SHARE = 0.5
local PUSH_REST = 0.25

local EnemyMovementService = {}

-- Off between runs, so a cleared arena does nothing at all.
EnemyMovementService.IsRunning = false

-- The studs each shoved body still has to travel, for a Mass of 1.
local pushes: { [any]: vector } = {}
-- Spots the crowd goes for as it goes for a character (SetLure), by an id no character has.
type TLure = { Feet: vector, OnStruck: (crusher: any?) -> () }
local lures: { [number]: TLure } = {}
local aggroCounts: { [number]: number } = {}
local tick: enemiesUpdate.TTick = {
	Dt = TimeCore.FIXED_DT,
	CharacterFeet = {},
	Lures = {},
	Sheltered = {},
	Focuses = {},
	Veers = {},
	Slows = {},
	Ways = {},
	Flees = {},
	BarricadeIds = {},
	BarricadeCenters = {},
	BarricadeHalves = {},
	BarricadePulls = {},
	BarricadeCount = 0,
	-- The live list: EnemyAttacksService keeps it current between ticks.
	Warnings = EnemyAttacksService.GetWarnings(),
	OutIds = table.create(EnemiesCore.MAX_ALIVE),
	OutPositions = table.create(EnemiesCore.MAX_ALIVE),
	OutYaws = table.create(EnemiesCore.MAX_ALIVE),
	OutViews = table.create(EnemiesCore.MAX_ALIVE),
	OutEveryTick = table.create(EnemiesCore.MAX_ALIVE),
	OnAttackStarted = function(enemy: any, attackIndex: number, attack: TData.TEnemyAttack, center: vector, _)
		if EnemyWorld:contains(enemy) then EnemyAttacksService.Start(enemy, attackIndex, attack, center) end
	end,
	OnSwingLanded = function(enemy: any, targetId: number, damageScale: number)
		if not EnemyWorld:contains(enemy) then return end
		local damage = (EnemyWorld:get(enemy, Components.Damage) or 0) * damageScale
		if targetId < 0 then
			DefenseService.Damage(-targetId, damage, enemy)
			return
		end

		local lure = lures[targetId]
		if lure then
			lure.OnStruck(nil)
			return
		end

		local characterEntity = CharacterCore.GetCharacterByInstanceId(targetId)
		if characterEntity then CharacterService.Damage(characterEntity, damage, enemy) end
	end,
	OnFellOut = function(enemy: any)
		if EnemyWorld:contains(enemy) then EnemiesService.Remove(enemy, true) end
	end,
}
-- When each slowed body (tick.Slows) walks at its own speed again, on the enemy clock, and the share it was asked to
-- walk at: a carry holds its walk at nothing meanwhile and gives the share back.
local slowedUntil: { [any]: number } = {}
local slowShares: { [any]: number } = {}
-- Where each carried body is being taken (Carry); the tick reads it to let them move faster than a walk.
local carries: { [any]: vector } = {}
tick.Carries = carries
-- Reset to 0 after each step rather than carrying the remainder: carrying it raises the effective rate ~17% and
-- changes movement pace, for no frame-time gain (performance/audit-2026-10-21/REPORT.md).
local accumulator = 0

-- Whether a blow may move it at all: a boss stands its ground, and so does a rooted body (Tags.Rooted, the Cursed
-- Totem).
local function isMovable(enemyEntity: any): boolean
	return EnemyWorld:contains(enemyEntity)
		and not EnemyWorld:has(enemyEntity, Tags.Boss)
		and not EnemyWorld:has(enemyEntity, Tags.Rooted)
end

-- Shoves `enemyEntities` `studs` across the floor along `direction` over the next few ticks, most of it in the first.
-- The movement update divides it by Mass, so a heavy body gives less ground, and refuses any step off its floor. A
-- boss stands its ground.
function EnemyMovementService.Push(enemyEntities: { any }, direction: Vector3, studs: number)
	local flat = vector.create(direction.X, 0, direction.Z)
	local length = vector.magnitude(flat)
	if length < 1e-3 or studs <= 0 then return end

	local shove = flat * (studs / length)
	for _, enemyEntity in enemyEntities do
		if not isMovable(enemyEntity) then continue end
		pushes[enemyEntity] = (pushes[enemyEntity] or vector.zero) + shove
	end
end

-- Slows `enemyEntities` to walk at `share` of their speed for `seconds` of enemy time: a slow, never a hold (a body
-- slowed again walks at the stronger share until the later end). A boss walks on.
function EnemyMovementService.Slow(enemyEntities: { any }, share: number, seconds: number)
	local slows = tick.Slows :: { [any]: number }
	local untilAt = TimeCore.EnemyClock + seconds
	for _, enemyEntity in enemyEntities do
		if not isMovable(enemyEntity) then continue end
		local current = slowShares[enemyEntity]
		local asked = if current then math.min(current, share) else share
		slowShares[enemyEntity] = asked
		if not carries[enemyEntity] then slows[enemyEntity] = asked end
		slowedUntil[enemyEntity] = math.max(slowedUntil[enemyEntity] or 0, untilAt)
	end
end

-- Takes body `enemyEntity` to `to` (a point on its floor) over the next tick whatever its Mass, its own walk held
-- meanwhile, and again each tick until it is given another spot or let go with nil: a body taken along (a charge's
-- heap), never one stood still. It still refuses a step off its floor, so what carries it can leave it behind. A boss
-- is not carried.
function EnemyMovementService.Carry(enemyEntity: any, to: vector?)
	if to then
		if not isMovable(enemyEntity) then return end
		carries[enemyEntity] = to
		pushes[enemyEntity] = nil
		return
	end

	if not carries[enemyEntity] then return end
	carries[enemyEntity] = nil
	local slows = tick.Slows :: { [any]: number }
	slows[enemyEntity] = slowShares[enemyEntity]
	if EnemyWorld:contains(enemyEntity) then EnemyWorld:set(enemyEntity, Components.Force, vector.zero) end
end

-- Throws `enemyEntities` up off the floor at `speed` studs a second; they come down under the crowd's own gravity. A
-- boss stands.
function EnemyMovementService.Toss(enemyEntities: { any }, speed: number)
	for _, enemyEntity in enemyEntities do
		if not isMovable(enemyEntity) then continue end
		local velocity = EnemyWorld:get(enemyEntity, Components.Velocity) or vector.zero
		EnemyWorld:set(enemyEntity, Components.Velocity, vector.create(velocity.x, speed, velocity.z))
	end
end

-- Stands a lure at `feet` (a point on the nav grid's floor): every body within `radius` flat studs goes for it ahead
-- of any player, by path as it would for a character, and swings at it; each blow that lands calls `onStruck`, with
-- the body that dealt it when it was a crushing one (CrushLure). `id` must be one no character has (theirs stop at
-- 1000). It stands until ClearLure. A boss goes for one only when baited (Tags.Baited).
function EnemyMovementService.SetLure(id: number, feet: vector, radius: number, onStruck: (crusher: any?) -> ())
	lures[id] = { Feet = feet, OnStruck = onStruck }
	tick.Lures[id] = radius * radius
end

function EnemyMovementService.ClearLure(id: number)
	if not lures[id] then return end
	lures[id] = nil
	tick.Lures[id] = nil
	NavService.RemoveCharacter(id)
end

function EnemyMovementService.HasLure(id: number): boolean
	return lures[id] ~= nil
end

-- The nearest lure whose reach takes in `position`: its id and feet, or nil.
function EnemyMovementService.LureReaching(position: vector): (number?, vector?)
	local bestId: number? = nil
	local bestFeet: vector? = nil
	local bestSq = math.huge
	for id, lure in lures do
		local feet = lure.Feet
		local dx, dz = feet.x - position.x, feet.z - position.z
		local sq = dx * dx + dz * dz
		if sq > tick.Lures[id] or sq >= bestSq then continue end
		bestId, bestFeet, bestSq = id, feet, sq
	end

	return bestId, bestFeet
end

-- A blow from `crusher` (a boss) on lure `id`, which it does not survive.
function EnemyMovementService.CrushLure(id: number, crusher: any)
	local lure = lures[id]
	if lure then lure.OnStruck(crusher) end
end

-- Sends body `enemyEntity` after character `characterId` whatever the others cost, for as long as they are a target;
-- nil lets it choose again.
function EnemyMovementService.SetFocus(enemyEntity: any, characterId: number?)
	tick.Focuses[enemyEntity] = characterId :: number
end

-- Sends body `enemyEntity` running from the players (enemiesUpdate.TTick.Flees): down the way to the spot SetFocus gives
-- it, turning away from any player who comes near, or straight away from the nearest with no spot. false lets it
-- chase again.
function EnemyMovementService.SetFlee(enemyEntity: any, isFleeing: boolean)
	local flees = tick.Flees :: { [any]: boolean }
	flees[enemyEntity] = if isFleeing then true else nil
end

-- Walks boss `enemyEntity` in darts (enemiesUpdate.TTick.Veers): `radians` off its way while it faces its target, 0
-- for straight on; nil for its plain walk.
function EnemyMovementService.SetVeer(enemyEntity: any, radians: number?)
	tick.Veers[enemyEntity] = radians :: number
end

-- The way boss `enemyEntity` wanted to walk at the last tick that walked it (a yaw), taken: nil until a tick walks
-- it again, so a way from before a move it made is never acted on.
function EnemyMovementService.TakeWay(enemyEntity: any): number?
	local ways = tick.Ways :: { [any]: number }
	local way = ways[enemyEntity]
	ways[enemyEntity] = nil
	return way
end

-- Every slow whose time is up lets its body go.
local function expireSlows()
	local slows = tick.Slows :: { [any]: number }
	local now = TimeCore.EnemyClock
	for enemyEntity, untilAt in slowedUntil do
		if now < untilAt then continue end
		slowedUntil[enemyEntity] = nil
		slowShares[enemyEntity] = nil
		if not carries[enemyEntity] then slows[enemyEntity] = nil end
	end
end

-- This tick's part of every shove, written as the Force the movement update reads (a velocity, for a Mass of 1).
local function applyPushes()
	for enemyEntity, left in pushes do
		if not EnemyWorld:contains(enemyEntity) then
			pushes[enemyEntity] = nil
			continue
		end

		if vector.magnitude(left) < PUSH_REST then
			pushes[enemyEntity] = nil
			EnemyWorld:set(enemyEntity, Components.Force, vector.zero)
			continue
		end

		local step = left * PUSH_SHARE
		pushes[enemyEntity] = left - step
		EnemyWorld:set(enemyEntity, Components.Force, step / tick.Dt)
	end
end

-- This tick's step of every carry, over whatever shove the body had: the Force that lands it on its spot (the update
-- divides by Mass and caps the speed), its own walk held.
local function applyCarries()
	local slows = tick.Slows :: { [any]: number }
	for enemyEntity, to in carries do
		local position = if EnemyWorld:contains(enemyEntity)
			then EnemyWorld:get(enemyEntity, Components.Position)
			else nil
		if not position then
			carries[enemyEntity] = nil
			continue
		end

		local mass = EnemyWorld:get(enemyEntity, Components.Mass) or 1
		local step = vector.create(to.x - position.x, 0, to.z - position.z)
		slows[enemyEntity] = 0
		EnemyWorld:set(enemyEntity, Components.Force, step * ((if mass > 0 then mass else 1) / tick.Dt))
	end
end

local function stream(count: number)
	if count == 0 then return end
	-- Real time: a paused match keeps streaming (streamFrozen), and the client parks a body whose packets stop.
	local now = os.clock()

	for player, state in AOIService.PlayerStates do
		local packet = EnemyPacker.PackFiltered(
			tick.OutIds,
			tick.OutPositions,
			tick.OutYaws,
			tick.OutViews,
			count,
			state.camX,
			state.camY,
			state.camZ,
			state.lookX,
			state.lookY,
			state.lookZ,
			state.thresholdSq,
			state.apexShiftPerRadius,
			state.renderDistanceSq,
			state.sentAt,
			state.sentQ,
			tick.OutEveryTick,
			now
		)
		if packet then ServerNetworkEnemies.Positions.Fire(player, packet) end
	end
end

-- Frozen: nothing moves, but positions keep streaming so a camera turning back onto the crowd still finds it (the
-- client parks anything whose packets stopped).
local function streamFrozen()
	local count = 0
	for _, instanceId, position, yaw, enemyData in FrozenQuery do
		count += 1
		tick.OutIds[count] = instanceId
		tick.OutPositions[count] = position
		tick.OutYaws[count] = yaw
		tick.OutViews[count] = EnemiesCore.ViewSphere(enemyData)
		tick.OutEveryTick[count] = enemyData.IsBoss == true or enemyData.Boss ~= nil
	end

	stream(count)
end

local function gatherTargets()
	local feet = tick.CharacterFeet
	table.clear(feet)
	local sheltered = tick.Sheltered :: { [number]: domes.TDome }
	table.clear(sheltered)
	local isAnyDome = domes.IsAny()
	local nav = ArenaCore.Nav
	for _, rootPart, humanoid, characterId in CharactersQuery do
		local at = getCharacterFeet(rootPart, humanoid, TARGET_LEAD_SECONDS)
		feet[characterId] = at
		if isAnyDome then
			local shelter = domes.Around(rootPart.Position)
			if shelter then sheltered[characterId] = shelter end
		end
		if nav then NavService.SetCharacterNode(characterId, ArenaCore.NodeAt(nav, at.x, at.y, at.z, 0.75)) end
	end

	-- A lure is a target like a character: its feet, and a flowfield of its own to be walked down.
	for id, lure in lures do
		local at = lure.Feet
		feet[id] = at
		if nav then NavService.SetCharacterNode(id, ArenaCore.NodeAt(nav, at.x, at.y, at.z, 0.75)) end
	end

	tick.BarricadeCount = DefenseService.GetBarricades(
		tick.BarricadeIds,
		tick.BarricadeCenters,
		tick.BarricadeHalves,
		tick.BarricadePulls :: { number }
	)
end

-- Entity ids are used again: what was asked of a body goes with it.
EnemiesService.OnEnemyRemoving:Connect(function(entity)
	tick.Focuses[entity] = nil
	tick.Veers[entity] = nil
	local flees = tick.Flees :: { [any]: boolean }
	flees[entity] = nil
	local slows = tick.Slows :: { [any]: number }
	slows[entity] = nil
	slowedUntil[entity] = nil
	slowShares[entity] = nil
	carries[entity] = nil
	local ways = tick.Ways :: { [any]: number }
	ways[entity] = nil
end)

RunService.Heartbeat:Connect(function(dt: number)
	if not EnemyMovementService.IsRunning or TimeCore.IsPaused then return end
	if EnemiesService.GetCount() == 0 then return end

	-- Frozen enemies accumulate raw game time so the frozen stream keeps its rate; otherwise enemy time, so a
	-- slow-motion crowd steps less often rather than taking shorter steps.
	local isFrozen = TimeCore.EnemyTimeScale <= 0
	accumulator += if isFrozen then TimeCore.GetDeltaTime(dt) else TimeCore.GetEnemyDeltaTime(dt)
	if accumulator < TimeCore.FIXED_DT then return end
	accumulator = 0

	if isFrozen then
		streamFrozen()
		return
	end

	gatherTargets()
	applyPushes()
	if next(carries) ~= nil then applyCarries() end
	if next(slowedUntil) ~= nil then expireSlows() end
	table.clear(aggroCounts)
	stream(enemiesUpdate(WalkQuery, tick, aggroCounts))
end)

return Ignis.Register(EnemyMovementService)
