--!nocheck
-- What the game's own code makes of a gun's model file: builds its Tool with buildGunTool and prints the model's
-- scale, its Frame, where the muzzle sits in the Handle's space, each moving piece's Weld, and each
-- SurfaceAppearance's emissive mask, strength and ResampleMode. Run it after building a model file (Models.md
-- sections 18 and 19), from the repo root:
--   ree run --harness tools/ree/GunTool.luau --seconds 0.02 --offline \
--     --context '{"Gun":"<gun Name>","Model":"<absolute path of its .rbxm>"}' \
--     --mount ReplicatedStorage/Packages=Packages --mount ReplicatedStorage/Types=src/Global/Types \
--     --mount ReplicatedStorage/Data=src/Global/Data --mount ReplicatedStorage/GlobalShared=src/Global/Shared \
--     --mount ReplicatedStorage/Shared=src/Game/Shared --mount ReplicatedStorage/ServerUtils=src/Global/Server/Utils \
--     2>&1 | grep -o '"message":"[^"]*"'
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(Context)
	local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
	local gun = GunsCore.FromToolName(Context.Gun)
	assert(gun, "no such gun")

	-- The model where GunsCore.GetModel looks for it.
	local models = Instance.new("Folder")
	models.Name = "Models"
	models.Parent = ReplicatedStorage
	local guns = Instance.new("Folder")
	guns.Name = "Guns"
	guns.Parent = models
	local rarity = Instance.new("Folder")
	rarity.Name = gun.Rarity
	rarity.Parent = guns
	local mounted = Context.Mount("ReplicatedStorage/GunSource", Context.Model)
	local model = if mounted:IsA("Model") then mounted else mounted:FindFirstChildWhichIsA("Model", true)
	model.Name = gun.ModelName
	model.Parent = rarity

	local tool = require(ReplicatedStorage.ServerUtils.buildGunTool)(gun)
	local handle = tool.Handle
	print(`{gun.Name}: model scale {tool.Model:GetScale()}`)
	for _, item in tool.Model:GetDescendants() do
		if item:IsA("BasePart") and item.Name == "Frame" then print(`  Frame size {item.Size}`) end
	end
	print(`  muzzle in the Handle's space {handle.Muzzle.Position} (-Z is out of the barrel, +X the shooter's right)`)
	for _, child in handle:GetChildren() do
		if not child:IsA("Weld") then continue end
		local centre = handle.CFrame:PointToObjectSpace(child.Part1.Position)
		print(`  Weld {child.Name}: Part1 {child.Part1.Name}, its centre in the Handle's space {centre}`)
	end
	for _, item in tool.Model:GetDescendants() do
		if not item:IsA("SurfaceAppearance") then continue end
		local hasMask = item.EmissiveMaskContent ~= Content.none
		print(
			`  SurfaceAppearance on {item.Parent.Name}: mask {hasMask}, strength {item.EmissiveStrength}, {item.ResampleMode}`
		)
	end
end
