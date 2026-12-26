-- The Long Neck's three blows, each held to the end of its clip (longNeckTune): its neck dropped on a line ahead, its
-- head stuck in the floor after it (what a gun hits of it goes with it); its club swung all the way round it; and a
-- boulder slung at who keeps away, by one of them at a time however many stand. Killed before it lets the rock go, the
-- rock's warning goes with it; a rock in the air lands.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local EnemyAttacksService = require(script.Parent.Parent.Parent.EnemyAttacksService)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local longNeckTune = require(ReplicatedStorage.Shared.Utils.longNeckTune)
local setAimPieces = require(ReplicatedStorage.Shared.Utils.setAimPieces)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local Types = require(script.Parent.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)

local SLAM, SPIN, ROCK = longNeckTune.SLAM, longNeckTune.SPIN, longNeckTune.ROCK

-- From one of them letting a rock go to the next that may bite one out.
local THROW_GAP = 2.5

local LongNeck: Types.TCreatureKind = {}

-- A blow in progress: which, when its warning can no longer be taken back (its blow, or its rock let go), and when its
-- clip lets it go.
type TMove = { Index: number, SureAt: number, EndAt: number, IsStuck: boolean }
local moves: { [any]: TMove } = {}
-- Who has the rock, and the enemy clock the next may bite one out.
local thrower: any = nil
local throwsFrom = 0
local lastNow = 0
-- The clock one was last let try a rock at: the crowd's step asks every body before any of them has started, so two asked
-- in one step both threw. One a step, and each one asked once before any is asked again (its spot may be out of reach).
local triedAt = -math.huge
local hasTried: { [any]: true } = {}

local function setStuck(entity: any, move: TMove, isStuck: boolean)
	if move.IsStuck == isStuck then return end
	move.IsStuck = isStuck
	EnemiesService.SetState(entity, if isStuck then longNeckTune.STUCK_STATE else 0)
	setAimPieces(entity, if isStuck then longNeckTune.STUCK else nil)
end

local function letGo(entity: any, move: TMove)
	moves[entity] = nil
	if thrower == entity then thrower = nil end
	setStuck(entity, move, false)
	EnemyMovementService.Lock(entity, nil)
end

function LongNeck.MayStart(entity: any, index: number, _: TData.TEnemyAttack, targetId: number): boolean
	if index ~= longNeckTune.BOULDER then return true end
	-- Never at a barricade: it walks up to one and drops its neck on it.
	local now = TimeCore.EnemyClock
	if targetId <= 0 or thrower ~= nil or now < throwsFrom then return false end
	if triedAt == now or hasTried[entity] then return false end
	triedAt = now
	hasTried[entity] = true
	return true
end

function LongNeck.Started(entity: any, index: number, attack: TData.TEnemyAttack, center: vector)
	local at, yaw = EnemyWorld:get(entity, Components.Position, Components.Yaw)
	if not at or not yaw then return end
	local now = TimeCore.EnemyClock
	local sure, length = SLAM.BLOW, SLAM.LENGTH
	if index == longNeckTune.BOULDER then
		sure, length = ROCK.RELEASE, ROCK.LENGTH
		thrower = entity
		throwsFrom = now + ROCK.RELEASE + THROW_GAP
		local flight = longNeckTune.FlightOf(vector.magnitude(vector.create(center.x - at.x, 0, center.z - at.z)))
		EnemyAttacksService.Telegraph(entity, attack, center, yaw, ROCK.RELEASE + flight)
	else
		if index == longNeckTune.TAIL_SPIN then
			sure, length = SPIN.BLOW, SPIN.LENGTH
		end
		EnemyAttacksService.Telegraph(entity, attack, at, yaw, attack.Delay)
	end
	moves[entity] = { Index = index, SureAt = now + sure, EndAt = now + length, IsStuck = false }
	EnemyMovementService.Lock(entity, yaw)
end

function LongNeck.Removing(entity: any)
	local move = moves[entity]
	if not move then return end
	moves[entity] = nil
	if thrower == entity then thrower = nil end
	EnemyMovementService.Lock(entity, nil)
	if TimeCore.EnemyClock < move.SureAt then EnemyAttacksService.Drop(entity) end
end

function LongNeck.Step(now: number)
	-- A run started over starts the clock over.
	if now < lastNow then
		throwsFrom = 0
		triedAt = -math.huge
	end
	lastNow = now
	-- A step went by with nobody left to ask: all of them again.
	if now - triedAt > 1.5 * TimeCore.FIXED_DT then table.clear(hasTried) end
	for entity, move in moves do
		if now < move.SureAt then
			-- Thrown off its blow by an event (EnemyMovementService.Throw): its warning is taken back already.
			if (EnemyWorld:get(entity, Components.AttackWindup) or 0) <= 0 then letGo(entity, move) end
			continue
		end
		if thrower == entity then thrower = nil end
		if move.Index == longNeckTune.NECK_SLAM then
			setStuck(entity, move, now < move.SureAt + SLAM.LOOSE - SLAM.BLOW)
		end
		if now >= move.EndAt then letGo(entity, move) end
	end
end

return LongNeck
