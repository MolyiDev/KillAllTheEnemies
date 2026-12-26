-- Bravo's four once freed (Kinds/Bravo): each goes with the squad for the rest of the run and shoots. Monsters pay them
-- no mind and they cannot be hurt (the user's, 2026-12-24), so nobody has to look after one. Each follows a player,
-- spread over the squad, up that player's own flowfield, to a place of their own beside them.
--
-- What each deals is SHARE of what the squad itself has been dealing lately (its kills' health and what it takes off a
-- boss), never a number of its own: the same help on every wave, difficulty and gun. It is the player's they follow, so
-- its Gold is shared out as any kill's (squadShare); what they kill is left out of what is measured.
-- A leaf: Kinds/Bravo owns who is free and steps it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local EnemiesService = require(script.Parent.Parent.EnemiesService)
local NavService = require(script.Parent.Parent.NavService)
local RoundService = require(script.Parent.Parent.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local breakerTune = require(ReplicatedStorage.Shared.Utils.breakerTune)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local ServerNetworkMissions = NetworkMeta.Server.Missions

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local CharactersQuery = World:query(Components.HumanoidRootPart, Components.Humanoid, Components.InstanceId)
	:with(Tags.Character, Tags.Alive)
	:cached()
local NO_NODE = ArenaCore.NO_NODE
local INF = NavService.INF
local BASIC_HEALTH = (DataCore.Enemies.ById[EEnemiesIds.Basic] or { BaseMaxHealth = 40 }).BaseMaxHealth

-- Who each is with a gun (by number, TutorialCore.BRAVO): seconds between two volleys and the rounds of one, how far
-- they shoot, and what they go for: Reyes what is nearest him, Kane what is nearest the player he stands by, Mira the
-- toughest in her long reach, Doc what is nearest whoever is hurt most.
type TGunner = { Every: number, Rounds: number, Reach: number, Eyes: "Near" | "Guard" | "Tough" | "Hurt" }
local GUNNERS: { TGunner } = table.freeze({
	table.freeze({ Every = 0.42, Rounds = 3, Reach = 46, Eyes = "Near" }),
	table.freeze({ Every = 0.34, Rounds = 3, Reach = 40, Eyes = "Guard" }),
	table.freeze({ Every = 1.3, Rounds = 1, Reach = 74, Eyes = "Tough" }),
	table.freeze({ Every = 0.95, Rounds = 1, Reach = 28, Eyes = "Hurt" }),
} :: { TGunner })

local Tune = table.freeze({
	-- Of what the squad deals, each trooper's part; what it has dealt is forgotten over MEMORY_SECONDS; never under
	-- LEAST_BODIES of the wave's commonest monster a second, so one fires to some effect beside a squad that does not.
	SHARE = 0.1,
	MEMORY_SECONDS = 14,
	LEAST_BODIES = 0.1,
	-- Their steps and looks are taken this often.
	TICK = 0.1,
	-- A place beside the player followed: BESIDE studs off them, each their own way round (radians). They walk to it
	-- once it is over GO_STUDS away and stop within STOP_STUDS; from over HURRY_STUDS they run, up to HURRY times as
	-- fast.
	BESIDE = 8.5,
	WAYS = table.freeze({ math.rad(35), math.rad(145), math.rad(215), math.rad(325) }),
	GO_STUDS = 7,
	STOP_STUDS = 1.6,
	HURRY_STUDS = 22,
	HURRY = 1.7,
	-- In one line of sight of their place on one floor they walk straight; else down the player's flowfield.
	STRAIGHT_STUDS = 16,
	STEP_UP = 3,
	-- Kept this far from each other.
	APART = 3.4,
	-- A target is looked for this often, among at most so many bodies, with at most so many rays; how high the shot
	-- leaves them and lands.
	LOOK_SECONDS = 0.3,
	CANDIDATES = 40,
	RAYS = 3,
	EYE = 4,
	CHEST = 2.5,
	-- Turning from one body to the next takes nothing off what they deal: it is saved for the next volley, up to this
	-- long.
	BANK_SECONDS = 1.6,
	-- How fast they turn, radians a second.
	TURN = 9,
})

export type TTrooper = {
	Index: number,
	At: vector,
	Yaw: number,
	Leader: jecs.Entity<any>?,
	IsWalking: boolean,
	-- The game clock they go with the squad from.
	FreeAt: number,
	-- A place of their own they go to and fight from instead, and the way they look there with nothing to shoot; nil
	-- with the squad.
	Post: vector?,
	PostYaw: number,
	Target: jecs.Entity<any>?,
	LookAt: number,
	ShootAt: number,
	-- What the next volley deals: Rate saved up since the last, over BANK_SECONDS at the most.
	Bank: number,
}

local Troopers = {}

local troopers: { TTrooper } = {}
local tickAccumulator = 0
-- What the squad has dealt lately, health a second (Tune.MEMORY_SECONDS), this tick's, and the boss's as last read.
local dealtRate = 0
local dealtNow = 0
local bossDealt = 0
-- A blow of theirs is being dealt: its kill is not the squad's own.
local isOurs = false
local reusableBodies: { jecs.Entity<any> } = {}
local sentWho: { number } = {}
local sentAt: { vector } = {}
local sentYaw: { number } = {}

function Troopers.Count(): number
	return #troopers
end

-- Whether Rescue Bravo's four are all out and with the squad.
function Troopers.IsWhole(): boolean
	return #troopers == #TutorialCore.BRAVO
end

-- A kill, as Kinds/Bravo's taker hears it.
function Troopers.HeardKill(enemyEntity: jecs.Entity<any>, killer: Player?)
	if isOurs or not killer or #troopers == 0 then return end
	dealtNow += EnemyWorld:get(enemyEntity, Components.MaxHealth) or 0
end

-- Trooper `index` is out, standing at `at` facing `yaw`, and goes with the squad from the game clock `freeAt`.
function Troopers.Add(index: number, at: vector, yaw: number, freeAt: number)
	for _, one in troopers do
		if one.Index == index then return end
	end
	if #troopers == 0 then
		dealtRate, dealtNow, bossDealt = 0, 0, 0
	end
	table.insert(troopers, {
		Index = index,
		At = at,
		Yaw = yaw,
		Leader = nil,
		IsWalking = false,
		FreeAt = freeAt,
		Post = nil,
		PostYaw = 0,
		Target = nil,
		LookAt = 0,
		ShootAt = freeAt,
		Bank = 0,
	})
end

local function trooperOf(index: number): TTrooper?
	for _, one in troopers do
		if one.Index == index then return one end
	end
	return nil
end

-- Trooper `index` goes to `at` and fights from there, off the squad, looking along `yaw` with nothing to shoot, until
-- they are stood somewhere else (Stand).
function Troopers.Post(index: number, at: vector, yaw: number)
	local one = trooperOf(index)
	if not one then return end
	one.Post, one.PostYaw = at, yaw
end

-- Trooper `index` is at `at` (nil: where they are) looking along `yaw`, their gun down, and goes with the squad from
-- the game clock `freeAt`: a scene has them (bravoHome).
function Troopers.Stand(index: number, at: vector?, yaw: number, freeAt: number)
	local one = trooperOf(index)
	if not one then return end
	one.Post, one.Target = nil, nil
	one.At, one.Yaw, one.FreeAt = at or one.At, yaw, freeAt
	one.IsWalking = false
end

function Troopers.Clear()
	table.clear(troopers)
	tickAccumulator = 0
end

local function flatSq(a: vector, b: vector): number
	local dx, dz = a.x - b.x, a.z - b.z
	return dx * dx + dz * dz
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- Each trooper a player to follow, as even as they go: the one they have while that one stands, else the one with the
-- fewest behind them.
local function pickLeaders()
	local count: { [any]: number } = {}
	for entity in CharactersQuery do
		count[entity] = 0
	end
	for _, one in troopers do
		local leader = one.Leader
		if leader and count[leader] then
			count[leader] += 1
		else
			one.Leader = nil
		end
	end
	for _, one in troopers do
		local leader = one.Leader
		local least, fewest = nil, math.huge
		for entity, behind in count do
			if behind < fewest then
				least, fewest = entity, behind
			end
		end
		if not least or leader and count[leader] <= fewest + 1 then continue end
		if leader then
			count[leader] -= 1
		end
		one.Leader = least
		count[least] += 1
	end
end

-- What the squad deals, health a second, forgetting the old.
local function measure(dt: number)
	local boss = 0
	for _, damage in EnemiesService.BossDamage() do
		boss += damage
	end
	-- Another boss's count starts again from nothing.
	if boss > bossDealt then
		dealtNow += boss - bossDealt
	end
	bossDealt = boss
	local fade = math.exp(-dt / Tune.MEMORY_SECONDS)
	dealtRate = dealtRate * fade + dealtNow / Tune.MEMORY_SECONDS
	dealtNow = 0
end

-- What each trooper deals a second.
function Troopers.Rate(): number
	local health = RoundCore.GetScales(math.max(RoundService.Round, 1))
	return math.max(dealtRate * Tune.SHARE, BASIC_HEALTH * health * Tune.LEAST_BODIES)
end

local function collectBody(enemyEntity: jecs.Entity<any>)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- Whether a trooper may shoot `entity`: a monster of the crowd, a boss or an event's body, never the map's own
-- crystals.
local function isFoe(entity: jecs.Entity<any>): boolean
	if not EnemyWorld:contains(entity) or EnemyWorld:has(entity, Tags.Scenery) then return false end
	if EnemyWorld:has(entity, Components.Immunity) or EnemyWorld:has(entity, Tags.Shielded) then return false end
	local data = EnemyWorld:get(entity, Components.Data)
	return data ~= nil and not data.HitReach
end

local function chestOf(entity: jecs.Entity<any>): Vector3?
	local position = EnemyWorld:get(entity, Components.Position)
	if not position then return nil end
	local shape = EnemyWorld:get(entity, Components.AimShape)
	return Vector3.new(position.x, position.y + (if shape then shape.x else Tune.CHEST), position.z)
end

local function canSee(one: TTrooper, entity: jecs.Entity<any>): boolean
	local chest = chestOf(entity)
	if not chest then return false end
	local eye = Vector3.new(one.At.x, one.At.y + Tune.EYE, one.At.z)
	return sightCast(eye, chest - eye) == nil
end

-- Where the player standing with the least health is.
local function worstHurt(): vector?
	local worst, worstHealth = nil, math.huge
	for entity, root in CharactersQuery do
		local health = World:get(entity, Components.CurrentHealth) or math.huge
		if health >= worstHealth then continue end
		worst, worstHealth = root.Position, health
	end
	return if worst then vector.create(worst.X, worst.Y, worst.Z) else nil
end

-- What trooper `one` goes for, by their own eyes (GUNNERS), in sight; nil with nothing to.
local function pickTarget(one: TTrooper): jecs.Entity<any>?
	local gunner = GUNNERS[one.Index]
	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(one.At.x, one.At.z, gunner.Reach, collectBody)
	local from = one.At
	if gunner.Eyes == "Guard" then
		local root = if one.Leader then World:get(one.Leader, Components.HumanoidRootPart) else nil
		if root then from = vector.create(root.Position.X, root.Position.Y, root.Position.Z) end
	elseif gunner.Eyes == "Hurt" then
		from = worstHurt() or from
	end

	local scores: { [jecs.Entity<any>]: number } = {}
	local seen = 0
	for _, entity in reusableBodies do
		if seen >= Tune.CANDIDATES then break end
		if not isFoe(entity) then continue end
		local position = EnemyWorld:get(entity, Components.Position)
		if not position then continue end
		seen += 1
		scores[entity] = if gunner.Eyes == "Tough"
			then -(EnemyWorld:get(entity, Components.CurrentHealth) or 0)
			else flatSq(position, from)
	end

	for _ = 1, Tune.RAYS do
		local best, bestScore = nil, math.huge
		for entity, score in scores do
			if score < bestScore then
				best, bestScore = entity, score
			end
		end
		if not best then return nil end
		if canSee(one, best) then return best end
		scores[best] = nil
	end
	return nil
end

-- The way from `at` down the flowfield of the player followed, a unit, and the node it steps onto first; nil where it
-- does not lead.
local function downField(nav: ArenaCore.TNavGrid, at: vector, leader: jecs.Entity<any>): (vector?, number?)
	local id = World:get(leader, Components.InstanceId)
	local field = if id then NavService.CharacterFields[id] else nil
	if not field or not field.IsReady then return nil end
	local node = ArenaCore.NodeAt(nav, at.x, at.y + 0.5, at.z, 2)
	if node == NO_NODE then node = ArenaCore.NodeBeside(nav, at.x, at.y + 0.5, at.z) end
	if node == NO_NODE then return nil end
	-- Two steps on, so the way is not the grid's eight.
	local to, first = node, nil :: number?
	for _ = 1, 2 do
		local best, bestDist = NO_NODE, buffer.readu32(field.Dist, to * 4)
		for d = 1, 8 do
			local link = ArenaCore.Link(nav, to, d)
			if link == NO_NODE or buffer.readu8(NavService.Blocked, link) ~= 0 then continue end
			local dist = buffer.readu32(field.Dist, link * 4)
			if dist < bestDist then
				best, bestDist = link, dist
			end
		end
		if best == NO_NODE or bestDist == INF then break end
		to = best
		first = first or best
	end
	if to == node then return nil end
	local x, z = ArenaCore.NodeXZ(nav, to)
	local way = vector.create(x - at.x, 0, z - at.z)
	local length = vector.magnitude(way)
	if length <= 1e-3 then return nil end
	return way / length, first
end

-- Whether the floor from `at` to `to` is one a body walks straight over.
local function isStraight(nav: ArenaCore.TNavGrid, at: vector, to: vector): boolean
	local offset = vector.create(to.x - at.x, 0, to.z - at.z)
	local length = vector.magnitude(offset)
	if length > Tune.STRAIGHT_STUDS then return false end
	local steps = math.max(math.ceil(length / nav.CellSize), 1)
	local y = at.y
	for step = 1, steps do
		local point = at + offset * (step / steps)
		local node = ArenaCore.NodeAt(nav, point.x, y + 0.5, point.z, 1)
		if node == NO_NODE or buffer.readu8(NavService.Blocked, node) ~= 0 then return false end
		local height = ArenaCore.NodeHeight(nav, node)
		if math.abs(height - y) > Tune.STEP_UP then return false end
		y = height
	end
	return true
end

local function walk(one: TTrooper, dt: number, now: number)
	local nav = ArenaCore.Nav
	local leader = one.Leader
	local root = if leader then World:get(leader, Components.HumanoidRootPart) else nil
	local humanoid = if leader then World:get(leader, Components.Humanoid) else nil
	if not nav or not leader or not root or not humanoid or now < one.FreeAt then
		one.IsWalking = false
		return
	end

	local feet = getCharacterFeet(root, humanoid, 0)
	local side = Tune.WAYS[one.Index]
	local post = one.Post
	local place = post
		or vector.create(feet.x + math.sin(side) * Tune.BESIDE, feet.y, feet.z + math.cos(side) * Tune.BESIDE)
	local away = math.sqrt(flatSq(place, one.At))
	if one.IsWalking then
		if away < Tune.STOP_STUDS then one.IsWalking = false end
	elseif away > (if post then Tune.STOP_STUDS else Tune.GO_STUDS) then
		one.IsWalking = true
	end
	if not one.IsWalking then
		if post and not one.Target then
			one.Yaw += math.clamp(wrap(one.PostYaw - one.Yaw), -Tune.TURN * dt, Tune.TURN * dt)
		end
		return
	end

	local way: vector?, first: number? = nil, nil
	if isStraight(nav, one.At, place) then
		way = vector.create(place.x - one.At.x, 0, place.z - one.At.z) / math.max(away, 1e-3)
	elseif post then
		-- The crystal's own foot is in between: from where they are, then.
		one.IsWalking = false
		return
	else
		way, first = downField(nav, one.At, leader)
		-- Their place is walled and they are beside the player already.
		if not way or flatSq(one.At, feet) < Tune.BESIDE * Tune.BESIDE then
			one.IsWalking = false
			return
		end
	end

	-- Off each other's heels.
	local push = vector.zero
	for _, other in troopers do
		if other == one then continue end
		local offset = vector.create(one.At.x - other.At.x, 0, one.At.z - other.At.z)
		local gap = vector.magnitude(offset)
		if gap < Tune.APART and gap > 1e-3 then
			push += offset / gap * (1 - gap / Tune.APART)
		end
	end
	local heading = way + push
	local length = vector.magnitude(heading)
	if length < 1e-3 then return end
	heading /= length

	local hurry = 1 + (Tune.HURRY - 1) * math.clamp((away - Tune.HURRY_STUDS) / Tune.HURRY_STUDS, 0, 1)
	local step = math.min(breakerTune.WALK_SPEED * hurry * dt, away)
	local to = one.At + heading * step
	-- A stair or a kerb is stepped up as the crowd steps it.
	local node = ArenaCore.NodeAt(nav, to.x, one.At.y + 0.5, to.z, ArenaCore.MAX_STEP)
	if node == NO_NODE or buffer.readu8(NavService.Blocked, node) ~= 0 then
		-- A corner cut, or a push into a wall: onto the field's next node itself, which the floor links to this one.
		if not first then return end
		local x, z = ArenaCore.NodeXZ(nav, first)
		local offset = vector.create(x - one.At.x, 0, z - one.At.z)
		local far = vector.magnitude(offset)
		to = one.At + offset * math.min(step / math.max(far, 1e-3), 1)
		node = first
	end
	one.At = vector.create(to.x, ArenaCore.NodeHeight(nav, node), to.z)
	if not one.Target then
		local yaw = math.atan2(heading.x, heading.z)
		one.Yaw += math.clamp(wrap(yaw - one.Yaw), -Tune.TURN * dt, Tune.TURN * dt)
	end
end

local function shoot(one: TTrooper, dt: number, now: number, rate: number)
	if now < one.FreeAt then return end
	local gunner = GUNNERS[one.Index]
	one.Bank = math.min(one.Bank + rate * dt, rate * math.max(Tune.BANK_SECONDS, gunner.Every))
	local target = one.Target
	if now >= one.LookAt or target and not isFoe(target) then
		one.LookAt = now + Tune.LOOK_SECONDS
		target = pickTarget(one)
		one.Target = target
	end
	local chest = if target then chestOf(target) else nil
	if not target or not chest then
		one.Target = nil
		return
	end

	local yaw = math.atan2(chest.X - one.At.x, chest.Z - one.At.z)
	local turn = wrap(yaw - one.Yaw)
	one.Yaw += math.clamp(turn, -Tune.TURN * dt, Tune.TURN * dt)
	if now < one.ShootAt or math.abs(turn) > 0.5 then return end
	one.ShootAt = now + gunner.Every
	local instanceId = EnemyWorld:get(target, Components.InstanceId)
	if instanceId then ServerNetworkMissions.BravoShots.FireAll(one.Index, instanceId, gunner.Rounds) end
	isOurs = true
	local before = EnemiesService.BossDamage()
	local was = 0
	for _, damage in before do
		was += damage
	end
	EnemiesService.Damage(one.Leader, target, one.Bank)
	one.Bank = 0
	-- What they took off a boss is not the squad's own either.
	local is = 0
	for _, damage in EnemiesService.BossDamage() do
		is += damage
	end
	bossDealt += math.max(is - was, 0)
	isOurs = false
end

-- Sends where they stand to everybody.
local function send()
	table.clear(sentWho)
	table.clear(sentAt)
	table.clear(sentYaw)
	for i, one in troopers do
		sentWho[i] = one.Index
		sentAt[i] = one.At
		sentYaw[i] = math.floor(one.Yaw % (2 * math.pi) / (2 * math.pi) * 256) % 256
	end
	ServerNetworkMissions.BravoMoves.FireAll(sentWho, sentAt :: any, sentYaw)
end

-- Once a frame, with the match's game clock; `isHeld`: a rest or a boss's arrival, when they walk and hold their fire.
function Troopers.Step(now: number, dt: number, isHeld: boolean)
	if #troopers == 0 then return end
	tickAccumulator += dt
	if tickAccumulator < Tune.TICK then return end
	local step = math.min(tickAccumulator, 0.25)
	tickAccumulator = 0

	measure(step)
	pickLeaders()
	local rate = Troopers.Rate()
	for _, one in troopers do
		if isHeld then
			one.Target = nil
		else
			shoot(one, step, now, rate)
		end
		walk(one, step, now)
	end
	send()
end

return Troopers
