-- Headless check of the ground after wave 20 (DeepService and its Ground, Lava and Bursts, coreField, DeepController's Body: the
-- real files, over a built map): the squad stays, each stage comes, and what becomes of made-up players everywhere on it.
-- Asks that every row the server takes is on the map; that nobody who stands still is left in lava by the scene, in the
-- ground or off the crowd's floor; that the grid stays one piece, with every place kept for the pods, the stall, the upgrade
-- pod and the wave's bodies on it and dry; that lava burns who stands in it and nobody over it or on dark rock; that a wave
-- jumped to stands on the same ground as one stayed for, and a reset gives the map back. Then the Core's flood, level by level.
-- And on each ground the tide of the giant fought there, whole (deepfloor_tide.luau; TIDE=0 leaves it out, TIDE=5 plays that giant's alone).
-- Run after changing any of them or a field file:
--
--   lune run tools/lune/deepfloor.luau "$PWD" <map.rbxm> [last stage]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
-- The same run each time: what it asks of chance is asked of one draw.
H.Seed = 7
local floorsOf = require("../maps/floors")
local tideOf = require("./deepfloor_tide")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local map = floorsOf.Read(process.args[2])
local LAST = tonumber(process.args[3]) or 4
local HAS_TIDE = process.env.TIDE ~= "0"
local ONLY = if HAS_TIDE then tonumber(process.env.TIDE) else nil
local DT = 1 / 30
local LAG = 0.12
local FLAT = Vector3.new(1, 0, 1)
local SERVICES = "ServerScriptService/Server/Services/"
local UTILS = "ServerScriptService/Server/Utils/"

local failed = 0
local function check(isOk: any, what: string)
	if isOk then return end
	failed += 1
	print("  FAIL", what)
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

local arena = { FindFirstChild = nil :: any }
arena = map
-- The tide's part asks for the floor under a point.
local cast: ((from: any) -> any)? = nil
H.StubService("Workspace", {
	FindFirstChild = function(_, name)
		return if name == "Arena" then arena else nil
	end,
	GetPartBoundsInBox = function()
		return {}
	end,
	Raycast = function(_, from)
		return if cast then cast(from) else nil
	end,
})
H.Env.Instance = roblox.Instance
H.Env.OverlapParams = {
	new = function()
		return {}
	end,
}
H.Env.RaycastParams = H.Env.OverlapParams
local warned = {}
H.Env.warn = function(...)
	table.insert(warned, table.concat({ ... }, " "))
end
-- A bake is over at once, or with `bakeFrames` that many frames later, in a thread of its own that can be dropped as the engine's.
local bakeFrames = 0
local waiting: { thread } = {}
local dropped = 0
H.Env.task = {
	spawn = function(fn, ...)
		if bakeFrames == 0 then
			fn(...)
			return nil
		end
		local thread = coroutine.create(fn)
		assert(coroutine.resume(thread, ...))
		return thread
	end,
	defer = function(fn, ...)
		fn(...)
	end,
	wait = function()
		if bakeFrames == 0 then return end
		table.insert(waiting, coroutine.running())
		coroutine.yield()
	end,
	cancel = function(thread)
		local at = table.find(waiting, thread)
		if at then table.remove(waiting, at) end
		coroutine.close(thread)
		dropped += 1
	end,
}
local function stepThreads()
	local list = waiting
	waiting = {}
	for _, thread in list do
		assert(coroutine.resume(thread))
	end
end

local told = {}
H.Stub("ServerScriptService/GlobalServer/Network", {
	Server = {
		Deep = {
			Told = {
				FireAll = function(act, number, at, seconds)
					table.insert(told, { Act = act, Number = number, At = at, Seconds = seconds })
				end,
				Fire = function(player, act, number, at, seconds)
					table.insert(told, { Player = player, Act = act, Number = number, At = at, Seconds = seconds })
				end,
			},
		},
	},
})

local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local DeepCore = H.require("ReplicatedStorage/Shared/Core/DeepCore")
local coreField = H.require("ReplicatedStorage/Shared/Utils/coreField")
local mapRoom = H.require(UTILS .. "mapRoom")
DeepCore.Forced = true

local ownerOf = {}
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getPlayerFromCharacterEntity", function(entity)
	return ownerOf[entity]
end)
local hurt = {}
-- What the tide's part adds to the harness: who is down and where, his arrival, and a scene that holds the match.
local T: any =
	{ fell = {}, players = {}, entityOf = {}, OnArriving = signal(), OnScene = signal(), Scene = { IsOn = false } }
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterEntityFromPlayer", function(player)
	return T.entityOf[player]
end)
H.StubService("Players", {
	GetPlayers = function()
		local list = {}
		for player in T.players do
			table.insert(list, player)
		end
		return list
	end,
})
H.Stub(SERVICES .. "BossIntroService", { OnArriving = T.OnArriving, OnScene = T.OnScene })
H.Stub(SERVICES .. "CutsceneService", {
	IsPlaying = function()
		return T.Scene.IsOn
	end,
})
local shieldedUntil = 0
local removing = signal()
local blastAt: number? = nil
H.Stub(SERVICES .. "CharacterService", {
	Damage = function(entity, amount)
		if TimeCore.GameClock < shieldedUntil then return end
		hurt[entity] = (hurt[entity] or 0) + amount
	end,
	Shield = function() end,
	FellAt = function(player)
		return T.fell[player]
	end,
	SetFell = function(player, at)
		T.fell[player] = at
	end,
	ShieldAll = function(seconds)
		shieldedUntil = math.max(shieldedUntil, TimeCore.GameClock + seconds)
	end,
})
H.Stub(SERVICES .. "DefenseService", { BreakAll = function() end })
local resurfaced = {}
H.Stub(SERVICES .. "EnemiesService", {
	OnEnemyRemoving = removing,
	KillAll = function()
		blastAt = TimeCore.GameClock
	end,
	Resurface = function(entity, position)
		resurfaced[entity] = position
		EnemyWorld:set(entity, Components.Position, position)
	end,
})
H.Stub(SERVICES .. "EnemyMovementService", {
	AheadOf = function(_, feet)
		return feet
	end,
})
local drained = {}
H.Stub(SERVICES .. "MapCrystalsService", {
	Drain = function(slots)
		drained = slots
	end,
})
H.Stub(SERVICES .. "ChestsService", { TakeUp = function() end, SetDownAgain = function() end })
H.Stub(SERVICES .. "MissionsService", { LeaveGround = function() end })
H.Stub(SERVICES .. "WeaponPadService", { Resettle = function() end })
local Round
Round = {
	MapName = map.Name,
	Round = 1,
	IsEnding = false,
	SetEnding = function(isOn)
		Round.IsEnding = isOn
	end,
	State = "Resting",
	ERoundState = { Fighting = "Fighting", Resting = "Resting" },
	IsBossTime = function()
		return false
	end,
	OnJumped = signal(),
	Due = nil :: any,
	Holds = {},
	BossDue = function()
		local due = Round.Due
		if not due then return nil, false end
		return due[1], due[2]
	end,
	CapPour = function(most)
		Round.Cap = most
	end,
	HoldBossArrival = function(isHeld, holder)
		Round.Holds[holder] = if isHeld then true else nil
	end,
}
H.Stub(SERVICES .. "RoundService", Round)
local givenUp = {}
H.Stub(UTILS .. "arenaMap", {
	GiveUp = function(names)
		givenUp = names
	end,
})
H.Stub(UTILS .. "coreGiant", { BindField = function() end })

local floor
local bakes = 0
ArenaCore.Bake = function()
	bakes += 1
	-- The ground as it lies when the bake begins: the worst a slow one can put out.
	local made = floorsOf.Of(H, map)
	for _ = 1, bakeFrames do
		H.Env.task.wait()
	end
	floor = made
	ArenaCore.Nav = floor.Nav
	ArenaCore.OnBaked:Fire(floor.Nav)
end
ArenaCore.Bake()
local first = floor

local DeepService = H.require(SERVICES .. "DeepService")
local Lava = H.require(SERVICES .. "DeepService/Lava")
local Bursts = H.require(SERVICES .. "DeepService/Bursts")
local Body = H.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/DeepController/Body")
local EDeepActs = H.require("ReplicatedStorage/Types/Enums/EDeepActs")

-- ============================== The places the map keeps

local places = {}
for _, place in (map:FindFirstChild("Places") :: any):GetChildren() do
	places[place.Name] = (place :: any).WorldPivotData
end
local stall = {}
for _, piece in (map:FindFirstChild("Stall") :: any):GetChildren() do
	stall[piece.Name] = piece.WorldPivotData
end
local home = map:FindFirstChildWhichIsA("SpawnLocation", true).CFrame.Position

-- ============================== The players: a body each, and the client that moves it

type TOne = { Root: any, Entity: any, Player: any, Start: any, Throw: any, Speed: number, WasIn: number }
local bodies: { TOne } = {}
local function add(at): TOne
	local player = { Name = `P{#bodies + 1}`, Parent = true }
	local root = {
		Position = at + Vector3.yAxis * 3,
		CFrame = CFrame.new(at + Vector3.yAxis * 3),
		AssemblyLinearVelocity = Vector3.zero,
		Anchored = false,
	}
	-- The two are one, as a part's are.
	setmetatable(root, {
		__index = function(self, key)
			if key == "Position" then return rawget(self, "At").Position end
			return if key == "CFrame" then rawget(self, "At") else nil
		end,
		__newindex = function(self, key, value)
			if key == "CFrame" then rawset(self, "At", value) end
		end,
	})
	rawset(root, "At", root.CFrame)
	rawset(root, "CFrame", nil)
	rawset(root, "Position", nil)
	local entity = World:entity()
	World:set(entity, Components.HumanoidRootPart, root)
	World:set(entity, Components.InstanceId, #bodies + 1)
	World:set(entity, Components.MaxHealth, 100)
	World:add(entity, Tags.Character)
	World:add(entity, Tags.Alive)
	ownerOf[entity] = player
	local one = { Root = root, Entity = entity, Player = player, Start = at, Throw = nil, Speed = 0, WasIn = 0 }
	table.insert(bodies, one)
	return one
end
local function clearBodies()
	for _, one in bodies do
		World:delete(one.Entity)
	end
	table.clear(bodies)
	table.clear(hurt)
	table.clear(ownerOf)
end

-- What each client is told, once it has got there; and its body on, over what is solid now.
local solidNow
local function solidUnder(x: number, z: number, from: number): number?
	for _, hit in solidNow.SolidAt(x, z) do
		if hit.Top <= from + 1.2 then return hit.Top end
	end
	return nil
end
local toldAt = {}
local clientClock, clientField = 0, nil
local function stepClients(now: number)
	for index, word in told do
		local at = toldAt[index]
		if not at then
			toldAt[index] = now + LAG
			continue
		end
		if at == true or now < at then continue end
		toldAt[index] = true
		if word.Act == EDeepActs.Stage then
			clientField = if word.Number > 0 then DeepCore.Field(map.Name, word.Number) else nil
			clientClock = DeepCore.ClockFrom(word.Number) + word.Seconds
		elseif word.Act == EDeepActs.Throw then
			for _, one in bodies do
				if one.Player == word.Player then
					one.Throw = Body.NewThrow(one.Root.Position, word.At, word.Seconds, 1)
				end
			end
		end
		if T.OnTold then T.OnTold(word) end
	end
	if T.OnFrame then T.OnFrame(DT) end
	-- A scene holds the match: nobody moves.
	if TimeCore.TimeScale == 0 then return end
	if clientField then
		clientClock += DT
	end
	for _, one in bodies do
		local root = one.Root
		if one.Throw then
			if not Body.StepThrow(one.Throw, root, DT) then one.Throw = nil end
			one.Speed = 0
			continue
		end
		-- Gravity, and the floor.
		one.Speed -= 196 * DT
		local at = root.Position
		local feet = at.Y - 3 + one.Speed * DT
		local under = solidUnder(at.X, at.Z, at.Y - 3)
		if under and feet <= under then
			feet, one.Speed = under, 0
		end
		root.CFrame = CFrame.new(at.X, feet + 3, at.Z)
		if T.OnBody then T.OnBody(root, DT) end
		-- As DeepController does: not onto the plates a giant's lava lies over.
		if clientField and not (T.IsUp and T.IsUp()) then Body.Lift(clientField, root, clientClock, DT, 1) end
	end
end

local now = 0
local function run(seconds: number, each: (() -> ())?)
	for _ = 1, math.ceil(seconds / DT) do
		now += DT
		if TimeCore.TimeScale > 0 then TimeCore.GameClock = now end
		local boxes = map:FindFirstChild("Deep")
		local count = 0
		for _, box in if boxes then boxes:GetChildren() else {} do
			if box.CanCollide then
				count += 1
			end
		end
		if not solidNow or solidNow.Count ~= count or solidNow.IsStale then
			solidNow = floorsOf.Of(H, map)
			solidNow.Count = count
		end
		stepThreads()
		H.step(DT)
		stepClients(now)
		if each then each() end
	end
end

-- ============================== A stage

local random = H.Random.new(7)
local function openNodes(on)
	local reach = on.WalkedFrom(home.X, home.Z)
	local list = {}
	for node in reach do
		table.insert(list, node)
	end
	table.sort(list)
	return list, reach
end
local function floorOf(on, node: number)
	local x, z = ArenaCore.NodeXZ(on.Nav, node)
	return Vector3.new(x, ArenaCore.NodeHeight(on.Nav, node), z)
end

-- What stands on the ground as it lies now: the places, the grid, the players.
local function lies(stage: number, before)
	local field = DeepCore.Field(map.Name, stage)
	local nodes, reach = openNodes(floor)
	local dry, lava, cut = 0, 0, 0
	local grid = floor.Nav
	for node in reach do
		local at = floorOf(floor, node)
		if Lava.IsHot(field, at.X, at.Y, at.Z, math.huge) then
			lava += 1
		else
			dry += 1
		end
	end
	-- Floor the crowd had at the start and cannot get to now, though it is there: an island.
	for _, node in before do
		local at = floorOf(first, node)
		local here = ArenaCore.NodeAt(grid, at.X, math.huge, at.Z, 0)
		if here ~= ArenaCore.NO_NODE and not reach[here] then
			local on = floorOf(floor, here)
			if math.abs(on.Y - field.Origin.Y) < 4 then
				cut += 1
			end
		end
	end
	print(
		string.format(
			"stage %d: %d nodes walked (%d at first), %d of them lava (%.1f%%), %d cut off; %d of the map's parts taken, %d boxes laid, %d crystals drained",
			stage,
			#nodes,
			#before,
			lava,
			lava / math.max(#nodes, 1) * 100,
			cut,
			DeepCore.Raw(map.Name, stage)
					and (function()
						local count = 0
						for _, row in DeepCore.Raw(map.Name, stage).Hide do
							if row.server then
								count += 1
							end
						end
						return count
					end)()
				or 0,
			map:FindFirstChild("Deep") and #map.Deep:GetChildren() or 0,
			(function()
				local count = 0
				for _ in drained do
					count += 1
				end
				return count
			end)()
		)
	)
	check(cut == 0, `stage {stage}: {cut} nodes of floor nothing walks to`)
	for name, frame in places do
		if table.find(givenUp, name) then continue end
		local at = frame.Position
		local node = ArenaCore.NodeAt(grid, at.X, at.Y + 2.5, at.Z, 0)
		check(node ~= ArenaCore.NO_NODE and reach[node], `stage {stage}: {name} is on no floor the crowd walks`)
		check(not Lava.IsNear(field, at.X, at.Z, 4.2), `stage {stage}: lava under {name}`)
	end
	for name, frame in stall do
		check(
			not Lava.IsNear(field, frame.Position.X, frame.Position.Z, 2),
			`stage {stage}: lava under the stall's {name}`
		)
	end
	check(
		not mapRoom.IsFree(vector.create(field.Origin.X, field.Origin.Y, field.Origin.Z), 1),
		`stage {stage}: something could be set down in the pool`
	)
	return field, nodes
end

local start = openNodes(first)
local onDone = 0
print(`{map.Name}: {#start} nodes walked from the spawn`)
for stage = 1, LAST do
	local raw, made = DeepCore.Raw(map.Name, stage)
	if not raw or made ~= stage then
		print(`stage {stage}: no file yet`)
		break
	end
	local field = DeepCore.Field(map.Name, stage)
	Round.Round = stage * DeepCore.STAGE_WAVES + 1
	Round.State = "Resting"
	clearBodies()
	-- Nobody waits out a rest in what has been lava since the last stage.
	local stood = if stage > 1 then DeepCore.Field(map.Name, stage - 1) else nil
	local function stands(at): boolean
		return not stood or not Lava.IsNear(stood, at.X, at.Z, 1)
	end
	-- Still players everywhere: the pool and round it thick, and the rest of the floor.
	for x = -24, 24, 6 do
		for z = -24, 24, 6 do
			local at = Vector3.new(field.Origin.X + x, 0, field.Origin.Z + z)
			local node = ArenaCore.NodeAt(floor.Nav, at.X, math.huge, at.Z, 0)
			if node ~= ArenaCore.NO_NODE and stands(floorOf(floor, node)) then add(floorOf(floor, node)) end
		end
	end
	local near = #bodies
	local list = openNodes(floor)
	for _ = 1, 160 do
		local at = floorOf(floor, list[random:NextInteger(1, #list)])
		if stands(at) then add(at) end
	end
	-- A monster in the pit.
	local monster = EnemyWorld:entity()
	local pit = bodies[1].Start
	EnemyWorld:set(monster, Components.Position, vector.create(pit.X, pit.Y, pit.Z))
	EnemyWorld:add(monster, Tags.Enemy)

	table.clear(warned)
	local baked = bakes
	onDone = 0
	local from = now
	local doneAt = 0
	check(
		DeepService.Stay(function()
			onDone += 1
			doneAt = now - from
		end),
		`stage {stage} comes when the squad stays`
	)
	check(not DeepService.Stay(function() end), `stage {stage} comes once`)
	local first13 = {}
	run(13, function()
		-- The lava on their feet is felt by who was left in it: in what has burnt of them by the end.
		first13[1] = true
	end)
	for _, line in warned do
		check(false, line)
	end
	check(onDone == 1, `stage {stage}: the run goes on once ({onDone})`)
	check(bakes == baked + 1, `stage {stage}: one bake ({bakes - baked})`)
	local _, nodes = lies(stage, start)
	local thrown = 0
	for _, word in told do
		if word.Act == EDeepActs.Throw then
			thrown += 1
		end
	end
	local left, stepOut, buried, off = 0, 0, 0, 0
	for index, one in bodies do
		local at = one.Root.Position
		local feet = at.Y - 3
		local isHot = Lava.IsHot(field, at.X, feet, at.Z, coreField.LATER + 60)
		if isHot then
			local _, far = Lava.Dry(field, Vector3.new(at.X, feet, at.Z))
			-- Ground that cracked under who never moved: a step or two and they are out of it.
			if far > 6 then
				left += 1
				print(`  left in lava: {one.Start} -> {at}, {far} from dry floor`)
			else
				stepOut += 1
			end
		end
		local shelf = coreField.ShelfAt(field, at.X, at.Z)
		if shelf and feet < shelf.Y - 0.2 then
			buried += 1
			print(`  buried: {one.Start} -> {at}, the shelf's top {shelf.Y}`)
		end
		local node = ArenaCore.NodeAt(floor.Nav, at.X, feet, at.Z, 0.75)
		if node == ArenaCore.NO_NODE then node = ArenaCore.NodeBeside(floor.Nav, at.X, feet, at.Z) end
		if node == ArenaCore.NO_NODE or math.abs(ArenaCore.NodeHeight(floor.Nav, node) - feet) > 7 then
			off += 1
			print(`  off the crowd's floor: {one.Start} -> {at}`)
		end
		if index == near then continue end
	end
	check(left == 0, `stage {stage}: {left} left deep in lava by the scene`)
	check(buried == 0, `stage {stage}: {buried} under the ground`)
	check(off == 0, `stage {stage}: {off} where the crowd cannot follow`)
	local position = EnemyWorld:get(monster, Components.Position)
	local shelf = coreField.ShelfAt(field, position.x, position.z)
	check(not shelf or position.y >= shelf.Y - 0.1, `stage {stage}: a monster is left under the ground`)
	EnemyWorld:delete(monster)
	print(
		string.format(
			"  %d still players: %d thrown clear, %d with lava come under their feet a step from dry floor; the run went on after %.1f s",
			#bodies,
			thrown,
			stepOut,
			doneAt
		)
	)
	table.clear(told)
	table.clear(toldAt)

	-- The burn: in the pool, over it, on dark rock, on dry floor.
	clearBodies()
	local inPool = add(field.Origin - Vector3.yAxis * coreField.DEEP)
	local over = add(field.Origin + Vector3.yAxis * 3)
	local dryAt = Lava.Dry(field, field.Origin)
	local dry = add(dryAt)
	local held = { inPool.Root.CFrame, over.Root.CFrame, dry.Root.CFrame }
	for _ = 1, math.ceil(2 / DT) do
		now += DT
		TimeCore.GameClock = now
		for index, one in { inPool, over, dry } do
			one.Root.CFrame = held[index]
		end
		H.step(DT)
	end
	check(
		math.abs((hurt[inPool.Entity] or 0) - 40) <= 10,
		`stage {stage}: 2 s in the pool burn {hurt[inPool.Entity]} of 100`
	)
	check(not hurt[over.Entity], `stage {stage}: a jump over it burns`)
	check(not hurt[dry.Entity], `stage {stage}: dry floor burns`)
	local dryFor = DeepService.DryFor(field.Origin.X, field.Origin.Z, field.Origin.Y)
	check(dryFor == 0, `stage {stage}: DryFor in the pool is {dryFor}`)
	dryFor = DeepService.DryFor(dryAt.X, dryAt.Z, dryAt.Y)
	check(dryFor == math.huge, `stage {stage}: DryFor on dry floor is {dryFor}`)
	-- A run across a crack four studs wide, at a player's 22 a second.
	table.clear(hurt)
	local burns = 0
	for _, box in field.Lava do
		if box.IsFirst or math.min(box.X1 - box.X0, box.Z1 - box.Z0) > 4 then continue end
		burns += 1
	end
	print(`  {burns} boxes of lava are 4 studs or less across: a run over one takes a tenth at most`)

	-- The bursts, from the second stage on.
	clearBodies()
	for _ = 1, 3 do
		add(floorOf(floor, nodes[random:NextInteger(1, #nodes)]))
	end
	Round.State = "Fighting"
	run(60)
	local bursts = 0
	for _, word in told do
		if word.Act == EDeepActs.Burst then
			bursts += 1
		end
	end
	local every = DeepCore.Burst.EVERY[stage]
	check(
		-- One with no floor where it would land is not seen: up to half of them.
		if every == 0 then bursts == 0 else bursts <= 55 / every + 2 and bursts >= 55 / every / 2,
		`stage {stage}: {bursts} bursts in a minute, one every {every} s asked`
	)
	table.clear(told)
	table.clear(toldAt)
	Round.State = "Resting"
	if HAS_TIDE and (not ONLY or ONLY == stage + 1) then
		clearBodies()
		T.H, T.check, T.map, T.Round, T.home = H, check, map, Round, home
		T.ArenaCore, T.DeepCore, T.TimeCore, T.DeepService = ArenaCore, DeepCore, TimeCore, DeepService
		T.EnemyWorld, T.Components, T.removing = EnemyWorld, Components, removing
		T.bodies, T.hurt, T.told, T.toldAt = bodies, hurt, told, toldAt
		T.add, T.clearBodies, T.run = add, clearBodies, run
		T.Lava = Lava
		T.World = World
		T.BlastAt = function(): number?
			return blastAt
		end
		T.homes = {}
		for _, node in openNodes(floor) do
			local at = floorOf(floor, node)
			if ((at - field.Origin) * FLAT).Magnitude < 60 then table.insert(T.homes, at) end
		end
		T.Under = solidUnder
		T.IsOpen = function(x: number, z: number, y: number): boolean
			for _, hit in solidNow.SolidAt(x, z) do
				if hit.Top > y + 0.1 and hit.Bottom < y + 5 then return false end
			end
			return true
		end
		cast = function(from)
			local top = solidUnder(from.X, from.Z, from.Y - 1.2)
			return if top then { Position = Vector3.new(from.X, top, from.Z) } else nil
		end
		T.reach = function()
			return floor.WalkedFrom(home.X, home.Z)
		end
		tideOf(T)
	end
end

-- ============================== The Core's flood

local levels = DeepCore.Floods(map.Name)
if #levels > 0 and DeepService.Stage == LAST then
	local field = DeepCore.Field(map.Name, LAST)
	local nodes = openNodes(floor)
	local isWet = {}
	-- The seconds each level is shown before it comes (coreGiant/Kinds/Shattered reads the same row).
	local shown = (DeepCore.Raw(map.Name, LAST) :: any).FloodWarn or {}
	-- The dry floor nearest a node, straight over the ground (nobody is asked to run through what is there already).
	local function nearestDry(at, dryNow): number
		local least = math.huge
		for _, spot in dryNow do
			least = math.min(least, ((spot - at) * FLAT).Magnitude)
		end
		return least
	end
	-- One level past the last: all of the ground.
	for level = 1, DeepCore.FLOODS + 1 do
		-- Who stands still where it comes, and where it does not.
		clearBodies()
		local stood = {}
		for _ = 1, 30 do
			local at = floorOf(floor, nodes[random:NextInteger(1, #nodes)])
			if Lava.IsNear(field, at.X, at.Z, 1) or DeepCore.IsUnder(map.Name, level - 1, at.X, at.Z) then continue end
			local one = add(at)
			stood[one] = { At = at, Goes = DeepCore.IsUnder(map.Name, level, at.X, at.Z) }
		end
		local warning = shown[level] or DeepCore.FLOOD_WARNING
		-- How far a player runs in it, having seen it a moment late.
		local farthest = (warning - 0.3) * 22
		DeepService.Flood(level, warning)
		run(warning - 0.5)
		for one, stand in stood do
			check(not hurt[one.Entity], `flood {level}: {stand.At} burns before its warning is over`)
			local dryFor = DeepService.DryFor(stand.At.X, stand.At.Z, stand.At.Y)
			check(
				if stand.Goes then dryFor < 12 else dryFor == math.huge,
				`flood {level}: {stand.At} is said to be dry for {dryFor}`
			)
		end
		run(8)
		local burnt, kept = 0, 0
		for one, stand in stood do
			if stand.Goes then
				burnt += 1
				check((hurt[one.Entity] or 0) > 0, `flood {level}: {stand.At} is under and burns nobody`)
			else
				kept += 1
				check(not hurt[one.Entity], `flood {level}: {stand.At} is dry and burns`)
			end
		end
		print(string.format("  %d stood in it and burnt, %d stood out of it", burnt, kept))
		local dryNow, wetNow = {}, {}
		for _, node in nodes do
			if isWet[node] then continue end
			local at = floorOf(floor, node)
			if Lava.IsHot(field, at.X, at.Y, at.Z, math.huge) then
				isWet[node] = true
			elseif DeepCore.IsUnder(map.Name, level, at.X, at.Z) then
				isWet[node] = true
				table.insert(wetNow, at)
			else
				table.insert(dryNow, at)
			end
		end
		local worst = 0
		for index = 1, #wetNow, math.max(#wetNow // 300, 1) do
			worst = math.max(worst, nearestDry(wetNow[index], dryNow))
		end
		if level <= DeepCore.FLOODS then
			check(#dryNow > 0, `flood {level}: no floor is left`)
			check(
				worst <= farthest,
				`flood {level}: {math.round(worst)} studs to dry floor, {math.round(farthest)} can be run`
			)
			print(`  the farthest from dry floor as it comes: {math.round(worst)} studs`)
		else
			check(#dryNow == 0, `the last of it leaves {#dryNow} nodes dry`)
		end
		local dry, reachable = 0, 0
		for _, node in nodes do
			local at = floorOf(floor, node)
			if Lava.IsHot(field, at.X, at.Y, at.Z, math.huge) then continue end
			if DeepCore.IsUnder(map.Name, level, at.X, at.Z) then continue end
			dry += 1
			if ((at - field.Origin) * FLAT).Magnitude < 60 then
				reachable += 1
			end
		end
		print(
			string.format(
				"flood %d: %d nodes dry (%.1f%%), %d of them within 60 of the pool",
				level,
				dry,
				dry / #nodes * 100,
				reachable
			)
		)
	end
	DeepService.EndFlood()
elseif #levels == 0 then
	print("no Flood rows yet")
end

-- ============================== The Core's ending

if DeepService.Stage > 0 then
	-- The Core's ending, on the last of the floor (TheEnd): nobody hurt from his last hit to the end of it, the squad before him,
	-- the crowd broken at 8.8, the flood back at 11, and the wave held open all the while.
	-- Whether any of the flood's first level still burns.
	local ownField = DeepCore.Field(map.Name, DeepService.Stage) :: any
	local function isAnyUnder(): boolean
		for _, row in DeepCore.Floods(map.Name) do
			local x, z = (row.X0 + row.X1) / 2, (row.Z0 + row.Z1) / 2
			-- A row lies over the stage's own lava too, where that saved a box: hot with the flood gone as well.
			if row.Level ~= 1 or Lava.IsNear(ownField, x, z, 0.1) then continue end
			if DeepService.DryFor(x, z, row.Y) == 0 then return true end
		end
		return false
	end
	clearBodies()
	local pool = (DeepCore.Field(map.Name, DeepService.Stage) :: any).Origin
	local isFlooded = #levels > 0
	if isFlooded then
		for level = 1, DeepCore.FLOODS do
			DeepService.Flood(level, 0)
		end
	end
	for index = 1, 4 do
		local turn = index * math.pi / 2
		add(pool + Vector3.new(math.sin(turn) * 30, 0, math.cos(turn) * 30))
	end
	local core = EnemyWorld:entity()
	EnemyWorld:set(core, Components.Data, { Id = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds").TheCore })
	EnemyWorld:set(core, Components.Position, vector.create(pool.X, pool.Y, pool.Z))
	EnemyWorld:set(core, Components.Yaw, math.rad((DeepCore.PoolOf(map.Name) :: any).Face))
	local state = Round.State
	Round.State = "Fighting"
	local from = now
	removing:Fire(core, true)
	check(Round.IsEnding, "his wave is held open as he falls")
	run(0.4)
	for index, one in bodies do
		local out = ((one.Root.Position - pool) * FLAT).Magnitude
		check(out >= 39.5 and out <= 61, `player {index} is stood {math.round(out)} from him`)
		for other = 1, index - 1 do
			local away = (one.Root.Position - bodies[other].Root.Position).Magnitude
			check(away >= 4.5, `players {other} and {index} are stood {math.round(away * 10) / 10} apart`)
		end
	end
	run(10.4)
	check(blastAt ~= nil and math.abs(blastAt - from - 8.8) < 0.1, `the crowd breaks at {(blastAt or 0) - from}`)
	if isFlooded then check(isAnyUnder(), "the flood still stands at 10.8") end
	run(0.5)
	check(not isAnyUnder(), "the flood is back at 11.3")
	run(12)
	for index, one in bodies do
		check(not hurt[one.Entity], `player {index} burns in his ending`)
	end
	check(Round.IsEnding, "his wave is held open to 23.3")
	run(0.6)
	check(not Round.IsEnding, "and let go of at 23.6")
	-- Taken off by the console: only the flood goes with him.
	removing:Fire(core, false)
	check(not Round.IsEnding, "one taken off has no ending")
	Round.State = state
	EnemyWorld:delete(core)
	clearBodies()
	shieldedUntil = 0
	print("  his ending: checked")
end

-- ============================== A torn strip

local strips
for stage = 1, LAST do
	local raw, made = DeepCore.Raw(map.Name, stage)
	if not raw or made ~= stage or not raw.Tear then continue end
	local own = DeepCore.Field(map.Name, stage)
	if strips then check(#strips == #raw.Tear, `stage {stage} has {#raw.Tear} strips, the one before {#strips}`) end
	for number, row in raw.Tear do
		local was = strips and strips[number]
		check(
			not strips or (was and was.x == row.x and was.z == row.z and was.yaw == row.yaw),
			`strip {number} is another on stage {stage}`
		)
		-- Its edge may touch what lies there already.
		check(not Lava.IsNear(own, row.x, row.z, row.wide / 2 - 0.5), `strip {number} is in stage {stage}'s lava`)
		for other = 1, number - 1 do
			local away = math.sqrt((raw.Tear[other].x - row.x) ^ 2 + (raw.Tear[other].z - row.z) ^ 2)
			check(away >= 25, `strips {other} and {number} are {away} apart`)
		end
	end
	strips = raw.Tear
end
for number in DeepCore.Tears(map.Name) do
	check(DeepService.Tear(number, 1), `strip {number} tears`)
end

-- ============================== The stage past the last ground: that ground lies as it lay

if DeepService.Stage == DeepCore.STAGES - 1 then
	local stage = DeepService.Stage + 1
	clearBodies()
	local field = DeepCore.Field(map.Name, stage)
	local before = floor.Nav.NodeCount
	local stood = {}
	for _, node in openNodes(floor) do
		local at = floorOf(floor, node)
		if #bodies < 60 and random:NextNumber() < 0.02 then
			table.insert(stood, {
				One = add(at),
				IsHot = Lava.IsNear(field, at.X, at.Z, 0.01) and DeepService.DryFor(at.X, at.Z, at.Y) ~= math.huge,
			})
		end
	end
	Round.Round = stage * DeepCore.STAGE_WAVES + 1
	Round.State = "Resting"
	table.clear(told)
	table.clear(toldAt)
	table.clear(hurt)
	local isOver = false
	check(
		DeepService.Stay(function()
			isOver = true
		end),
		`stage {stage} comes when the squad stays`
	)
	run(2)
	for _, word in told do
		check(word.Act ~= EDeepActs.Throw, `stage {stage}: somebody is thrown by ground that lies still`)
	end
	for _, one in stood do
		local isHurt = (hurt[one.One.Entity] or 0) > 0
		check(
			isHurt == one.IsHot,
			`stage {stage}: {one.One.Start} {if one.IsHot then "is lava and burns nobody" else "is dry and burns"}`
		)
	end
	run(8)
	check(isOver, `stage {stage}: the run goes on`)
	check(floor.Nav.NodeCount == before, `stage {stage}: the ground changed ({floor.Nav.NodeCount} nodes of {before})`)
	print(`stage {stage}: checked`)
end

-- ============================== Back, and a wave jumped to

local reached = DeepService.Stage
local stayed = floor.Nav
DeepService.Reset()
check(DeepService.Stage == 0, "a reset ends the stages")
check(
	floor.Nav.NodeCount == first.Nav.NodeCount,
	`a reset gives the map back ({floor.Nav.NodeCount} nodes of {first.Nav.NodeCount})`
)
local isSame = floor.Nav.NodeCount == first.Nav.NodeCount
for node = 0, if isSame then first.Nav.NodeCount - 1 else -1 do
	if ArenaCore.NodeHeight(floor.Nav, node) ~= ArenaCore.NodeHeight(first.Nav, node) then isSame = false end
end
check(isSame, "a reset gives every floor back at its height")
if reached > 0 then
	Round.Round = reached * DeepCore.STAGE_WAVES + 5
	Round.OnJumped:Fire(Round.Round)
	run(1)
	check(DeepService.Stage == reached, `a wave jumped to is on stage {reached} ({DeepService.Stage})`)
	check(
		floor.Nav.NodeCount == stayed.NodeCount,
		`and on the ground of one stayed for ({floor.Nav.NodeCount} nodes of {stayed.NodeCount})`
	)
	local late = { Name = "Late" }
	table.clear(told)
	DeepService.OnPlayerConnected(late)
	check(
		told[1] and told[1].Player == late and told[1].Act == EDeepActs.Stage and told[1].Number == reached,
		"who comes in late is told the stage"
	)
end

-- ============================== Set, cleared and set again before the grid is out: always the last one's

if reached > 0 then
	clearBodies()
	local function gridNow(): string
		return buffer.tostring(ArenaCore.Nav.NodeHeight)
	end
	-- What each stage's grid is, alone and at once.
	local grids = {}
	for _, stage in { 0, 1, 2, reached } do
		DeepService.Reset()
		if stage > 0 then DeepService.Set(stage) end
		run(0.5)
		grids[stage] = gridNow()
	end
	check(grids[0] ~= grids[1] and grids[1] ~= grids[2], "two stages have one grid: nothing to tell apart")
	bakeFrames = 40
	local tries =
		{ { 1, 0, 1 }, { 1, 0 }, { 2, 0, 1 }, { 1, 2 }, { 1, 2, 0 }, { reached, 1, reached }, { reached, 0, reached } }
	if reached > 1 then table.insert(tries, { reached - 1, reached }) end
	for _, list in tries do
		for _, gap in { 0, 0.1, 0.5 } do
			DeepService.Reset()
			run(2)
			local before, from, out = dropped, bakes, 0
			local was = ArenaCore.Nav
			for _, stage in list do
				DeepService.Set(stage)
				run(gap, function()
					if ArenaCore.Nav ~= was then
						was = ArenaCore.Nav
						out += 1
					end
				end)
			end
			check(out == 0, `{table.concat(list, " ")}, {gap} s apart: {out} grids of ground that is gone are out`)
			run(3)
			local last = list[#list]
			check(gridNow() == grids[last], `{table.concat(list, " ")}, {gap} s apart: the grid is not stage {last}'s`)
			check(#waiting == 0, `{table.concat(list, " ")}, {gap} s apart: a bake still goes`)
			check(not DeepService.IsComing(), `{table.concat(list, " ")}, {gap} s apart: stage {last} never lies`)
			if gap == 0.1 then
				print(`  {table.concat(list, " ")}: {bakes - from} bakes begun, {dropped - before} dropped`)
			end
		end
	end
	bakeFrames = 0
	DeepService.Reset()
end
check(Bursts ~= nil and fs ~= nil, "")

print(if failed == 0 then "all of it holds" else `{failed} FAILED`)
if failed > 0 then process.exit(1) end
