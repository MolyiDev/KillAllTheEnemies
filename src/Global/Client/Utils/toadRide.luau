-- The Mandrake's toad as it is ridden (the Toad Ride movement: PlanCosmetics.md section 8): its model welded under its
-- rider's root and drawn only (the body walks, jumps and is hit as any other), hopping as toadHop says on its own bones,
-- its water and prints toadRideFx's. The rider sits on it through BodyPoseController's seat (SeatPose), holding its brow
-- horns with empty hands. Its model is ReplicatedStorage.Models.RideToad (Assets/models/Abilities/RideToad), skinned on
-- 19 bones this module writes: it has no Animator. Who rides is the ToadRide movement's word; a shop show's hero rides
-- one of its own (Drive), drawn in the show's world (SetWorld, for the card's copy of this module).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local bodyFit = require(script.Parent.bodyFit)
local hiddenBodies = require(script.Parent.hiddenBodies)
local ownRide = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.ownRide)
local toadHop = require(script.Parent.toadHop)
local toadRideFx = require(script.Parent.toadRideFx)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local toadRide = {}

local UP = Vector3.yAxis
local TURNED = CFrame.Angles(0, math.pi, 0)
local MAX_DT = 1 / 20

local Tune = table.freeze({
	-- A root's middle stands this far over its floor, at an avatar's own size.
	STAND = 3,
	-- The chest leaned over the horns with empty hands, and with a tool in them (degrees); how much of the toad's own
	-- tilt it takes then, so a gun's arms are not thrown about; and the head held this much of it level.
	LEAN = 22,
	LEAN_HOLDING = 5,
	TILT_HOLDING = 0.45,
	HEAD_LEVEL = 0.85,
	HANDS_RATE = 9,
	-- Its thighs: out and forward (degrees) round the toad's barrel, and their tops this far over the seat.
	SPLAY = 56,
	THIGH = 20,
	HIP_UP = 0.12,
	-- A stage's copy hops on the spot this long as it is put on, as if it went this fast (studs a second).
	SHOW_SECONDS = 2.6,
	SHOW_SPEED = 22,
	-- The floor under a landing is looked for from the root down this far.
	FLOOR_LOOK = 7,
	-- A landing's paws on the floor, ahead of the body and out of it: the feet, off a hop and off a jump, and the hands.
	FOOT = Vector3.new(1.95, 0, -0.75),
	FOOT_SLAM = Vector3.new(1.95, 0, -0.95),
	HAND = Vector3.new(2.2, 0, 1.5),
	FOOT_TURN = 14,
	-- Further than FAR from the camera it is worked out every other frame.
	FAR = 70,
	-- Drawn away in a splash this hard as its rider goes down.
	GONE = 1.1,
	-- A driven body (a show's) is off its floor once its feet are this far over it, and was put somewhere else (never
	-- went there) when its root moves more than this in a frame (both at an avatar's size).
	OFF_FLOOR = 0.4,
	PUT_PAST = 6,
	-- Faded past this, none of its effects are drawn.
	HIDDEN = 0.5,
	-- A rider growing (bodyScale: an ultimate, GIANT) has the toad grown to it once the size has moved FIT_STEP, and
	-- exactly once it has held still FIT_SETTLE seconds: each ScaleTo writes the skinned toad's Size, which rebuilds its
	-- cluster (performance/17), and the rider is written every 0.02 to 0.03 of its size, so a finer step grew the toad
	-- at every one. Lagging FIT_STEP behind sinks the seat FIT_STEP x STAND (0.15 studs) for a few frames of a fast
	-- growth.
	FIT_STEP = 0.05,
	FIT_SETTLE = 0.1,
})

-- Its back where its rider sits, facing as they do, and where that is as the toad stands: what its rider's own first person
-- holds still under them (ownRide).
local STANDS = CFrame.new(0, -Tune.STAND, 0)
local UNSTANDS = STANDS:Inverse()
local ON_BACK = CFrame.new(0, 2.43, -0.15) * TURNED
local REST_BACK: CFrame
do
	local frames: { [string]: CFrame } = {}
	toadHop.Frames(toadHop.REST, nil, frames)
	REST_BACK = STANDS * TURNED * frames.Body * ON_BACK
end

-- What BodyPoseController takes of a seat (its Types' TSeatPose).
export type TSeatPose = {
	Frame: CFrame,
	Chest: number,
	Nod: number,
	Look: number,
	Kicks: { number },
	Hands: number,
	RightHand: Vector3,
	LeftHand: Vector3,
	HandUp: Vector3,
	Legs: { CFrame }?,
	Ride: string?,
}

type TRide = {
	Character: Model,
	Humanoid: Humanoid?,
	Root: BasePart,
	Head: BasePart?,
	Model: Model,
	Mesh: BasePart,
	Weld: Weld,
	RootBone: Bone,
	Bones: { [string]: Bone },
	-- The model's own place of its mesh against its floor, at size 1, and the size it is at.
	MeshAt: CFrame,
	Scale: number,
	-- Its rider's size as last read, and when it last changed (os.clock).
	SeenScale: number,
	ScaleChangedAt: number,
	Toad: toadHop.TToad,
	Transforms: { [string]: CFrame },
	Stream: toadRideFx.TStream,
	Feet: { CFrame },
	Paws: { Vector3 },
	Toes: { Vector3 },
	SteppedAt: number,
	IsSkipped: boolean,
	HandsShare: number,
	Fade: number,
	-- A stage's copy: nothing thrown or sounded, hopping on the spot until ShowUntil (os.clock).
	IsStaged: boolean,
	ShowUntil: number,
	-- A show's body, its root moved by its code: its motion read off the root's moves (LastAt, the last frame's).
	IsDriven: boolean,
	LastAt: Vector3,
	-- How it moved this frame (studs a second, at an avatar's size).
	Velocity: Vector3,
	Pose: TSeatPose,
}

local rides: { [Model]: TRide } = {}
local folder: Folder? = nil
local timeScale = 1
local seeds = 0
local lobbyParams: RaycastParams? = nil
-- The floor of the world it draws in: the Workspace's, found by casting, or a shop card's, flat at this height
-- (SetWorld).
local flatFloor: number? = nil

-- Called as `character` sits on its toad (true) or no longer does.
toadRide.OnSeat = nil :: ((character: Model, isSeated: boolean) -> ())?
-- Called for each of the toad's sounds, on its rider's `root`, how hard (1 a whole hop's).
toadRide.OnCue = nil :: ((root: BasePart, name: toadHop.TCue, strength: number) -> ())?

local function ridesFolder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "RideToads"
	made.Parent = Workspace
	folder = made
	return made
end

-- What a landing's floor is found with: the lobby's map where there is one, else the arena (nil, sightCast's own).
-- The lobby is asked first: a theatre show makes a Workspace.Arena of its own while it plays, with no floor in it.
local function floorParams(): RaycastParams?
	local found = lobbyParams
	if found then return found end
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { lobby }
	lobbyParams = params
	return params
end

-- The floor under `at` within `look` studs, and its normal; nil over none (a card's floor is flat at its height).
local function floorUnder(at: Vector3, look: number): (Vector3?, Vector3)
	local flat = flatFloor
	if flat then
		if at.Y - flat > look then return nil, UP end
		return Vector3.new(at.X, flat, at.Z), UP
	end
	local hit = sightCast(at, -UP * look, floorParams())
	if not hit then return nil, UP end
	return hit.Position, hit.Normal
end

-- `frame` with its distances grown `scale` times.
local function grown(frame: CFrame, scale: number): CFrame
	return if scale == 1 then frame else frame.Rotation + frame.Position * scale
end

-- The toad laid on its body's floor again, for a body now `scale` times an avatar's size.
local function fit(ride: TRide, scale: number)
	ride.Scale = scale
	ride.Model:ScaleTo(scale)
	ride.Weld.C0 = CFrame.new(0, -Tune.STAND * scale, 0) * grown(ride.MeshAt, scale)
end

-- A toad under `character` made in `stage` (the Workspace's own folder when nil); `isDriven`: a show's body, which
-- moves its root by CFrame, so the toad is placed under it each frame (a weld to it may not be solved there).
local function newRide(character: Model, root: BasePart, stage: Instance?, isDriven: boolean?): TRide?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local template = if models then models:FindFirstChild("RideToad") else nil
	if not template or not template:IsA("Model") then return nil end
	local model = template:Clone()
	local mesh = model:FindFirstChild("Toad")
	if not mesh or not mesh:IsA("BasePart") then
		model:Destroy()
		return nil
	end

	local bones = {}
	for _, bone in mesh:GetDescendants() do
		if bone:IsA("Bone") then bones[bone.Name] = bone end
	end
	local meshAt = mesh.CFrame
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = root, mesh
	weld.Enabled = not isDriven
	weld.Parent = mesh
	mesh.Anchored = isDriven == true
	seeds += 1
	local head = character:FindFirstChild("Head")
	local ride: TRide = {
		Character = character,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		Root = root,
		Head = if head and head:IsA("BasePart") then head else nil,
		Model = model,
		Mesh = mesh,
		Weld = weld,
		RootBone = bones.Root,
		Bones = bones,
		MeshAt = meshAt,
		Scale = 1,
		SeenScale = 1,
		ScaleChangedAt = 0,
		Toad = toadHop.New(seeds * 7919 % 100003),
		Transforms = {},
		Stream = toadRideFx.NewStream(),
		Feet = {},
		Paws = {},
		Toes = {},
		SteppedAt = os.clock(),
		IsSkipped = false,
		HandsShare = 1,
		Fade = 0,
		IsStaged = stage ~= nil and not isDriven,
		ShowUntil = if stage and not isDriven then os.clock() + Tune.SHOW_SECONDS else 0,
		IsDriven = isDriven == true,
		LastAt = root.Position,
		Velocity = Vector3.zero,
		Pose = {
			Frame = CFrame.identity,
			Chest = 0,
			Nod = 0,
			Look = 0,
			Kicks = { 0, 0 },
			Hands = 0,
			RightHand = root.Position,
			LeftHand = root.Position,
			HandUp = UP,
			Legs = { CFrame.identity, CFrame.identity },
			Ride = "ToadRide",
		},
	}
	fit(ride, bodyFit.Of(root))
	model.Parent = stage or ridesFolder()
	return ride
end

local function drop(ride: TRide)
	rides[ride.Character] = nil
	toadRideFx.DropStream(ride.Stream)
	ride.Model:Destroy()
	local onSeat = toadRide.OnSeat
	if onSeat then onSeat(ride.Character, false) end
end

-- The toad's floor in the world (its own space's origin, its front its way).
local function placeOf(ride: TRide, inRoot: CFrame): CFrame
	return ride.Root.CFrame * CFrame.new(0, -Tune.STAND * ride.Scale, 0) * inRoot
end

-- What the toad did this frame, heard, and seen unless `isHidden`.
local function tell(ride: TRide, place: CFrame, isHidden: boolean)
	local toad, scale = ride.Toad, ride.Scale
	if #toad.Cues == 0 then return end
	local onCue = toadRide.OnCue
	local frames = toad.Frames
	for index, name in toad.Cues do
		local strength = toad.Strengths[index]
		if onCue then onCue(ride.Root, name, strength) end
		local isLanding = name == "Land" or name == "Slam"
		if isHidden and not isLanding then continue end
		if isLanding then
			local floor, normal = floorUnder(ride.Root.Position, Tune.FLOOR_LOOK * scale)
			if not floor then continue end
			local lift = UP * (floor.Y - place.Position.Y)
			local foot = if name == "Land" then Tune.FOOT else Tune.FOOT_SLAM
			for paw = 1, 2 do
				local mirror = Vector3.new(if paw == 1 then 1 else -1, 1, 1)
				local at = place * (foot * mirror * scale) + lift
				local way = (place * CFrame.Angles(0, math.rad(Tune.FOOT_TURN) * mirror.X, 0)).ZVector
				ride.Feet[paw] = CFrame.lookAlong(at, way)
				ride.Paws[paw] = at
				ride.Paws[paw + 2] = place * (Tune.HAND * mirror * scale) + lift
			end
			local heart = place.Position + lift
			if isHidden then
				toadRideFx.Press(normal, ride.Feet)
			elseif name == "Land" then
				toadRideFx.Land(heart, normal, strength, ride.Paws, ride.Feet)
			else
				toadRideFx.Slam(heart, normal, strength, ride.Paws, ride.Feet)
			end
		elseif name == "Shove" or name == "Jump" then
			local velocity = ride.Velocity
			local flat = Vector3.new(velocity.X, 0, velocity.Z)
			local back = if flat.Magnitude > 1 then -flat.Unit else UP
			toadRideFx.Shove(ride.Toes, back, if name == "Jump" then 1.8 else strength)
		elseif name == "Croak" then
			local mouth = place * (frames.Jaw * Vector3.new(0, 1.2, 3.1) * scale)
			toadRideFx.Croak(CFrame.lookAlong(mouth, place.ZVector), false)
		elseif name == "Pop" then
			local young = place * grown(frames.Toadlet * CFrame.new(0.58, 2.2, -1.68), scale)
			local way = (young * CFrame.Angles(0, math.rad(158), 0)).ZVector
			toadRideFx.Croak(CFrame.lookAlong(young.Position + way * 0.5, way), true)
		end
	end
end

-- The rider's pose on the toad, whose place in the root's space is `inRoot` (its floor's), its legs turned `legTurn`.
local function writePose(ride: TRide, inRoot: CFrame, place: CFrame, legTurn: number)
	local toad, pose, scale, hands = ride.Toad, ride.Pose, ride.Scale, ride.HandsShare
	local seatAt, chest, nod, look, legs = toadHop.Rider(toad)
	local floor = CFrame.new(0, -Tune.STAND * scale, 0)
	-- The seat as a body faces (the toad's front its -Z), in the root's space.
	local seat = floor * inRoot * grown(seatAt, scale) * TURNED

	-- The torso takes the toad's tilt but not its turn: the body faces its aim, its legs the toad.
	local heading = legTurn - toad.Behind
	local tilt = seat.Rotation * CFrame.Angles(0, -heading, 0)
	tilt = CFrame.identity:Lerp(tilt, Tune.TILT_HOLDING + (1 - Tune.TILT_HOLDING) * hands)
	local lean = (Tune.LEAN + chest) * hands + (Tune.LEAN_HOLDING + chest * Tune.TILT_HOLDING) * (1 - hands)
	local frame = CFrame.new(seat.Position) * tilt * CFrame.Angles(-math.rad(lean), 0, 0) * CFrame.new(0, scale, 0)
	pose.Frame = frame
	local level = math.rad(lean) - math.asin(math.clamp(tilt.LookVector.Y, -1, 1)) * (1 - hands)
	pose.Nod = level * Tune.HEAD_LEVEL - math.rad(nod) * (0.4 + 0.6 * hands)
	pose.Look = math.rad(look) * hands
	pose.Hands = hands

	-- Each leg round the barrel: where it is against where it would hang on a body carried in `frame`.
	local undo = (frame * CFrame.Angles(0, legTurn, 0)):Inverse()
	local drawn = pose.Legs :: { CFrame }
	for index = 1, 2 do
		local side = if index == 1 then 1 else -1
		local leg = seat
			* CFrame.new(0.5 * side * scale, Tune.HIP_UP * scale, 0)
			* CFrame.Angles(0, 0, math.rad(Tune.SPLAY + legs) * side)
			* CFrame.Angles(math.rad(Tune.THIGH + legs * 0.4), 0, 0)
			* CFrame.new(0, -scale, 0)
		drawn[index] = undo * leg * CFrame.new(-0.5 * side * scale, 2 * scale, 0)
	end

	-- The toad's +x is its rider's left.
	local left, right = toadHop.Grips(toad)
	pose.RightHand = place * (right * scale)
	pose.LeftHand = place * (left * scale)
	pose.HandUp = (ride.Root.CFrame * frame).UpVector
end

-- How a driven body moved over the last `elapsed` seconds (studs a second, at an avatar's size: nothing when it was put
-- somewhere rather than went there), and whether it is off its floor.
local function driven(ride: TRide, elapsed: number, scale: number): (Vector3, boolean)
	local at = ride.Root.Position
	local moved = at - ride.LastAt
	ride.LastAt = at
	local velocity = if moved.Magnitude > Tune.PUT_PAST * scale then Vector3.zero else moved / (elapsed * scale)
	local floor = floorUnder(at, Tune.FLOOR_LOOK * scale)
	return velocity, floor == nil or at.Y - Tune.STAND * scale - floor.Y > Tune.OFF_FLOOR * scale
end

-- What `character`'s body is drawn with on its toad this frame (BodyPoseController's seats), nil for a body on none; the
-- toad itself is moved here, in the same frame as the body. `legTurn`: its legs' turn under it (+ to its left), which
-- the toad takes; `isHolding` a tool, its hands leave the horns.
function toadRide.SeatPose(character: Model, legTurn: number, isHolding: boolean?): TSeatPose?
	local ride = rides[character]
	if not ride then return nil end
	local root = ride.Root
	ride.IsSkipped = not ride.IsSkipped
		and not ride.IsStaged
		and not ride.IsDriven
		and (Workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude > Tune.FAR
	if ride.IsSkipped then return ride.Pose end

	local now = os.clock()
	local elapsed = now - ride.SteppedAt
	local dt = math.min(elapsed, MAX_DT) * timeScale
	ride.SteppedAt = now
	if dt <= 0 then return ride.Pose end

	local humanoid, toad = ride.Humanoid, ride.Toad
	local scale = bodyFit.Of(root)
	if scale ~= ride.SeenScale then
		ride.SeenScale = scale
		ride.ScaleChangedAt = now
	end
	local off = math.abs(scale - ride.Scale)
	if off >= Tune.FIT_STEP or (off > 0 and now - ride.ScaleChangedAt >= Tune.FIT_SETTLE) then fit(ride, scale) end
	local rootFrame = root.CFrame
	if ride.IsDriven then ride.Mesh.CFrame = rootFrame * ride.Weld.C0 end
	local look = rootFrame.LookVector
	local velocity, isOffFloor = Vector3.zero, false
	if ride.IsStaged then
		local flat = Vector3.new(look.X, 0, look.Z)
		if now < ride.ShowUntil and flat.Magnitude > 0.01 then velocity = flat.Unit * Tune.SHOW_SPEED end
	elseif ride.IsDriven then
		velocity, isOffFloor = driven(ride, elapsed, scale)
	else
		velocity = root.AssemblyLinearVelocity / scale
		if humanoid then
			local state = humanoid:GetState()
			isOffFloor = state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall
		end
	end
	ride.Velocity = velocity
	ride.HandsShare += ((if isHolding then 0 else 1) - ride.HandsShare) * (1 - math.exp(-Tune.HANDS_RATE * dt))

	toadHop.Step(toad, velocity, math.atan2(-look.X, -look.Z) + legTurn, isOffFloor, dt)
	local inRoot = CFrame.Angles(0, legTurn, 0) * grown(toad.Frame, scale)
	-- Its rider's own first person may have it lower, or its head ducked (ownRide): what it throws goes with it.
	local back = STANDS * CFrame.Angles(0, legTurn, 0) * toad.Frame * toad.Frames.Body * ON_BACK
	local shift, ducks = ownRide.Shift(character, back, REST_BACK), ownRide.Ducks(character)
	-- (Told about the root, taken to the toad's floor under it, which its bones go by.)
	local drawn = if shift then grown(UNSTANDS * shift * STANDS, scale) * inRoot else inRoot
	ride.RootBone.Transform = drawn
	toadHop.Transforms(toad.Frames, ride.Transforms)
	local bones = ride.Bones
	for name, transform in ride.Transforms do
		local duck = if ducks then ducks[name] else nil
		bones[name].Transform = grown(if duck then transform * duck else transform, scale)
	end
	local place = placeOf(ride, drawn)
	writePose(ride, inRoot, place, legTurn)

	-- First person hides the body by its parts' LocalTransparencyModifier; what carries it stays (ownRide).
	local head = ride.Head
	local fade = ownRide.Fade(character, if head then head.LocalTransparencyModifier else 0)
	if fade ~= ride.Fade then
		ride.Fade = fade
		ride.Mesh.LocalTransparencyModifier = fade
	end
	if ride.IsStaged or hiddenBodies.Is(character) then return ride.Pose end

	local frames = toad.Frames
	ride.Toes[1] = place * (frames.FootR * Vector3.new(0, -0.2, 1.4) * scale)
	ride.Toes[2] = place * (frames.FootL * Vector3.new(0, -0.2, 1.4) * scale)
	local isHidden = fade >= Tune.HIDDEN
	tell(ride, place, isHidden)
	local isUp = toad.Mode == "Jump" or (toad.Mode == "Hop" and toad.Time > toad.Gait.OffAt)
	toadRideFx.Stream(
		ride.Stream,
		isUp and not isHidden,
		ride.Toes,
		place * (frames.Bud * Vector3.new(0, 3, 3.4) * scale)
	)
	return ride.Pose
end

-- A toad under `character` (up and shown). Nothing while the place lacks the model: asked again, it is found.
function toadRide.Wear(character: Model)
	local ride = rides[character]
	if ride then
		if ride.Model.Parent then return end
		drop(ride)
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local made = newRide(character, root)
	if not made then return end
	rides[character] = made
	local onSeat = toadRide.OnSeat
	if onSeat then onSeat(character, true) end
end

-- `character`'s toad gone; `isSplashed`: into the floor, in a splash (its rider went down).
function toadRide.Unwear(character: Model, isSplashed: boolean?)
	local ride = rides[character]
	if not ride then return end
	local root = ride.Root
	if isSplashed and root.Parent and ride.Fade < Tune.HIDDEN and not hiddenBodies.Is(character) then
		local at = root.Position - UP * (Tune.STAND - 0.1) * ride.Scale
		toadRideFx.Slam(at, UP, Tune.GONE, {}, {})
	end
	drop(ride)
end

-- A toad under `character`, a copy of an avatar standing on a stage, made in `folderOn` (the copy's own, so it goes with
-- it): it hops on the spot a moment, then stands, with nothing thrown or sounded.
function toadRide.Stage(character: Model, folderOn: Instance)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or rides[character] then return end
	local made = newRide(character, root, folderOn)
	if not made then return end
	rides[character] = made
	local onSeat = toadRide.OnSeat
	if onSeat then onSeat(character, true) end
	character.Destroying:Once(function()
		local ride = rides[character]
		if ride == made then drop(ride) end
	end)
end

-- A toad under `character`, a show's body its code carries (its root moved by CFrame, never pushed), made in
-- `folderOn`: it sits, hops, lands and croaks as the root's moves say, with all a player's toad throws, its seat told
-- through OnSeat. Let go with Unwear.
function toadRide.Drive(character: Model, folderOn: Instance)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or rides[character] then return end
	local made = newRide(character, root, folderOn, true)
	if not made then return end
	rides[character] = made
	local onSeat = toadRide.OnSeat
	if onSeat then onSeat(character, true) end
end

-- What its toads throw drawn in `root` (a shop card's WorldModel) as `camera` sees it, their floor flat at height
-- `floor`. For the card's own copy of this module (its toads are Drive's, in the folder that is handed): the game's
-- draws in the Workspace.
function toadRide.SetWorld(root: WorldRoot, camera: Camera, floor: number)
	flatFloor = floor
	toadRideFx.SetWorld(root, camera)
end

-- Once a frame: the match's time scale, and the effects' own clock.
function toadRide.Step(scale: number)
	timeScale = scale
	toadRideFx.Step()
	for character, ride in rides do
		if not character.Parent and not ride.IsStaged then drop(ride) end
	end
end

return toadRide
