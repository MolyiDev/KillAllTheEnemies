-- Break the Crystals under a rock roof (MissionsService/Kinds/Crystals, the real file) against services that stand in, on the cave's own
-- floor: where a pair may burst out (level ground its hole can be cut in, clear of the places the map keeps, far apart), three stages
-- broken to the end, and that nothing of it is left walled or held. Run after changing the kind's spots or its holes; the map is
-- tools/maps/build.luau's SpiderCave, or pulled with tools/maps/pull.py:
--
--     lune run tools/lune/rootcrystals.luau "$PWD" <SpiderCave.rbxm>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local ROOT = process.args[1] or process.cwd
local RUNS = tonumber(process.env.RUNS) or 40

local checks, failed = 0, 0
local function check(isRight: boolean, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print(`FAILED: {what}`)
end

-- ============================== The cave's floor: each cell's highest walkable top, and whether anything stands on it

local map: any = nil
for _, root in roblox.deserializeModel(fs.readFile(process.args[2])) do
	if root:FindFirstChild("Ceiling") then map = root end
end
assert(map, "no map with a Ceiling in that file")
local boxes = {}
for _, folder in { "Island", "Bores", "Posts" } do
	for _, part in map[folder]:GetDescendants() do
		if not part:IsA("BasePart") or not part.CanCollide then continue end
		local frame, half = part.CFrame, part.Size / 2
		local right, up, look, at = frame.RightVector, frame.UpVector, frame.LookVector, frame.Position
		local reach = {}
		for _, axis in { "X", "Y", "Z" } do
			reach[axis] = math.abs(right[axis]) * half.X + math.abs(up[axis]) * half.Y + math.abs(look[axis]) * half.Z
		end
		table.insert(
			boxes,
			{ at.X - reach.X, at.X + reach.X, at.Z - reach.Z, at.Z + reach.Z, at.Y - reach.Y, at.Y + reach.Y }
		)
	end
end
local CELL, LOW_X, HIGH_X, LOW_Z, HIGH_Z = 2, -130, 140, -160, 100
local heights: { [number]: number } = {}
local function keyOf(x: number, z: number): number
	return math.round(x / CELL) * 1000 + math.round(z / CELL)
end
for x = LOW_X, HIGH_X, CELL do
	for z = LOW_Z, HIGH_Z, CELL do
		local top = -math.huge
		for _, box in boxes do
			if box[1] <= x and box[2] >= x and box[3] <= z and box[4] >= z and box[6] < 23 then
				top = math.max(top, box[6])
			end
		end
		if top > 2 then heights[keyOf(x, z)] = top end
	end
end
local places = {}
for _, place in map.Places:GetChildren() do
	local at = place.WorldPivotData.Position
	table.insert(places, { Name = place.Name, X = at.X, Z = at.Z })
end

-- ============================== The stand-ins

local clock, nextId = 0, 0
-- Whether the boss is kept waiting (RoundService.HoldBossArrival).
local isBossHeld = false
local bodies: { [any]: any } = {}
local held, walls, walled = {}, 0, {}
local removing, hitting, sent = {}, {}, {}
-- Every CrystalBroken as it was told.
local words = {}
local roots = {}

local function signal(list)
	return {
		Connect = function(_, listener)
			table.insert(list, listener)
		end,
	}
end
local function remove(entity: any, isKilled: boolean)
	if not bodies[entity] then return end
	bodies[entity] = nil
	for _, listener in removing do
		listener(entity, isKilled)
	end
end
local Workspace = {
	FindFirstChild = function(_, name)
		if name ~= "Arena" then return nil end
		return {
			FindFirstChild = function(_, child)
				if child ~= "Places" then return nil end
				local list = {}
				for index, place in places do
					list[index] = {
						IsA = function()
							return true
						end,
						GetPivot = function()
							return { Position = { X = place.X, Z = place.Z } }
						end,
					}
				end
				return {
					GetChildren = function()
						return list
					end,
				}
			end,
		}
	end,
}
local function name(path: string): any
	return setmetatable({}, {
		__index = function(_, key)
			if key == "GetService" then
				return function(_, service)
					if service == "Players" then
						return {
							GetPlayers = function()
								return { "p1" }
							end,
						}
					end
					return if service == "Workspace" then Workspace else name(service)
				end
			end
			return name(key)
		end,
		__tostring = function()
			return path
		end,
	})
end
local function query()
	return {
		with = function(self)
			return self
		end,
		cached = function()
			return setmetatable({}, {
				__iter = function()
					return next, roots
				end,
			})
		end,
	}
end
local Tunes = {
	GetSummonHealthScale = function()
		return 1
	end,
	GetScales = function()
		return 1, 1, 1
	end,
	GetTreasurePot = function()
		return 100
	end,
	GetPool = function()
		return 1
	end,
	Draw = function()
		return { Id = 1 }
	end,
}
local modules: { [string]: any } = {
	jecs = {},
	NetworkMeta = {
		Server = {
			Missions = setmetatable({}, {
				__index = function(_, event)
					return {
						FireAll = function(...)
							sent[event] = (sent[event] or 0) + 1
							if event == "CrystalBroken" then table.insert(words, { ... }) end
						end,
						Fire = function() end,
					}
				end,
			}),
		},
	},
	CharacterService = { Damage = function() end },
	EconomyService = { AddGold = function() end },
	EnemiesService = {
		OVERKILL_DAMAGE_RATIO = 4,
		OnEventHit = signal(hitting),
		OnEnemyRemoving = signal(removing),
		HasRoom = function()
			return true
		end,
		ShowBodyToEveryone = function() end,
		Remove = function(entity)
			remove(entity, false)
		end,
		KillMultiple = function(_, list)
			for _, entity in list do
				remove(entity, true)
			end
		end,
		Spawn = function(id, at)
			nextId += 1
			local entity = `body{nextId}`
			bodies[entity] = { Data = { Id = id }, Position = at, CurrentHealth = 100, MaxHealth = 100 }
			return nextId, entity
		end,
	},
	EnemyMovementService = { Throw = function() end, Push = function() end },
	Shares = {
		PlayerOf = function(entity)
			return entity
		end,
		ByDamage = function()
			return { p1 = 10 }
		end,
	},
	NavService = { Blocked = buffer.create(1) },
	RoundService = {
		Round = 3,
		MapName = "SpiderCave",
		HoldBossArrival = function(isHeld)
			isBossHeld = isHeld
		end,
		MakeRoom = function()
			return true
		end,
		IsBossTime = function()
			return false
		end,
		IsRestTime = function()
			return false
		end,
		-- As the real one draws: round the player, on a floor.
		PickSpawnPosition = function(least, most)
			for _ = 1, 40 do
				local angle, reach = math.random() * 2 * math.pi, least + (most - least) * math.random()
				local x, z =
					roots.p1.Position.X + math.cos(angle) * reach, roots.p1.Position.Z + math.sin(angle) * reach
				local y = heights[keyOf(x, z)]
				if y then return vector.create(x, y, z) end
			end
			return nil
		end,
	},
	DataCore = {
		Enemies = {
			All = {},
			ById = setmetatable({}, {
				__index = function()
					return { Treasure = {} }
				end,
			}),
		},
	},
	TimeCore = setmetatable({}, {
		__index = function()
			return clock
		end,
	}),
	ArenaCore = {
		NO_NODE = -1,
		Nav = {},
		NodeAt = function(_, x, y, z)
			local key = keyOf(x, z)
			return if heights[key] and heights[key] <= y then key else -1
		end,
		NodeHeight = function(_, node)
			return heights[node]
		end,
	},
	EnemiesCore = { EnemiesSpatialHash = { QueryRadius = function() end } },
	RoundCore = Tunes,
	Components = {
		Data = "Data",
		Position = "Position",
		CurrentHealth = "CurrentHealth",
		MaxHealth = "MaxHealth",
		Velocity = "Velocity",
	},
	Tags = {},
	EnemyWorld = {
		add = function() end,
		set = function() end,
		get = function(_, entity, component)
			return if bodies[entity] then bodies[entity][component] else nil
		end,
		contains = function(_, entity)
			return bodies[entity] ~= nil
		end,
		query = function()
			local rows = {}
			for entity, body in bodies do
				rows[entity] = body.Data
			end
			return rows
		end,
	},
	World = {
		query = query,
		contains = function()
			return true
		end,
	},
	navFoot = {
		IsOpen = function(at)
			for _, wall in walled do
				if (vector.magnitude(wall - at)) < 12 then return false end
			end
			return true
		end,
		Wall = function(at)
			walls += 1
			walled[walls] = at
			return { walls }
		end,
		Free = function(nodes)
			for _, node in nodes do
				walled[node] = nil
			end
			table.clear(nodes)
		end,
	},
	mapRoom = {
		IsClear = function(at, size, lift)
			for _, box in boxes do
				local x, z = size.X / 2, size.Z / 2
				local isIn = box[1] < at.x + x and box[2] > at.x - x and box[3] < at.z + z and box[4] > at.z - z
				if isIn and box[6] > at.y + lift and box[5] < at.y + lift + size.Y then return false end
			end
			return true
		end,
		Hold = function(key)
			held[key] = true
		end,
		Free = function(key)
			held[key] = nil
		end,
	},
	roofSites = {
		HasRoof = function()
			return true
		end,
	},
	EEnemiesIds = { GiantCrystal = 21, GoldZombie = 2 },
	EEconomySources = {},
	TData = {},
}
local env = setmetatable({
	game = name("game"),
	script = name("script"),
	Vector3 = {
		new = function(x, y, z)
			return { X = x, Y = y, Z = z }
		end,
	},
	Random = {
		new = function()
			return {
				NextNumber = function(_, from, to)
					return (from or 0) + ((to or 1) - (from or 0)) * math.random()
				end,
				NextInteger = function(_, from, to)
					return math.random(from, to)
				end,
			}
		end,
	},
	require = function(target)
		local found = modules[tostring(target)]
		if found == nil then error(`no stand-in for {tostring(target)}`) end
		return found
	end,
}, { __index = getfenv() })
local RAISES = "src/Game/Server/Services/MissionsService/Raises.luau"
modules.Raises = luau.load(fs.readFile(`{ROOT}/{RAISES}`), { debugName = RAISES, environment = env })()
local BURSTS = "src/Game/Server/Services/MissionsService/Bursts.luau"
modules.Bursts = luau.load(fs.readFile(`{ROOT}/{BURSTS}`), { debugName = BURSTS, environment = env })()
local FILE = "src/Game/Server/Services/MissionsService/Kinds/Crystals.luau"
local Crystals = luau.load(fs.readFile(`{ROOT}/{FILE}`), { debugName = FILE, environment = env })()

-- ============================== The runs

local floors: { any } = {}
for key in heights do
	table.insert(floors, key)
end
local HALF = { Robot = 4 }
local refused, started, near = 0, 0, math.huge
local where: { [string]: boolean } = {}
for run = 1, RUNS do
	for stage = 1, 3 do
		local isOn = false
		for _ = 1, 20 do
			local key = floors[math.random(#floors)]
			local x = math.round(key / 1000) * CELL
			local z = (key - math.round(key / 1000) * 1000) * CELL
			roots.p1 = { Position = { X = x, Y = heights[key] + 3, Z = z } }
			isOn = Crystals.Start(stage)
			if isOn then break end
			refused += 1
		end
		check(isOn, `run {run}: no pair of stage {stage} found room in 20 tries`)
		if not isOn then break end
		started += 1
		for _ = 1, 45 do
			clock += 0.1
			Crystals.Step(clock, 0.1)
		end
		local pair = {}
		for entity, body in bodies do
			if body.Data.Id == 21 then table.insert(pair, { Entity = entity, At = body.Position }) end
		end
		check(#pair == 2, `run {run} stage {stage}: {#pair} stand`)
		for _, one in pair do
			local at = one.At
			where[`{math.round(at.x / 24)} {math.round(at.z / 24)}`] = true
			check(at.x % CELL == 0 and at.z % CELL == 0, "off the ground's cells")
			for x = -8, 8, 2 do
				for z = -8, 8, 2 do
					local height = heights[keyOf(at.x + x, at.z + z)]
					check(height ~= nil and math.abs(height - at.y) <= 0.1, `not level at {at}`)
				end
			end
			for _, place in places do
				local far = math.max(math.abs(place.X - at.x), math.abs(place.Z - at.z))
				-- Both shafts, edge to edge (boreHoles' SHAFT).
				check(far >= 9 + (HALF[string.match(place.Name, "^%a+")] or 8) - 0.1, `over {place.Name} at {at}`)
			end
		end
		if #pair == 2 then near = math.min(near, vector.magnitude(pair[1].At - pair[2].At)) end
		for _, one in pair do
			for _, listener in hitting do
				listener(one.Entity, "p1", true)
			end
			remove(one.Entity, true)
		end
		check(next(walled) ~= nil, "the pit is not walled as its crystal breaks")
		check(not Crystals.IsOn(), "a pair broken is still on")
		check(next(held) == nil, "floor still held")
		for _ = 1, 80 do
			clock += 0.1
			Crystals.Step(clock, 0.1)
		end
		check(next(walled) == nil, "a pit is walled for good")
		check(Crystals.Done() == stage * 2, `{Crystals.Done()} done after stage {stage}`)
	end
	Crystals.Reset()
	table.clear(bodies)
	table.clear(walled)
end

-- The ground goes under a pair (DeepService, a stage coming): both are gone with nothing broken, nothing walled or held for good,
-- the last pair's no more the mission's end than the first's, and the pair comes again whole.
for stage = 1, 3 do
	local function comes(): boolean
		for _ = 1, 40 do
			local key = floors[math.random(#floors)]
			local column = math.round(key / 1000)
			roots.p1 = { Position = { X = column * CELL, Y = heights[key] + 3, Z = (key - column * 1000) * CELL } }
			if Crystals.Start(stage) then return true end
		end
		return false
	end
	check(comes(), `leaving, stage {stage}: no pair came`)
	for _ = 1, 45 do
		clock += 0.1
		Crystals.Step(clock, 0.1)
	end
	local before, told = Crystals.Done(), #words
	Crystals.Leave()
	check(not Crystals.IsOn(), `leaving, stage {stage}: the pair is still on`)
	check(Crystals.Done() == before, `leaving, stage {stage}: {Crystals.Done()} done, {before} before`)
	check(next(held) == nil, `leaving, stage {stage}: floor still held`)
	for index = told + 1, #words do
		local word = words[index]
		check(#word[3] == 0 and #word[4] == 0, `leaving, stage {stage}: somebody is paid`)
		check(word[5] == false, `leaving, stage {stage}: told as the mission's end`)
	end
	check(#words == told + 2, `leaving, stage {stage}: told of {#words - told}`)
	for _, body in bodies do
		check(body.Data.Id ~= 21, `leaving, stage {stage}: a crystal's body stands`)
	end
	for _ = 1, 80 do
		clock += 0.1
		Crystals.Step(clock, 0.1)
	end
	check(next(walled) == nil, `leaving, stage {stage}: a pit is walled for good`)
	check(comes(), `leaving, stage {stage}: the pair never comes again`)
	Crystals.Reset()
	table.clear(bodies)
	table.clear(walled)
end

-- A burst over 600 (MissionsService/Bursts): each as its edge gets there and the nearest first, a few a step even after a
-- step of a whole second, the boss held till the last has fallen and the show is over.
do
	local Bursts = modules.Bursts
	local doomed, distances, fallen = {}, {}, {}
	local since = clock
	local burst = { At = vector.zero, Since = since, Speed = 70, By = nil }
	for index = 1, 600 do
		local far, turn = 8 + 110 * math.sqrt(math.random()), math.random() * 2 * math.pi
		local entity = `crowd{index}`
		bodies[entity] = {
			Data = { Id = 1 },
			Position = vector.create(math.cos(turn) * far, 0, math.sin(turn) * far),
			CurrentHealth = 100,
			MaxHealth = 100,
		}
		doomed[entity], distances[entity] = burst, far
	end
	local most, isHitched = 0, false
	for step = 1, 600 do
		-- One long frame in the middle of it.
		local dt = if step == 40 then 1 else 1 / 60
		isHitched = isHitched or step == 40
		clock += dt
		Bursts.Hold(doomed, clock, since + 2)
		local before = {}
		for entity in doomed do
			before[entity] = true
		end
		check(next(before) == nil or isBossHeld, "the boss comes with bodies still to fall")
		Bursts.Step(doomed, clock)
		local count, farthest = 0, 0
		for entity in before do
			if doomed[entity] then continue end
			count += 1
			farthest = math.max(farthest, distances[entity])
			table.insert(fallen, entity)
			check(distances[entity] <= (clock - since) * 70 + 0.01, "one died before the edge got to it")
		end
		for entity in doomed do
			if count >= 10 then check(distances[entity] >= farthest, "a nearer one outlived a farther one") end
		end
		most = math.max(most, count)
	end
	Bursts.Hold(doomed, clock, since + 2)
	check(#fallen == 600 and next(doomed) == nil, `{#fallen} of 600 fell`)
	check(most <= 10, `{most} in one step`)
	check(not isBossHeld, "the boss is held for good")
	table.clear(bodies)
end

local areas = 0
for _ in where do
	areas += 1
end
print(
	`{checks} checks, {failed} failed; {started} pairs, {refused} calls refused, the nearest pair {near // 1} studs apart, over {areas} squares of 24 studs`
)
if failed > 0 then process.exit(1) end
