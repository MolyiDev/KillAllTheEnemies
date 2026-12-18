-- Headless check of the Boulder Run on a real map: the real EventsService/Kinds/Boulder (its services faked) hunting one
-- player over the Game place's ServerStorage.Maps.Baseplate, baked as ArenaCore.Bake would (its rays worked out on the
-- map's blocks and wedges). The player wanders round a spot or stands at one; every time the boulder, rolling and not
-- stunned, keeps inside 1 stud for a whole second it is reported as stuck (the user's report of 2026-12-12: it stood
-- for good on the terraces and between two crates). Needs the Game place saved to a file (Studio's Save to File, or
-- Open Cloud's asset delivery, `tools/studio_mcp.py`'s download_asset). Run from the repo root:
--   lune run tools/lune/boulder_map.luau "$PWD" <game.rbxl> <spot> [seed] [runs]
-- Spots: terraces, crates (wandering round them), top, tier, tierCorner, gap, gapNorth, gapSouth, pitEdge (standing).
-- <game.rbxl> may be a built map instead (tools/maps/check.py's map.rbxm): Fossil Dig's spots are tree and mast.
-- BOULDER_STEPS=9 runs it at its biggest (no monster here grows it), SLAMS=1 prints where each slam struck. Its own
-- spawn is drawn unseeded: runs vary.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])

local PLACE = process.args[2]
local SPOT = process.args[3] or "terraces"
local SEED = tonumber(process.args[4]) or 1
local RUNS = tonumber(process.args[5]) or 8
local STEPS = tonumber(process.env.BOULDER_STEPS or "0")
assert(PLACE, "usage: lune run tools/lune/boulder_map.luau <repo> <game.rbxl> <spot> [seed] [runs]")

-- Its network: where it is (BoulderMove) and when it slams, the rest dropped.
local sent = { At = nil :: vector?, Velocity = nil :: vector?, SlamAt = -math.huge, Slams = 0 }
local now = 0
local function remote(name: string)
	return {
		FireAll = function(...)
			if name == "BoulderMove" then
				sent.At, sent.Velocity = ...
			elseif name == "BoulderSlam" then
				sent.SlamAt = now
				sent.Slams += 1
				local at = ...
				if process.env.SLAMS then print(string.format("  slam at %.0f %.0f", at.X, at.Z)) end
			end
		end,
		Fire = function() end,
	}
end
local byName = function(_, name)
	return remote(name)
end
H.Stub("ServerScriptService/GlobalServer/Network", {
	Server = setmetatable({}, {
		__index = function()
			return setmetatable({}, { __index = byName })
		end,
	}),
})
H.Stub("ServerScriptService/Server/Services/CharacterService", { Damage = function() end })
H.Stub("ServerScriptService/Server/Services/EconomyService", {
	AddGold = function() end,
	AddGameplayGems = function(_, gems)
		return gems
	end,
})
H.Stub("ServerScriptService/Server/Services/EnemiesService", { KillMultiple = function() end })
H.Stub("ServerScriptService/Server/Services/FeatsService", { Count = function() end })
H.Stub("ServerScriptService/Server/Services/RoundService", { Round = 6 })
H.StubService("Players", {
	GetPlayers = function()
		return {}
	end,
})
-- Its size held at BOULDER_STEPS.
local RealRun = H.require("ReplicatedStorage/Shared/Core/BoulderRunCore")
H.Stub(
	"ReplicatedStorage/Shared/Core/BoulderRunCore",
	setmetatable({
		StepsOf = function()
			return STEPS
		end,
	}, { __index = RealRun })
)

local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local NavService = H.require("ServerScriptService/Server/Services/NavService")
local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local Boulder = H.require("ServerScriptService/Server/Services/EventsService/Kinds/Boulder")

-- A built map (tools/maps/build.luau's .rbxm) is read as the map checks read it, its posts as ArenaCore.Bake does.
local nav
if PLACE:sub(-5) == ".rbxm" then
	local floors = require("../maps/floors")
	local map = floors.Read(PLACE)
	nav = floors.Of(H, map).Nav
	ArenaCore.Nav = nav
	ArenaCore.Posts = ArenaCore.PostsOf(map:FindFirstChild("Posts"))
else
	nav = require("./baseplate")(H, PLACE)
end
NavService.Reset()
print(
	string.format("%s baked: %d nodes, %d posts; boulder size step %d", PLACE, nav.NodeCount, #ArenaCore.Posts, STEPS)
)

-- The player: a root and a humanoid in the World, its flowfield flooded whenever it reaches another node.
local Vector3 = roblox.Vector3
local root =
	{ Position = Vector3.new(0, 3, 0), AssemblyLinearVelocity = Vector3.new(0, 0, 0), Size = Vector3.new(2, 2, 1) }
local character = World:entity()
World:set(character, Components.HumanoidRootPart, root)
World:set(character, Components.Humanoid, { HipHeight = 2 })
World:set(character, Components.InstanceId, 1)
World:set(character, Components.CurrentHealth, 100)
World:set(character, Components.MaxHealth, 100)
World:add(character, Tags.Character)
World:add(character, Tags.Alive)

local feetY, lastNode = 0, ArenaCore.NO_NODE
local function placePlayer(x: number, z: number, vx: number, vz: number)
	local node = ArenaCore.NodeAt(nav, x, feetY + 3, z, 0)
	if node ~= ArenaCore.NO_NODE then feetY = ArenaCore.NodeHeight(nav, node) end
	root.Position = Vector3.new(x, feetY + 3, z)
	root.AssemblyLinearVelocity = Vector3.new(vx, 0, vz)
	if node == ArenaCore.NO_NODE or node == lastNode then return end
	lastNode = node
	NavService.SetCharacterNode(1, node)
	NavService.Flood(nav, NavService.CharacterFields[1])
end

-- Wandering within `reach` of (x, z), or standing at it.
local SPOTS = {
	terraces = { -60, -60, 30 },
	crates = { -27, 27, 18 },
	top = { -60, -60 },
	tier = { -60, -48 },
	tierCorner = { -48, -48 },
	gap = { -27, 27 },
	gapNorth = { -27, 33 },
	gapSouth = { -27, 21 },
	pitEdge = { -40, 48 },
	-- Fossil Dig's: round a dead tree and round a crane's mast.
	tree = { -144, -53, 12 },
	mast = { -51, -52, 14 },
}
local spot = assert(SPOTS[SPOT], "no spot " .. SPOT)
local reach = spot[3] or 0
local WALK = 22
local DT = 1 / 60
local STILL_FRAMES = 60
local rng = H.Random.new(SEED)

local function pick(): (number, number)
	for _ = 1, 200 do
		local x = spot[1] + rng:NextNumber(-reach, reach)
		local z = spot[2] + rng:NextNumber(-reach, reach)
		if ArenaCore.NodeAt(nav, x, 100, z, 0) ~= ArenaCore.NO_NODE then return x, z end
	end
	return spot[1], spot[2]
end

local stuckRuns, stuckSeconds = 0, 0
for run = 1, RUNS do
	local px, pz = pick()
	feetY = 100
	placePlayer(px, pz, 0, 0)
	TimeCore.GameClock = now
	if not Boulder.Start(function() end) then continue end
	local startedAt = now
	local wx, wz = pick()
	local pause = 0
	local history = {}
	local frame = 0
	local stuckFrames = 0
	local firstStuck: vector? = nil
	sent.At = nil
	while Boulder.Running() do
		frame += 1
		now += DT
		TimeCore.GameClock = now
		local vx, vz = 0, 0
		if reach > 0 and pause > 0 then
			pause -= DT
		elseif reach > 0 then
			local dx, dz = wx - px, wz - pz
			local distance = math.sqrt(dx * dx + dz * dz)
			if distance < 0.5 then
				wx, wz = pick()
				pause = rng:NextNumber(0, 2)
			else
				local stride = math.min(WALK * DT, distance)
				px, pz = px + dx / distance * stride, pz + dz / distance * stride
				vx, vz = dx / distance * WALK, dz / distance * WALK
			end
		end
		placePlayer(px, pz, vx, vz)
		Boulder.Step(now, DT)

		local at, velocity = sent.At, sent.Velocity
		if not at or not velocity then continue end
		history[frame] = at
		history[frame - STILL_FRAMES - 1] = nil
		-- Rising, stunned or slowing to a stop on its own (cracking, coasting) is no stall.
		local isRolling = now - startedAt > 3.5 and now - sent.SlamAt > 4.5
		local speed = math.sqrt(velocity.x * velocity.x + velocity.z * velocity.z)
		if not isRolling or speed < 3 or not history[frame - STILL_FRAMES] then continue end
		local isStill = true
		for back = 1, STILL_FRAMES do
			local was = history[frame - back]
			if was and vector.magnitude(was - at) > 1 then
				isStill = false
				break
			end
		end
		if not isStill then continue end
		stuckFrames += 1
		firstStuck = firstStuck or at
	end
	if firstStuck then
		stuckRuns += 1
		stuckSeconds += stuckFrames / 60
		print(
			string.format(
				"run %d: stuck %.1f s more than 1 s still, first at %.1f %.1f %.1f",
				run,
				stuckFrames / 60,
				firstStuck.x,
				firstStuck.y,
				firstStuck.z
			)
		)
	end
end
print(
	string.format(
		"%s: stuck in %d of %d runs, %.1f s in all; %d slams",
		SPOT,
		stuckRuns,
		RUNS,
		stuckSeconds,
		sent.Slams
	)
)
