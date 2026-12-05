-- The Boombox's beat, dealt on BoomboxCore's numbers: a ring of sound runs out across the floor from the holder's feet
-- (no aim), and each body it passes on the holder's floor takes the beat's blow as the front reaches it (a crit as a
-- gun's; a boss BOSS_SCALE of it; the front GRACE ahead of the drawn ring and past it), then walks slowed for a moment (EnemyMovementService.Slow); the bass drop's bigger ring also shoves what it
-- leaves standing straight out of it, harder near its middle. The front keeps to where it left: a holder walking on
-- does not drag it. The clients draw the same ring from the same feet (BoomboxController), so a body flashes as the
-- front crosses it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local BoomboxCore = require(ReplicatedStorage.GlobalShared.Core.BoomboxCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Hit = require(script.Parent.Parent.Hit)
local Types = require(script.Parent.Parent.Types)

local BeatTune = BoomboxCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- The widest body's half width: the spatial hash keeps a body by its middle, and the front meets its edge.
local MAX_BODY_RADIUS = 4

-- A ring running out: who it is the beat of, its gun, the feet it left from, its reach and blow, when it was asked (on
-- TimeCore.GameClock), and every body it has passed.
type TRing = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	At: vector,
	Radius: number,
	Damage: number,
	BeatAt: number,
	IsDrop: boolean,
	IsCrit: boolean,
	Struck: { [jecs.Entity<any>]: true },
}

local Beat = {}

local rings: { TRing } = {}
local critRandom = Random.new()

-- Scratch for one step of one ring: the bodies near it, and those its front reached this step.
local candidates: { jecs.Entity<any> } = {}
local reached: { jecs.Entity<any> } = {}
local bosses: { jecs.Entity<any> } = {}
local one: { jecs.Entity<any> } = {}

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

-- Beat number `count` of `gun`: its ring leaves from the caster's feet. The aim is not read: a beat goes all round.
function Beat.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, _: Vector3, _: Vector3, count: number)
	local root = World:get(casterEntity, Components.HumanoidRootPart)
	local humanoid = World:get(casterEntity, Components.Humanoid)
	if not root or not humanoid then return end
	local radius, damage = BoomboxCore.Ring(count, gun.SplashRadius or 0, gun.Damage, gun)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	rings[#rings + 1] = {
		Caster = casterEntity,
		Gun = gun,
		At = getCharacterFeet(root, humanoid, 0),
		Radius = radius,
		Damage = damage * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
		BeatAt = TimeCore.GameClock,
		IsDrop = BoomboxCore.IsDrop(count, gun),
		IsCrit = isCrit,
		Struck = {},
	}
end

-- What the front reached this step takes the blow; the survivors are slowed, and the drop's shoved out of it.
local function deal(ring: TRing, front: number)
	local at = ring.At
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.x, at.z, front + MAX_BODY_RADIUS, collect)
	table.clear(reached)
	table.clear(bosses)
	for _, enemyEntity in candidates do
		if ring.Struck[enemyEntity] then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or math.abs(position.y - at.y) > BeatTune.HEIGHT then continue end
		-- Its near side, so a big body is met where its edge is.
		local edge = vector.magnitude(vector.create(position.x - at.x, 0, position.z - at.z))
			- (EnemyWorld:get(enemyEntity, Components.Radius) or 0)
		if edge > front then continue end
		ring.Struck[enemyEntity] = true
		if EnemyWorld:has(enemyEntity, Tags.Boss) then
			bosses[#bosses + 1] = enemyEntity
		else
			reached[#reached + 1] = enemyEntity
		end
	end
	if #bosses > 0 then Hit.Multiple(ring.Caster, ring.Gun, bosses, ring.Damage * BeatTune.BOSS_SCALE, ring.IsCrit) end
	if #reached == 0 then return end

	Hit.Multiple(ring.Caster, ring.Gun, reached, ring.Damage, ring.IsCrit)
	local slowShare, slowSeconds = BoomboxCore.Slow(ring.IsDrop, ring.Gun)
	EnemyMovementService.Slow(reached, slowShare, slowSeconds)

	local knockback = ring.Gun.Knockback
	if not ring.IsDrop or not knockback then return end
	local falloff = (1 - BeatTune.SHOVE_EDGE) / math.max(ring.Radius, 1)
	-- The dead are gone from the world by now.
	for _, enemyEntity in reached do
		local position = if EnemyWorld:contains(enemyEntity)
			then EnemyWorld:get(enemyEntity, Components.Position)
			else nil
		if not position then continue end
		local away = Vector3.new(position.x - at.x, 0, position.z - at.z)
		local distance = away.Magnitude
		if distance < 0.1 then away = Vector3.xAxis end
		one[1] = enemyEntity
		EnemyMovementService.Push(one, away, knockback * (1 - math.min(distance * falloff, 1 - BeatTune.SHOVE_EDGE)))
	end
end

function Beat.Step(now: number, _: number)
	for index = #rings, 1, -1 do
		local ring = rings[index]
		local front = BoomboxCore.HitFront(now - ring.BeatAt, ring.Radius)
		-- A caster gone (left, or its character removed) deals nothing: its kills have nobody to go to.
		if front > 0 and World:contains(ring.Caster) then deal(ring, front) end
		if front < ring.Radius + BeatTune.GRACE and World:contains(ring.Caster) then continue end
		rings[index] = rings[#rings]
		rings[#rings] = nil
	end
end

function Beat.Clear()
	table.clear(rings)
end

return Beat :: Types.TSpell
