-- The Slime Blaster's shot in the match: SlimeBlasterCore's rule dealt on the monsters. A blob goes over the crowd onto the
-- body its aim is on (the first wall in its way takes it instead), every client is told as it leaves, as it sticks and as a
-- body pops (NetworkClasses' SlimeBlaster), and every blow is through Hit; a pop another set off deals plain, so no debuff is
-- laid nor relic set off by a chain.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local NetworkClasses = require(ServerScriptService.GlobalServer.NetworkClasses)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SlimeBlasterCore = require(ReplicatedStorage.GlobalShared.Core.SlimeBlasterCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local Hit = require(script.Parent.Parent.Hit)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkBlaster = NetworkClasses.Server.SlimeBlaster
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local BlasterTune = SlimeBlasterCore.Tune
local aimShape = EnemiesCore.AimShape
-- The widest body's half width: the spatial hash keeps a body by its middle.
local MAX_BODY_RADIUS = 4
-- A long body is aimed at by its pieces, wherever its feet are; one of them this near the aim is it.
local PIECE_SLACK = 1.5
local PiecedQuery =
	EnemyWorld:query(Components.Position, Components.Yaw, Components.AimPieces):without(Tags.Submerged):cached()

type TEntity = jecs.Entity<any>

local Blob = {}

local critRandom = Random.new()
local candidates: { TEntity } = {}
local one: { TEntity } = table.create(1)

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

local function feetOf(body: TEntity): Vector3?
	if not EnemyWorld:contains(body) then return nil end
	local position, health = EnemyWorld:get(body, Components.Position, Components.CurrentHealth)
	if not position or (health or 0) <= 0 then return nil end
	return Vector3.new(position.x, position.y, position.z)
end

local function radiusOf(body: TEntity): number
	local data = if EnemyWorld:contains(body) then EnemyWorld:get(body, Components.Data) else nil
	return if data then aimShape(data).z else 1
end

local function idOf(body: TEntity): number
	return if EnemyWorld:contains(body) then EnemyWorld:get(body, Components.InstanceId) or 0 else 0
end

-- The ids of the bodies with blobs on them: one that dies is told of once it is gone from the world.
local ids: { [TEntity]: number } = {}

local rule = SlimeBlasterCore.New({
	Feet = feetOf,
	Radius = radiusOf,
	IsBoss = function(body: TEntity): boolean
		return EnemyWorld:contains(body) and EnemyWorld:has(body, Tags.Boss)
	end,
	Near = function(at: Vector3, radius: number, into: { TEntity })
		table.clear(into)
		table.clear(candidates)
		EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, radius + MAX_BODY_RADIUS, collect)
		for _, enemyEntity in candidates do
			if EnemyWorld:has(enemyEntity, Tags.Submerged) or EnemyWorld:has(enemyEntity, Tags.Scenery) then
				continue
			end
			local feet = feetOf(enemyEntity)
			if not feet or math.abs(feet.Y - at.Y) > BlasterTune.HEIGHT then continue end
			local far = radius + radiusOf(enemyEntity)
			local dx, dz = feet.X - at.X, feet.Z - at.Z
			if dx * dx + dz * dz > far * far then continue end
			-- Kept as it is met: by the time its blob is told of, the pop may have killed it.
			ids[enemyEntity] = idOf(enemyEntity)
			into[#into + 1] = enemyEntity
		end
	end,
	Deal = function(shot, bodies: { TEntity }, damage: number, link: number)
		-- A caster gone deals nothing: its kills have nobody to go to.
		if not World:contains(shot.Caster) then return end
		if link > 0 then
			EnemiesService.DamageMultiple(shot.Caster, bodies, damage, shot.IsCrit)
			return
		end
		Hit.Multiple(shot.Caster, shot.Gun, bodies, damage, shot.IsCrit)
	end,
	Shove = function(body: TEntity, away: Vector3, studs: number)
		one[1] = body
		EnemyMovementService.Push(one, away, studs)
	end,
	OnFed = function(body: TEntity, load: number)
		local id = ids[body] or 0
		if id ~= 0 then ServerNetworkBlaster.Stuck.FireAll(id, load) end
	end,
	OnPopped = function(pop)
		local shooterId = if World:contains(pop.Shot.Caster)
			then World:get(pop.Shot.Caster, Components.InstanceId)
			else nil
		local fed = table.create(#pop.Fed)
		for index, each in pop.Fed do
			fed[index] = { Body = ids[each.Body] or 0, Load = each.Load, After = math.round(each.After * 1000) }
		end
		ServerNetworkBlaster.Popped.FireAll(
			shooterId or 0,
			ids[pop.Body] or 0,
			pop.At,
			pop.Radius,
			pop.Load,
			pop.Link,
			fed
		)
		ids[pop.Body] = nil
	end,
	OnDried = function(body: TEntity)
		local id = ids[body]
		ids[body] = nil
		if id then ServerNetworkBlaster.Dried.FireAll(id) end
	end,
})

-- The body a shot sent at `aim` is for: a boss or a long body one of whose pieces is there, else the nearest standing there.
local function aimedAt(aim: Vector3, shelter: domes.TDome?): TEntity?
	for enemyEntity, position, yaw, pieces in PiecedQuery do
		local forward = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		for _, piece in pieces do
			if GunsCore.InPiece(aim, position :: any, forward, piece, PIECE_SLACK) then return enemyEntity end
		end
	end

	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(aim.X, aim.Z, BlasterTune.AIM_REACH + MAX_BODY_RADIUS, collect)
	local best, bestWay = nil, BlasterTune.AIM_REACH
	for _, enemyEntity in candidates do
		if EnemyWorld:has(enemyEntity, Tags.Submerged) then continue end
		local feet = feetOf(enemyEntity)
		if not feet or math.abs(feet.Y - aim.Y) > BlasterTune.AIM_HEIGHT then continue end
		if shelter and not domes.Holds(shelter, feet) then continue end
		local way = math.sqrt((feet.X - aim.X) ^ 2 + (feet.Z - aim.Z) ^ 2) - radiusOf(enemyEntity)
		if way < bestWay then
			best, bestWay = enemyEntity, way
		end
	end
	return best
end

-- Shot number `count` of `gun` from the head at `origin` toward `aimPoint`.
function Blob.Cast(casterEntity: TEntity, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	local offset = aimPoint - origin
	if offset.Magnitude > gun.Range then aimPoint = origin + offset.Unit * gun.Range end
	local shelter = if domes.IsAny() then domes.Around(origin) else nil
	local body = aimedAt(aimPoint, shelter)
	local at = aimPoint
	if body then
		local data = EnemyWorld:get(body, Components.Data)
		local feet = feetOf(body)
		-- A long body is hit where it was aimed at, any other on its chest.
		if feet and data and not data.AimPieces then at = feet + Vector3.yAxis * aimShape(data).x end
	end

	local way = at - origin
	local wall, wallDistance = sightCast(origin, way)
	if wall and wallDistance < way.Magnitude - (if body then radiusOf(body) else 0) - 0.5 then
		body = nil
		at = wall.Position
	end
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	local seconds = SlimeBlasterCore.LandsIn(gun, (at - origin).Magnitude)
	if body then ids[body] = idOf(body) end
	SlimeBlasterCore.Shoot(rule, {
		Caster = casterEntity,
		Gun = gun,
		IsCrit = isCrit,
		CritScale = if isCrit then GunsCore.CritMultiplier(gun) else 1,
	}, body, at, TimeCore.GameClock + seconds)

	local shooterId = World:get(casterEntity, Components.InstanceId)
	if not shooterId then return end
	ServerNetworkBlaster.Spat.FireAll(
		shooterId,
		count,
		if body then ids[body] else 0,
		at,
		math.clamp(math.round(seconds * 1000), 0, 65535)
	)
end

function Blob.Step(now: number, _: number)
	SlimeBlasterCore.Step(rule, now)
	-- With nothing out, the names go too: a body is named again as it is met.
	if next(ids) ~= nil and #rule.Blobs == 0 and next(rule.Stuck) == nil then table.clear(ids) end
end

function Blob.Clear()
	SlimeBlasterCore.Clear(rule)
	table.clear(ids)
end

return Blob :: Types.TSpell
