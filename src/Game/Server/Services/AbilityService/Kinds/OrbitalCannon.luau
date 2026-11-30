-- The Orbital Cannon: a beam called on a spot that, once landed, goes after the nearest boss in its reach or the
-- thickest crowd at a capped speed, overkilling what it touches. One beam a caster; it ends with its time or its caster.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local TimeCore = require(ReplicatedStorage.Shared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local Tune = table.freeze({
	-- The beam's first blow, as it lands, reaches this much further than its ticks.
	SLAM_SCALE = 1.5,
	SYNCS_PER_SECOND = 10,
	-- The floor under the beam is looked for from this far over the aim.
	FLOOR_LOOK_UP = 4,
	-- Landed, the beam looks for what to burn this often (game seconds). It leaves the crowd it is on only for one this
	-- many times bigger, so it does not flick between two.
	LOOK_SECONDS = 0.25,
	STAY_MARGIN = 1.3,
	-- The call is judged by where the bodies will be as the beam lands (a walker on its own velocity, a boss on how it
	-- has been moving, never past LEAD_MAX studs ahead): one its landing blow would catch any of stands, so a player
	-- leading a charging boss gets the spot they called. One that would come down on nothing moves to the nearest boss
	-- within CORRECT_REACH of it, else to the thickest crowd there.
	CORRECT_REACH = 36,
	LEAD_MAX = 60,
	-- How fast a boss's followed velocity takes its latest motion (per second): its driven moves (a charge, a dive)
	-- leave Components.Velocity at zero.
	BOSS_VELOCITY_RATE = 8,
})

type TBeam = {
	Player: Player,
	CharacterEntity: jecs.Entity<any>,
	InstanceId: number,
	Ability: TData.TAbility,
	-- Where it stands on the floor, and where it is headed.
	Position: Vector3,
	Aim: Vector3,
	-- GameClock the beam lands, burns out, next strikes and next looks for what to burn.
	FireAt: number,
	EndsAt: number,
	NextTickAt: number,
	NextLookAt: number,
	HasFired: boolean,
}

local OrbitalCannon = {}

local beams: { [Player]: TBeam } = {}
local syncAccumulator = 0

-- Scratch, reused so a call or a blow allocates nothing.
local candidates: { jecs.Entity<any> } = {}
local struck: { jecs.Entity<any> } = {}
-- The bodies a beam weighs up, and how many bodies the last crowd query walked.
local crowdPositions: { vector } = {}
local crowdSize = 0
-- Each boss's velocity as it has moved lately, and where it stood last step.
local BossesQuery = EnemyWorld:query(Components.Position):with(Tags.Boss):cached()
local bossVelocities: { [any]: vector } = {}
local bossPositions: { [any]: vector } = {}
-- Scratch for judging a call (with crowdPositions, where each body near it will be as the beam lands): each one's
-- reach and whether it is a boss.
local landingRadii: { number } = {}
local landingIsBoss: { boolean } = {}

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

local function countBody()
	crowdSize += 1
end

-- `point` on the floor under it, by the nav grid; at its own height where there is none (off the map: nothing is
-- there to hit either).
local function onFloor(point: Vector3): Vector3
	local floorY = ArenaCore.GetFloorY(point.X, point.Z, point.Y + Tune.FLOOR_LOOK_UP)
	return if floorY then Vector3.new(point.X, floorY, point.Z) else point
end

local function endBeam(beam: TBeam)
	beams[beam.Player] = nil
	ServerNetworkAbilities.OrbitalEnded.FireAll(beam.InstanceId)
end

-- One blow of the beam on everything within `radius` of it, at any height: it reaches the sky. Whatever is not a
-- boss takes one figure worth an overkill on the toughest of them, so they come apart rather than fall over; a boss
-- takes a share of its solo health, so a bigger party makes it tougher, never its beams stronger.
local function strike(beam: TBeam, radius: number)
	local position = beam.Position
	local bossShare = (beam.Ability.BossShare or 0) / RoundCore.GetBossPartyScale(#Players:GetPlayers())
	local toughest = 0

	table.clear(candidates)
	table.clear(struck)
	EnemiesSpatialHash:QueryRadiusAsPoints(position.X, position.Z, radius, collect)
	for _, enemyEntity in candidates do
		local maxHealth = EnemyWorld:get(enemyEntity, Components.MaxHealth)
		if not maxHealth then continue end
		if EnemyWorld:has(enemyEntity, Tags.Boss) then
			EnemiesService.Damage(beam.CharacterEntity, enemyEntity, maxHealth * bossShare)
			continue
		end
		struck[#struck + 1] = enemyEntity
		toughest = math.max(toughest, maxHealth)
	end

	if #struck == 0 then return end
	EnemiesService.DamageMultiple(beam.CharacterEntity, struck, toughest * EnemiesService.OVERKILL_DAMAGE_RATIO)
end

-- How far apart two points are across the floor, squared: the beam reaches up and down without limit.
local function flatDistance2(a: vector, b: vector): number
	local dx, dz = a.x - b.x, a.z - b.z
	return dx * dx + dz * dz
end

-- The middle of the bodies within the beam's reach of `centre`, or `centre` when there are none.
local function crowdMiddle(count: number, centre: vector, reach2: number): vector
	local sum = vector.zero
	local found = 0
	for index = 1, count do
		local position = crowdPositions[index]
		if flatDistance2(position, centre) > reach2 then continue end
		sum += position
		found += 1
	end

	return if found > 0 then sum / found else centre
end

-- Where each body near `aim` will stand in `leadSeconds` (into crowdPositions, count returned), or nil when the
-- landing blow at `aim` would catch one of them: the player called that spot.
local function gatherLandings(aim: vector, slam: number, leadSeconds: number): number?
	local count = 0

	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(aim.x, aim.z, Tune.CORRECT_REACH + Tune.LEAD_MAX, collect)
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local shape = EnemyWorld:get(enemyEntity, Components.AimShape)
		if not position or not shape then continue end
		local isBoss = EnemyWorld:has(enemyEntity, Tags.Boss)
		local velocity = if isBoss
			then bossVelocities[enemyEntity]
			else EnemyWorld:get(enemyEntity, Components.Velocity)
		local lead = if velocity then vector.create(velocity.x, 0, velocity.z) * leadSeconds else vector.zero
		local leadLength = vector.magnitude(lead)
		if leadLength > Tune.LEAD_MAX then
			lead *= Tune.LEAD_MAX / leadLength
		end
		local landing = position + lead
		local reach = slam + shape.z
		if flatDistance2(landing, aim) <= reach * reach then return nil end
		count += 1
		crowdPositions[count] = landing
		landingRadii[count] = shape.z
		landingIsBoss[count] = isBoss
	end

	return count
end

-- Where a beam called at `aim` comes down: the call itself when its landing blow catches anything (as the bodies will
-- stand by then), else the nearest boss near it, else the thickest crowd near it, else the call again.
local function correctAim(aim: Vector3, ability: TData.TAbility, leadSeconds: number): Vector3
	local here = vector.create(aim.X, aim.Y, aim.Z)
	local count = gatherLandings(here, ability.Radius * Tune.SLAM_SCALE, leadSeconds)
	if not count or count == 0 then return aim end

	local boss: vector? = nil
	local bossDistance2 = math.huge
	local crowdBest = 0
	local crowdBestSize = 0
	local crowdBestDistance2 = math.huge
	local radius2 = ability.Radius * ability.Radius
	for index = 1, count do
		local landing = crowdPositions[index]
		local distance2 = flatDistance2(landing, here)
		local near = Tune.CORRECT_REACH + landingRadii[index]
		if distance2 > near * near then continue end
		if landingIsBoss[index] then
			if distance2 < bossDistance2 then
				boss = landing
				bossDistance2 = distance2
			end
			continue
		end

		-- Every pair, not the hash, which holds where the bodies are now: about 0.9 ms at 255 (thickestCrowd), once a call.
		local size = 0
		for other = 1, count do
			if flatDistance2(crowdPositions[other], landing) <= radius2 then
				size += 1
			end
		end
		if size < crowdBestSize or (size == crowdBestSize and distance2 >= crowdBestDistance2) then continue end
		crowdBest = index
		crowdBestSize = size
		crowdBestDistance2 = distance2
	end

	local target = boss
	if not target and crowdBest > 0 then target = crowdMiddle(count, crowdPositions[crowdBest], radius2) end
	if not target then return aim end

	-- Looked for from the higher of the two, so a boss under the floor (a dive) still brings it down on the floor.
	return Vector3.new(target.x, math.max(aim.Y, target.y), target.z)
end

-- How many bodies stand within `radius` of `position` (flat), across the whole arena.
local function crowdAt(position: vector, radius: number): number
	crowdSize = 0
	EnemiesSpatialHash:QueryRadiusAsPoints(position.x, position.z, radius, countBody)
	return crowdSize
end

-- The middle of the thickest crowd round any of the `count` bodies weighed up, the nearest to the beam of those as
-- big. A hash query a body is 0.09 to 0.6 ms a look at 255, against 0.8 to 0.9 for testing every pair. The beam stays
-- on the crowd it is over unless the thickest is STAY_MARGIN times bigger.
local function thickestCrowd(count: number, here: vector, radius: number): vector
	local best = 1
	local bestSize = -1
	local bestDistance2 = math.huge
	for index = 1, count do
		local position = crowdPositions[index]
		local size = crowdAt(position, radius)
		local distance2 = flatDistance2(position, here)
		if size < bestSize or (size == bestSize and distance2 >= bestDistance2) then continue end
		best = index
		bestSize = size
		bestDistance2 = distance2
	end

	local centre = if bestSize > crowdAt(here, radius) * Tune.STAY_MARGIN then crowdPositions[best] else here
	return crowdMiddle(count, centre, radius * radius)
end

-- What a landed beam goes after among the bodies within its leash of `origin` (its caster): the boss nearest it, else
-- the thickest crowd. nil when nothing is in reach.
local function findPrey(beam: TBeam, origin: Vector3): Vector3?
	local ability = beam.Ability
	local at = beam.Position
	local here = vector.create(at.X, at.Y, at.Z)
	local boss: vector? = nil
	local bossDistance2 = math.huge
	local count = 0

	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(origin.X, origin.Z, ability.Range, collect)
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		if EnemyWorld:has(enemyEntity, Tags.Boss) then
			local distance2 = flatDistance2(position, here)
			if distance2 < bossDistance2 then
				boss = position
				bossDistance2 = distance2
			end
		end
		count += 1
		crowdPositions[count] = position
	end

	if boss then return Vector3.new(boss.x, boss.y, boss.z) end
	if count == 0 then return nil end

	local middle = thickestCrowd(count, here, ability.Radius)
	return Vector3.new(middle.x, middle.y, middle.z)
end

-- The mark holds where it was called until the beam lands; from then the beam goes after a boss or the thickest crowd
-- on its own, at its capped speed, striking as it goes. It ends with its time or with its caster.
local function stepBeam(beam: TBeam, now: number, dt: number)
	local characterEntity = beam.CharacterEntity
	local root = if World:contains(characterEntity)
		then World:get(characterEntity, Components.HumanoidRootPart)
		else nil
	local isStanding = root ~= nil
		and World:has(characterEntity, Tags.Alive)
		and (World:get(characterEntity, Components.CurrentHealth) or 0) > 0
	if not isStanding or now >= beam.EndsAt then
		endBeam(beam)
		return
	end

	if now < beam.FireAt then return end

	local ability = beam.Ability
	local origin = (root :: BasePart).Position
	if now >= beam.NextLookAt then
		beam.NextLookAt = now + Tune.LOOK_SECONDS
		local prey = findPrey(beam, origin)
		if prey then beam.Aim = prey end
	end

	local aim = onFloor(AbilitiesCore.ClampAim(origin, beam.Aim, ability.Range))
	beam.Position = AbilitiesCore.Chase(beam.Position, aim, ability.Speed or 0, dt)
	if not beam.HasFired then
		beam.HasFired = true
		beam.NextTickAt = now + (ability.TickSeconds or 1)
		strike(beam, ability.Radius * Tune.SLAM_SCALE)
	elseif now >= beam.NextTickAt then
		beam.NextTickAt = now + (ability.TickSeconds or 1)
		strike(beam, ability.Radius)
	end
end

-- Each boss's velocity, eased toward how far it moved this step: what a call judges it by (correctAim).
local function followBosses(dt: number)
	if dt <= 0 then return end
	local blend = 1 - math.exp(-Tune.BOSS_VELOCITY_RATE * dt)
	for enemyEntity, position in BossesQuery do
		local last = bossPositions[enemyEntity]
		bossPositions[enemyEntity] = position
		if not last then continue end
		local velocity = (position - last) / dt
		local followed = bossVelocities[enemyEntity] or velocity
		bossVelocities[enemyEntity] = followed + (velocity - followed) * blend
	end
end

function OrbitalCannon.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local now = TimeCore.GameClock
	local origin = caster.Root.Position
	local targetSeconds = ability.TargetSeconds or 0
	local called = AbilitiesCore.ClampAim(origin, aimPoint, ability.Range)
	local position = onFloor(AbilitiesCore.ClampAim(origin, correctAim(called, ability, targetSeconds), ability.Range))
	beams[caster.Player] = {
		Player = caster.Player,
		CharacterEntity = caster.CharacterEntity,
		InstanceId = caster.InstanceId,
		Ability = ability,
		Position = position,
		Aim = position,
		FireAt = now + targetSeconds,
		EndsAt = now + targetSeconds + ability.Duration,
		NextTickAt = 0,
		NextLookAt = 0,
		HasFired = false,
	}
	ServerNetworkAbilities.OrbitalCalled.FireAll(caster.InstanceId, position, targetSeconds, ability.Duration)
end

function OrbitalCannon.Step(now: number, dt: number, realDt: number)
	followBosses(dt)
	for _, beam in beams do
		stepBeam(beam, now, dt)
	end

	syncAccumulator += realDt
	if syncAccumulator < 1 / Tune.SYNCS_PER_SECOND then return end
	syncAccumulator = 0
	for _, beam in beams do
		ServerNetworkAbilities.OrbitalMoved.FireAll(beam.InstanceId, beam.Position)
	end
end

function OrbitalCannon.IsOut(player: Player): boolean
	return beams[player] ~= nil
end

function OrbitalCannon.Clear()
	for _, beam in beams do
		endBeam(beam)
	end
end

function OrbitalCannon.PlayerLeft(player: Player)
	local beam = beams[player]
	if beam then endBeam(beam) end
end

EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>)
	bossVelocities[enemyEntity] = nil
	bossPositions[enemyEntity] = nil
end)

return OrbitalCannon :: Types.TKind
