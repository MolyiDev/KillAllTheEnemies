-- The Crystal Eye's beam and the Cave Scorpion's leap through the real EnemiesService, EnemyMovementService (enemiesUpdate),
-- EnemyAttacksService and CreaturesService on a flat arena, their whole lives: started, dodged, stood in, walked into, cut
-- short by a wall, thrown, calmed, killed and cleared at every stage, on a player who leaves. Run from the repo root:
--   lune run tools/lune/creatures_eye.luau "$PWD"
-- A line of "ok" or "FAILED" a check, the numbers with it; it ends with an error if any failed.
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local DT = 1 / 60

-- ============================== What stands in for the rest of the game
local sent: { { Name: string, Args: { any } } } = {}
local function remote(name)
	local function keep(...)
		table.insert(sent, { Name = name, Args = { ... } })
	end
	return setmetatable({
		FireAll = keep,
		Fire = function(_, ...)
			keep(...)
		end,
		FireList = function(_, ...)
			keep(...)
		end,
		On = function() end,
	}, {})
end
local domain = {
	__index = function(self, key)
		local made = remote(key)
		rawset(self, key, made)
		return made
	end,
}
local network = { Server = {}, Client = {} }
for _, side in network do
	setmetatable(side, {
		__index = function(self, key)
			local made = setmetatable({}, domain)
			rawset(self, key, made)
			return made
		end,
	})
end
H.Stub("ServerScriptService/GlobalServer/Network", network)
local quiet = {
	__index = function()
		return function() end
	end,
}
H.Stub(
	"ServerScriptService/Server/Services/AOIService",
	setmetatable({
		PlayerStates = {},
		GetSubscribedPlayersInto = function(_, out)
			out[1] = "watcher"
		end,
	}, quiet)
)
local blows = {}
H.Stub("ServerScriptService/Server/Services/CharacterService", {
	Damage = function(character, amount, source)
		table.insert(blows, { Character = character, Amount = amount, Source = source })
	end,
})
local wards = {}
local wardBlows = 0
H.Stub("ServerScriptService/Server/Services/DefenseService", {
	GetBarricades = function()
		return 0
	end,
	GetInRadius = function(_, _, out)
		for id in wards do
			table.insert(out, id)
		end
		return out
	end,
	GetPosition = function(id)
		return wards[id]
	end,
	Damage = function()
		wardBlows += 1
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/Core/ConfigsCore", { Observe = function() end })
H.Stub("ReplicatedStorage/GlobalShared/Core/SwitchesCore", {
	IsEnemyOn = function()
		return true
	end,
})
H.Stub("ServerScriptService/Server/Utils/passives", {
	Get = function()
		return 0
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getPlayerFromCharacterEntity", function(entity)
	return `player{entity}`
end)
local players = {}
H.Stub("ReplicatedStorage/GlobalShared/Core/CharacterCore", {
	GetCharacterByInstanceId = function(id)
		return if players[id] then players[id].Entity else nil
	end,
})
-- The other makers' kinds are theirs to check.
for _, name in { "BentMiner", "BurstTick", "CartCrab", "NestWalker", "RockWorm", "WebSpinner" } do
	H.Stub(`ServerScriptService/Server/Services/CreaturesService/Kinds/{name}`, {})
end
-- A wall across the arena at z = `wallZ`, higher than any look.
local wallZ: number? = nil
H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function(origin: any, direction: any)
	local length = vector.magnitude(vector.create(direction.x, direction.y, direction.z))
	if wallZ and direction.z ~= 0 then
		local t = (wallZ - origin.z) / direction.z
		if t > 0 and t < 1 then return { Position = origin }, length * t end
	end
	return nil, length
end)

local jecs = H.require("ReplicatedStorage/Packages/jecs")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
local EnemiesService = H.require("ServerScriptService/Server/Services/EnemiesService")
local EnemyAttacksService = H.require("ServerScriptService/Server/Services/EnemyAttacksService")
local EnemyMovementService = H.require("ServerScriptService/Server/Services/EnemyMovementService")
H.require("ServerScriptService/Server/Services/CreaturesService")
local CrystalEye = H.require("ServerScriptService/Server/Services/CreaturesService/Kinds/CrystalEye")
local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local ECreatureActs = H.require("ReplicatedStorage/Types/Enums/ECreatureActs")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")

local W, CELL = 120, 2
local floors = table.create(W * W)
for i = 1, W * W do
	floors[i] = { 0 }
end
ArenaCore.Nav = ArenaCore.Build(W, W, CELL, -(W - 1) * CELL / 2, -(W - 1) * CELL / 2, floors)
NavService.Reset()
EnemyMovementService.IsRunning = true

-- ============================== The bench
local failed = 0
local function check(isRight: boolean, what: string)
	if not isRight then
		failed += 1
	end
	print(`{if isRight then "ok     " else "FAILED "}{what}`)
end

local function addPlayer(id: number, at: vector)
	local root = {
		Position = vector.create(at.x, at.y + 3, at.z),
		Size = { Y = 2 },
		AssemblyLinearVelocity = { X = 0, Y = 0, Z = 0 },
	}
	local entity = World:entity()
	jecs.bulk_insert(World, entity, {
		Components.HumanoidRootPart,
		Components.Humanoid,
		Components.InstanceId,
		Tags.Character,
		Tags.Alive,
	}, { setmetatable(root, {
		__index = function()
			return nil
		end,
	}), { HipHeight = 2 }, id })
	return { Entity = entity, Root = root, Run = vector.zero }
end
local function vectorOf(v)
	return setmetatable({}, {
		__index = function(_, key)
			return if key == "X" or key == "x" then v.x elseif key == "Y" or key == "y" then v.y else v.z
		end,
	})
end
local function setPlayer(player, at: vector, run: vector?)
	local go = run or vector.zero
	player.At = at
	player.Run = go
	player.Root.Position = vectorOf(vector.create(at.x, at.y + 3, at.z))
	player.Root.AssemblyLinearVelocity = vectorOf(go)
end
local function dropPlayer(player)
	World:delete(player.Entity)
end

local function step(each: ((now: number) -> ())?)
	for _, player in players do
		if player.Run ~= vector.zero then setPlayer(player, player.At + player.Run * DT, player.Run) end
	end
	H.step(DT)
	if each then each(TimeCore.EnemyClock) end
end
local function run(seconds: number, each: ((now: number) -> ())?)
	for _ = 1, math.round(seconds / DT) do
		step(each)
	end
end
local function acts(act: number): number
	local count = 0
	for _, entry in sent do
		-- (id, act, ...), told to all or to a list of players.
		if entry.Name == "Acted" and entry.Args[2] == act then
			count += 1
		end
	end
	return count
end
local function countOf(name: string): number
	local count = 0
	for _, entry in sent do
		if entry.Name == name then
			count += 1
		end
	end
	return count
end
local function fresh()
	EnemiesService.ClearAll()
	EnemyAttacksService.Reset()
	for _, player in players do
		dropPlayer(player)
	end
	table.clear(players)
	table.clear(sent)
	table.clear(blows)
	wallZ = nil
	run(3)
	table.clear(sent)
	table.clear(blows)
end
local function player(at: vector)
	local made = addPlayer(#players + 1, at)
	setPlayer(made, at)
	table.insert(players, made)
	return made
end
-- One spawned and stood up out of the floor already.
local function spawn(id: number, at: vector)
	local _, entity = EnemiesService.Spawn(id, at)
	EnemyWorld:set(entity, Components.AttackWindup, 0)
	EnemyWorld:remove(entity, Components.Immunity)
	return entity
end
-- Steps until `act` is sent, at most `most` seconds; whether it was.
local function untilAct(act: number, most: number): boolean
	for _ = 1, math.round(most / DT) do
		step()
		if acts(act) > 0 then return true end
	end
	return false
end

-- A kind's tables, read off its functions' upvalues being out of reach: a body gone leaves nothing if the next one of
-- its id starts clean, and what is sent stops. The beams are counted by their acts.
local EYE, CRAWLER = EEnemiesIds.CrystalEye, EEnemiesIds.SkullCrawler
local EYE_DATA = DataCore.Enemies.ById[EYE]

-- ============================== The beam
fresh()
local stood = player(vector.create(0, 0, 0))
local eye = spawn(EYE, vector.create(0, 0, 30))
check(untilAct(ECreatureActs.EyeBeam, 3), "an eye 30 studs off fires at a player in the open")
local shownAt = TimeCore.EnemyClock
check(countOf("Telegraph") == 1, "with one warning")
local hitAt = nil
run(2.2, function(now)
	if #blows > 0 and not hitAt then hitAt = now - shownAt end
end)
check(#blows == 1, `whoever stands still is burned once ({#blows})`)
check(hitAt ~= nil and math.abs(hitAt - 1.2) < 0.04, `at {hitAt} s from its warning`)
check(blows[1] ~= nil and blows[1].Amount == EYE_DATA.BaseDamage * 1.4, `for {blows[1] and blows[1].Amount}`)
check(countOf("Knocked") == 1 and acts(ECreatureActs.EyeBurned) == 1, "thrown and shown once")
local yaw = EnemyWorld:get(eye, Components.Yaw)
check(math.abs(math.abs(yaw) - math.pi) < 1e-3, "it kept its facing through it")

-- Every reaction from 0.3 to 0.9 s, stepping off its line at a walk of 16.
local dodged, tries = 0, 0
for reaction = 0.3, 0.9, 0.1 do
	fresh()
	local who = player(vector.create(0, 0, 0))
	spawn(EYE, vector.create(0, 0, 30))
	untilAct(ECreatureActs.EyeBeam, 3)
	run(reaction)
	setPlayer(who, who.At, vector.create(16, 0, 0))
	run(0.3)
	setPlayer(who, who.At)
	run(1.6)
	tries += 1
	if #blows == 0 then
		dodged += 1
	end
end
check(dodged == tries, `stepping aside 0.3 to 0.9 s after the warning is never hit ({dodged} of {tries})`)

fresh()
local late = player(vector.create(0, 0, 0))
spawn(EYE, vector.create(0, 0, 30))
untilAct(ECreatureActs.EyeBeam, 3)
setPlayer(late, vector.create(8, 0, 0))
run(1.5)
check(#blows == 0, "off the line as it fires")
setPlayer(late, late.At, vector.create(-16, 0, 0))
run(0.4)
check(#blows == 1, "and burned walking back into it while it burns")
fresh()
late = player(vector.create(0, 0, 0))
spawn(EYE, vector.create(0, 0, 30))
untilAct(ECreatureActs.EyeBeam, 3)
setPlayer(late, vector.create(8, 0, 0))
run(2.05)
setPlayer(late, vector.create(0, 0, 0))
run(0.5)
check(#blows == 0, "nothing burns once it is out (2.05 s on)")

-- Cover.
fresh()
player(vector.create(0, 0, 0))
wallZ = 12
local behind = spawn(EYE, vector.create(0, 0, 30))
-- (The stage's wall stops looks alone: it walks through it to where it sees them, as it would round a real one.)
for _ = 1, 50 do
	if EnemyWorld:get(behind, Components.Position).z <= wallZ + 1 then break end
	run(0.1)
end
check(acts(ECreatureActs.EyeBeam) == 0, "it does not fire at what it cannot see")
fresh()
late = player(vector.create(0, 0, 0))
spawn(EYE, vector.create(0, 0, 30))
wallZ = -6
untilAct(ECreatureActs.EyeBeam, 3)
local cut = 0
for _, entry in sent do
	if entry.Name == "Telegraph" then cut = entry.Args[5] end
end
check(math.abs(cut - 36) < 1, `its line stops at a wall behind them ({cut} studs)`)
setPlayer(late, vector.create(0, 0, -10))
run(2.2)
check(#blows == 0, "and past the wall nobody is burned")

-- A ward in the line.
fresh()
player(vector.create(0, 0, 0))
wards[1] = vector.create(1, 0, 14)
wards[2] = vector.create(12, 0, 14)
wardBlows = 0
spawn(EYE, vector.create(0, 0, 30))
untilAct(ECreatureActs.EyeBeam, 3)
run(2.2)
check(wardBlows == 1, `a defense in the line is burned once, one beside it not ({wardBlows})`)
table.clear(wards)

-- Killed, thrown, calmed, cleared and left at every stage.
for _, stage in { { 0.1, "as it starts" }, { 0.8, "charging" }, { 1.4, "burning" }, { 2.4, "standing back up" } } do
	for _, way in { "killed", "thrown", "calmed", "cleared", "left" } do
		fresh()
		local who = player(vector.create(0, 0, 0))
		local caster = spawn(EYE, vector.create(0, 0, 30))
		untilAct(ECreatureActs.EyeBeam, 3)
		-- Out of the line until it is stopped, then in it: only what still burns can hurt.
		setPlayer(who, vector.create(9, 0, 0))
		run(stage[1])
		if way == "killed" then
			EnemiesService.Damage(nil, caster, 1e6)
		elseif way == "thrown" then
			EnemyMovementService.Throw({ caster }, 30)
		elseif way == "calmed" then
			EnemyWorld:set(caster, Components.AttackWindup, -2)
		elseif way == "cleared" then
			EnemiesService.ClearAll()
			EnemyAttacksService.Reset()
		else
			dropPlayer(who)
			table.clear(players)
		end
		local isBurnt = false
		if way ~= "left" then
			step()
			setPlayer(who, vector.create(0, 0, 0))
			run(0.75)
			isBurnt = #blows > 0
		else
			run(3)
		end
		local stopped = acts(ECreatureActs.EyeStopped)
		local wants = if way == "left" or stage[1] > 2 then 0 else 1
		check(
			not isBurnt and stopped == wants and #EnemyAttacksService.GetWarnings() == 0,
			`{way} {stage[2]}: nobody burned after, told {stopped} time(s), no warning left`
		)
	end
end

-- Many eyes on one player.
fresh()
player(vector.create(0, 0, 0))
for i = 1, 24 do
	local a = i / 24 * 2 * math.pi
	spawn(EYE, vector.create(math.cos(a) * 30, 0, math.sin(a) * 30))
end
run(20)
local fired = acts(ECreatureActs.EyeBeam)
check(fired >= 8 and fired <= 12, `24 eyes round one player for 20 s: {fired} beams, one each {20 / fired} s`)

-- A player who comes in under it is stabbed.
fresh()
local under = player(vector.create(0, 0, 0))
spawn(EYE, vector.create(0, 0, 5))
run(2.5, function()
	setPlayer(under, under.At)
end)
check(#blows >= 1, `under it: stabbed {#blows} time(s) in 2.5 s as it backs off`)

-- ============================== The leap
fresh()
local prey = player(vector.create(0, 0, 0))
local crawler = spawn(CRAWLER, vector.create(0, 0, 16))
local top, landedAt, startAt, tickHeights = 0, nil, nil, {}
run(2.2, function(now)
	if not startAt and countOf("Telegraph") > 0 then startAt = now end
	local at = EnemyWorld:get(crawler, Components.Position)
	if at.y > top then top = at.y end
	if startAt and at.y > 0 and tickHeights[#tickHeights] ~= math.round(at.y * 10) / 10 then
		table.insert(tickHeights, math.round(at.y * 10) / 10)
	end
	if startAt and not landedAt and #blows > 0 then landedAt = now - startAt end
end)
check(
	top > 4 and top < 6.6,
	`a crawler leaps {string.format("%.1f", top)} studs up ({table.concat(tickHeights, ", ")})`
)
check(landedAt ~= nil and math.abs(landedAt - 1) < 0.05, `and lands on who stood still {landedAt} s after its warning`)
check(EnemyWorld:get(crawler, Components.Position).y == 0, "and is back on the floor")

for _, stage in { { 0.2, "crouched" }, { 0.7, "in the air" } } do
	fresh()
	prey = player(vector.create(0, 0, 0))
	crawler = spawn(CRAWLER, vector.create(0, 0, 16))
	for _ = 1, 180 do
		step()
		if countOf("Telegraph") > 0 then break end
	end
	run(stage[1])
	local up = EnemyWorld:get(crawler, Components.Position).y
	EnemiesService.Damage(nil, crawler, 1e6)
	run(1.5)
	check(
		#blows == 0 and #EnemyAttacksService.GetWarnings() == 0,
		`shot {stage[2]} ({string.format("%.1f", up)} up) it hurts nobody and its warning goes`
	)
end

-- Over the heads of a line of miners between them.
fresh()
player(vector.create(0, 0, 0))
for x = -9, 9, 3 do
	local miner = spawn(EEnemiesIds.InfestedMiner, vector.create(x, 0, 8))
	EnemyWorld:set(miner, Components.MovementSpeed, 0)
	EnemyWorld:set(miner, Components.AttackWindup, -100)
end
crawler = spawn(CRAWLER, vector.create(0, 0, 17))
local closest = math.huge
run(2, function()
	local at = EnemyWorld:get(crawler, Components.Position)
	closest = math.min(closest, at.z)
end)
check(closest < 5, `it leaps over a front line of miners (to {string.format("%.1f", closest)} studs)`)

fresh()
check(type(CrystalEye.Step) == "function" and #EnemyAttacksService.GetWarnings() == 0, "cleared")
if failed > 0 then error(`{failed} check(s) failed`, 0) end
print("all right")
