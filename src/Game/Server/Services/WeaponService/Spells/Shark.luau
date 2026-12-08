-- The Shark Launcher's shot, dealt on SharkCore's numbers: a shark launched level, slowing, and arcing down nose first
-- into the ground where it was aimed (SharkCore.Run, traced over the arena as every client traces it). It bites every
-- body it flies through as it gets to it (each once, shoved off the line to the side it stands on), and its dive bites
-- every body round it on its floor and tosses the survivors out of it. Every client is told the shot (Weapons.Sharked)
-- and traces the same flight, so what it bites on its way and its dive are drawn on the beats they are dealt. A boss
-- takes BOSS_SCALE of each blow and is never shoved.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SharkCore = require(ReplicatedStorage.GlobalShared.Core.SharkCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local Hit = require(script.Parent.Parent.Hit)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkWeapons = Network.Server.Weapons

local SharkTune = SharkCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- The widest body's half width: the spatial hash keeps a body by its middle.
local MAX_BODY_RADIUS = 4
-- Called for every body near a shark each step: kept in locals (a call into another module is not inlined).
local passes = SharkCore.Passes
local within = SharkCore.Within
local aimShape = EnemiesCore.AimShape

-- A shark out: whose it is, its gun as they hold it, its flight, when it was fired (TimeCore.GameClock), how far along
-- its flight it is, the bodies it has bitten on its way, and whether its blows are a crit (and what that multiplies
-- them by).
type TShark = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Run: SharkCore.TRun,
	CastAt: number,
	Flown: number,
	Passed: { [jecs.Entity<any>]: true },
	IsCrit: boolean,
	CritScale: number,
}

local Shark = {}

local sharks: { TShark } = {}
local critRandom = Random.new()

-- Scratch, reused so a shot and a step allocate little.
local candidates: { jecs.Entity<any> } = {}
local struck: { jecs.Entity<any> } = {}
local bosses: { jecs.Entity<any> } = {}
local one: { jecs.Entity<any> } = table.create(1)

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

local function cast(origin: Vector3, direction: Vector3): RaycastResult?
	return (sightCast(origin, direction))
end

local function isLiving(enemyEntity: jecs.Entity<any>): boolean
	return EnemyWorld:contains(enemyEntity) and (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) > 0
end

-- Deals `damage` to the bodies in `struck`, a boss BOSS_SCALE of it.
local function deal(shark: TShark, damage: number)
	table.clear(bosses)
	local kept = 0
	for _, enemyEntity in struck do
		if EnemyWorld:has(enemyEntity, Tags.Boss) then
			bosses[#bosses + 1] = enemyEntity
		else
			kept += 1
			struck[kept] = enemyEntity
		end
	end
	for index = kept + 1, #struck do
		struck[index] = nil
	end

	if #struck > 0 then Hit.Multiple(shark.Caster, shark.Gun, struck, damage, shark.IsCrit) end
	if #bosses > 0 then Hit.Multiple(shark.Caster, shark.Gun, bosses, damage * SharkTune.BOSS_SCALE, shark.IsCrit) end
end

-- Shot number `count` of `gun`, from the head at `origin` toward `aimPoint`.
function Shark.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	sharks[#sharks + 1] = {
		Caster = casterEntity,
		Gun = gun,
		Run = SharkCore.Run(gun, origin, aimPoint, count, cast),
		CastAt = TimeCore.GameClock,
		Flown = 0,
		Passed = {},
		IsCrit = isCrit,
		CritScale = if isCrit then GunsCore.CritMultiplier(gun) else 1,
	}

	local shooterId = World:get(casterEntity, Components.InstanceId)
	if not shooterId then return end
	ServerNetworkWeapons.Sharked.FireAll(shooterId, count, origin, aimPoint)
end

-- Its flight from `fromAlong` to `toAlong`: every body it flies through not yet bitten is bitten and shoved off its
-- line to its own side.
local function passAlong(shark: TShark, fromAlong: number, toAlong: number)
	local run, gun = shark.Run, shark.Gun
	local from = SharkCore.At(run, fromAlong)
	local to = SharkCore.At(run, toAlong)
	local radius = SharkCore.PassRadius(gun, run.IsGiant, toAlong)
	local margin = radius + MAX_BODY_RADIUS
	table.clear(candidates)
	EnemiesSpatialHash:QueryAABBAsPoints(
		math.min(from.X, to.X) - margin,
		math.min(from.Z, to.Z) - margin,
		math.max(from.X, to.X) + margin,
		math.max(from.Z, to.Z) + margin,
		collect
	)
	if #candidates == 0 then return end

	table.clear(struck)
	for _, enemyEntity in candidates do
		if shark.Passed[enemyEntity] or EnemyWorld:has(enemyEntity, Tags.Submerged) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData then continue end
		local aim = aimShape(enemyData)
		local feet = Vector3.new(position.x, position.y, position.z)
		if not passes(from, to, radius, feet, aim.z, aim.y) then continue end
		shark.Passed[enemyEntity] = true
		struck[#struck + 1] = enemyEntity
	end
	if #struck == 0 then return end

	deal(shark, SharkCore.PassDamage(gun, run.IsGiant, toAlong) * shark.CritScale)

	-- The survivors (Push moves a body by its id, and a dead one is already gone) off the line to their own side.
	local shove = SharkCore.PassShove(gun, run.IsGiant)
	local side = Vector3.new(-run.Way.Z, 0, run.Way.X)
	for _, enemyEntity in struck do
		if not isLiving(enemyEntity) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local sign = if (position.x - to.X) * side.X + (position.z - to.Z) * side.Z >= 0 then 1 else -1
		one[1] = enemyEntity
		EnemyMovementService.Push(one, side * sign + run.Way * 0.35, shove)
	end
end

-- The bite where it dives in: every body round it on its floor, each survivor tossed straight out of it.
local function bite(shark: TShark)
	local run, gun = shark.Run, shark.Gun
	local at = run.Bite
	local radius, damage = SharkCore.Bite(gun, run.IsGiant, run.Length)
	local reachOut = radius + SharkTune.GRACE
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, reachOut + MAX_BODY_RADIUS, collect)
	table.clear(struck)
	for _, enemyEntity in candidates do
		if EnemyWorld:has(enemyEntity, Tags.Submerged) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData then continue end
		local feet = Vector3.new(position.x, position.y, position.z)
		if not within(at, reachOut, feet, aimShape(enemyData).z) then continue end
		struck[#struck + 1] = enemyEntity
	end
	if #struck == 0 then return end

	deal(shark, damage * shark.CritScale)

	for _, enemyEntity in struck do
		if not isLiving(enemyEntity) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local out = Vector3.new(position.x - at.X, 0, position.z - at.Z)
		local distance = out.Magnitude
		-- One right on the bite is thrown on along the run's way.
		local direction = if distance > 0.3 then out / distance else run.Way
		one[1] = enemyEntity
		EnemyMovementService.Push(one, direction, SharkCore.Shove(gun, distance, radius))
	end
end

function Shark.Step(now: number, _: number)
	if #sharks == 0 then return end
	for index = #sharks, 1, -1 do
		local shark = sharks[index]
		if not World:contains(shark.Caster) then
			sharks[index] = sharks[#sharks]
			sharks[#sharks] = nil
			continue
		end

		local age = now - shark.CastAt
		local flown = SharkCore.Flown(shark.Run, age, shark.Gun)
		if flown > shark.Flown then
			passAlong(shark, shark.Flown, flown)
			shark.Flown = flown
		end
		if age < shark.Run.BiteAt then continue end

		sharks[index] = sharks[#sharks]
		sharks[#sharks] = nil
		bite(shark)
	end
end

function Shark.Clear()
	table.clear(sharks)
end

return Shark :: Types.TSpell
