-- The young dragon as it is ridden (the Dragon Ride movement: PlanCosmetics.md section 8): under its rider's root and drawn
-- only (the body walks, jumps and is hit as any other), on the big dragon's own controller (dragonBody/Mount), what it throws
-- dragonMoveFx's. The rider sits on its shoulders through BodyPoseController's seat (SeatPose), empty hands on the two horns
-- there. Its model is ReplicatedStorage.Models.Dragon.YoungDragon (Assets/models/Abilities/Dragon/ride). Who rides is the
-- DragonMoves movement's word; toadRide.luau is the ride this one is made after.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local bodyFit = require(script.Parent.bodyFit)
local dragonMoveFx = require(script.Parent.dragonMoveFx)
local floorMap = require(script.Parent.floorMap)
local hiddenBodies = require(script.Parent.hiddenBodies)
local Mount = require(script.Parent.dragonBody.Mount)
local ownRide = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.ownRide)
local springStep = require(script.Parent.springStep)

local dragonRide = {}

local UP = Vector3.yAxis
local MAX_DT = 1 / 20

local Tune = table.freeze({
	-- A root's middle stands this far over its floor, at an avatar's own size.
	STAND = 3,
	-- The chest leaned over the horns with empty hands, and with a tool in them (degrees); how much of all it does about the
	-- dragon's going it does then, so a gun's arms are not thrown about; and the head held this much of it level.
	LEAN = 17,
	LEAN_HOLDING = 5,
	LEAN_RUN = 9,
	TILT_HOLDING = 0.5,
	TILT_EMPTY = 1,
	HEAD_LEVEL = 0.85,
	HANDS_RATE = 9,
	-- Its thighs: out and forward (degrees) round the shoulders, and their tops this far over the seat.
	SPLAY = 38,
	THIGH = 34,
	HIP_UP = 0.1,
	-- A rider's body gives to the seat's rise a moment late (a spring, radians a second), at most this far (studs).
	GIVE_FREQUENCY = 14,
	GIVE_DAMPING = 0.5,
	GIVE_MOST = 0.34,
	-- Up off the seat as it falls away under them, less than they sink into it; and what a full give folds of them: the chest
	-- on over the horns, the thighs up and out (degrees a stud).
	GIVE_UP = 0.24,
	GIVE_CHEST = 26,
	GIVE_THIGH = 55,
	GIVE_SPLAY = 22,
	-- The back rides the dragon's pitch a moment late and only by a part of it: it goes back as the shoulders come up.
	BACK_FREQUENCY = 13,
	BACK_DAMPING = 0.6,
	BACK_TAKES = 0.42,
	-- A stage's copy runs on the spot this long as it is put on, as if it went this fast (studs a second).
	SHOW_SECONDS = 2.6,
	SHOW_SPEED = 22,
	-- A copy moved further than this in a frame was put there.
	PUT_PAST = 3,
	-- A stair's step leaves the floor for a moment and climbs: in the air is rising faster than JUMP (studs a second), or off the
	-- floor this long (seconds).
	JUMP = 26,
	AIR_GRACE = 0.16,
	FLOOR_LOOK = 9,
	-- Further than FAR from the camera it is worked out every other frame, further than NEAR nothing is led round anything.
	FAR = 70,
	NEAR = 45,
	-- Faded past this, none of its effects are drawn.
	HIDDEN = 0.5,
	-- (toadRide's: a skinned mesh's Size is written as seldom as it can be.)
	FIT_STEP = 0.05,
	FIT_SETTLE = 0.1,
})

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
	Mount: Mount.TMount,
	Scale: number,
	SeenScale: number,
	ScaleChangedAt: number,
	SteppedAt: number,
	OffFor: number,
	IsAir: boolean,
	IsSkipped: boolean,
	HandsShare: number,
	Fade: number,
	-- A stage's copy: nothing thrown or sounded, running on the spot until ShowUntil (os.clock), Gone the way it went.
	IsStaged: boolean,
	ShowUntil: number,
	Gone: Vector3,
	LastAt: Vector3,
	-- The rider's own give: how far under the seat's place they are, and how fast.
	Give: number,
	GiveSpeed: number,
	SeatY: number?,
	Back: number,
	BackSpeed: number,
	-- Its back as it first stood (what first person holds still).
	RestBack: CFrame,
	IsLicking: boolean,
	Pose: TSeatPose,
}

local rides: { [Model]: TRide } = {}
local folder: Folder? = nil
local timeScale = 1
local seeds = 0
local lobbyParams: RaycastParams? = nil

-- Called as `character` sits on its dragon (true) or no longer does.
dragonRide.OnSeat = nil :: ((character: Model, isSeated: boolean) -> ())?
-- Called for each of its sounds, on its rider's `root`, how hard (0 to 1).
dragonRide.OnCue = nil :: ((root: BasePart, name: Mount.TCue, strength: number) -> ())?

local function ridesFolder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "RideDragons"
	made.Parent = Workspace
	folder = made
	return made
end

-- (toadRide's: the lobby is asked first, a theatre show makes a Workspace.Arena of its own.)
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

local function floorAt(x: number, z: number, fromY: number): number?
	local found = floorMap.Under(Vector3.new(x, fromY, z), Tune.FLOOR_LOOK, floorParams())
	return if found then found.Y else nil
end

local function yawOf(look: Vector3): number
	return math.atan2(-look.X, -look.Z)
end

local function newRide(character: Model, root: BasePart, stage: Instance?): TRide?
	seeds += 1
	local mount = Mount.New(stage or ridesFolder(), seeds * 7919 % 100003, if stage then nil else floorAt)
	-- The place lacks the model: asked again, it is found.
	if not mount.Skin.Model then
		Mount.Destroy(mount)
		return nil
	end
	local head = character:FindFirstChild("Head")
	local scale = bodyFit.Of(root)
	Mount.Hang(mount, root, Tune.STAND * scale, scale)
	mount.IsStaged = stage ~= nil
	return {
		Character = character,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		Root = root,
		Head = if head and head:IsA("BasePart") then head else nil,
		Mount = mount,
		Scale = scale,
		SeenScale = scale,
		ScaleChangedAt = 0,
		SteppedAt = os.clock() - 1 / 60,
		OffFor = 0,
		IsAir = false,
		IsSkipped = false,
		HandsShare = 1,
		Fade = 0,
		IsStaged = stage ~= nil,
		ShowUntil = if stage then os.clock() + Tune.SHOW_SECONDS else 0,
		Gone = Vector3.zero,
		LastAt = root.Position,
		Give = 0,
		GiveSpeed = 0,
		SeatY = nil,
		Back = 0,
		BackSpeed = 0,
		RestBack = Mount.RestSeat(1) - UP * Tune.STAND,
		IsLicking = false,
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
			Ride = "DragonRide",
		},
	}
end

local function endLick(ride: TRide)
	if not ride.IsLicking then return end
	ride.IsLicking = false
	dragonMoveFx.LickEnd(ride)
end

local function drop(ride: TRide)
	rides[ride.Character] = nil
	endLick(ride)
	Mount.Destroy(ride.Mount)
	local onSeat = dragonRide.OnSeat
	if onSeat then onSeat(ride.Character, false) end
end

-- What it did this frame, heard, and seen unless `isHidden`.
local function tell(ride: TRide, isHidden: boolean)
	local mount, scale = ride.Mount, ride.Scale
	local onCue = dragonRide.OnCue
	for index, name in mount.Cues do
		local strength, at = mount.Strengths[index], mount.Places[index]
		if onCue then onCue(ride.Root, name, strength) end
		if isHidden then continue end
		if name == "Step" then
			dragonMoveFx.Step(at, strength, scale)
		elseif name == "Land" then
			dragonMoveFx.Land(at, strength, scale)
		elseif name == "Jump" then
			dragonMoveFx.Gust(at, 1, scale)
		end
	end
	local _, burning = Mount.Mouth(mount)
	if burning > 0.05 and not isHidden then
		if ride.IsLicking then return end
		ride.IsLicking = true
		dragonMoveFx.Lick(ride, function()
			local mouth = Mount.Mouth(mount)
			return mouth
		end, scale)
	else
		endLick(ride)
	end
end

-- The rider's pose on it: `seat` (a body's facing, its hips' place) in the root's space, its legs turned `legTurn`.
local function writePose(ride: TRide, seat: CFrame, legTurn: number)
	local pose, scale, hands, mount = ride.Pose, ride.Scale, ride.HandsShare, ride.Mount
	-- The torso takes a part of its tilt and none of its turn: the body faces its aim, its legs the dragon.
	local share = Tune.TILT_HOLDING + (Tune.TILT_EMPTY - Tune.TILT_HOLDING) * hands
	local roll = math.asin(math.clamp(seat.RightVector.Y, -1, 1)) * 0.75 * share
	local pitch = ride.Back * share
	local give = ride.Give
	local run = mount.Mind.Run
	local lean = (Tune.LEAN + Tune.LEAN_RUN * run) * hands
		+ (Tune.LEAN_HOLDING + 0.4 * Tune.LEAN_RUN * run) * (1 - hands)
		+ Tune.GIVE_CHEST * give * share
	local way = CFrame.Angles(0, yawOf(seat.LookVector), 0)
	local frame = CFrame.new(seat.Position - UP * give * scale)
		* way
		* CFrame.Angles(pitch, 0, roll)
		* way:Inverse()
		* CFrame.Angles(-math.rad(lean), 0, 0)
		* CFrame.new(0, scale, 0)
	pose.Frame = frame
	pose.Nod = (math.rad(lean) - pitch) * Tune.HEAD_LEVEL
	pose.Look = math.clamp(mount.Mind.Turning * 0.05, -0.3, 0.3) * hands
	pose.Hands = hands

	-- Each leg round the shoulders: where it is against where it would hang on a body carried in `frame`.
	local undo = (frame * CFrame.Angles(0, legTurn, 0)):Inverse()
	local drawn = pose.Legs :: { CFrame }
	for index = 1, 2 do
		local side = if index == 1 then 1 else -1
		local leg = seat
			* CFrame.new(0.5 * side * scale, (Tune.HIP_UP - give * 0.6) * scale, 0)
			* CFrame.Angles(0, 0, math.rad(Tune.SPLAY + Tune.GIVE_SPLAY * give) * side)
			* CFrame.Angles(math.rad(Tune.THIGH + Tune.GIVE_THIGH * give), 0, 0)
			* CFrame.new(0, -scale, 0)
		drawn[index] = undo * leg * CFrame.new(-0.5 * side * scale, 2 * scale, 0)
	end

	pose.LeftHand, pose.RightHand = Mount.Grips(mount)
	pose.HandUp = (ride.Root.CFrame * frame).UpVector
end

-- `frame` with its distances grown `scale` times.
local function grown(frame: CFrame, scale: number): CFrame
	return if scale == 1 then frame else frame.Rotation + frame.Position * scale
end

-- What `character`'s body is drawn with on its dragon this frame (BodyPoseController's seats), nil for a body on none; the
-- dragon itself is moved here, in the same frame as the body. `legTurn`: its legs' turn under it (+ to its left), the way the
-- dragon goes; `isHolding` a tool, its hands leave the horns.
function dragonRide.SeatPose(character: Model, legTurn: number, isHolding: boolean?): TSeatPose?
	local ride = rides[character]
	if not ride then return nil end
	local root, mount = ride.Root, ride.Mount
	local away = (Workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude
	ride.IsSkipped = not ride.IsSkipped and not ride.IsStaged and away > Tune.FAR
	if ride.IsSkipped then return ride.Pose end

	local now = os.clock()
	local dt = math.min(now - ride.SteppedAt, MAX_DT) * timeScale
	ride.SteppedAt = now
	if dt <= 0 then return ride.Pose end

	local scale = bodyFit.Of(root)
	if scale ~= ride.SeenScale then
		ride.SeenScale = scale
		ride.ScaleChangedAt = now
	end
	local off = math.abs(scale - ride.Scale)
	if off >= Tune.FIT_STEP or (off > 0 and now - ride.ScaleChangedAt >= Tune.FIT_SETTLE) then
		ride.Scale = scale
		Mount.Hang(mount, root, Tune.STAND * scale, scale)
	end
	scale = ride.Scale

	local rootFrame = root.CFrame
	local floor = rootFrame.Position - UP * Tune.STAND * scale
	local look = yawOf(rootFrame.LookVector)
	local velocity, isOffFloor = Vector3.zero, false
	if ride.IsStaged then
		-- One its stage walks somewhere goes as it is carried.
		local moved = rootFrame.Position - ride.LastAt
		ride.LastAt = rootFrame.Position
		if moved.Magnitude > 0.01 and moved.Magnitude < Tune.PUT_PAST then
			velocity = moved / dt
		elseif now < ride.ShowUntil then
			velocity = CFrame.Angles(0, look, 0).LookVector * Tune.SHOW_SPEED * scale
			ride.Gone += velocity * dt
		end
	else
		velocity = root.AssemblyLinearVelocity
		local humanoid = ride.Humanoid
		if humanoid then
			local state = humanoid:GetState()
			local isOff = state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall
			ride.OffFor = if isOff then ride.OffFor + dt else 0
			ride.IsAir = isOff and (ride.IsAir or velocity.Y > Tune.JUMP or ride.OffFor > Tune.AIR_GRACE)
			isOffFloor = ride.IsAir
		end
	end
	ride.HandsShare += ((if isHolding then 0 else 1) - ride.HandsShare) * (1 - math.exp(-Tune.HANDS_RATE * dt))

	local isOwn = ownRide.IsShown(character)
	Mount.Step(mount, dt, floor + ride.Gone, velocity, look + legTurn, look, isOffFloor, scale, isOwn, away < Tune.NEAR)
	-- On a stage it goes nowhere: its feet run under it.
	if ride.IsStaged then
		mount.Root -= ride.Gone
	end
	Mount.Draw(mount)
	local seat = rootFrame:Inverse() * Mount.Seat(mount)

	-- A body gives: the seat rises under it, and it follows a moment later.
	local seatY = seat.Position.Y / scale
	local last = ride.SeatY or seatY
	ride.SeatY = seatY
	local give, speed =
		springStep(ride.Give + (seatY - last), ride.GiveSpeed, 0, Tune.GIVE_FREQUENCY, Tune.GIVE_DAMPING, dt)
	ride.GiveSpeed = speed
	ride.Give = math.clamp(give, -Tune.GIVE_UP, Tune.GIVE_MOST)
	local back = math.asin(math.clamp(seat.LookVector.Y, -1, 1)) * Tune.BACK_TAKES
	ride.Back, ride.BackSpeed = springStep(ride.Back, ride.BackSpeed, back, Tune.BACK_FREQUENCY, Tune.BACK_DAMPING, dt)
	writePose(ride, seat, legTurn)

	-- Its rider's own first person has it lower and steadier (ownRide): what it throws goes with it.
	local held = seat.Rotation + seat.Position / scale
	local shift = ownRide.Shift(character, held, ride.RestBack)
	if shift then Mount.Draw(mount, rootFrame * grown(shift, scale) * rootFrame:Inverse()) end

	-- First person hides the body by its parts' LocalTransparencyModifier; what carries it stays (ownRide).
	local head = ride.Head
	local fade = ownRide.Fade(character, if head then head.LocalTransparencyModifier else 0)
	if fade ~= ride.Fade then
		ride.Fade = fade
		for _, mesh in mount.Skin.Skins do
			mesh.LocalTransparencyModifier = fade
		end
	end
	if ride.IsStaged or hiddenBodies.Is(character) then
		endLick(ride)
		return ride.Pose
	end
	tell(ride, fade >= Tune.HIDDEN)
	return ride.Pose
end

local function put(character: Model, stage: Instance?): TRide?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return nil end
	local made = newRide(character, root, stage)
	if not made then return nil end
	rides[character] = made
	local onSeat = dragonRide.OnSeat
	if onSeat then onSeat(character, true) end
	return made
end

-- A dragon under `character` (up and shown). Nothing while the place lacks the model.
function dragonRide.Wear(character: Model)
	local ride = rides[character]
	if ride then
		local model = ride.Mount.Skin.Model
		if model and model.Parent then return end
		drop(ride)
	end
	put(character)
end

-- `character`'s dragon gone; `isPuffed`: in its own smoke (its rider went down).
function dragonRide.Unwear(character: Model, isPuffed: boolean?)
	local ride = rides[character]
	if not ride then return end
	if isPuffed and ride.Root.Parent and ride.Fade < Tune.HIDDEN and not hiddenBodies.Is(character) then
		dragonMoveFx.Gone(ride.Root.Position, ride.Scale)
	end
	drop(ride)
end

function dragonRide.IsRidden(character: Model): boolean
	return rides[character] ~= nil
end

-- A dragon under `character`, a copy of an avatar standing on a stage, made in `folderOn` (the copy's own, so it goes with
-- it): it runs on the spot a moment, then stands, with nothing thrown or sounded.
function dragonRide.Stage(character: Model, folderOn: Instance)
	if rides[character] then return end
	local made = put(character, folderOn)
	if not made then return end
	character.Destroying:Once(function()
		if rides[character] == made then drop(made) end
	end)
end

-- Once a frame: the match's time scale.
function dragonRide.Step(scale: number)
	timeScale = scale
	for character, ride in rides do
		if not character.Parent and not ride.IsStaged then drop(ride) end
	end
end

return dragonRide
