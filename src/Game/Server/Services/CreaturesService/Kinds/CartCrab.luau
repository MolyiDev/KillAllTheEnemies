-- The Cart Crab: hurt enough, it slams shut in its mine cart and takes next to nothing. Then it has to open: at somebody
-- standing at its claw it springs its trap, a warned snap, the hard blow; at nobody it only climbs out. Either way it is
-- soft while the cart is off it, and that is when to shoot it. An event that throws it knocks it open.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local EnemyAttacksService = require(ServerScriptService.Server.Services.EnemyAttacksService)
local EnemyMovementService = require(ServerScriptService.Server.Services.EnemyMovementService)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)

local CartCrab: Types.TCreatureKind = {}

-- Its ambush, in the data's order, and its states (EnemiesService.SetState), as its twin on the client reads them.
local AMBUSH = 2
local PLAIN, SHUT, SOFT = 0, 1, 2
-- What its shell is called among the shares of a blow it takes (Shared.SetHitShare).
local SHELL = "Shell"

local Tune = table.freeze({
	-- It shuts once it has lost this share of its health since it last opened, and never sooner than OPEN_SECONDS after:
	-- open, it is always worth a whole magazine.
	SHUT_SHARE = 0.2,
	OPEN_SECONDS = 4,
	-- The cart is down on it this long into its Shut clip; shut it takes SHUT_TAKES of a blow, for SHUT_MIN to SHUT_MAX.
	CART_DOWN = 0.29,
	SHUT_TAKES = 0.12,
	SHUT_MIN = 3.1,
	SHUT_MAX = 4.1,
	-- Somebody this near its claw, up to TURN degrees off the way it faces (it scrapes round to them), is snapped at.
	-- Past that it was walked round, and only opens.
	REACH = 8,
	TURN = 75,
	SAME_LEVEL = 5,
	-- The ambush: its clip starts this long after its warning (the rattle that gives it away), is off the floor OFF later
	-- and over CLIP after its start.
	RATTLE_SECONDS = 0.4,
	OFF = 0.36,
	CLIP = 1.7,
	-- Opening with nobody there: its clip, and how long it stands there soft after it.
	OPEN_CLIP = 0.9,
	SOFT_AFTER = 0.5,
	-- What it takes of a blow while the cart is off it.
	SOFT_TAKES = 1.75,
	HOLD_SPARE = 1,
})

type TPhase = "Open" | "Shut" | "Ambush" | "Soft"
type TBody = {
	Phase: TPhase,
	-- What it has lost since it last opened, and the enemy clock it may shut from.
	Taken: number,
	ShutFrom: number,
	-- When its phase ends, when it takes its next share of a blow (nil: it has), and the soonest its trap may spring.
	Until: number,
	TurnsAt: number?,
	SpringFrom: number,
}

local bodies: { [any]: TBody } = {}
local random = Random.new()

local function hold(entity: any, seconds: number)
	EnemyWorld:set(entity, Components.AttackIndex, AMBUSH)
	EnemyWorld:set(entity, Components.AttackWindup, seconds + Tune.HOLD_SPARE)
end

-- Open and on its way again.
local function release(entity: any, body: TBody, now: number)
	body.Phase = "Open"
	body.Taken = 0
	body.ShutFrom = now + Tune.OPEN_SECONDS
	body.TurnsAt = nil
	Shared.SetHitShare(entity, SHELL, nil)
	EnemyMovementService.Lock(entity, nil)
	EnemiesService.SetState(entity, PLAIN)
	EnemyWorld:set(entity, Components.AttackWindup, math.min(EnemyWorld:get(entity, Components.AttackWindup) or 0, 0))
end

local function shut(entity: any, body: TBody, now: number)
	body.Phase = "Shut"
	body.TurnsAt = now + Tune.CART_DOWN
	body.SpringFrom = now + Tune.SHUT_MIN
	body.Until = now + random:NextNumber(Tune.SHUT_MIN, Tune.SHUT_MAX)
	hold(entity, body.Until - now)
	-- Beside the hold: thrown out of it by an event, it slides shut as it was instead of walking.
	EnemyMovementService.Lock(entity, EnemyWorld:get(entity, Components.Yaw) or 0)
	EnemiesService.SetState(entity, SHUT)
end

local function open(entity: any, body: TBody, now: number)
	body.Phase = "Soft"
	body.TurnsAt = nil
	body.Until = now + Tune.OPEN_CLIP + Tune.SOFT_AFTER
	hold(entity, body.Until - now)
	Shared.SetHitShare(entity, SHELL, Tune.SOFT_TAKES)
	EnemiesService.SetState(entity, SOFT)
end

-- Where the nearest player it can snap at stands from it (a yaw), or nil.
local function preyOf(entity: any): number?
	local at, yaw = EnemyWorld:get(entity, Components.Position, Components.Yaw)
	if not at or not yaw then return nil end
	local best, bestSq = nil, Tune.REACH * Tune.REACH
	for id, feet in EnemyMovementService.Feet() do
		local dx, dz = feet.x - at.x, feet.z - at.z
		local sq = dx * dx + dz * dz
		if sq > bestSq or math.abs(feet.y - at.y) > Tune.SAME_LEVEL or EnemyMovementService.HasLure(id) then
			continue
		end
		local toward = math.atan2(dx, dz)
		local turn = (toward - yaw + math.pi) % (2 * math.pi) - math.pi
		if math.abs(turn) > math.rad(Tune.TURN) then continue end
		best, bestSq = toward, sq
	end

	return best
end

local function ambush(entity: any, body: TBody, now: number, yaw: number)
	local at, data = EnemyWorld:get(entity, Components.Position, Components.Data)
	if not at or not data then return end
	local attack = data.Attacks[AMBUSH]
	body.Phase = "Ambush"
	body.TurnsAt = now + Tune.RATTLE_SECONDS + Tune.OFF
	body.Until = now + Tune.RATTLE_SECONDS + Tune.CLIP
	hold(entity, body.Until - now)
	EnemyWorld:set(entity, Components.Yaw, yaw)
	EnemyMovementService.Lock(entity, yaw)
	local toward = at + Shared.WayOf(yaw) * (attack.Radius or 9)
	EnemiesService.Act(entity, ECreatureActs.CrabAmbush, at, toward, attack.Delay)
	EnemyAttacksService.Telegraph(entity, attack, at, yaw, attack.Delay)
end

function CartCrab.Spawned(entity: any)
	bodies[entity] = { Phase = "Open", Taken = 0, ShutFrom = 0, Until = 0, TurnsAt = nil, SpringFrom = 0 }
end

-- Its ambush is only ever started from its cart (ambush).
function CartCrab.MayStart(): boolean
	return false
end

function CartCrab.Hurt(entity: any, _: any?, landed: number)
	local body = bodies[entity]
	if body and body.Phase == "Open" then
		body.Taken += landed
	end
end

function CartCrab.Removing(entity: any)
	local body = bodies[entity]
	if not body then return end
	bodies[entity] = nil
	Shared.SetHitShare(entity, SHELL, nil)
	-- Killed in its snap, its claw never lands.
	if body.Phase == "Ambush" then EnemyAttacksService.Drop(entity) end
end

function CartCrab.Step(now: number)
	for entity, body in bodies do
		local windup = EnemyWorld:get(entity, Components.AttackWindup) or 0
		if body.Phase == "Open" then
			if body.Taken <= 0 or now < body.ShutFrom then continue end
			if body.Taken < Tune.SHUT_SHARE * (EnemyWorld:get(entity, Components.MaxHealth) or 0) then continue end
			-- Never half out of the floor (a wind-up of nothing: EnemiesService.Spawn, Burrow).
			if windup > 0 and EnemyWorld:get(entity, Components.AttackIndex) == 0 then continue end
			shut(entity, body, now)
			continue
		end

		-- Thrown off its hold by an event, its warning already taken back.
		if windup <= 0 then
			release(entity, body, now)
			continue
		end

		local turnsAt = body.TurnsAt
		if turnsAt and now >= turnsAt then
			body.TurnsAt = nil
			local isShut = body.Phase == "Shut"
			Shared.SetHitShare(entity, SHELL, if isShut then Tune.SHUT_TAKES else Tune.SOFT_TAKES)
			if not isShut then EnemiesService.SetState(entity, SOFT) end
		end

		if body.Phase == "Shut" and now >= body.SpringFrom then
			local yaw = preyOf(entity)
			if yaw then
				ambush(entity, body, now, yaw)
				continue
			end
			if now >= body.Until then open(entity, body, now) end
			continue
		end
		if now >= body.Until then release(entity, body, now) end
	end
end

return CartCrab
