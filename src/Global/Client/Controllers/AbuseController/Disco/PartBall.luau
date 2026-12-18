-- The disco's ball in a place without its model (Ball.luau's): rings of mirror tiles on a dark heart.
local PartBall = {}

local RADIUS = 2.4
local RINGS = 8
local TILE = 0.9

local function quiet(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- The ball under `parent`, every third tile lit in one of `colors`: all on one part, so a frame moves one thing.
function PartBall.Build(colors: { Color3 }, parent: Instance): BasePart
	local heart = Instance.new("Part")
	heart.Name = "Ball"
	heart.Shape = Enum.PartType.Ball
	heart.Size = Vector3.one * (RADIUS * 2 - 0.4)
	heart.Color = Color3.fromRGB(30, 20, 60)
	heart.Anchored = true
	quiet(heart)

	local count = 0
	for ring = 1, RINGS do
		local pitch = math.pi * (ring - 0.5) / RINGS - math.pi / 2
		local around = math.max(math.floor(2 * math.pi * math.cos(pitch) * RADIUS / (TILE * 1.1)), 3)
		for index = 1, around do
			count += 1
			local isLit = count % 3 == 0
			local yaw = 2 * math.pi * index / around
			local out = Vector3.new(math.cos(pitch) * math.cos(yaw), math.sin(pitch), math.cos(pitch) * math.sin(yaw))
			local tile = Instance.new("Part")
			tile.Name = "Tile"
			tile.Size = Vector3.new(TILE, TILE, 0.3)
			tile.Color = if isLit then colors[count % #colors + 1] else Color3.fromRGB(232, 236, 250)
			tile.Material = if isLit then Enum.Material.Neon else Enum.Material.SmoothPlastic
			tile.Reflectance = if isLit then 0 else 0.35
			quiet(tile)
			tile.CFrame = CFrame.lookAlong(out * RADIUS, out)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = heart
			weld.Part1 = tile
			weld.Parent = tile
			tile.Parent = heart
		end
	end
	heart.Parent = parent

	return heart
end

return PartBall
