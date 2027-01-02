-- The match's field for the equipment's tricks (EquipmentTricksService.SetField): its enemies (one DamageMultiple a
-- blow, survivors shoved by EnemyMovementService), the game clock, the arena's floor, and every blow on a player
-- handed to the tricks through CharacterService. Installed once by MatchService as it starts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local EquipmentTricksService = require(ServerScriptService.GlobalServer.Services.EquipmentTricksService)
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local DebuffsService = require(ServerScriptService.Server.Services.DebuffsService)
local EconomyService = require(ServerScriptService.Server.Services.EconomyService)
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local EnemyMovementService = require(ServerScriptService.Server.Services.EnemyMovementService)
local RoundService = require(ServerScriptService.Server.Services.RoundService)
local WeaponService = require(ServerScriptService.Server.Services.WeaponService)
local passives = require(script.Parent.passives)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkEconomy = Network.Server.Economy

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

-- The standing body whose near side is nearest `center` within `reach` across its floor, its feet and its shape.
local function nearest(center: Vector3, reach: number, except: { [any]: any }?): (jecs.Entity<any>?, Vector3?, vector?)
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(center.X, center.Z, reach + Tune.MAX_BODY_RADIUS, collect)
	local best, bestEntity, bestPosition, bestAim = reach, nil, nil, nil
	for _, enemyEntity in candidates do
		if except and except[enemyEntity] then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or math.abs(position.y - center.Y) > Tune.RISE then continue end
		if (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) <= 0 then continue end
		local aim = EnemyWorld:get(enemyEntity, Components.AimShape)
		local dx, dz = position.x - center.X, position.z - center.Z
		local side = math.sqrt(dx * dx + dz * dz) - (if aim then aim.z else 0)
		if side > best then continue end
		best, bestEntity, bestPosition, bestAim = side, enemyEntity, position, aim
	end
	if not bestEntity or not bestPosition then return nil, nil, nil end

	return bestEntity, Vector3.new(bestPosition.x, bestPosition.y, bestPosition.z), bestAim
end

local function feetOfTarget(target: jecs.Entity<any>): Vector3?
	if not EnemyWorld:contains(target) or (EnemyWorld:get(target, Components.CurrentHealth) or 0) <= 0 then
		return nil
	end
	local position = EnemyWorld:get(target, Components.Position)
	return if position then Vector3.new(position.x, position.y, position.z) else nil
end

-- Every standing body within `reach` of the way from `from` to `to` across its floor (its near side), once a `hit`: one
-- that is in it is passed over, and what is struck goes in it.
local function strikeAlong(wearer: any, from: Vector3, to: Vector3, reach: number, damage: number, hit: { [any]: any })
	if damage <= 0 then return end
	local middle = (from + to) / 2
	local wayX, wayZ = to.X - from.X, to.Z - from.Z
	local lengthSq = wayX * wayX + wayZ * wayZ
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(
		middle.X,
		middle.Z,
		math.sqrt(lengthSq) / 2 + reach + Tune.MAX_BODY_RADIUS,
		collect
	)
	table.clear(struck)
	for _, enemyEntity in candidates do
		if hit[enemyEntity] then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local share = if lengthSq > 0
			then math.clamp(((position.x - from.X) * wayX + (position.z - from.Z) * wayZ) / lengthSq, 0, 1)
			else 0
		if math.abs(position.y - (from.Y + (to.Y - from.Y) * share)) > Tune.RISE then continue end
		if (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) <= 0 then continue end
		local aim = EnemyWorld:get(enemyEntity, Components.AimShape)
		local near = reach + (if aim then aim.z else 0)
		local dx, dz = position.x - (from.X + wayX * share), position.z - (from.Z + wayZ * share)
		if dx * dx + dz * dz > near * near then continue end
		hit[enemyEntity] = true
		struck[#struck + 1] = enemyEntity
	end
	if #struck > 0 then EnemiesService.DamageMultiple(wearer.CharacterEntity, struck, damage) end
	table.clear(struck)
end

local function strikeOne(wearer: any, target: jecs.Entity<any>, damage: number, mark: TData.TDebuffMark?)
	if not EnemyWorld:contains(target) then return end
	one[1] = target
	EnemiesService.DamageMultiple(wearer.CharacterEntity, one, damage)
	if not mark or not EnemyWorld:contains(target) then return end
	if (EnemyWorld:get(target, Components.CurrentHealth) or 0) <= 0 then return end
	one[1] = target
	DebuffsService.Lay(wearer.CharacterEntity, mark, one, damage)
end

local function crowd(center: Vector3, reach: number): (number, Vector3?)
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(center.X, center.Z, reach, collect)
	local count, sum = 0, Vector3.zero
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or math.abs(position.y - center.Y) > Tune.RISE then continue end
		local dx, dz = position.x - center.X, position.z - center.Z
		if dx * dx + dz * dz > reach * reach then continue end
		if (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) <= 0 then continue end
		count += 1
		sum += Vector3.new(position.x, position.y, position.z)
	end

	return count, if count > 0 then sum / count else nil
end

-- A front passing over the bodies (TField.Wave): the ones it has just got to, each shoved from where it stands.
local function wave(
	_wearer: any,
	center: Vector3,
	reach: number,
	shoveOf: (away: number) -> number,
	hop: number,
	hit: { [any]: any }
)
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(center.X, center.Z, reach, collect)
	for _, enemyEntity in candidates do
		if hit[enemyEntity] then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or math.abs(position.y - center.Y) > Tune.RISE then continue end
		local away = Vector3.new(position.x - center.X, 0, position.z - center.Z)
		local distance = away.Magnitude
		if distance > reach then continue end
		if (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) <= 0 then continue end
		hit[enemyEntity] = true
		one[1] = enemyEntity
		EnemyMovementService.Push(one, if distance > 0.1 then away else Vector3.xAxis, shoveOf(distance))
		EnemyMovementService.Toss(one, hop / math.max(EnemyWorld:get(enemyEntity, Components.Mass) or 1, 1))
	end
end

local function jolt(target: jecs.Entity<any>, away: Vector3, shove: number, hop: number)
	if not EnemyWorld:contains(target) or (EnemyWorld:get(target, Components.CurrentHealth) or 0) <= 0 then return end
	one[1] = target
	EnemyMovementService.Push(one, if away.Magnitude > 0.1 then away else Vector3.xAxis, shove)
	EnemyMovementService.Toss(one, hop / math.max(EnemyWorld:get(target, Components.Mass) or 1, 1))
end

-- What a Basic drops this wave, times `kills`, as the player's own kills would pay it.
local function pay(player: Player, kills: number, at: Vector3)
	local each = RoundCore.GetKillGold(DataCore.Enemies.ById[EEnemiesIds.Basic], RoundService.Round)
	local amount = math.round(each * kills * (1 + passives.Get(player, "KillGold")) * RoundService.KillGold)
	EconomyService.AddGold(player, amount, EEconomySources.Equipment, "Mini GOOBER")
	ServerNetworkEconomy.Coins.Fire(player, at :: any, amount, true)
end

local slowed: { jecs.Entity<any> } = {}

local function slow(center: Vector3, reach: number, share: number, seconds: number)
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(center.X, center.Z, reach + Tune.MAX_BODY_RADIUS, collect)
	table.clear(slowed)
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or math.abs(position.y - center.Y) > Tune.RISE then continue end
		local dx, dz = position.x - center.X, position.z - center.Z
		if dx * dx + dz * dz <= reach * reach then slowed[#slowed + 1] = enemyEntity end
	end
	if #slowed > 0 then EnemyMovementService.Slow(slowed, share, seconds) end
	table.clear(slowed)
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
			return characterEntity ~= nil
		end,
		GunDamage = function(player: Player): number
			local gun = WeaponService.HeldGun(player)
			return if gun then gun.Damage / gun.FireInterval * (1 + passives.Get(player, "FireRate")) else 0
		end,
		Strike = strike,
		Sight = function(origin: Vector3, direction: Vector3): RaycastResult?
			return (sightCast(origin, direction))
		end,
		Nearest = nearest,
		FeetOf = feetOfTarget,
		IdOf = function(target: any): number
			return EnemyWorld:get(target, Components.InstanceId) or 0
		end,
		StrikeAlong = strikeAlong,
		StrikeOne = strikeOne,
		Slow = slow,
		Crowd = crowd,
		HealthOf = function(player: Player): (number, number)
			local characterEntity = getCharacterEntityFromPlayer(player)
			if not characterEntity then return 0, 0 end
			return World:get(characterEntity, Components.CurrentHealth) or 0,
				World:get(characterEntity, Components.MaxHealth) or 0
		end,
		Pay = pay,
		Heal = function(player: Player, amount: number)
			local characterEntity = getCharacterEntityFromPlayer(player)
			if characterEntity then CharacterService.Heal(characterEntity, amount) end
		end,
		Boost = function(player: Player, share: number)
			passives.SetTrick(player, "Damage", share)
		end,
		Rate = function(player: Player, share: number)
			passives.SetTrick(player, "FireRate", share)
		end,
		Wave = wave,
		Jolt = jolt,
	})

	EnemiesService.OnEnemyDied:Connect(function(position: any, _, killer: Player?)
		EquipmentTricksService.Killed(Vector3.new(position.x, position.y, position.z), killer)
	end)

	RoundService.OnKillPaid:Connect(function(player: Player, position: any, isJackpot: boolean)
		EquipmentTricksService.Paid(player, Vector3.new(position.x, position.y, position.z), isJackpot)
	end)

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
