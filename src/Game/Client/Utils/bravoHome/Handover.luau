-- A live body taken over by a scene and given back to (bravoAllies, SeeOff): where its parts are, for the acted body's
-- last layer (Acts: TLayer) to start from and to end in.
local Handover = {}

local PARTS = table.freeze({ "Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" })

-- `model`'s torso in its root's frame and every other part in its torso's, as an acted body's parts are told.
function Handover.PoseOf(model: Model): { CFrame }?
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return nil end
	local parts = table.create(#PARTS)
	local over = root.CFrame
	for i, name in PARTS do
		local part = model:FindFirstChild(name)
		if not part or not part:IsA("BasePart") then return nil end
		parts[i] = over:ToObjectSpace(part.CFrame)
		if i == 1 then over = part.CFrame end
	end

	return parts
end

function Handover.GripOf(model: Model): Weld?
	local hand = model:FindFirstChild("Right Arm")
	local grip = if hand then hand:FindFirstChild("RightGrip") else nil
	return if grip and grip:IsA("Weld") then grip else nil
end

-- `parts` out of the pose `was`, whose torso is told in the stage's space: it stays where it was, wherever the root is
-- by now. `share`: how far out of it, 0 to 1.
function Handover.Take(body: any, parts: { CFrame }, was: { CFrame }, share: number)
	parts[1] = body.Frame:ToObjectSpace(was[1]):Lerp(parts[1], share)
	for i = 2, #PARTS do
		parts[i] = was[i]:Lerp(parts[i], share)
	end
end

-- `parts` into the pose `now`, `share` of the way.
function Handover.Give(parts: { CFrame }, now: { CFrame }, share: number)
	for i, part in now do
		parts[i] = parts[i]:Lerp(part, share)
	end
end

return Handover
