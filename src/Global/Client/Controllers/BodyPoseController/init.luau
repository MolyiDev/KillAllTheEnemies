-- Every R6 body's procedural pose, laid over its walk (Motion: the lean and the legs; Aim: the aim and the hands).
-- The local body aims at Target (WeaponController); everybody else at the pitch and yaw the server relays
-- (Weapons.Aims). C0s are written before the Animator (PreRender) and the arms' Transforms after it (PreSimulation),
-- so the walk still plays under the pose and the arms are the last word on the shoulders.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local Aim = require(script.Aim)
local Glide = require(script.Glide)
local Motion = require(script.Motion)
local Stampede = require(script.Stampede)
local Tune = require(script.Tune)
local Types = require(script.Types)
local Wingbeat = require(script.Wingbeat)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local gunSpin = require(script.Parent.Parent.Utils.gunSpin)
local frogAction = require(script.Parent.Parent.Utils.frogAction)
local sharkAction = require(script.Parent.Parent.Utils.sharkAction)
local slimeBlasterAction = require(script.Parent.Parent.Utils.slimeBlasterAction)
local hiddenBodies = require(script.Parent.Parent.Utils.hiddenBodies)
local ownRide = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.ownRide)
local roarPose = require(script.Parent.Parent.Utils.roarPose)
local wholeTool = require(script.Parent.Parent.Utils.wholeTool)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkWeapons = Network.Server.Weapons

local LocalPlayer = Players.LocalPlayer

local ANGLE_SCALE = math.pi / 32767
-- The springs are explicit Euler: an alt-tab's long first frame is advanced as this much, never more.
local MAX_DT = 1 / 30
-- Tune.POSE_RANGE squared, against a squared distance.
local POSE_RANGE_SQUARED = Tune.POSE_RANGE * Tune.POSE_RANGE
-- The default Animate's walk clips (R6), whose speed is turned negative while backpedalling.
local WALK_CLIP_NAMES = table.freeze({ WalkAnim = true, RunAnim = true })

local BodyPoseController = {}

-- The local body's aim point, set every frame by WeaponController while it holds a gun.
BodyPoseController.Target = nil :: Vector3?
-- The local view is first person: the hand sits where the viewmodel's does, out of the camera.
BodyPoseController.IsFirstPerson = false

local rigs: { [Model]: Types.TRig } = {}
-- The bodies asked to glide (Glide), and whether on wings: kept apart from the rigs, since one can be asked before its
-- rig is built.
local gliders: { [Model]: boolean } = {}
-- Stage copies (Adopt): drawn as they already are, so a glide asked of one is fully in from its first frame (a stage
-- stands it where its hover puts it, HoverOf).
local copies: { [Model]: true } = {}
-- The bodies asked to stampede, kept apart from the rigs as the gliders are.
local stampeders: { [Model]: true } = {}
-- The stage copies just put on it, each running on the spot (Tune.SHOW_WAY) until then (os.clock).
local shows: { [Model]: number } = {}
-- The bodies held in a pose a clip of their own plays whole (Hold), kept apart from the rigs as the gliders are.
local heldBodies: { [Model]: "Whole" | "Easing" } = {}
-- Bodies taking over from a copy while still hidden (TakeOver), posed as if shown: false until the arms' pass
-- (animate) has posed one, true after.
local takingOver: { [Model]: boolean } = {}
local random = Random.new()
-- The local body's playing walk clip (the default Animate's), to turn backwards while backpedalling.
local walkTrack: AnimationTrack? = nil
local walkConnection: RBXScriptConnection? = nil
-- A scene that shows bodies while it holds the match (RunThroughHold): "Scene" while it plays, "Ending" from its end
-- until the match runs again, nil otherwise.
local sceneHold: "Scene" | "Ending" | nil = nil

-- A jolt up the arms and chest for one shot, `scale` times the base.
function BodyPoseController.Kick(model: Model?, scale: number)
	local rig = if model then rigs[model] else nil
	if not rig then return end
	rig.KickVelocity += Tune.KICK_ANGLE * Tune.KICK_SPEED * math.exp(1) * scale
end

-- `model` roars (the Rex Skull's trick): its chest thrown back and its head rearing and shaking for a breath of
-- `seconds` (roarPose).
function BodyPoseController.Roar(model: Model, seconds: number)
	local rig = rigs[model]
	if not rig then return end
	rig.RoarAt = os.clock()
	rig.RoarSeconds = seconds
end

-- A tool that swings its holder's whole body (AxeController, MeleeController), asked in turn until one holds `model`: what it
-- adds this frame, the torso's twist (+ to the left) and the chest's lean (+ back), radians, how far it sinks, then the
-- chest's tilt, the body's step ahead and the legs' stride (Types.TRig's SwingTilt, SwingLunge, SwingStride); nil for a body
-- it does not hold.
type TSwingOf = (model: Model) -> (number?, number?, number?, number?, number?, number?, number?, Types.TSwingMore?)
local swingers: { TSwingOf } = {}

function BodyPoseController.AddSwing(swingOf: TSwingOf)
	swingers[#swingers + 1] = swingOf
end

-- A worn piece that moves its wearer's head (the Queen's Fangs' bite: EquipmentTricksController): for `model` this
-- frame, a point the head turns toward (nil: none) and how much (0 to 1), and a nod (radians, + up). The turn is held to
-- a little on top of the aim (Tune.HEAD_TOWARD_TURN, HEAD_TOWARD_TILT).
BodyPoseController.HeadOf = nil :: ((model: Model) -> (Vector3?, number, number))?

-- What `model` is drinking this frame (the trader's potions: StallController's Drink), nil for nothing: its head, its chest and
-- its left arm are the drink's, whatever else it holds.
BodyPoseController.DrinkOf = nil :: ((model: Model) -> Types.TDrink?)?

-- How much of `model`'s whole body something else acts this frame (0 to 1: an emote, EmotesController's Bodies), or nil:
-- the pose's own joints are eased to rest by as much, and what acts it writes every Transform after the arms' pass.
BodyPoseController.ActedOf = nil :: ((model: Model) -> number?)?

-- What a body can ride (a broom: rideFx.SeatPose; a toad: toadRide.SeatPose), asked in turn until one has it:
-- what its seated body is drawn with this frame (the frame it is carried in,
-- the hover's lift, bank and pitch about the seat, which is then its only lean; its chest, head, legs and empty
-- hands), or nil for none. Handed the legs' turn under it (+ to its left), which the mount takes too, and whether its
-- hands hold a tool.
type TSeatOf = (model: Model, legTurn: number, isHolding: boolean) -> Types.TSeatPose?
local seats: { TSeatOf } = {}
-- Those still asked while a body is eased off to being held (Hold): a flight has a way back to its feet, a mount is just gone.
local easedSeats: { [TSeatOf]: true } = {}

function BodyPoseController.AddSeat(seatOf: TSeatOf, isEasedOff: boolean?)
	table.insert(seats, seatOf)
	if isEasedOff then easedSeats[seatOf] = true end
end

-- A gun mounted on the world that `model` mans (the Crystal Siege's turrets): where its right and left hands close on
-- its grips this frame and the grips' up, or nil for a body on no mount. Its own gun is then neither posed nor drawn
-- by the arms (its mount hides it).
BodyPoseController.GripOf = nil :: ((model: Model) -> (Vector3?, Vector3?, Vector3?))?

-- Fired as a gliding body hops off the floor, lands or pushes off from a stand, and as a winged one beats its wings
-- down or brakes (Glide's cues, Wingbeat's): its model, which, and how hard (0 to 1, a hard stroke past it).
BodyPoseController.GlideCued = Signal.new() :: Signal.Signal<Model, Glide.TCue, number>

-- `model` glides instead of walking (a Lich: lifted off the floor, its legs hanging; `isWinged`, a Gargoyle: flying on
-- its wings' beat), eased there, until given back with false. Seated or held (Seat, Hold), it gives way meanwhile.
function BodyPoseController.Glide(model: Model?, isGliding: boolean, isWinged: boolean?)
	if not model then return end
	local winged = isWinged == true
	gliders[model] = if isGliding then winged else nil
	local rig = rigs[model]
	if not rig or not isGliding then return end
	local glide = rig.Glide
	if glide and (glide.Wings ~= nil) == winged then return end

	local made = Glide.New(random:NextNumber(0, 100), winged)
	if copies[model] then made.Share = 1 end
	rig.Glide = made
end

-- Fired as a stampeding body does something with its feet or its head (Stampede's cues): its model, which, the foot
-- ("Left" or "Right") and how hard (0 to 1).
BodyPoseController.StampedeCued = Signal.new() :: Signal.Signal<Model, Stampede.TCue, string, number>

-- `model` runs, stands, jumps and lands like a bull instead of walking (the Stampede movement), eased there, until given
-- back with false. Held (Hold), it gives way meanwhile. A stage's copy first runs on the spot a moment: standing still,
-- it would show half of it.
function BodyPoseController.Stampede(model: Model?, isStampeding: boolean)
	if not model then return end
	stampeders[model] = if isStampeding then true else nil
	local rig = rigs[model]
	if not rig or not isStampeding then return end
	local stampede = rig.Stampede or Stampede.New(random:NextInteger(1, 1e6))
	rig.Stampede = stampede
	if copies[model] and stampede.Want == 0 then shows[model] = os.clock() + Tune.SHOW_SECONDS end
end

-- Fired as a body is held in a clip's pose or let go (Hold): what draws a mount under it takes it away or brings it
-- back.
BodyPoseController.HeldChanged = Signal.new() :: Signal.Signal<Model, boolean>

-- `model` is held in a pose a clip of its own plays whole (sat in a lobby drop pod, the server's clip), or let go with
-- false. Its movement look (a glide, the Stampede, a mount's seat) leaves the body at once, or it would be written over
-- the clip's pose, and comes back eased once it is let go. `isEased`: a body on its way to that clip (walking to a
-- pod): the look eases off it instead, and its gun is let down, until its copy takes over.
function BodyPoseController.Hold(model: Model, isHeld: boolean, isEased: boolean?)
	if (heldBodies[model] ~= nil) == isHeld then return end
	heldBodies[model] = if not isHeld then nil elseif isEased then "Easing" else "Whole"
	local rig = rigs[model]
	if rig and isHeld and not isEased then
		if rig.Glide then rig.Glide.Share = 0 end
		if rig.Stampede then rig.Stampede.Share = 0 end
		rig.Seat = 0
	end
	BodyPoseController.HeldChanged:Fire(model, isHeld)
end

-- Whether `model` is off its feet: gliding, or sat on what it rides.
function BodyPoseController.IsRiding(model: Model): boolean
	local rig = rigs[model]
	if not rig then return false end
	return rig.Seat > 0.05 or rig.SeatPose ~= nil or (rig.Glide ~= nil and rig.Glide.Share > 0.05)
end

function BodyPoseController.IsHeld(model: Model): boolean
	return heldBodies[model] ~= nil
end

-- How high `model`'s glide at rest holds its feet over its floor at the lowest of its bob (studs), 0 for a body that
-- walks; eased with the glide's share, as its pose is, so a glide switched on or off lifts or lowers it smoothly.
function BodyPoseController.HoverOf(model: Model): number
	local rig = rigs[model]
	local glide = if rig then rig.Glide else nil
	if not rig or not glide then return 0 end

	return Glide.Hover(glide.Wings ~= nil) * glide.Share * bodyFit.Of(rig.Root)
end

-- The wingbeat `model` flies on and how far it glides (0 to 1), or nil for a body that has none (EquipmentWearController
-- poses its worn wings by it).
function BodyPoseController.WingbeatOf(model: Model): (Wingbeat.TWingbeat?, number)
	local rig = rigs[model]
	local glide = if rig then rig.Glide else nil
	if not glide then return nil, 0 end
	return glide.Wings, glide.Share
end

-- A held gun's handle, once the whole gun is here: a Tool with a Muzzle under its Handle (buildGunTool's shape).
local function findHandle(tool: Tool?): BasePart?
	local handle = if tool then wholeTool(tool) else nil
	if not handle or not handle:FindFirstChild("Muzzle") then return nil end
	return handle
end

-- A gun newly in the hands: its grips and hold, measured once, and the raise from the start.
local function equip(rig: Types.TRig, handle: BasePart?)
	if handle == rig.GripsHandle then return end
	rig.GripsHandle = handle
	rig.GripWeld = nil
	local tool = if handle then handle.Parent else nil
	local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
	rig.Grips = if gun and handle and tool then gunGrips(gun, handle, tool) else nil
	rig.Tool = if tool and tool:IsA("Tool") then tool else nil
	rig.LeftHandOn = if gun then gun.LeftHandOn else nil
	rig.Hold = if gun then Tune.HOLDS[gun.Hold] else nil
	rig.IsShark = gun ~= nil and gun.Hold == "Shark"
	rig.IsFrog = gun ~= nil and gun.Hold == "Frog"
	rig.IsBlaster = gun ~= nil and gun.Spell == "Blob"
	rig.Raise = 0
	rig.DrawFrom = nil
	if not rig.HandDraw or not handle then return end
	-- Drawn from where the arms hang: up at once, the arms and the gun carried there from this pose (Aim.Hold).
	rig.HandDraw = false
	rig.Raise = 1
	rig.DrawFrom = { Right = rig.Right.Transform, Left = rig.Left.Transform, At = os.clock() }
end

-- The next gun put in `model`'s hands is drawn from where its arms hang as it comes (a drop pod's rider at the end of
-- its walk out), in hand at once and carried into the hold over Tune.HAND_DRAW, never raised from low.
function BodyPoseController.DrawFromHands(model: Model)
	local rig = rigs[model]
	if rig then rig.HandDraw = true end
end

-- Whether `model` is still drawing its gun from its hands (DrawFromHands).
function BodyPoseController.IsDrawing(model: Model): boolean
	local rig = rigs[model]
	return rig ~= nil and (rig.HandDraw or rig.DrawFrom ~= nil)
end

-- `model`, hidden, takes over from a copy that stood in for it with its gun drawn (a drop pod's rider, posed by Adopt and
-- Ahead): the gun up at once and aimed level and ahead, as the copy's was, never drawn again, and the body posed while
-- still hidden. Show it once TakenOver says so: the arms are turned by their Transforms in the arms' pass
-- (PreSimulation), which the engine applies only at the next physics step, so a body shown at once was drawn for a frame
-- or more with its gun turned 51 degrees off the copy's.
function BodyPoseController.TakeOver(model: Model)
	local rig = rigs[model]
	if not rig then return end
	rig.Handle = findHandle(model:FindFirstChildOfClass("Tool"))
	equip(rig, rig.Handle)
	rig.Raise = 1
	if heldBodies[model] then heldBodies[model] = "Whole" end
	-- Where Aim.Step settles aiming straight ahead: the hold's blade stance turned in.
	rig.Pitch, rig.Yaw = 0, 0
	rig.Twist = -(if rig.Hold then rig.Hold.Blade else 0)
	takingOver[model] = false
end

-- Whether `model` (TakeOver) has been posed through a physics step and can be shown. Once it has, it is forgotten here.
function BodyPoseController.TakenOver(model: Model): boolean
	if takingOver[model] ~= true then return takingOver[model] == nil end
	takingOver[model] = nil
	return true
end

-- A scene holds the match while it shows bodies (the drop pods' arrival hands each back before it ends): their poses
-- go on at real time through the hold, as their clips do, instead of freezing as a pause holds them. Let go with
-- false at its end, they run on until the match does.
function BodyPoseController.RunThroughHold(isOn: boolean)
	if isOn then
		sceneHold = "Scene"
	elseif sceneHold == "Scene" then
		sceneHold = "Ending"
	end
end

-- Whether poses wait with the match: held by a pause, never by a scene that shows them.
function BodyPoseController.IsMatchHeld(): boolean
	if not TimeCore.IsPaused then
		if sceneHold == "Ending" then sceneHold = nil end
		return false
	end
	return sceneHold == nil
end

-- Puts `copy`, a clone of `model`, back at rest: the clone took the pose's C0s (the lean, the hips' turn, the head's
-- aim) with it, frozen mid-motion.
function BodyPoseController.Unpose(model: Model, copy: Model)
	local rig = rigs[model]
	if not rig then return end
	for joint, base in rig.Bases do
		local part = joint.Parent
		local twinPart = if part then copy:FindFirstChild(part.Name) else nil
		local twin = if twinPart then twinPart:FindFirstChild(joint.Name) else nil
		if twin and twin:IsA("Motor6D") then twin.C0 = base end
	end
end

-- Everything of `rig` that is a distance, for a body now `scale` times an avatar's own size: the joints' rest C0s,
-- the shoulders, the pose's pivots. The held gun is measured again (it grew with the body).
local function resize(rig: Types.TRig, scale: number)
	rig.Scale = scale
	for joint, base in rig.Bases1 do
		rig.Bases[joint] = bodyFit.Sized(base, scale)
	end
	rig.RightShoulder = Aim.Scaled(rig.RightShoulder1, scale)
	rig.LeftShoulder = Aim.Scaled(rig.LeftShoulder1, scale)
	rig.FeetCFrame = bodyFit.Sized(Tune.FEET_CFRAME, scale)
	rig.UnfeetCFrame = rig.FeetCFrame:Inverse()
	rig.HipCFrame = bodyFit.Sized(Tune.HIP_CFRAME, scale)
	rig.UnhipCFrame = rig.HipCFrame:Inverse()
	rig.PivotCFrame = bodyFit.Sized(Tune.PIVOT_CFRAME, scale)
	rig.UnpivotCFrame = rig.PivotCFrame:Inverse()
	-- Its grips where they are now, without drawing it again.
	local handle = rig.GripsHandle
	local tool = rig.Tool
	local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
	if gun and handle and tool then rig.Grips = gunGrips(gun, handle, tool) end
end

local function motor(part: Instance?, name: string): Motor6D?
	local found = if part then part:FindFirstChild(name) else nil
	return if found and found:IsA("Motor6D") then found else nil
end

local function buildRig(model: Model, humanoid: Humanoid): Types.TRig?
	local torso = model:FindFirstChild("Torso")
	local root = model:FindFirstChild("HumanoidRootPart")
	local head = model:FindFirstChild("Head")
	if not torso or not torso:IsA("BasePart") or not root or not root:IsA("BasePart") then return nil end
	if not head or not head:IsA("BasePart") then return nil end
	local neck = motor(torso, "Neck")
	local rootJoint = motor(root, "RootJoint")
	local right = motor(torso, "Right Shoulder")
	local left = motor(torso, "Left Shoulder")
	if not neck or not rootJoint or not right or not left then return nil end

	local hips = {}
	for _, name in { "Right Hip", "Left Hip" } do
		local hip = motor(torso, name)
		if hip then hips[#hips + 1] = hip end
	end

	-- As it would be at an avatar's own size: a class's body is bigger, and one can grow.
	local scale = bodyFit.Of(root)
	local bases1 = {}
	for _, joint in { neck, rootJoint, right, left } do
		bases1[joint] = bodyFit.Sized(joint.C0, 1 / scale)
	end

	for _, hip in hips do
		bases1[hip] = bodyFit.Sized(hip.C0, 1 / scale)
	end

	local rig: Types.TRig = {
		Model = model,
		Humanoid = humanoid,
		Torso = torso,
		Root = root,
		Head = head,
		Neck = neck,
		RootJoint = rootJoint,
		Right = right,
		Left = left,
		RightShoulder = Aim.Shoulder(right, "RightGripAttachment"),
		LeftShoulder = Aim.Shoulder(left, "LeftGripAttachment"),
		Hips = hips,
		Bases = {},
		Bases1 = bases1,
		Scale = 0,
		RightShoulder1 = Aim.Scaled(Aim.Shoulder(right, "RightGripAttachment"), 1 / scale),
		LeftShoulder1 = Aim.Scaled(Aim.Shoulder(left, "LeftGripAttachment"), 1 / scale),
		FeetCFrame = Tune.FEET_CFRAME,
		UnfeetCFrame = Tune.UNFEET_CFRAME,
		HipCFrame = Tune.HIP_CFRAME,
		UnhipCFrame = Tune.UNHIP_CFRAME,
		PivotCFrame = Tune.PIVOT_CFRAME,
		UnpivotCFrame = Tune.UNPIVOT_CFRAME,
		Handle = nil,
		Grips = nil,
		GripsHandle = nil,
		GripWeld = nil,
		Hold = nil,
		IsShark = false,
		IsFrog = false,
		IsBlaster = false,
		Raise = 1,
		HandDraw = false,
		DrawFrom = nil,
		Pitch = 0,
		Yaw = 0,
		Twist = 0,
		WantedPitch = 0,
		WantedYaw = 0,
		Kick = 0,
		KickVelocity = 0,
		LeanPitch = 0,
		LeanPitchVelocity = 0,
		LeanRoll = 0,
		LeanRollVelocity = 0,
		LastVelocity = Vector3.zero,
		Accel = Vector3.zero,
		WasAirborne = false,
		FallSpeed = 0,
		LegYaw = 0,
		RoarAt = -math.huge,
		RoarSeconds = 0,
		RoarChest = 0,
		RoarRear = 0,
		RoarYaw = 0,
		RoarRoll = 0,
		SwingTwist = 0,
		SwingSpin = 0,
		SwingMore = nil,
		SwingChest = 0,
		SwingDrop = 0,
		SwingTilt = 0,
		SwingLunge = 0,
		SwingStride = 0,
		SwingStill = 1,
		HeadPoint = nil,
		HeadWeight = 0,
		HeadNod = 0,
		Drink = nil,
		Acted = 0,
		StanceChest = 0,
		StanceChestVelocity = 0,
		StanceDrop = 0,
		StanceDropVelocity = 0,
		StanceNod = 0,
		StanceNodVelocity = 0,
		Act = nil,
		IsAhead = false,
		IsTravelling = false,
		WantChest = 0,
		WantDrop = 0,
		WantNod = 0,
		Seat = 0,
		WantSeat = 0,
		Stampede = nil,
		ChestFrame = CFrame.identity,
		LegTurn = 0,
		ClipTorso = CFrame.identity,
		StampedeTurn = CFrame.identity,
		TorsoNow = nil,
		Flat = 0,
		FlatUntil = -math.huge,
		SeatFrame = CFrame.identity,
		SeatPose = nil,
		IsBackpedalling = false,
		Glide = nil,
		HasTool = false,
	}
	resize(rig, scale)
	return rig
end

-- Poses `model`, a body that is no player's (a stage's copy of an avatar), as every character is until it is
-- destroyed: asked to glide or sit, it shows it. A copy carries no wanted aim, so it looks level and ahead.
-- `isTravelling`: its clips carry its torso far from a root that stays (a drop pod's rider, walked 6 studs out in its
-- RootJoint's Transform), so the pose turns it about where its clip puts it (Motion.Pose).
function BodyPoseController.Adopt(model: Model, isTravelling: boolean?)
	if rigs[model] then return end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local rig = if humanoid then buildRig(model, humanoid) else nil
	if not rig then return end
	rig.IsTravelling = isTravelling == true
	rigs[model] = rig
	copies[model] = true
	model.Destroying:Once(function()
		rigs[model] = nil
		gliders[model] = nil
		stampeders[model] = nil
		shows[model] = nil
		copies[model] = nil
	end)
end

-- Has `model`'s whole body take a stance on top of its pose, sprung onto it and held until the next call: its chest
-- leaned `chest` radians back (negative: forward), its torso sunk `drop` studs over its legs (at an avatar's own
-- size), its head tipped `nod` radians up. All 0 gives the body back.
function BodyPoseController.Stance(model: Model?, chest: number, drop: number, nod: number)
	local rig = if model then rigs[model] else nil
	if not rig then return end
	rig.WantChest, rig.WantDrop, rig.WantNod = chest, drop, nod
end

-- A scene has `model` act over its hold until the next call: its left hand off the gun and that arm turned `arm` about
-- its shoulder (in the torso's frame: x forward and up, z out to the side), eased there and, with nil, back; its head
-- turned toward `look` (nil: with its aim). The tutorial's squad: an arm out to hold the others in.
function BodyPoseController.Act(model: Model?, arm: CFrame?, look: Vector3?)
	local rig = if model then rigs[model] else nil
	if not rig then return end
	local act = rig.Act
	if not act then
		if not arm and not look then return end
		act = { Turn = arm or CFrame.identity, Share = 0, Want = nil, Look = nil }
		rig.Act = act
	end
	local acted = act :: Types.TAct
	acted.Want, acted.Look = arm, look
end

-- `model` looks the way its body goes (its torso, head and gun square on the root) instead of where it aims, until
-- given back with false: a body an ability runs (a charge, a leap) faces its run on every client.
function BodyPoseController.Ahead(model: Model?, isAhead: boolean)
	local rig = if model then rigs[model] else nil
	if rig then rig.IsAhead = isAhead end
end

-- `model` sits astride (a broom or a toad ridden: its thighs forward and apart, the walk clip off its legs), eased
-- there, until given back with false.
function BodyPoseController.Seat(model: Model?, isSeated: boolean)
	local rig = if model then rigs[model] else nil
	if rig then rig.WantSeat = if isSeated then 1 else 0 end
end

-- `model` pancaked (the Crusher's plate on it): laid flat on its front at once, its arms and legs splayed, held
-- `seconds` and popped back up. Drawn on every client alone: the body itself never changes size or falls.
function BodyPoseController.Flatten(model: Model?, seconds: number)
	local rig = if model then rigs[model] else nil
	if not rig then return end
	rig.FlatUntil = os.clock() + seconds
end

-- The walk clip runs backwards while the local body backpedals. The default Animate re-sets its speed (always
-- forward) whenever the walking speed changes, so this re-asserts the sign every frame rather than once.
local function steerWalkClip(rig: Types.TRig?)
	local track = walkTrack
	if not track or not rig or not track.IsPlaying then return end
	local speed = track.Speed
	local wanted = if rig.IsBackpedalling then -math.abs(speed) else math.abs(speed)
	if wanted ~= speed then track:AdjustSpeed(wanted) end
end

-- Whether `rig` goes unposed this frame: a body a scene hides (hiddenBodies: the dressing room's waiting copy), or
-- a player's body too far from the camera to see a pose on (Tune.POSE_RANGE: the player's own while the camera is in
-- a show room). A copy (Adopt) may stand in a ViewportFrame, whose space is not the camera's.
local function isUnseen(model: Model, rig: Types.TRig, camera: Vector3): boolean
	if hiddenBodies.Is(model) then return takingOver[model] == nil end
	if copies[model] then return false end
	local offset = rig.Root.Position - camera
	return offset:Dot(offset) > POSE_RANGE_SQUARED
end

-- Whether `rig`'s body is off the floor: its Humanoid Jumping or in Freefall. A stage's copy stands on its stage,
-- whatever state its Humanoid was copied in.
local function isOffFloor(model: Model, rig: Types.TRig): boolean
	if copies[model] then return false end
	local state = rig.Humanoid:GetState()
	return state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping
end

-- `rig`'s stampede one frame, and its cues told: none of a seated body (its feet are off the floor) or of a copy in a
-- ViewportFrame, whose place is nowhere in the world.
local function stepStampede(model: Model, rig: Types.TRig, stampede: Stampede.TStampede, dt: number, now: number)
	local showUntil = shows[model]
	local velocity = if showUntil and now < showUntil then Tune.SHOW_WAY else rig.Root.AssemblyLinearVelocity
	Stampede.Step(stampede, velocity, isOffFloor(model, rig), rig.Scale, rig.IsBackpedalling, rig.HasTool, dt)
	if #stampede.Cues == 0 or rig.Seat > 0 then return end
	if copies[model] and not model:IsDescendantOf(Workspace) then return end

	for index, cue in stampede.Cues do
		local foot = if stampede.CueFeet[index] == 1 then "Right" else "Left"
		BodyPoseController.StampedeCued:Fire(model, cue, foot, stampede.Strengths[index])
	end
end

local function render(dt: number)
	dt = math.min(dt, MAX_DT)
	local alpha = 1 - math.exp(-Tune.RATE * dt)
	local twistAlpha = 1 - math.exp(-Tune.TWIST_RATE * dt)
	local localCharacter = LocalPlayer.Character
	local target = BodyPoseController.Target
	local cameraFrame = Workspace.CurrentCamera.CFrame
	local look = cameraFrame.LookVector
	local camera = cameraFrame.Position
	local now = os.clock()
	-- A frame can report no time at all (an engine fault, reported at 240 fps). Stepped, the lean divides by it and is
	-- NaN for good, and the engine writes a NaN C0 as identity: the head and the legs fold into the torso until the
	-- body is made again.
	local isStopped = BodyPoseController.IsMatchHeld() or dt <= 0

	for model, rig in rigs do
		if rig.Humanoid.Health <= 0 or isUnseen(model, rig, camera) then continue end
		local scale = bodyFit.Of(rig.Root)
		if math.abs(scale - rig.Scale) > Tune.SCALE_STEP then resize(rig, scale) end
		local held = model:FindFirstChildOfClass("Tool")
		rig.HasTool = held ~= nil
		rig.Handle = findHandle(held)
		equip(rig, rig.Handle)
		local tool = rig.Tool
		if tool then
			gunSpin.Hold(tool)
			if rig.IsShark then sharkAction.Hold(tool) end
			if rig.IsFrog then frogAction.Hold(tool) end
			if rig.IsBlaster then slimeBlasterAction.Hold(tool) end
		end
		-- A stopped match (or frame) holds every pose as it stood (a pod scene's hold does not: RunThroughHold): the
		-- C0s keep their last write, and the aim, the lean and every spring wait.
		if isStopped then continue end
		local raising = if heldBodies[model] == "Easing" then -dt else dt
		rig.Raise = math.clamp(rig.Raise + raising / Tune.RAISE_TIME, 0, 1)
		Aim.Step(rig, model == localCharacter, target, look, alpha, twistAlpha, dt)
		Motion.Step(rig, dt)
		Motion.Stance(rig, dt)
		local isHeld = heldBodies[model] ~= nil
		local wantSeat = if isHeld then 0 else rig.WantSeat
		if rig.Seat ~= wantSeat then
			local seat = rig.Seat + (wantSeat - rig.Seat) * (1 - math.exp(-Tune.SEAT_RATE * dt))
			rig.Seat = if math.abs(seat - wantSeat) < 1e-3 then wantSeat else seat
		end
		local wantFlat = if now < rig.FlatUntil then 1 else 0
		if rig.Flat ~= wantFlat then
			-- Squashed at once, popped back up a little slower.
			local rate = if wantFlat > rig.Flat then Tune.FLAT_IN_RATE else Tune.FLAT_OUT_RATE
			local flat = rig.Flat + (wantFlat - rig.Flat) * (1 - math.exp(-rate * dt))
			rig.Flat = if math.abs(flat - wantFlat) < 1e-3 then wantFlat else flat
		end
		rig.RoarChest, rig.RoarRear, rig.RoarYaw, rig.RoarRoll = roarPose.Body(now - rig.RoarAt, rig.RoarSeconds)
		rig.SwingTwist, rig.SwingChest, rig.SwingDrop = 0, 0, 0
		rig.SwingTilt, rig.SwingLunge, rig.SwingStride, rig.SwingSpin = 0, 0, 0, 0
		rig.SwingMore = nil
		for _, swingOf in swingers do
			local turned, chest, sunk, tilt, lunge, stride, spin, more = swingOf(model)
			if not turned then continue end
			rig.SwingTwist, rig.SwingChest, rig.SwingDrop = turned, chest or 0, sunk or 0
			rig.SwingTilt, rig.SwingLunge, rig.SwingStride = tilt or 0, lunge or 0, stride or 0
			rig.SwingSpin = spin or 0
			rig.SwingMore = more
			break
		end
		local headOf = BodyPoseController.HeadOf
		if headOf then
			rig.HeadPoint, rig.HeadWeight, rig.HeadNod = headOf(model)
		end
		local drinkOf = BodyPoseController.DrinkOf
		rig.Drink = if drinkOf then drinkOf(model) else nil
		local actedOf = BodyPoseController.ActedOf
		rig.Acted = if actedOf then actedOf(model) or 0 else 0
		local act = rig.Act
		if act then
			local want = act.Want
			local ease = 1 - math.exp(-Tune.ACT_RATE * dt)
			-- From rest it goes straight to where it is asked; already out, it swings there.
			if want then act.Turn = if act.Share < 0.05 then want else act.Turn:Lerp(want, ease) end
			act.Share += ((if want then 1 else 0) - act.Share) * ease
			if act.Look then
				rig.HeadPoint, rig.HeadWeight = act.Look, 1
			elseif not headOf then
				rig.HeadPoint, rig.HeadWeight = nil, 0
			end
		end
		local seatPose: Types.TSeatPose? = nil
		if not isHeld or heldBodies[model] == "Easing" then
			for _, seatOf in seats do
				if isHeld and not easedSeats[seatOf] then continue end
				seatPose = seatOf(model, -rig.LegYaw, held ~= nil)
				if seatPose then break end
			end
		end
		rig.SeatPose = seatPose
		rig.SeatFrame = if seatPose then seatPose.Frame else CFrame.identity
		if model == localCharacter then
			ownRide.Carry(model, if seatPose and rig.WantSeat > 0 then seatPose.Ride else nil)
			local ownLegs, ownSpread = ownRide.Legs(model)
			rig.OwnLegs = if ownLegs then bodyFit.Sized(ownLegs, scale) else nil
			rig.OwnSpread = ownSpread
		end
		local glide = rig.Glide
		if glide then
			-- Seated (a broom lent for Midnight Ride) or held, the glide gives way: its lift and tilt would hold the body
			-- off its seat.
			glide.Want = if gliders[model] ~= nil and not isHeld and rig.WantSeat <= 0 then 1 else 0
			local cue, strength = Glide.Step(glide, rig.Root, isOffFloor(model, rig), scale, dt, now)
			-- A body a scene hides (hiddenBodies) makes no sound or dust where it waits.
			local isHeard = not hiddenBodies.Is(model)
			if cue and isHeard then BodyPoseController.GlideCued:Fire(model, cue, strength) end
			local wings = glide.Wings
			if wings and isHeard then
				for index, told in wings.Cues do
					BodyPoseController.GlideCued:Fire(model, told, wings.Strengths[index])
				end
			end
		end
		local stampede = rig.Stampede
		if stampede then
			stampede.Want = if stampeders[model] and not isHeld then 1 else 0
			stepStampede(model, rig, stampede, dt, now)
		end
		Motion.Pose(rig)
	end

	steerWalkClip(if localCharacter then rigs[localCharacter] else nil)
end

-- A gliding body's empty hands: each arm hung about its shoulder as the glide swings it (+ pitch its hand back, +
-- roll its hand to the right), written over the clips by `share`. The turn is laid in the torso's frame about the
-- joint, so the Transform is that turn seen from the joint's own (rest) frame.
local function hangArm(rig: Types.TRig, joint: Motor6D, glide: Glide.TGlide, index: number, share: number)
	local rotation = rig.Bases[joint].Rotation
	local turn = CFrame.Angles(0, 0, glide.ArmRolls[index]) * CFrame.Angles(-glide.ArmPitch[index], 0, 0)
	joint.Transform = joint.Transform:Lerp(rotation:Inverse() * turn * rotation, share)
end

-- `joint` turned `turn` (in the torso's frame, about the joint) over what the clips wrote, by `share`.
local function splay(rig: Types.TRig, joint: Motor6D, turn: CFrame, share: number)
	local rotation = (rig.Bases[joint] or joint.C0).Rotation
	joint.Transform = joint.Transform:Lerp(rotation:Inverse() * turn * rotation, share)
end

-- A pancaked body, `share` of the way: its torso laid on its front on the floor (turned in the root's frame, about
-- its middle, and sunk to lie there), its arms flung up past its head and its legs apart, a starfish.
local function flatten(rig: Types.TRig, share: number)
	local rootJoint = rig.RootJoint
	local c0 = rootJoint.C0
	local laid = CFrame.new(0, -Tune.FLAT_DROP * rig.Scale * share, 0) * CFrame.Angles(-math.pi / 2 * share, 0, 0)
	rootJoint.Transform = c0:Inverse() * laid * c0 * rootJoint.Transform
	splay(rig, rig.Right, CFrame.Angles(0, 0, Tune.FLAT_ARMS), share)
	splay(rig, rig.Left, CFrame.Angles(0, 0, -Tune.FLAT_ARMS), share)
	local hips = rig.Hips
	if hips[1] then splay(rig, hips[1], CFrame.Angles(0, 0, Tune.FLAT_LEGS), share) end
	if hips[2] then splay(rig, hips[2], CFrame.Angles(0, 0, -Tune.FLAT_LEGS), share) end
end

local function animate()
	local localCharacter = LocalPlayer.Character
	-- Stopped, the local gun holds the aim it had (the frozen Yaw and Pitch) instead of the live crosshair.
	local target = if BodyPoseController.IsMatchHeld() then nil else BodyPoseController.Target
	local isFirstPerson = BodyPoseController.IsFirstPerson
	local camera = Workspace.CurrentCamera.CFrame.Position
	for model, rig in rigs do
		if isUnseen(model, rig, camera) then continue end
		-- Posed in this pass, it is drawn so after the physics step that follows.
		if takingOver[model] == false then takingOver[model] = true end
		-- Before anything else that writes a joint: the arms' grips and hold go over it.
		local stampede = rig.Stampede
		if stampede and rig.Humanoid.Health > 0 then Motion.Stampede(rig, stampede) end
		-- Seated or gliding, the walk and fall clips are taken off the legs, after the Animator has written them.
		local glide = rig.Glide
		local gliding = if glide then glide.Share else 0
		local offLegs = math.max(rig.Seat, gliding)
		if offLegs > 0 then
			for _, hip in rig.Hips do
				hip.Transform = hip.Transform:Lerp(CFrame.identity, offLegs)
			end
		end
		if glide and gliding > 0 and not rig.HasTool and rig.Humanoid.Health > 0 then
			hangArm(rig, rig.Right, glide, 1, gliding)
			hangArm(rig, rig.Left, glide, 2, gliding)
		end
		-- On a mount, both hands on its grips, over everything else.
		local gripOf = BodyPoseController.GripOf
		if gripOf and rig.Humanoid.Health > 0 then
			local right, left, up = gripOf(model)
			if right and left and up then
				Aim.Grip(rig, right, left, up, 1)
				continue
			end
		end
		-- Seated with empty hands, they hold the stick (its seat says how far: a gun in them is Aim.Hold's).
		local seatPose = rig.SeatPose
		if seatPose and seatPose.Hands > 0 and not rig.Handle and rig.Humanoid.Health > 0 then
			local share = seatPose.Hands * rig.Seat
			if seatPose.Arms then
				Aim.Lay(rig, seatPose.Arms, share)
			else
				Aim.Grip(rig, seatPose.RightHand, seatPose.LeftHand, seatPose.HandUp, share)
			end
		end
		local handle = rig.Handle
		if not handle or not handle.Parent or rig.Humanoid.Health <= 0 then continue end
		local isLocal = model == localCharacter
		Aim.Hold(rig, if isLocal and not rig.IsAhead then target else nil, isLocal and isFirstPerson)
		local act = rig.Act
		if act and act.Share > 0.01 then splay(rig, rig.Left, act.Turn, act.Share) end
	end

	-- Pancaked bodies last, over the clips and the hold.
	for model, rig in rigs do
		if rig.Flat <= 0 or isUnseen(model, rig, camera) then continue end
		flatten(rig, rig.Flat)
	end
end

ServerNetworkWeapons.Aims.On(function(aims)
	for _, aim in aims do
		local entity = CharacterCore.GetCharacterByInstanceId(aim.Character)
		local model = if entity then World:get(entity, Components.Model) else nil
		local rig = if model then rigs[model] else nil
		if not rig or model == LocalPlayer.Character then continue end
		rig.WantedPitch = aim.Pitch * ANGLE_SCALE
		-- Relayed as a world yaw; Aim turns it into the body's frame each frame.
		rig.WantedYaw = aim.Yaw * ANGLE_SCALE
	end
end)

BodyPoseController.OnCharacterAdded = function(character)
	local rig = buildRig(character, character.Humanoid)
	if not rig then return end
	rigs[character] = rig
	local winged = gliders[character]
	if winged ~= nil then BodyPoseController.Glide(character, true, winged) end
	if stampeders[character] then BodyPoseController.Stampede(character, true) end
end :: TCharacterEvents.OnCharacterAdded

BodyPoseController.OnCharacterRemoving = function(character)
	rigs[character] = nil
	takingOver[character] = nil
	gliders[character] = nil
	stampeders[character] = nil
	heldBodies[character] = nil
end :: TCharacterEvents.OnCharacterRemoving

BodyPoseController.OnSelfCharacterAdded = function(character)
	if walkConnection then walkConnection:Disconnect() end
	walkTrack = nil
	walkConnection = character.Humanoid.Animator.AnimationPlayed:Connect(function(track: AnimationTrack)
		local animation = track.Animation
		if animation and WALK_CLIP_NAMES[animation.Name] then walkTrack = track end
	end)
end :: TCharacterEvents.OnCharacterAdded

BodyPoseController.OnSelfCharacterRemoving = function()
	if walkConnection then walkConnection:Disconnect() end
	walkConnection = nil
	walkTrack = nil
end :: TCharacterEvents.OnCharacterRemoving

-- The arm a drink has, over whatever tool's own code posed it this frame (an axe in both hands). Connections fire
-- last-connected-first: made as this module loads, before any OnStart, it is the last to write.
RunService.PreSimulation:Connect(frameLabel("BodyPoseDrink", function()
	for _, rig in rigs do
		local drink = rig.Drink
		if drink and drink.Share > 0 then Aim.Left(rig, drink.Palm, drink.Share) end
	end
end))

BodyPoseController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("BodyPoseController1", render))
	RunService.PreSimulation:Connect(frameLabel("BodyPoseController2", animate))
end

-- How far up or down `model` looks (its smoothed aim, radians): a pair's arms go with it.
function BodyPoseController.PitchOf(model: Model): number
	local rig = rigs[model]
	return if rig then rig.Pitch else 0
end

return Ignis.Register(BodyPoseController)
