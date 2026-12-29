-- The Fireball in every hand, in the match and the lobby's range (PlanWeapons.md, the tier 1 Epic): a ball of fire
-- floating over the open right palm, its flames twirling round it, pushed out of it (Client/Utils/fireballMotion), gone
-- from the palm from its release until a new one has grown there, and every cast drawn (Client/Utils/fireballFx): the
-- ball flying straight with its flames streaming back, its burst, the scorch, the bodies it kills thrown out burning.
-- The casts come from WeaponController (SpellCasters.Fireball), own and others'; each is traced here as the server
-- traces it (WeaponController.TraceLine), so the burst is drawn where its damage is dealt (WeaponService's
-- Spells/Fireball, RangeService). In first person ViewmodelController draws it, posed from here (Posers.Cast), its copy
-- following the held tool's transparency, glow and the flames' Weld. The arm and the grip are written after the
-- Animator, on each client, for every fireball it sees. Its sounds are played here (Sounds.Guns.Fireball,
-- Assets/sounds/Review/Fireball): the cast, the new ball and the held fire's loop on the caster, the flight riding the
-- ball, the burst and the floor's burning where they are; a body thrown burning is EnemiesController's, once a volley.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local fireballFx = require(script.Parent.Parent.Utils.fireballFx)
local fireballMotion = require(script.Parent.Parent.Utils.fireballMotion)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local jointWrites = require(script.Parent.Parent.Utils.jointWrites)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local wholeTool = require(script.Parent.Parent.Utils.wholeTool)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer
local MotionTune = fireballMotion.Tune

local FireballController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
FireballController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The fire's light is written when it moves this much.
	GLOW_STEP = 0.04,
	-- The view's answer to a burst: a shake fading to nothing BURST_SHAKE_REACH studs off (the caster's own bursts and
	-- anybody's near), half in first person, where the eye is the hand.
	BURST_SHAKE = 1.1,
	BURST_SHAKE_REACH = 50,
	BURST_SHAKE_CLOSE = 0.5,
	SHAKE_ROUGHNESS = 0.08,
	SHAKE_SECONDS = 0.22,
	-- First person's left hand, hanging out of the view (view space).
	FIRST_PERSON_LEFT = Vector3.new(-1.6, -3.6, -0.8),
	-- A flight's sound fades out over this once its ball has burst; the held fire's loop comes in and goes over this.
	FLIGHT_FADE = 0.05,
	HELD_FADE = 0.25,
})

local SOUND_GROUP = "Guns.Fireball"

local HAND_END = CFrame.new(0, -1, 0)
local ARM_TOP = CFrame.new(0, 1, 0)

-- A cast asked and not yet out of the palm: its gun, where it stops (traced as the server traces it, at the ask), how
-- far from the head that is, and what it stopped on.
type TCast = { Gun: TData.TGun, Stop: Vector3, Distance: number, Surface: RaycastResult? }

type THeld = {
	Character: Model,
	Tool: Tool,
	Handle: BasePart,
	Gun: TData.TGun,
	State: fireballMotion.TState,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	Grip: Weld?,
	-- Every part of the ball that is drawn (what a cast copies to fly and a new ball forms from), hidden while it is
	-- out of the palm, those that are its flames (its Spin piece's), and its surfaces, whose fire this lights.
	Parts: { BasePart },
	Flames: { [BasePart]: boolean },
	Surfaces: { SurfaceAppearance },
	Glow: number,
	IsShown: boolean,
	-- The flames' Weld off the Handle (they turn about the ball's line) and its rest.
	Spin: Weld?,
	SpinRest: CFrame,
	-- Where the palm closes and where the ball's middle is, in its Handle's space at the tool's unit size (the Spin
	-- Weld's rest too), how many times an avatar's own size the holder's body is this frame (bodyFit: the motion is
	-- keyed for an avatar, and grown as it is written), and the ball's middle as the ball is drawn this frame.
	Palm: Vector3,
	BallRest: Vector3,
	Scale: number,
	Ball: Vector3,
	Cast: TCast?,
	-- The held fire's loop on the root (nil while the bank lacks it), the Volume it comes up to, and whether a new ball
	-- is growing (its sound starts as it begins).
	Hum: Sound?,
	HumVolume: number,
	IsKindling: boolean,
}

-- A sound fading out once it is done, then destroyed with `Holder` (a stopped Sound never fires the Ended that frees
-- it): a ball's flight, its throwaway Attachment (`Rider`) moved from `From` to `Stop` over `Seconds` (aged on the
-- place's clock, as fireballFx flies the ball) then faded over FLIGHT_FADE, or a held fire's loop (`Seconds` 0, `Fade`
-- HELD_FADE).
type TVoice = {
	Sound: Sound,
	Holder: Instance,
	Rider: Attachment?,
	From: Vector3,
	Stop: Vector3,
	Age: number,
	Seconds: number,
	Fade: number,
	Volume: number,
}

local helds: { [Model]: THeld } = {}
-- Scratch: each third-person holder's torso frame this frame, for the arm written after the Animator.
local torsoFrames: { [Model]: CFrame } = {}
local voices: { TVoice } = {}

-- ================================================================ Building

-- The held fire's loop on `root`, from silence (stepHeld brings it up): nil while the bank lacks it.
local function startHum(root: BasePart?): (Sound?, number)
	-- A bag of one take: FindNamed answers nil for a bag.
	local source = SoundsCore.FindRandom(SOUND_GROUP, "Held")
	if not source or not root then return nil, 0 end
	local hum = source:Clone()
	hum.Volume = 0
	hum.Parent = root
	hum:Play()
	return hum, source.Volume
end

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = wholeTool(tool)
	if not handle then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local parts, surfaces = {}, {}
	for _, descendant in wornLooks.ToolDescendants(tool) do
		-- Only what is drawn: the unseen Handle and Frame (the box the game finds the gun's axes by) stay unseen.
		if descendant:IsA("BasePart") and descendant.Transparency < 1 then
			parts[#parts + 1] = descendant
		elseif descendant:IsA("SurfaceAppearance") then
			surfaces[#surfaces + 1] = descendant
		end
	end
	local spin = handle:FindFirstChild("Spin")
	local spinWeld = if spin and spin:IsA("Weld") then spin else nil
	-- The Spin Weld holds its piece's body; the piece is the Model round it.
	local spinPiece = if spinWeld and spinWeld.Part1 then spinWeld.Part1.Parent else nil
	local flames = {}
	for _, part in parts do
		if spinPiece and part:IsDescendantOf(spinPiece) then flames[part] = true end
	end
	-- At the tool's unit size: it is grown with the body that holds it (bodyFit).
	local unit = bodyFit.Unit(tool)
	local palm = gunGrips(gun, handle, tool).Right / unit
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum, humVolume = startHum(root)
	return {
		Character = character,
		Tool = tool,
		Handle = handle,
		Gun = gun,
		State = fireballMotion.New(),
		Torso = torso,
		Root = root,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Parts = parts,
		Flames = flames,
		Surfaces = surfaces,
		Glow = -1,
		IsShown = true,
		Spin = spinWeld,
		SpinRest = if spinWeld then bodyFit.Sized(spinWeld.C0, 1 / unit) else CFrame.identity,
		Palm = palm,
		Scale = 1,
		-- The Handle's -Z runs up through the ball from the palm.
		BallRest = palm - Vector3.zAxis * MotionTune.BALL,
		Ball = palm - Vector3.zAxis * MotionTune.BALL,
		Cast = nil,
		Hum = hum,
		HumVolume = humVolume,
		IsKindling = false,
	}
end

local function drop(character: Model)
	local held = helds[character]
	if not held then return end
	helds[character] = nil
	torsoFrames[character] = nil
	-- A tool handed back (a revive, the range) shows its ball again, its flames at rest.
	if not held.IsShown then
		for _, part in held.Parts do
			part.Transparency = 0
		end
	end
	local spin = held.Spin
	if spin and spin.Parent then jointWrites.C0(spin, bodyFit.Sized(held.SpinRest, bodyFit.Unit(held.Tool))) end
	fireballFx.Drop(character)
	-- The held fire dies away rather than stopping.
	local hum = held.Hum
	if hum and hum.Parent then
		voices[#voices + 1] = {
			Sound = hum,
			Holder = hum,
			Rider = nil,
			From = Vector3.zero,
			Stop = Vector3.zero,
			Age = 0,
			Seconds = 0,
			Fade = Tune.HELD_FADE,
			Volume = hum.Volume,
		}
	end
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

-- The Handle's frame where the ball is drawn this frame and its part: first person's copy (`isOwn`), else the held
-- tool's own.
local function drawnHandle(held: THeld, isOwn: boolean): (CFrame?, BasePart?)
	if isOwn then return ViewmodelController.GetHandle(), ViewmodelController.GetHandlePart() end
	return held.Handle.CFrame, held.Handle
end

local function setGlow(held: THeld)
	local glow = fireballMotion.Glow(held.State)
	if math.abs(glow - held.Glow) < Tune.GLOW_STEP then return end
	held.Glow = glow
	for _, surface in held.Surfaces do
		surface.EmissiveStrength = glow
	end
end

-- The ball over the palm or not: first person's copy takes the held parts' Transparency (ViewmodelController's
-- mirrors).
local function setShown(held: THeld, isShown: boolean)
	if held.IsShown == isShown then return end
	held.IsShown = isShown
	for _, part in held.Parts do
		part.Transparency = if isShown then 0 else 1
	end
end

-- The ball leaves the palm: drawn flying from where it is drawn now (its Handle at `handle`) to where the cast was
-- traced to stop, getting there when the server deals it.
local function release(held: THeld, handle: CFrame, isOwn: boolean)
	local cast = held.Cast
	held.Cast = nil
	if not cast then return end
	local speed = cast.Gun.ProjectileSpeed or 1
	local seconds = cast.Distance / speed
	fireballFx.Throw(held.Parts, held.Handle.CFrame, handle, held.Ball, {
		Stop = cast.Stop,
		Seconds = seconds,
		Surface = cast.Surface,
		-- Drawn as dealt: every blast is the crowd's bigger (PassivesCore.CROWD_AREA).
		Radius = (cast.Gun.SplashRadius or 0) * PassivesCore.CROWD_AREA,
		IsClose = isOwn,
	})

	-- Its flight's sound rides the ball's line as fireballFx flies it, from where the ball is drawn leaving the palm.
	local from = handle * held.Ball
	local _, sound = SoundsCore.PlayWorldNamed(SOUND_GROUP, "Flight", from)
	local holder = if sound then sound.Parent else nil
	if not sound or not holder or not holder:IsA("Attachment") then return end
	voices[#voices + 1] = {
		Sound = sound,
		Holder = holder,
		Rider = holder,
		From = from,
		Stop = cast.Stop,
		Age = 0,
		Seconds = seconds,
		Fade = Tune.FLIGHT_FADE,
		Volume = sound.Volume,
	}
end

-- A voice a frame on: a flight where its ball is, then fading; false once it is gone.
local function stepVoice(voice: TVoice, dt: number): boolean
	if not voice.Holder.Parent then return false end
	voice.Age += dt
	if voice.Age < voice.Seconds then
		local rider = voice.Rider
		if rider then rider.WorldPosition = voice.From:Lerp(voice.Stop, voice.Age / voice.Seconds) end
		return true
	end
	local share = 1 - (voice.Age - voice.Seconds) / voice.Fade
	if share > 0 then
		voice.Sound.Volume = voice.Volume * share
		return true
	end
	voice.Holder:Destroy()
	return false
end

-- The held fire's loop up to its level, and the new ball's sound as it begins to grow: it swells over the growing and
-- peaks as the ball is whole. A ball held from the start never grew, so nothing sounds on load.
local function stepSounds(held: THeld, dt: number)
	local hum = held.Hum
	if hum and hum.Volume < held.HumVolume then
		hum.Volume = math.min(held.HumVolume, hum.Volume + held.HumVolume * dt / Tune.HELD_FADE)
	end
	local state = held.State
	local isKindling = not state.IsHolding and state.Grown > 0
	if isKindling == held.IsKindling then return end
	held.IsKindling = isKindling
	if isKindling and held.Root then SoundsCore.PlayNamedOnPart(SOUND_GROUP, "Ignite", held.Root) end
end

local function stepHeld(held: THeld, dt: number)
	local scale = bodyFit.Of(held.Root)
	held.Scale = scale
	local state = held.State
	local isReleased, isWhole = fireballMotion.Step(state, dt)
	setGlow(held)
	local spin = held.Spin
	-- gunSpin turns this Weld only while the aim is held, and its step runs first (WeaponController's PreRender). Its
	-- rest is the grown tool's: a Weld written at the size it was measured at stays there as the tool grows. Written
	-- only when it turned (jointWrites, as gunSpin's own writes go).
	if spin and spin.Parent then
		jointWrites.C0(spin, bodyFit.Sized(held.SpinRest, bodyFit.Unit(held.Tool)) * CFrame.Angles(state.Spin, 0, 0))
	end

	local isOwn = isOwnView(held)
	-- First person's copy is drawn at the ball's unit size.
	held.Ball = held.BallRest * (if isOwn then 1 else scale)
	local torsoFrame = torsoFrameOf(held)
	torsoFrames[held.Character] = if torsoFrame and not isOwn then torsoFrame else nil
	local handle, host = drawnHandle(held, isOwn)
	if handle and host then
		if isReleased then release(held, handle, isOwn) end
		-- The Handle's -Z (its LookVector) is up through the ball.
		local ball = handle * held.Ball
		fireballFx.Held(held.Character, host, ball, handle.LookVector, state.IsHolding, state.Grown, isOwn)
		fireballFx.Form(held.Character, held, host, handle, state.IsHolding, state.Grown)
		if isWhole then fireballFx.Ignite(ball, handle.LookVector, isOwn) end
	end
	setShown(held, state.IsHolding)
	stepSounds(held, dt)
end

-- Every character holding a fireball gets one; one whose tool is gone, or whose holder is down, is dropped.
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
		if not held and tool and gun and gun.Hold == "Cast" then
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
	local dt = FireballController.GetDeltaTime(frameDt)
	for _, held in helds do
		stepHeld(held, dt)
	end
	for index = #voices, 1, -1 do
		if stepVoice(voices[index], dt) then continue end
		voices[index] = voices[#voices]
		voices[#voices] = nil
	end
	fireballFx.Step(dt)
end

-- After the Animator: the right arm on the palm and the ball floating over its hand, through the tool's grip weld,
-- turned as the motion has it.
local function animate()
	for character, torsoFrame in torsoFrames do
		local held = helds[character]
		local torso, shoulder = if held then held.Torso else nil, if held then held.RightShoulder else nil
		if not held or not torso or not shoulder then continue end
		local scale = held.Scale
		local handEnd = bodyFit.Sized(HAND_END, scale)
		local heldFrame = torsoFrame * bodyFit.Sized(fireballMotion.Held(held.State), scale)
		local arm = bodyFit.ReachArm(torso, shoulder, heldFrame.Position, handEnd)

		local grip = held.Grip
		if not grip or not grip.Parent then
			local rightArm = character:FindFirstChild("Right Arm")
			local found = if rightArm then rightArm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		-- The palm is on the arm's hand (fireballMotion.PalmOnArm: a rigid arm has no wrist), and the ball floats over
		-- it.
		local hand = (arm * handEnd).Position
		local onArm =
			fireballMotion.PalmOnArm(hand, (arm * bodyFit.Sized(ARM_TOP, scale)).Position, heldFrame.LookVector)
		local palmAt = hand + (onArm - hand) * scale
		local float = CFrame.new(0, 0, -fireballMotion.Float(held.State) * scale)
		local handle = CFrame.new(palmAt) * heldFrame.Rotation * float * CFrame.new(-held.Palm * scale)
		jointWrites.Grip(grip, arm, handle)
	end
end

-- ViewmodelController's Poser for "Cast": the held ball's Handle and both hands as first person draws them, in the
-- view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil, nil, nil end
	local palm = fireballMotion.HeldFirstPerson(held.State)
	local float = CFrame.new(0, 0, -fireballMotion.Float(held.State))
	return palm * float * CFrame.new(-held.Palm), fireballMotion.HandFirstPerson(palm), Tune.FIRST_PERSON_LEFT
end

-- A cast of `gun` by `shooter` toward `target`: traced now from the head, as the server traces it, and drawn from the
-- palm when the motion lets it go.
local function cast(gun: TData.TGun, shooter: Model, target: Vector3, _: number, _: boolean)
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

	-- A cast caught before the last left the palm lets that one go now.
	if held.Cast then
		local isOwn = isOwnView(held)
		local handle = drawnHandle(held, isOwn)
		if handle then release(held, handle, isOwn) end
	end
	local head = root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
	local stop, distance, surface = WeaponController.TraceLine(gun, head, target)
	held.Cast = { Gun = gun, Stop = stop, Distance = distance, Surface = surface }
	fireballMotion.Cast(held.State)
	SoundsCore.PlayNamedOnPart(SOUND_GROUP, "Cast", root)
end

-- A burst: its sound, the floor's burning where its scorch is (`floor`, nil when none), and the view shaken by how
-- near it is.
local function burst(at: Vector3, floor: Vector3?)
	SoundsCore.PlayWorldNamed(SOUND_GROUP, "Burst", at)
	if floor then SoundsCore.PlayWorldNamed(SOUND_GROUP, "Burning", floor) end

	local distance = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - distance / Tune.BURST_SHAKE_REACH
	if share <= 0 then return end
	local shake = Tune.BURST_SHAKE * share * share
	if ViewmodelController.IsActive then
		shake *= Tune.BURST_SHAKE_CLOSE
	end
	CameraController.Shake(shake, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
end

FireballController.OnCharacterRemoving = function(character: Model)
	drop(character)
end

FireballController.OnStart = function()
	WeaponController.SpellCasters.Fireball = cast
	ViewmodelController.Posers.Cast = pose
	fireballFx.OnBurst = burst
	-- After the camera's and WeaponController's PreRender: the view and the aim are this frame's.
	RunService.PreRender:Connect(frameLabel("FireballController1", render))
	RunService.PreSimulation:Connect(frameLabel("FireballController2", animate))
end

return Ignis.Register(FireballController)
