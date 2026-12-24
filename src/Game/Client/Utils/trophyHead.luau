-- The trophy a trooper holds up in the squad's photo (Scene 12): the normal zombie's own head cut off at the neck, held
-- by a hank of its hair (Assets/models/Enemies/Zombie/head, Models.md 127). Built on the client from its uploaded
-- mesh and map, so no place holds it; `zombie_head_local.rbxmx` there is the same Model for the offline films.
-- The Model's PrimaryPart is `Grip`, a small unseen part where a fist closes on the hank: the head hangs below it
-- along the Grip's -Y, its face looks along the Grip's -Z, and every part is unanchored, massless, out of every
-- query and welded to the Grip. A fist an R6 hand big (a stud a side) centred on the Grip clears the crown; the hank
-- runs 0.34 studs up past the Grip, inside that fist.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local trophyHead = {}

-- export.py's numbers (head.json): the mesh's box in the Grip's frame
trophyHead.SIZE = Vector3.new(1.42278, 2.66758, 1.55545)
trophyHead.CENTRE = Vector3.new(-0.03034, -0.99351, -0.14944)

-- head_ids.json: the mesh Roblox made of the uploaded Model (116706270607041), and the colour map eight times up.
-- A client cannot give a MeshPart it makes Pixelated sampling (a TextureID has none), so the map's pixels are drawn
-- eight to one and stay hard under smooth sampling.
local MESH = "rbxassetid://137764218664103"
local TEXTURE = "rbxassetid://105263726841526"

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

-- The Model from the ids: the mesh fetched and made a part (yields), welded under its Grip.
local function build(): Model?
	-- a place that holds one (an offline run with Assets' copy mounted) is used as it is
	local models = ReplicatedStorage:FindFirstChild("Models")
	local held = if models then models:FindFirstChild("TrophyHead") else nil
	if held and held:IsA("Model") and held.PrimaryPart then return held:Clone() end

	local ok, made = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(MESH), {
			RenderFidelity = Enum.RenderFidelity.Precise,
			CollisionFidelity = Enum.CollisionFidelity.Box,
		})
	end)
	if not ok or not made then
		warn(`trophyHead: no mesh ({made})`)
		return nil
	end
	local head = made :: MeshPart
	head.Name = "Head"
	-- Sized once, here, before it is in the world: a MeshPart.Size write rebuilds its geometry.
	head.Size = trophyHead.SIZE
	head.Color = Color3.new(1, 1, 1)
	head.Material = Enum.Material.SmoothPlastic
	head.TextureID = TEXTURE
	shut(head)
	pcall(ContentProvider.PreloadAsync, ContentProvider, { TEXTURE })

	local grip = Instance.new("Part")
	grip.Name = "Grip"
	grip.Size = Vector3.new(0.2, 0.2, 0.2)
	grip.Transparency = 1
	shut(grip)

	local model = Instance.new("Model")
	model.Name = "TrophyHead"
	grip.CFrame = CFrame.new()
	head.CFrame = CFrame.new(trophyHead.CENTRE)
	grip.Parent = model
	head.Parent = model
	local weld = Instance.new("Weld")
	weld.Name = "Head"
	weld.Part0 = grip
	weld.Part1 = head
	weld.C0 = CFrame.new(trophyHead.CENTRE)
	weld.Parent = grip
	model.PrimaryPart = grip

	return model
end

-- A new head, unparented. The first call fetches the mesh and yields (Warm does it ahead); nil if it could not be had.
function trophyHead.New(): Model?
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

-- Fetches the mesh and the map in the background, so the first New does not wait.
function trophyHead.Warm()
	if template or isLoading or hasFailed then return end
	task.spawn(trophyHead.New)
end

return trophyHead
