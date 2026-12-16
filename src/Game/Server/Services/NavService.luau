--!native
--!optimize 2
-- Flowfields over ArenaCore's layered nav graph: one per living character, one for every barricade at once. A field is
-- each node's path cost to its target, which is what "nearest" means here: a player on a platform reached by stairs is
-- not near the enemy under it.
--
-- Barricades are obstacles for every field and the sources of their own, so a crowd routes around them toward a player
-- and walks up to them when they are the nearest thing to hit.
--
-- A character's field also keeps a second cost, CrowdDist, that prices the floor the crowd stands stalled on
-- (Congestion, written by enemiesUpdate), so the bodies behind a crowd that cannot get through route round it to the
-- player's open sides and other ways in. Dist stays the floor's own: what "nearest" means, and every other reader's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)

local readu8 = buffer.readu8
local readu32 = buffer.readu32
local readi32 = buffer.readi32
local writeu32 = buffer.writeu32

local INF = 0xFFFFFFFF
local NO_NODE = ArenaCore.NO_NODE
local COST_DIAGONAL = ArenaCore.COST_DIAGONAL
-- The most a node's crowd adds to a step onto it, on top of the link's own cost.
local CONGESTION_MAX = 40
-- One bucket per possible cost remainder: the largest step cost plus one.
local BUCKETS = COST_DIAGONAL + CONGESTION_MAX + 1
-- A field is rebuilt only when its source moved to a new node or a barricade changed the graph, and no faster than
-- these, so a party running around costs a handful of floods a second.
local REBUILDS_PER_FRAME = 1
local MIN_REBUILD_SECONDS = 0.25

export type TNavField = {
	Dist: buffer,
	-- False until its first flood lands; an enemy then falls back to a straight line.
	IsReady: boolean,
	IsDirty: boolean,
	Sources: { number },
	RebuiltAt: number,
	-- A character's: Dist again with each step onto a node costing its Congestion too, flooded on its own clock
	-- (IsCrowdDirty, CrowdRebuiltAt). nil for the barricades' field.
	CrowdDist: buffer?,
	IsCrowdReady: boolean,
	IsCrowdDirty: boolean,
	CrowdRebuiltAt: number,
}

local NavService = {}

NavService.INF = INF
-- Per node, 1 when a barricade stands on it. Read by enemiesUpdate.
NavService.Blocked = buffer.create(1)
-- Per node, what the crowd stalled on it adds to a step onto it (0 to CONGESTION_MAX). Written by enemiesUpdate.
NavService.Congestion = buffer.create(1)
NavService.CONGESTION_MAX = CONGESTION_MAX
NavService.CharacterFields = {} :: { [number]: TNavField }
NavService.BarricadeField = nil :: TNavField?

local characterNodes: { [number]: number } = {}
local barricadeSources: { number } = {}
local blockedVisited: { number } = {}
local bucketLists: { { number } } = table.create(BUCKETS)
local bucketCounts: { number } = table.create(BUCKETS, 0)
for i = 1, BUCKETS do
	bucketLists[i] = {}
end

local function newField(nodeCount: number, isCrowdAware: boolean): TNavField
	return {
		Dist = buffer.create(math.max(nodeCount, 1) * 4),
		IsReady = false,
		IsDirty = true,
		Sources = {},
		RebuiltAt = -math.huge,
		CrowdDist = if isCrowdAware then buffer.create(math.max(nodeCount, 1) * 4) else nil,
		IsCrowdReady = false,
		IsCrowdDirty = isCrowdAware,
		CrowdRebuiltAt = -math.huge,
	}
end

-- Floods `dist` from `field`'s sources over the REVERSE links (ArenaCore's packed incoming lists), so each node's cost
-- is its cost to walk TO a source, each step onto a node costing its Congestion too when `isCrowdAware`. Dial's
-- algorithm: link costs are small integers, so a ring of buckets replaces the heap and a flood is linear in the nodes.
local function floodInto(nav: ArenaCore.TNavGrid, field: TNavField, dist: buffer, isCrowdAware: boolean)
	local nodeCount = nav.NodeCount
	buffer.fill(dist, 0, 0xFF, nodeCount * 4)
	local blocked = NavService.Blocked
	local congestion = NavService.Congestion
	local isPriced = isCrowdAware and buffer.len(congestion) >= nodeCount
	local incomingStart = nav.IncomingStart
	local incomingNode = nav.IncomingNode
	local incomingCost = nav.IncomingCost

	for i = 1, BUCKETS do
		bucketCounts[i] = 0
	end

	local pending = 0
	for _, source in field.Sources do
		if source < 0 or source >= nodeCount then continue end
		writeu32(dist, source * 4, 0)
		bucketCounts[1] += 1
		bucketLists[1][bucketCounts[1]] = source
		pending += 1
	end

	local blockedCount = 0
	local cost = 0
	while pending > 0 do
		local slot = cost % BUCKETS + 1
		local list = bucketLists[slot]
		-- Step costs are 10 to 14 + CONGESTION_MAX, never 0, so nothing is added to this slot while it is walked: the
		-- largest wraps back onto it only after it has been emptied.
		for index = 1, bucketCounts[slot] do
			local node = list[index]
			pending -= 1
			if readu32(dist, node * 4) ~= cost then continue end
			-- A character inside a walled footprint (an upgrade pod's dome) starts on a blocked node: expand out
			-- through its contiguous blocked floor to the open rim, never back into a wall from open floor, then reset
			-- those blocked nodes to INF so spawns and routing still treat them as walled.
			local isNodeBlocked = readu8(blocked, node) ~= 0
			if isNodeBlocked then
				blockedCount += 1
				blockedVisited[blockedCount] = node
			end
			-- Walking FROM each incoming node onto this one: the crowd standing on this one is in the way.
			local crowdCost = if isPriced then cost + readu8(congestion, node) else cost
			for at = readu32(incomingStart, node * 4), readu32(incomingStart, (node + 1) * 4) - 1 do
				local from = readi32(incomingNode, at * 4)
				if not isNodeBlocked and readu8(blocked, from) ~= 0 then continue end
				local newCost = crowdCost + readu8(incomingCost, at)
				if readu32(dist, from * 4) <= newCost then continue end
				writeu32(dist, from * 4, newCost)
				local target = newCost % BUCKETS + 1
				bucketCounts[target] += 1
				bucketLists[target][bucketCounts[target]] = from
				pending += 1
			end
		end

		bucketCounts[slot] = 0
		cost += 1
	end

	for i = 1, blockedCount do
		writeu32(dist, blockedVisited[i] * 4, INF)
	end
end

local function floodPlain(nav: ArenaCore.TNavGrid, field: TNavField)
	floodInto(nav, field, field.Dist, false)
	field.IsReady = true
	field.IsDirty = false
	field.RebuiltAt = os.clock()
end

local function floodCrowd(nav: ArenaCore.TNavGrid, field: TNavField)
	local crowdDist = field.CrowdDist
	if not crowdDist then return end
	floodInto(nav, field, crowdDist, true)
	field.IsCrowdReady = true
	field.IsCrowdDirty = false
	field.CrowdRebuiltAt = os.clock()
end

-- Both of a field's costs at once.
local function flood(nav: ArenaCore.TNavGrid, field: TNavField)
	floodPlain(nav, field)
	floodCrowd(nav, field)
end

local function markAllDirty()
	for _, field in NavService.CharacterFields do
		field.IsDirty = true
		field.IsCrowdDirty = field.CrowdDist ~= nil
	end

	if NavService.BarricadeField then NavService.BarricadeField.IsDirty = true end
end

-- The console's `nav rebuild`: every field floods again, at the usual pace.
function NavService.RefloodAll()
	markAllDirty()
end

-- Every character's crowd cost (CrowdDist) floods again, at the usual pace, over the crowd as it stands now.
function NavService.RefloodCrowded()
	for _, field in NavService.CharacterFields do
		if field.CrowdDist then field.IsCrowdDirty = true end
	end
end

-- The node a character stands on, reported each movement tick. A new node dirties its field.
function NavService.SetCharacterNode(characterId: number, node: number)
	local nav = ArenaCore.Nav
	if not nav or node == NO_NODE then return end
	local field = NavService.CharacterFields[characterId]
	if not field then
		field = newField(nav.NodeCount, true)
		NavService.CharacterFields[characterId] = field
	end

	if characterNodes[characterId] == node then return end
	characterNodes[characterId] = node
	field.Sources[1] = node
	field.IsDirty = true
	field.IsCrowdDirty = field.CrowdDist ~= nil
end

function NavService.RemoveCharacter(characterId: number)
	NavService.CharacterFields[characterId] = nil
	characterNodes[characterId] = nil
end

-- Marks `nodes` as walls (or clears them) for every field. Barricades call this when placed and destroyed.
function NavService.SetBlocked(nodes: { number }, isBlocked: boolean)
	local nav = ArenaCore.Nav
	if not nav then return end
	for _, node in nodes do
		if node >= 0 and node < nav.NodeCount then
			buffer.writeu8(NavService.Blocked, node, if isBlocked then 1 else 0)
		end
	end

	markAllDirty()
end

-- Every node a barricade can be attacked from. Replaces the previous set.
function NavService.SetBarricadeSources(nodes: { number })
	table.clear(barricadeSources)
	table.move(nodes, 1, #nodes, 1, barricadeSources)
	local nav = ArenaCore.Nav
	if not nav then return end
	if #barricadeSources == 0 then
		NavService.BarricadeField = nil
		return
	end

	local field = NavService.BarricadeField or newField(nav.NodeCount, false)
	NavService.BarricadeField = field
	field.Sources = table.clone(barricadeSources)
	field.IsDirty = true
end

-- Floods one field now, for tests and for a field that must be fresh before an enemy can use it.
NavService.Flood = flood
-- Each node's cost to walk to `node` (INF where nothing does), flooded now: for a question asked once, apart from the
-- players' fields, which come in a few frames after the bake.
function NavService.DistTo(nav: ArenaCore.TNavGrid, node: number): buffer
	local field = newField(nav.NodeCount, false)
	field.Sources = { node }
	floodPlain(nav, field)
	return field.Dist
end

-- Only a field's crowd cost (CrowdDist), as the twice-a-second reflood does: for tests.
NavService.FloodCrowd = floodCrowd

function NavService.Reset()
	table.clear(NavService.CharacterFields)
	table.clear(characterNodes)
	table.clear(barricadeSources)
	NavService.BarricadeField = nil
	local nav = ArenaCore.Nav
	NavService.Blocked = buffer.create(if nav then math.max(nav.NodeCount, 1) else 1)
	NavService.Congestion = buffer.create(if nav then math.max(nav.NodeCount, 1) else 1)
end

ArenaCore.OnBaked:Connect(NavService.Reset)

RunService.Heartbeat:Connect(function()
	local nav = ArenaCore.Nav
	if not nav then return end
	local now = os.clock()
	local budget = REBUILDS_PER_FRAME
	-- Oldest dirty cost first, a field's own or its crowd's, so one player moving constantly cannot starve another.
	while budget > 0 do
		local oldest: TNavField? = nil
		local oldestAt = math.huge
		local isCrowd = false
		for _, field in NavService.CharacterFields do
			if field.IsDirty and now - field.RebuiltAt >= MIN_REBUILD_SECONDS and field.RebuiltAt < oldestAt then
				oldest, oldestAt, isCrowd = field, field.RebuiltAt, false
			end
			if
				field.IsCrowdDirty
				and now - field.CrowdRebuiltAt >= MIN_REBUILD_SECONDS
				and field.CrowdRebuiltAt < oldestAt
			then
				oldest, oldestAt, isCrowd = field, field.CrowdRebuiltAt, true
			end
		end

		local barricades = NavService.BarricadeField
		if
			barricades
			and barricades.IsDirty
			and now - barricades.RebuiltAt >= MIN_REBUILD_SECONDS
			and barricades.RebuiltAt < oldestAt
		then
			oldest, isCrowd = barricades, false
		end

		if not oldest then return end
		debug.profilebegin(if isCrowd then "NavFloodCrowd" else "NavFlood")
		if isCrowd then
			floodCrowd(nav, oldest)
		else
			floodPlain(nav, oldest)
		end
		debug.profileend()
		budget -= 1
	end
end)

return Ignis.Register(NavService)
