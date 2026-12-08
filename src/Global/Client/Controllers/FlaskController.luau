-- The Poison Flask in every hand, in the match and the lobby's range (PlanWeapons.md, the tier 3 Epic): held up in the
-- right hand and thrown (Client/Utils/flaskMotion), the poison in it breathing light and fuming, the flask gone from the
-- hand from its release until the next comes up from the hip, and every throw drawn (Client/Utils/flaskFx): the flask
-- flying its lob, breaking, the puddle it leaves. The throws come from WeaponController (SpellCasters.Flask), own and
-- others'; each is traced here as the server traces it (WeaponController.TraceLob, FlaskCore), so the break and the
-- puddle are drawn where its damage is dealt (WeaponService's Spells/Flask, RangeService). In first person
-- ViewmodelController draws it, posed from here (Posers.Throw), its copy following the held tool's transparency and
-- glow. The arm and the grip are written after the Animator, on each client, for every flask it sees. Its sounds are
-- played here (Sounds.Guns.PoisonFlask, Assets/sounds/Review/PoisonFlask): the throw and the next flask on the thrower,
-- the flight riding the flask, the break, the smog and the cork where they happen; a body stirring the smog and one it
-- melts are EnemiesController's, once a volley.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local flaskFx = require(script.Parent.Parent.Utils.flaskFx)
local flaskMotion = require(script.Parent.Parent.Utils.flaskMotion)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)
local FlaskCore = require(ReplicatedStorage.GlobalShared.Core.FlaskCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local TData = require(ReplicatedStorage.Types.TData)

local LocalPlayer = Players.LocalPlayer
local MotionTune = flaskMotion.Tune

local FlaskController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
FlaskController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The poison's light is written when it moves this much.
	GLOW_STEP = 0.04,
	-- The view's answer to a break: a shake fading to nothing BREAK_SHAKE_REACH studs off (the holder's own breaks
	-- and anybody's near).
	BREAK_SHAKE = 0.9,
	BREAK_SHAKE_REACH = 45,
	SHAKE_ROUGHNESS = 0.08,
	SHAKE_SECONDS = 0.2,
	-- First person's left hand, hanging out of the view (view space).
	FIRST_PERSON_LEFT = Vector3.new(-1.6, -3.6, -0.8),
	-- The flight's sound goes over this long as the flask breaks (the break covers it).
	FLIGHT_FADE = 0.05,
})

local SOUND_GROUP = "Guns.PoisonFlask"

local HAND_END = CFrame.new(0, -1, 0)

-- A throw asked and not yet out of the hand: its gun, its lob (traced as the server traces it, at the ask), the floor
-- its puddle lies on, and the throw's flat way.
type TThrow = {
	Gun: TData.TGun,
	Path: GunsCore.TLobPath,
	Floor: Vector3?,
	Normal: Vector3?,
	Way: Vector3,
}

type THeld = {
	Character: Model,
	Tool: Tool,
	Handle: BasePart,
	Gun: TData.TGun,
	State: flaskMotion.TState,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	Grip: Weld?,
	-- The flask's mesh (what a throw copies to fly) and every part of it that is drawn, hidden while it is out of the
	-- hand, and its surfaces, whose poison this lights.
	Body: BasePart?,
	Parts: { BasePart },
	Surfaces: { SurfaceAppearance },
	Glow: number,
	IsShown: boolean,
	-- Where the palm closes, in its Handle's space at the tool's unit size, and how many times an avatar's own size
	-- the holder's body is this frame (bodyFit: the motion is keyed for an avatar, and grown as it is written).
	Palm: Vector3,
	Scale: number,
	Throw: TThrow?,
}

local helds: { [Model]: THeld } = {}
-- Scratch: each third-person holder's torso frame this frame, for the arm written after the Animator.
local torsoFrames: { [Model]: CFrame } = {}
-- A flight's sound and the throwaway Attachment PlayWorldNamed plays it on: gone when the take ends on its own, and
-- destroyed here once faded, since a stopped Sound never fires the Ended that frees it.
type TVoice = { Sound: Sound, Holder: Attachment, FadeAt: number, Volume: number }

-- Each flask in the air's flight sound, by its flying copy, and those fading as their flask broke.
local flightVoices: { [BasePart]: TVoice } = {}
local fadingVoices: { TVoice } = {}

-- ================================================================ Building

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local parts, surfaces, body = {}, {}, nil
	for _, descendant in wornLooks.ToolDescendants(tool) do
		-- Only what is drawn: the unseen Handle and Frame (the box the game finds the gun's axes by) stay unseen.
		if descendant:IsA("BasePart") and descendant.Transparency < 1 then
			parts[#parts + 1] = descendant
			if not body and descendant:IsA("MeshPart") then body = descendant end
		elseif descendant:IsA("SurfaceAppearance") then
			surfaces[#surfaces + 1] = descendant
		end
	end
	return {
		Character = character,
		Tool = tool,
		Handle = handle,
		Gun = gun,
		State = flaskMotion.New(),
		Torso = torso,
		Root = character:FindFirstChild("HumanoidRootPart") :: BasePart?,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Body = body,
		Parts = parts,
		Surfaces = surfaces,
		Glow = -1,
		IsShown = true,
		Palm = gunGrips(gun, handle, tool).Right / bodyFit.Unit(tool),
		Scale = 1,
		Throw = nil,
	}
end

local function drop(character: Model)
	local held = helds[character]
	if not held then return end
	helds[character] = nil
	torsoFrames[character] = nil
	-- A tool handed back (a revive, the range) shows its flask again.
	if not held.IsShown then
		for _, part in held.Parts do
			part.Transparency = 0
		end
	end
	flaskFx.Drop(character)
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

-- The Handle's frame where the flask is drawn this frame and its part: first person's copy (`isOwn`), else the held
-- tool's own.
local function drawnHandle(held: THeld, isOwn: boolean): (CFrame?, BasePart?)
	if isOwn then return ViewmodelController.GetHandle(), ViewmodelController.GetHandlePart() end
	return held.Handle.CFrame, held.Handle
end

local function setGlow(held: THeld)
	local glow = flaskMotion.Glow(held.State)
	if math.abs(glow - held.Glow) < Tune.GLOW_STEP then return end
	held.Glow = glow
	for _, surface in held.Surfaces do
		surface.EmissiveStrength = glow
	end
end

-- The flask in the hand or not: first person's copy takes the held parts' Transparency (ViewmodelController's mirrors).
local function setShown(held: THeld, isShown: boolean)
	if held.IsShown == isShown then return end
	held.IsShown = isShown
	for _, part in held.Parts do
		part.Transparency = if isShown then 0 else 1
	end
	-- The next flask comes up into the hand. A flask held from the start never was hidden, so nothing sounds on load.
	if isShown and held.Root then SoundsCore.PlayNamedOnPart(SOUND_GROUP, "Ready", held.Root) end
end

-- The flask leaves the hand: drawn flying from where it is drawn now (its Handle at `handle`) on the lob traced at the
-- ask.
local function release(held: THeld, handle: CFrame, isOwn: boolean)
	local throw = held.Throw
	held.Throw = nil
	local body = held.Body
	if not throw or not body then return end
	-- The body's place off the held Handle is the grown tool's: first person's copy is at its unit size.
	local offset = held.Handle.CFrame:ToObjectSpace(body.CFrame)
	local bodyFrame = handle * (if isOwn then bodyFit.Sized(offset, 1 / held.Scale) else offset)
	local flying =
		flaskFx.Throw(body, bodyFrame, throw.Path, throw.Floor, throw.Normal, throw.Gun.Puddle, throw.Way, isOwn)
	local _, sound = SoundsCore.PlayWorldNamed(SOUND_GROUP, "Flight", flying.Position)
	local holder = if sound then sound.Parent else nil
	if sound and holder and holder:IsA("Attachment") then
		flightVoices[flying] = { Sound = sound, Holder = holder, FadeAt = 0, Volume = sound.Volume }
	end
end

local function stepHeld(held: THeld, dt: number)
	held.Scale = bodyFit.Of(held.Root)
	local state = held.State
	local isReleased = flaskMotion.Step(state, dt)
	setGlow(held)

	local isOwn = isOwnView(held)
	local torsoFrame = torsoFrameOf(held)
	torsoFrames[held.Character] = if torsoFrame and not isOwn then torsoFrame else nil
	local handle, host = drawnHandle(held, isOwn)
	if handle and host then
		if isReleased then release(held, handle, isOwn) end
		-- First person's copy is drawn at the flask's unit size.
		local top = handle * ((held.Palm - Vector3.zAxis * MotionTune.TOP) * (if isOwn then 1 else held.Scale))
		-- The stopper is the Handle's -Z: up the flask.
		flaskFx.Held(held.Character, host, top, handle.LookVector, state.IsHolding, isOwn)
	end
	setShown(held, state.IsHolding)
end

-- Every character holding a flask gets one; one whose tool is gone, or whose holder is down, is dropped.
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
		if not held and tool and gun and gun.Hold == "Throw" then
			local made = newHeld(character, tool, gun)
			if made then helds[character] = made end
		end
	end

	for character, held in helds do
		local humanoid = held.Humanoid
		if not character.Parent or not held.Tool.Parent or (humanoid and humanoid.Health <= 0) then drop(character) end
	end
end

-- Each flight's sound where its flask is now, and the broken ones' fading out.
local function stepVoices(now: number)
	for flying, voice in flightVoices do
		if voice.Holder.Parent then
			voice.Holder.WorldPosition = flying.Position
		else
			flightVoices[flying] = nil
		end
	end

	for index = #fadingVoices, 1, -1 do
		local voice = fadingVoices[index]
		local share = 1 - (now - voice.FadeAt) / Tune.FLIGHT_FADE
		if share > 0 and voice.Holder.Parent then
			voice.Sound.Volume = voice.Volume * share
			continue
		end
		voice.Holder:Destroy()
		fadingVoices[index] = fadingVoices[#fadingVoices]
		fadingVoices[#fadingVoices] = nil
	end
end

local function render(frameDt: number)
	track()
	local dt = FlaskController.GetDeltaTime(frameDt)
	for _, held in helds do
		stepHeld(held, dt)
	end
	flaskFx.Step(dt)
	stepVoices(os.clock())
end

-- After the Animator: the right arm on the palm and the flask in its hand, through the tool's grip weld, turned as
-- the motion has it.
local function animate()
	for character, torsoFrame in torsoFrames do
		local held = helds[character]
		local torso, shoulder = if held then held.Torso else nil, if held then held.RightShoulder else nil
		if not held or not torso or not shoulder then continue end
		local scale = held.Scale
		local handEnd = bodyFit.Sized(HAND_END, scale)
		local heldFrame = torsoFrame * bodyFit.Sized(flaskMotion.Held(held.State), scale)
		local arm = bodyFit.ReachArm(torso, shoulder, heldFrame.Position, handEnd)

		local grip = held.Grip
		if not grip or not grip.Parent then
			local rightArm = character:FindFirstChild("Right Arm")
			local found = if rightArm then rightArm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		-- The palm is where the arm's hand is, so the flask never floats off it.
		local handle = CFrame.new((arm * handEnd).Position) * heldFrame.Rotation * CFrame.new(-held.Palm * scale)
		grip.C0 = arm:Inverse() * handle * grip.C1
	end
end

-- ViewmodelController's Poser for "Throw": the held flask's Handle and both hands as first person draws them, in the
-- view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil, nil, nil end
	local palm = flaskMotion.HeldFirstPerson(held.State)
	return palm * CFrame.new(-held.Palm), palm.Position, Tune.FIRST_PERSON_LEFT
end

local function floorCast(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	return sightCast(origin, direction, WeaponController.SightParams)
end

-- A throw of `gun` by `shooter` onto `target`: traced now from the head, as the server traces it, and drawn from the
-- hand when the motion lets it go.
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

	-- A throw caught before the last left the hand lets that one go now.
	if held.Throw then
		local isOwn = isOwnView(held)
		local handle = drawnHandle(held, isOwn)
		if handle then release(held, handle, isOwn) end
	end
	local head = root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
	local path = WeaponController.TraceLob(gun, head, target)
	local floor, normal = FlaskCore.Floor(path, floorCast)
	local toTarget = target - head
	local flat = Vector3.new(toTarget.X, 0, toTarget.Z)
	held.Throw = {
		Gun = gun,
		Path = path,
		Floor = floor,
		Normal = normal,
		Way = if flat.Magnitude > 1e-3 then flat.Unit else root.CFrame.LookVector,
	}
	flaskMotion.Throw(held.State)
	SoundsCore.PlayNamedOnPart(SOUND_GROUP, "Throw", root)
end

-- A break: its sound and its smog's where they are, its flight's sound faded out, and the view shaken by how near it is.
local function broke(at: Vector3, smog: Vector3?, flying: BasePart)
	SoundsCore.PlayWorldNamed(SOUND_GROUP, "Break", at)
	if smog then SoundsCore.PlayWorldNamed(SOUND_GROUP, "Smog", smog) end
	local voice = flightVoices[flying]
	if voice then
		flightVoices[flying] = nil
		voice.FadeAt = os.clock()
		fadingVoices[#fadingVoices + 1] = voice
	end

	local distance = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - distance / Tune.BREAK_SHAKE_REACH
	if share <= 0 then return end
	CameraController.Shake(Tune.BREAK_SHAKE * share * share, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
end

local function corkLanded(at: Vector3)
	SoundsCore.PlayWorldNamed(SOUND_GROUP, "Cork", at)
end

FlaskController.OnCharacterRemoving = function(character: Model)
	drop(character)
end

FlaskController.OnStart = function()
	WeaponController.SpellCasters.Flask = cast
	ViewmodelController.Posers.Throw = pose
	flaskFx.OnBroke = broke
	flaskFx.OnCorkLanded = corkLanded
	-- After the camera's and WeaponController's PreRender: the view and the aim are this frame's.
	RunService.PreRender:Connect(render)
	RunService.PreSimulation:Connect(animate)
end

return Ignis.Register(FlaskController)
