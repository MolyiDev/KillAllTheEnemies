-- The bone Queen's empty shell, hanging in her cave through Guard the Drill until the red Queen brings it down on the squad
-- (PlanMissions.md, "The Queen's story"): still, on its thread, with the plate that fell off it on the floor, as the
-- mission's opening leaves them and her entrance finds them. Both scenes have shells of their own that move:
-- StoryScenesController hangs this one only while none plays. Nothing collides with it, and no shot finds it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
-- Through PlayerScripts, the copy that runs (see HudController).
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)

local hungShell = {}

-- Of Models.QueenStory, each with its pivot on the stage's origin.
local PIECES = table.freeze({ "Hung", "HungPlate" })
-- Her thread in the stage's frame, from the back of her tail to where it parts in three, and where each of those is stuck to
-- the roof (Assets/cinematics/queen_story/m1_ending.py: KNOT, TIES); as thick as there, in the map's own silk's colour.
local TAIL = Vector3.new(0, 37.95, 0)
local KNOT = Vector3.new(0, 49.6, 0)
local TIES = table.freeze({ Vector3.new(-4.6, 55.3, 1.6), Vector3.new(3.4, 55.3, 3.4), Vector3.new(1.2, 55.3, -4.8) })
local THICK, TIE_THICK = 0.5, 0.32
local SILK = Color3.fromRGB(230, 229, 223)
-- Its paint is dimmed and cooled by this: in the lanterns' light, bone as the fight's burned orange, as if it were alive.
local TONE = Color3.fromRGB(98, 146, 228)

local made: Folder? = nil

local function strand(holder: Folder, from: Vector3, to: Vector3, thick: number)
	local part = Instance.new("Part")
	part.Name = "Thread"
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new((to - from).Magnitude, thick, thick)
	-- A cylinder lies along its X.
	part.CFrame = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0)
	part.Color = SILK
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = holder
end

local function build(stage: CFrame): Folder?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local story = if models then models:FindFirstChild("QueenStory") else nil
	if not story then return nil end

	local holder = Instance.new("Folder")
	holder.Name = "HungShell"
	for _, name in PIECES do
		local model = story:FindFirstChild(name)
		if not model or not model:IsA("PVInstance") then continue end
		local piece = model:Clone()
		piece:PivotTo(stage)
		piece.Parent = holder
	end
	strand(holder, stage * TAIL, stage * KNOT, THICK)
	for _, tie in TIES do
		strand(holder, stage * KNOT, stage * tie, TIE_THICK)
	end

	local hasShadow = GraphicsQualityController.Tier() >= GraphicsQualityController.HIGH
	for _, part in holder:GetDescendants() do
		if part:IsA("SurfaceAppearance") then part.Color = TONE end
		if not part:IsA("BasePart") then continue end
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = hasShadow and part.Name ~= "Thread"
	end
	return holder
end

-- Hangs it with the scenes' stage at `stage`, or takes it down (nil). Asked again with nothing changed, it does nothing.
function hungShell.Hang(stage: CFrame?)
	local holder = made
	if not stage then
		made = nil
		if holder then holder:Destroy() end
		return
	end
	if holder then return end
	holder = build(stage)
	made = holder
	if holder then holder.Parent = Workspace end
end

return hungShell
