-- A whole boss fight played headless (Balance.md section 8): the game's own BossService, crystalRex, EnemyAttacksService,
-- flowfields and enemiesUpdate on flat open ground, against players who shoot, strafe, see each warning late and not
-- always well, and run, stop or jump out of it. Prints how long the fight lasts, the blows and the health a player takes,
-- by the move they came from, and how the moves were spread; and checks the Crystal T-Rex's order of events (each piece
-- of armor breaking once and in turn, nothing landing while he lies open, a blow through two lines, an ambush) and the Red
-- Queen's (`queen 1` to `5`: her eggs, her lanes, her fall, her webs hauled; with no room for a lane; let go in a show).
-- The time and the hits are for comparing two bosses under the same hands, not what a real squad takes.
-- Run from the repo root:
--   lune run tools/lune/bossfight.luau "$PWD" "<Boss Name>" [players] [fights] [pro|normal|noob|runner|blind]
--   for p in stops gate aim lure blows ambush late "order 1" "order 2" "order 3" "order 4"; do
--     sh -c "lune run tools/lune/bossfight.luau \"$PWD\" check $p" & done; wait
-- (no part: all of them in turn, over two minutes)
-- RECORD=<file.json> [QUARTER=1] [SEED=n] with "Red Queen" [players]: one of her shows written out for a film (record).
-- HP (100), and HEAL: health a second given back all fight, as kills of the crowd do (4: 2 kills a second at 2 each, the
-- most UpgradesCore.LIFESTEAL_KILLS lets through). DATA=<Enemy file name>=<file>[,...]: a copy of its data in its place;
-- REPLACE=<module path under ServerScriptService/Server>=<file>[,...]: the same for a server module.
-- `check aim` with a MAP too: what stands in the way is a map's.
-- `check lanes [places]` with a MAP: how often she finds a lane on it.
-- MAP=<a built map.rbxm> fights on its floors and among its walls (tools/maps/build.luau, pull.py).
-- WAVE (17) sets the wave its health and blows are scaled for, DPS a player's damage a second (run.luau's average hand
-- at that wave), LOG=1 prints every move told, SEED the first fight's dice. A guard's blows are its warnings alone.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local H = require("./harness")(process.args[1])
for path, file in string.gmatch(process.env.REPLACE or "", "([%w/]+)=([^,]+)") do
	H.Replace(`ServerScriptService/Server/{path}`, file)
end
for name, file in string.gmatch(process.env.DATA or "", "([%w]+)=([^,]+)") do
	H.Replace(`ReplicatedStorage/Data/Enemies/{name}`, file)
end
local Vector3 = roblox.Vector3

local BOSS = process.args[2] or "Broken T-Rex"
local PLAYERS = tonumber(process.args[3]) or 1
local FIGHTS = tonumber(process.args[4]) or 6
local WAVE = tonumber(process.env.WAVE) or 17
local DPS = tonumber(process.env.DPS) or 438
local SEED = tonumber(process.env.SEED) or 1
local IS_LOG = process.env.LOG == "1"
local DT = 1 / 30
local WALK, JUMP, GRAVITY = 22, 50, 196.2
-- A player wading in a web patch walks at this share of it (TimeController's WEB_SLOW).
local WEB_SLOW = 0.45
local HEALTH, REGEN, REGEN_DELAY, HURT_WINDOW = tonumber(process.env.HP) or 100, 5, 4, 0.35
local HEAL = tonumber(process.env.HEAL) or 0
local PING = 0.1
local MOST_SECONDS = 900
-- The field: flat floor this many cells of 2 studs across.
local CELLS = 130
-- Reaction (shortest, longest), how often a warning is seen this much late, how often a way out is picked badly and a
-- ring's jump missed, and how much of a player's fire lands: strafing, and running out of something.
local SKILLS = {
	pro = { React = { 0.2, 0.32 }, Lapse = 0.05, Late = 0.4, Bad = 0.03, Miss = 0.06, Fire = 0.85, Running = 0.5 },
	normal = { React = { 0.28, 0.5 }, Lapse = 0.18, Late = 0.6, Bad = 0.12, Miss = 0.2, Fire = 0.75, Running = 0.3 },
	noob = { React = { 0.4, 0.75 }, Lapse = 0.35, Late = 0.9, Bad = 0.25, Miss = 0.4, Fire = 0.6, Running = 0.15 },
}
-- Never look at a warning (a tester, 2026-12-25): `blind` strafes as the rest do, `runner` runs round the boss.
SKILLS.blind = { React = { 1e6, 1e6 }, Lapse = 0, Late = 0, Bad = 0, Miss = 1, Fire = 0.75, Running = 0.75 }
SKILLS.runner = table.clone(SKILLS.blind)
SKILLS.runner.IsRunner = true
local skill = SKILLS[process.args[5] or "normal"]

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

local told: { [string]: any } = {}
local function newDomain(name: string)
	return setmetatable({}, {
		__index = function(_, event: string)
			local function fire(...)
				if told.Heard then told.Heard(name, event, ...) end
				if name == "Enemies" and event == "Telegraph" then told.Telegraph(...) end
				if name == "Enemies" and event == "TelegraphEnded" then told.Ended(...) end
				if name == "Bosses" and event == "Move" then told.Move(...) end
			end
			local function fireOne(player, ...)
				if told.HeardByOne then told.HeardByOne(player, name, event, ...) end
				if name == "Bosses" and event == "Move" and told.MoveToOne then told.MoveToOne(...) end
			end
			return { FireAll = fire, Fire = fireOne, FireList = function() end, On = function() end }
		end,
	})
end
-- What stands in the air: nothing over open ground, a map's own boxes on one (MAP), a sample a stud.
local solidAt: ((x: number, z: number) -> { any })? = nil
H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function(from: any, way: any): (any, number)
	local length = vector.magnitude(way)
	if not solidAt or process.env.NOAIR then return nil, length end
	for along = 0, length do
		local at = from + way * (along / length)
		for _, solid in solidAt(at.x, at.z) do
			-- Unseen walls and caps are passed through, as the game's sightCast does.
			local folder = string.match(solid.Name, "^[^/]+")
			if folder == "Blockers" or folder == "Caps" then continue end
			if solid.Bottom < at.y and solid.Top > at.y then return solid, along end
		end
	end
	return nil, length
end)
local domains = {}
H.Stub("ServerScriptService/GlobalServer/Network", {
	Server = setmetatable({}, {
		__index = function(_, name: string)
			domains[name] = domains[name] or newDomain(name)
			return domains[name]
		end,
	}),
})

-- What is cut into slices by the real clock (the Red Queen's search for her lanes) is done at once here, so a seed plays
-- the same fight each time.
H.Os = setmetatable({
	clock = function(): number
		return 0
	end,
}, { __index = os })

local jecs = H.require("ReplicatedStorage/Packages/jecs")
local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local BossesCore = H.require("ReplicatedStorage/Shared/Core/BossesCore")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local TelegraphCore = H.require("ReplicatedStorage/Shared/Core/TelegraphCore")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local EBossMoves = H.require("ReplicatedStorage/Types/Enums/EBossMoves")
local ETelegraphs = H.require("ReplicatedStorage/Types/Enums/ETelegraphs")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
-- Its slices go by the real clock: the fields are flooded here instead (stepCrowd).
table.remove(H.Heartbeats)
local moveNames = {}
for name, value in EBossMoves do
	moveNames[value] = name
end

-- A built map's own floors in place of the open ground: whoever fights there starts on one of these nodes.
local starts: { number } = {}
if process.env.MAP then
	local floorsOf = require("../maps/floors")
	local floors = floorsOf.Of(H, floorsOf.Read(process.env.MAP))
	ArenaCore.Nav = floors.Nav
	solidAt = floors.SolidAt
	for x = -80, 80, 16 do
		for z = -80, 80, 16 do
			if #starts > 4000 or ArenaCore.NodeAt(floors.Nav, x, 1e3, z, 0) == ArenaCore.NO_NODE then continue end
			table.clear(starts)
			for node in floors.WalkedFrom(x, z) do
				table.insert(starts, node)
			end
		end
	end
	table.sort(starts)
	NavService.Reset()
else
	local floors = table.create(CELLS * CELLS)
	for i = 1, CELLS * CELLS do
		floors[i] = { 0 }
	end
	local origin = -(CELLS - 1)
	ArenaCore.Nav = ArenaCore.Build(CELLS, CELLS, 2, origin, origin, floors)
	NavService.Reset()
end
local nav = ArenaCore.Nav
local EDGE = CELLS - 6

-- ============================== The services stood in for ==============================

type TPlayer = {
	Id: number,
	Entity: any,
	Object: any,
	Root: any,
	Feet: vector,
	Rise: number,
	JumpedAt: number,
	Velocity: vector,
	Health: number,
	HurtAt: number,
	HurtUntil: number,
	HurtBlow: number,
	Way: vector,
	WayUntil: number,
	OutUntil: number,
	Hold: number,
	Seen: { [number]: any },
	-- Dragged in by the Red Queen's webs: from where to where, since when, and for how long.
	Drag: any,
	Hits: number,
	Taken: number,
	Downs: number,
	By: { [string]: number },
}
local players: { TPlayer } = {}
local playerOf: { [any]: TPlayer } = {}
local currentMove = "?"

local CharacterService: any = { OnCharacterDied = signal(), OnStruck = signal() }
function CharacterService.Damage(entity: any, amount: number, source: any)
	local player = playerOf[entity]
	local now = TimeCore.GameClock
	local isInWindow = now < player.HurtUntil
	local taken = if isInWindow then player.HurtBlow else 0
	if amount <= taken then return end
	if not isInWindow then player.HurtUntil = now + HURT_WINDOW end
	player.HurtBlow = amount
	player.HurtAt = now
	if not isInWindow then
		player.Hits += 1
	end
	player.Taken += amount - taken
	player.Health -= amount - taken
	local isGuard = source ~= nil and EnemyWorld:contains(source) and not EnemyWorld:has(source, Tags.Boss)
	local name = if isGuard then "guards" else told.Blame(player, amount)
	player.By[name] = (player.By[name] or 0) + 1
	if told.Hurt then told.Hurt(player, amount) end
	if player.Health > 0 then return end
	-- Up again at once, full: the count is what is wanted, not a wipe.
	player.Downs += 1
	player.Health = HEALTH
end

local EnemiesService: any = {
	OnEnemyRemoving = signal(),
	OnShownLate = signal(),
	OnEnemyDied = signal(),
	OnEnemyKilled = signal(),
}
local states, damageBy = {}, {}
local nextId = 100
local hash = EnemiesCore.EnemiesSpatialHash
function EnemiesService.Spawn(id: number, at: vector, healthScale: number?, damageScale: number?)
	local data = DataCore.Enemies.ById[id]
	nextId += 1
	local size = data.CollisionSize
	local half = vector.create(size.X / 2, size.Y / 2, size.Z / 2)
	local health = data.BaseMaxHealth * (healthScale or 1)
	local body = EnemyWorld:entity()
	jecs.bulk_insert(EnemyWorld, body, {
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
		Components.MaxHealth,
		Components.CurrentHealth,
		Tags.Enemy,
	}, {
		at,
		vector.zero,
		vector.zero,
		math.max(size.X, size.Z),
		half,
		data.Mass,
		0,
		1,
		0,
		data.BaseMovementSpeed,
		0,
		nextId,
		data,
		data.BaseDamage * (damageScale or 1),
		health,
		health,
	})
	if data.IsBoss then EnemyWorld:add(body, Tags.Boss) end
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
function EnemiesService.Kill(_, body: any)
	EnemiesService.Remove(body)
end
function EnemiesService.CountOf(): number
	return 0
end
function EnemiesService.SetState(body: any, state: number)
	states[body] = state
end
function EnemiesService.GetState(body: any): number
	return states[body] or 0
end
function EnemiesService.ShowBodyToEveryone() end
function EnemiesService.SignalAttackStarted() end
function EnemiesService.Heal() end
function EnemiesService.AmbushDamage(body: any)
	return damageBy[body] or {}
end
-- A player's fire on `body`: true once it has fallen (an ambushing boss never does).
local function shoot(body: any, amount: number): boolean
	if EnemyWorld:has(body, Components.Immunity) or EnemyWorld:has(body, Tags.Submerged) then return false end
	if EnemyWorld:has(body, Tags.Shielded) then return false end
	-- As EnemiesService.Damage has it: no blow goes past a phase still to come.
	local health = EnemyWorld:get(body, Components.CurrentHealth)
	local stop = EnemyWorld:get(body, Components.HealthStop)
	local left = health - (if stop then math.min(amount, math.max(health - stop, 0)) else amount)
	if left <= 0 and EnemyWorld:has(body, Tags.Ambush) then left = 1 end
	if left <= 0 then
		EnemiesService.Remove(body)
		return true
	end
	EnemyWorld:set(body, Components.CurrentHealth, left)
	return false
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
local ways: { [any]: number } = {}
H.Stub(services .. "EnemyMovementService", {
	TakeWay = function(body: any): number?
		local way = ways[body]
		ways[body] = nil
		return way
	end,
	-- One decoy at a time, where a check stands it (checkLure).
	LureReaching = function(at: vector): (number?, vector?)
		local lure = told.Lure
		if not lure or vector.magnitude((lure.Feet - at) * vector.create(1, 0, 1)) > lure.Reach then return nil, nil end
		return lure.Id, lure.Feet
	end,
	HasLure = function(id: number): boolean
		return told.Lure ~= nil and told.Lure.Id == id
	end,
	CrushLure = function()
		told.IsCrushed = true
	end,
	SetVeer = function() end,
	SetFocus = function() end,
	AheadOf = function(id: number, feet: vector, seconds: number): vector
		return told.AheadOf(id, feet, seconds)
	end,
})
-- The game's feet are this far over the floor on an R6 body (its HipHeight is 0): HIPS=2 for a fight as it is there.
local HIPS = tonumber(process.env.HIPS) or 0
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterFeet", function(root: any): vector
	return root.Feet() + vector.create(0, HIPS, 0)
end)
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getPlayerFromCharacterEntity", function(entity: any)
	return playerOf[entity] and playerOf[entity].Object
end)
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterEntityFromPlayer", function() end)

local EnemyAttacksService = H.require(services .. "EnemyAttacksService")
local BossService = H.require(services .. "BossService")
local enemiesUpdate = H.require("ServerScriptService/Server/Utils/enemiesUpdate")
local crowdTactics = H.require("ServerScriptService/Server/Utils/crowdTactics")

-- ============================== The crowd's tick ==============================

local bodies =
	EnemyWorld:query(Components.Position, Components.CurrentHealth, Components.Data):with(Tags.Enemy):cached()
local immune = EnemyWorld:query(Components.Immunity):cached()
local walkers = EnemyWorld:query(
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
	:without(Tags.Submerged)
	:cached()
local tick: any = {
	Dt = 0.1,
	CharacterFeet = {},
	CharacterRuns = {},
	CharacterTurns = {},
	Tactics = crowdTactics.Normal,
	Lures = {},
	Focuses = {},
	Veers = {},
	Ways = ways,
	Locks = {},
	Goals = {},
	Floors = {},
	BarricadeIds = {},
	BarricadeCenters = {},
	BarricadeHalves = {},
	BarricadeCount = 0,
	Warnings = EnemyAttacksService.GetWarnings(),
	OutIds = {},
	OutPositions = {},
	OutYaws = {},
	OutViews = {},
	OutEveryTick = {},
	MayStart = function()
		return true
	end,
	OnAttackStarted = function(body: any, index: number, attack: any, center: vector)
		if EnemyWorld:contains(body) then EnemyAttacksService.Start(body, index, attack, center) end
	end,
	OnSwingLanded = function() end,
	OnFellOut = function() end,
}
-- EnemyMovementService's RUN_SMOOTHING over a tick of 0.1 s.
local RUN_BLEND = 1 - math.exp(-0.1 / 0.35)
local runAhead = H.require("ServerScriptService/Server/Utils/runAhead")
told.AheadOf = function(id: number, feet: vector, seconds: number): vector
	local run = tick.CharacterRuns[id]
	return if run then runAhead.Of(feet, run, tick.CharacterTurns[id] or 0, seconds) else feet
end
local since, ticks = 0, 0
local function stepCrowd()
	since += DT
	if since < 0.1 - 1e-6 then return end
	since = 0
	ticks += 1
	for _, player in players do
		tick.CharacterFeet[player.Id] = player.Feet
		-- As the crowd reads a run (EnemyMovementService's gatherTargets).
		local runLast = tick.CharacterRuns[player.Id]
		local run = if runLast then runLast + (player.Velocity - runLast) * RUN_BLEND else player.Velocity
		local turnNow = 0
		if runLast and vector.magnitude(runLast) >= 4 and vector.magnitude(run) >= 4 then
			local turned = math.atan2(run.x, run.z) - math.atan2(runLast.x, runLast.z)
			turnNow = ((turned + math.pi) % (2 * math.pi) - math.pi) / 0.1
		end
		local turnLast = tick.CharacterTurns[player.Id] or 0
		tick.CharacterRuns[player.Id] = run
		tick.CharacterTurns[player.Id] = turnLast + (turnNow - turnLast) * RUN_BLEND
		local feet = player.Feet
		NavService.SetCharacterNode(player.Id, ArenaCore.NodeAt(nav, feet.x, feet.y, feet.z, 0.75))
		local field = NavService.CharacterFields[player.Id]
		if field and (ticks + player.Id) % 5 == 0 then NavService.Flood(nav, field) end
	end
	enemiesUpdate(walkers, tick, {})
end

-- ============================== The players ==============================

local rng
local function between(range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

local function newPlayer(id: number, at: vector): TPlayer
	local player: any = {
		Id = id,
		Object = { Name = `P{id}`, UserId = id, Parent = true },
		Feet = at,
		Rise = 0,
		JumpedAt = -10,
		Velocity = vector.zero,
		Health = HEALTH,
		HurtAt = -10,
		HurtUntil = 0,
		HurtBlow = 0,
		Way = vector.create(1, 0, 0),
		WayUntil = 0,
		OutUntil = 0,
		Hold = 25,
		Seen = {},
		Hits = 0,
		Taken = 0,
		Downs = 0,
		By = {},
	}
	player.Root = setmetatable({
		Feet = function()
			return player.Feet + vector.create(0, player.Rise, 0)
		end,
	}, {
		__index = function(_, key: string)
			if key == "Position" then
				return Vector3.new(player.Feet.x, player.Feet.y + player.Rise + 3, player.Feet.z)
			elseif key == "AssemblyLinearVelocity" then
				return { X = player.Velocity.x, Y = 0, Z = player.Velocity.z }
			elseif key == "CFrame" then
				return { LookVector = Vector3.new(0, 0, -1) }
			end
			return nil
		end,
	})
	local entity = World:entity()
	World:set(entity, Components.HumanoidRootPart, player.Root)
	World:set(entity, Components.Humanoid, { HipHeight = 2 })
	World:set(entity, Components.InstanceId, id)
	World:add(entity, Tags.Character)
	World:add(entity, Tags.Alive)
	player.Entity = entity
	playerOf[entity] = player
	return player
end

-- What is on the floor, as a client is told: each warning, and each Row while it stands.
type TShown = {
	Id: number,
	Kind: number,
	Center: vector,
	Yaw: number,
	Size: number,
	Width: number,
	Speed: number,
	ShownAt: number,
	-- When to be out of it by, and when it is gone.
	LandsAt: number,
	EndsAt: number,
	From: string,
	IsRow: boolean?,
	IsPassed: boolean?,
	-- A blow that runs down its line from LandsAt on, this fast.
	Front: number?,
}
local shown: { [number]: TShown } = {}
-- The web patches lying on the floor.
type TPatch = { Center: vector, Radius: number, From: number, Until: number }
local patches: { TPatch } = {}
local rowId = -1

local function isIn(one: TShown, at: vector, margin: number): boolean
	local x, z = TelegraphCore.ToLocal(one.Center, one.Yaw, at)
	return TelegraphCore.Distance(one.Kind, one.Size, one.Width, x, z) <= margin
end

local WAYS = {}
for i = 1, 16 do
	local angle = i / 16 * 2 * math.pi
	WAYS[i] = vector.create(math.sin(angle), 0, math.cos(angle))
end

-- The floor a player at height `y` steps onto at (x, z), nil for a wall or a drop.
local function floorUnder(x: number, z: number, y: number): number?
	local cx, cz = ArenaCore.CellOf(nav, x, z)
	local node = ArenaCore.StepTarget(nav, cx, cz, y)
	return if node == ArenaCore.NO_NODE then nil else ArenaCore.NodeHeight(nav, node)
end

-- How badly running along `way` from now on goes with what they have seen: a second of cost for each warning they would
-- stand in as it lands.
local function costOf(player: TPlayer, way: vector, now: number): number
	local cost = 0
	for id, one in player.Seen do
		if one.At > now then continue end
		local warning = shown[id]
		if not warning or warning.Kind == ETelegraphs.Ring then continue end
		local left = math.max(warning.LandsAt - now, 0)
		if warning.Front then
			-- As it gets to where they would be by then; behind it is over.
			local _, along = TelegraphCore.ToLocal(warning.Center, warning.Yaw, player.Feet + way * (WALK * left))
			left = warning.LandsAt + math.max(along, 0) / warning.Front - now
			if left < 0 then continue end
		end
		if warning.IsRow then
			for _, ahead in { 0.15, 0.4 } do
				if isIn(warning, player.Feet + way * (WALK * ahead), 0.5) then
					cost += 0.5
				end
			end
			continue
		end
		if isIn(warning, player.Feet + way * (WALK * left), 0.7) then
			cost += 1
		end
	end
	local out = player.Feet + way * (WALK * (if #starts > 0 then 0.25 else 0.6))
	if #starts > 0 then
		if not floorUnder(out.x, out.z, player.Feet.y) then
			cost += 3
		end
	elseif math.abs(out.x) > EDGE or math.abs(out.z) > EDGE then
		cost += 3
	end
	return cost
end

-- The share of their speed a player at `at` walks at.
local function paceAt(at: vector, now: number): number
	for i = #patches, 1, -1 do
		local patch = patches[i]
		if now >= patch.Until then
			table.remove(patches, i)
		elseif now >= patch.From and vector.magnitude(at - patch.Center) <= patch.Radius then
			return WEB_SLOW
		end
	end
	return 1
end

-- A frame of a drag (EBossMoves.Hauled): their own client walks them in, and they go nowhere else meanwhile.
local function stepDrag(player: TPlayer, now: number): boolean
	local drag = player.Drag
	if not drag then return false end
	local share = (now - drag.At) / drag.Seconds
	local at = drag.From + (drag.To - drag.From) * BossesCore.DragShare(math.min(share, 1))
	player.Velocity = vector.zero
	player.Rise = 0
	player.Feet = vector.create(at.x, floorUnder(at.x, at.z, player.Feet.y) or player.Feet.y, at.z)
	if share >= 1 then player.Drag = nil end
	return true
end

local function stepPlayer(player: TPlayer, now: number, boss: any)
	-- Each new warning is seen once their reaction and the wire's delay are over.
	for id, warning in shown do
		if player.Seen[id] then continue end
		local late = between(skill.React) + PING + (if rng:NextNumber() < skill.Lapse then skill.Late else 0)
		player.Seen[id] = { At = warning.ShownAt + late, IsMissed = rng:NextNumber() < skill.Miss }
	end
	for id in player.Seen do
		if not shown[id] then player.Seen[id] = nil end
	end

	local at = if boss then EnemyWorld:get(boss, Components.Position) else vector.zero
	local toBoss = vector.create(at.x - player.Feet.x, 0, at.z - player.Feet.z)
	-- He may have come up right on them.
	if vector.magnitude(toBoss) < 0.1 then toBoss = vector.create(0.1, 0, 0) end
	local distance = vector.magnitude(toBoss)
	if now >= player.WayUntil and now >= player.OutUntil then
		-- Round him at a distance of their own, one way then the other, now and then standing to shoot.
		player.WayUntil = now + (if skill.IsRunner then 0.2 else rng:NextNumber(0.8, 2.4))
		if rng:NextNumber() < (if skill.IsRunner then 0.03 else 0.3) then player.Hold = rng:NextNumber(14, 42) end
		local inward = toBoss / distance
		-- A runner goes on the same way round for some 8 s.
		if rng:NextNumber() < (if skill.IsRunner then 0.025 else 0.5) then player.Side = -(player.Side or 1) end
		local side = vector.create(inward.z, 0, -inward.x) * (player.Side or 1)
		local pull = math.clamp((distance - player.Hold) / 12, -1, 1)
		player.Way = if not skill.IsRunner
				and rng:NextNumber() < 0.2
				and math.abs(pull) < 0.5
			then vector.zero
			else vector.normalize(side * (1.1 - math.abs(pull)) + inward * pull)
	end

	if stepDrag(player, now) then
		player.WayUntil, player.OutUntil = now, now
		return
	end
	local cost = costOf(player, player.Way, now)
	if cost > 0 then
		local best, bestCost, bestTurn = player.Way, cost, math.huge
		if rng:NextNumber() < skill.Bad * DT * 8 then
			best = WAYS[rng:NextInteger(1, #WAYS)]
		else
			for _, way in WAYS do
				local other = costOf(player, way, now)
				local turn = -vector.dot(way, player.Way)
				if other > bestCost or (other == bestCost and turn >= bestTurn) then continue end
				best, bestCost, bestTurn = way, other, turn
			end
			if costOf(player, vector.zero, now) < bestCost then best = vector.zero end
		end
		player.Way = best
		player.OutUntil = now + 0.35
		player.WayUntil = player.OutUntil
	end

	-- A ring is jumped as it gets there.
	for id, seen in player.Seen do
		local ring = shown[id]
		if not ring or ring.Kind ~= ETelegraphs.Ring or seen.IsMissed or seen.At > now then continue end
		local offset = vector.create(player.Feet.x - ring.Center.x, 0, player.Feet.z - ring.Center.z)
		local away = vector.magnitude(offset)
		-- Running with it, it gains on them slowly.
		local outward = if away > 1e-3 then vector.dot(player.Velocity, offset) / away else 0
		local gone = math.max(now - ring.LandsAt, 0) * ring.Speed
		local reaches = math.max(now, ring.LandsAt) + (away - gone) / math.max(ring.Speed - outward, 1)
		if away > ring.Size + 4 or reaches - now > 0.16 or reaches < now then continue end
		if now - player.JumpedAt > 0.55 then player.JumpedAt = now end
	end
	local airborne = now - player.JumpedAt
	player.Rise = math.max(JUMP * airborne - GRAVITY / 2 * airborne * airborne, 0)

	player.Velocity = player.Way * (WALK * paceAt(player.Feet, now))
	local to = player.Feet + player.Velocity * DT
	if #starts == 0 then
		player.Feet = vector.create(math.clamp(to.x, -EDGE, EDGE), 0, math.clamp(to.z, -EDGE, EDGE))
	else
		-- Along a wall rather than into it.
		local from = player.Feet
		for _, spot in { to, vector.create(to.x, 0, from.z), vector.create(from.x, 0, to.z) } do
			local y = floorUnder(spot.x, spot.z, from.y)
			if not y then continue end
			player.Feet = vector.create(spot.x, y, spot.z)
			break
		end
		if player.Feet == from then player.WayUntil = math.min(player.WayUntil, now + 0.1) end
	end
	if player.Health > 0 then player.Health = math.min(player.Health + HEAL * DT, HEALTH) end
	if player.Health < HEALTH and now - player.HurtAt > REGEN_DELAY then
		player.Health = math.min(player.Health + REGEN * DT, HEALTH)
	end
end

-- ============================== A fight ==============================

type TOptions = {
	-- Called every step, for a check's own hand on it; true ends the fight.
	Step: ((now: number, boss: any) -> boolean?)?,
	OnMove: ((now: number, move: number, index: number, from: vector, to: vector, value: number, tempo: number) -> ())?,
	Dps: number?,
	IsStill: boolean?,
}

local data
for _, enemy in DataCore.Enemies.Every do
	if enemy.Name == (if BOSS == "check" then "Crystal T-Rex" else BOSS) then data = enemy end
end
assert(data and data.Boss, "no boss named " .. BOSS)

local function clear()
	local all = {}
	for body in bodies do
		table.insert(all, body)
	end
	for _, body in all do
		EnemiesService.Remove(body)
	end
	EnemyAttacksService.Reset()
	for _, player in players do
		playerOf[player.Entity] = nil
		NavService.RemoveCharacter(player.Id)
		World:delete(player.Entity)
	end
	table.clear(players)
	table.clear(shown)
	table.clear(patches)
	table.clear(tick.CharacterFeet)
	table.clear(tick.CharacterRuns)
	table.clear(tick.CharacterTurns)
	table.clear(ways)
end

-- One step of everything.
local function step(boss: any, dps: number, isStill: boolean?)
	local now = TimeCore.EnemyClock
	for id, one in shown do
		if now >= one.EndsAt then shown[id] = nil end
	end
	for _, player in players do
		if not isStill then stepPlayer(player, now, boss) end
	end
	stepCrowd()
	for body, left in immune do
		if left > 1e6 then continue end
		if left <= DT then
			EnemyWorld:remove(body, Components.Immunity)
		else
			EnemyWorld:set(body, Components.Immunity, left - DT)
		end
	end
	H.step(DT)

	-- Guards first: the shield takes everything else.
	for _, player in players do
		local target: any = boss
		if boss and EnemyWorld:contains(boss) and EnemyWorld:has(boss, Tags.Shielded) then
			local nearest = math.huge
			for body, position in bodies do
				if body == boss then continue end
				local away = vector.magnitude(position - player.Feet)
				if away < nearest then
					target, nearest = body, away
				end
			end
		end
		if not target or not EnemyWorld:contains(target) then continue end
		local fire = if TimeCore.EnemyClock < player.OutUntil then skill.Running else skill.Fire
		shoot(target, dps * fire * DT)
	end
end

told.Ended = function(id: number)
	shown[id] = nil
end

local used: { [string]: number } = {}
-- The fight's own listener (TOptions.OnMove), kept in a table: Selene counts a local's arguments by its last value.
local heard: { OnMove: any } = { OnMove = nil }
told.Move = function(_, move: number, index: number, from: vector, to: vector, value: number, tempo: number)
	local now = TimeCore.EnemyClock
	local attack = data.Attacks[index]
	if move == EBossMoves.Attack or move == EBossMoves.ChargeTurn and currentMove ~= "ChargeWindup" then
		currentMove = attack and attack.AnimationName or "?"
	end
	if move == EBossMoves.EggBurst then
		currentMove = "EggBurst"
		used.EggBurst = (used.EggBurst or 0) + 1
	end
	if move == EBossMoves.Attack then used[currentMove] = (used[currentMove] or 0) + 1 end
	if move == EBossMoves.Spine and attack and attack.PatchRadius then
		local lands = now + value
		local untilAt = lands + attack.PatchSeconds * tempo
		table.insert(patches, { Center = to, Radius = attack.PatchRadius, From = lands, Until = untilAt })
	elseif move == EBossMoves.Hauled and index == 0 then
		for i, patch in patches do
			if vector.magnitude(patch.Center - from) > 0.1 then continue end
			table.remove(patches, i)
			break
		end
	elseif move == EBossMoves.Hauled then
		for _, player in players do
			if player.Id == tempo then player.Drag = { From = from, To = to, At = now, Seconds = value } end
		end
	end
	if move == EBossMoves.Row then
		rowId -= 1
		local along = vector.create(to.x - from.x, 0, to.z - from.z)
		shown[rowId] = {
			Id = rowId,
			Kind = ETelegraphs.Line,
			Center = from,
			Yaw = math.atan2(along.x, along.z),
			Size = vector.magnitude(along),
			Width = 3.2,
			Speed = 0,
			ShownAt = now,
			LandsAt = now,
			EndsAt = now + value + tempo,
			From = "rows",
			IsRow = true,
		}
	end
	if IS_LOG then
		print(
			string.format(
				"  %6.2f %-11s %-13s (%5.1f %5.1f) -> (%5.1f %5.1f) %6.2f %5.2f",
				now,
				moveNames[move],
				attack and attack.AnimationName or tostring(index),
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

-- How wide the lines are that a body runs down itself: the warning says no more of what it is.
local CHARGES: { [number]: boolean } = {}
for _, attack in data.Attacks do
	if attack.Kind == "Charge" then CHARGES[attack.Width or 4] = true end
end
told.Telegraph = function(id, kind, center, yaw, size, width, delay, speed, isBoss)
	local now = TimeCore.EnemyClock
	-- A charge's line stays on the floor as he goes by: out of it by its start.
	local runs = kind == ETelegraphs.Line and isBoss and speed == 0 and CHARGES[width] == true
	local front = if kind == ETelegraphs.Line and speed > 0 then speed else nil
	shown[id] = {
		Id = id,
		Kind = kind,
		Center = center,
		Yaw = yaw,
		Size = size,
		Width = width,
		Speed = speed,
		ShownAt = now,
		LandsAt = now + (if runs then math.min(delay, 1.2) else delay),
		EndsAt = now + delay + (if kind == ETelegraphs.Ring or front then size / math.max(speed, 1) else 0.05),
		From = if isBoss then currentMove else "guards",
		IsPassed = runs,
		Front = front,
	}
end
-- What a blow came from: the warning they stand in that is landing now (a ring's front on them, what crosses a cone or a
-- line), else the crystals they stand in.
function told.Blame(player: TPlayer): string
	local now = TimeCore.EnemyClock
	local best, bestOff = nil, math.huge
	for _, one in shown do
		local off = math.abs(one.EndsAt - 0.05 - now)
		if one.Kind == ETelegraphs.Ring then
			local away = vector.magnitude(vector.create(player.Feet.x - one.Center.x, 0, player.Feet.z - one.Center.z))
			off = math.abs(one.LandsAt + away / one.Speed - now)
			if away > one.Size + 3 then continue end
		elseif one.Front then
			local _, along = TelegraphCore.ToLocal(one.Center, one.Yaw, player.Feet)
			off = math.abs(one.LandsAt + along / one.Front - now)
			if not isIn(one, player.Feet, 1) then continue end
		elseif not isIn(one, player.Feet, 1) then
			continue
		elseif one.IsRow then
			off = 0.3
		elseif one.IsPassed then
			off = 0.2
		end
		if off < bestOff then
			best, bestOff = one, off
		end
	end
	if not best then return "?" end
	return best.From .. (if best.Kind == ETelegraphs.Ring then " ring" else "")
end

-- The enemy clock the fight going on began at.
local startedAt = 0
local function fight(seed: number, count: number, options: TOptions): any
	clear()
	rng = H.Random.new(seed * 7919 + 17)
	math.randomseed(seed)
	table.clear(used)
	currentMove = "?"
	heard.OnMove = options.OnMove
	local bossAt = vector.zero
	local function someFloor(near: vector?, far: number): vector
		while true do
			local node = starts[rng:NextInteger(1, #starts)]
			local x, z = ArenaCore.NodeXZ(nav, node)
			local at = vector.create(x, ArenaCore.NodeHeight(nav, node), z)
			if not near or vector.magnitude(at - near) < far then return at end
		end
	end
	if #starts > 0 then bossAt = someFloor(nil, 0) end
	for i = 1, count do
		local angle = i / count * 2 * math.pi
		local at = vector.create(math.sin(angle) * 45, 0, math.cos(angle) * 45)
		table.insert(players, newPlayer(i, if #starts > 0 then someFloor(bossAt, 60) else at))
	end
	local _, damageScale = RoundCore.GetScales(WAVE)
	local healthScale = RoundCore.GetBossHealthScale(WAVE, count)
	local _, boss = EnemiesService.Spawn(data.Id, bossAt, healthScale, damageScale)
	local summonScale = RoundCore.GetSummonHealthScale(WAVE, count)
	EnemyWorld:set(boss, Components.SummonScale, summonScale)
	local from = TimeCore.EnemyClock
	startedAt = from
	local busyFor = {}
	while EnemyWorld:contains(boss) and TimeCore.EnemyClock - from < MOST_SECONDS do
		if options.Step and options.Step(TimeCore.EnemyClock - from, boss) then break end
		step(boss, options.Dps or DPS, options.IsStill)
	end
	return { Seconds = TimeCore.EnemyClock - from, Boss = boss, Busy = busyFor }
end

-- One of the Red Queen's shows written out for a film (RECORD=<file.json>): from a second before her eggs burst until she
-- is up again. Times are seconds from the start of the file, places { x, y, z }. Moves are Bosses.Move's own words in
-- order; a warning's `Ended` is when its client is told so and `Lands` when it was to, so one taken back ends before it.
local function record(path: string, seed: number, count: number)
	for _, enemy in DataCore.Enemies.Every do
		if enemy.Name == "Red Queen" then data = enemy end
	end
	local quarter = tonumber(process.env.QUARTER) or 1
	local spot = function(at: vector): { number }
		return { math.round(at.x * 1000) / 1000, math.round(at.y * 1000) / 1000, math.round(at.z * 1000) / 1000 }
	end
	local out: any = {
		Boss = data.Name,
		Quarter = quarter,
		Seed = seed,
		Map = process.env.MAP or "flat",
		Queen = {},
		Moves = {},
		Shields = {},
		Warnings = {},
		Players = {},
		Young = {},
	}
	local warnings, young = {}, {}
	local fromAt, burstAt, endsAt, bossId, nextAt = nil, nil, math.huge, 0, 0
	-- What came in the second before her eggs burst is kept too, by the clock, until it is known when that was.
	local early = {}
	told.Heard = function(domain: string, event: string, ...)
		local args = { ... }
		if domain == "Bosses" and event == "Move" and args[1] == bossId then
			local move = { Clock = TimeCore.EnemyClock, Move = moveNames[args[2]], Index = args[3] }
			move.From, move.To, move.Value, move.Tempo = spot(args[4]), spot(args[5]), args[6], args[7]
			table.insert(early, { List = out.Moves, One = move })
			if args[2] == EBossMoves.EggBurst and args[3] == quarter then
				burstAt, fromAt = TimeCore.EnemyClock, TimeCore.EnemyClock - 1
			elseif args[2] == EBossMoves.SwingFall and burstAt then
				endsAt = TimeCore.EnemyClock + args[6] + args[7] + data.Boss.Swings.GetUp
			elseif args[2] == EBossMoves.EggThrown and burstAt then
				young[args[7]] = { Id = args[7], Egg = args[3], Samples = {} }
				table.insert(out.Young, young[args[7]])
			end
		elseif domain == "Bosses" and event == "Shield" and args[1] == bossId then
			local shield = { Clock = TimeCore.EnemyClock, Guards = args[2], Total = args[3] }
			table.insert(early, { List = out.Shields, One = shield })
		elseif domain == "Enemies" and event == "Telegraph" then
			local warning: any = {
				Clock = TimeCore.EnemyClock,
				Id = args[1],
				Kind = if args[2] == ETelegraphs.Line
					then "Line"
					elseif args[2] == ETelegraphs.Cone then "Cone"
					elseif args[2] == ETelegraphs.Ring then "Ring"
					else "Circle",
				Center = spot(args[3]),
				Yaw = args[4],
				Size = args[5],
				Width = args[6],
				Lands = args[7],
				Speed = args[8],
				IsBoss = args[9],
			}
			warnings[args[1]] = warning
			table.insert(early, { List = out.Warnings, One = warning })
		elseif domain == "Enemies" and event == "TelegraphEnded" and warnings[args[1]] then
			warnings[args[1]].EndedClock = TimeCore.EnemyClock
			warnings[args[1]] = nil
		end
	end
	local rows = {}
	told.HeardByOne = function(object: any, domain: string, event: string, velocity: any)
		if domain ~= "Bosses" or event ~= "Knocked" then return end
		local row = rows[object.UserId]
		table.insert(row.Knocks, { Clock = TimeCore.EnemyClock, Velocity = spot(velocity) })
	end
	local hurt = {}
	told.Hurt = function(player: TPlayer, amount: number)
		table.insert(hurt, { Player = player.Id, Clock = TimeCore.EnemyClock, Amount = amount, Downs = player.Downs })
	end

	fight(seed, count, {
		Step = function(_, boss: any)
			local now = TimeCore.EnemyClock
			bossId = EnemyWorld:get(boss, Components.InstanceId)
			if now >= endsAt then return true end
			if now < nextAt - 1e-6 then return false end
			nextAt = now + 0.1
			local queen = { Clock = now, At = spot(EnemyWorld:get(boss, Components.Position)) }
			queen.Yaw = EnemyWorld:get(boss, Components.Yaw)
			table.insert(early, { List = out.Queen, One = queen })
			for _, player in players do
				local row = rows[player.Id]
				if not row then
					row = { Id = player.Id, Samples = {}, Knocks = {}, Hurt = {} }
					rows[player.Id] = row
					table.insert(out.Players, row)
				end
				local sample = { Clock = now, At = spot(player.Feet + vector.create(0, player.Rise, 0)) }
				sample.Health = player.Health
				table.insert(early, { List = row.Samples, One = sample })
			end
			for body, position in bodies do
				local id = EnemyWorld:get(body, Components.InstanceId)
				local one = young[id]
				if not one then continue end
				local sample = { Clock = now, At = spot(position), Yaw = EnemyWorld:get(body, Components.Yaw) }
				table.insert(one.Samples, sample)
			end
			return false
		end,
	})
	told.Heard, told.HeardByOne, told.Hurt = nil, nil, nil
	assert(fromAt, "she never came to that quarter")
	local function clocked(one: any): any
		one.T = math.round((one.Clock - fromAt) * 1000) / 1000
		one.Clock = nil
		return one
	end
	for _, entry in early do
		local one = entry.One
		if one.Clock < fromAt then continue end
		if one.EndedClock then
			one.Ended = math.round((one.EndedClock - fromAt) * 1000) / 1000
			one.EndedClock = nil
		end
		table.insert(entry.List, clocked(one))
	end
	for _, one in out.Young do
		for _, sample in one.Samples do
			clocked(sample)
		end
	end
	for _, one in hurt do
		if one.Clock < fromAt then continue end
		local row = rows[one.Player]
		one.Player = nil
		table.insert(row.Hurt, clocked(one))
	end
	for _, row in rows do
		local kept = {}
		for _, knock in row.Knocks do
			if knock.Clock >= fromAt then table.insert(kept, clocked(knock)) end
		end
		row.Knocks = kept
	end
	out.Seconds = math.round((TimeCore.EnemyClock - fromAt) * 1000) / 1000
	fs.writeFile(path, serde.encode("json", out, false))
	local passes, throughs = 0, 0
	for _, move in out.Moves do
		if move.Move == "Swing" then
			passes += 1
		end
	end
	for _, row in out.Players do
		throughs += #row.Hurt
	end
	print(
		string.format(
			"%s: quarter %d, %.1f s, %d passes, %d young, %d warnings, %d blows on %d players",
			path,
			quarter,
			out.Seconds,
			passes,
			#out.Young,
			#out.Warnings,
			throughs,
			#out.Players
		)
	)
end

-- ============================== Its checks ==============================

local failed = 0
local function check(isRight: boolean, words: string)
	if not isRight then
		failed += 1
	end
	print(string.format("%s %s", if isRight then "ok  " else "FAIL", words))
end

local function pieceName(piece: number): string
	return BossesCore.ARMOR[piece] or tostring(piece)
end

local function checkOrder(seed: number, count: number)
	local breaks, opened, lastBreakAt, hitsOpen, pulls = {}, nil, nil, 0, 0
	local armor = data.Boss.Armor
	local cracks = {}
	told.Hurt = function()
		local now = TimeCore.EnemyClock
		if lastBreakAt and now > lastBreakAt + armor.StaggerDown and now < lastBreakAt + armor.StaggerUp then
			hitsOpen += 1
		end
	end
	local early = false
	local played = fight(seed, count, {
		OnMove = function(now: number, move: number, index: number)
			if move == EBossMoves.ArmorBreak then
				table.insert(breaks, index)
				lastBreakAt = now
			elseif move == EBossMoves.ArmorCrack then
				table.insert(cracks, index)
			elseif move == EBossMoves.HeartOpen then
				opened = now
			elseif move == EBossMoves.Attack and lastBreakAt and now < lastBreakAt + armor.StaggerLength - 1e-3 then
				early = true
			elseif move == EBossMoves.ShardPulled then
				pulls += 1
			end
		end,
	})
	told.Hurt = nil
	local names = {}
	for i, piece in breaks do
		names[i] = pieceName(piece)
	end
	check(
		table.concat(names, " ") == table.concat(BossesCore.ARMOR, " "),
		`seed {seed}: the pieces break once each, in turn ({table.concat(names, ", ")})`
	)
	check(table.concat(cracks, " ") == "1 2 3", `seed {seed}: each cracks before it breaks`)
	check(opened ~= nil, `seed {seed}: the heart opens`)
	check(pulls >= 12, `seed {seed}: his crystals are hauled back ({pulls})`)
	check(not early, `seed {seed}: no move while he is down`)
	check(hitsOpen == 0, `seed {seed}: nothing lands on anybody while he lies open ({hitsOpen})`)
	check(played.Seconds < MOST_SECONDS, string.format("seed %d: he falls (%.0f s)", seed, played.Seconds))
end

-- One blow through two lines, and one in the middle of each of his moves.
local function checkBigBlow(seed: number, name: string)
	local breaks = {}
	local isStruck, struckAt, wasIn = false, 0, "?"
	fight(seed, 1, {
		Dps = 0,
		Step = function(now: number, boss: any)
			if not isStruck and now > 3 and currentMove ~= name then BossService.ForceNext(name) end
			if not isStruck and currentMove == name and used[name] then
				struckAt = struckAt + DT
				if struckAt > 1.1 then
					isStruck = true
					wasIn = currentMove
					EnemyWorld:set(boss, Components.CurrentHealth, EnemyWorld:get(boss, Components.MaxHealth) * 0.45)
				end
			end
			return #breaks == 2 and now > breaks[2].At - breaks[1].At + 60 or now > 60
		end,
		OnMove = function(now: number, move: number, index: number)
			if move == EBossMoves.ArmorBreak then table.insert(breaks, { Piece = index, At = now }) end
		end,
	})
	local gap = if breaks[2] then breaks[2].At - breaks[1].At else 0
	check(
		#breaks == 2 and breaks[1].Piece == 1 and breaks[2].Piece == 2 and gap >= data.Boss.Armor.StaggerUp - 0.1,
		string.format("a blow through two lines in his %s: %d breaks, %.2f s apart", wasIn, #breaks, gap)
	)
end

local function checkAmbush(piece: number, seconds: number, dps: number)
	clear()
	rng = H.Random.new(piece * 31 + 5)
	math.randomseed(piece)
	table.clear(used)
	currentMove = "?"
	table.insert(players, newPlayer(1, vector.create(0, 0, 30)))
	local ended, returned = nil, false
	local events = {}
	heard.OnMove = function(_, move: number)
		events[moveNames[move]] = (events[moveNames[move]] or 0) + 1
	end
	local entity
	entity = BossService.BeginAmbush({
		At = vector.zero,
		Yaw = 0,
		Piece = piece,
		State = 0,
		Health = 6000,
		MaxHealth = 6000,
		DamageScale = 1,
		Seconds = seconds,
		OnEnded = function(isCracked: boolean, left: number)
			ended = { IsCracked = isCracked, Left = left, At = TimeCore.EnemyClock, IsLate = returned }
		end,
	})
	returned = true
	local from = TimeCore.EnemyClock
	while EnemyWorld:contains(entity) and TimeCore.EnemyClock - from < 90 do
		step(entity, dps)
	end
	local names = {}
	for name in used do
		table.insert(names, `{name} x{used[name]}`)
	end
	local isDue = dps * 0.5 * seconds > 6000
	check(
		ended ~= nil and ended.IsLate and ended.IsCracked == isDue and not EnemyWorld:contains(entity),
		string.format(
			"ambush %s at %d a second: %s after %.1f s, %d left; %s; %d blows on them, %d ArmorCrack, %d GoUnder",
			pieceName(piece),
			dps,
			if ended and ended.IsCracked then "cracked" else "out of time",
			TimeCore.EnemyClock - from,
			if ended then ended.Left else -1,
			table.concat(names, ", "),
			players[1].Hits,
			events.ArmorCrack or 0,
			events.GoUnder or 0
		)
	)
	check(#names == 1, "  he makes that piece's move alone")
end

-- A squad whose every blow is worth many times a boss's health: each of its phases happens all the same, one after
-- another, and only then it falls.
-- Two decoys thrown at a boss in turn, the second as the first is gone: it goes for the first, ignores the second to its
-- end, and BossService.Unfooled names it (the thrower's NOT FOOLED) for the second alone, and only inside its reach.
local function checkLure(name: string, seed: number)
	local was = data
	for _, enemy in DataCore.Enemies.Every do
		if enemy.Name == name then data = enemy end
	end
	local LIFE, REACH = 6, 44
	local firstAt, secondAt = nil, nil
	local wasBaited, saidOfFirst, saidOfSecond, saidFar, tookSecond = false, false, false, false, false
	local out = {}
	fight(seed, 1, {
		Dps = 0,
		Step = function(now: number, boss: any)
			local at = EnemyWorld:get(boss, Components.Position)
			local isOpen = not EnemyWorld:has(boss, Tags.Shielded) and not EnemyWorld:has(boss, Tags.Submerged)
			if not firstAt then
				if now < 3 or not isOpen then return false end
				firstAt = now
				told.Lure = { Id = 2001, Feet = at + vector.create(20, 0, 0), Reach = REACH }
				saidOfFirst = #BossService.Unfooled(told.Lure.Feet, REACH, LIFE, out) > 0
			elseif not secondAt then
				wasBaited = wasBaited or EnemyWorld:has(boss, Tags.Baited)
				if not wasBaited or now < firstAt + LIFE then return false end
				secondAt = now
				told.Lure = { Id = 2002, Feet = at + vector.create(20, 0, 0), Reach = REACH }
				-- Its bait is let go as it next thinks: a decoy in the air for half a second leaves it the time.
			elseif now < secondAt + LIFE then
				if now >= secondAt + 0.5 and not saidOfSecond and not EnemyWorld:has(boss, Tags.Submerged) then
					local left = secondAt + LIFE - now
					saidOfSecond = #BossService.Unfooled(at, REACH, left, out) == 1
					saidFar = #BossService.Unfooled(at + vector.create(REACH + 5, 0, 0), REACH, left, out) > 0
				end
				tookSecond = tookSecond or (now > secondAt + 0.5 and EnemyWorld:has(boss, Tags.Baited))
			else
				return true
			end
			return false
		end,
	})
	told.Lure = nil
	data = was
	check(
		wasBaited and not saidOfFirst and saidOfSecond and not saidFar and not tookSecond,
		string.format(
			"%s and two decoys: took the first %s (said unfooled %s), said unfooled by the second %s (out of reach %s), took it %s",
			name,
			tostring(wasBaited),
			tostring(saidOfFirst),
			tostring(saidOfSecond),
			tostring(saidFar),
			tostring(tookSecond)
		)
	)
end

-- A decoy far off: he charges it, with no player to aim at, and crushes it.
local function checkLureCharge(name: string, seed: number)
	local was = data
	for _, enemy in DataCore.Enemies.Every do
		if enemy.Name == name then data = enemy end
	end
	told.IsCrushed = false
	local stoodAt, isLined = nil, false
	fight(seed, 1, {
		Dps = 0,
		Step = function(now: number, boss: any)
			local at = EnemyWorld:get(boss, Components.Position)
			if not stoodAt then
				if now < 3 or EnemyWorld:has(boss, Tags.Shielded) or EnemyWorld:has(boss, Tags.Submerged) then
					return false
				end
				stoodAt = now
				told.Lure = { Id = 2001, Feet = at + vector.create(45, 0, 0), Reach = 60 }
			end
			for _, warning in EnemyAttacksService.GetWarnings() do
				isLined = isLined or warning.Kind == ETelegraphs.Line
			end
			return told.IsCrushed or now > stoodAt + 12
		end,
	})
	told.Lure = nil
	data = was
	check(
		isLined and told.IsCrushed,
		string.format(
			"%s and a decoy 45 studs off: charged it %s, crushed it %s",
			name,
			tostring(isLined),
			tostring(told.IsCrushed)
		)
	)
end

local function checkStops(name: string, seed: number)
	local was = data
	for _, enemy in DataCore.Enemies.Every do
		if enemy.Name == name then data = enemy end
	end
	local lines = if data.Boss.Armor then #data.Boss.Armor.Lines else 0
	local shieldOf = nil
	for index, attack in data.Attacks do
		if attack.HealthLines then
			lines, shieldOf = #attack.HealthLines, index
		end
	end
	local begun, opened, isPast = 0, false, false
	-- The longest it stood held at a line with nothing to show for it: down or getting up, then the start of the move that
	-- raises its shield. Blows this big reach every line at once; checkGate has what a player sees.
	local bareFor, bareMost = 0, 0
	local played = fight(seed, 1, {
		Dps = 1e9,
		Step = function(_, boss: any)
			local share = EnemyWorld:get(boss, Components.CurrentHealth) / EnemyWorld:get(boss, Components.MaxHealth)
			isPast = isPast or (begun < lines and share < (lines - begun) / 4 - 0.01)
			local stop = EnemyWorld:get(boss, Components.HealthStop)
			local isHeld = shieldOf and stop and EnemyWorld:get(boss, Components.CurrentHealth) <= stop + 1e-6
			local isCovered = EnemyWorld:has(boss, Tags.Shielded) or EnemyWorld:has(boss, Tags.Submerged)
			local isBare = isHeld and not isCovered and not EnemyWorld:has(boss, Components.Immunity)
			bareFor = if isBare then bareFor + DT else 0
			bareMost = math.max(bareMost, bareFor)
			return false
		end,
		OnMove = function(_, move: number, index: number)
			local isRoar = move == EBossMoves.Attack and index == shieldOf
			if move == EBossMoves.ArmorBreak or move == EBossMoves.EggBurst or isRoar then
				begun += 1
			end
			if move == EBossMoves.HeartOpen then opened = true end
		end,
	})
	local isOver = played.Seconds < MOST_SECONDS
	check(
		begun == lines and not isPast and bareMost < 4 and isOver and (opened or not data.Boss.Armor),
		string.format(
			"%s under blows worth its whole bar: %d of %d phases, falls after %.1f s%s%s",
			name,
			begun,
			lines,
			played.Seconds,
			if isPast then ", went past a line" else "",
			string.format(", took nothing with no shield for %.2f s at most", bareMost)
		)
	)
	data = was
end

-- The Red Queen's order of events, on flat open ground or, `isNarrow`, among pillars that leave no lane anywhere.
-- At a line of its shield: how long until the move that raises it begins, how long from there to the shield, how long it took
-- nothing with none up, and whether the shield ever came up outside of that move (`dps` a second, over `count` fights).
local function checkGate(name: string, dps: number, count: number)
	local was = data
	for _, enemy in DataCore.Enemies.Every do
		if enemy.Name == name then data = enemy end
	end
	local shieldOf = nil
	for index, attack in data.Attacks do
		if attack.HealthLines then shieldOf = index end
	end
	local waits, raises, bares, early, phases = {}, {}, {}, 0, 0
	for seed = 1, count do
		local begun, lineAt, begunAt, bareFor, wasShielded = 0, nil, nil, 0, false
		fight(80 + seed, 1, {
			Dps = dps,
			Step = function(now: number, boss: any)
				local lines = data.Attacks[shieldOf].HealthLines
				local health, most =
					EnemyWorld:get(boss, Components.CurrentHealth), EnemyWorld:get(boss, Components.MaxHealth)
				local line = lines[begun + 1]
				if line and health <= line * most and not lineAt then lineAt = now end
				local isShielded = EnemyWorld:has(boss, Tags.Shielded)
				if isShielded and not wasShielded then
					if begunAt then
						table.insert(raises, now - begunAt)
						begunAt = nil
					else
						early += 1
					end
				end
				wasShielded = isShielded
				local stop = EnemyWorld:get(boss, Components.HealthStop)
				local isBare = stop
					and health <= stop + 1e-6
					and not isShielded
					and not EnemyWorld:has(boss, Tags.Submerged)
					and not EnemyWorld:has(boss, Components.Immunity)
				if isBare then
					bareFor += DT
				elseif bareFor > 0 then
					table.insert(bares, bareFor)
					bareFor = 0
				end
				return false
			end,
			OnMove = function(now: number, move: number, index: number)
				if move ~= EBossMoves.EggBurst and not (move == EBossMoves.Attack and index == shieldOf) then return end
				begun += 1
				phases += 1
				if lineAt then table.insert(waits, math.max(now - startedAt - lineAt, 0)) end
				lineAt, begunAt = nil, now - startedAt
			end,
		})
	end
	local function told(list: { number }): string
		table.sort(list)
		if #list == 0 then return "never" end
		return string.format("%.1f s (%.1f at most)", list[math.ceil(#list / 2)], list[#list])
	end
	check(
		early == 0 and (waits[#waits] or 0) < 6,
		string.format(
			"%s at %d a second, %d shields: the move begins %s after its line, its shield is up %s after that, took nothing with none %s; shields up before their move %d",
			name,
			dps,
			phases,
			told(waits),
			told(raises),
			told(bares),
			early
		)
	)
	data = was
end

-- What a boss aims at: every attack it makes that is thrown one way (its blades, its spray, its spit), by how far round from its
-- front its nearest player stands as it starts, whether a wall stands between them, and for a spray (TEnemyAttack.Reach) how
-- much of it goes on with nobody within 60 degrees of its front or in sight. On a MAP, or nothing is ever in the way.
local function checkAim(name: string, count: number)
	local was = data
	for _, enemy in DataCore.Enemies.Every do
		if enemy.Name == name then data = enemy end
	end
	local sightCast = H.require("ReplicatedStorage/GlobalShared/Utils/sightCast")
	local counts: { [string]: { Made: number, Off: number, Walled: number, Shots: number, Wasted: number, Longest: number } } =
		{}
	local body, spray = nil, nil
	local function nearest(): (number, boolean)
		local at, yaw = EnemyWorld:get(body, Components.Position), EnemyWorld:get(body, Components.Yaw)
		local best, off, sees = math.huge, 0, true
		for _, player in players do
			local dx, dz = player.Feet.x - at.x, player.Feet.z - at.z
			local away = math.sqrt(dx * dx + dz * dz)
			if away >= best then continue end
			local turn = math.atan2(dx, dz) - yaw
			best, off = away, math.abs(math.deg(math.atan2(math.sin(turn), math.cos(turn))))
			local from = at + vector.create(0, 6, 0)
			local way = player.Feet + vector.create(0, 3, 0) - from
			local _, length = sightCast(from, way)
			sees = length >= vector.magnitude(way) - 1
		end
		return off, sees
	end
	for seed = 1, count do
		fight(120 + seed, 1, {
			Dps = 600,
			Step = function(_, boss: any)
				body = boss
				return false
			end,
			OnMove = function(now: number, move: number, index: number)
				local attack = data.Attacks[index]
				if move == EBossMoves.Spine and attack and attack.Reach and spray then
					local off, sees = nearest()
					local isWasted = off > 60 or not sees
					spray.Count.Shots += 1
					spray.Count.Wasted += if isWasted then 1 else 0
					spray.From = if isWasted then spray.From or now else nil
					spray.Count.Longest = math.max(spray.Count.Longest, if spray.From then now - spray.From else 0)
				end
				if move ~= EBossMoves.Attack or not attack then return end
				if attack.Facing ~= "Front" then return end
				local own = counts[attack.AnimationName]
					or { Made = 0, Off = 0, Walled = 0, Shots = 0, Wasted = 0, Longest = 0 }
				counts[attack.AnimationName] = own
				local off, sees = nearest()
				own.Made += 1
				own.Off += if off > 60 then 1 else 0
				own.Walled += if sees then 0 else 1
				spray = if attack.Reach then { Count = own, From = nil } else nil
			end,
		})
	end
	for clip, own in counts do
		check(
			own.Off == 0 and (own.Walled == 0 or own.Shots == 0) and own.Longest < 1.5,
			string.format(
				"%s, %s: made %d times, %d with nobody before it, %d at somebody behind a wall%s",
				name,
				clip,
				own.Made,
				own.Off,
				own.Walled,
				if own.Shots > 0
					then string.format(
						"; %d%% of its spray at nobody, for %.1f s at the longest",
						own.Wasted / own.Shots * 100,
						own.Longest
					)
					else ""
			)
		)
	end
	data = was
end

local function checkQueen(seed: number, count: number, isNarrow: boolean?)
	local was, wasNav = data, ArenaCore.Nav
	for _, enemy in DataCore.Enemies.Every do
		if enemy.Name == "Red Queen" then data = enemy end
	end
	if isNarrow then
		local floors = table.create(CELLS * CELLS)
		for i = 0, CELLS * CELLS - 1 do
			floors[i + 1] = if (i % CELLS) % 3 == 0 and (i // CELLS) % 3 == 0 then {} else { 0 }
		end
		ArenaCore.Nav = ArenaCore.Build(CELLS, CELLS, 2, -(CELLS - 1), -(CELLS - 1), floors)
		nav = ArenaCore.Nav
		NavService.Reset()
	end

	local swings = data.Boss.Swings
	-- What each show told, in order; and what went wrong in words, each said once.
	local shows, faults, said = {}, {}, {}
	local function fault(words: string)
		if said[words] then return end
		said[words] = true
		table.insert(faults, words)
	end
	local show, last, hungAt, openFrom, openTo = nil, nil, nil, math.huge, 0
	local webs, dragged, hauls = {}, 0, 0
	local aimed, swungAt, swungFor = nil, nil, 0
	told.Hurt = function()
		local now = TimeCore.EnemyClock
		if now > openFrom + 0.1 and now < openTo then fault("somebody was hurt while she lay dazed") end
	end
	local played = fight(seed, count, {
		Step = function(_, boss: any)
			local at = EnemyWorld:get(boss, Components.Position)
			local isUp = EnemyWorld:has(boss, Tags.Submerged)
			local isCovered = EnemyWorld:has(boss, Tags.Shielded) or EnemyWorld:has(boss, Components.Immunity)
			-- With no room for a lane she fights on, and leaps as ever.
			local isOn = show ~= nil and not isNarrow and show.Falls == 0 and show.Grown == 0
			if isUp and isOn and not isCovered then fault("she hung there with no shield") end
			-- At most what a pass's middle does (about 90 studs a second), seen a frame at a time.
			if isOn and last and vector.magnitude(at - last) > 130 * DT then
				fault(string.format("she jumped %.0f studs in a frame", vector.magnitude(at - last)))
			end
			last = at
			return false
		end,
		OnMove = function(
			now: number,
			move: number,
			index: number,
			from: vector,
			to: vector,
			value: number,
			tempo: number
		)
			if move == EBossMoves.EggBurst then
				show = { Quarter = index, Eggs = {}, Passes = 0, Falls = 0, Grown = 0, From = now }
				table.insert(shows, show)
				hungAt, aimed, swungAt = nil, nil, nil
			elseif move == EBossMoves.EggThrown then
				table.insert(show.Eggs, index)
			elseif move == EBossMoves.ThreadUp then
				hungAt = to
			elseif move == EBossMoves.SwingAim then
				aimed = to
			elseif move == EBossMoves.Swing then
				if aimed and aimed ~= to then fault("she swung another lane than she was warned of on") end
				aimed = nil
				if swungAt and now - swungAt > swungFor + 2 * DT then fault("she hung at a high end") end
				swungAt, swungFor = now, value
				show.Passes += 1
				if vector.magnitude(vector.create(from.x - hungAt.x, 0, from.z - hungAt.z)) > 0.01 then
					fault("a lane did not start where she hung")
				end
				local length = vector.magnitude(to - from)
				if length < 48.9 or length > 90.1 then fault(string.format("a lane of %.0f studs", length)) end
				-- Round her lowest point: past it she is high over whatever is there.
				for along = 0.4, 0.6, 0.02 do
					local at = from + (to - from) * along
					if not floorUnder(at.x, at.z, to.y + 2) then fault("a lane off the floor") end
				end
				hungAt = to
			elseif move == EBossMoves.SwingFall then
				show.Falls += 1
				if aimed then fault("she was to fall and warned of another lane") end
				if show.Passes < 5 then fault(`her thread gave in pass {show.Passes}`) end
				openFrom, openTo = now + value, now + value + tempo + swings.GetUp
				show.Seconds = now - show.From
			elseif move == EBossMoves.EggsGrown then
				show.Grown += 1
				show.Seconds = now - show.From
			elseif move == EBossMoves.Attack then
				if show and now < openTo - 1e-3 then fault("a move of hers while she lay dazed") end
				if show and not isNarrow and show.Grown == 0 then fault("a move of hers in the middle of her show") end
			elseif move == EBossMoves.HaulTaut then
				hauls += if tempo == 1 then 1 else 0
				webs[tempo] = to
			elseif move == EBossMoves.Hauled and index == 0 then
				if webs[tempo] ~= from then fault("a web hauled that was never taken up") end
			elseif move == EBossMoves.Hauled then
				dragged += 1
				if vector.magnitude(to - from) > 60 then fault("somebody dragged over 60 studs") end
			end
		end,
	})
	told.Hurt = nil
	local name =
		string.format("Red Queen%s, seed %d, %d player(s)", if isNarrow then " with no room" else "", seed, count)
	local isRight, words = #shows == 3, {}
	for i, one in shows do
		local eggs = BossesCore.RED_EGGS[i] or {}
		isRight = isRight and one.Quarter == i and table.concat(one.Eggs, " ") == table.concat(eggs, " ")
		isRight = isRight and one.Grown == 1 and one.Falls == (if isNarrow then 0 else 1)
		isRight = isRight and (not isNarrow or one.Passes == 0)
		table.insert(words, string.format("%d eggs %d passes %.1f s", #one.Eggs, one.Passes, one.Seconds or -1))
	end
	check(
		isRight and played.Seconds < MOST_SECONDS,
		string.format("%s: %s; falls after %.0f s", name, table.concat(words, ", "), played.Seconds)
	)
	check(#faults == 0, `  nothing out of order ({hauls} hauls, {dragged} dragged) {table.concat(faults, "; ")}`)
	data, ArenaCore.Nav, nav = was, wasNav, wasNav
	NavService.Reset()
end

-- She is let go for her ending, or killed, `after` seconds into her first show: back on the floor at once, her eggs whole.
local function checkQueenEnds(after: number, isKilled: boolean)
	local was = data
	for _, enemy in DataCore.Enemies.Every do
		if enemy.Name == "Red Queen" then data = enemy end
	end
	local startedAt, endedAt, isWhole, isDown, talked = nil, nil, false, isKilled, false
	fight(61, 1, {
		Dps = 3000,
		Step = function(now: number, boss: any)
			if not startedAt or endedAt then return endedAt ~= nil and now > endedAt + 5 end
			if TimeCore.EnemyClock < startedAt + after then return false end
			endedAt = now
			if isKilled then
				EnemiesService.Kill(nil, boss)
				return true
			end
			BossService.LetGo(boss)
			talked = false
			local at = EnemyWorld:get(boss, Components.Position)
			isDown = not EnemyWorld:has(boss, Tags.Submerged) and floorUnder(at.x, at.z, at.y) == at.y
			return false
		end,
		OnMove = function(now: number, move: number, _, _, _, value: number)
			if move == EBossMoves.EggBurst then startedAt = startedAt or now end
			if move == EBossMoves.EggsGrown and value == 0 then
				isWhole = true
			else
				talked = true
			end
		end,
	})
	local how = if isKilled then "killed" else "let go"
	check(
		isWhole and isDown and (isKilled or not talked),
		string.format("Red Queen %s %.1f s into a show: her eggs whole, on the floor, and no more moves", how, after)
	)
	data = was
end

-- How often the Red Queen finds a lane on this map (MAP): her first, from wherever she and one player stand, and the ones
-- after it from where the last left her; how many of those are only the last one back again, and can be fallen off.
local function checkLanes(count: number)
	clear()
	rng = H.Random.new(77)
	local redQueen = H.require("ServerScriptService/Server/Utils/redQueen")
	local function someFloor(near: vector?): vector
		while true do
			local x, z = ArenaCore.NodeXZ(nav, starts[rng:NextInteger(1, #starts)])
			local y = ArenaCore.NodeHeight(nav, ArenaCore.NodeAt(nav, x, 1e3, z, 0))
			local at = vector.create(x, y, z)
			if not near or vector.magnitude(at - near) < 60 then return at end
		end
	end
	local firsts, nexts, backs, falls, length, slowest = 0, 0, 0, 0, 0, 0
	local atOnce, throughs = 0, 0
	local missed = {}
	for _ = 1, count do
		local position = someFloor(nil)
		local player = newPlayer(1, someFloor(position))
		local from = os.clock()
		local lane = redQueen.FirstLane(position, rng:NextNumber(-3, 3), 1.3, 1)
		slowest = math.max(slowest, os.clock() - from)
		if lane then
			firsts += 1
			length += lane.Length
			for _ = 1, 4 do
				player.Feet = someFloor(player.Feet)
				-- Looked for over the whole of a pass, a slice a frame; then what is settled at once.
				local fan = redQueen.FanOf(lane.To, 1, {})
				redQueen.LookInto(fan, lane.To, 0.6, 0, 1, true, lane, 40)
				from = os.clock()
				local after = redQueen.NextLane(lane, fan, 0.4, 0, 1, true)
				atOnce = math.max(atOnce, os.clock() - from)
				nexts += 1
				if vector.dot(after.Way, lane.Way) < -0.996 then
					backs += 1
				end
				local at = vector.create(player.Feet.x - after.From.x, 0, player.Feet.z - after.From.z)
				local along = vector.dot(at, after.Way)
				if vector.magnitude(at - after.Way * along) <= 5 and along > 0 and along < after.Length then
					throughs += 1
				end
				if redQueen.FallOf(after, false) then
					falls += 1
				end
				lane = after
			end
		else
			table.insert(missed, string.format("(%.0f %.0f) y %.0f", position.x, position.z, position.y))
		end
		playerOf[player.Entity] = nil
		World:delete(player.Entity)
	end
	print(
		string.format(
			"lanes: %d%% of %d places have a first one (%.0f studs long); of the next %d%% go through the player, %d%% are the last back again, she can fall off %d%%; %.1f ms at the slowest for a first (in slices), %.1f for a next (at once)",
			firsts / count * 100,
			count,
			length / firsts,
			throughs / nexts * 100,
			backs / nexts * 100,
			falls / nexts * 100,
			slowest * 1000,
			atOnce * 1000
		)
	)
	print("  none at " .. table.concat(missed, ", ", 1, math.min(#missed, 30)))
end

if process.env.RECORD then
	record(process.env.RECORD, SEED, PLAYERS)
	process.exit(0)
end

if BOSS == "check" then
	local part = process.args[3]
	local function isPart(name: string): boolean
		return part == nil or part == name
	end
	if isPart("stops") then
		for i, name in { "Spider Queen", "Skeleton T-Rex", "Broken T-Rex", "Crystal T-Rex", "Red Queen" } do
			checkStops(name, 40 + i)
			checkStops(name, 50 + i)
		end
	end
	if isPart("gate") then
		for _, name in { "Spider Queen", "Broken T-Rex", "Red Queen" } do
			for _, dps in { 438, 1500, 5000 } do
				checkGate(name, dps, 4)
			end
		end
	end
	if isPart("aim") then
		for _, name in { "Red Queen", "Spider Queen", "Broken T-Rex" } do
			checkAim(name, 5)
		end
	end
	if isPart("order") then
		-- One fight's alone by its seed: the last is a squad of four.
		local only = tonumber(process.args[4])
		for seed = 1, 4 do
			if not only or only == seed then checkOrder(seed, if seed == 4 then 4 else 1) end
		end
	end
	if part == "lanes" then
		checkLanes(tonumber(process.args[4]) or 120)
		process.exit(0)
	end
	if isPart("queen") then
		local only = tonumber(process.args[4])
		for seed = 1, 4 do
			if not only or only == seed then checkQueen(seed, if seed == 4 then 4 else 1) end
		end
		if not only or only == 5 then
			checkQueen(5, 1, true)
			for _, after in { 1, 2.5, 5, 6.5 } do
				checkQueenEnds(after, false)
				checkQueenEnds(after, true)
			end
		end
	end
	if isPart("lure") then
		for i, name in { "Spider Queen", "Skeleton T-Rex", "Crystal T-Rex" } do
			checkLure(name, 60 + i)
		end
		for i, name in { "Skeleton T-Rex", "Crystal T-Rex" } do
			checkLureCharge(name, 70 + i)
		end
	end
	if isPart("blows") then
		for i, name in { "ClubSwing", "CrystalRain", "CrystalBreath", "ChargeWindup", "DiveSink", "Chomp" } do
			checkBigBlow(10 + i, name)
		end
	end
	if isPart("ambush") then
		for piece = 1, 3 do
			checkAmbush(piece, 15, 1200)
			checkAmbush(piece, 15, 100)
		end
	end
	if isPart("late") then
		-- Shown late with crystals standing: every one that would sting or be hauled back is told to that player.
		local expected, gotShards, gotRows, liveRows = 0, 0, 0, {}
		local hasShown = false
		told.MoveToOne = function(_, move: number)
			if move == EBossMoves.Shard then
				gotShards += 1
			end
			if move == EBossMoves.Row then
				gotRows += 1
			end
		end
		fight(31, 1, {
			Step = function(_, boss: any)
				local now = TimeCore.EnemyClock
				local live = 0
				for _, untilAt in liveRows do
					if untilAt > now + 0.5 then
						live += 1
					end
				end
				if expected < 4 or live == 0 then return false end
				EnemiesService.OnShownLate:Fire(players[1].Object, boss)
				hasShown = gotShards == expected and gotRows >= live
				return true
			end,
			OnMove = function(now: number, move: number, _, _, _, value: number, tempo: number)
				if move == EBossMoves.Shard and tempo > 0 then
					expected += 1
				end
				if move == EBossMoves.Row then table.insert(liveRows, now + value + tempo) end
				if move == EBossMoves.ArmorBreak then table.clear(liveRows) end
			end,
		})
		told.MoveToOne = nil
		check(hasShown, `shown late, a player is told {gotShards} of {expected} crystals and {gotRows} rows standing`)
		-- Let go for his ending in the middle of a fight: he never moves again.
		local still = nil
		fight(21, 1, {
			Step = function(now: number, boss: any)
				if now < 20 then return false end
				if not still then
					BossService.LetGo(boss)
					BossService.LetGo(boss)
					still = EnemyWorld:get(boss, Components.Position)
				end
				return now > 30
			end,
			Dps = 0,
			OnMove = function()
				if still then still = nil end
			end,
		})
		check(still ~= nil, "let go for his ending, he says nothing more")
	end
	print(if failed == 0 then "all right" else `{failed} FAILED`)
	process.exit(if failed == 0 then 0 else 1)
end

-- ============================== The measure ==============================

local seconds, hits, taken, downs, by, moves = 0, 0, 0, 0, {}, {}
local secondsList = {}
for i = 1, FIGHTS do
	local played = fight(SEED + i - 1, PLAYERS, {})
	seconds += played.Seconds / FIGHTS
	table.insert(secondsList, string.format("%d", played.Seconds))
	for _, player in players do
		hits += player.Hits / PLAYERS / FIGHTS
		taken += player.Taken / PLAYERS / FIGHTS
		downs += player.Downs / PLAYERS / FIGHTS
		for name, count in player.By do
			by[name] = (by[name] or 0) + count / PLAYERS / FIGHTS
		end
	end
	for name, count in used do
		moves[name] = (moves[name] or 0) + count / FIGHTS
	end
end

local function listed(counts: { [string]: number }): string
	local names = {}
	for name in counts do
		table.insert(names, name)
	end
	table.sort(names, function(a, b)
		return counts[a] > counts[b]
	end)
	for i, name in names do
		names[i] = string.format("%s %.1f", name, counts[name])
	end
	return table.concat(names, ", ")
end
print(
	string.format(
		"%s, wave %d, %d player(s) %s, %d a second each: %d:%02d (%s)",
		BOSS,
		WAVE,
		PLAYERS,
		process.args[5] or "normal",
		DPS,
		seconds // 60,
		seconds % 60,
		table.concat(secondsList, " ")
	)
)
print(
	string.format(
		"  a player: %.1f blows (%.1f a minute), %.0f health taken, down %.1f times",
		hits,
		hits / seconds * 60,
		taken,
		downs
	)
)
print("  blows by move: " .. listed(by))
print("  moves made: " .. listed(moves))
