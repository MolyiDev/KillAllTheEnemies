-- The Fireball's cast, dealt on FireballCore's numbers: it leaves the palm FireballCore RELEASE after the shot and flies
-- straight from the head along the aim at the gun's ProjectileSpeed, stopping in the first body on its line, on the
-- arena, or at its Range. When it gets there the body it stopped in takes the shot's Damage if still in the burst,
-- everything else within SplashRadius GunsCore's SPLASH_SHARE of it (a crit as a gun's), and each survivor is shoved
-- straight out of it (TGun.Knockback), harder near its middle. The clients trace the same line from the same aim
-- (FireballController), so the burst and its kills land together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local FireballCore = require(ReplicatedStorage.GlobalShared.Core.FireballCore)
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

local GunsTune = GunsCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- A long body's pieces reach far past its feet, where the spatial hash keeps it, so they are gathered for every cast.
local PiecedQuery =
	EnemyWorld:query(Components.Position, Components.Yaw, Components.AimPieces):without(Tags.Submerged):cached()

local Tune = table.freeze({
	-- The widest body's half width, so a body whose middle is just off the line's box is still gathered.
	MAX_BODY_RADIUS = 4,
	-- A survivor at the burst's edge is shoved this share of one at its middle (WeaponService's BLAST_SHOVE_EDGE).
	SHOVE_EDGE = 0.5,
})

-- A ball in the air: who cast it, the gun, where it bursts, the body it stopped in, its blow, and when on
-- TimeCore.GameClock.
type TBall = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	At: Vector3,
	Body: jecs.Entity<any>?,
	Damage: number,
	BurstAt: number,
	IsCrit: boolean,
}

local Fireball = {}

local balls: { TBall } = {}
local critRandom = Random.new()

-- Scratch for one cast or one burst: the bodies near it (and their entities by the same index), the splashed, and one
-- body to deal or shove.
local bodies = GunsCore.NewBodies()
local bodyEntities: { jecs.Entity<any> } = {}
local candidates: { jecs.Entity<any> } = {}
local splashed: { jecs.Entity<any> } = {}
local one: { jecs.Entity<any> } = {}

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

-- Every body the line from `origin` to `finish` could meet: the flat box round it, and every long body's pieces.
local function gatherBodies(origin: Vector3, finish: Vector3, pad: number)
	local margin = Tune.MAX_BODY_RADIUS + pad
	table.clear(candidates)
	EnemiesSpatialHash:QueryAABBAsPoints(
		math.min(origin.X, finish.X) - margin,
		math.min(origin.Z, finish.Z) - margin,
		math.max(origin.X, finish.X) + margin,
		math.max(origin.Z, finish.Z) + margin,
		collect
	)

	bodies.Count = 0
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData or enemyData.AimPieces then continue end
		local aim = EnemiesCore.AimShape(enemyData)
		GunsCore.AddBody(bodies, position :: any, aim.z, aim.y)
		bodyEntities[bodies.Count] = enemyEntity
	end

	for enemyEntity, position, yaw, pieces in PiecedQuery do
		local first = GunsCore.AddPieces(bodies, position :: any, Vector3.new(math.sin(yaw), 0, math.cos(yaw)), pieces)
		for index = first, bodies.Count do
			bodyEntities[index] = enemyEntity
		end
	end
end

-- Cast number `count` of `gun` from the head at `origin` toward `aimPoint`: traced now, burst when it gets there.
function Fireball.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, _: number)
	local toAim = aimPoint - origin
	if toAim.Magnitude < 1e-3 then return end
	local unit = toAim.Unit
	local pad = gun.HitRadius + GunsTune.LAG_PAD
	gatherBodies(origin, origin + unit * gun.Range, pad)
	local _, wallDistance = sightCast(origin, unit * gun.Range)
	local body, bodyDistance = GunsCore.CastBodies(bodies, origin, unit, wallDistance, pad, -1)
	local distance = if body > 0 then bodyDistance else wallDistance
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	balls[#balls + 1] = {
		Caster = casterEntity,
		Gun = gun,
		At = origin + unit * distance,
		Body = if body > 0 then bodyEntities[body] else nil,
		Damage = gun.Damage * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
		BurstAt = TimeCore.GameClock + FireballCore.Seconds(gun.ProjectileSpeed or 1, distance),
		IsCrit = isCrit,
	}
end

-- A ball bursts: the body it stopped in takes its blow if still in the burst, the rest in it the splash's share, then
-- every survivor is shoved out of it (the dead are gone by then).
local function burst(ball: TBall)
	local gun, at = ball.Gun, ball.At
	local radius = gun.SplashRadius or 0
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, radius, collect)
	table.clear(splashed)
	local isStruck = false
	for _, enemyEntity in candidates do
		if enemyEntity == ball.Body then
			isStruck = true
		else
			splashed[#splashed + 1] = enemyEntity
		end
	end

	if isStruck then
		one[1] = ball.Body :: jecs.Entity<any>
		Hit.Multiple(ball.Caster, gun, one, ball.Damage, ball.IsCrit)
	end
	if #splashed > 0 then
		local splash = ball.Damage * GunsTune.SPLASH_SHARE * (gun.PartScale or 1)
		Hit.Multiple(ball.Caster, gun, splashed, splash, ball.IsCrit)
	end

	local knockback = gun.Knockback
	if not knockback then return end
	local falloff = (1 - Tune.SHOVE_EDGE) / math.max(radius, 1)
	-- Everything that was in it: the dead are gone from the world by now.
	for _, enemyEntity in candidates do
		local position = if EnemyWorld:contains(enemyEntity)
			then EnemyWorld:get(enemyEntity, Components.Position)
			else nil
		if not position then continue end
		local away = Vector3.new(position.x - at.X, 0, position.z - at.Z)
		local distance = away.Magnitude
		if distance < 0.1 then away = Vector3.xAxis end
		one[1] = enemyEntity
		EnemyMovementService.Push(one, away, knockback * (1 - math.min(distance * falloff, 1 - Tune.SHOVE_EDGE)))
	end
end

function Fireball.Step(now: number, _: number)
	for index = #balls, 1, -1 do
		local ball = balls[index]
		if now < ball.BurstAt then continue end
		balls[index] = balls[#balls]
		balls[#balls] = nil
		-- A caster gone (left, or its character removed) deals nothing: its kills have nobody to go to.
		if World:contains(ball.Caster) then burst(ball) end
	end
end

function Fireball.Clear()
	table.clear(balls)
end

return Fireball :: Types.TSpell
