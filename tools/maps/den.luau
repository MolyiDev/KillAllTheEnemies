-- The Spider Queen's den: a square shaft cut up into the rock of her cave's roof over the top of her great web, black at its end (Maps.md 21). She climbs into it and comes out of it in the missions' scenes, so that nothing of her has to stand in the map between them. Her silk round its mouth is tools/maps/webs.py's `Den`.
-- The cave's dress cuts it (Cut). On a map already built, as the films' is:
--     lune run tools/maps/den.luau <built map.rbxm> <out.rbxm>          (run again on its own output: nothing more is cut)
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3

local den = {}

-- Its square in the map's own axes, the rock's face there, and how high the dark is.
local X0, X1, Z0, Z1 = -38, -18, -42, -22
local FACE, TOP = 65.3, 85
local THIN = 0.05

-- Whether a point is under the shaft or within `reach` of its sides: nothing hangs there.
function den.IsUnder(x: number, z: number, reach: number): boolean
	return x > X0 - reach and x < X1 + reach and z > Z0 - reach and z < Z1 + reach
end

-- Cuts it into the map's `ceiling`. -> how many rocks it went through (0: it was there already).
function den.Cut(ceiling: any): number
	if ceiling:FindFirstChild("Den") then return 0 end
	local cut, look = 0, nil
	local function box(
		like: any,
		x0: number,
		x1: number,
		y0: number,
		y1: number,
		z0: number,
		z1: number,
		parent: any,
		name: string?
	)
		if x1 - x0 < THIN or z1 - z0 < THIN or y1 - y0 < THIN then return nil end
		local piece = like:Clone()
		piece.Size = Vector3.new(x1 - x0, y1 - y0, z1 - z0)
		piece.CFrame = CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
		if name then piece.Name = name end
		piece.Parent = parent
		return piece
	end
	for _, part: any in ceiling:GetDescendants() do
		if not part:IsA("BasePart") or part.Transparency >= 1 then continue end
		local cf, size = part.CFrame, part.Size
		local rx, ry, rz = cf.RightVector, cf.UpVector, cf.LookVector
		local h = Vector3.new(
			(math.abs(rx.X) * size.X + math.abs(ry.X) * size.Y + math.abs(rz.X) * size.Z) / 2,
			(math.abs(rx.Y) * size.X + math.abs(ry.Y) * size.Y + math.abs(rz.Y) * size.Z) / 2,
			(math.abs(rx.Z) * size.X + math.abs(ry.Z) * size.Y + math.abs(rz.Z) * size.Z) / 2
		)
		local p = cf.Position
		local x0, x1, y0, y1, z0, z1 = p.X - h.X, p.X + h.X, p.Y - h.Y, p.Y + h.Y, p.Z - h.Z, p.Z + h.Z
		if x1 <= X0 + THIN or x0 >= X1 - THIN or z1 <= Z0 + THIN or z0 >= Z1 - THIN or y1 < FACE - 3 or y0 > TOP then
			continue
		end
		local square = math.max(math.abs(rx.X), math.abs(rx.Y), math.abs(rx.Z)) > 0.9999
			and math.max(math.abs(ry.X), math.abs(ry.Y), math.abs(ry.Z)) > 0.9999
		assert(square, `a leaning rock over the den: {part.Name}`)
		if math.abs(y0 - FACE) < 0.3 then look = part:Clone() end
		-- Laid again as the four strips round the square: its faces are the map's own rock.
		part.CFrame = CFrame.new(p)
		local parent = part.Parent
		box(part, x0, X0, y0, y1, z0, z1, parent)
		box(part, X1, x1, y0, y1, z0, z1, parent)
		box(part, math.max(x0, X0), math.min(x1, X1), y0, y1, z0, Z0, parent)
		box(part, math.max(x0, X0), math.min(x1, X1), y0, y1, Z1, z1, parent)
		part:Destroy()
		cut += 1
	end
	assert(look, "no rock at the den's face")
	local shaft = Instance.new("Folder")
	shaft.Name = "Den"
	shaft.Parent = ceiling
	-- Its corners are steps of rock, none like another; its walls go dark, then black.
	for _, c in
		{
			{ X0, Z0, 5, 3, 0 },
			{ X0, Z0, 2.5, 5.5, 1.4 },
			{ X1, Z0, 3.5, 4.5, 0 },
			{ X0, Z1, 4, 4, 0 },
			{ X1, Z1, 5.5, 3, 0 },
			{ X1, Z1, 3, 5, 1.8 },
		}
	do
		local wide, long = c[3], c[4]
		box(
			look,
			if c[1] == X0 then X0 else X1 - wide,
			if c[1] == X0 then X0 + wide else X1,
			FACE + c[5] - (if c[5] == 0 then 0 else 0.6),
			TOP,
			if c[2] == Z0 then Z0 else Z1 - long,
			if c[2] == Z0 then Z0 + long else Z1,
			shaft,
			"Step"
		)
	end
	local function dark(x0, x1, y0, y1, z0, z1, ink: string, neon: boolean?)
		local wall: any = box(look, x0, x1, y0, y1, z0, z1, shaft, "Dark")
		wall.Color = Color3.fromHex(ink)
		wall.Material = if neon then roblox.Enum.Material.Neon else roblox.Enum.Material.SmoothPlastic
		wall.CastShadow = false
		for _, child in wall:GetChildren() do
			child:Destroy()
		end
	end
	for _, band in { { 71.5, 76.5, "1a262e", 0.25 }, { 76.5, TOP, "080b0e", 0.5 } } do
		local y0, y1, ink, deep = unpack(band :: any)
		dark(X0, X0 + deep, y0, y1, Z0, Z1, ink)
		dark(X1 - deep, X1, y0, y1, Z0, Z1, ink)
		dark(X0, X1, y0, y1, Z0, Z0 + deep, ink)
		dark(X0, X1, y0, y1, Z1 - deep, Z1, ink)
	end
	-- Black Neon: anything lit comes out grey (as boreHoles' floors).
	dark(X0 - 1, X1 + 1, TOP, TOP + 1, Z0 - 1, Z1 + 1, "000000", true)
	return cut
end

if process.args[1] and string.find(process.args[1], "%.rbxm$") and #process.args == 2 then
	local roots = roblox.deserializeModel(fs.readFile(process.args[1]))
	local map
	for _, root in roots do
		if root:FindFirstChild("Ceiling") then map = root end
	end
	assert(map, "no map in the file")
	local cut = den.Cut(map:FindFirstChild("Ceiling"))
	if cut > 0 then print(`den: {cut} rocks cut`) end
	fs.writeFile(process.args[2], roblox.serializeModel(roots))
end

return den
