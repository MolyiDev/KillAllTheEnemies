-- A rest's pod being walked into: from EXTRACT until the clip has the body. The body that walks is the real one, with
-- its own walk and looks, its movement look eased off it and its gun let down on the way: this player's own is steered
-- (EmotesController's Own) along one curve from where it stands, at the speed it had, to the ramp's foot, turned in; a
-- teammate's comes as its own client walks it. Its copy (Riders) waits out of sight, on GetIn's first stride, and takes
-- over from the body's place, pose and speed as it gets there, so nothing jumps, turns or stops between the two.
-- A plain module: PodController starts and drops each walk.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Steer = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController.Steer)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local EmotesController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController)
local Own = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController.Bodies.Own)
local Riders = require(script.Parent.Riders)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)

local LocalPlayer = Players.LocalPlayer
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- Its pace over the whole way (studs a second), no shorter than LEAST seconds, so one stood at the ramp turns to
	-- it, and longer for a way that would go faster than MOST, a walk's (one that ran past the door and has to come
	-- back).
	PACE = 10,
	MOST = 16,
	LEAST = 0.5,
	-- The pace GetIn's stride has where it takes over (podClips, PodCore.GET_IN_FROM).
	STRIDE = 5.3,
	-- Taken over within this of the spot, or given up on this long after it should have been there (seconds): the copy
	-- then takes over from wherever the body is.
	NEAR = 0.45,
	GIVE_UP = 0.8,
	-- It turns onto the way it walks at most this fast (radians a second), come up to over TURN_UP seconds, and from
	-- that onto the pod's over this last share of the way.
	TURN = 8,
	TURN_UP = 0.2,
	TURN_IN = 0.35,
	-- Its keys back, it turns onto the aim as gently, until within this of it (radians).
	TURNED = 0.03,
	-- The way goes round the pod by this much more than its foot.
	ROUND = 0.6,
})

-- How many stretches of the way its fastest is looked for in.
local SAMPLES = 12

export type TWalk = {
	Rider: Riders.TRider,
	Root: BasePart,
	Humanoid: Humanoid?,
	Pod: CFrame,
	IsOwn: boolean,
	-- Seconds into it, the match's own, and the seconds the curve takes.
	T: number,
	Seconds: number,
	-- The curve: where it began and how fast, where it ends and the way the pod is entered there.
	From: Vector3,
	Speed: Vector3,
	To: Vector3,
	Way: Vector3,
	-- The way it is turned (a yaw).
	Yaw: number,
	-- (), once the copy has it.
	OnTaken: () -> (),
}

local WalkIn = {}

local walks: { [TWalk]: true } = {}
-- This player's own body turning from the pod's way back onto the aim, its keys already back: the facing last asked of
-- Steer (another that writes it has the body), the yaw it is at and the seconds since.
local turning: { Root: BasePart, Face: Vector3, Yaw: number, T: number }? = nil

local function yawOf(way: Vector3): number
	return math.atan2(-way.X, -way.Z)
end

local function faceOf(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

-- `yaw` a frame nearer to `wanted`, `t` seconds after the turn began, and how far that leaves it.
local function turned(yaw: number, wanted: number, t: number, dt: number): (number, number)
	local off = (wanted - yaw + math.pi) % (2 * math.pi) - math.pi
	local most = Tune.TURN * math.min(t / Tune.TURN_UP, 1) * dt
	local goes = math.clamp(off, -most, most)
	return yaw + goes, math.abs(off - goes)
end

-- A curve's place at `u` of the way: from its start at the speed it had to its end at the stride's.
local function placeAt(walk: TWalk, u: number): Vector3
	local u2, u3 = u * u, u * u * u
	local far = ((walk.To - walk.From) * FLAT).Magnitude
	-- One already there has no room for a run-up: it would step back for it.
	local stride = math.min(Tune.STRIDE, 1.5 * far / walk.Seconds)
	local at = walk.From * (2 * u3 - 3 * u2 + 1)
		+ walk.Speed * ((u3 - 2 * u2 + u) * walk.Seconds)
		+ walk.To * (3 * u2 - 2 * u3)
		+ walk.Way * (stride * (u3 - u2) * walk.Seconds)
	-- Round the pod's legs, from beside it.
	local out = (at - walk.Pod.Position) * FLAT
	local round = math.min(PodCore.RADIUS + Tune.ROUND, ((walk.From - walk.Pod.Position) * FLAT).Magnitude)
	if out.Magnitude < round and out.Magnitude > 0.1 and u < 1 - Tune.TURN_IN then
		at += out.Unit * (round - out.Magnitude)
	end
	return at
end

-- One frame of this player's own body along its curve, then stood at its end until the copy has it.
local function lead(walk: TWalk, dt: number)
	local humanoid = walk.Humanoid
	if not humanoid or not Own.Take(humanoid, walk.Root) then return end
	local u = math.min(walk.T / walk.Seconds, 1)
	local at = placeAt(walk, u)
	local nextU = math.min((walk.T + dt) / walk.Seconds, 1)
	local velocity = if nextU > u and dt > 0
		then (placeAt(walk, nextU) - at) / ((nextU - u) * walk.Seconds)
		else Vector3.zero
	local going = velocity * FLAT
	local face = walk.Way
	if going.Magnitude > 1 then
		local turnedIn = math.clamp((u - (1 - Tune.TURN_IN)) / Tune.TURN_IN, 0, 1)
		local blended = going.Unit:Lerp(walk.Way, turnedIn)
		if blended.Magnitude > 0.05 then face = blended.Unit end
	end
	walk.Yaw = turned(walk.Yaw, yawOf(face), walk.T, dt)
	Own.Lead(at + velocity * dt, velocity, faceOf(walk.Yaw))
end

local function ownRoot(): BasePart?
	local character = LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- The keys have this player's own body back, and it turns onto the aim.
local function giveBack()
	if not Own.IsCarried() then return end
	local root = ownRoot()
	Own.Release()
	if not root then return end
	-- The aim turns it only with a gun in its hands or the view locked over its shoulder.
	if not CameraController.IsArmed and not CameraController.IsShoulderLocked() then return end
	local yaw = yawOf(root.CFrame.LookVector)
	local face = faceOf(yaw)
	Steer.Hold(face)
	if Steer.Face == face then turning = { Root = root, Face = face, Yaw = yaw, T = 0 } end
end

local function stepTurning(dt: number)
	local turn = turning
	if not turn then return end
	if Steer.Way or Steer.Face ~= turn.Face then
		turning = nil
		return
	end
	turn.T += dt
	-- A free mouse aims off the middle of the view.
	local target = if CameraController.IsShoulderLocked() then nil else BodyPoseController.Target
	local aim = if target then target - turn.Root.Position else Workspace.CurrentCamera.CFrame.LookVector
	local yaw, left = turned(turn.Yaw, yawOf(aim), turn.T, dt)
	if left < Tune.TURNED or not turn.Root.Parent then
		turning = nil
		Steer.Hold(nil)
		return
	end
	turn.Yaw, turn.Face = yaw, faceOf(yaw)
	Steer.Hold(turn.Face)
end

local function isThere(walk: TWalk): boolean
	-- The server holds it already (its word came first): from where it was last drawn.
	if walk.Root.Anchored or walk.T >= walk.Seconds + Tune.GIVE_UP then return true end
	if walk.IsOwn and walk.T < walk.Seconds or not Riders.IsReady(walk.Rider, "GetIn") then return false end
	return walk.T >= PodCore.WALK_LEAST and PodCore.IsAtRamp(walk.Pod, walk.Root.Position, Tune.NEAR)
end

-- The copy has it from here.
function WalkIn.Take(walk: TWalk)
	walks[walk] = nil
	Riders.TakeOver(walk.Rider, PodCore.SeatRoot(walk.Pod), "GetIn", PodCore.GET_IN_FROM)
	walk.OnTaken()
end

local function step(dt: number)
	-- Those already blending first: one taking over below is measured on the next frame.
	Riders.StepBlends(dt)
	stepTurning(dt)
	for walk in walks do
		if not walk.Root.Parent then continue end
		walk.T += dt * TimeCore.TimeScale
		-- Never a held body's place: the server's word for it may be a trip old.
		if not walk.Root.Anchored then Riders.Mirror(walk.Rider, PodCore.SeatRoot(walk.Pod), dt) end
		if isThere(walk) then
			WalkIn.Take(walk)
			continue
		end
		if walk.IsOwn then lead(walk, dt) end
	end
end

-- `body` (`player`'s) starts for the pod at `pod`, its copy made ready. Nil when it has none to stand in for it.
function WalkIn.Start(player: Player, body: Model, pod: CFrame, onTaken: () -> ()): TWalk?
	-- First, and eased: the copy's own hold drops a movement look at once.
	BodyPoseController.Hold(body, true, true)
	local rider = Riders.Build(player, body, PodCore.SeatRoot(pod))
	local root = body:FindFirstChild("HumanoidRootPart")
	if not rider or not root or not root:IsA("BasePart") then
		if rider then Riders.Destroy(rider) end
		BodyPoseController.Hold(body, false)
		return nil
	end
	Riders.Ready(rider, "GetIn", PodCore.GET_IN_FROM)
	local isOwn = player == LocalPlayer
	-- An emote with somebody has the body: let go of first.
	if isOwn and Own.IsCarried() then EmotesController.Stop() end

	local to = pod * (PodCore.RAMP + Vector3.yAxis * (root.Position.Y - pod.Position.Y))
	local speed = root.AssemblyLinearVelocity * FLAT
	if speed.Magnitude > Tune.MOST then speed = speed.Unit * Tune.MOST end
	local far = ((to - root.Position) * FLAT).Magnitude
	local walk: TWalk = {
		Rider = rider,
		Root = root,
		Humanoid = body:FindFirstChildOfClass("Humanoid"),
		Pod = pod,
		IsOwn = isOwn,
		T = 0,
		Seconds = math.max(far / Tune.PACE, Tune.LEAST),
		From = root.Position,
		Speed = speed,
		To = to,
		Way = (pod.ZVector * FLAT).Unit,
		Yaw = yawOf(root.CFrame.LookVector),
		OnTaken = onTaken,
	}
	for _ = 1, 2 do
		local fastest = 0
		for index = 1, SAMPLES do
			local gone = (placeAt(walk, index / SAMPLES) - placeAt(walk, (index - 1) / SAMPLES)) * FLAT
			fastest = math.max(fastest, gone.Magnitude * SAMPLES / walk.Seconds)
		end
		walk.Seconds *= math.max(fastest / Tune.MOST, 1)
	end
	walk.Seconds = math.min(walk.Seconds, PodCore.WALK_MOST - 0.2)
	walks[walk] = true
	return walk
end

-- Called off on the way: the body is its player's again where it stands, its copy never seen.
function WalkIn.Drop(walk: TWalk)
	walks[walk] = nil
	if walk.IsOwn then giveBack() end
	Riders.Destroy(walk.Rider)
end

-- This player's own body turned to `face`, held still while its copy rides (nil: given back to the keys).
function WalkIn.Hold(face: Vector3?)
	if not face then
		giveBack()
		return
	end
	local root = ownRoot()
	if root then Own.Lead(root.Position, Vector3.zero, face) end
end

-- After the Animator and whatever else writes a joint (BodyPoseController, a held tool's arms): connections
-- fire last-connected-first, so this one is made as the module loads.
RunService.PreSimulation:Connect(frameLabel("PodWalkIn", step))

return WalkIn
