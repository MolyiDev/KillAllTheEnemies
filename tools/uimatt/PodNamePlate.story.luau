-- The drop pod's name plate (dropPodRig's SurfaceGui over the door) for rur: the pod built from a stand-in model (one
-- Body part: rur has no uploaded pod), its plate's gui content drawn in a Frame of its pixel size (3.6 x 1 studs at 48
-- px a stud) over the plate's paint (Assets/models/DropPod/drop_pod.py: a dark screen in a navy rim), shown 3x. A
-- short name, a long one and a pod boarded (the slit's green):
--   ./render.sh <tree> PodNamePlate game 1200x700 1 '' <out.png>
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local dropPodRig = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.dropPodRig)

local create = vide.create

local SHOWN = 3
local PLATE = dropPodRig.NAME_PLATE * 48
local PIXEL = 6
local NAMES = {
	{ "Molyi", nil },
	{ "xXGamerPro2014Xx", nil },
	{ "Bravo_7", dropPodRig.Colors.Boarded },
}

local function standInTemplate()
	local models = ReplicatedStorage:FindFirstChild("Models") or Instance.new("Folder")
	models.Name = "Models"
	models.Parent = ReplicatedStorage
	local events = models:FindFirstChild("Events") or Instance.new("Folder")
	events.Name = "Events"
	events.Parent = models
	if events:FindFirstChild("DropPod") then return end
	local model = Instance.new("Model")
	model.Name = "DropPod"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Anchored = true
	body.Parent = model
	model.PrimaryPart = body
	model.Parent = events
end

return {
	vide = vide,
	story = function()
		standInTemplate()
		local stage = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(223, 228, 238),
		})
		for index, entry in NAMES do
			local rig = dropPodRig.New()
			if not rig then continue end
			dropPodRig.Name(rig, entry[1])
			if entry[2] then dropPodRig.Slit(rig, entry[2]) end
			local board = create("Frame")({
				Name = entry[1],
				Position = UDim2.fromOffset(40, 30 + (index - 1) * (PLATE.Y * SHOWN + 40)),
				Size = UDim2.fromOffset(PLATE.X, PLATE.Y),
				BackgroundColor3 = Color3.fromHex("#3f4a72"),
				BorderSizePixel = 0,
				create("UIScale")({ Scale = SHOWN }),
				create("Frame")({
					Name = "Screen",
					Position = UDim2.fromOffset(PIXEL, PIXEL),
					Size = UDim2.new(1, -2 * PIXEL, 1, -2 * PIXEL),
					BackgroundColor3 = Color3.fromHex("#151826"),
					BorderSizePixel = 0,
				}),
				Parent = stage,
			})
			local gui = rig.Model:FindFirstChild("Name", true) :: SurfaceGui
			for _, child in gui:GetChildren() do
				if child:IsA("GuiObject") then child.ZIndex = 3 end
				child.Parent = board
			end
		end
		return stage
	end,
}
