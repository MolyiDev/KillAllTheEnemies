-- The Giant Hands in every hand, in the match and the lobby's range (PlanWeapons.md, tier 4's Mythic): the heart of The Core
-- between its holder's arms, each cut in two in his stone (Utils/giantHandsMotion, giantHandsStone), and the giant's, out of the
-- floor (Utils/giantHandsPose), drawn with all else by Utils/giantHandsFx and heard through Utils/giantHandsSounds on its beats.
-- A shot is a plan (GiantHandsCore.Plan). The local player's is made and drawn at the press (SpellCasters.Hands) and put
-- right by the server's word as it comes (GiantHands.Raised); everybody else's is drawn on that word alone, which comes as long
-- before its blows as they are dealt after it.
-- In first person ViewmodelController draws the arms, posed from here (Posers.Puppet), its copy of the heart taking each
-- piece's place off the held tool's own. In third person both arms, the heart and its stones are written after the Animator.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkClasses = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkClasses)
local BodyPoseController = require(script.Parent.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(script.Parent.GamepadController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local Utils = script.Parent.Parent.Utils
local bodyFit = require(Utils.bodyFit)
local fovPunch = require(Utils.fovPunch)
local frameLabel = require(Utils.frameLabel)
local giantHandsFx = require(Utils.giantHandsFx)
local giantHandsMotion = require(Utils.giantHandsMotion)
local giantHandsSounds = require(Utils.giantHandsSounds)
local jointWrites = require(Utils.jointWrites)
local launches = require(Utils.launches)
local wholeTool = require(Utils.wholeTool)
local wornEquipment = require(Utils.wornEquipment)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local GiantHandsCore = require(ReplicatedStorage.GlobalShared.Core.GiantHandsCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local TData = require(ReplicatedStorage.Types.TData)

local LocalPlayer = Players.LocalPlayer

local GiantHandsController = {}

-- A frame's seconds on the place's clock (WeaponRunController sets it, as the other spells').
GiantHandsController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The view's answer to each beat: how hard, and how far off it is still felt (studs), its seconds and the lens' punch.
	BEATS = table.freeze({
		Rise = { Shake = 0.55, Reach = 55, Seconds = 0.22, Punch = 1.2, Buzz = 0.5 },
		Fall = { Shake = 1.15, Reach = 70, Seconds = 0.32, Punch = 2.2, Buzz = 0.8 },
		Shut = { Shake = 0.85, Reach = 60, Seconds = 0.26, Punch = 1.8, Buzz = 0.75 },
		Meet = { Shake = 2, Reach = 110, Seconds = 0.5, Punch = 5, Buzz = 1 },
	}) :: { [string]: { Shake: number, Reach: number, Seconds: number, Punch: number, Buzz: number } },
	SHAKE_ROUGHNESS = 0.075,
	PUNCH_SECONDS = 0.24,
	-- In first person, where the eye is the hands; and what somebody else's is to you.
	SHAKE_CLOSE = 0.5,
	SHAKE_OTHERS = 0.55,
	-- The local player's own shots not yet answered by the server are kept this long.
	ASKED_SECONDS = 1.5,
	-- Drawn already, its hand is moved to the server's place only if that is further than this (studs).
	MOVED = 2,
	-- A blow breaks so many bodies on the spot; the rest are thrown.
	BREAKS = 8,
	-- A body killed this near the holder is thrown away from them, at least this fast (studs a second).
	THROW_CLEAR = 22,
	THROW_AWAY = 9,
	-- A character seen for less than this stood up with its weapon in hand: nothing is heard of it.
	SETTLE_SECONDS = 1,
	-- Nobody looks at a holder this far off: it stands as it is.
	FAR = 190,
	-- A turn faster than this is a teleport.
	TURN_MOST = 14,
})

local AXES = giantHandsMotion.AXES
-- An R6 body's soles under its root.
local FEET = 3

-- `Center`: from a piece's pivot to its part's middle; `Stone`: its number among the heart's stones, 0 for the heart itself.
type TPiece = { Weld: Weld, Part: BasePart, Center: CFrame, Stone: number }

-- `Broken`: how many bodies each of its blows broke, by the fifth of a second it came in.
type TShot = { Plan: GiantHandsCore.TPlan, At: number, Broken: { [number]: number } }

type THeld = {
	Character: Model,
	Tool: Tool,
	Gun: TData.TGun,
	State: giantHandsMotion.TState,
	Root: BasePart,
	Torso: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	LeftShoulder: Motor6D?,
	Grip: Weld?,
	Pieces: { TPiece },
	-- The heart's own part on the held tool.
	Heart: BasePart,
	Scale: number,
	IsClose: boolean,
	IsPosed: boolean,
	-- Come to hand just now, drawn and not stood up with.
	IsFresh: boolean,
	-- The same, for as long as it is held: its arms come together as it is taken up.
	IsTaken: boolean,
	Look: Vector3,
	View: giantHandsFx.TView,
}

-- The local player's shot as it was asked: answered by the server's count (Raised).
type TAsked = { Count: number, At: number, Plan: GiantHandsCore.TPlan, Gun: TData.TGun }

local helds: { [Model]: THeld } = {}
local otherTools: { [Tool]: true } = setmetatable({}, { __mode = "k" }) :: any
local seenAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
-- Each shooter's last shots, for what their blows throw (launches).
local shots: { [Model]: { TShot } } = {}
local asked: { TAsked } = {}
local clock = 0

-- ================================================================ Building

local function piecesOf(tool: Tool, handle: BasePart): { TPiece }
	local unit = bodyFit.Unit(tool)
	local pieces = {}
	for _, weld in handle:GetChildren() do
		local part = if weld:IsA("Weld") then weld.Part1 else nil
		local stone = if weld.Name == "Heart" then 0 else tonumber(string.match(weld.Name, "^Shell(%d)$"))
		if not part or not stone then continue end
		local origin = part:FindFirstChild("Origin")
		local pivot = if origin and origin:IsA("Attachment") then origin.Position / unit else Vector3.zero
		pieces[#pieces + 1] = { Weld = weld :: Weld, Part = part, Center = CFrame.new(-pivot), Stone = stone }
	end
	return pieces
end

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = wholeTool(tool)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not handle or not root or not root:IsA("BasePart") then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local pieces = piecesOf(tool, handle)
	local heart = handle
	for _, piece in pieces do
		if piece.Stone == 0 then heart = piece.Part end
	end

	return {
		Character = character,
		Tool = tool,
		Gun = gun,
		State = giantHandsMotion.New(),
		Root = root,
		Torso = torso,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		LeftShoulder = if torso then torso:FindFirstChild("Left Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Pieces = pieces,
		Heart = heart,
		Scale = bodyFit.Of(root),
		IsClose = false,
		IsPosed = false,
		IsFresh = false,
		IsTaken = false,
		Look = root.CFrame.LookVector,
		View = {
			Heart = CFrame.identity,
			Scale = 1,
			Charge = 0,
			Beat = 1,
			IsClose = false,
			Host = handle,
			IsFresh = false,
			Base = CFrame.identity,
			Meet = Vector3.zero,
			IsGold = gun.IsGold == true,
			RightThrow = { Reach = 0, Push = 0, Turn = 0, Meet = 0 },
			LeftThrow = { Reach = 0, Push = 0, Turn = 0, Meet = 0 },
		},
	}
end

local function drop(character: Model)
	if not helds[character] then return end
	helds[character] = nil
	giantHandsFx.Drop(character)
	giantHandsSounds.Drop(character)
end

-- Every character holding one gets one; one whose tool is gone, or whose holder is down, is dropped.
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
		if not gun or gun.Hold ~= "Puppet" then
			otherTools[tool] = true
			continue
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local made = if humanoid and humanoid.Health <= 0 then nil else newHeld(character, tool, gun)
		if not made then continue end
		made.IsFresh = now - seen >= Tune.SETTLE_SECONDS
		made.IsTaken = made.IsFresh
		helds[character] = made
		giantHandsFx.Warm(made.View.IsGold)
		if character == LocalPlayer.Character then
			table.clear(asked)
			WeaponController.SpellDrift = 0
		end
	end

	for character, held in helds do
		local humanoid = held.Humanoid
		if not character.Parent or not held.Tool.Parent or (humanoid and humanoid.Health <= 0) then drop(character) end
	end
end

-- ================================================================ Posing

-- The heart and its stones on their Welds: the Handle is the heart's own frame, so only what moves against it is written.
local function layPieces(held: THeld)
	local state, scale = held.State, held.Scale
	for _, piece in held.Pieces do
		local frame = AXES * piece.Center
		if piece.Stone > 0 then frame = AXES * giantHandsMotion.Stone(state, piece.Stone) * piece.Center end
		jointWrites.C0(piece.Weld, bodyFit.Sized(frame, scale) * piece.Weld.C1)
	end
end

-- Where the heart is drawn this frame (world), and its part there.
local function drawnHeart(held: THeld): (CFrame?, BasePart?)
	if held.IsClose then
		local handle = ViewmodelController.GetHandlePart()
		return ViewmodelController.GetHandle(), ViewmodelController.GetPiece("Heart") or handle
	end
	local handle = held.Tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return nil, nil end
	return handle.CFrame, held.Heart
end

local function stepHeld(held: THeld, dt: number, frameDt: number)
	local root, state = held.Root, held.State
	held.Scale = bodyFit.Of(root)
	held.IsClose = held.Character == LocalPlayer.Character and ViewmodelController.IsActive
	local isFar = (root.Position - Workspace.CurrentCamera.CFrame.Position).Magnitude > Tune.FAR
	held.IsPosed = not held.IsClose and not isFar
	if isFar then return end

	local look = root.CFrame.LookVector
	local turn = 0
	if frameDt > 1e-3 then
		turn = held.Look:Cross(look).Y / frameDt
		if math.abs(turn) > Tune.TURN_MOST then turn = 0 end
	end
	held.Look = look
	local velocity = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity)
	local frame, heart = drawnHeart(held)
	local charge = state.Charge
	local beat = if heart
		then giantHandsSounds.Held(held.Character, charge, held.IsFresh, state.WantCharge >= 1)
		else nil
	held.IsFresh = false
	giantHandsMotion.Step(state, dt, velocity, turn, BodyPoseController.IsRiding(held.Character), beat or 1)
	-- First person's copy reads its places off the held tool's own Welds.
	if held.IsClose then layPieces(held) end
	if not frame or not heart then return end

	local view = held.View
	view.Host = heart
	view.Heart = frame
	view.Scale = if held.IsClose then giantHandsMotion.Hold.Scale else held.Scale
	view.Charge = charge
	view.Beat = beat or 1
	view.IsClose = held.IsClose
	view.IsFresh = held.IsTaken
	held.IsTaken = false
	local torso = held.Torso
	if held.IsClose then
		view.Base = Workspace.CurrentCamera.CFrame
		view.Meet = view.Base * giantHandsMotion.Tune.VIEW_MEET
		view.Ground = nil
	else
		view.Base = if torso then torso.CFrame else root.CFrame
		view.Meet = root.CFrame * (giantHandsMotion.Tune.MEET * held.Scale)
		view.Ground = root.Position.Y - FEET * held.Scale
	end
	giantHandsMotion.Throws(state, view.RightThrow, view.LeftThrow)
	giantHandsFx.Held(held.Character, view)
end

local function render(frameDt: number)
	track()
	local dt = GiantHandsController.GetDeltaTime(frameDt)
	clock += dt
	for _, held in helds do
		stepHeld(held, dt, frameDt)
	end
	giantHandsFx.Step(dt, TimeCore.TimeScale)
end

local function setArm(shoulder: Motor6D?, arm: CFrame)
	if shoulder then shoulder.Transform = shoulder.C0:Inverse() * arm * shoulder.C1 end
end

-- After the Animator: both arms, and the Handle where the heart floats, through the tool's grip Weld.
local function animate()
	for character, held in helds do
		if not held.IsPosed then continue end
		local state, scale = held.State, held.Scale
		local right, left = giantHandsMotion.Arms(state)
		local rightArm = bodyFit.Sized(right, scale)
		setArm(held.RightShoulder, rightArm)
		setArm(held.LeftShoulder, bodyFit.Sized(left, scale))
		local grip = held.Grip
		if not grip or not grip.Parent then
			local arm = character:FindFirstChild("Right Arm")
			local found = if arm then arm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		local heart = giantHandsMotion.Heart(state)
		jointWrites.Grip(grip, rightArm, bodyFit.Sized(heart * giantHandsMotion.Round(state), scale))
		layPieces(held)
	end
end

-- ViewmodelController's Poser for "Puppet": the heart's frame (the Handle's) and both fists in the view.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil end
	local state = held.State
	if not held.IsClose then
		-- The view's first frame is drawn before the next step.
		held.IsClose = true
		layPieces(held)
	end
	local heart = giantHandsMotion.ViewHeart(state)
	local rightFrom, leftFrom = giantHandsMotion.ViewShoulders()
	return heart * giantHandsMotion.Round(state),
		giantHandsMotion.ViewRight(state),
		giantHandsMotion.ViewLeft(state),
		rightFrom,
		leftFrom
end

-- ================================================================ Shots

local function eyeOf(shooter: Model): Vector3
	local root = shooter:FindFirstChild("HumanoidRootPart")
	local at = if root and root:IsA("BasePart") then root.Position else shooter:GetPivot().Position
	return at + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
end

local function raise(gun: TData.TGun, shooter: Model, plan: GiantHandsCore.TPlan, isOwn: boolean)
	local list = shots[shooter]
	if not list then
		list = {}
		shots[shooter] = list
	end
	for index = #list, 1, -1 do
		if clock - list[index].At > list[index].Plan.Gone + 1 then table.remove(list, index) end
	end
	list[#list + 1] = { Plan = plan, At = clock, Broken = {} }
	local held = helds[shooter]
	if held then
		giantHandsMotion.Cast(held.State, plan.Kind, plan.Hands[1].Side, GiantHandsCore.Charge(plan.Count, gun))
	end
	-- By what is in the hand: the local player's own shots come with the plain weapon (WeaponController.Gun, no look told).
	local isGold = if held then held.Gun.IsGold == true else gun.IsGold == true
	giantHandsFx.Cast(shooter, plan, eyeOf(shooter), isOwn, isGold)
end

-- The local player's shot, drawn at the press.
local function cast(gun: TData.TGun, shooter: Model, target: Vector3, count: number, isOwn: boolean)
	if not isOwn then return end
	local own = count - WeaponController.SpellDrift
	local floor, way, spots = GiantHandsCore.Ground(gun, own, eyeOf(shooter), target, function(from, offset)
		return sightCast(from, offset, WeaponController.SightParams)
	end)
	local plan = GiantHandsCore.Plan(gun, own, floor, way, spots)
	asked[#asked + 1] = { Count = count, At = os.clock(), Plan = plan, Gun = gun }
	raise(gun, shooter, plan, true)
end

-- The server's word on the local player's shot: its count says which of the three it was, its floor where.
local function settle(shooter: Model, count: number, floor: Vector3, way: Vector3, spots: { Vector3 })
	local now = os.clock()
	while asked[1] and now - asked[1].At > Tune.ASKED_SECONDS do
		table.remove(asked, 1)
	end
	local ping = LocalPlayer:GetNetworkPing()
	local best, off = nil, math.huge
	for index, one in asked do
		local away = math.abs(now - one.At - ping)
		if away < off then
			best, off = index, away
		end
	end
	if not best then return end
	local mine = asked[best]
	for _ = 1, best do
		table.remove(asked, 1)
	end
	WeaponController.SpellDrift = mine.Count - count
	local plan = mine.Plan
	local isHidden = now - mine.At < GiantHandsCore.Tune.RISE
	if not isHidden and (plan.Count ~= count or (plan.Floor - floor).Magnitude < Tune.MOVED) then return end

	-- Written over in place: the hand drawn is this plan's.
	local told: { [string]: any } = GiantHandsCore.Plan(mine.Gun, count, floor, way, spots) :: any
	local isOther = plan.Kind ~= told.Kind or plan.Hands[1].Side ~= told.Hands[1].Side
	for key, value in told do
		(plan :: any)[key] = value
	end
	local held = helds[shooter]
	if not isOther or not held then return end
	local state = held.State
	local since = state.Clock - state.ThrownAt
	giantHandsMotion.Cast(state, plan.Kind, plan.Hands[1].Side, GiantHandsCore.Charge(count, mine.Gun))
	state.ThrownAt -= since
	state.Holder.At -= since
end

NetworkClasses.Server.GiantHands.Raised.On(
	function(shooterId: number, count: number, floor: Vector3, way: Vector3, spots: { Vector3 })
		local entity = CharacterCore.GetCharacterByInstanceId(shooterId)
		local shooter = if entity then World:get(entity, Components.Model) else nil
		if not shooter then return end
		if shooter == LocalPlayer.Character then
			settle(shooter, count, floor, way, spots)
			return
		end
		local tool = shooter:FindFirstChildOfClass("Tool")
		local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
		if not gun or gun.Hold ~= "Puppet" then return end
		local shaped = wornEquipment.Shape(gun, Players:GetPlayerFromCharacter(shooter))
		raise(shaped, shooter, GiantHandsCore.Plan(shaped, count, floor, way, spots), false)
	end
)

-- The throw of a body near its holder turned off them: flying at their face it is all that first person shows.
local function pastHolder(root: BasePart?, feet: Vector3, velocity: Vector3): Vector3
	if not root then return velocity end
	local off = Vector3.new(feet.X - root.Position.X, 0, feet.Z - root.Position.Z)
	local distance = off.Magnitude
	if distance < 0.5 or distance > Tune.THROW_CLEAR then return velocity end
	local away = off / distance
	return velocity + away * math.max(Tune.THROW_AWAY - velocity:Dot(away), 0)
end

-- What a body killed by one of `killerId`'s hands does (launches.Asks): thrown by the blow that stood there, or broken where
-- it is, the first few of a blow alone.
local function thrown(killerId: number, feet: Vector3): (launches.TLaunch?, boolean?)
	local entity = CharacterCore.GetCharacterByInstanceId(killerId)
	local shooter = if entity then World:get(entity, Components.Model) else nil
	local root = if entity then World:get(entity, Components.HumanoidRootPart) else nil
	local list = if shooter then shots[shooter] else nil
	if not list then return nil, nil end
	local late = if shooter == LocalPlayer.Character then LocalPlayer:GetNetworkPing() else 0
	for index = #list, 1, -1 do
		local shot = list[index]
		local age = clock - shot.At - late
		local velocity, breaks = GiantHandsCore.Throw(shot.Plan, age, feet)
		if not velocity then continue end
		if breaks then
			local blow = math.floor(age * 5)
			local broken = (shot.Broken[blow] or 0) + 1
			shot.Broken[blow] = broken
			if broken <= Tune.BREAKS then return nil, true end
		end
		return launches.Thrown(feet, pastHolder(root, feet, velocity)), false
	end
	-- None of this one's: the next is asked.
	return nil, nil
end

-- A beat of a hand: the view's answer, by how far off it is, and its sound.
local function beat(plan: GiantHandsCore.TPlan, name: string, at: Vector3, isOwn: boolean)
	giantHandsSounds.Beat(plan, name, at, isOwn)
	local answer = Tune.BEATS[name]
	if not answer then return end
	local share = 1 - (Workspace.CurrentCamera.CFrame.Position - at).Magnitude / answer.Reach
	if share <= 0 then return end
	local felt = math.min(share * 1.6, 1) * (if isOwn then 1 else Tune.SHAKE_OTHERS)
	local close = if ViewmodelController.IsActive then Tune.SHAKE_CLOSE else 1
	CameraController.Shake(answer.Shake * felt * close, Tune.SHAKE_ROUGHNESS, answer.Seconds)
	if not isOwn then return end
	fovPunch.Punch(answer.Punch * felt, Tune.PUNCH_SECONDS)
	GamepadController.Rumble(answer.Buzz * felt, answer.Seconds)
end

-- ================================================================ Wiring

GiantHandsController.OnCharacterRemoving = function(character: Model)
	drop(character)
	shots[character] = nil
end

GiantHandsController.OnStart = function()
	WeaponController.SpellCasters.Hands = cast
	ViewmodelController.Posers.Puppet = pose
	giantHandsFx.OnBeat = beat
	table.insert(launches.Asks, thrown)
	BodyPoseController.AddSwing(function(model: Model)
		local held = helds[model]
		if not held then return nil end
		local body = held.State.Body
		return body.Twist, body.Chest, body.Drop, body.Tilt, body.Lunge, body.Stride, nil, body
	end)
	-- After the camera's and WeaponController's PreRender: the view and the aim are this frame's.
	RunService.PreRender:Connect(frameLabel("GiantHandsController1", render))
	RunService.PreSimulation:Connect(frameLabel("GiantHandsController2", animate))
end

return Ignis.Register(GiantHandsController)
