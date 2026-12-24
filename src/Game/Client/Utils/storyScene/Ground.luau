-- The map's floor under a story scene, as it is now: a film was made on one copy of the map, and what stands on its sand
-- (a block, a crystal, a pod, a body) stands on whatever is there today.
local Workspace = game:GetService("Workspace")

local Ground = {}

-- Looked for from this far over the stage to this far under it.
local UP, DOWN = 12, 24

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
local arena: Instance? = nil

local function hitAt(stage: CFrame, x: number, z: number): RaycastResult?
	local found = Workspace:FindFirstChild("Arena")
	if not found then return nil end
	if found ~= arena then
		arena = found
		params.FilterDescendantsInstances = { found }
	end
	return Workspace:Raycast(stage * Vector3.new(x, UP, z), Vector3.new(0, -UP - DOWN, 0), params)
end

-- How far the floor at (`x`, `z`) of the stage is over the stage's own (under it: negative), and what it is; nil over
-- nothing.
function Ground.At(stage: CFrame, x: number, z: number): (number?, BasePart?)
	local hit = hitAt(stage, x, z)
	if not hit then return nil, nil end
	local part = hit.Instance
	return hit.Position.Y - stage.Position.Y, if part:IsA("BasePart") and not part:IsA("Terrain") then part else nil
end

return Ground
