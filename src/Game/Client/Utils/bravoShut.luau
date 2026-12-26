-- Bravo's four as the crystals took them (the tutorial's field, and the mission that frees them): where each comes half
-- out of theirs, and their body frozen in the move it was taken in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local Commander = require(script.Parent.Parent.Controllers.StationController.Commander)
local bravoSquad = require(script.Parent.bravoSquad)
local bravoOut = require(ReplicatedStorage.Shared.Utils.bravoOut)

local bravoShut = {}

-- How each was taken, each on their own tell (Bravo.md: the scene changes, never the person): their pose (Commander's),
-- and their gun: held, or turned in the fist (Turn), or, Mira's alone, out of her hands and caught through the next
-- crystal, past her fingers (Caught: the handle from the root). Where they hang and who they face: bravoOut.
type TShut = { Pose: string, Turn: CFrame?, Caught: CFrame? }
local SHUT: { TShut } = table.freeze({
	{ Pose = "ShutReyes", Turn = nil, Caught = nil },
	{ Pose = "ShutKane", Turn = CFrame.Angles(-0.75, 0, 0), Caught = nil },
	{ Pose = "MiraChase", Turn = nil, Caught = CFrame.new(0.2, 1.2, -4.6) * CFrame.Angles(0.22, 0.12, 0.35) },
	{ Pose = "DocCover", Turn = nil, Caught = nil },
} :: { TShut })
assert(#SHUT == #TutorialCore.BRAVO, "every trooper of Bravo needs a pose in the crystal")
-- Mira's rifle from her root, as the crystal holds it.
bravoShut.RIFLE = SHUT[3].Caught :: CFrame

-- Where each one's root is, half out of the face of their spire (bravoOut.Bodies).
bravoShut.Bodies = bravoOut.Bodies

-- `trooper` frozen in the move they were taken in: their joints written once, with nothing left in the body that writes
-- them again (its Animator taken out), so it stands still in the crystal for nothing a frame.
function bravoShut.Shut(trooper: bravoSquad.TTrooper)
	local spec = SHUT[trooper.Index]
	if not spec then return end
	local humanoid = trooper.Model:FindFirstChildOfClass("Humanoid")
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	if animator then animator:Destroy() end
	local body = Commander.New(trooper.Model, nil)
	Commander.Snap(body, (Commander.POSES :: any)[spec.Pose])
	Commander.Step(body, 1 / 60)
	local gun = trooper.Gun
	if spec.Caught then
		bravoSquad.Loose(trooper, spec.Caught)
	elseif spec.Turn and gun then
		local held = Commander.HandNow(body) * CFrame.Angles(-math.pi / 2, 0, 0)
		bravoSquad.Loose(trooper, body.Frame:ToObjectSpace(held * spec.Turn * gun.Grip:Inverse()))
	end
end

return bravoShut
