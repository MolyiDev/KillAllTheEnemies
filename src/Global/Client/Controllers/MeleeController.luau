-- The plain melee weapons (Hold "Swing": the Knight Sword, the Mace, the Spear) in every hand, in the match and the lobby's
-- range: held and swung on their own keys (Client/Utils/meleeKinds on meleeMotion), the body turning, sinking and
-- stepping into each blow (BodyPoseController.AddSwing), every swing drawn (Client/Utils/meleeFx) and heard; a blow that
-- meets a body holds the swing a moment and throws its holder's view (viewPunch.Blow). The swings come from
-- WeaponController (SpellCasters.Swing), own and others'; what they hit is the server's (WeaponService's Spells/Swing,
-- RangeService, on MeleeCore's numbers). In first person ViewmodelController draws them, posed from here (Posers.Swing):
-- the hands carry the weapon across the view, so the shoulders move with the swing too.
-- The arms and the grip are written after the Animator, on each client, for every weapon it sees.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local BodyPoseController = require(script.Parent.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(script.Parent.GamepadController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local Utils = script.Parent.Parent.Utils
local blasts = require(Utils.blasts)
local bodyFit = require(Utils.bodyFit)
local floorMap = require(Utils.floorMap)
local frameLabel = require(Utils.frameLabel)
local gunGrips = require(Utils.gunGrips)
local jointWrites = require(Utils.jointWrites)
local meleeMotion = require(Utils.meleeMotion)
local targetHits = require(Utils.targetHits)
local viewPunch = require(Utils.viewPunch)
local wholeTool = require(Utils.wholeTool)
local wornEquipment = require(Utils.wornEquipment)
local swordFx = require(Utils.meleeFx.KnightSword)
local maceFx = require(Utils.meleeFx.Mace)
local spearFx = require(Utils.meleeFx.Spear)
local swordKind = require(Utils.meleeKinds.KnightSword)
local maceKind = require(Utils.meleeKinds.Mace)
local spearKind = require(Utils.meleeKinds.Spear)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local MeleeCore = require(ReplicatedStorage.GlobalShared.Core.MeleeCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)

local LocalPlayer = Players.LocalPlayer
-- Every body drawn here, the match's and the range's dummies alike.
local DrawnBodiesQuery = EnemyWorld:query(Components.CFrame):with(Tags.Enemy):cached()

local MeleeController = {}

-- A weapon's moves and its effects, by its ModelName (which is also its folder under Sounds.Guns).
type TKind = { Spec: any, Fx: any }
local KINDS: { [string]: TKind } = table.freeze({
	KnightSword = { Spec = swordKind, Fx = swordFx },
	Mace = { Spec = maceKind, Fx = maceFx },
	Spear = { Spec = spearKind, Fx = spearFx },
})

local Tune = table.freeze({
	SHAKE_ROUGHNESS = 0.07,
	SHAKE_SECONDS = 0.24,
	-- What a swing that met nobody keeps of its shake, and what third person keeps of a blow's throw of the view.
	MISS_SHAKE = 0.35,
	FAR_KICK = 0.25,
	-- A blow on the floor is felt by everybody near, fading to nothing this far off.
	FLOOR_SHAKE_REACH = 30,
	RUMBLE = 0.45,
	FLOOR_RUMBLE = 0.8,
	RUMBLE_SECONDS = 0.1,
	-- A body's own width in the test of whether a swing will meet one, as MeleeCore's server side takes a body.
	BODY_RADIUS = 1,
	-- A hit by a holder this long after their swing's blow landed is that swing's.
	BITE_WINDOW = 0.5,
	-- The empty hand (a one-handed weapon's) is the swing's while one is out, and the walk's again over this long.
	EMPTY_HAND_RATE = 9,
	FLOOR_PROBE = 4,
	FLOOR_DROP = 12,
	FLOOR_COLOR = Color3.fromRGB(140, 132, 120),
	SOUND_VOICES = 3,
	-- How far a body's size (bodyFit.Of) moves before a held weapon is measured again.
	SCALE_STEP = 0.01,
})

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
MeleeController.GetDeltaTime = function(dt: number): number
	return dt
end

-- A swing's blow to come: when (the swing's own clock, so the match's), its holder's feet and way (as they are until it
-- lands, as the server deals it: MeleeCore.Stand), whether a body stands in its reach, and the sounds played so far.
type TBlow = {
	At: number,
	Kind: MeleeCore.TKind,
	Way: Vector3,
	Feet: Vector3,
	HasBody: boolean,
	IsLanded: boolean,
	Sounded: number,
}

type THeld = {
	Character: Model,
	Tool: Tool,
	-- As its holder has it (their passives on it).
	Gun: TData.TGun,
	Kind: TKind,
	State: meleeMotion.TState,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	LeftShoulder: Motor6D?,
	Grip: Weld?,
	-- How many times an avatar's own size the holder's body is, and where the right palm closes in the Handle, how far
	-- behind it the left one is and how far ahead the tip, all at an avatar's own size.
	Scale: number,
	Palm: Vector3,
	Apart: number,
	Tip: number,
	-- Its effects on the Handle that is drawn now (first person's copy or the tool's own): made anew when that changes.
	Fx: any,
	FxHost: BasePart?,
	Blow: TBlow?,
	-- The match's seconds since it was first held, and until when a blow holds it.
	Clock: number,
	StopUntil: number,
	StruckAt: number,
	Bitten: number,
	-- How much of the empty hand the swing has (0 the walk's to 1).
	Empty: number,
	IsPosed: boolean,
}

local helds: { [Model]: THeld } = {}
-- Tools seen that are none of these (weak: a tool is forgotten with it).
local otherTools: { [Tool]: true } = setmetatable({}, { __mode = "k" }) :: any
-- Sound pools by weapon and bag. The holder's own have pools of their own: SoundsCore merges a cue's repeats, and an ally's
-- swing must never swallow one of theirs.
local soundPools: { [string]: { SoundsCore.TSoundPool } } = {}
-- What a weapon's effects are told each frame, written anew for each (Fx.Step keeps none of it).
local fxFrame = { Dt = 0, Clock = 0, Held = CFrame.identity, IsCutting = false }

-- ================================================================ Building

local function measure(held: THeld, handle: BasePart)
	local grips = gunGrips(held.Gun, handle, held.Tool)
	local scale = bodyFit.Of(held.Root)
	local hands = held.Gun.Hands
	held.Scale = scale
	held.Palm = grips.Right / scale
	held.Apart = (hands.Right.X - hands.Left.X) * held.Gun.Length
	held.Tip = (1 - hands.Right.X) * held.Gun.Length
end

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local kind = KINDS[gun.ModelName]
	local handle = if kind then wholeTool(tool) else nil
	if not handle then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local made: THeld = {
		Character = character,
		Tool = tool,
		Gun = gun,
		Kind = kind,
		State = meleeMotion.New(kind.Spec),
		Torso = torso,
		Root = character:FindFirstChild("HumanoidRootPart") :: BasePart?,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		LeftShoulder = if torso then torso:FindFirstChild("Left Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Scale = 1,
		Palm = Vector3.zero,
		Apart = 0,
		Tip = 0,
		Fx = nil,
		FxHost = nil,
		Blow = nil,
		Clock = 0,
		StopUntil = 0,
		StruckAt = -math.huge,
		Bitten = 0,
		Empty = 0,
		IsPosed = false,
	}
	measure(made, handle)
	return made
end

local function dropFx(held: THeld)
	if held.Fx then held.Kind.Fx.Destroy(held.Fx) end
	held.Fx, held.FxHost = nil, nil
end

local function drop(character: Model)
	local held = helds[character]
	if not held then return end
	dropFx(held)
	helds[character] = nil
end

-- ================================================================ Reading

local function isOwnView(held: THeld): boolean
	return held.Character == LocalPlayer.Character and ViewmodelController.IsActive
end

-- The Handle's frame where the weapon is drawn this frame and its part: first person's copy, else the held tool's own.
local function drawnHandle(held: THeld): (CFrame?, BasePart?)
	if isOwnView(held) then return ViewmodelController.GetHandle(), ViewmodelController.GetHandlePart() end
	local handle = held.Tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return nil, nil end
	return handle.CFrame, handle
end

-- How many times an avatar's own size the weapon is drawn: its holder's, or its hold's in first person.
local function drawnScale(held: THeld): number
	return if isOwnView(held) then held.Kind.Spec.Hold.Scale else held.Scale
end

local function play(held: THeld, node: string, at: Vector3)
	local isOwn = held.Character == LocalPlayer.Character
	local group = held.Gun.ModelName
	local key = `{group}.{node}.{isOwn}`
	local pools = soundPools[key]
	-- Asked again while empty: the bag may not be in the tree yet.
	if not pools or #pools == 0 then
		pools = SoundsCore.CreateVariantPools(`Guns.{group}`, node, Tune.SOUND_VOICES)
		soundPools[key] = pools
	end
	if #pools > 0 then SoundsCore.PlayPooledRandom(pools, at) end
end

-- Whether a drawn body stands where a swing of `gun` from `feet` along `way` lands: it bites as it lands. What it hits is
-- still the server's; this only times the bite to the blow instead of a round trip after.
local function hasBodyInReach(gun: TData.TGun, kind: MeleeCore.TKind, feet: Vector3, way: Vector3): boolean
	for _, cframe in DrawnBodiesQuery do
		local position = (cframe :: CFrame).Position
		if math.abs(position.Y - feet.Y) > MeleeCore.Tune.HEIGHT + 3 then continue end
		local dx, dz = position.X - feet.X, position.Z - feet.Z
		if MeleeCore.At(gun, kind, dx, dz, Tune.BODY_RADIUS, way.X, way.Z) then return true end
	end
	return false
end

-- The arena in a match (sightCast's own), the lobby's world in the lobby (its range's floor and walls).
local lobbyParams: RaycastParams? = nil
local function castParams(): RaycastParams?
	if Workspace:FindFirstChild("Arena") then return nil end
	if lobbyParams then return lobbyParams end
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { lobby }
	lobbyParams = params
	return params
end

-- The floor under `at` and its colour, or `at` itself and a stone grey when there is none in reach.
local function floorUnder(at: Vector3): (Vector3, Color3)
	local floor, _, part = floorMap.Under(at + Vector3.yAxis * Tune.FLOOR_PROBE, Tune.FLOOR_DROP, castParams())
	return floor or at, if part and not part:IsA("Terrain") then part.Color else Tune.FLOOR_COLOR
end

-- ================================================================ Stepping

-- The view's answer to its own blow, and a floor's blow for everybody near.
local function answer(held: THeld, blow: TBlow, at: Vector3)
	local spec = held.Kind.Spec
	local feel = spec.Feel
	local isMet = blow.HasBody or spec.IsFloor == true
	if held.Character ~= LocalPlayer.Character then
		if not spec.IsFloor then return end
		local share = 1 - (Workspace.CurrentCamera.CFrame.Position - at).Magnitude / Tune.FLOOR_SHAKE_REACH
		if share > 0 then
			CameraController.Shake(feel.Shake * share * share, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
		end
		return
	end
	local kick = spec.Swings[held.State.Kind or spec.Order[1]].Kick or Vector3.zero
	viewPunch.Blow(kick * (if isOwnView(held) then 1 else Tune.FAR_KICK))
	local shake = feel.Shake * (if isMet then 1 else Tune.MISS_SHAKE)
	CameraController.Shake(shake, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
	if not isMet then return end
	WeaponController.PunchView(feel.Zoom)
	GamepadController.Rumble(if spec.IsFloor then Tune.FLOOR_RUMBLE else Tune.RUMBLE, Tune.RUMBLE_SECONDS)
end

-- `blow` is moved to where its holder stands and faces now, and looks for a body there.
local function carry(held: THeld, blow: TBlow)
	local root = held.Root
	if not root then return end
	blow.Feet, blow.Way = MeleeCore.Stand(root.CFrame, blow.Way)
	if blow.HasBody then return end
	blow.HasBody = hasBodyInReach(held.Gun, blow.Kind, blow.Feet, blow.Way)
end

local function strike(held: THeld, blow: TBlow, palmFrame: CFrame)
	local spec = held.Kind.Spec
	carry(held, blow)
	blow.IsLanded = true
	held.StruckAt, held.Bitten = held.Clock, 0
	meleeMotion.Struck(held.State)
	local tip = palmFrame * Vector3.new(0, 0, -held.Tip * drawnScale(held))
	if held.Fx then
		held.Kind.Fx.Blow(held.Fx, {
			Feet = blow.Feet,
			Way = blow.Way,
			HasBody = blow.HasBody,
			Held = palmFrame,
			FloorUnder = floorUnder,
		})
	end
	blasts.Add(MeleeCore.ShoveFrom(held.Gun, blow.Feet, blow.Way), MeleeCore.QueryRadius(held.Gun))
	if spec.IsFloor then play(held, "Slam", tip) end
	if blow.HasBody then play(held, "Bite", tip) end
	if blow.HasBody or spec.IsFloor then held.StopUntil = held.Clock + spec.Feel.Stop end
	answer(held, blow, tip)
end

local function stepHeld(held: THeld, frameDt: number)
	local spec, state = held.Kind.Spec, held.State
	held.Clock += frameDt
	local isClose = isOwnView(held)
	held.IsPosed = not isClose
	meleeMotion.Step(state, if held.Clock < held.StopUntil then frameDt * spec.Feel.StopPace else frameDt, isClose)
	local wantsEmpty = if state.Kind then 1 else 0
	held.Empty += (wantsEmpty - held.Empty) * (1 - math.exp(-Tune.EMPTY_HAND_RATE * frameDt))

	local handle, host = drawnHandle(held)
	if not handle or not host then return end
	local scale = drawnScale(held)
	if held.FxHost ~= host then
		dropFx(held)
		held.Fx, held.FxHost =
			held.Kind.Fx.New({
				Host = host,
				Palm = held.Palm * scale,
				Tip = held.Tip * scale,
				IsClose = isClose,
				FloorParams = castParams(),
			}), host
	end
	local palmFrame = handle * CFrame.new(held.Palm * scale)
	local blow = held.Blow
	if blow then
		local pressedFor = held.Clock - blow.At + (held.Gun.Swing :: TData.TGunSwing).HitAfter
		local sounds = spec.Sounds
		while blow.Sounded < #sounds and pressedFor >= sounds[blow.Sounded + 1].At do
			blow.Sounded += 1
			play(held, sounds[blow.Sounded].Node, palmFrame.Position)
		end
		if not blow.IsLanded then
			if held.Clock >= blow.At then
				strike(held, blow, palmFrame)
			elseif held.Clock >= blow.At - MeleeCore.Tune.SWEEP_SECONDS then
				-- Looked for from here on: with no ping the server's kill can take the body before the blow is drawn.
				carry(held, blow)
			end
		end
	end
	fxFrame.Dt, fxFrame.Clock = frameDt, state.Clock
	fxFrame.Held, fxFrame.IsCutting = palmFrame, meleeMotion.IsCutting(state)
	held.Kind.Fx.Step(held.Fx, fxFrame)
end

-- Every character holding one gets one; one whose tool is gone, or whose holder is down, is dropped.
local function track()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then continue end
		local tool = character:FindFirstChildOfClass("Tool")
		local held = helds[character]
		if held and held.Tool == tool then
			if math.abs(bodyFit.Of(held.Root) - held.Scale) < Tune.SCALE_STEP then continue end
			local handle = tool:FindFirstChild("Handle")
			if not handle or not handle:IsA("BasePart") then continue end
			measure(held, handle)
			dropFx(held)
			continue
		end
		if held then drop(character) end
		if not tool or otherTools[tool] then continue end
		local gun = GunsCore.FromToolName(tool.Name)
		if not gun or gun.Hold ~= "Swing" then
			otherTools[tool] = true
			continue
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health <= 0 then continue end
		local made = newHeld(character, tool, wornEquipment.Shape(gun, player))
		if made then helds[character] = made end
	end

	for character, held in helds do
		local humanoid = held.Humanoid
		if not character.Parent or not held.Tool.Parent or (humanoid and humanoid.Health <= 0) then drop(character) end
	end
end

local function render(frameDt: number)
	track()
	local dt = MeleeController.GetDeltaTime(frameDt)
	for _, held in helds do
		stepHeld(held, dt)
	end
	local timeScale = if frameDt > 0 then dt / frameDt else 1
	for _, kind in KINDS do
		kind.Fx.EndFrame(timeScale, dt)
	end
end

-- The arm `shoulder` (its Motor6D) posed as `arm` (the arm part's frame in torso space) over the Animator, `share` of it.
local function setArm(shoulder: Motor6D?, arm: CFrame, share: number)
	if not shoulder then return end
	local pose = shoulder.C0:Inverse() * arm * shoulder.C1
	shoulder.Transform = if share >= 1 then pose else shoulder.Transform:Lerp(pose, share)
end

-- After the Animator: the arms on the weapon and the weapon in the right hand through the tool's grip weld, as the motion
-- has them. The torso has already taken the swing's turn (BodyPoseController), so torso space turns with it.
local function animate()
	for character, held in helds do
		if not held.IsPosed or not held.Torso then continue end
		local state, scale = held.State, held.Scale
		local frame = meleeMotion.Held(state)
		local rightArm = bodyFit.Sized(meleeMotion.ArmFrame(1, state.Now.Hand), scale)
		setArm(held.RightShoulder, rightArm, 1)
		if held.Kind.Spec.Hands == 2 then
			local left = frame * Vector3.new(0, 0, held.Apart + state.Now.Left)
			setArm(held.LeftShoulder, bodyFit.Sized(meleeMotion.ArmFrame(-1, left), scale), 1)
		elseif held.Empty > 0.01 then
			setArm(held.LeftShoulder, bodyFit.Sized(meleeMotion.ArmFrame(-1, state.Now.Off), scale), held.Empty)
		end

		local grip = held.Grip
		if not grip or not grip.Parent then
			local arm = character:FindFirstChild("Right Arm")
			local found = if arm then arm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		jointWrites.Grip(grip, rightArm, bodyFit.Sized(frame, scale) * CFrame.new(-held.Palm * scale))
	end
end

-- BodyPoseController's swing: how far the holder's body turns, leans, sinks, tilts and steps into the blow.
local function swingOf(model: Model): (number?, number?, number?, number?, number?, number?)
	local held = helds[model]
	if not held then return nil end
	local now = held.State.Now
	return now.Twist, now.Chest, now.Drop, now.Tilt, now.Lunge, now.Stride
end

-- ViewmodelController's Poser for "Swing": the Handle, both hands and both shoulders as first person draws them, in the
-- view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil end
	local state, spec = held.State, held.Kind.Spec
	local scale = spec.Hold.Scale
	local now = meleeMotion.ViewNow(state)
	local right, left = meleeMotion.FirstPersonFists(state, held.Apart * scale)
	return meleeMotion.HeldFirstPerson(state) * CFrame.new(-held.Palm * scale),
		right,
		if spec.Hands == 2 then left else now.Off,
		now.Elbow,
		now.ElbowLeft
end

-- Swing number `count` of `gun` by `shooter` toward `target`: its motion begins, and its blow is drawn when it lands, as the
-- server deals it.
local function swing(gun: TData.TGun, shooter: Model, target: Vector3, count: number, isOwn: boolean)
	local held = helds[shooter]
	if not held then
		local tool = shooter:FindFirstChildOfClass("Tool")
		local made = if tool then newHeld(shooter, tool, gun) else nil
		if not made then return end
		held = made
		helds[shooter] = made
	end
	local root = held.Root
	if not root then return end
	-- A swing caught before the last one's blow landed lands that one now.
	local waiting = held.Blow
	if waiting and not waiting.IsLanded then
		local handle = drawnHandle(held)
		if handle then strike(held, waiting, handle * CFrame.new(held.Palm * drawnScale(held))) end
		held.StopUntil = held.Clock
	end

	held.Gun = gun
	local kind = MeleeCore.Kind(count)
	local spec = held.Kind.Spec
	local rate = if isOwn then 1 + WeaponController.GetFireRateBonus() else 1
	meleeMotion.Swing(held.State, spec.Order[if kind == "First" then 1 else 2], gun.FireInterval / rate)
	if held.Fx then held.Kind.Fx.Swing(held.Fx) end
	held.Blow = {
		At = held.Clock + (gun.Swing :: TData.TGunSwing).HitAfter,
		Kind = kind,
		Way = MeleeCore.Way(root.Position, target, root.CFrame.LookVector),
		Feet = root.Position,
		HasBody = false,
		IsLanded = false,
		Sounded = 0,
	}
end

-- A blow by `attackerId` on a body whose chest is at `chest`: their swing's mark on it.
local function bite(attackerId: number, chest: Vector3, isKill: boolean)
	local entity = CharacterCore.GetCharacterByInstanceId(attackerId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	local held = if character then helds[character] else nil
	local blow = if held then held.Blow else nil
	if not held or not blow or not held.Fx or held.Clock - held.StruckAt > Tune.BITE_WINDOW then return end
	held.Bitten += 1
	held.Kind.Fx.Bite(
		held.Fx,
		{ At = chest, Feet = blow.Feet, IsFirst = blow.Kind == "First", IsKill = isKill, Index = held.Bitten }
	)
end

MeleeController.OnCharacterRemoving = function(character: Model)
	drop(character)
end

MeleeController.OnStart = function()
	WeaponController.SpellCasters.Swing = swing
	ViewmodelController.Posers.Swing = pose
	BodyPoseController.AddSwing(swingOf)
	targetHits.Damaged:Connect(function(_, attackerId: number, _, chest: Vector3)
		bite(attackerId, chest, false)
	end)
	targetHits.Killed:Connect(function(_, killerId: number, _, _, chest: Vector3)
		bite(killerId, chest, true)
	end)
	-- After the camera's and WeaponController's PreRender: the view and the aim are this frame's.
	RunService.PreRender:Connect(frameLabel("MeleeController1", render))
	RunService.PreSimulation:Connect(frameLabel("MeleeController2", animate))
end

return Ignis.Register(MeleeController)
