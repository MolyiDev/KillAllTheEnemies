-- Drives the crowd: every TimeCore.FIXED_DT it tells NavService where the characters stand, runs enemiesUpdate over
-- the whole crowd, and streams each player the positions inside his camera.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local AOIService = require(script.Parent.AOIService)
local CharacterService = require(script.Parent.CharacterService)
local DefenseService = require(script.Parent.DefenseService)
local EnemiesService = require(script.Parent.EnemiesService)
local EnemyAttacksService = require(script.Parent.EnemyAttacksService)
local NavService = require(script.Parent.NavService)
local crowdTactics = require(ServerScriptService.Server.Utils.crowdTactics)
local enemiesUpdate = require(ServerScriptService.Server.Utils.enemiesUpdate)
local runAhead = require(ServerScriptService.Server.Utils.runAhead)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local BannerCore = require(ReplicatedStorage.Shared.Core.BannerCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local leapArc = require(ReplicatedStorage.Shared.Utils.leapArc)
local EnemyPacker = require(ReplicatedStorage.Shared.Packers.EnemyPacker)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local isRealPoint = require(ReplicatedStorage.GlobalShared.Utils.isRealPoint)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkEnemies = Network.Server.Enemies
local ServerNetworkBosses = Network.Server.Bosses
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

-- The order here is the order enemiesUpdate destructures. Immunity is not in it: a fresh body walks.
local WalkQuery = EnemyWorld:query(
	Components.Position,
	Components.Velocity,
	Components.Force,
	Components.Radius,
	Components.HalfExtents,
	Components.Mass,
	Components.AttackWindup,
	Components.AttackCount,
	Components.MovementSpeed,
	Components.Yaw,
	Components.InstanceId,
	Components.Data
)
	:with(Tags.Enemy)
	:without(Tags.Submerged)
	:cached()

local FrozenQuery = EnemyWorld:query(Components.InstanceId, Components.Position, Components.Yaw, Components.Data)
	:with(Tags.Enemy)
	:cached()

-- Bodies that go to graves on their own (a Wrap's), with what each raises.
local BearersQuery = EnemyWorld:query(Components.Position):with(Tags.Enemy, Tags.Banner):cached()
local SeekersQuery = EnemyWorld:query(Components.Position, Components.AttackWindup, Components.Data)
	:with(Tags.Enemy)
	:without(Tags.Submerged)
	:cached()

-- Only a character every client knows (it has its InstanceId) and alive can be a target.
local CharactersQuery = World:query(Components.HumanoidRootPart, Components.Humanoid, Components.InstanceId)
	:with(Tags.Character, Tags.Alive)
	:cached()

-- A player's run is read smoothed over about this many seconds, by the crowd and the bosses: one frame's
-- velocity is a jump, a dodge's first step or a knockback, and a prediction off it goes to the wrong side.
local RUN_SMOOTHING = runAhead.SMOOTHING
-- A run slower than this (studs a second) has no way to turn: a standing player's jitter is not a circle.
local RUN_TURNING = 4
-- A shove is spent a tick at a time: this share of what is left, until under PUSH_REST studs are. Counted in ticks,
-- not seconds, so a shove travels the same distance wherever in a tick it lands.
local PUSH_SHARE = 0.5
local PUSH_REST = 0.25
-- A body an event throws starts nothing for this long (enemy seconds): a swing started mid-throw would hold it on its
-- warning, the throw's shove thrown away (a toss is in the air ~0.3 s, a shove spent in ~0.7 s).
local THROWN_SECONDS = 0.8
-- A crowd body's Charge (TEnemyAttack.HoldSeconds): its run ends in a skid this far past the line's end, slowing all the
-- way; it reaches into a player its half-width plus REACH ahead, or half its line's width plus WIDTH_SLACK to the side; whoever it runs into flies along its way, up and
-- out of its lane (studs a second); a monster in its lane is shoved RUSH_SHOVE studs out of it, half as far ahead.
local Rush = table.freeze({
	SKID_STUDS = 3.5,
	SKID_SECONDS = 0.45,
	REACH = 1.5,
	WIDTH_SLACK = 0.5,
	KNOCK_ALONG = 46,
	KNOCK_UP = 30,
	KNOCK_SIDE = 16,
	SHOVE = 4,
})
-- A wrapper looks this far for a grave to walk to (its Wrap starts once it stands in its Range of one).
local SEEK_RANGE = 45

local EnemyMovementService = {}

-- Off between runs, so a cleared arena does nothing at all.
EnemyMovementService.IsRunning = false
-- Nobody of them walks or strikes while it holds, and the clocks run on (The Core's ending).
EnemyMovementService.IsHeld = false

-- The studs each shoved body still has to travel, for a Mass of 1.
local pushes: { [any]: vector } = {}
-- Spots the crowd goes for as it goes for a character (SetLure), by an id no character has.
type TLure = { Feet: vector, OnStruck: (crusher: any?) -> (), OnSeen: ((takers: { any }) -> ())? }
local lures: { [number]: TLure } = {}
local aggroCounts: { [number]: number } = {}
-- Crowd bodies leaping (a Pounce, TEnemyAttack.LeaveShare): from where they stood onto their warning's middle, carried
-- from LeaveAt to LandAt on the enemy clock, straight across, and really up in the air by Height (leapArc) at its top.
type TLeap = { From: vector, To: vector, LeaveAt: number, LandAt: number, Height: number }
local leaps: { [any]: TLeap } = {}
-- Bodies flung high by an ability (Fling), on their way down to where they land: as a leap, carried across and up its
-- arc on the enemy clock, `OnDown` told the frame it is down.
type TFling = { From: vector, To: vector, LeaveAt: number, LandAt: number, Height: number, OnDown: () -> () }
local flings: { [any]: TFling } = {}
local landed: { () -> () } = {}
-- Crowd bodies charging: down their line (From, Direction, Length) from RunAt to EndAt at Speed, sliding SKID_STUDS on
-- to SkidAt, then held facing the run (TTick.Locks) until HoldUntil. Telegraph is their warning: only what it covers is
-- hit, each player once.
type TRush = {
	Telegraph: number,
	From: vector,
	Direction: vector,
	Length: number,
	Speed: number,
	RunAt: number,
	EndAt: number,
	SkidAt: number,
	HoldUntil: number,
	Damage: number,
	Width: number,
	Hit: { [any]: boolean },
}
local rushes: { [any]: TRush } = {}
-- Each type's Wrap, for the types that go to graves.
local SEEKS: { [number]: TData.TEnemyAttack } = {}
for _, enemyData in DataCore.Enemies.Every do
	for _, attack in enemyData.Attacks do
		if attack.Kind == "Wrap" and attack.Raises then SEEKS[enemyData.Id] = attack end
	end
end
-- Bodies held facing their run (TTick.Locks).
local locks: { [any]: number } = {}
-- Bodies sent to a spot of their own (SetGoal), beside the wrappers' graves.
local ownGoals: { [any]: vector } = {}
-- What CreaturesService answers for a creature's own moves (BindOwnMoves).
type TOwnMoves = {
	MayStart: (enemy: any, attackIndex: number, attack: TData.TEnemyAttack, targetId: number) -> boolean,
	Started: (enemy: any, attackIndex: number, attack: TData.TEnemyAttack, center: vector, targetId: number) -> (),
}
local ownMoves: TOwnMoves? = nil

-- How far a body at `from` can run along `direction`, up to `longest`: floor it can step onto all the way, nothing
-- walled.
function EnemyMovementService.RunLength(from: vector, direction: vector, longest: number): number
	local nav = ArenaCore.Nav
	if not nav then return longest end
	local step = nav.CellSize * 0.5
	local y = from.y
	local length = 0
	while length + step <= longest do
		local at = from + direction * (length + step)
		local cx = math.floor((at.x - nav.OriginX) / nav.CellSize + 0.5)
		local cz = math.floor((at.z - nav.OriginZ) / nav.CellSize + 0.5)
		local node = ArenaCore.StepTarget(nav, cx, cz, y)
		if node == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, node) ~= 0 then break end
		y = ArenaCore.NodeHeight(nav, node)
		length += step
	end

	return length
end

-- Starts crowd body `enemy`'s Charge (its attack `index`) the way it faces: its warning down the line it can run, its
-- wind-up, then the run (stepRushes).
local function startRush(enemy: any, index: number, attack: TData.TEnemyAttack)
	local from, yaw, damage = EnemyWorld:get(enemy, Components.Position, Components.Yaw, Components.Damage)
	if not from or not yaw then return end
	local direction = vector.create(math.sin(yaw), 0, math.cos(yaw))
	local speed = attack.Speed or 30
	local length = EnemyMovementService.RunLength(from, direction, attack.Radius or 20)
	local runSeconds = length / speed
	local now = TimeCore.EnemyClock
	local runAt = now + attack.Delay
	EnemiesService.SignalAttackStarted(enemy, index)
	local telegraph = EnemyAttacksService.Telegraph(enemy, attack, from, yaw, attack.Delay + runSeconds, length)
	rushes[enemy] = {
		Telegraph = telegraph,
		From = from,
		Direction = direction,
		Length = length,
		Speed = speed,
		RunAt = runAt,
		EndAt = runAt + runSeconds,
		SkidAt = runAt + runSeconds + Rush.SKID_SECONDS,
		HoldUntil = runAt + runSeconds + Rush.SKID_SECONDS + (attack.HoldSeconds or 0),
		Damage = (damage or 0) * attack.DamageScale,
		Width = attack.Width or 4,
		Hit = {},
	}
	locks[enemy] = yaw
end

-- What a creature that keeps its distance sees of its target, looked for again every SECONDS: whether something solid is
-- between them, by its entity, and the enemy clock it is looked for next at. A little off for each, so they do not look at once.
local Sights = {
	SECONDS = NumberRange.new(0.35, 0.55),
	-- Its mouth over its feet, and a chest over theirs (CreaturesService's own look before its move).
	MOUTH = 3,
	CHEST = 3,
	Blind = {} :: { [any]: boolean },
	NextAt = {} :: { [any]: number },
}

function Sights.IsBlind(enemy: any, from: vector, to: vector): boolean
	local now = TimeCore.EnemyClock
	-- (A clock that started over with the run would hold the last look until it is back there.)
	local nextAt = Sights.NextAt[enemy] or 0
	if now < nextAt and nextAt - now <= Sights.SECONDS.Max then return Sights.Blind[enemy] == true end
	local mouth = from + vector.create(0, Sights.MOUTH, 0)
	local way = to + vector.create(0, Sights.CHEST, 0) - mouth
	local _, seen = sightCast(mouth :: any, way :: any)
	local isBlind = seen < vector.magnitude(way) - 1
	Sights.Blind[enemy] = if isBlind then true else nil
	Sights.NextAt[enemy] = now + Sights.SECONDS.Min + math.random() * (Sights.SECONDS.Max - Sights.SECONDS.Min)
	return isBlind
end

local tick: enemiesUpdate.TTick = {
	Dt = TimeCore.CROWD_DT,
	CharacterFeet = {},
	CharacterRuns = {},
	CharacterTurns = {},
	Tactics = crowdTactics.Normal,
	TargetTactics = {},
	Hastes = {},
	Lures = {},
	Sheltered = {},
	Focuses = {},
	Veers = {},
	Slows = {},
	Ways = {},
	Flees = {},
	Locks = locks,
	Goals = {},
	Floors = {},
	BarricadeIds = {},
	BarricadeCenters = {},
	BarricadeHalves = {},
	BarricadePulls = {},
	BarricadeCount = 0,
	-- The live list: EnemyAttacksService keeps it current between ticks.
	Warnings = EnemyAttacksService.GetWarnings(),
	OutIds = table.create(EnemiesCore.MAX_ALIVE),
	OutPositions = table.create(EnemiesCore.MAX_ALIVE),
	OutYaws = table.create(EnemiesCore.MAX_ALIVE),
	OutViews = table.create(EnemiesCore.MAX_ALIVE),
	OutEveryTick = table.create(EnemiesCore.MAX_ALIVE),
	MayStart = function(enemy: any, attackIndex: number, attack: TData.TEnemyAttack, targetId: number): boolean
		return ownMoves ~= nil and ownMoves.MayStart(enemy, attackIndex, attack, targetId)
	end,
	IsBlind = Sights.IsBlind,
	OnAttackStarted = function(
		enemy: any,
		attackIndex: number,
		attack: TData.TEnemyAttack,
		center: vector,
		targetId: number
	)
		if not EnemyWorld:contains(enemy) then return end
		if attack.Kind == "Own" then
			EnemiesService.SignalAttackStarted(enemy, attackIndex)
			if ownMoves then ownMoves.Started(enemy, attackIndex, attack, center, targetId) end
			return
		end
		if attack.Kind == "Charge" then
			startRush(enemy, attackIndex, attack)
			return
		end
		EnemyAttacksService.Start(enemy, attackIndex, attack, center)
		local leave = attack.LeaveShare
		local from = EnemyWorld:get(enemy, Components.Position)
		if attack.Kind ~= "Pounce" or not leave or not from then return end
		local now = TimeCore.EnemyClock
		local flat = vector.create(center.x - from.x, 0, center.z - from.z)
		leaps[enemy] = {
			From = from,
			To = center,
			LeaveAt = now + attack.Delay * leave,
			LandAt = now + attack.Delay,
			Height = leapArc.Height(attack, vector.magnitude(flat)),
		}
	end,
	OnSwingLanded = function(enemy: any, targetId: number, damageScale: number)
		if not EnemyWorld:contains(enemy) then return end
		local damage = (EnemyWorld:get(enemy, Components.Damage) or 0) * damageScale
		if targetId < 0 then
			DefenseService.Damage(-targetId, damage, enemy)
			return
		end

		local lure = lures[targetId]
		if lure then
			lure.OnStruck(nil)
			return
		end

		local characterEntity = CharacterCore.GetCharacterByInstanceId(targetId)
		if characterEntity then CharacterService.Damage(characterEntity, damage, enemy) end
	end,
	OnFellOut = function(enemy: any)
		if EnemyWorld:contains(enemy) then EnemiesService.Remove(enemy, true) end
	end,
}
-- When each slowed body (tick.Slows) walks at its own speed again, on the enemy clock, and the share it was asked to
-- walk at: a carry holds its walk at nothing meanwhile and gives the share back.
local slowedUntil: { [any]: number } = {}
local slowShares: { [any]: number } = {}
-- Where each carried body is being taken (Carry); the tick reads it to let them move faster than a walk.
local carries: { [any]: vector } = {}
tick.Carries = carries
-- What is left of a step is carried over, or 60 frames a second make 9 steps and not 10; whole steps missed in a freeze
-- are dropped, never caught up.
local accumulator = 0
-- Ticks since every character's field last flooded over the crowd as it stands (NavService.RefloodCrowded): twice a
-- second, so the bodies behind a stalled crowd route round it as it grows.
local CROWD_REFLOOD_TICKS = 5
local ticksSinceReflood = 0

-- Whether a blow may move it at all: a boss stands its ground, and so does a rooted body (Tags.Rooted, the Cursed
-- Totem) and an unstoppable one (TEnemy.IsUnstoppable, the Stone Colossus). An event's throw (`isForced`: a set piece
-- landing, a dome, a blast) moves the unstoppable too, never a prop or a body that never walks (an Egg Sac).
local function isMovable(enemyEntity: any, isForced: boolean?): boolean
	if not EnemyWorld:contains(enemyEntity) then return false end
	if EnemyWorld:has(enemyEntity, Tags.Boss) or EnemyWorld:has(enemyEntity, Tags.Rooted) then return false end
	local data = EnemyWorld:get(enemyEntity, Components.Data)
	if isForced then return data ~= nil and not data.IsProp and data.BaseMovementSpeed > 0 end
	return not (data and data.IsUnstoppable)
end

-- Whatever `enemyEntity` was winding up or running at is off (its warning taken back, a leap or a charge dropped): a body
-- held on its warning would keep its ground.
local function dropMove(enemyEntity: any)
	EnemyAttacksService.Drop(enemyEntity)
	leaps[enemyEntity] = nil
	rushes[enemyEntity] = nil
	locks[enemyEntity] = nil
	EnemyMovementService.Carry(enemyEntity, nil)
end

-- Throws `enemyEntities` as an event does, before it pushes (Push) or carries (Carry) them out with isForced: each body
-- it may move taken off whatever it was winding up (its warning taken back, a leap or a charge dropped: a body held on
-- its warning would keep its ground), starting nothing for THROWN_SECONDS, and tossed up at `up` studs a second.
function EnemyMovementService.Throw(enemyEntities: { any }, up: number)
	for _, enemyEntity in enemyEntities do
		if not isMovable(enemyEntity, true) then continue end
		local data, windup, index, velocity = EnemyWorld:get(
			enemyEntity,
			Components.Data,
			Components.AttackWindup,
			Components.AttackIndex,
			Components.Velocity
		)
		local windingUp = if data and windup and windup > 0 and index then data.Attacks[index] else nil
		-- A wind-up with nothing winding up is a body climbing out of the floor: it rises where it is.
		if windup and windup > 0 and not windingUp then continue end

		if windingUp or rushes[enemyEntity] then dropMove(enemyEntity) end
		local moving = velocity or vector.zero
		EnemyWorld:set(enemyEntity, Components.AttackWindup, math.min(windup or 0, -THROWN_SECONDS))
		EnemyWorld:set(enemyEntity, Components.Velocity, vector.create(moving.x, up, moving.z))
	end
end

-- Shoves `enemyEntities` `studs` across the floor along `direction` over the next few ticks, most of it in the first.
-- The movement update divides it by Mass, so a heavy body gives less ground, and refuses any step off its floor. A
-- boss stands its ground. An event's throw (`isForced`, after Throw) sends every body it moves the whole way, as its
-- carry does (Shockwave): a dome's raise must clear even the Stone Colossus out past its wall.
function EnemyMovementService.Push(enemyEntities: { any }, direction: Vector3, studs: number, isForced: boolean?)
	local flat = vector.create(direction.X, 0, direction.Z)
	local length = vector.magnitude(flat)
	-- Not `length < 1e-3`: a direction that is not a number fails this too, and one such push on one body stops the
	-- whole crowd's update for good. An infinite one has no way to go either.
	if not (length >= 1e-3 and length < math.huge) or studs <= 0 then return end

	local shove = flat * (studs / length)
	for _, enemyEntity in enemyEntities do
		if not isMovable(enemyEntity, isForced) then continue end
		local mass = if isForced then EnemyWorld:get(enemyEntity, Components.Mass) or 1 else 1
		pushes[enemyEntity] = (pushes[enemyEntity] or vector.zero) + shove * mass
	end
end

-- Slows `enemyEntities` to walk at `share` of their speed for `seconds` of enemy time: a slow, never a hold (a body
-- slowed again walks at the stronger share until the later end). A boss walks on.
function EnemyMovementService.Slow(enemyEntities: { any }, share: number, seconds: number)
	local slows = tick.Slows :: { [any]: number }
	local untilAt = TimeCore.EnemyClock + seconds
	for _, enemyEntity in enemyEntities do
		if not isMovable(enemyEntity) then continue end
		local current = slowShares[enemyEntity]
		local asked = if current then math.min(current, share) else share
		slowShares[enemyEntity] = asked
		if not carries[enemyEntity] then slows[enemyEntity] = asked end
		slowedUntil[enemyEntity] = math.max(slowedUntil[enemyEntity] or 0, untilAt)
	end
end

-- Takes body `enemyEntity` to `to` (a point on its floor) over the next tick whatever its Mass, its own walk held
-- meanwhile, and again each tick until it is given another spot or let go with nil: a body taken along (a charge's
-- heap), never one stood still. It still refuses a step off its floor, so what carries it can leave it behind. A boss
-- is not carried; an event's throw (`isForced`, after Throw) carries the unstoppable too.
function EnemyMovementService.Carry(enemyEntity: any, to: vector?, isForced: boolean?)
	if to then
		-- A spot that is not a number stops the whole crowd's update (Push).
		if to.x ~= to.x or to.y ~= to.y or to.z ~= to.z then return end
		if not isMovable(enemyEntity, isForced) then return end
		carries[enemyEntity] = to
		pushes[enemyEntity] = nil
		return
	end

	if not carries[enemyEntity] then return end
	carries[enemyEntity] = nil
	local slows = tick.Slows :: { [any]: number }
	slows[enemyEntity] = slowShares[enemyEntity]
	if EnemyWorld:contains(enemyEntity) then EnemyWorld:set(enemyEntity, Components.Force, vector.zero) end
end

-- Throws `enemyEntities` up off the floor at `speed` studs a second; they come down under the crowd's own gravity. A
-- boss stands.
function EnemyMovementService.Toss(enemyEntities: { any }, speed: number)
	for _, enemyEntity in enemyEntities do
		if not isMovable(enemyEntity) then continue end
		local velocity = EnemyWorld:get(enemyEntity, Components.Velocity) or vector.zero
		EnemyWorld:set(enemyEntity, Components.Velocity, vector.create(velocity.x, speed, velocity.z))
	end
end

-- Flings body `enemyEntity` up off the floor to come down at `to` (floor it can walk to in a line: RunLength) in `seconds`
-- of enemy time, `height` studs up at its top, starting nothing till it is up again; `onDown` is told as it lands, never
-- of one that is gone by then. False for a body no blow moves, one climbing out of the floor or one already in the air.
function EnemyMovementService.Fling(
	enemyEntity: any,
	to: vector,
	height: number,
	seconds: number,
	onDown: () -> ()
): boolean
	-- A number that is not one would stop the whole crowd's update (Push).
	if to.x ~= to.x or to.y ~= to.y or to.z ~= to.z or seconds <= 0 then return false end
	if not isMovable(enemyEntity) or flings[enemyEntity] then return false end
	local from, windup, data, index = EnemyWorld:get(
		enemyEntity,
		Components.Position,
		Components.AttackWindup,
		Components.Data,
		Components.AttackIndex
	)
	if not from or (data and data.Flight) then return false end
	local isWinding = windup ~= nil and windup > 0
	if isWinding and not (data and index and data.Attacks[index]) then return false end

	if isWinding or rushes[enemyEntity] or leaps[enemyEntity] then dropMove(enemyEntity) end
	EnemyWorld:set(enemyEntity, Components.AttackWindup, math.min(windup or 0, -seconds - THROWN_SECONDS))
	local now = TimeCore.EnemyClock
	flings[enemyEntity] =
		{ From = from, To = to, LeaveAt = now, LandAt = now + seconds, Height = height, OnDown = onDown }
	return true
end

-- Stands a lure at `feet` (a point on the nav grid's floor): every body within `radius` flat studs goes for it ahead
-- of any player, by path as it would for a character, and swings at it; each blow that lands calls `onStruck`, with
-- the body that dealt it when it was a crushing one (CrushLure). `id` must be one no character has (theirs stop at
-- 1000). It stands until ClearLure. A boss goes for one only when baited (Tags.Baited). `onSeen` is told once, after the
-- crowd's next step, of every body that chose it there.
function EnemyMovementService.SetLure(
	id: number,
	feet: vector,
	radius: number,
	onStruck: (crusher: any?) -> (),
	onSeen: ((takers: { any }) -> ())?
)
	lures[id] = { Feet = feet, OnStruck = onStruck, OnSeen = onSeen }
	tick.Lures[id] = radius * radius
	if not onSeen then return end
	local watched = tick.Watched or {}
	watched[id] = {}
	tick.Watched = watched
end

-- Tells each lure stood since the last step who went for it (SetLure's `onSeen`).
local function tellSeen(watched: { [number]: { any } })
	tick.Watched = nil
	for id, takers in watched do
		local lure = lures[id]
		if lure and lure.OnSeen then lure.OnSeen(takers) end
	end
end

function EnemyMovementService.ClearLure(id: number)
	if not lures[id] then return end
	lures[id] = nil
	tick.Lures[id] = nil
	NavService.RemoveCharacter(id)
end

function EnemyMovementService.HasLure(id: number): boolean
	return lures[id] ~= nil
end

-- The nearest lure whose reach takes in `position`: its id and feet, or nil.
function EnemyMovementService.LureReaching(position: vector): (number?, vector?)
	local bestId: number? = nil
	local bestFeet: vector? = nil
	local bestSq = math.huge
	for id, lure in lures do
		local feet = lure.Feet
		local dx, dz = feet.x - position.x, feet.z - position.z
		local sq = dx * dx + dz * dz
		if sq > tick.Lures[id] or sq >= bestSq then continue end
		bestId, bestFeet, bestSq = id, feet, sq
	end

	return bestId, bestFeet
end

-- A blow from `crusher` (a boss) on lure `id`, which it does not survive.
function EnemyMovementService.CrushLure(id: number, crusher: any)
	local lure = lures[id]
	if lure then lure.OnStruck(crusher) end
end

-- Sends body `enemyEntity` after character `characterId` whatever the others cost, for as long as they are a target;
-- nil lets it choose again.
function EnemyMovementService.SetFocus(enemyEntity: any, characterId: number?)
	tick.Focuses[enemyEntity] = characterId :: number
end

-- Sends body `enemyEntity` running from the players (enemiesUpdate.TTick.Flees): down the way to the spot SetFocus gives
-- it, turning away from any player who comes near, or straight away from the nearest with no spot. false lets it
-- chase again.
function EnemyMovementService.SetFlee(enemyEntity: any, isFleeing: boolean)
	local flees = tick.Flees :: { [any]: boolean }
	flees[enemyEntity] = if isFleeing then true else nil
end

-- CreaturesService's answers for a creature's own moves (an attack of Kind "Own"), as it requires this.
function EnemyMovementService.BindOwnMoves(moves: TOwnMoves)
	ownMoves = moves
end

-- Holds body `enemyEntity` where it stands facing `yaw`, starting nothing, until nil: past an attack's own wind-up (a
-- creature shut in, dug in, stuck in the floor). The crowd still pushes it unless it is Tags.Rooted.
function EnemyMovementService.Lock(enemyEntity: any, yaw: number?)
	locks[enemyEntity] = yaw :: number
end

-- Walks body `enemyEntity` straight to `at` ahead of any target, standing once there, until nil.
function EnemyMovementService.SetGoal(enemyEntity: any, at: vector?)
	ownGoals[enemyEntity] = at :: vector
end

-- Where the characters stand this tick, by id: feet, never led; and a lure's, by its own. Read only.
function EnemyMovementService.Feet(): { [number]: vector }
	return tick.CharacterFeet
end

-- Walks boss `enemyEntity` in darts (enemiesUpdate.TTick.Veers): `radians` off its way while it faces its target, 0
-- for straight on; nil for its plain walk.
function EnemyMovementService.SetVeer(enemyEntity: any, radians: number?)
	tick.Veers[enemyEntity] = radians :: number
end

-- The way boss `enemyEntity` wanted to walk at the last tick that walked it (a yaw), taken: nil until a tick walks
-- it again, so a way from before a move it made is never acted on.
function EnemyMovementService.TakeWay(enemyEntity: any): number?
	local ways = tick.Ways :: { [any]: number }
	local way = ways[enemyEntity]
	ways[enemyEntity] = nil
	return way
end

-- A standing character's run as the crowd reads it (flat studs a second, smoothed), or nil.
function EnemyMovementService.RunOf(characterId: number): vector?
	return (tick.CharacterRuns :: { [number]: vector })[characterId]
end

-- Where a standing character at `feet` will be in `seconds` as the crowd reads it, along the arc they run (runAhead); `feet`
-- for one it does not know.
function EnemyMovementService.AheadOf(characterId: number, feet: vector, seconds: number): vector
	local run = (tick.CharacterRuns :: { [number]: vector })[characterId]
	if not run then return feet end
	return runAhead.Of(feet, run, (tick.CharacterTurns :: { [number]: number })[characterId] or 0, seconds)
end

-- The crowd hunts `characterId` as cleverly as `tactics` asks instead of the run's (RoundService's director); nil: as
-- the run's.
function EnemyMovementService.SetTargetTactics(characterId: number, tactics: crowdTactics.TTactics?)
	local targetTactics = tick.TargetTactics :: { [number]: crowdTactics.TTactics }
	if tactics then
		targetTactics[characterId] = tactics
	else
		targetTactics[characterId] = nil
	end
end

-- The crowd hunts as cleverly as `difficulty` (MapsCore.DIFFICULTIES) asks (crowdTactics); an unknown one as Normal.
function EnemyMovementService.SetDifficulty(difficulty: string)
	tick.Tactics = crowdTactics[difficulty] or crowdTactics.Normal
end

local function haste(enemyEntity: any)
	(tick.Hastes :: { [any]: number })[enemyEntity] = BannerCore.HASTE
end

-- The crowd round every Banner Bearer walks faster this tick (BannerCore), the bearer too.
local function findHastes()
	local hastes = tick.Hastes :: { [any]: number }
	table.clear(hastes)
	for _, position in BearersQuery do
		EnemiesSpatialHash:QueryRadius(position.x, position.z, BannerCore.RADIUS, haste)
	end
end

-- Every slow whose time is up lets its body go.
local function expireSlows()
	local slows = tick.Slows :: { [any]: number }
	local now = TimeCore.EnemyClock
	for enemyEntity, untilAt in slowedUntil do
		if now < untilAt then continue end
		slowedUntil[enemyEntity] = nil
		slowShares[enemyEntity] = nil
		if not carries[enemyEntity] then slows[enemyEntity] = nil end
	end
end

-- This tick's part of every shove, written as the Force the movement update reads (a velocity, for a Mass of 1).
local function applyPushes()
	for enemyEntity, left in pushes do
		if not EnemyWorld:contains(enemyEntity) then
			pushes[enemyEntity] = nil
			continue
		end

		if vector.magnitude(left) < PUSH_REST then
			pushes[enemyEntity] = nil
			EnemyWorld:set(enemyEntity, Components.Force, vector.zero)
			continue
		end

		local step = left * PUSH_SHARE
		pushes[enemyEntity] = left - step
		EnemyWorld:set(enemyEntity, Components.Force, step / tick.Dt)
	end
end

-- `enemyEntity` on its arc at the end of this tick: `spot` across the floor, `lift` over it. A carry moves it across
-- alone: the speed up or down pays for the tick's own fall (enemiesUpdate's gravity).
local function carryOver(enemyEntity: any, spot: vector, lift: number)
	EnemyMovementService.Carry(enemyEntity, spot)
	local position, velocity = EnemyWorld:get(enemyEntity, Components.Position, Components.Velocity)
	if not position or not velocity then return end
	local climb = (spot.y + lift - position.y) / tick.Dt + Workspace.Gravity * tick.Dt
	EnemyWorld:set(enemyEntity, Components.Velocity, vector.create(velocity.x, climb, velocity.z))
end

-- Each flung body on its way (Fling). One pushed off its line by a wall goes on beside it.
local function stepFlings()
	local after = TimeCore.EnemyClock + tick.Dt
	for enemyEntity, fling in flings do
		if not EnemyWorld:contains(enemyEntity) then
			flings[enemyEntity] = nil
			continue
		end
		local share = math.clamp((after - fling.LeaveAt) / (fling.LandAt - fling.LeaveAt), 0, 1)
		carryOver(enemyEntity, fling.From + (fling.To - fling.From) * share, leapArc.Lift(fling.Height, share))
	end
end

-- The flung bodies down by now, let go and told of: every frame, so a landing's blow falls on the frame it is drawn on.
-- Told after the walk over them: what is told may fling the same body again.
local function landFlings()
	local now = TimeCore.EnemyClock
	for enemyEntity, fling in flings do
		if now < fling.LandAt then continue end
		flings[enemyEntity] = nil
		if not EnemyWorld:contains(enemyEntity) then continue end
		EnemyMovementService.Carry(enemyEntity, nil)
		landed[#landed + 1] = fling.OnDown
	end
	for index, onDown in landed do
		landed[index] = nil
		onDown()
	end
end

-- Each leaping body's spot at the end of this tick, carried there (Carry), and let go once it has landed.
local function stepLeaps()
	local now = TimeCore.EnemyClock
	for enemyEntity, leap in leaps do
		if now < leap.LeaveAt then continue end
		if now >= leap.LandAt or not EnemyWorld:contains(enemyEntity) then
			leaps[enemyEntity] = nil
			EnemyMovementService.Carry(enemyEntity, nil)
			continue
		end
		local share = math.clamp((now + tick.Dt - leap.LeaveAt) / (leap.LandAt - leap.LeaveAt), 0, 1)
		local spot = leap.From + (leap.To - leap.From) * share
		EnemyMovementService.Carry(enemyEntity, spot)
		if leap.Height > 0 then carryOver(enemyEntity, spot, leapArc.Lift(leap.Height, share)) end
	end
end

-- This tick's step of every carry, over whatever shove the body had: the Force that lands it on its spot (the update
-- divides by Mass and caps the speed), its own walk held.
local function applyCarries()
	local slows = tick.Slows :: { [any]: number }
	for enemyEntity, to in carries do
		local position = if EnemyWorld:contains(enemyEntity)
			then EnemyWorld:get(enemyEntity, Components.Position)
			else nil
		if not position then
			carries[enemyEntity] = nil
			continue
		end

		local mass = EnemyWorld:get(enemyEntity, Components.Mass) or 1
		local step = vector.create(to.x - position.x, 0, to.z - position.z)
		slows[enemyEntity] = 0
		EnemyWorld:set(enemyEntity, Components.Force, step * ((if mass > 0 then mass else 1) / tick.Dt))
	end
end

-- The bodies in a charging body's lane, gathered by the hash query's callback.
local shoved: { any } = {}
local shovedCount = 0
local oneBody: { any } = {}

local function collectShoved(enemyEntity: any)
	shovedCount += 1
	shoved[shovedCount] = enemyEntity
end

-- What charging body `enemy` at `position` runs into this tick: the players in its warning within its reach, thrown,
-- and the crowd in its lane, shoved out of it.
local function hitAlong(enemy: any, rush: TRush, position: vector)
	local halfExtents = EnemyWorld:get(enemy, Components.HalfExtents)
	local body = (if halfExtents then math.max(halfExtents.x, halfExtents.z) else 1) + Rush.REACH
	local reach = math.max(body, rush.Width / 2 + Rush.WIDTH_SLACK)
	local direction = rush.Direction
	local side = vector.create(direction.z, 0, -direction.x)
	for characterEntity, rootPart, humanoid in CharactersQuery do
		if rush.Hit[characterEntity] then continue end
		local feet = getCharacterFeet(rootPart, humanoid, 0)
		local dx, dz = feet.x - position.x, feet.z - position.z
		if dx * dx + dz * dz > reach * reach or math.abs(feet.y - position.y) > ArenaCore.MAX_STEP + 1 then continue end
		if not EnemyAttacksService.IsInsideWarning(rush.Telegraph, feet) then continue end
		rush.Hit[characterEntity] = true
		CharacterService.Damage(characterEntity, rush.Damage, enemy)
		local player = getPlayerFromCharacterEntity(characterEntity)
		if not player then continue end
		local away = side * (if dx * side.x + dz * side.z >= 0 then 1 else -1)
		local knock = direction * Rush.KNOCK_ALONG + away * Rush.KNOCK_SIDE + vector.create(0, Rush.KNOCK_UP, 0)
		ServerNetworkBosses.Knocked.Fire(player, knock :: any)
	end

	shovedCount = 0
	EnemiesSpatialHash:QueryRadius(position.x, position.z, reach + 1, collectShoved)
	for i = 1, shovedCount do
		local other = shoved[i]
		shoved[i] = nil
		if other == enemy then continue end
		local at = EnemyWorld:get(other, Components.Position)
		if not at then continue end
		local dx, dz = at.x - position.x, at.z - position.z
		local away = side * (if dx * side.x + dz * side.z >= 0 then 1 else -1)
		oneBody[1] = other
		EnemyMovementService.Push(oneBody, (away + direction * 0.5) :: any, Rush.SHOVE)
	end
	oneBody[1] = nil
end

-- Each charging body carried to its spot at the end of this tick: down its line, then sliding to a stop, then held.
local function stepRushes()
	local now = TimeCore.EnemyClock
	for enemy, rush in rushes do
		if now >= rush.HoldUntil or not EnemyWorld:contains(enemy) then
			rushes[enemy] = nil
			locks[enemy] = nil
			if carries[enemy] then EnemyMovementService.Carry(enemy, nil) end
			continue
		end
		if now < rush.RunAt then continue end
		if now >= rush.SkidAt then
			if carries[enemy] then EnemyMovementService.Carry(enemy, nil) end
			continue
		end

		local after = now + tick.Dt
		local along: number
		if after <= rush.EndAt then
			along = (after - rush.RunAt) * rush.Speed
		else
			local s = math.clamp((after - rush.EndAt) / Rush.SKID_SECONDS, 0, 1)
			along = rush.Length + Rush.SKID_STUDS * (1 - (1 - s) * (1 - s))
		end
		EnemyMovementService.Carry(enemy, rush.From + rush.Direction * along)
		local position = EnemyWorld:get(enemy, Components.Position)
		if position and now < rush.EndAt then hitAlong(enemy, rush, position) end
	end
end

-- Every wrapper's goal this tick: the nearest grave it could raise, unless it is busy.
local function seekGraves()
	local goals = tick.Goals :: { [any]: vector }
	table.clear(goals)
	for entity, at in ownGoals do
		goals[entity] = at
	end
	if not EnemyAttacksService.HasGraves() then return end
	for entity, position, windup, enemyData in SeekersQuery do
		local wrap = SEEKS[enemyData.Id]
		if not wrap or windup ~= 0 then continue end
		local grave = EnemyAttacksService.NearestGrave(position, wrap.Raises :: { number }, SEEK_RANGE)
		if grave then goals[entity] = grave end
	end
end

local function stream(count: number)
	if count == 0 then return end
	-- Real time: a paused match keeps streaming (streamFrozen), and the client parks a body whose packets stop.
	local now = os.clock()

	for player, state in AOIService.PlayerStates do
		local packet = EnemyPacker.PackFiltered(
			tick.OutIds,
			tick.OutPositions,
			tick.OutYaws,
			tick.OutViews,
			count,
			state.camX,
			state.camY,
			state.camZ,
			state.lookX,
			state.lookY,
			state.lookZ,
			state.thresholdSq,
			state.apexShiftPerRadius,
			state.renderDistanceSq,
			state.sentAt,
			state.sentQ,
			tick.OutEveryTick,
			now
		)
		if packet then ServerNetworkEnemies.Positions.Fire(player, packet) end
	end
end

-- Frozen: nothing moves, but positions keep streaming so a camera turning back onto the crowd still finds it (the
-- client parks anything whose packets stopped).
local function streamFrozen()
	local count = 0
	for _, instanceId, position, yaw, enemyData in FrozenQuery do
		count += 1
		tick.OutIds[count] = instanceId
		tick.OutPositions[count] = position
		tick.OutYaws[count] = yaw
		tick.OutViews[count] = EnemiesCore.ViewSphere(enemyData)
		tick.OutEveryTick[count] = enemyData.IsBoss == true or enemyData.Boss ~= nil or enemyData.Treasure ~= nil
	end

	stream(count)
end

local function gatherTargets()
	local feet = tick.CharacterFeet
	table.clear(feet)
	local sheltered = tick.Sheltered :: { [number]: domes.TDome }
	table.clear(sheltered)
	local isAnyDome = domes.IsAny()
	local nav = ArenaCore.Nav
	local runs = tick.CharacterRuns :: { [number]: vector }
	local turns = tick.CharacterTurns :: { [number]: number }
	local blend = 1 - math.exp(-TimeCore.FIXED_DT / RUN_SMOOTHING)
	for _, rootPart, humanoid, characterId in CharactersQuery do
		-- A body's place is its client's word: one at no real place is no target, and would stop the crowd's update.
		if not isRealPoint(rootPart.Position) or not isRealPoint(rootPart.AssemblyLinearVelocity) then continue end
		local at = getCharacterFeet(rootPart, humanoid, 0)
		feet[characterId] = at
		local velocity = rootPart.AssemblyLinearVelocity
		local flat = vector.create(velocity.X, 0, velocity.Z)
		local last = runs[characterId]
		local run = if last then last + (flat - last) * blend else flat
		runs[characterId] = run
		-- How fast the run turns (radians a second), smoothed as the run is: none while either step stands.
		local turnNow = 0
		if last and vector.magnitude(last) >= RUN_TURNING and vector.magnitude(run) >= RUN_TURNING then
			local step = math.atan2(run.x, run.z) - math.atan2(last.x, last.z)
			turnNow = ((step + math.pi) % (2 * math.pi) - math.pi) / TimeCore.FIXED_DT
		end
		local lastTurn = turns[characterId] or 0
		turns[characterId] = lastTurn + (turnNow - lastTurn) * blend
		if isAnyDome then
			local shelter = domes.Shelter(rootPart.Position)
			if shelter then sheltered[characterId] = shelter end
		end
		if nav then
			local node = ArenaCore.NodeAt(nav, at.x, at.y, at.z, 0.75)
			-- On a low rock the crowd comes to its foot, wherever along it they walk.
			if node == ArenaCore.NO_NODE then node = ArenaCore.NodeBeside(nav, at.x, at.y, at.z) end
			NavService.SetCharacterNode(characterId, node)
		end
	end

	local targetTactics = tick.TargetTactics :: { [number]: crowdTactics.TTactics }
	for characterId in runs do
		if feet[characterId] then continue end
		runs[characterId] = nil
		turns[characterId] = nil
		targetTactics[characterId] = nil
	end

	-- A lure is a target like a character: its feet, and a flowfield of its own to be walked down.
	for id, lure in lures do
		local at = lure.Feet
		feet[id] = at
		if nav then NavService.SetCharacterNode(id, ArenaCore.NodeAt(nav, at.x, at.y, at.z, 0.75)) end
	end

	tick.BarricadeCount = DefenseService.GetBarricades(
		tick.BarricadeIds,
		tick.BarricadeCenters,
		tick.BarricadeHalves,
		tick.BarricadePulls :: { number }
	)
end

-- Entity ids are used again: what was asked of a body goes with it.
EnemiesService.OnEnemyRemoving:Connect(function(entity)
	tick.Focuses[entity] = nil
	tick.Veers[entity] = nil
	local flees = tick.Flees :: { [any]: boolean }
	flees[entity] = nil
	local slows = tick.Slows :: { [any]: number }
	slows[entity] = nil
	slowedUntil[entity] = nil
	slowShares[entity] = nil
	carries[entity] = nil
	-- Shot out of the air (or off its crouch), nothing comes down on its mark.
	local leap = leaps[entity]
	if leap and leap.Height > 0 then EnemyAttacksService.Drop(entity) end
	leaps[entity] = nil
	flings[entity] = nil
	rushes[entity] = nil
	locks[entity] = nil
	ownGoals[entity] = nil
	local goals = tick.Goals :: { [any]: vector }
	goals[entity] = nil
	local floors = tick.Floors :: { [any]: number }
	floors[entity] = nil
	local ways = tick.Ways :: { [any]: number }
	ways[entity] = nil
	Sights.Blind[entity] = nil
	Sights.NextAt[entity] = nil
end)

RunService.Heartbeat:Connect(function(dt: number)
	if not EnemyMovementService.IsRunning or TimeCore.IsPaused then return end
	if not EnemiesService.HasBodies() then return end

	-- Frozen enemies accumulate raw game time so the frozen stream keeps its rate; otherwise enemy time, so a
	-- slow-motion crowd steps less often rather than taking shorter steps.
	local isFrozen = EnemyMovementService.IsHeld or TimeCore.EnemyTimeScale <= 0
	if next(flings) ~= nil then landFlings() end
	accumulator += if isFrozen then TimeCore.GetDeltaTime(dt) else TimeCore.GetEnemyDeltaTime(dt)
	if accumulator < TimeCore.FIXED_DT then return end
	accumulator %= TimeCore.FIXED_DT

	if isFrozen then
		streamFrozen()
		return
	end

	gatherTargets()
	applyPushes()
	if next(leaps) ~= nil then stepLeaps() end
	if next(flings) ~= nil then stepFlings() end
	if next(rushes) ~= nil then stepRushes() end
	if next(SEEKS) ~= nil or next(ownGoals) ~= nil then seekGraves() end
	if next(carries) ~= nil then applyCarries() end
	if next(slowedUntil) ~= nil then expireSlows() end
	findHastes()
	table.clear(aggroCounts)
	stream(enemiesUpdate(WalkQuery, tick, aggroCounts))
	if tick.Watched then tellSeen(tick.Watched) end
	ticksSinceReflood += 1
	if ticksSinceReflood >= CROWD_REFLOOD_TICKS then
		ticksSinceReflood = 0
		NavService.RefloodCrowded()
	end
end)

return Ignis.Register(EnemyMovementService)
