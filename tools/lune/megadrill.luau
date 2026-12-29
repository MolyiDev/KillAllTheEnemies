-- Guard the Drill's rules (MissionsService/Kinds/Drill, the real file) against services that stand in: what fills it (a
-- player standing in its ring, and kills there on top), what it digs up when it is quiet, the breakdown and the repair
-- by standing near, a boss, the bursts, the three sites, and a run cut short. Then how long a site takes, by wave and
-- party. Run after changing the kind or megaDrillTune:
--
--     lune run tools/lune/megadrill.luau "$PWD"
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local ROOT = process.args[1] or process.cwd
-- The waves' own sizes, for how long a site takes.
local RealRoundCore = require("./harness")(ROOT).require("ReplicatedStorage/Shared/Core/RoundCore")

local checks, failed = 0, 0
local function check(isRight: boolean, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print(`FAILED: {what}`)
end

local players: { any } = {}
-- What FeatsService was told, by feat.
local feats: { [string]: number } = {}
local PLAYERS = {
	GetPlayers = function()
		return players
	end,
}

-- Anything indexed is a name; a require of it finds the stand-in (or the real file) of its last name.
local function name(path: string): any
	return setmetatable({}, {
		__index = function(_, key)
			if key == "GetService" then
				return function(_, service)
					if service == "Players" then return PLAYERS end
					return name(service)
				end
			end
			return name(key)
		end,
		__tostring = function()
			return path
		end,
	})
end

local function load(file: string, modules: { [string]: any }): any
	local env = setmetatable({
		game = name("game"),
		script = name("script"),
		Vector3 = Vector3,
		Random = {
			new = function()
				return {
					NextInteger = function(_, from, to)
						return math.random(from, to)
					end,
					NextNumber = function(_, from, to)
						return (from or 0) + ((to or 1) - (from or 0)) * math.random()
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
	return luau.load(fs.readFile(`{ROOT}/{file}`), { debugName = file, environment = env })()
end

local tune = load("src/Game/Shared/Utils/megaDrillTune.luau", {})

-- ============================== The stand-ins

local clock = 0
local round, isBoss, isRoom = 3, false, true
local state = "Fighting"
local cursed: { [any]: boolean } = {}
local spawned = 0
local ward: any = nil
local held: { [string]: any } = {}
local sent: { any } = {}
local takers: { any }, removing: { any } = {}, {}
local bodies: { [any]: any } = {}
local roots: { any } = {}
local gold: { [any]: number } = {}
local thrown = 0

local Components = { Data = "Data", Position = "Position", MaxHealth = "MaxHealth", HumanoidRootPart = "Root" }
local function remove(entity: any, isKilled: boolean)
	if not bodies[entity] then return end
	bodies[entity] = nil
	for _, listener in removing do
		listener(entity, isKilled)
	end
end
-- A kill as EnemiesService deals one: every taker hears it, then the body goes.
local function kill(entity: any, killer: any)
	for _, taker in takers do
		taker(entity, bodies[entity].Data, bodies[entity].Position, killer)
	end
	remove(entity, true)
end

local Enemies = {
	OVERKILL_DAMAGE_RATIO = 4,
	GetCount = function()
		local count = 0
		for _ in bodies do
			count += 1
		end
		return count
	end,
	HasRoom = function()
		return true
	end,
	Room = function(data)
		return data
	end,
	Spawn = function(_, at)
		spawned += 1
		local entity = `raised{spawned}`
		bodies[entity] = { Data = {}, Position = at, MaxHealth = 10 }
		return spawned, entity
	end,
	AddKillTaker = function(taker)
		table.insert(takers, taker)
	end,
	KillMultiple = function(by, list)
		for _, entity in list do
			if bodies[entity] then kill(entity, by) end
		end
	end,
	OnEnemyRemoving = {
		Connect = function(_, listener)
			table.insert(removing, listener)
		end,
	},
}
local Events = setmetatable({}, {
	__index = function(_, event)
		local function push(...)
			-- The network writes it out as it is fired: a list reused after is another's.
			local args = { ... }
			for index, value in args do
				if type(value) == "table" and getmetatable(value) == nil then args[index] = table.clone(value) end
			end
			table.insert(sent, { Name = event, Args = args })
		end
		return { FireAll = push, Fire = push }
	end,
})
local EnemyWorld = {
	add = function(_, entity, tag)
		if tag == "Cursed" then cursed[entity] = true end
	end,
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
}
local World = {
	query = function()
		local built = {}
		function built.with()
			return built
		end
		function built.cached()
			return setmetatable({}, {
				__iter = function()
					return next, roots
				end,
			})
		end
		return built
	end,
	contains = function()
		return true
	end,
}
local Nav = { NodeCount = 1 }
local isRoofed = false
local walled: any = nil
local caveScan = { Spots = {}, IsDone = false }
for _, x in { 47, 49 } do
	for _, z in { -29, -27, -25 } do
		table.insert(caveScan.Spots, vector.create(x, 0, z))
	end
end
for _, x in { -49, -47 } do
	for z = -85, -75, 2 do
		table.insert(caveScan.Spots, vector.create(x, 0, z))
	end
end
table.insert(caveScan.Spots, vector.create(-45, 0, -73))
local GOLD = 9
local modules: { [string]: any } = {
	jecs = {},
	NetworkMeta = { Server = { Missions = Events } },
	DefenseService = {
		WardSpot = function(at)
			return at
		end,
		HoldWard = function()
			return 7
		end,
		FreeHold = function() end,
		PlaceWard = function(id, _, _, onBitten)
			ward = { Bite = onBitten, Pull = 1 }
			return id
		end,
		SetPull = function(_, pull)
			ward.Pull = pull
		end,
		GetPosition = function()
			return if ward then vector.zero else nil
		end,
		RemoveWard = function()
			ward = nil
		end,
	},
	EconomyService = {
		AddGold = function(player, amount)
			gold[player] = (gold[player] or 0) + amount
		end,
	},
	EnemiesService = Enemies,
	FeatsService = {
		Count = function(_, feat: string)
			feats[feat] = (feats[feat] or 0) + 1
		end,
	},
	EFeats = { CleanDrills = "CleanDrills" },
	EnemyMovementService = {
		Throw = function(list)
			thrown += #list
		end,
		Push = function() end,
	},
	NavService = {
		INF = 0xffffffff,
		Blocked = buffer.create(8),
		CharacterFields = { { IsReady = true, Dist = buffer.create(8) } },
	},
	RoundService = setmetatable({
		ERoundState = { Resting = "Resting" },
		MakeRoom = function()
			return true
		end,
		HoldBossArrival = function() end,
		IsBossTime = function()
			return isBoss
		end,
		IsRestTime = function()
			return false
		end,
		IsLateJoiner = function()
			return false
		end,
	}, {
		__index = function(_, key)
			return if key == "Round" then round elseif key == "State" then state else nil
		end,
	}),
	DataCore = { Enemies = { All = {}, ById = { [GOLD] = { Treasure = {} } } } },
	TimeCore = setmetatable({}, {
		__index = function()
			return clock
		end,
	}),
	ArenaCore = {
		Nav = Nav,
		NodeXZ = function()
			return 0, 0
		end,
		NodeHeight = function()
			return 0
		end,
		NO_NODE = -1,
		NodeAt = function()
			return 0
		end,
	},
	EnemiesCore = {
		EnemiesSpatialHash = {
			QueryRadius = function(_, x, z, radius, out)
				for entity, body in bodies do
					local dx, dz = body.Position.x - x, body.Position.z - z
					if dx * dx + dz * dz <= radius * radius then out(entity) end
				end
			end,
		},
	},
	RoundCore = {
		GetScales = function()
			return 1, 1, 1
		end,
		GetCount = RealRoundCore.GetCount,
		GetPool = function()
			return 1
		end,
		Draw = function()
			return { Id = 1 }
		end,
		GetTreasurePot = function()
			return 300
		end,
	},
	Components = Components,
	Tags = { Cursed = "Cursed" },
	EnemyWorld = EnemyWorld,
	World = World,
	getCharacterEntityFromPlayer = function(player)
		return player
	end,
	navFoot = {
		Wall = function(at, radius)
			walled = { At = at, Radius = radius }
			return { 1 }
		end,
		Free = function(nodes)
			if #nodes > 0 then walled = nil end
			table.clear(nodes)
		end,
	},
	-- A rock roof with two places for it, six spots on one and thirteen on the other (the cave has more: tools/ree/roofsites.sh).
	roofSites = {
		HasRoof = function()
			return isRoofed
		end,
		NewScan = function()
			return caveScan
		end,
		Scan = function(scan)
			scan.IsDone = true
			return true
		end,
	},
	mapRoom = {
		IsFree = function()
			return true
		end,
		Hold = function(key, at)
			held[key] = at
		end,
		Free = function(key)
			held[key] = nil
		end,
		IsClear = function()
			return isRoom
		end,
	},
	megaDrillTune = tune,
	EEnemiesIds = { GoldZombie = GOLD },
	EEconomySources = { Event = "Event" },
	TData = {},
}
modules.Raises = load("src/Game/Server/Services/MissionsService/Raises.luau", modules)
modules.Bursts = load("src/Game/Server/Services/MissionsService/Bursts.luau", modules)
local drill = load("src/Game/Server/Services/MissionsService/Kinds/Drill.luau", modules)

-- ============================== The run

local function player(x: number, z: number): any
	local made = { Position = Vector3.new(x, 0, z) }
	table.insert(roots, made)
	table.insert(players, made)
	return made
end
local nextBody = 0
local function body(x: number, data: any?): number
	nextBody += 1
	bodies[nextBody] = { Data = data or {}, Position = vector.create(x, 0, 0), MaxHealth = 10 }
	return nextBody
end
local function step(seconds: number)
	for _ = 1, math.max(math.round(seconds * 30), 1) do
		clock += 1 / 30
		drill.Step(clock, 1 / 30)
	end
end
local function last(event: string): any
	for index = #sent, 1, -1 do
		if sent[index].Name == event then return sent[index].Args end
	end
	return nil
end
local function count(event: string): number
	local total = 0
	for _, one in sent do
		if one.Name == event then
			total += 1
		end
	end
	return total
end

local one = player(60, 0)

isRoom = false
check(not drill.Start(1), "it comes with no room")
isRoom = true
check(drill.Start(1), "it does not come with room")
check(not drill.Start(1), "two drills at once")
check(drill.IsOn() and held.MegaDrill ~= nil, "its floor is not held as it falls")
local under, beside = body(4), body(25)
step(3.2)
check(ward ~= nil and count("DrillLanded") == 1, "it has not landed")
check(not bodies[under] and bodies[beside] ~= nil, "what is under it is not crushed, or what is beside it is")
check(thrown >= 1, "its landing throws nobody")
step(tune.BOOT_SECONDS)

-- Fuel: kills in its ring, whoever's; never out of it, a boss's, an event's body or with it down.
kill(body(tune.RING + 3), one)
kill(body(10, { IsBoss = true }), one)
kill(body(10, { IsProp = true }), one)
step(0.2)
check(count("DrillFuel") == 0, "a kill that is no fuel fed it")
kill(body(tune.RING - 2), one)
kill(body(5), nil)
step(0.2)
local fed = last("DrillFuel")
check(fed ~= nil and #fed[1] == 2 and #fed[2] == 1, "its kills are not told, the players' first")
local needed = fed[3]
check(needed % tune.CELLS == 0, "a cell is not a whole number of kills")
local share = last("DrillState")[1]
check(math.abs(share - 2 / needed) < 1e-6, "two kills are not two kills of fuel")

-- Bitten down, with nobody near: it stays down, takes no fuel, and nobody goes for it.
for _ = 1, 400 do
	ward.Bite(nil, 8)
end
step(0.2)
check(last("DrillState")[3] == true, "it does not break down")
check(ward.Pull > 1000, "the crowd still goes for a broken one")
local before = count("DrillFuel")
kill(body(5), one)
step(20)
check(count("DrillFuel") == before, "a broken one takes fuel")
check(last("DrillState")[3] == true and last("DrillState")[2] == 0, "it repairs with nobody near")

-- A player walks into its ring: nothing pressed, and it is back.
one.Position = Vector3.new(tune.RING - 4, 0, 0)
step(4)
local half = last("DrillState")[2]
check(half > 0.4 and half < 0.6, `half of its repair is {half}`)
one.Position = Vector3.new(90, 0, 0)
step(3)
check(math.abs(last("DrillState")[2] - half) < 0.02, "walking out loses the repair")
one.Position = Vector3.new(0, 0, 20)
thrown = 0
body(16)
step(4.4)
check(last("DrillState")[3] == false, "it is not repaired by standing near")
check(thrown >= 1, "starting again throws nobody")
check(last("DrillState")[1] >= share - 1e-6, "breaking down cost fuel")
check(ward.Pull < 1, "the crowd does not come back to it")

-- Under a boss nothing bites it.
isBoss = true
ward.Bite(nil, 1e6)
step(0.2)
check(last("DrillState")[3] == false and ward.Pull > 1000, "a boss's time breaks it")
isBoss = false

-- Standing in its ring fills it, a rest's quiet does not, nor standing outside; and left alone it digs up a few that
-- pay nothing.
local function fuelNow(): number
	step(0.2)
	return last("DrillState")[1]
end
local from = fuelNow()
step(6)
local filled = fuelNow() - from
check(math.abs(filled - 6.2 / 60) < 0.01, `6 s in its ring fill {filled} of it`)
check(spawned > 0 and spawned <= 5, `{spawned} were dug up`)
for entity, dugUp in bodies do
	if type(entity) ~= "string" then continue end
	check(cursed[entity], "one dug up pays")
	local away = vector.magnitude(dugUp.Position)
	check(away < tune.RING and away > 12, "one is dug up out of its ring or under it")
end
step(20)
check(spawned <= 5, "it digs up more than may stand")
state = "Resting"
from = fuelNow()
step(3)
check(math.abs(fuelNow() - from) < 1e-6, "a rest's quiet fills it")
state = "Fighting"
one.Position = Vector3.new(tune.RING + 2, 0, 0)
from = fuelNow()
step(3)
check(math.abs(fuelNow() - from) < 1e-6, "it fills with nobody inside")
one.Position = Vector3.new(0, 0, 20)
isBoss = true
local dug = spawned
for entity in table.clone(bodies) do
	if type(entity) == "string" then remove(entity, false) end
end
step(12)
check(spawned == dug, "it digs some up under a boss")
isBoss = false

-- Filled: it winds up, bursts over its ring, pays, and the far ones live.
local near, far, boss = body(30), body(120), body(20, { IsBoss = true })
for _ = 1, needed do
	kill(body(8), one)
end
step(0.1)
check(drill.IsOn() and count("DrillDone") == 0, "it bursts with no wind-up")
step(tune.ERUPT_SECONDS)
check(not drill.IsOn() and drill.Done() == 1, "a full one is not done")
check(last("DrillDone")[1] == tune.EOutcome.Full and gold[one] == 300, "a site pays nothing")
step(3)
check(not bodies[near] and bodies[far] ~= nil and bodies[boss] ~= nil, "its burst takes the wrong ones")
check(ward == nil and held.MegaDrill == nil, "its wall or its floor stays")

-- The next two, the last one's burst taking the map; a run cut short leaves nothing.
for site = 2, 3 do
	round = if site == 2 then 7 else 12
	one.Position = Vector3.new(90, 0, 0)
	local tries = 0
	while not drill.Start(site) and tries < 20 do
		tries += 1
	end
	check(drill.IsOn(), `site {site} never comes on a map with one spot`)
	step(3.2 + tune.BOOT_SECONDS)
	one.Position = Vector3.new(0, 0, 20)
	local cells = 0
	while drill.IsOn() and cells < 20 do
		cells += 1
		drill.AddCell()
		step(0.4)
		if cells >= tune.CELLS then step(tune.ERUPT_SECONDS) end
	end
	check(cells == tune.CELLS, `site {site} took {cells} cells`)
end
check(drill.Done() == 3 and last("DrillDone")[1] == tune.EOutcome.Last, "the third is not the last")
check(feats.CleanDrills == nil, "a drill that broke down counts as clean")
step(5)
check(not bodies[far] and bodies[boss] ~= nil, "the last burst does not take the map, or takes a boss")
check(drill.Settles() > 0, "its end is not waited for")

drill.Reset()
drill.Start(1)
step(4)
drill.Reset()
check(ward == nil and held.MegaDrill == nil and not drill.IsOn() and drill.Done() == 0, "a run's end leaves some of it")

-- The whole mission with it never down: a clean one, for each player there.
for site = 1, 3 do
	one.Position = Vector3.new(90, 0, 0)
	local tries = 0
	while not drill.Start(site) and tries < 20 do
		tries += 1
	end
	step(3.2 + tune.BOOT_SECONDS)
	local cells = 0
	while drill.IsOn() and cells < 20 do
		cells += 1
		drill.AddCell()
		step(0.4)
		if cells >= tune.CELLS then step(tune.ERUPT_SECONDS) end
	end
end
check(feats.CleanDrills == #players, `a clean drill counts for {feats.CleanDrills or 0} of {#players}`)
drill.Reset()

-- One player who only stands there, and kills nothing: every site is done, in a minute each, his burst taking the
-- crowd.
one.Position = Vector3.new(90, 0, 0)
check(drill.Start(1), "it does not come again")
step(3.2 + tune.BOOT_SECONDS)
one.Position = Vector3.new(0, 0, 20)
local stood = clock
while drill.IsOn() and clock - stood < 120 do
	step(0.1)
end
check(math.abs(clock - stood - 60 - tune.ERUPT_SECONDS) < 1.5, `standing there takes {clock - stood} s`)
print(`a site filled by standing alone: {string.format("%.1f", clock - stood)} s`)
drill.Reset()

-- Under a rock roof: a warning as long as its way in, three places and never one twice, the second far from the first, the third
-- clear of both their holes in the roof where the map has one; the hole it goes down walled off, and floor again once it has filled.
isRoofed = true
local apart, repeats, closest = 0, 0, math.huge
for run = 1, 40 do
	local been: { any } = {}
	for site = 1, 3 do
		one.Position = Vector3.new(90, 0, 90)
		step(0.1)
		local tries = 0
		while not drill.Start(site) and tries < 20 do
			tries += 1
		end
		check(drill.IsOn(), `site {site} never comes under a roof`)
		local told = last("DrillFalling")
		check(told[3] == tune.BORE_FALL_SECONDS, "it is not warned as long as it drills")
		for _, other in been do
			local away = vector.magnitude(other - told[2])
			closest = math.min(closest, away)
			if away < 1 then
				repeats += 1
			end
		end
		if site == 2 and vector.magnitude(been[1] - told[2]) >= 70 then
			apart += 1
		end
		table.insert(been, told[2])
		step(tune.BORE_FALL_SECONDS + tune.BOOT_SECONDS + 0.2)
		for _ = 1, tune.CELLS do
			drill.AddCell()
			step(0.2)
		end
		step(tune.ERUPT_SECONDS)
		check(not drill.IsOn(), "a full one does not go")
		check(walled ~= nil and walled.At == told[2] and held.MegaDrillHole ~= nil, "its hole is walked over")
		check(drill.Settles() - clock > tune.BORE_SETTLE_SECONDS - 0.6, "its way down is not waited for")
		if run % 2 == 0 then
			step(tune.BORE_SETTLE_SECONDS + tune.BORE_OPEN_SECONDS + 0.1)
			check(walled == nil and held.MegaDrillHole == nil, "its hole never fills")
		end
	end
	drill.Reset()
	check(walled == nil and held.MegaDrillHole == nil, "a run's end leaves its hole")
end
check(repeats == 0, `it came down {repeats} times where it had been`)
check(apart == 40, `the second site was near the first in {40 - apart} runs of 40`)
print(`under a roof: the nearest two sites of a run stood {string.format("%.0f", closest)} studs apart`)
isRoofed = false

-- The ground goes under one nobody guarded (a squad stays past wave 20): it leaves as one called off, paying nobody and with
-- its site still to do, and comes again.
drill.Reset()
one.Position = Vector3.new(90, 0, 90)
step(0.1)
local isUp = false
for _ = 1, 20 do
	isUp = isUp or drill.Start(2)
end
check(isUp, "none comes to leave")
step(tune.FALL_SECONDS + tune.BOOT_SECONDS + 0.2)
local doneBefore = drill.Done()
drill.Leave()
check(not drill.IsOn(), "it stays as the ground goes")
check(drill.Done() == doneBefore, `its leaving counts: {drill.Done()} of {doneBefore}`)
local gone = last("DrillDone")
check(gone[1] == 2 and #gone[2] == 0, `it leaves as {gone[1]}, paying {#gone[2]}`)
local isBack = false
for _ = 1, 20 do
	isBack = isBack or drill.Start(2)
end
check(isBack, "it never comes again")
drill.Reset()

print("\nkills alone a site takes (and how many of its wave's bodies that is):")
for _, party in { 1, 2, 4 } do
	local line = {}
	for _, wave in { 3, 7, 12, 20 } do
		local bodiesOf = RealRoundCore.GetCount(wave, party)
		local kills = math.ceil(bodiesOf * 2.6 / tune.CELLS) * tune.CELLS
		table.insert(line, `wave {wave}: {kills} ({string.format("%.1f", kills / bodiesOf)} waves)`)
	end
	print(`  {party} player{if party > 1 then "s" else ""}: {table.concat(line, "   ")}`)
end
print(`\n{checks} checks, {failed} failed`)
if failed > 0 then process.exit(1) end
