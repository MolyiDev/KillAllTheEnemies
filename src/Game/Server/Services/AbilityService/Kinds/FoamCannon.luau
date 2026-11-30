-- The Foam Cannon: a cone of foam whose bodies are held where they stand, with no attack started, and take more damage
-- (Components.Brittle) until it lets go. A boss is only slowed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local BossService = require(script.Parent.Parent.Parent.BossService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.Shared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local Tune = table.freeze({
	-- Foam catches a body this close whatever the angle (it is pressed against the nozzle), and none whose feet are
	-- further than this above or below the caster's.
	NEAR = 5,
	HEIGHT = 10,
	-- A wall this close past a body's chest is the body's own width, not cover.
	SIGHT_SLACK = 1.5,
	-- A boss is slowed for this share of the foam's hold (BossService.Slow), never held; it takes the extra damage
	-- for all of it.
	BOSS_SLOW_SHARE = 0.5,
})

-- A foamed body: when it is let go (GameClock), and the speed to give it back (nil for a boss, which is never held).
type TFoamed = { Until: number, Speed: number? }

local FoamCannon = {}

local foamed: { [jecs.Entity<any>]: TFoamed } = {}

-- Scratch, reused so a spray allocates nothing.
local candidates: { jecs.Entity<any> } = {}
local struckIds: { number } = {}

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

-- Sets one body: held where it stands with no attack to start until it is let go, and brittle meanwhile. A boss is
-- never held (as it is never shoved or staggered): slowed for part of the hold and brittle for all of it, or nothing
-- when it shrugs foam off (BossService.Slow). Returns whether it set.
local function foam(enemyEntity: jecs.Entity<any>, ability: TData.TAbility, now: number): boolean
	local isBoss = EnemyWorld:has(enemyEntity, Tags.Boss)
	if isBoss and not BossService.Slow(enemyEntity, ability.Duration * Tune.BOSS_SLOW_SHARE) then return false end
	local state = foamed[enemyEntity]
	if not state then
		state = { Until = 0, Speed = if isBoss then nil else EnemyWorld:get(enemyEntity, Components.MovementSpeed) }
		foamed[enemyEntity] = state
		if state.Speed then EnemyWorld:set(enemyEntity, Components.MovementSpeed, 0) end
		EnemyWorld:set(enemyEntity, Components.Brittle, ability.DamageTaken or 1)
	end

	state.Until = now + ability.Duration
	-- A negative wind-up is the countdown a finished attack recovers through (enemiesUpdate): it drops the swing being
	-- wound up and starts none until it has run out.
	if state.Speed then EnemyWorld:set(enemyEntity, Components.AttackWindup, -ability.Duration) end
	return true
end

local function thaw(enemyEntity: jecs.Entity<any>, state: TFoamed)
	foamed[enemyEntity] = nil
	if not EnemyWorld:contains(enemyEntity) then return end
	if state.Speed then EnemyWorld:set(enemyEntity, Components.MovementSpeed, state.Speed) end
	EnemyWorld:remove(enemyEntity, Components.Brittle)
end

function FoamCannon.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local humanoid = World:get(caster.CharacterEntity, Components.Humanoid)
	if not humanoid then return end
	local root = caster.Root
	local origin = root.Position
	local feetY = getCharacterFeet(root, humanoid, 0).y
	local toAim = Vector3.new(aimPoint.X - origin.X, 0, aimPoint.Z - origin.Z)
	local look = root.CFrame.LookVector
	local direction = if toAim.Magnitude > 0.5 then toAim.Unit else Vector3.new(look.X, 0, look.Z).Unit
	local cosHalf = math.cos(math.rad((ability.AngleDeg or 0) / 2))
	local now = TimeCore.GameClock

	table.clear(candidates)
	table.clear(struckIds)
	EnemiesSpatialHash:QueryRadiusAsPoints(origin.X, origin.Z, ability.Range, collect)
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local aim = EnemyWorld:get(enemyEntity, Components.AimShape)
		local enemyId = EnemyWorld:get(enemyEntity, Components.InstanceId)
		if not position or not aim or not enemyId then continue end
		if math.abs(position.y - feetY) > Tune.HEIGHT then continue end
		local flat = Vector3.new(position.x - origin.X, 0, position.z - origin.Z)
		local distance = flat.Magnitude
		if distance > Tune.NEAR and flat:Dot(direction) < cosHalf * distance then continue end

		-- Foam does not go through a wall.
		local toChest = Vector3.new(position.x, position.y + aim.x, position.z) - origin
		local wall, wallDistance = sightCast(origin, toChest)
		if wall and wallDistance < toChest.Magnitude - Tune.SIGHT_SLACK then continue end

		if not foam(enemyEntity, ability, now) then continue end
		struckIds[#struckIds + 1] = enemyId
	end

	ServerNetworkAbilities.FoamSprayed.FireExcept(caster.Player, caster.InstanceId, aimPoint)
	if #struckIds > 0 then ServerNetworkAbilities.Foamed.FireAll(struckIds, ability.Duration) end
end

function FoamCannon.Step(now: number, _: number, _: number)
	for enemyEntity, state in foamed do
		if now >= state.Until or not EnemyWorld:contains(enemyEntity) then thaw(enemyEntity, state) end
	end
end

function FoamCannon.Clear()
	for enemyEntity, state in foamed do
		thaw(enemyEntity, state)
	end
end

EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>)
	foamed[enemyEntity] = nil
end)

return FoamCannon :: Types.TKind
