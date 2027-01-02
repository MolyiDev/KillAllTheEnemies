-- The Drum Sticks' strokes, dealt on DrumCore's numbers: each shot strikes the next drum of the unseen kit and a wave leaves it
-- down the aim, from the holder's feet; each body on the holder's floor in sight of the head as the front reaches it takes the stroke (a crit as a gun's; a boss BOSS_SCALE of it), the survivors shoved back. The bar's last is the skull's ring: all
-- round, SKULL times a stroke, thrown back. A wave keeps to where it left. The clients draw the same waves (DrumController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local DrumCore = require(ReplicatedStorage.GlobalShared.Core.DrumCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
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

local DrumTune = DrumCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- The widest body's half width: the spatial hash keeps a body by its middle, and the front meets its edge.
local MAX_BODY_RADIUS = 4
-- The holder's feet under the head the shot leaves from (WeaponService's origin).
local FEET_UNDER_EYE = 3 + GunsCore.Tune.EYE_HEIGHT

type TWave = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Beat: number,
	Head: Vector3,
	At: Vector3,
	Way: Vector3,
	Damage: number,
	ShotAt: number,
	IsCrit: boolean,
	-- The bodies its front has come to, whether or not a wall kept it off them.
	Met: { [jecs.Entity<any>]: true },
}

local Drum = {}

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

function Drum.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	local root = World:get(casterEntity, Components.HumanoidRootPart)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	local beat = DrumCore.BeatOf(count, gun)
	waves[#waves + 1] = {
		Caster = casterEntity,
		Gun = gun,
		Beat = beat,
		Head = origin,
		At = origin - Vector3.yAxis * FEET_UNDER_EYE,
		Way = DrumCore.Way(origin, aimPoint, if root then root.CFrame.LookVector else -Vector3.zAxis),
		Damage = gun.Damage * DrumCore.Share(beat) * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
		ShotAt = TimeCore.GameClock,
		IsCrit = isCrit,
		Met = {},
	}
end

-- What the front `front` studs out reached this step goes into `reached` and `bosses`.
local function reach(wave: TWave, front: number)
	local at, head, way, beat = wave.At, wave.Head, wave.Way, wave.Beat
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, front + MAX_BODY_RADIUS, collect)
	table.clear(reached)
	table.clear(bosses)
	for _, enemyEntity in candidates do
		if wave.Met[enemyEntity] then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData or math.abs(position.y - at.Y) > DrumTune.HEIGHT then continue end
		local aim = EnemiesCore.AimShape(enemyData)
		if not DrumCore.InWave(beat, position.x - at.X, position.z - at.Z, aim.z, way.X, way.Z, front) then continue end
		wave.Met[enemyEntity] = true
		-- No wave through a wall: the body's chest is in sight of the head.
		local toChest = Vector3.new(position.x, position.y + aim.x, position.z) - head
		local wall, distance = sightCast(head, toChest)
		if wall and distance < toChest.Magnitude - aim.z - 0.5 then continue end
		if EnemyWorld:has(enemyEntity, Tags.Boss) then
			bosses[#bosses + 1] = enemyEntity
		else
			reached[#reached + 1] = enemyEntity
		end
	end
end

local function deal(wave: TWave)
	local gun = wave.Gun
	if #bosses > 0 then Hit.Multiple(wave.Caster, gun, bosses, wave.Damage * DrumTune.BOSS_SCALE, wave.IsCrit) end
	if #reached == 0 then return end

	Hit.Multiple(wave.Caster, gun, reached, wave.Damage, wave.IsCrit)
	-- The dead are gone from the world by now.
	for _, enemyEntity in reached do
		local position = if EnemyWorld:contains(enemyEntity)
			then EnemyWorld:get(enemyEntity, Components.Position)
			else nil
		if not position then continue end
		local away = Vector3.new(position.x - wave.At.X, 0, position.z - wave.At.Z)
		local distance = away.Magnitude
		if distance < 0.1 then away = wave.Way end
		local studs = DrumCore.Shove(wave.Beat, distance, gun)
		if studs <= 0 then continue end
		one[1] = enemyEntity
		EnemyMovementService.Push(one, away, studs)
	end
end

-- One wave's frame; false once it is past its reach.
local function step(wave: TWave, now: number): boolean
	-- A caster gone (left, or its character removed) deals nothing: its kills have nobody to go to.
	if not World:contains(wave.Caster) then return false end
	local age = now - wave.ShotAt
	local front = DrumCore.HitFront(wave.Beat, age, wave.Gun)
	if front <= 0 then return true end
	reach(wave, front)
	deal(wave)
	return not DrumCore.IsOut(wave.Beat, age)
end

function Drum.Step(now: number, _: number)
	for index = #waves, 1, -1 do
		if step(waves[index], now) then continue end
		waves[index] = waves[#waves]
		waves[#waves] = nil
	end
end

function Drum.Clear()
	table.clear(waves)
end

return Drum :: Types.TSpell
