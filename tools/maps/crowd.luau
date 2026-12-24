-- The horde on a built map, through the game's own enemiesUpdate and flowfields: a player stands at each spot and COUNT
-- bodies of every walking type come from all over the map. Told per spot: when the first blow lands, and any body that
-- got no nearer for STUCK seconds while still far off (held by a wall, a step or a prop).
--
--   lune run tools/maps/crowd.luau "$PWD" <map.rbxm> <spawn x> <spawn z> <spots.txt from reach.luau> [<k>/<n>: every nth from k] [count]
--   ONLY="Stone Colossus" before it: bodies of that type alone, whatever it is (does a wide one wedge anywhere?).
local fs = require("@lune/fs")
local process = require("@lune/process")
local H = require("../lune/harness")(process.args[1])
local jecs = H.require("ReplicatedStorage/Packages/jecs")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
local enemiesUpdate = H.require("ServerScriptService/Server/Utils/enemiesUpdate")
local crowdTactics = H.require("ServerScriptService/Server/Utils/crowdTactics")
local floorsOf = require("./floors")
local floors = floorsOf.Of(H, floorsOf.Read(process.args[2]))
local nav, ArenaCore = floors.Nav, floors.ArenaCore
ArenaCore.Nav = nav
NavService.Reset()

local DT, SECONDS, STUCK = 0.1, 40, 8
local COUNT = tonumber(process.args[7]) or 40
local PICK, EVERY = (process.args[6] or "1/1"):match("(%d+)/(%d+)")

local walked = {}
for node in floors.WalkedFrom(tonumber(process.args[3]) :: number, tonumber(process.args[4]) :: number) do
	table.insert(walked, node)
end
table.sort(walked)
local rng = H.Random.new(tonumber(process.env.SEED) or 7)

-- An "Own" blow is the creature's own code (CreaturesService), not loaded here: one with no other (the Rock Worm, who hunts
-- under the floor; the Burst Tick, who digs in) would say nothing of the map by what it hits or where it is held.
local function hasPlainBlow(enemy: any): boolean
	for _, attack in enemy.Attacks do
		if attack.Kind ~= "Own" then return true end
	end
	return false
end

local ONLY = process.env.ONLY
local roster = {}
for _, enemy in DataCore.Enemies.All do
	local isIn = if ONLY
		then enemy.Name == ONLY
		else (enemy.SpawnWeight or 0) > 0 and floorsOf.IsWalker(enemy, floors.Map) and hasPlainBlow(enemy)
	if isIn then table.insert(roster, enemy) end
end
assert(#roster > 0, "no such enemy")
table.sort(roster, function(a, b)
	return a.Id < b.Id
end)

local spots = {}
local index = 0
for _, line in fs.readFile(process.args[5]):split("\n") do
	index += 1
	if index % tonumber(EVERY) ~= tonumber(PICK) % tonumber(EVERY) then continue end
	local x, y, z, on = line:match("(%S+) (%S+) (%S+) (.+)")
	if x then table.insert(spots, { tonumber(x), tonumber(y), tonumber(z), on }) end
end
for step = tonumber(PICK) :: number, 80, tonumber(EVERY) :: number do
	local node = walked[math.floor((step - 0.5) / 80 * #walked) + 1]
	local x, z = ArenaCore.NodeXZ(nav, node)
	table.insert(spots, { x, ArenaCore.NodeHeight(nav, node), z, "floor" })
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

local firsts, never, stuckAt = {}, {}, {}
-- Bodies that went through the floor, each with where: the game takes them out of the run there (EnemyMovementService).
local fellAt: { [any]: vector } = {}
for _, spot in spots do
	local bodies = {}
	local at = vector.create(spot[1], spot[2], spot[3])
	local feet = { [1] = at }
	-- They walked there: the field starts from the floor nearest them, and keeps it where they stand over none
	-- (NavService.SetCharacterNode), as in the game.
	local nearest, nearestFar = walked[1], math.huge
	for _, node in walked do
		local x, z = ArenaCore.NodeXZ(nav, node)
		local far = (x - at.x) ^ 2 + (z - at.z) ^ 2 + (ArenaCore.NodeHeight(nav, node) - at.y) ^ 2
		if far < nearestFar then
			nearest, nearestFar = node, far
		end
	end
	NavService.SetCharacterNode(1, nearest)
	NavService.SetCharacterNode(1, ArenaCore.NodeAt(nav, at.x, at.y, at.z, 0.75))
	NavService.Flood(nav, NavService.CharacterFields[1])
	for i = 1, COUNT do
		local data = roster[i % #roster + 1]
		local node
		for _ = 1, 30 do
			node = walked[rng:NextInteger(1, #walked)]
			local x, z = ArenaCore.NodeXZ(nav, node)
			local far = math.sqrt((x - at.x) ^ 2 + (z - at.z) ^ 2)
			if far > 45 and far < 130 then break end
		end
		local x, z = ArenaCore.NodeXZ(nav, node)
		local pos = vector.create(x, ArenaCore.NodeHeight(nav, node), z)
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
		EnemiesCore.EnemiesSpatialHash:AddAABB(e, pos, half)
		table.insert(bodies, { E = e, Best = math.huge, Since = 0, Data = data })
	end

	local now, first = 0, nil
	local tick = {
		Dt = DT,
		CharacterFeet = feet,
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
		-- A slam or a blast is a blow as much as a swing is.
		OnAttackStarted = function(_, _, attack)
			if attack.Kind ~= "Melee" and not first then first = now end
		end,
		OnSwingLanded = function(_, target)
			if target > 0 and not first then first = now end
		end,
		OnFellOut = function(enemy)
			fellAt[enemy] = fellAt[enemy] or EnemyWorld:get(enemy, Components.Position)
		end,
	}
	local aggro = {}
	local field = NavService.CharacterFields[1]
	for step = 1, SECONDS / DT do
		now = step * DT
		table.clear(aggro)
		enemiesUpdate(query, tick, aggro)
		if step % 5 == 0 then NavService.Flood(nav, field) end
		if step % 5 ~= 0 then continue end
		for _, body in bodies do
			local pos = EnemyWorld:get(body.E, Components.Position)
			-- Nearer by the walk, not the line: a body going round a cliff is on its way.
			local node = ArenaCore.NodeAt(nav, pos.x, pos.y, pos.z, ArenaCore.MAX_STEP)
			local left = if node < 0 then math.huge else buffer.readu32(field.Dist, node * 4) / 5
			if left < body.Best - 1 then
				body.Best = left
				body.Since = now
			end
			body.Left = left
			body.At = pos
		end
	end
	if first then
		table.insert(firsts, first)
	else
		table.insert(never, spot)
		-- Where they stood instead: how far off, and whether held by a blow of their own.
		for _, body in bodies do
			local away = math.sqrt((body.At.x - at.x) ^ 2 + (body.At.z - at.z) ^ 2)
			print(
				string.format(
					"    %s at %.1f, %.1f, %.1f: %.1f off, %.0f to walk, windup %.1f",
					body.Data.Name,
					body.At.x,
					body.At.y,
					body.At.z,
					away,
					body.Left,
					EnemyWorld:get(body.E, Components.AttackWindup)
				)
			)
		end
	end
	for _, body in bodies do
		if fellAt[body.E] then
			print(string.format("  FELL %s at %.1f, %.1f", body.Data.Name, fellAt[body.E].x, fellAt[body.E].z))
		elseif body.Left > 30 and now - body.Since > STUCK then
			table.insert(stuckAt, { spot, body.At, body.Data.Name, body.Left })
		end
		EnemiesCore.EnemiesSpatialHash:Remove(body.E)
		EnemyWorld:delete(body.E)
	end
end

table.sort(firsts)
print(
	string.format(
		"%d spots, %d bodies each of %d types: hit at %d of them, first blow after %.0f s (median), %.0f s (slowest); %d never hit; %d bodies of %d stuck",
		#spots,
		COUNT,
		#roster,
		#firsts,
		firsts[math.ceil(#firsts / 2)] or -1,
		firsts[#firsts] or -1,
		#never,
		#stuckAt,
		#spots * COUNT
	)
)
for _, spot in never do
	print(string.format("  NEVER HIT %.1f, %.1f, %.1f on %s", spot[1], spot[2], spot[3], spot[4]))
end
local seen = {}
for _, stuck in stuckAt do
	local key = `{stuck[3]} {math.round(stuck[2].x / 6)},{math.round(stuck[2].z / 6)}`
	seen[key] = seen[key] or { 0, stuck }
	seen[key][1] += 1
end
local list = {}
for _, entry in seen do
	table.insert(list, entry)
end
table.sort(list, function(a, b)
	return a[1] > b[1]
end)
for order, entry in list do
	if order > 25 then break end
	local stuck = entry[2]
	print(
		string.format(
			"  STUCK x%d at %.1f, %.1f, %.1f (%s, %.0f studs to walk) toward %.0f, %.0f, %.0f",
			entry[1],
			stuck[2].x,
			stuck[2].y,
			stuck[2].z,
			stuck[3],
			stuck[4],
			stuck[1][1],
			stuck[1][2],
			stuck[1][3]
		)
	)
end
