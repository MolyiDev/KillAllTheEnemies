-- A giant of the great pool played headless (PlanDeep.md section 2): the game's own BossService, coreGiant and EnemyAttacksService
-- against made-up players who stand, walk or run round him, or see each mark late and get out of it. Flat floor all round his pool.
-- Prints how long he lasts, what he did, what each blow leaves to spare, the waits between blows (landing where a player stands,
-- and laid at them), what it costs, and FAILS on anything his FIGHT.md forbids: a blow with under 0.45 s to spare, a move three
-- times running, two circles that touch, a wall or a hand left standing, health past an unanswered line.
-- COURSE=<field/course/<Map>_<wave>.json>: fought on its platforms (giant_course.luau): they walk and jump, everything else is lava.
-- Run from the repo root:
--   lune run tools/lune/giant.luau "$PWD" "<Boss Name>" [players] [fights] [stand|walk|run|pro|normal|noob]
--   lune run tools/lune/giant.luau "$PWD" "<Boss Name>" check
--   COURSE=... lune run tools/lune/giant.luau "$PWD" "<Boss Name>" course     each blow at each place of each platform, what fails
-- WAVE (his own), DPS a player's damage a second (deep.luau's median at that wave), AT=28,45,90 how far out each stands,
-- NARROW=27 no floor past there, POST=1 the cave's stair post in his swing's way, SECONDS=600 he is never hurt and the fight lasts that long, LOG=1 every move
-- told, MISS=2 twice the jumps missed (ERRS=0 none, nor a wrong way), FIRE=normal the fire of those with their own dodging, FIELD=<field.json>: The Core on a map's own floor and flood (field/<Map>_4.json), its posts standing from level 4, or the Molten Giant on his (field/<Map>_2.json), SEED the first fight's dice, WAITS=20 every wait without a mark longer than that. COST=1: what BossService takes a frame with
-- CROWD (600) monsters round him, each fight three times and the quickest of each frame kept; any boss may be named then.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
local Vector3 = roblox.Vector3

local NAME = process.args[2] or "Crystal Giant"
local IS_CHECK = process.args[3] == "check"
local IS_COURSE = process.args[3] == "course"
local PLAYERS = tonumber(process.args[3]) or 1
local FIGHTS = tonumber(process.args[4]) or 4
local HOW = process.args[5] or "normal"
local WAVES = { ["Crystal Giant"] = 40, ["Molten Giant"] = 60, ["Shattered Giant"] = 80, ["The Core"] = 100 }
local WAVE = tonumber(process.env.WAVE) or WAVES[NAME] or 40
-- The median of ten runs of deep.luau (free guns, SpiderCave, 2026-12-28), by wave.
local HANDS: { [number]: number } = { [40] = 3800, [60] = 5300, [80] = 8500, [100] = 10600 }
local DPS = tonumber(process.env.DPS) or HANDS[WAVE] or 3800
local SEED = tonumber(process.env.SEED) or 1
local LASTS = tonumber(process.env.SECONDS)
local IS_LOG = process.env.LOG == "1"
local IS_COST = process.env.COST == "1"
local CROWD = tonumber(process.env.CROWD) or 600
local WAITS = tonumber(process.env.WAITS)
-- OWED=69: so many of his wave are up as he comes (deepwaves.luau) and come at them through the fight, DeepCore.TideAlive of them
-- up at once at most (BODIES=40: that many instead): what they cost beside his blows, and how much longer he lasts.
-- POUR=2: a second between one that comes and the next, instead of DeepCore's.
local OWED = tonumber(process.env.OWED)
local POUR = tonumber(process.env.POUR)
local BODIES = tonumber(process.env.BODIES) or 0
local HAS_POST = process.env.POST == "1"
local FIELD = process.env.FIELD
local platforms: any = if process.env.COURSE
	then require("./giant_course").Load(process.env.COURSE, {
		FossilDig = vector.create(0, 0, 5),
		SpiderCave = vector.create(16, 0, -12),
	})
	else nil
-- NARROW=27: no floor past that far from him, as the last stages leave it.
local NARROW = tonumber(process.env.NARROW) or math.huge
local AT = {}
for far in string.gmatch(process.env.AT or "28,34,45,60", "[%d.]+") do
	table.insert(AT, tonumber(far) :: number)
end
local DT = 1 / 30
local WALK, PING = 22, 0.1
-- What is left to whoever starts this long after a mark shows, at a plain run; and the least of it.
local STARTS, SPARE = 0.3, 0.45
local REGEN, REGEN_DELAY, HURT_WINDOW = 5, 4, 0.35
local CELLS = 130
local SKILLS = {
	pro = {
		React = { 0.2, 0.32 },
		Lapse = 0.05,
		Late = 0.4,
		Fire = 0.85,
		Running = 0.5,
		Breaks = 0.9,
		Bad = 0.03,
		Miss = 0.01,
	},
	normal = {
		React = { 0.28, 0.5 },
		Lapse = 0.18,
		Late = 0.6,
		Fire = 0.75,
		Running = 0.3,
		Breaks = 0.65,
		Bad = 0.12,
		Miss = 0.04,
	},
	noob = {
		React = { 0.4, 0.75 },
		Lapse = 0.35,
		Late = 0.9,
		Fire = 0.6,
		Running = 0.15,
		Breaks = 0.35,
		Bad = 0.25,
		Miss = 0.1,
	},
}
-- On platforms they err (ERRS=0: never, as every row before 2026-12-28, 16:00). Bad: off a mark they run anywhere for WRONG seconds, at
-- bossfight.luau's rate. Miss: of the jumps from one platform to another, those that fall short (nobody has measured it); they burn FALLEN
-- seconds in the lava before they are out of it again, and go on from there.
local ERRS = process.env.ERRS ~= "0"
-- MISS=2: so many times as many jumps missed.
local MISS = tonumber(process.env.MISS) or 1
local WRONG, FALLEN = 0.35, 0.5
-- FIRE=normal: they shoot as those do and dodge as they are, to tell what wins a fight.
if process.env.FIRE and SKILLS[HOW] then
	local other = SKILLS[process.env.FIRE]
	SKILLS[HOW].Fire, SKILLS[HOW].Running, SKILLS[HOW].Breaks = other.Fire, other.Running, other.Breaks
end
local PACES = { stand = 0, walk = 12, run = WALK }

local failures = 0
local function check(isRight: boolean, words: string, isAsked: boolean?)
	if isRight then
		if isAsked then print("  ok    " .. words) end
		return
	end
	failures += 1
	print("  FAIL  " .. words)
end

-- ============================== The world ==============================

local function signal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, fn in listeners do
				fn(...)
			end
		end,
	}
end

local told: { [string]: any } = {
	Did = {} :: { any },
	-- With FIELD: lava's damage by the flood's level, and seconds somebody stood with no way to floor that stays.
	BurntOn = { 0, 0, 0, 0, 0, 0, 0 },
	Lost = 0,
	LostAt = {} :: { [string]: number },
}
local domains = {}
-- As many as the fight has (his health is by it).
local party: { any } = {}
H.StubService("Players", {
	GetPlayers = function(): { any }
		return party
	end,
})
H.Stub("ServerScriptService/GlobalServer/Network", {
	Server = setmetatable({}, {
		__index = function(_, name: string)
			domains[name] = domains[name]
				or setmetatable({}, {
					__index = function(_, event: string)
						local function fire(...)
							if told[event] then told[event](...) end
						end
						local function fireOne(player, ...)
							if told[event .. "One"] then told[event .. "One"](player, ...) end
						end
						return { FireAll = fire, Fire = fireOne, FireList = function() end, On = function() end }
					end,
				})
			return domains[name]
		end,
	}),
})
H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function(_: any, way: any): (any, number)
	local far = vector.magnitude(way)
	if told.IsBlind then return nil, 0 end
	-- (It goes through what is unseen, and the server's boxes for the islands' posts are.)
	return nil, far
end)
H.Os = setmetatable({
	clock = function(): number
		return 0
	end,
}, { __index = os })
-- What is put off runs as the next step begins.
local deferred: { () -> () } = {}
H.Task = setmetatable({
	defer = function(run: () -> ())
		table.insert(deferred, run)
	end,
}, { __index = require("@lune/task") })

local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local GiantCore = H.require("ReplicatedStorage/Shared/Core/GiantCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local TelegraphCore = H.require("ReplicatedStorage/Shared/Core/TelegraphCore")
local DeepCore = H.require("ReplicatedStorage/Shared/Core/DeepCore")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local EBossMoves = H.require("ReplicatedStorage/Types/Enums/EBossMoves")
local ETelegraphs = H.require("ReplicatedStorage/Types/Enums/ETelegraphs")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
table.remove(H.Heartbeats)
local moveNames = {}
for name, value in EBossMoves do
	moveNames[value] = name
end

-- (Giant 40 is the run's second boss, and so on.)
local mostUp, pours = DeepCore.TideAlive(WAVE // 20, PLAYERS)
if OWED and BODIES == 0 then BODIES = mostUp end
if POUR then pours = POUR end

local floors = table.create(CELLS * CELLS)
for i = 1, CELLS * CELLS do
	local x, z = ((i - 1) % CELLS - (CELLS - 1) / 2) * 2, ((i - 1) // CELLS - (CELLS - 1) / 2) * 2
	local out = math.sqrt(x * x + z * z)
	-- None under him: his own wall is stood in for.
	floors[i] = if out <= NARROW and out >= 13 then { 0 } else {}
end
ArenaCore.Nav = ArenaCore.Build(CELLS, CELLS, 2, -(CELLS - 1), -(CELLS - 1), floors)
NavService.Reset()

local EDGE = CELLS - 6

function DeepCore.PoolOf()
	local rocks = if HAS_POST then { { Turn = -157, Wide = 12, Out = 30.4, Over = 7 } } else {}
	return { Center = Vector3.new(0, 0, 0), Radius = 15, Face = 0, Rocks = rocks }
end
H.Stub("ServerScriptService/Server/Utils/arenaMap", {
	Placed = function()
		if platforms then return platforms.Map end
		return if FIELD then string.match(FIELD, "(%a+)_%d") else "SpiderCave"
	end,
})
local wallsUp = 0
H.Stub("ServerScriptService/Server/Utils/coreGiant/Wall", {
	Stand = function()
		wallsUp += 1
		return {}
	end,
	Free = function()
		wallsUp -= 1
	end,
})

-- ============================== The services stood in for ==============================

local players: { any } = {}
function told.Players(): { any }
	return players
end
local playerOf: { [any]: any } = {}
local clip = "?"
local tally: { [string]: any } = {}

-- Somebody down is stood up again by the others in this long (the run's lost with nobody left standing): one alone is lost at once.
local STOOD_UP = 15
-- (They play on whole here all the same, so that what he does to them is measured over his whole fight.)
local function goDown(player: any)
	tally.Downs += 1
	player.Health = 100
	local now = TimeCore.EnemyClock
	player.DownAt = now
	for _, other in told.Players() do
		if now - (other.DownAt or -math.huge) >= STOOD_UP then return end
	end
	tally.IsLost = true
end

local CharacterService: any = { OnCharacterDied = signal() }
function CharacterService.Damage(entity: any, amount: number, source: any)
	local player = playerOf[entity]
	if not player or not World:has(entity, Tags.Alive) then return end
	local now = TimeCore.EnemyClock
	if source ~= nil then
		-- The game's hurt window: only a harder blow lands in it.
		if now < player.HurtUntil and amount <= player.HurtBlow then return end
		player.HurtUntil, player.HurtBlow = now + HURT_WINDOW, amount
		tally.Hits[clip] = (tally.Hits[clip] or 0) + 1
		if IS_LOG then
			print(
				string.format(
					"  hit %s at %.1f %.1f in %s, %.2f",
					player.Object.Name,
					player.Feet.x,
					player.Feet.z,
					clip,
					now - told.From
				)
			)
		end
		tally.Taken += amount
	else
		tally.Burnt += amount
		if IS_LOG then
			print(string.format("  burnt at %.1f %.1f, %.2f", player.Feet.x, player.Feet.z, now - told.From))
		end
	end
	player.HurtAt = now
	-- No blow downs whoever is whole.
	player.Health = math.max(player.Health - amount, if player.Health >= 100 then 1 else 0)
	if player.Health <= 0 then goDown(player) end
end

local EnemiesService: any = {
	OnEnemyRemoving = signal(),
	OnShownLate = signal(),
	OnEnemyDied = signal(),
	OnEnemyKilled = signal(),
	OnEventHit = signal(),
}
local states = {}
local nextId = 100
local hash = EnemiesCore.EnemiesSpatialHash
function EnemiesService.Spawn(id: number, at: vector, healthScale: number?, damageScale: number?)
	local enemy = DataCore.Enemies.ById[id]
	nextId += 1
	local size = enemy.CollisionSize
	local half = vector.create(size.X / 2, size.Y / 2, size.Z / 2)
	local health = enemy.BaseMaxHealth * (healthScale or 1)
	local body = EnemyWorld:entity()
	for component, value in
		{
			[Components.Position] = at,
			[Components.Velocity] = vector.zero,
			[Components.HalfExtents] = half,
			[Components.AttackWindup] = 0,
			[Components.AttackIndex] = 1,
			[Components.MovementSpeed] = enemy.BaseMovementSpeed,
			[Components.Yaw] = 0,
			[Components.InstanceId] = nextId,
			[Components.Data] = enemy,
			[Components.Damage] = enemy.BaseDamage * (damageScale or 1),
			[Components.MaxHealth] = health,
			[Components.CurrentHealth] = health,
		} :: { [any]: any }
	do
		EnemyWorld:set(body, component, value)
	end
	EnemyWorld:add(body, Tags.Enemy)
	if enemy.IsBoss then EnemyWorld:add(body, Tags.Boss) end
	hash:AddAABB(body, at, half)
	return nextId, body
end
function EnemiesService.Remove(body: any)
	if not EnemyWorld:contains(body) then return end
	EnemiesService.OnEnemyRemoving:Fire(body, false)
	if not EnemyWorld:has(body, Tags.Submerged) then hash:Remove(body) end
	states[body] = nil
	EnemyWorld:delete(body)
end
function EnemiesService.Kill(by: any, body: any)
	if EnemyWorld:get(body, Components.Data).IsProp then EnemiesService.OnEventHit:Fire(body, by, true) end
	EnemiesService.Remove(body)
end
function EnemiesService.SetState(body: any, state: number)
	states[body] = state
end
function EnemiesService.GetState(body: any): number
	return states[body] or 0
end
function EnemiesService.ShowBodyToEveryone() end
function EnemiesService.KillMultiple(by: any, bodies: { any })
	for _, body in bodies do
		EnemiesService.Kill(by, body)
	end
end
function EnemiesService.Heal(body: any, amount: number)
	local health = EnemyWorld:get(body, Components.CurrentHealth)
	EnemyWorld:set(
		body,
		Components.CurrentHealth,
		math.min(health + amount, EnemyWorld:get(body, Components.MaxHealth))
	)
end
function EnemiesService.Resurface() end
function EnemiesService.CountOf(): number
	return 0
end
function EnemiesService.AmbushDamage() end
-- What a blow takes, as EnemiesService.Damage has it: never past a phase still to come, twice as much on a bare Heart.
-- Whether whoever stands at `feet` can hit the hand of his at `hand` past what a gun hits of the rest of him: a ray at five places of
-- it at three heights, as WeaponService casts one, from their eyes on a platform 2 over his floor.
local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
local bodies = GunsCore.NewBodies()
local function hasHandInSight(boss: any, feet: vector, hand: vector, piece: any): boolean
	local yaw = math.rad(told.Giant.Facing)
	table.clear(bodies.X)
	bodies.Count = 0
	GunsCore.AddPieces(bodies, Vector3.new(hand.x, 0, hand.z), Vector3.zAxis, { piece })
	local pieces = EnemyWorld:get(boss, Components.AimPieces) or EnemyWorld:get(boss, Components.Data).AimPieces
	GunsCore.AddPieces(bodies, Vector3.zero, Vector3.new(math.sin(yaw), 0, math.cos(yaw)), pieces)
	local eyes = Vector3.new(feet.x, if platforms then 6 else 4, feet.z)
	local off = Vector3.new(hand.x - feet.x, 0, hand.z - feet.z).Unit
	for _, aside in { 0, -3, 3, -5, 5 } do
		for _, height in { 4.5, 7.5, 2 } do
			local at = Vector3.new(hand.x + off.Z * aside, height, hand.z - off.X * aside)
			if GunsCore.CastBodies(bodies, eyes, (at - eyes).Unit, 200, 0, -1) == 1 then return true end
		end
	end
	return false
end

local function hurt(by: any, body: any, amount: number, isRaw: boolean?)
	if not EnemyWorld:contains(body) then return end
	if not isRaw and (EnemyWorld:has(body, Components.Immunity) or EnemyWorld:has(body, Tags.Submerged)) then return end
	if not isRaw then
		amount *= EnemyWorld:get(body, Components.HitShare) or 1
	end
	local health = EnemyWorld:get(body, Components.CurrentHealth)
	local stop = EnemyWorld:get(body, Components.HealthStop)
	local left = health - (if stop then math.min(amount, math.max(health - stop, 0)) else amount)
	if left <= 0 then
		EnemiesService.Kill(by, body)
		return
	end
	EnemyWorld:set(body, Components.CurrentHealth, left)
	if EnemyWorld:get(body, Components.Data).IsProp then EnemiesService.OnEventHit:Fire(body, by, false) end
end
function EnemiesService.Wound(by: any, body: any, amount: number)
	hurt(by, body, amount, true)
end

local services = "ServerScriptService/Server/Services/"
H.Stub(services .. "CharacterService", CharacterService)
H.Stub(services .. "EnemiesService", EnemiesService)
-- Nobody here is in one of their first runs: every fall is a boss's to finish.
H.Stub("ServerScriptService/Server/Utils/newcomers", {
	HasChance = function()
		return false
	end,
})
H.Stub(services .. "DefenseService", {
	GetInRadius = function(_, _, out)
		return out
	end,
	Damage = function() end,
	GetPosition = function() end,
})
H.Stub(services .. "TimeService", { SlowMotion = function() end })
-- Nobody in their first runs: no free revive, and it would bring the saves in with it.
H.Stub("ServerScriptService/Server/Utils/newcomers", {
	HasChance = function(): boolean
		return false
	end,
})
local runs, turns = {}, {}
local runAhead = H.require("ServerScriptService/Server/Utils/runAhead")
H.Stub(services .. "EnemyMovementService", {
	Push = function() end,
	HasLure = function(): boolean
		return false
	end,
	LureReaching = function() end,
	TakeWay = function() end,
	SetVeer = function() end,
	SetFocus = function() end,
	SetLure = function() end,
	CrushLure = function() end,
	AheadOf = function(id: number, feet: vector, seconds: number): vector
		local run = runs[id]
		return if run then runAhead.Of(feet, run, turns[id] or 0, seconds) else feet
	end,
})
-- The game's feet are 2 studs over the floor on an R6 body.
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterFeet", function(root: any): vector
	return root.Feet() + vector.create(0, 2, 0)
end)
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getPlayerFromCharacterEntity", function(entity: any)
	return playerOf[entity] and playerOf[entity].Object
end)
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterEntityFromPlayer", function() end)

local EnemyAttacksService = H.require(services .. "EnemyAttacksService")
local BossService = H.require(services .. "BossService")
-- Whom each warning leaves alone from the start: on platforms whoever had no way out of a blow that came all the same (Escape.Stuck).
local sparedBy: { [number]: { [any]: boolean } } = {}
do
	local telegraph = EnemyAttacksService.Telegraph
	function EnemyAttacksService.Telegraph(entity, attack, at, yaw, seconds, length, shared, ...)
		local id = telegraph(entity, attack, at, yaw, seconds, length, shared, ...)
		-- (The Shattered Giant's own answers for its grace too, and keeps these apart.)
		local whom = if shared and getmetatable(shared) then rawget(shared, "Stuck") else shared
		if id and whom and next(whom) then sparedBy[id] = table.clone(whom) end
		return id
	end
end
local costs: { number } = {}
if IS_COST then
	local at = #H.Heartbeats
	local own = H.Heartbeats[at]
	H.Heartbeats[at] = function(dt)
		local from = os.clock()
		own(dt)
		table.insert(costs, os.clock() - from)
	end
end

local data
for _, enemy in DataCore.Enemies.Every do
	if enemy.Name == NAME then data = enemy end
end
assert(data and data.Boss and (data.Boss.Giant or IS_COST), "no giant named " .. NAME)

-- ============================== The ground past wave 60 ==============================

-- FIELD's: by a cell of a stud round him, the level that takes it (0 lava from the start, 9 never), and the posts of level 4.
-- What no level takes is no floor: the map's walls, and what is past its edge.
local WALL = 9
local real: { From: { number }, Map: string }? = nil
local posts: { any } = {}
local function readPosts(raw: any, pool: any)
	for _, row in raw.Shade or {} do
		local yaw = math.rad(row.yaw or 0)
		table.insert(posts, {
			At = vector.create(row.x - pool.x, 0, row.z - pool.z),
			Way = vector.create(math.sin(yaw), 0, math.cos(yaw)),
			Side = vector.create(math.cos(yaw), 0, -math.sin(yaw)),
			Deep = row.thick / 2,
			Wide = row.wide / 2,
		})
	end
end
local HALF = 170
local function cellOf(x: number, z: number): number?
	local cx, cz = math.floor(x + 0.5) + HALF, math.floor(z + 0.5) + HALF
	if cx < 0 or cz < 0 or cx > 2 * HALF or cz > 2 * HALF then return nil end
	return cz * (2 * HALF + 1) + cx + 1
end
local function middleOf(cell: number): vector
	local side = 2 * HALF + 1
	return vector.create((cell - 1) % side - HALF, 0, (cell - 1) // side - HALF)
end
local function takenAt(x: number, z: number): number
	local cell = if real then cellOf(x, z) else nil
	return if real and cell then real.From[cell] else 0
end
if FIELD then
	local raw = require("@lune/serde").decode("json", require("@lune/fs").readFile(FIELD))
	local pool = raw.Pools[1]
	-- An earlier stage's has no flood to say what is wall: all but its lava is floor.
	local from = table.create((2 * HALF + 1) ^ 2, if raw.Flood then WALL else WALL - 1)
	local function take(row: any, level: number)
		for x = math.ceil(row.x - row.w / 2 - pool.x), math.floor(row.x + row.w / 2 - pool.x) do
			for z = math.ceil(row.z - row.d / 2 - pool.z), math.floor(row.z + row.d / 2 - pool.z) do
				local cell = cellOf(x, z)
				if cell then from[cell] = math.min(from[cell], level) end
			end
		end
	end
	for _, row in raw.Lava do
		take(row, 0)
	end
	for _, row in raw.Flood or {} do
		take(row, row.level)
	end
	readPosts(raw, pool)
	real = { From = from, Map = raw.Map }
	-- The seconds its levels are told ahead are the field's own.
	function DeepCore.Raw()
		return raw, 4
	end
end

-- The Core's flood as a circle that shrinks (its real levels are the field's), and strips that can be torn out round him.
local DRY = { 80, 65, 52, 38, 38, 0 }
local flood = { Level = 0, At = math.huge, Torn = {} :: { [number]: number } }
local function dryOut(level: number): number
	return if level == 0 then math.huge else DRY[math.min(level, 6)]
end
local tears = {}
for turn = 0, 315, 45 do
	-- As far out as the maps' own strips.
	for _, out in { 67, 117 } do
		local yaw = math.rad(turn + out)
		table.insert(tears, {
			At = Vector3.new(math.sin(yaw) * out, 0, math.cos(yaw) * out),
			Yaw = yaw + math.pi / 2,
			Long = 12,
			Wide = 4.5,
		})
	end
end
-- The level under now.
local function levelNow(): number
	return math.max(if TimeCore.EnemyClock >= flood.At then flood.Level else flood.Level - 1, 0)
end
local function isPost(at: vector, more: number): boolean
	-- (They come up as level 4 is told.)
	if #posts == 0 or flood.Level < 4 then return false end
	for _, post in posts do
		local off = at - post.At
		if
			math.abs(vector.dot(off, post.Way)) < post.Deep + more
			and math.abs(vector.dot(off, post.Side)) < post.Wide + more
		then
			return true
		end
	end
	return false
end
-- Whether a post hides `to` from `from`.
local function isHidden(from: vector, to: vector): boolean
	if #posts == 0 or flood.Level < 4 then return false end
	local steps = math.ceil(vector.magnitude(to - from) / 0.25)
	for step = 1, steps do
		if isPost(from + (to - from) * (step / steps), 0) then return true end
	end
	return false
end
if platforms and data.Boss.Giant == "Core" then
	local raw = DeepCore.Raw(platforms.Map, math.huge)
	readPosts(raw, raw.Pools[1])
	-- No floor of anybody's.
	platforms.IsShut = function(at: vector): boolean
		return isPost(at, 0.8)
	end
end
local function isWet(at: vector): boolean
	local now = TimeCore.EnemyClock
	if platforms then return platforms.DryFor(at.x, at.z, now) == 0 end
	local level = if now >= flood.At then flood.Level else flood.Level - 1
	if real then return takenAt(at.x, at.z) <= math.max(level, 0) end
	if vector.magnitude(at) > dryOut(math.max(level, 0)) then return true end
	for number, from in flood.Torn do
		if now < from or now > from + 10 then continue end
		if DeepCore.IsOnTear(tears[number], at.x, at.z) then return true end
	end
	return false
end
local burntAt: { [any]: number } = {}
local ground = {
	Burn = function(entity: any): boolean
		local now = TimeCore.EnemyClock
		if now < (burntAt[entity] or -10) + 0.5 then return false end
		burntAt[entity] = now
		CharacterService.Damage(entity, 10, nil)
		told.BurntOn[levelNow() + 1] += 10
		return true
	end,
	Platforms = function(): { any }
		return if platforms then platforms.Platforms(TimeCore.EnemyClock) else {}
	end,
	Hold = function(seconds: number)
		if platforms then platforms.HeldTill = TimeCore.EnemyClock + seconds end
	end,
	Flood = function(level: number, seconds: number)
		if platforms then
			platforms.Level, platforms.LevelAt = level, TimeCore.EnemyClock + seconds
		end
		flood.Level, flood.At = level, TimeCore.EnemyClock + seconds
		if told.PutOut then told.PutOut() end
	end,
	EndFlood = function()
		flood.Level, flood.At = 0, math.huge
	end,
	DryFor = function(x: number, z: number): (number, number?)
		local at = vector.create(x, 0, z)
		if platforms then return platforms.DryFor(x, z, TimeCore.EnemyClock), 0 end
		if isWet(at) then return 0, 0 end
		local now = TimeCore.EnemyClock
		if real then return if flood.At > now and takenAt(x, z) <= flood.Level then flood.At - now else math.huge, 0 end
		if flood.At > now and vector.magnitude(at) > dryOut(flood.Level) then return flood.At - now, 0 end
		return math.huge, 0
	end,
	Tear = function(number: number, seconds: number): boolean
		local now = TimeCore.EnemyClock
		if now < (flood.Torn[number] or -100) + 10 then return false end
		flood.Torn[number] = now + seconds
		return true
	end,
}
if data.Boss.Giant == "Shattered" or data.Boss.Giant == "Core" or real or platforms then
	function DeepCore.Tears()
		return tears
	end
	H.require("ServerScriptService/Server/Utils/coreGiant").BindField(ground)
end

-- ============================== The marks on the floor ==============================

-- Shape answers how deep in it a point is (0 or less: out of it), LandsAt when it is struck there.
type TMark = {
	Id: number,
	ShownAt: number,
	EndsAt: number,
	From: string,
	Depth: (at: vector) -> number,
	LandsAt: (at: vector) -> number,
	Circle: { At: vector, Radius: number }?,
	-- Where it is got out of, for one a straight run aside is not the answer to.
	Goal: ((at: vector, now: number) -> vector?)?,
	-- With platforms: when it comes to a place, on the enemy clock; nil never (nil itself: Depth and LandsAt say).
	Comes: ((at: vector) -> number?)?,
	-- A light that goes on burning where it lies: from when, and how long.
	LitAt: number?,
	Lasts: number?,
}
local marks: { [number]: TMark } = {}
local spare: { [string]: number } = {}
local ownId = -1
local WAYS = {}
for i = 1, 24 do
	local angle = i / 24 * 2 * math.pi
	WAYS[i] = vector.create(math.sin(angle), 0, math.cos(angle))
end

-- The least anybody in `mark` has to spare: from its worst spot, the shortest way to where nothing on the floor strikes.
local function measure(mark: TMark, reach: number)
	if platforms then
		-- From where each of them stands: he may lay nothing at somebody who has no way out of it.
		told.Measure(mark)
		return
	end
	local worst = math.huge
	for x = -reach, reach, 2 do
		for z = -reach, reach, 2 do
			local at = vector.create(x, 0, z)
			local out = vector.magnitude(at)
			-- Nobody stands in him, nor in his pool's lava.
			if out < GiantCore.POOL_RADIUS or mark.Depth(at) <= 0 then continue end
			local best = -math.huge
			for _, way in WAYS do
				for far = 0.5, 50, 0.5 do
					local to = at + way * far
					if vector.magnitude(to) < GiantCore.POOL_RADIUS then break end
					local isClear = mark.Depth(to) <= 0
					if isClear then
						for _, other in marks do
							if other.Depth(to) > 0 and math.abs(other.LandsAt(to) - mark.LandsAt(at)) < 0.6 then
								isClear = false
							end
						end
					end
					if not isClear then continue end
					best = math.max(best, mark.LandsAt(at) - mark.ShownAt - STARTS - far / WALK)
					break
				end
			end
			worst = math.min(worst, best)
		end
	end
	if worst < (spare[mark.From] or math.huge) then spare[mark.From] = worst end
end

local measured: { [string]: number } = {}
local function put(mark: TMark, reach: number)
	marks[mark.Id] = mark
	-- A few of each are measured: it is thousands of ways out.
	if not platforms and (measured[mark.From] or 0) >= 6 then return end
	measured[mark.From] = (measured[mark.From] or 0) + 1
	mark.IsNew = true
	mark.Reach = reach
end

function told.Telegraph(id, kind, center, yaw, size, width, delay, speed)
	local now = TimeCore.EnemyClock
	local front = if kind == ETelegraphs.Line and speed > 0 then speed else nil
	put(
		{
			Id = id,
			ShownAt = now,
			EndsAt = now + delay + if front then size / front else 0.05,
			From = `{clip} {if kind == ETelegraphs.Line then "line" else "circle"} {math.round(size)}`,
			Depth = function(at: vector): number
				local x, z = TelegraphCore.ToLocal(center, yaw, at)
				return -TelegraphCore.Distance(kind, size, width, x, z)
			end,
			LandsAt = function(): number
				return now + delay
			end,
			Circle = if kind == ETelegraphs.Circle then { At = center, Radius = size } else nil,
			-- What pulls them in is run out of at once.
			Goal = if string.find(clip, "Collapse") and size == GiantCore.Shattered.Collapse.Radius
				then function(at: vector): vector?
					local out = math.max(vector.magnitude(at), 0.1)
					return if out < size + 3 then at / out * (size + 4) else nil
				end
				else nil,
		} :: any,
		74
	)
	if kind ~= ETelegraphs.Circle then return end
	for _, other in marks do
		local circle = other.Circle
		if other.Id == id or not circle or other.From == `{clip} circle 30` and size == 30 then continue end
		-- Far enough apart in time they may lie anywhere.
		if other.EndsAt <= now + 0.1 or math.abs(other.LandsAt(center) - now - delay) >= 1.59 then continue end
		local gap = vector.magnitude((circle.At - center) * vector.create(1, 0, 1)) - circle.Radius - size
		check(gap > 4.9, `two circles {math.round(gap * 10) / 10} apart in {clip}`)
	end
end
function told.TelegraphEnded(id: number)
	marks[id] = nil
end

local moves: { string } = {}
local heard: { OnMove: any } = { OnMove = nil }
-- What a giant's clip counts as for the rule of three.
local FAMILY = {
	SlamL = "Slam",
	SlamR = "Slam",
	SweepIn = "Sweep",
	SpearL = "Spear",
	SpearR = "Spear",
	Under = "Dive",
	CoreCollapse = "Collapse",
	RayL = "Ray",
	Prisms4 = "Prisms",
	Prisms5 = "Prisms",
	RayR = "Ray",
	HammerL = "Hammer",
	HammerR = "Hammer",
	LighthouseL = "Lighthouse",
	LighthouseR = "Lighthouse",
}
local QUIET = {
	Up = true,
	DrinkIn = true,
	Drink = true,
	Stagger = true,
	OverloadIn = true,
	Overload = true,
	Release = true,
	SendL = true,
	SendR = true,
	HurtL = true,
	HurtR = true,
	Bare = true,
	CoreBare = true,
}
function told.Move(_, move: number, index: number, from: vector, to: vector, value: number, tempo: number)
	if not data.Boss.Giant then return end
	if move == EBossMoves.Attack then
		table.insert(told.Did, { At = TimeCore.EnemyClock, Name = data.Attacks[index].AnimationName })
	end
	local now = TimeCore.EnemyClock
	if move == EBossMoves.Attack then
		clip = data.Attacks[index].AnimationName
		tally.Used[clip] = (tally.Used[clip] or 0) + 1
		if clip == "DrinkIn" then
			told.DrinksAt = now
		elseif clip == "Stagger" and told.DrinksAt then
			told.DrankFor = (told.DrankFor or 0) + now - told.DrinksAt
		end
		if not QUIET[clip] then table.insert(moves, FAMILY[clip] or clip) end
		local count = #moves
		if not QUIET[clip] and count > 2 then
			check(
				moves[count] ~= moves[count - 1] or moves[count] ~= moves[count - 2],
				`{moves[count]} three times running`
			)
		end
		if FAMILY[clip] == "Sweep" or clip == "Sweep" then
			local sweep = GiantCore.Crystal.Sweep
			local band = if clip == "SweepIn" then sweep.In else sweep.Out
			local facing = math.deg(value)
			local function turnOf(at: vector): number
				return (math.deg(math.atan2(at.x, at.z)) - facing + 180) % 360 - 180
			end
			ownId -= 1
			put(
				{
					Id = ownId,
					ShownAt = now,
					EndsAt = now + sweep.To,
					From = clip,
					Depth = function(at: vector): number
						local out, turn = vector.magnitude(at), turnOf(at)
						local side = math.min(sweep.FromTurn - turn, turn - sweep.ToTurn) * math.rad(1) * out
						return math.min(out - band.Inner, band.Outer - out, side)
					end,
					LandsAt = function(at: vector): number
						local turn = turnOf(at)
						local low, high = sweep.From, sweep.To
						for _ = 1, 12 do
							local middle = (low + high) / 2
							if GiantCore.SweepTurn(middle) > turn then
								low = middle
							else
								high = middle
							end
						end
						return now + low
					end,
				} :: any,
				36
			)
		end
	end
	if move == EBossMoves.LightLeg then
		ownId -= 1
		local light = GiantCore.Molten.Light
		put(
			{
				Id = ownId,
				ShownAt = now,
				EndsAt = now + value + tempo,
				From = clip .. " leg",
				IsHis = true,
				LitAt = now + value,
				Lasts = tempo,
				Depth = function(at: vector): number
					if vector.magnitude(at) < light.Inner then return -1 end
					local along = to - from
					local u = math.clamp(vector.dot(at - from, along) / math.max(vector.dot(along, along), 0.01), 0, 1)
					return light.Width / 2 - vector.magnitude(at - from - along * u)
				end,
				LandsAt = function(): number
					return math.max(now + value, TimeCore.EnemyClock)
				end,
			} :: any,
			90
		)
	elseif move == EBossMoves.LightTurns then
		ownId -= 1
		local molten = GiantCore.Molten
		put(
			{
				Id = ownId,
				ShownAt = now,
				EndsAt = now + molten.Lighthouse.Round - molten.Lighthouse.Shown,
				From = "Lighthouse",
				IsHis = true,
				Depth = function(): number
					return -1
				end,
				LandsAt = function(): number
					return math.huge
				end,
				Comes = function(at: vector): number?
					local degrees, out = math.deg(math.atan2(at.x, at.z)), vector.magnitude(at)
					if out < molten.Light.Inner or out > molten.Light.Outer then return nil end
					for _, position, enemy in told.Parts do
						if enemy.Name ~= "Prism" then continue end
						local turn = math.deg(math.atan2(position.x, position.z))
						local off = (degrees - turn + 180) % 360 - 180
						if GiantCore.IsShaded(vector.magnitude(position), out, off) then return nil end
					end
					local half = math.deg(math.asin(3 / out))
					local ahead = ((degrees - math.deg(value)) * (if index == 1 then 1 else -1)) % 360
					if ahead < half or ahead > 360 - half then return now + tempo end
					local house = molten.Lighthouse
					return now + tempo + house.Go - house.Light + (ahead - half) / 360 * (house.Round - house.Go)
				end,
				-- In under it, or behind the nearest prism.
				Goal = function(at: vector): vector?
					local out = vector.magnitude(at)
					local best, far = at / math.max(out, 0.1) * 17.5, math.abs(out - 17.5)
					for _, position, enemy in told.Parts do
						if enemy.Name ~= "Prism" then continue end
						local away = vector.magnitude(position)
						local behind = position / away * (away + 6)
						if vector.magnitude(behind - at) < far then
							best, far = behind, vector.magnitude(behind - at)
						end
					end
					return best
				end,
			} :: any,
			0
		)
	elseif move == EBossMoves.LavaRing then
		ownId -= 1
		local rings = GiantCore.Molten.Rings
		local leaves = now + tempo
		tally.Used[`ring {index}`] = (tally.Used[`ring {index}`] or 0) + 1
		-- What the gaps say is safe is dry, all the way out.
		for _, yaw in { value, math.atan2(to.x, to.z) } do
			for out = 20, rings.Far, 2 do
				local at = vector.create(math.sin(yaw), 0, math.cos(yaw)) * out
				check(not real or takenAt(at.x, at.z) > 0, `a gap at {math.round(math.deg(yaw))} is lava {out} out`)
			end
		end
		put(
			{
				Id = ownId,
				ShownAt = now,
				EndsAt = leaves + (rings.Far - 15) / rings.Speed,
				From = "Ring",
				IsHis = true,
				Depth = function(): number
					return -1
				end,
				LandsAt = function(at: vector): number
					return leaves + (vector.magnitude(at) - 15) / rings.Speed
				end,
				Comes = function(at: vector): number?
					local degrees, out = math.deg(math.atan2(at.x, at.z)), vector.magnitude(at)
					if out > rings.Far then return nil end
					for _, yaw in { value, math.atan2(to.x, to.z) } do
						local off = (degrees - math.deg(yaw) + 180) % 360 - 180
						if math.abs(off) < rings.Gap - 2 then return nil end
					end
					return leaves + (out - 15) / rings.Speed
				end,
				Goal = function(at: vector, clock: number): vector?
					local out = vector.magnitude(at)
					if out > rings.Far + 1 or clock > leaves + (out - 15 + rings.Deep) / rings.Speed then return nil end
					local degrees = math.deg(math.atan2(at.x, at.z))
					local off = (degrees - math.deg(value) + 180) % 360 - 180
					local other = (degrees - math.deg(math.atan2(to.x, to.z)) + 180) % 360 - 180
					if math.abs(other) < math.abs(off) then off = other end
					if math.abs(off) < rings.Gap - 8 then return at end
					-- A step round him at a time: the straight way is through him.
					local round = math.clamp(-off + math.sign(off) * (rings.Gap - 9), -30, 30)
					local turned = math.rad(degrees + round)
					return vector.create(math.sin(turned), 0, math.cos(turned)) * math.clamp(out, 21, 45)
				end,
			} :: any,
			0
		)
	elseif move == EBossMoves.HandClip then
		local name = GiantCore.HandClips[index % GiantCore.HAND_RIGHT_CLIP]
		if name == "SmallFist" then name = "HuntFist" end
		-- A Hunt is one from where his hand goes in, or from its wake when it was under the floor already.
		local isRight = index >= GiantCore.HAND_RIGHT_CLIP
		told.HandWas = told.HandWas or {}
		if name == "HuntIn" or name == "Wake" and told.HandWas[isRight] ~= "HuntIn" then table.insert(moves, "Hunt") end
		told.HandWas[isRight] = name
		-- A Hunt shot away under the floor is seen by nobody: the hand that broke is what came between.
		if name == "HandBreak" then table.insert(moves, name) end
		if name == "HuntFist" or name == "Clap" or name == "Cage" or name == "Rip" or name == "RipDrop" then
			clip = name
			if index < GiantCore.HAND_RIGHT_CLIP or name ~= "Clap" then
				tally.Used[name] = (tally.Used[name] or 0) + 1
				if name ~= "RipDrop" and name ~= "HuntFist" then
					table.insert(moves, name)
					local count = #moves
					check(
						count < 3 or name ~= moves[count - 1] or name ~= moves[count - 2],
						`{name} three times running`
					)
				end
			end
		elseif name == "HandBreak" or name == "CageBreak" then
			tally.Used[name] = (tally.Used[name] or 0) + 1
		end
	elseif move == EBossMoves.PullIn then
		told.Pull = { Till = now + value, Speed = tempo, Reach = index }
		told.PullTold(now, value, tempo)
	elseif move == EBossMoves.GapRing then
		ownId -= 1
		local lock = GiantCore.Shattered.Lock
		put(
			{
				Id = ownId,
				ShownAt = now,
				EndsAt = now + tempo,
				From = "Lock's ring",
				IsHis = true,
				Depth = function(): number
					return -1
				end,
				LandsAt = function(): number
					return now + tempo
				end,
				Comes = function(at: vector): number?
					if vector.magnitude(at) > lock.Reach then return nil end
					local degrees = math.deg(math.atan2(at.x, at.z) - value)
					for _, turned in { 0, 180 } do
						if math.abs((degrees - turned + 180) % 360 - 180) < lock.Gap - 2 then return nil end
					end
					return now + tempo
				end,
				Goal = function(at: vector): vector?
					local out = vector.magnitude(at)
					if out > lock.Reach + 1 then return at end
					if lock.Reach + 3 - out < 20 then return at / out * (lock.Reach + 3) end
					local degrees = math.deg(math.atan2(at.x, at.z))
					local off = (degrees - math.deg(value) + 180) % 360 - 180
					if math.abs(off) > 90 then off = (off + 360) % 360 - 180 end
					if math.abs(off) < lock.Gap - 8 then return at / out * math.max(out, 24) end
					local round = math.clamp(-off + math.sign(off) * (lock.Gap - 10), -30, 30)
					local turned = math.rad(degrees + round)
					return vector.create(math.sin(turned), 0, math.cos(turned)) * math.clamp(out, 22, 45)
				end,
			} :: any,
			0
		)
	elseif move == EBossMoves.LightRound then
		ownId -= 1
		local core = GiantCore.Core.Ray
		local sense = if index % 2 == 1 then 1 else -1
		put(
			{
				Id = ownId,
				ShownAt = now,
				EndsAt = now + core.Over - core.Shown,
				From = "CoreRay",
				IsHis = true,
				Depth = function(): number
					return -1
				end,
				LandsAt = function(): number
					return now + 100
				end,
				Comes = function(at: vector): number?
					local lit = now + tempo
					local far = vector.magnitude(from)
					local u = math.clamp(vector.dot(at, from) / (far * far), 0, 1)
					if vector.magnitude(at - from * u) < core.Width / 2 then return lit end
					local out = vector.magnitude(at - from)
					if out > core.Outer or GiantCore.IsBehind(from, vector.zero, GiantCore.BODY_RADIUS, at) then
						return nil
					end
					if isHidden(from, at) then return nil end
					local sweep = if index > 2 then core.Half else core.Sweep
					local half = math.deg(math.asin(math.min(3 / math.max(out, 3), 1)))
					local ahead = sense * math.deg(math.atan2(at.x - from.x, at.z - from.z) - value) % 360
					if ahead < half or ahead > 360 - half then return lit end
					if ahead > sweep + half then return nil end
					return lit + (core.Over - core.Fire) * (ahead - half) / sweep
				end,
				-- Into the quarter it leaves, near the hand.
				Goal = function(at: vector): vector?
					local best, far = nil, math.huge
					if #posts > 0 and flood.Level >= 4 then
						-- Behind the nearest post, off the prism.
						for _, post in posts do
							local away = vector.magnitude(post.At - at)
							if away < far then
								local off = post.At - from
								best, far = post.At + off / vector.magnitude(off) * 6, away
							end
						end
						return best
					end
					for _, more in { 25, 45, 65 } do
						local yaw = value - sense * math.rad(more)
						for _, out in { 7, 12, 18 } do
							local spot = from + vector.create(math.sin(yaw), 0, math.cos(yaw)) * out
							local away = vector.magnitude(spot)
							if away < 16.5 or away > math.min(NARROW, dryOut(flood.Level)) - 1 then continue end
							if real and takenAt(spot.x, spot.z) <= flood.Level then continue end
							if vector.magnitude(spot - at) < far then
								best, far = spot, vector.magnitude(spot - at)
							end
						end
					end
					-- Or behind him.
					local behind = -from / vector.magnitude(from) * 20
					if vector.magnitude(behind - at) < far then best = behind end
					return best
				end,
			} :: any,
			0
		)
	elseif move == EBossMoves.BreakOff then
		for id, mark in marks do
			if (mark :: any).IsHis then marks[id] = nil end
		end
	end
	if IS_LOG then
		print(
			string.format(
				"  %6.2f %-10s %-9s (%5.1f %5.1f) -> (%5.1f %5.1f) %6.2f %5.2f",
				now - told.From,
				moveNames[move],
				if move == EBossMoves.Attack then clip else tostring(index),
				from.x,
				from.z,
				to.x,
				to.z,
				value,
				tempo
			)
		)
	end
	if heard.OnMove then heard.OnMove(now, move, index, from, to, value, tempo) end
end

-- ============================== The players ==============================

local rng
local function between(range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

local function newPlayer(id: number, degrees: number, far: number): any
	local yaw = math.rad(degrees)
	local player: any = {
		Id = id,
		Object = { Name = `P{id}`, UserId = id, Parent = true },
		Feet = vector.create(math.sin(yaw), 0, math.cos(yaw)) * far,
		Velocity = vector.zero,
		Health = 100,
		HurtAt = -10,
		HurtUntil = 0,
		HurtBlow = 0,
		Side = if rng:NextNumber() < 0.5 then 1 else -1,
		Hold = far,
		OutUntil = 0,
		Seen = {},
		Lit = {},
		Near = math.huge,
		Planned = {},
		NextAt = 0,
	}
	if platforms then
		local cell = platforms.CellAt(player.Feet, 200)
		player.Feet = platforms.Cells[cell].At
	end
	player.Root = setmetatable({
		Feet = function()
			return player.Feet
		end,
	}, {
		-- Stood somewhere else by the server.
		__newindex = function(_, key: string, value: any)
			if key == "CFrame" then player.Feet = vector.create(value.X, player.Feet.y, value.Z) end
		end,
		__index = function(_, key: string)
			if key == "Position" then return Vector3.new(player.Feet.x, player.Feet.y + 3, player.Feet.z) end
			if key == "CFrame" then return { LookVector = Vector3.new(0, 0, -1), Rotation = Vector3.zero } end
			return nil
		end,
	})
	local entity = World:entity()
	World:set(entity, Components.HumanoidRootPart, player.Root)
	World:set(entity, Components.Humanoid, { HipHeight = 2 })
	World:set(entity, Components.InstanceId, id)
	World:set(entity, Components.MaxHealth, 100)
	World:add(entity, Tags.Character)
	World:add(entity, Tags.Alive)
	player.Entity = entity
	playerOf[entity] = player
	return player
end

-- The marks they stand in as they land, going `way`.
local function marksOn(player: any, way: vector, now: number): number
	local cost = 0
	for id, at in player.Seen do
		local mark = marks[id]
		if not mark or at > now then continue end
		local left = math.max(mark.LandsAt(player.Feet) - now, 0)
		if mark.Depth(player.Feet + way * (WALK * left)) > -0.7 then
			cost += 1
		end
	end
	return cost
end

-- How much `way` costs: those marks, and lava on the way.
local function costOf(player: any, way: vector, now: number): number
	local cost = marksOn(player, way, now)
	for _, seconds in { 0.15, 0.4 } do
		if told.IsLava(player.Feet + way * (WALK * seconds)) then
			cost += 0.3
		end
	end
	-- On the way somewhere, no further than there.
	local out = player.Feet + way * math.min(WALK * 0.5, player.Near)
	local taken = takenAt(out.x, out.z)
	if real and (taken <= levelNow() or taken == WALL or isPost(out, 0.8)) then
		cost += 3
	end
	if
		math.abs(out.x) > EDGE
		or math.abs(out.z) > EDGE
		or vector.magnitude(out) < 15.5
		or vector.magnitude(out) > math.min(NARROW, dryOut(flood.Level)) - 1
	then
		cost += 3
	end
	return cost
end

-- ============================== The crowd round him ==============================

-- The commonest of the crowd (a Mummy at his wave: its speed, blow, reach and wind-up), of a health the guns take in a moment.
local crowd: { any } = {}
local CROWD_BODY = { Speed = 12 * 1.39, Reach = 3.5, Windup = 0.6, Every = 1.6, Apart = 2.6, Near = 9 }
local function crowdNear(at: vector, within: number): number
	local count = 0
	for _, one in crowd do
		if vector.magnitude(one.At - at) < within then
			count += 1
		end
	end
	return count
end
-- ============================== On platforms ==============================

-- When `mark` strikes somebody at `at`, on the enemy clock; nil where it never does.
local function comesOf(mark: TMark, at: vector, margin: number): number?
	if mark.Comes then return mark.Comes(at) end
	return if mark.Depth(at) > -margin then mark.LandsAt(at) else nil
end

local function isSolidAt(at: vector): boolean
	for _, position, enemy in told.Parts do
		if enemy.Name == "Prism" and vector.magnitude((position - at) * vector.create(1, 0, 1)) < 3.4 then
			return true
		end
	end
	return false
end

-- A ring of his that is still to go by whoever stands at `feet`, in its gap: seconds until it has. 0 with none.
local function ringPast(feet: vector, now: number, but: TMark?): number
	local rings, least = GiantCore.Molten.Rings, 0
	for _, mark in marks do
		if mark.From ~= "Ring" or mark == but or comesOf(mark, feet, 0) then continue end
		local gone = mark.LandsAt(feet) + rings.Deep / rings.Speed
		-- (Not one whose turn comes after `but`.)
		if gone <= now or (but and mark.ShownAt > but.ShownAt) then continue end
		if least == 0 or gone - now < least then least = gone - now end
	end
	return least
end

local SPARES = { 1.5, 1.2, 0.9, 0.75, 0.6, SPARE, 0.3, 0.15, 0 }
-- By a blow's name: where somebody had too little, and how often it was laid at anybody.
local failedOn: { [string]: { [string]: number } } = {}
local laidOn: { [string]: number } = {}
local function measureOn(mark: TMark, feet: vector, now: number, pull: any?)
	if not comesOf(mark, feet, 0) then return end
	laidOn[mark.From] = (laidOn[mark.From] or 0) + 1
	local has = -1
	-- In the gap of the ring before they stay until that has gone by.
	local starts = if mark.From == "Ring" then math.max(STARTS, ringPast(feet, now, mark)) else STARTS
	for _, left in SPARES do
		local way = platforms.Way(
			feet,
			now,
			function(at)
				local comes = comesOf(mark, at, 0)
				return if comes then math.max(comes - now - starts - left, 0) else nil
			end,
			function(at)
				return told.IsLava(at, 0, true, STARTS) or isSolidAt(at)
			end,
			pull,
			function(at)
				return not told.IsLava(at, 0, false, STARTS)
			end
		)
		if way then
			has = left
			break
		end
	end
	if has < (spare[mark.From] or math.huge) then spare[mark.From] = has end
	if has >= SPARE then return end
	local cell = platforms.CellAt(feet, 6)
	local where = if cell then `{platforms.Cells[cell].Number}` else "lava"
	failedOn[mark.From] = failedOn[mark.From] or {}
	failedOn[mark.From][where] = (failedOn[mark.From][where] or 0) + 1
	if IS_LOG then
		print(
			string.format("  %s laid at %.1f %.1f leaves %.2f, %.2f", mark.From, feet.x, feet.z, has, now - told.From)
		)
	end
end
-- A Collapse is measured once his pull is known, from where they stood as its mark showed.
local pulled: { Mark: TMark, Feet: { vector }, At: number }? = nil
function told.Measure(mark: TMark)
	local now = TimeCore.EnemyClock
	if string.find(mark.From, "Collapse") and mark.Goal then
		pulled = { Mark = mark, Feet = {}, At = now }
		for _, player in players do
			table.insert(pulled.Feet, player.Feet)
		end
		return
	end
	local spared = sparedBy[mark.Id]
	for _, player in players do
		if spared and spared[player.Entity] then
			told.Spared = (told.Spared or 0) + 1
			continue
		end
		if not World:has(player.Entity, Tags.Alive) then continue end
		-- Standing in the lava, off every platform for longer than a jump: he leaves a way where there is one.
		if isWet(player.Feet) and player.LeftAt and now - player.LeftAt > platforms.Air then continue end
		measureOn(mark, player.Feet, now)
	end
end
function told.PullTold(now: number, seconds: number, speed: number)
	local was = pulled
	pulled = nil
	if not was or now - was.At > 2 then return end
	for _, feet in was.Feet do
		local from = now - was.At - STARTS
		measureOn(was.Mark, feet, was.At, { From = from, Till = from + seconds, Speed = speed })
	end
end

local function planOf(player: any, now: number, roam: boolean): ({ number }?, number?)
	local seen = {}
	for id, at in player.Seen do
		if marks[id] and at <= now then table.insert(seen, marks[id]) end
	end
	local dragged = told.Pull
	local pull = if dragged and now < dragged.Till
		then { From = 0, Till = dragged.Till - now, Speed = dragged.Speed }
		else nil
	local function strikes(at: vector): (number?, number?)
		local first, last = nil, nil
		for _, mark in seen do
			local comes = comesOf(mark, at, 0.7)
			if not comes or comes <= now - 0.05 then continue end
			if not first or comes < first then first = comes end
			comes += mark.Lasts or 0
			if not last or comes > last then last = comes end
		end
		if not first or not last then return nil end
		return math.max(first - now - 0.1, 0), math.max(last - now - 0.1, 0)
	end
	local function isShut(at: vector): boolean
		if told.IsLava(at, nil, true) or isSolidAt(at) then return true end
		for _, mark in seen do
			-- Into light that is lit nobody walks.
			if mark.LitAt and now >= mark.LitAt - 0.3 and mark.Depth(at) > -0.7 then return true end
		end
		return false
	end
	if not roam then
		local way, time = platforms.Way(player.Feet, now, strikes, isShut, pull, function(at)
			return not told.IsLava(at, 1.5)
		end)
		if way then return way, time end
		-- In the gap of a ring that is still to go by they stay for that, and go after it.
		player.WaitsTill = now + ringPast(player.Feet, now)
		if player.WaitsTill > now then return nil end
		-- Too late for that: the nearest place it does not come to.
		return platforms.Way(
			player.Feet,
			now,
			function()
				return nil
			end,
			isShut,
			pull,
			function(at)
				return strikes(at) == nil and not told.IsLava(at, 1.5)
			end
		)
	end
	-- Somewhere a little off, for nothing but to keep moving.
	local yaw, far = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(4, 16)
	local to = player.Feet + vector.create(math.sin(yaw), 0, math.cos(yaw)) * far
	if BODIES > 0 and crowdNear(player.Feet, 6) > 1 then
		local way = platforms.Way(player.Feet, now, strikes, isShut, pull, function(at)
			return crowdNear(at, 11) == 0 and not told.IsLava(at, 1.5)
		end)
		if way then return way end
	end
	return platforms.Way(player.Feet, now, strikes, isShut, pull, function(at)
		return vector.magnitude(at - to) < 3 and not told.IsLava(at, 1.5)
	end)
end

-- Anywhere at all but into lava, whatever is on its way there.
local function wrongWay(player: any): { number }
	local yaw = rng:NextNumber(0, 2 * math.pi)
	local to = player.Feet + vector.create(math.sin(yaw), 0, math.cos(yaw)) * WALK * WRONG
	return platforms.Way(
		player.Feet,
		TimeCore.EnemyClock,
		function()
			return nil
		end,
		function(at)
			return told.IsLava(at, 0, true) or isSolidAt(at)
		end,
		nil,
		function(at)
			return vector.magnitude(at - to) < 2.5
		end
	) or {}
end

-- A post that comes up where somebody stands puts them out by its nearest side.
local function putOut(player: any)
	if not isPost(player.Feet, 0) then return end
	for _, post in posts do
		local off = (player.Feet - post.At) * vector.create(1, 0, 1)
		local along, aside = vector.dot(off, post.Way), vector.dot(off, post.Side)
		local deep, wide = post.Deep - math.abs(along), post.Wide - math.abs(aside)
		if deep <= 0 or wide <= 0 then continue end
		local way = if deep < wide then post.Way * math.sign(along + 1e-6) else post.Side * math.sign(aside + 1e-6)
		player.Feet += way * (math.min(deep, wide) + 0.9)
		player.Path = nil
		return
	end
end

told.PutOut = function()
	for _, player in players do
		putOut(player)
	end
end

local function stepOnPlatforms(player: any, now: number)
	putOut(player)
	local pace = PACES[HOW]
	local skill = SKILLS[HOW]
	local out = math.max(vector.magnitude(player.Feet), 0.1)
	local dragged = told.Pull
	local isDragged = dragged ~= nil and now < dragged.Till and out < dragged.Reach and out > 16
	local isStarting = isDragged and player.Dragged ~= dragged
	if isStarting then
		player.Dragged, player.DraggedAt = dragged, now
	end
	-- Whoever has nowhere to go walks against it, once they have felt it.
	local isHolding = skill and (not player.Path or #player.Path == 0) and now - (player.DraggedAt or now) > 0.35
	if isDragged and not isHolding then
		player.Feet -= player.Feet / out * math.min(dragged.Speed * DT, out - 16)
	end
	-- Over the lava they are in the air no longer than a jump lasts.
	local isOver = isWet(player.Feet)
	if isOver and player.LeftAt then
		if now - player.LeftAt > platforms.Air then
			ground.Burn(player.Entity)
			told.InLava = (told.InLava or 0) + DT
		end
	elseif isOver then
		player.LeftAt = now
		if skill and #(player.Path or {}) > 0 then
			told.Jumps = (told.Jumps or 0) + 1
			if ERRS and rng:NextNumber() < skill.Miss * MISS then
				told.Missed = (told.Missed or 0) + 1
				player.LeftAt, player.FallenTill = now - platforms.Air - DT, now + FALLEN
			end
		end
	else
		player.LeftAt = nil
	end

	-- (What they meant to jump they no longer clear.)
	local isNew = isStarting
	if skill then
		for id, mark in marks do
			if player.Seen[id] then continue end
			player.Seen[id] = mark.ShownAt
				+ between(skill.React)
				+ PING
				+ if rng:NextNumber() < skill.Lapse then skill.Late else 0
			player.Planned[id] = false
		end
		for id, at in player.Seen do
			if not marks[id] then
				player.Seen[id], player.Planned[id] = nil, nil
			elseif at <= now and not player.Planned[id] then
				player.Planned[id], isNew = true, true
			end
		end
	end
	-- IsStill: a check's, stood where it puts them.
	if player.IsStill or now < (player.FallenTill or 0) then
		player.Velocity = vector.zero
		return
	end
	-- A jump begun is a jump made.
	local isInAir = isOver and player.Path ~= nil and #player.Path > 0
	local isWaiting = pace == 0 or (not isNew and now < player.NextAt)
	if not isWaiting and not isInAir then
		player.NextAt = now + 0.25
		local path = if pace then nil else planOf(player, now, false)
		if path and (#path > 1 or isOver or told.IsLava(player.Feet)) then
			player.Path, player.IsOut = path, true
			if ERRS and rng:NextNumber() < skill.Bad * DT * 8 then
				player.Path, player.NextAt = wrongWay(player), now + WRONG
				told.Wrong = (told.Wrong or 0) + 1
			end
		elseif not player.Path or #player.Path == 0 then
			player.IsOut = false
			-- Safe: they stand and shoot, or go somewhere else; off from a crowd that is on them.
			if now < (player.WaitsTill or 0) then
				player.Path = nil
				return
			end
			local isCrowded = BODIES > 0 and crowdNear(player.Feet, 6) > 1
			if pace or isCrowded or rng:NextNumber() < 0.35 then player.Path = planOf(player, now, true) end
		end
	end
	local path = player.Path
	player.Velocity = vector.zero
	if not path or #path == 0 then return end
	local speed = if pace then pace elseif player.IsOut then WALK else WALK * 0.7
	-- A jump is made at a run.
	if isOver then speed = WALK end
	local left = speed * DT
	while left > 0 and #path > 0 do
		local offset = (platforms.Cells[path[1]].At - player.Feet) * vector.create(1, 0, 1)
		local far = vector.magnitude(offset)
		-- (To the very place they meant: it may be a step inside a gap.)
		if far <= math.max(left, if #path > 1 then 0.6 else 0) then
			table.remove(path, 1)
			if far <= left then
				player.Feet += offset
				left -= far
			end
			continue
		end
		player.Velocity = offset / far * speed
		player.Feet += offset / far * left
		left = 0
	end
end

-- Steps to floor that stays, by the cell, for the flood's level as told; made again as it changes.
local toDry: { number } = {}
local toDryOf = ""
-- Whether a step from `cell` to the one `by` further cuts no corner of a wall or of lava.
local function isStep(cell: number, by: number): boolean
	local kept = real
	local side = 2 * HALF + 1
	local across = if by > 0 then side else -side
	if not kept or by == across or math.abs(by) == 1 then return true end
	for _, beside in { across, by - across } do
		local taken = kept.From[cell + beside]
		if not taken or taken <= levelNow() or taken == WALL then return false end
	end
	return true
end
local function wayDry(feet: vector): vector?
	local kept = real
	if not kept then return nil end
	local key = `{flood.Level} {levelNow()}`
	local side = 2 * HALF + 1
	if key ~= toDryOf then
		toDryOf = key
		toDry = table.create(side * side, math.huge)
		local open = {}
		for cell, taken in kept.From do
			if
				taken > flood.Level
				and taken < WALL
				and not isPost(middleOf(cell), 1)
				and vector.magnitude(middleOf(cell)) > 17
			then
				toDry[cell] = 0
				table.insert(open, cell)
			end
		end
		local head = 1
		while head <= #open do
			local cell = open[head]
			head += 1
			for _, by in { 1, -1, side, -side, side + 1, side - 1, -side + 1, -side - 1 } do
				local other = cell + by
				if other < 1 or other > side * side or toDry[other] < math.huge then continue end
				if math.abs((other - 1) % side - (cell - 1) % side) > 1 or not isStep(cell, by) then continue end
				if kept.From[other] <= levelNow() or kept.From[other] == WALL or isPost(middleOf(other), 0.5) then
					continue
				end
				toDry[other] = toDry[cell] + 1
				table.insert(open, other)
			end
		end
	end
	local cell = cellOf(feet.x, feet.z)
	if not cell or toDry[cell] == 0 then return nil end
	local best, least = nil, toDry[cell]
	for _, by in { 1, -1, side, -side, side + 1, side - 1, -side + 1, -side - 1 } do
		local steps = toDry[cell + by]
		if steps and steps < least and isStep(cell, by) then
			best, least = middleOf(cell + by), steps
		end
	end
	if not best then
		told.Lost += 1 / 30
		local where = `level {flood.Level} at {math.round(feet.x / 4) * 4} {math.round(feet.z / 4) * 4}`
		told.LostAt[where] = (told.LostAt[where] or 0) + 1 / 30
		return nil
	end
	return vector.normalize(best - feet)
end

local function stepPlayer(player: any, now: number)
	local skill = SKILLS[HOW]
	if player.Health < 100 and now - player.HurtAt > REGEN_DELAY then
		player.Health = math.min(player.Health + REGEN * DT, 100)
	end
	if platforms then
		stepOnPlatforms(player, now)
		return
	end
	local out = math.max(vector.magnitude(player.Feet), 0.1)
	local inward = player.Feet / -out
	local side = vector.create(inward.z, 0, -inward.x) * player.Side
	if rng:NextNumber() < DT / 12 then player.Side = -player.Side end
	local dragged = told.Pull
	if dragged and now < dragged.Till and out < dragged.Reach and out > 16 then
		player.Feet += inward * math.min(dragged.Speed * DT, out - 16)
	end
	if isWet(player.Feet) then ground.Burn(player.Entity) end
	-- Off floor that is going, before it goes.
	local hold = math.min(player.Hold, dryOut(flood.Level) - 3)
	local pull = math.clamp((out - hold) / 6, -1, 1)
	local way = side * (1 - math.abs(pull)) + inward * pull
	way = if vector.magnitude(way) > 1e-3 then vector.normalize(way) else vector.zero
	local off = if real then wayDry(player.Feet) else nil
	if off then
		way = off / 0.6
	elseif real and flood.Level >= 4 then
		way = vector.zero
	elseif real and takenAt(player.Feet.x + way.x * 4, player.Feet.z + way.z * 4) <= flood.Level then
		player.Side = -player.Side
		way = -way
	end
	local pace = PACES[HOW]
	if pace then
		player.Velocity = way * pace
		player.Feet += player.Velocity * DT
		if pace == 0 then player.Velocity = vector.zero end
		return
	end

	for id, mark in marks do
		if player.Seen[id] then continue end
		player.Seen[id] = mark.ShownAt
			+ between(skill.React)
			+ PING
			+ if rng:NextNumber() < skill.Lapse then skill.Late else 0
	end
	for id in player.Seen do
		if not marks[id] then player.Seen[id] = nil end
	end
	if now >= player.OutUntil then player.Way = way * 0.6 end
	if now >= player.OutUntil and BODIES > 0 then
		local away = vector.zero
		for _, one in crowd do
			local past = player.Feet - one.At
			local far = vector.magnitude(past)
			if far > 0.1 and far < 11 then
				away += past / far * (11 - far)
			end
		end
		if vector.magnitude(away) > 4 then player.Way = vector.normalize(vector.normalize(away) + way) end
	end
	player.Near = math.huge
	for id, at in player.Seen do
		local mark = marks[id]
		if not mark or at > now or not mark.Goal then continue end
		local goal = mark.Goal(player.Feet, now)
		if not goal then continue end
		local offset = (goal - player.Feet) * vector.create(1, 0, 1)
		-- Round him, never through him.
		local near = vector.magnitude(offset)
		player.Near = near
		player.Way = if near < 0.8 then vector.zero else offset / near
		if vector.magnitude(player.Feet) < 16.5 and vector.dot(player.Way, player.Feet) < 0 then
			player.Way = side * math.sign(vector.dot(side, player.Way) + 1e-6)
		end
		player.OutUntil = math.max(player.OutUntil, now + 0.05)
		break
	end
	-- Off floor that is going they follow the way there is, round its corners, unless a mark is on it.
	local onWay = if off then off :: vector else vector.zero
	if off and marksOn(player, onWay, now) == 0 then
		player.Way, player.OutUntil = onWay, now
	elseif costOf(player, player.Way, now) > 0 then
		local best, bestCost, bestTurn = player.Way, math.huge, math.huge
		for _, other in WAYS do
			local cost = costOf(player, other, now)
			local turn = -vector.dot(other, player.Way)
			if cost < bestCost or cost == bestCost and turn < bestTurn then
				best, bestCost, bestTurn = other, cost, turn
			end
		end
		if costOf(player, vector.zero, now) <= bestCost then best = vector.zero end
		player.Way, player.OutUntil = best, now + 0.25
	end
	player.Velocity = player.Way * WALK
	local to = player.Feet + player.Velocity * DT
	if isPost(to, 0.8) and not isPost(player.Feet, 0.8) then to = player.Feet end
	if real and takenAt(to.x, to.z) == WALL and takenAt(player.Feet.x, player.Feet.z) ~= WALL then to = player.Feet end
	if vector.magnitude(to) < 14 then to = vector.normalize(to) * 14 end
	if vector.magnitude(to) > NARROW - 0.5 then to = vector.normalize(to) * (NARROW - 0.5) end
	player.Feet = vector.create(math.clamp(to.x, -EDGE, EDGE), 0, math.clamp(to.z, -EDGE, EDGE))
end

local function stepCrowd(now: number, dps: number)
	if BODIES == 0 then return end
	local health, damage = RoundCore.GetScales(WAVE)
	local isFirst = told.Owed == nil
	if isFirst then told.Owed = OWED or RoundCore.GetCount(WAVE, #players) // 2 end
	local comes = if isFirst then 1 else DT / pours
	while #crowd < BODIES and told.Owed > 0 and rng:NextNumber() < comes do
		told.Owed -= 1
		local yaw, out = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(50, 62)
		local at = vector.create(math.sin(yaw), 0, math.cos(yaw)) * out
		table.insert(crowd, { At = at, Health = 33 * health, HitAt = nil, Next = 0 })
	end
	for index, one in crowd do
		local nearest, far: any = nil, math.huge
		for _, player in players do
			local off = vector.magnitude(player.Feet - one.At)
			if off < far then
				nearest, far = player, off
			end
		end
		if one.HitAt then
			if now < one.HitAt then continue end
			one.HitAt = nil
			if far < CROWD_BODY.Reach + 0.5 then
				told.CrowdHits = (told.CrowdHits or 0) + 8 * damage
				local before = nearest.Health
				nearest.Health = math.max(nearest.Health - 8 * damage, if before >= 100 then 1 else 0)
				nearest.HurtAt = now
				if nearest.Health <= 0 then goDown(nearest) end
			end
			continue
		end
		if far < CROWD_BODY.Reach then
			if now >= one.Next then
				one.HitAt, one.Next = now + CROWD_BODY.Windup, now + CROWD_BODY.Every
			end
			continue
		end
		local way = (nearest.Feet - one.At) / far
		-- Off each other, a few looked at a step.
		for step = 1, 6 do
			local other = crowd[(index + step * 7) % #crowd + 1]
			local off = one.At - other.At
			local apart = vector.magnitude(off)
			if other ~= one and apart > 0.01 and apart < CROWD_BODY.Apart then
				way += off / apart
			end
		end
		one.At += way * (CROWD_BODY.Speed * DT)
	end
	-- Whoever has them close shoots them first, the nearest, a third of a shot going on into the one behind.
	for _, player in players do
		local best, far = nil, 14
		for index, one in crowd do
			local off = vector.magnitude(one.At - player.Feet)
			if off < far then
				best, far = index, off
			end
		end
		player.IsCrowded = best ~= nil
		if not best then continue end
		crowd[best].Health -= dps * 0.7 * 1.3 * DT
		if crowd[best].Health <= 0 then table.remove(crowd, best) end
	end
end

local readAt = 0
local function readRuns()
	readAt += DT
	if readAt < 0.1 - 1e-6 then return end
	readAt = 0
	local blend = 1 - math.exp(-0.1 / 0.35)
	for _, player in players do
		local last = runs[player.Id]
		local run = if last then last + (player.Velocity - last) * blend else player.Velocity
		local turn = 0
		if last and vector.magnitude(last) >= 4 and vector.magnitude(run) >= 4 then
			local turned = math.atan2(run.x, run.z) - math.atan2(last.x, last.z)
			turn = ((turned + math.pi) % (2 * math.pi) - math.pi) / 0.1
		end
		runs[player.Id] = run
		turns[player.Id] = (turns[player.Id] or 0) + (turn - (turns[player.Id] or 0)) * blend
	end
end

-- ============================== A fight ==============================

local parts = EnemyWorld:query(Components.Position, Components.Data):with(Tags.Enemy):cached()
local giantOf: (body: any) -> any = nil :: any
-- What is kept of him, read out of BossService's own table through what it hands coreGiant.
do
	local coreGiant = H.require("ServerScriptService/Server/Utils/coreGiant")
	local kept = {}
	local new = coreGiant.New
	function coreGiant.New(entity, kit, root)
		kept[entity] = new(entity, kit, root)
		return kept[entity]
	end
	giantOf = function(body)
		return kept[body]
	end
end

told.Parts = parts
-- `isDeep`: only what is too wide to jump over, no strip.
-- `out`: what goes dark within so many seconds is none.
told.IsLava = function(at: vector, past: number?, isDeep: boolean?, out: number?): boolean
	local more = past or 0.5
	local giant = told.Giant
	if not giant then return false end
	local ring = giant.Lava.Ring
	if ring and vector.magnitude(at) < ring.Reach + 2 * more then return true end
	for _, patch in giant.Lava.Patches do
		if out and patch.Until - TimeCore.EnemyClock <= out then continue end
		local offset = at - patch.At
		if patch.To then
			if isDeep then continue end
			local along = patch.To - patch.At
			local u = math.clamp(vector.dot(offset, along) / math.max(vector.dot(along, along), 0.1), 0, 1)
			if vector.magnitude(offset - along * u) < patch.Size / 2 + more then return true end
		elseif vector.magnitude(offset) < patch.Size + more then
			return true
		end
	end
	return false
end

local function clear()
	local all = {}
	for body in parts do
		table.insert(all, body)
	end
	for _, body in all do
		EnemiesService.Remove(body)
	end
	EnemyAttacksService.Reset()
	for _, player in players do
		playerOf[player.Entity] = nil
		if World:contains(player.Entity) then World:delete(player.Entity) end
	end
	table.clear(players)
	table.clear(crowd)
	told.Owed = nil
	table.clear(marks)
	table.clear(flood.Torn)
	flood.Level, flood.At = 0, math.huge
	if platforms then platforms.Reset() end
	told.Pull = nil
	table.clear(moves)
	table.clear(runs)
	table.clear(turns)
end

local function step(boss: any, dps: number)
	local now = TimeCore.EnemyClock
	for id, mark in marks do
		if now >= mark.EndsAt then
			marks[id] = nil
		elseif (mark :: any).IsNew then
			-- With whatever was laid beside it.
			(mark :: any).IsNew = false
			measure(mark, (mark :: any).Reach)
		end
	end
	for _, player in players do
		stepPlayer(player, now)
	end
	if platforms then
		local feet = {}
		for _, player in players do
			table.insert(feet, player.Feet)
		end
		platforms.Step(now, DT, feet)
	end
	stepCrowd(now, dps)
	readRuns()
	local waiting = deferred
	deferred = {}
	for _, run in waiting do
		run()
	end
	H.step(DT)
	told.Giant = giantOf(boss)

	local skill = SKILLS[HOW] or SKILLS.normal
	for _, player in players do
		-- What of his is hit apart from him first: it is what the fight asks for.
		local target, nearest = boss, math.huge
		local isBlind = false
		for body, position, enemy in parts do
			if not enemy.IsProp then continue end
			if enemy.Name == "Slab" then continue end
			-- One of a Cage's fingers by whoever is in it.
			if enemy.Name == "Giant's Finger" and vector.magnitude(position - player.Feet) > 10 then continue end
			-- A prism is shot while his light goes through it, by whoever sees that in time.
			if enemy.Name == "Prism" then
				if data.Boss.Giant == "Molten" and not EnemyWorld:get(body, Components.HitShare) then
					player.Lit[body] = nil
					continue
				end
				if not player.Lit[body] then
					local sees = rng:NextNumber() < skill.Breaks
					player.Lit[body] = if sees then TimeCore.EnemyClock + 0.4 + between(skill.React) else math.huge
				end
				if TimeCore.EnemyClock < player.Lit[body] then continue end
			end
			-- A hand on the edge is shot by who can see it past him.
			if enemy.Name == "Giant's Grip" and not hasHandInSight(boss, player.Feet, position, enemy.AimPieces[1]) then
				isBlind = true
				continue
			end
			local far = vector.magnitude(position - player.Feet)
			-- His hands, the weaker first: both are to be down at once.
			if enemy.Name == "Giant's Hand" then far = 200 + EnemyWorld:get(body, Components.CurrentHealth) / 1e6 end
			if far < nearest then
				target, nearest = body, far
			end
		end
		if isBlind and target == boss then told.Blocked = (told.Blocked or 0) + DT end
		local fire = if TimeCore.EnemyClock < player.OutUntil then skill.Running else skill.Fire
		if player.IsCrowded then fire = 0 end
		hurt(player.Entity, target, dps * fire * DT)
		if not EnemyWorld:contains(boss) then return end
	end
end

local quiet = { Now = 0, Sum = 0, Longest = 0, In = "" }
local function isQuiet(now: number): boolean
	if told.Pull and told.Pull.Till > now then return false end
	for _, mark in marks do
		if mark.EndsAt > now then return false end
	end
	return true
end

local function fight(
	seed: number,
	count: number,
	dps: number,
	most: number,
	onStep: ((now: number, boss: any) -> boolean?)?
): any
	clear()
	rng = H.Random.new(seed * 7919 + 17)
	math.randomseed(seed)
	tally = { Hits = {}, Used = {}, Taken = 0, Burnt = 0, Downs = 0, Landed = {}, Laid = {} }
	clip = "?"
	local turned = rng:NextNumber(0, 360)
	for i = 1, count do
		local spread = rng:NextNumber(-25, 25)
		table.insert(
			players,
			newPlayer(i, turned + i / count * 360 + spread, math.min(AT[(i - 1) % #AT + 1], NARROW - 3))
		)
	end
	local _, damageScale = RoundCore.GetScales(WAVE)
	table.clear(party)
	for _, player in players do
		table.insert(party, player)
	end
	local _, boss = EnemiesService.Spawn(data.Id, vector.zero, RoundCore.GetBossHealthScale(WAVE, count), damageScale)
	local from = TimeCore.EnemyClock
	quiet.Now = 0
	told.From = from
	told.Did = {}
	local last: { [any]: { Landed: number, Laid: number } } = {}
	while EnemyWorld:contains(boss) and TimeCore.EnemyClock - from < most do
		if onStep and onStep(TimeCore.EnemyClock - from, boss) then break end
		step(boss, dps)
		local giant = told.Giant
		-- With nothing of his on the floor there is nothing to dodge: how long in all, and at a stretch.
		if isQuiet(TimeCore.EnemyClock) then
			quiet.Now += DT
			quiet.Sum += DT
			if quiet.Now > quiet.Longest then
				quiet.Longest, quiet.In = quiet.Now, clip
			end
		else
			if WAITS and quiet.Now > WAITS then
				print(string.format("  nothing to dodge for %.1f s until %.1f", quiet.Now, TimeCore.EnemyClock - from))
			end
			quiet.Now = 0
		end
		for _, watched in if giant then giant.Watch.List else {} do
			local was = last[watched.Entity]
			if was and watched.LandedAt > was.Landed then table.insert(tally.Landed, watched.LandedAt - was.Landed) end
			if was and watched.LaidAt > was.Laid then table.insert(tally.Laid, watched.LaidAt - was.Laid) end
			if WAITS and was and watched.LaidAt > was.Laid and watched.LaidAt - was.Laid > WAITS then
				local did = {}
				for _, one in told.Did do
					if one.At > was.Laid - 1 then
						table.insert(did, string.format("%.0f %s", one.At - was.Laid, one.Name))
					end
				end
				print(
					string.format(
						"  waited %.0f s at %.0f (%.0f out now): %s",
						watched.LaidAt - was.Laid,
						watched.LaidAt - from,
						vector.magnitude((watched.Feet - giant.Root) * vector.create(1, 0, 1)),
						table.concat(did, ", ")
					)
				)
			end
			last[watched.Entity] = { Landed = watched.LandedAt, Laid = watched.LaidAt }
		end
	end
	return { Seconds = TimeCore.EnemyClock - from, Boss = boss, Tally = tally }
end

local function listed(counts: { [string]: number }): string
	local names = {}
	for name in counts do
		table.insert(names, name)
	end
	table.sort(names)
	for i, name in names do
		names[i] = `{name} {counts[name]}`
	end
	return table.concat(names, ", ")
end

local function stats(list: { number }): string
	table.sort(list)
	if #list == 0 then return "none" end
	local sum, late = 0, 0
	for _, value in list do
		sum += value
		if value > 25 then
			late += 1
		end
	end
	return string.format(
		"average %.1f s, longest %.1f s, over 25 s %.1f%%",
		sum / #list,
		list[#list],
		100 * late / #list
	)
end

local function printSpare()
	print("what each blow leaves to spare (0.45 s at least):")
	local names = {}
	for name in spare do
		table.insert(names, name)
	end
	table.sort(names)
	for name, places in failedOn do
		local list = {}
		for where, count in places do
			table.insert(list, `{where} ({count})`)
		end
		table.sort(list)
		print(`  {name}, laid {laidOn[name]} times, leaves too little on platform {table.concat(list, ", ")}`)
	end
	for _, name in names do
		print(string.format("  %-22s %.2f s", name, spare[name]))
		check(spare[name] >= SPARE - 0.005, `{name} leaves {math.round(spare[name] * 100) / 100} s`)
	end
end

if IS_COURSE then
	-- By a blow and a platform: places tried, places it cannot be got out of in time, and the least any leaves.
	local kind = if data.Boss.Giant == "Core" then "Shattered" else data.Boss.Giant
	type TSum = { Tried: number, Failed: number, Least: number }
	local sums: { [string]: { [number]: TSum } } = {}
	local numbers: { number } = {}
	local BlowsAt = require("./giant_course").BlowsAt
	for _, cell in platforms.Cells do
		if not table.find(numbers, cell.Number) then table.insert(numbers, cell.Number) end
		if cell.At.x % 2 ~= 0 or cell.At.z % 2 ~= 0 then continue end
		for _, blow in BlowsAt(kind, GiantCore, cell.At) do
			if not blow.IsIn(cell.At) then continue end
			local pull = blow.Pull
			if pull then pull = { From = pull.From - STARTS, Till = pull.Till - STARTS, Speed = pull.Speed } end
			local _, time = platforms.Way(cell.At, 0, function(at)
				return if blow.IsIn(at) then blow.Lands - STARTS - 0.01 else nil
			end, nil, pull)
			local left = if time then blow.Lands - STARTS - time else -1
			sums[blow.Name] = sums[blow.Name] or {}
			local sum = sums[blow.Name][cell.Number] or { Tried = 0, Failed = 0, Least = math.huge }
			sums[blow.Name][cell.Number] = sum
			sum.Tried += 1
			sum.Least = math.min(sum.Least, left)
			if left < SPARE - 1e-6 then
				sum.Failed += 1
			end
		end
	end
	table.sort(numbers)
	local names = {}
	for name in sums do
		table.insert(names, name)
	end
	table.sort(names)
	print(`{NAME} on {process.env.COURSE}: {#numbers} platforms, {#platforms.Cells} square studs`)
	print("what each blow leaves, by platform: the least, and of 100 places how many leave under 0.45 s")
	for _, name in names do
		local line, tried, failed = {}, 0, 0
		for _, number in numbers do
			local sum = sums[name][number]
			if not sum then continue end
			tried += sum.Tried
			failed += sum.Failed
			if sum.Failed == 0 then continue end
			table.insert(line, string.format("%d: %.2f %d%%", number, sum.Least, 100 * sum.Failed / sum.Tried))
		end
		local share = 100 * failed / tried
		print(string.format("  %-16s %3.0f%%  %s", name, share, table.concat(line, "  ")))
	end
	-- The Core's light from each place his hand may stand at, each way round, whole and half, at every level of the flood: from every place
	-- of every platform.
	if data.Boss.Giant == "Core" then
		local RaySpots = H.require("ServerScriptService/Server/Utils/coreGiant/RaySpots")
		local Escape = H.require("ServerScriptService/Server/Utils/coreGiant/Escape")
		local Posts = H.require("ServerScriptService/Server/Utils/coreGiant/Posts")
		local ray = GiantCore.Core.Ray
		print(
			"his light, by the flood's level: places for his hand (each four ways: whole and half, left and right), how many of the ways he takes,"
		)
		print("and from how many places to stand one he takes, and one he does not, leaves under 0.45 s")
		local here = { Root = vector.zero, Lava = { Patches = {} } }
		for level = 0, DeepCore.FLOODS do
			platforms.Level, platforms.LevelAt = level, -1
			flood.Level, flood.At = level, -1
			Posts.Stand(platforms.Map, vector.zero, level)
			local spots = RaySpots.Of(platforms.Platforms(0), vector.zero)
			local taken, badTaken, badLeft = 0, 0, 0
			for _, spot in spots do
				for way = 1, 4 do
					local degrees = math.atan2(spot.x, spot.z)
					told.Move(nil, EBossMoves.LightRound, way, spot, vector.zero, degrees, ray.Fire - ray.Shown)
					local mark = marks[ownId]
					marks[ownId] = nil
					local isTaken = Escape.IsOutrunByAll(here, 0, function(at)
						local comes = mark.Comes(at)
						return if comes then comes - mark.ShownAt + ray.Shown else nil
					end, ray.Shown)
					if isTaken then
						taken += 1
					end
					for _, cell in platforms.Cells do
						if cell.At.x % 2 ~= 0 or cell.At.z % 2 ~= 0 then continue end
						if
							platforms.DryFor(cell.At.x, cell.At.z, 0) == 0
							or isPost(cell.At, 0.8)
							or not mark.Comes(cell.At)
						then
							continue
						end
						local found = platforms.Way(cell.At, 0, function(at)
							local comes = mark.Comes(at)
							return if comes then math.max(comes - mark.ShownAt - STARTS - SPARE, 0) else nil
						end)
						if found then continue end
						if isTaken then
							badTaken += 1
						else
							badLeft += 1
						end
					end
				end
			end
			print(
				`  level {level}: {#Escape.Cells(here, 0)} cells, {#spots} places, {taken} ways of {#spots * 4}; {badTaken} and {badLeft}`
			)
			check(taken > 0, `no way for his light at level {level}`)
			check(badTaken == 0, `his light at level {level} leaves {badTaken} places to stand no way out`)
		end
	end
	process.exit(if failures == 0 then 0 else 1)
end

if IS_CHECK then
	local checks = require("./giant_checks")
	checks[data.Boss.Giant]({
		H = H,
		Check = function(isRight: boolean, words: string)
			check(isRight, words, true)
		end,
		Fight = fight,
		Players = players,
		NewPlayer = newPlayer,
		Told = told,
		Ground = ground,
		Heard = heard,
		Data = data,
		BossService = BossService,
		EnemiesService = EnemiesService,
		CharacterEntity = World,
		Components = Components,
		Tags = Tags,
		World = World,
		EnemyWorld = EnemyWorld,
		EBossMoves = EBossMoves,
		GiantCore = GiantCore,
		TimeCore = TimeCore,
		Hurt = hurt,
		Moves = moves,
		Clear = clear,
		Tally = function()
			return tally
		end,
		IsOnPlatforms = platforms ~= nil,
		-- (Kinds/Shattered's CAGELESS.)
		IsCageless = platforms ~= nil and platforms.Map == "SpiderCave" and data.Boss.Giant == "Core",
		Dps = DPS,
		Walls = function(): number
			return wallsUp
		end,
		Parts = parts,
	})
	printSpare()
	print(if failures == 0 then "ALL RIGHT" else `{failures} WRONG`)
	process.exit(if failures == 0 then 0 else 1)
end

-- What he costs the server, a frame at a time: the same fight three times over, so what the machine did meanwhile drops out.
if IS_COST then
	local common = DataCore.Enemies.Every[1]
	for _, enemy in DataCore.Enemies.Every do
		if not enemy.IsBoss and not enemy.IsProp and not enemy.Treasure and enemy.SpawnWeight > common.SpawnWeight then
			common = enemy
		end
	end
	local least: { number } = {}
	local whens: { string } = {}
	for i = 1, FIGHTS do
		local frames: { number } = {}
		for _ = 1, 3 do
			table.clear(costs)
			fight(SEED + i - 1, PLAYERS, 0, LASTS or 120, function(now)
				if now > 0 then return end
				local place = H.Random.new(i)
				for _ = 1, CROWD do
					local turn, out = place:NextNumber(0, 2 * math.pi), place:NextNumber(20, 90)
					EnemiesService.Spawn(common.Id, vector.create(math.sin(turn) * out, 0, math.cos(turn) * out))
				end
			end)
			for frame, cost in costs do
				frames[frame] = math.min(frames[frame] or math.huge, cost)
			end
		end
		for frame, cost in frames do
			table.insert(least, cost)
			table.insert(whens, string.format("%.2f ms at %.1f of %d", cost * 1000, frame * DT, i))
		end
	end
	local order = table.create(#least)
	local sum = 0
	for index, cost in least do
		order[index] = index
		sum += cost
	end
	table.sort(order, function(a, b)
		return least[a] > least[b]
	end)
	print(
		string.format(
			"%s, %d players, %d monsters: %.3f ms a frame, 1 in 100 over %.2f, worst %.2f (lune, native code)",
			NAME,
			PLAYERS,
			CROWD,
			sum / #least * 1000,
			least[order[#order // 100 + 1]] * 1000,
			least[order[1]] * 1000
		)
	)
	for index = 1, 6 do
		print("  " .. whens[order[index]])
	end
	process.exit(0)
end

local all: any =
	{ Hits = {}, Used = {}, Landed = {}, Laid = {}, Seconds = 0, Taken = 0, Burnt = 0, Downs = 0, Won = 0, Beaten = 0 }
for i = 1, FIGHTS do
	local dps = if LASTS then 0 else DPS
	-- The Core's floor is gone at four and a half minutes, and whoever has not won by then with it.
	local one = fight(SEED + i - 1, PLAYERS, dps, LASTS or if data.Boss.Giant == "Core" then 271 else 900)
	if not EnemyWorld:contains(one.Boss) then
		all.Won += 1
		if not one.Tally.IsLost then
			all.Beaten += 1
		end
	end
	all.Seconds += one.Seconds
	for _, name in { "Taken", "Burnt", "Downs" } do
		all[name] += one.Tally[name]
	end
	for _, name in { "Hits", "Used" } do
		for what, count in one.Tally[name] do
			all[name][what] = (all[name][what] or 0) + count
		end
	end
	for _, name in { "Landed", "Laid" } do
		table.move(one.Tally[name], 1, #one.Tally[name], #all[name] + 1, all[name])
	end
end
clear()
local minutes = all.Seconds / 60
print(`{NAME}, wave {WAVE}, {PLAYERS} {HOW}, {DPS} a second each, {FIGHTS} fights, {all.Won} won`)
print(`  beaten with somebody standing all the way: {all.Beaten}`)
print(string.format("  lasts %d:%02d on average", all.Seconds / FIGHTS // 60, all.Seconds / FIGHTS % 60))
print("  did: " .. listed(all.Used))
if data.Boss.Giant == "Crystal" then
	print(
		string.format(
			"  Drinks broken off: %d of %d, after %.1f s; fire no hand was in sight of: %.1f s a player a Drink",
			all.Used.Stagger or 0,
			all.Used.DrinkIn or 0,
			(told.DrankFor or 0) / math.max(all.Used.Stagger or 0, 1),
			(told.Blocked or 0) / PLAYERS / math.max(all.Used.DrinkIn or 0, 1)
		)
	)
end
print("  hit by: " .. listed(all.Hits))
if FIELD then
	print("  lava's by the flood's level, 0 up: " .. table.concat(told.BurntOn, ", "))
	print(string.format("  no way left to floor that stays: %.1f s", told.Lost))
	for where, seconds in told.LostAt do
		if seconds > 0.5 then print(string.format("    %s: %.1f s", where, seconds)) end
	end
end
print(
	string.format(
		"  a player a minute: %.0f%% of a full bar by blows, %.0f%% by lava, %.2f downs",
		all.Taken / minutes / PLAYERS,
		all.Burnt / minutes / PLAYERS,
		all.Downs / minutes / PLAYERS
	)
)
if BODIES > 0 then
	print(string.format("  the crowd of %d: %.0f%% of a full bar", BODIES, (told.CrowdHits or 0) / minutes / PLAYERS))
end
if platforms then
	print(`  left alone by a blow they had no way out of: {told.Spared or 0} times`)
	print(string.format("  in the lava %.1f s a player a minute", (told.InLava or 0) / minutes / PLAYERS))
	local wrong, missed = (told.Wrong or 0) / minutes / PLAYERS, (told.Missed or 0) / minutes / PLAYERS
	print(
		string.format(
			"  erred a player a minute: %.2f wrong ways, %.2f jumps missed of %.1f",
			wrong,
			missed,
			(told.Jumps or 0) / minutes / PLAYERS
		)
	)
end
print(
	string.format(
		"  nothing to dodge: %.0f%% of the fight, longest %.1f s (%s)",
		100 * quiet.Sum / all.Seconds,
		quiet.Longest,
		quiet.In
	)
)
print("  a blow where they stand: " .. stats(all.Landed))
print("  one laid at them:        " .. stats(all.Laid))
printSpare()
check(wallsUp == 0, "a wall is left standing")
print(if failures == 0 then "ALL RIGHT" else `{failures} WRONG`)
process.exit(if failures == 0 then 0 else 1)
