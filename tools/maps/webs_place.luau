-- Lays the silk of tools/maps/webs.py (its parts.json, from files) into a built map's model, to be drawn or filmed offline.
--     lune run tools/maps/webs_place.luau <map.rbxm> <parts.json> <out.rbxm> [name of the root]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Instance, Vector3, Color3, Enum = roblox.Instance, roblox.Vector3, roblox.Color3, roblox.Enum

local parts = serde.decode("json", fs.readFile(process.args[2]))
local folder = string.match(process.args[2], "^(.*)/") or "."
local roots = roblox.deserializeModel(fs.readFile(process.args[1]))
local map
for _, root in roots do
	if root:FindFirstChild("Island") then map = root end
end
assert(map, "no map in the file")
local silk = Instance.new("Folder")
silk.Name = "Silk"
silk.Parent = map
for _, piece in parts do
	local part: any = Instance.new("MeshPart")
	part.Name = piece.name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.MeshId = `file://{piece.mesh}`
	part.InitialSize = Vector3.new(piece.size[1], piece.size[2], piece.size[3])
	part.Size = part.InitialSize
	part.CFrame = roblox.CFrame.new(piece.at[1], piece.at[2], piece.at[3])
	local isBeads = string.sub(piece.name, -5) == "Beads"
	part.Color = Color3.fromHex(if isBeads then "d6d4cc" else "e6e5df")
	part.Material = if isBeads then Enum.Material.Neon else Enum.Material.SmoothPlastic
	if not isBeads then
		-- A faint light of its own: in the cave's shade plain silk is a dull violet.
		local skin: any = Instance.new("SurfaceAppearance")
		skin.ColorMap = `file://{folder}/silk.png`
		skin.EmissiveMaskContent = roblox.Content.fromUri(`file://{folder}/light.png`)
		skin.EmissiveTint = Color3.fromRGB(196, 214, 255)
		skin.EmissiveStrength = tonumber(process.args[4]) or 0.3
		skin.Parent = part
	end
	part.Parent = silk
end
fs.writeFile(process.args[3], roblox.serializeModel(roots))
