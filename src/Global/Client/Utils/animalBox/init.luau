-- The Animal Box's looks on a body (TCosmetic.Animal: PlanCosmeticBoxes.md), hosted by EquipmentWearController as the auras are. This reads
-- the body once a frame (how it goes, turns, jumps and lands, a blow, a coin, a boss: Cue, SetBoss) and steps every look it wears by it
-- (Motions/<Name>), each on its own joints (Rig, Told/<Name>). Its models are ReplicatedStorage.Models.AnimalBox's and are drawn in the
-- body's worn folder, so what hides or copies a body covers them; what they throw is in a folder beside, out of the world while the body
-- is far, hidden or in its own first person, where only the ride that carries it is seen (ownRide).
-- Four of them move the body itself (RIDES: a movement's look): their motion lays the whole body out (Motion.Body), told to
-- BodyPoseController as a seat (SeatPose), as the toad's is, so the arms stay a gun's while one is held.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local ownRide = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.ownRide)
local Rig = require(script.Rig)

local Tune = table.freeze({
	-- Studs a second (on a body of an avatar's own size) of a full run, and a step's length.
	RUN = 14,
	STEP = 5.4,
	-- How fast a change of speed and of turn is taken, and a boss's coming and going (a second).
	RUN_RATE = 12,
	TURN_RATE = 14,
	-- Rising this fast (studs a second) this soon after leaving the floor is a jump; falling off an edge is not.
	JUMP_RISE = 4,
	JUMP_WITHIN = 0.2,
	BOSS_IN = 3.3,
	BOSS_OUT = 2,
	-- A frame's worth is no more than this, and a body moved further than PUT in one was put there.
	MAX_DT = 1 / 20,
	-- Past FAR from the camera it is stepped every other frame, past GONE not at all.
	FAR = 60,
	GONE = 130,
	-- Seen less than this much through (the first person's fade, a body down), it throws nothing.
	HIDDEN = 0.5,
	-- A ride whose seat has not been asked for this long (real seconds) is let go.
	LET_GO = 0.12,
	-- How fast empty hands go to the ride's and a gun takes them back (a second).
	HANDS_RATE = 9,
	-- A ride's wheels are told as heard otherwise by steps this big (how loud, how fast), and again this often while they are (real
	-- seconds): for whoever has come into hearing.
	ROLL_LOUD = 0.05,
	ROLL_FAST = 0.02,
	ROLL_AGAIN = 0.5,
})

-- The looks that carry the body, and what of the body each stands in for.
local RIDES: { [string]: { Hides: { string } } } = table.freeze({
	GhostFox = table.freeze({ Hides = {} }),
	TurtleSurf = table.freeze({ Hides = {} }),
	SnakeBody = table.freeze({ Hides = { "Left Leg", "Right Leg" } }),
	MineCart = table.freeze({ Hides = {} }),
})
-- An R6 body's joints, its root's first, as a ride's motion lays them out: C0, then C1.
local JOINTS: { { CFrame } } = table.freeze({
	{ CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
	{ CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
})
-- Each joint's part hung off the torso with its Transform between.
local UNC1: { CFrame } = {}
for index, joint in JOINTS do
	UNC1[index] = joint[2]:Inverse()
end
-- Where a leg hangs off a standing torso, undone.
local UNLEGS = table.freeze({ CFrame.new(-0.5, 2, 0), CFrame.new(0.5, 2, 0) })
local PALM = Vector3.new(0, -1, 0)

-- What a look is drawn by: its model and joints, and the motion that moves it (the four cats share theirs).
local function motionOf(name: string): string
	return string.split(name, "_")[1]
end

export type TCue = "Hit" | "Coin"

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
	Arms: { CFrame }?,
	Legs: { CFrame }?,
	Ride: string?,
}

-- The look that carries the body: its pose as last laid out, when that was (os.clock), its legs' turn under it (+ to its left), and how
-- far its hands are its own.
type TRide = {
	Piece: TPiece,
	Pose: TSeatPose,
	AskedAt: number,
	LegTurn: number,
	HandsShare: number,
	IsRead: boolean,
	IsUp: boolean,
	-- Whether its body has been laid out once.
	HasSat: boolean,
	-- Its model in the folder it is worn in, or out of the world.
	IsDrawn: boolean,
	Folder: Instance,
	Transforms: { CFrame },
	-- What is worn on the limbs it stands in for (RIDES' Hides), gathered again once something was put on or taken off, and
	-- what listens for that; none for a ride that hides no limb.
	OnLimbs: { Instance },
	IsStale: boolean,
	Changes: { RBXScriptConnection },
	-- Its wheels as last told (OnRoll): how loud, 0 for silent, how fast, and when.
	Loud: number,
	Fast: number,
	ToldAt: number,
}

type TPiece = { Name: string, Rig: Rig.TRig, Motion: any, State: any, Fx: Folder }

-- What of a body's looks is drawn: all of them, the ride alone (its rider's own first person), or none.
type TView = "All" | "Ride" | "None"

type TBody = {
	Model: Model,
	Humanoid: Humanoid?,
	Limbs: { [string]: BasePart },
	Pieces: { TPiece },
	Ride: TRide?,
	Fx: Folder,
	-- What the looks tell each other, and which are worn.
	Shared: { [string]: any },
	With: { [string]: true },
	Now: any,
	Frames: { [string]: CFrame },
	-- Where the limbs themselves are, while a ride's own root is another.
	Holders: { [string]: CFrame },
	-- The limbs a ride moved in its rider's own first person hangs on.
	Shifted: { [string]: CFrame },
	Scale: number,
	Heading: number,
	Turn: number,
	Boss: number,
	Speed: number,
	Walked: number,
	Aloft: number,
	HasJumped: boolean,
	WasInAir: boolean,
	Skipped: number,
	View: TView,
	-- A copy a screen stands up (Stage): heard by nobody.
	IsStaged: boolean,
}

local animalBox = {}

-- Called as a look does something heard: whose body, the look, what (Sounds.AnimalBox).
animalBox.OnCue = nil :: ((root: BasePart, name: string, what: string) -> ())?

-- Called as a ride's wheels are heard otherwise: how loud (0 to 1; 0 ends it) and how fast.
animalBox.OnRoll = nil :: ((root: BasePart, name: string, loud: number, fast: number) -> ())?

-- Whether every body's pose waits as it stands (a paused match): no seat is asked for then, and no ride is put away for it.
animalBox.IsStopped = nil :: (() -> boolean)?

-- Called as a ride takes `character`'s body, and as it lets it go.
animalBox.OnSeat = nil :: ((character: Model, isSeated: boolean) -> ())?

local bodies: { [Model]: TBody } = {}
-- The staged copies whose end is watched for.
local watched: { [Model]: true } = setmetatable({}, { __mode = "k" }) :: any
local isBoss = false
local seeds = 0

local function fxOf(name: string): Instance?
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local kit = if effects then effects:FindFirstChild("AnimalBox") else nil
	return if kit then kit:FindFirstChild(name) else nil
end

local function bodyOf(model: Model, scale: number): TBody?
	local found = bodies[model]
	if found then return found end
	local limbs: { [string]: BasePart } = {}
	for name in Rig.LIMBS do
		local limb = model:FindFirstChild(name)
		if not limb or not limb:IsA("BasePart") then return nil end
		limbs[name] = limb
	end
	local fx = Instance.new("Folder")
	fx.Name = "AnimalFx"
	local look = limbs.HumanoidRootPart.CFrame.LookVector
	local made: TBody = {
		Model = model,
		Humanoid = model:FindFirstChildOfClass("Humanoid"),
		Limbs = limbs,
		Pieces = {},
		Fx = fx,
		Shared = {},
		With = {},
		Now = { Clock = 0, Limbs = {}, WasHit = false, GotCoin = false },
		Ride = nil,
		Frames = {},
		Holders = {},
		Shifted = {},
		Scale = scale,
		Heading = math.atan2(-look.X, -look.Z),
		Turn = 0,
		Boss = 0,
		Speed = 0,
		Walked = 0,
		Aloft = 0,
		HasJumped = false,
		WasInAir = false,
		Skipped = 0,
		View = "None",
		IsStaged = false,
	}
	bodies[model] = made
	return made
end

-- Look `name`'s model and where its joints are told, nil when the place lacks one.
local function sourceOf(name: string): (Model?, ModuleScript?)
	local models = ReplicatedStorage:FindFirstChild("Models")
	local box = if models then models:FindFirstChild("AnimalBox") else nil
	local template = if box then box:FindFirstChild(name) else nil
	local told = script.Told:FindFirstChild(name)
	if not template or not template:IsA("Model") or not told then return nil, nil end
	return template, told :: ModuleScript
end

-- Has `ride` hear of what is put on and taken off `model`, if it stands in for limbs of its (what is on them goes with them).
local function watchLimbs(model: Model, ride: TRide, name: string)
	if #RIDES[name].Hides == 0 then return end
	local function changed()
		ride.IsStale = true
	end
	for _, holder in { model, ride.Folder } :: { Instance } do
		table.insert(ride.Changes, holder.ChildAdded:Connect(changed))
		table.insert(ride.Changes, holder.ChildRemoved:Connect(changed))
	end
end

local function gatherOnLimbs(model: Model, ride: TRide)
	ride.IsStale = false
	table.clear(ride.OnLimbs)
	for _, holder in { model, ride.Folder } :: { Instance } do
		for _, worn in holder:GetChildren() do
			if not worn:IsA("Accessory") or not ownRide.IsOnLeg(worn) then continue end
			for _, piece in worn:GetDescendants() do
				if piece:IsA("BasePart") or piece:IsA("Decal") then table.insert(ride.OnLimbs, piece) end
			end
		end
	end
end

-- The limbs `ride` stands in for (the snake's: its rider's legs), and what is worn on them, drawn as the rest of the body is, or
-- not at all.
local function showLimbs(body: TBody, ride: TRide, isShown: boolean)
	local hides = RIDES[ride.Piece.Name].Hides
	if #hides == 0 then return end
	if ride.IsStale then gatherOnLimbs(body.Model, ride) end
	local fade = if isShown then body.Limbs.Head.LocalTransparencyModifier else 1
	for _, limb in hides do
		local part = body.Limbs[limb]
		if part.LocalTransparencyModifier ~= fade then part.LocalTransparencyModifier = fade end
	end
	for _, piece in ride.OnLimbs do
		if (piece :: any).LocalTransparencyModifier ~= fade then (piece :: any).LocalTransparencyModifier = fade end
	end
end

-- `body`'s ride's wheels, heard `loud` and `fast`: passed on by steps.
local function tellRoll(body: TBody, loud: number, fast: number)
	local ride, onRoll = body.Ride, animalBox.OnRoll
	if not ride or not onRoll or body.IsStaged then return end
	loud = math.round(loud / Tune.ROLL_LOUD) * Tune.ROLL_LOUD
	if loud == 0 and ride.Loud == 0 then return end
	fast = math.round(fast / Tune.ROLL_FAST) * Tune.ROLL_FAST
	local clock = os.clock()
	if loud == ride.Loud and fast == ride.Fast and clock - ride.ToldAt < Tune.ROLL_AGAIN then return end
	ride.Loud, ride.Fast, ride.ToldAt = loud, fast, clock
	onRoll(body.Limbs.HumanoidRootPart, ride.Piece.Name, loud, fast)
end

-- Look `name` on `model`, drawn in `folder` on a body `scale` times an avatar's own size. False when the place lacks its model.
function animalBox.Wear(model: Model, name: string, folder: Instance, scale: number): boolean
	local template, told = sourceOf(name)
	local motion = script.Motions:FindFirstChild(motionOf(name))
	if not template or not told or not motion then return false end
	local body = bodyOf(model, scale)
	if not body then return false end

	local copy = template:Clone()
	local rig = Rig.New(copy, require(told) :: any, body.Limbs, scale)
	if not rig then
		copy:Destroy()
		return false
	end
	seeds += 1
	local Motion = require(motion) :: any
	local root = body.Limbs.HumanoidRootPart
	local fx = Instance.new("Folder")
	fx.Name = name
	fx.Parent = if body.View == "Ride" and not RIDES[name] then nil else body.Fx
	-- Attachments are thrown from here: an unseen Part at the world's middle.
	local pin = Instance.new("Part")
	pin.Name = "Pin"
	pin.Anchored, pin.CanCollide, pin.CanQuery, pin.CanTouch = true, false, false, false
	pin.Transparency, pin.Size = 1, Vector3.one * 0.05
	pin.CFrame = CFrame.identity
	pin.Parent = fx
	body.With[motionOf(name)] = true
	local function copyOf(extra: string): Model?
		local found = (template.Parent :: Instance):FindFirstChild(extra)
		return if found and found:IsA("Model") then found:Clone() else nil
	end
	local stage = {
		Body = body.Limbs,
		-- A model of its own a look draws beside it (the turtle's sea), and its joints.
		Extra = copyOf,
		ToldOf = function(extra: string)
			return require(script.Told:FindFirstChild(extra)) :: any
		end,
		Folder = fx,
		Pin = pin,
		Fx = fxOf(motionOf(name)),
		Seed = seeds * 7919 % 100003,
		With = body.With,
		Shared = body.Shared,
		Beat = function(what: string)
			local onCue = animalBox.OnCue
			-- What a loop's end says is always passed on (a body put away as it ran).
			local isDrawn = body.View == "All" or (body.View == "Ride" and RIDES[name] ~= nil)
			if onCue and not body.IsStaged and (isDrawn or string.sub(what, -3) == "Off") then
				onCue(root, motionOf(name), what)
			end
		end,
		-- How a ride's wheels are heard, said every frame.
		Roll = function(loud: number, fast: number)
			if body.View ~= "None" then tellRoll(body, loud, fast) end
		end,
	}
	local piece: TPiece = { Name = name, Rig = rig, Motion = Motion, State = Motion.New(rig, stage), Fx = fx }
	table.insert(body.Pieces, piece)
	copy.Parent = folder
	if not RIDES[name] then return true end

	local ride: TRide = {
		Piece = piece,
		Pose = {
			Frame = CFrame.identity,
			Chest = 0,
			Nod = 0,
			Look = 0,
			Kicks = { 0, 0 },
			Hands = 0,
			RightHand = root.Position,
			LeftHand = root.Position,
			HandUp = Vector3.yAxis,
			Arms = if Motion.LaysArms then { CFrame.identity, CFrame.identity } else nil,
			Legs = { CFrame.identity, CFrame.identity },
			Ride = name,
		},
		AskedAt = 0,
		LegTurn = 0,
		HandsShare = 1,
		IsRead = false,
		IsUp = true,
		HasSat = false,
		IsDrawn = true,
		Folder = folder,
		Transforms = {},
		OnLimbs = {},
		IsStale = true,
		Changes = {},
		Loud = 0,
		Fast = 1,
		ToldAt = 0,
	}
	body.Ride = ride
	watchLimbs(model, ride, name)
	local onSeat = animalBox.OnSeat
	if onSeat then onSeat(model, true) end
	return true
end

-- The loop a ride's look runs on (its surf, its slither, its flame) let go: it is off, or out of sight.
local LOOPS = table.freeze({
	TurtleSurf = "SurfOff",
	SnakeBody = "SlitherOff",
	GhostFox = "FlameOff",
	MineCart = "GrindOff",
}) :: { [string]: string }
local function hushLoop(body: TBody, name: string)
	local onCue, what = animalBox.OnCue, LOOPS[name]
	if onCue and what and not body.IsStaged then onCue(body.Limbs.HumanoidRootPart, name, what) end
	local ride = body.Ride
	if ride and ride.Piece.Name == name then tellRoll(body, 0, 1) end
end

-- Look `name` off `model`; nil `name` takes them all.
function animalBox.Shed(model: Model, name: string?)
	local body = bodies[model]
	if not body then return end
	for index = #body.Pieces, 1, -1 do
		local piece = body.Pieces[index]
		if name and piece.Name ~= name then continue end
		piece.Rig.Model:Destroy()
		hushLoop(body, piece.Name)
		piece.Fx:Destroy()
		body.With[motionOf(piece.Name)] = nil
		local ride = body.Ride
		if ride and ride.Piece == piece then
			body.Ride = nil
			body.Shared.Ride = nil
			showLimbs(body, ride, true)
			for _, change in ride.Changes do
				change:Disconnect()
			end
			local onSeat = animalBox.OnSeat
			if onSeat then onSeat(model, false) end
		end
		table.remove(body.Pieces, index)
	end
	if #body.Pieces > 0 then return end
	body.Fx:Destroy()
	bodies[model] = nil
end

-- Look `name` on `model`, a copy of a body that a screen stands up in the world: moved as a player's is, unheard, until it is Shed or the
-- copy is destroyed.
function animalBox.Stage(model: Model, name: string, folder: Instance, scale: number): boolean
	local body = bodyOf(model, scale)
	if not body then return false end
	body.IsStaged = true
	if not watched[model] then
		watched[model] = true
		model.Destroying:Once(function()
			animalBox.Shed(model)
		end)
	end
	if animalBox.Wear(model, name, folder, scale) then return true end
	-- Nothing of it on: nothing of it kept.
	if #body.Pieces == 0 then animalBox.Shed(model) end
	return false
end

-- Whether `model` is on one of the box's rides: its seat is that ride's, whatever another one lets go of.
function animalBox.IsRidden(model: Model): boolean
	local body = bodies[model]
	return body ~= nil and body.Ride ~= nil
end

-- The ride `model` (Stage's) is on is `name` now: nil, or a movement that is none of the box's, takes it off.
function animalBox.StageRide(model: Model, name: string?, folder: Instance, scale: number)
	local body = bodies[model]
	local ride = if body then body.Ride else nil
	local on = if ride then ride.Piece.Name else nil
	local wanted = if name and RIDES[name] then name else nil
	if on == wanted then return end
	if on then animalBox.Shed(model, on) end
	if wanted then animalBox.Stage(model, wanted, folder, scale) end
end

-- Look `name` hung at rest on `model`, a copy in a still picture: nothing moves it, and it goes with `folder`.
function animalBox.Hang(model: Model, name: string, folder: Instance, scale: number): boolean
	local template, told = sourceOf(name)
	if not template or not told then return false end
	local limbs: { [string]: BasePart } = {}
	for limbName in Rig.LIMBS do
		local limb = model:FindFirstChild(limbName)
		if limb and limb:IsA("BasePart") then limbs[limbName] = limb end
	end
	local copy = template:Clone()
	if not Rig.New(copy, require(told) :: any, limbs, scale) then
		copy:Destroy()
		return false
	end
	copy.Parent = folder
	return true
end

function animalBox.Resize(model: Model, scale: number)
	local body = bodies[model]
	if not body then return end
	body.Scale = scale
	for _, piece in body.Pieces do
		Rig.Resize(piece.Rig, scale)
	end
end

-- `model` took a blow, or a coin.
function animalBox.Cue(model: Model?, cue: TCue)
	local body = if model then bodies[model] else nil
	if not body then return end
	if cue == "Hit" then
		body.Now.WasHit = true
	else
		body.Now.GotCoin = true
	end
end

-- Whether a boss is up: every look minds it.
function animalBox.SetBoss(isOn: boolean)
	isBoss = isOn
end

local function wrapped(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- What the body does this frame, as its looks are told it.
local function read(body: TBody, dt: number)
	local now, scale = body.Now, body.Scale
	local frames = body.Frames
	for name, limb in body.Limbs do
		local frame = limb.CFrame
		frames[name] = if scale == 1 then frame else frame.Rotation + frame.Position / scale
	end
	-- A ride goes the way the legs do, under a body that faces its aim.
	local ride = body.Ride
	if ride then
		for name, frame in frames do
			body.Holders[name] = frame
		end
		frames.HumanoidRootPart *= CFrame.Angles(0, ride.LegTurn, 0)
	end
	local root = frames.HumanoidRootPart
	local velocity = body.Limbs.HumanoidRootPart.AssemblyLinearVelocity / scale
	local flat = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	body.Speed += (flat - body.Speed) * (1 - math.exp(-Tune.RUN_RATE * dt))
	local look = root.LookVector
	local heading = body.Heading + wrapped(math.atan2(-look.X, -look.Z) - body.Heading)
	body.Turn += ((heading - body.Heading) / dt - body.Turn) * (1 - math.exp(-Tune.TURN_RATE * dt))
	body.Heading = heading

	local humanoid = body.Humanoid
	local state = if humanoid then humanoid:GetState() else nil
	local isInAir = state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall
	local run = math.clamp(body.Speed / Tune.RUN, 0, 1)
	local walked = body.Walked + (if isInAir then 0 else body.Speed * dt / Tune.STEP)
	now.Stepped = not isInAir and run > 0.05 and math.floor(walked) ~= math.floor(body.Walked)
	body.Walked = walked

	local goal = if isBoss then 1 else 0
	local rate = if isBoss then Tune.BOSS_IN else Tune.BOSS_OUT
	body.Boss += math.clamp(goal - body.Boss, -rate * dt, rate * dt)

	local gaze = frames.Torso:VectorToObjectSpace(frames.Head.LookVector)
	now.Clock += dt
	now.Dt = dt
	now.Root = root
	now.Limbs = frames
	now.Run = run
	now.Speed = body.Speed
	now.Turn = body.Turn * run
	now.Heading = heading
	now.Rise = if isInAir then velocity.Y else 0
	now.InAir = isInAir
	-- A jump's state comes before the body is seen to rise: told on the first frame that rises, soon after the floor was left.
	body.Aloft = if isInAir then body.Aloft + dt else 0
	now.Jumped = isInAir and not body.HasJumped and body.Aloft < Tune.JUMP_WITHIN and velocity.Y > Tune.JUMP_RISE
	body.HasJumped = isInAir and (body.HasJumped or now.Jumped)
	now.Landed = body.WasInAir and not isInAir
	now.Walked = walked
	now.Boss = body.Boss
	now.IsUp = (humanoid == nil or humanoid.Health > 0) and (ride == nil or ride.IsUp)
	now.Holders = if ride then body.Holders else frames
	-- Degrees the head is turned to the body's left.
	now.Gaze = math.deg(math.atan2(-gaze.X, -gaze.Z))
	body.WasInAir = isInAir
end

-- The body as its ride lays it out this frame: its joints' Transforms, and its root, which the looks on it go by.
local function layOut(body: TBody, ride: TRide): ({ CFrame }, CFrame)
	local now, piece, rest = body.Now, ride.Piece, ride.Transforms
	for index = 1, 6 do
		rest[index] = CFrame.identity
	end
	local laid, root = piece.Motion.Body(piece.State, rest, now)
	now.Root = root
	now.Limbs.HumanoidRootPart = root
	return laid, root
end

-- Whether `body` is due a step after `dt` more seconds, and how long a one: every other frame far off.
local function due(body: TBody, dt: number, distance: number): number
	body.Skipped += dt
	if distance > Tune.FAR and body.Skipped < dt * 1.5 then return 0 end
	local frameDt = math.min(body.Skipped, Tune.MAX_DT)
	body.Skipped = 0
	return frameDt
end

-- What of `body` is drawn from `distance` studs off.
local function viewOf(body: TBody, distance: number): TView
	if distance > Tune.GONE or not body.Model:IsDescendantOf(Workspace) or hiddenBodies.Is(body.Model) then
		return "None"
	end
	if body.Limbs.Torso.Transparency > Tune.HIDDEN then return "None" end
	if body.Limbs.Head.LocalTransparencyModifier <= Tune.HIDDEN then return "All" end
	return if body.Ride and ownRide.IsShown(body.Model) then "Ride" else "None"
end

local function setView(body: TBody, view: TView)
	if view == body.View then return end
	body.View = view
	body.Fx.Parent = if view == "None" then nil else Workspace
	for _, piece in body.Pieces do
		piece.Fx.Parent = if view == "Ride" and not RIDES[piece.Name] then nil else body.Fx
	end
	if view == "None" and body.Ride then hushLoop(body, body.Ride.Piece.Name) end
end

-- A ride's model where its limbs are, or where its rider's own first person has it (ownRide).
local function placeRide(body: TBody, piece: TPiece)
	local now, holders = body.Now, body.Holders
	local rig, limbs = piece.Rig, now.Limbs
	local shift = ownRide.Shift(body.Model)
	rig.Ducks = ownRide.Ducks(body.Model)
	if shift then
		local home = holders.HumanoidRootPart
		local moved = home * shift * home:Inverse()
		for name, frame in limbs do
			body.Shifted[name] = moved * frame
		end
		limbs = body.Shifted
	end
	Rig.Place(rig, limbs, now.Holders)
end

-- Where `body`'s torso is drawn: a gun's stance turns it after its seat was asked for, and the snake that hangs on it with it.
local function drawnTorso(body: TBody): CFrame?
	local joint = body.Limbs.HumanoidRootPart:FindFirstChild("RootJoint")
	if not joint or not joint:IsA("Motor6D") then return nil end
	return body.Holders.HumanoidRootPart * Rig.Unreal(joint.C0 * joint.Transform * joint.C1:Inverse(), body.Scale)
end

local function step(body: TBody, dt: number, eye: CFrame)
	local root = body.Limbs.HumanoidRootPart
	local distance = (root.Position - eye.Position).Magnitude
	local view: TView = viewOf(body, distance)
	setView(body, view)
	local ride = body.Ride
	if ride then
		-- Not asked for its seat a while, the body is held by something else (a pod's seat) or down: the ride is away.
		local isStopped = animalBox.IsStopped
		if ride.IsUp and isStopped and isStopped() then
			ride.AskedAt = os.clock()
			-- Its wheels stand with the match, and are heard again as it goes on.
			if ride.Loud > 0 then hushLoop(body, ride.Piece.Name) end
		end
		ride.IsUp = os.clock() - ride.AskedAt < Tune.LET_GO
		local isDrawn = ride.IsUp or ride.Piece.Motion.GoesItself == true
		if isDrawn ~= ride.IsDrawn then
			ride.IsDrawn = isDrawn
			ride.Piece.Rig.Model.Parent = if isDrawn then ride.Folder else nil
			-- (Put away as it rolled, nothing else ends that.)
			if ride.Loud > 0 then hushLoop(body, ride.Piece.Name) end
		end
		-- Away while its seat is not asked for (a pause holds every pose), it leaves no legs standing alone in its rider's own view.
		if not ride.IsUp then ownRide.Carry(body.Model, nil) end
		showLimbs(body, ride, not ride.IsUp)
	end
	if view == "None" then return end
	-- A ride's body was read as its pose was laid out, this frame.
	if ride and ride.IsRead then
		ride.IsRead = false
	elseif ride and ride.IsUp and distance > Tune.FAR then
		-- (Every other frame its seat is asked for and not laid out: counted here too, that time was never the pose's, which stood still.)
		return
	else
		local frameDt = due(body, dt, distance)
		if frameDt <= 0 then return end
		read(body, frameDt)
		-- Let go, only a ride that goes by itself is laid out still, until it is gone.
		if ride and ride.Piece.Motion.GoesItself and ride.HasSat then layOut(body, ride) end
	end
	if ride then ride.Piece.Rig.Torso = drawnTorso(body) end
	local now = body.Now
	now.Aim = if body.Model == Players.LocalPlayer.Character then Rig.Unreal(eye, body.Scale) else nil
	for _, piece in body.Pieces do
		-- A ride nobody has sat on yet, or put away, has no place.
		local isRide = ride ~= nil and ride.Piece == piece
		if ride and isRide and not (ride.HasSat and ride.IsDrawn) then continue end
		if view == "Ride" and not isRide then continue end
		piece.Motion.Step(piece.State, now)
		if isRide then
			placeRide(body, piece)
		else
			Rig.Place(piece.Rig, now.Limbs, now.Holders)
		end
		if piece.Motion.After then piece.Motion.After(piece.State, now) end
	end
	now.WasHit, now.GotCoin = false, false
end

-- What `character`'s body is drawn with on its ride this frame (BodyPoseController's seats), nil for a body on none. `legTurn`: its legs'
-- turn under it (+ to its left), which the ride takes; `isHolding` a tool, its hands are the tool's.
function animalBox.SeatPose(character: Model, legTurn: number, isHolding: boolean?): TSeatPose?
	local body = bodies[character]
	local ride = if body then body.Ride else nil
	if not body or not ride then return nil end
	local clock = os.clock()
	local dt = math.min(clock - ride.AskedAt, Tune.MAX_DT) * TimeCore.TimeScale
	ride.AskedAt = clock
	ride.LegTurn = legTurn
	ride.IsUp = true
	local rootPart = body.Limbs.HumanoidRootPart
	local frameDt = due(body, dt, (rootPart.Position - Workspace.CurrentCamera.CFrame.Position).Magnitude)
	local pose = ride.Pose
	if frameDt <= 0 then return pose end

	read(body, frameDt)
	ride.IsRead = true
	local now = body.Now
	now.IsArmed = isHolding == true
	-- Whether its rider sees it in first person: its head is kept low then.
	now.IsOwnView = ownRide.IsShown(character)
	local laid, root = layOut(body, ride)
	ride.HasSat = true

	-- Arms the motion lays out are its own while the hands are empty; those it leaves alone are the walk's.
	local isOwn = laid[3] ~= CFrame.identity or laid[4] ~= CFrame.identity
	local wanted = if isOwn and not isHolding then 1 else 0
	ride.HandsShare += (wanted - ride.HandsShare) * (1 - math.exp(-Tune.HANDS_RATE * frameDt))

	-- The body as laid out, against its own root: the trunk without the legs' turn (the body faces its aim), the legs with it.
	local scale = body.Scale
	local home = body.Holders.HumanoidRootPart
	local torso = root * JOINTS[1][1] * laid[1] * UNC1[1]
	-- The torso as it will be drawn this frame, not as it was read: what hangs on it is worked out from there.
	now.Limbs.Torso = torso
	body.Holders.Torso = torso
	-- (Arms laid whole hold the ride itself, so the trunk they hang on goes round with it, not to the aim.)
	local arms = pose.Arms
	local apart = if arms then legTurn * (1 - ride.HandsShare) else legTurn
	local frame = home:ToObjectSpace(torso) * CFrame.Angles(0, -apart, 0)
	local undo = (frame * CFrame.Angles(0, legTurn, 0)):Inverse()
	local legs = pose.Legs :: { CFrame }
	for side = 1, 2 do
		local index = 4 + side
		local leg = home:ToObjectSpace(torso * JOINTS[index][1] * laid[index] * UNC1[index])
		legs[side] = Rig.Sized(undo * leg * UNLEGS[side], scale)
	end
	pose.Frame = Rig.Sized(frame, scale)
	-- Its rider's own first person goes by what its back does (ownRide), before their legs are posed.
	local rig = ride.Piece.Rig
	ownRide.Shift(character, Rig.Back(rig, now.Limbs, home), rig.TrunkRest)

	local look = (JOINTS[2][1] * laid[2] * UNC1[2]).LookVector
	pose.Nod = math.asin(math.clamp(look.Y, -1, 1))
	pose.Look = math.atan2(-look.X, -look.Z)

	pose.Hands = if ride.HandsShare < 0.01 then 0 else ride.HandsShare
	pose.RightHand = (torso * JOINTS[3][1] * laid[3] * UNC1[3] * PALM) * scale
	pose.LeftHand = (torso * JOINTS[4][1] * laid[4] * UNC1[4] * PALM) * scale
	pose.HandUp = torso.UpVector
	if arms and isOwn then
		for side = 1, 2 do
			local index = 2 + side
			arms[side] = Rig.Sized(JOINTS[index][1] * laid[index] * UNC1[index], scale)
		end
	end
	return pose
end

-- Once a frame, after the bodies' poses are set.
function animalBox.Step(dt: number)
	-- A player's PC can report a frame of no length.
	if dt <= 0 or next(bodies) == nil then return end
	dt *= TimeCore.TimeScale
	local eye = Workspace.CurrentCamera.CFrame
	for _, body in bodies do
		step(body, dt, eye)
	end
end

return animalBox
