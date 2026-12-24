-- The Burst Tick: runs for where its target is going, digs in there and waits as a mine. Somebody near it, or a killing
-- blow, sets it off: a short warning, then it bursts, hurting monsters far more than players, and what it kills is paid
-- to whoever set it off. Waited out or left behind, it climbs out and hunts again. With its target on it before it can
-- dig, it stands and bursts instead; killed in that fuse it does not, as any exploding body.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local EnemyAttacksService = require(ServerScriptService.Server.Services.EnemyAttacksService)
local EnemyMovementService = require(ServerScriptService.Server.Services.EnemyMovementService)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local TData = require(ReplicatedStorage.Types.TData)

local BurstTick: Types.TCreatureKind = {}

-- Its attacks, in the data's order.
local DIG, FUSE, BLOW = 1, 2, 3
-- Its states (EnemiesService.SetState), as its twin on the client reads them.
local PLAIN, BURIED, BLOWING = 0, 1, 2

local Tune = table.freeze({
	-- A free tick picks its spot again this often: a player's run turns.
	THINK_SECONDS = 0.3,
	-- A target running this fast is waited for on their way, LEAD_SECONDS of it ahead (between LEAD_MIN and LEAD_MAX
	-- studs) and up to SIDE studs off it, each tick to its own side; one who stands is walled in from HOLD_RING off.
	RUNNING = 6,
	LEAD_SECONDS = 1.6,
	LEAD_MIN = 15,
	LEAD_MAX = 26,
	SIDE = 6,
	HOLD_RING = 14,
	-- It digs in on a runner's way: at least AHEAD studs down it, at most ASIDE off it; for one who stands, this near.
	AHEAD = 11,
	ASIDE = 8,
	STANDING_REACH = 18,
	-- At most MINES_NEAR of them within NEAR_STUDS of a player, never two nearer than APART: a field to walk through, and
	-- each in another's blast, so one set off sets off the next.
	MINES_NEAR = 5,
	NEAR_STUDS = 60,
	APART = 8,
	-- Far enough down to be a mine, this long into its dig: shot from here on it goes off, before it, it only dies.
	ARMED_AT = 0.8,
	WAIT_SECONDS = 14,
	-- Nobody within ALONE_STUDS for ALONE_SECONDS: it climbs out, so a wave never waits on a mine left behind.
	ALONE_STUDS = 48,
	ALONE_SECONDS = 3,
	-- Somebody this near sets it off. With its warning's 0.9 s, a player at a full run who sees it 0.35 s late and turns
	-- back is out of the blast (tools/lune/creatures_tick.luau: at 7 and 0.7 s, 17 of 20 were hit).
	TRIGGER = 8,
	SAME_LEVEL = 5,
	-- Shot with no player near its blast, it goes sooner: the shot and its blast are one thing, and the pack is still there.
	QUICK_SECONDS = 0.45,
	QUICK_CLEAR = 8,
	-- What the blast does to monsters, before its wave's health scale: an ordinary body's whole health (a miner has 33, an
	-- eye 60) and a share of a big one's. More when a player's shot set it off: that is the way to use it.
	MONSTER_DAMAGE = 42,
	MONSTER_DAMAGE_SHOT = 66,
	-- Who is left standing is thrown this far out and up (EnemyMovementService: by its Mass).
	THROW_OUT = 9,
	THROW_UP = 34,
	RISE_SECONDS = 1,
	-- Out again, it goes for its target this long before it digs in once more.
	HUNT_SECONDS = 5,
	-- Its hold outlasts its move by this, so it never runs out under it.
	HOLD_SPARE = 1,
})

type TPhase = "Hunting" | "Digging" | "Waiting" | "Blowing" | "Rising" | "Fusing" | "Gone"
type TBody = {
	Phase: TPhase,
	-- The enemy clock its phase began and ends at.
	Since: number,
	Until: number,
	ThinkAt: number,
	DigFrom: number,
	-- Where it went in, where a free one is going to, and when somebody was last near it.
	At: vector,
	Spot: vector?,
	SeenAt: number,
	-- Who set it off (a character's entity) and whether by a shot; IsSetOff before its warning is up.
	By: any?,
	IsSetOff: boolean,
	IsShot: boolean,
	Attack: TData.TEnemyAttack?,
}

local bodies: { [any]: TBody } = {}
local caught: { any } = {}
-- The ticks whose time to burst came this step: burst past the loop, as a burst takes other ticks with it.
local due: { any } = {}
local oneBody: { any } = {}

local function hold(entity: any, index: number, seconds: number)
	EnemyWorld:set(entity, Components.AttackIndex, index)
	EnemyWorld:set(entity, Components.AttackWindup, seconds)
end

-- Rooted, no shove, throw or carry takes it out of its hole; passable, the crowd walks over it to its death.
local function setDugIn(entity: any, isDugIn: boolean)
	Shared.SetPassable(entity, isDugIn)
	if isDugIn then
		EnemyWorld:add(entity, Tags.Rooted)
	else
		EnemyWorld:remove(entity, Tags.Rooted)
	end
end

-- The nearest standing player to `at`: their id, feet and how far, flat. Lures are nobody.
local function nearestPlayer(at: vector): (number?, vector?, number)
	local bestId, bestFeet = nil, nil
	local bestSq = math.huge
	for id, feet in EnemyMovementService.Feet() do
		local dx, dz = feet.x - at.x, feet.z - at.z
		local sq = dx * dx + dz * dz
		if sq >= bestSq or EnemyMovementService.HasLure(id) then continue end
		bestId, bestFeet, bestSq = id, feet, sq
	end

	return bestId, bestFeet, math.sqrt(bestSq)
end

local function isMine(body: TBody): boolean
	return body.Phase == "Digging" or body.Phase == "Waiting" or body.Phase == "Blowing"
end

-- Whether `entity` may dig in at `at`, near a player at `feet`: no mine there, nor another on its way there.
local function hasRoom(entity: any, at: vector, feet: vector): boolean
	local near = 0
	for other, body in bodies do
		if other == entity then continue end
		local isIn = isMine(body)
		local mine = if isIn then body.At else body.Spot
		if not mine then continue end
		local dx, dz = mine.x - at.x, mine.z - at.z
		if dx * dx + dz * dz < Tune.APART * Tune.APART then return false end
		if not isIn then continue end
		dx, dz = mine.x - feet.x, mine.z - feet.z
		if dx * dx + dz * dz < Tune.NEAR_STUDS * Tune.NEAR_STUDS then
			near += 1
		end
	end

	return near < Tune.MINES_NEAR
end

-- Whether `at` is in the way of a target at `feet` running at `run`: ahead of a runner, near one who stands.
local function isInTheWay(at: vector, feet: vector, run: vector?): boolean
	local dx, dz = at.x - feet.x, at.z - feet.z
	local speed = if run then vector.magnitude(run) else 0
	if not run or speed < Tune.RUNNING then return dx * dx + dz * dz <= Tune.STANDING_REACH * Tune.STANDING_REACH end
	local wayX, wayZ = run.x / speed, run.z / speed
	return dx * wayX + dz * wayZ >= Tune.AHEAD and math.abs(dx * wayZ - dz * wayX) <= Tune.ASIDE
end

-- Sends a free tick straight for a spot in its target's way, while there is one it can walk to and room for a mine
-- there; else it hunts as the crowd does.
local function think(entity: any, body: TBody, now: number)
	body.ThinkAt = now + Tune.THINK_SECONDS
	local at = EnemyWorld:get(entity, Components.Position)
	local windup = EnemyWorld:get(entity, Components.AttackWindup) or 0
	local spot: vector? = nil
	if at and windup <= 0 and now >= body.DigFrom then
		local id, feet = nearestPlayer(at)
		if id and feet then
			local run = EnemyMovementService.RunOf(id)
			local speed = if run then vector.magnitude(run) else 0
			local wanted: vector
			if run and speed >= Tune.RUNNING then
				local way = run / speed
				-- Its own side of the way: by its entity, so a pack spreads over it.
				local side = ((entity :: number) % 7 / 3 - 1) * Tune.SIDE
				local ahead = math.clamp(speed * Tune.LEAD_SECONDS, Tune.LEAD_MIN, Tune.LEAD_MAX)
				wanted = feet + way * ahead + vector.create(way.z, 0, -way.x) * side
			else
				local out = vector.create(at.x - feet.x, 0, at.z - feet.z)
				local far = vector.magnitude(out)
				wanted = if far > 1e-3 then feet + out * (Tune.HOLD_RING / far) else at
			end

			local to = vector.create(wanted.x - at.x, 0, wanted.z - at.z)
			local length = vector.magnitude(to)
			if length > 1e-3 and hasRoom(entity, wanted, feet) then
				local open = EnemyMovementService.RunLength(at, to / length, length)
				if open >= length - ArenaCore.CELL_SIZE then spot = wanted end
			end
		end
	end
	body.Spot = spot
	EnemyMovementService.SetGoal(entity, spot)
end

-- It climbs out: held until it stands, then free.
local function rise(entity: any, body: TBody, now: number)
	body.Phase = "Rising"
	body.Since, body.Until = now, now + Tune.RISE_SECONDS
	hold(entity, DIG, Tune.RISE_SECONDS)
	EnemiesService.SetState(entity, PLAIN)
end

-- Whether a player stands within `reach` of a mine at `at`.
local function isPlayerWithin(at: vector, reach: number): boolean
	local _, _, distance = nearestPlayer(at)
	return distance <= reach
end

-- The mine goes off: its warning up, nothing it is hit by from here changing it.
local function blow(entity: any, body: TBody, now: number)
	local data = EnemyWorld:get(entity, Components.Data)
	if not data then return end
	local attack = data.Attacks[BLOW]
	local radius = attack.Radius or 10
	local seconds = attack.Delay
	if body.IsShot and not isPlayerWithin(body.At, radius + Tune.QUICK_CLEAR) then seconds = Tune.QUICK_SECONDS end
	body.Phase = "Blowing"
	body.Attack = attack
	body.Since, body.Until = now, now + seconds
	hold(entity, BLOW, seconds + Tune.HOLD_SPARE)
	EnemyWorld:set(entity, Components.Immunity, seconds + Tune.HOLD_SPARE)
	EnemiesService.SetState(entity, BLOWING)
	EnemiesService.Act(entity, ECreatureActs.TickBlow, body.At, nil, seconds, if body.IsShot then 1 else 0)
	EnemyAttacksService.Telegraph(entity, attack, body.At, 0, seconds)
end

-- It bursts: the monsters round it hurt and thrown, then it is gone with it. The players in it are the warning's
-- (EnemyAttacksService), which stands without it.
local function burst(entity: any, body: TBody)
	local at = EnemyWorld:get(entity, Components.Position) or body.At
	local radius = if body.Attack then body.Attack.Radius or 10 else 10
	local healthScale = Shared.ScalesOf(entity)
	local maxHealth = EnemyWorld:get(entity, Components.MaxHealth) or 0
	body.Phase = "Gone"

	Shared.CrowdNear(at, radius, caught)
	local count = 0
	for _, other in caught do
		local where = EnemyWorld:get(other, Components.Position)
		if other == entity or not where or math.abs(where.y - at.y) > Tune.SAME_LEVEL then continue end
		if EnemyWorld:has(other, Tags.Scenery) or EnemyWorld:has(other, Tags.Submerged) then continue end
		count += 1
		caught[count] = other
	end
	for i = #caught, count + 1, -1 do
		caught[i] = nil
	end

	local damage = (if body.IsShot then Tune.MONSTER_DAMAGE_SHOT else Tune.MONSTER_DAMAGE) * healthScale
	if count > 0 then EnemiesService.DamageMultiple(body.By, caught, damage) end
	for _, other in caught do
		local where = if EnemyWorld:contains(other) then EnemyWorld:get(other, Components.Position) else nil
		if not where then continue end
		oneBody[1] = other
		EnemyMovementService.Push(oneBody, (where - at) :: any, Tune.THROW_OUT)
		EnemyMovementService.Toss(oneBody, Tune.THROW_UP)
	end
	oneBody[1] = nil
	table.clear(caught)

	if not EnemyWorld:contains(entity) then return end
	-- Shot, it is its shooter's kill, blown apart; walked into or burst by itself, nobody's.
	if body.IsShot then
		EnemiesService.Kill(body.By, entity, maxHealth * EnemiesService.OVERKILL_DAMAGE_RATIO)
	else
		EnemiesService.Kill(nil, entity, 0)
	end
end

function BurstTick.Spawned(entity: any)
	local now = TimeCore.EnemyClock
	bodies[entity] = {
		Phase = "Hunting",
		Since = now,
		Until = 0,
		ThinkAt = now + (entity :: number) % 10 / 10 * Tune.THINK_SECONDS,
		DigFrom = now,
		At = vector.zero,
		Spot = nil,
		SeenAt = now,
		By = nil,
		IsSetOff = false,
		IsShot = false,
		Attack = nil,
	}
end

function BurstTick.MayStart(entity: any, index: number, _: TData.TEnemyAttack, targetId: number): boolean
	local body = bodies[entity]
	if not body or body.Phase ~= "Hunting" then return false end
	if index == FUSE then return true end
	if index ~= DIG or targetId <= 0 or TimeCore.EnemyClock < body.DigFrom then return false end
	local at = EnemyWorld:get(entity, Components.Position)
	local feet = EnemyMovementService.Feet()[targetId]
	if not at or not feet or EnemyMovementService.HasLure(targetId) then return false end
	if not isInTheWay(at, feet, EnemyMovementService.RunOf(targetId)) or not hasRoom(entity, at, feet) then
		return false
	end
	-- Its place is taken from here: another asked on this same tick finds it there. (With no area of its own, nothing
	-- past this can turn the attack down.)
	body.Phase = "Digging"
	body.At = at
	return true
end

function BurstTick.Started(entity: any, index: number, attack: TData.TEnemyAttack, center: vector, targetId: number)
	local body = bodies[entity]
	if not body then return end
	local now = TimeCore.EnemyClock
	EnemyMovementService.SetGoal(entity, nil)
	body.Spot = nil
	body.At = EnemyWorld:get(entity, Components.Position) or center
	body.Since, body.Until = now, now + attack.Delay

	if index == FUSE then
		body.Phase = "Fusing"
		body.Attack = attack
		-- The pack it takes with it is paid to who led it there.
		body.By = if targetId > 0 then CharacterCore.GetCharacterByInstanceId(targetId) else nil
		hold(entity, FUSE, attack.Delay + Tune.HOLD_SPARE)
		EnemyAttacksService.Telegraph(entity, attack, body.At, 0, attack.Delay)
		return
	end

	body.Phase = "Digging"
	body.SeenAt = now
	hold(entity, DIG, attack.Delay + Tune.WAIT_SECONDS + Tune.HOLD_SPARE)
	setDugIn(entity, true)
	EnemiesService.SetState(entity, BURIED)
end

function BurstTick.Dying(entity: any, inflictorEntity: any?): boolean
	local body = bodies[entity]
	if not body then return false end
	if body.Phase == "Blowing" then return true end
	local isArmed = body.Phase == "Waiting"
		or (body.Phase == "Digging" and TimeCore.EnemyClock - body.Since >= Tune.ARMED_AT)
	if not isArmed then return false end
	if not body.IsSetOff then
		body.IsSetOff = true
		body.IsShot = inflictorEntity ~= nil
		body.By = inflictorEntity
	end
	return true
end

function BurstTick.Removing(entity: any)
	local body = bodies[entity]
	if not body then return end
	bodies[entity] = nil
	-- Killed in its fuse, or gone with the match: its warning goes with it. Its own burst's stands (burst).
	if body.Phase == "Fusing" or body.Phase == "Blowing" then EnemyAttacksService.Drop(entity) end
end

function BurstTick.Step(now: number)
	for entity, body in bodies do
		local phase = body.Phase
		if phase == "Hunting" then
			if now >= body.ThinkAt then think(entity, body, now) end
			continue
		end

		if phase == "Fusing" then
			-- An event threw it off its fuse (EnemyMovementService.Throw), its warning already taken back.
			if (EnemyWorld:get(entity, Components.AttackWindup) or 0) <= 0 then
				body.Phase = "Hunting"
			elseif now >= body.Until then
				due[#due + 1] = entity
			end
			continue
		end

		if phase == "Blowing" then
			if now >= body.Until then due[#due + 1] = entity end
			continue
		end

		if phase == "Rising" then
			if now < body.Until then continue end
			body.Phase = "Hunting"
			body.DigFrom = now + Tune.HUNT_SECONDS
			setDugIn(entity, false)
			continue
		end

		-- Digging or waiting.
		if body.IsSetOff then
			blow(entity, body, now)
			continue
		end
		if phase == "Digging" then
			if now < body.Until then continue end
			body.Phase = "Waiting"
			body.Since, body.Until = now, now + Tune.WAIT_SECONDS
		end
		local id, feet, distance = nearestPlayer(body.At)
		if distance <= Tune.ALONE_STUDS then body.SeenAt = now end
		if id and feet and distance <= Tune.TRIGGER and math.abs(feet.y - body.At.y) <= Tune.SAME_LEVEL then
			body.IsSetOff = true
			body.By = CharacterCore.GetCharacterByInstanceId(id)
			blow(entity, body, now)
		elseif now >= body.Until or now - body.SeenAt >= Tune.ALONE_SECONDS then
			rise(entity, body, now)
		end
	end

	for index, entity in due do
		due[index] = nil
		local body = bodies[entity]
		if body then burst(entity, body) end
	end
end

return BurstTick
