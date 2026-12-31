-- The Double Axe's swings, dealt on AxeCore's numbers. A sweep crosses the whole front from one side to the other and
-- throws its slash out (AxeCore.SweepAt): each body on the holder's floor in its arc (none through a wall) takes the gun's damage times its
-- holder's rage (AxeCore.Rage of their health as it lands; a crit as a gun's) when the blade reaches it, and the
-- survivors are shoved away from the holder (EnemyMovementService.Push, TGun.Knockback). The slam (AxeCore.Kind) bursts
-- where its head hits the floor ahead and runs a fissure on forward, each body taking SLAM_SCALE of it as the crack
-- reaches it and shoved out of it. Every body a swing kills gives its holder AxeCore.Heal back (CharacterService.Heal),
-- HEAL_KILLS a swing at most. A sweep keeps to where it was thrown from (its slash is out at once); the slam goes with its
-- holder until its head hits the floor (strikeStand). The clients draw the same arc, burst and fissure from the same
-- feet and way (AxeController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local CharacterService = require(script.Parent.Parent.Parent.CharacterService)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local AxeCore = require(ReplicatedStorage.GlobalShared.Core.AxeCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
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

local AxeTune = AxeCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- The widest body's half width: the spatial hash keeps a body by its middle, and the blade meets its edge.
local MAX_BODY_RADIUS = 4
-- The holder's feet under the head the shot leaves from (WeaponService's origin).
local FEET_UNDER_EYE = 3 + GunsCore.Tune.EYE_HEIGHT

-- A swing on its way: whose it is, its gun and kind, the head and feet it was thrown from, its way, whether a crit,
-- when it was thrown and when its last blow lands (TimeCore.GameClock), the bodies it has dealt, and its kills so far.
type TSwing = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Kind: AxeCore.TSwingKind,
	Origin: Vector3,
	Feet: Vector3,
	Way: Vector3,
	IsCrit: boolean,
	CastAt: number,
	EndsAt: number,
	IsLanded: boolean,
	Struck: { [jecs.Entity<any>]: true },
	Kills: number,
}

local Chop = {}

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
function Chop.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	local root = World:get(casterEntity, Components.HumanoidRootPart)
	local fallback = if root then root.CFrame.LookVector else Vector3.new(0, 0, -1)
	local kind = AxeCore.Kind(count, gun)
	local now = TimeCore.GameClock
	swings[#swings + 1] = {
		Caster = casterEntity,
		Gun = gun,
		Kind = kind,
		Origin = origin,
		Feet = origin - Vector3.yAxis * FEET_UNDER_EYE,
		Way = AxeCore.Way(origin, aimPoint, fallback),
		IsCrit = critRandom:NextNumber() < GunsCore.CritChance(gun),
		CastAt = now,
		EndsAt = now + (if kind == "Slam" then AxeCore.SlamEnd(gun) else AxeCore.SweepEnd(gun)),
		IsLanded = kind ~= "Slam",
		Struck = {},
		Kills = 0,
	}
end

-- Its holder's rage as the blade lands: their health now, over their most.
local function rageOf(casterEntity: jecs.Entity<any>): number
	local current = World:get(casterEntity, Components.CurrentHealth)
	local max = World:get(casterEntity, Components.MaxHealth)
	if not current or not max or max <= 0 then return 1 end
	return AxeCore.Rage(current / max)
end

local function isDead(enemyEntity: jecs.Entity<any>): boolean
	if not EnemyWorld:contains(enemyEntity) then return true end
	return (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) <= 0
end

-- `struck` takes `swing`'s blow; the kills heal the holder (up to HEAL_KILLS a swing) and the survivors are shoved
-- `shove` studs away from `from` (flat).
local function deal(swing: TSwing, from: Vector3, shove: number)
	local isSlam = swing.Kind == "Slam"
	local damage = swing.Gun.Damage
		* (if isSlam then AxeTune.SLAM_SCALE else 1)
		* rageOf(swing.Caster)
		* (if swing.IsCrit then GunsCore.CritMultiplier(swing.Gun) else 1)
	local kills = Hit.Multiple(swing.Caster, swing.Gun, struck, damage, swing.IsCrit)
	local counted = math.min(kills, AxeTune.HEAL_KILLS - swing.Kills)
	swing.Kills += kills
	if counted > 0 then
		local max = World:get(swing.Caster, Components.MaxHealth)
		if max then CharacterService.Heal(swing.Caster, AxeCore.Heal(max, counted)) end
	end

	if shove > 0 then
		for _, enemyEntity in struck do
			if isDead(enemyEntity) then continue end
			local position = EnemyWorld:get(enemyEntity, Components.Position)
			if not position then continue end
			one[1] = enemyEntity
			EnemyMovementService.Push(
				one,
				AxeCore.Way(from, Vector3.new(position.x, from.Y, position.z), swing.Way),
				shove
			)
		end
	end
	table.clear(struck)
end

-- One frame of a swing `age` seconds after it was thrown: every body the blade or the crack has reached by now and has
-- not dealt yet, as they stand now.
local function stepSwing(swing: TSwing, age: number)
	local feet, way, origin = swing.Feet, swing.Way, swing.Origin
	local isSlam = swing.Kind == "Slam"
	if isSlam and age < AxeTune.SLAM_AFTER then return end
	if not isSlam and age < AxeTune.SWEEP_FROM then return end

	local reach = AxeCore.Reach(swing.Gun) + AxeTune.GRACE
	local slamRadius, slamLength = AxeCore.SlamReach(swing.Gun)
	local queryRadius = if isSlam then slamLength + slamRadius else reach
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(feet.X, feet.Z, queryRadius + MAX_BODY_RADIUS, collect)
	local struckSet = swing.Struck
	for _, enemyEntity in candidates do
		if struckSet[enemyEntity] then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData then continue end
		if math.abs(position.y - feet.Y) > AxeTune.HEIGHT then continue end
		local aim = EnemiesCore.AimShape(enemyData)
		local dx, dz = position.x - feet.X, position.z - feet.Z
		local at = nil
		if isSlam then
			at = AxeCore.SlamAt(dx, dz, aim.z, way.X, way.Z, swing.Gun)
		else
			local bearing = AxeCore.Bearing(dx, dz, aim.z, way.X, way.Z, reach)
			at = if bearing then AxeCore.SweepAt(swing.Kind, bearing, math.sqrt(dx * dx + dz * dz)) else nil
		end
		if not at or at > age then continue end
		-- No blow through a wall: the body's chest is in sight of the head.
		local chest = Vector3.new(position.x, position.y + aim.x, position.z)
		local toChest = chest - origin
		local wall, distance = sightCast(origin, toChest)
		if wall and distance < toChest.Magnitude - aim.z - 0.5 then continue end
		struckSet[enemyEntity] = true
		struck[#struck + 1] = enemyEntity
	end
	if #struck == 0 then return end

	if isSlam then
		deal(swing, feet + way * AxeTune.SLAM_AHEAD, AxeCore.SlamShove(swing.Gun))
	else
		deal(swing, feet, swing.Gun.Knockback or 0)
	end
end

function Chop.Step(now: number, _: number)
	if #swings == 0 then return end
	for index = #swings, 1, -1 do
		local swing = swings[index]
		local isLive = World:contains(swing.Caster)
		if isLive then
			local age = now - swing.CastAt
			local isLanding = not swing.IsLanded and age >= AxeTune.SLAM_AFTER
			local root = if isLanding then World:get(swing.Caster, Components.HumanoidRootPart) else nil
			if root then
				swing.Feet, swing.Way, swing.Origin = strikeStand(root, swing.Way)
				swing.IsLanded = true
			end
			stepSwing(swing, age)
		end
		if isLive and now < swing.EndsAt then continue end
		swings[index] = swings[#swings]
		swings[#swings] = nil
	end
end

function Chop.Clear()
	table.clear(swings)
end

return Chop :: Types.TSpell
