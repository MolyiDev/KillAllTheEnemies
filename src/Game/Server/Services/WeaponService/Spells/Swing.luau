-- The plain melee weapons' swings (TGun.Swing: the Knight Sword, the Mace, the Spear), dealt on MeleeCore's numbers: each
-- body on the holder's floor in the swing's shape (none through a wall) takes the gun's damage (a crit as a gun's) as the
-- blow reaches it (MeleeCore.At), and the survivors are shoved off it (EnemyMovementService.Push, TGun.Knockback). A swing
-- goes with its holder until its blow lands, then keeps to that spot. The clients draw the same swing from the same feet
-- and way (MeleeController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local MeleeCore = require(ReplicatedStorage.GlobalShared.Core.MeleeCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local strikeStand = require(ServerScriptService.GlobalServer.Utils.strikeStand)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local Hit = require(script.Parent.Parent.Hit)
local Types = require(script.Parent.Parent.Types)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- The widest body's half width: the spatial hash keeps a body by its middle, and the blow meets its edge.
local MAX_BODY_RADIUS = 4

-- A swing on its way: whose it is, its gun and kind, its holder's head and feet and its way (as they are until its blow
-- lands, as they were then after), its blow and whether a crit, when it was thrown and when its last blow lands
-- (TimeCore.GameClock), and the bodies it has dealt.
type TSwing = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Kind: MeleeCore.TKind,
	Origin: Vector3,
	Feet: Vector3,
	Way: Vector3,
	Damage: number,
	IsCrit: boolean,
	CastAt: number,
	EndsAt: number,
	IsLanded: boolean,
	Struck: { [jecs.Entity<any>]: true },
}

local Swing = {}

local swings: { TSwing } = {}
local critRandom = Random.new()

-- Scratch for one frame of one swing: the bodies near it, and those it lands on now.
local candidates: { jecs.Entity<any> } = {}
local struck: { jecs.Entity<any> } = {}
local one: { jecs.Entity<any> } = table.create(1)

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

-- Swing number `count` of `gun`, from the head at `origin` toward `aimPoint`.
function Swing.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	local root = World:get(casterEntity, Components.HumanoidRootPart)
	local fallback = if root then root.CFrame.LookVector else Vector3.new(0, 0, -1)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	local now = TimeCore.GameClock
	swings[#swings + 1] = {
		Caster = casterEntity,
		Gun = gun,
		Kind = MeleeCore.Kind(count),
		Origin = origin,
		Feet = origin - Vector3.yAxis * (GunsCore.Tune.EYE_HEIGHT + MeleeCore.Tune.FEET_UNDER_ROOT),
		Way = MeleeCore.Way(origin, aimPoint, fallback),
		Damage = gun.Damage * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
		IsCrit = isCrit,
		CastAt = now,
		EndsAt = now + MeleeCore.Ends(gun),
		IsLanded = false,
		Struck = {},
	}
end

-- `struck` takes `swing`'s blow, and what it leaves standing is shoved off it.
local function deal(swing: TSwing)
	Hit.Multiple(swing.Caster, swing.Gun, struck, swing.Damage, swing.IsCrit)
	local shove = swing.Gun.Knockback or 0
	if shove > 0 then
		local from = MeleeCore.ShoveFrom(swing.Gun, swing.Feet, swing.Way)
		for _, enemyEntity in struck do
			if not EnemyWorld:contains(enemyEntity) then continue end
			if (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) <= 0 then continue end
			local position = EnemyWorld:get(enemyEntity, Components.Position)
			if not position then continue end
			one[1] = enemyEntity
			EnemyMovementService.Push(
				one,
				MeleeCore.Way(from, Vector3.new(position.x, from.Y, position.z), swing.Way),
				shove
			)
		end
	end
	table.clear(struck)
end

-- One frame of a swing `age` seconds after it was thrown: every body it has reached by now and has not dealt yet, as they
-- stand now.
local function stepSwing(swing: TSwing, age: number)
	local feet, way, origin, gun = swing.Feet, swing.Way, swing.Origin, swing.Gun
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(feet.X, feet.Z, MeleeCore.QueryRadius(gun) + MAX_BODY_RADIUS, collect)
	local struckSet = swing.Struck
	for _, enemyEntity in candidates do
		if struckSet[enemyEntity] then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData then continue end
		if math.abs(position.y - feet.Y) > MeleeCore.Tune.HEIGHT then continue end
		local aim = EnemiesCore.AimShape(enemyData)
		local at = MeleeCore.At(gun, swing.Kind, position.x - feet.X, position.z - feet.Z, aim.z, way.X, way.Z)
		if not at or at > age then continue end
		-- No blow through a wall: the body's chest is in sight of the head.
		local toChest = Vector3.new(position.x, position.y + aim.x, position.z) - origin
		local wall, distance = sightCast(origin, toChest)
		if wall and distance < toChest.Magnitude - aim.z - 0.5 then continue end
		struckSet[enemyEntity] = true
		struck[#struck + 1] = enemyEntity
	end
	if #struck > 0 then deal(swing) end
end

function Swing.Step(now: number, _: number)
	for index = #swings, 1, -1 do
		local swing = swings[index]
		local isLive = World:contains(swing.Caster)
		local age = now - swing.CastAt
		local hitAfter = (swing.Gun.Swing :: TData.TGunSwing).HitAfter
		-- Nothing is reached before the blow is about to land.
		if isLive and age >= hitAfter - MeleeCore.Tune.SWEEP_SECONDS then
			local root = if swing.IsLanded then nil else World:get(swing.Caster, Components.HumanoidRootPart)
			if root then
				swing.Feet, swing.Way, swing.Origin = strikeStand(root, swing.Way)
				swing.IsLanded = age >= hitAfter
			end
			stepSwing(swing, age)
		end
		if isLive and now < swing.EndsAt then continue end
		swings[index] = swings[#swings]
		swings[#swings] = nil
	end
end

function Swing.Clear()
	table.clear(swings)
end

return Swing :: Types.TSpell
