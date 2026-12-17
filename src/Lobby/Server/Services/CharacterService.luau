-- Lobby avatars: loaded, loaded again when one dies, and stood back on a spawn when one has fallen out of the map, is
-- stuck inside something or its player presses Roblox's Reset button (nobody dies by it: Characters.Restart). CharacterAutoLoads is false in lobby.project.json, so this is the only thing that loads them.
-- The AFK place runs this too.
--
-- The guard is the server's here (the match's is its client's, UnstuckController): the lobby streams, so a client may
-- not hold the spawns or the map under it, while the server sees all of it, and no lobby client draws a part that
-- could trap a body. A body something holds (anchored: a drop pod's seat, the market's Queen) or seated is left alone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local bareHumanoid = require(ServerScriptService.GlobalServer.Utils.bareHumanoid)
local loadCharacter = require(ServerScriptService.GlobalServer.Utils.loadCharacter)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local characterRestart = require(ReplicatedStorage.GlobalShared.Utils.characterRestart)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ClientNetworkCharacters = Network.Client.Characters

local RESPAWN_SECONDS = 3

local Tune = table.freeze({
	-- How often bodies are looked at, and how long one must be inside something before it is moved: a shove against a
	-- corner never lasts that long.
	LOOK_SECONDS = 0.2,
	HOLD_SECONDS = 2,
	-- Feet this far under the spawns' floor have fallen out of the map (both maps are walled and nothing stands under
	-- them): moved at once, long before the engine destroys the body (FallenPartsDestroyHeight).
	FALLEN = 15,
	-- At an avatar's own size: an R6 root's height and its centre over its feet; the middle of the root that counts as
	-- inside something (the root is 2 x 2 x 1, so a wall it leans on or a floor it stands on stays out of it).
	ROOT_SIZE = 2,
	ROOT_HEIGHT = 3,
	CORE = Vector3.new(1, 1, 0.5),
	-- A body moved is let go this far over the spawn, so it never starts in it.
	DROP = 0.2,
})

local CharacterService = {}

local CharactersQuery = World:query(Components.HumanoidRootPart, Components.Humanoid):with(Tags.Character):cached()

local sinceLook = 0
-- Seconds each body has been inside something, without a break.
local insideFor: { [BasePart]: number } = {}
-- When each player's Reset last stood their body again (os.clock).
local restartedAt: { [Player]: number } = {}
-- The map's spawns and the floor they stand on, found as the place starts (the map is saved with it).
local spawns: { SpawnLocation } = {}
local floorY = 0
-- The body's middle, measured by its real shape (GetPartsInPart; a box query takes a wedge's air over its slope for
-- solid). Works unparented.
local probe = Instance.new("Part")
probe.Anchored = true
probe.CanCollide = false
probe.CanQuery = false
-- Bodies are never what a body is stuck in, and terrain water is swum in: what the probe leaves out, kept as bodies come
-- and go.
local ignored: { Instance } = { Workspace.Terrain }
local insideParams = OverlapParams.new()
insideParams.FilterType = Enum.RaycastFilterType.Exclude
insideParams.RespectCanCollide = true
insideParams.FilterDescendantsInstances = ignored

local function spawn(player: Player)
	local ok, err = pcall(loadCharacter, player)
	if not ok then warn(`[CharacterService] could not load {player.Name}: {err}`) end
end

-- Whether the middle of `root` (`scale` times an avatar's size) is inside something solid that holds still: a loose
-- piece is the physics' to push it off.
local function isInside(root: BasePart, scale: number): boolean
	probe.Size = Tune.CORE * scale
	probe.CFrame = root.CFrame
	for _, part in Workspace:GetPartsInPart(probe, insideParams) do
		if part:IsGrounded() then return true end
	end

	return false
end

-- Stands the body of `root` on one of the spawns, facing the way the spawn faces, as a new body would be. By the root,
-- never PivotTo: a body loaded from a description pivots on its Head.
local function standOnSpawn(root: BasePart, scale: number)
	if #spawns == 0 then return end
	local pad = spawns[math.random(#spawns)]
	local top = pad.CFrame * CFrame.new(0, pad.Size.Y / 2 + Tune.ROOT_HEIGHT * scale + Tune.DROP, 0)
	local facing = pad.CFrame.LookVector * Vector3.new(1, 0, 1)
	root.CFrame = CFrame.lookAlong(top.Position, if facing.Magnitude > 1e-3 then facing else -Vector3.zAxis)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

-- Every free body: fallen out of the map, stood on a spawn at once; inside something for HOLD_SECONDS, likewise.
local function look(dt: number)
	for _, root, humanoid in CharactersQuery do
		if root.Anchored or humanoid.Health <= 0 or humanoid.SeatPart then
			insideFor[root] = nil
			continue
		end
		local scale = root.Size.Y / Tune.ROOT_SIZE
		if root.Position.Y - Tune.ROOT_HEIGHT * scale < floorY - Tune.FALLEN then
			insideFor[root] = nil
			standOnSpawn(root, scale)
			continue
		end
		if not isInside(root, scale) then
			insideFor[root] = nil
			continue
		end
		local held = (insideFor[root] or 0) + dt
		if held < Tune.HOLD_SECONDS then
			insideFor[root] = held
			continue
		end
		insideFor[root] = nil
		standOnSpawn(root, scale)
	end
end

local function findSpawns()
	for _, part in Workspace:GetDescendants() do
		if part:IsA("SpawnLocation") and part.Enabled then table.insert(spawns, part) end
	end
	local first = spawns[1]
	if first then floorY = first.Position.Y + first.Size.Y / 2 end
end

-- Roblox's Reset button: a free body is stood on a spawn, off a seat first, at most once a cooldown
-- (characterRestart); one something holds (a drop pod's seat, the market's Queen) stays held.
ClientNetworkCharacters.Restart.On(function(player: Player)
	if characterRestart.IsCooling(restartedAt[player]) then return end
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity then return end
	local root = World:get(characterEntity, Components.HumanoidRootPart)
	local humanoid = World:get(characterEntity, Components.Humanoid)
	if not root or not humanoid or root.Anchored or humanoid.Health <= 0 then return end

	local seat = humanoid.SeatPart
	if seat then
		-- The seat's weld is the server's, so it lets go here; Sit is the client's to say.
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then weld:Destroy() end
		humanoid.Sit = false
	end
	restartedAt[player] = os.clock()
	standOnSpawn(root, root.Size.Y / Tune.ROOT_SIZE)
end)

CharacterService.OnPlayerConnected = function(player: Player)
	task.spawn(spawn, player)
end :: TPlayerEvents.OnPlayerConnected

CharacterService.OnPlayerDisconnected = function(player: Player)
	restartedAt[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

CharacterService.OnCharacterAdded = function(character, characterEntity)
	table.insert(ignored, character)
	insideParams.FilterDescendantsInstances = ignored
	local humanoid = World:get(characterEntity, Components.Humanoid)
	if not humanoid then return end
	bareHumanoid(humanoid)

	humanoid.Died:Once(function()
		local player = getPlayerFromCharacterEntity(characterEntity)
		if not player then return end
		task.delay(RESPAWN_SECONDS, function()
			if player.Character == character then spawn(player) end
		end)
	end)
end :: TCharacterEvents.OnCharacterAdded

CharacterService.OnCharacterRemoving = function(character, characterEntity)
	local index = table.find(ignored, character)
	if index then
		table.remove(ignored, index)
		insideParams.FilterDescendantsInstances = ignored
	end
	local root = World:get(characterEntity, Components.HumanoidRootPart)
	if root then insideFor[root] = nil end
end :: TCharacterEvents.OnCharacterRemoving

CharacterService.OnStart = function()
	findSpawns()
	RunService.Heartbeat:Connect(function(dt: number)
		sinceLook += dt
		if sinceLook < Tune.LOOK_SECONDS then return end
		local looked = sinceLook
		sinceLook = 0
		-- A place with no spawns (a bare test place) has nowhere to stand a body.
		if #spawns > 0 then look(looked) end
	end)
end

return Ignis.Register(CharacterService)
