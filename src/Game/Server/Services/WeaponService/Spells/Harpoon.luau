-- The Harpoon Gun's shot, dealt on HarpoonCore's numbers: a harpoon fired from the head down the aim to the first wall or
-- floor on its line, a boss, or its Range. The bodies on its line are found as it is fired, in the order it meets them,
-- and every client is told (Weapons.Harpooned), so each side times the same flight: each body takes the shot's Damage
-- when the tip reaches it, and the first Most that live are carried on the shaft (EnemyMovementService.Carry) to the stop.
-- There it slams: every body round the stop takes the slam, harder and wider for each body it carried, and the survivors
-- are shoved out of it and let go. A boss is never carried: the harpoon stops in it and slams there. One harpoon a
-- caster is out at a time: a shot before the last is home (HarpoonCore.HomeAfter, which the shooter's client waits for
-- too) is not fired.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local HarpoonCore = require(ReplicatedStorage.GlobalShared.Core.HarpoonCore)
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

local HarpoonTune = HarpoonCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- The widest body's half width: the spatial hash keeps a body by its middle.
local MAX_BODY_RADIUS = 4
-- A long body's pieces reach far past its feet, where the spatial hash keeps it, so these are tested on every shot
-- (WeaponService's own query). Not while under the floor: nothing can hit it there.
local PiecedQuery =
	EnemyWorld:query(Components.Position, Components.Yaw, Components.AimPieces):without(Tags.Submerged):cached()

-- A harpoon out: whose it is, its gun as they hold it, the line (the head it left from, its unit way, how far out it
-- stops and what stops it), when it was fired (TimeCore.GameClock), the bodies on its line and how far out each is met
-- (the next one yet to be reached), the first body's distance (it drags from there), the bodies riding the shaft, and
-- its blow.
type THarpoon = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Origin: Vector3,
	Way: Vector3,
	Stop: number,
	StopKind: number,
	CastAt: number,
	Bodies: { jecs.Entity<any> },
	Alongs: { number },
	Next: number,
	First: number?,
	Pile: { jecs.Entity<any> },
	Damage: number,
	IsCrit: boolean,
}

local Harpoon = {}

local harpoons: { THarpoon } = {}
-- When each caster's last harpoon is home (TimeCore.GameClock).
local homeAt: { [jecs.Entity<any>]: number } = {}
local critRandom = Random.new()

-- Scratch, reused so a shot and a step allocate little.
local candidates: { jecs.Entity<any> } = {}
local bodies = GunsCore.NewBodies()
local owners: { jecs.Entity<any> } = {}
local castIndices: { number } = {}
local castDistances: { number } = {}
local reached: { jecs.Entity<any> } = {}
local slammed: { jecs.Entity<any> } = {}
local one: { jecs.Entity<any> } = table.create(1)

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

local function cast(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	return sightCast(origin, direction)
end

local function isLiving(enemyEntity: jecs.Entity<any>): boolean
	return EnemyWorld:contains(enemyEntity) and (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) > 0
end

-- Every body near the line from `origin` `length` studs along `way`, into `bodies` (a long body's pieces each, owned by
-- it in `owners`).
local function gather(origin: Vector3, way: Vector3, length: number, pad: number)
	local finish = origin + way * length
	local margin = MAX_BODY_RADIUS + pad
	table.clear(candidates)
	EnemiesSpatialHash:QueryAABBAsPoints(
		math.min(origin.X, finish.X) - margin,
		math.min(origin.Z, finish.Z) - margin,
		math.max(origin.X, finish.X) + margin,
		math.max(origin.Z, finish.Z) + margin,
		collect
	)

	local lineX, lineZ = finish.X - origin.X, finish.Z - origin.Z
	local lineSq = lineX * lineX + lineZ * lineZ
	local tubeSq = margin * margin
	bodies.Count = 0
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData or enemyData.AimPieces then continue end
		local offsetX, offsetZ = position.x - origin.X, position.z - origin.Z
		local along = if lineSq > 0 then math.clamp((offsetX * lineX + offsetZ * lineZ) / lineSq, 0, 1) else 0
		local sideX, sideZ = offsetX - lineX * along, offsetZ - lineZ * along
		if sideX * sideX + sideZ * sideZ > tubeSq then continue end
		local aim = EnemiesCore.AimShape(enemyData)
		GunsCore.AddBody(bodies, position :: any, aim.z, aim.y)
		owners[bodies.Count] = enemyEntity
	end

	for enemyEntity, position, yaw, pieces in PiecedQuery do
		local forward = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		local first = GunsCore.AddPieces(bodies, position :: any, forward, pieces)
		for index = first, bodies.Count do
			owners[index] = enemyEntity
		end
	end
end

-- Harpoon shot number `count` of `gun`, from the head at `origin` toward `aimPoint`.
function Harpoon.Cast(
	casterEntity: jecs.Entity<any>,
	gun: TData.TGun,
	origin: Vector3,
	aimPoint: Vector3,
	count: number
)
	local now = TimeCore.GameClock
	if now < (homeAt[casterEntity] or 0) - HarpoonTune.EARLY then return end
	local way, stop, stopKind = HarpoonCore.Line(origin, aimPoint, gun.Range, cast)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	local harpoon: THarpoon = {
		Caster = casterEntity,
		Gun = gun,
		Origin = origin,
		Way = way,
		Stop = stop,
		StopKind = stopKind,
		CastAt = now,
		Bodies = {},
		Alongs = {},
		Next = 1,
		First = nil,
		Pile = {},
		Damage = gun.Damage * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
		IsCrit = isCrit,
	}

	-- The bodies on the line, nearest first, a long body once; the first boss stops it.
	gather(origin, way, stop, gun.HitRadius + HarpoonTune.PAD)
	local hitCount =
		GunsCore.CastBodiesAll(bodies, origin, way, stop, gun.HitRadius + HarpoonTune.PAD, castIndices, castDistances)
	local ids = table.create(hitCount)
	for hit = 1, hitCount do
		local enemyEntity = owners[castIndices[hit]]
		if table.find(harpoon.Bodies, enemyEntity) then continue end
		local id = EnemyWorld:get(enemyEntity, Components.InstanceId)
		if not id then continue end
		local along = castDistances[hit]
		harpoon.Bodies[#harpoon.Bodies + 1] = enemyEntity
		harpoon.Alongs[#harpoon.Alongs + 1] = along
		ids[#ids + 1] = id
		if EnemyWorld:has(enemyEntity, Tags.Boss) then
			harpoon.Stop = along
			harpoon.StopKind = HarpoonTune.STOP_BOSS
			break
		end
		if #harpoon.Bodies >= HarpoonTune.LINE_MOST then break end
	end
	harpoon.First = harpoon.Alongs[1]
	harpoons[#harpoons + 1] = harpoon
	homeAt[casterEntity] = now + HarpoonCore.HomeAfter(harpoon.Stop, harpoon.First, HarpoonCore.Speed(gun))

	local shooterId = World:get(casterEntity, Components.InstanceId)
	if not shooterId then return end
	ServerNetworkWeapons.Harpooned.FireAll(shooterId, count, origin, way, harpoon.Stop, ids, harpoon.Alongs)
end

-- Lets every carried body go, harming nothing.
local function drop(harpoon: THarpoon)
	for _, enemyEntity in harpoon.Pile do
		EnemyMovementService.Carry(enemyEntity, nil)
	end
	table.clear(harpoon.Pile)
end

-- The bodies the tip has reached since the last step take the shot; the first Most that live ride.
local function reach(harpoon: THarpoon, tip: number)
	table.clear(reached)
	local bodiesOnLine, alongs = harpoon.Bodies, harpoon.Alongs
	while harpoon.Next <= #bodiesOnLine and alongs[harpoon.Next] <= tip do
		local enemyEntity = bodiesOnLine[harpoon.Next]
		harpoon.Next += 1
		if isLiving(enemyEntity) then reached[#reached + 1] = enemyEntity end
	end
	if #reached == 0 then return end

	Hit.Multiple(harpoon.Caster, harpoon.Gun, reached, harpoon.Damage, harpoon.IsCrit)
	local most = HarpoonCore.Most(harpoon.Gun)
	for _, enemyEntity in reached do
		if #harpoon.Pile >= most then break end
		if not isLiving(enemyEntity) or EnemyWorld:has(enemyEntity, Tags.Boss) then continue end
		harpoon.Pile[#harpoon.Pile + 1] = enemyEntity
	end
end

-- Each carried body taken toward its place on the shaft, `tip` studs out; one left far behind it, or dead, is let go.
local function carry(harpoon: THarpoon, tip: number)
	local pile = harpoon.Pile
	local kept = 0
	for index = 1, #pile do
		local enemyEntity = pile[index]
		local position = if isLiving(enemyEntity) then EnemyWorld:get(enemyEntity, Components.Position) else nil
		if not position then
			EnemyMovementService.Carry(enemyEntity, nil)
			continue
		end

		local spot = harpoon.Origin + harpoon.Way * math.max(tip - HarpoonCore.SlotBack(kept + 1), 0)
		local dx, dz = spot.X - position.x, spot.Z - position.z
		if dx * dx + dz * dz > HarpoonTune.LOST * HarpoonTune.LOST then
			EnemyMovementService.Carry(enemyEntity, nil)
			continue
		end

		kept += 1
		pile[kept] = enemyEntity
		EnemyMovementService.Carry(enemyEntity, vector.create(spot.X, position.y, spot.Z))
	end
	for index = kept + 1, #pile do
		pile[index] = nil
	end
end

-- The slam at the stop: its floor (the floor under it within DROP), every body round it on that floor (the carried
-- ones whatever their place), each survivor shoved straight out of it.
local function slam(harpoon: THarpoon)
	local gun = harpoon.Gun
	local at = harpoon.Origin + harpoon.Way * harpoon.Stop
	local floorHit, floorDistance = sightCast(at + Vector3.yAxis, Vector3.new(0, -(HarpoonTune.DROP + 1), 0))
	local floorY = if floorHit then at.Y + 1 - floorDistance else at.Y
	local carried = #harpoon.Pile
	local radius, damage = HarpoonCore.Slam(gun, carried)
	damage *= if harpoon.IsCrit then GunsCore.CritMultiplier(gun) else 1
	local reachOut = radius + HarpoonTune.GRACE

	table.clear(slammed)
	for _, enemyEntity in harpoon.Pile do
		if isLiving(enemyEntity) then slammed[#slammed + 1] = enemyEntity end
	end
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, reachOut + MAX_BODY_RADIUS, collect)
	for _, enemyEntity in candidates do
		if table.find(slammed, enemyEntity) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData then continue end
		if math.abs(position.y - floorY) > HarpoonTune.HEIGHT then continue end
		local dx, dz = position.x - at.X, position.z - at.Z
		local edge = reachOut + EnemiesCore.AimShape(enemyData).z
		if dx * dx + dz * dz > edge * edge then continue end
		slammed[#slammed + 1] = enemyEntity
	end
	-- The boss it stopped in takes the slam however far its feet are.
	if harpoon.StopKind == HarpoonTune.STOP_BOSS then
		local boss = harpoon.Bodies[#harpoon.Bodies]
		if isLiving(boss) and not table.find(slammed, boss) then slammed[#slammed + 1] = boss end
	end

	drop(harpoon)
	if #slammed == 0 then return end
	Hit.Multiple(harpoon.Caster, gun, slammed, damage, harpoon.IsCrit)

	-- The survivors only: Push moves a body by its id, and a dead one is already gone from the world.
	for _, enemyEntity in slammed do
		if not isLiving(enemyEntity) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local out = Vector3.new(position.x - at.X, 0, position.z - at.Z)
		local distance = out.Magnitude
		-- One on the stop is thrown on along the harpoon's way.
		local direction = if distance > 0.3 then out / distance else Vector3.new(harpoon.Way.X, 0, harpoon.Way.Z)
		one[1] = enemyEntity
		EnemyMovementService.Push(one, direction, HarpoonCore.Shove(gun, distance, radius))
	end
end

function Harpoon.Step(now: number, _: number)
	if #harpoons == 0 then return end
	for index = #harpoons, 1, -1 do
		local harpoon = harpoons[index]
		if not World:contains(harpoon.Caster) then
			drop(harpoon)
			harpoons[index] = harpoons[#harpoons]
			harpoons[#harpoons] = nil
			continue
		end

		local speed = HarpoonCore.Speed(harpoon.Gun)
		local age = now - harpoon.CastAt
		local tip = HarpoonCore.TipAt(age, harpoon.First, speed, harpoon.Stop)
		reach(harpoon, tip)
		-- Each carried body sent where its place will be a movement tick on, so it arrives with the harpoon.
		local ahead = HarpoonCore.TipAt(age + HarpoonTune.CARRY_LEAD, harpoon.First, speed, harpoon.Stop)
		if tip < harpoon.Stop then
			carry(harpoon, ahead)
			continue
		end

		-- At the stop: whatever is left on its line there is reached first, then the slam.
		reach(harpoon, math.huge)
		carry(harpoon, ahead)
		harpoons[index] = harpoons[#harpoons]
		harpoons[#harpoons] = nil
		slam(harpoon)
	end
end

function Harpoon.Clear()
	for _, harpoon in harpoons do
		drop(harpoon)
	end
	table.clear(harpoons)
	table.clear(homeAt)
end

return Harpoon :: Types.TSpell
