-- The Eye Book's spell, dealt on EyeBookCore's beats from where the shot was aimed: a small eye that gathers the bodies
-- round it and bursts on them, every HOLE_EVERY-th shot the hole that pulls a crowd in and bursts. The gather and the
-- pull are shoves (EnemyMovementService.Push), the bursts DamageMultiple.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local EyeBookCore = require(ReplicatedStorage.GlobalShared.Core.EyeBookCore)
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

local EyeTune = EyeBookCore.Tune
local PULL_AT, COLLAPSE_AT, HOLE_BURST_AT = EyeBookCore.HoleBeats()
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local Tune = table.freeze({
	-- A small eye homes on the body nearest its aim within this many flat studs (the aim is on its chest).
	MARK_RADIUS = 3,
	-- The floor under a hole is looked for from this far over its aim to this far under.
	FLOOR_LOOK_UP = 6,
	FLOOR_SEARCH = 40,
})

-- A spell in the air or working: a small eye or the hole, dealt on TimeCore.GameClock times.
type TCast = {
	IsHole: boolean,
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	-- The body a small eye homes on until it lands, and where it works (flat; Y unused).
	Mark: jecs.Entity<any>?,
	At: Vector3,
	LandAt: number,
	EndAt: number,
	-- The bodies this hole has pulled.
	Pulled: { [jecs.Entity<any>]: true },
}

local Eye = {}

local casts: { TCast } = {}
-- When each body a hole pulled may be pulled again (EyeBookCore's PULL_RESPITE).
local sparedUntil: { [jecs.Entity<any>]: number } = {}

-- Scratch for one query, one shove or one burst.
local candidates: { jecs.Entity<any> } = {}
local one: { jecs.Entity<any> } = table.create(1)
local burstList: { jecs.Entity<any> } = {}

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

-- Shot number `count` of `gun` (EyeBookCore.IsHole picks the hole), aimed at `aimPoint` from the head at `origin`: it
-- lands where it was aimed, short of a wall in the way and of the gun's range; a small eye on the body there.
function Eye.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	local toAim = aimPoint - origin
	local reach = math.min(toAim.Magnitude, gun.Range)
	local direction = toAim.Unit
	local _, wallDistance = sightCast(origin, direction * reach)
	local point = origin + direction * math.min(reach, wallDistance)
	local now = TimeCore.GameClock

	if EyeBookCore.IsHole(count, gun) then
		local look = Vector3.yAxis * Tune.FLOOR_LOOK_UP
		local floor = sightCast(point + look, -Vector3.yAxis * (Tune.FLOOR_LOOK_UP + Tune.FLOOR_SEARCH))
		local at = if floor then floor.Position else point
		local landAt = now + EyeBookCore.HoleFlight(origin, at + Vector3.yAxis * EyeTune.HOLE_HEIGHT)
		casts[#casts + 1] = {
			IsHole = true,
			Caster = casterEntity,
			Gun = gun,
			At = at,
			LandAt = landAt,
			EndAt = landAt + HOLE_BURST_AT,
			Pulled = {},
		}
		return
	end

	local shelter = if domes.IsAny() then domes.Around(origin) else nil
	-- The body nearest the aim, if any is that near (never outside the caster's dome).
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(point.X, point.Z, Tune.MARK_RADIUS, collect)
	local mark, best = nil, math.huge
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or (shelter and not domes.Holds(shelter, position)) then continue end
		if EnemyWorld:has(enemyEntity, Tags.Scenery) then continue end
		local dx, dz = position.x - point.X, position.z - point.Z
		if dx * dx + dz * dz < best then
			mark, best = enemyEntity, dx * dx + dz * dz
		end
	end

	local landAt = now + EyeBookCore.EyeFlight(origin, point)
	casts[#casts + 1] = {
		IsHole = false,
		Caster = casterEntity,
		Gun = gun,
		Mark = mark,
		At = point,
		LandAt = landAt,
		EndAt = landAt + EyeTune.GATHER_SECONDS,
		Pulled = {},
	}
end

-- Shoves every body within `radius` flat studs of the spell this frame toward its point, as far as `speedOf` its
-- distance allows in `dt`, stopping `stop` short. A hole skips a body still spared from an earlier one's pull.
local function drag(spell: TCast, radius: number, speedOf: (number) -> number, stop: number, dt: number, now: number)
	local at = spell.At
	local shelter = if domes.IsAny() then domes.Around(at) else nil
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, radius, collect)
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or (shelter and not domes.Holds(shelter, position)) then continue end
		if spell.IsHole and not spell.Pulled[enemyEntity] then
			if (sparedUntil[enemyEntity] or 0) > now then continue end
			spell.Pulled[enemyEntity] = true
			sparedUntil[enemyEntity] = spell.EndAt + EyeTune.PULL_RESPITE
		end
		local toward = Vector3.new(at.X - position.x, 0, at.Z - position.z)
		local distance = toward.Magnitude
		if distance <= stop then continue end
		one[1] = enemyEntity
		EnemyMovementService.Push(one, toward, math.min(speedOf(distance) * dt, distance - stop))
	end
end

local function gatherSpeed(_: number): number
	return EyeTune.GATHER_SPEED
end

-- Everything within `radius` of the spell takes its burst.
local function burst(spell: TCast, radius: number, damage: number)
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(spell.At.X, spell.At.Z, radius, collect)
	table.clear(burstList)
	for _, enemyEntity in candidates do
		burstList[#burstList + 1] = enemyEntity
	end
	if #burstList > 0 then Hit.Multiple(spell.Caster, spell.Gun, burstList, damage) end
end

-- One spell's frame; false once it is spent.
local function stepCast(spell: TCast, now: number, dt: number): boolean
	if not World:contains(spell.Caster) then return false end
	if now < spell.LandAt then return true end

	-- A small eye lands where the body it homed on now is.
	local mark = spell.Mark
	if mark then
		spell.Mark = nil
		local position = if EnemyWorld:contains(mark) then EnemyWorld:get(mark, Components.Position) else nil
		if position then spell.At = Vector3.new(position.x, spell.At.Y, position.z) end
	end

	local gun = spell.Gun
	if now < spell.EndAt then
		if not spell.IsHole then
			local gather = EyeBookCore.EyeRadii(gun)
			drag(spell, gather, gatherSpeed, EyeTune.GATHER_STOP, dt, now)
		elseif now >= spell.LandAt + PULL_AT and now < spell.LandAt + COLLAPSE_AT then
			local pull = EyeBookCore.HoleRadii(gun)
			drag(spell, pull, EyeBookCore.PullSpeed, EyeTune.PULL_STOP, dt, now)
		end
		return true
	end

	if spell.IsHole then
		local _, holeBurst = EyeBookCore.HoleRadii(gun)
		burst(spell, holeBurst, gun.HoleDamage or gun.Damage)
	else
		local _, eyeBurst = EyeBookCore.EyeRadii(gun)
		burst(spell, eyeBurst, gun.Damage)
	end
	return false
end

function Eye.Step(now: number, dt: number)
	if #casts == 0 then
		if next(sparedUntil) then table.clear(sparedUntil) end
		return
	end

	for index = #casts, 1, -1 do
		if stepCast(casts[index], now, dt) then continue end
		casts[index] = casts[#casts]
		casts[#casts] = nil
	end
end

function Eye.Clear()
	table.clear(casts)
	table.clear(sparedUntil)
end

return Eye :: Types.TSpell
