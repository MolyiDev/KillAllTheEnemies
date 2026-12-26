-- Whether a clip is on `model`'s bones or joints yet. The Animator runs after the frame a clip is started in is drawn: a
-- body shown in that same frame stands in its rest pose for it, wherever its clip would have it.
local function isPosed(model: Instance): boolean
	for _, joint in model:GetDescendants() do
		if (joint:IsA("Bone") or joint:IsA("Motor6D")) and joint.Transform ~= CFrame.identity then return true end
	end
	return false
end

return isPosed
