--!nocheck
-- Films a cosmetic repainted by the game's own code (GlobalClient/Utils/lookPaint: its paint map, ColorsCore's ramps, the
-- paint wave on an EditableImage) on its uploaded meshes, turning slowly: its own colours, then each of `Sets` waved
-- on in turn. Run by tools/ree/lookpaint.sh. Context: Model (equipment_models.rbxm), Look (the model's name), Sets
-- (swatch Names, a list a slot, "" for a slot's own), Every (seconds between sets).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

return function(Context)
	local models = Instance.new("Folder")
	models.Name = "Models"
	models.Parent = ReplicatedStorage
	local mounted = Context.Mount("ReplicatedStorage/EquipmentSource", Context.Model)
	local equipment = mounted:FindFirstChild("Equipment", true) or mounted
	equipment.Name = "Equipment"
	equipment.Parent = models

	local client = ReplicatedStorage.GlobalClient
	local equipmentPieces = require(client.Utils.equipmentPieces)
	local lookPaint = require(client.Utils.lookPaint)
	local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)

	local model = equipmentPieces.Arrange(equipmentPieces.CloneModel(Context.Look))
	model.Name = "Painted"
	model.Parent = Workspace
	local parts = {}
	for _, part in model:GetDescendants() do
		if part:IsA("MeshPart") then
			table.insert(parts, part)
			part.Anchored = true
			print(`MESHPART {part:GetFullName()} {part.MeshId}`)
		end
	end
	local pivot = model:GetPivot()
	local size = model:GetExtentsSize()

	local camera = Workspace.CurrentCamera
	camera.FieldOfView = 30
	local distance = math.max(size.X, size.Y) * 2.4
	camera.CFrame = CFrame.lookAt(pivot.Position + Vector3.new(0, size.Y * 0.35, distance), pivot.Position)

	local function picksOf(names)
		local picks = {}
		for index, name in names do
			picks[index] = ColorsCore.IdOf(if name == "" then nil else name)
		end
		return picks
	end
	local live = lookPaint.Live(parts, Context.Look, picksOf({}))
	if not live then
		print("no live painting")
		return
	end

	local started = os.clock()
	local nextSet = 1
	RunService.PreRender:Connect(function()
		local elapsed = os.clock() - started
		model:PivotTo(pivot * CFrame.Angles(0, math.rad(200 + 18 * math.sin(elapsed * 0.8)), 0))
		local due = 0.5 + (nextSet - 1) * Context.Every
		local set = Context.Sets[nextSet]
		if set and elapsed >= due then
			nextSet += 1
			live:Set(picksOf(set), true)
		end
	end)
end
