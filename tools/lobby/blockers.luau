-- The lobby's invisible walls (Workspace.Lobby.Map.Blockers; Maps.md 16, "Nobody leaves the plaza"), made again from
-- this list each time: change it here, never in Studio. From the repo's root, the Lobby in Edit:
--
--   python3 tools/studio_mcp.py run lobby tools/lobby/blockers.luau && python3 tools/lobby/escape.py lobby
--
-- Each stands flush with what is built there, so nobody feels one in the open: from the floor where the building's own
-- face is flat, from HEAD up over a doorway. Tall single pieces, never stacked ones: a seam is what a wall is hopped up
-- by. The lid ends against PLAY's arch, past which the halls have ceilings of their own.
local FLOOR, HEAD, LID = 0, 18, 66
local THICK = 1

local map = (workspace :: any).Lobby.Map
local folder = Instance.new("Folder")
folder.Name = "Blockers"

local function block(name: string, frame: CFrame, size: Vector3)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Transparency = 1
	part.CastShadow = false
	part.CanTouch = false
	part.CanQuery = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = frame
	part.Parent = folder
end

-- A wall whose face is at `x` (or `z`), its thickness on the `out` side, between two points of the other axis.
local function wallX(name: string, x: number, out: number, z1: number, z2: number, from: number)
	local low, high = math.min(z1, z2), math.max(z1, z2)
	local middle = Vector3.new(x + out * THICK / 2, (from + LID) / 2, (low + high) / 2)
	block(name, CFrame.new(middle), Vector3.new(THICK, LID - from, high - low))
end
local function wallZ(name: string, z: number, out: number, x1: number, x2: number, from: number)
	local low, high = math.min(x1, x2), math.max(x1, x2)
	local middle = Vector3.new((low + high) / 2, (from + LID) / 2, z + out * THICK / 2)
	block(name, CFrame.new(middle), Vector3.new(high - low, LID - from, THICK))
end

-- The two sides of the plaza mirror each other about z = -13 but for how deep the corners are.
for _, side in
	{
		{ Name = "Shop", Out = 1, Front = 31.5, Back = 46, Rail = 19.4, Bed = 26.1, Pier = 17.8 },
		{ Name = "Boards", Out = -1, Front = -57.5, Back = -70.2, Rail = -45.4, Bed = -52.1, Pier = -43.8 },
	}
do
	local out = side.Out
	wallZ(side.Name .. "Front", side.Front, out, -102.3, -34, HEAD)
	wallX(side.Name .. "Side", -102.3, 1, side.Front, side.Back, FLOOR)
	wallZ(side.Name .. "Corner", side.Back, out, -116.4, -101.3, FLOOR)
	-- The block beside PLAY's stairs, the bed behind it and the arch's pier.
	wallX(side.Name .. "Block", -115.4, -1, side.Rail, side.Back, FLOOR)
	wallZ(side.Name .. "BlockFace", side.Rail, out, -133.2, -115.4, FLOOR)
	wallX(side.Name .. "BlockEnd", -133.2, 1, side.Rail, side.Bed, FLOOR)
	wallZ(side.Name .. "Bed", side.Bed, out, -156.6, -132.2, FLOOR)
	wallX(side.Name .. "Pier", -155.6, -1, side.Pier, side.Bed, FLOOR)
	wallZ(side.Name .. "PierFace", side.Pier, out, -164, -155.6, FLOOR)
end

wallX("RangeFront", -22.9, 1, -46, 23.1, HEAD)
wallZ("RangeSide", 23.1, -1, -22.9, -7.6, HEAD)
wallX("ShopEnd", -34.7, -1, 31.5, 34.9, HEAD)
wallZ("Terrace", 34.9, 1, -35.7, -6.6, FLOOR)
wallX("TerraceEnd", -7.6, 1, 22.1, 34.9, FLOOR)

-- Over the black market's mouth, square to its way in, from the LEADERBOARDS' corner to the range's.
local inward = Vector3.new(1, 0, -1).Unit
local mouth = Vector3.new(-45, (HEAD + LID) / 2, -34) + inward * (23.4 + THICK / 2)
block("MarketFront", CFrame.lookAlong(mouth, inward), Vector3.new(24, LID - HEAD, THICK))

block("Lid", CFrame.new(-85, LID + 1, -12), Vector3.new(158, 2, 122))

-- The old ones go only once all of these stand.
local old = map:FindFirstChild("Blockers")
if old then old:Destroy() end
folder.Parent = map
return #folder:GetChildren()
