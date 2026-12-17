-- A body's foot on the nav grid (the Cursed Totem, the treasure hunt's mounds, the meteor shower's crystals, the upgrade
-- pod): a
-- wall every field routes round while it stands, so the crowd walks round it instead of into it (enemiesUpdate keeps
-- monsters off a body's width, which a field running through it jams them against). Blocked is one flag a node, not a
-- count: a node another wall already holds is left to that wall (whose removal clears it).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local NavService = require(ServerScriptService.Server.Services.NavService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local Foot = {}

local reusableBodies: { any } = {}

-- The nodes on the floor at `at` that a circle of `radius` overlaps, not yet walled. Empty off a nav grid.
function Foot.Nodes(at: vector, radius: number): { number }
	local nodes = {}
	local nav = ArenaCore.Nav
	if not nav then return nodes end
	local cellSize = nav.CellSize
	local halfCell = cellSize / 2
	local originX, originZ = nav.OriginX, nav.OriginZ
	local radiusSquared = radius * radius
	local fromX = math.floor((at.x - radius - originX) / cellSize + 0.5)
	local toX = math.floor((at.x + radius - originX) / cellSize + 0.5)
	local fromZ = math.floor((at.z - radius - originZ) / cellSize + 0.5)
	local toZ = math.floor((at.z + radius - originZ) / cellSize + 0.5)
	local count = 0
	for cz = fromZ, toZ do
		local dz = math.max(math.abs(at.z - (originZ + cz * cellSize)) - halfCell, 0)
		for cx = fromX, toX do
			-- The cell's nearest point to the middle inside the circle.
			local dx = math.max(math.abs(at.x - (originX + cx * cellSize)) - halfCell, 0)
			if dx * dx + dz * dz >= radiusSquared then continue end
			local node = ArenaCore.StepTarget(nav, cx, cz, at.y)
			if node == ArenaCore.NO_NODE or math.abs(ArenaCore.NodeHeight(nav, node) - at.y) > ArenaCore.MAX_STEP then
				continue
			end
			if buffer.readu8(NavService.Blocked, node) ~= 0 then continue end
			count += 1
			nodes[count] = node
		end
	end

	return nodes
end

-- Whether nothing walls the floor a circle of `radius` at `at` covers (off a nav grid: nothing does).
function Foot.IsOpen(at: vector, radius: number): boolean
	local nav = ArenaCore.Nav
	if not nav then return true end
	local cellSize = nav.CellSize
	local cells = math.ceil(radius / cellSize)
	local midX = math.round((at.x - nav.OriginX) / cellSize)
	local midZ = math.round((at.z - nav.OriginZ) / cellSize)
	for cz = midZ - cells, midZ + cells do
		for cx = midX - cells, midX + cells do
			local node = ArenaCore.StepTarget(nav, cx, cz, at.y)
			if node ~= ArenaCore.NO_NODE and buffer.readu8(NavService.Blocked, node) ~= 0 then return false end
		end
	end
	return true
end

local function collectBody(enemyEntity: any)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- Whether a monster stands on a node a circle of `radius` at `at` would wall. Walled in, it would be seen walking out
-- through the thing standing there (enemiesUpdate's wayOut), so a foot nothing throws off (the totem's and the
-- meteors' landings throw who stands there) waits for the floor to clear.
function Foot.IsStoodOn(at: vector, radius: number): boolean
	local nav = ArenaCore.Nav
	if not nav then return false end
	local nodes = Foot.Nodes(at, radius)
	if #nodes == 0 then return false end

	-- A walled cell reaches the circle, so a body on one stands within a cell's diagonal of it. Its node is the one
	-- enemiesUpdate walks it on (its feet plus a step).
	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(at.x, at.z, radius + nav.CellSize * math.sqrt(2), collectBody)
	local isStoodOn = false
	for _, enemyEntity in reusableBodies do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local node = ArenaCore.NodeAt(nav, position.x, position.y, position.z, ArenaCore.MAX_STEP)
		if node ~= ArenaCore.NO_NODE and table.find(nodes, node) then
			isStoodOn = true
			break
		end
	end
	table.clear(reusableBodies)

	return isStoodOn
end

-- Walls the floor a circle of `radius` at `at` covers, returning the nodes walled (for Free).
function Foot.Wall(at: vector, radius: number): { number }
	local nodes = Foot.Nodes(at, radius)
	if #nodes > 0 then NavService.SetBlocked(nodes, true) end
	return nodes
end

-- Opens what Wall walled. Safe to call twice: `nodes` is emptied.
function Foot.Free(nodes: { number })
	if #nodes == 0 then return end
	NavService.SetBlocked(nodes, false)
	table.clear(nodes)
end

return Foot
