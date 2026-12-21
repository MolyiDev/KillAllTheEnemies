-- What two of Bravo's four hold in the squad's photo (scene 12, StationController/PhotoProps): Mira's phone and Doc's
-- mug (Assets/models/PhotoProps, Models.md 128). Built on the client from their uploaded meshes and maps, as trophyHead
-- is, so no place holds them. Each is one anchored part about its middle, standing on its +Y, its front (the phone's
-- screen) along its -Z, the mug's handle along its -X.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")

local squadProps = {}

-- ids.json; each map eight texels a pixel, as a TextureID has no Pixelated sampling.
local SPECS = table.freeze({
	Phone = table.freeze({
		Mesh = "rbxassetid://72816840355686",
		Texture = "rbxassetid://81577281120506",
		Size = Vector3.new(0.7, 1.2, 0.225),
	}),
	Mug = table.freeze({
		Mesh = "rbxassetid://123552383640435",
		Texture = "rbxassetid://110827543256737",
		Size = Vector3.new(0.92336, 0.75, 0.64672),
	}),
})

local templates: { [string]: BasePart } = {}
local isAsked = false
-- How many are still being fetched.
local coming = 0

local function build(name: string): BasePart?
	local spec = (SPECS :: any)[name]
	local ok, made = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(spec.Mesh), {
			RenderFidelity = Enum.RenderFidelity.Precise,
			CollisionFidelity = Enum.CollisionFidelity.Box,
		})
	end)
	if not ok or not made then
		warn(`squadProps: no {name} ({made})`)
		return nil
	end
	local part = made :: MeshPart
	part.Name = name
	-- Sized once, here, before it is in the world: a MeshPart.Size write rebuilds its geometry.
	part.Size = spec.Size
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.SmoothPlastic
	part.TextureID = spec.Texture
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	pcall(ContentProvider.PreloadAsync, ContentProvider, { spec.Texture })
	return part
end

-- Fetches both in the background, once: New hands out nothing until they are in.
function squadProps.Warm()
	if isAsked then return end
	isAsked = true
	for name in SPECS do
		coming += 1
		task.spawn(function()
			templates[name] = build(name) :: BasePart
			coming -= 1
		end)
	end
end

-- Whether both have come (or could not be had): what is still on its way is worth waiting for.
function squadProps.IsReady(): boolean
	return isAsked and coming == 0
end

-- A new "Phone" or "Mug", unparented; nil while it is not in (a hand is then empty).
function squadProps.New(name: string): BasePart?
	local template = templates[name]
	return if template then template:Clone() else nil
end

return squadProps
