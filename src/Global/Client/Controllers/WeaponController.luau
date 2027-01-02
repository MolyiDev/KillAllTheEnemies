-- The gun in the local player's hands, in both places (the match, and the lobby's shooting range): the trigger, what
-- the crosshair is over (or the aim assist's pick), and everything a shot shows (tracers, the muzzle flash and sparks
-- or the gun's own effect kit through gunFx, the sound, the camera kick, the arms' jolt), and the focus (the aim held).
-- It tells the server only where it aimed and whether focused (Weapons.Fire); hits and damage are the server's, and
-- the bodies' flashes and numbers come from its damage events. Other players' shots arrive as Weapons.Shot and are
-- drawn here the same way. A spell (TGun.Spell: a book's eyes, the Spatula's swing) draws no bullet, flash or tracer:
-- its shots go to its caster in SpellCasters, which its controller sets (EyeBookController, SpatulaController).
--
-- What a gun can hit is every EnemyWorld row tagged Enemy with a CFrame (its feet) and an AimShape: the match's
-- enemies (EnemiesController) and the range's dummies (RangeController) alike. A bolt that jumps (TGun.Chain) is
-- drawn by lightningFx, its jumps from the server's word (Weapons.Chained), each body found by its id in EnemyWorldRef
-- (the range lists its dummies there by their index). A beam (TGun.IsBeam) is drawn by laserFx, which joins each
-- shooter's ticks into one live beam; the player's own follows the aim every frame.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local BodyPoseController = require(script.Parent.BodyPoseController)
local KeybindsController = require(script.Parent.KeybindsController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local boltFx = require(script.Parent.Parent.Utils.boltFx)
local domeFx = require(script.Parent.Parent.Utils.domeFx)
local flareFx = require(script.Parent.Parent.Utils.flareFx)
local freezeFx = require(script.Parent.Parent.Utils.freezeFx)
local freezeSounds = require(script.Parent.Parent.Utils.freezeSounds)
local crossbowSounds = require(script.Parent.Parent.Utils.crossbowSounds)
local flareSounds = require(script.Parent.Parent.Utils.flareSounds)
local gunFx = require(script.Parent.Parent.Utils.gunFx)
local gunAction = require(script.Parent.Parent.Utils.gunAction)
local harpoonAction = require(script.Parent.Parent.Utils.harpoonAction)
local frogAction = require(script.Parent.Parent.Utils.frogAction)
local sharkAction = require(script.Parent.Parent.Utils.sharkAction)
local gunSpin = require(script.Parent.Parent.Utils.gunSpin)
local laserFx = require(script.Parent.Parent.Utils.laserFx)
local lightningFx = require(script.Parent.Parent.Utils.lightningFx)
local shotBend = require(script.Parent.Parent.Utils.shotBend)
local tracers = require(script.Parent.Parent.Utils.tracers)
local viewPunch = require(script.Parent.Parent.Utils.viewPunch)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local EnemyImpacts = require(script.Parent.Parent.Utils.enemyImpacts)
local floorMap = require(script.Parent.Parent.Utils.floorMap)
local DrumCore = require(ReplicatedStorage.GlobalShared.Core.DrumCore)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local AreaAimCore = require(ReplicatedStorage.GlobalShared.Core.AreaAimCore)
local BoulderCore = require(ReplicatedStorage.GlobalShared.Core.BoulderCore)
local EyeBookCore = require(ReplicatedStorage.GlobalShared.Core.EyeBookCore)
local GiantHandsCore = require(ReplicatedStorage.GlobalShared.Core.GiantHandsCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local lentGuns = require(ReplicatedStorage.GlobalShared.Utils.lentGuns)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local ESoundGroups = require(ReplicatedStorage.Types.Enums.Sounds.ESoundGroups)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkWeapons = Network.Server.Weapons
local ClientNetworkWeapons = Network.Client.Weapons

local GUNS = DataCore.Weapons.ById
local SOUND_GROUP = "Guns"
-- Rendered bodies only: a parked one sits far away and is never under the crosshair.
local DrawnEnemiesQuery =
	EnemyWorld:query(Components.CFrame, Components.AimShape):with(Tags.Enemy):without(Tags.Scenery):cached()
-- The map's own (TEnemy.IsScenery): a shot goes into one, and nothing pulls the aim to it.
local SceneryQuery = EnemyWorld:query(Components.CFrame, Components.AimShape):with(Tags.Enemy, Tags.Scenery):cached()
-- A long body's pieces (TEnemy.AimPieces), which a gun hits in place of its AimShape, as on the server: its AimShape
-- stood up from its feet is a pole the server never has (the Crusher's button's reached down into the crowd).
local PiecedQuery = EnemyWorld:query(Components.CFrame, Components.AimPieces):with(Tags.Enemy):cached()

-- The holds a gun is carried in (Viewmodel.md section 4): a spell carried in one kicks as a gun does.
local GUN_HOLDS: { [TData.TGunHold]: true } = table.freeze({
	Rifle = true,
	Pistol = true,
	Heavy = true,
	Launcher = true,
	Cannon = true,
	Shark = true,
	Frog = true,
})

local Tune = table.freeze({
	AIM_RANGE = 1000,
	-- A thunder strike (TGun.Strike) lands on the floor under where its shot stopped, looked for from this far over it
	-- to this far under: WeaponService's.
	STRIKE_LOOK_UP = 6,
	STRIKE_SEARCH = 40,
	-- A body this far behind a shot's start (studs along it) is still gathered: it may straddle the muzzle.
	BEHIND_MARGIN = 4,
	MUZZLE_FLASH_TIME = 0.05,
	MUZZLE_LIGHT_RANGE = 12,
	MUZZLE_LIGHT_BRIGHTNESS = 0.56,
	MUZZLE_LIGHT_BRIGHTNESS_CLOSE = 0.34,
	MUZZLE_LIGHT_COLOR = Color3.fromRGB(255, 214, 20),
	-- The pump or bolt after a shot.
	CYCLE_DELAY = 0.32,
	-- A gun's release after its last shot: its shot takes are cut this long after their hit and fade out as the
	-- release fades in (Assets/sounds/Review/Starters, round 3). Longer than the gun's FireInterval, or a held stream
	-- would ring between shots: a gun firing this fast or slower names its own (TGun.ReleaseDelay).
	RELEASE_DELAY = 0.12,
	SOUND_VOICES = 4,
	-- Camera kick: studs at its peak against the gun's kick in degrees, and the sideways share of it, on this spring
	-- (rad/s, damping ratio, roll per stud of side kick), set before every kick.
	KICK_PEAK_BASE = 0.1,
	KICK_PEAK_PER_DEG = 0.14,
	KICK_SIDE_SHARE = 0.45,
	RECOIL_FREQUENCY = 25,
	RECOIL_DAMPING = 0.6,
	RECOIL_ROLL = 0.25,
	-- The arms' jolt from the kick when the gun names none.
	POSE_KICK_REFERENCE_DEG = 1.2,
	POSE_KICK_MIN = 0.6,
	POSE_KICK_MAX = 2.2,
	-- A heavy shot shakes the view too: a gun kicking SHAKE_FROM_DEG or more shakes SHAKE_PER_KICK_DEG per degree of
	-- kick (at most SHAKE_MAX, a blast's), over SHAKE_SECONDS at SHAKE_SWINGS. A gun that fires again sooner than that
	-- is a stream: a shake a shot would run together into a buzz, so it rumbles instead (STREAM_SHAKE).
	SHAKE_FROM_DEG = 1.5,
	SHAKE_PER_KICK_DEG = 0.8,
	SHAKE_MAX = 3,
	SHAKE_SECONDS = 0.25,
	SHAKE_SWINGS = 3,
	-- A shot that is no stream narrows the view for a blink: SHOT_FOV_BASE plus a degree a degree of kick, at most
	-- SHOT_FOV_MAX (the Revolver about 2, a Heavy Sniper 4), this share of it while focused, easing back with a time
	-- constant of SHOT_FOV_RETURN. A bigger punch replaces what is left of the last; a smaller one waits it out.
	SHOT_FOV_BASE = 0.8,
	SHOT_FOV_MAX = 4,
	SHOT_FOV_FOCUS = 0.5,
	SHOT_FOV_RETURN = 0.2,
	-- A beam lighting (TGun.IsBeam): the view narrows this many degrees over SHOT_FOV_BASE and shakes this much once;
	-- held on, it rumbles as any stream.
	BEAM_FOV_PUNCH = 2.2,
	BEAM_LIGHT_SHAKE = 1.1,
	-- Holding a gun with the cursor free, the body turns to face the aim (the lock already faces it): this fast
	-- (per second, exponential), never quicker than TURN_MAX_SPEED, and not for an aim this close to the feet, whose
	-- direction swings wildly as the cursor crosses them.
	TURN_RATE = 16,
	TURN_MAX_SPEED = math.rad(900),
	TURN_MIN_DISTANCE = 2,
	-- How far ahead of the body the gun points while a cutscene has the camera.
	SCENE_AIM_DISTANCE = 50,
	-- Aim assist, with the crosshair over no enemy: the shot goes to the chest of the best body in sight and in the
	-- gun's range. A body counts within ASSIST_RADIUS of the screen's height from the crosshair, or anywhere on screen
	-- within ASSIST_NEAR studs. Best is the lowest screen distance (in radii, weighed ASSIST_SCREEN) plus range (in the
	-- gun's, weighed ASSIST_DISTANCE), less ASSIST_STICKY for the body aimed at last frame so it does not flicker
	-- between two. Only the best ASSIST_CHECKS are raycast for sight; a wall this close past the chest is the body's own
	-- width, not cover.
	ASSIST_RADIUS = 0.14,
	ASSIST_NEAR = 22,
	ASSIST_SCREEN = 0.6,
	ASSIST_DISTANCE = 0.4,
	ASSIST_STICKY = 0.2,
	ASSIST_CHECKS = 4,
	ASSIST_SIGHT_SLACK = 1,
	-- An aim magnet (TEnemy.IsAimMagnet, live in Magnets) takes the aim ahead of every body while the crosshair is on
	-- it or within MAGNET_PULL of the screen's height of its edge. A shot into it is drawn round what it stands in
	-- (Magnets' test): leaving the gun up to MAGNET_TURNS steps of MAGNET_TURN higher and coming down onto it as many
	-- steeper, the first curve clear at MAGNET_SAMPLES points along it (the last MAGNET_END_CLEAR studs are its own).
	MAGNET_PULL = 0.07,
	MAGNET_TURN = math.rad(15),
	MAGNET_TURNS = 5,
	MAGNET_SAMPLES = 20,
	MAGNET_END_CLEAR = 4,
	-- Neither way is ever turned steeper than this off level.
	MAGNET_STEEPEST = math.rad(85),
	-- Auto-fire (the touch fire button locked on): any body on screen in the gun's range counts, the nearest weighed
	-- over the one nearest the crosshair, and it holds its pick the same way.
	AUTO_SCREEN = 0.25,
	AUTO_DISTANCE = 0.75,
	-- The aim assist's jumps (picking, dropping or swapping a body) are never taken in one frame (stepAim); the
	-- crosshair's own, the player's swing, always are. Where shots go sweeps over to an assist's jump on a critically
	-- damped spring at SWEEP_RATE (90% in 0.33 s; a reference game's 0.13 s was too fast), so the damage lands when the
	-- sweep gets there; the gun, the arms and the body follow at POSE_RATE (90% in 0.56 s), behind it. Every shot drawn
	-- meanwhile leaves the gun the way it points and bends onto where it goes (shotBend), at most MAX_BEND off its
	-- straight line.
	SWEEP_RATE = 12,
	POSE_RATE = 7,
	AIM_SETTLE = 1e-4,
	MAX_BEND = math.rad(40),
	-- A new gun handed over (not a step up the match's ladder, which WeaponRunController celebrates): the arms hoist
	-- it with this many shots' jolt and the camera dips this many studs at its peak, on the upgrade's soft spring.
	SWAP_POSE_KICK = 1.6,
	SWAP_KICK_PEAK = 0.18,
	SWAP_RECOIL_FREQUENCY = 14,
	SWAP_RECOIL_DAMPING = 0.55,
	-- Where the player's last bullet went into a boss stands for its blows' numbers this long: the server's word on
	-- that blow comes a round trip after the shot.
	BOSS_CONTACT_SECONDS = 0.6,
	-- Focus (the aim held: the right mouse button, or L2): the shot's cone closes (GunsCore.SpreadDeg), the gun
	-- comes to the middle of the view (ViewmodelController), a gun with barrels that turn winds them up
	-- (gunSpin.Drive), the view pushes in by FOCUS_FOV degrees and its edges dim (CrosshairController). It follows a
	-- critically damped spring, so a press let go half way turns back with no jump in speed: coming on at
	-- FOCUS_IN_RATE (90% in 0.32 s), or FOCUS_IN_RATE_HEAVY for a gun carried low (90% in 0.78 s), letting go at
	-- FOCUS_OUT_RATE (90% in 0.16 s). The heavy and the let-go rates are measured off a reference clip's minigun.
	-- A shot is a focused one from FOCUS_SHOT of the way, so the cone closes as the crosshair draws it.
	FOCUS_IN_RATE = 12,
	FOCUS_IN_RATE_HEAVY = 5,
	-- A gun aimed down its sights (first person): 90% in 0.22 s, and a deeper zoom, eased between guns.
	FOCUS_IN_RATE_SIGHTED = 18,
	FOCUS_FOV_SIGHTED = 10,
	FOCUS_FOV_RATE = 14,
	FOCUS_OUT_RATE = 25,
	-- Closer to rest than this in both place and speed, the spring is at rest.
	FOCUS_SETTLE = 1e-3,
	FOCUS_SHOT = 0.5,
	FOCUS_FOV = 4.5,
	-- A stream (a gun firing again sooner than SHAKE_SECONDS) rumbles instead: one small shake every
	-- STREAM_SHAKE_EVERY seconds it fires, each fading over STREAM_SHAKE_SECONDS, so they overlap into a steady
	-- shiver that starts and stops with the trigger. In first person it is smaller (the eye is the gun), and a
	-- focused stream shivers STREAM_SHAKE_FOCUS as much: the gun is braced.
	STREAM_SHAKE = 0.34,
	STREAM_SHAKE_CLOSE = 0.2,
	STREAM_SHAKE_FOCUS = 0.5,
	STREAM_SHAKE_EVERY = 0.1,
	STREAM_SHAKE_SECONDS = 0.2,
	STREAM_SHAKE_SWINGS = 4,
	-- A blast (gunFx.OnBlast, anyone's rocket) shakes the view by how near it is: BLAST_SHAKE at its middle, falling
	-- off with the square of the distance to nothing BLAST_SHAKE_REACH radii out, BLAST_SHAKE_CLOSE as much in first
	-- person, over BLAST_SHAKE_SECONDS at BLAST_SHAKE_SWINGS.
	BLAST_SHAKE = 2.6,
	BLAST_SHAKE_REACH = 6,
	BLAST_SHAKE_CLOSE = 0.5,
	BLAST_SHAKE_SECONDS = 0.45,
	BLAST_SHAKE_SWINGS = 5,
})

local RECOIL_PEAK_PER_IMPULSE = CameraController.RecoilPeakPerImpulse(Tune.RECOIL_FREQUENCY, Tune.RECOIL_DAMPING)
local SWAP_KICK_IMPULSE = Tune.SWAP_KICK_PEAK
	/ CameraController.RecoilPeakPerImpulse(Tune.SWAP_RECOIL_FREQUENCY, Tune.SWAP_RECOIL_DAMPING)
-- CameraController.Shake makes 4 swings every `roughness` seconds.
local SHAKE_ROUGHNESS = 4 * Tune.SHAKE_SECONDS / Tune.SHAKE_SWINGS
local STREAM_SHAKE_ROUGHNESS = 4 * Tune.STREAM_SHAKE_SECONDS / Tune.STREAM_SHAKE_SWINGS
local BLAST_SHAKE_ROUGHNESS = 4 * Tune.BLAST_SHAKE_SECONDS / Tune.BLAST_SHAKE_SWINGS

-- Who has the local body's own gun put by (SetMounted), by name.
local mountedBy: { [string]: true } = {}

type TPendingSound = { At: number, Node: string, Position: Vector3, IsOwn: boolean }

local WeaponController = {}

-- The gun the server last handed this player, or nil.
WeaponController.Gun = nil :: TData.TGun?
-- The step of their run ladder the server has this player on (0 before the first gun, and always in the lobby).
WeaponController.Step = 0
-- The server has this player holding nothing until they buy their ladder's first gun (the tutorial's start).
WeaponController.IsUnarmed = false
-- os.clock of the last step up the ladder the server confirmed.
WeaponController.UpgradedAt = -math.huge
-- This frame: a gun is in living hands, and the crosshair's ray is on a body (not the assist's pick).
WeaponController.IsArmed = false
WeaponController.IsOnEnemy = false
-- This frame, while IsOnEnemy: where the crosshair's ray goes into that body (the aim point stops at the arena behind
-- it: a ray goes through bodies). Nil otherwise.
WeaponController.AimOnBody = nil :: Vector3?
-- os.clock of the local player's last shot.
WeaponController.FiredAt = -math.huge
-- The touch fire button (TouchFireController): held down, and locked on, when the gun aims at the best body on screen
-- by itself and fires whenever it has one.
WeaponController.IsTouchTriggerDown = false
WeaponController.IsAutoFire = false
-- This frame, while auto-fire has a body: where its shot goes. Nil otherwise.
WeaponController.AutoTarget = nil :: Vector3?
-- How far into focus the player is, 0 to 1 on its spring (Tune.FOCUS_IN_RATE): what the shot's cone, the gun's pose,
-- the crosshair, the dimmed edges and the view's push read.
WeaponController.Focus = 0

-- The local body mans a mounted gun (the Crystal Siege's turrets, EventsController.Siege): its own gun neither fires
-- nor turns the body, which its mount holds; the trigger is the mount's (IsTriggerHeld, or AutoTarget under the fire
-- lock). Written by SetMounted alone.
WeaponController.IsMounted = false

-- The place's rules on the trigger, which only the match has (WeaponRunController sets them): whether a shot may be
-- drawn now, and the share its rate is raised by. The server holds the same rules.
WeaponController.CanFire = function(): boolean
	return true
end
WeaponController.GetFireRateBonus = function(): number
	return 0
end
-- The local player's shot has flashed at `muzzle`: what a worn piece's trick throws with it (EquipmentTricksController).
WeaponController.OnFlash = function(_character: Model, _muzzle: Attachment) end
-- What a shot stops on: nil for sightCast's default, Workspace.Arena. The lobby has no arena, so its range names its
-- own hall (RangeController); the server casts against the same.
WeaponController.SightParams = nil :: RaycastParams?
-- How far this client's count of its shots runs ahead of the server's, for a spell whose shots differ by it
-- (GiantHandsController: one the server refused was never counted there).
WeaponController.SpellDrift = 0
-- Each spell's shot, own or another's, by TGun.Spell: the gun, its holder, where it was aimed and its count since the
-- gun was handed over (the server's, which picks EyeBookCore's hole and SpatulaCore's flip), and whether it was a timed
-- press (the Boulder's, BoulderCore.Judge: this client's word for its own, the server's for another's).
WeaponController.SpellCasters = {} :: {
	[TData.TGunSpell]: (
		gun: TData.TGun,
		shooter: Model,
		target: Vector3,
		count: number,
		isOwn: boolean,
		isTimed: boolean?
	) -> (),
}
-- The local player's timed press (the Boulder's, BoulderCore.Judge), for its controller to draw: when the last shot
-- went (os.clock) and the wait it set, whether this rock's one press is spent, whether it came early (the rock
-- cracked), and when a timed one throws (the rock finished: SNAP_SECONDS after the press; 0 when none is owed). A held
-- trigger or auto-fire never presses: only a press that goes down while the rock forms counts.
WeaponController.Press = { ShotAt = 0, Interval = 0, IsSpent = false, IsCracked = false, ThrowAt = 0 }
-- Told of the local player's press as it is judged: "Timed" (thrown now), "Early" (cracked) or "Plain" (too late).
WeaponController.OnPress = nil :: ((verdict: BoulderCore.TVerdict) -> ())?
-- A spell whose next shot waits for its last one (the Harpoon Gun's, out until it is reeled home): whether the local
-- player's may fire now. A spell with none fires on its gun's FireInterval alone.
WeaponController.SpellReady = {} :: { [TData.TGunSpell]: (gun: TData.TGun) -> boolean }
-- Where the local player's next shot of a spell that picks its own body goes (the Slime Blaster's: the one it is feeding),
-- from the head at `head` with the crosshair at `aim`, on the body `aimed` (nil: none); nil for the aim itself.
WeaponController.SpellAims = {} :: {
	[TData.TGunSpell]: (gun: TData.TGun, head: Vector3, aim: Vector3, aimed: unknown) -> Vector3?,
}
-- Whether the local player's next shot of a special melee weapon asks for its big move (SpecialMeleeController: the blade is
-- full of souls). Said with the shot; the server's rule grants it.
WeaponController.SpecialAsks = nil :: ((gun: TData.TGun) -> boolean)?
-- Each shot of a gun whose hold poses itself and fires (Hold "Staff": StaffController), own or another's: the gun,
-- its holder and the shot's count, for its motion.
WeaponController.ShotKicks = {} :: {
	[TData.TGunHold]: (gun: TData.TGun, shooter: Model, count: number, target: Vector3) -> (),
}
-- A weapon in each hand (Hold "Pair": PairController): the muzzle shot number `count` of `character`'s leaves, and where the local
-- player's goes, aimed from `head` at `point`, with the body next nearest to the aim and whether a boss is under it.
WeaponController.PairMuzzle = nil :: ((character: Model, count: number) -> Attachment?)?
WeaponController.PairAim = nil :: ((
	character: Model,
	gun: TData.TGun,
	count: number,
	head: Vector3,
	point: Vector3,
	second: Vector3?,
	isOnBoss: boolean
) -> Vector3)?
-- The aim magnets live now (TEnemy.IsAimMagnet) by enemy data id, each with what its shots are drawn round (whether a
-- point is inside it): its event sets one while the server takes blows on it (EventsController.Crusher: its button
-- while armed).
WeaponController.Magnets = {} :: { [number]: (point: Vector3) -> boolean }
-- Hears a shot drawn landing on a part of the map rather than a body (the tutorial's crystals, struck but never
-- broken): the part, where on it, and where the shot came from. Called for every pellet drawn: keep it cheap.
WeaponController.OnWall = nil :: ((part: BasePart, at: Vector3, from: Vector3) -> ())?

local LocalPlayer = Players.LocalPlayer

local selfCharacter: Model? = nil
-- This frame's crosshair point and the head shots leave from, while a gun is in living hands (nil otherwise): what an
-- ability's smart aim starts from (AreaAim).
local frameAim: Vector3? = nil
local frameHead: Vector3? = nil
local selfRoot: BasePart? = nil
local selfHumanoid: Humanoid? = nil
local isTriggerDown = false
-- Whether the trigger (or the touch button) was down last frame: a timed press is one that goes down.
local wasPressed = false
local isFocusDown = false
-- The zoom a full focus has by now, degrees.
local focusZoom = Tune.FOCUS_FOV
-- The focus spring's speed, shares a second.
local focusVelocity = 0
-- Whether the server was last told the aim is held (Weapons.Focus).
local isFocusSent = false
-- Other characters holding their aim (Weapons.Focused): their gun's barrels are driven every frame, as the shooter's
-- own are.
local focusedOthers: { [Model]: true } = {}
local nextShotAt = 0
local shotCount = 0
-- The os.clock the shot charging began (TGun.Charge), nil while none is, and the character it is drawn on.
local chargeStartedAt: number? = nil
local chargeOwner: Model? = nil
-- The held staff's tool and its Tip, looked up once a tool: lightningFx.Hold is told every frame.
local staffTool: Tool? = nil
local staffTip: Attachment? = nil
-- Every small eye up (TGun.Spell), own and others': where it was cast and the os.clock it bursts (EyeBookCore's beats).
-- A spell's aim passes over the bodies one of them will already take (spellPoint).
local eyesUp: { { At: Vector3, EndAt: number, Radius: number } } = {}
-- os.clock of the stream's last rumble (shoot).
local streamShakeAt = -math.huge
-- The last shot's narrowing (Tune.SHOT_FOV_*): its degrees and when it was fired.
local shotFov = 0
local shotFovAt = -math.huge
-- This controller has turned AutoRotate off to face the body to the aim.
local isFacingAim = false
-- The aim assist's jumps (stepAim): last frame's aim from the head (its way and the log of its distance) and the body
-- the assist had it on; how far the sweep and the pose still lag it, with their speeds. This frame's swept aim and
-- pose, nil unarmed.
type TAimLag = { Way: Vector3, WayVelocity: Vector3, Log: number, LogVelocity: number }
local hasLastAim = false
local lastAimWay = Vector3.zero
local lastAimLog = 0
local lastAimSource: unknown = nil
local sweepLag: TAimLag = { Way = Vector3.zero, WayVelocity = Vector3.zero, Log = 0, LogVelocity = 0 }
local poseLag: TAimLag = { Way = Vector3.zero, WayVelocity = Vector3.zero, Log = 0, LogVelocity = 0 }
local sweptPoint: Vector3? = nil
local posePoint: Vector3? = nil
-- By bag. The player's own gun has pools of its own: SoundsCore merges a cue's repeats, and an ally's shot must never
-- swallow one of theirs. An ally's shots are Crowd, ducked under the player's own and every moment (Sounds.md section 8,
-- "What is heard first"); a scene's shot and a chain's hops stay on the clip's own bus.
local ownSoundPools: { [string]: { SoundsCore.TSoundPool } } = {}
local allySoundPools: { [string]: { SoundsCore.TSoundPool } } = {}
local sceneSoundPools: { [string]: { SoundsCore.TSoundPool } } = {}
local pendingSounds: { TPendingSound } = {}
-- Each shooter's release, pushed back by every shot until the stream stops.
local pendingReleases: { [Model]: TPendingSound } = {}
local flashLights: { [Attachment]: PointLight } = {}
local flashOffAt: { [PointLight]: number } = {}
local random = Random.new()
-- Scratch for one shot: the drawn bodies near it and its pellets' directions.
local bodies = GunsCore.NewBodies()
local bodyEntities: { unknown } = {}
-- One ray's hits, nearest first (GunsCore.CastBodiesAll).
local castIndices: { number } = {}
local castDistances: { number } = {}
-- What castLine last went on through: each body's distance down the line, nearest first.
local passDistances: { number } = {}
local passCount = 0
-- The bodies a shot's pellets have shoved so far, so each shows its shove once.
local shovedBodies: { [unknown]: true } = {}
local pelletDirections: { Vector3 } = {}
-- The enemy the aim was on last frame, under the crosshair or assisted, and the assist's best few, best first.
local heldEntity: unknown = nil
-- The body the aim assist put the aim on this frame (nil: the aim is the crosshair's own), which stepAim sweeps.
local assistedEntity: unknown = nil
-- This frame's aimed body among the gathered ones (its index, 0 for none), which a shot is lined up on, and the shot
-- GunsCore.LineUp lines up, filled for each one (lineUp).
local aimBody = 0
-- Whether the last frame's aim was kept from the one before (keptAim).
local aimWasKept = false
local lineUpShot: GunsCore.TLineUpShot = {
	Bodies = bodies,
	Owners = bodyEntities,
	Origin = Vector3.zero,
	Target = Vector3.zero,
	Body = 0,
	Pierce = 0,
	Range = 0,
	Pad = 0,
	CastWall = function(origin: Vector3, vector: Vector3): number
		local _, length = sightCast(origin, vector, WeaponController.SightParams)
		return length
	end,
}
-- The long bodies gathered (their AimShape is not a body: PiecedQuery).
local piecedEntities: { [unknown]: true } = {}
-- The live aim magnet among the gathered bodies (Piece nil: none): its body, the index of its first piece, that piece,
-- where it stands and the piece's middle, and what its shots are drawn round. IsAimed: this frame's aim is on it
-- (findAim); WasAimed: last frame's.
local magnet = {
	Entity = nil :: unknown,
	Body = 0,
	Piece = nil :: TData.TEnemyAimPiece?,
	Feet = Vector3.zero,
	Forward = Vector3.zero,
	Middle = Vector3.zero,
	Blocks = function(_: Vector3): boolean
		return false
	end,
	IsAimed = false,
	WasAimed = false,
}
local assistCount = 0
local assistEntities: { unknown } = table.create(Tune.ASSIST_CHECKS)
local assistPoints: { Vector3 } = table.create(Tune.ASSIST_CHECKS)
local assistScores: { number } = table.create(Tune.ASSIST_CHECKS)
-- Where the player's last bullet went into each boss, and the os.clock it did (BossContact).
local bossContacts: { [number]: Vector3 } = {}
local bossContactAt: { [number]: number } = {}

-- Degrees the field of view closes by now, for whoever writes it (the match's TweensController, the lobby's range).
function WeaponController.FocusFov(): number
	return WeaponController.Focus * focusZoom
end

-- How far a gun's own sights are up to the eye, 0 to 1: the crosshair gives way to them.
function WeaponController.SightsUp(): number
	return if ViewmodelController.IsSighted() then WeaponController.Focus else 0
end

-- Degrees the last heavy shot closes the field of view by now, for the same writers. Snapped to 0 at its tail, so a
-- view at rest is not written.
function WeaponController.ShotFov(): number
	if shotFov == 0 then return 0 end
	local left = shotFov * math.exp(-(os.clock() - shotFovAt) / Tune.SHOT_FOV_RETURN)
	if left >= 0.01 then return left end
	shotFov = 0
	return 0
end

-- Whether the fire button is held (a key, a pad's trigger or the touch fire button): a mounted gun's trigger.
function WeaponController.IsTriggerHeld(): boolean
	return (isTriggerDown or WeaponController.IsTouchTriggerDown) and not CameraController.IsPointing
end

-- `by` (a turret, a pod's seat, a dragon) puts the local body's own gun by, or is done with it: it is theirs again once
-- nobody has it put by. One that ended under another's (a dragon taking its seat in a pod) gave back a live gun.
function WeaponController.SetMounted(by: string, isMounted: boolean)
	mountedBy[by] = if isMounted then true else nil
	WeaponController.IsMounted = next(mountedBy) ~= nil
end

-- The ray through the crosshair (a free cursor's point, or the screen's centre): where it starts and its unit
-- direction, from the view before shake and recoil (CameraController.AimCFrame), as the gun's own aim is.
function WeaponController.PointerRay(): (Vector3, Vector3)
	local camera = Workspace.CurrentCamera
	local view = CameraController.AimCFrame
	local center = camera.ViewportSize * 0.5
	local focal = center.Y / math.tan(math.rad(camera.FieldOfView) * 0.5)
	local toPointer = (CameraController.Pointer() - center) / focal
	return view.Position, (view.LookVector + view.RightVector * toPointer.X - view.UpVector * toPointer.Y).Unit
end

-- Where the player's own last bullet went into the boss `instanceId`, if it was just now: a body that long is hit far
-- from its middle, and its numbers stand where the shots land (DamageNumbersController).
function WeaponController.BossContact(instanceId: number): Vector3?
	local at = bossContactAt[instanceId]
	if not at or os.clock() - at > Tune.BOSS_CONTACT_SECONDS then return nil end

	return bossContacts[instanceId]
end

-- Gathers the body if it is in front of `origin` along `direction` (or straddles it) within `rangeSq` (a parked body
-- sits far away and is left out by the range).
local function addBodyAhead(
	entity: unknown,
	feet: Vector3,
	aim: vector,
	origin: Vector3,
	direction: Vector3,
	rangeSq: number
)
	if piecedEntities[entity] then return end
	local offset = feet - origin
	if vector.dot(offset, offset) > rangeSq or vector.dot(offset, direction) < -Tune.BEHIND_MARGIN then return end
	-- GunsCore.AddBody's stores, written here: this runs per drawn body every frame, and a call into another module
	-- is one the compiler cannot see through. Change the two together.
	local index = bodies.Count + 1
	bodies.Count = index
	bodies.X[index] = feet.X
	bodies.Z[index] = feet.Z
	bodies.FloorY[index] = feet.Y
	bodies.Radius[index] = aim.z
	bodies.Height[index] = aim.y
	bodyEntities[index] = entity
end

-- Every long body's pieces, wherever its feet are: its head can be in front of a ray its feet are far from. Gathered
-- first, so the walk over every body after it leaves their AimShapes out. Notes the live aim magnet among them.
local function addPieced()
	local magnets = WeaponController.Magnets
	local hasMagnets = next(magnets) ~= nil
	table.clear(piecedEntities)
	magnet.Piece = nil
	for entity, cframe, pieces in PiecedQuery do
		piecedEntities[entity] = true
		-- The body faces its CFrame's back (EnemiesController's buildTarget).
		local feet, forward = cframe.Position, cframe.ZVector
		local first = GunsCore.AddPieces(bodies, feet, forward, pieces)
		for index = first, bodies.Count do
			bodyEntities[index] = entity
		end
		if not hasMagnets then continue end
		local enemyData = EnemyWorld:get(entity, Components.Data)
		local blocks = if enemyData then magnets[enemyData.Id] else nil
		if not blocks then continue end
		magnet.Entity, magnet.Body, magnet.Piece, magnet.Blocks = entity, first, pieces[1], blocks
		magnet.Feet, magnet.Forward = feet, forward
		magnet.Middle = GunsCore.PieceMiddle(feet, forward, pieces[1])
	end
end

-- The drawn bodies a shot from `origin` can reach, gathered once a shot; `isPicking`: to weigh whom to send it at, so
-- monsters alone.
local function gatherDrawnBodies(origin: Vector3, direction: Vector3, range: number, isPicking: boolean?)
	local rangeSq = range * range

	bodies.Count = 0
	addPieced()
	for entity, cframe, aim in DrawnEnemiesQuery do
		addBodyAhead(entity, cframe.Position, aim, origin, direction, rangeSq)
	end
	if isPicking then return end
	for entity, cframe, aim in SceneryQuery do
		addBodyAhead(entity, cframe.Position, aim, origin, direction, rangeSq)
	end
end

local function isBossBody(body: number): boolean
	local enemyData = EnemyWorld:get(bodyEntities[body] :: any, Components.Data)
	return enemyData ~= nil and enemyData.Boss ~= nil
end

-- What the aim is on, for a giant's hand (GiantHandsCore.AimAt): nil with nothing under it. By its entity: the bodies are
-- gathered anew for a shot that bursts (areaPoint), and aimBody is then another's place.
local handsAimed: GiantHandsCore.TAimed = { IsKept = false, Mass = {}, Pool = nil }
local function aimedForHands(): GiantHandsCore.TAimed?
	local entity = heldEntity :: any
	if entity == nil or not EnemyWorld:contains(entity) then return nil end
	local enemyData = EnemyWorld:get(entity, Components.Data)
	local boss = if enemyData then enemyData.Boss else nil
	local isCrystal = WeaponController.IsOnEnemy and EnemyWorld:has(entity, Tags.Scenery)
	local feet = if boss and enemyData.IsFixed then EnemyWorld:get(entity, Components.CFrame) else nil
	handsAimed.IsKept = boss ~= nil or isCrystal
	handsAimed.Pool = if feet then feet.Position else nil
	local mass = handsAimed.Mass
	table.clear(mass)
	for index = 1, bodies.Count do
		if bodyEntities[index] == entity then mass[#mass + 1] = index end
	end
	return handsAimed
end

-- Where a ray stops: in one of the gathered bodies (its index, 0 for none), on the arena (with what it hit), or at its
-- full length. It goes through `pierce` bodies first (TGun.Pierce), so it stops in the one after them, or carries on
-- to the arena when there are no more in its way. Also the first boss it goes into, stopping there or not (its index,
-- 0 for none, and how far along): almost every gun pierces, so a bullet seldom stops in one.
local function castLine(
	origin: Vector3,
	unit: Vector3,
	range: number,
	pierce: number
): (Vector3, RaycastResult?, number, number, number)
	passCount = 0
	local wall, length = sightCast(origin, unit * range, WeaponController.SightParams)
	-- The aim's ray every frame: the nearest body is all it needs.
	if pierce == 0 then
		local body, distance = GunsCore.CastBodies(bodies, origin, unit, length, 0, -1)
		if body == 0 then return origin + unit * length, wall, 0, 0, 0 end
		local isBoss = isBossBody(body)
		return origin + unit * distance, nil, body, if isBoss then body else 0, if isBoss then distance else 0
	end

	local hitCount = GunsCore.CastBodiesAll(bodies, origin, unit, length, 0, castIndices, castDistances)
	local bossBody, bossDistance = 0, 0
	local piercesLeft = pierce
	for hit = 1, hitCount do
		local body, distance = castIndices[hit], castDistances[hit]
		if bossBody == 0 and isBossBody(body) then
			bossBody, bossDistance = body, distance
		end
		if piercesLeft == 0 then return origin + unit * distance, nil, body, bossBody, bossDistance end
		-- The next piece of the same long body is no new body to pierce.
		if hit == hitCount or bodyEntities[castIndices[hit + 1]] ~= bodyEntities[body] then
			piercesLeft -= 1
			passCount += 1
			passDistances[passCount] = distance
		end
	end

	return origin + unit * length, wall, 0, bossBody, bossDistance
end

-- What a lob meets between two points (GunsCore.TLobCast): the drawn bodies gathered for its shot, then the arena.
local function lobCast(from: Vector3, offset: Vector3): (number?, RaycastResult?, number)
	local length = offset.Magnitude
	if length < 1e-6 then return nil, nil, 0 end
	local wall, wallDistance = sightCast(from, offset, WeaponController.SightParams)
	local body, bodyDistance = GunsCore.CastBodies(bodies, from, offset / length, wallDistance, 0, -1)
	if body > 0 then return bodyDistance, nil, body end
	if wall then return wallDistance, wall, 0 end
	return nil, nil, 0
end

-- `gun`'s lob (TGun.Lob) from the head at `eye` onto `target`, against the bodies drawn here and the arena, as the
-- server traces it: for a spell thrown on a lob (FlaskController).
function WeaponController.TraceLob(gun: TData.TGun, eye: Vector3, target: Vector3): GunsCore.TLobPath
	local toTarget = target - eye
	local distance = toTarget.Magnitude
	gatherDrawnBodies(eye, if distance > 1e-3 then toTarget / distance else Vector3.zAxis, gun.Range)
	return GunsCore.Lob(gun, eye, target, lobCast)
end

-- Where `gun`'s straight flight from the head at `eye` toward `target` stops, against the bodies drawn here (padded as
-- the server pads them) and the arena, as the server traces it: for a spell that flies straight (FireballController).
-- Returns the stop, how far it is from `eye`, and the surface it stopped on (nil in a body or at its range).
function WeaponController.TraceLine(gun: TData.TGun, eye: Vector3, target: Vector3): (Vector3, number, RaycastResult?)
	local toTarget = target - eye
	local unit = if toTarget.Magnitude > 1e-3 then toTarget.Unit else Vector3.zAxis
	gatherDrawnBodies(eye, unit, gun.Range)
	local wall, length = sightCast(eye, unit * gun.Range, WeaponController.SightParams)
	local pad = gun.HitRadius + GunsCore.Tune.LAG_PAD
	local body, distance = GunsCore.CastBodies(bodies, eye, unit, length, pad, -1)
	if body > 0 then return eye + unit * distance, distance, nil end
	return eye + unit * length, length, wall
end

-- Every drawn body on the line from `eye` toward `target` out to `range`, each widened by `pad`, nearest first, as the
-- server casts it (a shot that goes through bodies: the Boulder's rock): how many, how far along each is (`alongs`),
-- whether each is a boss (`bosses`), and how far the line runs to the arena and what it met there (nil at `range`).
-- A long body's pieces are each a body here, as on the server.
function WeaponController.TraceThrough(
	eye: Vector3,
	target: Vector3,
	range: number,
	pad: number,
	alongs: { number },
	bosses: { boolean }
): (number, number, RaycastResult?)
	local toTarget = target - eye
	local unit = if toTarget.Magnitude > 1e-3 then toTarget.Unit else Vector3.zAxis
	gatherDrawnBodies(eye, unit, range)
	local wall, length = sightCast(eye, unit * range, WeaponController.SightParams)
	local count = GunsCore.CastBodiesAll(bodies, eye, unit, length, pad, castIndices, alongs)
	for k = 1, count do
		bosses[k] = isBossBody(castIndices[k])
	end
	return count, length, wall
end

-- Keeps the assist's ASSIST_CHECKS lowest scores, best first.
local function rankCandidate(entity: unknown, point: Vector3, score: number)
	local at = assistCount + 1
	while at > 1 and assistScores[at - 1] > score do
		at -= 1
	end
	if at > Tune.ASSIST_CHECKS then return end

	assistCount = math.min(assistCount + 1, Tune.ASSIST_CHECKS)
	for index = assistCount, at + 1, -1 do
		assistEntities[index] = assistEntities[index - 1]
		assistPoints[index] = assistPoints[index - 1]
		assistScores[index] = assistScores[index - 1]
	end

	assistEntities[at] = entity
	assistPoints[at] = point
	assistScores[at] = score
end

-- The crosshair's ray at `pointer`, through the camera before shake, recoil and bob (gatherAim has the why): the eye, a unit
-- direction, and how many pixels a stud is a stud away.
local function aimRay(camera: Camera, pointer: Vector2): (Vector3, Vector3, number)
	local view = CameraController.AimCFrame
	local center = camera.ViewportSize * 0.5
	local focal = center.Y / math.tan(math.rad(camera.FieldOfView) * 0.5)
	local toPointer = (pointer - center) / focal
	return view.Position, (view.LookVector + view.RightVector * toPointer.X - view.UpVector * toPointer.Y).Unit, focal
end

-- One walk over the drawn bodies a frame for both halves of the aim: the bodies along the crosshair's ray, and the
-- assist's best few by screen and by range from `origin`. Returns that ray (eye, unit direction). Bodies are projected
-- here rather than through WorldToViewportPoint, an engine call per body.
--
-- The view is CameraController.AimCFrame, the camera before shake, recoil and bob: through the rendered camera every
-- shake would carry the shot off the crosshair's mark, and a roll would swing a free cursor's.
local function gatherAim(
	camera: Camera,
	pointer: Vector2,
	origin: Vector3,
	range: number,
	isAuto: boolean
): (Vector3, Vector3)
	local view = CameraController.AimCFrame
	local look, right, up = view.LookVector, view.RightVector, view.UpVector
	local size = camera.ViewportSize
	local center = size * 0.5
	local eye, direction, focal = aimRay(camera, pointer)
	local pull = size.Y * Tune.ASSIST_RADIUS
	local pullSq = pull * pull
	local nearSq = Tune.ASSIST_NEAR * Tune.ASSIST_NEAR
	local rangeSq = range * range
	local aimRangeSq = Tune.AIM_RANGE * Tune.AIM_RANGE
	local screenWeight = if isAuto then Tune.AUTO_SCREEN else Tune.ASSIST_SCREEN
	local distanceWeight = if isAuto then Tune.AUTO_DISTANCE else Tune.ASSIST_DISTANCE

	bodies.Count = 0
	assistCount = 0
	addPieced()
	for entity, cframe, aim in SceneryQuery do
		addBodyAhead(entity, cframe.Position, aim, eye, direction, aimRangeSq)
	end
	for entity, cframe, aim in DrawnEnemiesQuery do
		local feet = cframe.Position
		addBodyAhead(entity, feet, aim, eye, direction, aimRangeSq)

		local point = feet + Vector3.yAxis * aim.x
		local offset = point - origin
		local distanceSq = vector.dot(offset, offset)
		if distanceSq > rangeSq then continue end
		local fromEye = point - eye
		local depth = vector.dot(fromEye, look)
		if depth <= 0 then continue end
		local screenX = center.X + vector.dot(fromEye, right) / depth * focal
		local screenY = center.Y - vector.dot(fromEye, up) / depth * focal
		if screenX < 0 or screenY < 0 or screenX > size.X or screenY > size.Y then continue end
		local dx, dy = screenX - pointer.X, screenY - pointer.Y
		local pixelsSq = dx * dx + dy * dy
		if not isAuto and pixelsSq > pullSq and distanceSq > nearSq then continue end
		local score = math.sqrt(pixelsSq) / pull * screenWeight
			+ math.sqrt(distanceSq) / range * distanceWeight
			- (if entity == heldEntity then Tune.ASSIST_STICKY else 0)
		rankCandidate(entity, point, score)
	end

	return eye, direction
end

-- The best assist candidate in sight of `origin`, the server's shot origin, which decides the hit (the muzzle can see
-- round a corner the head cannot): its chest and body, or nil.
local function findSighted(origin: Vector3): (Vector3?, unknown)
	for index = 1, assistCount do
		local point = assistPoints[index]
		local offset = point - origin
		local wall, distance = sightCast(origin, offset, WeaponController.SightParams)
		if not wall or distance >= offset.Magnitude - Tune.ASSIST_SIGHT_SLACK then
			return point, assistEntities[index]
		end
	end

	return nil, nil
end

-- The chest of the assist's best body in sight of `origin` that is not the one aimed at: a pair's other hand's.
local function findSecond(origin: Vector3): Vector3?
	for index = 1, assistCount do
		if assistEntities[index] == heldEntity then continue end
		local point = assistPoints[index]
		local offset = point - origin
		local wall, distance = sightCast(origin, offset, WeaponController.SightParams)
		if not wall or distance >= offset.Magnitude - Tune.ASSIST_SIGHT_SLACK then return point end
	end
	return nil
end

-- Whether the live aim magnet (gathered by addPieced) takes the aim: within `range` of `head`, and the crosshair at
-- `pointer` on it or near its edge on screen, through the same view as gatherAim.
local function isPulled(camera: Camera, pointer: Vector2, head: Vector3, range: number): boolean
	local piece = magnet.Piece
	if not piece then return false end
	local middle = magnet.Middle
	if (middle - head).Magnitude > range then return false end
	local view = CameraController.AimCFrame
	local fromEye = middle - view.Position
	local depth = fromEye:Dot(view.LookVector)
	if depth <= 0 then return false end
	local size = camera.ViewportSize
	local focal = size.Y * 0.5 / math.tan(math.rad(camera.FieldOfView) * 0.5)
	local across = Vector2.new(fromEye:Dot(view.RightVector), -fromEye:Dot(view.UpVector)) / depth * focal
	local reach = piece.Radius / depth * focal + size.Y * Tune.MAGNET_PULL
	return (size * 0.5 + across - pointer).Magnitude <= reach
end

-- How far the aim looks for a body for `gun`: its Range, and for a swing (whose Range is its reach) as much further as a loan
-- makes it reach (lentGuns). Every other gun's Range holds whatever a loan makes of its blow: a strum's and a beat's are
-- past the furthest theirs grows.
local HELD_REACH: { [TData.TGunSpell]: boolean } = table.freeze({ Smack = true, Chop = true } :: any)
local function reachOf(gun: TData.TGun): number
	local boost = if gun.Spell and HELD_REACH[gun.Spell] then lentGuns.BoostOf(LocalPlayer, gun.Id) else nil
	return if boost then gun.Range * (1 + (boost.Passives.Area or 0)) else gun.Range
end

-- Where this frame's shot goes: a live aim magnet the crosshair is on or near, ahead of anything; the first thing
-- under the crosshair; or, over no enemy, the assisted chest. `head` is where the server shoots from.
local function findAim(camera: Camera, pointer: Vector2, gun: TData.TGun, head: Vector3, isAuto: boolean): Vector3
	magnet.IsAimed = false
	local range = reachOf(gun)
	local eye, direction = gatherAim(camera, pointer, head, range, isAuto)
	local target, _, body = castLine(eye, direction, Tune.AIM_RANGE, 0)
	-- Sheltered inside a dome: even when the third-person camera sits outside it, aim stops on its inner wall and
	-- never locks onto enemies outside.
	local shelter = if domes.IsAny() and selfRoot then domes.Around(selfRoot.Position) else nil
	if shelter then
		local clipped, wasClipped = domes.ClipTo(shelter, head, target, 0.05)
		if wasClipped then
			WeaponController.IsOnEnemy = false
			WeaponController.AimOnBody = nil
			aimBody = 0
			heldEntity = nil
			assistedEntity = nil
			return clipped :: any
		end
	end
	-- Taken as the assist's pick (assistedEntity), so the gun swings over to it (stepAim), but shots go there at once.
	if isPulled(camera, pointer, head, range) then
		magnet.IsAimed = true
		WeaponController.IsOnEnemy = true
		WeaponController.AimOnBody = magnet.Middle
		aimBody = magnet.Body
		heldEntity = magnet.Entity
		assistedEntity = magnet.Entity
		return magnet.Middle
	end
	WeaponController.IsOnEnemy = body > 0
	WeaponController.AimOnBody = if body > 0 then target else nil
	aimBody = body
	if body > 0 then
		heldEntity = bodyEntities[body]
		assistedEntity = nil
		return target
	end

	local point, entity = findSighted(head)
	heldEntity = entity
	assistedEntity = entity
	if not point then return target end

	-- Its first piece, or its AimShape.
	for index = 1, bodies.Count do
		if bodyEntities[index] ~= entity then continue end
		aimBody = index
		break
	end

	return point
end

-- The aim on a frame no shot can leave on, between two looked for: on the body it was on, or as far along the
-- crosshair's ray as it was. The search walks every drawn body and casts the arena: 2 ms of a phone's frame.
local function keptAim(camera: Camera, pointer: Vector2, last: Vector3): Vector3
	if aimBody ~= 0 then return last end
	local eye, direction = aimRay(camera, pointer)
	return eye + direction * (last - eye).Magnitude
end

-- Where this frame's shot goes: lined up through the aimed body (GunsCore.LineUp). Only a shot is, not the aim the
-- arms and the body follow every frame.
local function lineUp(gun: TData.TGun, head: Vector3, aimPoint: Vector3): Vector3
	if aimBody == 0 then return aimPoint end

	lineUpShot.Origin = head
	lineUpShot.Target = aimPoint
	lineUpShot.Body = aimBody
	lineUpShot.Pierce = gun.Pierce or 0
	lineUpShot.Range = gun.Range
	lineUpShot.Pad = gun.HitRadius + GunsCore.Tune.LAG_PAD
	return GunsCore.LineUp(lineUpShot)
end

-- An eye cast by any character at `target` from `from`: up until it bursts. Spent ones are dropped here.
local function noteEye(from: Vector3, target: Vector3, count: number, now: number, gun: TData.TGun)
	if EyeBookCore.IsHole(count, gun) then return end
	for index = #eyesUp, 1, -1 do
		if eyesUp[index].EndAt > now then continue end
		eyesUp[index] = eyesUp[#eyesUp]
		eyesUp[#eyesUp] = nil
	end
	local endAt = now + EyeBookCore.EyeFlight(from, target) + EyeBookCore.Tune.GATHER_SECONDS
	local _, burst = EyeBookCore.EyeRadii(gun)
	eyesUp[#eyesUp + 1] = { At = target, EndAt = endAt, Radius = burst }
end

-- Whether an eye up will burst on `point` (flat, within its burst, as its caster's passives make it).
local function isTaken(point: Vector3, now: number): boolean
	for _, eye in eyesUp do
		if eye.EndAt <= now then continue end
		local dx, dz = eye.At.X - point.X, eye.At.Z - point.Z
		if dx * dx + dz * dz <= eye.Radius * eye.Radius then return true end
	end
	return false
end

-- The shot that AreaAimCore weighs, filled for each ask.
local areaShot: AreaAimCore.TAreaShot = {
	Bodies = bodies,
	Origin = Vector3.zero,
	Range = 0,
	Aim = Vector3.zero,
	Aimed = 0,
	Radius = 0,
	IsStraight = false,
	Lob = nil,
	CastArena = function(from: Vector3, offset: Vector3): (RaycastResult?, number)
		return sightCast(from, offset, WeaponController.SightParams)
	end,
	CastWall = lineUpShot.CastWall,
}

-- Where a shot bursting `radius` round where it lands does most, from `head` toward `aim` within `range`
-- (AreaAimCore): the middle of the body to send it at, or nil with none near the aim. The body under the crosshair stays
-- in the burst. `isStraight`: it bursts on the first body in its way; `lob`: a lobbed gun, its flight traced.
local function areaPoint(
	head: Vector3,
	aim: Vector3,
	radius: number,
	range: number,
	isStraight: boolean,
	lob: TData.TGun?
): Vector3?
	local way = aim - head
	if way.Magnitude < 1e-3 then return nil end
	-- Aimed at a crystal on purpose: it goes there.
	if
		WeaponController.IsOnEnemy
		and heldEntity ~= nil
		and EnemyWorld:contains(heldEntity :: any)
		and EnemyWorld:has(heldEntity :: any, Tags.Scenery)
	then
		return nil
	end
	gatherDrawnBodies(head, way.Unit, range, true)
	local aimed = 0
	if WeaponController.IsOnEnemy and heldEntity ~= nil then
		for index = 1, bodies.Count do
			if bodyEntities[index] ~= heldEntity then continue end
			aimed = index
			break
		end
	end
	areaShot.Origin = head
	areaShot.Range = range
	areaShot.Aim = WeaponController.AimOnBody or aim
	areaShot.Aimed = aimed
	areaShot.Radius = radius
	areaShot.IsStraight = isStraight
	areaShot.Lob = lob
	local index = AreaAimCore.Best(areaShot)
	return if index > 0 then AreaAimCore.Point(bodies, index) else nil
end

-- Where an ability bursting `radius` round where it lands does most, toward the crosshair within `range` of the head
-- (lobbed onto its spot unless `isStraight`): the middle of the body to send it at, or nil with no gun in hand or none
-- near the aim (Potion Toss).
function WeaponController.AreaAim(radius: number, range: number, isStraight: boolean): Vector3?
	local aim, head = frameAim, frameHead
	if not aim or not head then return nil end
	return areaPoint(head, aim, radius, range, isStraight)
end

-- Where a spell's shot goes: the aim, unless an eye up will already burst there; then the aim assist's best body in
-- sight of `head` that none will (Balance.md section 3: piled on one body, the eyes after the first were spent). The
-- server marks the body under it, so both sides home on the same one.
local function spellPoint(head: Vector3, aimPoint: Vector3, now: number, gun: TData.TGun): Vector3
	if EyeBookCore.IsHole(shotCount + 1, gun) or not isTaken(aimPoint, now) then return aimPoint end
	for index = 1, assistCount do
		local point = assistPoints[index]
		if isTaken(point, now) then continue end
		local offset = point - head
		local wall, distance = sightCast(head, offset, WeaponController.SightParams)
		if not wall or distance >= offset.Magnitude - Tune.ASSIST_SIGHT_SLACK then return point end
	end
	return aimPoint
end

-- Where a shot leaves: the gun's `Muzzle`, or a staff's `Tip` (Hold "Staff", which poses itself).
local function getMuzzle(tool: Tool): Attachment?
	local handle = tool:FindFirstChild("Handle")
	local muzzle = if handle then handle:FindFirstChild("Muzzle") or handle:FindFirstChild("Tip") else nil
	return if muzzle and muzzle:IsA("Attachment") then muzzle else nil
end

-- The bag shot number `count` of `gun` is heard from: a pair's guns have one each.
local function shotSound(gun: TData.TGun, count: number): string?
	local node = gun.Sound
	if not node or gun.Hold ~= "Pair" then return node end
	return `{node}{if count % 2 == 1 then "Right" else "Left"}`
end

local function playPooled(
	cache: { [string]: { SoundsCore.TSoundPool } },
	node: string?,
	position: Vector3,
	bus: string?
)
	if not node then return end
	local pools = cache[node]
	if not pools then
		pools = SoundsCore.CreateVariantPools(SOUND_GROUP, node, Tune.SOUND_VOICES, bus)
		cache[node] = pools
	end

	SoundsCore.PlayPooledRandom(pools, position)
end

-- A shooter's live shot: the player's own, or an ally's.
local function playSound(node: string?, position: Vector3, isOwn: boolean)
	if isOwn then
		playPooled(ownSoundPools, node, position)
	else
		playPooled(allySoundPools, node, position, ESoundGroups.Crowd)
	end
end

local function flash(muzzle: Attachment, isClose: boolean)
	tracers.Sparks(muzzle.WorldCFrame, isClose)
	local light = flashLights[muzzle]
	if not light then
		light = Instance.new("PointLight")
		light.Color = Tune.MUZZLE_LIGHT_COLOR
		light.Range = Tune.MUZZLE_LIGHT_RANGE
		light.Parent = muzzle
		flashLights[muzzle] = light
		muzzle.Destroying:Once(function()
			flashLights[muzzle] = nil
		end)
	end

	local shown = light :: PointLight
	shown.Brightness = if isClose then Tune.MUZZLE_LIGHT_BRIGHTNESS_CLOSE else Tune.MUZZLE_LIGHT_BRIGHTNESS
	shown.Enabled = true
	flashOffAt[shown] = os.clock() + Tune.MUZZLE_FLASH_TIME
end

-- A gun with an effect kit draws its own muzzle; the rest, or one whose kit is not in the place, the plain flash.
local function muzzleFlash(gun: TData.TGun, muzzle: Attachment, isClose: boolean)
	-- A beam's crystal is laserFx's, lit with the beam.
	if gun.IsBeam then return end
	if gun.Chain then
		lightningFx.Cast(muzzle, isClose)
		return
	end
	-- A crossbow's string snaps: no powder, no casing (boltFx).
	if gun.Stick then
		boltFx.Release(muzzle, isClose)
		return
	end
	-- A flare gun's smoke and its own case (flareFx): its case leaves the open chamber, not a port.
	if flareFx.IsFlare(gun) then
		flareFx.Muzzle(muzzle, isClose)
		return
	end
	-- A freeze ray's frost and cold mist (freezeFx).
	if freezeFx.IsFreeze(gun) then
		freezeFx.Muzzle(muzzle, isClose)
		return
	end
	if gunFx.Muzzle(gunFx.KitFor(gun), muzzle, isClose, gun.HasCasing) then return end
	flash(muzzle, isClose)
end

-- One shot of `gun` drawn out of `muzzle` at `to` with nothing behind it: its sound, its flash and one bullet, ending
-- in a boss's own light when `bossHit` says it goes into one. For a scene that fires a gun (a boss's execution
-- escaped, the Crystal Siege's turrets); a player's own shots are drawn by the trigger and the server's word.
-- `isAlly`: not this player's, heard under their own as an ally's shot is (on Crowd).
function WeaponController.ShowShot(
	gun: TData.TGun,
	muzzle: Attachment,
	to: Vector3,
	bossHit: EnemyImpacts.TBossHit?,
	isAlly: boolean?
)
	local from = muzzle.WorldPosition
	if isAlly then
		playSound(shotSound(gun, 1), from, false)
	else
		playPooled(sceneSoundPools, shotSound(gun, 1), from)
	end
	muzzleFlash(gun, muzzle, false)
	if freezeFx.IsFreeze(gun) and freezeFx.Shot(nil, muzzle, from, to, nil, nil, bossHit ~= nil, false) then return end
	if gunFx.Shot(gunFx.KitFor(gun), from, to, nil, bossHit ~= nil, false, bossHit) then return end
	tracers.Fire(from, to, false, bossHit)
end

-- A pellet going into the boss `entity` (castLine's) at `at`: what its light shows there. The player's own is kept as
-- the boss's contact.
local function bossHitOn(entity: unknown, at: Vector3, damage: number, isOwn: boolean): EnemyImpacts.TBossHit?
	local enemyData = EnemyWorld:get(entity :: any, Components.Data)
	if not enemyData then return nil end

	if isOwn then
		local instanceId = EnemyWorld:get(entity :: any, Components.InstanceId)
		if instanceId then
			bossContacts[instanceId] = at
			bossContactAt[instanceId] = os.clock()
		end
	end

	return { Data = enemyData, Damage = damage, IsOwn = isOwn, At = at }
end

-- Where body `entity` is now, its chest, for as long as it is drawn: a line of lightning's end follows it. A parked
-- body (out of view) answers nil and the line keeps its last point.
local function bodyPoint(entity: unknown): lightningFx.TPointOf
	return function(): Vector3?
		if not EnemyWorld:contains(entity :: any) then return nil end
		local cframe = EnemyWorld:get(entity :: any, Components.CFrame)
		local aim = EnemyWorld:get(entity :: any, Components.AimShape)
		if not cframe or not aim then return nil end
		return cframe.Position + Vector3.new(0, aim.x, 0)
	end
end

-- How a shot drawn from `from` into an aim magnet at `to` goes round what it stands in (`blocks`, Magnets' test): the
-- way it leaves the gun and the way it comes down onto it, each turned up to MAGNET_TURNS steps (leaving higher, coming
-- down steeper, never past upright), the first whose curve (gunFx's: a cubic leaving along one and coming in along the
-- other) stays out of it; the last when none does. Nil, nil: straight is clear.
local function magnetCurve(from: Vector3, to: Vector3, blocks: (point: Vector3) -> boolean): (Vector3?, Vector3?)
	local chord = to - from
	local length = chord.Magnitude
	if length < 1e-3 then return nil, nil end
	local unit = chord / length
	local side = unit:Cross(Vector3.yAxis)
	if side.Magnitude < 1e-3 then return nil, nil end
	side = side.Unit
	local pitch = math.asin(math.clamp(unit.Y, -1, 1))
	local most = Tune.MAGNET_STEEPEST
	local samples, clear = Tune.MAGNET_SAMPLES, Tune.MAGNET_END_CLEAR
	local leave, arrive = unit, unit
	for step = 0, Tune.MAGNET_TURNS do
		-- About `side`, a positive turn lifts the way toward upright.
		local turn = Tune.MAGNET_TURN * step
		leave = CFrame.fromAxisAngle(side, math.min(turn, most - pitch)):VectorToWorldSpace(unit)
		arrive = CFrame.fromAxisAngle(side, -math.min(turn, most + pitch)):VectorToWorldSpace(unit)
		local isClear = true
		for sample = 1, samples do
			local t = sample / samples
			local u = 1 - t
			local point = from
				+ (leave * (u * u * t) + unit * (3 * u * t * t + t * t * t) - arrive * (u * t * t)) * length
			if (point - to).Magnitude <= clear then break end
			if not blocks(point) then continue end
			isClear = false
			break
		end
		if not isClear then continue end
		if step == 0 then return nil, nil end
		return leave, arrive
	end

	return leave, arrive
end

-- The sound, the cycle after it, the shooter's release, and the pellets' tracers from the muzzle at `from`. The pellets
-- are the server's: from the shooter's head (`eye`) toward `target` in the cone its focus leaves, each drawn from the
-- muzzle to where it stops. A beam's tick goes to laserFx from `muzzle`, with every body it goes through.
local function drawShot(
	gun: TData.TGun,
	shooter: Model,
	from: Vector3,
	eye: Vector3,
	target: Vector3,
	seed: number,
	isClose: boolean,
	isFocused: boolean,
	muzzle: Attachment?
)
	local isOwn = shooter == selfCharacter
	debug.profilebegin("Weapon.sound")
	playSound(shotSound(gun, seed), from, isOwn)
	debug.profileend()
	if gun.CycleSound then
		pendingSounds[#pendingSounds + 1] = {
			At = os.clock() + (gun.CycleDelay or Tune.CYCLE_DELAY),
			Node = gun.CycleSound,
			Position = from,
			IsOwn = isOwn,
		}
	end
	local releaseNode = gun.ReleaseSound
	if releaseNode then
		local release = pendingReleases[shooter]
		if not release then
			release = { At = 0, Node = releaseNode, Position = from, IsOwn = isOwn }
			pendingReleases[shooter] = release
		end
		release.At = os.clock() + (gun.ReleaseDelay or Tune.RELEASE_DELAY)
		release.Node = releaseNode
		release.Position = from
	end

	local toTarget = target - eye
	if toTarget.Magnitude < 0.5 then return end
	local direction = toTarget.Unit
	local pellets = math.min(gun.Pellets, GunsCore.Tune.MAX_PELLETS)
	debug.profilebegin("Weapon.gather")
	gatherDrawnBodies(eye, direction, gun.Range)
	debug.profileend()
	GunsCore.PelletDirections(
		direction,
		seed,
		GunsCore.SpreadDeg(gun, isFocused),
		pellets,
		pelletDirections,
		GunsCore.FanDeg(gun, isFocused)
	)
	local kit = gunFx.KitFor(gun)
	-- A shot into a live aim magnet (WeaponService's shootMagnet): every pellet goes into its middle round whatever is
	-- in its way.
	local piece = magnet.Piece
	local isMagnet = piece ~= nil
		and GunsCore.InPiece(target, magnet.Feet, magnet.Forward, piece, GunsCore.Tune.MAGNET_SLACK)
	-- A lob is traced as the server traces it, from the head onto the aim, and drawn out of the muzzle.
	if gun.Lob then
		local reach = toTarget.Magnitude
		local magnetPath = if isMagnet then GunsCore.LobOnto(gun, eye, magnet.Middle) else nil
		for pellet = 1, pellets do
			local path = magnetPath or GunsCore.Lob(gun, eye, eye + pelletDirections[pellet] * reach, lobCast)
			if domes.IsAny() then
				local bounce = path.BounceSurface
				if bounce then
					domeFx.StrikePart(bounce.Instance, bounce.Position, bounce.Normal, 1.15, path.BounceTime)
				end
				local surface = path.Surface
				if surface then
					domeFx.StrikePart(surface.Instance, surface.Position, surface.Normal, 1.35, path.Seconds)
				end
			end
			if gunFx.Lob(kit, from, path, isClose) then continue end
			tracers.Fire(from, path.At, isClose)
		end
		return
	end
	local pierce = gun.Pierce or 0
	local pelletDamage = gun.Damage / gun.Pellets
	local isShoving = (gun.Knockback or 0) > 0
	local flareTool = if flareFx.IsFlare(gun) then shooter:FindFirstChildOfClass("Tool") else nil
	local isFreeze = freezeFx.IsFreeze(gun)
	-- Where the last bolt stopped: a thunder strike comes down on the floor under it (TGun.Strike), as the server's.
	local strikeAt: Vector3? = nil
	local magnetLeave, magnetArrive = nil, nil
	if isMagnet then
		magnetLeave, magnetArrive = magnetCurve(from, magnet.Middle, magnet.Blocks)
	end
	table.clear(shovedBodies)
	for pellet = 1, pellets do
		local unit = pelletDirections[pellet]
		local to: Vector3, wall: RaycastResult?, body: number, bossBody: number, bossDistance: number
		if isMagnet then
			to, wall, body, bossBody, bossDistance = magnet.Middle, nil, magnet.Body, 0, 0
			passCount = 0
		else
			debug.profilebegin("Weapon.castLine")
			to, wall, body, bossBody, bossDistance = castLine(eye, unit, gun.Range, pierce)
			debug.profileend()
		end
		if wall and body == 0 and domes.IsAny() then
			local delay = if gun.ProjectileSpeed then (to - eye).Magnitude / gun.ProjectileSpeed else nil
			local strength = if gun.SplashRadius then 1.35 else 1
			domeFx.StrikePart(wall.Instance, wall.Position, wall.Normal, strength, delay)
		end
		local onWall = WeaponController.OnWall
		if wall and body == 0 and onWall then onWall(wall.Instance :: BasePart, wall.Position, eye) end
		local bossHit = if bossBody > 0
			then bossHitOn(bodyEntities[bossBody], eye + unit * bossDistance, pelletDamage, isOwn)
			else nil
		local passes: { Vector3 }? = nil
		if passCount > 0 then
			local points = table.create(passCount)
			for index = 1, passCount do
				points[index] = eye + unit * passDistances[index]
			end
			passes = points
		end
		local entity = if body > 0 then bodyEntities[body] else nil
		if gun.IsBeam then
			if not muzzle then continue end
			local burns = passes or {}
			if body > 0 then burns[#burns + 1] = to end
			laserFx.Tick(shooter, gun, muzzle, eye, target, burns, isClose, isOwn)
			continue
		end
		-- The player's own shot leaves the gun the way it points while it swings onto the aim (stepAim); one into an aim
		-- magnet goes round what it stands in.
		local leave = if isMagnet
			then magnetLeave
			elseif isOwn and sweptPoint and posePoint then shotBend(from, sweptPoint, posePoint, to, Tune.MAX_BEND)
			else nil
		-- A bolt that sticks flies as itself and sticks where it stops (TGun.Stick, boltFx).
		if gun.Stick then
			local tool = shooter:FindFirstChildOfClass("Tool")
			if tool and boltFx.Shot(shooter, gun, tool, from, to, wall, entity, isClose) then continue end
		end
		-- A flare flies as the gun's own shell and burns where it stops (flareFx).
		if flareTool and flareFx.Shot(gun, flareTool, muzzle, from, to, wall, entity, isClose) then continue end
		-- A ray of frost down the shot, cracking on each body it goes through (freezeFx).
		if isFreeze and freezeFx.Shot(shooter, muzzle, from, to, wall, passes, body > 0, isClose) then continue end
		if gun.Chain then
			lightningFx.Bolt(from, to, isClose, if entity then bodyPoint(entity) else nil, wall ~= nil, leave)
			-- None off an aim magnet's (shootMagnet strikes nothing).
			strikeAt = if isMagnet then nil else to
			continue
		end
		local isShove = isShoving and entity ~= nil and not shovedBodies[entity]
		if isShove then shovedBodies[entity] = true end
		local arrive = if isMagnet then magnetArrive else nil
		if gunFx.Shot(kit, from, to, wall, body > 0, isClose, bossHit, passes, isShove, leave, arrive) then continue end
		tracers.Fire(from, to, isClose, bossHit)
	end

	local strike = gun.Strike
	if not strike or not strikeAt or not GunsCore.IsStrike(gun, seed) then return end
	local up = Vector3.yAxis * Tune.STRIKE_LOOK_UP
	local floor = floorMap.Under(strikeAt + up, Tune.STRIKE_LOOK_UP + Tune.STRIKE_SEARCH, WeaponController.SightParams)
	lightningFx.Strike(floor or strikeAt, strike.Delay, strike.Radius, strike.Sound)
end

local function kickOf(gun: TData.TGun): (number, number)
	local kickDeg = GunsCore.KickDeg(gun)
	local poseKick = gun.PoseKick
		or math.clamp(kickDeg / Tune.POSE_KICK_REFERENCE_DEG, Tune.POSE_KICK_MIN, Tune.POSE_KICK_MAX)
	return kickDeg, poseKick
end

-- One shot's shake, for a gun that is no stream (shakeView): the data's when it names one.
local function shakeOf(gun: TData.TGun, kickDeg: number): number
	if gun.Shake then return gun.Shake end
	if kickDeg < Tune.SHAKE_FROM_DEG then return 0 end
	return math.min(kickDeg * Tune.SHAKE_PER_KICK_DEG, Tune.SHAKE_MAX)
end

-- The view's answer to a shot past its kick: a heavy shot's one shake (never in first person, where the eye is the
-- gun: it moved the view 0.7 studs on average, several times the kick), or a stream's steady rumble.
local function shakeView(gun: TData.TGun, kickDeg: number, isClose: boolean, isFocused: boolean, now: number)
	if gun.Shake or gun.FireInterval >= Tune.SHAKE_SECONDS then
		local shake = if isClose then 0 else shakeOf(gun, kickDeg)
		if shake > 0 then CameraController.Shake(shake, SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS) end
		return
	end
	if now - streamShakeAt < Tune.STREAM_SHAKE_EVERY then return end

	streamShakeAt = now
	local rumble = if isClose then Tune.STREAM_SHAKE_CLOSE else Tune.STREAM_SHAKE
	if isFocused then
		rumble *= Tune.STREAM_SHAKE_FOCUS
	end
	CameraController.Shake(rumble, STREAM_SHAKE_ROUGHNESS, Tune.STREAM_SHAKE_SECONDS)
end

-- `target` is where this shot goes (lineUp).
-- The view narrows for a blink by SHOT_FOV_BASE and `degrees` more (held to SHOT_FOV_MAX, less while focused): a bigger
-- punch replaces what is left of the last, a smaller one waits it out.
local function punchView(degrees: number, isFocused: boolean, now: number)
	local punch = math.min(Tune.SHOT_FOV_BASE + degrees, Tune.SHOT_FOV_MAX)
	if isFocused then
		punch *= Tune.SHOT_FOV_FOCUS
	end
	if punch <= WeaponController.ShotFov() then return end
	shotFov = punch
	shotFovAt = now
end

-- A blow's narrowing of the view (MeleeController): `degrees` for a blink.
function WeaponController.PunchView(degrees: number)
	punchView(degrees - Tune.SHOT_FOV_BASE, false, os.clock())
end

-- The muzzle of the hand shot number `count` of a pair leaves; nil for any other gun.
local function pairMuzzle(gun: TData.TGun, character: Model, count: number): Attachment?
	local find = WeaponController.PairMuzzle
	return if find and gun.Hold == "Pair" then find(character, count) else nil
end

local function shoot(held: TData.TGun, character: Model, tool: Tool, head: Vector3, target: Vector3, isTimed: boolean)
	-- As the server deals it: the record with this player's worn pieces laid on (PassivesCore.Shape).
	local gun = wornEquipment.Shape(held, LocalPlayer)
	local now = os.clock()
	local isFocused = WeaponController.Focus >= Tune.FOCUS_SHOT
	-- A Boulder's flag is a timed press's word, the aim's focus meaning nothing to it.
	local asks = WeaponController.SpecialAsks
	if held.Spell == "Special" then isTimed = asks ~= nil and asks(gun) end
	-- The Drum Sticks' says this is the skull: the server's count may be behind (DrumCore.Settle).
	if held.Spell == "Drum" then isTimed = DrumCore.Waits(shotCount + 1, gun) > 1 end
	ClientNetworkWeapons.Fire.Fire(
		target,
		if held.Spell == "Boulder" or held.Spell == "Special" or held.Spell == "Drum" then isTimed else isFocused
	)
	shotCount = (shotCount + 1) % 65536
	WeaponController.FiredAt = now
	local spell = gun.Spell
	local isClose = ViewmodelController.IsActive
	local wasBeaming = gun.IsBeam == true and laserFx.IsOn(character)
	if spell then
		local shelter = if domes.IsAny() and selfRoot then domes.Around(selfRoot.Position) else nil
		if shelter then
			local clipped, wasClipped = domes.ClipTo(shelter, (selfRoot :: BasePart).Position, target, 0.05)
			if wasClipped then
				target = clipped :: any
				domeFx.StrikeDome(shelter, target, 1.2)
			elseif vector.magnitude(target - shelter.Center) >= shelter.Radius - 1.2 then
				domeFx.StrikeDome(shelter, target, 1.2)
			end
		end
		if spell == "Eye" then noteEye(head, target, shotCount, now, gun) end
		local cast = WeaponController.SpellCasters[spell :: TData.TGunSpell]
		if cast then cast(gun, character, target, shotCount, true, isTimed) end
		-- One carried as a gun (the Harpoon Gun) kicks as a gun does; its caster draws everything that leaves it.
		if not GUN_HOLDS[gun.Hold] then
			local kickDeg, poseKick = kickOf(gun)
			-- No kick of its own (viewMotion): a raise cut short.
			ViewmodelController.Kick(poseKick)
			local impulse = (Tune.KICK_PEAK_BASE + Tune.KICK_PEAK_PER_DEG * kickDeg) / RECOIL_PEAK_PER_IMPULSE
			CameraController.SetRecoilSpring(Tune.RECOIL_FREQUENCY, Tune.RECOIL_DAMPING, Tune.RECOIL_ROLL)
			CameraController.AddRecoil(impulse, impulse * Tune.KICK_SIDE_SHARE * random:NextNumber(-1, 1))
			return
		end
	else
		local muzzle = pairMuzzle(gun, character, shotCount) or ViewmodelController.GetMuzzle() or getMuzzle(tool)
		local from = if muzzle then muzzle.WorldPosition else head
		debug.profilebegin("Weapon.drawShot")
		drawShot(gun, character, from, head, target, shotCount, isClose, isFocused, muzzle)
		debug.profileend()
		debug.profilebegin("Weapon.muzzle")
		if muzzle then
			muzzleFlash(gun, muzzle, isClose)
			WeaponController.OnFlash(character, muzzle)
		end
		debug.profileend()
	end
	-- A beam lighting punches the view as a heavy shot does; its ticks after are a stream's rumble.
	if gun.IsBeam and not wasBeaming and laserFx.IsOn(character) then
		punchView(Tune.BEAM_FOV_PUNCH, isFocused, now)
		-- Never in first person, where the eye is the gun (shakeView).
		if not isClose then CameraController.Shake(Tune.BEAM_LIGHT_SHAKE, SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS) end
	end

	local kickDeg, poseKick = kickOf(gun)
	local impulse = (Tune.KICK_PEAK_BASE + Tune.KICK_PEAK_PER_DEG * kickDeg) / RECOIL_PEAK_PER_IMPULSE
	CameraController.SetRecoilSpring(Tune.RECOIL_FREQUENCY, Tune.RECOIL_DAMPING, Tune.RECOIL_ROLL)
	CameraController.AddRecoil(impulse, impulse * Tune.KICK_SIDE_SHARE * random:NextNumber(-1, 1))
	shakeView(gun, kickDeg, isClose, isFocused, now)
	local isStream = gun.FireInterval < Tune.SHAKE_SECONDS
	-- A beam's ticks are no shots of their own: it rumbles.
	if isClose and not gun.IsBeam then viewPunch.Shot(kickDeg, isStream, isFocused) end
	if not isStream then punchView(kickDeg, isFocused, now) end

	BodyPoseController.Kick(selfCharacter, poseKick)
	ViewmodelController.Kick(poseKick)
	gunAction.Kick(tool)
	gunSpin.Kick(tool)
	local kick = WeaponController.ShotKicks[gun.Hold]
	if kick then kick(gun, character, shotCount, target) end
end

-- One lag a frame toward nothing, on its critically damped spring at `rate` (stepFocus's exact step).
local function settleLag(lag: TAimLag, rate: number, dt: number)
	local decay = math.exp(-rate * dt)
	local wayCarry = lag.WayVelocity + rate * lag.Way
	lag.Way = (lag.Way + wayCarry * dt) * decay
	lag.WayVelocity = (lag.WayVelocity - rate * wayCarry * dt) * decay
	local logCarry = lag.LogVelocity + rate * lag.Log
	lag.Log = (lag.Log + logCarry * dt) * decay
	lag.LogVelocity = (lag.LogVelocity - rate * logCarry * dt) * decay
	if lag.Way.Magnitude < Tune.AIM_SETTLE and lag.WayVelocity.Magnitude < Tune.AIM_SETTLE then
		lag.Way, lag.WayVelocity = Vector3.zero, Vector3.zero
	end
	if math.abs(lag.Log) < Tune.AIM_SETTLE and math.abs(lag.LogVelocity) < Tune.AIM_SETTLE then
		lag.Log, lag.LogVelocity = 0, 0
	end
end

-- The aim `way` (a unit from `head`) at e^`logDistance`, `lag` behind.
local function lagged(head: Vector3, way: Vector3, logDistance: number, lag: TAimLag): Vector3
	local lagging = way + lag.Way
	if lagging.Magnitude < 1e-3 then lagging = way end
	return head + lagging.Unit * math.exp(logDistance + lag.Log)
end

local function clearLag(lag: TAimLag)
	lag.Way, lag.WayVelocity = Vector3.zero, Vector3.zero
	lag.Log, lag.LogVelocity = 0, 0
end

-- This frame's aim `aimPoint` as shots take it and as the gun follows it: a jump the aim assist makes (assistedEntity
-- changing: a body picked, swapped or let go) is taken up as a lag that each closes on its own spring, so a body the
-- assist picks is swept onto rather than snapped to. The crosshair's own motion, a swing across bodies included,
-- passes straight through: the gun points where the player points. Returns where shots go, then the pose.
local function stepAim(head: Vector3, aimPoint: Vector3, dt: number): (Vector3, Vector3)
	local toAim = aimPoint - head
	local distance = toAim.Magnitude
	if distance < 1e-3 then return aimPoint, aimPoint end
	local way = toAim / distance
	local logDistance = math.log(distance)

	-- The crosshair landing on a body is its own motion, even off an assist's pick: in a crowd it goes body, gap,
	-- body every few frames, and each taken as a jump dragged the aim back onto the body behind all swing long (a
	-- flick shot 28 degrees behind). On a body, shots go there now; the pose settles only what it already owed.
	-- An aim magnet taking the aim or letting it go is a jump the crosshair did not make, but its shots go now (a sweep
	-- would spend them on the way, off it): only the gun swings over.
	local isJump = hasLastAim and assistedEntity ~= lastAimSource
	local jumpWay, jumpLog = lastAimWay - way, lastAimLog - logDistance
	if WeaponController.IsOnEnemy then
		clearLag(sweepLag)
		if isJump and (magnet.IsAimed or magnet.WasAimed) then
			poseLag.Way += jumpWay
			poseLag.Log += jumpLog
		end
	elseif isJump then
		sweepLag.Way += jumpWay
		sweepLag.Log += jumpLog
		poseLag.Way += jumpWay
		poseLag.Log += jumpLog
	end
	magnet.WasAimed = magnet.IsAimed
	hasLastAim = true
	lastAimWay, lastAimLog, lastAimSource = way, logDistance, assistedEntity

	settleLag(sweepLag, Tune.SWEEP_RATE, dt)
	settleLag(poseLag, Tune.POSE_RATE, dt)
	return lagged(head, way, logDistance, sweepLag), lagged(head, way, logDistance, poseLag)
end

-- Whether shots are still sweeping onto a jump of the aim.
local function isSweeping(): boolean
	return sweepLag.Way ~= Vector3.zero or sweepLag.Log ~= 0
end

-- A shot that charges (TGun.Charge) begins: drawn at the muzzle as it is drawn (first person's copy or the tool), and
-- told for everybody else's picture.
local function beginCharge(gun: TData.TGun, character: Model, tool: Tool, seconds: number, now: number)
	chargeStartedAt = now
	chargeOwner = character
	ClientNetworkWeapons.Charge.Fire(true)
	if not freezeFx.IsFreeze(gun) then return end
	freezeFx.Charge(character, function(): (Attachment?, boolean)
		local isClose = ViewmodelController.IsActive
		return ViewmodelController.GetMuzzle() or getMuzzle(tool), isClose
	end, seconds)
end

-- The charging shot given up (the trigger let go, the gun gone, the body down): it fizzles.
local function cancelCharge()
	if not chargeStartedAt then return end
	chargeStartedAt = nil
	ClientNetworkWeapons.Charge.Fire(false)
	local owner = chargeOwner
	chargeOwner = nil
	if owner then freezeFx.Fizzle(owner) end
end

-- Gone unarmed or into a scene: the next aim starts where it is, with nothing to sweep from.
local function clearAim()
	hasLastAim = false
	lastAimSource = nil
	magnet.IsAimed, magnet.WasAimed = false, false
	clearLag(sweepLag)
	clearLag(poseLag)
	sweptPoint, posePoint = nil, nil
end

-- Holding a gun, the body faces the aim, so walking any way is a strafe or a backpedal (BodyPoseController turns the
-- legs and leans) rather than the body swinging round to each key. With the cursor locked CameraController already
-- faces it; free, this turns it, eased so a cursor flicked across the screen swings the body rather than snapping it.
local function faceAim(root: BasePart, humanoid: Humanoid, target: Vector3, dt: number)
	if CameraController.IsFacingAim then
		isFacingAim = false
		return
	end

	if humanoid.AutoRotate then humanoid.AutoRotate = false end
	isFacingAim = true
	local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	if flat.Magnitude < Tune.TURN_MIN_DISTANCE then return end

	local look = root.CFrame.LookVector
	local current = math.atan2(-look.X, -look.Z)
	local delta = (math.atan2(-flat.X, -flat.Z) - current + math.pi) % (2 * math.pi) - math.pi
	local maxStep = Tune.TURN_MAX_SPEED * dt
	local turn = math.clamp(delta * (1 - math.exp(-Tune.TURN_RATE * dt)), -maxStep, maxStep)
	root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, current + turn, 0)
end

-- Unarmed, the body goes back to facing where it walks.
local function releaseFacing(humanoid: Humanoid?)
	if not isFacingAim then return end
	isFacingAim = false
	if humanoid and not CameraController.IsFacingAim then humanoid.AutoRotate = true end
end

local function shakeForBlast(at: Vector3, radius: number)
	local distance = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - distance / (radius * Tune.BLAST_SHAKE_REACH)
	if share <= 0 then return end

	local shake = Tune.BLAST_SHAKE * share * share
	if ViewmodelController.IsActive then
		shake *= Tune.BLAST_SHAKE_CLOSE
	end
	CameraController.Shake(shake, BLAST_SHAKE_ROUGHNESS, Tune.BLAST_SHAKE_SECONDS)
end

-- A thunder strike landing (lightningFx.OnStrike): the view shaken by how near it is, its sound where it lands.
local function strikeLanded(at: Vector3, radius: number, sound: string?)
	shakeForBlast(at, radius)
	if sound then SoundsCore.PlayWorldNamed(SOUND_GROUP, sound, at) end
end

-- A chain's jump drawn (lightningFx.OnHop): pooled as a shot is, four in 0.2 s every cast.
local function chainHopped(at: Vector3, sound: string?)
	playPooled(sceneSoundPools, sound, at)
end

local function stepEffects(now: number)
	tracers.Step()
	gunFx.Step()
	boltFx.Step()
	flareFx.Step(TimeCore.EnemyClock)
	freezeFx.Step(TimeCore.EnemyClock)
	freezeSounds.Step(now)
	lightningFx.Step()
	laserFx.Step()
	gunAction.Step(now)
	harpoonAction.Step(now)
	sharkAction.Step(now)
	frogAction.Step(now)
	for model in focusedOthers do
		local tool = model:FindFirstChildOfClass("Tool")
		if tool then gunSpin.Drive(tool) end
	end
	gunSpin.Step(now)
	for light, offAt in flashOffAt do
		if now < offAt then continue end
		light.Enabled = false
		flashOffAt[light] = nil
	end

	for index = #pendingSounds, 1, -1 do
		local pending = pendingSounds[index]
		if now < pending.At then continue end
		playSound(pending.Node, pending.Position, pending.IsOwn)
		pendingSounds[index] = pendingSounds[#pendingSounds]
		pendingSounds[#pendingSounds] = nil
	end

	for shooter, pending in pendingReleases do
		if now < pending.At then continue end
		playSound(pending.Node, pending.Position, pending.IsOwn)
		pendingReleases[shooter] = nil
	end
end

-- Focus comes on while the aim is held with a gun in living hands, the view in first person or on the shoulder lock and
-- the mouse the game's, and lets go otherwise. Held, it keeps a gun's barrels turning.
local function stepFocus(isArmed: boolean, tool: Tool?, dt: number)
	local isHeld = isArmed
		and isFocusDown
		and (ViewmodelController.IsActive or CameraController.IsShoulderLocked())
		and not CameraController.IsMouseFreed()
	if isHeld ~= isFocusSent then
		isFocusSent = isHeld
		ClientNetworkWeapons.Focus.Fire(isHeld)
	end
	if isHeld and tool then gunSpin.Drive(tool) end
	local gun = WeaponController.Gun
	local isSighted = ViewmodelController.IsSighted()
	local zoom = if isSighted then Tune.FOCUS_FOV_SIGHTED else Tune.FOCUS_FOV
	focusZoom += (zoom - focusZoom) * (1 - math.exp(-Tune.FOCUS_FOV_RATE * dt))
	local focus = WeaponController.Focus
	local goal = if isHeld then 1 else 0
	if focus == goal and focusVelocity == 0 then return end

	-- The spring's exact step (stable at any frame time): offset and speed decay together at `rate`.
	local rate = if not isHeld
		then Tune.FOCUS_OUT_RATE
		elseif gun and gun.Hold == "Heavy" then Tune.FOCUS_IN_RATE_HEAVY
		elseif isSighted then Tune.FOCUS_IN_RATE_SIGHTED
		else Tune.FOCUS_IN_RATE
	local offset = focus - goal
	local carry = focusVelocity + rate * offset
	local decay = math.exp(-rate * dt)
	offset = (offset + carry * dt) * decay
	focusVelocity = (focusVelocity - rate * carry * dt) * decay
	focus = goal + offset
	if math.abs(offset) < Tune.FOCUS_SETTLE and math.abs(focusVelocity) < Tune.FOCUS_SETTLE then
		focus, focusVelocity = goal, 0
	elseif focus < 0 or focus > 1 then
		-- A gun swapped mid-way changes the rate under a speed the new one cannot hold, which carries past the end.
		focus, focusVelocity = math.clamp(focus, 0, 1), 0
	end

	WeaponController.Focus = focus
	ViewmodelController.Focus = focus
end

-- A pair's wind up: when its trigger was last down with a shot to come, and when its first round may leave.
local windFrom, windAt = -math.huge, 0
-- Barrels let go of for less than this are still turning.
local WIND_KEEP = 0.35

local function step(dt: number)
	local now = os.clock()
	debug.profilebegin("Weapon.effects")
	stepEffects(now)
	debug.profileend()

	local gun = WeaponController.Gun
	local character = selfCharacter
	local tool = if character then character:FindFirstChildOfClass("Tool") else nil
	local root, humanoid = selfRoot, selfHumanoid
	local isArmed = gun ~= nil and tool ~= nil and root ~= nil and humanoid ~= nil and humanoid.Health > 0
	BodyPoseController.IsFirstPerson = ViewmodelController.IsActive
	WeaponController.IsArmed = isArmed
	CameraController.IsArmed = isArmed
	stepFocus(isArmed, tool, dt)
	local isStaff = isArmed and (gun :: TData.TGun).Hold == "Staff"
	if isStaff and tool ~= staffTool then
		staffTool = tool
		staffTip = getMuzzle(tool :: Tool)
	end
	lightningFx.Hold(if isStaff then ViewmodelController.GetMuzzle() or staffTip else nil)
	if not isArmed then
		WeaponController.IsOnEnemy = false
		WeaponController.AimOnBody = nil
		frameAim, frameHead = nil, nil
		WeaponController.AutoTarget = nil
		BodyPoseController.Target = nil
		ViewmodelController.Target = nil
		heldEntity = nil
		assistedEntity = nil
		aimBody = 0
		clearAim()
		cancelCharge()
		releaseFacing(humanoid)
		return
	end

	local head = (root :: BasePart).Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
	-- A cutscene's camera is no aim: the gun points the way the body faces, and the body is left as the scene stood it. Nor
	-- is one its player turns round their own emote.
	if CameraController.IsScripted() or CameraController.IsFacingHeld then
		local ahead = head + (root :: BasePart).CFrame.LookVector * Vector3.new(1, 0, 1) * Tune.SCENE_AIM_DISTANCE
		BodyPoseController.Target = ahead
		ViewmodelController.Target = ahead
		WeaponController.AutoTarget = nil
		clearAim()
		return
	end

	local isAuto = WeaponController.IsAutoFire
	local camera, pointer = Workspace.CurrentCamera, CameraController.Pointer()
	local isHeld = isTriggerDown or WeaponController.IsTouchTriggerDown
	local isShotDue = (isHeld and not wasPressed) or ((isHeld or isAuto) and now >= nextShotAt - 2 * dt)
	local last = frameAim
	-- Every other frame, but for one a shot may leave on: that one's aim is its own.
	local keepsAim = last ~= nil and not aimWasKept and not isShotDue
	aimWasKept = keepsAim
	debug.profilebegin("Weapon.findAim")
	local aimPoint = if keepsAim
		then keptAim(camera, pointer, last :: Vector3)
		else findAim(camera, pointer, gun :: TData.TGun, head, isAuto)
	debug.profileend()
	frameAim, frameHead = aimPoint, head
	debug.profilebegin("Weapon.stepAim")
	local swept, pose = stepAim(head, aimPoint, dt)
	debug.profileend()
	sweptPoint, posePoint = swept, pose
	BodyPoseController.Target = pose
	ViewmodelController.Target = pose
	if not WeaponController.IsMounted then faceAim(root :: BasePart, humanoid :: Humanoid, pose, dt) end
	if (gun :: TData.TGun).IsBeam then
		local isClose = ViewmodelController.IsActive
		local muzzle = ViewmodelController.GetMuzzle() or getMuzzle(tool :: Tool)
		laserFx.Aim(character :: Model, muzzle, head, swept, isClose, pose)
	end
	-- Auto-fire shoots only at a body: with none in sight it holds, rather than spending shots on the floor.
	local hasAutoTarget = isAuto and aimBody > 0
	WeaponController.AutoTarget = if hasAutoTarget then swept else nil

	local isPressed = isTriggerDown or WeaponController.IsTouchTriggerDown
	local isFresh = isPressed and not wasPressed
	wasPressed = isPressed
	local isFiring = isPressed or hasAutoTarget
	local spellReady = if (gun :: TData.TGun).Spell
		then WeaponController.SpellReady[(gun :: TData.TGun).Spell :: TData.TGunSpell]
		else nil
	local isReady = spellReady == nil or spellReady(gun :: TData.TGun)
	-- A shot that charges fires as its charge ends: begun once the trigger is held and the shot is that close to
	-- allowed (held, the shots stay FireInterval apart), given up if the trigger is let go first.
	local charge = (gun :: TData.TGun).Charge
	local mayFire = WeaponController.CanFire() and not WeaponController.IsMounted and not CameraController.IsPointing
	local canShoot = isFiring and isReady and mayFire
	-- Barrels that stood still are wound up before the first round (TGunPair.WindUp).
	local pair = (gun :: TData.TGun).Pair
	local windUp = if pair then pair.WindUp else nil
	if windUp and canShoot then
		if now - windFrom > WIND_KEEP and now - WeaponController.FiredAt > WIND_KEEP then windAt = now + windUp end
		windFrom = now
		canShoot = now >= windAt
	end
	if charge then
		if not canShoot then
			cancelCharge()
		elseif not chargeStartedAt and now >= nextShotAt - charge then
			beginCharge(gun :: TData.TGun, character :: Model, tool :: Tool, charge, now)
		end
	end
	local isCharged = not charge or (chargeStartedAt ~= nil and now >= chargeStartedAt + charge)
	-- A timed press (the Boulder's): the first press that goes down while the rock forms is judged; inside the window it
	-- throws now. The server judges it again from its own clock.
	-- A timed press (the Boulder's): the first press that goes down while the rock forms is judged; inside the window
	-- the rock finishes and is thrown SNAP_SECONDS later, whatever the trigger does meanwhile. The server judges it again
	-- from its own clock.
	local press = WeaponController.Press
	local isBoulder = (gun :: TData.TGun).Spell == "Boulder"
	if isBoulder and isFresh and canShoot and shotCount > 0 and not press.IsSpent and now < nextShotAt then
		local verdict = BoulderCore.Judge(now - press.ShotAt, press.Interval, 0, 0)
		press.IsSpent = true
		press.IsCracked = verdict == "Early"
		if verdict == "Timed" then press.ThrowAt = now + BoulderCore.Tune.SNAP_SECONDS end
		local onPress = WeaponController.OnPress
		if onPress then onPress(verdict) end
	end
	local isTimed = isBoulder and press.ThrowAt > 0 and now >= press.ThrowAt
	local canThrow = isTimed and isReady and mayFire
	if (canShoot or canThrow) and isCharged and (now >= nextShotAt or canThrow) then
		chargeStartedAt = nil
		chargeOwner = nil
		local interval = (gun :: TData.TGun).FireInterval / (1 + WeaponController.GetFireRateBonus())
		if (gun :: TData.TGun).Spell == "Drum" then
			interval *= DrumCore.Waits(shotCount + 1, wornEquipment.Shape(gun :: TData.TGun, LocalPlayer))
		end
		nextShotAt = now + interval
		press.ShotAt, press.Interval, press.IsSpent, press.IsCracked, press.ThrowAt = now, interval, false, false, 0
		-- A spell goes where it was aimed (or past a body already taken): no bullet to line up through the crowd.
		-- A lob comes down on the aim itself: lined up, its arc would land behind the body aimed at. Mid sweep a shot
		-- goes where the sweep is: lined up, it would go into the body it is sweeping onto before it gets there.
		-- A shot that bursts where it lands goes where its burst does most (AreaAimCore), its radius as its holder's
		-- passives grow it.
		local shaped = wornEquipment.Shape(gun :: TData.TGun, LocalPlayer)
		local splash = shaped.SplashRadius
		local ownAim = if shaped.Spell then WeaponController.SpellAims[shaped.Spell] else nil
		local bursts = splash ~= nil and shaped.Spell ~= "Beat" and shaped.Spell ~= "Eye" and not ownAim
		-- Into an aim magnet a shot goes whole: lined up or sent where its burst does most, it went into the crowd.
		local isMagnet = magnet.IsAimed
		debug.profilebegin("Weapon.pickPoint")
		local area = if bursts and not isMagnet
			then areaPoint(
				head,
				aimPoint,
				splash :: number,
				shaped.Range,
				-- A shark and a giant's hand come up on their spot from under the floor, a toad comes down on it from
				-- above: nothing in their way stops them.
				shaped.Lob == nil and shaped.Spell ~= "Shark" and shaped.Spell ~= "Frog" and shaped.Spell ~= "Hands",
				if shaped.Lob then shaped else nil
			)
			elseif ownAim and not isMagnet then ownAim(
				shaped,
				head,
				WeaponController.AimOnBody or aimPoint,
				if WeaponController.IsOnEnemy then heldEntity else nil
			)
			else nil
		local shotPoint = if area
			then area
			elseif (gun :: TData.TGun).Spell == "Eye" then spellPoint(head, swept, now, shaped)
			elseif (gun :: TData.TGun).Spell then swept
			elseif isMagnet then aimPoint
			elseif (gun :: TData.TGun).Lob then swept
			elseif isSweeping() then swept
			else lineUp(gun :: TData.TGun, head, aimPoint)
		-- A giant's hand is never sent where it would leave a body standing at its holder's feet before them.
		if shaped.Spell == "Hands" and not isMagnet then
			local count = shotCount + 1 - WeaponController.SpellDrift
			shotPoint = GiantHandsCore.AimAt(shaped, count, head, aimPoint, shotPoint, bodies, aimedForHands())
		end
		local pairAim = WeaponController.PairAim
		if pairAim and shaped.Pair and not isMagnet then
			shotPoint = pairAim(
				character :: Model,
				shaped,
				shotCount + 1,
				head,
				shotPoint,
				if shaped.Pair.IsSplit then findSecond(head) else nil,
				aimBody > 0 and isBossBody(aimBody)
			)
		end
		debug.profileend()
		debug.profilebegin("Weapon.shoot")
		shoot(gun :: TData.TGun, character :: Model, tool :: Tool, head, shotPoint, isTimed)
		debug.profileend()
	end
end

-- A step up the ladder is stamped for WeaponRunController to celebrate. Any other change of gun is a swap, hoisted
-- into the hands; a revive hands back the same gun, which is no swap. One on loan (lentGuns) is a swap too, on the step the
-- player already had; a step climbed under it is told of with the loan still the gun, whose shots go on being counted.
ServerNetworkWeapons.Equipped.On(function(gunId: number, ladderStep: number)
	local previous = WeaponController.Gun
	if previous and previous.Id == gunId and lentGuns.BoostOf(LocalPlayer, gunId) then
		if ladderStep > WeaponController.Step then WeaponController.UpgradedAt = os.clock() end
		WeaponController.Step = ladderStep
		return
	end
	-- From nothing in hand (gun 0, step 0), the first gun bought is a step up too.
	local isUpgrade = (WeaponController.Step > 0 or WeaponController.IsUnarmed) and ladderStep > WeaponController.Step
	WeaponController.Gun = GUNS[gunId]
	WeaponController.Step = ladderStep
	WeaponController.IsUnarmed = ladderStep == 0 and gunId == 0
	shotCount = 0
	nextShotAt = 0
	local press = WeaponController.Press
	press.ShotAt, press.Interval, press.IsSpent, press.IsCracked, press.ThrowAt = 0, 0, false, false, 0
	cancelCharge()
	if isUpgrade then
		WeaponController.UpgradedAt = os.clock()
		return
	end
	if not previous or previous == WeaponController.Gun then return end

	BodyPoseController.Kick(selfCharacter, Tune.SWAP_POSE_KICK)
	CameraController.SetRecoilSpring(Tune.SWAP_RECOIL_FREQUENCY, Tune.SWAP_RECOIL_DAMPING, Tune.RECOIL_ROLL)
	CameraController.AddRecoil(SWAP_KICK_IMPULSE, 0)
end)

ServerNetworkWeapons.Shot.On(function(characterId: number, target: Vector3, seed: number, isFocused: boolean)
	local entity = CharacterCore.GetCharacterByInstanceId(characterId)
	local model = if entity then World:get(entity, Components.Model) else nil
	local tool = if model then model:FindFirstChildOfClass("Tool") else nil
	local held = if tool then GunsCore.FromToolName(tool.Name) else nil
	-- As its shooter holds it, their worn pieces laid on (PassivesCore.Shape), as the server dealt it.
	local gun = if held and model then wornEquipment.Shape(held, Players:GetPlayerFromCharacter(model)) else held
	local spell = if gun then gun.Spell else nil
	if gun and spell then
		local root = if entity then World:get(entity, Components.HumanoidRootPart) else nil
		if root and spell == "Eye" then
			noteEye(root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT, target, seed, os.clock(), gun)
		end
		local cast = WeaponController.SpellCasters[spell :: TData.TGunSpell]
		-- A spell's shot has no focus: the flag is the server's word on a Boulder's timed press.
		if cast and model and model ~= LocalPlayer.Character then cast(gun, model, target, seed, false, isFocused) end
		-- One carried as a gun (the Harpoon Gun) kicks its holder as a gun does.
		if GUN_HOLDS[gun.Hold] and model and tool and model ~= LocalPlayer.Character then
			local _, poseKick = kickOf(gun)
			BodyPoseController.Kick(model, poseKick)
			gunSpin.Kick(tool :: Tool)
		end
		return
	end
	local muzzle = if gun and model and tool then pairMuzzle(gun, model, seed) or getMuzzle(tool) else nil
	local root = if entity then World:get(entity, Components.HumanoidRootPart) else nil
	if not gun or not muzzle or not root or model == LocalPlayer.Character then return end

	local eye = root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
	drawShot(gun, model :: Model, muzzle.WorldPosition, eye, target, seed, false, isFocused, muzzle)
	muzzleFlash(gun, muzzle, false)
	local _, poseKick = kickOf(gun)
	BodyPoseController.Kick(model, poseKick)
	gunAction.Kick(tool :: Tool)
	gunSpin.Kick(tool :: Tool)
	local kick = WeaponController.ShotKicks[gun.Hold]
	if kick then kick(gun, model :: Model, seed, target) end
end)

-- A bolt's jumps: the body it stopped in, then each it jumps to (the server's order and beats). The arcs stop at the
-- first body this client does not hold.
ServerNetworkWeapons.Chained.On(function(characterId: number, ids: { number })
	local characterEntity = CharacterCore.GetCharacterByInstanceId(characterId)
	local model = if characterEntity then World:get(characterEntity, Components.Model) else nil
	local tool = if model then model:FindFirstChildOfClass("Tool") else nil
	local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
	local chain = if gun then gun.Chain else nil
	local points = table.create(#ids)
	for index, id in ids do
		local entity = EnemyWorldRef:Search(id)
		if not entity then break end
		points[index] = bodyPoint(entity)
	end
	lightningFx.Chain(points, GunsCore.Tune.CHAIN_HOP_SECONDS, if chain then chain.Sound else nil)
end)

-- Another character's shot charging, or given up: drawn at its gun's muzzle until its shot (Weapons.Shot) ends it.
ServerNetworkWeapons.Charging.On(function(characterId: number, isCharging: boolean)
	local entity = CharacterCore.GetCharacterByInstanceId(characterId)
	local model = if entity then World:get(entity, Components.Model) else nil
	if not model then return end
	if not isCharging then
		freezeFx.Fizzle(model)
		return
	end
	local tool = model:FindFirstChildOfClass("Tool")
	local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
	if not tool or not gun or not gun.Charge or not freezeFx.IsFreeze(gun) then return end
	local held = tool
	freezeFx.Charge(model, function(): (Attachment?, boolean)
		return getMuzzle(held), false
	end, gun.Charge)
end)

ServerNetworkWeapons.Focused.On(function(characterId: number, isFocused: boolean)
	local entity = CharacterCore.GetCharacterByInstanceId(characterId)
	local model = if entity then World:get(entity, Components.Model) else nil
	if not model then return end
	focusedOthers[model] = if isFocused then true else nil
end)

WeaponController.OnSelfCharacterAdded = function(character)
	selfCharacter = character
	selfRoot = character.HumanoidRootPart
	selfHumanoid = character.Humanoid
	isFacingAim = false
end :: TCharacterEvents.OnCharacterAdded

WeaponController.OnSelfCharacterRemoving = function()
	isFacingAim = false
	selfCharacter = nil
	selfRoot = nil
	selfHumanoid = nil
	isTriggerDown = false
	isFocusDown = false
	-- The server forgets the hold with the character too.
	isFocusSent = false
end :: TCharacterEvents.OnCharacterRemoving

WeaponController.OnCharacterRemoving = function(character)
	focusedOthers[character] = nil
end :: TCharacterEvents.OnCharacterRemoving

WeaponController.OnStart = function()
	-- The loadout is this game's, not Roblox's backpack bar.
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false)
	tracers.Init(Workspace:WaitForChild("Temporal"))
	gunFx.OnBlast = shakeForBlast
	boltFx.OnBlow = shakeForBlast
	boltFx.OnStick = crossbowSounds.Stick
	boltFx.OnTick = crossbowSounds.Tick
	boltFx.OnGather = crossbowSounds.Gather
	boltFx.OnBlowDue = crossbowSounds.Blow
	boltFx.BlowLeads = crossbowSounds.Tune.BLOW_LEADS
	flareFx.OnLaunch = flareSounds.Launch
	flareFx.OnLand = flareSounds.Land
	flareFx.OnLit = flareSounds.Lit
	flareFx.OnOut = flareSounds.Out
	flareFx.OnRelease = flareSounds.Release
	flareFx.OnRest = flareSounds.Rest
	flareFx.OnCaseLand = flareSounds.CaseLand
	flareFx.OnLeap = flareSounds.Leap
	flareFx.OnIgnite = flareSounds.Ignite
	flareFx.OnStep = flareSounds.Step
	freezeFx.OnCharge = freezeSounds.Charge
	freezeFx.OnChargeEnd = freezeSounds.ChargeEnd
	freezeFx.OnFizzle = freezeSounds.Fizzle
	freezeFx.OnFreeze = freezeSounds.Freeze
	freezeFx.OnThaw = freezeSounds.Thaw
	freezeFx.OnShatter = freezeSounds.Shatter
	freezeFx.OnShard = freezeSounds.Shard
	lightningFx.OnStrike = strikeLanded
	lightningFx.OnHop = chainHopped

	KeybindsController.Bind(EKeybinds.Fire, function(isDown: boolean)
		isTriggerDown = isDown
	end)
	KeybindsController.Bind(EKeybinds.Aim, function(isDown: boolean)
		isFocusDown = isDown
	end)

	-- After CameraController's PreRender, so the aim is the view as shown.
	RunService.PreRender:Connect(frameLabel("WeaponController", step))
end

return Ignis.Register(WeaponController)
