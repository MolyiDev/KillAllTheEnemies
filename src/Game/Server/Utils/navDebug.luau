-- The console's `nav show`: one flowfield drawn over the floor round a point, an arrow a node pointing the way enemies
-- walk down it (enemiesUpdate's fieldDirection: every lower neighbour pulls by how much lower) on a dot coloured by
-- path cost, green near to yellow far; red where the field does not reach, purple on a ward's nodes. A snapshot, drawn
-- again on each show. It stands outside Workspace.Arena, so no bake or cast finds it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)

local navDebug = {}

local FOLDER_NAME = "NavDebug"
local INF = 0xFFFFFFFF
local DOT_SIZE = Vector3.new(0.5, 0.15, 0.5)
local ARROW_SIZE = Vector3.new(0.15, 0.1, 1.3)
local LIFT = 0.2
local NEAR_COLOR = Color3.fromRGB(80, 220, 90)
local FAR_COLOR = Color3.fromRGB(240, 210, 60)
local UNREACHED_COLOR = Color3.fromRGB(230, 60, 60)
local BLOCKED_COLOR = Color3.fromRGB(170, 80, 230)
local ARROW_COLOR = Color3.new(1, 1, 1)
local INV_SQRT2 = 1 / math.sqrt(2)

local function newPart(folder: Folder, size: Vector3, cframe: CFrame, color: Color3)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Parent = folder
end

-- The downhill way at `node`, flat and unit, or nil where nothing round it is lower.
local function downhill(nav: ArenaCore.TNavGrid, dist: buffer, blocked: buffer, node: number): Vector3?
	local here = buffer.readu32(dist, node * 4)
	local sumX, sumZ = 0, 0
	for d = 1, 8 do
		local neighbor = ArenaCore.Link(nav, node, d)
		if neighbor == ArenaCore.NO_NODE or buffer.readu8(blocked, neighbor) ~= 0 then continue end
		local there = buffer.readu32(dist, neighbor * 4)
		if there >= here then continue end
		local pull = if d > 4 then (here - there) * INV_SQRT2 * INV_SQRT2 else here - there
		sumX += ArenaCore.DX[d] * pull
		sumZ += ArenaCore.DZ[d] * pull
	end

	local way = Vector3.new(sumX, 0, sumZ)
	if way.Magnitude < 1e-6 then return nil end
	return way.Unit
end

function navDebug.Hide()
	local folder = Workspace:FindFirstChild(FOLDER_NAME)
	if folder then folder:Destroy() end
end

-- Draws `field` on every node within `radius` studs of `center` (all floors). Returns how many nodes it drew.
function navDebug.Show(nav: ArenaCore.TNavGrid, dist: buffer, blocked: buffer, center: Vector3, radius: number): number
	navDebug.Hide()
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME

	local size = nav.CellSize
	local minX = math.max(math.floor((center.X - radius - nav.OriginX) / size), 0)
	local maxX = math.min(math.ceil((center.X + radius - nav.OriginX) / size), nav.Width - 1)
	local minZ = math.max(math.floor((center.Z - radius - nav.OriginZ) / size), 0)
	local maxZ = math.min(math.ceil((center.Z + radius - nav.OriginZ) / size), nav.Depth - 1)

	-- The farthest reached cost in view, for the colours.
	local nodes = {}
	local farthest = 1
	for cz = minZ, maxZ do
		for cx = minX, maxX do
			local dx, dz = nav.OriginX + cx * size - center.X, nav.OriginZ + cz * size - center.Z
			if dx * dx + dz * dz > radius * radius then continue end
			local cell = cz * nav.Width + cx
			local first = buffer.readu32(nav.CellFirstNode, cell * 4)
			for layer = 0, buffer.readu8(nav.CellLayerCount, cell) - 1 do
				local node = first + layer
				nodes[#nodes + 1] = node
				local cost = buffer.readu32(dist, node * 4)
				if cost ~= INF then farthest = math.max(farthest, cost) end
			end
		end
	end

	for _, node in nodes do
		local x, z = ArenaCore.NodeXZ(nav, node)
		local at = Vector3.new(x, ArenaCore.NodeHeight(nav, node) + LIFT, z)
		local cost = buffer.readu32(dist, node * 4)
		local color = if buffer.readu8(blocked, node) ~= 0
			then BLOCKED_COLOR
			elseif cost == INF then UNREACHED_COLOR
			else NEAR_COLOR:Lerp(FAR_COLOR, cost / farthest)
		newPart(folder, DOT_SIZE, CFrame.new(at), color)
		if cost == INF then continue end
		local way = downhill(nav, dist, blocked, node)
		if not way then continue end
		newPart(folder, ARROW_SIZE, CFrame.lookAlong(at + way * (ARROW_SIZE.Z / 2), way), ARROW_COLOR)
	end

	folder.Parent = Workspace
	return #nodes
end

return navDebug
