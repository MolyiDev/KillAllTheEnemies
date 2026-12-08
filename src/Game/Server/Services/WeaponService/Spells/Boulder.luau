-- The Boulder's throw, dealt on BoulderCore's numbers: the rock leaves the palm BoulderCore RELEASE after the throw and
-- flies straight from the head along the aim at its stage's speed. It goes through the first Plough bodies on its line
-- (its stage's), each taking the throw's blow as the rock gets there and shoved off the line, and bursts in the next,
-- on the arena or at its Range (a boss stops it). When it bursts, the body it burst in takes the blow if still in the
-- burst, everything else within the stage's reach GunsCore's SPLASH_SHARE of it (a crit as a gun's), and each survivor
-- is shoved straight out of it (TGun.Knockback). A timed throw (BoulderCore.Judge, judged by WeaponService) is bigger.
-- The clients trace the same line from the same aim (BoulderController), so the rock's hits land as they are drawn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local BoulderCore = require(ReplicatedStorage.GlobalShared.Core.BoulderCore)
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
-- A long body's pieces reach far past its feet, where the spatial hash keeps it, so they are gathered for every throw.
local PiecedQuery =
	EnemyWorld:query(Components.Position, Components.Yaw, Components.AimPieces):without(Tags.Submerged):cached()

local Tune = table.freeze({
	-- The widest body's half width, so a body whose middle is just off the line's box is still gathered.
	MAX_BODY_RADIUS = 4,
	-- A survivor at the burst's edge is shoved this share of one at its middle (WeaponService's BLAST_SHOVE_EDGE).
	SHOVE_EDGE = 0.5,
})

-- A rock going through a body: who threw it, the gun, the body, its blow, where its line starts and the way it runs
-- (flat), and when.
type TPlough = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Body: jecs.Entity<any>,
	Damage: number,
	From: Vector3,
	Way: Vector3,
	At: number,
	IsCrit: boolean,
}

-- A rock in the air: who threw it, the gun, where it bursts, the body it burst in, its blow, its reach, and when on
-- TimeCore.GameClock.
type TRock = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	At: Vector3,
	Body: jecs.Entity<any>?,
	Damage: number,
	Radius: number,
	BurstAt: number,
	IsCrit: boolean,
}

local Boulder = {}

local rocks: { TRock } = {}
local ploughs: { TPlough } = {}
local critRandom = Random.new()

-- Scratch for one throw or one burst: the bodies near it (and their entities by the same index), those its line meets
-- in order and how far along, the splashed, those a throw goes through, and one body to deal or shove.
local bodies = GunsCore.NewBodies()
local bodyEntities: { jecs.Entity<any> } = {}
local candidates: { jecs.Entity<any> } = {}
local metIndices: { number } = {}
local metAlongs: { number } = {}
local splashed: { jecs.Entity<any> } = {}
local ploughed: { jecs.Entity<any> } = {}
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

local function isBossAt(k: number): boolean
	local enemyData = EnemyWorld:get(bodyEntities[metIndices[k]], Components.Data)
	return enemyData ~= nil and enemyData.IsBoss == true
end

-- Throw number `count` of `gun` from the head at `origin` toward `aimPoint`: traced now, each hit and the burst dealt
-- when the rock gets there.
function Boulder.Cast(
	casterEntity: jecs.Entity<any>,
	gun: TData.TGun,
	origin: Vector3,
	aimPoint: Vector3,
	count: number,
	isTimed: boolean?
)
	local toAim = aimPoint - origin
	if toAim.Magnitude < 1e-3 then return end
	local unit = toAim.Unit
	local damage, radius, width =
		BoulderCore.Blow(count, isTimed == true, gun.Damage, gun.SplashRadius or 0, gun.HitRadius)
	local pad = width + GunsTune.LAG_PAD
	gatherBodies(origin, origin + unit * gun.Range, pad)
	local _, wallDistance = sightCast(origin, unit * gun.Range)
	local met = GunsCore.CastBodiesAll(bodies, origin, unit, wallDistance, pad, metIndices, metAlongs)
	local through, burstIn = BoulderCore.Stops(count, met, isBossAt)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	local blow = damage * (if isCrit then GunsCore.CritMultiplier(gun) else 1)
	local speed = BoulderCore.Speed(count, gun.ProjectileSpeed or 1)
	local now = TimeCore.GameClock
	local flat = Vector3.new(unit.X, 0, unit.Z)
	local way = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.xAxis

	-- A long body's pieces are several bodies here: it takes the rock once.
	table.clear(ploughed)
	for k = 1, through do
		local body = bodyEntities[metIndices[k]]
		if table.find(ploughed, body) then continue end
		ploughed[#ploughed + 1] = body
		ploughs[#ploughs + 1] = {
			Caster = casterEntity,
			Gun = gun,
			Body = body,
			Damage = blow,
			From = origin,
			Way = way,
			At = now + BoulderCore.Seconds(speed, metAlongs[k]),
			IsCrit = isCrit,
		}
	end

	local distance = if burstIn > 0 then metAlongs[burstIn] else wallDistance
	rocks[#rocks + 1] = {
		Caster = casterEntity,
		Gun = gun,
		At = origin + unit * distance,
		Body = if burstIn > 0 then bodyEntities[metIndices[burstIn]] else nil,
		Damage = blow,
		Radius = radius,
		BurstAt = now + BoulderCore.Seconds(speed, distance),
		IsCrit = isCrit,
	}
end

-- The rock gets to a body on its line: its blow, and the survivor shoved off the line, to the side it stands on.
local function plough(hit: TPlough)
	if not EnemyWorld:contains(hit.Body) then return end
	one[1] = hit.Body
	Hit.Multiple(hit.Caster, hit.Gun, one, hit.Damage, hit.IsCrit)

	local knockback = hit.Gun.Knockback
	if not knockback or not EnemyWorld:contains(hit.Body) then return end
	local position = EnemyWorld:get(hit.Body, Components.Position)
	if not position then return end
	-- The line's flat way, turned to the side: the shove goes to whichever side of the line the body is, never along it.
	local side = Vector3.new(-hit.Way.Z, 0, hit.Way.X)
	local offset = Vector3.new(position.x - hit.From.X, 0, position.z - hit.From.Z)
	if offset:Dot(side) < 0 then side = -side end
	one[1] = hit.Body
	EnemyMovementService.Push(one, side, knockback * BoulderCore.Tune.PLOUGH_SHOVE)
end

-- A rock bursts: the body it burst in takes its blow if still in the burst, the rest in it the splash's share, then
-- every survivor is shoved out of it (the dead are gone by then).
local function burst(rock: TRock)
	local gun, at, radius = rock.Gun, rock.At, rock.Radius
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, radius, collect)
	table.clear(splashed)
	local isStruck = false
	for _, enemyEntity in candidates do
		if enemyEntity == rock.Body then
			isStruck = true
		else
			splashed[#splashed + 1] = enemyEntity
		end
	end

	if isStruck then
		one[1] = rock.Body :: jecs.Entity<any>
		Hit.Multiple(rock.Caster, gun, one, rock.Damage, rock.IsCrit)
	end
	if #splashed > 0 then
		local splash = rock.Damage * GunsTune.SPLASH_SHARE * (gun.PartScale or 1)
		Hit.Multiple(rock.Caster, gun, splashed, splash, rock.IsCrit)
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

function Boulder.Step(now: number, _: number)
	for index = #ploughs, 1, -1 do
		local hit = ploughs[index]
		if now < hit.At then continue end
		ploughs[index] = ploughs[#ploughs]
		ploughs[#ploughs] = nil
		-- A caster gone (left, or its character removed) deals nothing: its kills have nobody to go to.
		if World:contains(hit.Caster) then plough(hit) end
	end
	for index = #rocks, 1, -1 do
		local rock = rocks[index]
		if now < rock.BurstAt then continue end
		rocks[index] = rocks[#rocks]
		rocks[#rocks] = nil
		if World:contains(rock.Caster) then burst(rock) end
	end
end

function Boulder.Clear()
	table.clear(rocks)
	table.clear(ploughs)
end

return Boulder :: Types.TSpell
