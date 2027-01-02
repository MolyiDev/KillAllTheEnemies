-- The giants of the great pool (PlanDeep.md section 2; the contract with the clients is GiantCore's header): what they all do.
-- BossService owns the body and lends its tools (Bind); one that has TEnemyBoss.Giant is stepped here and by nothing else of any
-- other boss's: he never walks, turns by BossService's clips, finishes a player or shields himself. Which move he makes and what
-- it does is his kind's (Kinds, by the contract in Types.TKind); what the kinds share is Watch (whom he fights), Blows (his warned
-- shapes and circles), Lava (what lies after them) and Wall (what his body is to run into).
--
-- A new move goes by FIGHT.md's floor: 0.45 s or more to spare for whoever starts 0.3 s after its mark at 22 studs a second
-- (tools/lune/giant.luau measures it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local arenaMap = require(ServerScriptService.Server.Utils.arenaMap)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local TData = require(ReplicatedStorage.Types.TData)
local Crystal = require(script.Kinds.Crystal)
local Molten = require(script.Kinds.Molten)
local Shattered = require(script.Kinds.Shattered)
local Lava = require(script.Lava)
local Types = require(script.Types)
local Wall = require(script.Wall)
local Watch = require(script.Watch)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local coreGiant = {}

local KINDS: { [string]: Types.TKind } = {
	Crystal = Crystal :: any,
	Molten = Molten :: any,
	Shattered = Shattered :: any,
	Core = Shattered.Core :: any,
}

local Tune = table.freeze({
	-- His health is held this share of a line he has yet to answer: under it, so it counts as crossed.
	STOP_SHARE = 0.999,
	-- One whose hands break out of the floor beside him: whoever stands this near one is stood this far from Root instead.
	HAND_NEAR = 9,
	HAND_OUT = 35,
})

local tools: Types.TTools = nil :: any
-- What each giant's body is to run into, by his entity, from his arrival until he is gone.
local walls: { [any]: Wall.TWall } = {}
-- Whose hand, or whatever else of a giant is hit apart from him, each body is, with its health as last read.
type TPart = { Body: Types.TBody, Health: number }
local parts: { [any]: TPart } = {}
local isListening = false
local lentField: Types.TField? = nil

export type TGiant = Types.TGiant

function coreGiant.Bind(lent: Types.TTools)
	tools = lent
	for _, kind in KINDS do
		kind.Bind(lent, coreGiant)
	end
end

-- The ground past wave 20 hands over its burn and its flood as it loads.
function coreGiant.BindField(field: Types.TField)
	lentField = field
	Lava.Bind(field)
	for _, kind in KINDS do
		if kind.BindField then kind.BindField(field) end
	end
end

-- ============================== What stands ==============================

-- Once, at the first giant: nothing of this runs in a match without one.
local function listen()
	if isListening then return end
	isListening = true
	EnemiesService.OnEventHit:Connect(function(struck: any, inflictor: any, isKilled: boolean)
		local part = parts[struck]
		if not part then return end
		local body = part.Body
		local health = if isKilled then 0 else EnemyWorld:get(struck, Components.CurrentHealth) or 0
		local taken = math.max(part.Health - health, 0)
		part.Health = health
		local giant = body.Giant
		if giant and giant.Kind.Hurt then giant.Kind.Hurt(body, giant, struck, inflictor, taken, isKilled) end
	end)
	EnemiesService.OnEnemyRemoving:Connect(function(entity: any)
		parts[entity] = nil
		local wall = walls[entity]
		walls[entity] = nil
		if wall then Wall.Free(wall) end
	end)
end

-- The squad he comes at, 1 to 4: his health and his hands' are by it, as every boss's health is by who is there as it comes.
local function partyNow(): number
	return math.clamp(#Players:GetPlayers(), 1, 4)
end

-- Whoever stands in his pool as he comes (or, `hasHands`, where his hands break out) is stood round it, and the crowd's bodies
-- there past them.
local function clearPool(root: vector, bossEntity: any, hasHands: boolean)
	local yawNow = EnemyWorld:get(bossEntity, Components.Yaw) or 0
	for _, rootPart in World:query(Components.HumanoidRootPart):with(Tags.Character) do
		local at = rootPart.Position
		local feet = vector.create(at.X, at.Y, at.Z)
		local degrees, out = Watch.Round(root, feet)
		local far = if out < GiantCore.CLEAR_RADIUS then GiantCore.CLEAR_RADIUS else nil
		for side = 1, if hasHands then 2 else 0 do
			local offset = (feet - GiantCore.HandHome(root, yawNow, side)) * vector.create(1, 0, 1)
			if vector.magnitude(offset) < Tune.HAND_NEAR then far = Tune.HAND_OUT end
		end
		if not far then continue end
		local yaw = math.rad(degrees)
		local x = root.x + math.sin(yaw) * far
		local z = root.z + math.cos(yaw) * far
		local up = math.max(at.Y, root.y + 3)
		rootPart.AssemblyLinearVelocity = Vector3.zero
		rootPart.CFrame = CFrame.lookAt(Vector3.new(x, up, z), Vector3.new(root.x, up, root.z))
	end

	local moved: { [any]: vector } = {}
	for entity, position, data in EnemyWorld:query(Components.Position, Components.Data):with(Tags.Enemy) do
		if entity == bossEntity or data.IsBoss or data.IsProp or data.Treasure then continue end
		if EnemyWorld:has(entity, Tags.Scenery) or EnemyWorld:has(entity, Tags.Submerged) then continue end
		local degrees, out = Watch.Round(root, position)
		if out >= GiantCore.CLEAR_RADIUS then continue end
		local yaw = math.rad(degrees + math.random(-20, 20))
		local far = GiantCore.CLEAR_RADIUS + 1 + math.random() * 10
		local spot = root + vector.create(math.sin(yaw), 0, math.cos(yaw)) * far
		moved[entity] = vector.create(spot.x, tools.FloorAt(spot.x, spot.z, root.y), spot.z)
	end
	-- Past the query: moving one writes what it reads.
	for entity, spot in moved do
		EnemiesService.Resurface(entity, spot, true)
	end
end

-- Where a giant comes up on the map being played: his Root and the yaw he first faces. nil on a map without a pool.
function coreGiant.StageOf(): (vector?, number)
	local mapName = arenaMap.Placed()
	local pool = if mapName then DeepCore.PoolOf(mapName) else nil
	if not pool then return nil, 0 end
	return pool.Center :: any, math.rad(pool.Face)
end

-- His body `entity` is up at his stage (BossIntroService): from now it is to be run into, and nobody stands in his pool.
function coreGiant.Arrive(entity: any, root: vector)
	listen()
	if walls[entity] then return end
	walls[entity] = Wall.Stand(root)
	local data = EnemyWorld:get(entity, Components.Data)
	local kind = if data and data.Boss then data.Boss.Giant else nil
	local heads = if kind then KINDS[kind].Heads else nil
	if heads then
		local scale = heads[partyNow()]
		EnemyWorld:set(entity, Components.MaxHealth, (EnemyWorld:get(entity, Components.MaxHealth) or 0) * scale)
		EnemyWorld:set(
			entity,
			Components.CurrentHealth,
			(EnemyWorld:get(entity, Components.CurrentHealth) or 0) * scale
		)
	end
	clearPool(root, entity, kind == "Shattered" or kind == "Core")
end

-- Something of his of its own (a hand, a prism), type `dataId`, standing at `at` with `health`: what hits it is told to his kind
-- (TKind.Hurt). Its entity and instance id, nil when nothing more fits in the arena.
function coreGiant.StandPart(body: Types.TBody, dataId: number, at: vector, health: number): (any, number?)
	local instanceId, entity = EnemiesService.Spawn(dataId, at, nil, nil, nil, nil, true)
	if not instanceId or not entity then return nil, nil end
	EnemyWorld:set(entity, Components.MaxHealth, health)
	EnemyWorld:set(entity, Components.CurrentHealth, health)
	EnemyWorld:remove(entity, Components.Immunity)
	EnemyWorld:add(entity, Tags.Rooted)
	EnemyWorld:add(entity, Tags.Cursed)
	parts[entity] = { Body = body, Health = health }
	EnemiesService.ShowBodyToEveryone(instanceId)
	return entity, instanceId
end

-- Its health is `health` from now by his own doing: nobody's shot took or gave the difference.
function coreGiant.SetPartHealth(entity: any, health: number)
	EnemyWorld:set(entity, Components.CurrentHealth, health)
	local part = parts[entity]
	if part then part.Health = health end
end

-- Deferred: it may be asked inside his own removal.
function coreGiant.TakePart(entity: any)
	parts[entity] = nil
	task.defer(function()
		if EnemyWorld:contains(entity) then EnemiesService.Remove(entity, true) end
	end)
end

-- ============================== His body ==============================

-- Kept for a body as BossService takes it in; nil for any boss that is no giant.
function coreGiant.New(entity: any, kit: TData.TEnemyBoss, root: vector): Types.TGiant?
	local kind = if kit.Giant then KINDS[kit.Giant] else nil
	if not kind then return nil end
	coreGiant.Arrive(entity, root)
	local mapName = arenaMap.Placed()
	local pool = if mapName then DeepCore.PoolOf(mapName) else nil
	return {
		Kind = kind,
		Root = root,
		Facing = math.deg(EnemyWorld:get(entity, Components.Yaw) or 0),
		Rocks = if pool then pool.Rocks else {},
		Party = partyNow(),
		Watch = Watch.New(),
		Lava = Lava.New(kind.Patches),
		Turning = nil,
		BusyUntil = 0,
		Lines = 0,
		StopAt = -1,
		Moves = 0,
		BareUntil = 0,
		State = nil,
	}
end

function coreGiant.SetPhase(body: Types.TBody, phase: number)
	local state = EnemiesService.GetState(body.Entity)
	EnemiesService.SetState(body.Entity, bit32.replace(state, phase, 0, 3))
end

-- He begins clip `name` now, facing where he does. Its place in his Attacks is what the clients are told.
function coreGiant.Play(body: Types.TBody, giant: Types.TGiant, name: string, to: vector?)
	for index, attack in body.Data.Attacks do
		if attack.AnimationName ~= name then continue end
		tools.FireMove(body, EBossMoves.Attack, index, giant.Root, to or giant.Root, math.rad(giant.Facing), 1)
		return
	end
	error(`{body.Data.Name} has no clip {name}`)
end

function coreGiant.Face(body: Types.TBody, giant: Types.TGiant, degrees: number)
	giant.Facing = Watch.Off(degrees, 0)
	tools.Place(body, giant.Root, math.rad(giant.Facing))
end

-- Round by `degrees` (one of GiantCore's turns, either way) on his turn clip, then `run`.
function coreGiant.Turn(body: Types.TBody, giant: Types.TGiant, now: number, degrees: number, run: () -> ())
	giant.Turning = { From = giant.Facing, Degrees = degrees, StartedAt = now, Run = run }
	giant.BusyUntil = math.huge
	local yaw = math.rad(giant.Facing + degrees)
	local ahead = giant.Root + vector.create(math.sin(yaw), 0, math.cos(yaw))
	tools.FireMove(body, EBossMoves.Turn, 0, giant.Root, ahead, math.rad(degrees), GiantCore.TURN_TEMPO)
end

-- Under the lava, out of reach of everything, or up out of it again.
function coreGiant.Sink(body: Types.TBody, giant: Types.TGiant, isUnder: boolean)
	local entity = body.Entity
	if isUnder == EnemyWorld:has(entity, Tags.Submerged) then return end
	if isUnder then
		EnemyWorld:set(entity, Components.Immunity, 1e9)
		EnemyWorld:add(entity, Tags.Submerged)
		EnemiesSpatialHash:Remove(entity)
		return
	end
	EnemyWorld:remove(entity, Tags.Submerged)
	EnemyWorld:remove(entity, Components.Immunity)
	EnemiesSpatialHash:AddAABB(entity, giant.Root, EnemyWorld:get(entity, Components.HalfExtents) :: vector)
end

-- His Heart is bare for `seconds` from now: all that hits him does GiantCore.HEART_SCALE times as much.
function coreGiant.Bare(body: Types.TBody, giant: Types.TGiant, now: number, seconds: number)
	giant.BareUntil = now + seconds
	EnemyWorld:set(body.Entity, Components.HitShare, GiantCore.HEART_SCALE)
	tools.FireMove(body, EBossMoves.HeartBare, 0, giant.Root, giant.Root, seconds)
end

local function cover(body: Types.TBody, giant: Types.TGiant)
	giant.BareUntil = 0
	EnemyWorld:remove(body.Entity, Components.HitShare)
end

-- Off his move, with everything it had yet to do.
function coreGiant.BreakOff(body: Types.TBody, giant: Types.TGiant)
	tools.Cancel(body)
	giant.Turning = nil
	if giant.BareUntil > 0 then cover(body, giant) end
	tools.FireMove(body, EBossMoves.BreakOff, 0, giant.Root, giant.Root, math.rad(giant.Facing))
end

-- No blow takes him past a line he has not answered (Components.HealthStop).
local function updateStop(body: Types.TBody, giant: Types.TGiant)
	if giant.StopAt == giant.Lines then return end
	-- (Asked for again at the same line, as his slabs go: nothing was answered.)
	if giant.StopAt >= 0 then giant.Moves = 0 end
	giant.StopAt = giant.Lines
	local line = giant.Kind.Lines[giant.Lines + 1]
	if line then
		local maxHealth = EnemyWorld:get(body.Entity, Components.MaxHealth) or 0
		EnemyWorld:set(body.Entity, Components.HealthStop, line * maxHealth * Tune.STOP_SHARE)
	else
		EnemyWorld:remove(body.Entity, Components.HealthStop)
	end
end

local function stepTurn(body: Types.TBody, giant: Types.TGiant, turning: Types.TTurning, now: number)
	local seconds = (now - turning.StartedAt) / GiantCore.TURN_TEMPO
	coreGiant.Face(
		body,
		giant,
		turning.From + turning.Degrees * GiantCore.TurnShare(turning.Degrees, seconds, body.Kit.Giant)
	)
	if seconds < GiantCore.TurnLength(turning.Degrees, body.Kit.Giant) then return end
	giant.Turning = nil
	turning.Run()
end

-- Once a frame while he is up, `share` of his health left.
function coreGiant.Step(body: Types.TBody, giant: Types.TGiant, now: number, dt: number, share: number)
	local kind = giant.Kind
	if giant.State == nil then giant.State = kind.New(body, giant, now) end
	Watch.Step(giant.Watch, tools, now)
	local outFor = if lentField then lentField.OutFor else nil
	if outFor then Watch.Outs(giant.Watch, giant.Root, outFor, DeepCore.Burst.OUT_SECONDS) end
	Lava.Step(giant.Lava, giant.Watch, giant.Root, now, dt)
	if giant.BareUntil > 0 and now >= giant.BareUntil then cover(body, giant) end
	updateStop(body, giant)
	kind.Step(body, giant, now)

	local turning = giant.Turning
	if turning then
		stepTurn(body, giant, turning, now)
		return
	end
	-- Between moves, with somebody standing: he idles over a squad that is down.
	if now < giant.BusyUntil or #giant.Watch.List == 0 then return end
	local name = body.Forced
	if name then
		body.Forced = nil
		if kind.Force(body, giant, now, name) then return end
	end
	local line = kind.Lines[giant.Lines + 1]
	if line and share <= line and giant.Moves >= kind.Between then
		kind.Answer(body, giant, now, giant.Lines + 1)
		return
	end
	kind.Choose(body, giant, now)
end

-- A player who comes late is told what of him stands and lies (GiantCore's header).
function coreGiant.Tell(body: Types.TBody, giant: Types.TGiant, player: Player, now: number)
	Lava.Tell(tools, body, giant.Lava, giant.Root, now, player)
	if giant.BareUntil > now then
		tools.TellMove(player, body, EBossMoves.HeartBare, 0, giant.Root, giant.Root, giant.BareUntil - now, 1)
	end
	if giant.State ~= nil then giant.Kind.Tell(body, giant, now, player) end
end

-- He is gone, or handed to his ending: what else of his stands goes with him, and his lava cools.
function coreGiant.Clear(body: Types.TBody, giant: Types.TGiant)
	if giant.State ~= nil then giant.Kind.Clear(body, giant) end
	giant.Turning = nil
	for _, patch in giant.Lava.Patches do
		tools.FireMove(body, EBossMoves.LavaCools, patch.Number, patch.At, patch.To or patch.At, 1)
	end
	table.clear(giant.Lava.Patches)
	Lava.Fall(tools, body, giant.Lava, giant.Root, GiantCore.Crystal.Drink.Falls)
end

return coreGiant
