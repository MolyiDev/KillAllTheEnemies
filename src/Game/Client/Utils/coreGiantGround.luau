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
local shelves: { BasePart } = {}

-- The part of the shelf under (x, z), nil where there is none: coreLava's own, for its look.
function coreGiantGround.ShelfPart(at: Vector3): BasePart?
	-- They lie over each other: the one that is seen is the highest.
	local best, highest = nil, -math.huge
	for _, part in shelves do
		local middle, size = part.Position, part.Size
		if math.abs(at.X - middle.X) > size.X / 2 or math.abs(at.Z - middle.Z) > size.Z / 2 then continue end
		local top = middle.Y + size.Y / 2
		if top > highest then
			best, highest = part, top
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

-- How high the lava stands in his pool: called as he comes, the shelf round it laid.
function coreGiantGround.SetPool(height: number)
	lavaY = height
	table.clear(shelves)
	local laid = Workspace:FindFirstChild("CoreLava")
	if not laid then return end
	for _, part in laid:GetChildren() do
		if part.Name == "Shelf" and part:IsA("BasePart") then table.insert(shelves, part) end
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
