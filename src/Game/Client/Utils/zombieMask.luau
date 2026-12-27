-- The plastic zombie mask Kane wears and then holds up in the squad's photo (Scene 12, StationController/PhotoMask), built
-- on the client from its uploaded meshes and map, so no place holds it (Assets/models/Enemies/Zombie/mask).
-- The Model's PrimaryPart is `Grip`, a small unseen part under a fist: the mask hangs below it along the Grip's -Y, its
-- face looks along the Grip's -Z, and each part rides it on a weld of its own name.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")

local zombieMask = {}

-- mask.py's parts.json: each mesh, its box and that box's middle in the Grip's frame.
local MESHES: { [string]: { Mesh: string, Size: Vector3, At: Vector3 } } = table.freeze({
	Head = {
		Mesh = "rbxassetid://121738833283789",
		Size = Vector3.new(1.38684, 1.51756, 1.26111),
		At = Vector3.new(-0.00271, -1.40181, -0.14859),
	},
	Hair = {
		Mesh = "rbxassetid://81123227406438",
		Size = Vector3.new(0.41671, 1.09476, 0.50553),
		At = Vector3.new(-0.00767, -0.20351, 0.14755),
	},
})
-- Its colour map eight times up: a client cannot give a MeshPart it makes Pixelated sampling (a TextureID has none), so the
-- map's pixels are drawn eight to one and stay hard under smooth sampling.
local TEXTURE = "rbxassetid://122141407491023"

local template: Model? = nil
local isLoading = false
local hasFailed = false

local function shut(part: BasePart)
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- The Model from the ids: the meshes fetched and made parts (yields), each welded under its Grip.
local function build(): Model?
	local grip = Instance.new("Part")
	grip.Name = "Grip"
	grip.Size = Vector3.new(0.2, 0.2, 0.2)
	grip.Transparency = 1
	shut(grip)
	local model = Instance.new("Model")
	model.Name = "ZombieMask"
	grip.Parent = model
	model.PrimaryPart = grip

	for name, spec in MESHES do
		local ok, made = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(spec.Mesh), {
				RenderFidelity = Enum.RenderFidelity.Precise,
				CollisionFidelity = Enum.CollisionFidelity.Box,
			})
		end)
		if not ok or not made then
			warn(`zombieMask: no mesh for its {name} ({made})`)
			model:Destroy()
			return nil
		end
		local part = made :: MeshPart
		part.Name = name
		-- Sized once, here, before it is in the world: a MeshPart.Size write rebuilds its geometry.
		part.Size = spec.Size
		part.Color = Color3.new(1, 1, 1)
		part.Material = Enum.Material.SmoothPlastic
		part.TextureID = TEXTURE
		shut(part)
		part.CFrame = CFrame.new(spec.At)
		part.Parent = model
		local weld = Instance.new("Weld")
		weld.Name = name
		weld.Part0 = grip
		weld.Part1 = part
		weld.C0 = CFrame.new(spec.At)
		weld.Parent = grip
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, { TEXTURE })

	return model
end

-- A new mask, unparented. The first call fetches the meshes and yields (Warm does it ahead); nil if it could not be had.
function zombieMask.New(): Model?
	while isLoading do
		task.wait()
	end
	if not template and not hasFailed then
		isLoading = true
		template = build()
		hasFailed = template == nil
		isLoading = false
	end
	local source = template
	if not source then return nil end

	return source:Clone()
end

-- Fetches the meshes and the map in the background, so the first New does not wait.
function zombieMask.Warm()
	if template or isLoading or hasFailed then return end
	task.spawn(zombieMask.New)
end

return zombieMask
