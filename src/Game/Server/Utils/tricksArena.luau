-- The match's field for the equipment's tricks (EquipmentTricksService.SetField): its enemies (one DamageMultiple a
-- blow, survivors shoved by EnemyMovementService), the game clock, the arena's floor, and every blow on a player
-- handed to the tricks through CharacterService. Installed once by MatchService as it starts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EquipmentTricksService = require(ServerScriptService.GlobalServer.Services.EquipmentTricksService)
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local EnemyMovementService = require(ServerScriptService.Server.Services.EnemyMovementService)
local WeaponService = require(ServerScriptService.Server.Services.WeaponService)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.Shared.Core.TimeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local Tune = table.freeze({
	-- The widest body's half width, so a body whose middle is just outside the reach is still looked at.
	MAX_BODY_RADIUS = 4,
	-- A body this far above or below the blow's floor is on another floor: it is not reached.
	RISE = 7,
})

local tricksArena = {}

local candidates: { jecs.Entity<any> } = {}
local struck: { jecs.Entity<any> } = {}
local feetOf: { [jecs.Entity<any>]: Vector3 } = {}
local one: { jecs.Entity<any> } = table.create(1)

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

local function standing(player: Player): (jecs.Entity<any>?, BasePart?, number?)
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity or not World:has(characterEntity, Tags.Alive) then return nil, nil, nil end
	if (World:get(characterEntity, Components.CurrentHealth) or 0) <= 0 then return nil, nil, nil end
	return characterEntity,
		World:get(characterEntity, Components.HumanoidRootPart),
		World:get(characterEntity, Components.InstanceId)
end

local function strike(wearer: any, center: Vector3, reach: number, damage: number, shove: number)
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(center.X, center.Z, reach + Tune.MAX_BODY_RADIUS, collect)
	table.clear(struck)
	table.clear(feetOf)
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or math.abs(position.y - center.Y) > Tune.RISE then continue end
		local dx, dz = position.x - center.X, position.z - center.Z
		if dx * dx + dz * dz > reach * reach then continue end
		struck[#struck + 1] = enemyEntity
		feetOf[enemyEntity] = Vector3.new(position.x, position.y, position.z)
	end
	if #struck == 0 then return end

	if damage > 0 then EnemiesService.DamageMultiple(wearer.CharacterEntity, struck, damage) end
	if shove > 0 then
		for _, enemyEntity in struck do
			if not EnemyWorld:contains(enemyEntity) then continue end
			if (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) <= 0 then continue end
			local away = feetOf[enemyEntity] - center
			one[1] = enemyEntity
			EnemyMovementService.Push(one, if away.Magnitude > 0.1 then away else Vector3.xAxis, shove)
		end
	end
	table.clear(struck)
	table.clear(feetOf)
end

function tricksArena.Install()
	EquipmentTricksService.SetField({
		Clock = function(): number
			return TimeCore.GameClock
		end,
		IsPaused = function(): boolean
			return TimeCore.IsPaused
		end,
		Standing = standing,
		CanAct = function(player: Player): boolean
			local characterEntity = getCharacterEntityFromPlayer(player)
			return characterEntity ~= nil and not World:has(characterEntity, Tags.Picking)
		end,
		ShotDamage = function(player: Player): number
			local gun = WeaponService.HeldGun(player)
			return if gun then gun.Damage else 0
		end,
		Strike = strike,
		Sight = function(origin: Vector3, direction: Vector3): RaycastResult?
			return (sightCast(origin, direction))
		end,
	})

	-- The enemy whose blow it is: where it stands, so a shield breaks on that side.
	CharacterService.AddGuard(function(characterEntity, player: Player, amount: number, source: any): number
		local position = if source and EnemyWorld:contains(source)
			then EnemyWorld:get(source, Components.Position)
			else nil
		local from = if position then Vector3.new(position.x, position.y, position.z) else nil
		return EquipmentTricksService.Guard(player, characterEntity, amount, from)
	end)
	CharacterService.OnHurt:Connect(function(characterEntity, player: Player, current: number, max: number)
		if max > 0 then EquipmentTricksService.Hurt(player, characterEntity, current / max) end
	end)
end

return tricksArena
