-- A weapon in each hand (TGun.Hold "Pair": the Twin Pistols, SMGs and Miniguns, the Drum Sticks) on every body that holds one: its
-- motion stepped (Utils/pairKinds/<ModelName>), both arms and both weapons laid (in third person through the tool's grip Weld and
-- each piece's own, in first person by ViewmodelController's Posers), the body turning with each shot. Who fires what is
-- WeaponController's: it tells the shot (ShotKicks.Pair), asks where that hand's bullet leaves (PairMuzzle) and where it goes
-- (PairAim: the SMGs' left hand picks a body of its own, the Miniguns' streams close on the aim like scissors). The guns' sounds but
-- their shots are Utils/pairSounds', played on the motion's beats; the Drum Sticks' strokes are DrumController's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local BodyPoseController = require(script.Parent.BodyPoseController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local Utils = script.Parent.Parent.Utils
local bodyFit = require(Utils.bodyFit)
local frameLabel = require(Utils.frameLabel)
local jointWrites = require(Utils.jointWrites)
local pairSounds = require(Utils.pairSounds)
local wholeTool = require(Utils.wholeTool)
local DrumCore = require(ReplicatedStorage.GlobalShared.Core.DrumCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TData = require(ReplicatedStorage.Types.TData)

local LocalPlayer = Players.LocalPlayer
-- A hand points at what it last shot at for this long, and another's trigger counts as held this many shots after its last.
local TARGET_SECONDS = 0.35
local HELD_SHOTS = 1.7
-- A character seen for less than this is standing up with its weapon already in hand: nothing is heard of it.
local SETTLE_SECONDS = 1

local PairController = {}

type TPiece = {
	Name: string,
	Weld: Weld,
	Part: BasePart,
	Center: CFrame,
	Surface: SurfaceAppearance?,
	Glow: number,
	IsShown: boolean,
}

export type THeld = {
	Character: Model,
	Tool: Tool,
	Handle: BasePart,
	Gun: TData.TGun,
	Kind: any,
	State: any,
	Root: BasePart,
	RightShoulder: Motor6D?,
	LeftShoulder: Motor6D?,
	Grip: Weld?,
	Scale: number,
	-- From a palm to its weapon's baked frame, and each hand's pieces by its name.
	GripIn: CFrame,
	Pieces: { [string]: { TPiece } },
	IsClose: boolean,
	IsPosed: boolean,
	-- Where the last shot of each hand went (1 the right's) and when, on the motion's clock, for a pair that splits its aim.
	Targets: { Vector3? },
	TargetAt: { number },
	-- The last shot's number and the seconds between two as they come.
	Count: number,
	Interval: number,
	-- nil for the Drum Sticks, whose sounds are DrumController's. What of the motion has been heard.
	Voices: pairSounds.TVoices?,
	FlourishAt: number,
	-- Whether its trigger is down, when somebody says so (Hold: a film, a picture); nil: read off the player.
	IsTold: boolean?,
}

local helds: { [Model]: THeld } = {}
-- When each character was first seen (os.clock).
local seenAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local otherTools: { [Tool]: true } = setmetatable({}, { __mode = "k" }) :: any
-- Third person's Handle, between the two fists (torso space).
local BETWEEN = CFrame.new(0, 0.5, -1.3)
-- A weapon's baked frame (ahead -X, up +Y), turned to its palm's.
local AXES = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis, -Vector3.xAxis)

-- A frame's seconds on the place's clock (WeaponRunController sets it, as SpecialMeleeController's).
PairController.GetDeltaTime = function(dt: number): number
	return dt
end
-- A pair has come to hand (`isHeard`: drawn, not stood up with), or is put away.
PairController.OnRaised = nil :: ((held: THeld, isHeard: boolean) -> ())?
PairController.OnDropped = nil :: ((character: Model) -> ())?
-- Before a frame's motion is stepped, each body still as its last step posed it, and after it.
PairController.OnStepping = nil :: (() -> ())?
-- How many times the bodies have been posed: a frame may be drawn with no pose since the last.
PairController.Poses = 0
PairController.OnStepped = nil :: ((dt: number) -> ())?
-- What each hand of `model` points at, in place of its last shots: the films'.
PairController.TargetsOf = nil :: ((model: Model) -> (Vector3?, Vector3?))?

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = wholeTool(tool)
	local root = character:FindFirstChild("HumanoidRootPart")
	local torso = character:FindFirstChild("Torso")
	if not handle or not root or not root:IsA("BasePart") then return nil end
	local kind = require(Utils.pairKinds[gun.ModelName]) :: any
	local pieces: { [string]: { TPiece } } = { Right = {}, Left = {} }
	for _, weld in handle:GetChildren() do
		local part = if weld:IsA("Weld") then weld.Part1 else nil
		local side, name = string.match(weld.Name, "^(%a-)_(.+)$")
		local origin = if part then part:FindFirstChild("Origin") else nil
		local own = pieces[side :: string]
		if not part or not own or not origin or not origin:IsA("Attachment") then continue end
		own[#own + 1] = {
			Name = name :: string,
			Weld = weld :: Weld,
			Part = part,
			Center = CFrame.new(-origin.Position / bodyFit.Unit(tool)),
			Surface = part:FindFirstChildOfClass("SurfaceAppearance"),
			Glow = -1,
			IsShown = part.Transparency < 1,
		}
	end
	return {
		Character = character,
		Tool = tool,
		Handle = handle,
		Gun = gun,
		Kind = kind,
		State = kind.Motion.New(kind),
		Root = root,
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		LeftShoulder = if torso then torso:FindFirstChild("Left Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Scale = bodyFit.Of(root),
		GripIn = AXES * CFrame.new(-kind.Grip),
		Pieces = pieces,
		IsClose = false,
		IsPosed = false,
		Targets = {},
		TargetAt = { -math.huge, -math.huge },
		Count = 0,
		Interval = gun.FireInterval,
		Voices = if gun.Spell then nil else pairSounds.New(gun.ModelName, handle),
		FlourishAt = -math.huge,
	}
end

local function heldOf(character: Model?): THeld?
	return if character then helds[character] else nil
end

-- Every piece on its Weld: `between` is the Handle's own frame in the space the palms are in, drawn `scale` as big.
local function layPieces(held: THeld, between: CFrame, scale: number)
	local grown = held.Scale
	for _, hand in held.State.Hands do
		local palm = between:ToObjectSpace(hand.Palm)
		local weapon = CFrame.new(palm.Position / scale) * palm.Rotation * held.GripIn
		for _, piece in held.Pieces[hand.Name] do
			local told = hand.Pieces[piece.Name]
			if not told then continue end
			jointWrites.C0(piece.Weld, bodyFit.Sized(weapon * told.Frame * piece.Center, grown) * piece.Weld.C1)
			local glow = told.Glow
			if glow and piece.Surface and math.abs(glow - piece.Glow) > 0.04 then
				piece.Glow = glow
				piece.Surface.EmissiveStrength = glow
			end
			local isShown = told.IsShown ~= false
			if isShown ~= piece.IsShown then
				piece.IsShown = isShown
				piece.Part.Transparency = if isShown then 0 else 1
			end
		end
	end
end

-- Where `hand` is asked to point, off straight ahead, seen from its fist (`eye`: the space the fists are in).
local function wantOf(eye: CFrame, fist: Vector3, side: number, target: Vector3?, most: number): Vector2
	if not target then return Vector2.zero end
	local to = eye:PointToObjectSpace(target) - fist
	if to.Z > -4 then return Vector2.zero end
	local yaw = math.atan2(to.X, -to.Z)
	local pitch = math.atan2(to.Y, -to.Z)
	return Vector2.new(math.clamp(yaw, -most, most) * side, math.clamp(pitch, -most, most))
end

-- What each hand points at: nil for a pair whose guns both go where the view does.
local function targetsOf(held: THeld): (Vector3?, Vector3?)
	local given = PairController.TargetsOf
	if given then return given(held.Character) end
	local own = held.Gun.Pair
	if not own or not own.IsSplit then return nil, nil end
	local since = held.State.Clock - TARGET_SECONDS
	return if held.TargetAt[1] > since then held.Targets[1] else nil,
		if held.TargetAt[2] > since then held.Targets[2] else nil
end

-- Whether `held`'s trigger is down: the local player's own, another's by the shots that keep coming.
local function isDriven(held: THeld): boolean
	if held.IsTold ~= nil then return held.IsTold end
	local state = held.State
	local since = state.Clock - state.LastShot
	local waits = HELD_SHOTS + (if held.Kind.RestAfter and state.Beat == held.Kind.RestAfter then 1 else 0)
	if held.Character ~= LocalPlayer.Character then return since < held.Interval * waits end
	if WeaponController.Gun ~= held.Gun or not WeaponController.IsArmed then return false end
	if WeaponController.IsMounted or not WeaponController.CanFire() then return false end
	return WeaponController.IsTriggerHeld() or WeaponController.AutoTarget ~= nil
end

-- What the motion does this frame, heard.
local function voice(held: THeld)
	local voices, state, kind = held.Voices, held.State, held.Kind
	if not voices then return end
	if state.FlourishAt ~= held.FlourishAt and state.HasFlourished then
		held.FlourishAt = state.FlourishAt
		pairSounds.Flourish(voices, kind.FlourishSound)
	end
	if not kind.SpinSpeed then return end
	pairSounds.Drive(voices, state.IsHeld)
	pairSounds.Heat(voices, state.Right.Heat, math.clamp(state.Sweep / math.rad(kind.Sweep.Wide), 0, 1))
end

local function stepHeld(held: THeld, dt: number)
	local state, kind = held.State, held.Kind
	held.IsClose = held.Character == LocalPlayer.Character and ViewmodelController.IsActive
	held.IsPosed = not held.IsClose
	local velocity = held.Root.AssemblyLinearVelocity
	state.Speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	state.IsCarried = BodyPoseController.IsRiding(held.Character)
	state.Focus = if held.IsClose then ViewmodelController.Focus else 0
	state.IsHeld = isDriven(held)
	local rightTarget, leftTarget = targetsOf(held)
	local most = math.rad(kind.AimMost or 16)
	-- On a body both arms are lifted by its look, and each hand points off that.
	state.Look = if held.IsClose then 0 else BodyPoseController.PitchOf(held.Character)
	local eye = if held.IsClose
		then workspace.CurrentCamera.CFrame
		else held.Root.CFrame * CFrame.Angles(state.Look, 0, 0)
	state.Right.Want = wantOf(eye, state.Right.Palm.Position, 1, rightTarget, most)
	state.Left.Want = wantOf(eye, state.Left.Palm.Position, -1, leftTarget, most)
	kind.Motion.Step(state, dt, held.IsClose)
	voice(held)
	-- First person's Handle is the view itself, so its copy takes the rig's sway about the point between the hands.
	if held.IsClose then layPieces(held, CFrame.new(kind.Hold.Grip), kind.Hold.Scale) end
end

local function drop(character: Model)
	local held = helds[character]
	if not held then return end
	helds[character] = nil
	if held.Voices then pairSounds.Stop(held.Voices) end
	local onDropped = PairController.OnDropped
	if onDropped then onDropped(character) end
end

local function track()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then continue end
		local tool = character:FindFirstChildOfClass("Tool")
		local held = helds[character]
		local seen = seenAt[character]
		if not seen then
			seen = now
			seenAt[character] = now
		end
		if held and held.Tool == tool then continue end
		drop(character)
		if not tool or otherTools[tool] then continue end
		local gun = GunsCore.FromToolName(tool.Name)
		if not gun or gun.Hold ~= "Pair" then
			otherTools[tool] = true
			continue
		end
		local made = newHeld(character, tool, gun)
		if not made then continue end
		helds[character] = made
		local isHeard = now - seen >= SETTLE_SECONDS
		if made.Voices and isHeard then pairSounds.Raise(made.Voices) end
		local onRaised = PairController.OnRaised
		if onRaised then onRaised(made, isHeard) end
	end
	for character, held in helds do
		if not character.Parent or not held.Tool.Parent then drop(character) end
	end
end

local function setArm(shoulder: Motor6D?, arm: CFrame)
	if shoulder then shoulder.Transform = shoulder.C0:Inverse() * arm * shoulder.C1 end
end

-- After the Animator: both arms, the Handle between the fists, and every piece off it.
local function animate()
	PairController.Poses += 1
	for character, held in helds do
		if not held.IsPosed then continue end
		local state, scale = held.State, held.Scale
		local rightArm = bodyFit.Sized(state.Right.Arm, scale)
		setArm(held.RightShoulder, rightArm)
		setArm(held.LeftShoulder, bodyFit.Sized(state.Left.Arm, scale))
		local grip = held.Grip
		if not grip or not grip.Parent then
			local arm = character:FindFirstChild("Right Arm")
			local found = if arm then arm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		jointWrites.Grip(grip, rightArm, bodyFit.Sized(BETWEEN, scale))
		layPieces(held, BETWEEN, 1)
	end
end

-- ViewmodelController's Poser for "Pair".
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?, Vector3?, Vector3?, number?, number?)
	local character = tool.Parent :: any
	local known = heldOf(character)
	if not known or known.Tool ~= tool then
		local gun = GunsCore.FromToolName(tool.Name)
		known = if gun and gun.Hold == "Pair" then newHeld(character, tool, gun) else nil
		if not known then return nil end
		helds[character] = known
	end
	local held = known :: THeld
	-- The view's first frame is drawn before the next step: laid now, or both weapons lie as they do in a picture.
	if not held.IsClose then
		held.IsClose = true
		held.Kind.Motion.Step(held.State, 0, true)
		layPieces(held, CFrame.new(held.Kind.Hold.Grip), held.Kind.Hold.Scale)
	end
	local state, hold = held.State, held.Kind.Hold
	return CFrame.new(hold.Grip),
		state.Right.Fist,
		state.Left.Fist,
		state.View.Elbow,
		state.View.ElbowLeft,
		state.Right.ArmRoll or hold.RightRoll,
		-(state.Left.ArmRoll or hold.RightRoll)
end

-- Shot number `count` of `character`'s pair leaves its hand at `target` (own and others'). Its side.
function PairController.Shot(character: Model, count: number, scale: number, target: Vector3?): number
	local held = heldOf(character)
	if not held then return 1 end
	local state, kind = held.State, held.Kind
	local clock = state.Clock
	-- As fast as it fires now: this client's own knows its bonus, another's is read off the last two shots.
	local base = held.Gun.FireInterval
	if character == LocalPlayer.Character then
		held.Interval = base / (1 + WeaponController.GetFireRateBonus())
	elseif count == held.Count + 1 then
		local gap = (clock - state.LastShot) / DrumCore.Waits(held.Count, held.Gun)
		if gap < base * 1.2 then held.Interval = math.max(gap, base * 0.4) end
	end
	held.Count = count
	state.IsHeld = true
	if held.Gun.Spell == "Drum" then
		local beat, first = DrumCore.BeatOf(count, held.Gun)
		kind.Motion.Shot(state, beat, first, held.Interval)
		return kind.Motion.SideOf(beat)
	end

	local side = kind.Motion.SideOf(count)
	if target then
		local index = if side > 0 then 1 else 2
		held.Targets[index], held.TargetAt[index] = target, clock
	end
	-- Read before the shot catches it.
	local hand = if side > 0 then state.Right else state.Left
	local isCaught = hand.WhirlAt < math.huge and hand.Yield > 0.3
	kind.Motion.Shot(state, side, scale)
	if held.Voices then pairSounds.Shot(held.Voices, isCaught) end
	return side
end

-- Where shot number `count` of this client's own pair goes, aimed from `head` at `point`: `second` is the body next nearest to the
-- aim, if any, and `isOnBoss` whether a boss is under the aim (every stream stays on one).
function PairController.Aim(
	character: Model,
	gun: TData.TGun,
	count: number,
	head: Vector3,
	point: Vector3,
	second: Vector3?,
	isOnBoss: boolean
): Vector3
	local own, held = gun.Pair, heldOf(character)
	if not own or not held then return point end
	local state = held.State
	local side = held.Kind.Motion.SideOf(count)
	if own.IsSplit then return if side < 0 and second and not isOnBoss then second else point end
	state.IsOnBoss = isOnBoss
	if not held.Kind.Sweep or isOnBoss then return point end
	return head + CFrame.Angles(0, -state.Sweep * side, 0):VectorToWorldSpace(point - head)
end

-- `character`'s pair as it is drawn now; nil with none in hand.
function PairController.HeldOf(character: Model): THeld?
	return heldOf(character)
end

-- The trigger of `character`'s pair said to be down or not, in place of what its player does (a film).
function PairController.Hold(character: Model, isHeld: boolean)
	local held = heldOf(character)
	if held then held.IsTold = isHeld end
end

-- Where the bullets of the hand on `side` leave: an attachment of the gun that is drawn now.
function PairController.Muzzle(character: Model, side: number): Attachment?
	local held = heldOf(character)
	if not held then return nil end
	local hand = if side > 0 then "Right" else "Left"
	local part = nil
	if held.IsClose then
		part = ViewmodelController.GetPiece(`{hand}_Body`)
	else
		for _, piece in held.Pieces[hand] do
			if piece.Name == "Body" then part = piece.Part end
		end
	end
	local found = if part then part:FindFirstChild("Muzzle") else nil
	return if found and found:IsA("Attachment") then found else nil
end

PairController.OnCharacterRemoving = function(character: Model)
	drop(character)
end

PairController.OnStart = function()
	ViewmodelController.Posers.Pair = pose
	WeaponController.PairMuzzle = function(character: Model, count: number): Attachment?
		local held = heldOf(character)
		return if held then PairController.Muzzle(character, held.Kind.Motion.SideOf(count)) else nil
	end
	WeaponController.PairAim = PairController.Aim
	WeaponController.ShotKicks.Pair = function(_, shooter: Model, count: number, target: Vector3)
		PairController.Shot(shooter, count, 1, target)
	end
	BodyPoseController.AddSwing(function(model: Model)
		local held = helds[model]
		if not held then return nil end
		local now = held.State.Now
		return now.Twist,
			now.Chest,
			now.Drop,
			now.Tilt,
			now.Lunge,
			now.Stride,
			nil,
			if now.IsLevel or now.Head then now else nil
	end)
	RunService.PreRender:Connect(frameLabel("PairController1", function(frameDt: number)
		track()
		local onStepping = PairController.OnStepping
		if onStepping then onStepping() end
		local dt = PairController.GetDeltaTime(frameDt)
		for _, held in helds do
			stepHeld(held, dt)
		end
		local onStepped = PairController.OnStepped
		if onStepped then onStepped(dt) end
	end))
	RunService.PreSimulation:Connect(frameLabel("PairController2", animate))
end

return Ignis.Register(PairController)
