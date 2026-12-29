-- The tutorial's story (TutorialService) played by every kind of player on the real map, headless: the service's own
-- code, its field, the flowfields and enemiesUpdate on the map's own floor, with the engine, the network and the other
-- services stood in for, and a player and their client that act as told (POLICIES). Prints each beat's seconds, and
-- fails a run that hangs, overstays a beat (CEILING) or leaves nothing near in a fight (BORED). Then the spots the
-- story picks (the T-Rex's burst, a pour) are asked for from all over the floor: how often none is found. The one pod's
-- (PodSpot) needs the engine's rays: stood in for here. Run after changing TutorialService (its Field and RexSpot too)
-- or TutorialCore.
-- The map comes out of the Game place open in Studio:
--   python3 tools/maps/pull.py FossilDig <map.rbxm>
--   lune run tools/lune/tutorial.luau "$PWD" <map.rbxm> [a policy, all, again, spots or hand] [another TutorialService/init.luau]
-- SEED sets the player's run and shots; LOG=1 prints every step told; WAVES=0 plays the story with its waves not counted
-- (TutorialCore.COUNTS_WAVES, as the live game has it until it is switched on there), 1 (as here without it) counted.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
local floorsOf = require("../maps/floors")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local WANTED = process.args[3] or "all"
local SEED = tonumber(process.env.SEED) or 1
local IS_LOG = process.env.LOG == "1"
local SERVICE = "ServerScriptService/Server/Services/TutorialService"
local COUNTS_WAVES = process.env.WAVES ~= "0"
H.Rewrite["ReplicatedStorage/Shared/Core/TutorialCore"] = function(source: string): string
	local changed, count = string.gsub(source, "COUNTS_WAVES = [^\n]+\n", `COUNTS_WAVES = {COUNTS_WAVES}\n`, 1)
	assert(count == 1, "TutorialCore has no COUNTS_WAVES")
	return changed
end
local DT = 1 / 20
-- The Game place's walk (StarterPlayer.CharacterWalkSpeed).
local WALK = 22
-- A monster farther than this is not near; this long with none near, in a beat that has a fight in it, bores.
local NEAR, BORED = 45, 7
-- A run is over by this long, or it hangs.
local MOST_SECONDS = 420
-- The longest a beat may last (real seconds, Roblox's menu left out), for anybody.
local CEILING = {
	Out = 10,
	Wave = 30,
	Upgrade = 22,
	More = 36,
	Third = 36,
	Stretch = 7,
	Shoot = 14,
	Stand = 19,
	Rex = 14,
	RexUp = 9,
	Charge = 22,
	Cannon = 11,
	Down = 3,
	Shard = 5,
	OnePod = 13,
	Escape = 42,
}
-- How far the T-Rex may be from them as the slow motion takes his burst: over them, the scene's frame.
local REX_GAP = { Min = 18, Max = 38 }
local FIGHTS = { Wave = true, More = true, Third = true, Stand = true }

-- The funnel's steps between the pod's landing and the tutorial's end, in order, off the service that logs them: every
-- one must be told of every player, in that order. The client's own word (its scenes, a prompt up) never comes from one
-- that says nothing.
local FUNNEL: { string } = {}
do
	local source = fs.readFile(`{process.args[1]}/src/Global/Server/Services/AnalyticsEventsService.luau`)
	local list = string.match(source, "local ONBOARDING_STEPS = table%.freeze%({(.-)\n}%)") :: string
	for name in string.gmatch(string.match(list, '"PodHit".-"TutorialOver"') :: string, '"(%w+)"') do
		table.insert(FUNNEL, name)
	end
end
local CLIENT_ONLY =
	{ SceneInsideThePod = true, DecoyAsked = true, SceneLiftOff = true, ScenePhoto = true, SceneDigAfter = true }

-- ============================== The map ==============================

local map = floorsOf.Read(process.args[2])
local heapModel = map:FindFirstChild("TRexFossil", true)
local bone = heapModel and heapModel.PrimaryPart
local heap = bone
	and {
		PrimaryPart = { Position = bone.CFrame.Position, CFrame = bone.CFrame },
		IsA = function()
			return true
		end,
	}
local arena = {
	FindFirstChild = function(_, name: string)
		return if name == "TRexFossil" then heap else nil
	end,
}
H.StubService("Workspace", {
	Gravity = 196.2,
	FindFirstChild = function(_, name: string)
		return if name == "Arena" then arena else nil
	end,
	Raycast = function()
		return nil
	end,
})
local spawnAt = map:FindFirstChildWhichIsA("SpawnLocation", true).CFrame.Position
local floors = floorsOf.Of(H, map)
local ArenaCore, nav = floors.ArenaCore, floors.Nav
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

-- ============================== A clock of its own ==============================

local clock = 0
local timers = {}
H.Os = setmetatable({
	clock = function(): number
		return clock
	end,
}, { __index = os })
H.Task = {
	delay = function(seconds: number, fn: any, ...)
		local item = { At = clock + seconds, Fn = fn, Args = { ... } }
		table.insert(timers, item)
		return item
	end,
	cancel = function(item: any)
		local index = table.find(timers, item)
		if index then table.remove(timers, index) end
	end,
	defer = function(fn: any, ...)
		table.insert(timers, { At = clock, Fn = fn, Args = { ... } })
	end,
	spawn = function(fn: any, ...)
		fn(...)
	end,
	wait = function() end,
}

local function stepTimers()
	for i = #timers, 1, -1 do
		local item = timers[i]
		if not item or clock < item.At then continue end
		table.remove(timers, i)
		item.Fn(table.unpack(item.Args))
	end
end

-- ============================== A run ==============================

type TPolicy = {
	-- Where they go: "stay", "far" (the floor's farthest corner), "run" (all over, never stopping), "circle" (round the
	-- landing), "crystal" (a crystal's edge), "pit", "turn" (back and forth, turning every second or so).
	Moves: string,
	Shoots: boolean,
	-- Seconds until a prompt is pressed; nil leaves it to its ladder.
	Presses: number?,
	-- Presses the gun's key all the time; loses every bit of Gold to something else.
	IsMashing: boolean?,
	Spends: boolean?,
	-- Their body is lost (out of the map) this far into the wave.
	DiesAt: number?,
	-- Opens Roblox's menu for this long in every beat.
	Menu: number?,
	-- Lands a shot every five seconds: their waves are as long as they make them.
	IsSlow: boolean?,
	-- Their client never answers.
	IsMute: boolean?,
	-- Holds to skip every second of the run: the intro, the T-Rex's arrival and the escape.
	IsSkipping: boolean?,
	-- And what follows the Cannon's press, this step of it told (ESteps' name): the rest of the story goes to its results.
	-- "Escape": held a breath before the pod's door, told only once the escape is on.
	SkipsAt: string?,
}
local POLICIES: { [string]: TPolicy } = {
	normal = { Moves = "circle", Shoots = true, Presses = 2.5 },
	fast = { Moves = "circle", Shoots = true, Presses = 0.8 },
	statue = { Moves = "stay", Shoots = true },
	idle = { Moves = "stay", Shoots = false },
	far = { Moves = "far", Shoots = true, Presses = 2.5 },
	["far idle"] = { Moves = "far", Shoots = false },
	runner = { Moves = "run", Shoots = true, Presses = 2.5 },
	["runner idle"] = { Moves = "run", Shoots = false },
	masher = { Moves = "circle", Shoots = true, Presses = 0.2, IsMashing = true },
	spender = { Moves = "stay", Shoots = true, Spends = true },
	crystal = { Moves = "crystal", Shoots = true, Presses = 2.5 },
	pit = { Moves = "pit", Shoots = true, Presses = 2.5 },
	fallen = { Moves = "circle", Shoots = true, Presses = 2.5, DiesAt = 3 },
	menu = { Moves = "stay", Shoots = true, Presses = 4, Menu = 25 },
	mute = { Moves = "run", Shoots = true, IsMute = true },
	turner = { Moves = "turn", Shoots = true, Presses = 2.5 },
	slow = { Moves = "stay", Shoots = true, Presses = 6, IsSlow = true },
	skipper = { Moves = "circle", Shoots = true, Presses = 2.5, IsSkipping = true },
	["skips press"] = { Moves = "circle", Shoots = true, Presses = 2.5, IsSkipping = true, SkipsAt = "Charge" },
	["skips beam"] = { Moves = "circle", Shoots = true, Presses = 2.5, IsSkipping = true, SkipsAt = "Cannon" },
	["skips fall"] = { Moves = "run", Shoots = true, Presses = 2.5, IsSkipping = true, SkipsAt = "Down" },
	["skips shard"] = { Moves = "circle", Shoots = true, Presses = 2.5, IsSkipping = true, SkipsAt = "Shard" },
	["skips pod"] = { Moves = "stay", Shoots = true, Presses = 2.5, IsSkipping = true, SkipsAt = "OnePod" },
	["skips door"] = { Moves = "circle", Shoots = true, Presses = 2.5, SkipsAt = "Escape" },
}
local ORDER = {
	"normal",
	"fast",
	"statue",
	"idle",
	"far",
	"far idle",
	"runner",
	"runner idle",
	"masher",
	"spender",
	"crystal",
	"pit",
	"fallen",
	"menu",
	"mute",
	"turner",
	"slow",
	"skipper",
	"skips press",
	"skips beam",
	"skips fall",
	"skips shard",
	"skips pod",
	"skips door",
}
-- What a hold after the Cannon's press runs past, never told as seen.
local STORY_END: { [string]: boolean } =
	{ CannonCalled = true, TRexDown = true, ShardTaken = true, PodCalled = true, PodLanded = true }

local function signal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, fn in listeners do
				fn(...)
			end
		end,
	}
end

-- The service with its own locals handed out, for the spots to be asked for.
local function exposed(file: string): string
	local source = fs.readFile(file)
	local handed = {}
	for _, name in { "pourSpot", "pickPour" } do
		assert(string.find(source, `local function {name}(`, 1, true), `TutorialService has no {name}`)
		table.insert(handed, `{name} = {name}`)
	end
	table.insert(handed, "Story = function() return story end")
	table.insert(handed, "Field = function() return field end")
	local last = "return Ignis.Register(TutorialService)"
	assert(string.find(source, last, 1, true), "TutorialService does not end as it did")
	source = string.gsub(source, "return Ignis%.Register%(TutorialService%)", function()
		return `TutorialService.Probe = \{ {table.concat(handed, ", ")} }\n{last}`
	end)
	local out = `{process.env.TMPDIR or "/tmp"}/tutorial-service-{math.random(1, 1e9)}.luau`
	fs.writeFile(out, source)
	return out
end
local serviceFile = exposed(process.args[4] or `{process.args[1]}/src/Game/Server/Services/TutorialService/init.luau`)

-- Everything the story runs on, loaded afresh.
local function newGame()
	H.Forget()
	-- The service's own dice too: a run that fails fails again.
	H.Seed = SEED * 104729 + 7
	clock = 0
	table.clear(timers)
	local G: any = { Gold = 0, Step = 1, IsGod = false, Kills = 0 }
	local player: any = { Name = "Player", UserId = 1, Parent = true }
	G.Player = player
	H.StubService("Players", {
		GetPlayers = function()
			return { player }
		end,
	})

	local handlers = {}
	local events = setmetatable({}, {
		__index = function(_, name: string)
			return {
				On = function(fn)
					handlers[name] = fn
				end,
				Fire = function(...)
					if G.OnTold then G.OnTold(name, ...) end
				end,
				FireAll = function() end,
				FireList = function() end,
			}
		end,
	})
	local domain = setmetatable({}, {
		__index = function()
			return events
		end,
	})
	H.Stub("ServerScriptService/GlobalServer/Network", { Server = domain, Client = domain })
	H.Stub("ServerScriptService/GlobalServer/NetworkMeta", { Server = domain, Client = domain })
	G.Beat = function(beat: number, crystal: number?)
		handlers.TutorialBeat(player, beat, crystal or 0)
	end
	G.VoteSkip = function()
		handlers.VoteSkip(player)
	end

	local held = {}
	G.Held = held
	local function isBare(feet: vector, size: any, lift: number): boolean
		for x = -size.X / 2, size.X / 2, 1.5 do
			for z = -size.Z / 2, size.Z / 2, 1.5 do
				for _, hit in floors.SolidAt(feet.x + x, feet.z + z) do
					if hit.Top > feet.y + lift and hit.Bottom < feet.y + lift + size.Y then return false end
				end
			end
		end
		return true
	end
	H.Stub("ServerScriptService/Server/Utils/mapRoom", {
		Hold = function(key: string, at: vector, radius: number)
			held[key] = { At = at, Radius = radius }
		end,
		Free = function(key: string)
			held[key] = nil
		end,
		IsClear = function(feet: vector, size: any, lift: number): boolean
			for _, one in held do
				if flat(one.At, feet) < one.Radius + math.max(size.X, size.Z) / 2 then return false end
			end
			return isBare(feet, size, lift)
		end,
		IsBare = isBare,
	})

	local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
	local Core = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
	Core.Nav = nav
	local NavService = H.require("ServerScriptService/Server/Services/NavService")
	NavService.Reset()
	local jecs = H.require("ReplicatedStorage/Packages/jecs")
	local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
	local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
	local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
	local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
	local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
	local BossesCore = H.require("ReplicatedStorage/Shared/Core/BossesCore")
	local TutorialCore = H.require("ReplicatedStorage/Shared/Core/TutorialCore")
	local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
	local AbilitiesCore = H.require("ReplicatedStorage/GlobalShared/Core/AbilitiesCore")
	local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
	local EClassesIds = H.require("ReplicatedStorage/Types/Enums/Data/EClassesIds")
	local hash = EnemiesCore.EnemiesSpatialHash
	hash:Reset()
	G.TimeCore, G.TutorialCore, G.EnemyWorld, G.Components, G.Tags =
		TimeCore, TutorialCore, EnemyWorld, Components, Tags
	G.Bodies = EnemyWorld:query(Components.Position):with(Tags.Enemy):cached()

	-- The body: its root's Position follows the CFrame written.
	local rootData: any = {
		CFrame = CFrame.new(spawnAt + Vector3.new(0, 3, 0)),
		Anchored = false,
		AssemblyLinearVelocity = Vector3.zero,
		Size = Vector3.new(2, 2, 1),
		IsDescendantOf = function(): boolean
			return G.HasBody ~= false
		end,
	}
	local root = setmetatable({}, {
		__index = function(_, key: string)
			if key == "Position" then return rootData.CFrame.Position end
			return rootData[key]
		end,
		__newindex = function(_, key: string, value: any)
			rootData[key] = value
		end,
	})
	G.Root = root
	local character: any = World:entity()
	World:set(character, Components.HumanoidRootPart, root)
	World:set(character, Components.CurrentHealth, 100)
	World:set(character, Components.InstanceId, 1)
	World:add(character, Tags.Alive)
	H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getCharacterEntityFromPlayer", function()
		return if G.HasBody == false then nil else character
	end)
	G.Look = Vector3.new(0, 0, -1)

	-- ------------------------------ The services

	local removing = signal()
	local nextId = 10
	local EnemiesService: any = { OnEnemyRemoving = removing }
	function EnemiesService.Spawn(id: number, at: vector, healthScale: number?)
		local data = DataCore.Enemies.ById[id]
		nextId += 1
		local size = data.CollisionSize
		local half = vector.create(size.X / 2, size.Y / 2, size.Z / 2)
		local health = data.BaseMaxHealth * (healthScale or 1)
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
			Components.MaxHealth,
			Components.CurrentHealth,
			Tags.Enemy,
		}, {
			at,
			vector.zero,
			vector.zero,
			math.max(size.X, size.Z),
			half,
			data.Mass,
			data.RiseSeconds or 0,
			if data.RiseSeconds then 0 else 1,
			0,
			data.BaseMovementSpeed,
			0,
			nextId,
			data,
			data.BaseDamage,
			health,
			health,
		})
		if data.IsBoss then EnemyWorld:add(body, Tags.Boss) end
		hash:AddAABB(body, at, half)
		return nextId, body
	end
	local function drop(body: any, isKill: boolean)
		if not EnemyWorld:contains(body) then return end
		if isKill then
			G.Gold += 25
			G.Kills += 1
			if EnemyWorld:has(body, Tags.Boss) then G.RexKills = (G.RexKills or 0) + 1 end
		end
		removing:Fire(body, isKill)
		if not EnemyWorld:has(body, Tags.Submerged) then hash:Remove(body) end
		EnemyWorld:delete(body)
	end
	function EnemiesService.Kill(_, body: any)
		drop(body, true)
	end
	function EnemiesService.KillMultiple(_, bodies: { any })
		for _, body in bodies do
			drop(body, true)
		end
	end
	function EnemiesService.Remove(body: any, _: boolean)
		drop(body, false)
	end
	function EnemiesService.ClearAll()
		local all = {}
		for body in G.Bodies do
			table.insert(all, body)
		end
		for _, body in all do
			drop(body, false)
		end
	end
	function EnemiesService.ShowArrivalToEveryone() end
	function EnemiesService.ShowToEveryone() end
	function EnemiesService.Burrow(body: any, seconds: number)
		EnemyWorld:set(body, Components.AttackWindup, seconds + 0.5)
		EnemyWorld:set(body, Components.AttackIndex, 0)
	end
	function EnemiesService.Resurface(body: any, at: vector)
		G.Resurfaced = (G.Resurfaced or 0) + 1
		EnemyWorld:set(body, Components.Position, at)
		EnemyWorld:set(body, Components.Velocity, vector.zero)
		EnemyWorld:set(body, Components.AttackWindup, 2)
		EnemyWorld:set(body, Components.AttackIndex, 0)
		hash:Update(body, at)
	end
	G.Hurt = function(body: any, damage: number)
		local left = EnemyWorld:get(body, Components.CurrentHealth) - damage
		if left <= 0 then
			drop(body, true)
		else
			EnemyWorld:set(body, Components.CurrentHealth, left)
		end
	end
	-- The arena's sight, a sample a stud along the ray.
	H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function(from: any, way: any): (any, number)
		local length = way.Magnitude
		for along = 0, length, 1 do
			local at = from + way * (along / length)
			for _, hit in floors.SolidAt(at.X, at.Z) do
				if at.Y < hit.Top and at.Y > hit.Bottom and string.sub(hit.Name, 1, 4) ~= "Caps" then
					return hit, along
				end
			end
		end
		return nil, length
	end)
	local services = "ServerScriptService/Server/Services/"
	H.Stub(services .. "EnemiesService", EnemiesService)

	-- The save: what the tutorial writes of itself (HasLanded, Step).
	G.Profile = { Tutorial = { Step = 0 } }
	H.Stub("ServerScriptService/GlobalServer/Services/DatabaseService", {
		Get = function()
			return G.Profile
		end,
		Update = function(_, mutate)
			return mutate(G.Profile) == true
		end,
	})
	-- What the onboarding funnel is told, each step once as the real service keeps it, and how each beat ended.
	G.Funnel, G.Beats = {}, {}
	H.Stub("ServerScriptService/GlobalServer/Services/AnalyticsEventsService", {
		LogOnboarding = function(_, step: string)
			if not table.find(G.Funnel, step) then table.insert(G.Funnel, step) end
		end,
		LogTutorialBeat = function(_, beat: string, seconds: number, how: string)
			table.insert(G.Beats, string.format("%s %.1f %s", beat, seconds, how))
		end,
	})
	H.Stub(services .. "AOIService", {
		GetCameraLook = function()
			return G.Look
		end,
		IsSeen = function(_, x: number, _, z: number): boolean
			local at = rootData.CFrame.Position
			local way = Vector3.new(x - at.X, 0, z - at.Z)
			return way:Dot(G.Look) > way.Magnitude * 0.6
		end,
	})
	local human = DataCore.Classes.ById[EClassesIds.Human]
	local cast = signal()
	H.Stub("ServerScriptService/GlobalServer/Services/EquipmentService", { SetBare = function() end })
	H.Stub("ServerScriptService/GlobalServer/Services/AbilityService", {
		OnCast = cast,
		Keep = function() end,
		Detonate = function() end,
		FillUltimate = function() end,
		GetClass = function()
			return human
		end,
		CastFor = function(_, slot: number)
			local ability = AbilitiesCore.AbilityAt(human, slot) or { Kind = "Orbital" }
			cast:Fire(player, ability, slot == AbilitiesCore.UltimateSlot(human), root)
		end,
	})
	H.Stub(services .. "CharacterService", {
		SetGod = function(_, isGod: boolean)
			G.IsGod = isGod
		end,
		IsGod = function(): boolean
			return G.IsGod
		end,
		IsAlive = function(): boolean
			return G.HasBody ~= false
		end,
		CanRevive = function(): boolean
			return G.HasBody == false
		end,
		Revive = function()
			G.HasBody = true
			rootData.CFrame = CFrame.new(spawnAt + Vector3.new(0, 3, 0))
			rootData.Anchored = false
			World:set(character, Components.CurrentHealth, 100)
		end,
		AddGuard = function() end,
	})
	H.Stub(services .. "EconomyService", {
		GetGold = function(): number
			return G.Gold
		end,
		AddGold = function(_, amount: number)
			G.Gold += amount
		end,
	})
	H.Stub(services .. "PodService", {
		LandingFor = function()
			local y = Core.GetFloorY(spawnAt.X, spawnAt.Z, spawnAt.Y + 6)
			return CFrame.new(spawnAt.X, y, spawnAt.Z)
		end,
	})
	H.Stub(services .. "RoundService", {
		Begin = function() end,
		HoldWaves = function() end,
		HoldForBoss = function() end,
	})
	local PRICES = { 0, 100, 400, 900 }
	G.Upgrade = function(): boolean
		local price = PRICES[G.Step + 1]
		if not price or G.Gold < price or G.HasBody == false then return false end
		G.Gold -= price
		G.Step += 1
		return true
	end
	H.Stub(services .. "WeaponService", {
		StepOf = function(): number
			return G.Step
		end,
		NextPrice = function(): number?
			return PRICES[G.Step + 1]
		end,
		Upgrade = function()
			return G.Upgrade()
		end,
		GiveForRun = function()
			G.Step = 9
		end,
		Disarm = function() end,
		ShotAt = function(): number
			return G.ShotAt or -math.huge
		end,
	})
	H.Stub(services .. "UpgradesService/Pod", { RaiseDome = function() end, BurstDome = function() end })
	H.Stub(services .. "EnemyMovementService", {
		LureReaching = function() end,
	})
	H.Stub(SERVICE .. "/PodSpot", {
		Ground = function()
			return {}
		end,
		FloorAt = function(_, _, y: number): number
			return y - 3
		end,
		Find = function(_, feet: any): any
			return CFrame.new(feet + Vector3.new(0, 0, -34))
		end,
	})
	-- Thrown out at once: the carry is EnemyMovementService's.
	H.Stub(services .. "EventsService/Shockwave", {
		Step = function() end,
		Throw = function(at: vector, throw: any)
			for body, position in G.Bodies do
				local away = flat(position, at)
				if away > throw.Reach or away < 1e-3 or EnemyWorld:has(body, Tags.Boss) then continue end
				local to = at + (position - at) * ((throw.Reach + throw.Past) / away)
				local y = Core.GetFloorY(to.x, to.z, at.y + 6)
				if y then EnemyWorld:set(body, Components.Position, vector.create(to.x, y, to.z)) end
			end
		end,
	})
	local CutsceneService = H.require(services .. "CutsceneService")
	-- The T-Rex: on a stage 50 studs off, his intro held, then under and up at the spot asked for.
	H.Stub(services .. "BossIntroService", {
		Arrive = function(id: number)
			local at = root.Position - Vector3.new(0, 3, 0)
			local _, body = EnemiesService.Spawn(id, vector.create(at.X + 50, at.Y, at.Z))
			CutsceneService.Play(BossesCore.IntroSeconds(DataCore.Enemies.ById[id].Boss.Intro))
			return body
		end,
	})
	H.Stub(services .. "BossService", {
		-- As BossService runs a story's dive: his head goes under the floor after the spot, asked all the way and as he
		-- breaks it (its Tune's DIVE_CATCH, MIN_UNDER, STORY_UNDER and STORY_WARNING).
		DiveTo = function(body: any, aim: any): boolean
			local spot = aim(0)
			if not spot then return false end
			local kit = DataCore.Enemies.ById[EEnemiesIds.TRex].Boss
			G.Dive = {
				Body = body,
				Aim = aim,
				Kit = kit,
				Head = EnemyWorld:get(body, Components.Position),
				At = TimeCore.GameClock,
				Under = TimeCore.GameClock + kit.DiveUnder,
			}
			return true
		end,
	})
	G.StepDive = function()
		local dive = G.Dive
		if not dive or not EnemyWorld:contains(dive.Body) or TimeCore.IsPaused then return end
		local now = TimeCore.GameClock
		if now < dive.Under then return end
		if not EnemyWorld:has(dive.Body, Tags.Submerged) then
			EnemyWorld:add(dive.Body, Tags.Submerged)
			hash:Remove(dive.Body)
		end
		if not dive.Up then
			local spot = dive.Aim(0.45)
			local way = spot - dive.Head
			local far = flat(spot, dive.Head)
			if (far <= 4 and now - dive.Under >= 0.6) or now - dive.Under >= 2 then
				dive.Up = now + 0.45
			elseif far > 0.1 then
				dive.Head += way * math.min(dive.Kit.DiveSpeed * DT / far, 1)
			end
			return
		end
		if now < dive.Up then return end
		G.Dive = nil
		local spot = dive.Aim(0)
		EnemyWorld:remove(dive.Body, Tags.Submerged)
		EnemyWorld:set(dive.Body, Components.Position, spot)
		hash:AddAABB(dive.Body, spot, EnemyWorld:get(dive.Body, Components.HalfExtents))
	end

	H.Replace(SERVICE, serviceFile)
	local service = H.require(SERVICE)
	service.OnFinished:Connect(function()
		G.IsOver = true
	end)
	if service.OnStart then service.OnStart() end
	G.Service, G.Probe = service, service.Probe

	-- ------------------------------ The crowd

	local enemiesUpdate = H.require("ServerScriptService/Server/Utils/enemiesUpdate")
	local crowdTactics = H.require("ServerScriptService/Server/Utils/crowdTactics")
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
		:without(Tags.Boss)
		:cached()
	local fallen = {}
	local tick: any = {
		Dt = 0.1,
		CharacterFeet = {},
		CharacterRuns = {},
		CharacterTurns = { 0 },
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
		OnAttackStarted = function() end,
		OnSwingLanded = function() end,
		OnFellOut = function(body: any)
			table.insert(fallen, body)
		end,
	}
	local since, ticks = 0, 0
	G.StepCrowd = function(dt: number)
		since += TimeCore.GetEnemyDeltaTime(dt)
		if since < 0.1 then return end
		since = 0
		ticks += 1
		local at = root.Position - Vector3.new(0, 3, 0)
		table.clear(tick.CharacterFeet)
		if G.HasBody ~= false then tick.CharacterFeet[1] = vector.create(at.X, at.Y, at.Z) end
		tick.CharacterRuns[1] = G.Run or vector.zero
		NavService.SetCharacterNode(1, Core.NodeAt(nav, at.X, at.Y, at.Z, 0.75))
		local field = NavService.CharacterFields[1]
		if field and ticks % 5 == 1 then NavService.Flood(nav, field) end
		enemiesUpdate(query, tick, {})
		for _, body in fallen do
			drop(body, false)
		end
		table.clear(fallen)
	end
	return G
end

-- The way over the floor to `goal`: each node's next one.
local function wayTo(goal: number, blocked: buffer): { [number]: number }
	local nextOf, queue, index = { [goal] = goal }, { goal }, 1
	while queue[index] do
		local node = queue[index]
		index += 1
		for at = buffer.readu32(nav.IncomingStart, node * 4), buffer.readu32(nav.IncomingStart, node * 4 + 4) - 1 do
			local from = buffer.readi32(nav.IncomingNode, at * 4)
			if from < 0 or nextOf[from] or buffer.readu8(blocked, from) ~= 0 then continue end
			nextOf[from] = node
			table.insert(queue, from)
		end
	end
	return nextOf
end

local function play(name: string): boolean
	local policy = POLICIES[name]
	local G = newGame()
	local rng = H.Random.new(SEED * 7919 + 17)
	local TutorialCore, TimeCore = G.TutorialCore, G.TimeCore
	local EBeats, ESteps = TutorialCore.EBeats, TutorialCore.ESteps
	local steps = {}
	for key, value in ESteps do
		steps[value] = key
	end
	local blocked = H.require("ServerScriptService/Server/Services/NavService").Blocked
	local due = {}
	local function after(seconds: number, fn: () -> ())
		table.insert(due, { At = clock + seconds, Fn = fn })
	end
	-- `beat` from their client, its wire's delay with it.
	local function send(beat: number, seconds: number, crystal: number?)
		if policy.IsMute then return end
		after(seconds + 0.1, function()
			G.Beat(beat, crystal)
		end)
	end
	local press = math.min(policy.Presses or math.huge, 10)
	G.OnTold = function(event: string, _, step: number)
		if event ~= "TutorialStep" then return end
		if step == ESteps.Help then G.Helped = (G.Helped or 0) + 1 end
		if policy.SkipsAt and steps[step] == policy.SkipsAt then
			-- The hold and its black. At the charge: after the press, before the thumb is on the button.
			local at = if step == ESteps.Charge then press + 0.5 else 0.3
			send(EBeats.Skipped, at)
			-- The escape cut to its results says its dig is emptied.
			send(EBeats.Clear, at + 0.1)
		end
		if IS_LOG then print(string.format("    %6.1f told %s", clock, steps[step] or "?")) end
		if step == ESteps.Charge then
			-- How the slow motion takes the two of them: his way off them, and where he is from where they look.
			local at = G.Root.Position
			for body, position in G.Bodies do
				if not G.EnemyWorld:has(body, G.Tags.Boss) then continue end
				local gap = flat(position, vector.create(at.X, at.Y, at.Z))
				local ahead = ((position.x - at.X) * G.Look.X + (position.z - at.Z) * G.Look.Z) / math.max(gap, 1e-3)
				G.RexGap, G.RexTurn = gap, math.deg(math.acos(math.clamp(ahead, -1, 1)))
			end
		end
		if step == ESteps.Upgrade and not policy.IsMute and not policy.Spends then
			after(press, function()
				G.Upgrade()
			end)
		elseif step == ESteps.Shoot and policy.Shoots then
			send(EBeats.Struck, math.max(press + 0.5, 2), 9)
			send(EBeats.Answered, math.max(press + 1, 2.7), 9)
		elseif step == ESteps.Charge then
			send(EBeats.Cannon, press + 1)
		elseif step == ESteps.OnePod then
			send(EBeats.Extract, TutorialCore.ONE_POD_WAIT + 2)
		elseif step == ESteps.Escape then
			send(EBeats.Scene, 0.1, 11)
			send(EBeats.Scene, 12, 12)
			send(EBeats.Scene, 24, 13)
			send(EBeats.Lift, 4)
			send(EBeats.Clear, 7)
		end
	end

	G.Service.SetOn(true)
	assert(G.Service.Begin({ G.Player }), "no field on this map")
	-- The intro as its client plays it, cut to its beats.
	if policy.IsSkipping then
		-- The rest of the intro run on through in one frame.
		G.Beat(EBeats.Scene, 1)
		G.Beat(EBeats.Skipped)
		G.Beat(EBeats.DigRise)
		G.Beat(EBeats.DigRex)
		G.Beat(EBeats.DigOver)
		for scene = 3, 6 do
			G.Beat(EBeats.Scene, scene)
		end
	end
	G.Beat(EBeats.Coming)
	G.Beat(EBeats.Hit)
	send(EBeats.Scene, 0.2, 7)
	send(EBeats.PromptUp, 0.4)
	send(EBeats.Decoy, 1)
	send(EBeats.Open, 7)
	if policy.IsMute then G.Beat(EBeats.Open) end

	local function hold()
		G.VoteSkip()
		after(1, hold)
	end
	if policy.IsSkipping then hold() end

	local goalWay: { [number]: number }?
	local function newGoal()
		local at = G.Root.Position
		local here = vector.create(at.X, at.Y - 3, at.Z)
		local best, bestAt = walked[1], nil
		if policy.Moves == "run" then
			for _ = 1, 12 do
				local pick = walked[rng:NextInteger(1, #walked)]
				local away = flat(spotOf(pick), here)
				if (not bestAt or away > bestAt) and away < 160 and buffer.readu8(blocked, pick) == 0 then
					best, bestAt = pick, away
				end
			end
		else
			local story = G.Probe.Story()
			local to = if policy.Moves == "crystal"
				then story.Field.Crystals[9].At + vector.create(4, 0, 0)
				elseif policy.Moves == "pit" then story.Field.Pit
				else here
			for _, each in walked do
				if buffer.readu8(blocked, each) ~= 0 then continue end
				local away = flat(spotOf(each), to)
				if policy.Moves ~= "far" then away = -away - math.abs(spotOf(each).y - to.y) end
				if not bestAt or away > bestAt then
					best, bestAt = each, away
				end
			end
		end
		goalWay = wayTo(best, blocked)
	end

	local rows, phase, since = {}, nil, 0
	local row
	local wait, fails, hasDied = 0, {}, false
	local lastAt = G.Root.Position
	while not G.IsOver and clock < MOST_SECONDS + (policy.Menu or 0) * 16 do
		clock += DT
		stepTimers()
		for i = #due, 1, -1 do
			if due[i] and clock >= due[i].At then table.remove(due, i).Fn() end
		end
		H.step(DT)
		G.StepDive()
		if not TimeCore.IsPaused then G.StepCrowd(DT) end

		local story = G.Probe.Story()
		if story and story.Phase ~= phase then
			phase, since, wait = story.Phase, clock, 0
			row = { Phase = phase, Seconds = 0, Near = math.huge, Wait = 0, Alive = 0 }
			table.insert(rows, row)
			if policy.Menu and phase ~= "Escape" then
				after(1.5, function()
					TimeCore.SetMenuPause(true)
				end)
				after(1.5 + policy.Menu, function()
					TimeCore.SetMenuPause(false)
				end)
			end
		end
		if not row or not story then continue end
		if not TimeCore.IsMenuPaused then
			row.Seconds += DT
		end

		-- The player: their run over the floor, held where the story holds them.
		local at = G.Root.Position
		local feet = vector.create(at.X, at.Y - 3, at.Z)
		if policy.DiesAt and phase == "Wave" and not hasDied and clock - since >= policy.DiesAt then
			hasDied = true
			G.HasBody = false
		end
		if policy.Moves == "turn" and rng:NextNumber() < DT * 0.8 then G.Look = -G.Look end
		if policy.Moves ~= "stay" and policy.Moves ~= "circle" and policy.Moves ~= "turn" and not goalWay then
			newGoal()
		end
		local step = WALK * DT * TimeCore.TimeScale
		if TimeCore.IsPaused or G.Root.Anchored or G.HasBody == false then
			step = 0
		elseif policy.Moves == "circle" or policy.Moves == "turn" then
			local to = at + G.Look * (if policy.Moves == "turn" then step else step * 0.6)
			local on = ArenaCore.NodeAt(nav, to.X, feet.y, to.Z, 2)
			if on >= 0 and buffer.readu8(blocked, on) == 0 and math.abs(ArenaCore.NodeHeight(nav, on) - feet.y) < 2 then
				G.Root.CFrame = CFrame.new(to.X, ArenaCore.NodeHeight(nav, on) + 3, to.Z)
			else
				G.Look = CFrame.Angles(0, 0.7, 0) * G.Look
			end
			if policy.Moves == "circle" then G.Look = CFrame.Angles(0, DT * 0.5, 0) * G.Look end
		elseif policy.Moves ~= "stay" and goalWay then
			while step > 0 do
				local here = ArenaCore.NodeAt(nav, at.X, at.Y - 3, at.Z, 2)
				local to = goalWay[here]
				if not to or to == here then
					if policy.Moves == "run" or not to then newGoal() end
					break
				end
				local spot = spotOf(to)
				local way = Vector3.new(spot.x - at.X, 0, spot.z - at.Z)
				local length = way.Magnitude
				if length < 1e-3 then break end
				local move = math.min(step, length)
				at += way.Unit * move
				at = Vector3.new(at.X, spot.y + 3, at.Z)
				G.Look = way.Unit
				step -= move
			end
			G.Root.CFrame = CFrame.new(at)
		end
		local moved = G.Root.Position - lastAt
		lastAt = G.Root.Position
		local run = if moved.Magnitude > 5 then Vector3.zero else moved / DT
		G.Run = (G.Run or vector.zero) * 0.8 + vector.create(run.X, 0, run.Z) * 0.2
		G.Root.AssemblyLinearVelocity = run

		-- Their gun, on the nearest body it reaches.
		at = G.Root.Position
		feet = vector.create(at.X, at.Y - 3, at.Z)
		local nearest, nearestAt, nearestAny, alive = nil, math.huge, math.huge, 0
		for body, position in G.Bodies do
			alive += 1
			if G.EnemyWorld:has(body, G.Tags.Boss) then continue end
			local away = flat(position, feet)
			nearestAny = math.min(nearestAny, away)
			-- One still in the sand is shot at for nothing.
			local windup, index = G.EnemyWorld:get(body, G.Components.AttackWindup, G.Components.AttackIndex)
			if index == 0 and (windup or 0) > 0.6 then continue end
			if away < nearestAt then
				nearest, nearestAt = body, away
			end
		end
		row.Near = math.min(row.Near, nearestAny)
		row.Alive = math.max(row.Alive, alive)
		if policy.Shoots and nearest and not TimeCore.IsPaused and G.HasBody ~= false and nearestAt < 60 then
			-- About what each lands in a player's hands, a second.
			local power = if G.Step >= 9 then 1300 elseif G.Step >= 2 then 60 else 28
			-- A slow hand lands a shot now and then, and never needs GOOBER's.
			if not policy.IsSlow or clock % 5 < DT then
				G.ShotAt = TimeCore.GameClock
				G.Hurt(nearest, if policy.IsSlow then 34 else power * DT * TimeCore.TimeScale)
			end
		end
		if policy.IsMashing and rng:NextNumber() < 0.1 then G.Upgrade() end
		if policy.Spends then G.Gold = 0 end
		if FIGHTS[phase] and not TimeCore.IsPaused then
			wait = if nearestAny <= NEAR then 0 else wait + DT
			row.Wait = math.max(row.Wait, wait)
		end
	end

	local total = 0
	local line = {}
	for _, each in rows do
		total += each.Seconds
		local note = ""
		local isTheirs = policy.IsSlow and (each.Phase == "Wave" or each.Phase == "More" or each.Phase == "Third")
		if each.Seconds > (CEILING[each.Phase] or math.huge) and not isTheirs then
			note = "!"
			table.insert(fails, `{each.Phase} lasts {string.format("%.0f", each.Seconds)} s`)
		end
		if each.Wait > BORED then
			note ..= "?"
			table.insert(fails, `{each.Phase}: {string.format("%.0f", each.Wait)} s with nothing near`)
		end
		table.insert(line, string.format("%s %.1f%s", each.Phase, each.Seconds, note))
	end
	if not G.IsOver then table.insert(fails, `HANGS in {phase}`) end
	if policy.IsSkipping then
		if G.Beats[1] ~= "Intro 0.0 Skipped" then table.insert(fails, `the intro's skip is told as {G.Beats[1]}`) end
		for _, step in G.Funnel do
			local isPast = step == "SceneDeadRising" or step == "SceneRexBurst" or step == "SceneTheLanding"
			if isPast then table.insert(fails, `the funnel hears {step}, which was skipped`) end
		end
		for _, each in rows do
			if each.Phase == "Escape" and each.Seconds > TutorialCore.ESCAPE_RESULTS_SECONDS + 2 then
				table.insert(fails, "the escape is not skipped")
			elseif each.Phase == "Rex" and each.Seconds > 2 then
				table.insert(fails, "the T-Rex's arrival is not skipped")
			end
		end
	end
	if policy.SkipsAt then
		local told = table.concat(G.Beats, " | ")
		if not string.find(told, "Escape [%d%.]+ Skipped") then
			table.insert(fails, "the escape is not told as skipped")
		end
		local last = rows[#rows]
		if last.Phase ~= "Escape" or last.Seconds > TutorialCore.ESCAPE_RESULTS_SECONDS + 2 then
			table.insert(fails, "the story does not go to its results")
		end
		if (G.RexKills or 0) ~= 1 then table.insert(fails, `the T-Rex is killed {G.RexKills or 0} times`) end
		local standing = 0
		for _ in G.Bodies do
			standing += 1
		end
		if standing > 0 then table.insert(fails, `{standing} are left standing under the results`) end
		if TimeCore.TimeScale ~= 1 then
			table.insert(fails, `the world is left at {TimeCore.TimeScale} of its speed`)
		end
	end
	local gap = G.RexGap
	-- One who turns right back as he breaks the floor is that much further off: 22 studs a second, half of one.
	local most = REX_GAP.Max + (if policy.Moves == "turn" then 8 else 0)
	if gap and (gap < REX_GAP.Min or gap > most) then
		table.insert(fails, string.format("the T-Rex is %.0f studs off as the slow motion takes him", gap))
	end
	print(string.format("%-12s %5.0f s  %s", name, total, table.concat(line, "  ")))
	if gap then
		print(string.format("             the T-Rex %.0f studs off, %.0f degrees from where they look", gap, G.RexTurn))
	end
	if IS_LOG then
		for _, each in rows do
			print(
				string.format(
					"               %-8s %5.1f s, nearest %3.0f, longest with none near %4.1f s, most alive %d",
					each.Phase,
					each.Seconds,
					each.Near,
					each.Wait,
					each.Alive
				)
			)
		end
	end
	if G.Helped and policy.Shoots then
		table.insert(fails, `GOOBER ended {G.Helped} waves for somebody fighting them`)
	end
	local last = 0
	for _, step in G.Funnel do
		local index = table.find(FUNNEL, step)
		if not index then continue end
		if index < last then table.insert(fails, `the funnel hears {step} after {FUNNEL[last]}`) end
		last = math.max(last, index)
	end
	for _, step in FUNNEL do
		if table.find(G.Funnel, step) or ((policy.IsMute or policy.IsSkipping) and CLIENT_ONLY[step]) then continue end
		if policy.SkipsAt and (STORY_END[step] or CLIENT_ONLY[step]) then continue end
		table.insert(fails, `the funnel never hears {step}`)
	end
	if IS_LOG or process.env.BEATS then print("             " .. table.concat(G.Beats, " | ")) end
	if G.Resurfaced then print(`             {G.Resurfaced} brought back up near them`) end
	for _, fail in fails do
		print(`    FAIL: {fail}`)
	end
	return #fails == 0
end

-- ============================== The spots ==============================

local function spots(): boolean
	local G = newGame()
	G.Service.SetOn(true)
	assert(G.Service.Begin({ G.Player }), "no field on this map")
	G.Beat(G.TutorialCore.EBeats.Open)
	local run = G.Probe.Story()
	-- Every floor still leads to every other with the field stood on it.
	local blocked = H.require("ServerScriptService/Server/Services/NavService").Blocked
	local open = {}
	for _, node in walked do
		if buffer.readu8(blocked, node) == 0 then table.insert(open, node) end
	end
	local joined = wayTo(open[1], blocked)
	local cut = 0
	for _, node in open do
		if not joined[node] then
			cut += 1
		end
	end
	print(`{#run.Field.Crystals} crystals, {cut} of {#open} floors cut off from the rest by them`)

	local RexSpot = H.require(SERVICE .. "/RexSpot")
	local rexNone, pourNone, stood = {}, {}, 0
	local pourAway, rexAway = {}, {}
	for i = 1, #open, tonumber(process.env.EVERY) or 23 do
		local at = spotOf(open[i])
		stood += 1
		G.Root.CFrame = CFrame.new(at.x, at.y + 3, at.z)
		local turn = i * 2.4
		G.Look = Vector3.new(math.sin(turn), 0, math.cos(turn))
		local spot = RexSpot.Find({
			Crystals = run.Field.Crystals,
			Feet = at,
			Ahead = at,
			Look = vector.create(G.Look.X, 0, G.Look.Z),
			DownAt = vector.create(at.x + 50, at.y, at.z),
		})
		if spot then
			table.insert(rexAway, flat(spot, at))
		else
			table.insert(rexNone, at)
		end
		table.clear(run.Poured)
		run.PourBearing, run.Struck = nil, nil
		local crystal = G.Probe.pickPour(run, at)
		if not crystal then
			table.insert(pourNone, at)
			continue
		end
		local from = run.Field.Crystals[crystal]
		table.insert(pourAway, flat(from.At, at))
		local hasSpot = false
		for _ = 1, 20 do
			if G.Probe.pourSpot(from, at) then
				hasSpot = true
				break
			end
		end
		if not hasSpot then table.insert(pourNone, from.At) end
	end
	table.sort(pourAway)
	table.sort(rexAway)
	local function share(list: { number }, part: number): number
		return list[math.max(1, math.ceil(#list * part))] or 0
	end
	print(`  from {stood} spots: no place for the T-Rex {#rexNone} times, for a pour {#pourNone}`)
	print(
		string.format(
			"  the first pour's crystal: half within %.0f studs, nine in ten within %.0f, the worst %.0f",
			share(pourAway, 0.5),
			share(pourAway, 0.9),
			share(pourAway, 1)
		)
	)
	print(string.format("  the T-Rex up at %.0f to %.0f studs", rexAway[1] or 0, share(rexAway, 1)))
	for kind, list in { Rex = rexNone, Pour = pourNone } do
		for k = 1, math.min(#list, 8) do
			print(string.format("    %s: none at %.0f %.0f %.0f", kind, list[k].x, list[k].y, list[k].z))
		end
	end
	-- A lone cell between a crystal and the dig's edge is let be (nothing leads there): 18 of 40 landings had one before
	-- the first hand's crystal had its place too (2026-12-26), only never the one landing tried here.
	return #rexNone == 0 and #pourNone == 0 and cut <= 1
end

-- ============================== Left half way ==============================

-- The scene the tutorial's client is told to start at (Cutscenes.TutorialField's third) by what the save has seen.
local function again(): boolean
	local isRight = true
	local function starts(hasLanded: boolean?, asked: number?, wanted: number)
		local G = newGame()
		G.Profile.Tutorial.HasLanded = hasLanded
		local told: number?
		G.OnTold = function(event: string, _, _, scene: number)
			if event == "TutorialField" then told = scene end
		end
		G.Service.SetOn(true, asked)
		assert(G.Service.Begin({ G.Player }), "no field on this map")
		if told ~= wanted then
			print(`  FAIL: seen {hasLanded}, asked {asked}: starts at {told}, not {wanted}`)
			isRight = false
		end
		G.Beat(G.TutorialCore.EBeats.Coming)
		if G.Profile.Tutorial.HasLanded ~= hasLanded then
			print("  FAIL: landed before the pod hit")
			isRight = false
		end
		G.Beat(G.TutorialCore.EBeats.Hit)
		if not G.Profile.Tutorial.HasLanded then
			print("  FAIL: the landing is not kept")
			isRight = false
		end
	end
	starts(nil, nil, 0)
	starts(true, nil, 6)
	starts(true, 1, 1)
	print(`left half way: {if isRight then "PASS" else "FAIL"}`)
	return isRight
end

-- ============================== The camera handed back ==============================

-- The camera's turn onto the player's own view as they leave the pod (StationController/Landing, podViews.Turn), from
-- where it looks at the door to views all round them: the short way, eased to rest, and never past the view it is
-- handed back on (the user's pick, 2026-12-27).
local function turn(): boolean
	local podViews = H.require("ReplicatedStorage/Shared/Utils/podViews")
	-- Landing's own curve and seconds, read out of it: the module itself needs the whole client.
	local source = fs.readFile(`{process.args[1]}/src/Game/Client/Controllers/StationController/Landing.luau`)
	local function taken(name: string): string
		local from = assert(string.find(source, `local function {name}(`, 1, true), `Landing has no {name}`)
		local _, to = string.find(source, "\nend\n", from, true)
		return string.sub(source, from, to)
	end
	local seconds = assert(tonumber(string.match(source, "TURN = HAND %- ([%d%.]+)")), "Landing has no TURN")
	local homeShare = luau.load(
		`local T = \{ TURN = 0, HAND = {seconds} }\n{taken("ease")}{taken("span")}{taken("homeShare")}return homeShare`
	)()
	local worst, longest, fastest, off = 0, 0, 0, 0
	local eye, look = Vector3.new(-6.5, 5.8, -14), Vector3.new(0, 3.6, -7)
	for degrees = -179, 179, 2 do
		local round = math.rad(degrees)
		local back = Vector3.new(math.sin(round), 0.2, math.cos(round)).Unit
		local right = Vector3.new(0, 1, 0):Cross(back).Unit
		local pose = CFrame.fromMatrix(Vector3.new(0, 5, -8) + back * 12.5, right, back:Cross(right), back)
		local whole, last, turned = nil, nil, 0
		for i = 0, 240 do
			local at, pivot = podViews.Turn(CFrame.new(), eye, look, pose, homeShare(seconds * i / 240), true)
			local bearing = math.atan2(at.X - pivot.X, at.Z - pivot.Z)
			if last then
				local step = (bearing - last + math.pi) % (2 * math.pi) - math.pi
				turned += step
				fastest = math.max(fastest, math.abs(step) * 240 / seconds)
			else
				whole = (math.atan2(back.X, back.Z) - bearing + math.pi) % (2 * math.pi) - math.pi
			end
			last = bearing
			-- Past the view, or back the way it came.
			worst = math.max(worst, math.abs(turned) - math.abs(whole), -turned * math.sign(whole))
			if i == 240 then off = math.max(off, (at - pose.Position).Magnitude) end
		end
		longest = math.max(longest, math.abs(turned))
	end
	local isRight = worst < 1e-4 and longest <= math.pi + 1e-4 and off < 1e-3
	print(
		string.format(
			"  the camera handed back: 180 views, at most %.0f degrees round in %.1f s, %.0f a second, %.4f past the view, ending %.4f studs off it: %s",
			math.deg(longest),
			seconds,
			math.deg(fastest),
			math.deg(math.max(worst, 0)),
			off,
			if isRight then "PASS" else "FAIL"
		)
	)
	return isRight
end

-- ============================== The first hand ==============================

-- The intro's first hand and the crystal that raises it (TutorialCore.DigHand), over fields laid as runs lay them: with
-- nothing held, then with floor held at random (the map's own places, weapon pads), one time in three right in its way,
-- and the pod landing elsewhere round the spawn. Always as far from Mira, no other crystal near, the floor under the
-- hand open, or 2 studs on toward Bravo (DIG_HAND_STEPS).
local function hand(): boolean
	local G = newGame()
	G.Service.SetOn(true)
	assert(G.Service.Begin({ G.Player }), "no field on this map")
	local Field = H.require(SERVICE .. "/Field")
	Field.Clear(G.Probe.Field())
	local TutorialCore = G.TutorialCore
	local Foot = H.require("ServerScriptService/Server/Utils/navFoot")
	local random = H.Random.new(SEED)
	local y = H.require("ReplicatedStorage/Shared/Core/ArenaCore").GetFloorY(spawnAt.X, spawnAt.Z, spawnAt.Y + 6)
	local hands, stones, others, turned, wrong = {}, {}, {}, 0, 0
	local straight: vector? = nil
	local bravo: vector? = nil
	local RUNS = tonumber(process.env.RUNS) or 60
	for run = 1, RUNS do
		table.clear(G.Held)
		local landing = CFrame.new(spawnAt.X, y, spawnAt.Z)
		if run > 1 then
			for i = 1, 6 do
				G.Held[`Pad{i}`] = { At = spotOf(walked[random:NextInteger(1, #walked)]), Radius = 8 }
			end
			if run % 3 == 0 and straight then G.Held.Pad1.At = straight end
			landing = CFrame.new(spawnAt.X + random:NextNumber(-12, 12), y, spawnAt.Z + random:NextNumber(-12, 12))
				* CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
		end
		local laid = Field.Build(landing)
		assert(laid, `no field on this map (field {run})`)
		-- A vector is no Vector3 here.
		local specs = {}
		for i, crystal in laid.Crystals do
			specs[i] = { At = Vector3.new(crystal.At.x, crystal.At.y, crystal.At.z), Yaw = crystal.Yaw }
		end
		local at = TutorialCore.DigHand(specs)
		local spot = vector.create(at.X, at.Y, at.Z)
		local stand =
			TutorialCore.BravoStood(TutorialCore.MIRA, specs[TutorialCore.MIRA].At, specs[TutorialCore.MIRA].Yaw)
		local mira = vector.create(stand.X, stand.Y, stand.Z)
		local stone = laid.Crystals[TutorialCore.DIG_STONE].At
		straight, bravo = straight or stone, bravo or laid.Bravo
		-- Off to a side is another shot: only with a pad on Bravo's own place, the four somewhere else.
		local _, wanted = TutorialCore.DigPlaces(stand, 0)
		local isStraight = flat(stone, vector.create(wanted.X, 0, wanted.Z)) < 0.1
		if not isStraight then
			turned += 1
		end
		local nearest = math.huge
		for i, crystal in laid.Crystals do
			if i > TutorialCore.DIG_STONE then nearest = math.min(nearest, flat(crystal.At, spot)) end
		end
		hands[run], stones[run], others[run] = flat(spot, mira), flat(stone, mira), nearest
		local on = vector.normalize(vector.create(laid.Bravo.x - spot.x, 0, laid.Bravo.z - spot.z)) * 2
		local isOpen = Foot.IsOpen(spot, 1) or Foot.IsOpen(spot + on, 1)
		local isRight = math.abs(hands[run] - TutorialCore.DIG_HAND_OUT) < 0.1
			and math.abs(stones[run] - 23.45) < 0.1
			and nearest > 18
			and (isStraight or flat(laid.Bravo, bravo) > 1)
			and isOpen
		if not isRight then
			wrong += 1
			print(
				string.format(
					"  FAIL: field %d: hand %.1f, crystal %.1f, the next %.1f, open %s",
					run,
					hands[run],
					stones[run],
					nearest,
					tostring(isOpen)
				)
			)
		end
		Field.Clear(laid)
	end
	table.sort(hands)
	table.sort(stones)
	table.sort(others)
	print(
		string.format(
			"  %d fields: the hand %.1f to %.1f studs from Mira, its crystal %.1f to %.1f, any other at least %.1f from the hand; %d stood off to a side",
			RUNS,
			hands[1],
			hands[RUNS],
			stones[1],
			stones[RUNS],
			others[1],
			turned
		)
	)
	print(`the first hand: {if wrong == 0 then "PASS" else "FAIL"}`)
	return wrong == 0
end

local isGood = true
if WANTED == "all" or WANTED == "hand" then
	isGood = turn() and isGood
	isGood = hand() and isGood
end
if WANTED == "all" or WANTED == "again" then isGood = again() and isGood end
if WANTED == "all" or WANTED == "spots" then isGood = spots() and isGood end
if WANTED ~= "spots" and WANTED ~= "again" and WANTED ~= "hand" then
	for _, name in if WANTED == "all" then ORDER else { WANTED } do
		if not play(name) then isGood = false end
	end
end
fs.removeFile(serviceFile)
print(if isGood then "PASS" else "FAIL")
if not isGood then process.exit(1) end
