-- The local camera on top of the PlayerModule: the mouse lock (Left Shift, and always on a pad in use and in first
-- person), the pad's zoom steps (R3, down into first person and back out), the dot drawn in place of the mouse pointer,
-- cosmetic layers (shake, recoil, first-person motion) laid on whatever it framed this frame, and held shots
-- (HoldShot) that take the view off it for a while and give it back. Its console commands (`camera`, `zoom`,
-- `freelook`) are for looking at things from every side. A seat (Seat: a turret) holds the view round a point of its
-- own, at a distance of its own.
--
-- COSMETIC LAYERS ONLY TRANSLATE AND ROLL: the PlayerModule seeds each frame's aim from the camera's LookVector, so a
-- pitch or yaw laid on here would come back as real aim and walk the view away. AimCFrame is the camera before them,
-- for what must not shake.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Conch = require(ReplicatedStorage.Packages.conch)
local SettingsCore = require(ReplicatedStorage.GlobalShared.Core.SettingsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local GamepadController = require(script.Parent.GamepadController)
local KeybindsController = require(script.Parent.KeybindsController)
local Steer = require(script.Parent.AbilityController.Steer)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local ESettings = require(ReplicatedStorage.Types.Enums.ESettings)
local frameLabel = require(script.Parent.Parent.Utils.frameLabel)
local viewPunch = require(script.Parent.Parent.Utils.viewPunch)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local LocalPlayer = Players.LocalPlayer
local UserGameSettings = UserSettings():GetService("UserGameSettings")
local CameraModule = LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"):WaitForChild("CameraModule")
local ZoomController = require(CameraModule:WaitForChild("ZoomController") :: ModuleScript) :: any
local Popper = require(CameraModule.ZoomController:WaitForChild("Popper") :: ModuleScript) :: any
local CameraInput = require(CameraModule:WaitForChild("CameraInput") :: ModuleScript) :: any

local args = Conch.args
local clamp = math.clamp
local sin = math.sin
local sqrt = math.sqrt
local rad = math.rad

-- The distances ZOOM (R3 by default) steps through, each press to the next one in: far, the usual (the PlayerModule's
-- start), first person, then out again.
local PAD_ZOOMS = table.freeze({ 22, 12.5, 0.5 })
-- What the place lets the wheel do, read before R3 pins it for a frame; the console's `zoom free` widens it.
local PLACE_MIN_ZOOM = LocalPlayer.CameraMinZoomDistance
local PLACE_MAX_ZOOM = LocalPlayer.CameraMaxZoomDistance
local FREE_MIN_ZOOM = 0.5
local FREE_MAX_ZOOM = 1000
local naturalMinZoom = PLACE_MIN_ZOOM
local naturalMaxZoom = PLACE_MAX_ZOOM

local FIELD_OF_VIEW = SettingsCore.Sliders[ESettings.FieldOfView].Default

local Tune = table.freeze({
	-- The mouse still for this long, last seen this near the window's edge (px), is taken to have left the window.
	AWAY_SECONDS = 0.1,
	AWAY_EDGE = 80,
	-- Where the locked view sits off the head, and how fast it slides there and back (per second).
	SHOULDER_OFFSET = Vector3.new(3, 0.5, 0),
	LOCK_BLEND_SPEED = 10,
	-- Inside this camera distance the shoulder eases onto the head, and at or under FIRST_PERSON_ZOOM of dialed zoom
	-- the view is first person and the first-person motion fades in.
	HEAD_FADE_DISTANCE = 10,
	FIRST_PERSON_OFFSET = Vector3.new(0, 0.5, 0),
	FIRST_PERSON_ZOOM = 0.75,
	FIRST_PERSON_BLEND_SPEED = 8,
	-- The PlayerModule's own numbers, so a view handed back is framed as it frames: its subject point over the root
	-- (BaseCamera's HEAD_OFFSET), and its wall check starting this far behind the subject and skipped this close
	-- (ZoomController's MIN_FOCUS_DIST, DIST_OPAQUE).
	HEAD_OFFSET = Vector3.new(0, 1.5, 0),
	WALL_CHECK_FROM = 0.5,
	WALL_CHECK_UNDER = 1,
	-- The springs below are explicit Euler and blow up past dt ~2/omega; an alt-tab's first frame would fling the
	-- camera, so a frame advances them at most this much.
	MAX_FRAME_DT = 1 / 30,
	-- The most of a frame a scene that keeps its own time is told of (Script): a freeze holds it where it was.
	MAX_SCENE_DT = 0.25,
	-- Shake: seconds per SHAKE_ROUGH_SCALE swings is `roughness`; the swings over a shake's length are held to
	-- [MIN, MAX], under which it is a shove and over which a buzz (tuned by ear).
	SHAKE_DEFAULT_POS = Vector3.new(0.5, 0.5, 0.5),
	SHAKE_ROUGH_SCALE = 4,
	SHAKE_ROLL = rad(0.05),
	SHAKE_SWINGS_MIN = 2.6,
	SHAKE_SWINGS_MAX = 5.5,
	-- A shake swings: shoved one way from rest, back past it and out again, each swing smaller, as a pendulum
	-- rising SHAKE_ARC of its reach at both ends. SHAKE_SWING sizes it so its first swing lands where the noise it
	-- replaced peaked on a strong draw (0.54-0.66 of a magnitude where the noise ranged 0.25-0.58) at about the same
	-- energy (RMS 0.24 against 0.22): every tuned magnitude still means what it did. A new shake starts roughly
	-- opposite the last, SHAKE_TURN_MIN to MAX of a half turn on, so a run of blasts rocks the view, never pushes it.
	SHAKE_SWING = 0.75,
	SHAKE_ARC = 0.35,
	SHAKE_PUSH = 0.5,
	SHAKE_TURN_MIN = 0.6,
	SHAKE_TURN_MAX = 1.4,
	-- Shakes landing together add up to at most a blast's: a pack of exploders going off at once is one blow.
	SHAKE_MAX_MAGNITUDE = 4,
	RECOIL_REST = 1e-7,
	-- A body an ability runs is turned onto its way at STEER_TURN_RATE (a second, eased) and, once the ability lets it
	-- go, back onto the aim at STEER_BACK_RATE until within STEER_BACK_DONE radians of it.
	STEER_TURN_RATE = 18,
	STEER_BACK_RATE = 11,
	STEER_BACK_DONE = rad(2),
	-- The dot's width at 1920x1080, and its floor in pixels. Kept even: the dot is centred on the mouse, and an odd
	-- width would put its edges on half pixels.
	DOT_PIXELS = 6,
	MIN_DOT_PIXELS = 4,
	DESIGN_SIZE = Vector2.new(1920, 1080),
	-- R3's step in the hands: a firmer one into first person.
	PAD_ZOOM_RUMBLE = 0.18,
	PAD_ZOOM_FIRST_PERSON_RUMBLE = 0.35,
	PAD_ZOOM_RUMBLE_SECONDS = 0.06,
	-- A view that goes with another body (Ride) never comes nearer it than this zoom, and what is between it and the player's
	-- own view as it is taken and let go is closed at this rate (rad/s).
	RIDE_ZOOM_LEAST = 7,
	RIDE_JOIN = 7,
})

-- A held shot: how fast the view chases it (critically damped, rad/s: place, turn and field of view as one move), the
-- shot's slow drift while it holds (studs side to side, rad/s, and its rise as a share of both, off a clean ratio so
-- the loop never visibly repeats), and how long the way back to the player takes. A body moved further than JUMP in a
-- frame was put there: the shot sets off from what was on the screen, not from where the body went.
local ShotMotion = table.freeze({
	FREQUENCY = 6,
	JUMP = 8,
	SWAY = 0.18,
	SWAY_RATE = 0.45,
	SWAY_RISE = 0.5,
	SWAY_RISE_RATE = 0.71,
	RETURN_SECONDS = 0.85,
})

-- First-person motion: a stride bob, a lean into strafing, breathing when still, and a landing dip on a spring.
local ViewMotion = table.freeze({
	BobReferenceSpeed = 4,
	BobFrequency = 0.4,
	BobAmplitudeX = 0.03,
	BobAmplitudeY = 0.045,
	BobRoll = rad(0.6),
	BobResponse = 8,
	StrafeReferenceSpeed = 16,
	StrafeRoll = rad(4),
	StrafeRollResponse = 7,
	BreatheFrequency = 1,
	BreatheAmplitude = 0.01,
	BreatheSwayRatio = 0.8,
	BreatheSwayAmplitude = 0.01,
	BreatheRoll = rad(0.2),
	LandStiffness = 80,
	LandDamping = 8,
	LandVelocityScale = 0.25,
	LandMaxImpactSpeed = 100,
	JumpImpulse = 4,
})

-- A seat the body is held on (a turret): the view turns round Focus(look) (where the seat holds the body for a view
-- along `look`, worked out from the look, never read off the body, which follows the aim the view makes), Offset right
-- and up of it in the view's frame (as the shoulder is), Distance behind; Clear(point, back, distance) gives how far it
-- may go along `back` from that point, at most `distance` (out of what it would stand in).
export type TSeatView = {
	Focus: (look: Vector3) -> Vector3,
	Offset: Vector3,
	Distance: number,
	Clear: ((point: Vector3, back: Vector3, distance: number) -> number)?,
}

-- The springs a view of its own is stepped with (Ride).
export type TSprings = {
	Chase: (Vector3, Vector3, Vector3, number, number) -> (Vector3, Vector3),
	ChaseNumber: (number, number, number, number, number) -> (number, number),
}
-- A view that goes with another body than the player's own (a Dragon Form's: Utils/bodyView): handed the seconds, the
-- PlayerModule's camera (the way the player looks), the zoom they dialed and how far aside their own view stands, it answers
-- where the camera is this frame.
export type TRide = (dt: number, framed: CFrame, zoom: number, shoulder: number, springs: TSprings) -> CFrame

-- Way is the shove's direction in the view (x right, y up, z a push along the view), each axis already scaled by the
-- shake's position influence; Arc is the way the pendulum rises, square to it. TurnRate is radians a second of the
-- swing's sine: one swing is half a turn.
type TShake = {
	Magnitude: number,
	TurnRate: number,
	Duration: number,
	Way: Vector3,
	Arc: Vector3,
	StartTime: number,
}

local CameraController = {}

-- Left Shift's toggle. First person locks the mouse too, whatever this says.
CameraController.IsLocked = false
-- The body is turned to face the aim (the mouse is locked and the body alive), so a walk is a strafe.
CameraController.IsFacingAim = false
-- What a drink tips the view by (radians, + up), eased by its owner: laid on with the shakes, and turned down with them.
CameraController.Tip = 0
-- Scales every shake (0 turns them off), for the Reduce Camera Shake setting. A weapon's kick is not a shake: it stays.
CameraController.ShakeMultiplier = 1
-- The player's own field of view at rest, degrees (the Field Of View setting, SetBaseFov): what whoever writes it in a
-- place (the match's TweensController, the lobby's range) starts from. A scene's shots keep their own.
CameraController.BaseFov = FIELD_OF_VIEW
-- The camera as framed, before the cosmetic layers: where the player is actually looking.
CameraController.AimCFrame = CFrame.identity
-- A gun is in the local player's living hands (WeaponController, each frame).
CameraController.IsArmed = false
-- What stands over the HUD has the mouse and the right stick (SetPointing).
CameraController.IsPointing = false
-- The console's `freelook`: the body holds the way it faces, so the camera can go round it.
CameraController.IsFreeLook = false
-- The same for an emote (EmotesController, each frame): its player turns the view round their own body and sees its front,
-- in the middle of the screen, whatever lock or gun would have the body turn with the view.
CameraController.IsFacingHeld = false

local accumulatedTime = 0
local activeShakes: { TShake } = {}
-- The last shake's direction in the view (radians), for the next to start against it.
local shakeAngle = math.random() * 2 * math.pi
local lockBlend = 0
local firstPersonBlend = 0
-- The seat the view is held on (Seat), kept while it eases back off; how far it has eased on; the zoom the player had
-- dialed before it, given back after.
local seatView: TSeatView? = nil
local isSeated = false
local seatBlend = 0
-- What the eye keeps off (KeepOff).
local keepOff: ((from: Vector3, eye: Vector3) -> Vector3)? = nil
local seatZoom = 0
-- The view that goes with another body (Ride), the one drawn last frame, where it was, and what is left to close between it
-- and the player's own; whether they were in first person before it.
local ride = {
	Step = nil :: TRide?,
	Shown = nil :: TRide?,
	At = Vector3.zero,
	Gap = Vector3.zero,
	GapVelocity = Vector3.zero,
	WasFirstPerson = false,
}
-- The distance ToggleFirstPerson went into first person from, and goes back out to.
local thirdPersonZoom = PAD_ZOOMS[2]
-- Whether the view was taken out of first person for the player to see their own body (PullOut).
local isPulledOut = false

-- The recoil spring, per axis (studs; +Y up). Generic until a caller sets its own shape.
local recoilK = 25 * 25
local recoilC = 2 * 0.6 * 25
local recoilRollCoupling = 0.25
local recoilX, recoilXVel, recoilY, recoilYVel = 0, 0, 0, 0

local isMouseLocked = false
-- Who holds the shoulder lock on (HoldLock), and what the player had it at before.
local lockHolds = { By = {} :: { [string]: true }, WasLocked = false }
-- The screens up that need the cursor, by name (SetMouseFreed): one shutting over another leaves the mouse free.
local mouseFreedBy: { [string]: true } = {}
-- A place with no guns (UseRobloxMouse): Roblox's own pointer and no Shift lock (a pad keeps its lock).
local isRobloxMouse = false
-- With Roblox's pointer, the place draws a crosshair in its place (SetPointerHidden).
local isPointerHidden = false
-- What MouseIconEnabled was last set to here; nil until the first frame writes it.
local isPointerShown: boolean? = nil
-- Roblox may be drawing its arrow though MouseIconEnabled is false: it does whenever the mouse comes back into the
-- window, until the property changes. Written true for one frame and false again (applyLock), it goes.
local isPointerStale = false
-- Where the mouse last moved to, and when (os.clock()): how it is told that it left the window and came back.
local movedTo = Vector2.zero
local movedAt = -math.huge
-- The dot, and what was last written to it. Off once a place draws its own crosshair on the mouse (HideDot).
local isDotWanted = true
local dot: Frame? = nil
local isDotVisible = true
local dotMouse = Vector2.zero

local selfRoot: BasePart? = nil
local selfHumanoid: Humanoid? = nil
local isBodyDead = false
-- An ability has turned the body to the way it runs: the turn back onto the aim is eased until it is there.
local isTurningBack = false
local isGrounded = true
local bobDistance = 0
local bobAmount = 0
local currentRoll = 0
local breathePhase = 0
local landPos, landVel = 0, 0
-- The deepest fall speed of this airborne stretch: the touchdown snap zeroes velocity before the state fires.
local airborneFallSpeed = 0
local pendingLookAt: Vector3? = nil
-- A cutscene's camera (Script): it builds the whole camera each frame. The field of view the player had when it took
-- over, to hand back at.
local scripted: ((dt: number) -> (CFrame, number))? = nil
local scriptedFov = FIELD_OF_VIEW
-- Whether the script's scene keeps its own time (Script).
local isScriptTimed = false
-- Script(nil) asked this frame: carried out at the top of the next frame's step, never where it is asked. Asked after
-- the step has drawn the frame (a scene ending in a task.defer), writing the bare camera there drew that frame without
-- the shoulder and head offsets, a jump on the one frame the player is given the view back.
local pendingRelease: { LookAt: Vector3?, ShotBack: number? }? = nil
-- The wall check's view of a camera standing still (wallZoom), kept rather than made each frame of a glide.
local wallFocus = CFrame.identity
local STILL = table.freeze({
	posVelocity = Vector3.zero,
	rotVelocity = Vector3.zero,
	extrapolate = function()
		return wallFocus
	end,
})
local stateConnection: RBXScriptConnection? = nil

-- The held shot. While Active the camera is Scriptable and built here alone: turning it while the PlayerModule still
-- drives it would be two writers pulling every frame, which shakes. Goal is the shot asked for (nil once given back);
-- Eye, Turn and Fov chase it. The turn is a yaw and a pitch, never a point looked at: an eye that passes such a point
-- on its way flips over it. What the PlayerModule had when it was taken (where it frames from off the root, how far
-- back, along what look, at what field of view) is kept to build its own camera again on the way back.
type TShotGoal = { Eye: Vector3, Look: Vector3, Fov: number, Right: Vector3 }
local held = {
	Goal = nil :: TShotGoal?,
	IsActive = false,
	ReleasedAt = nil :: number?,
	Eye = Vector3.zero,
	EyeVelocity = Vector3.zero,
	-- Yaw and pitch (radians).
	Turn = Vector2.zero,
	TurnVelocity = Vector2.zero,
	Fov = FIELD_OF_VIEW,
	FovVelocity = 0,
	SwayClock = 0,
	-- What was drawn last frame, before the layers: where a shot taken back mid-return starts from.
	ShownEye = Vector3.zero,
	ShownTurn = Vector2.zero,
	ShownFov = FIELD_OF_VIEW,
	SubjectOffset = Vector3.zero,
	Zoom = 0,
	ReturnLook = -Vector3.zAxis,
	ReturnFov = FIELD_OF_VIEW,
}
-- The player's own view as last drawn, and what it was framed on.
local drawnCFrame = CFrame.identity
local drawnSubject = Vector3.zero
-- The tip laid on the last frame: the PlayerModule turns its next view from the camera as it was drawn, so it is taken off again
-- first, or a held tip adds up every frame and the view swings to the sky.
local laidTip = 0
-- And turned about the world's up (a melee blow's), taken off the same way.
local laidTurn = 0

-- One shake impulse that fades over `duration`. `roughness` runs backward to its name: SMALLER is faster.
function CameraController.Shake(magnitude: number, roughness: number, duration: number, positionInfluence: Vector3?)
	if CameraController.ShakeMultiplier <= 0 then return end
	local rate = Tune.SHAKE_ROUGH_SCALE / math.max(roughness, 0.01)
	if duration > 0 then rate = clamp(rate, Tune.SHAKE_SWINGS_MIN / duration, Tune.SHAKE_SWINGS_MAX / duration) end
	local influence = positionInfluence or Tune.SHAKE_DEFAULT_POS
	shakeAngle += math.pi * (Tune.SHAKE_TURN_MIN + (Tune.SHAKE_TURN_MAX - Tune.SHAKE_TURN_MIN) * math.random())
	local x, y = math.cos(shakeAngle), math.sin(shakeAngle)
	-- The arc rises: of the two ways square to the swing, the one toward up.
	local side = if x >= 0 then 1 else -1
	local push = (math.random() * 2 - 1) * Tune.SHAKE_PUSH
	activeShakes[#activeShakes + 1] = {
		Magnitude = magnitude,
		TurnRate = math.pi * rate,
		Duration = duration,
		Way = Vector3.new(x, y, push) * influence * (2 * Tune.SHAKE_SWING),
		Arc = Vector3.new(-y * side, x * side, 0) * influence * (2 * Tune.SHAKE_SWING * Tune.SHAKE_ARC),
		StartTime = accumulatedTime,
	}
end

-- The Field Of View setting moved. What a scene or a held shot will hand back at moves with it, or a save that loads
-- under one (a run's arrival) came in as a jump the moment it let go.
function CameraController.SetBaseFov(degrees: number)
	local change = degrees - CameraController.BaseFov
	if change == 0 then return end
	CameraController.BaseFov = degrees
	scriptedFov += change
	held.ReturnFov += change
end

-- The recoil spring's shape: `freq` (snappier return), `damp` (< 1 overshoots a little), and radians of roll per
-- stud of sideways kick.
function CameraController.SetRecoilSpring(freq: number, damp: number, rollCoupling: number)
	recoilK = freq * freq
	recoilC = 2 * damp * freq
	recoilRollCoupling = rollCoupling
end

-- A recoil spring's peak displacement per unit of impulse, so a kick can be asked for in studs:
-- peak = v0 / wd * exp(-z / sqrt(1 - z^2) * atan2(sqrt(1 - z^2), z)), wd = w * sqrt(1 - z^2). The Euler step falls
-- short of it (44% at freq 25 / damp 0.6 at 60 fps), so compare kicks on one spring.
function CameraController.RecoilPeakPerImpulse(freq: number, damp: number): number
	local root = sqrt(1 - damp * damp)
	return math.exp(-damp / root * math.atan2(root, damp)) / (freq * root)
end

-- Kicks the view up by `upImpulse` and sideways by `sideImpulse` (studs a second); it springs back on its own.
function CameraController.AddRecoil(upImpulse: number, sideImpulse: number)
	recoilYVel += upImpulse
	recoilXVel += sideImpulse
end

-- Whether the player aims with a pad: the aim, the crosshair and the dot stay in the middle of the screen, where the
-- right stick turns the view about.
function CameraController.IsPadAim(): boolean
	return GamepadController.IsGamepad()
end

-- Whether the player aims by touch: the aim, and the crosshair with a gun in hand, are the middle of the screen.
function CameraController.IsTouchAim(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- The shoulder lock: Left Shift's toggle, and always on a pad in use, where the right stick aims through the middle
-- of the screen and a body off to one side of it would stand in the shot. A place with no guns (the lobby) has no
-- Shift, but a pad keeps the lock there too, as in the run.
function CameraController.IsShoulderLocked(): boolean
	return CameraController.IsLocked or CameraController.IsPadAim()
end

-- Where the aim is on the screen, in raw viewport px: a free mouse on the screen, else the middle (a lock holds the
-- mouse there, and a pad or a touch screen has none to follow).
function CameraController.Pointer(): Vector2
	local size = Workspace.CurrentCamera.ViewportSize
	local center = size / 2
	if CameraController.IsPadAim() or CameraController.IsTouchAim() then return center end
	-- A PC with a touch screen has a mouse too, and it would stand where the last finger did.
	if not UserInputService.MouseEnabled then return center end
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then return center end

	local mouse = UserInputService:GetMouseLocation()
	if mouse.X < 0 or mouse.Y < 0 or mouse.X > size.X or mouse.Y > size.Y then return center end
	return mouse
end

-- Turns the view by a touch's drag (screen px) the GUI took, as the same drag on the open screen would: the touch fire
-- button's, with Drag Fire To Aim.
function CameraController.Pan(delta: Vector2)
	CameraInput.addTouchPan(delta)
end

-- `by` (a turret, a dragon) needs the shoulder lock on, or is done with it: once nobody does the player's own is back as it
-- was before the first. Each keeping what it found gave the last one's lock to the player for good.
function CameraController.HoldLock(by: string, isHeld: boolean)
	if isHeld then
		if next(lockHolds.By) == nil then lockHolds.WasLocked = CameraController.IsLocked end
		lockHolds.By[by] = true
		CameraController.IsLocked = true
		return
	end
	if not lockHolds.By[by] then return end
	lockHolds.By[by] = nil
	if next(lockHolds.By) == nil then CameraController.IsLocked = lockHolds.WasLocked end
end

-- A screen that needs the cursor (`key` names it) is up or gone: while any is up the mouse is not locked, Roblox's
-- pointer shows and the crosshair is not drawn.
function CameraController.SetMouseFreed(key: string, isFreed: boolean)
	mouseFreedBy[key] = if isFreed then true else nil
end

function CameraController.IsMouseFreed(): boolean
	return next(mouseFreedBy) ~= nil
end

-- The emote wheel points with the mouse and the right stick: the view stands still, the gun holds and no crosshair is
-- drawn, while the player walks on.
function CameraController.SetPointing(isPointing: boolean)
	CameraController.IsPointing = isPointing
	CameraInput.setTurnHeld(isPointing)
end

-- Takes the dot away for good, for a place that draws its own crosshair where the dot would be. Safe before or after
-- this controller's OnStart.
function CameraController.HideDot()
	isDotWanted = false
	local frame = dot
	dot = nil
	if frame and frame.Parent then frame.Parent:Destroy() end
end

-- For a place with no guns: Roblox's own pointer instead of the dot, and no Shift lock (a pad keeps its lock). First
-- person still locks the mouse, or the view would not turn. Safe before or after this controller's OnStart.
function CameraController.UseRobloxMouse()
	isRobloxMouse = true
	CameraController.IsLocked = false
	CameraController.HideDot()
end

-- With Roblox's pointer (UseRobloxMouse), hides it while the place draws a crosshair on the mouse in its place (the
-- lobby's shooting range), and brings it back after.
function CameraController.SetPointerHidden(isHidden: boolean)
	isPointerHidden = isHidden
end

-- Turns the view to face `target` on the next frame; the PlayerModule carries on from there.
function CameraController.LookAt(target: Vector3)
	pendingLookAt = target
end

local function turnOf(look: Vector3): Vector2
	local unit = look.Unit
	return Vector2.new(math.atan2(-unit.X, -unit.Z), math.asin(clamp(unit.Y, -1, 1)))
end

local function lookOf(turn: Vector2): Vector3
	local level = math.cos(turn.Y)
	return Vector3.new(-math.sin(turn.X) * level, math.sin(turn.Y), -math.cos(turn.X) * level)
end

-- `to` as the turn nearest to `from` that is the same: the short way round.
local function nearTurn(from: Vector2, to: Vector2): Vector2
	return Vector2.new(from.X + (to.X - from.X + math.pi) % (2 * math.pi) - math.pi, to.Y)
end

-- Takes the view onto a shot from `eye` looking at `look`: from the next frame the camera glides there from wherever
-- it is and stays, drifting a little, until ReleaseShot. Called again, it glides on to the new shot.
function CameraController.HoldShot(eye: Vector3, look: Vector3, fov: number)
	local right = (look - eye):Cross(Vector3.yAxis)
	held.Goal = {
		Eye = eye,
		Look = look,
		Fov = fov,
		Right = if right.Magnitude > 1e-3 then right.Unit else Vector3.xAxis,
	}
	if not held.ReleasedAt then return end

	-- Taken back on the way to the player: the springs go on from what is on screen.
	held.ReleasedAt = nil
	held.Eye, held.Turn, held.Fov = held.ShownEye, held.ShownTurn, held.ShownFov
	held.EyeVelocity, held.TurnVelocity, held.FovVelocity = Vector3.zero, Vector2.zero, 0
end

-- Holds the view where it stands until HoldShot or ReleaseShot: the body is about to be put somewhere else.
function CameraController.HoldView()
	if scripted or (held.IsActive and not held.ReleasedAt) then return end
	local eye = drawnCFrame.Position
	CameraController.HoldShot(eye, eye + drawnCFrame.LookVector * 10, Workspace.CurrentCamera.FieldOfView)
end

-- Gives the view back: the camera glides to where the PlayerModule would have it now and hands it over there.
function CameraController.ReleaseShot()
	if not held.Goal then return end
	if not held.IsActive then
		held.Goal = nil
		return
	end
	if not held.ReleasedAt then held.ReleasedAt = accumulatedTime end
end

-- How far behind `subject` along `look` the PlayerModule puts a camera dialed `zoom` away: its wall check (Popper)
-- pulls the camera in front of anything behind the player on the first frame it frames, so a view handed back at the
-- dialed zoom with a wall behind jumped forward. Asked as the PlayerModule asks it, standing still.
local function wallZoom(subject: Vector3, look: Vector3, zoom: number): number
	if zoom <= Tune.WALL_CHECK_UNDER then return zoom end
	local from = Tune.WALL_CHECK_FROM
	wallFocus = CFrame.lookAlong(subject, look)
	return math.min(zoom, Popper(wallFocus * CFrame.new(0, 0, from), zoom - from, STILL) + from)
end

-- Where Script(nil, `lookAt`) puts the camera: behind the player, looking at `lookAt` when given (else along the camera
-- as it is), at the zoom and field of view they had before the script; and the subject it looks at. nil with no body.
-- A script that glides here before handing back hands back without a cut.
-- (the PlayerModule's camera, the view drawn from it, the subject): the camera the PlayerModule makes on its first
-- frame back (its subject point, its zoom as Script(nil) leaves its spring, its wall check), and drawn with the
-- shoulder this module lays on it, so a scene blending onto it ends where the next frame is.
local function returnFrame(lookAt: Vector3?): (CFrame?, CFrame?, Vector3?)
	local root = selfRoot
	if not root then return nil, nil, nil end
	local humanoid = selfHumanoid
	local lift = if humanoid then Tune.HEAD_OFFSET + humanoid.CameraOffset else Tune.HEAD_OFFSET
	local subject = root.Position + root.CFrame:VectorToWorldSpace(lift)
	local toward = if lookAt then lookAt - subject else Workspace.CurrentCamera.CFrame.LookVector
	local flat = Vector3.new(toward.X, math.min(toward.Y, 0) * 0.2, toward.Z)
	local look = if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis
	local behind = (Vector3.yAxis * 0.2 - look).Unit
	-- In first person the PlayerModule stands this near: any farther and the view stepped in as a scene let go.
	local zoom = wallZoom(subject, -behind, math.max(ZoomController.GetTargetZoom(), FREE_MIN_ZOOM))
	local framed = CFrame.lookAt(subject + behind * zoom, subject)

	local headAlpha = clamp(zoom / Tune.HEAD_FADE_DISTANCE, 0, 1)
	local drawn = framed
	if lockBlend > 1e-3 or headAlpha < 1 then
		drawn *= CFrame.new(Tune.FIRST_PERSON_OFFSET:Lerp(Tune.SHOULDER_OFFSET * lockBlend, headAlpha))
	end
	return framed, drawn, subject
end

-- The view a scene hands back on: blend onto it and the hand back is seamless.
function CameraController.ReturnPose(lookAt: Vector3?): (CFrame?, number, Vector3?)
	local _, drawn, subject = returnFrame(lookAt)
	return drawn, scriptedFov, subject
end

-- Takes the camera for a cutscene: from the next frame `step(dt)` builds it whole, (CFrame, field of view), and only
-- the shakes are laid on top. nil hands it back on the next frame's step (behind a cut) at ReturnPose(`lookAt`).
-- `isTimed`: the scene's clock is the sum of its `dt`, so it is stepped through all of a slow frame, MAX_FRAME_DT at a
-- time. Told of one such step a frame, the tutorial played in slow motion under 30 fps and its server cut the end off.
function CameraController.Script(step: ((dt: number) -> (CFrame, number))?, lookAt: Vector3?, isTimed: boolean?)
	if step then
		isScriptTimed = isTimed == true
		-- Taken again before a release was carried out: the scene's camera never went back.
		if not scripted and not pendingRelease then scriptedFov = Workspace.CurrentCamera.FieldOfView end
		pendingRelease = nil
		scripted = step
		Workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
		return
	end
	if not scripted then return end

	scripted = nil
	pendingRelease = { LookAt = lookAt }
end

-- Cuts to the shot held (HoldShot), out of a script or on the way to it: `back` studs behind it, gliding in.
function CameraController.CutToShot(back: number)
	if not scripted and not held.Goal then return end
	scripted = nil
	pendingRelease = { LookAt = nil, ShotBack = back }
end

-- A cutscene has the camera (Script): any, or the one of `step`.
function CameraController.IsScripted(step: ((dt: number) -> (CFrame, number))?): boolean
	return if step then scripted == step else scripted ~= nil
end

-- Pushes a held shot's eye along its view at `speed` studs a second; its spring brings it back.
function CameraController.NudgeShot(speed: number)
	if not held.IsActive or held.ReleasedAt then return end
	held.EyeVelocity += lookOf(held.Turn) * speed
end

-- Something of a monster's that is no wall to the PlayerModule comes by the eye (a giant's hand): from the next frame `clear` says where the eye that would
-- be at `eye`, on a body at `from`, stands instead. nil: nothing does any more. Asked in third person alone.
function CameraController.KeepOff(clear: ((from: Vector3, eye: Vector3) -> Vector3)?)
	keepOff = clear
end

-- The zoom limits as they stand: the place's (or the console's), or a seat's distance alone while on one.
local function setZoomLimits()
	local view = if isSeated then seatView else nil
	local least = if ride.Step then math.max(naturalMinZoom, Tune.RIDE_ZOOM_LEAST) else naturalMinZoom
	LocalPlayer.CameraMinZoomDistance = if view then view.Distance else least
	LocalPlayer.CameraMaxZoomDistance = if view then view.Distance else naturalMaxZoom
end

-- Dials `goal` (held to what the place allows), and returns it. The PlayerModule takes a distance only through the
-- zoom limits, so both are pinned to it for a frame and let go again. On a seat it is the zoom given back after.
local function pinZoom(goal: number): number
	goal = math.clamp(goal, naturalMinZoom, naturalMaxZoom)
	if isSeated then
		seatZoom = goal
		return goal
	end
	LocalPlayer.CameraMinZoomDistance = goal
	LocalPlayer.CameraMaxZoomDistance = goal
	task.defer(setZoomLimits)
	return goal
end

-- Holds the view on a seat, eased on, or lets it go (nil), eased back. On it the player's zoom is pinned at its
-- Distance, so the PlayerModule is never in first person under it (it would hide the body and the mouse would turn
-- it), and the zoom dialed before is given back after: first person comes back as it was.
function CameraController.Seat(view: TSeatView?)
	if view then
		if not isSeated then seatZoom = ZoomController.GetTargetZoom() end
		seatView = view
		isSeated = true
		setZoomLimits()
		return
	end
	if not isSeated then return end
	isSeated = false
	setZoomLimits()
	pinZoom(seatZoom)
end

-- The view goes with another body for as long as `step` is given (nil: the player's own again), each way closed softly from
-- where it stood. The player still turns it and still zooms; first person is left for it, and is back after.
function CameraController.Ride(step: TRide?)
	if ride.Step == step then return end
	local wasRiding = ride.Step ~= nil
	ride.Step = step
	if step and not wasRiding then
		ride.WasFirstPerson = (if isSeated then seatZoom else ZoomController.GetTargetZoom()) <= Tune.FIRST_PERSON_ZOOM
		if ride.WasFirstPerson then
			pinZoom(PAD_ZOOMS[2])
		else
			setZoomLimits()
		end
	elseif not step then
		setZoomLimits()
		if ride.WasFirstPerson then pinZoom(PAD_ZOOMS[3]) end
		ride.WasFirstPerson = false
	end
end

-- Whether a view that goes with another body (Ride) was taken from first person, and goes back into it.
function CameraController.RidesToFirstPerson(): boolean
	return ride.Step ~= nil and ride.WasFirstPerson
end

-- The touch screen's view button: into first person, and back out to the distance it went in from (a pinch's own, or
-- the usual one when the player pinched in).
function CameraController.ToggleFirstPerson()
	-- (a body that is not theirs has no eyes to look out of)
	if ride.Step then return end
	local dialed = if isSeated then seatZoom else ZoomController.GetTargetZoom()
	if dialed > Tune.FIRST_PERSON_ZOOM then
		thirdPersonZoom = dialed
		pinZoom(PAD_ZOOMS[3])
		return
	end
	pinZoom(thirdPersonZoom)
end

-- Out of first person while the player has to see their own body (an emote), and back in after, unless they changed the
-- view themselves meanwhile. In third person it does nothing.
function CameraController.PullOut(isOut: boolean)
	if isPulledOut == isOut then return end
	local dialed = if isSeated then seatZoom else ZoomController.GetTargetZoom()
	local isFirstPerson = dialed <= Tune.FIRST_PERSON_ZOOM
	if isOut and not isFirstPerson then return end
	isPulledOut = isOut
	if isOut or not isFirstPerson then CameraController.ToggleFirstPerson() end
end

-- The view on the seat, turned as the player turns `framed` (the PlayerModule's camera).
local function seatFrame(view: TSeatView, framed: CFrame): CFrame
	local turn = framed.Rotation
	local point = view.Focus(framed.LookVector) + turn:VectorToWorldSpace(view.Offset)
	local back = -framed.LookVector
	local clear = view.Clear
	local distance = if clear then clear(point, back, view.Distance) else view.Distance
	return turn + (point + back * distance)
end

-- `frame` turned `angle` about the world's up where it stands: a turn that comes off exactly, whatever else is laid on it.
local function turnedAbout(frame: CFrame, angle: number): CFrame
	return CFrame.new(frame.Position) * CFrame.Angles(0, angle, 0) * frame.Rotation
end

local function computeShakeOffset(): CFrame
	local now = accumulatedTime
	local totalPos = Vector3.zero
	local totalRoll = 0
	local totalMagnitude = 0
	local multiplier = CameraController.ShakeMultiplier

	for i = #activeShakes, 1, -1 do
		local shake = activeShakes[i]
		local elapsed = now - shake.StartTime
		if elapsed >= shake.Duration then
			table.remove(activeShakes, i)
			continue
		end

		local left = 1 - elapsed / shake.Duration
		local magnitude = shake.Magnitude * left * multiplier
		totalMagnitude += magnitude
		-- From rest at full speed, so the shove lands on the shake's first frames.
		local swing = math.sin(shake.TurnRate * elapsed) * left
		local reach = magnitude * swing
		local way = shake.Way
		totalPos += way * reach + shake.Arc * (magnitude * swing * swing)
		-- The view tips with the swing as a pendulum does, away from the side it swings to.
		totalRoll -= way.X * reach * Tune.SHAKE_ROLL
	end

	local cap = Tune.SHAKE_MAX_MAGNITUDE * multiplier
	if totalMagnitude > cap then
		local scale = cap / totalMagnitude
		totalPos *= scale
		totalRoll *= scale
	end

	return CFrame.new(totalPos) * CFrame.Angles(0, 0, totalRoll)
end

local function computeRecoilOffset(dt: number): CFrame
	recoilYVel += (-recoilK * recoilY - recoilC * recoilYVel) * dt
	recoilY += recoilYVel * dt
	recoilXVel += (-recoilK * recoilX - recoilC * recoilXVel) * dt
	recoilX += recoilXVel * dt
	if recoilY * recoilY + recoilYVel * recoilYVel < Tune.RECOIL_REST then
		recoilY, recoilYVel = 0, 0
	end

	if recoilX * recoilX + recoilXVel * recoilXVel < Tune.RECOIL_REST then
		recoilX, recoilXVel = 0, 0
	end

	if recoilX == 0 and recoilY == 0 then return CFrame.identity end
	return CFrame.new(recoilX, recoilY, 0) * CFrame.Angles(0, 0, recoilX * recoilRollCoupling)
end

local function computeFirstPersonOffset(dt: number, blend: number, cameraCFrame: CFrame): CFrame
	local root = selfRoot
	if not root then return CFrame.identity end
	local velocity = root.AssemblyLinearVelocity
	local horizontalSpeed = sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	if not isGrounded then
		airborneFallSpeed = math.max(airborneFallSpeed, clamp(-velocity.Y, 0, ViewMotion.LandMaxImpactSpeed))
	end

	-- The step phase advances by distance, so the bob keeps step with the feet at any framerate.
	local targetBob = if isGrounded then clamp(horizontalSpeed / ViewMotion.BobReferenceSpeed, 0, 1) else 0
	bobAmount += (targetBob - bobAmount) * clamp(dt * ViewMotion.BobResponse, 0, 1)
	bobDistance += horizontalSpeed * dt
	local phase = bobDistance * ViewMotion.BobFrequency
	local stride = sin(phase)
	local bobX = stride * ViewMotion.BobAmplitudeX * bobAmount
	local bobY = sin(phase * 2) * ViewMotion.BobAmplitudeY * bobAmount
	local bobRoll = stride * ViewMotion.BobRoll * bobAmount

	local right = cameraCFrame.RightVector
	local lateralSpeed = velocity.X * right.X + velocity.Z * right.Z
	local targetRoll = -clamp(lateralSpeed / ViewMotion.StrafeReferenceSpeed, -1, 1) * ViewMotion.StrafeRoll
	currentRoll += (targetRoll - currentRoll) * clamp(dt * ViewMotion.StrafeRollResponse, 0, 1)

	-- Breathing weaves (a sway off a clean ratio of the rise) so the loop never visibly repeats.
	breathePhase += dt * ViewMotion.BreatheFrequency
	local idle = 1 - bobAmount
	local breatheSway = sin(breathePhase * ViewMotion.BreatheSwayRatio)
	local breatheX = breatheSway * ViewMotion.BreatheSwayAmplitude * idle
	local breatheY = sin(breathePhase) * ViewMotion.BreatheAmplitude * idle
	local breatheRoll = breatheSway * ViewMotion.BreatheRoll * idle

	landVel += (-ViewMotion.LandStiffness * landPos - ViewMotion.LandDamping * landVel) * dt
	landPos += landVel * dt

	local x = (bobX + breatheX) * blend
	local y = (bobY + breatheY + landPos) * blend
	local roll = (bobRoll + currentRoll + breatheRoll) * blend
	return CFrame.new(x, y, 0) * CFrame.Angles(0, 0, roll)
end

-- Roblox's own shift lock is off (EnableMouseLockOption in the project files), so Shift is this one only. First person
-- is always locked: the PlayerModule turns the view only while the mouse is captured or right-dragged. The mouse is
-- handed back only on the frame the lock ends, so a right-drag's capture is left alone.
--
-- RotationType is set every frame: the PlayerModule saves and restores it around first person and right-drag
-- rotation, and would otherwise hand back a stale one. While locked the body is turned by faceAim, not by it.
local function applyLock()
	local isFirstPerson = firstPersonBlend > 0.5
	local isFreed = CameraController.IsMouseFreed()
	-- A held shot frames something to look at, usually with a screen over it: the pointer is free.
	local shouldLockMouse = (CameraController.IsShoulderLocked() or isFirstPerson) and not isFreed and not held.IsActive
	if shouldLockMouse then
		if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		end
	elseif isMouseLocked then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	isMouseLocked = shouldLockMouse

	-- Without Roblox's pointer the place draws its own on the mouse (the dot, or a crosshair), but a freed mouse is
	-- pointing at a screen: the plain pointer, which is what a player expects to click with.
	-- On a pad a screen is worked by its selection, not a pointer.
	local isPlacePointer = isRobloxMouse and not isPointerHidden and not CameraController.IsPointing
	local shouldShowPointer = (isFreed or isPlacePointer) and not CameraController.IsPadAim()
	if isPointerStale then
		isPointerStale = false
		shouldShowPointer = true
	end
	if shouldShowPointer ~= isPointerShown then
		isPointerShown = shouldShowPointer
		UserInputService.MouseIconEnabled = shouldShowPointer
	end

	-- First person sets CameraRelative itself every frame (BaseCamera); writing over it would flip it twice a frame.
	if isFirstPerson then return end
	if UserGameSettings.RotationType ~= Enum.RotationType.MovementRelative then
		UserGameSettings.RotationType = Enum.RotationType.MovementRelative
	end
end

-- Locked, the body faces along the aim. CameraRelative rotation, with the camera off to one side, left the body facing
-- away from the aim, further left the more the view tipped down.
-- An ability running the body (AbilityController's Steer.Face: a charge, a leap) faces it the way it goes instead,
-- locked or not, turned onto that way and afterwards back onto the aim rather than snapped.
local function faceAim(look: Vector3, dt: number)
	local humanoid = selfHumanoid
	local root = selfRoot
	if not humanoid or not root then return end

	local way = if isBodyDead then nil else Steer.Face
	-- Free look owns the body as facing the aim does (WeaponController leaves it alone), but never turns it. So does a
	-- stopped match: the Humanoid's AutoRotate would still turn it to the keys and the camera.
	local isKept = CameraController.IsFreeLook or CameraController.IsFacingHeld
	local isHeld = (isKept and way == nil) or TimeCore.IsPaused
	local shouldFaceAim = (isMouseLocked or way ~= nil or isHeld) and not isBodyDead
	if shouldFaceAim ~= CameraController.IsFacingAim then
		CameraController.IsFacingAim = shouldFaceAim
		humanoid.AutoRotate = not shouldFaceAim
	end
	isTurningBack = shouldFaceAim and (way ~= nil or isHeld or isTurningBack)
	if not shouldFaceAim or isHeld then return end

	-- The view's pitch is clamped short of straight down, so the flat look never vanishes.
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if isTurningBack then
		-- Eased onto the ability's way, or back onto the aim until it is there.
		local toward = way or flatLook
		local facing = root.CFrame.LookVector
		local current = math.atan2(-facing.X, -facing.Z)
		local delta = (math.atan2(-toward.X, -toward.Z) - current + math.pi) % (2 * math.pi) - math.pi
		if way or math.abs(delta) >= Tune.STEER_BACK_DONE then
			local rate = if way then Tune.STEER_TURN_RATE else Tune.STEER_BACK_RATE
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, current + delta * (1 - math.exp(-rate * dt)), 0)
			return
		end
		isTurningBack = false
	end
	root.CFrame = CFrame.lookAlong(root.Position, flatLook)
end

-- The dot sits on the mouse, which a lock holds at the centre. A touch screen has no mouse to follow, so it shows the
-- dot only while locked.
local function moveDot()
	local frame = dot
	if not frame then return end
	local isVisible = (isMouseLocked or UserInputService.MouseEnabled or CameraController.IsPadAim())
		and not isPointerShown
		and not CameraController.IsPointing
	if isVisible ~= isDotVisible then
		isDotVisible = isVisible
		frame.Visible = isVisible
	end
	if not isVisible then return end

	local mouse = CameraController.Pointer()
	if mouse == dotMouse then return end
	dotMouse = mouse
	frame.Position = UDim2.fromOffset(mouse.X, mouse.Y)
end

local function resetMotion()
	isGrounded = true
	bobDistance, bobAmount, currentRoll, breathePhase = 0, 0, 0, 0
	landPos, landVel, airborneFallSpeed = 0, 0, 0
	recoilX, recoilXVel, recoilY, recoilYVel = 0, 0, 0, 0
end

local function isFirstPersonZoom(): boolean
	return ZoomController.GetTargetZoom() <= Tune.FIRST_PERSON_ZOOM
end

-- R3: the next distance in from the one dialed, and from first person back out to the farthest.
local function stepPadZoom()
	local dialed = ZoomController.GetTargetZoom()
	local goal = PAD_ZOOMS[1]
	for _, distance in PAD_ZOOMS do
		if distance < dialed - 1 then
			goal = distance
			break
		end
	end
	goal = pinZoom(goal)
	SoundsCore.PlayClick()
	local isFirstPerson = goal <= Tune.FIRST_PERSON_ZOOM
	GamepadController.Rumble(
		if isFirstPerson then Tune.PAD_ZOOM_FIRST_PERSON_RUMBLE else Tune.PAD_ZOOM_RUMBLE,
		Tune.PAD_ZOOM_RUMBLE_SECONDS
	)
end

-- One step of a critically damped spring toward `goal`, in closed form: exact at any dt, so a long frame neither
-- overshoots nor flings, and a goal that moves mid-flight is chased on with no break in speed.
local function chase(
	value: Vector3,
	velocity: Vector3,
	goal: Vector3,
	frequency: number,
	dt: number
): (Vector3, Vector3)
	local offset = value - goal
	local decay = math.exp(-frequency * dt)
	local lead = (velocity + offset * frequency) * dt
	return goal + (offset + lead) * decay, (velocity - lead * frequency) * decay
end

local function chaseNumber(
	value: number,
	velocity: number,
	goal: number,
	frequency: number,
	dt: number
): (number, number)
	local offset = value - goal
	local decay = math.exp(-frequency * dt)
	local lead = (velocity + offset * frequency) * dt
	return goal + (offset + lead) * decay, (velocity - lead * frequency) * decay
end

local SPRINGS: TSprings = table.freeze({ Chase = chase, ChaseNumber = chaseNumber })

-- What a ride or a seat let go of leaves to close, gone at once: a scene or a held shot has the picture meanwhile, and the
-- player's own view slid in from where the ride had stood as it gave it back.
local function forgetViews()
	if not ride.Step and ride.Shown then
		ride.Shown = nil
		ride.Gap, ride.GapVelocity = Vector3.zero, Vector3.zero
	end
	if not isSeated and seatView then
		seatView = nil
		seatBlend = 0
	end
end

-- The view this frame: `own`, the player's, or what rides another body, and from one to the other what is between them
-- closed on a spring, never cut.
local function rideFrame(dt: number, framed: CFrame, own: CFrame): CFrame
	local step = ride.Step
	if not step and not ride.Shown and ride.Gap == Vector3.zero then return own end
	local goal = if step
		then step(dt, framed, ZoomController.GetTargetZoom(), Tune.SHOULDER_OFFSET.X * lockBlend, SPRINGS)
		else own
	if step ~= ride.Shown then
		-- Taken: from the player's own view as it is now. Let go: from where the ride last stood.
		local from = if ride.Shown then ride.At else own.Position + ride.Gap
		ride.Gap = from - goal.Position
		ride.GapVelocity = Vector3.zero
		ride.Shown = step
	end
	ride.Gap, ride.GapVelocity = chase(ride.Gap, ride.GapVelocity, Vector3.zero, Tune.RIDE_JOIN, dt)
	if not step and ride.Gap.Magnitude < 0.01 then
		ride.Gap, ride.GapVelocity = Vector3.zero, Vector3.zero
		return own
	end
	ride.At = goal.Position + ride.Gap
	return goal.Rotation + ride.At
end

local function smootherStep(t: number): number
	t = clamp(t, 0, 1)
	return t * t * t * (t * (t * 6 - 15) + 10)
end

-- Takes the camera off the PlayerModule, starting from the frame it made this frame (so taking it is never a jump),
-- or from the last one drawn if the body was put somewhere else meanwhile, and keeps what it needs to make that camera
-- again.
local function takeShot(camera: Camera, framed: CFrame)
	local subject = camera.Focus.Position
	local root = selfRoot
	held.SubjectOffset = if root then subject - root.Position else Vector3.zero
	held.Zoom = (subject - framed.Position).Magnitude
	held.ReturnLook = framed.LookVector
	held.ReturnFov = camera.FieldOfView
	local from = if (subject - drawnSubject).Magnitude > ShotMotion.JUMP then drawnCFrame else framed
	held.Eye, held.Turn, held.Fov = from.Position, turnOf(from.LookVector), camera.FieldOfView
	held.EyeVelocity, held.TurnVelocity, held.FovVelocity = Vector3.zero, Vector2.zero, 0
	held.ShownEye, held.ShownTurn, held.ShownFov = held.Eye, held.Turn, held.Fov
	held.SwayClock = 0
	held.IsActive = true
	camera.CameraType = Enum.CameraType.Scriptable
end

-- Puts the held shot on its goal, `back` studs behind it, taken from the PlayerModule's `framed` if it was not up yet
-- (CutToShot).
local function settleShot(camera: Camera, framed: CFrame, goal: TShotGoal, back: number)
	if held.IsActive then
		camera.CameraType = Enum.CameraType.Scriptable
	else
		takeShot(camera, framed)
	end
	local look = goal.Look - goal.Eye
	held.Eye, held.Turn, held.Fov = goal.Eye - look.Unit * back, turnOf(look), goal.Fov
	held.EyeVelocity, held.TurnVelocity, held.FovVelocity = Vector3.zero, Vector2.zero, 0
	held.ShownEye, held.ShownTurn, held.ShownFov = held.Eye, held.Turn, held.Fov
	held.ReleasedAt = nil
	held.SwayClock = 0
	camera.FieldOfView = goal.Fov
end

-- Back to the PlayerModule, on the camera it would make itself: the eye the zoom behind the subject along the look it
-- had, Focus on the subject. It rebuilds its aim from that look, so it carries on from exactly this frame.
local function handBack(camera: Camera, eye: Vector3, subject: Vector3): CFrame
	held.Goal = nil
	held.IsActive = false
	held.ReleasedAt = nil
	local cframe = if (subject - eye).Magnitude > 1e-3 then CFrame.lookAt(eye, subject) else camera.CFrame
	camera.CFrame = cframe
	camera.Focus = CFrame.new(subject)
	camera.FieldOfView = held.ReturnFov
	camera.CameraType = Enum.CameraType.Custom
	return cframe
end

-- One frame of a held shot: the whole camera, since on Scriptable nothing else makes one.
local function stepShot(dt: number, camera: Camera, framed: CFrame, goal: TShotGoal): CFrame
	if not held.IsActive then takeShot(camera, framed) end

	-- Its drift rides the goal, not the camera, so the springs smooth it in as the shot is taken.
	held.SwayClock += dt
	local phase = held.SwayClock * ShotMotion.SWAY_RATE
	local across = math.sin(phase) * ShotMotion.SWAY
	local rise = math.sin(phase * ShotMotion.SWAY_RISE_RATE) * ShotMotion.SWAY * ShotMotion.SWAY_RISE
	local goalEye = goal.Eye + goal.Right * across + Vector3.yAxis * rise
	local goalTurn = nearTurn(held.Turn, turnOf(goal.Look - goalEye))
	local rate = ShotMotion.FREQUENCY
	local yaw, yawVelocity = chaseNumber(held.Turn.X, held.TurnVelocity.X, goalTurn.X, rate, dt)
	local pitch, pitchVelocity = chaseNumber(held.Turn.Y, held.TurnVelocity.Y, goalTurn.Y, rate, dt)
	held.Turn, held.TurnVelocity = Vector2.new(yaw, pitch), Vector2.new(yawVelocity, pitchVelocity)
	held.Eye, held.EyeVelocity = chase(held.Eye, held.EyeVelocity, goalEye, rate, dt)
	held.Fov, held.FovVelocity = chaseNumber(held.Fov, held.FovVelocity, goal.Fov, rate, dt)

	-- On the way back, a blend from the shot to the PlayerModule's camera made live off the root, so a player who
	-- walks off meanwhile is followed, and the blend ends exactly on it.
	local eye, turn, fov = held.Eye, held.Turn, held.Fov
	local releasedAt = held.ReleasedAt
	if releasedAt then
		local root = selfRoot
		if not root then return handBack(camera, eye, eye + lookOf(turn)) end
		local subject = root.Position + held.SubjectOffset
		local returnEye = subject - held.ReturnLook * wallZoom(subject, held.ReturnLook, held.Zoom)
		local back = smootherStep((accumulatedTime - releasedAt) / ShotMotion.RETURN_SECONDS)
		if back >= 1 then return handBack(camera, returnEye, subject) end
		eye = eye:Lerp(returnEye, back)
		turn = turn:Lerp(nearTurn(turn, turnOf(held.ReturnLook)), back)
		fov += (held.ReturnFov - fov) * back
	end

	-- Engine writes only when the value moves: FieldOfView is still once the shot has settled.
	if math.abs(held.ShownFov - fov) > 1e-3 then camera.FieldOfView = fov end
	held.ShownEye, held.ShownTurn, held.ShownFov = eye, turn, fov
	local cframe = CFrame.lookAlong(eye, lookOf(turn))
	camera.Focus = cframe * CFrame.new(0, 0, -(goal.Look - goal.Eye).Magnitude)
	return cframe
end

-- The shoulder slides in with the lock, never in first person. Stepped under a scene too: ReturnPose draws the view
-- handed back with it, and a lock that changed meanwhile (a pad, a touch screen given its gun) slid the view three
-- studs sideways the moment the scene let go.
local function stepLock(dt: number, isFirstPerson: boolean)
	-- The head fade never reaches zero, so a lock left on in first person would still nudge the view to the shoulder.
	-- A touch screen aims through the middle too, where the head would stand in the shot: armed, the view goes to the
	-- shoulder as the lock's does, but the mouse and the body are left alone (WeaponController turns it to the aim).
	local isAtShoulder = CameraController.IsShoulderLocked()
		or (CameraController.IsArmed and CameraController.IsTouchAim())
	local isOnBody = isFirstPerson or CameraController.IsFacingHeld
	local targetLock = if isAtShoulder and not isOnBody then 1 else 0
	lockBlend += (targetLock - lockBlend) * clamp(dt * Tune.LOCK_BLEND_SPEED, 0, 1)
end

-- Carries out Script(nil) at the top of a frame's step, before it lays its layers: returns the PlayerModule's camera
-- for the rest of the step to draw from, as the PlayerModule would have made it this frame (it writes nothing until
-- the frame after the type goes back, and then carries on from this one).
local function release(camera: Camera, lookAt: Vector3?): CFrame
	-- A shot let go under the scene is over with it: straight onto the player, along the look they had before it.
	if held.ReleasedAt then
		local root = selfRoot
		if not lookAt and root then lookAt = root.Position + held.ReturnLook * 100 end
		held.Goal, held.IsActive, held.ReleasedAt = nil, false, nil
		scriptedFov = held.ReturnFov
	end
	local framed, _, subject = returnFrame(lookAt)
	camera.FieldOfView = scriptedFov
	-- Its zoom spring stood still while the scene had the camera, wherever it was: put on the zoom framed here.
	ZoomController.ReleaseSpring()
	if framed and subject then
		camera.CFrame = framed
		camera.Focus = CFrame.new(subject)
	end
	camera.CameraType = Enum.CameraType.Custom

	return framed or camera.CFrame
end

-- The scene's camera after a frame `frameDt` long, in equal pieces: a scene divides by its `dt`, so none is a sliver.
local function stepScript(step: (dt: number) -> (CFrame, number), frameDt: number): (CFrame, number)
	if not isScriptTimed then return step(math.min(frameDt, Tune.MAX_FRAME_DT)) end
	local seconds = math.min(frameDt, Tune.MAX_SCENE_DT)
	local pieces = math.max(math.ceil(seconds / Tune.MAX_FRAME_DT), 1)
	local cframe, fov
	for _ = 1, pieces do
		cframe, fov = step(seconds / pieces)
		-- It ended, or another took the camera.
		if scripted ~= step then break end
	end

	return cframe, fov
end

local function update(frameDt: number)
	local dt = math.min(frameDt, Tune.MAX_FRAME_DT)
	accumulatedTime += dt
	local camera = Workspace.CurrentCamera
	local step = scripted
	if step then
		laidTip, laidTurn = 0, 0
		forgetViews()
		-- A shot's throw dies out under a scene, unseen.
		viewPunch.Step(dt)
		stepLock(dt, isFirstPersonZoom())
		-- The pointer still follows its owners (a downed player spectating clicks REVIVE).
		applyLock()
		moveDot()
		local cframe, fov = stepScript(step, frameDt)
		CameraController.AimCFrame = cframe
		-- A blow's kick is laid on a scene as on the player's own view: a scene that cannot be jolted feels like film.
		if recoilX ~= 0 or recoilY ~= 0 or recoilXVel ~= 0 or recoilYVel ~= 0 then
			cframe *= computeRecoilOffset(dt)
		end
		camera.CFrame = if #activeShakes > 0 then cframe * computeShakeOffset() else cframe
		camera.FieldOfView = fov
		return
	end

	local found = camera.CFrame
	local framed = if laidTip ~= 0 then found * CFrame.Angles(-laidTip, 0, 0) else found
	if laidTurn ~= 0 then framed = turnedAbout(framed, -laidTurn) end
	local releasing = pendingRelease
	if releasing then
		pendingRelease = nil
		local goal = held.Goal
		if goal and not held.ReleasedAt then
			-- A shot is held under the scene: it ends there, not on the player.
			settleShot(camera, framed, goal, releasing.ShotBack or 0)
		else
			framed = release(camera, releasing.LookAt)
		end
	end
	local cameraCFrame = framed

	local lookAt = pendingLookAt
	if lookAt then
		pendingLookAt = nil
		local eye = cameraCFrame.Position
		if (lookAt - eye).Magnitude > 1e-3 then cameraCFrame = CFrame.lookAt(eye, lookAt) end
	end

	-- A held shot builds the whole camera; nothing below moves what it frames (no shoulder, no first person). On the
	-- frame it is handed back, what it returns is the PlayerModule's own camera, which the rest treats as usual.
	local goal = held.Goal
	if goal then cameraCFrame = stepShot(dt, camera, framed, goal) end
	local isShot = held.IsActive

	local isFirstPerson = isFirstPersonZoom() and not isShot
	local targetFirstPerson = if isFirstPerson then 1 else 0
	firstPersonBlend += (targetFirstPerson - firstPersonBlend) * clamp(dt * Tune.FIRST_PERSON_BLEND_SPEED, 0, 1)
	stepLock(dt, isFirstPerson)
	seatBlend += ((if isSeated then 1 else 0) - seatBlend) * clamp(dt * Tune.LOCK_BLEND_SPEED, 0, 1)
	if not isSeated and seatBlend < 1e-3 then seatView = nil end
	applyLock()
	moveDot()

	-- The shoulder slides in with the lock, and onto the head as the camera closes in on it.
	local zoomDistance = (camera.Focus.Position - cameraCFrame.Position).Magnitude
	local headAlpha = clamp(zoomDistance / Tune.HEAD_FADE_DISTANCE, 0, 1)
	-- Unlocked at a normal distance there is no offset at all, and no CFrame is built for it.
	local aimCFrame = cameraCFrame
	if not isShot and (lockBlend > 1e-3 or headAlpha < 1) then
		aimCFrame *= CFrame.new(Tune.FIRST_PERSON_OFFSET:Lerp(Tune.SHOULDER_OFFSET * lockBlend, headAlpha))
	end
	local view = seatView
	if view and not isShot then aimCFrame = aimCFrame:Lerp(seatFrame(view, cameraCFrame), seatBlend) end
	if isShot then
		forgetViews()
	else
		aimCFrame = rideFrame(dt, cameraCFrame, aimCFrame)
	end
	local clear = keepOff
	if clear and not isShot and not isFirstPerson and zoomDistance > Tune.FIRST_PERSON_ZOOM then
		local eye = aimCFrame.Position
		aimCFrame += clear(eye + aimCFrame.LookVector * zoomDistance, eye) - eye
	end
	CameraController.AimCFrame = aimCFrame
	faceAim(aimCFrame.LookVector, dt)

	-- The tip goes on under every roll: over one it swings the look sideways too, which taking it off again (laidTip) would
	-- leave in the player's own aim, a little more each frame.
	local thrown, tipped, turned = viewPunch.Step(dt)
	local tip = (CameraController.Tip + thrown) * CameraController.ShakeMultiplier
	laidTip = tip
	laidTurn = turned * CameraController.ShakeMultiplier
	local render = if tip ~= 0 then aimCFrame * CFrame.Angles(tip, 0, 0) else aimCFrame
	if laidTurn ~= 0 then render = turnedAbout(render, laidTurn) end
	if firstPersonBlend > 0.001 then
		render *= computeFirstPersonOffset(dt, firstPersonBlend, aimCFrame)
	end

	if recoilX ~= 0 or recoilY ~= 0 or recoilXVel ~= 0 or recoilYVel ~= 0 then
		render *= computeRecoilOffset(dt)
	end

	if #activeShakes > 0 then
		render *= computeShakeOffset()
	end

	if tipped ~= 0 then
		render *= CFrame.Angles(0, 0, tipped * CameraController.ShakeMultiplier)
	end

	-- A frame with nothing laid on is left as the PlayerModule framed it: no write to the Instance.
	if render ~= found then camera.CFrame = render end
	drawnCFrame, drawnSubject = render, camera.Focus.Position
end

local function sizeDot()
	local frame = dot
	if not frame then return end
	local scale = Workspace.CurrentCamera.ViewportSize / Tune.DESIGN_SIZE
	local pixels = math.max(Tune.MIN_DOT_PIXELS, math.round(Tune.DOT_PIXELS * math.min(scale.X, scale.Y) * 0.5) * 2)
	frame.Size = UDim2.fromOffset(pixels, pixels)
end

local function createDot()
	if not isDotWanted then return end
	local gui = Instance.new("ScreenGui")
	gui.Name = "Cursor"
	-- The mouse location counts from the window's top, under the top bar.
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000

	local frame = Instance.new("Frame")
	frame.Name = "Dot"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame

	dot = frame
	sizeDot()
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	-- HideDot while waiting for the PlayerGui has already destroyed it.
	if dot ~= frame then return end
	gui.Parent = playerGui
end

CameraController.OnSelfCharacterAdded = function(character)
	if stateConnection then stateConnection:Disconnect() end
	selfRoot = character.HumanoidRootPart
	selfHumanoid = character.Humanoid
	-- A body given while a scene has the camera (a run started over under the pods' arrival) is not taken up by the
	-- engine: the camera stayed on the last one, destroyed, and stood still once the scene let go.
	local camera = Workspace.CurrentCamera
	if camera.CameraSubject ~= character.Humanoid then camera.CameraSubject = character.Humanoid end
	isBodyDead = false
	CameraController.IsFacingAim = false
	firstPersonBlend = 0
	resetMotion()

	-- The landing dip is kicked only in first person, so a jump in third person cannot jolt the next entry.
	stateConnection = character.Humanoid.StateChanged:Connect(function(_, newState: Enum.HumanoidStateType)
		if newState == Enum.HumanoidStateType.Jumping then
			if firstPersonBlend > 0.001 then
				landVel += ViewMotion.JumpImpulse
			end
			isGrounded = false
		elseif newState == Enum.HumanoidStateType.Freefall then
			isGrounded = false
		elseif newState == Enum.HumanoidStateType.Running or newState == Enum.HumanoidStateType.RunningNoPhysics then
			if not isGrounded and firstPersonBlend > 0.001 then
				landVel -= airborneFallSpeed * ViewMotion.LandVelocityScale
			end
			airborneFallSpeed = 0
			isGrounded = true
		elseif newState == Enum.HumanoidStateType.Dead then
			-- A downed body lies until a revive brings a new one, so it is never turned again.
			isBodyDead = true
		end
	end)
end :: TCharacterEvents.OnCharacterAdded

CameraController.OnSelfCharacterRemoving = function()
	if stateConnection then stateConnection:Disconnect() end
	stateConnection = nil
	selfRoot = nil
	selfHumanoid = nil
end :: TCharacterEvents.OnCharacterRemoving

-- Whether the mouse, moved again after standing still by the window's edge, came back in from outside it: nothing says
-- it left. Standing there and never leaving costs one frame of the arrow, no more.
local function onMouseMoved(input: InputObject)
	if input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
	local now = os.clock()
	local size = Workspace.CurrentCamera.ViewportSize
	local toEdge = math.min(movedTo.X, movedTo.Y, size.X - movedTo.X, size.Y - movedTo.Y)
	if now - movedAt > Tune.AWAY_SECONDS and toEdge < Tune.AWAY_EDGE then isPointerStale = true end
	movedTo, movedAt = UserInputService:GetMouseLocation(), now
end

local function onWindowFocused()
	isPointerStale = true
end

local function registerCommands()
	Conch.register("camera", {
		permissions = {},
		description = "Go into first person or out to third.",
		arguments = function()
			return args.overload({
				{ description = "First person", arguments = { args.literal("first") } },
				{ description = "Third person, at the usual distance", arguments = { args.literal("third") } },
			})
		end,
		callback = function(view: string)
			pinZoom(if view == "first" then PAD_ZOOMS[3] else PAD_ZOOMS[2])
		end,
	})

	Conch.register("zoom", {
		permissions = {},
		description = "Let the wheel zoom from inside the head to far out (free), or back to the place's limits (reset).",
		arguments = function()
			return args.overload({
				{ description = "No limits", arguments = { args.literal("free") } },
				{ description = "The place's limits", arguments = { args.literal("reset") } },
			})
		end,
		callback = function(word: string)
			local isFree = word == "free"
			naturalMinZoom = if isFree then FREE_MIN_ZOOM else PLACE_MIN_ZOOM
			naturalMaxZoom = if isFree then FREE_MAX_ZOOM else PLACE_MAX_ZOOM
			setZoomLimits()
			Conch.log("normal", `Zoom {naturalMinZoom} to {naturalMaxZoom}.`)
		end,
	})

	Conch.register("freelook", {
		permissions = {},
		description = "Stop the body turning (on), so the camera goes round it, or let it turn again (off).",
		arguments = function()
			return args.overload({
				{ description = "Hold the body still", arguments = { args.literal("on") } },
				{ description = "Let it turn again", arguments = { args.literal("off") } },
			})
		end,
		callback = function(word: string)
			CameraController.IsFreeLook = word == "on"
			Conch.log("normal", `Free look {word}.`)
		end,
	})
end

CameraController.OnStart = function()
	registerCommands()
	UserInputService.InputChanged:Connect(onMouseMoved)
	UserInputService.WindowFocused:Connect(onWindowFocused)
	if not isRobloxMouse then createDot() end
	KeybindsController.Bind(EKeybinds.ShoulderLock, function(isDown: boolean)
		-- First person is always locked, so the lock key there does nothing; nor with Roblox's own pointer.
		if isDown and not isRobloxMouse and not isFirstPersonZoom() then
			CameraController.IsLocked = not CameraController.IsLocked
		end
	end)
	KeybindsController.Bind(EKeybinds.Zoom, function(isDown: boolean)
		if isDown and not scripted and not held.IsActive and not ride.Step then stepPadZoom() end
	end)

	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(sizeDot)
	-- Just after the PlayerModule's camera (bound at Camera), whose framing it lays its layers on, and before every
	-- PreRender connection, so whatever reads the view there sees it as it is drawn.
	RunService:BindToRenderStep(
		"CameraController",
		Enum.RenderPriority.Camera.Value + 1,
		frameLabel("CameraController", update)
	)
end

return Ignis.Register(CameraController)
