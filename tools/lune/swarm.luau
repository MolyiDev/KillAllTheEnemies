-- How a crowd looks once it has closed on a player: the real enemiesUpdate on a flat 240-stud arena, `count` bodies
-- walking in from a ring 70-100 studs out, measured over the last 15 s of 40. Run from the repo root:
--   lune run tools/lune/swarm.luau "$PWD" [variant.luau|-] [count] [stand|side|run|kite|heavy|errand] [mummy|mix]
--     [Normal|Hard|Nightmare|Hell|none]
-- `variant` is a copy of enemiesUpdate to run in place of the real one (a before / after). Scenarios:
--   stand: the player stands still; side: the same, the crowd coming from one side only (SIDE_ARC=<degrees> either
--   side of +X, 50 unless set); run: the player walks back and forth across the arena, the crowd trailing; kite: the
--   player walks a 30-stud circle at 22 studs a second; heavy: a Stone Colossus (walking only) comes in through the
--   crowd at 15 s, its pace and how far the crowd throws it aside; errand: at 30 s the body nearest the player is sent
--   out past the crowd, and how fast it gets there.
-- `mix`: every walking type, by its SpawnWeight. The fields flood over the crowd twice a second, as in the game.
-- KILL=<n>: the player kills n bodies a second, the nearest in front of them within 40 studs (the way they run, +X
-- standing: a player shooting one side), each coming on again on the spawn ring a random way, as at the cap; FLOW=1:
-- the crowd's flow as RoundService runs it (crowdFlow: bodies stuck behind the crowd go under and come up the thin way
-- round the player, toward their run; MOVES, UP_MIN, UP_MAX to tune it). `side` keeps spawns and ways up to its arc, as
-- walls would. SECONDS=<s>: how long to run (40), measured over its last 15; SEED=<n> another crowd (7).
-- HEALTH=1 gives the player health and DIRECTOR=1 the run's pacing (Utils/director, with DMG, KITE_SPEED, MEASURE:
-- their notes below); PLATE=<half> and CIRCLE=<radius> count what a Crusher's plate or a blast takes at the end.
-- Readouts:
--   wraps: of 12 sectors round the player, those holding a body within 10 studs; the bodies within 10; one-sided: the
--     length of the mean of the unit ways to every body within 25 (0 evenly round the player, 1 all on one side);
--   blast: bodies within 4, 6 and 10 studs of the body nearest the player (what an area weapon's blow catches);
--   gap: each body's nearest neighbour, centre to centre, and that minus the two drawn half widths (air between them);
--   seen: each body's silhouette from the game's camera (40 degrees down, ortho) with the bodies in front of it drawn
--     over it, as a share of its own; "half seen" counts bodies with more than half showing;
--   overdraw: bodies a covered pixel of the crowd holds; floor: the share of the crowd's ring the floor shows through;
--   crowd: distance from the player of the median and 90th body;
--   swings: melee blows landed on the player a second (what spacing costs or gives the fight);
--   flow: bodies stuck out of the fight (more than 45 studs off and no 4 studs nearer in 4 s), how many stand past 45,
--     bodies sent under a second, and the share of the time any one way round the player (of 8) held no body within 25.
-- A body is drawn as its box: twice its CollisionSize.X wide (R6's arms: a Mummy's 2 is drawn 4), its Z deep, its Y
-- tall. Lune numbers, not Roblox ones.
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local variant = process.args[2]
local COUNT = tonumber(process.args[3]) or 255
local SCENARIO = process.args[4] or "stand"
local MIX = process.args[5] or "mummy"
-- The crowd tactics of a difficulty (crowdTactics; `none`: none).
local DIFFICULTY = process.args[6] or "Normal"
if variant and variant ~= "-" then H.Replace("ServerScriptService/Server/Utils/enemiesUpdate", variant) end

local jecs = H.require("ReplicatedStorage/Packages/jecs")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
local enemiesUpdate = H.require("ServerScriptService/Server/Utils/enemiesUpdate")
local crowdTactics = H.require("ServerScriptService/Server/Utils/crowdTactics")
local crowdFlow = H.require("ServerScriptService/Server/Utils/crowdFlow")
local director = H.require("ServerScriptService/Server/Utils/director")

local DT = 0.1
local SECONDS = tonumber(process.env.SECONDS) or if SCENARIO == "errand" then 35 else 40
-- MEASURE=<s>: how long at the end is read (15).
local MEASURE_FROM = SECONDS - (tonumber(process.env.MEASURE) or 15)
local PITCH = math.rad(40)
local PIXEL = 0.2
-- KITE_SPEED=<studs a second> for `kite` (22).
local KITE_RADIUS, KITE_SPEED = 30, tonumber(process.env.KITE_SPEED) or 22
-- `side`: the crowd comes from one side only (a map's walls round a player near its edge): spawned within this many
-- radians either side of +X.
local SIDE_ARC = math.rad(tonumber(process.env.SIDE_ARC) or 50)
-- `run`: the player walks back and forth along X across the arena, the crowd trailing them.
local RUN_PACE, RUN_SPAN = 16, 60
local FLOW = process.env.FLOW == "1"
-- HEALTH=1: the player has CharacterService's health (100, DMG a landed blow, the hurt window, regeneration, a blow
-- at full health leaving 1, down 4 s then back at full); DIRECTOR=1 too: the director (Utils/director) paces them by
-- DIFFICULTY's tune (the mercy, the wave's kills owed back at its pour, the surges).
local DIRECTOR = process.env.DIRECTOR == "1"
local HEALTH = DIRECTOR or process.env.HEALTH == "1"
local DAMAGE = tonumber(process.env.DMG) or 12
local paceTune = director.ByDifficulty[DIFFICULTY] or director.ByDifficulty.Normal
local pace = director.NewPlayer()
local hp, hurtUntil, lastHurt, downUntil = 100, 0, -math.huge, 0
local downs, edgeTime, downTime, measuredTime, blowsTaken, surgeCount = 0, 0, 0, 0, 0, 0
local phaseTime = { Build = 0, Peak = 0, Rest = 0 }
local clockNow = 0
local KILL = tonumber(process.env.KILL) or 0
-- RoundService's spawn ring, the reach of a kill, and the game's hold of a body going under past its sink.
local RING_MIN, RING_MAX, KILL_REACH, BURROW_HOLD_SPARE = 60, 85, 40, 0.5
-- RoundService's MOVES_A_PASS and the ring a body comes up on (UP_MIN_RADIUS, UP_MAX_RADIUS), or MOVES, UP_MIN and
-- UP_MAX to tune them.
local MOVES_A_PASS = tonumber(process.env.MOVES) or 2
local UP_MIN, UP_MAX = tonumber(process.env.UP_MIN) or 35, tonumber(process.env.UP_MAX) or 55

-- The arena: flat, 120 x 120 cells of 2 studs.
local W, D, CELL = 120, 120, 2
local originX, originZ = -(W - 1) * CELL / 2, -(D - 1) * CELL / 2
local floors = table.create(W * D)
for i = 1, W * D do
	floors[i] = { 0 }
end
ArenaCore.Nav = ArenaCore.Build(W, D, CELL, originX, originZ, floors)
local nav = ArenaCore.Nav
NavService.Reset()

local feet = { [1] = vector.create(0, 0, 0) }
local playerNode = -1
local function placePlayer(at: vector)
	feet[1] = at
	local node = ArenaCore.NodeAt(nav, at.x, at.y, at.z, 0.75)
	if node == playerNode then return end
	playerNode = node
	NavService.SetCharacterNode(1, node)
	NavService.Flood(nav, NavService.CharacterFields[1])
end
placePlayer(vector.create(if SCENARIO == "kite" then KITE_RADIUS else 0, 0, 0))

local query = EnemyWorld:query(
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
	:cached()

-- The horde: every type that walks in to the player (a caster stands off, a flier circles), each as often as its
-- SpawnWeight makes it, the Colossus left to `heavy`.
local roster = {}
local rosterWeight = 0
for _, e in DataCore.Enemies.All do
	if e.IsBoss or e.Boss or e.Treasure or e.Flight or e.StandOff then continue end
	if (e.SpawnWeight or 0) < 1 then continue end
	table.insert(roster, e)
	rosterWeight += e.SpawnWeight
end
table.sort(roster, function(a, b)
	return a.Id < b.Id
end)
-- The i-th body's type, spread evenly through the weights.
local function mixed(i: number)
	local at = ((i * 0.618034) % 1) * rosterWeight
	for _, e in roster do
		at -= e.SpawnWeight
		if at < 0 then return e end
	end
	return roster[#roster]
end
local basic = DataCore.Enemies.ById[H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds").Basic]

local rng = H.Random.new(tonumber(process.env.SEED) or 7)
local dataOf = {}
local function spawn(data, pos: vector, i: number)
	local cs = data.CollisionSize
	local half = vector.create(cs.X / 2, cs.Y / 2, cs.Z / 2)
	local e = EnemyWorld:entity()
	jecs.bulk_insert(EnemyWorld, e, {
		Components.Position,
		Components.Velocity,
		Components.Force,
		Components.Radius,
		Components.HalfExtents,
		Components.Mass,
		Components.AttackWindup,
		Components.AttackIndex,
		Components.AttackCount,
		Components.MovementSpeed,
		Components.Yaw,
		Components.InstanceId,
		Components.Data,
		Components.Damage,
		Tags.Enemy,
	}, {
		pos,
		vector.zero,
		vector.zero,
		math.max(cs.X, cs.Z),
		half,
		data.Mass,
		0,
		1,
		0,
		data.BaseMovementSpeed,
		0,
		i,
		data,
		data.BaseDamage,
	})
	dataOf[e] = data
	EnemiesCore.EnemiesSpatialHash:AddAABB(e, pos, half)
	return e
end
for i = 1, COUNT - (if SCENARIO == "heavy" then 1 else 0) do
	local data = if MIX == "mix" then mixed(i) else basic
	local angle = if SCENARIO == "side" then rng:NextNumber(-SIDE_ARC, SIDE_ARC) else rng:NextNumber(0, 2 * math.pi)
	local r = rng:NextNumber(70, 100)
	spawn(data, vector.create(math.cos(angle) * r, 0, math.sin(angle) * r), i)
end

-- `heavy`: a Stone Colossus, its attacks taken off so it only walks, comes in from HEAVY_FROM once the crowd has closed.
local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local heavyData = table.clone(DataCore.Enemies.ById[EEnemiesIds.StoneColossus])
heavyData.Attacks = {}
local HEAVY_AT, HEAVY_FROM = 15, 60
-- `errand`: at ERRAND_AT the body nearest the player is sent to a spot ERRAND_FROM studs out past the crowd, on its
-- side of the player (as a brood's young or a treasure body is sent: a focus on a lure nobody else is drawn to), and
-- how far it gets in 5 s.
local ERRAND_AT, ERRAND_FROM, ERRAND_ID = 30, 60, 2
local errand, errandFrom = nil, 0
local heavy = nil
local heavyLast, heavyWalked, heavyAside, heavyTicks, heavyArrived = nil, 0, 0, 0, nil

local swings = 0
local tick = {
	Dt = DT,
	CharacterFeet = feet,
	CharacterRuns = { [1] = vector.zero },
	CharacterTurns = { [1] = 0 },
	Tactics = crowdTactics[DIFFICULTY],
	Lures = {},
	Focuses = {},
	Veers = {},
	Locks = {},
	Goals = {},
	Floors = {},
	BarricadeIds = {},
	BarricadeCenters = {},
	BarricadeHalves = {},
	BarricadeCount = 0,
	Warnings = {},
	OutIds = {},
	OutPositions = {},
	OutYaws = {},
	OutViews = {},
	OutEveryTick = {},
	OnAttackStarted = function() end,
	OnSwingLanded = function(_, target)
		if target <= 0 then return end
		swings += 1
		if not HEALTH or clockNow < downUntil or clockNow < hurtUntil then return end
		hurtUntil = clockNow + 0.35
		lastHurt = clockNow
		local amount = DAMAGE
		if DIRECTOR then
			amount = director.Mercy(paceTune, hp, 100, amount)
			director.Hurt(pace, amount / 100)
		end
		if clockNow > MEASURE_FROM then
			blowsTaken += 1
		end
		hp = math.max(hp - amount, if hp >= 100 then 1 else 0)
		if hp > 0 then return end
		downUntil = clockNow + 4
		if clockNow > MEASURE_FROM then
			downs += 1
		end
		if DIRECTOR then director.Fell(pace) end
	end,
	OnFellOut = function() end,
}

-- The camera looks down PITCH from behind the player toward +Z, orthographic: a point's screen place and its depth.
local cosP, sinP = math.cos(PITCH), math.sin(PITCH)
local function project(x: number, y: number, z: number): (number, number, number)
	return x, y * cosP + z * sinP, z * cosP - y * sinP
end

-- One sample of the crowd round the player: everything within `reach` of them.
local function sample(reach: number)
	local bodies = {}
	local player = feet[1]
	for e, pos, _, _, _, _, _, _, _, _, yaw in query do
		local d = vector.magnitude(vector.create(pos.x - player.x, 0, pos.z - player.z))
		if d <= reach then table.insert(bodies, { e = e, pos = pos, yaw = yaw, data = dataOf[e], dist = d }) end
	end

	-- A blast at the body nearest the player (where a shot at the crowd lands first): bodies within 4, 6 and 10 studs.
	local nearestBody, nearestDist = nil, math.huge
	for _, body in bodies do
		if body.dist < nearestDist then
			nearestBody, nearestDist = body, body.dist
		end
	end
	-- How far the crowd wraps round the player: of 12 sectors of 30 degrees, those holding a body within 10 studs, the
	-- bodies within 10, and how one-sided the crowd within 25 studs stands (the length of the mean of the unit ways to
	-- each: 0 evenly round, 1 all on one side).
	local sectors = {}
	local wrapped, near10, oneSided = 0, 0, 0
	local sumX, sumZ, within25 = 0, 0, 0
	for _, body in bodies do
		local dx, dz = body.pos.x - player.x, body.pos.z - player.z
		if body.dist <= 25 and body.dist > 0.1 then
			sumX += dx / body.dist
			sumZ += dz / body.dist
			within25 += 1
		end
		if body.dist <= 10 then
			near10 += 1
			local sector = math.floor((math.atan2(dz, dx) + math.pi) / (math.pi / 6)) % 12
			if not sectors[sector] then
				sectors[sector] = true
				wrapped += 1
			end
		end
	end
	oneSided = if within25 > 0 then math.sqrt(sumX * sumX + sumZ * sumZ) / within25 else 0
	local blasts = { 0, 0, 0 }
	if nearestBody then
		for _, body in bodies do
			local d = vector.magnitude(body.pos - nearestBody.pos)
			for i, r in { 4, 6, 10 } do
				if d <= r then
					blasts[i] += 1
				end
			end
		end
	end

	-- Gaps: nearest neighbour centre to centre, and the air left between the drawn widths.
	local centres, airs = {}, {}
	for i, a in bodies do
		local best, bestJ = math.huge, nil
		for j, b in bodies do
			if i == j then continue end
			local dx, dz = a.pos.x - b.pos.x, a.pos.z - b.pos.z
			local dd = dx * dx + dz * dz
			if dd < best then
				best = dd
				bestJ = b
			end
		end
		if bestJ then
			local c = math.sqrt(best)
			table.insert(centres, c)
			table.insert(airs, c - a.data.CollisionSize.X - bestJ.data.CollisionSize.X)
		end
	end

	-- The screen: each body's box projected, nearest drawn last over the rest.
	table.sort(bodies, function(a, b)
		local _, _, da = project(a.pos.x, a.pos.y, a.pos.z)
		local _, _, db = project(b.pos.x, b.pos.y, b.pos.z)
		return da > db
	end)
	local owner = {}
	local own = {}
	for index, body in bodies do
		local cs = body.data.CollisionSize
		local hw, hd, h = cs.X, cs.Z / 2, cs.Y
		local s, c = math.sin(body.yaw), math.cos(body.yaw)
		-- Right (c, -s) and forward (s, c) on the floor, as the game's yaw faces (sin, cos).
		local rx, rz, fx, fz = c, -s, s, c
		local pts = {}
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				for _, y in { 0, h } do
					local x = body.pos.x + rx * hw * sx + fx * hd * sz
					local z = body.pos.z + rz * hw * sx + fz * hd * sz
					local u, v = project(x, body.pos.y + y, z)
					table.insert(pts, { u, v })
				end
			end
		end
		-- Convex hull (monotone chain) of the 8 corners.
		table.sort(pts, function(a, b)
			return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2])
		end)
		local function cross(o, a, b)
			return (a[1] - o[1]) * (b[2] - o[2]) - (a[2] - o[2]) * (b[1] - o[1])
		end
		local hull = {}
		for _, p in pts do
			while #hull >= 2 and cross(hull[#hull - 1], hull[#hull], p) <= 0 do
				table.remove(hull)
			end
			table.insert(hull, p)
		end
		local lower = #hull + 1
		for i = #pts - 1, 1, -1 do
			local p = pts[i]
			while #hull >= lower and cross(hull[#hull - 1], hull[#hull], p) <= 0 do
				table.remove(hull)
			end
			table.insert(hull, p)
		end
		table.remove(hull)
		local u0, u1, v0, v1 = math.huge, -math.huge, math.huge, -math.huge
		for _, p in hull do
			u0, u1 = math.min(u0, p[1]), math.max(u1, p[1])
			v0, v1 = math.min(v0, p[2]), math.max(v1, p[2])
		end
		local count = 0
		for pu = math.floor(u0 / PIXEL), math.ceil(u1 / PIXEL) do
			for pv = math.floor(v0 / PIXEL), math.ceil(v1 / PIXEL) do
				local u, v = pu * PIXEL, pv * PIXEL
				local inside = true
				for i = 1, #hull do
					local a, b = hull[i], hull[i % #hull + 1]
					if (b[1] - a[1]) * (v - a[2]) - (b[2] - a[2]) * (u - a[1]) < 0 then
						inside = false
						break
					end
				end
				if inside then
					count += 1
					local key = pu * 100000 + pv
					owner[key] = index
					own[key] = (own[key] or 0) + 1
				end
			end
		end
		body.pixels = count
		body.seen = 0
	end
	local covered, layers = 0, 0
	for key, index in owner do
		bodies[index].seen += 1
		covered += 1
		layers += own[key]
	end
	local seen = {}
	local halfSeen = 0
	for _, body in bodies do
		local share = if body.pixels > 0 then body.seen / body.pixels else 0
		table.insert(seen, share)
		if share > 0.5 then
			halfSeen += 1
		end
	end

	-- The floor seen through the crowd's ring: from the player's own body out to where 90% of the crowd stands,
	-- top-down, each body's footprint at its drawn width.
	local dists = {}
	for _, body in bodies do
		table.insert(dists, body.dist)
	end
	table.sort(dists)
	local outer = dists[math.max(1, math.floor(#dists * 0.9))] or 0
	local floorCells, floorCovered = 0, 0
	local grid = {}
	for _, body in bodies do
		local cs = body.data.CollisionSize
		local hw, hd = cs.X, cs.Z / 2
		local s, c = math.sin(body.yaw), math.cos(body.yaw)
		local r = math.sqrt(hw * hw + hd * hd)
		for gx = math.floor((body.pos.x - r) / 0.25), math.ceil((body.pos.x + r) / 0.25) do
			for gz = math.floor((body.pos.z - r) / 0.25), math.ceil((body.pos.z + r) / 0.25) do
				local dx, dz = gx * 0.25 - body.pos.x, gz * 0.25 - body.pos.z
				local along, across = dx * c - dz * s, dx * s + dz * c
				if math.abs(along) <= hw and math.abs(across) <= hd then grid[gx * 100000 + gz] = true end
			end
		end
	end
	for gx = math.floor((player.x - outer) / 0.25), math.ceil((player.x + outer) / 0.25) do
		for gz = math.floor((player.z - outer) / 0.25), math.ceil((player.z + outer) / 0.25) do
			local dx, dz = gx * 0.25 - player.x, gz * 0.25 - player.z
			local dd = dx * dx + dz * dz
			if dd > 4 and dd <= outer * outer then
				floorCells += 1
				if grid[gx * 100000 + gz] then
					floorCovered += 1
				end
			end
		end
	end

	return {
		centres = centres,
		airs = airs,
		seen = seen,
		halfSeen = halfSeen / math.max(#bodies, 1),
		overdraw = if covered > 0 then layers / covered else 0,
		floor = if floorCells > 0 then 1 - floorCovered / floorCells else 1,
		median = dists[math.max(1, math.floor(#dists * 0.5))] or 0,
		outer = outer,
		n = #bodies,
		blasts = blasts,
		wrapped = wrapped,
		near10 = near10,
		oneSided = oneSided,
	}
end

local function pct(list, p)
	table.sort(list)
	return list[math.max(1, math.floor(#list * p + 0.5))] or 0
end

-- The flow (FLOW, KILL): spawning, killing and taking bodies under as RoundService and EnemiesService do.
local positionsQuery = EnemyWorld:query(Components.Position):with(Tags.Enemy):cached()
local flowCounts = table.create(crowdFlow.SECTORS, 0)
local flowWatch = crowdFlow.NewWatch()
-- The readout's own watch, flow or not: each body's seconds stuck, refreshed twice a second.
local measureWatch = crowdFlow.NewWatch()
local stalledOf = {}
local burrowing = {}
local moves, kills, nextId = 0, 0, COUNT + 1
-- RoundService's steadyRuns: the run averaged over about 2 s, the way a body coming up leans toward (STEADY=0: the
-- run as it is).
local steadyRun = vector.zero
local killOwed = 0

local function isOnFloor(at: vector, angle: number): boolean
	if math.abs(at.x) > 115 or math.abs(at.z) > 115 then return false end
	if SCENARIO ~= "side" then return true end
	return math.abs((angle + math.pi) % (2 * math.pi) - math.pi) <= SIDE_ARC
end

-- A spot on the spawn ring round the player, a random way, as RoundService brings a wave's bodies on.
local function spawnSpot(): vector?
	for _ = 1, 12 do
		local angle = if SCENARIO == "side" then rng:NextNumber(-SIDE_ARC, SIDE_ARC) else rng:NextNumber(0, 2 * math.pi)
		local r = rng:NextNumber(RING_MIN, RING_MAX)
		local at = feet[1] + vector.create(math.cos(angle) * r, 0, math.sin(angle) * r)
		if isOnFloor(at, angle) then return at end
	end
	return nil
end

-- Where a body taken under comes up: RoundService's pickFlowSpot.
local function upSpot(): vector?
	crowdFlow.Count(flowCounts, feet[1], positionsQuery)
	local refused = {}
	for _ = 1, 6 do
		local angle, sector = crowdFlow.PickWay(
			flowCounts,
			if process.env.STEADY == "0" then tick.CharacterRuns[1] else steadyRun,
			rng,
			refused
		)
		if not angle or not sector then return nil end
		local r = rng:NextNumber(UP_MIN, UP_MAX)
		local at = feet[1] + vector.create(math.cos(angle) * r, 0, math.sin(angle) * r)
		if isOnFloor(at, angle) then return at end
		refused[sector] = true
	end
	return nil
end

-- Held as EnemiesService holds a body climbing out (attack 0 until its clip settles).
local function holdRising(e, data)
	EnemyWorld:set(e, Components.AttackWindup, math.max((data.RiseSeconds or 0) - 0.6, 0.1))
	EnemyWorld:set(e, Components.AttackIndex, 0)
end

local function bringUp(e)
	local spot = upSpot() or EnemyWorld:get(e, Components.Position)
	EnemyWorld:set(e, Components.Position, spot)
	EnemyWorld:set(e, Components.Velocity, vector.zero)
	EnemyWorld:set(e, Components.Force, vector.zero)
	holdRising(e, dataOf[e])
	EnemiesCore.EnemiesSpatialHash:Update(e, spot)
end

-- The nearest body in front of the player within KILL_REACH, gone, and one of its type on the spawn ring.
local owedData = {}
local function killOne()
	if HEALTH and clockNow < downUntil then return end
	local player = feet[1]
	local run = tick.CharacterRuns[1]
	local face = if vector.magnitude(run) > 0.1 then vector.normalize(run) else vector.create(1, 0, 0)
	local best, bestSq = nil, KILL_REACH * KILL_REACH
	for e, pos in query do
		if e == heavy or e == errand then continue end
		local dx, dz = pos.x - player.x, pos.z - player.z
		if dx * face.x + dz * face.z <= 0 then continue end
		local dd = dx * dx + dz * dz
		if dd < bestSq then
			best, bestSq = e, dd
		end
	end
	if not best then return end
	local data = dataOf[best]
	EnemiesCore.EnemiesSpatialHash:Remove(best)
	EnemyWorld:delete(best)
	dataOf[best] = nil
	burrowing[best] = nil
	crowdFlow.Forget(flowWatch, best)
	crowdFlow.Forget(measureWatch, best)
	stalledOf[best] = nil
	kills += 1
	-- Owed back to the wave, poured at the director's rate.
	if DIRECTOR then
		table.insert(owedData, data)
		return
	end
	local spot = spawnSpot()
	if not spot then return end
	local e = spawn(data, spot, nextId)
	nextId += 1
	holdRising(e, data)
end

-- RoundService's surges: the bodies farthest out go under, then they and the wave's owed climb out round the player.
local surgesDue = {}
local pourOwed = 0
local function startSurge(time: number)
	local far = {}
	for e, pos in query do
		if burrowing[e] or e == heavy or e == errand then continue end
		local data = dataOf[e]
		if not data.RiseSeconds or EnemyWorld:get(e, Components.AttackWindup) > 0 then continue end
		local d = vector.magnitude(vector.create(pos.x - feet[1].x, 0, pos.z - feet[1].z))
		if d >= crowdFlow.Tune.FAR_STUDS then table.insert(far, { e = e, d = d }) end
	end
	table.sort(far, function(a, b)
		return a.d > b.d
	end)
	local surge = { At = time + 1.5, Bodies = {}, Owed = 0 }
	for i = 1, math.min(paceTune.SurgeCount, #far) do
		local e = far[i].e
		EnemyWorld:set(e, Components.AttackWindup, 2)
		EnemyWorld:set(e, Components.AttackIndex, 0)
		burrowing[e] = math.huge
		table.insert(surge.Bodies, e)
	end
	surge.Owed = math.min(paceTune.SurgeCount - #surge.Bodies, #owedData)
	if #surge.Bodies + surge.Owed == 0 then return end
	table.insert(surgesDue, surge)
	if time > MEASURE_FROM then
		surgeCount += 1
	end
end

-- SURGE_LEAD=<seconds>: the ring forms round where the player's run takes them in that long (0, as the game: a
-- lead measured no better).
local SURGE_LEAD = tonumber(process.env.SURGE_LEAD) or 0
local function riseSurge(surge)
	local total = #surge.Bodies + surge.Owed
	local center = feet[1] + tick.CharacterRuns[1] * SURGE_LEAD
	local offset = rng:NextNumber(0, 2 * math.pi)
	local function spotOf(k)
		local angle = offset + (k - 1 + rng:NextNumber(-0.3, 0.3)) * 2 * math.pi / total
		local r = rng:NextNumber(26, 36)
		local at = center + vector.create(math.cos(angle) * r, 0, math.sin(angle) * r)
		return if isOnFloor(at, angle) then at else nil
	end
	for k, e in surge.Bodies do
		burrowing[e] = nil
		if not dataOf[e] then continue end
		local spot = spotOf(k) or upSpot() or EnemyWorld:get(e, Components.Position)
		EnemyWorld:set(e, Components.Position, spot)
		EnemyWorld:set(e, Components.Velocity, vector.zero)
		holdRising(e, dataOf[e])
		EnemiesCore.EnemiesSpatialHash:Update(e, spot)
	end
	for k = #surge.Bodies + 1, total do
		local data = table.remove(owedData)
		local spot = spotOf(k)
		if not data or not spot then continue end
		local e = spawn(data, spot, nextId)
		nextId += 1
		holdRising(e, data)
	end
end

-- The director's step, the wave's owed poured at its rate, the surges, and the player's health between blows.
local function stepPlayer(t: number, time: number)
	if not HEALTH then return end
	if hp <= 0 and time >= downUntil then hp = 100 end
	if hp > 0 and time - lastHurt >= 4 then hp = math.min(100, hp + 5 * DT) end
	if time > MEASURE_FROM then
		measuredTime += DT
		if hp <= 0 then
			downTime += DT
		elseif hp < 35 then
			edgeTime += DT
		end
		phaseTime[pace.Phase] += DT
	end
	if not DIRECTOR then return end
	if t % 5 == 0 then
		local near = 0
		for _, pos in positionsQuery do
			local dx, dz = pos.x - feet[1].x, pos.z - feet[1].z
			if dx * dx + dz * dz <= director.Tune.NEAR_STUDS ^ 2 then
				near += 1
			end
		end
		if director.Step(pace, paceTune, 0.5, time, near) then startSurge(time) end
		tick.TargetTactics = tick.TargetTactics or {}
		tick.TargetTactics[1] = director.TacticsOf(pace, paceTune, DIFFICULTY)
	end
	pourOwed += 20 * DT * director.Pour(pace, paceTune)
	while pourOwed >= 1 and #owedData > 0 do
		pourOwed -= 1
		local data = table.remove(owedData, 1)
		local spot = spawnSpot()
		if spot then
			local e = spawn(data, spot, nextId)
			nextId += 1
			holdRising(e, data)
		end
	end
	if #owedData == 0 then pourOwed = math.min(pourOwed, 1) end
	for i = #surgesDue, 1, -1 do
		if time < surgesDue[i].At then continue end
		riseSurge(table.remove(surgesDue, i))
	end
end

-- RoundService's flowCrowd, round the one player.
local function flowPass(time: number)
	crowdFlow.Count(flowCounts, feet[1], positionsQuery)
	steadyRun = steadyRun + (tick.CharacterRuns[1] - steadyRun) * (1 - math.exp(-0.5 / 2))
	local stuck = {}
	for e, pos in query do
		if burrowing[e] or e == heavy or e == errand then continue end
		local data = dataOf[e]
		if not data.RiseSeconds or data.Flight or data.StandOff then continue end
		if EnemyWorld:get(e, Components.AttackWindup) > 0 then continue end
		local dx, dz = pos.x - feet[1].x, pos.z - feet[1].z
		local distance = math.sqrt(dx * dx + dz * dz)
		local stalled = crowdFlow.Watch(flowWatch, e, distance, 1, time)
		if stalled < crowdFlow.Tune.STALL_SECONDS then continue end
		local sector = crowdFlow.SectorOf(dx, dz)
		if crowdFlow.IsOutOfFight(flowCounts, sector, distance, stalled) then
			table.insert(stuck, { e = e, distance = distance, sector = sector })
		end
	end
	table.sort(stuck, function(a, b)
		return a.distance > b.distance
	end)
	local taken = 0
	for _, body in stuck do
		if taken >= MOVES_A_PASS then break end
		if not crowdFlow.IsOutOfFight(flowCounts, body.sector, body.distance, math.huge) then continue end
		taken += 1
		flowCounts[body.sector] -= 1
		crowdFlow.Forget(flowWatch, body.e)
		local seconds = dataOf[body.e].BurrowSeconds or EnemiesCore.BURROW_SECONDS
		EnemyWorld:set(body.e, Components.AttackWindup, seconds + BURROW_HOLD_SPARE)
		EnemyWorld:set(body.e, Components.AttackIndex, 0)
		burrowing[body.e] = time + seconds
		moves += 1
	end
end

-- Each body's seconds stuck out of the fight, for the readout.
local function measureStuck(time: number)
	for e, pos in query do
		local dx, dz = pos.x - feet[1].x, pos.z - feet[1].z
		stalledOf[e] = if burrowing[e]
			then 0
			else crowdFlow.Watch(measureWatch, e, math.sqrt(dx * dx + dz * dz), 1, time)
	end
end

local samples = {}
local aggro = {}
local movesAtMeasure, killsAtMeasure = 0, 0
local swingsAtMeasure = 0
local clock = os.clock()
local ticks = math.floor(SECONDS / DT + 0.5)
for t = 1, ticks do
	local time = t * DT
	if SCENARIO == "run" then
		-- Back and forth along X at RUN_PACE between -RUN_SPAN and RUN_SPAN, as a player kiting the crowd to one side.
		local leg = (time * RUN_PACE) % (4 * RUN_SPAN)
		local x = if leg < 2 * RUN_SPAN then -RUN_SPAN + leg else 3 * RUN_SPAN - leg
		local way = if leg < 2 * RUN_SPAN then 1 else -1
		placePlayer(vector.create(x, 0, 0))
		tick.CharacterRuns[1] = vector.create(way * RUN_PACE, 0, 0)
	end
	if SCENARIO == "kite" then
		local a = time * KITE_SPEED / KITE_RADIUS
		placePlayer(vector.create(math.cos(a) * KITE_RADIUS, 0, math.sin(a) * KITE_RADIUS))
		tick.CharacterRuns[1] = vector.create(-math.sin(a), 0, math.cos(a)) * KITE_SPEED
		-- Its yaw (atan2(x, z)) falls as `a` grows.
		tick.CharacterTurns[1] = -KITE_SPEED / KITE_RADIUS
	end
	if SCENARIO == "errand" and not errand and time >= ERRAND_AT then
		local best = math.huge
		for e, pos in query do
			local d = vector.magnitude(pos - feet[1])
			if d < best then
				best, errand = d, e
			end
		end
		-- Out through the crowd, away from the player, never through them.
		local from = EnemyWorld:get(errand, Components.Position) - feet[1]
		local out = if vector.magnitude(from) > 0.1
			then vector.normalize(vector.create(from.x, 0, from.z))
			else vector.create(1, 0, 0)
		local spot = feet[1] + out * ERRAND_FROM
		feet[ERRAND_ID] = spot
		tick.Lures[ERRAND_ID] = 0
		tick.Focuses[errand] = ERRAND_ID
		NavService.SetCharacterNode(ERRAND_ID, ArenaCore.NodeAt(nav, spot.x, 0, spot.z, 0.75))
		NavService.Flood(nav, NavService.CharacterFields[ERRAND_ID])
		errandFrom = vector.magnitude(EnemyWorld:get(errand, Components.Position) - spot)
	end
	if SCENARIO == "heavy" and not heavy and time >= HEAVY_AT then
		heavy = spawn(heavyData, vector.create(HEAVY_FROM, 0, 0), COUNT)
		heavyLast = vector.create(HEAVY_FROM, 0, 0)
	end
	table.clear(aggro)
	enemiesUpdate(query, tick, aggro)
	-- As EnemyMovementService has the fields flood over the crowd as it stands, twice a second.
	if t % 5 == 0 then NavService.Flood(nav, NavService.CharacterFields[1]) end
	if heavy and not heavyArrived then
		-- Its step split into toward the player and across: how far the crowd holds it back and throws it aside.
		local now = EnemyWorld:get(heavy, Components.Position)
		local toward = vector.normalize(vector.create(-heavyLast.x, 0, -heavyLast.z))
		local step = now - heavyLast
		local along = step.x * toward.x + step.z * toward.z
		heavyWalked += along
		heavyAside += math.abs(step.x * toward.z - step.z * toward.x)
		heavyTicks += 1
		heavyLast = now
		if vector.magnitude(vector.create(now.x, 0, now.z)) <= 12 then heavyArrived = time - HEAVY_AT end
	end
	clockNow = time
	stepPlayer(t, time)
	if KILL > 0 then
		killOwed += KILL * DT
		while killOwed >= 1 do
			killOwed -= 1
			killOne()
		end
	end
	if FLOW then
		for e, upAt in burrowing do
			if time < upAt then continue end
			burrowing[e] = nil
			bringUp(e)
		end
		if t % 5 == 0 then flowPass(time) end
	end
	if t % 5 == 0 then measureStuck(time) end
	if math.abs(time - MEASURE_FROM) < DT / 2 then
		swingsAtMeasure, movesAtMeasure, killsAtMeasure = swings, moves, kills
	end
	if time > MEASURE_FROM and t % 10 == 0 then
		local s = sample(45)
		local stuck, far, total = 0, 0, 0
		for e, pos in query do
			total += 1
			if stalledOf[e] and stalledOf[e] >= crowdFlow.Tune.STALL_SECONDS then
				stuck += 1
			end
			if vector.magnitude(vector.create(pos.x - feet[1].x, 0, pos.z - feet[1].z)) > 45 then
				far += 1
			end
		end
		-- Ways round the player (of 8) with no body within 25 studs: a side the player can walk out of.
		local ways = {}
		for _, pos in positionsQuery do
			local dx, dz = pos.x - feet[1].x, pos.z - feet[1].z
			if dx * dx + dz * dz <= 625 and dx * dx + dz * dz > 0.01 then ways[crowdFlow.SectorOf(dx, dz)] = true end
		end
		local open = 0
		for i = 1, crowdFlow.SECTORS do
			if not ways[i] then
				open += 1
			end
		end
		s.stuck, s.far, s.open = stuck, far, open / crowdFlow.SECTORS
		table.insert(samples, s)
	end
end
local elapsed = os.clock() - clock

local centres, airs, seen = {}, {}, {}
local halfSeen, overdraw, floorShare, median, outer, n = 0, 0, 0, 0, 0, 0
local blasts = { 0, 0, 0 }
local wrapped, near10, oneSided = 0, 0, 0
local stuck, far, open = 0, 0, 0
for _, s in samples do
	stuck += s.stuck / #samples
	far += s.far / #samples
	open += s.open / #samples
	for _, v in s.centres do
		table.insert(centres, v)
	end
	for _, v in s.airs do
		table.insert(airs, v)
	end
	for _, v in s.seen do
		table.insert(seen, v)
	end
	halfSeen += s.halfSeen / #samples
	overdraw += s.overdraw / #samples
	floorShare += s.floor / #samples
	median += s.median / #samples
	outer += s.outer / #samples
	n += s.n / #samples
	for i = 1, 3 do
		blasts[i] += s.blasts[i] / #samples
	end
	wrapped += s.wrapped / #samples
	near10 += s.near10 / #samples
	oneSided += s.oneSided / #samples
end

print(
	string.format(
		"%s %s %s %s x%d | wraps %.1f/12 sectors, %.1f within 10, one-sided %.2f | blast at the nearest 4/6/10 studs: %.1f/%.1f/%.1f | gap p10 %.2f med %.2f (air p10 %.2f med %.2f) | seen med %.0f%% half seen %.0f%% | overdraw %.2f floor %.0f%% | crowd med %.1f p90 %.1f (%d within 45) | swings %.1f/s | %.1f ms/tick",
		if variant and variant ~= "-" then string.match(variant, "[^/]+$") else "current",
		SCENARIO,
		MIX,
		DIFFICULTY,
		COUNT,
		wrapped,
		near10,
		oneSided,
		blasts[1],
		blasts[2],
		blasts[3],
		pct(centres, 0.1),
		pct(centres, 0.5),
		pct(airs, 0.1),
		pct(airs, 0.5),
		pct(seen, 0.5) * 100,
		halfSeen * 100,
		overdraw,
		floorShare * 100,
		median,
		outer,
		n,
		(swings - swingsAtMeasure) / (SECONDS - MEASURE_FROM),
		elapsed / ticks * 1000
	)
)
print(
	string.format(
		"  flow %s, kill %d/s: stuck %.1f, past 45 studs %.1f, under %.1f/s, killed %.1f/s, ways open within 25 %.0f%%",
		if FLOW then "on" else "off",
		KILL,
		stuck,
		far,
		(moves - movesAtMeasure) / (SECONDS - MEASURE_FROM),
		(kills - killsAtMeasure) / (SECONDS - MEASURE_FROM),
		open * 100
	)
)
if process.env.PLATE then
	-- PLATE=<half>: the most bodies a square plate of that half width (square to the world) covers, centred on any
	-- body, at the end: what the Crusher's slam can catch.
	local half = tonumber(process.env.PLATE) :: number
	local best = 0
	for _, a in positionsQuery do
		local count = 0
		for _, b in positionsQuery do
			if math.abs(b.x - a.x) <= half and math.abs(b.z - a.z) <= half then
				count += 1
			end
		end
		best = math.max(best, count)
	end
	print(string.format("  plate %.2f half: at most %d bodies under it", half, best))
end
if process.env.CIRCLE then
	-- CIRCLE=<radius>: the most bodies within that radius of the player, and of any body, at the end: what a blast
	-- set off on the player (the Hot Potato) or in the crowd can take along.
	local radius = tonumber(process.env.CIRCLE) :: number
	local onPlayer, best = 0, 0
	for _, a in positionsQuery do
		local d = vector.magnitude(vector.create(a.x - feet[1].x, 0, a.z - feet[1].z))
		if d <= radius then
			onPlayer += 1
		end
		local count = 0
		for _, b in positionsQuery do
			if vector.magnitude(vector.create(b.x - a.x, 0, b.z - a.z)) <= radius then
				count += 1
			end
		end
		best = math.max(best, count)
	end
	print(string.format("  circle %.1f: %d bodies round the player, at most %d round a body", radius, onPlayer, best))
end
if HEALTH then
	local m = math.max(measuredTime, 1e-6)
	print(
		string.format(
			"  health, director %s (%s), %d a blow: downs %.1f/min, under 35%% %.0f%% of the time, down %.0f%%, blows taken %.2f/s, surges %.1f/min, build %.0f%% peak %.0f%% rest %.0f%%",
			if DIRECTOR then "on" else "off",
			DIFFICULTY,
			DAMAGE,
			downs / m * 60,
			edgeTime / m * 100,
			downTime / m * 100,
			blowsTaken / m,
			surgeCount / m * 60,
			phaseTime.Build / m * 100,
			phaseTime.Peak / m * 100,
			phaseTime.Rest / m * 100
		)
	)
end
if SCENARIO == "errand" and errand then
	local left = vector.magnitude(EnemyWorld:get(errand, Components.Position) - feet[ERRAND_ID])
	print(
		string.format(
			"  errand: %s from the player's side, %.1f studs from its spot -> %.1f in 5 s (%.1f studs/s of its %.0f)",
			dataOf[errand].Name,
			errandFrom,
			left,
			(errandFrom - left) / 5,
			dataOf[errand].BaseMovementSpeed
		)
	)
end
if SCENARIO == "heavy" then
	print(
		string.format(
			"  colossus: %.2f studs/s toward the player of its %.0f, %.2f studs/s thrown aside, reached 12 studs %s",
			heavyWalked / (heavyTicks * DT),
			heavyData.BaseMovementSpeed,
			heavyAside / (heavyTicks * DT),
			if heavyArrived
				then string.format(
					"in %.1f s (%.1f s free)",
					heavyArrived,
					(HEAVY_FROM - 12) / heavyData.BaseMovementSpeed
				)
				else "never"
		)
	)
end
