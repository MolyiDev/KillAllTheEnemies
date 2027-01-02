-- How the meteor shower's landings, and under a rock roof its rain of crystals', fall on a player: the real
-- EventsService/Kinds/Meteor (its services faked, no crystal left standing) over a built map, its meteor shower and its
-- rain in turn on the same floors. Run from the repo root:
--   lune run tools/lune/rain.luau "$PWD" <built map.rbxm> [players] [showers]
-- Players: `still` stands; `run` crosses the map from spot to spot; `circle` runs a 14-stud circle (fighting); `dodge`
-- stands and, 0.3 s after a floor warning reaches it, runs the shortest way out of it; `late` the same after 0.9 s. For
-- each: landings a shower, hits a shower and how long a shower lasts. A hit is a landing's blow; its damage is the same.
-- Lune numbers, not Roblox ones.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
local MAP = assert(process.args[2], "usage: lune run tools/lune/rain.luau <repo> <map.rbxm> [players] [showers]")
local PLAYERS = tonumber(process.args[3]) or 1
local SHOWERS = tonumber(process.args[4]) or 60
H.Seed = 5

local isRoofed = false
local hits, landings = 0, 0
local warnings: { { At: vector, Radius: number, LandsAt: number, SeenAt: number } } = {}
local now = 0
local tune = H.require("ReplicatedStorage/Shared/Utils/crystalRainTune")
local function event(name: string)
	return {
		FireAll = function(_, at, radius, seconds)
			if name ~= "MeteorFalling" then return end
			landings += 1
			-- What the floor shows of it: its last WARN_SECONDS.
			local landsAt = now + seconds
			table.insert(
				warnings,
				{ At = at, Radius = radius, LandsAt = landsAt, SeenAt = landsAt - tune.WARN_SECONDS }
			)
		end,
		Fire = function() end,
	}
end
local signal = { Connect = function() end }
H.Stub("ServerScriptService/GlobalServer/Network", {
	Server = {
		Events = setmetatable({}, {
			__index = function(_, name)
				return event(name)
			end,
		}),
	},
})
H.Stub("ServerScriptService/Server/Services/CharacterService", {
	Damage = function()
		hits += 1
	end,
})
H.Stub("ServerScriptService/Server/Services/EconomyService", {})
H.Stub("ServerScriptService/Server/Services/EnemiesService", {
	Spawn = function() end,
	OnEventHit = signal,
	OnEnemyRemoving = signal,
	OnOutOfReach = signal,
})
H.Stub("ServerScriptService/Server/Services/EnemyMovementService", {})
H.Stub("ServerScriptService/Server/Services/RoundService", {
	Round = 6,
	MakeRoom = function()
		return false
	end,
})
H.StubService("Players", {
	GetPlayers = function()
		return table.create(PLAYERS, {})
	end,
})
H.StubService("Workspace", {
	Gravity = 196.2,
	FindFirstChild = function()
		return nil
	end,
	GetPartBoundsInBox = function()
		return {}
	end,
})
H.Stub("ServerScriptService/Server/Utils/roofSites", {
	HasRoof = function()
		return isRoofed
	end,
})
H.Stub("ServerScriptService/Server/Utils/mapRoom", {
	IsClear = function()
		return true
	end,
})

local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local Meteor = H.require("ServerScriptService/Server/Services/EventsService/Kinds/Meteor")
local floors = require("../maps/floors")
local nav = floors.Of(H, floors.Read(MAP)).Nav
ArenaCore.Nav = nav
NavService.Reset()

local Vector3 = roblox.Vector3
local FLOOR = 2.4
local DT, SPEED = 1 / 30, 22
local rng = H.Random.new(7)

local function floorAt(x: number, z: number): number?
	local node = ArenaCore.NodeAt(nav, x, FLOOR + 1, z, 0)
	if node == ArenaCore.NO_NODE then return nil end
	local y = ArenaCore.NodeHeight(nav, node)
	return if math.abs(y - FLOOR) < 1.5 then y else nil
end

local function anySpot(): (number, number)
	for _ = 1, 100000 do
		local x, z = rng:NextNumber(-90, 90), rng:NextNumber(-60, 60)
		if floorAt(x, z) then return x, z end
	end
	error(`{MAP} has no floor {FLOOR} high: this plays on the Spider Cave's`)
end

local bodies = {}
for index = 1, PLAYERS do
	local root = { Position = Vector3.new(0, 0, 0), Size = Vector3.new(2, 2, 1) }
	local entity = World:entity()
	World:set(entity, Components.HumanoidRootPart, root)
	World:set(entity, Components.InstanceId, index)
	World:add(entity, Tags.Character)
	World:add(entity, Tags.Alive)
	table.insert(bodies, { Root = root, X = 0, Z = 0, ToX = 0, ToZ = 0, HomeX = 0, HomeZ = 0, Turn = index })
end

-- Out of the nearest warning over (x, z) that has shown `after` seconds, nil when none is.
local function wayOut(x: number, z: number, after: number): (number?, number?)
	for _, one in warnings do
		if now < one.SeenAt + after or now > one.LandsAt then continue end
		local dx, dz = x - one.At.x, z - one.At.z
		local away = math.sqrt(dx * dx + dz * dz)
		if away > one.Radius + 1 then continue end
		if away < 0.1 then return 1, 0 end
		return dx / away, dz / away
	end
	return nil, nil
end

local function step(mode: string)
	for _, body in bodies do
		local vx, vz = 0, 0
		if mode == "run" then
			local dx, dz = body.ToX - body.X, body.ToZ - body.Z
			local away = math.sqrt(dx * dx + dz * dz)
			if away < 2 then
				body.ToX, body.ToZ = anySpot()
			else
				vx, vz = dx / away, dz / away
			end
		elseif mode == "circle" then
			body.Turn += SPEED / 14 * DT
			vx, vz = -math.sin(body.Turn), math.cos(body.Turn)
		elseif mode == "dodge" or mode == "late" then
			local ox, oz = wayOut(body.X, body.Z, if mode == "late" then 0.9 else 0.3)
			if ox and oz then
				vx, vz = ox, oz
			end
		end
		body.X += vx * SPEED * DT
		body.Z += vz * SPEED * DT
		body.Root.Position = Vector3.new(body.X, FLOOR, body.Z)
	end
end

local function measure(mode: string)
	hits, landings = 0, 0
	local seconds = 0
	for _ = 1, SHOWERS do
		for _, body in bodies do
			body.X, body.Z = anySpot()
			body.ToX, body.ToZ = anySpot()
			body.Root.Position = Vector3.new(body.X, FLOOR, body.Z)
		end
		table.clear(warnings)
		assert(Meteor.Start(function() end), "it did not start")
		while Meteor.Running() do
			now += DT
			seconds += DT
			TimeCore.GameClock = now
			step(mode)
			Meteor.Step(now)
		end
	end
	print(
		string.format(
			"%-6s %-7s %5.1f landings  %5.2f hits a player a shower  %5.1f s",
			if isRoofed then "rain" else "meteor",
			mode,
			landings / SHOWERS,
			hits / SHOWERS / PLAYERS,
			seconds / SHOWERS
		)
	)
end

for _, mode in { "still", "run", "circle", "dodge", "late" } do
	for _, roofed in { false, true } do
		isRoofed = roofed
		measure(mode)
	end
end
