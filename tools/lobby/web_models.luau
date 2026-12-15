-- The bench scene of tools/lobby/web_models.py for ror: a corner of the cave (floor, two walls, a far wall, crystals
-- and their lights) with each web's mesh read from its file.
--     lune run tools/lobby/web_models.luau <bench.json> <out.rbxm>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Instance = roblox.Instance
local Vector3 = roblox.Vector3
local Color3 = roblox.Color3
local Enum = roblox.Enum

local spec = serde.decode("json", fs.readFile(process.args[1]))
local model = Instance.new("Model")
model.Name = "WebBench"

local function box(name: string, low: { number }, high: { number }, color: string, material: any?): any
	local part: any = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = Vector3.new(high[1] - low[1], high[2] - low[2], high[3] - low[3])
	part.CFrame = roblox.CFrame.new((low[1] + high[1]) / 2, (low[2] + high[2]) / 2, (low[3] + high[3]) / 2)
	part.Color = Color3.fromHex(color)
	part.Material = material or Enum.Material.Plastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model

	return part
end

-- The rock, in courses of blocks each its own tone and depth, as the lair's is.
local rock = spec.rock
local seed = 7
local function pick(): number
	seed = (seed * 1103515245 + 12345) % 2147483648

	return seed / 2147483648
end

box("Floor", { -2, -2, -2 }, { 74, 0, 32 }, rock[1])
for course = 0, 5 do
	local y = course * 3.4
	local x = -2
	while x < 74 do
		local wide = 4 + pick() * 4
		box("Rock", { x, y, -2 - pick() * 0.6 }, { math.min(x + wide, 74), y + 3.4, pick() * 0.0 }, rock[1 + math.floor(pick() * 4)])
		x += wide
	end
	local z = 0
	while z < 32 do
		local wide = 4 + pick() * 4
		box("Rock", { -2 - pick() * 0.6, y, z }, { 0, y + 3.4, math.min(z + wide, 32) }, rock[1 + math.floor(pick() * 4)])
		z += wide
	end
end
box("Roof", { -2, 16, -2 }, { 14, 18, 14 }, rock[3])
box("End", { 72, 0, 0 }, { 74, 20.4, 32 }, rock[2])

for _, crystal in
	{
		{ at = { 24, 0, 2.2 }, color = "#ff3ea5" },
		{ at = { 2.4, 0, 20 }, color = "#39e6a0" },
		{ at = { 52, 0, 2.5 }, color = "#8a5cff" },
	}
do
	for k = 0, 2 do
		local tall = 2.4 + k * 1.3
		local part = box(
			"Crystal",
			{ crystal.at[1] + k * 0.9 - 0.5, 0, crystal.at[3] + (k % 2) * 0.8 - 0.5 },
			{ crystal.at[1] + k * 0.9 + 0.5, tall, crystal.at[3] + (k % 2) * 0.8 + 0.5 },
			crystal.color,
			Enum.Material.Neon
		)
		if k == 1 then
			local light: any = Instance.new("PointLight")
			light.Color = Color3.fromHex(crystal.color)
			light.Brightness = 0.35
			light.Range = 18
			light.Shadows = false
			light.Parent = part
		end
	end
end

for _, piece in spec.parts do
	local part: any = Instance.new("MeshPart")
	part.Name = piece.name
	part.Anchored = true
	part.MeshId = `file://{piece.mesh}`
	part.InitialSize = Vector3.new(piece.size[1], piece.size[2], piece.size[3])
	part.Size = part.InitialSize
	part.CFrame = roblox.CFrame.new(piece.at[1], piece.at[2], piece.at[3])
	part.Color = Color3.fromHex(piece.color)
	part.Material = (Enum.Material :: any)[piece.material]
	part.Transparency = piece.fade
	part.CastShadow = false
	part.CanCollide = false
	if piece.texture then part.TextureID = `file://{piece.texture}` end
	part.Parent = model
end

fs.writeFile(process.args[2], roblox.serializeModel({ model }))
