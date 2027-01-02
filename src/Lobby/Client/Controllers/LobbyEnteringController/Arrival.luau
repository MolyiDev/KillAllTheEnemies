-- One of the squad coming home on the results' stage (Stage): their avatar sat in their pod as it comes up (the pod's
-- Seat clip, its root held in the seat), out of it on the pod's GetOut clip, and from mid-stride on the ramp into the
-- stage's walk (avatarClips.WALK), along one curve onto their square facing the lens, then the stage's idle (and the
-- MVP's cheer). A body that wears a movement (a glide, the Stampede, a broom or a toad) walks in it instead, laid over
-- the idle as on a player's body: held while they sit (BodyPoseController.Hold), let go as they walk.
--
-- The walk takes over from GetOut where the body is still going, at its pace and on its foot, so getting out and the walk
-- are one move. Its root jumps there from the seat to the feet: that and the pose carried into the root's new frame are
-- written together after the Animator (HandOver, PreSimulation), or a frame is drawn with the torso four studs off.
-- A plain module: Stage keeps each body and steps it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local InertialBlend = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.inertialBlend)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)
local avatarClips = require(script.Parent.Parent.Parent.Utils.avatarClips)
local classAvatar = require(script.Parent.Parent.Parent.Utils.classAvatar)
local TData = require(ReplicatedStorage.Types.TData)

local Tune = table.freeze({
	-- GetOut stands the body at the cabin's edge and holds it there a beat before its first step (its torso under a stud a
	-- second): played this much faster through it, so getting out is one move.
	PAUSE_FROM = 0.9,
	PAUSE_TO = 1.2,
	PAUSE_RATE = 2,
	-- Into GetOut, where the walk takes over: mid-stride down the ramp, the left foot down at Step1 (1.45 s) and the right
	-- swinging through, before the clip slows to end its own walk.
	CUT = 1.68,
	STEP1 = 1.45,
	-- The stage's walk (avatarClips.WALK): its stride at 1x at this speed, its left foot's marker, and the share of it a
	-- slow walk keeps (a slower one strides shorter, over the idle).
	WALK_SPEED = avatarClips.WALK_SPEED,
	WALK_LEFT = 0,
	REACH_LOW = 0.2,
	REACH_POWER = 0.45,
	-- The walk to the square: at least GetOut's own pace, as fast as covers it in WALK_TIME, never past WALK_MOST;
	-- gathering pace at ACCEL and coming to a stand as a body does (ACCEL * STOP_SHARE).
	WALK_TIME = 2.2,
	WALK_MOST = 9,
	ACCEL = 30,
	STOP_SHARE = 0.55,
	-- How far along its way out each control point of the curve stands (a share of the whole way).
	BEND = 0.4,
	-- GetOut's pace is read over its last this-long before the walk takes over (seconds, played at 1x there); a body late
	-- for its ride sets off from the ramp at LATE_PACE.
	PACE_SPAN = 0.16,
	LATE_PACE = 5,
	-- Blends: into GetOut, out of it into the walk, into the stand, and the MVP's cheer in and out; how long after the
	-- stand the cheer starts.
	OUT_BLEND = 0.3,
	WALK_BLEND = 0.3,
	STAND_BLEND = 0.45,
	CHEER_BLEND = 0.3,
	CHEER_AFTER = 0.15,
	-- A weight or a speed is written again only once it has moved this far.
	WRITE_STEP = 0.02,
})

-- What the cabin's floor and ramp sound like, and the bay's studded plates.
local POD_FLOOR = Enum.Material.Metal
local BAY_FLOOR = Enum.Material.Plastic
-- The movements whose mount (a broom, a toad, the box's animals) is a model under the root: in the seat it would be in the
-- pod with it.
local MOUNTED = table.freeze({
	BroomRide = true,
	ToadRide = true,
	DragonRide = true,
	GhostFox = true,
	TurtleSurf = true,
	SnakeBody = true,
	MineCart = true,
} :: { [string]: boolean })

export type TStage = "Seat" | "Out" | "Hand" | "Walk" | "Stand"

export type TBody = {
	Model: Model,
	Root: BasePart,
	Joint: Motor6D,
	-- How far the root stands over the feet, at the body's own size.
	Lift: number,
	Blend: InertialBlend.TInertialBlend,
	Seat: AnimationTrack,
	Out: AnimationTrack,
	Walk: AnimationTrack,
	Idle: AnimationTrack,
	Cheer: AnimationTrack?,
	Movement: TData.TMovement?,
	Stage: TStage,
	NextStep: number,
	Steps: RBXScriptConnection?,
	-- Seconds since GetOut began, and where the torso was PACE_SPAN before the walk takes over (when), for its pace.
	Clock: number,
	PaceFrom: Vector3?,
	PaceClock: number,
	-- The walk: the curve's four points, how far along it (0 to 1), its length, the speed it goes at and wants.
	Curve: { Vector3 },
	Along: number,
	Length: number,
	Speed: number,
	Want: number,
	Facing: Vector3,
	-- What was last written to the walk and idle, so a write is made only on a change.
	Weight: number,
	Rate: number,
	StoodAt: number,
	-- How high its movement holds it over the floor now (a glide, a broom: classAvatar.HoverOf), as last written.
	Hover: number,
	-- Where the walk is headed, and where it turns to look as it arrives, set as it is handed over.
	Spot: Vector3,
	Eye: Vector3,
}

local Arrival = {}

local function load(animator: Animator, id: string, priority: Enum.AnimationPriority, isLooped: boolean): AnimationTrack
	local clip = Instance.new("Animation")
	clip.AnimationId = id
	local track = animator:LoadAnimation(clip)
	track.Priority = priority
	track.Looped = isLooped
	return track
end

-- How far `model`'s root stands over its feet: measured as it was built, standing, before anything poses it. Only the
-- body's own parts count: an accessory's handle stays where the description built it until the model is in the
-- Workspace and its weld puts it on the head.
local function liftOf(model: Model, root: BasePart): number
	local lowest = root.Position.Y
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then lowest = math.min(lowest, part.Position.Y - part.Size.Y / 2) end
	end
	return root.Position.Y - lowest
end

-- `model` (a squad member's avatar, `dress` what they wore, in the Workspace) taken for the stage, sat in its seat. Nil
-- for a body that cannot be animated.
function Arrival.Take(model: Model, dress: EquipmentCore.TDress?, isMvp: boolean): TBody?
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	local joint = if root then root:FindFirstChild("RootJoint") else nil
	if not root or not root:IsA("BasePart") or not humanoid or not animator then return nil end
	if not joint or not joint:IsA("Motor6D") then return nil end

	local lift = liftOf(model, root)
	root.Anchored = true
	humanoid.EvaluateStateMachine = false
	local movement: TData.TMovement? = if dress
		then EquipmentCore.MovementOf(EquipmentCore.DressLooks(dress)) :: TData.TMovement?
		else nil
	if movement and MOUNTED[movement] then classAvatar.Move(model, nil) end
	BodyPoseController.Hold(model, true)

	local seat = podClips.CLIPS.Seat
	local out = podClips.CLIPS.GetOut
	local walkTrack = load(animator, avatarClips.WALK, Enum.AnimationPriority.Movement, true)
	local body: TBody = {
		Model = model,
		Root = root,
		Joint = joint,
		Lift = lift,
		Blend = InertialBlend.new(InertialBlend.JointsOf(model), false),
		Seat = load(animator, seat.Id, Enum.AnimationPriority.Action, true),
		Out = load(animator, out.Id, Enum.AnimationPriority.Action, false),
		Walk = walkTrack,
		Idle = load(animator, avatarClips.IDLE, Enum.AnimationPriority.Idle, true),
		Cheer = if isMvp then load(animator, avatarClips.CHEER, Enum.AnimationPriority.Action, false) else nil,
		Movement = movement,
		Stage = "Seat",
		NextStep = 1,
		Steps = nil,
		Clock = 0,
		PaceFrom = nil,
		PaceClock = 0,
		Curve = {},
		Along = 0,
		Length = 1,
		Speed = 0,
		Want = 0,
		Facing = Vector3.zAxis,
		Weight = -1,
		Rate = -1,
		StoodAt = 0,
		Hover = 0,
		Spot = Vector3.zero,
		Eye = Vector3.zero,
	}
	body.Seat:Play(0)
	-- Each a little out of step with the others.
	body.Seat.TimePosition = (#model.Name % 7) * 0.37
	body.Steps = walkTrack:GetMarkerReachedSignal("Footstep"):Connect(function(foot: string?)
		if body.Stage == "Walk" then FootstepsController.StepOn(model, foot or "Left", BAY_FLOOR) end
	end)
	return body
end

-- Its root held in its pod's seat (`seat`: the pod's frame * podClips.SEAT_ROOT, as it is drawn now).
function Arrival.Sit(body: TBody, seat: CFrame)
	if body.Root.CFrame ~= seat then body.Root.CFrame = seat end
end

-- Out of the seat: GetOut from its start, blended from the seat's pose.
function Arrival.GetOut(body: TBody)
	if body.Stage ~= "Seat" then return end
	body.Stage = "Out"
	body.Seat:Stop(0)
	body.Blend:Start(Tune.OUT_BLEND)
	body.Out:Play(0)
	body.Blend:Run()
end

-- Where the torso is drawn (a part is a frame behind its joint's write: read the same way at both ends of the pace).
local function torsoAt(body: TBody): Vector3?
	local torso = body.Model:FindFirstChild("Torso")
	return if torso and torso:IsA("BasePart") then torso.Position else nil
end

-- GetOut's pace as the walk takes over: how fast the torso went over its last PACE_SPAN (studs a second, along the
-- floor).
local function paceOf(body: TBody): number
	local from, now = body.PaceFrom, torsoAt(body)
	local seconds = body.Clock - body.PaceClock
	if not from or not now or seconds <= 0 then return 0 end
	return ((now - from) * Vector3.new(1, 0, 1)).Magnitude / seconds
end

-- One frame of GetOut, its root in its seat: played faster through its beat at the cabin's edge, its feet heard, and
-- handed to the walk (Hand) once it is mid-stride on the ramp. True on the frame it is.
function Arrival.StepOut(body: TBody, seat: CFrame, dt: number): boolean
	Arrival.Sit(body, seat)
	body.Clock += dt
	local track = body.Out
	local at = track.TimePosition
	local rate = if at > Tune.PAUSE_FROM and at < Tune.PAUSE_TO then Tune.PAUSE_RATE else 1
	if track.Speed ~= rate then track:AdjustSpeed(rate) end
	if not body.PaceFrom and at >= Tune.CUT - Tune.PACE_SPAN then
		body.PaceFrom, body.PaceClock = torsoAt(body), body.Clock
	end

	local steps = podClips.CLIPS.GetOut.Steps
	local nextStep = steps[body.NextStep]
	while nextStep and nextStep.At <= at do
		body.NextStep += 1
		FootstepsController.StepOn(body.Model, nextStep.Foot, if nextStep.OnPod then POD_FLOOR else BAY_FLOOR)
		nextStep = steps[body.NextStep]
	end

	if at < Tune.CUT then return false end
	body.Stage = "Hand"
	return true
end

local function reachOf(speed: number): number
	return math.clamp(speed / Tune.WALK_SPEED, Tune.REACH_LOW, 1) ^ Tune.REACH_POWER
end

-- The walk's stride, pace and weight over the idle for `speed`, written on a change (a body in a movement has none).
local function stride(body: TBody, speed: number)
	if body.Movement then return end
	local reach = reachOf(speed)
	local rate = speed / Tune.WALK_SPEED / reach
	if math.abs(reach - body.Weight) >= Tune.WRITE_STEP then
		body.Weight = reach
		body.Walk:AdjustWeight(reach, 0)
	end
	if math.abs(rate - body.Rate) >= Tune.WRITE_STEP then
		body.Rate = rate
		body.Walk:AdjustSpeed(rate)
	end
end

local function curveAt(points: { Vector3 }, u: number): Vector3
	local w = 1 - u
	return points[1] * (w * w * w) + points[2] * (3 * w * w * u) + points[3] * (3 * w * u * u) + points[4] * (u * u * u)
end

local function curveWay(points: { Vector3 }, u: number): Vector3
	local w = 1 - u
	return (points[2] - points[1]) * (3 * w * w)
		+ (points[3] - points[2]) * (6 * w * u)
		+ (points[4] - points[3]) * (3 * u * u)
end

-- Starts the walk from `from` (its root's place, facing `ahead`) at `pace`, to the square at `spot` (its root's place
-- there), arriving facing `eye`: on out of the pod the way it was going and round onto the square, so it never slows to
-- turn on the spot at either end.
local function walkFrom(body: TBody, from: Vector3, ahead: Vector3, pace: number)
	local look = (body.Eye - body.Spot) * Vector3.new(1, 0, 1)
	local toEye = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
	local far = ((body.Spot - from) * Vector3.new(1, 0, 1)).Magnitude
	body.Curve = { from, from + ahead * far * Tune.BEND, body.Spot - toEye * far * Tune.BEND, body.Spot }
	local length, last = 0, from
	for index = 1, 16 do
		local point = curveAt(body.Curve, index / 16)
		length += (point - last).Magnitude
		last = point
	end
	body.Length = math.max(length, 1e-3)
	body.Along = 0
	body.Speed = pace
	body.Want = math.clamp(far / Tune.WALK_TIME, pace, Tune.WALK_MOST)
	body.Facing = ahead
	body.Stage = "Walk"
end

-- Puts the walk on: the stage's walk over the idle, at `pace` and `phase` seconds into its stride, or (a body in a
-- movement) the movement let go over the idle alone.
local function walkOn(body: TBody, pace: number, phase: number)
	body.Weight, body.Rate = -1, -1
	body.Idle:Play(0, 1, 1)
	if not body.Movement then
		body.Walk:Play(0, reachOf(pace), 1)
		body.Walk.TimePosition = phase % math.max(body.Walk.Length, 1e-3)
		stride(body, pace)
	end
	BodyPoseController.Hold(body.Model, false)
	if body.Movement and MOUNTED[body.Movement] then classAvatar.Move(body.Model, body.Movement) end
end

-- After the Animator (PreSimulation), on the frame after StepOut said so: the root out of the seat to where GetOut has
-- the feet, the pose drawn now carried into its new frame (the torso stays where it is), and the walk put on blended
-- from it. Written together, so the engine draws no frame of the pose about the wrong root.
function Arrival.HandOver(body: TBody, spot: Vector3, eye: Vector3, floorY: number)
	if body.Stage ~= "Hand" then return end
	body.Spot, body.Eye = spot, eye
	local pace = paceOf(body)
	local joint, root = body.Joint, body.Root
	local old = root.CFrame
	local torso = old * joint.C0 * joint.Transform * joint.C1:Inverse()
	local look = torso.LookVector * Vector3.new(1, 0, 1)
	local ahead = if look.Magnitude > 1e-3 then look.Unit else old.LookVector
	local feet = Vector3.new(torso.Position.X, floorY + body.Lift, torso.Position.Z)
	local moved = CFrame.lookAt(feet, feet + ahead)

	if body.Blend:IsActive() then body.Blend:Cancel() end
	joint.Transform = joint.C0:Inverse() * moved:Inverse() * old * joint.C0 * joint.Transform
	root.CFrame = moved
	body.Out:Stop(0)
	body.Blend:Start(Tune.WALK_BLEND)
	-- GetOut's left foot came down at Step1: the walk picks up as far past its own left foot.
	walkOn(body, pace, Tune.WALK_LEFT + (Tune.CUT - Tune.STEP1) * pace / Tune.WALK_SPEED / reachOf(pace))
	body.Blend:Run()
	walkFrom(body, feet, ahead, pace)
end

-- A body that came too late for its pod's ride (its avatar was slow to load): it walks out from the ramp's foot
-- (`from`, facing `ahead`).
function Arrival.WalkFrom(body: TBody, from: CFrame, spot: Vector3, eye: Vector3, floorY: number)
	body.Spot, body.Eye = spot, eye
	body.Seat:Stop(0)
	local feet = Vector3.new(from.Position.X, floorY + body.Lift, from.Position.Z)
	body.Root.CFrame = CFrame.lookAt(feet, feet + from.LookVector * Vector3.new(1, 0, 1))
	local pace = Tune.LATE_PACE
	walkOn(body, pace, 0)
	walkFrom(body, feet, body.Root.CFrame.LookVector, pace)
end

-- One frame of the walk, along its curve (PreRender: the root moves the body whole); then it stands. A movement that
-- holds the body up (a glide, a broom) lifts it as it eases in, as the dressing room's copy is (classAvatar.HoverOf).
function Arrival.StepWalk(body: TBody, dt: number, now: number)
	local hover = classAvatar.HoverOf(body.Model)
	if body.Stage == "Stand" then
		if math.abs(hover - body.Hover) > 0.005 then
			body.Hover = hover
			local at = body.Spot + Vector3.yAxis * hover
			body.Root.CFrame = CFrame.lookAt(at, at + body.Facing)
		end
		local cheer = body.Cheer
		if cheer and now - body.StoodAt >= Tune.CHEER_AFTER then
			body.Cheer = nil
			body.Blend:PlayOneShot(cheer, Tune.CHEER_BLEND)
		end
		return
	end
	if body.Stage ~= "Walk" then return end

	local left = (1 - body.Along) * body.Length
	local want = math.min(body.Want, math.sqrt(2 * Tune.ACCEL * Tune.STOP_SHARE * math.max(left - 0.04, 0)))
	body.Speed += math.clamp(want - body.Speed, -Tune.ACCEL * 2 * dt, Tune.ACCEL * dt)
	local way = curveWay(body.Curve, body.Along)
	body.Along = math.min(1, body.Along + body.Speed * dt / math.max(way.Magnitude, 1e-3))
	local at = curveAt(body.Curve, body.Along)
	local flat = curveWay(body.Curve, math.min(body.Along, 0.999)) * Vector3.new(1, 0, 1)
	if flat.Magnitude > 1e-3 then body.Facing = flat.Unit end
	local root = body.Root
	body.Hover = hover
	at += Vector3.yAxis * hover
	root.CFrame = CFrame.lookAt(at, at + body.Facing)
	root.AssemblyLinearVelocity = body.Facing * body.Speed
	stride(body, math.max(body.Speed, 0.5))

	if body.Along < 1 and left > 0.05 then return end
	root.AssemblyLinearVelocity = Vector3.zero
	body.Stage = "Stand"
	body.StoodAt = now
	body.Walk:Stop(0)
	body.Idle:AdjustWeight(1, 0)
	body.Blend:Start(Tune.STAND_BLEND)
	body.Blend:Run()
end

-- Lets the body go: its steps and its hold (the avatar itself is the controller's to destroy).
function Arrival.Release(body: TBody)
	if body.Steps then body.Steps:Disconnect() end
	body.Steps = nil
	FootstepsController.Forget(body.Model)
	BodyPoseController.Hold(body.Model, false)
end

return Arrival
