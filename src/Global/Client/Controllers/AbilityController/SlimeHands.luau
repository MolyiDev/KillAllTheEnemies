-- The hands a ball of slime is thrown from, for the Slime's two kinds: wound back as it grows in them (the caster's own
-- press), thrown forward as it leaves (the server's word), and where they are. A leaf the kinds share.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local slimeHat = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.slimeHat)
local Local = require(script.Parent.Local)

local SlimeHands = {}

local Tune = table.freeze({
	WIND_CHEST = 0.26,
	WIND_NOD = 0.14,
	THROW_CHEST = -0.26,
	THROW_NOD = -0.08,
	THROW_KICK = 1.8,
	-- How long the body stays thrown forward, and wound back with no throw coming.
	STANCE_SECONDS = 0.24,
	WIND_SECONDS = 0.7,
	-- Over the hand it sits on.
	OVER_HAND = 1,
	-- In first person: off the eye, to the right, down and ahead.
	NEAR = CFrame.new(0.95, -0.7, -2.6),
	NEAR_STUDS = 1.6,
})

-- The bodies whose stance is given back at an os.clock.
local backsAt: { [Model]: number } = {}

function SlimeHands.Wind(model: Model?)
	if not model then return end
	BodyPoseController.Stance(model, Tune.WIND_CHEST, 0, Tune.WIND_NOD)
	backsAt[model] = os.clock() + Tune.WIND_SECONDS
end

function SlimeHands.Throw(model: Model?)
	if not model then return end
	BodyPoseController.Stance(model, Tune.THROW_CHEST, 0, Tune.THROW_NOD)
	BodyPoseController.Kick(model, Tune.THROW_KICK)
	slimeHat.Mood(model, "Gulp")
	backsAt[model] = os.clock() + Tune.STANCE_SECONDS
end

function SlimeHands.Step()
	local now = os.clock()
	for model, at in backsAt do
		if now < at then continue end
		backsAt[model] = nil
		BodyPoseController.Stance(model, 0, 0, 0)
	end
end

-- Where a ball sits in `model`'s hand, looking at whoever watches, and whether it is seen from first person (beside the
-- eye). Nil with no body.
function SlimeHands.Of(model: Model?): (CFrame?, boolean)
	if not model or not model.Parent then return nil, false end
	local view = Workspace.CurrentCamera.CFrame
	local from = if model == Local.Character and Local.ThrowFrom then Local.ThrowFrom() else nil
	if from then return CFrame.lookAt(from, view.Position), false end
	local head = model:FindFirstChild("Head")
	if model == Local.Character and head and head:IsA("BasePart") then
		if (head.Position - view.Position).Magnitude < Tune.NEAR_STUDS then
			local at = view * Tune.NEAR
			return CFrame.lookAt(at.Position, view.Position), true
		end
	end
	local arm = model:FindFirstChild("Right Arm") or model:FindFirstChild("RightHand")
	local hand = if arm and arm:IsA("BasePart")
		then (arm.CFrame * CFrame.new(0, -arm.Size.Y / 2, 0)).Position
		else model:GetPivot().Position
	local at = hand + Vector3.yAxis * Tune.OVER_HAND
	return CFrame.lookAt(at, view.Position), false
end

return SlimeHands
