-- The Potion Flask's throw, dealt on FlaskCore's numbers: it leaves the hand FlaskCore RELEASE after the shot and
-- flies its lob (GunsCore.Lob) from the head onto the aim, breaking in the first body or on the first surface it
-- meets; everything standing within its splash of the floor under the break takes its damage (a crit as a gun's) and
-- its potion's marks (FlaskCore.Throw: the potion is the throw's count's, the big one every few), and a puddle lies
-- there, every body standing in it taking its damage each FlaskCore TICK (one puddle's, however many it stands in), a
-- blow that staggers nothing, and its potion's puddle marks every MARK_EVERY-th tick. The clients trace the same lob
-- from the same aim and know the same potion from the same count (FlaskController), so the break, the puddle and its
-- damage land together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local FlaskCore = require(ReplicatedStorage.GlobalShared.Core.FlaskCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local DebuffsService = require(script.Parent.Parent.Parent.DebuffsService)
local Hit = require(script.Parent.Parent.Hit)
local Types = require(script.Parent.Parent.Types)

local FlaskTune = FlaskCore.Tune
local GunsTune = GunsCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- A long body's pieces reach far past its feet, where the spatial hash keeps it, so they are gathered for every throw.
local PiecedQuery =
	EnemyWorld:query(Components.Position, Components.Yaw, Components.AimPieces):without(Tags.Submerged):cached()

local Tune = table.freeze({
	-- The widest body's half width, so a body whose middle is just off the throw's box is still gathered.
	MAX_BODY_RADIUS = 4,
	-- A throw at nothing comes down past its aim (GunsCore's LOB_OVERRUN): its box reaches this much further.
	OVERRUN = 30,
})

-- A flask in the air: who threw it, the gun, its potion's numbers, where it breaks (the floor under it, nil over
-- nothing), and when on TimeCore.GameClock.
type TThrown = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Throw: FlaskCore.TThrow,
	At: Vector3,
	Floor: Vector3?,
	BreakAt: number,
	IsCrit: boolean,
}

-- A puddle lying: who threw it, its floor's middle, its radius, what it deals a tick, and until when; the record its
-- mark ticks deal through (the gun with the potion's puddle marks), the blow they lay them as (TThrow.PuddleBlow) and
-- how many ticks it has dealt.
type TPuddle = {
	Caster: jecs.Entity<any>,
	Center: Vector3,
	Radius: number,
	Damage: number,
	EndAt: number,
	Marked: TData.TGun,
	Blow: number,
	Ticks: number,
}

local Flask = {}

local thrown: { TThrown } = {}
local puddles: { TPuddle } = {}
local nextTickAt = 0
local critRandom = Random.new()

-- Scratch for one throw, one break or one tick: the bodies near it (and their entities by the same index), the ones it
-- deals to, and the bodies a tick has already dealt.
local bodies = GunsCore.NewBodies()
local bodyEntities: { jecs.Entity<any> } = {}
local candidates: { jecs.Entity<any> } = {}
local struck: { jecs.Entity<any> } = {}
local dealt: { [jecs.Entity<any>]: true } = {}
local lobPad = 0

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

-- Every body the throw from `origin` toward `target` could meet: the flat box round its way, and every long body's
-- pieces.
local function gatherBodies(origin: Vector3, target: Vector3)
	local offset = target - origin
	local finish = origin + offset * (1 + Tune.OVERRUN / math.max(offset.Magnitude, 1))
	local margin = Tune.MAX_BODY_RADIUS + lobPad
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

-- What a lob meets between two points (GunsCore.TLobCast): the bodies gathered for its throw, then the arena.
local function lobCast(from: Vector3, offset: Vector3): (number?, RaycastResult?, number)
	local length = offset.Magnitude
	if length < 1e-6 then return nil, nil, 0 end
	local wall, wallDistance = sightCast(from, offset)
	local body, bodyDistance = GunsCore.CastBodies(bodies, from, offset / length, wallDistance, lobPad, -1)
	if body > 0 then return bodyDistance, nil, body end
	if wall then return wallDistance, wall, 0 end
	return nil, nil, 0
end

local function floorCast(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	return sightCast(origin, direction)
end

-- Throw number `count` of `gun` from the head at `origin` onto `aimPoint`: traced now, broken when it gets there.
function Flask.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	local seed = World:get(casterEntity, Components.InstanceId)
	if not seed then return end
	lobPad = gun.HitRadius + GunsTune.LAG_PAD
	gatherBodies(origin, aimPoint)
	local path = GunsCore.Lob(gun, origin, aimPoint, lobCast)
	local floor = FlaskCore.Floor(path, floorCast)
	thrown[#thrown + 1] = {
		Caster = casterEntity,
		Gun = gun,
		Throw = FlaskCore.Throw(gun, count, seed),
		At = path.At,
		Floor = floor,
		BreakAt = TimeCore.GameClock + FlaskTune.RELEASE + path.Seconds,
		IsCrit = critRandom:NextNumber() < GunsCore.CritChance(gun),
	}
end

-- A flask breaks: its splash and its potion's marks on everything standing round the floor under it, and its puddle
-- there.
local function breakFlask(flask: TThrown, now: number)
	local gun = flask.Gun
	local throw = flask.Throw
	local center = flask.Floor or flask.At
	local radius = throw.Splash
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(center.X, center.Z, radius, collect)
	table.clear(struck)
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if position and FlaskCore.Stands(center, radius, position :: any) then struck[#struck + 1] = enemyEntity end
	end
	if #struck > 0 then
		local damage = throw.Damage * (if flask.IsCrit then GunsCore.CritMultiplier(gun) else 1)
		Hit.Multiple(flask.Caster, FlaskCore.Marked(gun, throw.Marks), struck, damage, flask.IsCrit)
	end

	local puddle = throw.Puddle
	local floor = flask.Floor
	if not puddle or not floor then return end
	if #puddles == 0 then nextTickAt = now + FlaskTune.TICK end
	puddles[#puddles + 1] = {
		Caster = flask.Caster,
		Center = floor,
		Radius = puddle.Radius,
		Damage = puddle.Damage,
		EndAt = now + puddle.Seconds,
		Marked = FlaskCore.Marked(gun, throw.PuddleMarks, true),
		Blow = throw.PuddleBlow,
		Ticks = 0,
	}
end

-- One beat of every puddle: each body standing in one takes its damage once, from the first puddle that has it, and
-- on a puddle's mark tick its potion's puddle marks (a mark tick dealt as a plain tick and then laid, so a body the
-- tick kills is passed over, as Hit lays marks).
local function tick(now: number)
	table.clear(dealt)
	for index = #puddles, 1, -1 do
		local puddle = puddles[index]
		if now >= puddle.EndAt or not World:contains(puddle.Caster) then
			puddles[index] = puddles[#puddles]
			puddles[#puddles] = nil
			continue
		end

		local center, radius = puddle.Center, puddle.Radius
		table.clear(candidates)
		EnemiesSpatialHash:QueryRadiusAsPoints(center.X, center.Z, radius, collect)
		table.clear(struck)
		for _, enemyEntity in candidates do
			if dealt[enemyEntity] then continue end
			local position = EnemyWorld:get(enemyEntity, Components.Position)
			if not position or not FlaskCore.Stands(center, radius, position :: any) then continue end
			dealt[enemyEntity] = true
			struck[#struck + 1] = enemyEntity
		end
		puddle.Ticks += 1
		if #struck == 0 then continue end
		EnemiesService.DamageMultiple(puddle.Caster, struck, puddle.Damage, false, true)
		if (puddle.Ticks - 1) % FlaskTune.MARK_EVERY == 0 then
			DebuffsService.Mark(puddle.Caster, puddle.Marked, struck, puddle.Blow)
		end
	end
end

function Flask.Step(now: number, _: number)
	for index = #thrown, 1, -1 do
		local flask = thrown[index]
		if now < flask.BreakAt then continue end
		thrown[index] = thrown[#thrown]
		thrown[#thrown] = nil
		-- A thrower gone (left, or its character removed) deals nothing: its kills have nobody to go to.
		if World:contains(flask.Caster) then breakFlask(flask, now) end
	end

	if #puddles == 0 or now < nextTickAt then return end
	-- On its beat, never a run of beats to catch up after a pause.
	nextTickAt = math.max(nextTickAt + FlaskTune.TICK, now)
	tick(now)
end

function Flask.Clear()
	table.clear(thrown)
	table.clear(puddles)
end

return Flask :: Types.TSpell
