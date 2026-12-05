-- The Dice Cup's throw, dealt on DiceCore's numbers: its two dice leave the cup DiceCore RELEASE after the shot, land
-- and roll toward the aim (DiceCore.Throw, traced from the head with the throw's seed), each body a die rolls through
-- taking its ROLL_SHARE of Damage once; where each stops it blows by its face, everything in the face's square taking
-- its share, the survivors shoved out. Doubles never blow apart: they fuse into the giant die, which crushes the
-- spot between them for both blows and more. Every LUCKY_EVERY-th throw is lucky (its faces the best of LUCKY_ROLLS: the
-- shot's count says which, as every client knows it). A throw is a crit or not as a gun's shot is, every blow alike.
-- Damage is DamageMultiple. The clients trace the same throw from the same aim and seed (DiceController), so the rolls,
-- the blows and their kills land together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local DiceCore = require(ReplicatedStorage.GlobalShared.Core.DiceCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local Hit = require(script.Parent.Parent.Hit)
local Types = require(script.Parent.Parent.Types)

local DiceTune = DiceCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local Tune = table.freeze({
	-- A survivor at a blow's edge is shoved this share of one at its middle (WeaponService's BLAST_SHOVE_EDGE).
	SHOVE_EDGE = 0.5,
})

-- A throw out: who threw it, the gun, its dice, when it was thrown on TimeCore.GameClock, its blow, whether a crit,
-- each die's bodies already rolled through, which of its dice have blown, and whether its giant has.
type TLive = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Throw: DiceCore.TThrow,
	ThrownAt: number,
	Damage: number,
	IsCrit: boolean,
	Struck: { { [jecs.Entity<any>]: true } },
	Blown: { boolean },
	IsGiantDone: boolean,
}

local Dice = {}

local live: { TLive } = {}
local critRandom = Random.new()
-- Scratch for one roll's touch or one blow: the bodies near it, and one body to deal or shove.
local candidates: { jecs.Entity<any> } = {}
local struck: { jecs.Entity<any> } = {}
local one: { jecs.Entity<any> } = {}

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

local function cast(origin: Vector3, direction: Vector3): RaycastResult?
	local hit = sightCast(origin, direction)
	return hit
end

-- Shot number `count` of `gun` from the head at `origin` toward `aimPoint`: traced now on its seed, dealt as it rolls.
function Dice.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	local throwerId = World:get(casterEntity, Components.InstanceId) or 0
	local throw = DiceCore.Throw(gun.Range, origin, aimPoint, DiceCore.Seed(count, throwerId), count, cast, gun)
	local rolledThrough, blown = table.create(#throw.Dice), table.create(#throw.Dice, false)
	for index = 1, #throw.Dice do
		rolledThrough[index] = {}
	end
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	live[#live + 1] = {
		Caster = casterEntity,
		Gun = gun,
		Throw = throw,
		ThrownAt = TimeCore.GameClock,
		Damage = gun.Damage * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
		IsCrit = isCrit,
		Struck = rolledThrough,
		Blown = blown,
		IsGiantDone = false,
	}
end

-- Die `index` of `throw` rolling at `t` seconds after the shot: each body it touches now, not yet touched by it, takes
-- its roll's share.
local function roll(throw: TLive, index: number, t: number)
	local die = throw.Throw.Dice[index]
	if t < die.LandAt or t > die.StopAt + 0.05 then return end
	local at = DiceCore.Along(die, DiceCore.Rolled(die, t))
	local reach = DiceCore.Contact(throw.Gun)
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, reach, collect)
	if #candidates == 0 then return end

	local seen = throw.Struck[index]
	table.clear(struck)
	for _, enemyEntity in candidates do
		if seen[enemyEntity] then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or math.abs(position.y - at.Y) > DiceTune.RISE then continue end
		seen[enemyEntity] = true
		struck[#struck + 1] = enemyEntity
	end
	if #struck > 0 then
		Hit.Multiple(throw.Caster, throw.Gun, struck, throw.Damage * DiceTune.ROLL_SHARE, throw.IsCrit)
	end
end

-- A blow of `share` of the throw's damage in the square drawn `reach` round `at`, square to `way` (DiceCore.InBlow),
-- the survivors shoved straight out of it.
local function blow(throw: TLive, at: Vector3, reach: number, way: Vector3, share: number)
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, DiceCore.QueryRadius(reach), collect)
	table.clear(struck)
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or not DiceCore.InBlow(at, reach, way, Vector3.new(position.x, position.y, position.z)) then
			continue
		end
		struck[#struck + 1] = enemyEntity
	end
	if #struck == 0 then return end
	Hit.Multiple(throw.Caster, throw.Gun, struck, throw.Damage * share, throw.IsCrit)

	local knockback = throw.Gun.Knockback
	if not knockback then return end
	local falloff = (1 - Tune.SHOVE_EDGE) / math.max(reach, 1)
	-- Only the survivors: the dead are gone from the world by now.
	for _, enemyEntity in struck do
		local position = if EnemyWorld:contains(enemyEntity)
			then EnemyWorld:get(enemyEntity, Components.Position)
			else nil
		if not position then continue end
		local away = Vector3.new(position.x - at.X, 0, position.z - at.Z)
		local distance = away.Magnitude
		if distance < 0.1 then away = Vector3.xAxis end
		one[1] = enemyEntity
		local strength = knockback * math.sqrt(share) * (1 - math.min(distance * falloff, 1 - Tune.SHOVE_EDGE))
		EnemyMovementService.Push(one, away, strength)
	end
end

-- A throw at `now`: its dice rolling, each blowing once due (a die that fuses into the giant never blows alone), then
-- the giant's crush; false once all of it is done.
local function step(throw: TLive, now: number): boolean
	local t = now - throw.ThrownAt
	local thrown = throw.Throw
	local isGoing = false
	for index, die in thrown.Dice do
		roll(throw, index, t)
		if thrown.IsFused[index] or throw.Blown[index] then continue end
		if t < die.BlowAt then
			isGoing = true
			continue
		end
		throw.Blown[index] = true
		local reach, share = DiceCore.Blow(die.Face, throw.Gun)
		blow(throw, die.Stop, reach, thrown.Way, share)
	end

	if thrown.IsDouble and not throw.IsGiantDone then
		if t < thrown.GiantAt then return true end
		throw.IsGiantDone = true
		local reach, share = DiceCore.Giant(thrown.GiantFace, #thrown.Fused, throw.Gun)
		blow(throw, thrown.Giant, reach, thrown.Way, share)
	end
	return isGoing
end

function Dice.Step(now: number, _: number)
	for index = #live, 1, -1 do
		local throw = live[index]
		-- A thrower gone (left, or its character removed) deals nothing: its kills have nobody to go to.
		if World:contains(throw.Caster) and step(throw, now) then continue end
		live[index] = live[#live]
		live[#live] = nil
	end
end

function Dice.Clear()
	table.clear(live)
end

return Dice :: Types.TSpell
