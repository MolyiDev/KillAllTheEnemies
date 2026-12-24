-- The T-Rex's green shard (PlanTutorial.md section 3): a slab of his armor, its own model (ReplicatedStorage.Models.
-- Shards.TRex, Assets/models/Shards), lit by its glow. Unanchored and out of every query: whoever shows it welds it to a
-- hand or places it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)

local greenShard = {}

-- A scale is counted against the meteor crystal's Shard prism the scenes were first timed on (3.5 studs tall): at
-- the tutorial's 1.4 the model is drawn at its own size, 8 pixels a stud (Models.md 90).
local SCALED_FROM = 3.5
-- Alight in a scene more than a dropped shard is (build_shards.luau's 0.5): it is the first crystal anything broke.
local GLOW = 1.1
-- Its scale from his armor to the pod's seat (one size all the way, a little longer than an arm), and how many studs
-- long that is.
greenShard.HELD = 0.66
greenShard.LONG = greenShard.HELD * SCALED_FROM

-- A shard `scale` times the meteor crystal's Shard prism, in a Model whose PrimaryPart is it.
function greenShard.New(scale: number): Model
	local model = Instance.new("Model")
	model.Name = "GreenShard"
	local models = ReplicatedStorage:FindFirstChild("Models")
	local shards = if models then models:FindFirstChild("Shards") else nil
	local source = if shards then shards:FindFirstChild("TRex") else nil
	local part: BasePart
	if source and source:IsA("BasePart") then
		part = source:Clone()
		-- Sized once, here, before it is in the world: a MeshPart.Size write rebuilds its geometry.
		part.Size *= scale * SCALED_FROM / part.Size.Y
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		if surface then surface.EmissiveStrength = GLOW end
	else
		-- Not in the place: a stand-in of its size, so a scene still shows something in the hand.
		local made = Instance.new("Part")
		made.Size = Vector3.new(0.78, 2.5, 0.64) * scale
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
