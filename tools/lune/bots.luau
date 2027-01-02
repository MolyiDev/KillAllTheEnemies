-- A party's bots (BotsService, its Hands, Utils/gunners and EmotesService, the real files) on a map's real floor and
-- flowfields, with the engine, the network and the other services stood in for: that they come down, keep up with a player
-- over the whole map, deal their share of what the squad does and no more, with Bravo's four beside them too, climb their
-- ladder behind their player and never ahead, cast now and then, answer a dap, rock paper scissors, a wave and a dance, leave
-- a hand to a teammate first, hold one out themselves, and are gone with the run. Also who a bot is (BotsCore). Run after
-- changing any of them:
--
--     lune run tools/lune/bots.luau "$PWD" <map.rbxm>     (Assets/effects/core/maps has both)
--
-- RUNS (12) is how many runs over the map they follow, SEED which.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
local floorsOf = require("../maps/floors")
local Vector3 = roblox.Vector3

local checks, failed = 0, 0
local function check(isRight: any, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print(`FAILED: {what}`)
end

H.Seed = tonumber(process.env.SEED) or 7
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

-- ============================== The stand-ins

local told: { { any } } = {}
local heard: { [string]: any } = {}
local function network(isServer: boolean)
	return setmetatable({}, {
		__index = function(_, domain: string)
			return setmetatable({}, {
				__index = function(_, name: string)
					return {
						On = function(fn)
							if not isServer then heard[name] = fn end
						end,
						Fire = function(_, ...)
							table.insert(told, { name, ... })
						end,
						FireAll = function(...)
							table.insert(told, { name, ... })
						end,
					}
				end,
			})
		end,
	})
end
local both = { Server = network(true), Client = network(false) }
H.Stub("ServerScriptService/GlobalServer/NetworkMeta", both)
H.Stub("ServerScriptService/GlobalServer/Network", both)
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

local A = { Name = "A", DisplayName = "A", UserId = 1, Parent = true }
local B = { Name = "B", DisplayName = "B", UserId = 2, Parent = true }
local players: { any } = { A }
-- The friends of the next host asked about, a page at a time (nil: no answer).
local friendPages: any = {}
-- What each has saved, and who of their friends is here.
local saves: { [any]: any } = { [A] = {} }
local friendsHere: { [any]: any } = {}
H.StubService("Players", {
	GetPlayers = function()
		return players
	end,
	GetPlayerByUserId = function()
		return nil
	end,
	GetFriendsAsync = function()
		local pages, at = assert(friendPages, "no answer"), 1
		local read: any = { IsFinished = #pages <= 1 }
		function read.GetCurrentPage()
			return pages[at] or {}
		end
		function read.AdvanceToNextPageAsync()
			at += 1
			read.IsFinished = at >= #pages
		end
		return read
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function()
	return nil
end)
local beats: { (number) -> () } = {}
H.StubService("RunService", {
	Heartbeat = {
		Connect = function(_, fn)
			table.insert(beats, fn)
		end,
	},
	IsStudio = function()
		return true
	end,
	IsServer = function()
		return true
	end,
	IsClient = function()
		return false
	end,
})

-- Lune's own Part does not take its Position from its CFrame.
H.Env.Instance = {
	new = function(): any
		return setmetatable({ Destroy = function() end }, {
			__index = function(self, key: string)
				return if key == "Position" then rawget(self, "CFrame").Position else nil
			end,
		})
	end,
}

local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
NavService.Reset()
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local PodCore = H.require("ReplicatedStorage/Shared/Core/PodCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local BotsCore = H.require("ReplicatedStorage/GlobalShared/Core/BotsCore")
local TutorialCore = H.require("ReplicatedStorage/Shared/Core/TutorialCore")
local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
local EmotesCore = H.require("ReplicatedStorage/GlobalShared/Core/EmotesCore")
local EEmotesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEmotesIds")
local hash = EnemiesCore.EnemiesSpatialHash
hash:Reset()
local random = H.Random.new(H.Seed)

local isRest = false
local RoundService: any = {
	Round = 3,
	State = 2,
	ERoundState = { Idle = 0, Preparing = 1, Fighting = 2, Resting = 3 },
	IsRestTime = function()
		return isRest
	end,
	OnRunBegan = signal(),
	OnRoundCleared = signal(),
	OnRestStarted = signal(),
}
H.Stub("ServerScriptService/Server/Services/RoundService", RoundService)

local bodies: { [any]: any } = {}
local takers = {}
local nextId = 10
local killedBy: { [any]: number } = {}
local dealtBots, dealtSquad = 0, 0
local isSquads = false
local EnemiesService: any = {}
function EnemiesService.BossDamage()
	return {}
end
function EnemiesService.AddKillTaker(fn: any)
	table.insert(takers, fn)
end
local function spawn(at: vector, health: number): any
	local data = DataCore.Enemies.ById[1]
	nextId += 1
	local size = data.CollisionSize
	local body = EnemyWorld:entity()
	EnemyWorld:set(body, Components.Position, at)
	EnemyWorld:set(body, Components.InstanceId, nextId)
	EnemyWorld:set(body, Components.Data, data)
	EnemyWorld:set(body, Components.MaxHealth, health)
	EnemyWorld:set(body, Components.CurrentHealth, health)
	EnemyWorld:add(body, Tags.Enemy)
	hash:AddAABB(body, at, vector.create(size.X / 2, size.Y / 2, size.Z / 2))
	bodies[body] = nextId
	return body
end
local function kill(body: any, killer: any)
	if not bodies[body] then return end
	for _, taker in takers do
		taker(body, EnemyWorld:get(body, Components.Data), EnemyWorld:get(body, Components.Position), killer)
	end
	killedBy[killer] = (killedBy[killer] or 0) + 1
	hash:Remove(body)
	bodies[body] = nil
	EnemyWorld:delete(body)
end
-- A bot's blow with no player's name on it: what it kills pays nobody, a boss's chest and equipment with it.
local dealtForNobody = 0
-- What their player's Damage card and equipment make of every blow in their name, a bot's too (EnemiesService.scalesOf).
local boost = 1
function EnemiesService.BoostOn()
	return boost
end
function EnemiesService.Damage(by: any, body: any, damage: number)
	if not bodies[body] then return end
	damage *= boost
	local left = EnemyWorld:get(body, Components.CurrentHealth)
	-- What is dealt past its last health is nobody's.
	local dealt = math.min(damage, left)
	if not by and not isSquads then
		dealtForNobody += dealt
	end
	if isSquads then
		dealtSquad += dealt
	else
		dealtBots += dealt
	end
	if left - damage <= 0 then
		kill(body, A)
	else
		EnemyWorld:set(body, Components.CurrentHealth, left - damage)
	end
end
H.Stub("ServerScriptService/Server/Services/EnemiesService", EnemiesService)

local entities: { [any]: any } = {}
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterEntityFromPlayer", function(player: any)
	local one = entities[player]
	return if one then one.Entity else nil
end)
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getPlayerFromCharacterEntity", function(entity: any)
	for player, one in entities do
		if one.Entity == entity then return player end
	end
	return nil
end)
local function newBody(player: any, id: number, at: vector)
	local entity = World:entity()
	local root = {
		Position = Vector3.new(at.x, at.y + 3, at.z),
		CFrame = { LookVector = Vector3.new(0, 0, -1) },
		AssemblyLinearVelocity = Vector3.zero,
		Size = Vector3.new(2, 2, 1),
	}
	World:set(entity, Components.HumanoidRootPart, root)
	World:set(entity, Components.Humanoid, { HipHeight = 2 })
	World:set(entity, Components.InstanceId, id)
	World:set(entity, Components.CurrentHealth, 100)
	World:set(entity, Components.MaxHealth, 100)
	World:add(entity, Tags.Character)
	World:add(entity, Tags.Alive)
	entities[player] = { Entity = entity, Root = root, Id = id }
end
local function put(player: any, at: vector)
	local one = entities[player]
	one.Root.Position = Vector3.new(at.x, at.y + 3, at.z)
	NavService.SetCharacterNode(one.Id, ArenaCore.NodeAt(nav, at.x, at.y + 0.5, at.z, 2))
end
local start = vector.create(spawnAt.X, ArenaCore.GetFloorY(spawnAt.X, spawnAt.Z), spawnAt.Z)
newBody(A, 1, start)
put(A, start)

-- Where each one's camera looks.
H.Stub("ServerScriptService/Server/Services/AOIService", {
	GetCameraLook = function(player: any)
		return entities[player].Root.CFrame.LookVector
	end,
})
local casts: { { At: number, By: number, Damage: number? } } = {}
H.Stub("ServerScriptService/GlobalServer/Services/AbilityService", {
	CastAs = function(caster: any, ability: any): boolean
		table.insert(casts, { At = clock, By = caster.InstanceId, Damage = ability.Damage })
		return true
	end,
})
local pods = {}
H.Stub("ServerScriptService/Server/Services/PodService", {
	PlacesBeside = function(count: number)
		table.clear(pods)
		for index = 1, count do
			pods[index] = PodCore.Frame(Vector3.new(start.x + index * 12, start.y, start.z), 0)
		end
		return pods
	end,
})
local steps: { [any]: number } = { [A] = 1, [B] = 1 }
H.Stub("ServerScriptService/Server/Services/WeaponService", {
	StepOf = function(player: any): number
		return steps[player]
	end,
})
for _, name in { "AnalyticsEventsService", "VisitsService", "PurchasesService" } do
	H.Stub(
		`ServerScriptService/GlobalServer/Services/{name}`,
		setmetatable({}, {
			__index = function(_, key: string)
				return if string.match(key, "^On%u") then signal() else function() end
			end,
		})
	)
end
local owned = setmetatable({}, {
	__index = function()
		return true
	end,
})
H.Stub("ServerScriptService/GlobalServer/Services/DatabaseService", {
	OnProfileChanged = signal(),
	Get = function(player: any)
		-- Everybody owns what they play here.
		if not player then return nil end
		local profile = table.clone(saves[player] or {})
		profile.Emotes = { Granted = owned }
		return profile
	end,
	Update = function(player: any, mutate: any)
		return mutate(saves[player])
	end,
})
H.Stub("ServerScriptService/Server/Services/EconomyService", {
	FriendsHere = function(player: any)
		return friendsHere[player] or {}
	end,
})
local botFriends = H.require("ServerScriptService/GlobalServer/Utils/botFriends")
local unsavedRun = H.require("ServerScriptService/Server/Utils/unsavedRun")
local EmotesService = H.require("ServerScriptService/GlobalServer/Services/EmotesService")
if EmotesService.OnStart then EmotesService.OnStart() end
local blasts = 0
EmotesService.SetField({
	Standing = function(player: any)
		local one = entities[player]
		return if one then one.Root else nil
	end,
	Turn = function()
		return RoundService.Round
	end,
	Met = function() end,
	Blast = function(one: any, two: any)
		blasts += 1
	end,
})
local Troopers = H.require("ServerScriptService/Server/Services/MissionsService/Troopers")
local BotsService = H.require("ServerScriptService/Server/Services/BotsService")
BotsService.OnStart()

local DT = 1 / 20
local function step(seconds: number, each: (() -> ())?)
	for _ = 1, math.max(math.round(seconds / DT), 1) do
		clock += DT
		TimeCore.GameClock = clock
		NavService.Step()
		for _, beat in beats do
			beat(DT)
		end
		Troopers.Step(clock, DT, false)
		if each then each() end
	end
end
local function where(index: number): vector?
	local moves = last("Moves")
	local i = if moves then table.find(moves[2], index) else nil
	return if moves and i then moves[3][i] else nil
end

-- ============================== Who they are

local classes, gunSets = {}, {}
for _ = 1, 300 do
	classes[BotsCore.DrawClass(random, {})] = true
	local guns = BotsCore.DrawGuns(random)
	check(#guns == #GunsCore.LADDER_PRICES, `a gun a tier ({#guns})`)
	for tier, id in guns do
		local gun = DataCore.Weapons.ById[id]
		check(gun and gun.Tier == tier and gun.Enabled and not gun.Bundle, `tier {tier}'s gun is one of it`)
		gunSets[id] = true
	end
end
local classCount, gunCount = 0, 0
for id in classes do
	classCount += 1
	check(BotsCore.AbilityOf(id) ~= nil and BotsCore.AbilityOf(id).Cooldown ~= nil, `class {id} has an ability to cast`)
end
for _ in gunSets do
	gunCount += 1
end
print(`{classCount} classes and {gunCount} guns drawn`)
check(classCount >= 4 and gunCount >= 10, "the bots differ")
local taken = {}
for _ = 1, 3 do
	local class = BotsCore.DrawClass(random, taken)
	check(not table.find(taken, class), "no two of a party in one class")
	table.insert(taken, class)
end

-- Who is drawn: the friends its host plays with the most, in order; the recruits once none is left; and Bravo's four, as
-- likely as a recruit, only for a host with no friends who freed them.
local FREED = { Missions = { Bravo = { IsDone = true } } }
local DRAWS = 6000
-- A host whose friends Roblox lists as `ids` (nil: it does not answer), with `save`.
local function hostWith(ids: { number }?, save: any): any
	local host = { UserId = 999, Name = "Host", Parent = true }
	saves[host] = save
	friendPages = if ids then {} else nil
	for index, id in ids or {} do
		local page = math.ceil(index / 50)
		friendPages[page] = friendPages[page] or {}
		table.insert(friendPages[page], { Id = id, DisplayName = `Friend{id}` })
	end
	botFriends.FetchAsync(host)
	return host
end
local function partyOf(host: any, count: number, mission: string?): string
	local party, names = {}, {}
	for spot = 1, count do
		party[spot] = botFriends.Draw(host, party, mission)
		names[spot] = if party[spot] then party[spot].Name else "nobody"
	end
	return table.concat(names, " ")
end
local function tally(host: any, people: number, what: string, mission: string?, isBravoOnly: boolean?)
	local drawn, count = {}, 0
	for _ = 1, DRAWS do
		local bot = botFriends.Draw(host, {}, mission, isBravoOnly)
		drawn[bot.Name] = (drawn[bot.Name] or 0) + 1
	end
	for name, times in drawn do
		count += 1
		local expected = DRAWS / people
		check(math.abs(times - expected) < 5 * math.sqrt(expected), `{what}: {name} came {times} times of {expected}`)
	end
	check(count == people, `{what}: {count} people, not {people}`)
end
local function said(host: any, count: number, wanted: string, what: string)
	local came = partyOf(host, count, "Crystals")
	check(came == wanted, `{what}: {came}, not {wanted}`)
end
said(hostWith({ 7, 3, 9, 5 }, FREED), 3, "Friend7 Friend3 Friend9", "with nothing counted, in Roblox's order")
local counted = { Missions = FREED.Missions, PlayedWith = { ["5"] = 40, ["9"] = 12, ["77"] = 900 } }
said(hostWith({ 7, 3, 9, 5 }, counted), 4, "Friend5 Friend9 Friend7 Friend3", "the ones played with the most first")
local many = {}
for id = 1, 180 do
	many[id] = id
end
said(
	hostWith(many, { PlayedWith = { ["170"] = 3 } }),
	2,
	"Friend170 Friend1",
	"a counted one far down the list is found"
)
local picky = hostWith({ 7, 3, 9, 5 }, FREED)
botFriends.SendAway(picky, botFriends.Draw(picky, {}, "Crystals") :: any)
said(picky, 4, "Friend3 Friend9 Friend5 Friend7", "one sent away comes back last")
for _ = 1, 200 do
	local party = partyOf(hostWith({ 7 }, FREED), 3, "Crystals")
	check(string.match(party, "^Friend7 ") ~= nil, "the only friend first")
	for _, own in BotsCore.BRAVO do
		check(not string.find(party, own.Name), `{own.Name} never comes to a host with a friend`)
	end
end
tally(hostWith({}, FREED), 7, "no friends, Bravo freed", "Crystals")
tally(hostWith({}, {}), 3, "no friends, Bravo not freed", "Crystals")
tally(hostWith({}, FREED), 3, "on the mission that frees them", "Bravo")
tally(hostWith(nil, FREED), 3, "Roblox did not answer", "Crystals")
tally(hostWith({ 7, 3 }, {}), 4, "Bravo alone, from the console", "Crystals", true)
local lonely = hostWith({}, FREED)
for _ = 1, 200 do
	local party, seen = {}, {}
	for spot = 1, BotsCore.MOST do
		local bot = botFriends.Draw(lonely, party, "Crystals") :: any
		check(not seen[bot.Name], "nobody twice")
		seen[bot.Name], party[spot] = true, bot
		local own = BotsCore.OURS[bot.Recruit]
		if own.Gun then
			check(#bot.Guns == 1 and bot.Guns[1] == own.Gun, `{own.Name} has their own gun`)
			check(BotsCore.AbilityOf(bot.Class).Name == "Decoy", `{own.Name} is a soldier`)
		end
	end
end

-- The waves counted: with whom, and never more than a save keeps.
local save: any = {}
for _ = 1, 3 do
	BotsCore.CountWave(save, { 11, 12 })
end
BotsCore.CountWave(save, { 12 })
check(save.PlayedWith["11"] == 3 and save.PlayedWith["12"] == 4, "a wave is counted with each friend there")
for id = 100, 100 + BotsCore.MOST_PLAYED_WITH do
	BotsCore.CountWave(save, { id })
end
local kept = 0
for _ in save.PlayedWith do
	kept += 1
end
check(kept == BotsCore.MOST_PLAYED_WITH and save.PlayedWith["12"] == 4, `{kept} kept, the most played with among them`)
friendsHere[A] = { [B] = true }
RoundService.OnRoundCleared:Fire(3)
RoundService.OnRoundCleared:Fire(4)
check(saves[A].PlayedWith["2"] == 2, "each wave a run clears is counted")
unsavedRun.IsOn = true
RoundService.OnRoundCleared:Fire(5)
check(saves[A].PlayedWith["2"] == 2, "but the tutorial's")
unsavedRun.IsOn = false
friendsHere[A] = nil

for index, own in BotsCore.BRAVO do
	local gun = DataCore.Weapons.ById[own.Gun]
	check(gun and gun.Enabled and own.Face == index, `{own.Name}'s gun and face`)
	check(string.upper(own.Name) == TutorialCore.BRAVO[index], `{own.Name} is the tutorial's {index}`)
end

local function botsOf(count: number): { any }
	local list = {}
	for index = 1, count do
		list[index] = {
			UserId = 0,
			Recruit = index,
			Name = BotsCore.RECRUITS[index].Name,
			Class = taken[index],
			Guns = BotsCore.DrawGuns(random),
		}
	end
	return list
end

-- ============================== They land

RoundService.OnRunBegan:Fire()
check(BotsService.Count() == 0, "a party of players alone has none")
BotsService.SetParty(botsOf(3))
check(BotsService.Count() == 3, "three are in")
RoundService.OnRunBegan:Fire()
local set = last("Set") :: any
check(#set[2] == 3 and set[3] > 0, "they are told of, on their way down")
step(PodCore.REST_FALL_SECONDS + 1)
check(where(1) ~= nil and flat(where(1) :: vector, start) > 8, "none walks before it is out of its pod")
step(9)
for index = 1, 3 do
	local at = where(index) :: vector
	check(flat(at, start) < 16, `bot {index} comes to its player ({math.floor(flat(at, start))} studs)`)
end

-- ============================== Over the map

local worst, lost = 0, 0
local runs = tonumber(process.env.RUNS) or 12
local at = start
for _ = 1, runs do
	-- Down the goal's own field, a step at a time, at a player's run.
	local goal = spotOf(walked[random:NextInteger(1, #walked)])
	local field = NavService.DistTo(nav, ArenaCore.NodeAt(nav, goal.x, goal.y + 0.5, goal.z, 2))
	for _ = 1, 400 do
		local node = ArenaCore.NodeAt(nav, at.x, at.y + 0.5, at.z, 2)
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
		at = spotOf(best)
		put(A, at)
		step(nav.CellSize / 22)
		for index = 1, 3 do
			worst = math.max(worst, flat(where(index) :: vector, at))
		end
	end
	step(6)
	for index = 1, 3 do
		local here = where(index) :: vector
		if flat(here, at) > 17 then
			lost += 1
		end
		check(ArenaCore.NodeAt(nav, here.x, here.y + 0.5, here.z, 1) ~= ArenaCore.NO_NODE, "and on the floor")
	end
end
print(`{runs} runs over the map: at worst {math.floor(worst)} studs behind, {lost} of {runs * 3} not back 6 s after`)
check(lost == 0, "all of them are back beside their player")
put(A, start)
step(12)

-- ============================== Out of the way of the view

for _, turn in { 0, 90, 180, 270 } do
	local a = math.rad(turn)
	entities[A].Root.CFrame.LookVector = Vector3.new(math.sin(a), 0, math.cos(a))
	-- Two turns' worth: a place found walled is taken again.
	step(8)
	for index = 1, 3 do
		local here = where(index) :: vector
		local off = math.deg(math.atan2(here.x - start.x, here.z - start.z)) - turn
		off = math.abs((off + 180) % 360 - 180)
		check(off < 125, `bot {index} is not behind a player who looks {turn} degrees round ({off} off ahead)`)
	end
end

-- ============================== What they deal

-- A crowd round the player that never runs out, and a squad that deals `rate` a second into it.
local function fight(seconds: number, rate: number): number
	local owed = 0
	local function fill()
		local count = 0
		for _ in bodies do
			count += 1
		end
		for _ = count + 1, 40 do
			local angle = random:NextNumber(0, 2 * math.pi)
			local out = random:NextNumber(12, 26)
			local x, z = start.x + math.cos(angle) * out, start.z + math.sin(angle) * out
			spawn(vector.create(x, ArenaCore.GetFloorY(x, z, start.y + 2) or start.y, z), 60)
		end
	end
	local function each()
		fill()
		owed += rate * DT
		isSquads = true
		for body in table.clone(bodies) do
			if owed < 60 then break end
			local left = EnemyWorld:get(body, Components.CurrentHealth)
			owed -= left
			EnemiesService.Damage(nil, body, left)
		end
		isSquads = false
	end
	step(20, each)
	dealtBots, dealtSquad = 0, 0
	step(seconds, each)
	return dealtBots / math.max(dealtSquad, 1)
end
local function clearBodies()
	for body in table.clone(bodies) do
		hash:Remove(body)
		bodies[body] = nil
		EnemyWorld:delete(body)
	end
end
local shareThree = fight(40, 900)
print(`three deal {math.round(shareThree * 100)}% of what their player does`)
check(shareThree > 0.24 and shareThree < 0.48, "three deal about a third of their player's")
-- What the squad is measured to deal has their player's boosts in: a boost is not theirs a second time.
boost = 2
local shareBoosted = fight(40, 900)
boost = 1
print(`with their player at +100% damage, {math.round(shareBoosted * 100)}%`)
check(math.abs(shareBoosted - shareThree) < 0.05, "the same part of a boosted player's")
for index = 1, 4 do
	Troopers.Add(index, start, 0, 0)
end
local shareSeven = fight(40, 900)
print(`with Bravo's four too, {math.round(shareSeven * 100)}%`)
check(shareSeven > 0.4 and shareSeven < 0.95, "seven deal their shares, never feeding on each other")
Troopers.Clear()
check(killedBy[A] ~= nil and next(killedBy, next(killedBy)) == nil, "every kill is their player's")
clearBodies()

-- ============================== Their ladder

local armedBefore = countOf("Armed")
step(30)
check(countOf("Armed") == armedBefore, "none is ahead of its player")
local asked = clock
steps[A] = 3
step(4)
check(countOf("Armed") == armedBefore, "nor the moment they buy")
step(60)
check(countOf("Armed") - armedBefore == 6, `then each climbs two ({countOf("Armed") - armedBefore})`)
steps[A] = 4
step(40)
local armed = countOf("Armed")
steps[A] = 9
step(60)
check(countOf("Armed") == armed, "and stops at the ladder's end")
print(`the last gun came {math.round(clock - asked - 60)} s into it at the most`)

-- ============================== What they cast

table.clear(casts)
fight(60, 400)
print(`{#casts} casts from three in 80 s`)
check(#casts >= 4 and #casts <= 12, "each casts now and then")
for _, one in casts do
	check(one.By > BotsCore.INSTANCE_ID and one.By <= BotsCore.INSTANCE_ID + 3, "as itself")
end
isRest = true
step(1)
table.clear(casts)
local shots = countOf("Shots")
step(30)
check(#casts == 0 and countOf("Shots") == shots, "neither fires nor casts at a rest")
isRest = false
clearBodies()

-- ============================== Their hands

local dap, throws, wave =
	DataCore.Emotes.ById[EEmotesIds.Dap],
	DataCore.Emotes.ById[EEmotesIds.RockPaperScissors],
	DataCore.Emotes.ById[EEmotesIds.Wave]
local playEmote, answerBot = heard.Play, heard.AnswerBot
check(playEmote ~= nil and answerBot ~= nil, "the server hears the emotes")
local function pairedAfter(emote: any, seconds: number): number?
	local before = countOf("BotPaired")
	playEmote(A, emote.Id)
	local at = clock
	for _ = 1, math.round(seconds / DT) do
		step(DT)
		if countOf("BotPaired") > before then return clock - at end
	end
	return nil
end
step(5)
for _, emote in { dap, throws } do
	local took = pairedAfter(emote, 4)
	check(took ~= nil, `a bot answers {emote.Name}`)
	if took then
		check(took > 0.3 and took < 1.4, `in its own time ({took} s)`)
		local pair = last("BotPaired") :: any
		check(pair[3] == A and pair[4] == false and pair[5] == emote.Id, "told as the player's hand answered")
		step(0.5)
		local mark, middle = where(pair[2]) :: vector, pair[6]
		local gap = math.sqrt((mark.x - middle.X) ^ 2 + (mark.z - middle.Z) ^ 2)
		check(math.abs(gap - EmotesCore.APART / 2) < 0.6, `it stands at its mark ({gap})`)
		local held = mark
		step(1)
		check(flat(where(pair[2]) :: vector, held) < 0.05, "and stays there")
	end
	step(14)
end
local waves = countOf("BotStarted")
playEmote(A, wave.Id)
step(3)
check(countOf("BotStarted") == waves + 1, "one waves back")
step(8)

-- A teammate by the hand has it first.
players = { A, B }
newBody(B, 2, start)
put(B, start + vector.create(4, 0, 0))
step(3)
local took = pairedAfter(dap, 4)
check(took == nil or took > 2, `a bot leaves the hand to a teammate ({took})`)
step(14)
players = { A }
World:delete(entities[B].Entity)
entities[B] = nil
step(3)

-- One of its own.
local offered = 0
for _ = 1, 12 do
	local before = countOf("BotStarted")
	RoundService.OnRestStarted:Fire()
	isRest = true
	step(8)
	isRest = false
	if countOf("BotStarted") > before then
		offered += 1
		local index = (last("BotStarted") :: any)[2]
		local pairsBefore = countOf("BotPaired")
		answerBot(A, index)
		check(countOf("BotPaired") == pairsBefore + 1, "a hand a bot holds out can be taken")
		local pair = last("BotPaired") :: any
		check(pair[4] == true, "told as the bot's hand answered")
	end
	step(50)
end
print(`{offered} hands held out in 12 rests`)
check(offered >= 5, "they hold a hand out at a rest")
answerBot(A, 2)
answerBot(A, 9)
check(true, "a hand nobody holds out is no error")

-- Nobody left standing: they wait, and the run ends without them.
World:remove(entities[A].Entity, Tags.Alive)
local stood = where(1) :: vector
local lasting = spawn(stood + vector.create(10, 0, 0), 1e6)
step(5)
check(flat(where(1) :: vector, stood) < 12, "with nobody to follow they stand by")
check(dealtForNobody == 0, `with nobody to follow they hold their fire ({dealtForNobody} dealt)`)
hash:Remove(lasting)
bodies[lasting] = nil
EnemyWorld:delete(lasting)
World:add(entities[A].Entity, Tags.Alive)

-- ============================== The run over

playEmote(A, dap.Id)
step(1)
BotsService.ResetRun()
check(#(last("Set") :: any)[2] == 0, "they go with the run")
local moves = countOf("Moves")
step(5)
check(countOf("Moves") == moves, "and are not told of again")
check(BotsService.Count() == 3, "but are the party's still, to play again")
RoundService.OnRunBegan:Fire()
check(#(last("Set") :: any)[2] == 3, "and come down with the next run")

-- ============================== Three of Bravo's as bots

BotsService.ResetRun()
local four = {}
for spot = 1, 3 do
	four[spot] = botFriends.Draw(lonely, four, nil, true)
end
steps[A] = 1
BotsService.SetParty(four)
RoundService.OnRunBegan:Fire()
local landed = (last("Set") :: any)[2]
for index, bot in four do
	check(landed[index].Gun == BotsCore.OURS[bot.Recruit].Gun, `{bot.Name} lands with their own gun`)
end
step(PodCore.REST_FALL_SECONDS + 10)
local shareFour = fight(40, 900)
print(`three of Bravo's deal {math.round(shareFour * 100)}%`)
check(math.abs(shareFour - shareThree) < shareThree / 4, "as much as any other three")
clearBodies()
armed = countOf("Armed")
steps[A] = 5
step(60)
check(countOf("Armed") == armed, "and never change it")

if failed > 0 then
	print(`{failed} of {checks} checks failed`)
	process.exit(1)
end
print(`all {checks} checks passed`)
