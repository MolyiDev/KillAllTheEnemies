-- Rescue Bravo's rules (MissionsService/Kinds/Bravo and Troopers, the real files) on the real dig's floor and flowfields,
-- with the engine, the network and the other services stood in for: where the four and the breaker stand, a stage's
-- carriers, pieces and opening, a carrier taken off the map, a boss, a late joiner, the troopers walking with a player
-- over the whole map, and what they deal beside what the squad does. Run after changing either file or breakerTune:
--
--     python3 tools/maps/pull.py FossilDig <map.rbxm>     (the Game place open in Studio)
--     lune run tools/lune/bravomission.luau "$PWD" <map.rbxm>
--
-- RUNS (24) is how many runs over the map the troopers follow, SEED which; LOG=1 prints who fell behind and where.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
local floorsOf = require("../maps/floors")
local Vector3 = roblox.Vector3

local checks, failed = 0, 0
local function check(isRight: boolean, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print(`FAILED: {what}`)
end

-- ============================== The map and the stand-ins

H.Seed = 7
-- The checks' own clock, the flowfields' too.
local clock = 0
H.Os = setmetatable({
	clock = function(): number
		return clock
	end,
}, { __index = os })
local map = floorsOf.Read(process.args[2])
local floors = floorsOf.Of(H, map)
local ArenaCore, nav = floors.ArenaCore, floors.Nav
ArenaCore.Nav = nav
local spawnAt = map:FindFirstChildWhichIsA("SpawnLocation", true).CFrame.Position
local walked = {}
for node in floors.WalkedFrom(spawnAt.X, spawnAt.Z) do
	table.insert(walked, node)
end
table.sort(walked)
local function spotOf(node: number): vector
	local x, z = ArenaCore.NodeXZ(nav, node)
	return vector.create(x, ArenaCore.NodeHeight(nav, node), z)
end
local function flat(a: vector, b: vector): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

local told: { { any } } = {}
local domain = setmetatable({}, {
	__index = function()
		return setmetatable({}, {
			__index = function(_, name: string)
				return {
					On = function() end,
					Fire = function(...)
						table.insert(told, { name, "one", select(2, ...) })
					end,
					FireAll = function(...)
						table.insert(told, { name, "all", ... })
					end,
				}
			end,
		})
	end,
})
H.Stub("ServerScriptService/GlobalServer/NetworkMeta", { Server = domain, Client = domain })
H.Stub("ServerScriptService/GlobalServer/Network", { Server = domain, Client = domain })
local function last(name: string): { any }?
	for i = #told, 1, -1 do
		if told[i][1] == name then return told[i] end
	end
	return nil
end
local function countOf(name: string): number
	local count = 0
	for _, one in told do
		if one[1] == name then
			count += 1
		end
	end
	return count
end

local players: { any } = { { Name = "A", UserId = 1, Parent = true } }
H.StubService("Players", {
	GetPlayers = function()
		return players
	end,
})
local held: { [string]: { At: vector, Radius: number } } = {}
H.Stub("ServerScriptService/Server/Utils/mapRoom", {
	Hold = function(key: string, at: vector, radius: number)
		held[key] = { At = at, Radius = radius }
	end,
	Free = function(key: string)
		held[key] = nil
	end,
	IsClear = function()
		return true
	end,
})
-- How far the trader's stall is set up from its own place.
local stallBy: any = nil
H.Stub("ServerScriptService/Server/Utils/arenaMap", {
	MoveStall = function(by: any)
		stallBy = by
	end,
})
-- He comes: told as BossIntroService tells it.
local heComes: { () -> () } = {}
H.Stub("ServerScriptService/Server/Services/BossIntroService", {
	OnArriving = {
		Connect = function(_, fn)
			table.insert(heComes, fn)
		end,
	},
})
H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function()
	return nil
end)
local paid = 0
H.Stub("ServerScriptService/Server/Services/EconomyService", {
	AddGold = function(_, amount: number)
		paid += amount
	end,
})

local isBoss, isRest = false, false
local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
NavService.Reset()
local jecs = H.require("ReplicatedStorage/Packages/jecs")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local breakerTune = H.require("ReplicatedStorage/Shared/Utils/breakerTune")
local bravoOut = H.require("ReplicatedStorage/Shared/Utils/bravoOut")
local function sites(crystals: { vector }): { any }
	local out = {}
	for who, at in crystals do
		out[who] = Vector3.new(at.x, at.y, at.z)
	end
	return out
end
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local TutorialCore = H.require("ReplicatedStorage/Shared/Core/TutorialCore")
local hash = EnemiesCore.EnemiesSpatialHash
hash:Reset()

local bodies: { [any]: any } = {}
local random = H.Random.new(tonumber(process.env.SEED) or 3)
local RoundService: any = {
	MapName = "FossilDig",
	Difficulty = "Normal",
	Round = 1,
	State = 1,
	ERoundState = { Idle = 0, Preparing = 1, Fighting = 2, Resting = 3 },
	IsBossTime = function()
		return isBoss
	end,
	IsRestTime = function()
		return isRest
	end,
	MakeRoom = function()
		return true
	end,
	HoldBossArrival = function() end,
	PickSpawnPosition = function()
		return spotOf(walked[random:NextInteger(1, #walked)])
	end,
}
H.Stub("ServerScriptService/Server/Services/RoundService", RoundService)

local function signal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
		end,
		Fire = function(_, ...)
			for _, fn in listeners do
				fn(...)
			end
		end,
	}
end
local removing = signal()
local takers = {}
local bossDamage: { [any]: number } = {}
local nextId = 10
local dealtBy: { [any]: number } = {}
local EnemiesService: any = { OnEnemyRemoving = removing, OVERKILL_DAMAGE_RATIO = 2 }
function EnemiesService.HasRoom()
	return true
end
function EnemiesService.Room(data: any)
	return data
end
function EnemiesService.ShowBodyToEveryone() end
function EnemiesService.BossDamage()
	return bossDamage
end
function EnemiesService.AddKillTaker(fn: any)
	table.insert(takers, fn)
end
function EnemiesService.Spawn(id: number, at: vector, healthScale: number?)
	local data = DataCore.Enemies.ById[id]
	nextId += 1
	local size = data.CollisionSize
	local half = vector.create(size.X / 2, size.Y / 2, size.Z / 2)
	local health = data.BaseMaxHealth * (healthScale or 1)
	local body = EnemyWorld:entity()
	EnemyWorld:set(body, Components.Position, at)
	EnemyWorld:set(body, Components.InstanceId, nextId)
	EnemyWorld:set(body, Components.Data, data)
	EnemyWorld:set(body, Components.MaxHealth, health)
	EnemyWorld:set(body, Components.CurrentHealth, health)
	EnemyWorld:add(body, Tags.Enemy)
	hash:AddAABB(body, at, half)
	bodies[body] = nextId
	return nextId, body
end
local function remove(body: any)
	if not bodies[body] then return end
	removing:Fire(body, true)
	hash:Remove(body)
	bodies[body] = nil
	EnemyWorld:delete(body)
end
local function kill(body: any, killer: any?)
	if not bodies[body] then return end
	for _, taker in takers do
		taker(body, EnemyWorld:get(body, Components.Data), EnemyWorld:get(body, Components.Position), killer)
	end
	remove(body)
end
function EnemiesService.Kill(_, body: any)
	kill(body, nil)
end
function EnemiesService.KillMultiple(_, list: { any })
	for _, body in list do
		kill(body, nil)
	end
end
function EnemiesService.Damage(by: any, body: any, damage: number)
	if not bodies[body] then return end
	dealtBy[by] = (dealtBy[by] or 0) + damage
	local left = EnemyWorld:get(body, Components.CurrentHealth) - damage
	if left <= 0 then
		kill(body, players[1])
	else
		EnemyWorld:set(body, Components.CurrentHealth, left)
	end
end
H.Stub("ServerScriptService/Server/Services/EnemiesService", EnemiesService)

-- The squad: a root moved about by the checks, its node kept in its field.
local function newPlayer(id: number, at: vector): any
	local entity = World:entity()
	local root = {
		Position = Vector3.new(at.x, at.y + 3, at.z),
		AssemblyLinearVelocity = Vector3.zero,
		Size = Vector3.new(2, 2, 1),
	}
	World:set(entity, Components.HumanoidRootPart, root)
	World:set(entity, Components.Humanoid, { HipHeight = 2 })
	World:set(entity, Components.InstanceId, id)
	World:set(entity, Components.CurrentHealth, 100)
	World:add(entity, Tags.Character)
	World:add(entity, Tags.Alive)
	return { Entity = entity, Root = root, Id = id }
end
local function put(one: any, at: vector)
	one.Root.Position = Vector3.new(at.x, at.y + 3, at.z)
	NavService.SetCharacterNode(one.Id, ArenaCore.NodeAt(nav, at.x, at.y + 0.5, at.z, 2))
end
local start = vector.create(spawnAt.X, ArenaCore.GetFloorY(spawnAt.X, spawnAt.Z), spawnAt.Z)
local first = newPlayer(1, start)
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterEntityFromPlayer", function(player: any)
	return if player == players[1] then first.Entity else nil
end)
put(first, start)

local Bravo = H.require("ServerScriptService/Server/Services/MissionsService/Kinds/Bravo")
local Troopers = H.require("ServerScriptService/Server/Services/MissionsService/Troopers")

local DT = 1 / 20
local function step(seconds: number, each: (() -> ())?, by: number?)
	local dt = by or DT
	for _ = 1, math.max(math.round(seconds / dt), 1) do
		clock += dt
		TimeCore.GameClock = clock
		NavService.Step()
		Bravo.Step(clock, dt)
		if each then each() end
	end
end
local function carriers(): { any }
	local message = last("BravoCarriers")
	local out = {}
	for body, id in bodies do
		if message and table.find(message[3], id) then table.insert(out, body) end
	end
	return out
end
local function clearBodies()
	local all = {}
	for body in bodies do
		table.insert(all, body)
	end
	for _, body in all do
		remove(body)
	end
end

-- ============================== Where they stand

step(1)
local set = last("BravoSet")
check(set ~= nil, "the four are told of before the first wave")
assert(set, "nothing was told")
local crystals, breaker = set[3], set[5]
check(#crystals == 4 and set[7] == -1, "four crystals, the breaker not on its way")
check(countOf("BravoSet") == 1, "told once")
for who, at in crystals do
	check(math.abs(ArenaCore.GetFloorY(at.x, at.z) - at.y) < 0.6, `crystal {who} is on the floor`)
	-- Where he stands as his scenes end (StoryScenesCore's BRAVO_STAGES), with his room round him.
	check(flat(at, vector.create(-114, 0, 0)) > 30, `crystal {who} is off the T-Rex's scenes' ground`)
	check(flat(at, breaker) > 30, `crystal {who} is well off the breaker`)
end
-- As the tutorial leaves them: 70 west of the bones, strung out toward them (TutorialService/Field).
local heap = (map:FindFirstChild("TRexFossil", true) :: any).PrimaryPart.CFrame.Position
local left = TutorialCore.BravoCrystals(Vector3.new(heap.X - 70, 22, heap.Z), Vector3.new(heap.X, 22, heap.Z))
for who, spot in left do
	check(
		flat(vector.create(spot.At.X, 0, spot.At.Z), crystals[who]) < 1,
		`crystal {who} is where the tutorial left it`
	)
end
check(stallBy ~= nil and stallBy.Magnitude > 40, "the trader's stall is out of their way")
-- The hole he hid in, open until he comes: walled for the crowd and held, and the squad and the first wave clear of it.
local StoryScenesCore = H.require("ReplicatedStorage/Shared/Core/StoryScenesCore")
local EStoryScenes = H.require("ReplicatedStorage/Types/Enums/EStoryScenes")
local den = StoryScenesCore.HoleOn(EStoryScenes.BrokenOpening, "FossilDig")
local denNode = ArenaCore.NodeAt(nav, den.X, den.Y + 0.5, den.Z, 2)
check(buffer.readu8(NavService.Blocked, denNode) ~= 0, "the crowd walks over his open hole")
check(held.BravoDen ~= nil, "nothing holds the floor round his hole")
for who, at in crystals do
	check(flat(at, vector.create(den.X, 0, den.Z)) > 30, `crystal {who} is well off his hole`)
end
-- Nothing between the ray and the one it opens but those already open.
for i, who in breakerTune.ORDER do
	local at = crystals[who]
	local way = vector.normalize(vector.create(at.x - breaker.x, 0, at.z - breaker.z))
	for j = i + 1, #breakerTune.ORDER do
		local other = crystals[breakerTune.ORDER[j]]
		local offset = vector.create(other.x - breaker.x, 0, other.z - breaker.z)
		local along = vector.dot(offset, way)
		if along > flat(at, breaker) then continue end
		local past = vector.magnitude(offset - way * along)
		check(past > 3.5, `the ray to {who} is clear of {breakerTune.ORDER[j]} ({math.floor(past * 10) / 10} studs)`)
	end
end
for out = 0, breakerTune.HOLD do
	for turn = 0, 15 do
		local a = turn * math.pi / 8
		local y = ArenaCore.GetFloorY(breaker.x + math.cos(a) * out, breaker.z + math.sin(a) * out)
		if not y or math.abs(y - breaker.y) > 1 then
			check(false, `the breaker's floor is not level {out} studs out`)
			break
		end
	end
end
check(held.BravoCrystal1 ~= nil and held.Breaker ~= nil, "their floor is held")
check(not Bravo.Start(1), "no stage before the breaker is down")

RoundService.State = RoundService.ERoundState.Fighting
step(12)
check(Bravo.Start(1) == true, "a stage once it is down")

-- ============================== A stage

step(0.2)
check(#carriers() == 3, `three carriers at once ({#carriers()})`)
-- One taken off the map with no kill comes again.
remove(carriers()[1])
step(2.5)
check(#carriers() == 3, "a carrier taken off the map comes again")
check(countOf("BravoPiece") == 0, "and brings no piece")
isBoss = true
remove(carriers()[1])
step(4)
check(#carriers() == 2, "none comes under a boss")
isBoss = false
step(1)
check(#carriers() == 3, "and it comes once he is gone")
Bravo.SendState(players[1])
check((last("BravoSet") :: any)[7] == 0, "a late joiner sees the breaker standing")

for n = 1, 3 do
	kill(carriers()[1], players[1])
	check((last("BravoPiece") :: any)[3] == n, `piece {n} is told`)
	step(0.5)
end
check(countOf("BravoOpening") == 0, "it does not open before the last piece is in")
step(breakerTune.FLY_SECONDS)
check(countOf("BravoOpening") == 1, "it opens once it is")
check(Bravo.Done() == 0, "nobody is out yet")
step(breakerTune.OPENS_AT - 1)
local raised = 0
for _, one in told do
	if one[1] == "BravoRaised" then
		raised += #one[4]
	end
end
check(raised >= 12, `the crystals raise the dead meanwhile ({raised})`)
local lastDead = raised
print(`an opening raises {raised} bodies for one player`)
step(2)
check(Bravo.Done() == 1 and not Bravo.IsOn(), "the first is out and the stage over")
check(paid > 0, "and paid")
step(4)
local brooding = 0
for _ in bodies do
	brooding += 1
end
check(brooding == 0, `its dead went with it ({brooding} left)`)

-- ============================== A trooper with the squad, all over the map

local function where(index: number): vector?
	local moves = last("BravoMoves")
	if not moves then return nil end
	local i = table.find(moves[3], index)
	return if i then moves[4][i] else nil
end
check(where(1) ~= nil, "the trooper out is told of")
step(12)
local at = where(1) :: vector
check(flat(at, start) < 14, `Reyes comes to the player across the map ({math.floor(flat(at, start))} studs off)`)

for _ = 1, 3 do
	local index = #breakerTune.ORDER
	index = Bravo.Done() + 1
	Bravo.Start(index)
	step(0.2)
	for _, body in carriers() do
		kill(body, players[1])
	end
	local before = #told
	step(breakerTune.FLY_SECONDS + breakerTune.OPENS_AT - 0.5)
	-- Each crystal angrier than the last (breakerTune.ANGER), the last two answering the ray with a Colossus.
	local dead, answers = 0, {}
	for i = before + 1, #told do
		local one = told[i]
		if one[1] ~= "BravoRaised" then continue end
		if one[5] then
			table.insert(answers, one[4][1])
		else
			dead += #one[4]
		end
	end
	local anger = breakerTune.ANGER[index]
	check(dead > lastDead, `crystal {index} raises more than the one before ({dead} after {lastDead})`)
	check(dead <= anger.Most + anger.Count, `and no more than may stand ({dead})`)
	lastDead = dead
	check(#answers == #anger.Answers, `it answers {#anger.Answers} strikes ({#answers})`)
	local giants = 0
	for body in bodies do
		if EnemyWorld:get(body, Components.Data).Name == "Stone Colossus" then
			giants += 1
		end
	end
	check(giants == #anger.Answers, `each with a Colossus ({giants})`)
	local set = last("BravoSet") :: any
	local foot, breaker = set[3][breakerTune.ORDER[index]], set[5]
	for _, spot in answers do
		local toward, off = breaker - foot, vector.create(spot.x - foot.x, 0, spot.z - foot.z)
		local flatWay = vector.normalize(vector.create(toward.x, 0, toward.z))
		local ahead = vector.dot(off, flatWay)
		local clear = vector.magnitude(off - flatWay * ahead)
		check(ahead < 0 or clear >= 9.9, `the crack keeps off the ray ({math.floor(clear)} studs)`)
		check(vector.magnitude(off) < 26, "and near its crystal")
	end
	if index == 3 then
		-- The squad has brought the strike's one down.
		for body in table.clone(bodies) do
			if EnemyWorld:get(body, Components.Data).Name == "Stone Colossus" then remove(body) end
		end
	end
	step(0.8)
	if index == 3 then
		-- (Its own: not a strike's.)
		local comes = last("BravoRaised") :: any
		check(comes[5] == true and comes[3] == 2, "a Colossus comes for Doc, told as he is out")
	end
	step(0.7)
	giants = 0
	for body in bodies do
		if EnemyWorld:get(body, Components.Data).Name == "Stone Colossus" then
			giants += 1
		end
	end
	if index == 4 then
		-- The dead come up round Kane and Doc, and are still there as they run at each other.
		local dap = bravoOut.Dap(bravoOut.Site(sites(set[3]), set[4], Vector3.new(set[5].x, set[5].y, set[5].z)))
		local middle = vector.create(dap.Middle.X, dap.Middle.Y, dap.Middle.Z)
		local function round(): number
			local count = 0
			for body in bodies do
				if flat(EnemyWorld:get(body, Components.Position), middle) < 26 then
					count += 1
				end
			end
			return count
		end
		step(bravoOut.DAP - 1.5 + 0.5 - 0.3)
		local before = round()
		check(before >= 6, `the dead come up round their dap ({before})`)
		check(flat(where(4) :: vector, middle) < 8, "Doc is there for it")
		step(1)
		check(round() == 0, `and its blast takes them ({round()} left)`)
	end
	step(4)
	if index == 3 then
		check(giants == 1, "Doc's stays for the squad")
		step(4)
		local crystal = set[3][2]
		local off = flat(where(4) :: vector, crystal)
		check(off < 15, `Doc stays by Kane's crystal ({math.floor(off)} studs)`)
	end
	if index == 4 then
		giants = 0
		for body in bodies do
			if EnemyWorld:get(body, Components.Data).Name == "Stone Colossus" then
				giants += 1
			end
		end
		check(giants == 0, `the last burst takes every one ({giants} left)`)
	end
	clearBodies()
	check(Bravo.Done() == index, `number {index} is out`)
end
check(Troopers.Count() == 4, "all four are out")
check(held.BravoCrystal1 == nil and held.BravoCrystal3 == nil, "their floor is free")
check(stallBy.Magnitude > 40, "and the trader's stall is still off what he left there")
step(20)

-- The player runs from place to place, each reached by a body: every trooper keeps up and never leaves the floor.
local worst, late, wedged = 0, 0, 0
local spots = tonumber(process.env.RUNS) or 24
local player = start
for _ = 1, spots do
	local goal = spotOf(walked[random:NextInteger(1, #walked)])
	-- Down the goal's own field, a step at a time, at a player's run.
	local field = NavService.DistTo(nav, ArenaCore.NodeAt(nav, goal.x, goal.y + 0.5, goal.z, 2))
	for _ = 1, 400 do
		local node = ArenaCore.NodeAt(nav, player.x, player.y + 0.5, player.z, 2)
		local best, bestDist = node, buffer.readu32(field, node * 4)
		for d = 1, 8 do
			local link = ArenaCore.Link(nav, node, d)
			if link == ArenaCore.NO_NODE then continue end
			local dist = buffer.readu32(field, link * 4)
			if dist < bestDist then
				best, bestDist = link, dist
			end
		end
		if best == node then break end
		player = spotOf(best)
		put(first, player)
		step(nav.CellSize / 22, nil, 0.1)
		for index = 1, 4 do
			worst = math.max(worst, flat(where(index) :: vector, player))
		end
	end
	step(5)
	for index = 1, 4 do
		local here = where(index) :: vector
		if flat(here, player) > 16 then
			late += 1
			if process.env.LOG == "1" then
				local node = ArenaCore.NodeAt(nav, here.x, here.y + 0.5, here.z, 2)
				local field = NavService.CharacterFields[1]
				local dist = if node ~= ArenaCore.NO_NODE then buffer.readu32(field.Dist, node * 4) else -1
				print(
					string.format(
						"late: %d at %.1f %.1f %.1f (node %d, %d to go), the player at %.1f %.1f %.1f",
						index,
						here.x,
						here.y,
						here.z,
						node,
						dist,
						player.x,
						player.y,
						player.z
					)
				)
			end
		end
		local node = ArenaCore.NodeAt(nav, here.x, here.y + 0.5, here.z, 1)
		if node == ArenaCore.NO_NODE then
			wedged += 1
		end
	end
end
print(
	`{spots} runs over the map: at worst {math.floor(worst)} studs behind, {late} of {spots * 4} not back 5 s after one`
)
check(late == 0, `{late} troopers did not come back to the player`)
check(wedged == 0, `{wedged} were off the floor`)

-- ============================== What they deal

for _, wave in { 3, 9, 15 } do
	RoundService.Round = wave
	table.clear(dealtBy)
	clearBodies()
	-- The squad kills a crowd at a steady pace: `pace` bodies a second, more kept coming.
	local basic = DataCore.Enemies.ById[1]
	local scale = H.require("ReplicatedStorage/Shared/Core/RoundCore").GetScales(wave)
	local squad, due = 0, 0
	local pace = 3
	step(45, function()
		local count = 0
		for _ in bodies do
			count += 1
		end
		for _ = count, 30 do
			local a = random:NextNumber(0, 6.28)
			local x, z = player.x + math.cos(a) * 20, player.z + math.sin(a) * 20
			local y = ArenaCore.GetFloorY(x, z)
			if y then EnemiesService.Spawn(1, vector.create(x, y, z), scale) end
		end
		due += pace * DT
		while due >= 1 do
			due -= 1
			local body = next(bodies)
			if body then
				squad += basic.BaseMaxHealth * scale
				kill(body, players[1])
			end
		end
	end)
	local theirs = 0
	for _, dealt in dealtBy do
		theirs += dealt
	end
	local share = theirs / squad
	print(`wave {wave}: the four deal {math.floor(share * 100)}% of what the squad does`)
	check(share > 0.28 and share < 0.48, `wave {wave}: the four deal about 40% of it ({math.floor(share * 100)}%)`)
end

-- ============================== He comes

for _, fn in heComes do
	fn()
end
check(buffer.readu8(NavService.Blocked, denNode) == 0, "he is out and his old hole is still walled")
check(held.BravoDen == nil, "he is out and his old hole is still held")

-- ============================== Taken off, and again

isRest = true
table.clear(dealtBy)
step(3)
check(next(dealtBy) == nil, "they hold their fire in a rest")
isRest = false
Bravo.Reset()
check(next(held) == nil, "nothing is held once it is taken off")
check(Troopers.Count() == 0 and Bravo.Done() == 0, "and nobody is out")
local walled = 0
for node = 0, nav.NodeCount - 1 do
	if buffer.readu8(NavService.Blocked, node) ~= 0 then
		walled += 1
	end
end
check(walled == 0, `no floor is left walled ({walled} nodes)`)
step(12)
check(Bravo.Start(1) == true, "and it plays again")
step(0.2)
Bravo.Sink()
check(Bravo.Done() == 1, "the console ends a stage")

print(if failed == 0 then `all {checks} checks passed` else `{failed} of {checks} failed`)
process.exit(if failed == 0 then 0 else 1)
