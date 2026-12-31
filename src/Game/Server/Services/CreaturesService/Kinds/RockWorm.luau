-- The Rock Worm: it lives under the floor. There it hunts along the floor's own paths, out of every reach (Tags.Submerged,
-- out of the hash), a trail of cracking rock over it; near a player the rock boils under a circle and it bursts up
-- through it, strikes at whoever is in its reach, and goes under again. Its blows land on the crowd too, for whoever it
-- was after. At most MOST_ON dig so at a time, over the whole map: the rest come up further off, with no trail over them, and
-- throw rocks for as long as their target is in range (a trail apiece was what a phone paid for; the user, 2026-12-31).
-- A WAVE NEVER HANGS ON IT: under for MAX_UNDER it comes up where it is, a target or none. AND IT PLUGS NO WAY IN: in a
-- narrow place it comes up only where it reaches its target from, for one blow, the crowd walking past it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local EnemyAttacksService = require(ServerScriptService.Server.Services.EnemyAttacksService)
local EnemyMovementService = require(ServerScriptService.Server.Services.EnemyMovementService)
local NavService = require(ServerScriptService.Server.Services.NavService)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TelegraphCore = require(ReplicatedStorage.Shared.Core.TelegraphCore)
local setAimPieces = require(ReplicatedStorage.Shared.Utils.setAimPieces)
local wormTune = require(ReplicatedStorage.Shared.Utils.wormTune)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local TData = require(ReplicatedStorage.Types.TData)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local Tune = table.freeze({
	-- It hunts in steps this long (seconds): its trail is sent coarser yet.
	HUNT_DT = 0.1,
	-- Under the floor it turns this fast (degrees a second), so a player who cuts across it is overshot, and picks up its
	-- speed over RAMP seconds.
	TURN = 150,
	RAMP = 0.5,
	-- Straight at a target this near with nothing between; the floor's paths past it.
	STRAIGHT = 12,
	-- It comes up under a target this near, by the floor's paths too (not through a wall), at the earliest after
	-- MIN_UNDER. At most MOST_ON go at anybody at a time.
	CATCH = 10,
	CATCH_PATH = 18,
	MIN_UNDER = 1.3,
	MOST_ON = 2,
	-- The rest go round them this far out, turning out or in by how far off it they are, and come up to throw this far from
	-- them (least, most), where their mouth (this high) sees them.
	RING = 28,
	RING_EASE = 8,
	STAND_LEAST = 22,
	STAND_MOST = 36,
	MOUTH_UP = 8,
	-- Standing, it looks for its target this often, throws again its attack's Cooldown (times up to 1 + THROW_SPREAD) after the
	-- last, and goes under once it has had nobody to throw at for LOSE. A throw is over this long after it starts.
	LOOK_EVERY = 0.3,
	THROW_SPREAD = 0.35,
	LOSE = 1.6,
	THROW_OVER = 1.8,
	-- Under this long with nobody caught, it comes up on the first roomy floor; past LAST_UNDER, on any.
	MAX_UNDER = 6.2,
	LAST_UNDER = 7,
	-- Roomy floor has this many studs across it every way (seen this far to each side).
	ROOM = 9,
	ROOM_LOOK = 6,
	-- Up, it picks its blow this long into its Spawn clip (which settles from there), waits this long for somebody to come
	-- into reach, and throws at most this many blows.
	READY_AT = 1.2,
	WAIT = 0.7,
	MOST_BLOWS = 2,
	-- Its Strike hands over to the next thing this long after it starts, its Lunge this long after it lands.
	STRIKE_OVER = 2.25,
	LUNGE_OVER = 0.65,
	-- Turning to a target between blows, degrees a second.
	UP_TURN = 260,
	-- What it takes of a blow while its jaws are in the floor.
	STUCK_SHARE = 1.6,
	-- The share of its health each of the crowd loses to its blow: an ordinary body, a heavy one, a giant (by Mass).
	CROWD_SHARES = table.freeze({ 0.85, 0.35, 0.12 }),
	HEAVY_FROM = 2.5,
	GIANT_FROM = 9,
	CROWD_TOSS = 30,
	CROWD_PUSH = 7,
	-- A body whose edge is in the blow is in it.
	CROWD_REACH = 0.8,
	-- Held: a wind-up no tick runs out, with attack 0 (it stands where it is and starts nothing of its own).
	HOLD = 1e6,
	UNDER_IMMUNITY = 1e9,
	HIT_SOURCE = "Stuck",
})

local EState = table.freeze({ New = 0, Hunting = 1, Boiling = 2, Rising = 3, Waiting = 4, Striking = 5, Sinking = 6 })

type TWorm = {
	State: number,
	-- The enemy clock its state began at, and what of the state is done (its blow landed, its jaws out).
	Since: number,
	Beat: number,
	-- Under the floor: where its head is and the way it goes, how fast it hunts, and the leg of its trail not sent yet.
	Head: vector,
	Heading: number,
	Speed: number,
	NextAt: number,
	LegFrom: vector,
	LegAt: number,
	-- Whom it is after: a character's id or a lure's.
	Target: number?,
	Index: number,
	Yaw: number,
	Blows: number,
	-- Which way round it goes, 1 or -1.
	Side: number,
	IsNarrow: boolean,
	-- It is one of the MOST_ON that go at their target, until it goes under again.
	HasTurn: boolean,
	-- It came up to throw: when it last had its target in range, looks for them next and may throw next.
	Stands: boolean,
	SeenAt: number,
	LookAt: number,
	ThrowAt: number,
}

local worms: { [any]: TWorm } = {}
local reusableCrowd: { any } = {}
local oneBody: { any } = {}
local random = Random.new()

local function flatYaw(from: vector, to: vector): number
	return math.atan2(to.x - from.x, to.z - from.z)
end

local function turned(from: number, to: number, most: number): number
	local diff = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + math.clamp(diff, -most, most)
end

local function attackOf(entity: any, index: number): TData.TEnemyAttack
	return (EnemyWorld:get(entity, Components.Data) :: TData.TEnemy).Attacks[index]
end

-- Target `id`'s field, the floor's node under `at` and what that node costs on it; nil with no way (or none known yet).
local function fieldAt(id: number, at: vector): (NavService.TNavField?, number, number)
	local nav = ArenaCore.Nav
	local field = NavService.CharacterFields[id]
	if not nav or not field or not field.IsReady then return nil, 0, 0 end
	local node = ArenaCore.NodeAt(nav, at.x, at.y, at.z, ArenaCore.MAX_STEP)
	if node == ArenaCore.NO_NODE then return nil, 0, 0 end
	local cost = buffer.readu32(field.Dist, node * 4)
	if cost == NavService.INF then return nil, 0, 0 end
	return field, node, cost
end

-- How far `at` is from target `id` by the floor's paths; nil with no way.
local function pathTo(id: number, at: vector): number?
	local field, _, cost = fieldAt(id, at)
	return if field then cost * ArenaCore.CELL_SIZE / ArenaCore.COST_ORTHOGONAL else nil
end

-- The way the floor's paths go from `at` to target `id`: down its field, every lower neighbour pulling (the crowd's own
-- walk, enemiesUpdate's fieldDirection).
local function pathWay(id: number, at: vector): vector?
	local nav = ArenaCore.Nav
	local field, node, here = fieldAt(id, at)
	if not nav or not field then return nil end
	local sum = vector.zero
	for d = 1, 8 do
		local next = buffer.readi32(nav.NodeLinks, node * 32 + (d - 1) * 4)
		if next == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, next) ~= 0 then continue end
		local there = buffer.readu32(field.Dist, next * 4)
		if there >= here then continue end
		sum += vector.create(ArenaCore.DX[d], 0, ArenaCore.DZ[d]) * ((here - there) / (if d > 4 then 2 else 1))
	end

	return if vector.magnitude(sum) > 1e-6 then vector.normalize(sum) else nil
end

-- Whether the floor round `at` is wider than a neck every way across it, so the crowd has room beside a worm.
local function isRoomy(at: vector): boolean
	for i = 0, 3 do
		local way = Shared.WayOf(i * math.pi / 4)
		local across = EnemyMovementService.RunLength(at, way, Tune.ROOM_LOOK)
			+ EnemyMovementService.RunLength(at, way * -1, Tune.ROOM_LOOK)
		if across < Tune.ROOM then return false end
	end

	return true
end

-- Whether a warning of `attack` at `center` would lie on another of the crowd's.
local function isTaken(attack: TData.TEnemyAttack, center: vector, yaw: number, aim: vector): boolean
	local kind, size, width = TelegraphCore.ShapeOf(attack)
	for _, warning in EnemyAttacksService.GetWarnings() do
		if warning.IsBoss then continue end
		if TelegraphCore.IsOnTopOf(kind, center, yaw, size, width, aim, warning) then return true end
	end

	return false
end

-- How many worms are after target `id`.
local function countAfter(id: number): number
	local after = 0
	for _, worm in worms do
		if worm.Target == id then
			after += 1
		end
	end

	return after
end

-- How many dig at somebody now, whoever it is.
local function countDigging(): number
	local digging = 0
	for _, worm in worms do
		if worm.HasTurn then
			digging += 1
		end
	end

	return digging
end

-- Whom a worm with its head at `head` goes after: the lure that reaches it, else the nearest by path, the fewer worms
-- already after them the better.
local function pickTarget(head: vector): number?
	local lureId = EnemyMovementService.LureReaching(head)
	if lureId then return lureId end
	local best: number? = nil
	local bestScore = math.huge
	for id, feet in EnemyMovementService.Feet() do
		if EnemyMovementService.HasLure(id) then continue end
		local score = (pathTo(id, head) or Shared.FlatDistance(feet, head) * 3) * (1 + 0.3 * countAfter(id))
		if score >= bestScore then continue end
		best, bestScore = id, score
	end

	return best
end

-- Where it comes up under target `id`, the floor under them at `floor`: where their run has them `seconds` on, on open
-- floor. One who runs on without looking is caught, one who turns or stops is not.
local function aimAt(id: number, floor: vector, seconds: number): vector
	local offset = EnemyMovementService.AheadOf(id, floor, seconds) - floor
	local lead = vector.magnitude(offset)
	if lead < 1 then return floor end
	local way = offset / lead
	return Shared.FloorAt(floor + way * EnemyMovementService.RunLength(floor, way, lead)) or floor
end

local function sendLeg(entity: any, worm: TWorm, now: number)
	if now - worm.LegAt < 1e-3 then return end
	EnemiesService.Act(entity, ECreatureActs.WormTrail, worm.LegFrom, worm.Head, now - worm.LegAt, 0, true)
	worm.LegFrom = worm.Head
	worm.LegAt = now
end

-- Held by its kind's clock alone: no tick runs its wind-up out, so the crowd's update starts nothing for it and the
-- crowd's flow takes it nowhere.
local function hold(entity: any)
	EnemyWorld:set(entity, Components.AttackWindup, Tune.HOLD)
	EnemyWorld:set(entity, Components.AttackIndex, 0)
end

-- Out of everything's reach, where it stands, and off to hunt.
local function goUnder(entity: any, worm: TWorm, now: number)
	local at = EnemyWorld:get(entity, Components.Position) or worm.Head
	EnemyWorld:set(entity, Components.Immunity, Tune.UNDER_IMMUNITY)
	EnemyWorld:add(entity, Tags.Submerged)
	EnemiesSpatialHash:Remove(entity)
	EnemiesService.SetState(entity, wormTune.UNDER)
	hold(entity)
	worm.State = EState.Hunting
	worm.Since = now
	worm.NextAt = now
	worm.Head = at
	worm.Heading = EnemyWorld:get(entity, Components.Yaw) or worm.Heading
	worm.LegFrom = at
	worm.LegAt = now
	worm.Target = pickTarget(at)
	worm.Blows = 0
	worm.HasTurn = false
	worm.Stands = false
end

-- The rock boils at `spot`, its trail (if it has one) darting there: it comes up as its circle lands.
local function boil(entity: any, worm: TWorm, spot: vector, now: number)
	if worm.HasTurn then
		sendLeg(entity, worm, now)
		EnemiesService.Act(entity, ECreatureActs.WormTrail, worm.Head, spot, wormTune.DART_SECONDS, 0, true)
	end
	worm.Head = spot
	EnemyWorld:set(entity, Components.Position, spot)

	local attack = attackOf(entity, wormTune.BURST)
	EnemyAttacksService.Telegraph(entity, attack, spot, 0, attack.Delay)
	EnemiesService.Act(entity, ECreatureActs.WormBoil, spot, nil, attack.Delay, 0, true)
	worm.State = EState.Boiling
	worm.Since = now
	worm.IsNarrow = not isRoomy(spot)
end

-- Whether one at `spot` could throw at somebody standing at `feet`.
local function canThrow(spot: vector, feet: vector): boolean
	local mouth = spot + vector.create(0, Tune.MOUTH_UP, 0)
	return Shared.CanSee(mouth, feet + vector.create(0, 3, 0), 1)
end

-- Whether it comes up now, and it does: under its target once near enough, out of their reach to throw at them when it is not
-- its turn, or wherever it is once its time is up.
local function tryBoil(entity: any, worm: TWorm, id: number?, feet: vector?, now: number): boolean
	local head = worm.Head
	local under = now - worm.Since
	local burst = attackOf(entity, wormTune.BURST)
	if id and feet and worm.HasTurn and under >= Tune.MIN_UNDER and Shared.FlatDistance(feet, head) <= Tune.CATCH then
		local path = if ArenaCore.Nav then pathTo(id, head) else 0
		if path and path <= Tune.CATCH_PATH then
			local spot = aimAt(id, Shared.FloorAt(feet) or feet, burst.Delay)
			if not isTaken(burst, spot, 0, feet) then
				boil(entity, worm, spot, now)
				return true
			end
		end
	end

	local floor = Shared.FloorAt(head) or head
	if id and feet and not worm.HasTurn and under >= Tune.MIN_UNDER then
		local away = Shared.FlatDistance(feet, floor)
		local isApart = away >= Tune.STAND_LEAST and away <= Tune.STAND_MOST
		if isApart and isRoomy(floor) and not isTaken(burst, floor, 0, floor) and canThrow(floor, feet) then
			worm.Stands = true
			boil(entity, worm, floor, now)
			return true
		end
	end
	if under < Tune.MAX_UNDER then return false end
	if under < Tune.LAST_UNDER and (not isRoomy(floor) or isTaken(burst, floor, 0, floor)) then return false end
	boil(entity, worm, floor, now)
	worm.HasTurn = false
	return true
end

-- One step of its hunt: its head along the paths toward its target.
local function hunt(entity: any, worm: TWorm, now: number)
	local allFeet = EnemyMovementService.Feet()
	local id = worm.Target
	if not id or not allFeet[id] then
		id = pickTarget(worm.Head)
		worm.Target = id
		worm.HasTurn = false
	end
	local feet = if id then allFeet[id] else nil
	-- One on no floor of its own (a rock's top, in a dome) no circle reaches: it stays out round them, or it would come up
	-- beside them time after time and kill nobody but the crowd that can get at them.
	if not feet or not Shared.FloorAt(feet) then
		worm.HasTurn = false
	elseif id and not worm.HasTurn then
		worm.HasTurn = countDigging() < Tune.MOST_ON
		-- Its trail starts where it is now: it had none.
		if worm.HasTurn then
			worm.LegFrom = worm.Head
			worm.LegAt = now
		end
	end
	if tryBoil(entity, worm, id, feet, now) then return end
	-- Nobody to go after: it lies still until its time under is up.
	if not id or not feet then return end

	local head = worm.Head
	local distance = Shared.FlatDistance(feet, head)
	if distance < 0.5 then return end
	local way = Shared.WayOf(flatYaw(head, feet))
	if distance > Tune.STRAIGHT or EnemyMovementService.RunLength(head, way, distance) < distance - 3 then
		way = pathWay(id, head) or way
	end
	if not worm.HasTurn and distance < Tune.RING + Tune.RING_EASE then
		local out = math.clamp((Tune.RING - distance) / Tune.RING_EASE, -1, 1)
		way = vector.normalize(way * -out + vector.create(-way.z, 0, way.x) * worm.Side)
	end

	local dt = Tune.HUNT_DT
	worm.Heading = turned(worm.Heading, math.atan2(way.x, way.z), math.rad(Tune.TURN) * dt)
	local step = worm.Speed * math.min(0.4 + 0.6 * (now - worm.Since) / Tune.RAMP, 1) * dt
	-- Off the floor the way it is still turning from: straight down the path, or it waits a step.
	local to = Shared.FloorAt(head + Shared.WayOf(worm.Heading) * step)
	if not to then
		to = Shared.FloorAt(head + way * step)
		if to then worm.Heading = math.atan2(way.x, way.z) end
	end
	if to then
		worm.Head = to
		EnemyWorld:set(entity, Components.Position, to)
	end
	if worm.HasTurn and now - worm.LegAt >= wormTune.LEG_SECONDS then sendLeg(entity, worm, now) end
end

-- Up through the floor (its Spawn clip, which breaks it as the circle lands): the same body, back in everybody's reach.
local function rise(entity: any, worm: TWorm, now: number)
	EnemyWorld:remove(entity, Tags.Submerged)
	EnemiesSpatialHash:AddAABB(entity, worm.Head, EnemyWorld:get(entity, Components.HalfExtents) :: vector)
	EnemiesService.SetState(entity, 0)
	EnemiesService.Resurface(entity, worm.Head)
	hold(entity)
	Shared.SetPassable(entity, worm.IsNarrow)
	worm.Yaw = EnemyWorld:get(entity, Components.Yaw) or 0
	worm.State = EState.Rising
	worm.Since = now
	worm.Beat = 0
end

local function crowdShare(data: TData.TEnemy): number
	local mass = data.Mass
	local shares = Tune.CROWD_SHARES
	return if mass >= Tune.GIANT_FROM then shares[3] elseif mass >= Tune.HEAVY_FROM then shares[2] else shares[1]
end

-- Its blow on the monsters it lands on, for whoever it was after: they led it there. One volley a figure, then what is
-- left of them thrown up and out.
local function hurtCrowd(entity: any, worm: TWorm, attack: TData.TEnemyAttack)
	local kind, size, width = TelegraphCore.ShapeOf(attack)
	local center, yaw = worm.Head, worm.Yaw
	Shared.CrowdNear(center, size + Tune.CROWD_REACH, reusableCrowd)
	local byFigure: { [number]: { any } } = {}
	local hit = {}
	for _, other in reusableCrowd do
		if other == entity then continue end
		local at, data, maxHealth = EnemyWorld:get(other, Components.Position, Components.Data, Components.MaxHealth)
		if not at or not data or not maxHealth then continue end
		if data.IsBoss or data.IsProp or data.Treasure or data.IsOverhead then continue end
		if math.abs(at.y - center.y) > TelegraphCore.HEIGHT then continue end
		local x, z = TelegraphCore.ToLocal(center, yaw, at)
		if TelegraphCore.Distance(kind, size, width, x, z) > Tune.CROWD_REACH then continue end
		local figure = maxHealth * crowdShare(data)
		local list = byFigure[figure]
		if not list then
			list = {}
			byFigure[figure] = list
		end
		table.insert(list, other)
		table.insert(hit, other)
	end
	table.clear(reusableCrowd)
	if #hit == 0 then return end

	local inflictor = if worm.Target then CharacterCore.GetCharacterByInstanceId(worm.Target) else nil
	for figure, list in byFigure do
		EnemiesService.DamageMultiple(inflictor, list, figure)
	end
	EnemyMovementService.Toss(hit, Tune.CROWD_TOSS)
	for _, other in hit do
		local at = if EnemyWorld:contains(other) then EnemyWorld:get(other, Components.Position) else nil
		if not at then continue end
		oneBody[1] = other
		EnemyMovementService.Push(oneBody, (at - center) :: any, Tune.CROWD_PUSH)
	end
	oneBody[1] = nil
end

local function sink(entity: any, worm: TWorm, now: number)
	EnemiesService.Burrow(entity, wormTune.SINK_LENGTH)
	EnemiesService.Act(entity, ECreatureActs.WormSink, worm.Head)
	hold(entity)
	worm.State = EState.Sinking
	worm.HasTurn = false
	worm.Since = now
end

-- The nearest its blows reach from where it stands (on a floor they land on) and how far; nil with nobody.
local function inReach(entity: any, worm: TWorm): (vector?, number)
	local best: vector? = nil
	local bestDistance = attackOf(entity, wormTune.STRIKE).Range
	for _, feet in EnemyMovementService.Feet() do
		if math.abs(feet.y - worm.Head.y) > ArenaCore.MAX_STEP + 1 then continue end
		local distance = Shared.FlatDistance(feet, worm.Head)
		if distance > bestDistance or not Shared.FloorAt(feet) then continue end
		best, bestDistance = feet, distance
	end

	return best, bestDistance
end

-- Its next blow at whoever is in reach, its Lunge at who is close and its Strike past that; false with nobody, or with
-- the floor there under another's warning.
local function strike(entity: any, worm: TWorm, now: number): boolean
	local feet, distance = inReach(entity, worm)
	if not feet then return false end
	local index = if distance <= attackOf(entity, wormTune.LUNGE).Range then wormTune.LUNGE else wormTune.STRIKE
	local attack = attackOf(entity, index)
	local yaw = if distance > 0.5 then flatYaw(worm.Head, feet) else worm.Yaw
	if isTaken(attack, worm.Head, yaw, feet) then return false end

	worm.Yaw = yaw
	EnemyWorld:set(entity, Components.Yaw, yaw)
	EnemiesService.SignalAttackStarted(entity, index)
	EnemyAttacksService.Telegraph(entity, attack, worm.Head, yaw, attack.Delay)
	worm.State = EState.Striking
	worm.Since = now
	worm.Beat = 0
	worm.Index = index
	worm.Blows += 1
	return true
end

-- Up to throw, with nobody in reach of its jaws: its target looked for every LOOK_EVERY, and a rock thrown where they are going
-- once it may. Returns whether it stays up.
local function standAndThrow(entity: any, worm: TWorm, now: number): boolean
	if now < worm.LookAt then return true end
	worm.LookAt = now + Tune.LOOK_EVERY
	local id = worm.Target
	local feet = if id then EnemyMovementService.Feet()[id] else nil
	local attack = attackOf(entity, wormTune.THROW)
	local away = if feet then Shared.FlatDistance(feet, worm.Head) else math.huge
	if not id or not feet or away > attack.Range or not canThrow(worm.Head, feet) then
		return now - worm.SeenAt < Tune.LOSE
	end
	worm.SeenAt = now
	local floor = Shared.FloorAt(feet)
	if now < worm.ThrowAt or not floor then return true end
	local spot = aimAt(id, floor, attack.Delay)
	if isTaken(attack, spot, 0, feet) then return true end

	worm.Yaw = flatYaw(worm.Head, spot)
	EnemyWorld:set(entity, Components.Yaw, worm.Yaw)
	EnemiesService.SignalAttackStarted(entity, wormTune.THROW)
	EnemyAttacksService.Telegraph(entity, attack, spot, 0, attack.Delay)
	worm.ThrowAt = now + attack.Delay + attack.Cooldown * random:NextNumber(1, 1 + Tune.THROW_SPREAD)
	worm.State = EState.Striking
	worm.Since = now
	worm.Beat = 0
	worm.Index = wormTune.THROW
	return true
end

-- Its jaws in the floor (or out of it): what a gun hits of it, and how much more a blow does.
local function setStuck(entity: any, isStuck: boolean)
	setAimPieces(entity, if isStuck then wormTune.STUCK else nil)
	Shared.SetHitShare(entity, Tune.HIT_SOURCE, if isStuck then Tune.STUCK_SHARE else nil)
end

local function stepUp(entity: any, worm: TWorm, now: number, dt: number)
	-- An ability's calm writes over its wind-up.
	if (EnemyWorld:get(entity, Components.AttackWindup) or 0) < Tune.HOLD / 2 then hold(entity) end
	-- Set in foam, its clip stands still: so does its clock.
	if EnemyWorld:has(entity, Components.Brittle) then
		worm.Since += dt
		return
	end

	local t = now - worm.Since
	local state = worm.State
	if state == EState.Rising then
		if worm.Beat == 0 and t >= wormTune.BREAKS_AT then
			worm.Beat = 1
			hurtCrowd(entity, worm, attackOf(entity, wormTune.BURST))
		end
		if t < Tune.READY_AT then return end
		worm.State = EState.Waiting
		worm.Since = now
		worm.SeenAt = now
	elseif state == EState.Waiting then
		local most = if worm.IsNarrow then 1 else Tune.MOST_BLOWS
		local isOver = if worm.Stands then worm.Blows >= most else worm.Blows >= most or t >= Tune.WAIT
		if isOver then
			sink(entity, worm, now)
			return
		end
		if strike(entity, worm, now) then return end
		if worm.Stands and not standAndThrow(entity, worm, now) then
			sink(entity, worm, now)
			return
		end
		if worm.State ~= EState.Waiting then return end
		local feet = inReach(entity, worm)
		if not feet then return end
		worm.Yaw = turned(worm.Yaw, flatYaw(worm.Head, feet), math.rad(Tune.UP_TURN) * dt)
		EnemyWorld:set(entity, Components.Yaw, worm.Yaw)
	elseif state == EState.Striking then
		if worm.Index == wormTune.THROW then
			if t < Tune.THROW_OVER then return end
			worm.State = EState.Waiting
			worm.Since = now
			return
		end
		local attack = attackOf(entity, worm.Index)
		local isStrike = worm.Index == wormTune.STRIKE
		if worm.Beat == 0 and t >= attack.Delay then
			worm.Beat = 1
			hurtCrowd(entity, worm, attack)
			if isStrike then setStuck(entity, true) end
		end
		if isStrike and worm.Beat == 1 and t >= wormTune.TEARS_AT then
			worm.Beat = 2
			setStuck(entity, false)
		end
		if t < (if isStrike then Tune.STRIKE_OVER else attack.Delay + Tune.LUNGE_OVER) then return end
		worm.State = EState.Waiting
		worm.Since = now
		worm.SeenAt = now
	elseif t >= wormTune.SINK_LENGTH then
		goUnder(entity, worm, now)
	end
end

local RockWorm: Types.TCreatureKind = {
	-- It comes on under the floor, never up out of it where it was drawn: told of as under, and taken there by its first
	-- step (the hash and the clock are not its to touch yet).
	Spawned = function(entity: any)
		local at = EnemyWorld:get(entity, Components.Position) :: vector
		worms[entity] = {
			State = EState.New,
			Since = 0,
			Beat = 0,
			Head = at,
			Heading = 0,
			Speed = EnemyWorld:get(entity, Components.MovementSpeed) or 16,
			NextAt = 0,
			LegFrom = at,
			LegAt = 0,
			Target = nil,
			Index = wormTune.STRIKE,
			Yaw = 0,
			Blows = 0,
			Side = if random:NextNumber() < 0.5 then 1 else -1,
			IsNarrow = false,
			HasTurn = false,
			Stands = false,
			SeenAt = 0,
			LookAt = 0,
			ThrowAt = 0,
		}
		-- What it hunts at is its kind's: the crowd's update walks it nowhere.
		EnemyWorld:set(entity, Components.MovementSpeed, 0)
		EnemyWorld:add(entity, Tags.Rooted)
		hold(entity)
		EnemiesService.SetState(entity, wormTune.UNDER)
	end,
	MayStart = function(): boolean
		return false
	end,
	Removing = function(entity: any)
		local worm = worms[entity]
		if not worm then return end
		worms[entity] = nil
		Shared.SetHitShare(entity, Tune.HIT_SOURCE, nil)
		-- Killed under the floor (a nuke), nothing is left to come up through its circle; killed with a rock still in its jaws,
		-- nothing flies.
		local isUnborn = worm.State == EState.Boiling or worm.State == EState.Rising and worm.Beat == 0
		local throw = attackOf(entity, wormTune.THROW)
		local letsGoAt = throw.Delay * (throw.ThrowShare :: number)
		local isHeld = worm.State == EState.Striking and worm.Index == wormTune.THROW
		if isUnborn or isHeld and TimeCore.EnemyClock - worm.Since < letsGoAt then EnemyAttacksService.Drop(entity) end
	end,
	Step = function(now: number, dt: number)
		for entity, worm in worms do
			local state = worm.State
			if state == EState.New then
				goUnder(entity, worm, now)
			elseif state == EState.Hunting then
				if now < worm.NextAt then continue end
				worm.NextAt = now + Tune.HUNT_DT
				hunt(entity, worm, now)
			elseif state == EState.Boiling then
				local delay = attackOf(entity, wormTune.BURST).Delay
				if now - worm.Since >= delay - wormTune.BREAKS_AT then rise(entity, worm, now) end
			else
				stepUp(entity, worm, now, dt)
			end
		end
	end,
}

return RockWorm
