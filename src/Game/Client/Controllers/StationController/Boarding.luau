-- The commander into the one pod: the run to it (the player's own body run for them, no prompt: AbilityController's
-- Steer), the copy that takes over mid stride a few strides out and gets in, and scene 11's shots. Nothing slides (the
-- user's, 2026-12-21): every step is as long as the body goes. The shots are planned over the ground the pod landed on
-- before they are flown (Eyes).
-- A plain module: StationController steps the run and Escape the rest.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Clips = require(script.Parent.Clips)
local Commander = require(script.Parent.Commander)
local Curve = require(script.Parent.Curve)
local Eyes = require(script.Parent.Eyes)
local Overlay = require(script.Parent.Overlay)
local dropPodShow = require(script.Parent.Parent.Parent.Utils.dropPodShow)
local fossilHeap = require(script.Parent.Parent.Parent.Utils.fossilHeap)
-- Through PlayerScripts, the copies that run.
local Steer = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController.Steer)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)

local ease, span = Curve.Ease, Curve.Span

local Boarding = {}

-- Seconds of the escape (its clock starts as the copy takes over): the last strides end on the ramp and getting in goes
-- on from the step it starts in (IN_FROM of its clip: already walking, never a still frame between the two), sat; the
-- door shut as the hands close on the grips, out over the crowd at the dome, down low for its lift-off, its fire.
local IN_FROM = 0.35
local GET_IN = 1.4
local SAT = GET_IN + podClips.CLIPS.GetIn.Seconds - IN_FROM
Boarding.T = table.freeze({
	GET_IN = GET_IN,
	SAT = SAT,
	SHUT = SAT - 0.15,
	DOME = SAT + 0.3,
	LIFT = SAT + 1.35,
	BLAST = SAT + 1.7,
})
local T = Boarding.T

local Tune = table.freeze({
	-- Taken over as the pod comes down: the body slows to a stand over SLOW, turned to it at TURN_RATE; it braces in the
	-- blast (BodyPoseController.Stance: chest back, down on its legs, head down) from BRACE before the landing until it
	-- goes, GO_AFTER after it.
	SLOW = 0.4,
	TURN_RATE = 11,
	BRACE = table.freeze({ Lead = 0.05, Chest = 0.2, Drop = 0.4, Nod = -0.2 }),
	GO_AFTER = 0.38,
	-- The run at the body's own pace, slowed to a walk (WALK_IN of it) over its last SLOW_IN studs, to HAND_OUT before
	-- the ramp's foot where the copy takes over (there within REACH);
	-- given up on after RUN_MOST seconds of it, or no nearer for STUCK: the copy is then cut to at the door. A stand this
	-- far off the door or nearer takes over where it is.
	RUN_PACE = 1,
	POINT_REACH = 2.5,
	REACH = 0.7,
	HAND_OUT = 7.4,
	SLOW_IN = 5,
	WALK_IN = 0.34,
	RUN_MOST = 4.5,
	STUCK = 0.8,
	CUT_PAST = 16,
	-- With something in the way: the cut comes this long after the landing, its door down by then; the way is looked at
	-- this high and this far to either side.
	CUT_AFTER = 0.95,
	RUN_FAR = 42,
	WAY_HIGH = table.freeze({ -1.2, 1 }),
	WAY_WIDE = 1.3,
	-- The camera behind them: back, over and to the side, looking past them at the pod, up at it while it is in the air;
	-- swung there from the player's own view (whatever it was) by springs this quick, what was left of that view let go
	-- over REST. Its field of view. The letterbox slides in over BARS_IN.
	BACK = 10.5,
	NEAREST = 1.6,
	-- Nearer than this for something behind them, it goes a little higher and comes in, no nearer than TIGHT_NEAREST: the
	-- player's own view is about as high as UP, and one lifted well over it read as a camera gone wrong (the user's,
	-- 2026-12-21). Only with his remains still round it there does it go over them (OVER).
	TIGHT = 8,
	TIGHT_NEAREST = 5.5,
	RISE = 2.2,
	OVER = 5.5,
	UP = 3.4,
	SIDE = 3.6,
	SWING = 6.5,
	REST = 0.75,
	REST_MOST = 34,
	FOV = 60,
	-- While it falls the lens is lower and wider and tips up no further than PITCH_MOST, so the body stays under it.
	SKY_UP = 2.2,
	SKY_FOV = 68,
	PITCH_MOST = math.rad(19),
	FOV_RATE = 5,
	LOOK_UP = 4.2,
	SKY_SHARE = 0.42,
	SKY_MOST = 40,
	BARS_IN = 0.5,
	-- The copy takes the live body's pose and lets go of it over this long.
	MATCH = 0.28,
	-- The pace the last strides end at, and how far out a copy cut to starts.
	WALK = 5.2,
	CUT_OUT = 7,
})
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- The run: its pod, the way there, its own clock, the seconds on it the pod lands at and where that is drawn now; the
-- letterbox it slides in (the scene keeps it); the camera as it is drawn; the copy made ready; whether the copy is to
-- take over, and whether it is cut to instead.
export type TRun = {
	Pod: CFrame,
	LandsAt: number,
	Where: () -> Vector3,
	Points: { Vector3 },
	Index: number,
	Clock: number,
	Speed: Vector3,
	Overlay: Overlay.TOverlay,
	Bars: number,
	Character: Model,
	Ready: TRider?,
	-- The ground its shots are seen on, and the same without his remains: gone over, never brought in before.
	Eyes: Eyes.TWorld,
	Walls: Eyes.TWorld,
	Doorway: TDoorway,
	-- Where the lens rides behind them all the way (RunView).
	View: TRunView,
	-- The view: its heading and pitch with their speeds, what is left of the player's own, how far the eye is brought in.
	Yaw: number,
	YawSpeed: number,
	Pitch: number,
	PitchSpeed: number,
	Rest: CFrame?,
	Near: number,
	-- The same for his remains behind them, eased (nil before its first frame).
	Tight: number?,
	Rise: number,
	Pivot: Vector3?,
	Fov: number,
	Frame: CFrame,
	-- How fast the eye goes, for the scene to take it over moving.
	EyeSpeed: Vector3,
	-- The live legs, left then right: how far each swings and how fast it goes (readLegs).
	LegParts: { BasePart },
	Legs: { number },
	LegSpeeds: { number },
	IsBraced: boolean,
	HasLanded: boolean,
	BestLeft: number,
	StuckFor: number,
	IsIn: boolean,
	IsCut: boolean,
	-- Whether something stands in the way to the door (a place with no room for a straight run to it).
	IsWalled: boolean,
}

-- The copy that gets in: its body, and its last strides (from where it took over, going how, to the ramp).
export type TRider = {
	Model: Model,
	Body: Commander.TBody,
	From: Vector3,
	Speed: Vector3,
	Yaw: number,
	Turn: number,
	To: Vector3,
	Way: Vector3,
	IsSeated: boolean,
}

-- Where the lens rides behind them on the run: this much of SIDE off the door shot's side, this much of RISE higher.
type TRunView = { Side: number, Rise: number }

-- Scene 11's three moves, planned: the first two, on one side of the door, and the lift-off's.
type TDoorway = { Door: Eyes.TPlan, Dome: Eyes.TPlan }
export type TShots = { Pod: CFrame, Door: Eyes.TPlan, Dome: Eyes.TPlan, Lift: Eyes.TPlan }

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function yawOf(way: Vector3): number
	return math.atan2(-way.X, -way.Z)
end

-- ============================== The shots

-- The box of the T-Rex's remains with their Bone part at `bone`: no ray meets them, and his skull stood before the lens
-- for the whole lift-off.
function Boarding.HeapBox(bone: CFrame): Eyes.TBox
	local size = BossesCore.HEAP_SIZE
	return {
		Frame = bone * CFrame.new(0, size.Y / 2 - math.abs(BossesCore.HEAP_ROOT.Y), 0),
		Size = size + Vector3.new(1, 1, 1),
	}
end

-- The ground the scene is seen on, his remains on it.
function Boarding.Ground(): Eyes.TWorld
	local bone = fossilHeap.Laid()
	return Eyes.On(nil, nil, nil, if bone then { Boarding.HeapBox(bone) } else nil)
end

-- In after them from behind to just before the door, inside the dome, as they climb in, turn and sit facing it.
local function doorShot(pod: CFrame): Eyes.TShot
	return function(u: number, side: number): (Vector3, Vector3)
		local eye = pod * Vector3.new(side * (4.6 + 0.6 * u), 5.9 - 1.3 * u, -25.5 + 14 * u)
		return eye, pod.Position + UP * (3.7 + 0.5 * u)
	end
end

-- Round it and up over the crowd clawing at its dome, from where the door's move ended.
local function domeShot(pod: CFrame): Eyes.TShot
	return function(u: number, side: number): (Vector3, Vector3)
		local angle = side * (0.424 - 1 * u)
		local reach = 12.62 + 17 * u
		local eye = pod * Vector3.new(math.sin(angle) * reach, 4.6 + 10.4 * u, -math.cos(angle) * reach)
		return eye, pod.Position + UP * (4.2 - 1.2 * u)
	end
end

-- The lift-off's one move, by seconds from its fire (T.BLAST): low on the floor off its side for the fire catching, left
-- behind for a moment as it goes, then carried up after it, round toward its door and past it, so it stands big in the
-- frame with its rider seen and the dig falls away under it (the climb's own way of seeing it); at the last the lens
-- slows, and it goes by and out of the top on its fire, which is the cut.
-- How far out from the pod's middle (Out) and up from the floor it stood on (Up); how much of its turn round from the
-- door is left (Round); what it looks at, over the pod's own floor (Look); its field of view.
local LIFT = table.freeze({
	Out = table.freeze({ { -0.35, 27 }, { 0.2, 25.5 }, { 0.9, 21 }, { 1.5, 18.5 }, { 2.2, 17.5 }, { 3.04, 16 } }) :: Curve.TKeys,
	Up = table.freeze({
		{ -0.35, 1.9 },
		{ 0.4, 1.9 },
		{ 0.8, 2.6 },
		{ 1.1, 6 },
		{ 1.5, 19 },
		{ 1.9, 49 },
		{ 2.3, 88 },
		{ 2.7, 129 },
		{ 3.04, 157 },
	}) :: Curve.TKeys,
	Round = table.freeze({ { -0.35, 1 }, { 0.6, 0.96 }, { 1.5, 0.7 }, { 2.3, 0.45 }, { 3.04, 0.4 } }) :: Curve.TKeys,
	Look = table.freeze({ { -0.35, 5 }, { 0.8, 6 }, { 1.5, 5.5 }, { 2, 4.2 }, { 2.4, 3 }, { 2.7, 1 }, { 3.04, -11 } }) :: Curve.TKeys,
	Fov = table.freeze({ { -0.35, 60 }, { 0.3, 62 }, { 1.3, 72 }, { 2.2, 68 }, { 3.04, 72 } }) :: Curve.TKeys,
})
-- Its first and last seconds (the cut to space: Escape's T.CUT_SPACE).
local LIFT_FROM, LIFT_TO = T.LIFT - T.BLAST, 3.04

-- How high the pod is `age` seconds from its fire (dropPodShow's lift-off).
local function climbedAt(age: number): number
	local climb = math.max(age - dropPodShow.Tune.LIFT_DELAY, 0)
	return 0.5 * dropPodShow.Tune.LIFT_ACCEL * climb * climb
end

-- `side`: the radians round from its door it starts at.
local function liftShot(pod: CFrame): Eyes.TShot
	return function(u: number, side: number): (Vector3, Vector3)
		local age = LIFT_FROM + (LIFT_TO - LIFT_FROM) * u
		local round = side * Curve.At(LIFT.Round, age)
		local out = Curve.At(LIFT.Out, age)
		local eye = pod * Vector3.new(math.sin(round) * out, Curve.At(LIFT.Up, age), -math.cos(round) * out)
		return eye, pod.Position + UP * (climbedAt(age) + Curve.At(LIFT.Look, age))
	end
end
-- Off to one side of them, or nearly behind them where both sides are taken.
local SIDES = table.freeze({ 1, -1, 0.4, -0.4 })
-- What the door's move is of: the doorway's corners and where they walk in.
local function doorPoints(pod: CFrame): { Vector3 }
	return {
		pod * Vector3.new(2.4, 1.6, -4.4),
		pod * Vector3.new(-2.4, 1.6, -4.4),
		pod * Vector3.new(2.4, 6.6, -4.4),
		pod * Vector3.new(-2.4, 6.6, -4.4),
		pod * Vector3.new(0, 3, -9),
	}
end
-- The lift-off's, round from its door: each tried first on the side across it from the sun, so the low sun is behind it.
local LIFT_SIDES = table.freeze({ 0.68, 1.15, 0.3, 1.7, 2.4, math.pi })
local function liftSides(pod: CFrame): { number }
	local way = if pod:VectorToObjectSpace(Lighting:GetSunDirection()).X > 0 then -1 else 1
	local sides = {}
	for _, side in LIFT_SIDES do
		table.insert(sides, side * way)
		table.insert(sides, -side * way)
	end
	return sides
end

-- The door's move and the dome's, which goes on from it on its side (it never jumps across), on the side with the least
-- in the way of both.
local function planDoorway(on: Eyes.TWorld, pod: CFrame): TDoorway
	local best: TDoorway? = nil
	local bestCost = math.huge
	for _, side in SIDES do
		local door = Eyes.Plan(on, doorShot(pod), { side }, doorPoints(pod))
		local dome = Eyes.Plan(on, domeShot(pod), { side })
		local cost = door.Cost + dome.Cost
		if cost < bestCost - 1e-3 then
			best, bestCost = { Door = door, Dome = dome }, cost
		end
		if cost < 0.5 then break end
	end
	return best :: TDoorway
end

-- Scene 11's moves on the ground round `pod`; `doorway`, the first two already planned (the run's).
function Boarding.Shots(on: Eyes.TWorld, pod: CFrame, doorway: TDoorway?): TShots
	local first = doorway or planDoorway(on, pod)
	return {
		Pod = pod,
		Door = first.Door,
		Dome = first.Dome,
		Lift = Eyes.Plan(on, liftShot(pod), liftSides(pod)),
	}
end

-- Scene 11's camera at `t`: its eye, what it looks at, its field of view.
function Boarding.View(shots: TShots, t: number): (Vector3, Vector3, number)
	local pod = shots.Pod
	if t < T.DOME then
		-- Quick in through the dome's wall, slow once inside: its lines never cross them for long.
		local u = 1 - (1 - math.clamp(t / T.DOME, 0, 1)) ^ 3.6
		local eye, look = Eyes.At(shots.Door, doorShot(pod), u)
		return eye, look, 58 - 4 * u
	end
	if t < T.LIFT then
		local u = ease(span(t, T.DOME, T.LIFT))
		local eye, look = Eyes.At(shots.Dome, domeShot(pod), u)
		-- The first of it blended from the door's end, whose corrections were its own.
		local from = Eyes.At(shots.Door, doorShot(pod), 1)
		return from:Lerp(eye, ease(span(t, T.DOME, T.DOME + 0.8))), look, 54 + 4 * u
	end
	local eye, look = Eyes.At(shots.Lift, liftShot(pod), span(t, T.LIFT, T.BLAST + LIFT_TO))
	return eye, look, Curve.At(LIFT.Fov, t - T.BLAST)
end

-- The run's lens behind a body at `pivot` headed `yaw`, `up` over it, on `side` (the door shot's).
local function runEye(view: TRunView, side: number, pivot: Vector3, yaw: number, up: number): Vector3
	return pivot + CFrame.Angles(0, yaw, 0) * Vector3.new(-side * view.Side * Tune.SIDE, up, Tune.BACK)
end

-- Where it can ride, as it was laid out first; no higher, or the runner is under the frame.
local RUN_VIEWS: { TRunView } = table.freeze({
	{ Side = 1, Rise = 0 },
	{ Side = 1, Rise = 0.3 },
	{ Side = 0.2, Rise = 0.3 },
	{ Side = 1, Rise = 0.5 },
	{ Side = 0.2, Rise = 0.5 },
	{ Side = -1, Rise = 0 },
	{ Side = -1, Rise = 0.3 },
	{ Side = -1, Rise = 0.5 },
})
-- What the one after counts against it, and the moments of the way they are tried on.
local RUN_VIEW_COST = 0.7
local RUN_SAMPLES = 6

-- Whether his remains or a rock stand where a lens at `eye` would be, right behind them (TIGHT).
local function isTight(on: Eyes.TWorld, eye: Vector3, pivot: Vector3): boolean
	return Eyes.IsIn(on, eye) or (Eyes.Clear(on, eye, pivot + UP, Tune.NEAREST) - pivot).Magnitude < Tune.TIGHT
end

-- The one of them with the least in its way from `from` (their root) through `points` to the door of `pod`: a crystal
-- beside the way filled half the frame as they ran by it (2026-12-21). `walls`: `on` without his remains.
function Boarding.RunView(
	on: Eyes.TWorld,
	walls: Eyes.TWorld,
	pod: CFrame,
	side: number,
	from: Vector3,
	points: { Vector3 }
): TRunView
	local best, bestCost = RUN_VIEWS[1], math.huge
	local look = pod.Position + UP * Tune.LOOK_UP
	for i, view in RUN_VIEWS do
		local cost = (i - 1) * RUN_VIEW_COST
		local was = from
		for _, point in points do
			local to = Vector3.new(point.X, pod.Y + PodCore.ROOT_HEIGHT, point.Z)
			for step = if was == from then 0 else 1, RUN_SAMPLES do
				local pivot = was:Lerp(to, step / RUN_SAMPLES) + UP * 0.5
				local toPod = (pod.Position - pivot) * FLAT
				local yaw = yawOf(if toPod.Magnitude > 1 then toPod else -pod.LookVector)
				local eye = runEye(view, side, pivot, yaw, Tune.UP)
				eye += UP * Tune.RISE * (if isTight(on, eye, pivot) then 1 else view.Rise)
				local clear = Eyes.Clear(walls, eye, pivot + UP, Tune.NEAREST)
				cost += (clear - eye).Magnitude + Eyes.Crowd(walls, clear, look)
			end
			was = to
		end
		if cost < bestCost then
			best, bestCost = view, cost
		end
		if cost < RUN_VIEW_COST * i then break end
	end
	return best
end

-- ============================== The copy

-- `character` copied to get in, not drawn yet. Nil when it cannot be.
function Boarding.Rider(character: Model): TRider?
	local copy = Commander.Copy(character)
	if not copy then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local clips = if models then models:FindFirstChild("StationClips") else nil
	local body = Commander.New(copy, if clips then Clips.From(clips) else nil)
	return {
		Model = copy,
		Body = body,
		From = Vector3.zero,
		Speed = Vector3.zero,
		Yaw = 0,
		Turn = 0,
		To = Vector3.zero,
		Way = Vector3.zAxis,
		IsSeated = false,
	}
end

-- The copy kept on the live body, unseen, from the landing on: there, in its pose, when it is to take over.
local function shadow(run: TRun, root: BasePart)
	local rider = run.Ready
	if not rider then return end
	local body = rider.Body
	if not rider.Model.Parent then
		Commander.Anchor(body, PodCore.SeatRoot(run.Pod))
		rider.Model.Parent = Workspace
		-- Only once parented: the Humanoid turns its body's collision on as it comes in, and the copy threw the live body
		-- it stands in fifteen studs up.
		for _, part in rider.Model:GetDescendants() do
			if part:IsA("BasePart") then part.CanCollide = false end
		end
	end
	-- Asked every frame: what is on it is met as it joins.
	hiddenBodies.Hide(rider.Model)
	Commander.Place(body, CFrame.new(root.Position) * CFrame.Angles(0, yawOf(root.CFrame.LookVector), 0))
	Commander.Mirror(body, run.Character)
end

-- The copy drawn from now on, its last strides to the pod at `pod`: from the live body in `run`, in its pose and at its
-- speed, or (none, or one that never got there) already walking a few studs out.
function Boarding.TakeOver(rider: TRider, pod: CFrame, run: TRun?)
	local body = rider.Body
	local seat = PodCore.SeatRoot(pod)
	local start = Commander.ClipStart(body, "GetIn", IN_FROM, seat)
	local way = (start.LookVector * FLAT).Unit
	rider.To = Vector3.new(start.X, pod.Y + PodCore.ROOT_HEIGHT, start.Z)
	rider.Way = way
	local character = if run and not run.IsCut then run.Character else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	Commander.Snap(body, Commander.POSES.Stand)
	body.Style = "Board"
	-- The root waits on the seat from here, the walk carried in the torso's joint, so nothing moves at the clip.
	Commander.Anchor(body, seat)
	if run and character and root and root:IsA("BasePart") then
		rider.From = root.Position
		rider.Speed = root.AssemblyLinearVelocity * FLAT
		rider.Yaw = yawOf(root.CFrame.LookVector)
		Commander.Place(body, CFrame.new(rider.From) * CFrame.Angles(0, rider.Yaw, 0))
		Commander.Match(body, character, Tune.MATCH, run.LegSpeeds, rider.Speed.Magnitude)
	else
		rider.From = rider.To - way * Tune.CUT_OUT
		rider.Speed = way * Tune.WALK
		rider.Yaw = yawOf(way)
		Commander.Place(body, CFrame.new(rider.From) * CFrame.Angles(0, rider.Yaw, 0))
		body.Gait = 1
	end
	rider.Turn = wrap(yawOf(way) - rider.Yaw)
	-- The left foot on its way down as the clip has it (its first step lands 0.14 s in, at a cycle of 1.1).
	Commander.StepTo(body, ((rider.To - rider.From) * FLAT).Magnitude, 0.87)
	body.WasAt = rider.From
	body.OnStep = function(foot: string)
		FootstepsController.StepOn(rider.Model, foot, if rider.IsSeated then Enum.Material.Metal else nil)
	end
	rider.Model.Parent = Workspace
	hiddenBodies.Show(rider.Model)
end

-- The copy at `t` of the escape, its pod drawn at `pod`: its last strides, then in and sat, riding it.
function Boarding.StepRider(rider: TRider, t: number, pod: CFrame)
	local body = rider.Body
	if t < T.GET_IN then
		-- One curve from where it took over at the speed it had to the ramp at a walk's.
		local u = t / T.GET_IN
		local u2, u3 = u * u, u * u * u
		local at = rider.From * (2 * u3 - 3 * u2 + 1)
			+ rider.Speed * ((u3 - 2 * u2 + u) * T.GET_IN)
			+ rider.To * (3 * u2 - 2 * u3)
			+ rider.Way * (Tune.WALK * (u3 - u2) * T.GET_IN)
		body.Frame = CFrame.new(at) * CFrame.Angles(0, rider.Yaw + rider.Turn * ease(u / 0.6), 0)
		return
	end
	if not rider.IsSeated then
		rider.IsSeated = true
		-- The root is on the seat already (Anchor): nothing jumps.
		Commander.Place(body, PodCore.SeatRoot(pod))
		Commander.Anchor(body, nil)
		Commander.Clip(body, "GetIn", 1, IN_FROM, 0.3)
		return
	end
	Commander.Place(body, PodCore.SeatRoot(pod))
end

function Boarding.DropRider(rider: TRider)
	hiddenBodies.Show(rider.Model)
	FootstepsController.Forget(rider.Model)
	rider.Model:Destroy()
end

-- ============================== The lift-off's fire

-- What burns out of its bells as it climbs, over the blaze every pod lifts off on (dropPodShow's): the climb's own long
-- tail (scene 12's), so the two are one fire across the cut. It goes with the pod's rig.
local FIRE = table.freeze({ Jet = 60, JetShade = 24, Tail = 80, TailShade = 34 })

function Boarding.Fire(rig: dropPodRig.TRig)
	local bells = Instance.new("Attachment")
	bells.Name = "LiftFire"
	bells.Position = dropPodRig.Points.Bell
	bells.Parent = rig.Heart
	local function emitter(name: string): ParticleEmitter
		local made = Instance.new("ParticleEmitter")
		made.Name = name
		made.Texture = houseFire.Sprites.BLOCK
		voxels.Dress(made)
		made.LightInfluence = 0
		made.Rate = math.round((FIRE :: any)[name] * fxBudget.Scale())
		made.Rotation = NumberRange.new(0)
		made.Parent = bells
		return made
	end
	local jet: houseFire.TFire = {
		Size = 3.2,
		Life = NumberRange.new(0.12, 0.2),
		Speed = NumberRange.new(26, 42),
		Spread = 14,
		Direction = Enum.NormalId.Bottom,
		Rise = 0,
		Drag = 2,
	}
	local tail: houseFire.TFire = {
		Size = 3.8,
		Life = NumberRange.new(0.4, 0.7),
		Speed = NumberRange.new(20, 44),
		Spread = 8,
		Direction = Enum.NormalId.Bottom,
		Rise = 0,
		Drag = 1.5,
		Colors = houseFire.LATE_RAMP,
	}
	houseFire.Tongue(emitter("Jet"), jet).LockedToPart = true
	houseFire.Shade(emitter("JetShade"), jet).LockedToPart = true
	houseFire.Tongue(emitter("Tail"), tail)
	houseFire.Shade(emitter("TailShade"), tail)
end

-- ============================== The run

-- The run taken over from `character`'s body at `root` for the pod at `pod`, landing in `landsIn` seconds and drawn at
-- `where()` until then, the camera taken from `from` (and `fov`); `ready`, a copy of them made already.
function Boarding.New(
	pod: CFrame,
	character: Model,
	root: BasePart,
	from: CFrame,
	fov: number,
	landsIn: number,
	where: () -> Vector3,
	ready: TRider?
): TRun
	local mine = pod:PointToObjectSpace(root.Position)
	local points = {}
	-- Behind it (a place with no room before its door): round its side first.
	if mine.Z > -4 then
		local side = if mine.X >= 0 then 1 else -1
		table.insert(points, (pod * CFrame.new(side * (PodCore.RADIUS + 5), 0, -3)).Position)
	end
	table.insert(points, (pod * CFrame.new(0, 0, PodCore.FOOT.Z - Tune.HAND_OUT)).Position)
	local overlay = Overlay.New()
	-- No black over the player's own view: straight on from it, the bars sliding in.
	Overlay.Black(overlay, 0)
	overlay.Set.Black(0)
	overlay.Set.Bars(0)
	local on = Boarding.Ground()
	local walls = Eyes.On()
	local doorway = planDoorway(on, pod)
	local look = from.LookVector
	local legs = {}
	for _, name in { "Left Leg", "Right Leg" } do
		local leg = character:FindFirstChild(name)
		if leg and leg:IsA("BasePart") then table.insert(legs, leg) end
	end
	return {
		Pod = pod,
		LandsAt = landsIn,
		Where = where,
		Points = points,
		Index = 1,
		Clock = 0,
		Speed = root.AssemblyLinearVelocity * FLAT,
		Overlay = overlay,
		Bars = 0,
		Character = character,
		Ready = ready or Boarding.Rider(character),
		Eyes = on,
		Walls = walls,
		Doorway = doorway,
		View = Boarding.RunView(on, walls, pod, doorway.Door.Side, root.Position, points),
		-- From too far off to swing from: behind them from the first frame.
		Yaw = if (from.Position - root.Position).Magnitude > Tune.REST_MOST
			then yawOf((pod.Position - root.Position) * FLAT)
			else yawOf(look),
		YawSpeed = 0,
		Pitch = math.asin(math.clamp(look.Y, -1, 1)),
		PitchSpeed = 0,
		Rest = nil,
		Near = 1,
		Tight = nil,
		Rise = 0,
		Pivot = nil,
		Fov = fov,
		Frame = from,
		EyeSpeed = Vector3.zero,
		LegParts = legs,
		Legs = {},
		LegSpeeds = { 0, 0 },
		IsBraced = false,
		HasLanded = false,
		BestLeft = math.huge,
		StuckFor = 0,
		IsIn = false,
		IsCut = false,
		IsWalled = false,
	}
end

-- The body turned toward `way` as CameraController turns one an ability runs (it does not while a scene has the camera,
-- and a locked mouse leaves the Humanoid not turning it).
local function turn(root: BasePart, way: Vector3, dt: number)
	local current = yawOf(root.CFrame.LookVector)
	local yaw = current + wrap(yawOf(way) - current) * (1 - math.exp(-Tune.TURN_RATE * dt))
	root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
end

-- The body's part of a frame: slowed and turned to the pod until it is down and the blast is past, then run to the door.
local function stepBody(run: TRun, root: BasePart, dt: number)
	local at = root.Position
	local clock = run.Clock
	local toPod = (run.Pod.Position - at) * FLAT
	local ahead = if toPod.Magnitude > 1e-3 then toPod.Unit else -run.Pod.LookVector
	local brace = Tune.BRACE
	if clock < run.LandsAt + Tune.GO_AFTER then
		local pace = 1 - ease(clock / Tune.SLOW)
		local speed = run.Speed
		Steer.Run(if speed.Magnitude > 1 then speed.Unit else ahead, if speed.Magnitude > 1 then pace else 0)
		turn(root, ahead, dt)
		local isBraced = clock >= run.LandsAt - brace.Lead
		if isBraced and not run.IsBraced then
			run.IsBraced = true
			BodyPoseController.Stance(run.Character, brace.Chest, brace.Drop, brace.Nod)
		end
		return
	end
	if run.IsBraced then
		run.IsBraced = false
		BodyPoseController.Stance(run.Character, 0, 0, 0)
	end
	-- No way straight to it: the copy is cut to at the door, once the blast has been seen. Never a body scraping along a
	-- crystal for seconds.
	if run.IsWalled then
		if clock < run.LandsAt + Tune.CUT_AFTER then return end
		run.IsIn, run.IsCut = true, true
		Steer.Run(nil)
		return
	end
	local goal = run.Points[#run.Points]
	local left = ((goal - at) * FLAT).Magnitude
	local toward = (run.Points[run.Index] - at) * FLAT
	local isLast = run.Index == #run.Points
	-- There, or already nearer the door than there.
	local isPast = isLast and run.Pod:PointToObjectSpace(at).Z > run.Pod:PointToObjectSpace(goal).Z
	if toward.Magnitude <= (if isLast then Tune.REACH else Tune.POINT_REACH) or isPast then
		if isLast then
			run.IsIn = true
		else
			run.Index += 1
		end
	else
		local way = toward.Unit
		local slowed = 1 - ease(left / Tune.SLOW_IN)
		Steer.Run(way, Tune.RUN_PACE + (Tune.WALK_IN - Tune.RUN_PACE) * slowed)
		turn(root, way, dt)
	end
	if left < run.BestLeft - 0.3 then
		run.BestLeft, run.StuckFor = left, 0
	else
		run.StuckFor += dt
	end
	if not run.IsIn and (run.StuckFor >= Tune.STUCK or clock >= run.LandsAt + Tune.GO_AFTER + Tune.RUN_MOST) then
		run.IsIn = true
		run.IsCut = left > Tune.REACH * 2
	end
	-- Beside the door or behind it: no way in from there but a cut.
	if run.IsIn and math.abs(run.Pod:PointToObjectSpace(at).X) > 4 then run.IsCut = true end
	if run.IsIn then
		run.IsCut = run.IsCut or toPod.Magnitude > Tune.CUT_PAST + 6
		Steer.Run(nil)
	end
end

-- The live legs' swings and how fast they go, for the copy to take over mid stride.
local function readLegs(run: TRun, root: BasePart, dt: number)
	if dt <= 0 then return end
	for i, leg in run.LegParts do
		local up = root.CFrame:VectorToObjectSpace(leg.CFrame.UpVector)
		local swing = math.atan2(up.Z, up.Y)
		local was = run.Legs[i] or swing
		run.LegSpeeds[i] += ((swing - was) / dt - run.LegSpeeds[i]) * 0.4
		run.Legs[i] = swing
	end
end

-- A critically damped step of `value` toward `goal`.
local function spring(value: number, speed: number, off: number, dt: number): (number, number)
	local omega = Tune.SWING
	local decay = math.exp(-omega * dt)
	local x = -off
	local carry = (speed + omega * x) * dt
	return value - x + (x + carry) * decay, (speed - omega * carry) * decay
end

-- Whether a body at `at` cannot run straight through the run's points to the last one.
local function isWalled(run: TRun, at: Vector3): boolean
	-- What stops a body on the field is each crystal's collider, which no ray meets (TutorialController/Field): boxes,
	-- a body's half width bigger.
	local boxes: { Eyes.TBox } = {}
	local arena = Workspace:FindFirstChild("Arena")
	local field = if arena then arena:FindFirstChild("TutorialField") else nil
	for _, part in (if field then field:GetChildren() else {}) do
		if part:IsA("BasePart") and part.CanCollide then
			table.insert(boxes, { Frame = part.CFrame, Size = part.Size + Vector3.new(2, 2, 2) })
		end
	end
	local on = Eyes.On(nil, nil, nil, boxes)
	-- A body runs through the scenery.
	on.Scenery = nil
	for _, point in run.Points do
		local to = Vector3.new(point.X, run.Pod.Y + PodCore.ROOT_HEIGHT, point.Z)
		local way = (to - at) * FLAT
		if way.Magnitude > 1 then
			local side = way.Unit:Cross(UP) * Tune.WAY_WIDE
			for _, off in { Vector3.zero, side, -side } do
				for _, high in Tune.WAY_HIGH do
					if Eyes.IsBlocked(on, at + off + UP * high, to + off + UP * high) then return true end
				end
			end
		end
		at = to
	end
	return false
end

-- A frame of the run with the body at `root`: the camera (and field of view) and whether the copy is to take over.
function Boarding.Step(run: TRun, root: BasePart, dt: number): (CFrame, number, boolean)
	run.Clock += dt
	local bars = ease(run.Clock / Tune.BARS_IN)
	if bars ~= run.Bars then
		run.Bars = bars
		run.Overlay.Set.Bars(bars)
	end
	Overlay.Step(run.Overlay, dt)
	readLegs(run, root, dt)
	if not run.IsIn then stepBody(run, root, dt) end
	if not run.HasLanded and run.Clock >= run.LandsAt then
		run.HasLanded = true
		-- Nor is a long way run: the pod had no room near them.
		local away = ((run.Pod.Position - root.Position) * FLAT).Magnitude
		run.IsWalled = away > Tune.RUN_FAR or isWalled(run, root.Position)
		-- On its own feet from the blast on: a ride or a glide would be under the copy one frame and gone the next.
		BodyPoseController.Hold(run.Character, true)
	end

	if run.HasLanded then shadow(run, root) end

	-- Behind the body on the line from the pod to it, to the door shot's side, looking past it at the pod (up at it in the
	-- air). The heading and the pitch are sprung, so it comes round from any view the player had.
	local pivot = root.Position + UP * 0.5
	local kept = run.Pivot
	-- A step up or down under the body does not jolt the lens.
	if kept then pivot = Vector3.new(pivot.X, kept.Y + (pivot.Y - kept.Y) * (1 - math.exp(-10 * dt)), pivot.Z) end
	run.Pivot = pivot
	local pod = run.Pod.Position
	local toPod = (pod - pivot) * FLAT
	local want = yawOf(if toPod.Magnitude > 1 then toPod else -run.Pod.LookVector)
	run.Yaw, run.YawSpeed = spring(run.Yaw, run.YawSpeed, wrap(want - run.Yaw), dt)
	-- How much of it is still to fall.
	local height = math.max(run.Where().Y - pod.Y, 0)
	local isUp = if run.HasLanded then 1 - ease((run.Clock - run.LandsAt) / 0.7) else 1
	local view = run.View
	local eye = runEye(view, run.Doorway.Door.Side, pivot, run.Yaw, Tune.UP + (Tune.SKY_UP - Tune.UP) * isUp)
	-- With his remains or a rock right behind them, in before it and a little higher.
	local rise, tight = view.Rise * Tune.RISE, 1
	if isTight(run.Eyes, eye, pivot) then
		local over = eye + UP * Tune.RISE
		local before = Eyes.Clear(run.Eyes, over, pivot + UP, Tune.TIGHT_NEAREST)
		if Eyes.IsIn(run.Eyes, before) then
			rise = Tune.OVER
		else
			rise, tight = Tune.RISE, math.min((before - pivot).Magnitude / (over - pivot).Magnitude, 1)
		end
	end
	local keep = math.exp(-9 * dt)
	local eased = tight + ((run.Tight or tight) - tight) * keep
	run.Tight = eased
	run.Rise += (rise - run.Rise) * (1 - keep)
	eye += UP * run.Rise
	-- Brought in before a wall at once, let back out slowly.
	local clear = Eyes.Clear(run.Walls, eye, pivot + UP, Tune.NEAREST)
	local reach = (eye - pivot).Magnitude
	local share = math.min((clear - pivot).Magnitude / reach, 1)
	run.Near = math.min(share, run.Near + dt * 1.2)
	eye = pivot + (clear - pivot).Unit * (reach * math.min(run.Near, eased))

	local aim = pod + UP * (Tune.LOOK_UP + math.min(height * Tune.SKY_SHARE, Tune.SKY_MOST))
	local toAim = aim - eye
	local flat = math.max((toAim * FLAT).Magnitude, 4)
	run.Pitch, run.PitchSpeed =
		spring(run.Pitch, run.PitchSpeed, math.min(math.atan2(toAim.Y, flat), Tune.PITCH_MOST) - run.Pitch, dt)
	-- Its heading as the eye sees the pod, off the body's by the side it stands to.
	local off = wrap(yawOf(toAim) - want) * math.clamp(1 - math.abs(wrap(want - run.Yaw)) / 1.5, 0, 1)
	local frame = CFrame.new(eye) * CFrame.Angles(0, run.Yaw + off, 0) * CFrame.Angles(run.Pitch, 0, 0)
	-- What the player's own view was off this one, let go of.
	local rest = run.Rest
	if not rest then
		rest = frame:ToObjectSpace(run.Frame)
		-- A view from far off them (no player's own): cut from, never flown across the dig.
		if rest.Position.Magnitude > Tune.REST_MOST then rest = CFrame.identity end
		run.Rest = rest
	end
	if run.Clock < Tune.REST then
		frame *= CFrame.identity:Lerp(rest :: CFrame, 1 - ease(run.Clock / Tune.REST))
		-- What is left of that view swings round with the lens: never down into the floor.
		frame += Eyes.Lift(run.Eyes, frame.Position, pivot.Y) - frame.Position
	end
	if dt > 0 then
		run.EyeSpeed = run.EyeSpeed:Lerp((frame.Position - run.Frame.Position) / dt, 1 - math.exp(-20 * dt))
	end
	run.Frame = frame
	run.Fov += (Tune.FOV + (Tune.SKY_FOV - Tune.FOV) * isUp - run.Fov) * (1 - math.exp(-dt * Tune.FOV_RATE))
	Workspace.CurrentCamera.Focus = CFrame.new(pivot)

	return frame, run.Fov, run.IsIn
end

-- The run let go of: the body given back to the keys and stood up. With `isOver`, no scene after it: its letterbox slides
-- away and its copy goes.
function Boarding.End(run: TRun, isOver: boolean)
	Steer.Run(nil)
	BodyPoseController.Stance(run.Character, 0, 0, 0)
	if not isOver then return end
	BodyPoseController.Hold(run.Character, false)
	Overlay.Leave(run.Overlay)
	local ready = run.Ready
	run.Ready = nil
	if ready then Boarding.DropRider(ready) end
end

return Boarding
