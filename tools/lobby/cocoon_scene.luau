-- The black market's cocoons as the game hangs them, for ror (tools/lobby/web_models.py's `cocoons` and `lair`): each
-- one its silk, its body under it, the bead at its tip, its line and its light, round a weapon's own model.
--     lune run tools/lobby/cocoon_scene.luau <spec.json> <out> [<place.rbxl>]
-- With a place (the cave: lair_place.luau's, built `bare`) they hang at LairCore's six places; with none, in a row
-- over a dark floor. The spec names the three meshes (files, sizes, each one's middle in the cocoon's space), the
-- weapons' local models (tools/lobby/local_model.luau) and each cocoon's colour.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Instance = roblox.Instance
local CFrame = (roblox :: any).CFrame
local Color3 = roblox.Color3
local Vector3 = roblox.Vector3
local Enum = roblox.Enum

local spec = serde.decode("json", fs.readFile(process.args[1]))
local out, placePath = process.args[2], process.args[3]

-- LairCore's numbers (copied as lair_place.luau copies them: change them together).
local MOUTH_A, MOUTH_B = Vector3.new(-34.497, 0, -59.997), Vector3.new(-21.203, 0, -46.703)
local FLOOR, REACH_TO_MIDDLE, RADIUS, WALL_HIGH, DOME_HIGH, QUEEN_BACK = 1, 44, 28, 14, 38, 10
local COCOON_RADIUS, COCOON_HEIGHT = 16, 7.5
local COCOON_ANGLES = { 55, 33, 11, -11, -33, -55 }
-- Cocoon.luau's: silk a little short of white, the body's see-through, the weapon's length and tilt.
local SILK = Color3.fromRGB(206, 210, 220)
local SHELL_FADE, GUN_LENGTH, GUN_TILT = 0.88, 4.3, math.rad(52)
local HALF = spec.height / 2

local function meshPart(piece, name: string, frame, color, material, fade: number, parent)
	local part: any = Instance.new("MeshPart")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.MeshId = `file://{piece.mesh}`
	part.InitialSize = Vector3.new(piece.size[1], piece.size[2], piece.size[3])
	part.Size = part.InitialSize
	part.CFrame = frame * CFrame.new(piece.middle[1], piece.middle[2], piece.middle[3])
	part.Color = color
	part.Material = material
	part.Transparency = fade
	part.Parent = parent

	return part
end

-- A weapon's model about `frame`, its longest side along the frame's X, no longer than GUN_LENGTH.
local function weapon(path: string, frame, parent)
	local model = roblox.deserializeModel(fs.readFile(path))[1]
	local parts = {}
	local biggest, most = nil, 0
	for _, item in model:GetDescendants() do
		if not item:IsA("BasePart") then continue end
		local any = item :: any
		if any.Transparency >= 1 then continue end
		table.insert(parts, any)
		local volume = any.Size.X * any.Size.Y * any.Size.Z
		if volume > most then
			biggest, most = any, volume
		end
	end
	if not biggest then return end

	-- The biggest piece's own frame is the weapon's: its longest side the barrel, its next the weapon's height.
	local size = biggest.Size
	local axes = { { "X", size.X }, { "Y", size.Y }, { "Z", size.Z } }
	table.sort(axes, function(a, b)
		return a[2] > b[2]
	end)
	local own = biggest.CFrame
	local barrel = own[`{axes[1][1]}Vector`]
	local top = own[`{axes[2][1]}Vector`]
	if top.Y < 0 then top = -top end
	local from = CFrame.fromMatrix(own.Position, barrel, top)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in parts do
		local at = from:PointToObjectSpace(part.CFrame.Position)
		-- Its box in the weapon's frame: each of its own sides' share along each of the frame's.
		local turn = from:ToObjectSpace(part.CFrame)
		local half = Vector3.new(
			math.abs(turn.XVector.X) * part.Size.X + math.abs(turn.YVector.X) * part.Size.Y + math.abs(turn.ZVector.X) * part.Size.Z,
			math.abs(turn.XVector.Y) * part.Size.X + math.abs(turn.YVector.Y) * part.Size.Y + math.abs(turn.ZVector.Y) * part.Size.Z,
			math.abs(turn.XVector.Z) * part.Size.X + math.abs(turn.YVector.Z) * part.Size.Y + math.abs(turn.ZVector.Z) * part.Size.Z
		) / 2
		low = Vector3.new(math.min(low.X, at.X - half.X), math.min(low.Y, at.Y - half.Y), math.min(low.Z, at.Z - half.Z))
		high = Vector3.new(math.max(high.X, at.X + half.X), math.max(high.Y, at.Y + half.Y), math.max(high.Z, at.Z + half.Z))
	end
	-- The game only ever makes a weapon smaller for its cocoon.
	local scale = math.min(GUN_LENGTH / (high.X - low.X), 1)
	local middle = from * CFrame.new((low + high) / 2)
	for _, part in parts do
		local offset = middle:ToObjectSpace(part.CFrame)
		part.Size *= scale
		part.Anchored = true
		part.CFrame = frame * CFrame.new(offset.Position * scale) * offset.Rotation
		part.CastShadow = false
	end
	model.Parent = parent
end

local function cocoon(parent, index: number, at, toDoor, tieY: number)
	local look = spec.cocoons[index]
	local color = Color3.fromHex(look.color)
	local frame = CFrame.lookAt(at, at + toDoor)
	local model = Instance.new("Model")
	model.Name = `Cocoon{index}`

	local shell = meshPart(spec.shell, "Shell", frame, SILK, Enum.Material.SmoothPlastic, SHELL_FADE, model)
	meshPart(spec.net, "Net", frame, SILK, Enum.Material.SmoothPlastic, 0, model)
	meshPart(spec.bead, "Bead", frame * CFrame.new(0, -HALF - spec.bead_drop, 0), color, Enum.Material.Neon, 0, model)
	local light: any = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 0.35
	light.Range = 14
	light.Shadows = false
	light.Parent = shell

	local line: any = Instance.new("Part")
	line.Name = "Line"
	line.Anchored = true
	line.CanCollide = false
	line.CastShadow = false
	line.Material = Enum.Material.SmoothPlastic
	line.Color = SILK
	local from = at.Y + HALF + spec.knot
	line.Size = Vector3.new(0.1, tieY - from, 0.1)
	line.CFrame = CFrame.new(at.X, (tieY + from) / 2, at.Z)
	line.Parent = model

	-- Side on to the door, each a little off the last (in the game it turns).
	local held = CFrame.new(at) * frame.Rotation * CFrame.Angles(0, math.rad((index - 3.5) * 16), 0) * CFrame.Angles(0, 0, GUN_TILT)
	weapon(look.gun, held, model)
	model.Parent = parent
end

if placePath then
	local game = roblox.deserializePlace(fs.readFile(placePath))
	local workspace = game:GetService("Workspace")
	local middle = (MOUTH_A + MOUTH_B) / 2
	local along = (MOUTH_B - MOUTH_A).Unit
	local way = Vector3.new(-along.Z, 0, along.X)
	local center = middle - way * REACH_TO_MIDDLE
	local queenAt = center - way * QUEEN_BACK + Vector3.new(0, FLOOR + 0.5, 0)
	local toDoor = (middle + Vector3.new(0, FLOOR + 0.5, 0) - queenAt).Unit
	local base = math.atan2(toDoor.Z, toDoor.X)
	for index, angle in COCOON_ANGLES do
		local turn = base + math.rad(angle)
		local at = queenAt + Vector3.new(math.cos(turn) * COCOON_RADIUS, COCOON_HEIGHT - 0.5, math.sin(turn) * COCOON_RADIUS)
		local away = math.min(Vector3.new(at.X - center.X, 0, at.Z - center.Z).Magnitude / RADIUS, 1)
		cocoon(workspace, index, at, toDoor, WALL_HIGH + (DOME_HIGH - WALL_HIGH) * math.sqrt(1 - away * away) + 0.5)
	end
	fs.writeFile(out, roblox.serializePlace(game))
else
	local model = Instance.new("Model")
	model.Name = "Cocoons"
	local floor: any = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(60, 1, 40)
	floor.CFrame = CFrame.new(0, -0.5, 0)
	floor.Color = Color3.fromHex("#23242b")
	floor.Parent = model
	local wall: any = floor:Clone()
	wall.Size = Vector3.new(60, 30, 1)
	wall.CFrame = CFrame.new(0, 15, 12)
	wall.Color = Color3.fromHex("#1c1d23")
	wall.Parent = model
	for index = 1, #spec.cocoons do
		cocoon(model, index, Vector3.new((index - (#spec.cocoons + 1) / 2) * 7.5, 7, 0), Vector3.new(0, 0, -1), 22)
	end
	fs.writeFile(out, roblox.serializeModel({ model }))
end
