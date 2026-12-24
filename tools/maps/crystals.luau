-- The crystals of a map (MapCrystalsService): each a Model in the map's `Crystals` folder, `Floor<n>` or `Hung<n>`, with an
-- unseen `Anchor` where it grows out of the rock (its Y the way it grows, its Size the cluster's) and, for whoever
-- looks at the map in Studio or in a render, the crystal itself as the game builds it (meteorPieces, from the same
-- layouts and models). arenaMap takes the look off as the map is placed: a client draws its own.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3
local V = Vector3.new

local MODELS = "Assets/models/Events/MeteorCrystal/meteor_crystal.rbxm"
-- MapCrystalsController's palette, and meteorPieces' dye for a colour with no maps of its own.
local PALETTE = "Cave"
local AZURE = Color3.fromRGB(112, 138, 255)
-- A cluster at its own size (meteorPieces' MIDDLE_UP is half its height).
local SIZE = V(6, 10, 6)

local crystals = {}
crystals.SIZE = SIZE
-- How many times that one on the floor is drawn, and one hung (Data/Enemies/FloorCrystal's and HungCrystal's
-- CollisionSize are these: change them together).
crystals.FLOOR_SCALE = 1.2
crystals.HUNG_SCALE = 1.9
-- Its rock's reach round its foot, at its own size.
crystals.ROCK = 4.2

export type TSpot = { Anchor: any, Scale: number, IsHung: boolean }

local layouts = luau.load(fs.readFile("src/Global/Client/Utils/meteorLayouts.luau"), {
	debugName = "meteorLayouts",
	environment = { Vector3 = Vector3, Vector2 = roblox.Vector2, CFrame = CFrame, table = table },
})()

local function wear(folder: any, name: string, way: string, frame: any, scale: number, parent: any)
	local piece = folder:FindFirstChild(if way == "azure" then "cyan" else way):FindFirstChild(name):Clone()
	piece.Size *= scale
	piece.CFrame = frame
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	local surface = piece:FindFirstChildOfClass("SurfaceAppearance")
	if way == "azure" and surface then surface.Color = AZURE end
	piece.Parent = parent
	return piece
end

function crystals.Lay(map: any, spots: { TSpot })
	local models = roblox.deserializeModel(fs.readFile(MODELS))[1]
	local folder = Instance.new("Folder")
	folder.Name = "Crystals"
	folder.Parent = map
	local ways = layouts.PALETTES[PALETTE]
	for index, spot in spots do
		local model = Instance.new("Model")
		model.Name = `{if spot.IsHung then "Hung" else "Floor"}{index}`
		local anchor = Instance.new("Part")
		anchor.Name = "Anchor"
		anchor.Size = SIZE * spot.Scale
		anchor.CFrame = spot.Anchor
		anchor.Anchored = true
		anchor.Transparency = 1
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.CastShadow = false
		anchor.Parent = model
		model.PrimaryPart = anchor

		local layout = layouts.LAYOUTS[index % #layouts.LAYOUTS + 1]
		local scale = spot.Scale
		local function at(frame: any, name: string): any
			return spot.Anchor * (frame.Rotation + frame.Position * scale) * CFrame.new(layouts.MIDDLES[name] * scale)
		end
		wear(models, layout.Rock, ways[1], at(CFrame.new(), layout.Rock), scale, model)
		for _, prism in layout.Prisms do
			wear(models, prism.Kind, ways[prism.Colour], at(prism.Foot, prism.Kind), scale, model)
		end
		-- Its pool of cold light, from its middle (MapCrystalsController lights its own from the same place).
		local heart = Instance.new("Attachment")
		heart.Name = "Heart"
		heart.Position = V(0, SIZE.Y * scale * 0.6, 0)
		heart.Parent = anchor
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = Color3.fromRGB(70, 170, 255), 30, 0.5
		light.Parent = heart
		model.Parent = folder
	end
end

return crystals
