-- The Web Spinner's puppets. It hangs over the crowd (TEnemy.IsOverhead), drops in on its thread, and casts at the two
-- ordinary monsters best placed under its hands: tied, each takes HELD_SHARE of a blow, walks a little quicker and is
-- hopped up on every pull of its Tend clip. A thread too long snaps and it casts again. Killed, all it held drop where
-- they are, stunned, and take the whole of every blow again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local EnemyMovementService = require(ServerScriptService.Server.Services.EnemyMovementService)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local TData = require(ReplicatedStorage.Types.TData)

local Tune = table.freeze({
	-- Its Spawn clip: it falls out of the roof and starts nothing till it has steadied.
	DROP_IN = 1.7,
	-- It looks for monsters this far round it, and best of all this far out to each hand and ahead of it.
	REACH = 16,
	SIDE = 3.5,
	AHEAD = 3.75,
	-- Its Cast clip: the threads are on them (flight and all), hook them up, and it is through.
	TIED_AT = 0.92,
	HOOK_AT = 1.05,
	CAST = 1.6,
	-- A thread past this (flat) snaps; and it does not cast at one already this near it.
	LONGEST = 22,
	-- A puppet: its share of a blow and its walk.
	HELD_SHARE = 0.35,
	HASTE = 1.15,
	-- The Tend clip's loop, and when in it each hand pulls: a hop at this speed (studs a second), the second of a hand's
	-- two a smaller one. A little ahead of the clip's beats, for the packets' way to the client.
	TEND = 2.4,
	PULLS = table.freeze({
		table.freeze({ At = 0.12, Hand = 1, Speed = 34 }),
		table.freeze({ At = 0.88, Hand = 2, Speed = 33 }),
		table.freeze({ At = 1.44, Hand = 1, Speed = 27 }),
		table.freeze({ At = 1.88, Hand = 2, Speed = 28 }),
	}),
	-- Slower than this (studs a second) it hangs in place and tends; faster it climbs along and does not pull.
	HANGING = 2.5,
	-- Seconds between looks for a free monster, and after a thread snapped.
	LOOK_EVERY = 0.5,
	RECAST = 2.2,
	-- What it held drops stunned this long, tossed up at this speed as the threads let go.
	STUN = 3,
	STUN_UP = 24,
})

local TIES = table.freeze({ ECreatureActs.TieLeft, ECreatureActs.TieRight })

type TSpinner = {
	-- The monster on each hand (left, right), nil for a free one, and whether its thread is on it yet.
	Hands: { [number]: any },
	Tied: { [number]: boolean },
	-- What MayStart found for each free hand, for Started.
	Picks: { [number]: any },
	-- The cast under way: when it began (nil: none), whether the threads are on, whether it has hooked them up.
	CastAt: number?,
	HasTied: boolean,
	HasHooked: boolean,
	NextLookAt: number,
	-- The Tend loop under way, and how many of its pulls are done.
	TendAt: number,
	Pulls: number,
}

local spinners: { [any]: TSpinner } = {}
-- Whose each held monster is.
local holders: { [any]: any } = {}
-- When each dropped monster gets up.
local stunned: { [any]: number } = {}
local near: { any } = {}
local one: { any } = {}

local WebSpinner: Types.TCreatureKind = {}

-- Whether a monster may be held: an ordinary one on its feet, nobody's yet, whose share of a blow is its own to change.
local function isHoldable(entity: any): boolean
	if holders[entity] or stunned[entity] then return false end
	local data, windup, index, share =
		EnemyWorld:get(entity, Components.Data, Components.AttackWindup, Components.AttackIndex, Components.HitShare)
	if not data or share then return false end
	if data.IsBoss or data.Boss or data.IsUnstoppable or data.IsCreature or data.IsProp or data.IsScenery then
		return false
	end
	if data.Treasure or data.Flight or data.BaseMovementSpeed <= 0 then return false end
	if EnemyWorld:has(entity, Tags.Submerged) or EnemyWorld:has(entity, Tags.Rooted) then return false end
	-- Not one climbing out of the floor or going back under (a wind-up with no attack).
	return not (windup and windup > 0 and index == 0)
end

local function flatSq(a: vector, b: vector): number
	local dx, dz = a.x - b.x, a.z - b.z
	return dx * dx + dz * dz
end

-- The best free monster for each free hand into its Picks; whether there is any.
local function pick(entity: any, spinner: TSpinner, position: vector): boolean
	local yaw = EnemyWorld:get(entity, Components.Yaw) or 0
	local forward = Shared.WayOf(yaw)
	local left = vector.create(forward.z, 0, -forward.x)
	Shared.CrowdNear(position, Tune.REACH, near)
	table.clear(spinner.Picks)
	local hasAny = false
	for hand = 1, 2 do
		if spinner.Hands[hand] then continue end
		local spot = position + forward * Tune.AHEAD + left * (if hand == 1 then Tune.SIDE else -Tune.SIDE)
		local best, bestSq = nil, math.huge
		for _, other in near do
			if other == entity or other == spinner.Picks[1] then continue end
			local at = EnemyWorld:get(other, Components.Position)
			if not at then continue end
			local sq = flatSq(at, spot)
			if sq >= bestSq or not isHoldable(other) then continue end
			best, bestSq = other, sq
		end
		spinner.Picks[hand] = best
		hasAny = hasAny or best ~= nil
	end

	return hasAny
end

-- A monster is a puppet, or its own again. Its speed by a factor: a debuff may have written its own over it meanwhile.
local function setPuppet(prey: any, isHeld: boolean)
	if not EnemyWorld:contains(prey) then return end
	local speed = EnemyWorld:get(prey, Components.MovementSpeed)
	if isHeld then
		EnemyWorld:set(prey, Components.HitShare, Tune.HELD_SHARE)
		if speed then EnemyWorld:set(prey, Components.MovementSpeed, speed * Tune.HASTE) end
		return
	end
	EnemyWorld:remove(prey, Components.HitShare)
	if speed then EnemyWorld:set(prey, Components.MovementSpeed, speed / Tune.HASTE) end
end

-- What hand `hand` holds let go of.
local function untie(spinner: TSpinner, hand: number)
	local prey = spinner.Hands[hand]
	if not prey then return end
	spinner.Hands[hand] = nil
	holders[prey] = nil
	if spinner.Tied[hand] then setPuppet(prey, false) end
	spinner.Tied[hand] = false
end

local function idOf(entity: any): number
	return EnemyWorld:get(entity, Components.InstanceId) or 0
end

-- A hand's thread too long: it snaps, and the hand is free for another in a while.
local function snap(entity: any, spinner: TSpinner, hand: number, now: number)
	EnemiesService.Act(entity, ECreatureActs.TieSnap, nil, nil, 0, idOf(spinner.Hands[hand]))
	untie(spinner, hand)
	spinner.NextLookAt = math.max(spinner.NextLookAt, now + Tune.RECAST)
end

local function toss(prey: any, speed: number)
	one[1] = prey
	EnemyMovementService.Toss(one, speed)
	one[1] = nil
end

local function stepCast(entity: any, spinner: TSpinner, castAt: number, now: number)
	local t = now - castAt
	if t >= Tune.TIED_AT and not spinner.HasTied then
		spinner.HasTied = true
		for hand = 1, 2 do
			local prey = spinner.Hands[hand]
			if not prey or spinner.Tied[hand] then continue end
			spinner.Tied[hand] = true
			setPuppet(prey, true)
		end
	end
	if t >= Tune.HOOK_AT and not spinner.HasHooked then
		spinner.HasHooked = true
		for hand = 1, 2 do
			if spinner.Hands[hand] then toss(spinner.Hands[hand], Tune.PULLS[1].Speed) end
		end
	end
	if t < Tune.CAST then return end
	spinner.CastAt = nil
	spinner.TendAt = castAt + Tune.CAST
	spinner.Pulls = 0
	EnemyMovementService.Lock(entity, nil)
end

-- Its hands at work: said again each loop to whoever sees it, and each pull a hop of what is on that hand.
local function stepTend(entity: any, spinner: TSpinner, now: number)
	local t = now - spinner.TendAt
	if t >= Tune.TEND then
		spinner.TendAt += Tune.TEND
		-- A frame longer than a loop: from here.
		if now - spinner.TendAt >= Tune.TEND then spinner.TendAt = now end
		spinner.Pulls = 0
		for hand = 1, 2 do
			local prey = spinner.Hands[hand]
			if prey then EnemiesService.Act(entity, TIES[hand], nil, nil, 0, idOf(prey)) end
		end
		return
	end

	local pull = Tune.PULLS[spinner.Pulls + 1]
	if not pull or t < pull.At then return end
	spinner.Pulls += 1
	local prey = spinner.Hands[pull.Hand]
	local velocity = EnemyWorld:get(entity, Components.Velocity)
	if not prey or not velocity then return end
	if velocity.x * velocity.x + velocity.z * velocity.z < Tune.HANGING * Tune.HANGING then toss(prey, pull.Speed) end
end

function WebSpinner.Spawned(entity: any)
	-- Held through its fall as a body climbing out of the floor is (attack 0).
	EnemyWorld:set(entity, Components.AttackWindup, Tune.DROP_IN)
	EnemyWorld:set(entity, Components.AttackIndex, 0)
	spinners[entity] = {
		Hands = {},
		Tied = { false, false },
		Picks = {},
		CastAt = nil,
		HasTied = false,
		HasHooked = false,
		NextLookAt = 0,
		TendAt = 0,
		Pulls = 0,
	}
end

function WebSpinner.MayStart(entity: any): boolean
	local now = TimeCore.EnemyClock
	local spinner = spinners[entity]
	if not spinner or spinner.CastAt or now < spinner.NextLookAt then return false end
	if spinner.Hands[1] and spinner.Hands[2] then return false end
	spinner.NextLookAt = now + Tune.LOOK_EVERY
	local position = EnemyWorld:get(entity, Components.Position)
	return position ~= nil and pick(entity, spinner, position)
end

function WebSpinner.Started(entity: any, _: number, _: TData.TEnemyAttack, _: vector, _: number)
	local spinner = spinners[entity]
	if not spinner then return end
	local now = TimeCore.EnemyClock
	spinner.CastAt = now
	spinner.HasTied = false
	spinner.HasHooked = false
	EnemyMovementService.Lock(entity, EnemyWorld:get(entity, Components.Yaw) or 0)
	for hand = 1, 2 do
		local prey = spinner.Picks[hand]
		-- Another spinner's by now, both having looked in the one step of the crowd.
		if not prey or spinner.Hands[hand] or not EnemyWorld:contains(prey) or holders[prey] then continue end
		spinner.Hands[hand] = prey
		spinner.Tied[hand] = false
		holders[prey] = entity
		EnemiesService.Act(entity, TIES[hand], nil, nil, Tune.TIED_AT, idOf(prey))
	end
	table.clear(spinner.Picks)
end

-- Cut down: every monster it held falls where it is, off whatever it was winding up.
local function drop(entity: any, spinner: TSpinner)
	local untilAt = TimeCore.EnemyClock + Tune.STUN
	for hand = 1, 2 do
		local prey = spinner.Hands[hand]
		if not prey then continue end
		untie(spinner, hand)
		-- Killed by the same volley.
		if not EnemyWorld:contains(prey) or not EnemyWorld:get(prey, Components.InstanceId) then continue end
		EnemiesService.Act(entity, ECreatureActs.TieFall, nil, nil, Tune.STUN, idOf(prey), true)
		one[1] = prey
		EnemyMovementService.Throw(one, Tune.STUN_UP)
		one[1] = nil
		EnemyMovementService.Lock(prey, EnemyWorld:get(prey, Components.Yaw) or 0)
		stunned[prey] = untilAt
	end
end

function WebSpinner.Removing(entity: any, isKilled: boolean)
	local spinner = spinners[entity]
	if not spinner then return end
	spinners[entity] = nil
	if isKilled then
		drop(entity, spinner)
		return
	end
	untie(spinner, 1)
	untie(spinner, 2)
end

function WebSpinner.Step(now: number)
	for entity, spinner in spinners do
		local position = EnemyWorld:get(entity, Components.Position)
		if not position then continue end
		for hand = 1, 2 do
			local prey = spinner.Hands[hand]
			local at = if prey then EnemyWorld:get(prey, Components.Position) else nil
			if at and flatSq(at, position) > Tune.LONGEST * Tune.LONGEST then snap(entity, spinner, hand, now) end
		end
		local castAt = spinner.CastAt
		if castAt then
			stepCast(entity, spinner, castAt, now)
		elseif spinner.Hands[1] or spinner.Hands[2] then
			stepTend(entity, spinner, now)
		end
	end

	for prey, untilAt in stunned do
		if now < untilAt then continue end
		stunned[prey] = nil
		EnemyMovementService.Lock(prey, nil)
	end
end

-- A held monster gone (killed, taken under the floor, off the map) frees the hand; its clients see the thread go slack.
EnemiesService.OnEnemyRemoving:Connect(function(entity: any)
	stunned[entity] = nil
	local holder = holders[entity]
	if not holder then return end
	local spinner = spinners[holder]
	holders[entity] = nil
	if not spinner then return end
	for hand = 1, 2 do
		if spinner.Hands[hand] ~= entity then continue end
		spinner.Hands[hand] = nil
		spinner.Tied[hand] = false
		spinner.NextLookAt = math.max(spinner.NextLookAt, TimeCore.EnemyClock + Tune.LOOK_EVERY)
	end
end)

return WebSpinner
