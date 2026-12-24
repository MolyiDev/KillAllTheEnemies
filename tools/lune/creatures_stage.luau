-- A flat 160-stud arena with the real crowd on it (EnemiesService, EnemyMovementService, EnemyAttacksService,
-- CreaturesService, enemiesUpdate) and small stand-ins round it: a network that writes down what is sent, players who
-- stand where they are put. For the checks of one creature's life (creatures_tick.luau, creatures_crab.luau). `only`:
-- the kinds loaded for real (the rest are empty, so one half written by somebody else is never in the way).
return function(H, only: { string })
	local stage = { Sent = {}, Struck = {}, Clock = 0 }
	local function record(name: string)
		return function(...)
			table.insert(stage.Sent, { Name = name, At = stage.Clock, Args = table.pack(...) })
		end
	end
	local function space()
		return setmetatable({}, {
			__index = function(self, key)
				local event = { FireAll = record(key), Fire = record(key), FireList = record(key), On = function() end }
				rawset(self, key, event)
				return event
			end,
		})
	end
	H.Stub("ServerScriptService/GlobalServer/Network", {
		Server = setmetatable({}, {
			__index = function(self, key)
				local made = space()
				rawset(self, key, made)
				return made
			end,
		}),
	})
	-- One player who is shown everything.
	local WATCHER = { Name = "Watcher" }
	local function add(_, out)
		table.insert(out, WATCHER)
		return out
	end
	H.Stub("ServerScriptService/Server/Services/AOIService", {
		PlayerStates = {},
		Subscribe = function() end,
		SubscribeEveryone = function() end,
		GetVisiblePlayersInto = function(_, _, _, _, out)
			return add(nil, out)
		end,
		GetSubscribedPlayersInto = add,
		PopSubscribedPlayersInto = add,
		OnEnemyRemoved = function() end,
		BuildSubscribedPerPlayerLists = function(ids, result)
			result[WATCHER] = table.clone(ids)
		end,
		PopSubscribedPlayersMultiple = function(ids, result)
			result[WATCHER] = table.clone(ids)
		end,
		ReleasePerPlayerLists = table.clear,
		Tick = function() end,
		Reset = function() end,
	})
	H.Stub("ServerScriptService/Server/Services/CharacterService", {
		Damage = function(character, amount, source)
			table.insert(stage.Struck, { Character = character, Amount = amount, Source = source, At = stage.Clock })
		end,
	})
	H.Stub("ServerScriptService/Server/Services/DefenseService", {
		GetInRadius = function(_, _, out)
			return out
		end,
		GetBarricades = function()
			return 0
		end,
	})
	H.Stub("ServerScriptService/Server/Utils/passives", {
		Get = function()
			return 0
		end,
	})
	H.Stub("ReplicatedStorage/GlobalShared/Core/ConfigsCore", { Observe = function() end })
	H.Stub("ReplicatedStorage/GlobalShared/Core/SwitchesCore", {
		IsEnemyOn = function()
			return true
		end,
	})
	H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getPlayerFromCharacterEntity", function(entity)
		return stage.PlayerOf[entity]
	end)
	H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function(_, direction)
		return nil, vector.magnitude(direction)
	end)
	stage.PlayerOf = {}
	for _, kind in { "BentMiner", "BurstTick", "CartCrab", "CrystalEye", "NestWalker", "RockWorm", "WebSpinner" } do
		if table.find(only, kind) then continue end
		H.Stub(`ServerScriptService/Server/Services/CreaturesService/Kinds/{kind}`, {})
	end

	local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
	local W, D, CELL = 80, 80, 2
	local floors = table.create(W * D)
	for i = 1, W * D do
		floors[i] = { 0 }
	end
	ArenaCore.Nav = ArenaCore.Build(W, D, CELL, -(W - 1) * CELL / 2, -(D - 1) * CELL / 2, floors)
	H.require("ServerScriptService/Server/Services/NavService").Reset()

	local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
	local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
	local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
	local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
	local CharacterCore = H.require("ReplicatedStorage/GlobalShared/Core/CharacterCore")
	local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
	local EnemiesService = H.require("ServerScriptService/Server/Services/EnemiesService")
	local EnemyAttacksService = H.require("ServerScriptService/Server/Services/EnemyAttacksService")
	local EnemyMovementService = H.require("ServerScriptService/Server/Services/EnemyMovementService")
	H.require("ServerScriptService/Server/Services/CreaturesService")
	EnemyMovementService.IsRunning = true
	stage.Components, stage.Tags, stage.EnemyWorld, stage.World = Components, Tags, EnemyWorld, World
	stage.Enemies, stage.Attacks, stage.Movement = EnemiesService, EnemyAttacksService, EnemyMovementService

	-- A player standing at `feet`, never moving unless MoveTo or Run says so.
	local nextId = 0
	local runners = {}
	function stage.Player(feet: vector)
		nextId += 1
		local id = nextId
		local entity = World:entity()
		local root = {
			Size = vector.create(2, 2, 1),
			Position = nil,
			AssemblyLinearVelocity = nil,
			CFrame = { LookVector = { X = 0, Y = 0, Z = -1 } },
		}
		local player = { Entity = entity, Id = id, Feet = feet, Velocity = vector.zero, Root = root }
		-- The engine's Vector3 reads X, Lune's bare vectors x: each point is given both.
		local function point(v: vector)
			return setmetatable({ X = v.x, Y = v.y, Z = v.z, x = v.x, y = v.y, z = v.z }, {
				__index = v,
			})
		end
		function player.Sync()
			root.Position = point(player.Feet + vector.create(0, 3, 0))
			root.AssemblyLinearVelocity = point(player.Velocity)
		end
		root.Size = point(root.Size)
		player.Sync()
		World:set(entity, Components.HumanoidRootPart, root)
		World:set(entity, Components.Humanoid, { HipHeight = 2 })
		World:add(entity, Tags.Character)
		World:add(entity, Tags.Alive)
		CharacterCore.AddCharacter(entity, id)
		stage.PlayerOf[entity] = { Name = `P{id}` }
		function player.Leave()
			World:delete(entity)
			runners[player] = nil
		end
		runners[player] = true
		return player
	end

	-- `seconds` of the match at 60 frames a second, `each(clock)` before every frame.
	function stage.Run(seconds: number, each: ((number) -> ())?)
		local dt = 1 / 60
		for _ = 1, math.round(seconds / dt) do
			if each then each(stage.Clock) end
			for player in runners do
				player.Feet += player.Velocity * dt
				player.Sync()
			end
			H.step(dt)
			stage.Clock = TimeCore.EnemyClock
		end
	end

	function stage.Spawn(id: number, at: vector, healthScale: number?)
		local _, entity = EnemiesService.Spawn(id, at, healthScale or 1, 1, 1)
		return entity
	end
	function stage.Get(entity, name: string)
		return if EnemyWorld:contains(entity) then EnemyWorld:get(entity, Components[name]) else nil
	end
	function stage.Count(name: string): number
		local count = 0
		for _, sent in stage.Sent do
			if sent.Name == name then
				count += 1
			end
		end
		return count
	end
	function stage.Clean()
		EnemiesService.ClearAll()
		EnemyAttacksService.Reset()
		for player in table.clone(runners) do
			player.Leave()
		end
		table.clear(stage.Sent)
		table.clear(stage.Struck)
	end

	stage.Failed, stage.Checked = 0, 0
	function stage.Check(isTrue: any, what: string)
		stage.Checked += 1
		if isTrue then return end
		stage.Failed += 1
		print("  FAIL " .. what)
	end
	return stage
end
