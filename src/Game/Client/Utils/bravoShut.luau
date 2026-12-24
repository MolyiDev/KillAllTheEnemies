-- Bravo's four as the crystals took them (the tutorial's field, and the mission that frees them): where each comes half out
-- of theirs, and their body frozen in the move it was taken in.
local TutorialCore = require(game:GetService("ReplicatedStorage").Shared.Core.TutorialCore)
local Commander = require(script.Parent.Parent.Controllers.StationController.Commander)
local bravoSquad = require(script.Parent.bravoSquad)

local bravoShut = {}

local FLAT = Vector3.new(1, 0, 1)
-- The crystal grew up round them and carried them up in it: their root this far off the sand, clear of its rock.
local ROOT_UP = 5.4

-- How each was taken, each on their own tell (Bravo.md: the scene changes, never the person): their pose (Commander's),
-- who they face (one of the others, by index; nil: the way they come out), turned that much more, how much higher in the
-- crystal than the rest (Kane bent over Doc), and how far out of its face (Out: under 0, in); and their gun: held, or
-- turned in the fist (Turn), or, Mira's alone, out of her hands and caught through the next crystal, past her fingers
-- (Caught: the handle from the root).
type TShut = { Pose: string, Faces: number?, Yaw: number, Up: number, Out: number, Turn: CFrame?, Caught: CFrame? }
local SHUT: { TShut } = table.freeze({
	{ Pose = "ShutReyes", Faces = nil, Yaw = 0.35, Up = 0, Out = -1.5, Turn = nil, Caught = nil },
	{ Pose = "ShutKane", Faces = 4, Yaw = 0.35, Up = 0.6, Out = -1.9, Turn = CFrame.Angles(-0.75, 0, 0), Caught = nil },
	{
		Pose = "MiraChase",
		Faces = nil,
		Yaw = -0.68,
		Up = 0,
		Out = -1.35,
		Turn = nil,
		Caught = CFrame.new(0.2, 1.2, -4.6) * CFrame.Angles(0.22, 0.12, 0.35),
	},
	{ Pose = "DocCover", Faces = 2, Yaw = -0.6, Up = -0.7, Out = -1.45, Turn = nil, Caught = nil },
} :: { TShut })
assert(#SHUT == #TutorialCore.BRAVO, "every trooper of Bravo needs a pose in the crystal")

-- Where each one's root is, half out of the face of their spire, by number: `places` is where that is on the floor, facing
-- the way they come out (TutorialCore.BravoCaught); one who is not there may be left out.
function bravoShut.Bodies(places: { [number]: CFrame }): { [number]: CFrame }
	local bodies = {}
	for index, shut in SHUT do
		local place = places[index]
		if not place then continue end
		local other = if shut.Faces then places[shut.Faces] else nil
		local to = if other then (other.Position - place.Position) * FLAT else place.LookVector
		local at = place.Position + place.LookVector * shut.Out + Vector3.new(0, ROOT_UP + shut.Up, 0)
		bodies[index] = CFrame.lookAt(at, at + to) * CFrame.Angles(0, shut.Yaw, 0)
	end
	return bodies
end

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
