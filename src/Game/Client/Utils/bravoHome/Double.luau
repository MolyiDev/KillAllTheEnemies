-- A player's own body copied for a scene to act (Acts writes its joints): the avatar whole with all it wears, its
-- moving looks moved as the body's are, empty-handed; and how high what it wears stands over its head and its
-- shoulders, for who puts an arm round it or stands before it.
local Players = game:GetService("Players")
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local copyCharacter = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.copyCharacter)
local wornLooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornLooks)

local Double = {}

local AWAY = CFrame.new(0, -600, 0)
local BODY = table.freeze({ "Head", "Torso", "Right Arm", "Left Arm", "Right Leg", "Left Leg" })

local Tune = table.freeze({
	-- An R6 torso's own shoulders over its middle, and where on one a neighbour's arm lies (across, back); what is worn
	-- there has its middle over LOW. Wings and capes stand far higher than any arm goes over: never past MOST.
	SHOULDER = 1,
	ACROSS = 1.2,
	BACK = 0.1,
	LOW = 0.6,
	MOST = 1.9,
	-- What an arm's own depth takes in of a pad beside its line.
	SPARE = 0.3,
})

export type TDouble = {
	Model: Model,
	-- How high the tallest thing on its head is over the head's middle (0: nothing), and its shoulders over the
	-- torso's.
	Tall: number,
	Shoulder: number,
	Destroy: () -> (),
}

type TJoints = { [BasePart]: { BasePart } }

local function link(joints: TJoints, from: BasePart, to: BasePart)
	local list = joints[from]
	if not list then
		list = {}
		joints[from] = list
	end
	table.insert(list, to)
end

-- What each part in `model` is joined to.
local function jointsOf(model: Model): TJoints
	local joints: TJoints = {}
	for _, item in model:GetDescendants() do
		if not item:IsA("JointInstance") and not item:IsA("WeldConstraint") then continue end
		local part0, part1 = (item :: any).Part0, (item :: any).Part1
		if not part0 or not part1 then continue end
		link(joints, part0, part1)
		link(joints, part1, part0)
	end
	return joints
end

-- The pieces that ride `limb`, through one another too, the body's own parts left out.
local function ridersOf(model: Model, joints: TJoints, limb: BasePart): { BasePart }
	local found: { BasePart } = {}
	local seen: { [BasePart]: true } = { [limb] = true }
	local root = model:FindFirstChild("HumanoidRootPart")
	if root then seen[root :: BasePart] = true end
	for _, name in BODY do
		local part = model:FindFirstChild(name)
		if part then seen[part :: BasePart] = true end
	end
	local waiting = { limb }
	while #waiting > 0 do
		local part = table.remove(waiting) :: BasePart
		for _, other in joints[part] or {} do
			if seen[other] then continue end
			seen[other] = true
			table.insert(waiting, other)
			if other.Transparency < 1 then table.insert(found, other) end
		end
	end
	return found
end

-- `part`'s middle in `frame`, and how far its box reaches each way from there along the frame's axes.
local function boxIn(frame: CFrame, part: BasePart): (Vector3, Vector3)
	local at = frame:ToObjectSpace(part.CFrame)
	local half = part.Size / 2
	local x, y, z = at.XVector * half.X, at.YVector * half.Y, at.ZVector * half.Z
	return at.Position,
		Vector3.new(
			math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
			math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
			math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
		)
end

-- How high the headgear of `model`, stood at rest with all it wears in it, is over its head's middle, and how high its
-- shoulders are over its torso's.
function Double.Measure(model: Model): (number, number)
	local head, torso, arm =
		model:FindFirstChild("Head"), model:FindFirstChild("Torso"), model:FindFirstChild("Right Arm")
	if not head or not torso or not arm then return 0, Tune.SHOULDER end
	local joints = jointsOf(model)
	local tall, shoulder = 0, Tune.SHOULDER
	local headFrame, torsoFrame = (head :: BasePart).CFrame, (torso :: BasePart).CFrame
	for _, part in ridersOf(model, joints, head :: BasePart) do
		local middle, reach = boxIn(headFrame, part)
		tall = math.max(tall, middle.Y + reach.Y)
	end
	-- A pad may be the arm's as well as the torso's.
	for _, limb in { torso :: BasePart, arm :: BasePart } do
		for _, part in ridersOf(model, joints, limb) do
			local middle, reach = boxIn(torsoFrame, part)
			local isOver = math.abs(middle.X) + reach.X > Tune.ACROSS and middle.Y > Tune.LOW
			if not isOver or math.abs(middle.Z - Tune.BACK) > reach.Z + Tune.SPARE then continue end
			shoulder = math.max(shoulder, middle.Y + reach.Y)
		end
	end
	return tall, math.min(shoulder, Tune.MOST)
end

-- The pieces of `worn` that ride `root` and nothing moves (`moved`) put on the head, or on the torso for those under
-- the neck: acted, a body leans off a root that stays upright (PodController/Riders does the same for its seat).
local function rideLimbs(model: Model, root: BasePart, worn: Instance, moved: { [BasePart]: true })
	local head, torso = model:FindFirstChild("Head") :: BasePart, model:FindFirstChild("Torso") :: BasePart
	local neck = head.Position.Y - head.Size.Y / 2
	for _, joint in worn:GetDescendants() do
		if not joint:IsA("JointInstance") or (joint.Part0 ~= root and joint.Part1 ~= root) then continue end
		local isPart0 = joint.Part0 == root
		local piece = if isPart0 then joint.Part1 else joint.Part0
		if not piece or moved[piece] then continue end
		local limb = if piece.Position.Y > neck then head else torso
		if isPart0 then
			joint.C0 = limb.CFrame:ToObjectSpace(root.CFrame * joint.C0)
			joint.Part0 = limb
		else
			joint.C1 = limb.CFrame:ToObjectSpace(root.CFrame * joint.C1)
			joint.Part1 = limb
		end
	end
end

local function loosen(holder: Instance, root: BasePart)
	for _, part in holder:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = part == root
			part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
		end
		-- Its own body may be out of sight as it is copied (first person, a scene).
		if part:IsA("BasePart") or part:IsA("Decal") then (part :: any).LocalTransparencyModifier = 0 end
	end
end

-- A copy of `character` under `parent`, out of sight; nil when it cannot be copied or is no whole R6 body.
function Double.New(character: Model, parent: Instance): TDouble?
	local model = copyCharacter(character)
	if not model then return nil end
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local isWhole = root and root:IsA("BasePart") and humanoid
	for _, name in BODY do
		isWhole = isWhole and model:FindFirstChild(name)
	end
	if not isWhole then
		model:Destroy()
		return nil
	end

	local body = root :: BasePart
	-- A joint it took onto something not its own (its gun's grip) would tie it to the real body.
	for _, joint in model:GetDescendants() do
		if not joint:IsA("JointInstance") and not joint:IsA("WeldConstraint") then continue end
		local part0, part1 = (joint :: any).Part0, (joint :: any).Part1
		if part0 and not part0:IsDescendantOf(model) or part1 and not part1:IsDescendantOf(model) then
			joint:Destroy()
		end
	end
	-- What it wears beside it, never in it, as a player's is (wornLooks).
	local found = model:FindFirstChild("Equipment")
	local worn = if found and found:IsA("Folder") then found else nil
	if worn then
		wornLooks.Set(model, worn)
		rideLimbs(model, body, worn, EquipmentWearController.StandIn(model, character, worn))
	end
	local tall, shoulder = Double.Measure(model)

	local human = humanoid :: Humanoid
	human.EvaluateStateMachine = false
	human.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	human.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	body.CFrame = AWAY
	model.Name = "BravoDouble"
	model.Parent = parent
	-- Only once parented: the Humanoid turns its Torso's collision on as it enters the Workspace.
	loosen(model, body)
	if worn then worn.Parent = wornLooks.Root() end
	return {
		Model = model,
		Tall = tall,
		Shoulder = shoulder,
		Destroy = function()
			wornLooks.Set(model, nil)
			model:Destroy()
			if worn then worn:Destroy() end
		end,
	}
end

return Double
