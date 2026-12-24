-- The creatures with moves of their own (TEnemy.IsCreature: the Spider Queen's cave family, the dig's dinosaurs): what each does past a
-- plain attack, decided in its kind (Kinds/*, the contract in Types). They walk, are hurt and die as the crowd does
-- (EnemyMovementService, EnemiesService); this hands a kind its bodies' spawns, moves, hurts and ends, and steps it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local EnemiesService = require(script.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local BentMiner = require(script.Kinds.BentMiner)
local BurstTick = require(script.Kinds.BurstTick)
local CartCrab = require(script.Kinds.CartCrab)
local CrystalEye = require(script.Kinds.CrystalEye)
local LongNeck = require(script.Kinds.LongNeck)
local NestWalker = require(script.Kinds.NestWalker)
local Pterodactyl = require(script.Kinds.Pterodactyl)
local RockWorm = require(script.Kinds.RockWorm)
local WebSpinner = require(script.Kinds.WebSpinner)
local Types = require(script.Types)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local KINDS: { [number]: Types.TCreatureKind } = table.freeze({
	[EEnemiesIds.BentMiner] = BentMiner,
	[EEnemiesIds.BurstTick] = BurstTick,
	[EEnemiesIds.CartCrab] = CartCrab,
	[EEnemiesIds.CrystalEye] = CrystalEye,
	[EEnemiesIds.LongNeck] = LongNeck,
	-- Its eggs are bodies of their own, riding it.
	[EEnemiesIds.NestEgg] = NestWalker,
	[EEnemiesIds.NestWalker] = NestWalker,
	[EEnemiesIds.Pterodactyl] = Pterodactyl,
	[EEnemiesIds.RockWorm] = RockWorm,
	[EEnemiesIds.WebSpinner] = WebSpinner,
})
-- Each kind once: one that has two bodies (a walker and her eggs) is in KINDS twice, and stepped twice its clock runs double.
local STEPPED: { Types.TCreatureKind } = {}
for _, kind in KINDS do
	if kind.Step and not table.find(STEPPED, kind) then table.insert(STEPPED, kind) end
end

local CreaturesService = {}

local function kindOf(entity: any): Types.TCreatureKind?
	local enemyData = EnemyWorld:get(entity, Components.Data)
	return if enemyData then KINDS[enemyData.Id] else nil
end

EnemiesService.BindCreatures({
	Spawned = function(entity: any, enemyData: TData.TEnemy)
		local kind = KINDS[enemyData.Id]
		if kind and kind.Spawned then kind.Spawned(entity, enemyData) end
	end,
	Hurt = function(entity: any, enemyData: TData.TEnemy, inflictorEntity: any?, landed: number)
		local kind = KINDS[enemyData.Id]
		if kind and kind.Hurt then kind.Hurt(entity, inflictorEntity, landed) end
	end,
	Dying = function(entity: any, enemyData: TData.TEnemy, inflictorEntity: any?): boolean
		local kind = KINDS[enemyData.Id]
		return kind ~= nil and kind.Dying ~= nil and kind.Dying(entity, inflictorEntity)
	end,
})

EnemyMovementService.BindOwnMoves({
	MayStart = function(entity: any, index: number, attack: TData.TEnemyAttack, targetId: number): boolean
		local kind = kindOf(entity)
		if not kind then return false end
		return kind.MayStart == nil or kind.MayStart(entity, index, attack, targetId)
	end,
	Started = function(entity: any, index: number, attack: TData.TEnemyAttack, center: vector, targetId: number)
		local kind = kindOf(entity)
		if kind and kind.Started then kind.Started(entity, index, attack, center, targetId) end
	end,
})

EnemiesService.OnEnemyRemoving:Connect(function(entity: any, isKilled: boolean)
	local kind = kindOf(entity)
	if kind and kind.Removing then kind.Removing(entity, isKilled) end
end)

RunService.Heartbeat:Connect(function(dt: number)
	if not EnemyMovementService.IsRunning or TimeCore.IsPaused then return end
	local enemyDt = TimeCore.GetEnemyDeltaTime(dt)
	if enemyDt <= 0 then return end
	debug.profilebegin("Creatures")
	local now = TimeCore.EnemyClock
	for _, kind in STEPPED do
		(kind.Step :: any)(now, enemyDt)
	end
	debug.profileend()
end)

return Ignis.Register(CreaturesService)
