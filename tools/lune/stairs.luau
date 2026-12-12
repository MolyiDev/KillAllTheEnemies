-- Headless check of the crowd on the Baseplate's stairs (the Towers': twelve 1-stud steps up to a deck at 12): the
-- real enemiesUpdate walking Basic zombies from the deck down to a player on the ground in front of the stairs, or up
-- to one on the deck, at the movement service's 10 Hz. Reports each body that stood still away from the player (the
-- user's report of 2026-12-12: zombies stuck on the stairs). Needs the Game place saved to a file (baseplate.luau).
-- Run from the repo root:
--   lune run tools/lune/stairs.luau "$PWD" <game.rbxl> [down|up] [bodies]
-- KIND=<EEnemiesIds key> (Basic), SPAWN=x,z and PLAYER=x,z to put the crowd and the player elsewhere, TRACE=1 for where
-- each body that never arrived spent its last 10 s.
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local PLACE = assert(process.args[2], "usage: lune run tools/lune/stairs.luau <repo> <game.rbxl> [down|up] [bodies]")
local WAY = process.args[3] or "down"
local BODIES = tonumber(process.args[4]) or 12

-- OLD_UPDATE=<file>: a before copy of enemiesUpdate run in its place.
if (process.env.OLD_UPDATE or "") ~= "" then
	H.Replace("ServerScriptService/Server/Utils/enemiesUpdate", process.env.OLD_UPDATE)
end
local jecs = H.require("ReplicatedStorage/Packages/jecs")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
local enemiesUpdate = H.require("ServerScriptService/Server/Utils/enemiesUpdate")
local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")

local nav = require("./baseplate")(H, PLACE)
NavService.Reset()

-- The player: on the ground in front of the stairs, or on the deck they climb to.
local DECK = vector.create(60, 12, -60)
local FRONT = vector.create(60, 0, -14)
-- Or anywhere: PLAYER=x,z on the ground.
local PLAYER = process.env.PLAYER
local playerAt = if WAY == "down" then FRONT else DECK
if PLAYER then
	local x, z = string.match(PLAYER, "([%-%d%.]+),([%-%d%.]+)")
	playerAt = vector.create(tonumber(x) :: number, 0, tonumber(z) :: number)
end
local spawnAt = if WAY == "down" then DECK else FRONT
-- Or SPAWN=x,z (on whatever floor is highest there).
if process.env.SPAWN then
	local x, z = string.match(process.env.SPAWN, "([%-%d%.]+),([%-%d%.]+)")
	spawnAt = vector.create(tonumber(x) :: number, 100, tonumber(z) :: number)
end
NavService.SetCharacterNode(1, ArenaCore.NodeAt(nav, playerAt.x, playerAt.y, playerAt.z, 0.75))
NavService.Flood(nav, NavService.CharacterFields[1])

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
local data = DataCore.Enemies.ById[EEnemiesIds[process.env.KIND or "Basic"]]
local size = data.CollisionSize
local half = vector.create(size.X / 2, size.Y / 2, size.Z / 2)
local bodies = {}
for i = 1, BODIES do
	-- A loose grid round the spawn, each on the floor it stands over.
	local x = spawnAt.x + ((i - 1) % 4 - 1.5) * 3
	local z = spawnAt.z + (((i - 1) // 4) - 1) * 3
	local node = ArenaCore.NodeAt(nav, x, spawnAt.y + 1, z, 0)
	assert(node ~= ArenaCore.NO_NODE, "no floor to spawn on")
	local position = vector.create(x, ArenaCore.NodeHeight(nav, node), z)
	local entity = EnemyWorld:entity()
	jecs.bulk_insert(EnemyWorld, entity, {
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
		position,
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
		i,
		data,
		data.BaseDamage,
	})
	EnemiesCore.EnemiesSpatialHash:AddAABB(entity, position, half)
	bodies[i] = entity
end

local tick = {
	Dt = 0.1,
	CharacterFeet = { [1] = playerAt },
	Lures = {},
	Focuses = {},
	Veers = {},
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
	OnSwingLanded = function() end,
	OnFellOut = function() end,
}

-- 30 s, then each body sorted: at the player (on their level, as near as a crowd round them stands), held on another
-- level (still for the last 3 s on the stairs or the deck, not winding up an attack: the fault), on another's head, or
-- elsewhere (crowding past the ring, still on its way).
local NEAR = math.max(size.X, size.Z) + 4
local STILL_TICKS = 30
local history = {}
local attackedAt = {}
local aggro = {}
for t = 1, 300 do
	table.clear(aggro)
	enemiesUpdate(query, tick, aggro)
	for i, entity in bodies do
		local track = history[i] or {}
		history[i] = track
		track[t] = EnemyWorld:get(entity, Components.Position)
		-- Winding up an attack holds a body still on purpose.
		if EnemyWorld:get(entity, Components.AttackWindup) > 0 then attackedAt[i] = t end
	end
end

local near, held, onHeads, elsewhere = 0, 0, 0, 0
for i, entity in bodies do
	local position = EnemyWorld:get(entity, Components.Position)
	local track = history[i]
	local flat = vector.magnitude(vector.create(position.x - playerAt.x, 0, position.z - playerAt.z))
	local isLevel = math.abs(position.y - playerAt.y) < 3
	local floor = ArenaCore.NodeAt(nav, position.x, position.y + 0.5, position.z, 0)
	local isOnHead = floor ~= ArenaCore.NO_NODE and position.y - ArenaCore.NodeHeight(nav, floor) > 1
	local isStill = 300 - (attackedAt[i] or -math.huge) > STILL_TICKS
	for back = 1, STILL_TICKS do
		if vector.magnitude(track[300 - back] - position) > 1 then
			isStill = false
			break
		end
	end
	local verdict
	if isLevel and flat < NEAR then
		near += 1
		continue
	elseif isOnHead then
		onHeads += 1
		verdict = "on a head"
	elseif isStill and not isLevel then
		held += 1
		verdict = "HELD"
	else
		elsewhere += 1
		verdict = "elsewhere"
	end
	if not process.env.TRACE and verdict ~= "HELD" then continue end
	local line = {}
	for t = 200, 300, 10 do
		table.insert(line, string.format("(%.1f %.1f %.1f)", track[t].x, track[t].y, track[t].z))
	end
	print(string.format("body %d %s, its last 10 s: %s", i, verdict, table.concat(line, " ")))
end
print(
	string.format(
		"%s: of %d, %d at the player, %d held on another level, %d on a head, %d elsewhere",
		WAY,
		BODIES,
		near,
		held,
		onHeads,
		elsewhere
	)
)
