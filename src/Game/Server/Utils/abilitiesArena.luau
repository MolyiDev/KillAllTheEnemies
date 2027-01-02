-- The match's field for the class abilities (AbilityService.SetField): its enemies (one DamageMultiple a blow, moved
-- by EnemyMovementService), the game clock, the arena's floor and nav grid, run Gold and cards, and the kills that fill
-- the ultimate. Installed once by MatchService as it starts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local BossService = require(ServerScriptService.Server.Services.BossService)
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local DebuffsService = require(ServerScriptService.Server.Services.DebuffsService)
local DefenseService = require(ServerScriptService.Server.Services.DefenseService)
local EconomyService = require(ServerScriptService.Server.Services.EconomyService)
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local EnemyMovementService = require(ServerScriptService.Server.Services.EnemyMovementService)
local NavService = require(ServerScriptService.Server.Services.NavService)
local OrderProgressService = require(ServerScriptService.Server.Services.OrderProgressService)
local RelicsService = require(ServerScriptService.Server.Services.RelicsService)
local RoundService = require(ServerScriptService.Server.Services.RoundService)
local bodyWatch = require(script.Parent.bodyWatch)
local passives = require(script.Parent.passives)
local squadShare = require(script.Parent.squadShare)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local BossesQuery = EnemyWorld:query(Components.Position):with(Tags.Boss):cached()

local Tune = table.freeze({
	-- Where a thrown thing lands is looked for on the nav grid at the aim, then this many steps back toward the
	-- thrower: it must stand where enemies can reach it. A floor counts when it is no higher than this over the point
	-- tried.
	LANDING_STEPS = 8,
	FLOOR_TOLERANCE = 3,
})

local abilitiesArena = {}

-- Whether the kills told now are an ability's blow's (Damage, DamageOne), which charge the ultimate more than a gun's:
-- EnemiesService tells them before it returns.
local isAbilityBlow = false

-- The list a spatial hash query is collected into.
local collecting: { any } = {}

local function collect(enemyEntity: any)
	collecting[#collecting + 1] = enemyEntity
end

-- The character's root while it stands (alive, its health above 0), or nil.
local function standingRoot(characterEntity: jecs.Entity<any>): BasePart?
	if not World:contains(characterEntity) or not World:has(characterEntity, Tags.Alive) then return nil end
	if (World:get(characterEntity, Components.CurrentHealth) or 0) <= 0 then return nil end
	return World:get(characterEntity, Components.HumanoidRootPart)
end

-- A standing character every client knows, where the crowd can reach it.
local function caster(player: Player): (jecs.Entity<any>?, BasePart?, number?)
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity or bodyWatch.IsOut(player) then return nil, nil, nil end
	local root = standingRoot(characterEntity)
	local instanceId = World:get(characterEntity, Components.InstanceId)
	if not root or not instanceId then return nil, nil, nil end
	return characterEntity, root, instanceId
end

-- The floor a thing thrown at `target` comes down on: the nav grid's under the aim, or the nearest one found walking
-- back toward the thrower, or the thrower's own feet. Never a blocked node (a barricade stands there) and never a
-- point off the grid, where no enemy could get to it.
local function landing(feet: vector, target: Vector3): vector
	if domes.IsAny() then target = domes.Clip(feet, target, 0.5) :: any end
	local nav = ArenaCore.Nav
	if not nav then return vector.create(target.X, ArenaCore.FlatY, target.Z) end

	local from = Vector3.new(feet.x, feet.y, feet.z)
	local to = Vector3.new(target.X, math.max(target.Y, feet.y), target.Z)
	for step = 0, Tune.LANDING_STEPS - 1 do
		local point = to:Lerp(from, step / Tune.LANDING_STEPS)
		local node = ArenaCore.NodeAt(nav, point.X, point.Y, point.Z, Tune.FLOOR_TOLERANCE)
		if node == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, node) ~= 0 then continue end
		return vector.create(point.X, ArenaCore.NodeHeight(nav, node), point.Z)
	end

	return feet
end

-- `isBlow`: a blow landing there, which breaks what is part of the map too (Tags.Scenery); without it, monsters alone,
-- for whatever picks who to go for.
local function bodies(center: Vector3, radius: number, out: { any }, isBlow: boolean?): { any }
	table.clear(out)
	collecting = out
	EnemiesSpatialHash:QueryRadiusAsPoints(center.X, center.Z, radius, collect)
	if isBlow then return out end
	for index = #out, 1, -1 do
		if not EnemyWorld:has(out[index], Tags.Scenery) then continue end
		out[index] = out[#out]
		out[#out] = nil
	end
	return out
end

local function bosses(out: { any }): { any }
	table.clear(out)
	for enemyEntity in BossesQuery do
		out[#out + 1] = enemyEntity
	end

	return out
end

local function feet(enemyEntity: any): vector?
	return if EnemyWorld:contains(enemyEntity) then EnemyWorld:get(enemyEntity, Components.Position) else nil
end

local function shape(enemyEntity: any): vector?
	return if EnemyWorld:contains(enemyEntity) then EnemyWorld:get(enemyEntity, Components.AimShape) else nil
end

local function isLiving(enemyEntity: any): boolean
	if not EnemyWorld:contains(enemyEntity) then return false end
	return (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) > 0
end

local function isBoss(enemyEntity: any): boolean
	return EnemyWorld:contains(enemyEntity) and EnemyWorld:has(enemyEntity, Tags.Boss)
end

local function isFixed(enemyEntity: any): boolean
	local data = if EnemyWorld:contains(enemyEntity) then EnemyWorld:get(enemyEntity, Components.Data) else nil
	return data ~= nil and data.BaseMovementSpeed <= 0
end

-- What EnemyMovementService.Fling refuses for good: a boss, a rooted or unstoppable body, one that flies by itself.
local function isGrounded(enemyEntity: any): boolean
	if not EnemyWorld:contains(enemyEntity) then return false end
	if isBoss(enemyEntity) or EnemyWorld:has(enemyEntity, Tags.Rooted) then return true end
	local data = EnemyWorld:get(enemyEntity, Components.Data)
	return data ~= nil and (data.IsUnstoppable == true or data.Flight ~= nil)
end

-- Every standing player's character as a caster (a player picking an upgrade too: a heal can still reach them).
local function standing(out: { any }): { any }
	table.clear(out)
	for _, player in Players:GetPlayers() do
		local characterEntity = getCharacterEntityFromPlayer(player)
		local root = if characterEntity then standingRoot(characterEntity) else nil
		local instanceId = if characterEntity then World:get(characterEntity, Components.InstanceId) else nil
		if not characterEntity or not root or not instanceId then continue end
		out[#out + 1] = { Player = player, CharacterEntity = characterEntity, InstanceId = instanceId, Root = root }
	end

	return out
end

local function power(): number
	return RoundCore.GetAbilityScale(math.max(RoundService.Round, 1))
end

-- A caster's blow on `count` bodies: they are in the fight (squadShare).
local function fought(characterEntity: jecs.Entity<any>?, count: number)
	if not characterEntity or count == 0 or not World:contains(characterEntity) then return end
	local player = getPlayerFromCharacterEntity(characterEntity)
	if player then squadShare.Fought(player) end
end

function abilitiesArena.Install()
	AbilityService.SetField({
		Clock = function(): number
			return TimeCore.GameClock
		end,
		IsPaused = function(): boolean
			return TimeCore.IsPaused
		end,
		Caster = caster,
		Root = standingRoot,
		Pay = function(player: Player, gold: number, name: string): boolean
			return EconomyService.TrySpendGold(player, gold, EEconomySources.Ability, name)
		end,
		Stat = passives.Get,
		Count = function(player: Player, metric)
			OrderProgressService.Add(player, metric, 1)
		end,
		QuickSeconds = nil,
		BossScale = function(): number
			return RoundCore.GetBossPartyScale(#Players:GetPlayers())
		end,
		WaveScale = function(): number
			local _, damage = RoundCore.GetScales(math.max(RoundService.Round, 1))
			return damage
		end,
		Power = power,
		OverkillRatio = EnemiesService.OVERKILL_DAMAGE_RATIO,

		FloorY = ArenaCore.GetFloorY,
		Landing = landing,
		Sight = function(origin: Vector3, direction: Vector3): (RaycastResult?, number)
			return sightCast(origin, direction)
		end,

		Bodies = bodies,
		Bosses = bosses,
		Feet = feet,
		Shape = shape,
		Id = function(enemyEntity: any): number?
			return if EnemyWorld:contains(enemyEntity) then EnemyWorld:get(enemyEntity, Components.InstanceId) else nil
		end,
		IsLiving = isLiving,
		IsBoss = isBoss,
		IsFixed = isFixed,
		IsGrounded = isGrounded,
		MaxHealth = function(enemyEntity: any): number
			return if EnemyWorld:contains(enemyEntity)
				then EnemyWorld:get(enemyEntity, Components.MaxHealth) or 0
				else 0
		end,
		Health = function(enemyEntity: any): number
			return if EnemyWorld:contains(enemyEntity)
				then EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0
				else 0
		end,
		Velocity = function(enemyEntity: any): vector?
			return if EnemyWorld:contains(enemyEntity) then EnemyWorld:get(enemyEntity, Components.Velocity) else nil
		end,

		-- An ability's blow is a hit its caster's relics answer (RelicsService.Hit), as a weapon's is.
		Damage = function(characterEntity: jecs.Entity<any>?, enemyEntities: { any }, damage: number, isTick: boolean?)
			fought(characterEntity, #enemyEntities)
			damage *= power()
			isAbilityBlow = true
			EnemiesService.DamageMultiple(characterEntity, enemyEntities, damage, false, isTick)
			isAbilityBlow = false
			-- A burn's beat is no hit: twice a second on a whole crowd, a relic would answer every one.
			if not isTick then RelicsService.Hit(characterEntity, nil, enemyEntities, damage) end
		end,
		DamageOne = function(characterEntity: jecs.Entity<any>?, enemyEntity: any, damage: number)
			fought(characterEntity, 1)
			isAbilityBlow = true
			EnemiesService.Damage(characterEntity, enemyEntity, damage)
			isAbilityBlow = false
			RelicsService.HitOne(characterEntity, nil, enemyEntity, damage)
		end,
		Toss = EnemyMovementService.Toss,
		Push = EnemyMovementService.Push,
		Fling = EnemyMovementService.Fling,
		Reach = function(from: vector, way: Vector3, longest: number): number
			return EnemyMovementService.RunLength(from, vector.create(way.X, 0, way.Z), longest)
		end,
		Slow = EnemyMovementService.Slow,
		Carry = EnemyMovementService.Carry,
		Speed = function(enemyEntity: any): number?
			return EnemyWorld:get(enemyEntity, Components.MovementSpeed)
		end,
		SetSpeed = function(enemyEntity: any, speed: number)
			EnemyWorld:set(enemyEntity, Components.MovementSpeed, speed)
		end,
		SetBrittle = function(enemyEntity: any, share: number?)
			if share then
				EnemyWorld:set(enemyEntity, Components.Brittle, share)
			else
				EnemyWorld:remove(enemyEntity, Components.Brittle)
			end
		end,
		Curse = DebuffsService.HoldCurse,
		-- A negative wind-up is the countdown a finished attack recovers through (enemiesUpdate): it drops the swing
		-- being wound up and starts none until it has run out.
		Calm = function(enemyEntity: any, seconds: number)
			EnemyWorld:set(enemyEntity, Components.AttackWindup, -seconds)
		end,
		SlowBoss = BossService.Slow,
		SetLure = EnemyMovementService.SetLure,
		ClearLure = EnemyMovementService.ClearLure,
		Unfooled = BossService.Unfooled,
		PlaceWard = DefenseService.PlaceWard,
		RemoveWard = DefenseService.RemoveWard,
		RestoreWard = DefenseService.RestoreWard,
		HealWard = DefenseService.HealWard,
		WardSpot = DefenseService.WardSpot,
		HoldWard = DefenseService.HoldWard,
		FreeHold = DefenseService.FreeHold,

		AddMaxHealth = CharacterService.AddMaxHealth,
		Shield = CharacterService.Shield,
		Standing = standing,
		HealthOf = function(player: Player): (number, number)
			local characterEntity = getCharacterEntityFromPlayer(player)
			if not characterEntity or not World:contains(characterEntity) then return 0, 0 end
			return World:get(characterEntity, Components.CurrentHealth) or 0,
				World:get(characterEntity, Components.MaxHealth) or 0
		end,
		Heal = function(player: Player, amount: number, healer: Player?)
			local characterEntity = getCharacterEntityFromPlayer(player)
			if not characterEntity then return end
			local given = CharacterService.Heal(characterEntity, amount)
			-- A teammate's health really given back: its healer is in the fight, and it counts for a boss's chest.
			if not healer or not healer.Parent or healer == player or given <= 0 then return end
			squadShare.Fought(healer)
			local max = World:get(characterEntity, Components.MaxHealth) or 0
			if max > 0 then EnemiesService.CreditBossHeal(healer, given / max) end
		end,
	})

	EnemiesService.OnEnemyKilled:Connect(function(killerPlayer: Player?, count: number)
		local charge = RoundCore.GetUltimateCharge(math.max(RoundService.Round, 1), isAbilityBlow)
		AbilityService.Killed(killerPlayer, count * charge)
	end)
	EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: any)
		AbilityService.BodyRemoving(enemyEntity)
	end)
	-- What a cast does to the blows its caster takes (a Frenzy's).
	CharacterService.AddGuard(function(_, player: Player, amount: number): number
		return AbilityService.Guard(player, amount)
	end)
	-- Every monster's blow, the hurt window's too: a statue answers each bite, so its Gargoyle does (Stone Heart).
	CharacterService.OnStruck:Connect(function(_, player: Player, source: any)
		AbilityService.Struck(player, source)
	end)
end

return abilitiesArena
