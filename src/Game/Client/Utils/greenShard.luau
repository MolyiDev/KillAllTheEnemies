-- The T-Rex's green shard (PlanTutorial.md section 3): the meteor crystal's own Shard prism (Models.md 78) in his
-- green, never a model of its own; its colour map tinted through its SurfaceAppearance's Color (a free write) and lit
-- by its glow. Unanchored and out of every query: whoever shows it welds it to a hand or places it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)

local greenShard = {}

-- The cyan folder's map takes the green best: its light tones go to the green's.
local FOLDER = "cyan"
local GLOW = 2.4

-- A shard `scale` times the meteor crystal's own, in a Model whose PrimaryPart is it.
function greenShard.New(scale: number): Model
	local model = Instance.new("Model")
	model.Name = "GreenShard"
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local crystal = if events then events:FindFirstChild("MeteorCrystal") else nil
	local folder = if crystal then crystal:FindFirstChild(FOLDER) else nil
	local source = if folder then folder:FindFirstChild("Shard") else nil
	local part: BasePart
	if source and source:IsA("BasePart") then
		part = source:Clone()
		part.Size *= scale
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		if surface then
			surface.Color = TutorialCore.GREEN
			surface.EmissiveStrength = GLOW
		end
	else
		-- Not in the place: a stand-in of its size, so a scene still shows something in the hand.
		local made = Instance.new("Part")
		made.Size = Vector3.new(1.17, 3.5, 0.91) * scale
		made.Color = TutorialCore.GREEN
		made.Material = Enum.Material.Glass
		part = made
	end
	part.Name = "Shard"
	part.Anchored = false
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	part.CastShadow = false
	part.Parent = model
	model.PrimaryPart = part
	return model
end

return greenShard
