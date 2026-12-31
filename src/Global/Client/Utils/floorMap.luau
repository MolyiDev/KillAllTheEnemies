-- The arena's floor, read off a map of it instead of looked for with a ray. An effect asks where the floor is for every
-- brick, slab and spike it throws, hundreds a second in a fight, and one ray down through a map's bricks is 0.15 to 0.55 ms
-- of a slow phone's frame against 0.01 for reading it here (performance/20-phone-findings.md). The map is the nav grid this
-- client bakes for the ground's warnings (TelegraphController), and it answers only where the floor is level: the
-- cell asked for and the eight round it at one height. An edge, a stair, a rock and a place with no grid (the lobby) still
-- take the ray, so the answer is the same either way. Shots and sight never ask here: they need the walls (sightCast).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local readu8 = buffer.readu8
local readu32 = buffer.readu32
local readf32 = buffer.readf32

local floorMap = {}

local UP = Vector3.yAxis
-- Floors of neighbouring cells this near in height are one level floor.
local LEVEL = 0.1
-- How many cells go by between Set's looks at whether to rest.
local CELLS_A_LOOK = 64

-- What it reads of a nav grid (ArenaCore.TNavGrid, which only the Game place has): per cell its first node and how many
-- floors it has, highest first, and each node's height.
export type TGrid = {
	Width: number,
	Depth: number,
	CellSize: number,
	OriginX: number,
	OriginZ: number,
	CellFirstNode: buffer,
	CellLayerCount: buffer,
	NodeHeight: buffer,
}

local grid: TGrid? = nil
-- Each node's part (node 0 first), false where its floor is not level or not seen: the ray is asked there.
local parts: { BasePart | false } = {}

-- Whether cell (`cx`, `cz`) of `on` has a floor at `height`.
local function hasFloorAt(on: TGrid, cx: number, cz: number, height: number): boolean
	if cx < 0 or cz < 0 or cx >= on.Width or cz >= on.Depth then return false end
	local cell = cz * on.Width + cx
	local first = readu32(on.CellFirstNode, cell * 4)
	for node = first, first + readu8(on.CellLayerCount, cell) - 1 do
		if math.abs(readf32(on.NodeHeight, node * 4) - height) <= LEVEL then return true end
	end
	return false
end

local function isLevel(on: TGrid, cx: number, cz: number, height: number): boolean
	for z = cz - 1, cz + 1 do
		for x = cx - 1, cx + 1 do
			if not hasFloorAt(on, x, z, height) then return false end
		end
	end
	return true
end

-- The ground is changing: every floor is looked for with a ray until the next Set.
function floorMap.Clear()
	grid = nil
	parts = {}
end

-- Takes the grid `on` with the part each of its nodes was found on, resting as `rest` says. Yields; answers from its end.
function floorMap.Set(on: TGrid, nodeParts: { BasePart }, rest: () -> ())
	local level: { BasePart | false } = table.create(#nodeParts, false)
	for cell = 0, on.Width * on.Depth - 1 do
		if cell % CELLS_A_LOOK == 0 then rest() end
		local first = readu32(on.CellFirstNode, cell * 4)
		for node = first, first + readu8(on.CellLayerCount, cell) - 1 do
			local part = nodeParts[node + 1]
			-- A floor nobody sees is passed through by the ray, down to what is seen under it.
			if not part or part.Transparency >= 1 then continue end
			if isLevel(on, cell % on.Width, cell // on.Width, readf32(on.NodeHeight, node * 4)) then
				level[node + 1] = part
			end
		end
	end

	grid = on
	parts = level
end

-- The first floor within `reach` studs under `from`: where, its normal and its part, or nil over nothing. `params` is what
-- the ray may meet where one is needed (sightCast's: nil is the arena).
function floorMap.Under(from: Vector3, reach: number, params: RaycastParams?): (Vector3?, Vector3, BasePart?)
	local on = grid
	if on then
		local cx = math.floor((from.X - on.OriginX) / on.CellSize + 0.5)
		local cz = math.floor((from.Z - on.OriginZ) / on.CellSize + 0.5)
		if cx >= 0 and cz >= 0 and cx < on.Width and cz < on.Depth then
			local cell = cz * on.Width + cx
			local first = readu32(on.CellFirstNode, cell * 4)
			for node = first, first + readu8(on.CellLayerCount, cell) - 1 do
				local height = readf32(on.NodeHeight, node * 4)
				if height > from.Y then continue end
				local part = parts[node + 1]
				if part and from.Y - height <= reach then return Vector3.new(from.X, height, from.Z), UP, part end
				break
			end
		end
	end

	local result = sightCast(from, UP * -reach, params)
	if not result then return nil, UP, nil end
	return result.Position, result.Normal, result.Instance :: BasePart
end

return floorMap
