-- The creatures with moves of their own (TEnemy.IsCreature: the Spider Queen's cave family, the dig's dinosaurs) as this client draws them:
-- each kind's drawing is its own (Kinds/*, the contract in Types), the twin of its kind in CreaturesService. The bodies
-- themselves are EnemiesController's; this hands a kind its bodies' arrivals, states, moves, hurts and ends, and steps it
-- on the enemies' clock after they are posed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local EnemiesController = require(script.Parent.EnemiesController)
local MatchController = require(script.Parent.MatchController)
local TelegraphController = require(script.Parent.TelegraphController)
local creatureFx = require(script.Parent.Parent.Utils.creatureFx)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local BentMiner = require(script.Kinds.BentMiner)
local BurstTick = require(script.Kinds.BurstTick)
local CartCrab = require(script.Kinds.CartCrab)
local CrystalEye = require(script.Kinds.CrystalEye)
local LongNeck = require(script.Kinds.LongNeck)
local NestWalker = require(script.Kinds.NestWalker)
local Pterodactyl = require(script.Kinds.Pterodactyl)
local RockWorm = require(script.Kinds.RockWorm)
local SkullCrawler = require(script.Kinds.SkullCrawler)
local WebSpinner = require(script.Kinds.WebSpinner)
local Types = require(script.Types)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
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
	[EEnemiesIds.SkullCrawler] = SkullCrawler,
	[EEnemiesIds.WebSpinner] = WebSpinner,
})
-- Each kind once: one that has two bodies (a walker and her eggs) is in KINDS twice, and stepped twice its clock runs double.
local STEPPED: { (dt: number, clock: number) -> () } = {}
do
	local taken: { [Types.TCreatureKind]: true } = {}
	for name, id in EEnemiesIds :: { [string]: number } do
		local kind = KINDS[id]
		if not kind or not kind.Step or taken[kind] then continue end
		taken[kind] = true
		-- A label each: which of them a crowd's frame went to (the benchmark, a phone's trace).
		table.insert(STEPPED, frameLabel(`Creature.{name}`, kind.Step :: any))
	end
end
-- Whose each act is, by its ten (ECreatureActs), for one told of a body this client was never shown.
local ACT_KINDS: { [number]: Types.TCreatureKind } = table.freeze({
	[1] = SkullCrawler,
	[2] = BentMiner,
	[3] = BurstTick,
	[4] = CartCrab,
	[5] = RockWorm,
	[6] = NestWalker,
	[7] = CrystalEye,
	[8] = WebSpinner,
})

local CreaturesController = {}

-- Each creature's kind and state while this client holds it.
local kinds: { [number]: Types.TCreatureKind } = {}
local states: { [number]: number } = {}
-- The last warning each body showed, of the kinds that ask to be told when one is taken back.
local warnings: { [number]: number } = {}

local Creatures = EnemiesController.Creatures

Creatures.Added:Connect(function(id: number, enemyData: TData.TEnemy, at: Vector3, state: number, isArriving: boolean)
	local kind = KINDS[enemyData.Id]
	if not kind then return end
	kinds[id] = kind
	states[id] = state
	if kind.Added then kind.Added(id, enemyData, at, state, isArriving) end
end)

Creatures.Removed:Connect(function(id: number, _: TData.TEnemy, at: Vector3?, killerId: number?)
	local kind = kinds[id]
	if not kind then return end
	kinds[id] = nil
	states[id] = nil
	warnings[id] = nil
	if kind.Removed then kind.Removed(id, at, killerId ~= nil) end
end)

Creatures.Posed:Connect(function(id: number)
	local kind = kinds[id]
	if kind and kind.Posed then kind.Posed(id) end
end)

Creatures.AttackStarted:Connect(function(id: number, _: TData.TEnemy, index: number, attack: TData.TEnemyAttack)
	local kind = kinds[id]
	if kind and kind.AttackStarted then kind.AttackStarted(id, index, attack) end
end)

Creatures.Acted:Connect(function(id: number, act: number, at: Vector3, to: Vector3, seconds: number, other: number)
	if act == ECreatureActs.State then
		local kind, old = kinds[id], states[id]
		if not kind or not old or old == other then return end
		states[id] = other
		if kind.State then kind.State(id, other, old) end
		return
	end

	local kind = ACT_KINDS[act // 10]
	if kind and kind.Acted then kind.Acted(id, act, at, to, seconds, other) end
end)

Creatures.Hurt = function(id: number, _: TData.TEnemy, at: Vector3, from: Vector3?, damage: number): boolean
	local kind = kinds[id]
	return kind ~= nil and kind.Hurt ~= nil and kind.Hurt(id, at, from, damage)
end

Creatures.FallOf = function(id: number): string?
	local kind = kinds[id]
	return if kind and kind.FallOf then kind.FallOf(id) else nil
end

TelegraphController.OnShown:Connect(
	function(
		casterId: number,
		shape: number,
		center: Vector3,
		yaw: number,
		size: number,
		width: number,
		seconds: number,
		warningId: number
	)
		local kind = kinds[casterId]
		if not kind or not kind.Shown then return end
		if kind.Cancelled then warnings[casterId] = warningId end
		kind.Shown(casterId, {
			Id = warningId,
			Kind = shape,
			Center = center,
			Yaw = yaw,
			Size = size,
			Width = width,
			Seconds = seconds,
		})
	end
)

TelegraphController.OnTakenBack:Connect(function(warningId: number)
	-- Rare, and only a few kinds' bodies are in it.
	for id, shown in warnings do
		if shown ~= warningId then continue end
		warnings[id] = nil
		local kind = kinds[id]
		if kind and kind.Cancelled then kind.Cancelled(id, warningId) end
		return
	end
end)

-- The kinds of this map whose effects are still to be built, one piece a frame from the match's start: made by the first
-- blow that breaks the floor, a crater alone was 4 ms on a PC and about 60 on a phone. nil until the match is on.
local cold: { Types.TCreatureKind }? = nil

local function coldKinds(): { Types.TCreatureKind }
	local list = {}
	for _, enemy in DataCore.Enemies.All do
		local kind = KINDS[enemy.Id]
		if not kind or not kind.Warm or table.find(list, kind) then continue end
		if enemy.Maps and not table.find(enemy.Maps, MatchController.MapName) then continue end
		table.insert(list, kind)
	end
	return list
end

local function warmNext()
	if not MatchController.IsRunning then return end
	local list = cold or coldKinds()
	cold = list
	local kind = list[#list]
	if not kind or not creatureFx.Warm() then return end
	if (kind.Warm :: any)() then table.remove(list) end
end

CreaturesController.OnStart = function()
	-- PreRender: the bodies are placed and posed at PreSimulation (EnemiesController), so a line drawn to a bone here is
	-- drawn where the bone is this frame.
	RunService.PreRender:Connect(frameLabel("CreaturesController", function(dt: number)
		local enemyDt = TimeCore.GetEnemyDeltaTime(dt)
		local clock = TimeCore.EnemyClock
		warmNext()
		creatureFx.Step(enemyDt)
		for _, step in STEPPED do
			step(enemyDt, clock)
		end
	end))
end

return Ignis.Register(CreaturesController)
