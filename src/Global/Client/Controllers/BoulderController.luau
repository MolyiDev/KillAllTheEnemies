-- The Boulder in every hand, in the match and the lobby's range (PlanWeapons.md, tier 3's Mythic): a rock floating
-- over the open right palm raised beside the body, its size the next throw's, heaved down the aim (Client/Utils/
-- boulderMotion), and everything about the rock drawn by Client/Utils/boulderFx from the model's own pieces (the tool's
-- own model is never seen): formed out of stones torn from the floor, thrown, going through bodies and bursting.
-- The throws come from WeaponController (SpellCasters.Boulder), own and others'; each is traced here as the server
-- traces it (WeaponController.TraceThrough, BoulderCore.Stops), so its hits and its burst are drawn where its damage is
-- dealt (WeaponService's Spells/Boulder, RangeService). The local player's timed press (WeaponController.Press) is drawn
-- on their own rock: the ring closing through its window, the snap of a timed one and the crack of one too early.
-- In first person ViewmodelController draws the arm, posed from here (Posers.Rock), and the rock rides its copy of the
-- Handle. The arm and the grip are written after the Animator, on each client, for every holder it sees. Heard through
-- Client/Utils/boulderSounds on boulderFx's beats.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local boulderFx = require(script.Parent.Parent.Utils.boulderFx)
local boulderMotion = require(script.Parent.Parent.Utils.boulderMotion)
local boulderSounds = require(script.Parent.Parent.Utils.boulderSounds)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local jointWrites = require(script.Parent.Parent.Utils.jointWrites)
local fovPunch = require(script.Parent.Parent.Utils.fovPunch)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local wholeTool = require(script.Parent.Parent.Utils.wholeTool)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)
local BoulderCore = require(ReplicatedStorage.GlobalShared.Core.BoulderCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer
local MotionTune = boulderMotion.Tune

local BoulderController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
BoulderController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The view's answer to a burst: a shake fading to nothing BURST_SHAKE_REACH studs off, bigger by its throw's stage
	-- (the boulder's the most), half in first person, where the eye is the hand; to a body it goes through, a small one.
	BURST_SHAKE = 0.9,
	BURST_SHAKE_STAGE = 0.18,
	BURST_SHAKE_REACH = 60,
	BURST_SHAKE_CLOSE = 0.5,
	PLOUGH_SHAKE = 0.35,
	PLOUGH_SHAKE_REACH = 30,
	SHAKE_ROUGHNESS = 0.08,
	SHAKE_SECONDS = 0.25,
	-- A timed press: the lens punched in and a short shake; a cracked rock a smaller shake.
	TIMED_PUNCH = 3.5,
	TIMED_PUNCH_SECONDS = 0.22,
	TIMED_SHAKE = 0.35,
	CRACK_SHAKE = 0.2,
	-- First person's left hand, hanging out of the view (view space).
	FIRST_PERSON_LEFT = Vector3.new(-1.6, -3.6, -0.8),
	-- An R6 root's height over its feet, at an avatar's size.
	ROOT_HEIGHT = 3,
})

local HAND_END = CFrame.new(0, -1, 0)
local ARM_TOP = CFrame.new(0, 1, 0)

-- A throw asked and not yet out of the palm: its count, whether it was timed, and where it goes (traced at the ask).
type TPending = {
	Count: number,
	IsTimed: boolean,
	Stop: Vector3,
	Distance: number,
	Speed: number,
	Surface: RaycastResult?,
	Alongs: { number },
	Eye: Vector3,
	Way: Vector3,
	Radius: number,
}

type THeld = {
	Character: Model,
	Tool: Tool,
	Handle: BasePart,
	Gun: TData.TGun,
	State: boulderMotion.TState,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	Grip: Weld?,
	-- The tool's own model's drawn parts, hidden while it is held: boulderFx draws the rock.
	Parts: { BasePart },
	-- Where the palm closes in its Handle's space at the tool's unit size, and how many times an avatar's size the
	-- holder's body is this frame.
	Palm: Vector3,
	Scale: number,
	-- The last throw's count (0 before any) and when it went (os.clock), for another's rock forming.
	Count: number,
	ThrownAt: number,
	Pending: TPending?,
	-- What boulderFx is told of its rock each frame, written over in place.
	View: boulderFx.TView,
}

local helds: { [Model]: THeld } = {}
-- Scratch: each third-person holder's torso frame this frame, for the arm written after the Animator.
local torsoFrames: { [Model]: CFrame } = {}
local alongs: { number } = {}
local bosses: { boolean } = {}

-- ================================================================ Building

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = wholeTool(tool)
	if not handle then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local parts = {}
	for _, descendant in wornLooks.ToolDescendants(tool) do
		if descendant:IsA("BasePart") and descendant.Transparency < 1 then
			parts[#parts + 1] = descendant
			descendant.Transparency = 1
		end
	end
	local unit = bodyFit.Unit(tool)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return {
		Character = character,
		Tool = tool,
		Handle = handle,
		Gun = gun,
		State = boulderMotion.New(boulderFx.Radius(1, false) or 0.6),
		Torso = torso,
		Root = root,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Parts = parts,
		Palm = gunGrips(gun, handle, tool).Right / unit,
		Scale = 1,
		Count = 0,
		ThrownAt = -math.huge,
		Pending = nil,
		View = {
			Host = handle,
			Rock = CFrame.identity,
			Feet = nil,
			Count = 1,
			Form = 1,
			IsTimed = false,
			IsCracked = false,
			Scale = 1,
			IsRing = false,
			IsClose = false,
		},
	}
end

local function drop(character: Model)
	local held = helds[character]
	if not held then return end
	helds[character] = nil
	torsoFrames[character] = nil
	-- A tool handed back (a revive, the range) shows its own model again.
	for _, part in held.Parts do
		part.Transparency = 0
	end
	boulderFx.Drop(character)
end

-- ================================================================ Posing

-- The torso's frame the motion is written in: the torso's place, the body's facing (it faces the aim while armed).
local function torsoFrameOf(held: THeld): CFrame?
	local torso, root = held.Torso, held.Root
	if not torso or not root then return nil end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then flat = -Vector3.zAxis end
	return CFrame.lookAt(torso.Position, torso.Position + flat)
end

local function isOwnView(held: THeld): boolean
	return held.Character == LocalPlayer.Character and ViewmodelController.IsActive
end

-- The Handle's frame where the rock is drawn this frame and its part: first person's copy (`isOwn`), else the held
-- tool's own.
local function drawnHandle(held: THeld, isOwn: boolean): (CFrame?, BasePart?)
	if isOwn then return ViewmodelController.GetHandle(), ViewmodelController.GetHandlePart() end
	return held.Handle.CFrame, held.Handle
end

-- The rock's middle and turn (world), floating off the hand on its own spring (boulderMotion.Rock): in the torso's
-- frame in third person, and in first person where the view draws that place, off first person's Handle drawn at
-- `handle`. Its -Z looks along the aim, so its +Z (its skull) faces its holder.
local function rockFrame(held: THeld, isOwn: boolean, handle: CFrame, torsoFrame: CFrame?): CFrame
	local state = held.State
	local turn = boulderMotion.RockTurn(state)
	if isOwn then
		local viewHandle = boulderMotion.HeldFirstPerson(state) * CFrame.new(-held.Palm)
		local viewRock = CFrame.new(boulderMotion.FirstPerson(boulderMotion.Rock(state))) * turn
		return handle * viewHandle:Inverse() * viewRock
	end
	if not torsoFrame then return handle * CFrame.new(0, 0, -2) end
	return torsoFrame * CFrame.new(boulderMotion.Rock(state) * held.Scale) * turn
end

-- How far the rock in `held`'s hand has formed (shares of the wait since the last throw; 1 or more whole), and the
-- local player's own press: whether its ring is drawn and whether the rock is cracked.
local function formOf(held: THeld): (number, boolean, boolean)
	if held.Count == 0 then return 1, false, false end
	local now = os.clock()
	if held.Character == LocalPlayer.Character then
		local press = WeaponController.Press
		if press.Interval <= 0 then return 1, false, false end
		local form = (now - press.ShotAt) / press.Interval
		return form, not press.IsSpent and not press.IsCracked, press.IsCracked
	end
	return (now - held.ThrownAt) / math.max(held.Gun.FireInterval, 0.1), false, false
end

-- The rock leaves the palm: drawn flying from where it is drawn now to where the throw was traced to stop, getting
-- there and through each body on the way when the server deals them.
local function release(held: THeld)
	local pending = held.Pending
	held.Pending = nil
	if not pending then return end
	local ploughs = table.create(#pending.Alongs)
	for k, along in pending.Alongs do
		ploughs[k] = { At = along / pending.Speed, Point = pending.Eye + pending.Way * along }
	end
	-- It leaves from where boulderFx drew it last (`From` is set there).
	boulderFx.Throw(held.Character, {
		From = Vector3.zero,
		Stop = pending.Stop,
		Seconds = pending.Distance / pending.Speed,
		Ploughs = ploughs,
		Surface = pending.Surface,
		Radius = pending.Radius,
		Count = pending.Count,
		IsTimed = pending.IsTimed,
		Scale = held.Scale,
	})
end

local function stepHeld(held: THeld, dt: number)
	local scale = bodyFit.Of(held.Root)
	held.Scale = scale
	local state = held.State
	local pending = held.Pending
	-- Until it leaves the palm the rock in the hand is the one thrown, whole; after it, the next forms.
	local isWinding = pending ~= nil
	local count = if pending then pending.Count else held.Count + 1
	local isTimed = pending ~= nil and pending.IsTimed
	boulderMotion.SetRadius(state, boulderFx.Radius(count, isTimed) or state.Radius)
	local isReleased = boulderMotion.Step(state, dt)

	local isOwn = isOwnView(held)
	local torsoFrame = torsoFrameOf(held)
	torsoFrames[held.Character] = if torsoFrame and not isOwn then torsoFrame else nil
	local handle, host = drawnHandle(held, isOwn)
	if not handle or not host then return end
	local form, isRing, isCracked = formOf(held)
	local root = held.Root
	local view = held.View
	view.Host = host
	view.Rock = rockFrame(held, isOwn, handle, torsoFrame)
	view.Feet = if root then root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT * scale else nil
	view.Count = count
	view.Form = if isWinding then 1 else form
	view.IsTimed = isTimed
	view.IsCracked = isCracked and not isWinding
	view.Scale = if isOwn then MotionTune.FIRST_PERSON_SIZE else scale
	view.IsRing = isRing and not isWinding
	view.IsClose = isOwn
	boulderFx.Held(held.Character, view)
	if isReleased then release(held) end
end

-- Every character holding a boulder gets one; one whose tool is gone, or whose holder is down, is dropped.
local function track()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then continue end
		local tool = character:FindFirstChildOfClass("Tool")
		local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
		local held = helds[character]
		if held and held.Tool ~= tool then
			drop(character)
			held = nil
		end
		if not held and tool and gun and gun.Hold == "Rock" then
			local made = newHeld(character, tool, gun)
			if made then helds[character] = made end
		end
	end

	for character, held in helds do
		local humanoid = held.Humanoid
		if not character.Parent or not held.Tool.Parent or (humanoid and humanoid.Health <= 0) then drop(character) end
	end
end

local function render(frameDt: number)
	track()
	local dt = BoulderController.GetDeltaTime(frameDt)
	boulderFx.SetFloorParams(WeaponController.SightParams)
	for _, held in helds do
		stepHeld(held, dt)
	end
	boulderFx.Step(dt, TimeCore.TimeScale)
end

-- After the Animator: the right arm on the palm, through the tool's grip weld, turned as the motion has it.
local function animate()
	for character, torsoFrame in torsoFrames do
		local held = helds[character]
		local torso, shoulder = if held then held.Torso else nil, if held then held.RightShoulder else nil
		if not held or not torso or not shoulder then continue end
		local scale = held.Scale
		local handEnd = bodyFit.Sized(HAND_END, scale)
		local heldFrame = torsoFrame * bodyFit.Sized(boulderMotion.Held(held.State), scale)
		local arm = bodyFit.ReachArm(torso, shoulder, heldFrame.Position, handEnd)

		local grip = held.Grip
		if not grip or not grip.Parent then
			local rightArm = character:FindFirstChild("Right Arm")
			local found = if rightArm then rightArm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		-- The palm is on the arm's hand (a rigid arm has no wrist), and the rock floats over it (boulderFx).
		local hand = (arm * handEnd).Position
		local onArm =
			boulderMotion.PalmOnArm(hand, (arm * bodyFit.Sized(ARM_TOP, scale)).Position, heldFrame.LookVector)
		local palmAt = hand + (onArm - hand) * scale
		local handle = CFrame.new(palmAt) * heldFrame.Rotation * CFrame.new(-held.Palm * scale)
		jointWrites.Grip(grip, arm, handle)
	end
end

-- ViewmodelController's Poser for "Rock": the Handle and both hands as first person draws them, in the view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil, nil, nil end
	local palm = boulderMotion.HeldFirstPerson(held.State)
	return palm * CFrame.new(-held.Palm), boulderMotion.HandFirstPerson(palm), Tune.FIRST_PERSON_LEFT
end

-- Throw `count` of `gun` by `shooter` toward `target`, timed or not: traced now from the head, as the server traces it,
-- and drawn from the palm when the motion lets it go.
local function cast(gun: TData.TGun, shooter: Model, target: Vector3, count: number, _: boolean, isTimed: boolean?)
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

	-- A throw caught before the last left the palm lets that one go now.
	if held.Pending then release(held) end
	local timed = isTimed == true
	-- A timed rock snaps whole in the hand before it goes, whatever was still on its way to it.
	if timed then boulderFx.Snap(shooter) end

	local eye = root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
	-- Drawn as dealt: every blast is the crowd's bigger (PassivesCore.CROWD_AREA).
	local splash = (gun.SplashRadius or 0) * PassivesCore.CROWD_AREA
	local _, radius, width = BoulderCore.Blow(count, timed, gun.Damage, splash, gun.HitRadius)
	table.clear(alongs)
	table.clear(bosses)
	local met, length, wall =
		WeaponController.TraceThrough(eye, target, gun.Range, width + GunsCore.Tune.LAG_PAD, alongs, bosses)
	local ploughed, burstIn = BoulderCore.Stops(count, met, function(k: number): boolean
		return bosses[k]
	end)
	local toTarget = target - eye
	local way = if toTarget.Magnitude > 1e-3 then toTarget.Unit else Vector3.zAxis
	local distance = if burstIn > 0 then alongs[burstIn] else length
	local through = table.create(ploughed)
	for k = 1, ploughed do
		through[k] = alongs[k]
	end
	held.Pending = {
		Count = count,
		IsTimed = timed,
		Stop = eye + way * distance,
		Distance = distance,
		Speed = BoulderCore.Speed(count, gun.ProjectileSpeed or 1),
		Surface = if burstIn > 0 then nil else wall,
		Alongs = through,
		Eye = eye,
		Way = way,
		Radius = radius,
	}
	held.Count = count
	held.ThrownAt = os.clock()
	boulderMotion.Throw(held.State)
end

-- The view shaken by `strength` fading out to `reach` studs, half in first person.
local function shakeNear(at: Vector3, strength: number, reach: number)
	local distance = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - distance / reach
	if share <= 0 then return end
	local shake = strength * share * share
	if ViewmodelController.IsActive then
		shake *= Tune.BURST_SHAKE_CLOSE
	end
	CameraController.Shake(shake, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
end

local function burst(at: Vector3, _: Vector3?, stage: number, isTimed: boolean)
	local strength = Tune.BURST_SHAKE + Tune.BURST_SHAKE_STAGE * stage
	if isTimed then
		strength *= BoulderCore.Tune.TIMED_SIZE
	end
	shakeNear(at, strength, Tune.BURST_SHAKE_REACH)
end

local function plough(at: Vector3, _: number)
	shakeNear(at, Tune.PLOUGH_SHAKE, Tune.PLOUGH_SHAKE_REACH)
end

-- The local player's press as WeaponController judged it: a timed one bursts out of the rock, rushes it whole and
-- punches the lens (it is thrown SNAP_SECONDS later, and pops as it goes), one too early cracks the rock.
local function pressed(verdict: BoulderCore.TVerdict)
	local character = LocalPlayer.Character
	if not character or not helds[character] then return end
	if verdict == "Timed" then
		boulderFx.Perfect(character)
		fovPunch.Punch(Tune.TIMED_PUNCH, Tune.TIMED_PUNCH_SECONDS)
		CameraController.Shake(Tune.TIMED_SHAKE, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
	elseif verdict == "Early" then
		boulderFx.Crack(character)
		CameraController.Shake(Tune.CRACK_SHAKE, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
	end
end

BoulderController.OnCharacterRemoving = function(character: Model)
	drop(character)
end

BoulderController.OnStart = function()
	WeaponController.SpellCasters.Boulder = cast
	WeaponController.OnPress = pressed
	ViewmodelController.Posers.Rock = pose
	boulderFx.OnBurst = burst
	boulderFx.OnPlough = plough
	boulderFx.OnCue = boulderSounds.Cue
	-- After the camera's and WeaponController's PreRender: the view and the aim are this frame's.
	RunService.PreRender:Connect(frameLabel("BoulderController1", render))
	RunService.PreSimulation:Connect(frameLabel("BoulderController2", animate))
end

return Ignis.Register(BoulderController)
