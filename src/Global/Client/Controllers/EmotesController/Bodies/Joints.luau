-- An R6 body's six joints as Acting turns them: what the clips, the aim and the hold have just left on them, each part
-- about its pivot at an avatar's own size, and what an emote writes over that. A joint's Transform alone is written
-- (performance/18), after the Animator; the joints' C0s are the body pose's (BodyPoseController, eased to rest by Acted).
local StarterPlayer = game:GetService("StarterPlayer")
local Acting = require(script.Parent.Acting)
local bodyFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.bodyFit)

local Joints = {}

local NAMES = { "RootJoint", "Neck", "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip" }
local PIVOTS, OWN = Acting.PIVOTS, Acting.OWN
-- The end of an arm, in its own space.
local HAND = Vector3.new(0, -1, 0)
-- A gun carried at the side has its muzzle at the floor ahead and turned out, never at who comes: how far out
-- (radians), how high a fist is over the floor (studs: a long gun is held flatter to stay over it), and between what
-- tilts from straight down, and from the arm.
local CARRY_OUT = 0.35
local FIST_HIGH = 2
local CARRY_LEAST, CARRY_MOST = 0.5, 1.15
local WRIST_LEAST, WRIST_MOST = -0.5, 1.3

export type TJoints = {
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Head: BasePart,
	Arm: BasePart,
	Motors: { Motor6D },
	Scale: number,
	-- Each joint's C0 and C1 this frame, and the neck's own pivot on the head (an avatar's head is not always R6's).
	C0: { CFrame },
	C1: { CFrame },
	-- The clips' own Transforms, and what was last written over them.
	Found: { CFrame },
	Written: { CFrame? },
	-- What was found on the joints this frame, each part about its pivot.
	Under: { CFrame },
	-- What was last written.
	Shown: { CFrame },
	Grip: Weld?,
	-- How the tool's own code last had the weld, and what was last written over it.
	GripFound: CFrame,
	GripWritten: CFrame?,
	-- How far a gun's muzzle is tilted from straight down as it is carried.
	Tilt: number,
	-- The turn a held tool that is no gun had in the root's frame as the arm was first taken.
	ToolTurn: CFrame?,
}

-- Nil for a body that is not a whole R6 one.
function Joints.Of(model: Model): TJoints?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root, torso = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChild("Torso")
	local head, arm = model:FindFirstChild("Head"), model:FindFirstChild("Right Arm")
	if not humanoid or not root or not torso or not head or not arm then return nil end
	if not root:IsA("BasePart") or not head:IsA("BasePart") or not arm:IsA("BasePart") then return nil end
	local motors = table.create(6)
	for index, name in NAMES do
		local motor = (if index == 1 then root else torso):FindFirstChild(name)
		if not motor or not motor:IsA("Motor6D") then return nil end
		motors[index] = motor
	end

	return {
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Head = head,
		Arm = arm,
		Motors = motors,
		Scale = bodyFit.Of(root),
		C0 = table.create(6, CFrame.identity),
		C1 = table.create(6, CFrame.identity),
		Found = table.create(6, CFrame.identity),
		Written = table.create(6),
		Under = table.create(6, CFrame.identity),
		Shown = table.create(6, CFrame.identity),
		Grip = nil,
		GripFound = CFrame.identity,
		GripWritten = nil,
		Tilt = CARRY_LEAST,
		ToolTurn = nil,
	}
end

-- The pivot on part `index` itself: R6's, but for a head of another height.
local function ownPivot(joints: TJoints, index: number): Vector3
	return if index == 2 then joints.C1[2].Position / joints.Scale else OWN[index]
end

-- Reads what is on the joints now into Under.
function Joints.Read(joints: TJoints)
	local scale = bodyFit.Of(joints.Root)
	joints.Scale = scale
	for index, motor in joints.Motors do
		local c0, c1 = motor.C0, motor.C1
		joints.C0[index], joints.C1[index] = c0, c1
		-- A joint no playing clip keys keeps the last write: that one is ours, not the clips'.
		local now, written = motor.Transform, joints.Written[index]
		if not written or not now:FuzzyEq(written, 1e-5) then joints.Found[index] = now end
		local part = bodyFit.Sized(c0 * joints.Found[index] * c1:Inverse(), 1 / scale)
		joints.Under[index] = CFrame.new(-PIVOTS[index]) * part * CFrame.new(ownPivot(joints, index))
	end
end

-- Part `index`'s frame on its Part0, at the body's own size, for its turn about its pivot.
local function partOf(joints: TJoints, index: number, turn: CFrame): CFrame
	local part = CFrame.new(PIVOTS[index]) * turn * CFrame.new(-ownPivot(joints, index))
	return bodyFit.Sized(part, joints.Scale)
end

function Joints.Write(joints: TJoints, index: number, turn: CFrame)
	joints.Shown[index] = turn
	local transform = joints.C0[index]:Inverse() * partOf(joints, index, turn) * joints.C1[index]
	joints.Written[index] = transform
	joints.Motors[index].Transform = transform
end

-- Part `index` in the world, worked out from what was last written: a joint's Transform reaches its part later.
function Joints.PartNow(joints: TJoints, index: number): CFrame
	local torso = joints.Root.CFrame * partOf(joints, 1, joints.Shown[1])
	return if index == 1 then torso else torso * partOf(joints, index, joints.Shown[index])
end

local function gripOf(joints: TJoints): Weld?
	local held = joints.Grip
	if held and held.Parent then return held end
	local found = joints.Arm:FindFirstChild("RightGrip")
	local weld = if found and found:IsA("Weld") then found else nil
	joints.Grip = weld
	joints.GripWritten, joints.ToolTurn = nil, nil
	local muzzle = if weld and weld.Part1 then weld.Part1:FindFirstChild("Muzzle") else nil
	if weld and muzzle and muzzle:IsA("Attachment") then
		local long = weld.C1:PointToObjectSpace(muzzle.Position).Magnitude / joints.Scale
		joints.Tilt = math.clamp(math.acos(math.min(FIST_HIGH / long, 1)), CARRY_LEAST, CARRY_MOST)
	end
	return weld
end

-- What the right hand holds, once its arm is written, by `share` of the way from how its own code has just held it. A gun
-- (`isGun`) is carried with its muzzle low, by an arm `pitch` forward of straight down, or with no pitch goes straight on
-- along the arm; any other tool keeps the turn it had, in the hand wherever that goes.
function Joints.Carry(joints: TJoints, share: number, isGun: boolean, pitch: number?)
	local weld = gripOf(joints)
	if not weld then return end
	local scale = joints.Scale
	-- A tool at rest writes its weld once: what is on it may still be ours.
	local now, written = weld.C0, joints.GripWritten
	if not written or not now:FuzzyEq(written, 1e-4) then joints.GripFound = now end
	local held = joints.GripFound
	local handle = held * weld.C1:Inverse()
	local hand = HAND * scale
	local wanted
	if isGun then
		local tip = if pitch then math.clamp(joints.Tilt - pitch, WRIST_LEAST, WRIST_MOST) else 0
		wanted = CFrame.new(hand)
			* CFrame.Angles(-math.pi / 2 + tip, 0, 0)
			* CFrame.Angles(0, if pitch then -CARRY_OUT else 0, 0)
	else
		local under = partOf(joints, 1, joints.Under[1]) * partOf(joints, 3, joints.Under[3])
		local turn = joints.ToolTurn or (under * handle).Rotation
		joints.ToolTurn = turn
		local arm = partOf(joints, 1, joints.Shown[1]) * partOf(joints, 3, joints.Shown[3])
		local closes = handle:PointToObjectSpace(hand)
		wanted = CFrame.new(hand) * arm.Rotation:Inverse() * turn * CFrame.new(-closes) * weld.C1
	end
	local value = held:Lerp(wanted, share)
	joints.GripWritten = value
	if not now:FuzzyEq(value, 1e-4) then weld.C0 = value end
end

-- Everything as its own owners last had it: what a clip has written over since is already theirs.
function Joints.Restore(joints: TJoints)
	for index, motor in joints.Motors do
		local written = joints.Written[index]
		if written and motor.Parent and motor.Transform:FuzzyEq(written, 1e-5) then
			motor.Transform = joints.Found[index]
		end
	end
	local weld = joints.Grip
	if weld and weld.Parent and joints.GripWritten then weld.C0 = joints.GripFound end
end

return Joints
