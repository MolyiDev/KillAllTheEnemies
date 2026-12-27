-- The commander in the squad's old photo (UI/SquadPrint), from any character: a copy of the avatar standing as the
-- flash caught them, for the print's picture. The tutorial works that pose out by playing the moment
-- (StationController/Photo's Figure); these are its numbers on an R6 body, for a place that has no moment to play.
-- After a change to the moment's end, Assets/cinematics/photo/photo.sh figure prints them again.
local Players = game:GetService("Players")
local copyCharacter = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.copyCharacter)

local squadFigure = {}

-- The photo's lens, the photo standing at the origin.
squadFigure.LENS = CFrame.new(1.5, 3.8, 14.5) * CFrame.Angles(0.125, 0, 0)
squadFigure.FOV = 47

-- The HumanoidRootPart, and each limb from it.
local ROOT = CFrame.new(-1.75, 3, 1.2) * CFrame.Angles(0, math.pi, 0)
local LIMBS: { [string]: CFrame } = table.freeze({
	Torso = CFrame.new(-0.05, 0.005, 0.02) * CFrame.Angles(0.0871, -0.0681, 0),
	Head = CFrame.new(-0.035, 1.49, 0.21) * CFrame.Angles(0.2186, 0.3392, -0.0326),
	["Right Arm"] = CFrame.new(1.42, 1.02, 0.075) * CFrame.Angles(2.9751, 0.066, -0.052),
	["Left Arm"] = CFrame.new(-1.702, 0.24, 0.008) * CFrame.Angles(-0.2056, -0.0652, -0.4002),
	["Right Leg"] = CFrame.new(0.601, -1.993, 0.057) * CFrame.Angles(-0.06, -0.0238, 0.0986),
	["Left Leg"] = CFrame.new(-0.53, -1.999, -0.019) * CFrame.Angles(0.02, -0.0238, -0.0295),
})

-- Adds to `placed` every part joined to one already in it, and what is joined to that: what is worn goes with its limb.
local function carryWorn(model: Model, placed: { [BasePart]: CFrame })
	local joints: { any } = {}
	for _, item in model:GetDescendants() do
		if not item:IsA("JointInstance") and not item:IsA("WeldConstraint") then continue end
		if item.Part0 and item.Part1 then table.insert(joints, item) end
	end

	local hasAdded = true
	while hasAdded do
		hasAdded = false
		for _, joint in joints do
			local a, b = joint.Part0, joint.Part1
			if placed[a] and not placed[b] then
				placed[b] = placed[a] * a.CFrame:ToObjectSpace(b.CFrame)
				hasAdded = true
			elseif placed[b] and not placed[a] then
				placed[a] = placed[b] * b.CFrame:ToObjectSpace(a.CFrame)
				hasAdded = true
			end
		end
	end
end

-- Nil for a character that cannot be copied, or is no R6 body.
function squadFigure.Of(character: Model): Model?
	local model = copyCharacter(character)
	if not model then return nil end

	local placed: { [BasePart]: CFrame } = {}
	for name, frame in LIMBS do
		local limb = model:FindFirstChild(name)
		if not limb or not limb:IsA("BasePart") then
			model:Destroy()
			return nil
		end
		placed[limb] = ROOT * frame
	end
	carryWorn(model, placed)

	for part, frame in placed do
		part.CFrame = frame
	end

	return model
end

return squadFigure
