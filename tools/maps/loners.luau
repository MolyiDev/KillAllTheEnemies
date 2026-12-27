-- Every body of the horde ALONE on a built map, through the game's own enemiesUpdate and flowfields: does any type stop for good
-- somewhere it does nothing from? crowd.luau asks it of a horde, whose bodies hold each other up, and leaves out the types that
-- keep their distance (TEnemy.StandOff); this one asks every type that walks, from floor all over the map, one body at a time in
-- effect (they do not meet). A body is MUTE when it has stood still for STILL seconds where it neither reaches the player nor
-- (keeping its distance) sees them: the last one of a wave there holds the wave.
--
--   lune run tools/maps/loners.luau "$PWD" <map.rbxm> <spawn x> <spawn z> [<places a player stands>] [<bodies>]
--   SHARD=2/6: every sixth of the places, from the second (the runs together are one). CROWD=1: they meet, as a wave does, and a
--   body in the queue behind others is not asked, nor one that stood long enough to be taken under (RoundService). MOVES="20,8": the player goes there after 45 s, and every body has 20 s more: one
--   mute until then that is not after it was only waiting for them to move.
--   ONLY="Bent Miner": that type alone. FROM="50,17": every body starts there. AT="20,8": the player stands there.
local process = require("@lune/process")
local H = require("../lune/harness")(process.args[1])
-- VARIANT=<file>: a copy of enemiesUpdate run in place of the real one (a before / after).
if process.env.VARIANT then H.Replace("ServerScriptService/Server/Utils/enemiesUpdate", process.env.VARIANT) end
local jecs = H.require("ReplicatedStorage/Packages/jecs")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
local enemiesUpdate = H.require("ServerScriptService/Server/Utils/enemiesUpdate")
local crowdTactics = H.require("ServerScriptService/Server/Utils/crowdTactics")
local floorsOf = require("./floors")
local floors = floorsOf.Of(H, floorsOf.Read(process.args[2]))
local nav, ArenaCore = floors.Nav, floors.ArenaCore
ArenaCore.Nav = nav
NavService.Reset()

local DT, SECONDS, STILL = 0.1, 45, 6
local PLACES = tonumber(process.args[5]) or 24
local COUNT = tonumber(process.args[6]) or 240
-- Its mouth and a player's chest over their feet, as the creatures look (CreaturesService/Kinds).
local MOUTH, CHEST = 3, 3

local walked = {}
for node in floors.WalkedFrom(tonumber(process.args[3]) :: number, tonumber(process.args[4]) :: number) do
	table.insert(walked, node)
end
table.sort(walked)
local rng = H.Random.new(tonumber(process.env.SEED) or 7)

local function placeOf(node: number): vector
	local x, z = ArenaCore.NodeXZ(nav, node)
	return vector.create(x, ArenaCore.NodeHeight(nav, node), z)
end

local function named(name: string): vector?
	local x, z = string.match(process.env[name] or "", "(%-?[%d.]+),(%-?[%d.]+)")
	if not x then return nil end
	return placeOf(ArenaCore.NodeAt(nav, tonumber(x), math.huge, tonumber(z), 0))
end
local FROM, AT, MOVES = named("FROM"), named("AT"), named("MOVES")

local roster = {}
for _, enemy in DataCore.Enemies.All do
	local isOfMap = enemy.Maps == nil or table.find(enemy.Maps, floors.Map.Name) ~= nil
	local isWalker = isOfMap and not (enemy.IsBoss or enemy.Boss or enemy.Treasure or enemy.Flight)
	if process.env.ONLY then isWalker = enemy.Name == process.env.ONLY end
	if isWalker and (enemy.SpawnWeight or 0) > 0 and enemy.BaseMovementSpeed > 0 then table.insert(roster, enemy) end
end
assert(#roster > 0, "no such enemy")
table.sort(roster, function(a, b)
	return a.Id < b.Id
end)

local function sees(from: vector, to: vector): boolean
	local a = vector.create(from.x, from.y + MOUTH, from.z)
	local way = vector.create(to.x, to.y + CHEST, to.z) - a
	local length = vector.magnitude(way)
	for along = 0.5, length - 1, 0.5 do
		local at = a + way * (along / length)
		for _, solid in floors.SolidAt(at.x, at.z) do
			local folder = string.match(solid.Name, "^[^/]+")
			if folder == "Blockers" or folder == "Caps" then continue end
			if solid.Bottom < at.y and solid.Top > at.y then return false end
		end
	end

	return true
end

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

local MOVED_SECONDS = 20
local mute, total = {}, 0
local SHARD, SHARDS = (process.env.SHARD or "1/1"):match("(%d+)/(%d+)")
local IS_CROWD = process.env.CROWD ~= nil
-- The most ticks any body stood to no use (enemiesUpdate's `idle`), and how many stood long enough to be taken under
-- (RoundService's STRANDED_TICKS).
local idleMost, strandedCount = 0, 0
-- How many others stand against it, held by them as much as by the map.
local function near(bodies: { any }, own: any, at: vector): number
	local count = 0
	for _, other in bodies do
		if other == own then continue end
		if vector.magnitude(EnemyWorld:get(other.Entity, Components.Position) - at) < 6 then
			count += 1
		end
	end
	return count
end

for index = 1, if AT then 1 else PLACES do
	if not AT and (index - tonumber(SHARD) :: number) % (tonumber(SHARDS) :: number) ~= 0 then continue end
	local at = AT or placeOf(walked[math.floor((index - 0.5) / PLACES * #walked) + 1])
	local bodies = {}
	NavService.SetCharacterNode(1, ArenaCore.NodeAt(nav, at.x, at.y, at.z, 0.75))
	local field = NavService.CharacterFields[1]
	NavService.Flood(nav, field)
	for i = 1, if FROM then #roster else COUNT do
		local data = roster[i % #roster + 1]
		local from = FROM or placeOf(walked[rng:NextInteger(1, #walked)])
		local size = data.CollisionSize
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
			Tags.Enemy,
		}, {
			from,
			vector.zero,
			vector.zero,
			math.max(size.X, size.Z),
			vector.create(size.X / 2, size.Y / 2, size.Z / 2),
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
		-- To the others it is not there.
		EnemiesCore.EnemiesSpatialHash:AddAABB(body, from, vector.create(size.X / 2, size.Y / 2, size.Z / 2));
		(EnemiesCore.EnemiesSpatialHash.Records[body] :: any).isPassable = not IS_CROWD
		table.insert(bodies, { Entity = body, Data = data, From = from, Stood = from, Since = 0 })
	end

	local tick = {
		Dt = DT,
		CharacterFeet = { [1] = at },
		CharacterRuns = { [1] = vector.zero },
		CharacterTurns = { [1] = 0 },
		Tactics = crowdTactics.Normal,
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
		-- A creature's own blow is its kind's (not loaded here): never made, so a body stands where its walk leaves it.
		MayStart = function()
			return false
		end,
		-- As EnemyMovementService's own.
		IsBlind = function(_, from: vector, to: vector): boolean
			return not sees(from, to)
		end,
		OnAttackStarted = function() end,
		OnSwingLanded = function() end,
		OnFellOut = function() end,
	}
	local isMoved = false
	for step = 1, (SECONDS + if MOVES then MOVED_SECONDS else 0) / DT do
		local now = step * DT
		if MOVES and not isMoved and now > SECONDS then
			isMoved = true
			at = MOVES
			tick.CharacterFeet[1] = at
			NavService.SetCharacterNode(1, ArenaCore.NodeAt(nav, at.x, at.y, at.z, 0.75))
			field = NavService.CharacterFields[1]
		end
		enemiesUpdate(query, tick, {})
		if step % 5 ~= 0 then continue end
		NavService.Flood(nav, field)
		for _, body in bodies do
			local position = EnemyWorld:get(body.Entity, Components.Position)
			local record = EnemiesCore.EnemiesSpatialHash.Records[body.Entity] :: any
			local idle = if record then record.idle or 0 else 0
			idleMost = math.max(idleMost, idle)
			if idle >= 100 and not body.IsStranded then
				body.IsStranded = true
				strandedCount += 1
			end
			if vector.magnitude(position - body.Stood) < 1.5 then continue end
			body.Stood, body.Since = position, now
		end
	end
	for _, body in bodies do
		total += 1
		local position = EnemyWorld:get(body.Entity, Components.Position)
		local away = vector.magnitude(vector.create(position.x - at.x, 0, position.z - at.z))
		local standOff = body.Data.StandOff
		local isThere = if standOff then away <= standOff.Hold + 2 and sees(position, at) else away <= 6
		local isWaiting = IS_CROWD and (EnemiesCore.EnemiesSpatialHash.Records[body.Entity] :: any).isQueued == true
		if
			not isThere
			and not isWaiting
			and not body.IsStranded
			and SECONDS + (if MOVES then MOVED_SECONDS else 0) - body.Since >= STILL
		then
			table.insert(mute, {
				Name = body.Data.Name,
				At = position,
				Came = body.From,
				Player = at,
				Away = away,
				Sees = sees(position, at),
				Near = near(bodies, body, position),
			})
		end
	end
	for _, body in bodies do
		EnemiesCore.EnemiesSpatialHash:Remove(body.Entity)
		EnemyWorld:delete(body.Entity)
	end
end

print(
	string.format(
		"%d bodies of %d types, %s: %d of them mute (%.2f%%); the longest one stood to no use %.1f s, %d long enough to go under",
		total,
		#roster,
		if IS_CROWD then "in a crowd" else "each alone",
		#mute,
		#mute / total * 100,
		idleMost * DT,
		strandedCount
	)
)
local places = {}
for _, one in mute do
	local key = `{one.Name} {math.round(one.At.x / 5)},{math.round(one.At.z / 5)}`
	places[key] = places[key] or { 0, one }
	places[key][1] += 1
end
local list = {}
for _, entry in places do
	table.insert(list, entry)
end
table.sort(list, function(a, b)
	return a[1] > b[1]
end)
for order, entry in list do
	if order > 60 then break end
	local one = entry[2]
	print(
		string.format(
			"  x%d %s at %.1f, %.1f, %.1f: %.1f studs from the player at %.0f, %.0f, %.0f%s (from %.0f, %.0f), %d others against it",
			entry[1],
			one.Name,
			one.At.x,
			one.At.y,
			one.At.z,
			one.Away,
			one.Player.x,
			one.Player.y,
			one.Player.z,
			if one.Sees then "" else ", a wall between",
			one.Came.x,
			one.Came.z,
			one.Near
		)
	)
end
process.exit(if #mute == 0 then 0 else 1)
