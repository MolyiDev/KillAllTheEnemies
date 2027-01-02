-- Squadmates nobody plays: they go with the players and shoot, for whoever has some (Rescue Bravo's four once freed,
-- MissionsService/Troopers; a party's bots, BotsService). Monsters pay them no mind and they cannot be hurt, so nobody
-- has to look after one. Each follows a player, spread over the squad, up that player's own flowfield, to a place of
-- their own beside them.
--
-- What each deals is a share of what the squad itself has been dealing lately (its kills' health and what it takes off a
-- boss), never a number of its own: the same help on every wave, difficulty and gun. It is the player's they follow, so
-- its Gold is shared out as any kill's (squadShare); what any of them kills is left out of what is measured, whoever's
-- they are, so two groups never feed on each other.
-- A leaf: its users own who there is, step them and say where they stand.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local NavService = require(ServerScriptService.Server.Services.NavService)
local RoundService = require(ServerScriptService.Server.Services.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local CharactersQuery = World:query(Components.HumanoidRootPart, Components.Humanoid, Components.InstanceId)
	:with(Tags.Character, Tags.Alive)
	:cached()
local NO_NODE = ArenaCore.NO_NODE
local INF = NavService.INF
local BASIC_HEALTH = (DataCore.Enemies.ById[EEnemiesIds.Basic] or { BaseMaxHealth = 40 }).BaseMaxHealth

local Tune = table.freeze({
	-- What the squad has dealt is forgotten over MEMORY_SECONDS; never under LEAST_BODIES of the wave's commonest monster
	-- a second for a tenth's share, so one fires to some effect beside a squad that does not.
	MEMORY_SECONDS = 14,
	-- Not measured for longer than this, it starts over.
	STALE_SECONDS = 2,
	LEAST_BODIES = 0.1,
	-- The most real time one step of them stands for.
	LONGEST = 0.25,
	-- A place beside the player followed: BESIDE studs off them, each their own way round. They walk to it
	-- once it is over GO_STUDS away (or their own TGunner.Slack) and stop within STOP_STUDS; from over HURRY_STUDS they run, up to HURRY times as
	-- fast.
	BESIDE = 8.5,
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

-- Who one is with a gun: seconds between two volleys and the rounds of one, how far they shoot, and what they go for:
-- what is nearest them (Near), what is nearest the player they stand by (Guard), the toughest in reach (Tough), or what
-- is nearest whoever is hurt most (Hurt).
export type TGun = { Every: number, Rounds: number, Reach: number, Eyes: "Near" | "Guard" | "Tough" | "Hurt" }

export type TGunner = {
	-- What its user knows it by.
	Index: number,
	Gun: TGun,
	-- Its part of what the squad deals.
	Share: number,
	-- Which way round the player followed its place is (radians), and how fast it walks (studs a second).
	Way: number,
	Speed: number,
	-- How far off their place they stand before they walk to it.
	Slack: number,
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
	-- Its blow is not raised by its leader's own boosts: what the squad deals, which its share is of, has them in. Bravo's four
	-- are raised: their mission is tuned with it.
	IsPlain: boolean,
}

local gunners = {}

-- Who each of Bravo's four is with a gun (by number, TutorialCore.BRAVO): Reyes goes for what is nearest him, Kane for what is nearest the
-- player he stands by, Mira for the toughest in her long reach, Doc for what is nearest whoever is hurt most.
gunners.BRAVO = table.freeze({
	table.freeze({ Every = 0.42, Rounds = 3, Reach = 46, Eyes = "Near" }),
	table.freeze({ Every = 0.34, Rounds = 3, Reach = 40, Eyes = "Guard" }),
	table.freeze({ Every = 1.3, Rounds = 1, Reach = 74, Eyes = "Tough" }),
	table.freeze({ Every = 0.95, Rounds = 1, Reach = 28, Eyes = "Hurt" }),
} :: { TGun })

-- What the squad has dealt lately, health a second (Tune.MEMORY_SECONDS), since it was last measured (the game clock),
-- and the boss's as last read.
local dealtRate = 0
local dealtNow = 0
local measuredAt = -math.huge
local bossDealt = 0
-- A blow of theirs is being dealt: its kill is not the squad's own.
local isOurs = false
local reusableBodies: { jecs.Entity<any> } = {}
local reusableScores: { [jecs.Entity<any>]: number } = {}
local reusableCounts: { [jecs.Entity<any>]: number } = {}

function gunners.New(index: number, gun: TGun, share: number, way: number, speed: number): TGunner
	return {
		Index = index,
		Gun = gun,
		Share = share,
		Way = way,
		Speed = speed,
		Slack = Tune.GO_STUDS,
		At = vector.zero,
		Yaw = 0,
		Leader = nil,
		IsWalking = false,
		FreeAt = 0,
		Post = nil,
		PostYaw = 0,
		Target = nil,
		LookAt = 0,
		ShootAt = 0,
		Bank = 0,
		IsPlain = false,
	}
end

local isHearing = false

-- Called by whoever has gunners as their module loads: kills are heard from then on, once however many ask.
function gunners.HearKills()
	if isHearing then return end
	isHearing = true
	EnemiesService.AddKillTaker(function(enemyEntity, _data, _position, killer: Player?): boolean
		if not isOurs and killer then
			dealtNow += EnemyWorld:get(enemyEntity, Components.MaxHealth) or 0
		end
		return false
	end)
end

local function flatSq(a: vector, b: vector): number
	local dx, dz = a.x - b.x, a.z - b.z
	return dx * dx + dz * dz
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- Each of `crew` a player to follow, as even as they go: the one they have while that one stands, else the one with the
-- fewest behind them.
local function pickLeaders(crew: { TGunner })
	local count = reusableCounts
	table.clear(count)
	for entity in CharactersQuery do
		count[entity] = 0
	end
	for _, one in crew do
		local leader = one.Leader
		if leader and count[leader] then
			count[leader] += 1
		else
			one.Leader = nil
		end
	end
	for _, one in crew do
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

-- What the squad deals, health a second, forgetting the old. Once a tick however many groups ask.
local function measure(now: number)
	local dt = now - measuredAt
	-- Measured this frame already: the two groups may be handed the clock from before and after it moves on.
	if dt <= 0 and dt > -Tune.STALE_SECONDS then return end
	measuredAt = now
	local boss = 0
	for _, damage in EnemiesService.BossDamage() do
		boss += damage
	end
	-- Nobody measured for a while (the first of them came out just now, a new run): what was dealt meanwhile is no rate.
	if dt < 0 or dt > Tune.STALE_SECONDS then
		dealtRate, dealtNow, bossDealt = 0, 0, boss
		return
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

-- What one with `share` deals a second.
function gunners.Rate(share: number): number
	local health = RoundCore.GetScales(math.max(RoundService.Round, 1))
	return math.max(dealtRate * share, BASIC_HEALTH * health * Tune.LEAST_BODIES * share * 10)
end

local function collectBody(enemyEntity: jecs.Entity<any>)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- Whether one may shoot `entity`: a monster of the crowd, a boss or an event's body, never the map's own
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

local function canSee(one: TGunner, entity: jecs.Entity<any>): boolean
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

-- What `one` goes for, by their own eyes (TGun), in sight; nil with nothing to.
local function pickTarget(one: TGunner): jecs.Entity<any>?
	local gun = one.Gun
	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(one.At.x, one.At.z, gun.Reach, collectBody)
	local from = one.At
	if gun.Eyes == "Guard" then
		local root = if one.Leader then World:get(one.Leader, Components.HumanoidRootPart) else nil
		if root then from = vector.create(root.Position.X, root.Position.Y, root.Position.Z) end
	elseif gun.Eyes == "Hurt" then
		from = worstHurt() or from
	end

	local scores = reusableScores
	table.clear(scores)
	local seen = 0
	for _, entity in reusableBodies do
		if seen >= Tune.CANDIDATES then break end
		if not isFoe(entity) then continue end
		local position = EnemyWorld:get(entity, Components.Position)
		if not position then continue end
		seen += 1
		scores[entity] = if gun.Eyes == "Tough"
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

local function walk(crew: { TGunner }, one: TGunner, dt: number, now: number)
	local nav = ArenaCore.Nav
	local leader = one.Leader
	local root = if leader then World:get(leader, Components.HumanoidRootPart) else nil
	local humanoid = if leader then World:get(leader, Components.Humanoid) else nil
	if not nav or not leader or not root or not humanoid or now < one.FreeAt then
		one.IsWalking = false
		return
	end

	local feet = getCharacterFeet(root, humanoid, 0)
	local side = one.Way
	local post = one.Post
	local place = post
		or vector.create(feet.x + math.sin(side) * Tune.BESIDE, feet.y, feet.z + math.cos(side) * Tune.BESIDE)
	local away = math.sqrt(flatSq(place, one.At))
	if one.IsWalking then
		if away < Tune.STOP_STUDS then one.IsWalking = false end
	elseif away > (if post then Tune.STOP_STUDS else one.Slack) then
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
	for _, other in crew do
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
	local step = math.min(one.Speed * hurry * dt, away)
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

-- (one, the body shot at by its id) a volley leaves one's gun.
export type TOnVolley = (one: TGunner, instanceId: number) -> ()

local function shoot(one: TGunner, dt: number, now: number, onVolley: TOnVolley)
	if now < one.FreeAt then return end
	local gun = one.Gun
	local rate = gunners.Rate(one.Share)
	one.Bank = math.min(one.Bank + rate * dt, rate * math.max(Tune.BANK_SECONDS, gun.Every))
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
	one.ShootAt = now + gun.Every
	local instanceId = EnemyWorld:get(target, Components.InstanceId)
	if instanceId then onVolley(one, instanceId) end
	isOurs = true
	local before = EnemiesService.BossDamage()
	local was = 0
	for _, damage in before do
		was += damage
	end
	local boost = if one.IsPlain then EnemiesService.BoostOn(one.Leader, target) else 1
	EnemiesService.Damage(one.Leader, target, one.Bank / math.max(boost, 0.01))
	one.Bank = 0
	-- What they took off a boss is not the squad's own either.
	local is = 0
	for _, damage in EnemiesService.BossDamage() do
		is += damage
	end
	bossDealt += math.max(is - was, 0)
	isOurs = false
end

-- One step of `crew` at the match's game clock, `dt` since the last; `isHeld`: a rest or a boss's arrival, when they walk
-- and hold their fire. So does one with no player standing to follow: what it killed would be nobody's kill and pay
-- nobody, a boss's chest and equipment with it.
function gunners.Step(crew: { TGunner }, now: number, dt: number, isHeld: boolean, onVolley: TOnVolley)
	local step = math.min(dt, Tune.LONGEST)
	measure(now)
	pickLeaders(crew)
	for _, one in crew do
		if isHeld or not one.Leader then
			one.Target = nil
		else
			shoot(one, step, now, onVolley)
		end
		walk(crew, one, step, now)
	end
end

-- `yaw` as the network carries it, a turn in 256.
function gunners.PackYaw(yaw: number): number
	return math.floor(yaw % (2 * math.pi) / (2 * math.pi) * 256) % 256
end

return gunners
