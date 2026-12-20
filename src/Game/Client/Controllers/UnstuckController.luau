-- Keeps this player's own body on the map: off the nav grid, under every floor round it, or with its middle inside
-- something solid for HOLD_SECONDS (far under the whole map: at once), it is stood on the nearest clear open floor. On the
-- client, not the server: the body's physics is this client's, and only this client sees the set pieces it draws solid
-- (the upgrade pod's core, the Totem, the Siege's plinths, the weapon pad's step). A body something holds (anchored:
-- down, a pod's seat, a revive) or a stopped match is left alone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local bodyFit = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bodyFit)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local NO_NODE = ArenaCore.NO_NODE

local Tune = table.freeze({
	-- How often the body is looked at, and how long it must be out or inside before it is moved: a jump over a gap or a
	-- shove against a corner never lasts that long.
	LOOK_SECONDS = 0.2,
	HOLD_SECONDS = 2,
	-- Feet this far under every floor of the cells round them are under the map (through the floor, or on something
	-- under it).
	UNDER = 2,
	-- Feet this far under the lowest floor of the whole map are falling out of it: moved at once, long before the engine
	-- destroys the body (FallenPartsDestroyHeight) and a run with no respawns loses it.
	FALLEN = 12,
	-- At an avatar's own size (bodyFit): an R6 root's centre over its feet; the middle of the root that counts as inside
	-- something (the root is 2 x 2 x 1, so a wall it leans on or a floor it stands on stays out of it); and the room a body
	-- needs over a floor, from LIFT over it so the floor itself is not in the way.
	ROOT_HEIGHT = 3,
	CORE = Vector3.new(1, 1, 0.5),
	ROOM = Vector3.new(3, 4.4, 3),
	LIFT = 0.6,
	-- A body moved is let go this far over the floor, so it never starts in it.
	DROP = 0.2,
	-- How far round the body a floor is looked for (cells), and how many floors the search for a clear one walks.
	RING_CELLS = 40,
	SEARCH_NODES = 400,
})

local UnstuckController = {}

local root: BasePart? = nil
local humanoid: Humanoid? = nil
local sinceLook = 0
-- Game seconds the body has been out of the map or inside something, without a break.
local badFor = 0

-- The body's middle, measured by its real shape (GetPartsInPart; a box query takes a wedge's air over its slope for
-- solid). Works unparented.
local probe = Instance.new("Part")
probe.Anchored = true
probe.CanCollide = false
probe.CanQuery = false
local probeScale = 0

local insideParams = OverlapParams.new()
insideParams.FilterType = Enum.RaycastFilterType.Exclude
insideParams.RespectCanCollide = true
local roomParams = OverlapParams.new()
roomParams.FilterType = Enum.RaycastFilterType.Exclude
roomParams.RespectCanCollide = true
roomParams.MaxParts = 1

local queue: { number } = {}
local seen: { [number]: true } = {}

local function cellOf(nav: ArenaCore.TNavGrid, x: number, z: number): (number, number)
	return math.floor((x - nav.OriginX) / nav.CellSize + 0.5), math.floor((z - nav.OriginZ) / nav.CellSize + 0.5)
end

-- Whether feet at `feetY` in cell (cx, cz) are under every floor of the cells round it. A cell with no floor at all (a
-- hole, a wall's column, water) says nothing, and one floor at the feet's level is enough: the ground of a cell beside
-- a pillar is often no floor to the bake while the body stands on it.
local function isUnderFloors(nav: ArenaCore.TNavGrid, cx: number, cz: number, feetY: number): boolean
	local hasFloor = false
	for dz = -1, 1 do
		for dx = -1, 1 do
			local cellX, cellZ = cx + dx, cz + dz
			if cellX < 0 or cellX >= nav.Width or cellZ < 0 or cellZ >= nav.Depth then continue end
			local cell = cellZ * nav.Width + cellX
			local count = buffer.readu8(nav.CellLayerCount, cell)
			if count == 0 then continue end
			hasFloor = true
			-- Floors are highest first: the last is the lowest.
			local lowest = ArenaCore.NodeHeight(nav, buffer.readu32(nav.CellFirstNode, cell * 4) + count - 1)
			if feetY >= lowest - Tune.UNDER then return false end
		end
	end

	return hasFloor
end

-- The solid thing that holds still the body's middle is inside, or nil: a loose piece (a banner falling) is the
-- physics' to push it off.
local function insideOf(at: CFrame, scale: number): BasePart?
	if scale ~= probeScale then
		probeScale = scale
		probe.Size = Tune.CORE * scale
	end
	probe.CFrame = at
	for _, part in Workspace:GetPartsInPart(probe, insideParams) do
		if part:IsGrounded() then return part end
	end

	return nil
end

-- The floor nearest the feet: in the nearest cell with any (rings out from theirs, held onto the grid), the one nearest
-- their height.
local function nearestNode(nav: ArenaCore.TNavGrid, cx: number, cz: number, feetY: number): number
	cx = math.clamp(cx, 0, nav.Width - 1)
	cz = math.clamp(cz, 0, nav.Depth - 1)
	for ring = 0, Tune.RING_CELLS do
		local best, bestGap = NO_NODE, math.huge
		for dz = -ring, ring do
			-- The ring's edge only: every cell of its top and bottom rows, the two ends of the others.
			local stride = if ring == 0 or math.abs(dz) == ring then 1 else 2 * ring
			for dx = -ring, ring, stride do
				local cellX, cellZ = cx + dx, cz + dz
				if cellX < 0 or cellX >= nav.Width or cellZ < 0 or cellZ >= nav.Depth then continue end
				local cell = cellZ * nav.Width + cellX
				local first = buffer.readu32(nav.CellFirstNode, cell * 4)
				for node = first, first + buffer.readu8(nav.CellLayerCount, cell) - 1 do
					local gap = math.abs(ArenaCore.NodeHeight(nav, node) - feetY)
					if gap < bestGap then
						best, bestGap = node, gap
					end
				end
			end
		end
		if best ~= NO_NODE then return best end
	end

	return NO_NODE
end

-- Floor with floor on all four sides: never the edge the body just went over or the foot of the wall it went into.
local function isOpenFloor(nav: ArenaCore.TNavGrid, node: number): boolean
	for d = 1, 4 do
		if ArenaCore.Link(nav, node, d) == NO_NODE then return false end
	end

	return true
end

local function hasRoom(nav: ArenaCore.TNavGrid, node: number, scale: number): boolean
	local x, z = ArenaCore.NodeXZ(nav, node)
	local size = Tune.ROOM * scale
	local box = CFrame.new(x, ArenaCore.NodeHeight(nav, node) + Tune.LIFT + size.Y / 2, z)
	return #Workspace:GetPartBoundsInBox(box, size, roomParams) == 0
end

-- The nearest open floor with room for the body, walked out from `start` along the routes the crowd takes (so it is
-- floor the monsters reach); `start` itself when none is near.
local function clearNode(nav: ArenaCore.TNavGrid, start: number, scale: number): number
	table.clear(queue)
	table.clear(seen)
	queue[1] = start
	seen[start] = true
	local head, count = 1, 1

	while head <= count and head <= Tune.SEARCH_NODES do
		local node = queue[head]
		head += 1
		if isOpenFloor(nav, node) and hasRoom(nav, node, scale) then return node end
		for d = 1, 8 do
			local nextNode = ArenaCore.Link(nav, node, d)
			if nextNode == NO_NODE or seen[nextNode] then continue end
			seen[nextNode] = true
			count += 1
			queue[count] = nextNode
		end
	end

	return start
end

-- Stands the body on `node`, facing the way it faced. By the root, never PivotTo: a body loaded from a description
-- pivots on its Head.
local function standOn(nav: ArenaCore.TNavGrid, node: number, body: BasePart, scale: number)
	local x, z = ArenaCore.NodeXZ(nav, node)
	local y = ArenaCore.NodeHeight(nav, node) + Tune.ROOT_HEIGHT * scale + Tune.DROP
	local look = body.CFrame.LookVector * Vector3.new(1, 0, 1)
	body.CFrame = CFrame.lookAlong(Vector3.new(x, y, z), if look.Magnitude > 1e-3 then look else -Vector3.zAxis)
	body.AssemblyLinearVelocity = Vector3.zero
	body.AssemblyAngularVelocity = Vector3.zero
end

local function step(dt: number)
	local body, walker = root, humanoid
	if not body or not walker then return end
	sinceLook += dt
	if sinceLook < Tune.LOOK_SECONDS then return end
	local looked = sinceLook
	sinceLook = 0
	local nav = ArenaCore.Nav
	if not nav or TimeCore.IsPaused or body.Anchored or walker.Health <= 0 or walker.SeatPart then
		badFor = 0
		return
	end

	local scale = bodyFit.Of(body)
	local at = body.Position
	local feetY = at.Y - Tune.ROOT_HEIGHT * scale
	local cx, cz = cellOf(nav, at.X, at.Z)
	local isFallen = feetY < nav.MinY - Tune.FALLEN
	local isOffGrid = cx < 0 or cx >= nav.Width or cz < 0 or cz >= nav.Depth
	local isUnder = not (isFallen or isOffGrid) and isUnderFloors(nav, cx, cz, feetY)
	local inside = if isFallen or isOffGrid or isUnder then nil else insideOf(body.CFrame, scale)
	if not (isFallen or isOffGrid or isUnder or inside) then
		badFor = 0
		return
	end
	badFor += TimeCore.GetDeltaTime(looked)
	if not isFallen and badFor < Tune.HOLD_SECONDS then return end

	badFor = 0
	local start = nearestNode(nav, cx, cz, feetY)
	if start == NO_NODE then return end
	standOn(nav, clearNode(nav, start, scale), body, scale)
	-- Said every time: a body moved that was not stuck is only ever found from this line.
	local why = if isFallen
		then "fallen under the map"
		elseif isOffGrid then "off the nav grid"
		elseif isUnder then "under every floor round it"
		else `inside {(inside :: BasePart):GetFullName()}`
	warn(`[Unstuck] moved {at} -> {body.Position}: {why}`)
end

UnstuckController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	root = character.HumanoidRootPart
	humanoid = character.Humanoid
	badFor = 0
	sinceLook = 0
	-- Bodies are never what a body is stuck in, and terrain water is swum in.
	local exclude: { Instance } = { character, Workspace.Terrain }
	local bodies = Workspace:FindFirstChild("Characters")
	if bodies then table.insert(exclude, bodies) end
	insideParams.FilterDescendantsInstances = exclude
	roomParams.FilterDescendantsInstances = exclude
end :: TCharacterEvents.OnCharacterAdded

UnstuckController.OnSelfCharacterRemoving = function()
	root = nil
	humanoid = nil
end :: TCharacterEvents.OnCharacterRemoving

UnstuckController.OnStart = function()
	RunService.Heartbeat:Connect(frameLabel("UnstuckController", step))
end

return Ignis.Register(UnstuckController)
