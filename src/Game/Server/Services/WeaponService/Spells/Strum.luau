-- The Electric Guitar's strum, dealt on GuitarCore's numbers: a wave of sound runs out in a cone down the aim from the
-- holder's feet, and each body it passes on the holder's floor, in sight of the head, takes the strum's blow as the
-- front reaches it (a crit as a gun's; a boss BOSS_SCALE of it; the front GRACE ahead of the drawn wave and past it),
-- the survivors shoved back off the holder (EnemyMovementService.Push). Every PYRO_EVERY-th strum also rolls the
-- pyro's arc of fire out over the same cone behind it, slower: each body it reaches takes FIRE_SCALE of the strum and
-- is thrown FIRE_SHOVE back. Both keep to where they left: a holder walking on does not drag them. The clients draw the
-- same wave and arc from the same feet and way (GuitarController), so a body flashes as a front crosses it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local GuitarCore = require(ReplicatedStorage.GlobalShared.Core.GuitarCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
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

local GunsTune = GunsCore.Tune
local GuitarTune = GuitarCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- The widest body's half width: the spatial hash keeps a body by its middle, and the front meets its edge.
local MAX_BODY_RADIUS = 4
-- The holder's feet under the head the shot leaves from (WeaponService's origin).
local FEET_UNDER_EYE = 3 + GunsTune.EYE_HEIGHT

-- A strum running out: whose it is, its gun, the head and feet it left from, its way, its blow, when it was asked (on
-- TimeCore.GameClock), every body its wave has passed and whether it is past its reach, and on the pyro the same for
-- its arc of fire (IsFireOut starts true on a plain strum).
type TWave = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Head: Vector3,
	At: Vector3,
	Way: Vector3,
	Damage: number,
	StrumAt: number,
	IsCrit: boolean,
	Struck: { [jecs.Entity<any>]: true },
	Burnt: { [jecs.Entity<any>]: true },
	IsWaveOut: boolean,
	IsFireOut: boolean,
}

local Strum = {}

local waves: { TWave } = {}
local critRandom = Random.new()

-- Scratch for one step: the bodies near a front, those it reached, and the bosses among them.
local candidates: { jecs.Entity<any> } = {}
local reached: { jecs.Entity<any> } = {}
local bosses: { jecs.Entity<any> } = {}
local one: { jecs.Entity<any> } = table.create(1)

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

-- Strum number `count` of `gun`, from the head at `origin` toward `aimPoint`.
function Strum.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	local root = World:get(casterEntity, Components.HumanoidRootPart)
	local fallback = if root then root.CFrame.LookVector else Vector3.new(0, 0, -1)
	local feet = origin - Vector3.yAxis * FEET_UNDER_EYE
	local way = GuitarCore.Way(origin, aimPoint, fallback)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	waves[#waves + 1] = {
		Caster = casterEntity,
		Gun = gun,
		Head = origin,
		At = feet,
		Way = way,
		Damage = gun.Damage * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
		StrumAt = TimeCore.GameClock,
		IsCrit = isCrit,
		Struck = {},
		Burnt = {},
		IsWaveOut = false,
		IsFireOut = not GuitarCore.IsPyro(count, gun),
	}
end

-- `reached` and `bosses` take `damage`; each living one of `reached` shoved back off the holder, `shoveAt` studs or
-- (nil) the strum's knockback by its distance.
local function deal(wave: TWave, damage: number, shoveAt: number?)
	if #bosses > 0 then Hit.Multiple(wave.Caster, wave.Gun, bosses, damage * GuitarTune.BOSS_SCALE, wave.IsCrit) end
	if #reached == 0 then return end

	Hit.Multiple(wave.Caster, wave.Gun, reached, damage, wave.IsCrit)
	local knockback = wave.Gun.Knockback or 0
	if knockback <= 0 and not shoveAt then return end
	local from = wave.At
	-- The dead are gone from the world by now.
	for _, enemyEntity in reached do
		local position = if EnemyWorld:contains(enemyEntity)
			then EnemyWorld:get(enemyEntity, Components.Position)
			else nil
		if not position then continue end
		local away = Vector3.new(position.x - from.X, 0, position.z - from.Z)
		local distance = away.Magnitude
		if distance < 0.1 then away = wave.Way end
		one[1] = enemyEntity
		local studs = if shoveAt then shoveAt else GuitarCore.Shove(knockback, distance, wave.Gun)
		EnemyMovementService.Push(one, away, studs)
	end
end

-- What a front `front` studs out reached this step, not in `passed` yet, goes into `reached` and `bosses`.
local function reach(wave: TWave, front: number, passed: { [jecs.Entity<any>]: true })
	local at, head, way = wave.At, wave.Head, wave.Way
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, front + MAX_BODY_RADIUS, collect)
	table.clear(reached)
	table.clear(bosses)
	for _, enemyEntity in candidates do
		if passed[enemyEntity] then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData or math.abs(position.y - at.Y) > GuitarTune.HEIGHT then continue end
		local aim = EnemiesCore.AimShape(enemyData)
		local dx, dz = position.x - at.X, position.z - at.Z
		if not GuitarCore.InCone(dx, dz, aim.z, way.X, way.Z, front) then continue end
		-- No wave through a wall: the body's chest is in sight of the head.
		local chest = Vector3.new(position.x, position.y + aim.x, position.z)
		local toChest = chest - head
		local wall, distance = sightCast(head, toChest)
		if wall and distance < toChest.Magnitude - aim.z - 0.5 then continue end
		passed[enemyEntity] = true
		if EnemyWorld:has(enemyEntity, Tags.Boss) then
			bosses[#bosses + 1] = enemyEntity
		else
			reached[#reached + 1] = enemyEntity
		end
	end
end

-- One wave's frame; false once its front, and on the pyro its arc of fire, are past the reach.
local function step(wave: TWave, now: number): boolean
	-- A caster gone (left, or its character removed) deals nothing: its kills have nobody to go to.
	if not World:contains(wave.Caster) then return false end
	local age = now - wave.StrumAt
	local done = GuitarCore.Reach(wave.Gun) + GuitarTune.GRACE
	local front = GuitarCore.HitFront(age, wave.Gun)
	if front > 0 and not wave.IsWaveOut then
		reach(wave, front, wave.Struck)
		deal(wave, wave.Damage, nil)
		wave.IsWaveOut = front >= done
	end
	local fire = GuitarCore.FireHitFront(age, wave.Gun)
	if fire > 0 and not wave.IsFireOut then
		reach(wave, fire, wave.Burnt)
		local gun = wave.Gun
		local burn = wave.Damage * GuitarTune.FIRE_SCALE * (gun.PartScale or 1)
		deal(wave, burn, GuitarTune.FIRE_SHOVE * PassivesCore.Shove(gun))
		wave.IsFireOut = fire >= done
	end

	return not wave.IsWaveOut or not wave.IsFireOut
end

function Strum.Step(now: number, _: number)
	if #waves == 0 then return end
	for index = #waves, 1, -1 do
		if step(waves[index], now) then continue end
		waves[index] = waves[#waves]
		waves[#waves] = nil
	end
end

function Strum.Clear()
	table.clear(waves)
end

return Strum :: Types.TSpell
