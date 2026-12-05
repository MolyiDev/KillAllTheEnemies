-- The Whip's crack, dealt on WhipCore's numbers: thrown down the aim's flat way from the holder, it breaks the air
-- WhipCore CRACK_AFTER later where the aim is (or short of the first wall). Then every body on the holder's floor at the
-- sweet spot takes the crack's blow (its Power at that reach; a crit as a gun's) and the survivors are shoved on along the lash
-- (EnemyMovementService.Push, TGun.Knockback), and every body the lash crossed on its way out takes LINE_SHARE of it.
-- The crack keeps to where it was thrown from: a holder walking on does not drag it. The clients draw the same lash
-- from the same feet, way and reach (WhipController), so the cracker breaks where the blow lands.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local WhipCore = require(ReplicatedStorage.GlobalShared.Core.WhipCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local Hit = require(script.Parent.Parent.Hit)
local Types = require(script.Parent.Parent.Types)

local GunsTune = GunsCore.Tune
local WhipTune = WhipCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- The widest body's half width: the spatial hash keeps a body by its middle, and the lash meets its edge.
local MAX_BODY_RADIUS = 4
-- The holder's feet under the head the shot leaves from (WeaponService's origin).
local FEET_UNDER_EYE = 3 + GunsTune.EYE_HEIGHT

-- A crack on its way out: whose it is, its gun, the feet it was thrown from, its way and reach, its blow, and when it
-- breaks (TimeCore.GameClock).
type TCrack = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Feet: Vector3,
	Way: Vector3,
	Reach: number,
	Damage: number,
	IsCrit: boolean,
	CrackAt: number,
}

local Crack = {}

local cracks: { TCrack } = {}
local critRandom = Random.new()

-- Scratch for one crack: the bodies near its line, those at its sweet spot and those its lash crossed.
local candidates: { jecs.Entity<any> } = {}
local tips: { jecs.Entity<any> } = {}
local lines: { jecs.Entity<any> } = {}

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

local function cast(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	return sightCast(origin, direction)
end

-- Crack number `count` of `gun`, from the head at `origin` toward `aimPoint`.
function Crack.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, _: number)
	local root = World:get(casterEntity, Components.HumanoidRootPart)
	local fallback = if root then root.CFrame.LookVector else Vector3.new(0, 0, -1)
	local feet = origin - Vector3.yAxis * FEET_UNDER_EYE
	local way = WhipCore.Way(origin, aimPoint, fallback)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	cracks[#cracks + 1] = {
		Caster = casterEntity,
		Gun = gun,
		Feet = feet,
		Way = way,
		Reach = WhipCore.Reach(feet, way, aimPoint, cast),
		Damage = gun.Damage * (if isCrit then GunsCore.CritMultiplier(gun) else 1),
		IsCrit = isCrit,
		CrackAt = TimeCore.GameClock + WhipTune.CRACK_AFTER,
	}
end

-- The crack breaks: the bodies at its sweet spot and along its lash, as they stand now.
local function deal(crack: TCrack)
	local feet, way, reach = crack.Feet, crack.Way, crack.Reach
	local strike = WhipCore.Strike(reach)
	local middle = feet + way * (strike / 2)
	-- A sweet spot grown by its holder's Area reaches that much further across.
	local wider = WhipCore.TipRadius(crack.Gun) - WhipTune.TIP_RADIUS

	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(
		middle.X,
		middle.Z,
		strike / 2 + WhipTune.GRACE + MAX_BODY_RADIUS + wider,
		collect
	)
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData then continue end
		if math.abs(position.y - feet.Y) > WhipTune.HEIGHT then continue end
		local radius = EnemiesCore.AimShape(enemyData).z
		local place = WhipCore.Place(position.x - feet.X, position.z - feet.Z, radius, way.X, way.Z, reach, crack.Gun)
		if place == "Tip" then
			tips[#tips + 1] = enemyEntity
		elseif place == "Line" then
			lines[#lines + 1] = enemyEntity
		end
	end

	if #lines > 0 then
		Hit.Multiple(crack.Caster, crack.Gun, lines, crack.Damage * WhipTune.LINE_SHARE, crack.IsCrit)
	end
	if #tips > 0 then
		Hit.Multiple(crack.Caster, crack.Gun, tips, crack.Damage * WhipCore.Power(reach), crack.IsCrit)
		local shove = crack.Gun.Knockback or 0
		-- The survivors only: Push moves a body by its id, and a dead one is already gone from the world.
		for index = #tips, 1, -1 do
			local enemyEntity = tips[index]
			if
				EnemyWorld:contains(enemyEntity)
				and (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) > 0
			then
				continue
			end
			tips[index] = tips[#tips]
			tips[#tips] = nil
		end
		if shove > 0 and #tips > 0 then EnemyMovementService.Push(tips, way, shove) end
	end
	table.clear(tips)
	table.clear(lines)
end

function Crack.Step(now: number, _: number)
	if #cracks == 0 then return end
	for index = #cracks, 1, -1 do
		local crack = cracks[index]
		if now < crack.CrackAt then continue end
		cracks[index] = cracks[#cracks]
		cracks[#cracks] = nil
		if World:contains(crack.Caster) then deal(crack) end
	end
end

function Crack.Clear()
	table.clear(cracks)
end

return Crack :: Types.TSpell
