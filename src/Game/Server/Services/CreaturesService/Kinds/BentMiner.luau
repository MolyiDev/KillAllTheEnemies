-- The Bent Miner's silk line. It gags, spits down a thin Line warning led by its target's run, and whoever is nearest in
-- it as it lands is held: every heave of its Reel clip drags them toward it (their own client moves them, the body being
-- its: CreaturesController's BentMiner), at most HEAVES of them. One line on a player at a time, and a grace after one.
-- Any blow on it snaps the line at any point of the move, and so do its death, a wall between them, a dome and FAR studs:
-- it is flung back and lies open. Whoever it hauls to its feet it lets go of, and goes for.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local EnemyAttacksService = require(ServerScriptService.Server.Services.EnemyAttacksService)
local EnemyMovementService = require(ServerScriptService.Server.Services.EnemyMovementService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local TelegraphCore = require(ReplicatedStorage.Shared.Core.TelegraphCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)
local TData = require(ReplicatedStorage.Types.TData)

local Tune = table.freeze({
	-- Its mouth over its feet, and a player's chest over theirs.
	MOUTH = 3,
	CHEST = 3,
	-- The line's flight after the spit, in the warning's time: it lands as the warning does.
	FLIGHT = 0.14,
	-- The line runs on this far past where its target will be.
	PAST = 5,
	-- A miss: its Silk clip played out (1.5 s) before it moves again.
	MISS_HOLD = 1.5,
	-- Its Reel clip's loop, the seconds of it its feet step back over and how far they go (the clip's own 1.5 studs).
	REEL = 0.9,
	STEP_FROM = 0.5,
	STEP_TO = 0.85,
	STEP_BACK = 1.5,
	HEAVES = 6,
	-- The line snaps past this, and lets go of whoever is hauled this near: inside its bite.
	FAR = 45,
	NEAR = 5,
	-- How often a wall is looked for between them.
	LOOK_EVERY = 0.3,
	-- Snapped: flung this far back, and held this long (its clip is 0.8 s) for whoever freed them to finish it.
	FLING = 4,
	FLING_UP = 16,
	OPEN = 1.4,
	-- Whoever it hauled in is gone for this long.
	FINISH = 1.2,
	-- Seconds before it spits again after a line of its own, after no line of sight, and before anybody's line may take a
	-- player again.
	RELOAD = 6,
	RELOAD_MISS = 3.5,
	RETRY = 0.4,
	GRACE = 4,
})

-- Why a line snapped (ECreatureActs.SilkSnap).
local BLOW, DEATH, PARTED = 0, 1, 2

type TMove = {
	Stage: "Spit" | "Reel" | "Open" | "Finish",
	-- The character it aimed at, then the one it holds.
	Target: number,
	-- When this stage began and ends (enemy clock).
	At: number,
	Until: number,
	-- Its warning's shape, to be judged as it lands.
	From: vector,
	Yaw: number,
	Length: number,
	Width: number,
	Footprint: { [number]: boolean }?,
	HasSpat: boolean,
	-- The heaves begun, when a wall is next looked for, and where its feet are stepping back to.
	Heaves: number,
	LookAt: number,
	IsStepping: boolean,
}

local moves: { [any]: TMove } = {}
-- Whose line each character is on, or being spat at them.
local lines: { [number]: any } = {}
-- When each character may be spat at again, and each miner may spit again.
local graces: { [number]: number } = {}
local reloads: { [any]: number } = {}
-- The clock each character was last granted to a miner at (MayStart): the crowd's step asks for every body before any of
-- them has started, and may yet turn down the one granted.
local granted: { [number]: number } = {}
local one: { any } = {}

local BentMiner: Types.TCreatureKind = {}

local function up(at: vector, height: number): vector
	return vector.create(at.x, at.y + height, at.z)
end

local function isSheltered(feet: vector): boolean
	return domes.IsAny() and domes.Shelter(up(feet, Tune.CHEST) :: any) ~= nil
end

-- Whether no wall stands between its mouth and the chest of who stands at `feet`.
local function canReach(position: vector, feet: vector): boolean
	return Shared.CanSee(up(position, Tune.MOUTH), up(feet, Tune.CHEST), 1)
end

local function letGo(target: number, entity: any, graceUntil: number?)
	if lines[target] ~= entity then return end
	lines[target] = nil
	if graceUntil then graces[target] = graceUntil end
end

-- The move is over and its body walks again.
local function finish(entity: any, move: TMove)
	moves[entity] = nil
	letGo(move.Target, entity, nil)
	EnemyMovementService.Lock(entity, nil)
	EnemyMovementService.SetGoal(entity, nil)
	if move.IsStepping then EnemyMovementService.Carry(entity, nil) end
end

-- The line is gone, for `cause`: its body is flung back from whoever it was spat at and lies open.
local function snap(entity: any, move: TMove, cause: number, now: number)
	local isHolding = move.Stage == "Reel"
	EnemiesService.Act(entity, ECreatureActs.SilkSnap, nil, nil, cause, if isHolding then move.Target else 0, true)
	letGo(move.Target, entity, if isHolding then now + Tune.GRACE else nil)
	if move.IsStepping then EnemyMovementService.Carry(entity, nil) end
	move.IsStepping = false
	if cause == DEATH then
		moves[entity] = nil
		return
	end

	local yaw = EnemyWorld:get(entity, Components.Yaw) or move.Yaw
	one[1] = entity
	-- Off its wind-up with its warning taken back, if it is still in it: a body held on one is not shoved.
	EnemyMovementService.Throw(one, Tune.FLING_UP)
	EnemyMovementService.Push(one, (Shared.WayOf(yaw) * -1) :: any, Tune.FLING)
	one[1] = nil
	EnemyMovementService.Lock(entity, yaw)
	move.Stage = "Open"
	move.At = now
	move.Until = now + Tune.OPEN
	reloads[entity] = now + Tune.RELOAD
end

-- The nearest character down the line its warning covered, as it lands.
local function caught(move: TMove): number?
	local best, bestAlong = nil, math.huge
	Shared.EachCharacter(function(_, feet: vector, characterId: number)
		local holder = lines[characterId]
		if holder and moves[holder] ~= move then return end
		local along = Shared.FlatDistance(feet, move.From)
		if along >= bestAlong or isSheltered(feet) then return end
		local isInside = TelegraphCore.IsInside(
			ArenaCore.Nav,
			move.Footprint,
			ETelegraphs.Line,
			move.From,
			move.Yaw,
			move.Length,
			move.Width,
			feet
		)
		if isInside then
			best, bestAlong = characterId, along
		end
	end)

	return best
end

local function heave(entity: any, move: TMove)
	EnemiesService.Act(entity, ECreatureActs.SilkHeave, nil, nil, move.Heaves, move.Target, true)
	move.Heaves += 1
end

local function stepSpit(entity: any, move: TMove, now: number)
	local leavesAt = move.Until - Tune.FLIGHT
	if not move.HasSpat and now >= leavesAt then
		move.HasSpat = true
		local to = move.From + Shared.WayOf(move.Yaw) * move.Length
		EnemiesService.Act(entity, ECreatureActs.SilkSpit, nil, to, Tune.FLIGHT, caught(move) or 0)
	end
	if now < move.Until then return end

	local target = caught(move)
	if not target then
		letGo(move.Target, entity, nil)
		move.Stage = "Open"
		move.At = now
		move.Until = leavesAt - 0.8 + Tune.MISS_HOLD
		reloads[entity] = now + Tune.RELOAD_MISS
		return
	end
	if target ~= move.Target then
		letGo(move.Target, entity, nil)
		lines[target] = entity
		move.Target = target
	end
	move.Stage = "Reel"
	move.At = now
	move.LookAt = now + Tune.LOOK_EVERY
	heave(entity, move)
end

local function stepReel(entity: any, move: TMove, now: number)
	local position = EnemyWorld:get(entity, Components.Position)
	local characterEntity, feet = Shared.CharacterOf(move.Target)
	if not position then return end
	if not characterEntity or not feet then
		EnemiesService.Act(entity, ECreatureActs.SilkDrop, nil, nil, 0, move.Target, true)
		reloads[entity] = now + Tune.RELOAD
		finish(entity, move)
		return
	end

	local distance = Shared.FlatDistance(feet, position)
	local isParted = distance > Tune.FAR or isSheltered(feet)
	if not isParted and now >= move.LookAt then
		move.LookAt = now + Tune.LOOK_EVERY
		isParted = not canReach(position, feet)
	end
	if isParted then
		snap(entity, move, PARTED, now)
		return
	end

	local t = now - move.At
	if distance <= Tune.NEAR or t >= Tune.HEAVES * Tune.REEL then
		EnemiesService.Act(entity, ECreatureActs.SilkDrop, nil, nil, 0, move.Target, true)
		letGo(move.Target, entity, now + Tune.GRACE)
		reloads[entity] = now + Tune.RELOAD
		EnemyMovementService.Lock(entity, nil)
		if move.IsStepping then EnemyMovementService.Carry(entity, nil) end
		move.IsStepping = false
		move.Stage = "Finish"
		move.Until = now + Tune.FINISH
		-- At once, not at the next Step: the crowd's own step between the two had it back off, and its bite land short.
		EnemyMovementService.SetGoal(entity, feet)
		return
	end

	local yaw = math.atan2(feet.x - position.x, feet.z - position.z)
	EnemyMovementService.Lock(entity, yaw)
	if t >= move.Heaves * Tune.REEL then heave(entity, move) end
	-- Its feet's two steps back between heaves, as the clip takes them.
	local phase = t % Tune.REEL
	local isStepping = phase >= Tune.STEP_FROM and phase < Tune.STEP_TO
	if isStepping and not move.IsStepping then
		local back = Shared.WayOf(yaw) * -Tune.STEP_BACK
		-- One tick's carry covers it all: it is walked there a tick's share at a time.
		move.From = position
		move.Yaw = yaw
		EnemyMovementService.Carry(entity, position + back * 0.3)
	elseif isStepping then
		local share = math.min((phase - Tune.STEP_FROM) / (Tune.STEP_TO - Tune.STEP_FROM) + 0.3, 1)
		local back = Shared.WayOf(move.Yaw) * -Tune.STEP_BACK
		EnemyMovementService.Carry(entity, move.From + back * share)
	elseif move.IsStepping then
		EnemyMovementService.Carry(entity, nil)
	end
	move.IsStepping = isStepping
end

function BentMiner.MayStart(entity: any, _: number, _: TData.TEnemyAttack, targetId: number): boolean
	local now = TimeCore.EnemyClock
	if targetId <= 0 or lines[targetId] or granted[targetId] == now then return false end
	if now < (graces[targetId] or 0) then return false end
	if moves[entity] or now < (reloads[entity] or 0) then return false end
	local position = EnemyWorld:get(entity, Components.Position)
	local characterEntity, feet = Shared.CharacterOf(targetId)
	if not position or not characterEntity or not feet then return false end
	if canReach(position, feet) then
		granted[targetId] = now
		return true
	end
	reloads[entity] = now + Tune.RETRY
	return false
end

function BentMiner.Started(entity: any, _: number, attack: TData.TEnemyAttack, _: vector, targetId: number)
	local now = TimeCore.EnemyClock
	local position = EnemyWorld:get(entity, Components.Position)
	local characterEntity, feet = Shared.CharacterOf(targetId)
	if not position or not characterEntity or not feet then return end

	-- At where their run has them as it lands: one who runs on without looking is caught, one who turns is not.
	local seconds = attack.Delay + Tune.FLIGHT
	local ahead = EnemyMovementService.AheadOf(targetId, feet, seconds)
	local toX, toZ = ahead.x - position.x, ahead.z - position.z
	local reach = math.sqrt(toX * toX + toZ * toZ)
	if reach < 1 then
		toX, toZ, reach = feet.x - position.x, feet.z - position.z, math.max(Shared.FlatDistance(feet, position), 1)
	end
	local length = math.min(reach + Tune.PAST, attack.Radius or reach)
	local mouth = up(position, Tune.MOUTH)
	local way = (up(vector.create(position.x + toX, ahead.y, position.z + toZ), Tune.CHEST) - mouth) / reach
	length = math.max(math.min(length, Shared.Sight(mouth, mouth + way * length)), 2)

	local yaw = math.atan2(toX, toZ)
	EnemyWorld:set(entity, Components.Yaw, yaw)
	EnemyMovementService.Lock(entity, yaw)
	EnemyAttacksService.Telegraph(entity, attack, position, yaw, seconds, length)
	local width = attack.Width or 4
	local footprint = {}
	local floorY = TelegraphCore.Footprint(ArenaCore.Nav, ETelegraphs.Line, position, yaw, length, width, footprint)
	moves[entity] = {
		Stage = "Spit",
		Target = targetId,
		At = now,
		Until = now + seconds,
		From = position,
		Yaw = yaw,
		Length = length,
		Width = width,
		Footprint = if floorY then footprint else nil,
		HasSpat = false,
		Heaves = 0,
		LookAt = 0,
		IsStepping = false,
	}
	lines[targetId] = entity
end

function BentMiner.Hurt(entity: any)
	local move = moves[entity]
	if not move then return end
	if move.Stage == "Finish" then
		finish(entity, move)
	elseif move.Stage ~= "Open" then
		snap(entity, move, BLOW, TimeCore.EnemyClock)
	end
end

function BentMiner.Removing(entity: any, isKilled: boolean)
	reloads[entity] = nil
	local move = moves[entity]
	if not move then return end
	if move.Stage == "Spit" then EnemyAttacksService.Drop(entity) end
	local stage = move.Stage
	if isKilled and (stage == "Spit" or stage == "Reel") then
		snap(entity, move, DEATH, TimeCore.EnemyClock)
		return
	end
	if stage == "Reel" then EnemiesService.Act(entity, ECreatureActs.SilkDrop, nil, nil, 0, move.Target, true) end
	finish(entity, move)
end

function BentMiner.Step(now: number)
	for entity, move in moves do
		local stage = move.Stage
		if stage == "Spit" then
			stepSpit(entity, move, now)
		elseif stage == "Reel" then
			stepReel(entity, move, now)
		elseif now >= move.Until then
			finish(entity, move)
		elseif stage == "Finish" then
			local _, feet = Shared.CharacterOf(move.Target)
			EnemyMovementService.SetGoal(entity, feet)
		end
	end

	for characterId, untilAt in graces do
		-- One from before the run started over (and the clock with it) would hold until the clock is back there.
		if now >= untilAt or untilAt > now + Tune.GRACE then graces[characterId] = nil end
	end
	for characterId, grantedAt in granted do
		if now ~= grantedAt then granted[characterId] = nil end
	end
end

return BentMiner
