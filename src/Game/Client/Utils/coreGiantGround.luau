-- What the crystal giant's blows land on round his pool: the map's floor, or what the eruption has laid over it (his shelf of cooled rock, crust,
-- lava), whose parts nothing casts at. As creatureFx.FloorAt answers: its colour, and the point under `at`, nil where there is none.
local Workspace = game:GetService("Workspace")
local coreLava = require(script.Parent.coreLava)
local creatureFx = require(script.Parent.creatureFx)

local coreGiantGround = {}

-- How far the shelf stands over the lava of his pool at least.
local SHELF_OVER = 0.1
-- The server's own solid shelf, unseen, stands where the drawn one does: within this it is one floor.
local SAME = 0.3
-- What flies off lava is its crust.
local CRUST = Color3.fromRGB(62, 52, 62)

local lavaY = math.huge
-- Each with where it lies across: a read of a place is an engine's call, and every block of floor asks all of them.
type TShelf = { Part: BasePart, X: number, Z: number, HalfX: number, HalfZ: number, HalfY: number }
local shelves: { TShelf } = {}

-- The part of the shelf under (x, z), nil where there is none: coreLava's own, for its look.
function coreGiantGround.ShelfPart(at: Vector3): BasePart?
	-- They lie over each other: the one that is seen is the highest.
	local best, highest = nil, -math.huge
	local x, z = at.X, at.Z
	for _, shelf in shelves do
		if math.abs(x - shelf.X) > shelf.HalfX or math.abs(z - shelf.Z) > shelf.HalfZ then continue end
		local top = shelf.Part.Position.Y + shelf.HalfY
		if top > highest then
			best, highest = shelf.Part, top
		end
	end
	return best
end

-- `isMark`: for a mark, which lies level over his pool.
function coreGiantGround.At(at: Vector3, isMark: boolean?): (Color3, Vector3?)
	local color, floor = creatureFx.FloorAt(at)
	local top = if isMark then coreLava.MarkAt(at.X, at.Z) else coreLava.TopAt(at.X, at.Z)
	if not top or top > at.Y + 3 or (floor and floor.Y > top + SAME) then return color, floor end
	local shelf = if top > lavaY + SHELF_OVER then coreGiantGround.ShelfPart(at) else nil
	return if shelf then shelf.Color else CRUST, Vector3.new(at.X, top, at.Z)
end

-- How high the shelf stands under `at`, nil where there is lava or none of it: it stands over the lava round it by SHELF_OVER at least.
function coreGiantGround.ShelfAt(at: Vector3): number?
	local top = coreLava.TopAt(at.X, at.Z)
	return if top and top > lavaY + SHELF_OVER then top else nil
end

-- At, and what it is made of: the map's own part, or the eruption's shelf; neither on lava and on what stands in it. One look, where At, IsLaid and a ray
-- for its part were four of them.
function coreGiantGround.Look(at: Vector3): (Vector3?, BasePart?, BasePart?)
	local _, floor, part = creatureFx.FloorAt(at)
	local top = coreLava.TopAt(at.X, at.Z)
	if not top or top > at.Y + 3 or (floor and floor.Y > top + SAME) then return floor, part, nil end
	return Vector3.new(at.X, top, at.Z), nil, coreGiantGround.ShelfPart(at)
end

-- How high the lava stands in his pool: called as he comes, the shelf round it laid.
function coreGiantGround.SetPool(height: number)
	lavaY = height
	table.clear(shelves)
	local laid = Workspace:FindFirstChild("CoreLava")
	if not laid then return end
	for _, part in laid:GetChildren() do
		if part.Name ~= "Shelf" or not part:IsA("BasePart") then continue end
		local middle, half = part.Position, part.Size / 2
		table.insert(
			shelves,
			{ Part = part, X = middle.X, Z = middle.Z, HalfX = half.X, HalfZ = half.Z, HalfY = half.Y }
		)
	end
end

-- Whether what stands under `at` was laid there by the eruption.
function coreGiantGround.IsLaid(at: Vector3): boolean
	local top = coreLava.TopAt(at.X, at.Z)
	if not top or top > at.Y + 3 then return false end
	local _, floor = creatureFx.FloorAt(at)
	return not floor or top >= floor.Y - SAME
end

return coreGiantGround
