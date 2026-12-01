-- The squad in the aircraft's scenes: a copy of each body standing in for it, walked along its path (HeliCore) and posed
-- by squadPose, the real body hidden on this client meanwhile. The arrival rides them in crouched, gets them up, runs
-- them off and pulls them up on the line, where they bring their hands in for the draw; the extraction runs them up the
-- ramp, turns them to it to wave and braces them for the lift.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Timeline = require(script.Parent.Timeline)
local squadPose = require(script.Parent.Parent.Parent.Utils.squadPose)
local HeliCore = require(ReplicatedStorage.Shared.Core.HeliCore)

local ARRIVAL = Timeline.ARRIVAL
local EXTRACTION = Timeline.EXTRACTION
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local Squad = {}

Squad.Tune = table.freeze({
	-- The squad runs, studs a second, each slot setting off this much after the one before.
	ARRIVAL_SPEED = 12,
	EXTRACTION_SPEED = 12,
	STAGGER = 0.3,
	-- A body turns toward where it goes at this rate.
	TURN_RATE = 12,
	-- The squad's beats, thrown into their poses (squadPose.Kick, units a second): sunk by the touchdown and the lift,
	-- straightening as each gets up, and carried on over its feet as each pulls up out of the run.
	TOUCH_DIP = 6,
	LIFT_DIP = 4,
	RISE_LEAN = -3,
	STOP_LEAN = 2.5,
	STOP_DIP = 1.5,
})
local Tune = Squad.Tune

export type TActor = {
	-- Nil in the preview, which has no players.
	Player: Player?,
	-- The real body, and whether it has taken over from the copy (the arrival's end).
	Body: Model,
	IsHandedOver: boolean,
	Puppet: Model,
	Root: BasePart,
	-- Its pose (squadPose), its joints' frames and the joints it is written to, and the beats it has had.
	Pose: squadPose.TPose,
	Rig: squadPose.TRig,
	Motors: { Motor6D },
	Done: { [string]: boolean },
	-- The walk in the landing frame (feet), each leg's length and the whole, and when it starts.
	Path: { Vector3 },
	Legs: { number },
	Total: number,
	WalkAt: number,
	Speed: number,
	Facing: Vector3,
	-- The real body's parts, kept out of this client's view while the copy stands in for it.
	Hidden: { BasePart | Decal },
	-- What reaches the real body after it was copied, put on the copy too.
	Dressing: RBXScriptConnection,
}

-- What happened this frame that every body answers.
export type TBeats = {
	-- The arrival: the touchdown, and the draw on the line.
	Touch: boolean?,
	Draw: boolean?,
	-- The extraction: the ramp sealed, and the lift.
	Sealed: boolean?,
	Lift: boolean?,
}

-- A body's joints, read off its copy: its Root, Neck, shoulders and hips, in squadPose.Transforms' order.
local JOINTS = table.freeze({
	{ "HumanoidRootPart", "RootJoint" },
	{ "Torso", "Neck" },
	{ "Torso", "Right Shoulder" },
	{ "Torso", "Left Shoulder" },
	{ "Torso", "Right Hip" },
	{ "Torso", "Left Hip" },
})

-- Puts `piece`, just added to the real body, on its copy: a body spawned a moment ago (PLAY AGAIN) gets its clothes and
-- accessories after it arrives, and a copy taken before them would stand in as a bare default body.
local function dress(puppet: Model, humanoid: Humanoid, hidden: { BasePart | Decal }, piece: Instance)
	local isLook = piece:IsA("Clothing") or piece:IsA("ShirtGraphic") or piece:IsA("BodyColors")
	if not isLook and not piece:IsA("Accessory") then return end
	local wasArchivable = piece.Archivable
	piece.Archivable = true
	local copy = piece:Clone()
	piece.Archivable = wasArchivable
	if not copy then return end

	if isLook then
		local old = puppet:FindFirstChildOfClass(piece.ClassName)
		if old then old:Destroy() end
		copy.Parent = puppet
		return
	end
	-- Its weld holds the real body's part: the Humanoid welds the copy to the puppet's own attachment instead.
	for _, part in copy:GetDescendants() do
		if part:IsA("JointInstance") or part:IsA("WeldConstraint") then part:Destroy() end
	end
	humanoid:AddAccessory(copy :: Accessory)
	for _, part in copy:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
	end
	for _, part in piece:GetDescendants() do
		if part:IsA("BasePart") or part:IsA("Decal") then table.insert(hidden, part) end
	end
end

local function frames(motor: Motor6D): squadPose.TJoint
	return { C0 = motor.C0, C1 = motor.C1 }
end

-- `puppet`, a copy of `body` (`player`'s), made the stand-in walking `path` from `walkAt` at `speed`, its timing its
-- own by `seed`; nil when it is not an R6 body (the copy is destroyed). Only its root is anchored, so its joints carry
-- the limbs and its pose moves them; nothing of it collides.
function Squad.Build(
	player: Player?,
	body: Model,
	puppet: Model,
	path: { Vector3 },
	walkAt: number,
	speed: number,
	seed: number
): TActor?
	local root = puppet:FindFirstChild("HumanoidRootPart")
	local humanoid = puppet:FindFirstChildOfClass("Humanoid")
	local motors: { Motor6D } = {}
	for i, joint in JOINTS do
		local part = puppet:FindFirstChild(joint[1])
		local motor = if part then part:FindFirstChild(joint[2]) else nil
		if motor and motor:IsA("Motor6D") then motors[i] = motor end
	end
	if not root or not root:IsA("BasePart") or not humanoid or #motors ~= #JOINTS then
		puppet:Destroy()
		return nil
	end

	for _, part in puppet:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.Anchored = part == root
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
	end
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	-- Its pose is written straight onto its joints: an Animator would put its own back on them each frame.
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then animator:Destroy() end
	puppet.Name = "HeliActor"
	puppet.Parent = Workspace
	-- Only once parented: the Humanoid turns its Torso's collision on as it enters the Workspace.
	for _, part in puppet:GetDescendants() do
		if part:IsA("BasePart") then part.CanCollide = false end
	end

	local legs = table.create(#path - 1)
	local total = 0
	for i = 1, #path - 1 do
		local length = (path[i + 1] - path[i]).Magnitude
		legs[i] = length
		total += length
	end

	local hidden = {}
	for _, part in body:GetDescendants() do
		if part:IsA("BasePart") or part:IsA("Decal") then table.insert(hidden, part) end
	end
	local dressing = body.ChildAdded:Connect(function(piece: Instance)
		dress(puppet, humanoid, hidden, piece)
	end)

	local first = path[2] or path[1]
	return {
		Player = player,
		Body = body,
		IsHandedOver = false,
		Puppet = puppet,
		Root = root,
		Pose = squadPose.new(seed),
		Rig = {
			Root = frames(motors[1]),
			Neck = frames(motors[2]),
			RightShoulder = frames(motors[3]),
			LeftShoulder = frames(motors[4]),
			RightHip = frames(motors[5]),
			LeftHip = frames(motors[6]),
		},
		Motors = motors,
		Done = {},
		Path = path,
		Legs = legs,
		Total = total,
		WalkAt = walkAt,
		Speed = speed,
		Facing = ((first - path[1]) * FLAT).Unit,
		Hidden = hidden,
		Dressing = dressing,
	}
end

-- The stand-in gone and its real body free of it.
function Squad.Destroy(actor: TActor)
	actor.Dressing:Disconnect()
	actor.Puppet:Destroy()
end

-- Every real body still stood in for kept out of this client's view, or shown again.
function Squad.Hide(actors: { TActor }, isHidden: boolean)
	local value = if isHidden then 1 else 0
	for _, actor in actors do
		if actor.IsHandedOver then continue end
		for _, part in actor.Hidden do
			if part.Parent then part.LocalTransparencyModifier = value end
		end
	end
end

-- The middle of the squad's feet in the world (`landing`'s middle with nobody).
function Squad.Middle(actors: { TActor }, landing: CFrame): Vector3
	local sum, count = Vector3.zero, 0
	for _, actor in actors do
		sum += actor.Root.Position - UP * HeliCore.ROOT_HEIGHT
		count += 1
	end
	return if count > 0 then sum / count else landing.Position
end

local function once(actor: TActor, name: string, isDue: boolean): boolean
	if not isDue or actor.Done[name] then return false end
	actor.Done[name] = true
	return true
end

-- Where the actor's feet are along its walk `walked` studs in, and the way that leg goes (both in the landing frame).
local function along(actor: TActor, walked: number): (Vector3, Vector3)
	local path = actor.Path
	local left = walked
	for i, length in actor.Legs do
		if left <= length or i == #actor.Legs then
			local u = if length > 0 then math.clamp(left / length, 0, 1) else 1
			return path[i]:Lerp(path[i + 1], u), path[i + 1] - path[i]
		end
		left -= length
	end
	return path[1], Vector3.zAxis
end

-- Steps an actor `clock` seconds into the scene, in `frame` (the landing, or the aircraft carrying it): along its path
-- at its pace, running while it goes and pulling up as it gets there, otherwise holding `target` (a squadPose pose),
-- facing `faceAt` when given, glancing round with weight `glance` and waving with weight `wave`.
local function step(
	actor: TActor,
	frame: CFrame,
	clock: number,
	dt: number,
	target: squadPose.TTarget,
	faceAt: Vector3?,
	glance: number,
	wave: number
)
	local walked = (clock - actor.WalkAt) * actor.Speed
	local feet, way
	if walked <= 0 then
		feet, way = actor.Path[1], actor.Facing
	else
		feet, way = along(actor, walked)
	end

	local isWalking = walked > 0 and walked < actor.Total
	local pose = actor.Pose
	if once(actor, "Stopped", walked >= actor.Total) then
		squadPose.Kick(pose, "Lean", Tune.STOP_LEAN)
		squadPose.Kick(pose, "Drop", Tune.STOP_DIP)
	end

	local want = if faceAt then faceAt elseif isWalking then way * FLAT else actor.Facing
	if want.Magnitude > 1e-3 then
		local k = 1 - math.exp(-Tune.TURN_RATE * dt)
		local turned = actor.Facing:Lerp(want.Unit, k)
		if turned.Magnitude > 1e-3 then actor.Facing = turned.Unit end
	end
	local rootAt = feet + UP * HeliCore.ROOT_HEIGHT
	actor.Root.CFrame = frame * CFrame.lookAt(rootAt, rootAt + actor.Facing)

	-- Up the ramp it leans in; down it, it sits back.
	local flat = (way * FLAT).Magnitude
	local incline = if isWalking and flat > 1e-3 then math.atan2(way.Y, flat) else 0
	squadPose.Step(
		pose,
		target,
		if isWalking then 1 else 0,
		if isWalking then actor.Speed else 0,
		incline,
		wave,
		glance,
		dt
	)
	local motors = actor.Motors
	local root, neck, rightShoulder, leftShoulder, rightHip, leftHip = squadPose.Transforms(pose, actor.Rig, incline)
	motors[1].Transform = root
	motors[2].Transform = neck
	motors[3].Transform = rightShoulder
	motors[4].Transform = leftShoulder
	motors[5].Transform = rightHip
	motors[6].Transform = leftHip
end

-- Slot `index` in the arrival at `clock`, carried by `frame` (the aircraft): they ride it down crouched and get up; it
-- stays on the pad while they run off, then each turns to face out as its body does (HeliCore.StandFrame), glances
-- round, and brings its hands in for the draw. True once its real body is to take over: all at once on the line, by
-- the hand back at the latest.
function Squad.Arrival(actor: TActor, index: number, clock: number, dt: number, frame: CFrame, beats: TBeats): boolean
	local pose = actor.Pose
	local getUpAt = ARRIVAL.GET_UP + (index - 1) * Tune.STAGGER * 0.5
	if once(actor, "Crouch", true) then squadPose.Set(pose, squadPose.POSES.Crouch) end
	if beats.Touch then squadPose.Kick(pose, "Drop", Tune.TOUCH_DIP) end
	if once(actor, "GetUp", clock >= getUpAt) then squadPose.Kick(pose, "Lean", Tune.RISE_LEAN) end

	local isOff = clock >= actor.WalkAt + actor.Total / actor.Speed
	local target = if clock < getUpAt
		then squadPose.POSES.Crouch
		elseif clock >= ARRIVAL.LOW then squadPose.POSES.Low
		else squadPose.POSES.Ready
	local glance = if clock < getUpAt then 0.35 elseif isOff and clock < ARRIVAL.LOW then 1 else 0
	step(actor, frame, clock, dt, target, if isOff then Vector3.zAxis else nil, glance, 0)

	return beats.Draw == true or clock >= ARRIVAL.HAND_BACK
end

-- Slot `index` in the extraction at `clock`: before the aircraft has landed they stand on the pad (`landing`) looking
-- round for it; aboard they ride with it (`carried`). Seated they turn to the ramp, wave back down it and brace for
-- the lift.
function Squad.Extraction(
	actor: TActor,
	index: number,
	clock: number,
	dt: number,
	landing: CFrame,
	carried: CFrame,
	beats: TBeats
)
	local pose = actor.Pose
	if once(actor, "Stand", true) then squadPose.Set(pose, squadPose.POSES.Ready) end
	if beats.Sealed then squadPose.Kick(pose, "Drop", Tune.TOUCH_DIP * 0.6) end
	if beats.Lift then squadPose.Kick(pose, "Drop", Tune.LIFT_DIP) end

	local waveAt = EXTRACTION.WAVE + (index - 1) * 0.12
	local isWaving = clock >= waveAt and clock < waveAt + EXTRACTION.WAVE_SECONDS
	local target = if clock >= EXTRACTION.BRACE then squadPose.POSES.Crouch else squadPose.POSES.Ready
	local glance = if clock < EXTRACTION.WALK then 1 else 0
	local frame = if clock >= EXTRACTION.WALK then carried else landing
	local faceRear = if clock >= EXTRACTION.TURN then Vector3.zAxis else nil
	step(actor, frame, clock, dt, target, faceRear, glance, if isWaving then 1 else 0)
end

return Squad
