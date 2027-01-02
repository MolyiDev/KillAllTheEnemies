-- Draws the crowd: a row for each enemy this client has been shown (AOIService), a rig when it can afford one, moved
-- toward the latest packet every frame.
--
-- NEVER ASK A RIG WHERE IT IS: it stays anchored and Root.Transform carries the world CFrame (TData.TEnemyModel), so
-- every positional question goes through EnemiesCore's hash.
--
-- EACH RIG IS ANCHORED AT A HOME FAR FROM THE OTHER HOMES (homeRig): skinned meshes anchored near each other are one
-- FastCluster, and any change to one (a parent, a destroy, an arrival's Transparency) rebuilt all 255 at once, 7-9 ms
-- each, many times a second in a fight (performance/ingame-2026-12-12). Apart, a change rebuilds its home's rigs only.
-- So every Root.Transform written adds the rig's shift (shiftOf) and every one read takes it off.
--
-- A HIT-FLASH HIGHLIGHT IS BOUND INTO A RIG, cloned with it and never re-aimed: re-aiming one costs +16 ms
-- (performance/13, 14). The engine draws 255 Highlights and up to EnemiesCore.MAX_ALIVE bodies stand, so only the
-- bodies nearest the camera wear a rig with one; the rest wear a plain rig of their type, and a body crossing the line
-- takes the other kind of rig by its Root alone, which rebuilds nothing (Swap; performance/crowd-740-2026-12-18). A rig
-- done with its body is PARKED for the next of its type (Root far away, still in the folder), never destroyed while it
-- can be reused: destroying one from a crowd rebuilt the crowd's FastCluster (~4.6 ms) and parenting a new one 3-4
-- times, where parking and taking one back rebuilt nothing (VFX.md 76). A parked rig keeps its Highlight, so it holds
-- one of the 255 slots and is the first to give way. Reserves hold clones that were never parented, whose Highlights
-- take no slot.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local EquipmentTricksController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentTricksController)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local MatchController = require(script.Parent.MatchController)
local TelegraphController = require(script.Parent.TelegraphController)
local Bodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController.Bodies)
local EnemyImpacts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.enemyImpacts)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local InertialBlend = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.inertialBlend)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local domeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.domeFx)
local launches = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.launches)
local sinks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.sinks)
local freezeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.freezeFx)
local swallows = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.swallows)
local flaskFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.flaskFx)
local Ragdoll = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.ragdoll)
local mummyFx = require(script.Parent.Parent.Utils.mummyFx)
local mummyMoves = require(script.Parent.Parent.Utils.mummyMoves)
local spiderLegs = require(script.Parent.Parent.Utils.spiderLegs)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EnemyPacker = require(ReplicatedStorage.Shared.Packers.EnemyPacker)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local WorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.WorldRef)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkEnemies = Network.Server.Enemies

local EnemiesFolder = Workspace:WaitForChild("Enemies")
local ENEMIES = DataCore.Enemies.ById

local RiggedQuery = EnemyWorld:query(Components.CFrame, Components.Bone, Components.InstanceId, Components.Data)
	:cached()
-- Every body with a model, for reaching its clips (modelTracks).
local ModelQuery = EnemyWorld:query(Components.InstanceId, Components.Model):cached()

local rad = math.rad
local random = math.random

local FAR_AWAY_CFRAME = CFrame.new(2 ^ 24, 2 ^ 24, 2 ^ 24)
local FAR_AWAY_X = FAR_AWAY_CFRAME.Position.X
local V3_YAXIS = Vector3.yAxis
local TAU = 2 * math.pi
-- Past this the body snaps instead of gliding there (a first sighting after a long park, a fall).
local SNAP_DISTANCE_SQ = 25 * 25
-- No packet for this long (EnemyClock): the server's cull dropped it, so park it rather than freeze it in place.
local STALE_TIME = 1

local Tune = table.freeze({
	-- Bodies kept ready per type, for the first moments of a round. Spawns pour at RoundCore.SPAWNS_PER_SECOND (20,
	-- times the squad's scale: 80 for four); past the reserve a body is cloned for (MAX_CLONES_PER_FRAME).
	RESERVE_TARGET = 16,
	-- Clone() calls a frame, whatever for (~0.8 ms each on an R6 zombie rig).
	MAX_CLONES_PER_FRAME = 5,
	-- How much of that the reserve refill may take: it is work ahead of a round, never urgent.
	MAX_RESERVE_CLONES_PER_FRAME = 2,
	-- With bodies about, the refill clones one at a time and rests this many times what the clone took: about 1.6% of the
	-- frame whatever the device (2 a frame were 4 to 5 ms of every fight's on a phone, 2026-12-25).
	RESERVE_REST = 60,
	-- Bodies handed a rig a frame. One off the reserve is a parent and two loaded tracks, so this rarely binds.
	MAX_RIGS_PER_FRAME = 8,
	-- Rigs destroyed a frame: past it one waits its turn far away (destroyRig).
	MAX_DESTROYED_PER_FRAME = 6,
	-- Bodies ragdolling or sinking at once. Past it a kill vanishes on the spot.
	MAX_CORPSES = 40,
	-- Rigs kept parked for reuse, at most, of each type.
	PARKED_PER_TYPE = 40,
	-- Homes (homeRig): a HOME_ROW x HOME_ROW grid HOME_SPACING studs apart round the origin, which it leaves to the
	-- bosses. Rigs under 256 studs apart still shared a cluster; 1024 apart never did. A home holds RIGS_PER_HOME:
	-- one rig a home made every rig a cluster of its own, and the engine's per-cluster work (light tiles, placing)
	-- cost 0.3 ms a frame more than 16 a home, whose rebuilds cost ~0.9 ms (performance/ingame-2026-12-12).
	HOME_ROW = 12,
	HOME_SPACING = 1024,
	RIGS_PER_HOME = 16,
	-- Only the bodies nearest the camera wear a rig with a Highlight (Swap): those in a radius rescaled to the slots
	-- left free (every parented Highlight counts, a corpse's and a parked rig's too) less HIGHLIGHT_MARGIN, sorted one
	-- frame in SWAP_STRIDE and swapped a few a frame. A parked rig with one holds a slot, so few are kept.
	HIGHLIGHT_MARGIN = 12,
	SWAP_STRIDE = 4,
	MAX_SWAPS_PER_FRAME = 4,
	-- And as many more coming into view, before their clips start: a body playing its clips keeps the rig it has.
	MAX_SHOWN_SWAPS_PER_FRAME = 4,
	-- Slots left open for those: past them the bodies off the screen, which else keep their Highlight, give it up.
	SHOWN_SPARE = 30,
	-- Bodies asked a frame, swapped or not (one busy keeps its rig): a queue of busy ones is never walked whole.
	MAX_SWAP_TRIES_PER_FRAME = 16,
	-- The radius never regrows from under this: squeezed to nothing by a full budget, it is back in a second or two.
	MIN_FLASH_RADIUS = 20,
	-- Below High a Highlight is worn only this near the camera (Low, Medium): swapping the bodies further off as the player
	-- moves was 4 to 5 ms of a phone's frame, for a flash hardly seen there (the user, 2026-12-31).
	FLASH_REACH = table.freeze({ 40, 60 }),
	-- 12 a type held 131 slots idle in a crowd of a dozen types, leaving the living 100 (Studio, 2026-12-20).
	PARKED_FLASH_PER_TYPE = 4,
	-- The killing blow's shove, studs/s at the shoulders; the whole body gets BASE_SHARE of it. Spread is the
	-- random turn off straight-away-from-the-killer, so a crowd killed together does not fall in one direction.
	KNOCK_SPEED = 12,
	KNOCK_BASE_SHARE = 0.2,
	KNOCK_SPREAD_DEG = 25,
	-- A body a blast killed (Utils/blasts) is thrown out of it and up instead, studs/s at its middle, and tumbles by
	-- BLAST_TIP more at the shoulders; as hard as BLAST_LEAST of that at the blast's edge.
	BLAST_OUT = 26,
	BLAST_UP = 38,
	BLAST_TIP = 16,
	BLAST_LEAST = 0.45,
	-- A body the Spatula batted tumbles by this share of its flight's speed more at the shoulders.
	BAT_TIP = 0.3,
	-- Under Workspace.Gravity a 5-stud body is down in a fifth of a second, too quick to read as a fall; at 0.6 it
	-- lands in 0.3-0.45 s (tools/lune/ragdoll.luau).
	RAGDOLL_GRAVITY_SCALE = 0.6,
	-- Lying still before it sinks, then how fast it goes under, and how far past its highest point.
	SINK_DELAY = 0.4,
	SINK_SPEED = 3,
	SINK_MARGIN = 0.3,
	-- A boss a mega dap throws out of the world (Tomb.Launch): its legs still going, this much faster than they ran.
	LAUNCH_CLIP_SPEED = 1.7,
	-- The floor under a falling body is re-measured each time it slides this far from where it was last measured.
	FLOOR_REPROBE_DISTANCE = 1.5,
	FLOOR_PROBE_UP = 4,
	FLOOR_PROBE_DOWN = 80,
	LOCOMOTION_FADE = 0.2,
	ATTACK_FADE = 0.1,
	-- A clip switch asked with a fade is cut and blended from the pose on screen over this long (inertialBlend); a
	-- boss is big and held in view, so its body settles over longer.
	BLEND = 0.2,
	BOSS_BLEND = 0.35,
	-- A move broken off (StopMoves) leaves the body wherever it was, up on its hind legs at the worst: it comes down out of
	-- it in the time its own clip takes to.
	BREAK_BLEND = 0.55,
	-- A spider's legs go from the IK to a move's clip, and back, over this long.
	LEG_HANDOVER = 0.25,
	-- A body climbing out of the floor (TEnemy.RiseSeconds) that does not play its Spawn clip (it is past the animated
	-- radius, or its clip is still loading) starts this many of its own heights under it and is out by this share of
	-- its rise, eased out: fastest while still under. One that plays it is climbed out by the clip alone (Tomb.Sink;
	-- Mummy/rise_film.py).
	RISE_DEPTH = 1.1,
	RISE_OUT_SHARE = 0.45,
	-- A body going back under with no Burrow clip (Tomb.Burrow) is wholly under by this share of its BurrowSeconds,
	-- before the server brings it up elsewhere.
	BURROW_UNDER_SHARE = 0.8,
	-- A crowd leaving a scene's picture (HideCrowd): each is under in this share of its time, the first of them where it is told from, those LEAVES_REACH
	-- studs off and more the last.
	LEAVES_IN = 0.55,
	LEAVES_REACH = 110,
	-- A look's rig key is its type's id plus its index times this (ids go on the wire as a u16: rigKeyOf).
	LOOK_KEY_STEP = 65536,
	-- A body's idle and walk play this share faster or slower than their speed, its own (Loops.Of), so a crowd that
	-- started together drifts apart instead of moving as one.
	LOOP_SPEED_SPREAD = 0.08,
	CLIP_PACE_MOST = 2.3,
	-- An Embalmer's hands as it winds (its Wrap clip's), ahead of and over its feet: where its strips of linen start.
	WRAP_HANDS_AHEAD = 1.3,
	WRAP_HANDS_UP = 2.4,
	-- A guard's lid stands this far ahead of its chest: where a blow from in front glances off.
	GUARD_LID_AHEAD = 1.4,
	-- The hit flash: white, gone in this long.
	FLASH_TIME = 0.12,
	FLASH_COLOR = Color3.new(1, 1, 1),
	-- After a corpse's flash, its own Highlight comes over it in ash, to this transparency over this long, so in a crowd
	-- the dead read apart from the living at a glance. It is the first Highlight to give way when the budget is full.
	CORPSE_ASH_COLOR = Color3.fromRGB(38, 36, 42),
	-- How far from a body's feet its corpse is looked for, and the tallest that is taken (HoldCorpse).
	CORPSE_TAKE_REACH = 4.5,
	CORPSE_TAKE_TALLEST = 16,
	CORPSE_ASH_TRANSPARENCY = 0.35,
	CORPSE_ASH_SECONDS = 0.3,
	-- A body the Potion Flask killed melts: the ash that comes over it is its puddle's potion's colour (the poison's
	-- green out of one), and lit.
	MELT_COLOR = Color3.fromRGB(120, 214, 40),
	-- A puddle's tick (TGun.Puddle) flashes a body this faintly: it is a sting, not a blow.
	POISON_FLASH_TRANSPARENCY = 0.55,
	-- The flask's own bag for a body stirring its smog and one it melts (FlaskController plays the rest of its sounds).
	POISON_SOUND_GROUP = "Guns.PoisonFlask",
	FIREBALL_SOUND_GROUP = "Guns.Fireball",
	-- A hit's jolt: a lean away from the shooter, pivoted on the feet, peaking at 15 deg and 0.5 studs of push 0.05 s
	-- in and spent at 2*pi / FLINCH_SPEED (0.26 s), with a sideways shake decaying over FLINCH_SHAKE_TIME (3 swings).
	-- A hit within FLINCH_RETRIGGER of the last does not restart it, or a fast gun would pin the body at the start.
	FLINCH_ANGLE = rad(24),
	FLINCH_PUSH = 0.8,
	FLINCH_SPEED = 24,
	FLINCH_DAMPER = 0.32,
	FLINCH_SHAKE_TIME = 0.22,
	FLINCH_SHAKE_SPEED = 95,
	FLINCH_SHAKE_STUDS = 0.45,
	FLINCH_RETRIGGER = 0.22,
	-- A boss's hit flash only tints it: a body that size flashing white on every bullet strobes over its clips and
	-- reads as weightless, as a flinch does (a boss takes none). Its blows show where they land
	-- (EnemyImpacts.EmitBossHit); a full flash is kept for its moments (Flash).
	BOSS_FLASH_TRANSPARENCY = 0.8,
	-- The engine renders this many Highlights in the whole DataModel, a disabled one or a parked rig's counted too.
	MAX_HIGHLIGHTS = 255,
	-- The last few of a wave (RoundCore.LAST_SHOWN) are outlined through walls on their own Flash. Magenta, measured
	-- against every colour the schoolyard is built from at half coverage: CIELAB difference at least 35 (its violet
	-- flowers), 80 at the median, where white vanishes on the lines and black on the asphalt.
	LAST_OUTLINE_COLOR = Color3.fromRGB(255, 0, 255),
	LAST_OUTLINE_TRANSPARENCY = 0.5,
	-- A treasure body's outline (TEnemy.Treasure.Color), on all its life: solid, it is the one body worth chasing.
	TREASURE_OUTLINE_TRANSPARENCY = 0,
	-- A stiff body (SetStiff) keeps this much of its fill showing under its colour between hits.
	STIFF_TRANSPARENCY = 0.35,
	-- A body's hit sound plays at most once in this long; the flash still shows every hit.
	HIT_SOUND_DEBOUNCE = 0.5,
	-- A teammate's hits, kills and crits play at this share of the player's own (Sounds.md section 8, "What is heard
	-- first"): the player's own blows answer their shots.
	OTHERS_BLOW_VOLUME = 0.5,
	-- The crowd's groan: one at a time, from the first visible body the loop reaches, every MIN to MAX seconds of
	-- enemy time. One shared timer, so a crowd mutters at the same rate at five bodies or two hundred.
	IDLE_GROAN_MIN = 1.6,
	IDLE_GROAN_MAX = 3.4,
	-- A wind-up snarl at most this often across the crowd: a dozen in reach is a dozen swings a second, and one clear
	-- snarl says the crowd is winding up where ten overlapping say nothing.
	ATTACK_SNARL_GAP = 0.25,
	-- The clips follow an ease of the clock in steps this big (rescaleClips).
	CLIP_RESCALE_STEP = 0.05,
	-- A body killed into its Death clip: frozen this close to the clip's end (a track that runs out drops its pose),
	-- lying there this long, then sinking at SINK_SPEED.
	DEATH_HOLD_MARGIN = 0.05,
	-- A giant's Death clip this far off the game's clock is put back on it.
	DEATH_DRIFT = 0.08,
	DEATH_LINGER = 3,
	DEATH_CORPSES = 4,
	-- A creature's (TEnemy.IsCreature): as many as this at once, lying this long.
	CREATURE_CORPSES = 24,
	CREATURE_LINGER = 0.6,
	-- Past those, a crowd dying at once goes over in one piece, this many at a time (by the graphics scale), lying this long.
	STIFF_CORPSES = 160,
	TOUCH_STIFF_CORPSES = 70,
	STIFF_LINGER = 0.25,
	-- A creature taller than this is rocked by a hit so much less (by the square of the share).
	FLINCH_TALL = 5.5,
	-- A moving clip of its own fades in over this.
	CLIP_FADE = 0.15,
	-- Every playing track is the Animator's work each frame: 218 bodies playing 420 tracks stepped in 0.34 ms on a PC,
	-- about 20x that on a phone (performance/optimization-2026-11-26). Only bodies this close to the camera play
	-- their clips, and of those only the nearest MAX_ANIMATED (the radius shrinks past it); the rest hold their
	-- mesh's rest pose, and one past the distance is drawn on each packet's spot and left alone between packets.
	-- Bosses, treasure bodies and driven bodies always play. Touch devices are the phones. All three are times the
	-- graphics scale (GraphicsQualityController).
	ANIMATION_DISTANCE = 100,
	MAX_ANIMATED = 100,
	TOUCH_ANIMATION_DISTANCE = 50,
	TOUCH_MAX_ANIMATED = 50,
	-- Bodies farther than this from the camera are not drawn, times the graphics scale but never under
	-- MIN_RENDER_DISTANCE: the swarm seen far off is the game's feel, and a far body is cheap (held still between
	-- packets, and the phone's GPU idles in our fights: performance/phone). Never past the server's AOI (400):
	-- nothing is streamed beyond it.
	RENDER_DISTANCE = 400,
	MIN_RENDER_DISTANCE = 250,
	MAX_RENDER_DISTANCE = 400,
	-- Past the cap the radius is rescaled at once; under ANIMATED_REGROW of it, it grows back by this a frame, so
	-- bodies at the edge do not start and stop every frame.
	ANIMATED_REGROW = 0.75,
	ANIMATED_GROWTH = 1.1,
	-- A body held still past the clip distance is stepped one frame in this many, each on its own frame by id: it only
	-- hops when a packet lands, and the far swarm stepped every frame cost a phone's script thread 1.5-3 ms a frame
	-- (performance/phone, round 11).
	FAR_STRIDE = 3,
	-- A body out of view is looked at again one frame in this many (Low, Medium; every frame on High).
	UNSEEN_STRIDES = table.freeze({ 3, 2 }),
})

local IDLE_PRIORITY = Enum.AnimationPriority.Idle
local WALK_PRIORITY = Enum.AnimationPriority.Movement
local ATTACK_PRIORITY = Enum.AnimationPriority.Action
local IS_PHONE = GraphicsQualityController.IS_PHONE
local BASE_ANIMATION_DISTANCE = if IS_PHONE then Tune.TOUCH_ANIMATION_DISTANCE else Tune.ANIMATION_DISTANCE
local BASE_MAX_ANIMATED = if IS_PHONE then Tune.TOUCH_MAX_ANIMATED else Tune.MAX_ANIMATED
local MAX_RENDER_DISTANCE_SQ = Tune.MAX_RENDER_DISTANCE * Tune.MAX_RENDER_DISTANCE

-- The R6 contract's limbs, in the order the ragdoll's limb ends are numbered (tools/rig/r6_zombie.py).
local LIMB_NAMES = Ragdoll.LIMB_NAMES

local EnemiesController = {}

-- Enemies this client holds a row for (AOIService shows it those near its player), for the HUD.
EnemiesController.Count = 0
-- The bosses among them, by instance id (BossController follows each). Read only.
EnemiesController.Bosses = {} :: { [number]: TData.TEnemy }
-- Bodies kept out of sight (Hide): true while hidden, false once shown again until its next drawing is written. On
-- the module, not a local: its main chunk is at Luau's 200-local limit. Read only.
EnemiesController.Hidden = {} :: { [number]: boolean }

-- (instanceId, attackerCharacterId, damage, worldPosition, halfWidth?): every surviving hit, for numbers and sounds.
-- The shared targetHits signals, so the crosshair and the damage numbers, which serve the lobby's range too, hear them.
EnemiesController.OnEnemyDamaged = targetHits.Damaged
-- (instanceId, killerCharacterId, damage, isOverkill, worldPosition, halfWidth?): the position is the chest, as a
-- hit's is.
EnemiesController.OnEnemyKilled = targetHits.Killed
-- The creatures' (TEnemy.IsCreature) moments, for CreaturesController, which requires this: a row given one, a row let
-- go (killerId nil when it was not killed), its rig posed by its clips again, an attack's wind-up begun, and what the
-- server says one did (Enemies.Acted: an id this client may hold no row for). `Hurt` is its answer to a blow: whether
-- it drew it itself. One table, for the 200 locals.
EnemiesController.Creatures = {
	Added = require(ReplicatedStorage.Packages.Signal).new(),
	Removed = require(ReplicatedStorage.Packages.Signal).new(),
	Posed = require(ReplicatedStorage.Packages.Signal).new(),
	AttackStarted = require(ReplicatedStorage.Packages.Signal).new(),
	Acted = require(ReplicatedStorage.Packages.Signal).new(),
	Hurt = nil :: ((id: number, enemyData: TData.TEnemy, at: Vector3, from: Vector3?, damage: number) -> boolean)?,
	-- The clip of its set a body killed now falls by, when not its Death (one that dies hanging from its beak).
	FallOf = nil :: ((id: number, enemyData: TData.TEnemy) -> string?)?,
	-- Bodies whose clips play however far they stand (KeepPosed).
	Kept = {} :: { [number]: true },
}
-- What state each boss in armor and each giant is in (EnemiesService.SetState), from when it is shown until it is gone.
EnemiesController.BossStates = {} :: { [number]: number }
-- The bodies that are parts of a giant or of what he threw (GiantCore.IsPart: his prisms, his hands), by data id: BossController's to
-- draw, each with its state above.
EnemiesController.GiantParts = {} :: { [number]: number }
-- (instanceId, dataId): a scene has taken a living body's place (TakeBody).
EnemiesController.OnBodyTaken = require(ReplicatedStorage.Packages.Signal).new()
-- os.clock() of the local player's last kill, by anything they dealt, for the screen's edge (HudController).
EnemiesController.OwnKillAt = -math.huge

-- ============================== Per-id state ==============================
-- Plain maps keyed by instance id: the render loop reads several per body per frame and a hash read is cheaper
-- than an ECS get. Every one is cleared in forgetId.
local positions: { [number]: Vector3 } = {}
-- The last position the stream sent per id, which its deltas count from (EnemyPacker).
local netBase = EnemyPacker.CreateBaseline()
local yaws: { [number]: number } = {}
local moving: { [number]: boolean } = {}
local lastUpdate: { [number]: number } = {}
-- The target transform as last built, and the packet it was built from.
local targetCFrames: { [number]: CFrame } = {}
local targetBuiltFrom: { [number]: Vector3 } = {}
local targetBuiltYaw: { [number]: number } = {}
-- Lua-side animation state, so the loop never asks a track IsPlaying.
local isWalking: { [number]: boolean } = {}
local isShown: { [number]: boolean } = {}
-- Shown bodies playing their clips (Tune.ANIMATION_DISTANCE), the distance and cap at this graphics level
-- (applyGraphicsScale), and the radius the nearest maxAnimated fit in.
local isAnimated: { [number]: boolean } = {}
local animationDistanceSq = BASE_ANIMATION_DISTANCE * BASE_ANIMATION_DISTANCE
-- Frames the render step has run, for FAR_STRIDE's turns.
local renderFrame = 0
local maxAnimated = BASE_MAX_ANIMATED
local animatedRadiusSq = animationDistanceSq
local renderDistanceSq = Tune.RENDER_DISTANCE * Tune.RENDER_DISTANCE
-- Live hit flashes, only bodies hit in the last FLASH_TIME: a handful even in a full crowd.
local flashTarget: { [number]: Highlight } = {}
local flashEndsAt: { [number]: number } = {}
-- The fill each live flash was struck at, 0 for a full one.
local flashFrom: { [number]: number } = {}
-- Bodies still reeling from a hit (Tune.FLINCH_*): os.clock it began, and the flat direction away from the shooter.
local flinchStartedAt: { [number]: number } = {}
local flinchAway: { [number]: Vector3 } = {}
-- The mummies' own moments, one table so the main chunk stays under Luau's 200 locals: the EnemyClock each body that
-- climbs out of the floor (TEnemy.RiseSeconds) arrived at, until its rise is through (its Spawn clip is played from
-- there each time it is shown, and it is drawn sunk under the floor meanwhile: Sink); the Spawn track of each body
-- whose clip is climbing it out on its own (the clip starts it under the floor: no sink while it plays); the EnemyClock
-- each body going back under (Burrowed) went down at, and the Burrow track of each whose clip takes it under; each Wrap
-- clip looping and the enemy clock it stops at, the end of its wind-up; and their functions (Rise, Burrow, Sink,
-- StripsToGraves, Step, IsFromFront), defined below.
local Tomb = {
	RisingFrom = {} :: { [number]: number },
	Climbing = {} :: { [number]: AnimationTrack },
	-- The render frame each Climbing track was started on: the Animator poses a clip from the next frame on (this loop
	-- runs after it), so that frame the rig still stands in its last pose, a parked rig's rest, and is held under.
	ClimbedOn = {} :: { [number]: number },
	BurrowingFrom = {} :: { [number]: number },
	Diving = {} :: { [number]: AnimationTrack },
	-- The Banner Bearers' standards (Client/Utils/bannerShow): here, not a local of its own, for the 200 locals.
	Banners = require(script.Parent.Parent.Utils.bannerShow),
	-- The crowd's footsteps (Client/Utils/hordeFeet): here for the 200 locals too.
	Feet = require(script.Parent.Parent.Utils.hordeFeet),
	-- What its climbs out of the floor sound like (Client/Utils/riseCues).
	RiseCues = require(script.Parent.Parent.Utils.riseCues),
	-- A chest's ward, lit where a punch lands on its edge (Client/Utils/chestWard): here for the 200 locals.
	Ward = require(script.Parent.Parent.Utils.chestWard),
	-- The one sound each body is making in its attack, dropped as it dies (Tomb.Say).
	BodyCues = require(script.Parent.Parent.Utils.bodyCues),
	Cues = require(script.Parent.Parent.Utils.bodyCues).New(),
	-- Read from here, as a closure below reading TelegraphController itself put the file past its 200 locals.
	SetBlow = TelegraphController.SetBlow,
	Wrapping = {} :: { [AnimationTrack]: number },
	-- Creatures' corpses thrown by what killed them (Client/Utils/corpseToss): here for the 200 locals.
	Toss = require(script.Parent.Parent.Utils.corpseToss),
	-- What rides on the bodies, held with the match.
	HeldFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.heldFx),
	Flights = require(script.Parent.Parent.Utils.bossLaunch),
	IsLaunching = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController).IsLaunching,
	-- What the map's own monsters are made of, fetched (GlobalClient/Utils/warmAssets): here for the 200 locals.
	WarmEnemies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets).Enemies,
	WarmClips = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets).Clips,
	SetFighting = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets).SetFighting,
	BURROW_ACT = require(ReplicatedStorage.Types.Enums.ECreatureActs).Burrow,
	STATE_ACT = require(ReplicatedStorage.Types.Enums.ECreatureActs).State,
	-- A story scene plays, the match held under it: what it throws of the mummies' runs in real time.
	Live = require(script.Parent.Parent.Utils.storyScene.Live),
	-- The Idle and Walk a boss plays in place of its set's (SetGait), and the ground speed that walk's clip is made for.
	Gaits = {} :: { [number]: { Idle: Animation?, Walk: Animation?, WalkSpeed: number } },
	-- Living bodies whose place a scene has taken (TakeBody): out of sight, and gone with nothing drawn once killed.
	Taken = {} :: { [number]: true },
	-- Living bodies nobody draws for now (Bodies.Stow): "Leaving" until its next drawing puts it by, then "Away"; "Ready"
	-- unseen still, with its clips running.
	Stowed = {} :: { [number]: "Leaving" | "Away" | "Ready" },
	-- Every body is out of the picture (HideCrowd).
	IsCrowdHidden = false,
	-- On its way out of it (HideCrowd with seconds), by the real clock: the match is held under a scene. Nil when not.
	Leaving = nil :: { From: number, Seconds: number, At: Vector3 }?,
	-- Each rig's bones by name (mummyMoves' BoneOf), weak so a destroyed rig's go with it.
	Bones = setmetatable({}, { __mode = "k" }) :: { [Model]: { [string]: Bone } },
}
Tomb.IsGiantPart = require(ReplicatedStorage.Shared.Core.GiantCore).IsPart
-- The crowd's looping clips (idles, walks) started out of step, one table so the main chunk stays under Luau's 200
-- locals: each one started whose length was not known yet (a clip still loading reports 0) and the share of it it is
-- owed to start at, and its functions (Of, Play, Step), defined below.
-- Every look of every type a match may bring, its template still to build (one a frame from the start: the first body
-- of a type then takes a rig already made, its clips already fetched, never a clone and a download on its spawn).
local unbuiltRigs: { { Data: TData.TEnemy, Key: number } } = {}
local Loops = {
	Owed = {} :: { [AnimationTrack]: number },
	-- os.clock each boss's rig last broke off a move at (StopMoves).
	BrokeAt = {} :: { [any]: number },
}
-- os.clock of each body's last hit sound (Tune.HIT_SOUND_DEBOUNCE).
local hitSoundAt: { [number]: number } = {}
-- Bodies held stiff (SetStiff): the yaw each was caught at, which it keeps until it is let go.
local stiffYaws: { [number]: number } = {}
-- Bosses walking at other than their own speed (SetWalkPace): that share of it.
local walkPaces: { [number]: number } = {}
-- Bodies lit in their own glow between hits (TEnemy.Glow, or SetGlow's), and its colour.
local glowing: { [number]: Color3 } = {}
-- A glow asked for one body (SetGlow: a cursed body, EventsController.Totem), kept until it is gone, its rig given it
-- when it comes out of the queue.
local ownGlows: { [number]: Color3 } = {}
-- Bodies outlined through walls for as long as they live, whatever the wave's count: a treasure body (TEnemy.Treasure),
-- in its own colour, so the party can chase it.
local alwaysMarked: { [number]: boolean } = {}
-- A debuffed body's tint (SetTint): the colour its Highlight rests in, and the fill it rests at.
local tints: { [number]: { Color: Color3, Transparency: number } } = {}
-- Bodies drawn where their driver says (Drive): a function of the enemy clock giving the ground CFrame, nil once it
-- lets go.
local drivers: { [number]: (enemyClock: number) -> (CFrame?, CFrame?) } = {}
-- Bodies that make no idle groan (Hush): a boss in a scene of its own, which has its own voice.
local hushed: { [number]: true } = {}
local nextIdleGroan = 0
local nextAttackSnarl = 0
-- The volley being sounded (beginVolley).
local volleyCameraPosition = Vector3.zero
local volleyNearestDistSq = math.huge
-- The player's own character entity, to tell their blows from a teammate's.
local selfEntity: any = nil

-- ============================== Rig state ==============================
-- A rig as this client builds it: the uploaded model plus the hit-flash Highlight getTemplate gives every template.
type TRig = TData.TEnemyModel & { Flash: Highlight }

local templates: { [number]: TData.TEnemyModel } = {}
local reserves: { [number]: { TData.TEnemyModel } } = {}
-- Rigs parked for the next body of their type, each still holding its Highlight's slot (highlightCount), and the type
-- each parented rig was given for.
local parked: { [number]: { TData.TEnemyModel } } = {}
local rigData: { [Model]: TData.TEnemy } = {}
-- Each rig's key (rigKeyOf): the templates, reserves, parked pools, lifts and ragdoll rigs are kept by it.
local rigKeys: { [Model]: number } = {}
-- Each rig's bones, for putting a reused one back at rest.
local rigBones: { [Model]: { Bone } } = {}
local groundLifts: { [number]: CFrame } = {}
-- Each homed rig's Root, and what its Transform adds so the rig draws where it would anchored at the origin (homeRig).
local rootShifts: { [Bone]: Vector3 } = {}
-- Each homed rig's home (an index into homeUse, which counts the rigs at each).
local rigHomes: { [Model]: number } = {}
local homeUse: { number } = table.create(Tune.HOME_ROW * Tune.HOME_ROW, 0)
local missingModelWarned: { [number]: boolean } = {}
-- Each rigged type's clips, filled with its template.
local clipsById: { [number]: EnemiesCore.TClips } = {}
-- Tracks loaded per live rig. A rig is unique per spawn, so its entry goes when it is destroyed.
local modelTracks: { [Model]: { [Animation]: AnimationTrack } } = {}
-- Every track currently playing, so a freeze or a park stops exactly those.
local playingTracks: { [AnimationTrack]: boolean } = {}
-- The speed a track was started at (an attack clip is stretched to its wind-up), so a thaw restores it.
local trackSpeeds: { [AnimationTrack]: number } = {}
-- Tracks that play at their own speed whatever the match's clock (PlayClip's IsUnscaled).
local unscaledTracks: { [AnimationTrack]: boolean } = {}
-- Tracks a spider body's IK keeps the legs under (PlayClip's LeavesLegs).
local leglessTracks: { [AnimationTrack]: boolean } = {}
-- The rate every clip plays at over its own speed: the match's clock times the enemies' (rescaleClips).
local clipScale = 1
-- The rig each track is on, each rig's inertial blend, the blends with work this frame (a boss's always: it keeps the
-- speed its pose moves at), the ones started by an unscaled clip (they ease at real time), and the bosses' rigs.
local trackModels: { [AnimationTrack]: TData.TEnemyModel } = {}
local blends: { [Model]: InertialBlend.TInertialBlend } = {}
local steppingBlends: { [InertialBlend.TInertialBlend]: boolean } = {}
local unscaledBlends: { [InertialBlend.TInertialBlend]: boolean } = {}
local bossRigs: { [Model]: boolean } = {}
-- Each spider body's legs on the IK (TEnemy.HasLegIK), by instance.
local legRigs: { [number]: spiderLegs.TLegs } = {}
-- Each rigged body's Flash, so a hit reaches it with one read (a name lookup on the model costs 10x: measured
-- 2026-11-20, 8 ns against 82 ns for model.Flash and 103 ns for FindFirstChild).
local flashHighlights: { [number]: Highlight } = {}
-- Parented Highlights: living rigs plus corpses still flashing. Kept under MAX_HIGHLIGHTS.
local highlightCount = 0
-- Every living rig is outlined: the wave is down to its last few. A scripted run counts its own waves (MarkLast).
local isMarkingLast = false
local isScriptedLast = false
-- The rigs worn near and far (Tune.HIGHLIGHT_MARGIN): a plain rig's key is its type's key negated, so the templates,
-- reserves, parked pools and ragdoll rigs are kept by it as by the other's; the radius the nearest wear Highlights
-- within, and the bodies waiting to be swapped, those letting one go first. One table for the 200 locals; its functions
-- (Wears, Rig, Step) are defined below.
local Swap = {
	RadiusSq = Tune.MAX_RENDER_DISTANCE * Tune.MAX_RENDER_DISTANCE,
	-- The furthest it ever grows, by the graphics tier (Tune.FLASH_REACH).
	MostSq = Tune.MAX_RENDER_DISTANCE * Tune.MAX_RENDER_DISTANCE,
	ToPlain = {} :: { number },
	ToFlash = {} :: { number },
	Queued = {} :: { [number]: boolean },
	-- The bodies off the screen that wear a Highlight (Step), and how many coming into view may still take one.
	Undrawn = {} :: { number },
	ShownLeft = 0,
	-- Rigs waiting to be destroyed, and how many more may be this frame (destroyRig). Here for want of a local.
	Doomed = {} :: { Model },
	DestroysLeft = Tune.MAX_DESTROYED_PER_FRAME,
	-- Tune.UNSEEN_STRIDES at the graphics tier now. Here for want of a local.
	UnseenStride = 1,
	-- When the reserves' refill may clone again (RESERVE_REST).
	RefillAt = 0,
}
-- The order they are taken in (Step), made once.
Swap.InOrder = table.freeze({ Swap.ToPlain, Swap.ToFlash })

local rigQueue: { number } = {}
local rigQueueHead = 1
local rigQueueTail = 0

type TRagdollRig = Ragdoll.TSkinRig
-- nil when the rig has not got the R6 bones: such a body vanishes when killed.
local ragdollRigs: { [number]: TRagdollRig | false } = {}

type TCorpse = {
	model: TData.TEnemyModel,
	rig: TRagdollRig,
	root: Bone,
	limbs: { Bone },
	body: Ragdoll.TBody,
	probedAt: Vector3,
	-- Set when it lands: the torso frame it lies in, how long it lies still, how far it has sunk and must sink.
	restingFrame: CFrame,
	sinkDelay: number,
	sunk: number,
	sinkDepth: number,
	highlight: Highlight?,
	flashRemaining: number,
	-- How far the ash has come over it (Tune.CORPSE_ASH_SECONDS); -1 until its flash is spent, 2 for one it never comes over.
	ashShare: number,
	-- A body the Spatula batted falls under the flight's own gravity (SpatulaCore), the one the server bowls along.
	gravity: number?,
	-- What comes over it in place of the ash (Tune.MELT_COLOR for a body the poison killed).
	ashColor: Color3?,
	-- How fast it goes under, when not at SINK_SPEED (a body pulled under: Utils/sinks).
	sinkSpeed: number?,
	-- The jaws it is being drawn into and for how long (a Death's Head's: Utils/swallows).
	swallow: (() -> Vector3?)?,
	swallowAge: number?,
}
local CORPSE_STUB: TCorpse = {
	model = nil :: any,
	rig = nil :: any,
	root = nil :: any,
	limbs = nil :: any,
	body = nil :: any,
	probedAt = Vector3.zero,
	restingFrame = CFrame.identity,
	sinkDelay = 0,
	sunk = 0,
	sinkDepth = -1,
	highlight = nil,
	flashRemaining = 0,
	ashShare = -1,
}
local corpses: { TCorpse } = {}

-- A body killed into its Death clip (EnemiesCore.TClips.Death): it falls as the clip has it, lies on its last frame,
-- then sinks. Root holds the ground frame it died in.
type TClipCorpse = {
	model: TData.TEnemyModel,
	root: Bone,
	track: AnimationTrack,
	frame: CFrame,
	-- The rate its clip runs at: the game clock's, which a pause (an upgrade pick) stops.
	rate: number,
	isHeld: boolean,
	lingers: number,
	sunk: number,
	sinkDepth: number,
	highlight: Highlight?,
	flashRemaining: number,
	ashShare: number,
	ashColor: Color3?,
	-- One thrown by what killed it (Client/Utils/corpseToss), until it lands.
	toss: any?,
	-- A boss a mega dap throws out of the world (Client/Utils/bossLaunch), and how white it is.
	flight: any?,
	white: number?,
	-- How fast it goes under, when not at SINK_SPEED.
	sinkSpeed: number?,
	-- A giant's: the game's clock as it began, which its clip is held to.
	began: number?,
	-- One that goes over in one piece (Tomb.Topple): the pose it stood in, held on its bones, and no clip.
	stiffPose: { [Bone]: CFrame }?,
}
local clipCorpses: { TClipCorpse } = {}

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Include
local floorArena: Instance? = nil

-- ============================== Render state ==============================
local cameraX, cameraY, cameraZ = 0, 0, 0
local lookX, lookY, lookZ = 0, 0, 1
local thresholdSq = 0
local apexShiftPerRadius = 1
-- Each type's EnemiesCore.ViewSphere, read per body per frame.
local viewSpheresById: { [number]: vector } = {}

-- The rendered ground CFrame of an enemy, or nil while it is parked, stowed or has no rig. For effects that sit on a body.
function EnemiesController.GetCFrame(instanceId: number): CFrame?
	if Tomb.Stowed[instanceId] then return nil end
	local entity = EnemyWorldRef:Search(instanceId)
	local cframe = if entity then EnemyWorld:get(entity, Components.CFrame) else nil
	if not cframe or cframe.Position.X == FAR_AWAY_X then return nil end
	return cframe
end

-- Where the server last had a body's feet, drawn here or not: a body out of view or past this device's render
-- distance is parked, and GetCFrame has nothing for it. Every body drawn has one.
function EnemiesController.GetPosition(instanceId: number): Vector3?
	return positions[instanceId]
end

-- The bodies drawn within `radius` of `center` across the floor.
function EnemiesController.IdsNear(center: Vector3, radius: number): { number }
	local found = {}
	for instanceId, at in positions do
		local x, z = at.X - center.X, at.Z - center.Z
		if x * x + z * z <= radius * radius then table.insert(found, instanceId) end
	end
	return found
end

-- Holds a body stiff in `color` (set in foam: its clips stop where they are, it keeps the way it faces, its own
-- Highlight is tinted and stays lit, and a killing blow breaks it apart instead of dropping it), or lets it go with
-- nil. The tint is the body's own Highlight: nothing here may add one (EnemiesCore.MAX_ALIVE).
function EnemiesController.SetStiff(instanceId: number, color: Color3?)
	local entity = EnemyWorldRef:Search(instanceId)
	if not entity then return end
	local isStiff = color ~= nil
	if isStiff == (stiffYaws[instanceId] ~= nil) then return end
	stiffYaws[instanceId] = if isStiff then yaws[instanceId] or 0 else nil

	local highlight = flashHighlights[instanceId]
	if highlight then
		local tint = tints[instanceId]
		highlight.FillColor = color or (if tint then tint.Color else glowing[instanceId] or Tune.FLASH_COLOR)
		if not flashTarget[instanceId] then
			highlight.FillTransparency = if isStiff
				then Tune.STIFF_TRANSPARENCY
				elseif tint then tint.Transparency
				elseif glowing[instanceId] then BossesCore.GLOW_TRANSPARENCY
				else 1
		end
	end

	local tracks = modelTracks[EnemyWorld:get(entity, Components.Model) :: any]
	if not tracks then return end
	local scale = if isStiff then 0 else clipScale
	for _, track in tracks do
		if playingTracks[track] then track:AdjustSpeed(scale * (trackSpeeds[track] or 1)) end
	end
end

-- Tints a body's own Highlight `color`, resting at fill `transparency` (a debuff on it: DebuffsController), or takes
-- the tint off with nil. Foam's colour stays over it while the body is set (SetStiff); a boss is never tinted, its
-- glow is its own. Nothing here may add a Highlight (EnemiesCore.MAX_ALIVE).
function EnemiesController.SetTint(instanceId: number, color: Color3?, transparency: number?)
	if EnemiesController.Bosses[instanceId] then return end
	tints[instanceId] = if color then { Color = color, Transparency = transparency or 1 } else nil
	local highlight = flashHighlights[instanceId]
	if not highlight or stiffYaws[instanceId] then return end
	local glow = glowing[instanceId]
	highlight.FillColor = color or glow or Tune.FLASH_COLOR
	if flashTarget[instanceId] then return end
	highlight.FillTransparency = if color then transparency or 1 elseif glow then BossesCore.GLOW_TRANSPARENCY else 1
end

-- Takes a body's Highlight off while it is out of sight under the floor (a boss's dive), or puts it back: the last
-- few's outline is drawn through everything and would show it down there.
function EnemiesController.SetBuried(instanceId: number, isBuried: boolean)
	local highlight = flashHighlights[instanceId]
	if highlight then highlight.Enabled = not isBuried end
end

-- A boss's walk clip speed: at the clip's own ground speed times its pace (SetWalkPace), so its planted feet hold.
local function bossWalkSpeed(instanceId: number, enemyData: TData.TEnemy, boss: TData.TEnemyBoss): number
	local gait = Tomb.Gaits[instanceId]
	local made = if gait then gait.WalkSpeed else boss.WalkSpeed
	return enemyData.BaseMovementSpeed / made * (walkPaces[instanceId] or 1)
end

-- Plays a body's walk at `pace` times its own speed (the server slows a boss's walk, or rushes a boss's young). A boss
-- is never stiff.
function EnemiesController.SetWalkPace(instanceId: number, pace: number)
	walkPaces[instanceId] = if pace == 1 then nil else pace
	local entity = EnemyWorldRef:Search(instanceId)
	local enemyData = if entity then EnemyWorld:get(entity, Components.Data) else nil
	local gait = Tomb.Gaits[instanceId]
	local walkTrack = EnemiesController.GetTrack(instanceId, if gait and gait.Walk then gait.Walk.Name else "Walk")
	if not enemyData or not walkTrack or not playingTracks[walkTrack] then return end
	local boss = enemyData.Boss
	local _, ownPace = Loops.Of(instanceId)
	local speed = if boss
		then bossWalkSpeed(instanceId, enemyData, boss)
		else Loops.PaceOf(instanceId, enemyData) * ownPace
	trackSpeeds[walkTrack] = speed
	walkTrack:AdjustSpeed(speed * clipScale)
end

-- Holds a body's idle groan while `isOn`: a scene that voices it itself (a boss's execution) would have the crowd's
-- groan over its own quiet sounds.
function EnemiesController.Hush(instanceId: number, isOn: boolean)
	hushed[instanceId] = if isOn then true else nil
end

-- Keeps a body out of sight while `isHidden` (a sac until its boss's silk reaches it), its rig drawn far away and its
-- ground CFrame kept, so GetCFrame and whatever rides it carry on. Never by its mesh's Transparency: each write
-- rebuilds its home's cluster (the file header).
function EnemiesController.Hide(instanceId: number, isHidden: boolean)
	local hidden = EnemiesController.Hidden
	if isHidden then
		hidden[instanceId] = true
		return
	end
	if not hidden[instanceId] then return end

	-- false: its next drawing puts it back and clears this. A body not in the world has no drawing coming.
	hidden[instanceId] = if EnemyWorldRef:Search(instanceId) then false else nil
end

-- Every body of the match out of the picture while `isOn` (a story scene's: no film has the crowd in it), and back
-- where it stands after. Their rigs stay theirs: a crowd's given up and taken again would be a clone and a swap each.
-- `seconds`: with no cut to hide it, they sink under the floor in that long, from `at` outward, and are out of the picture then.
function EnemiesController.HideCrowd(isOn: boolean, seconds: number?, at: Vector3?)
	local wasLeaving = Tomb.Leaving ~= nil
	if isOn and seconds and at and not Tomb.IsCrowdHidden then
		Tomb.Leaving = Tomb.Leaving or { From = os.clock(), Seconds = seconds, At = at }
		return
	end
	Tomb.Leaving = nil
	if Tomb.IsCrowdHidden == isOn and not wasLeaving then return end
	Tomb.IsCrowdHidden = isOn
	Tomb.HeldFx.SetCrowdHidden(isOn)
	if isOn then
		EnemiesController.ClearCorpses()
		return
	end

	-- false: each one's next drawing puts it back (Hide). One its owner still hides stays hidden.
	local hidden = EnemiesController.Hidden
	for _, instanceId in ModelQuery do
		if not hidden[instanceId] then hidden[instanceId] = false end
	end
end

-- A scene takes living body `instanceId`'s place: out of sight from now on, and gone with no fall, corpse, flash or
-- burst once the server kills it. Answers the ground frame it stood on, nil with no such body drawn. `isOnBody`: the scene is
-- on the body itself, which stays in the picture until the scene hides it or the kill comes.
function EnemiesController.TakeBody(instanceId: number, isOnBody: boolean?): CFrame?
	local entity = EnemyWorldRef:Search(instanceId)
	local enemyData = if entity then EnemyWorld:get(entity, Components.Data) else nil
	if not enemyData or Tomb.Taken[instanceId] then return nil end
	local at = positions[instanceId]
	local stood = EnemiesController.GetCFrame(instanceId)
		or (if at then CFrame.new(at) * CFrame.Angles(0, yaws[instanceId] or 0, 0) else nil)
	Tomb.Taken[instanceId] = true
	if not isOnBody then EnemiesController.Hide(instanceId, true) end
	EnemiesController.OnBodyTaken:Fire(instanceId, enemyData.Id)
	return stood
end

-- Draws a body where `driver` says each frame instead of chasing its packets: given the enemy clock, it returns the
-- ground CFrame, or nil to let go (the body then glides on from there). nil takes a driver off. For a boss's runs,
-- turns and dive (BossController), which the server moves faster than its packets can show. A second CFrame is how it
-- is drawn there (one tumbling through the air): shots and effects go by the first.
function EnemiesController.Drive(instanceId: number, driver: ((enemyClock: number) -> (CFrame?, CFrame?))?)
	-- Let go, it keeps facing the way it was driven until a packet turns it: a held match (an intro) or a dive streams
	-- none, so the yaw it has is stale or missing, and it would swing round to it.
	if not driver and drivers[instanceId] then
		local cframe = EnemiesController.GetCFrame(instanceId)
		if cframe then yaws[instanceId] = math.atan2(cframe.ZVector.X, cframe.ZVector.Z) end
	end
	drivers[instanceId] = driver
end

export type TClipOptions = {
	Speed: number?,
	Fade: number?,
	IsLooped: boolean?,
	Priority: Enum.AnimationPriority?,
	-- At its own speed whatever the match's clock: an intro, played while the match is held for it.
	IsUnscaled: boolean?,
	-- A clip of the upper body alone, played over a walk: a spider body's legs stay the IK's under it (stepLegs).
	LeavesLegs: boolean?,
	-- A boss's: blended in over this long instead of BOSS_BLEND.
	Blend: number?,
}

-- A spider body's legs on the IK (Utils/spiderLegs), or nil: for its footfalls.
function EnemiesController.GetLegs(instanceId: number): spiderLegs.TLegs?
	return legRigs[instanceId]
end

-- The rig of a body this client draws, or nil (no rig yet, or gone).
function EnemiesController.GetModel(instanceId: number): TData.TEnemyModel?
	local entity = EnemyWorldRef:Search(instanceId)
	return if entity then EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel? else nil
end

-- ============================== Rigs ==============================
-- A look's rigs are kept apart from its type's other looks (TEnemy.Looks): its key is the type's id plus its look's
-- index times Tune.LOOK_KEY_STEP, the first look's the id itself.
local function rigKeyOf(enemyData: TData.TEnemy, instanceId: number): number
	local looks = enemyData.Looks
	if not looks or #looks < 2 then return enemyData.Id end
	return enemyData.Id + (instanceId % #looks) * Tune.LOOK_KEY_STEP
end

local function reserveFor(dataId: number): { TData.TEnemyModel }
	local reserve = reserves[dataId]
	if not reserve then
		reserve = {}
		reserves[dataId] = reserve
	end

	return reserve
end

-- `isAhead`: built before anybody needs it, so its clips are left to warmAssets, which fetches them in their turn.
local function getTemplate(enemyData: TData.TEnemy, key: number, isAhead: boolean?): TData.TEnemyModel?
	local cached = templates[key]
	if cached then return cached end
	-- A plain rig (Swap): the type's own template with its Highlight taken out.
	if key < 0 then
		local own = getTemplate(enemyData, -key, isAhead)
		if not own then return nil end
		local plain = own:Clone()
		local flash = plain:FindFirstChild("Flash")
		if flash then flash:Destroy() end
		templates[key] = plain
		groundLifts[key] = groundLifts[-key]
		ragdollRigs[key] = ragdollRigs[-key]
		return plain
	end
	-- An event's prop is its controller's to draw (TEnemy.IsProp): no rig, so no Highlight slot.
	if enemyData.IsProp then return nil end
	if not EnemiesCore.HasModel(enemyData) then
		if not missingModelWarned[enemyData.Id] then
			missingModelWarned[enemyData.Id] = true
			warn(`[EnemiesController] no rig ReplicatedStorage.Models.Enemies.{enemyData.ModelName}; drawing nothing`)
		end
		return nil
	end

	local looks = enemyData.Looks
	local lookName = if looks then looks[(key - enemyData.Id) // Tune.LOOK_KEY_STEP + 1] else nil
	local look = if lookName then EnemiesCore.GetModelNamed(lookName) else nil
	local template = (look or EnemiesCore.GetModel(enemyData)):Clone()
	-- No shadow: a skinned body casting one is skinned and drawn again into the shadow map, the whole crowd twice over,
	-- and the cost of that lands hardest on the devices with the least to spare. Set here so no rig put in the place
	-- can forget it, on every part (a boss is two).
	for _, part in template:GetDescendants() do
		if part:IsA("BasePart") then part.CastShadow = false end
	end

	local highlight = Instance.new("Highlight")
	highlight.Name = "Flash"
	highlight.FillColor = Tune.FLASH_COLOR
	highlight.OutlineColor = if enemyData.Treasure then enemyData.Treasure.Color else Tune.LAST_OUTLINE_COLOR
	-- Resting: invisible, and an invisible highlight renders for free.
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = template

	-- template.Parent is deliberately never assigned.
	templates[key] = template

	-- The server's position is the FEET; a skinned body deforms about its MeshPart's centre, half a body up.
	groundLifts[key] = CFrame.new(0, template:GetExtentsSize().Y / 2, 0)
	-- A creature's Root rests on its floor, which its mesh may hang over or go under (the Web Spinner, the Rock Worm);
	-- a body in armor's stands under more than itself, its armor's height is none of its own; a giant's Root is at his waist.
	local kit = enemyData.Boss
	if enemyData.IsCreature or (kit and (kit.Armor or kit.Giant)) then
		local mesh = template.PrimaryPart
		groundLifts[key] = CFrame.new(0, mesh.Position.Y - mesh.Root.WorldPosition.Y, 0)
	end

	-- A body wanted now (a type the match never named) has every clip the server times a blow by fetched at once: a clip
	-- played the first time it is asked for is still downloading and starts after the blow it shows. The match's own types'
	-- come with warmAssets.Clips (TypesForMatch).
	local clips = EnemiesCore.GetClips(enemyData)
	clipsById[enemyData.Id] = clips
	if not isAhead then
		task.spawn(ContentProvider.PreloadAsync, ContentProvider, EnemiesCore.GetTimedClips(enemyData))
	end
	local ragdollRig = Ragdoll.MeasureRig(template)
	-- A body that never walks (a spider's egg sac) has nothing to fall with: it pops.
	if not ragdollRig and not clips.Death and enemyData.BaseMovementSpeed > 0 then
		warn(`[EnemiesController] {enemyData.ModelName} has not got the R6 bones; kills will not ragdoll`)
	end

	ragdollRigs[key] = ragdollRig or false
	return template
end

local function getTrack(
	model: TData.TEnemyModel,
	animation: Animation,
	priority: Enum.AnimationPriority,
	isLooped: boolean
): AnimationTrack
	local tracks = modelTracks[model]
	if not tracks then
		tracks = {}
		modelTracks[model] = tracks
	end

	local track = tracks[animation]
	if track then return track end
	track = model.AnimationController.Animator:LoadAnimation(animation)
	-- Set here rather than trusted from the upload: a re-export is one click from reordering the layers.
	track.Priority = priority
	track.Looped = isLooped
	tracks[animation] = track
	trackModels[track] = model
	return track
end

-- The rig's inertial blend, made on first use.
local function blendOf(model: TData.TEnemyModel): InertialBlend.TInertialBlend
	local blend = blends[model]
	if blend then return blend end
	local isBoss = bossRigs[model] == true
	blend = InertialBlend.new(InertialBlend.JointsOf(model), isBoss)
	blends[model] = blend
	if isBoss then steppingBlends[blend] = true end
	return blend
end

local function blendSeconds(model: TData.TEnemyModel): number
	if not bossRigs[model] then return Tune.BLEND end
	-- (The move it broke off for starts in the same frame.)
	local brokeAt = Loops.BrokeAt[model]
	return if brokeAt and os.clock() - brokeAt < 0.1 then Tune.BREAK_BLEND else Tune.BOSS_BLEND
end

-- The rig cuts to its clips as they are about to be, blended from the pose on screen.
local function blendFrom(model: TData.TEnemyModel, isUnscaled: boolean?)
	local blend = blendOf(model)
	blend:Start(blendSeconds(model))
	unscaledBlends[blend] = if isUnscaled then true else nil
	steppingBlends[blend] = true
end

-- One-shot `track` blends out of its last frame into whatever is under it, instead of dropping its pose. `clips`: its
-- body's set, whose Idle starts again as it ends: every one-shot of the horde is built to end on that first frame
-- (Animations.md 76), and left where it was, a body came out of its blow in the middle of a look to one side. A boss's
-- own clips start and end where they say.
local function blendOut(track: AnimationTrack, clips: EnemiesCore.TClips?)
	local model = trackModels[track]
	if not model then return end
	local blend = blendOf(model)
	local tracks = modelTracks[model]
	local idle = if clips and clips.Idle and tracks and not bossRigs[model] then tracks[clips.Idle] else nil
	blend:Watch(track, blendSeconds(model), idle)
	steppingBlends[blend] = true
end

-- A fade asks for a blend: the engine's own fade is linear, the rig's blend eases (inertialBlend).
local function play(track: AnimationTrack, fade: number?, speed: number?, isUnscaled: boolean?)
	local baseSpeed = speed or 1
	local model = trackModels[track]
	if model and fade and fade > 0 then
		blendFrom(model, isUnscaled)
		fade = 0
	elseif model and fade == 0 and blends[model] then
		-- A cut asked for (up out of the floor, an intro's first frame): no blend carries on over it.
		blends[model]:Cancel()
	end
	track:Play(fade, nil, if isUnscaled then baseSpeed else baseSpeed * clipScale)
	trackSpeeds[track] = baseSpeed
	playingTracks[track] = true
	unscaledTracks[track] = if isUnscaled then true else nil
end

-- Where in a looping clip body `instanceId` starts and the speed it plays it at, over 1: both from its id (a parked
-- rig's tracks go to its next body, so never from the rig), so bodies that arrive together never move as one.
function Loops.Of(instanceId: number): (number, number)
	local share = instanceId * 0.6180339887 % 1
	local spread = (instanceId * 0.7548776662 % 1) * 2 - 1
	return share, 1 + Tune.LOOP_SPEED_SPREAD * spread
end

-- How fast body `instanceId`'s walk plays: its pace (SetWalkPace) times what its own speed asks of a clip made for
-- another (TEnemy.WalkClipSpeed), at most CLIP_PACE_MOST: faster, its legs are a blur.
function Loops.PaceOf(instanceId: number, enemyData: TData.TEnemy): number
	local made = enemyData.WalkClipSpeed
	local pace = walkPaces[instanceId] or 1
	return if made then math.min(pace * enemyData.BaseMovementSpeed / made, Tune.CLIP_PACE_MOST) else pace
end

-- `track` (an idle or a walk) started for body `instanceId` at its own point and its own speed times `speed`: the
-- point set now, or owed until the clip has loaded (Loops.Step).
function Loops.Play(track: AnimationTrack, instanceId: number, fade: number?, speed: number?)
	local share, pace = Loops.Of(instanceId)
	play(track, fade, (speed or 1) * pace)
	if track.Length > 0 then
		track.TimePosition = share * track.Length
	else
		Loops.Owed[track] = share
	end
end

-- Each owed start point given once its clip's length is known; one stopped meanwhile owes nothing.
function Loops.Step()
	for track, share in Loops.Owed do
		if not track.IsPlaying then
			Loops.Owed[track] = nil
		elseif track.Length > 0 then
			track.TimePosition = share * track.Length
			Loops.Owed[track] = nil
		end
	end
end

local function stop(track: AnimationTrack, fade: number?)
	if not playingTracks[track] then return end
	local model = trackModels[track]
	if model and fade and fade > 0 then
		blendFrom(model, unscaledTracks[track])
		fade = 0
	end
	track:Stop(fade)
	playingTracks[track] = nil
	unscaledTracks[track] = nil
end

-- Everything stopped at once (a park, a death), any blend let go with it.
local function stopAll(model: TData.TEnemyModel)
	local blend = blends[model]
	if blend then
		blend:Cancel()
		if not blend:IsActive() then steppingBlends[blend] = nil end
	end
	local tracks = modelTracks[model]
	if not tracks then return end
	for _, track in tracks do
		stop(track, 0)
	end
end

-- A body leaving the animated radius: every clip it plays blended out at once, into its mesh's rest pose.
local function holdStill(model: TData.TEnemyModel)
	local tracks = modelTracks[model]
	if not tracks then return end
	local isPlaying = false
	for _, track in tracks do
		if playingTracks[track] then
			isPlaying = true
			break
		end
	end
	if not isPlaying then return end

	blendFrom(model)
	for _, track in tracks do
		stop(track, 0)
	end
end

-- A body's clip by name off its set, loaded on its rig, and the set; nil while it has no rig or the set has no such clip.
local function namedTrack(
	instanceId: number,
	name: string,
	options: TClipOptions?
): (AnimationTrack?, EnemiesCore.TClips?)
	local entity = EnemyWorldRef:Search(instanceId)
	if not entity then return nil end
	local model = EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel?
	local enemyData = EnemyWorld:get(entity, Components.Data)
	if not model or not enemyData then return nil end
	local clips = clipsById[enemyData.Id] or EnemiesCore.GetClips(enemyData)
	local animation = clips.Named[name]
	if not animation then return nil end
	local priority = if options and options.Priority then options.Priority else ATTACK_PRIORITY
	return getTrack(model, animation, priority, options ~= nil and options.IsLooped == true), clips
end

-- Plays clip `name` of the body's set as an action over whatever it was doing (BossController's moves). It follows
-- the match's clock like every other clip unless IsUnscaled. Returns the track, or nil with no rig or no such clip.
function EnemiesController.PlayClip(instanceId: number, name: string, options: TClipOptions?): AnimationTrack?
	local track, clips = namedTrack(instanceId, name, options)
	if not track then return nil end
	track.Looped = options ~= nil and options.IsLooped == true
	leglessTracks[track] = if options and options.LeavesLegs then true else nil
	play(
		track,
		if options and options.Fade then options.Fade else Tune.CLIP_FADE,
		if options then options.Speed else nil,
		options ~= nil and options.IsUnscaled == true
	)
	local model = trackModels[track]
	if model and options and options.Blend and options.Fade ~= 0 then blendOf(model).Seconds = options.Blend end
	if not track.Looped then blendOut(track, clips) end
	return track
end

-- Clip `name` loaded onto the body and not played: one loaded as it is played, fetched as it is, may come frames after
-- the move it shows (0.36 s on a busy PC), and she stands in her idle meanwhile. False while it has no rig.
function EnemiesController.LoadClip(instanceId: number, name: string): boolean
	return namedTrack(instanceId, name) ~= nil
end

function EnemiesController.StopClip(instanceId: number, name: string, fade: number?)
	local track = namedTrack(instanceId, name)
	if track then stop(track, fade or Tune.CLIP_FADE) end
end

-- Every clip `instanceId` plays over its idle and its walk stopped, blended out over the pose on screen: a move broken off.
function EnemiesController.StopMoves(instanceId: number)
	local entity = EnemyWorldRef:Search(instanceId)
	local model = if entity then EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel? else nil
	local tracks = if model then modelTracks[model] else nil
	if not model or not tracks then return end
	Loops.BrokeAt[model] = os.clock()
	for _, track in tracks do
		if track.Priority.Value >= ATTACK_PRIORITY.Value then stop(track, Tune.CLIP_FADE) end
	end
end

-- The blend rig `model` was given this frame (its Death begun, say) takes `seconds` instead: one far off its rest pose is not whipped
-- into what begins at it.
function EnemiesController.SoftenBlend(model: TData.TEnemyModel, seconds: number)
	local blend = blends[model]
	if blend and blend.IsPending then blend.Seconds = seconds end
end

-- The clip of its set boss `instanceId` dies by instead of its Death, from what it was in the middle of (BossController's GiantClips); nil: its Death.
EnemiesController.DeathOf = nil :: ((instanceId: number) -> string?)?

-- Body `instanceId` (a boss) stands and walks by clips `idle` and `walk` of its set from now on, the walk's made for
-- `walkSpeed` studs a second; nil for its own again. What it plays now is blended over to them.
function EnemiesController.SetGait(instanceId: number, idle: string?, walk: string?, walkSpeed: number?)
	local entity = EnemyWorldRef:Search(instanceId)
	local enemyData = if entity then EnemyWorld:get(entity, Components.Data) else nil
	local model = if entity then EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel? else nil
	if not enemyData then return end
	local clips = clipsById[enemyData.Id] or EnemiesCore.GetClips(enemyData)
	local was = Tomb.Gaits[instanceId]
	local wasIdle = if was and was.Idle then was.Idle else clips.Idle
	local wasWalk = if was and was.Walk then was.Walk else clips.Walk
	local gait = if idle and walk
		then { Idle = clips.Named[idle], Walk = clips.Named[walk], WalkSpeed = walkSpeed or 1 }
		else nil
	Tomb.Gaits[instanceId] = gait

	local newIdle = if gait and gait.Idle then gait.Idle else clips.Idle
	local tracks = if model then modelTracks[model] else nil
	if not model or not tracks or not isShown[instanceId] then return end
	-- The loop starts the walk again as the new one the next time it asks (isWalking).
	local walkTrack = if wasWalk then tracks[wasWalk] else nil
	if walkTrack and playingTracks[walkTrack] then stop(walkTrack, Tune.LOCOMOTION_FADE) end
	isWalking[instanceId] = nil
	if wasIdle == newIdle or not newIdle then return end
	local idleTrack = if wasIdle then tracks[wasIdle] else nil
	if idleTrack then stop(idleTrack, Tune.LOCOMOTION_FADE) end
	play(getTrack(model, newIdle, IDLE_PRIORITY, true), Tune.LOCOMOTION_FADE)
end

-- The loop `name` body `instanceId` is playing runs at `speed` times its own from now on (a heart beating quicker), on
-- the match's clock still.
function EnemiesController.PaceClip(instanceId: number, name: string, speed: number)
	local track = EnemiesController.GetTrack(instanceId, name)
	if not track or not playingTracks[track] or trackSpeeds[track] == speed then return end
	trackSpeeds[track] = speed
	track:AdjustSpeed(speed * clipScale)
end

-- Keeps body `instanceId` posed by its clips however far it stands (`isKept`): one dug in or shut away would stand
-- there in its mesh's rest pose. Only for a handful.
function EnemiesController.KeepPosed(instanceId: number, isKept: boolean)
	EnemiesController.Creatures.Kept[instanceId] = if isKept then true else nil
end

-- The track of clip `name` on the body's rig if it is loaded (played once), for reading where it is.
function EnemiesController.GetTrack(instanceId: number, name: string): AnimationTrack?
	local entity = EnemyWorldRef:Search(instanceId)
	local model = if entity then EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel? else nil
	local enemyData = if entity then EnemyWorld:get(entity, Components.Data) else nil
	local tracks = if model then modelTracks[model] else nil
	if not tracks or not enemyData then return nil end
	local clips = clipsById[enemyData.Id]
	local animation = if clips then clips.Named[name] else nil
	return if animation then tracks[animation] else nil
end

-- A rig's blend forgotten: its next body starts one of its own.
local function forgetBlend(model: TData.TEnemyModel)
	local blend = blends[model]
	if not blend then return end
	steppingBlends[blend] = nil
	unscaledBlends[blend] = nil
	blends[model] = nil
end

-- A rig's loaded tracks and its blend forgotten (it is going, or its Animator was).
local function forgetTracks(model: TData.TEnemyModel)
	local tracks = modelTracks[model]
	if tracks then
		for _, track in tracks do
			playingTracks[track] = nil
			trackSpeeds[track] = nil
			unscaledTracks[track] = nil
			leglessTracks[track] = nil
			trackModels[track] = nil
		end
		modelTracks[model] = nil
	end
	forgetBlend(model)
end

function Swap.StepDoomed()
	Swap.DestroysLeft = Tune.MAX_DESTROYED_PER_FRAME
	while Swap.DestroysLeft > 0 do
		local model = table.remove(Swap.Doomed)
		if not model then return end
		Swap.DestroysLeft -= 1
		model:Destroy()
	end
end

-- A rig going for good: its tracks forgotten, the instance (and its Highlight) destroyed. A nuke or a blast kills
-- hundreds in a frame, whose instances all going in it held a phone 0.4 s: past a few a frame a rig is only put out of
-- sight, its Highlight's slot freed, and goes on a later one.
local function destroyRig(model: TData.TEnemyModel)
	local isPutOff = Swap.DestroysLeft <= 0 and rigHomes[model] ~= nil
	-- Stopped first: a clip still playing writes Root back.
	if isPutOff then stopAll(model) end
	local home = rigHomes[model]
	if home then
		homeUse[home] -= 1
		rigHomes[model] = nil
		rootShifts[model.PrimaryPart.Root] = nil
	end
	forgetTracks(model)
	bossRigs[model] = nil
	Loops.BrokeAt[model] = nil
	rigData[model] = nil
	rigKeys[model] = nil
	rigBones[model] = nil
	if not isPutOff then
		Swap.DestroysLeft -= 1
		model:Destroy()
		return
	end

	model.PrimaryPart.Root.Transform = FAR_AWAY_CFRAME
	local highlight = model:FindFirstChild("Flash")
	if highlight then highlight:Destroy() end
	table.insert(Swap.Doomed, model)
end

-- The outline of the last few, seen through walls so they can be found. Off, the Flash is back to a hit flash.
local function setMarked(highlight: Highlight, isMarked: boolean)
	highlight.OutlineTransparency = if isMarked then Tune.LAST_OUTLINE_TRANSPARENCY else 1
	highlight.DepthMode = if isMarked then Enum.HighlightDepthMode.AlwaysOnTop else Enum.HighlightDepthMode.Occluded
end

-- Lights a body's own Highlight in `color` for as long as it lives and outlines it in it through walls (a cursed body,
-- EventsController.Totem), or takes that off with nil. Asked before its rig is out of the queue, the rig is given it
-- then. Nothing here may add a Highlight (EnemiesCore.MAX_ALIVE).
function EnemiesController.SetGlow(instanceId: number, color: Color3?)
	ownGlows[instanceId] = color
	local highlight = flashHighlights[instanceId]
	if not highlight then return end
	glowing[instanceId] = color
	alwaysMarked[instanceId] = if color then true else nil
	if color then
		highlight.OutlineColor = color
		setMarked(highlight, true)
		highlight.OutlineTransparency = Tune.TREASURE_OUTLINE_TRANSPARENCY
	else
		setMarked(highlight, isMarkingLast)
	end
	if stiffYaws[instanceId] or tints[instanceId] then return end
	highlight.FillColor = color or Tune.FLASH_COLOR
	if not flashTarget[instanceId] then
		highlight.FillTransparency = if color then BossesCore.GLOW_TRANSPARENCY else 1
	end
end

-- Whether a type's rigs are parked for reuse: never a boss's (its scenes hold its rig), a body on leg IK (its legs'
-- state is its own) or one that never walks (an egg sac, hidden and shown again by its boss's scenes on a timer).
local function isReusable(enemyData: TData.TEnemy): boolean
	return not enemyData.IsBoss and not enemyData.Boss and not enemyData.HasLegIK and enemyData.BaseMovementSpeed > 0
end

-- A rig's bones, found once.
function Swap.BonesOf(model: TData.TEnemyModel): { Bone }
	local bones = rigBones[model]
	if bones then return bones end
	local found = {}
	for _, item in model.PrimaryPart:GetDescendants() do
		if item:IsA("Bone") then table.insert(found, item) end
	end
	rigBones[model] = found
	return found
end

-- A rig at rest for its next body, where it is in the hierarchy (what costs nothing): its clips stopped at once (a
-- stopped track writes no bone), Root far away, its Highlight resting. Its bones stay as it died, out of sight, until a
-- body takes it (attachRig): written here, a wiped crowd's all fell in the frames it died in. A ragdoll took its Animator
-- away: a new one is free to add (measured), its tracks loaded again as the next body asks for them.
local function parkRig(model: TData.TEnemyModel)
	stopAll(model)
	forgetBlend(model)
	if not model:FindFirstChild("AnimationController") then
		forgetTracks(model)
		local controller = Instance.new("AnimationController")
		Instance.new("Animator").Parent = controller
		controller.Parent = model
	end

	model.PrimaryPart.Root.Transform = FAR_AWAY_CFRAME

	-- A plain rig (Swap) has none to rest.
	local highlight = model:FindFirstChild("Flash") :: Highlight?
	if not highlight then return end
	highlight.FillColor = Tune.FLASH_COLOR
	highlight.FillTransparency = 1
	highlight.Enabled = true
	setMarked(highlight, false)
end

-- A rig with a Highlight made a plain one of its type (Swap), its slot free: true when there is room for one more.
-- Destroyed instead, the next body far off had another cloned for it, dozens a second as a crowd came in.
function Swap.TakeFlash(model: TData.TEnemyModel, key: number): boolean
	local flash = model:FindFirstChild("Flash")
	local plain = parked[-key]
	if key < 0 or not flash or not templates[-key] then return false end
	if plain and #plain >= Tune.PARKED_PER_TYPE then return false end
	flash:Destroy()
	highlightCount -= 1
	rigKeys[model] = -key
	return true
end

-- A rig its body is done with: parked for the next of its type, or destroyed (a type never reused, a body still seen
-- through, one whose Highlight gave way, a full pool). `hasFlash`: its Highlight is still parented and counted.
local function retireRig(model: TData.TEnemyModel, hasFlash: boolean)
	local enemyData = rigData[model]
	local mesh = model.PrimaryPart
	local key = rigKeys[model] or (if enemyData then enemyData.Id else nil)
	local pool = if key then parked[key] else nil
	-- A plain rig (Swap) holds no slot, so more of them are kept.
	local isPlain = key ~= nil and key < 0
	if hasFlash and key and pool and #pool >= Tune.PARKED_FLASH_PER_TYPE and Swap.TakeFlash(model, key) then
		hasFlash, isPlain = false, true
		key = -key
		pool = parked[key]
	end
	local most = if isPlain then Tune.PARKED_PER_TYPE else Tune.PARKED_FLASH_PER_TYPE
	local isKept = (hasFlash or isPlain)
		and enemyData ~= nil
		and isReusable(enemyData)
		and (isPlain or model:FindFirstChild("Flash") ~= nil)
		and mesh.Transparency == 0
		and mesh.LocalTransparencyModifier == 0
		and (pool == nil or #pool < most)
	if not enemyData or not isKept then
		if hasFlash then
			highlightCount -= 1
		end
		destroyRig(model)
		return
	end

	if not pool then
		pool = {}
		parked[key :: number] = pool
	end
	parkRig(model)
	table.insert(pool, model)
end

-- A parked rig destroyed for the Highlight slot it holds: true when there was one.
local function evictParked(): boolean
	for key, pool in parked do
		-- A plain rig's pool (Swap) frees no slot.
		if key < 0 then continue end
		local model = table.remove(pool)
		if not model then continue end
		if Swap.TakeFlash(model, key) then
			local plain = parked[-key] or {}
			parked[-key] = plain
			table.insert(plain, model)
			return true
		end
		highlightCount -= 1
		destroyRig(model)
		return true
	end
	return false
end

-- The corpse nearest `feet` (a body's as the server had them), within `reach`, to be spun in silk (the Queen's Fangs:
-- EquipmentTricksController's Local.TBody): one falling by its limbs, or a creature in its Death clip. It falls on as it was
-- until it is released, when it is gone whole. nil when none is near (it burst, was killed off screen, past the corpse cap).
function EnemiesController.HoldCorpse(feet: Vector3, reach: number)
	-- Looked for round its middle, a little over its feet.
	local at = feet + Vector3.yAxis * 2
	local best = reach * reach
	local found: TCorpse?, clipped: TClipCorpse? = nil, nil
	local function isNearer(offset: Vector3): boolean
		local distance = offset.X * offset.X + offset.Z * offset.Z
		if distance > best or math.abs(offset.Y) > reach then return false end
		best = distance
		return true
	end
	for _, corpse in corpses do
		if isNearer(Ragdoll.Center(corpse.body) - at) then found = corpse end
	end
	for _, corpse in clipCorpses do
		-- A boss's own end is never eaten.
		if corpse.flight or corpse.sinkDepth > Tune.CORPSE_TAKE_TALLEST then continue end
		if isNearer(corpse.root.TransformedWorldCFrame.Position - at) then
			found, clipped = nil, corpse
		end
	end

	local model = if found then found.model elseif clipped then clipped.model else nil
	if not model then return nil end
	local height = if found then found.rig.shape.HeadTop + found.rig.shape.TorsoCenter.Y else model:GetExtentsSize().Y
	return {
		Height = height,
		Frame = function(): CFrame
			if found then return Ragdoll.TorsoFrame(found.body) * CFrame.new(0, height / 2, 0) end
			local stood = (clipped :: TClipCorpse).root.TransformedWorldCFrame.Position
			return CFrame.new(stood.X, feet.Y + height / 2, stood.Z)
		end,
		Release = function()
			local list: { any } = if found then corpses else clipCorpses
			local index = table.find(list, found or clipped)
			if not index then return end
			retireRig(model, list[index].highlight ~= nil)
			list[index] = list[#list]
			list[#list] = nil
		end,
	}
end

-- Takes every corpse away at once, for behind a cut: a held match (a boss's intro) holds their fall too, and one
-- caught in the air would hang there for as long as it lasts.
function EnemiesController.ClearCorpses()
	for _, corpse in corpses do
		retireRig(corpse.model, corpse.highlight ~= nil)
	end
	table.clear(corpses)

	for _, corpse in clipCorpses do
		retireRig(corpse.model, corpse.highlight ~= nil)
	end
	table.clear(clipCorpses)
end

-- Takes away the body lying in its Death clip nearest `at`, within `reach`, for a prop laid in its place (the
-- tutorial's T-Rex left as his fossil heap where he fell). Whether there was one.
function EnemiesController.TakeCorpse(at: Vector3, reach: number): boolean
	local nearest, nearestDistance = 0, reach
	for index, corpse in clipCorpses do
		local distance = (corpse.frame.Position - at).Magnitude
		if distance <= nearestDistance then
			nearest, nearestDistance = index, distance
		end
	end
	if nearest == 0 then return false end
	local corpse = clipCorpses[nearest]
	retireRig(corpse.model, corpse.highlight ~= nil)
	clipCorpses[nearest] = clipCorpses[#clipCorpses]
	clipCorpses[#clipCorpses] = nil

	return true
end

-- What a rig's Root.Transform adds for its home (homeRig): nothing for a rig at the origin.
local function shiftOf(root: Bone): Vector3
	return rootShifts[root] or Vector3.zero
end

-- Anchors a rig not yet parented at a home far from the other homes, so whatever changes on it rebuilds only its
-- home's cluster. A boss and a body on leg IK stay at the origin: their scenes and legs read Root.Transform as the
-- world CFrame.
local function homeRig(model: TData.TEnemyModel, enemyData: TData.TEnemy)
	if enemyData.IsBoss or enemyData.Boss or enemyData.HasLegIK or rigHomes[model] then return end
	-- A home with room and rigs in it first, so the homes in use stay few.
	local started = nil
	for index, used in homeUse do
		if used > 0 and used < Tune.RIGS_PER_HOME then
			started = index
			break
		end
	end
	local home = started or table.find(homeUse, 0)
	-- Every home full: anchored at the origin, sharing its cluster.
	if not home then return end

	homeUse[home] += 1
	rigHomes[model] = home
	local root = model.PrimaryPart.Root
	-- Half a step off the grid's lines, so no home is the origin.
	local row = Tune.HOME_ROW
	local column, line = (home - 1) % row, (home - 1) // row
	local at = Vector3.new(column - row / 2 + 0.5, 0, line - row / 2 + 0.5) * Tune.HOME_SPACING
	rootShifts[root] = root.WorldCFrame:VectorToObjectSpace(-at)
	-- Every part, not the mesh alone: unparented, a rig's welds (a second part on its SkinJoint) carry nothing along.
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame += at
		end
	end
end

local function attachRig(
	entity: jecs.Entity<any>,
	instanceId: number,
	enemyData: TData.TEnemy,
	model: TData.TEnemyModel,
	isParked: boolean
)
	local bone = model.PrimaryPart.Root
	-- Out of the pose its last body died in (parkRig).
	if isParked then
		for _, posed in Swap.BonesOf(model) do
			posed.Transform = CFrame.identity
		end
	end
	-- None on a plain rig (Swap): the body shows no flash, glow or outline until it comes near.
	local highlight = model:FindFirstChild("Flash") :: Highlight?
	if highlight then
		flashHighlights[instanceId] = highlight
		-- A parked rig of the type may have worn another body's glow (SetGlow): its outline's colour is set every time.
		local ownGlow = ownGlows[instanceId]
		local treasure = enemyData.Treasure
		highlight.OutlineColor = ownGlow or (if treasure then treasure.Color else Tune.LAST_OUTLINE_COLOR)
		if treasure or ownGlow then
			alwaysMarked[instanceId] = true
			setMarked(highlight, true)
			highlight.OutlineTransparency = Tune.TREASURE_OUTLINE_TRANSPARENCY
		elseif isMarkingLast and not enemyData.Boss then
			setMarked(highlight, true)
		end
		local glow = ownGlow or enemyData.Glow
		if glow then
			glowing[instanceId] = glow
			highlight.FillColor = glow
			highlight.FillTransparency = BossesCore.GLOW_TRANSPARENCY
		end
		-- A debuff taken while it wore a plain rig (SetTint) shows on this one.
		local tint = tints[instanceId]
		if tint then
			highlight.FillColor = tint.Color
			highlight.FillTransparency = tint.Transparency
		end
	end
	-- Parked, not placed: the render loop reads the far-away CFrame as "coming into view" and snaps it onto its
	-- live position on this same frame, or leaves it parked at no cost if it is off screen.
	bone.Transform = FAR_AWAY_CFRAME

	-- Parented once fully built, so Workspace sees one hierarchy event carrying the highlight with it
	-- (performance/14: attaching a Highlight to a model already rendering is the dearest order). A parked rig is
	-- there already, its Highlight counted; a new one takes a parked rig's slot when there is no other.
	rigData[model] = enemyData
	rigKeys[model] = rigKeyOf(enemyData, instanceId)
	if not isParked then
		if highlight and highlightCount >= Tune.MAX_HIGHLIGHTS then evictParked() end
		homeRig(model, enemyData)
		model.Parent = EnemiesFolder
		if highlight then
			highlightCount += 1
		end
	end

	-- Loaded, not played: a playing track on a parked body walks its root back to the model origin. The loop starts
	-- them the frame the body is first shown.
	local clips = EnemiesCore.GetClips(enemyData)
	if enemyData.IsBoss then bossRigs[model] = true end
	if clips.Idle then getTrack(model, clips.Idle, IDLE_PRIORITY, true) end
	if clips.Walk then getTrack(model, clips.Walk, WALK_PRIORITY, true) end
	jecs.bulk_insert(EnemyWorld, entity, { Components.Bone, Components.Model }, { bone, model })
	EnemyWorld:set(entity, Components.CFrame, FAR_AWAY_CFRAME)
	if enemyData.HasLegIK then
		local legs = spiderLegs.New(model, model.PrimaryPart, bone)
		if legs then legRigs[instanceId] = legs end
	end
end

-- Whether a body should wear a rig with a Highlight: one that never swaps (a boss, legs on IK, a body that never
-- walks), the one body worth chasing (a treasure's, a cursed one's: outlined wherever they are), or one within the
-- radius while slots are free.
function Swap.Wears(instanceId: number, enemyData: TData.TEnemy): boolean
	if not isReusable(enemyData) or enemyData.Treasure or ownGlows[instanceId] then return true end
	if highlightCount >= Tune.MAX_HIGHLIGHTS - Tune.HIGHLIGHT_MARGIN then return false end
	local at = positions[instanceId]
	if not at then return false end
	local dx, dy, dz = at.X - cameraX, at.Y - cameraY, at.Z - cameraZ

	return dx * dx + dy * dy + dz * dz <= Swap.RadiusSq
end

-- Gives out this frame's bodies and returns what is left of the clone budget for the refill. Getting a rig is queued
-- apart from the spawn so a round arriving costs a few clones a frame instead of a spike; a body killed before its
-- turn never gets one.
local function drainRigQueue(cloneBudget: number): number
	if rigQueueHead > rigQueueTail then
		if rigQueueTail > 0 then
			table.clear(rigQueue)
			rigQueueHead = 1
			rigQueueTail = 0
		end
		return cloneBudget
	end

	local rigs = Tune.MAX_RIGS_PER_FRAME
	while rigQueueHead <= rigQueueTail and rigs > 0 do
		local instanceId = rigQueue[rigQueueHead]
		local entity = EnemyWorldRef:Search(instanceId)
		local enemyData = if entity then EnemyWorld:get(entity, Components.Data) else nil
		-- Gone before its body came out of the queue, or already given one: nothing to do.
		if not entity or not enemyData or EnemyWorld:has(entity, Components.Model) then
			rigQueue[rigQueueHead] = nil
			rigQueueHead += 1
			continue
		end

		local key = rigKeyOf(enemyData, instanceId)
		if not Swap.Wears(instanceId, enemyData) then key = -key end
		local template = getTemplate(enemyData, key)
		local reserve = reserveFor(key)
		-- A parked rig first: taking it back costs nothing.
		local pool = parked[key]
		local model: TData.TEnemyModel? = if pool then table.remove(pool) else nil
		local isParked = model ~= nil
		if not isParked then
			local ready = #reserve
			if ready > 0 then
				model = reserve[ready]
				reserve[ready] = nil
			elseif template and cloneBudget > 0 then
				cloneBudget -= 1
				model = template:Clone()
			elseif template then
				-- Nothing ready and no clone left this frame: the rest waits a frame.
				break
			end
		end

		rigQueue[rigQueueHead] = nil
		rigQueueHead += 1
		rigs -= 1
		if model then attachRig(entity, instanceId, enemyData, model, isParked) end
	end

	return cloneBudget
end

-- Bodies parked by the dead are as ready as the reserve's, and count toward its target.
local function refillReserves(cloneBudget: number)
	local isFighting = EnemiesController.Count > 0
	local startedAt = os.clock()
	if isFighting and startedAt < Swap.RefillAt then return end
	cloneBudget = math.min(cloneBudget, if isFighting then 1 else Tune.MAX_RESERVE_CLONES_PER_FRAME)
	if cloneBudget <= 0 then return end
	for dataId, reserve in reserves do
		local template = templates[dataId]
		if not template then continue end
		local pool = parked[dataId]
		local count = #reserve + if pool then #pool else 0
		while count < Tune.RESERVE_TARGET and cloneBudget > 0 do
			count += 1
			reserve[#reserve + 1] = template:Clone()
			cloneBudget -= 1
			local ended = os.clock()
			Swap.RefillAt = ended + (ended - startedAt) * Tune.RESERVE_REST
		end

		if cloneBudget <= 0 then return end
	end
end

-- Whether a body plays its clips, is driven, set stiff or mid-flash: it keeps its rig until that is over.
function Swap.IsBusy(instanceId: number): boolean
	return isAnimated[instanceId]
		or flashTarget[instanceId] ~= nil
		or stiffYaws[instanceId] ~= nil
		or drivers[instanceId] ~= nil
end

-- `instanceId`'s body takes a rig of the other kind (Swap), put where it stands by its Root alone: one with a Highlight
-- (`toFlash`) or a plain one. Only a body at rest swaps: one playing its clips, climbing out or going under, driven,
-- set stiff, hidden or mid-flash keeps its rig. Taken from the parked and the reserves, never a clone of its own: the
-- refill builds them. Returns whether it swapped.
function Swap.Rig(instanceId: number, toFlash: boolean): boolean
	if Swap.IsBusy(instanceId) then return false end
	local entity = EnemyWorldRef:Search(instanceId)
	local enemyData = if entity then EnemyWorld:get(entity, Components.Data) else nil
	local old = if entity then EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel? else nil
	if not entity or not enemyData or not old then return false end
	local hasFlash = (flashHighlights[instanceId] :: Highlight?) ~= nil
	if hasFlash == toFlash or not isReusable(enemyData) then return false end
	if Tomb.RisingFrom[instanceId] or Tomb.BurrowingFrom[instanceId] then return false end
	if EnemiesController.Hidden[instanceId] ~= nil then return false end
	if toFlash and highlightCount >= Tune.MAX_HIGHLIGHTS and not evictParked() then return false end

	local key = rigKeyOf(enemyData, instanceId)
	if not toFlash then key = -key end
	if not getTemplate(enemyData, key) then return false end
	local pool = parked[key]
	local model: TData.TEnemyModel? = if pool then table.remove(pool) else nil
	local isParked = model ~= nil
	if not model then model = table.remove(reserveFor(key)) end
	if not model then return false end

	-- Drawn again from its packet this frame: the old rig goes to rest, the new one comes in from far away.
	isShown[instanceId] = nil
	isWalking[instanceId] = nil
	flashHighlights[instanceId] = nil
	retireRig(old, hasFlash)
	attachRig(entity, instanceId, enemyData, model, isParked)

	return true
end

-- Sorts every rigged body near (drawn, within the radius) or far one frame in SWAP_STRIDE and rescales the radius to
-- the slots free (the animated radius's way), then swaps a few: bodies letting a Highlight go first, so the slot is
-- there for one coming near. A body off the screen keeps its Highlight while slots are spare: turned back to, it plays
-- its clips at once and could not take one again (30 of 150 in view had one after a turn round, 2026-12-25).
function Swap.Step()
	Swap.ShownLeft = Tune.MAX_SHOWN_SWAPS_PER_FRAME
	if renderFrame % Tune.SWAP_STRIDE == 0 then
		local radiusSq = Swap.RadiusSq
		local wanted, worn, lacking = 0, 0, 0
		local undrawn = Swap.Undrawn
		table.clear(undrawn)
		for _, cf, _, instanceId, enemyData in RiggedQuery do
			if not isReusable(enemyData) or enemyData.Treasure or ownGlows[instanceId] then continue end
			local hasFlash = (flashHighlights[instanceId] :: Highlight?) ~= nil
			if hasFlash then
				worn += 1
			end
			local at = positions[instanceId]
			if not at then continue end
			local dx, dy, dz = at.X - cameraX, at.Y - cameraY, at.Z - cameraZ
			-- Those drawn come first: bodies out of view (parked far away) held 180 of the slots while 57 in view had them
			-- (Studio at 740, 2026-12-20).
			local isNear = dx * dx + dy * dy + dz * dz <= radiusSq
			if cf.Position.X == FAR_AWAY_X then
				if hasFlash and isNear then
					table.insert(undrawn, instanceId)
					continue
				end
				isNear = false
			end
			if isNear then
				wanted += 1
			end
			if isNear == hasFlash or Swap.Queued[instanceId] or Swap.IsBusy(instanceId) then continue end
			if isNear then
				lacking += 1
			end
			Swap.Queued[instanceId] = true
			table.insert(if isNear then Swap.ToFlash else Swap.ToPlain, instanceId)
		end

		-- Every slot not worn by a body that swaps is taken already: corpses, parked rigs, bosses, treasures.
		local free = math.max(Tune.MAX_HIGHLIGHTS - Tune.HIGHLIGHT_MARGIN - (highlightCount - worn), 0)
		for index = 1, math.min(#undrawn, math.max(lacking, Tune.SHOWN_SPARE) - (free - worn)) do
			local instanceId = undrawn[index]
			if Swap.Queued[instanceId] then continue end
			Swap.Queued[instanceId] = true
			table.insert(Swap.ToPlain, instanceId)
		end
		if wanted > free then
			radiusSq *= free / wanted
		elseif wanted < free * Tune.ANIMATED_REGROW then
			local least = Tune.MIN_FLASH_RADIUS * Tune.MIN_FLASH_RADIUS
			radiusSq = math.max(radiusSq, least) * Tune.ANIMATED_GROWTH
		end
		Swap.RadiusSq = math.min(radiusSq, Swap.MostSq)
	end

	local swaps, tries = Tune.MAX_SWAPS_PER_FRAME, Tune.MAX_SWAP_TRIES_PER_FRAME
	for _, queue in Swap.InOrder do
		while swaps > 0 and tries > 0 do
			local instanceId = table.remove(queue)
			if not instanceId then break end
			tries -= 1
			Swap.Queued[instanceId] = nil
			if Swap.Rig(instanceId, queue == Swap.ToFlash) then
				swaps -= 1
			end
		end
	end
end

-- ============================== Lifecycle ==============================
local function forgetId(instanceId: number)
	positions[instanceId] = nil
	yaws[instanceId] = nil
	moving[instanceId] = nil
	lastUpdate[instanceId] = nil
	targetCFrames[instanceId] = nil
	targetBuiltFrom[instanceId] = nil
	targetBuiltYaw[instanceId] = nil
	isWalking[instanceId] = nil
	isShown[instanceId] = nil
	isAnimated[instanceId] = nil
	flashTarget[instanceId] = nil
	flashEndsAt[instanceId] = nil
	flashFrom[instanceId] = nil
	flashHighlights[instanceId] = nil
	flinchStartedAt[instanceId] = nil
	flinchAway[instanceId] = nil
	hitSoundAt[instanceId] = nil
	Tomb.RisingFrom[instanceId] = nil
	Tomb.Climbing[instanceId] = nil
	Tomb.ClimbedOn[instanceId] = nil
	Tomb.BurrowingFrom[instanceId] = nil
	Tomb.Diving[instanceId] = nil
	Tomb.Feet.Remove(instanceId)
	Tomb.RiseCues.Stop(instanceId)
	Tomb.BodyCues.Stop(Tomb.Cues, instanceId)
	mummyMoves.Forget(instanceId)
	stiffYaws[instanceId] = nil
	walkPaces[instanceId] = nil
	glowing[instanceId] = nil
	ownGlows[instanceId] = nil
	alwaysMarked[instanceId] = nil
	tints[instanceId] = nil
	drivers[instanceId] = nil
	hushed[instanceId] = nil
	EnemiesController.Hidden[instanceId] = nil
	EnemiesController.Creatures.Kept[instanceId] = nil
	legRigs[instanceId] = nil
	EnemiesController.Bosses[instanceId] = nil
	EnemiesController.BossStates[instanceId] = nil
	EnemiesController.GiantParts[instanceId] = nil
	Tomb.Gaits[instanceId] = nil
	Tomb.Taken[instanceId] = nil
	Tomb.Stowed[instanceId] = nil
end

-- The floor height under a point: the arena only (never an enemy, which all sit at the origin). Off the arena, or
-- in a place with none, `fallback`.
local function probeFloor(at: Vector3, fallback: number): number
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return fallback end
	if arena ~= floorArena then
		floorArena = arena
		floorParams.FilterDescendantsInstances = { arena }
	end

	local hit = Workspace:Raycast(
		at + Vector3.new(0, Tune.FLOOR_PROBE_UP, 0),
		Vector3.new(0, -Tune.FLOOR_PROBE_DOWN, 0),
		floorParams
	)
	return if hit then hit.Position.Y else fallback
end

-- Where a character stands, or nil for nobody (id 0) or one that has no body. A volley reads it once for all its hits.
local function characterPosition(characterId: number): Vector3?
	local entity = WorldRef:Search(characterId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	local root = if character then character.PrimaryPart else nil
	return if root then root.Position else nil
end

-- The spell `attackerId`'s blows are (TGun.Spell: "Flask" the Potion Flask's, "Fireball" the Fireball's), or nil:
-- every blow of one holding it is.
local function spellOf(attackerId: number): string?
	local entity = WorldRef:Search(attackerId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	local tool = if character then character:FindFirstChildOfClass("Tool") else nil
	local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
	return if gun then gun.Spell else nil
end

-- Away from the attacker, or backwards off the body's own facing when it is unknown or on top of the body.
local function knockDirection(from: Vector3?, at: Vector3, facing: CFrame): Vector3
	local away = if from then at - from else -facing.LookVector
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.1 then away = Vector3.new(-facing.LookVector.X, 0, -facing.LookVector.Z) end
	local spread = rad(Tune.KNOCK_SPREAD_DEG) * (random() * 2 - 1)
	return CFrame.Angles(0, spread, 0):VectorToWorldSpace(away.Unit)
end

-- Turns a killed body into a falling one: its pose read off its bones as the clip left it, its Animator removed so
-- nothing writes them again, and the ragdoll started from there. nil when the rig cannot ragdoll.
local function startRagdoll(
	model: TData.TEnemyModel,
	enemyData: TData.TEnemy,
	killerPosition: Vector3?,
	cframe: CFrame,
	launch: launches.TLaunch?
): TCorpse?
	local rig = ragdollRigs[rigKeys[model] or enemyData.Id]
	if not rig then return nil end

	local root = model.PrimaryPart.Root
	local torso = root:FindFirstChild("Torso") :: Bone
	local limbs = table.create(4)

	for i, name in LIMB_NAMES do
		limbs[i] = torso:FindFirstChild(name) :: Bone
	end

	-- Rest -> world for each segment as posed now (the transforms the last frame wrote).
	local rootFrame = rig.rootRest * (root.Transform - shiftOf(root)) * rig.rootRestInverse
	local torsoFrame = rootFrame * rig.torsoRest * torso.Transform * rig.torsoRestInverse
	local limbFrames = table.create(4)

	for i, bone in limbs do
		limbFrames[i] = torsoFrame * rig.limbRest[i] * bone.Transform * rig.limbRestInverse[i]
	end

	stopAll(model)
	model.AnimationController:Destroy()
	-- The torso's pose is folded into Root's from here on.
	torso.Transform = CFrame.identity

	local center = torsoFrame * rig.shape.TorsoCenter
	local blastAt, closeness, burn, lift = blasts.Near(center)
	local direction = knockDirection(blastAt or killerPosition, center, cframe)
	local speed = Tune.KNOCK_SPEED * rig.scale * (0.85 + random() * 0.3)
	local velocity, topVelocity = direction * (speed * Tune.KNOCK_BASE_SHARE), direction * speed
	if blastAt then
		local force = (Tune.BLAST_LEAST + (1 - Tune.BLAST_LEAST) * closeness) * (0.85 + random() * 0.3)
		velocity = (direction * Tune.BLAST_OUT + Vector3.yAxis * (Tune.BLAST_UP * lift)) * force
		topVelocity = direction * (Tune.BLAST_TIP * force)
	end
	-- A body the Spatula batted leaves on its flight (launches), tumbling head over heels along it.
	if launch then
		local flight = launch.Flight
		velocity = flight.Way * flight.Speed + Vector3.yAxis * flight.Up
		topVelocity = flight.Way * (flight.Speed * Tune.BAT_TIP)
	end
	local corpse = table.clone(CORPSE_STUB)
	corpse.model = model
	corpse.rig = rig
	corpse.root = root
	corpse.limbs = limbs
	corpse.body =
		Ragdoll.Start(rig.shape, torsoFrame, limbFrames, velocity, topVelocity, probeFloor(center, cframe.Position.Y))
	corpse.probedAt = center
	if launch then corpse.gravity = launch.Flight.Gravity end
	-- A blast of fire (a fireball's) throws it burning, and it chars to embers instead of ash.
	if burn and not launch then
		corpse.ashColor = burn.AshColor
		burn.OnThrown(corpse.body)
	end
	return corpse
end

-- Turns a killed body into one falling as its Death clip has it, in the ground frame it died in. Everything else it
-- was playing stops, so the fall is the clip's alone.
-- What both kinds of corpse carry for their Highlight.
type TCorpseFlash = {
	highlight: Highlight?,
	flashRemaining: number,
	ashShare: number,
	ashColor: Color3?,
	white: number?,
}

-- A corpse's Highlight: the killing blow's white flash, then the ash coming over it. Over budget a parked rig gives way
-- first, then this, never a living body's.
local function stepCorpseHighlight(corpse: TCorpseFlash, dt: number)
	local highlight = corpse.highlight
	if not highlight then return end
	if highlightCount > Tune.MAX_HIGHLIGHTS and not evictParked() then
		highlight:Destroy()
		corpse.highlight = nil
		highlightCount -= 1
		return
	end

	if corpse.white then return end
	corpse.flashRemaining -= dt
	local remaining = corpse.flashRemaining
	if remaining > 0 then
		highlight.FillTransparency = 1 - remaining / Tune.FLASH_TIME
		return
	end
	if corpse.ashShare > 1 then
		corpse.ashShare = 1
		highlight.FillTransparency = 1
	end
	if corpse.ashShare >= 1 then return end
	if corpse.ashShare < 0 then highlight.FillColor = corpse.ashColor or Tune.CORPSE_ASH_COLOR end
	local share = math.min(-remaining / Tune.CORPSE_ASH_SECONDS, 1)
	corpse.ashShare = share
	highlight.FillTransparency = 1 - (1 - Tune.CORPSE_ASH_TRANSPARENCY) * share
end

local function startDeathClip(model: TData.TEnemyModel, clip: Animation, cframe: CFrame, lift: CFrame): TClipCorpse
	stopAll(model)
	local track = getTrack(model, clip, Enum.AnimationPriority.Action4, false)
	play(track, 0.1, 1)
	local corpse: TClipCorpse = {
		model = model,
		root = model.PrimaryPart.Root,
		track = track,
		frame = lift * cframe,
		rate = clipScale,
		isHeld = false,
		lingers = Tune.DEATH_LINGER,
		sunk = 0,
		sinkDepth = model:GetExtentsSize().Y + Tune.SINK_MARGIN,
		highlight = nil,
		flashRemaining = 0,
		ashShare = -1,
	}
	corpse.root.Transform = corpse.frame + shiftOf(corpse.root)
	return corpse
end

-- A boss killed by a mega dap thrown off its feet, legs going, from `cframe`: a clip corpse that never lands.
-- `floorY`: the floor it was over, which a dive draws it far under.
function Tomb.Launch(model: TData.TEnemyModel, enemyData: TData.TEnemy, cframe: CFrame, floorY: number): TClipCorpse?
	local set = clipsById[enemyData.Id]
	local clip = if set then set.Named.Charge or set.Named.PounceAir or set.Idle else nil
	local lift = groundLifts[rigKeys[model] or enemyData.Id]
	if not clip or not lift then return nil end
	local corpse = startDeathClip(model, clip, cframe, lift)
	corpse.track.Looped = true
	corpse.white = -1
	corpse.flight = Tomb.Flights.Start(cframe, EnemiesCore.AimShape(enemyData).y * 0.5, floorY)

	return corpse
end

-- A body past the corpses that fall by their limbs or their clip (a burst taking the whole crowd), standing at `cframe`:
-- it goes over in one piece, in the pose it died in, for one write a frame. Nil when enough of them are falling.
function Tomb.Topple(
	model: TData.TEnemyModel,
	enemyData: TData.TEnemy,
	cframe: CFrame,
	killerPosition: Vector3?
): TClipCorpse?
	local most = if GraphicsQualityController.IS_PHONE then Tune.TOUCH_STIFF_CORPSES else Tune.STIFF_CORPSES
	if #clipCorpses >= most * GraphicsQualityController.Scale() then return nil end
	local root = model.PrimaryPart.Root
	local pose: { [Bone]: CFrame } = {}
	for _, bone in Swap.BonesOf(model) do
		if bone ~= root then pose[bone] = bone.Transform end
	end
	stopAll(model)

	local aim = EnemiesCore.AimShape(enemyData)
	local lift = groundLifts[rigKeys[model] or enemyData.Id]
	local stood = if enemyData.IsCreature then lift * cframe else cframe * lift
	local middle = cframe.Position + Vector3.yAxis * (aim.y / 2)
	local toss, ash = Tomb.Toss.Topple(stood, middle, aim.y, aim.z, probeFloor, killerPosition)
	return {
		model = model,
		root = root,
		track = nil :: any,
		frame = stood,
		rate = 0,
		isHeld = true,
		lingers = toss.Seconds + Tune.STIFF_LINGER,
		sunk = 0,
		sinkDepth = math.min(aim.y, aim.z * 2) + Tune.SINK_MARGIN,
		highlight = nil,
		flashRemaining = 0,
		ashShare = -1,
		ashColor = ash,
		toss = toss,
		stiffPose = pose,
	}
end

-- One frame of it; true once it is a star, its rig given up.
function Tomb.StepLaunch(corpse: TClipCorpse, gameDt: number): boolean
	local frame, white, isOver = Tomb.Flights.Step(corpse.flight, gameDt)
	corpse.root.Transform = if frame
		then groundLifts[rigKeys[corpse.model]] * frame + shiftOf(corpse.root)
		else CFrame.new(FAR_AWAY_X, 0, 0)
	-- In a few steps: each write is an engine call.
	local shown = math.round(white * 10) / 10
	local highlight = corpse.highlight
	if highlight and shown ~= corpse.white then
		corpse.white = shown
		highlight.FillTransparency = 1 - shown
	end
	local rate = TimeCore.TimeScale * Tune.LAUNCH_CLIP_SPEED
	if corpse.rate ~= rate then
		corpse.rate = rate
		corpse.track:AdjustSpeed(rate)
	end
	if isOver then retireRig(corpse.model, highlight ~= nil) end

	return isOver
end

-- Drops the row. A body killed on screen ragdolls and is a corpse until it has sunk, flashing on the way down;
-- anything else is destroyed on the spot. `killerId` is nil when it was removed rather than killed, and 0 when nobody
-- killed it: that is an exploder's own blast, and a body that blew itself up has nothing left to fall. An overkill
-- leaves nothing to fall either: the body comes apart. `killerPosition` is where the killer stands, to fall away from.
-- `isMelt`: the Potion Flask killed it, and it melts whole, however hard the blow.
local function removeEnemy(
	instanceId: number,
	killerId: number?,
	isOverkill: boolean?,
	killerPosition: Vector3?,
	isMelt: boolean?
): Vector3?
	local entity = EnemyWorldRef:Search(instanceId)
	if not entity then
		forgetId(instanceId)
		return nil
	end

	-- A scene drew its end (TakeBody): it goes as one cleared away does, its rig with nothing.
	local isTaken = Tomb.Taken[instanceId] == true
	if isTaken then killerId = nil end
	local enemyData = EnemyWorld:get(entity, Components.Data)
	local model = EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel?
	local cframe = EnemyWorld:get(entity, Components.CFrame)
	local isOnScreen = cframe ~= nil and cframe.Position.X ~= FAR_AWAY_X and not isTaken
	local at = if isOnScreen then (cframe :: CFrame).Position else positions[instanceId]
	-- A bearer's standard topples away from whoever killed it, or goes with a body gone without dying.
	Tomb.Banners.Remove(instanceId, if killerId then killerPosition or at else nil, TimeCore.EnemyClock)
	-- A body set stiff has nothing loose to fall with: it breaks apart. One killed frozen through shatters.
	if stiffYaws[instanceId] and killerId then isOverkill = true end
	local isShattered = killerId ~= nil and killerId ~= 0 and freezeFx.IsFrozen(instanceId, TimeCore.EnemyClock)
	if isShattered then isOverkill = true end
	if isMelt and not stiffYaws[instanceId] then isOverkill = false end
	-- A weapon that says how what it kills leaves: thrown its own way, burst on the spot, or never burst.
	local thrown, breaks, isEaten = nil :: launches.TLaunch?, nil :: boolean?, nil :: boolean?
	if
		killerId
		and isOnScreen
		and enemyData
		and not enemyData.IsBoss
		and not stiffYaws[instanceId]
		and not isShattered
	then
		thrown, breaks, isEaten = launches.AskOf(killerId, (cframe :: CFrame).Position)
		-- Into its bricks on the spot: a kill's burst and no corpse, never an overkill's.
		if breaks ~= nil then isOverkill = false end
	end
	-- One blow over a whole crowd has more bodies to burst than a frame draws: the rest fall. None is ever only gone.
	local isBurstLess = isOverkill
		and isOnScreen
		and not isShattered
		and not stiffYaws[instanceId]
		and not EnemyImpacts.CanBurst()
	if isBurstLess then isOverkill = false end
	-- Nobody's kill is a body that blew itself up, but not one crumbling with its event, nor in a burst that takes the
	-- crowd (blasts.Takes).
	local isSomeones = killerId ~= nil
		and (killerId ~= 0 or isBurstLess or (isOnScreen and blasts.Takes(at :: Vector3)))
	-- A killing blow flashes white, whatever the body was tinted (SetTint).
	local tinted = if tints[instanceId] then flashHighlights[instanceId] else nil
	if tinted then tinted.FillColor = Tune.FLASH_COLOR end

	if model and enemyData then
		-- Its own end, whatever it was at and wherever this view was looking.
		local isLaunched = killerId ~= nil and at ~= nil and enemyData.Boss ~= nil and Tomb.IsLaunching()
		local launched = if isLaunched
			then Tomb.Launch(
				model,
				enemyData,
				if isOnScreen
					then cframe :: CFrame
					else CFrame.new(at :: Vector3) * CFrame.Angles(0, yaws[instanceId] or 0, 0),
				(positions[instanceId] or at :: Vector3).Y
			)
			else nil
		-- A set with its own fall plays it, whatever killed it (a boss, which no ragdoll can take).
		local deathClip = clipsById[enemyData.Id] and clipsById[enemyData.Id].Death
		-- A creature's own blast leaves nothing to fall, and a blow that blows it apart neither, as any body of the crowd.
		local isCreature = enemyData.IsCreature == true
		local fallOf = EnemiesController.Creatures.FallOf
		local fall = if isCreature and killerId and fallOf then fallOf(instanceId, enemyData) else nil
		local deathOf = EnemiesController.DeathOf
		if enemyData.Boss and deathOf then fall = deathOf(instanceId) end
		if fall then deathClip = clipsById[enemyData.Id].Named[fall] or deathClip end
		-- Nobody's kill is a creature's own blast, but one that comes on set rounds has none: the T-Rex's guards crumble
		-- with his shield, and a body that size never pops out of sight.
		local canFall = if isCreature
			then (isSomeones or enemyData.Visits ~= nil) and not isOverkill and #clipCorpses < Tune.CREATURE_CORPSES
			else #clipCorpses < Tune.DEATH_CORPSES
		local clipCorpse = if launched
			then launched
			elseif killerId and isOnScreen and deathClip and canFall then startDeathClip(
				model,
				deathClip,
				cframe :: CFrame,
				groundLifts[rigKeyOf(enemyData, instanceId)]
			)
			else nil
		-- A giant's stones, eyes and Heart go out one by one: no ash over them, or they are gone from the first moment.
		-- Its hands and its ending go by the clock, and the frame of the kill is a long one: so does its clip.
		if clipCorpse and enemyData.Boss and enemyData.Boss.Giant then
			clipCorpse.ashShare, clipCorpse.began = 2, TimeCore.GameClock
		end
		if clipCorpse and isCreature then
			clipCorpse.lingers = Tune.CREATURE_LINGER
			local feet = (cframe :: CFrame).Position
			if sinks.Near(feet) then
				-- Pulled under whole, as it stood.
				clipCorpse.isHeld = true
				clipCorpse.lingers = sinks.DELAY
				clipCorpse.sinkSpeed = sinks.SPEED
				clipCorpse.track:AdjustSpeed(0)
				trackSpeeds[clipCorpse.track] = 0
			else
				local aim = EnemiesCore.AimShape(enemyData)
				clipCorpse.toss, clipCorpse.ashColor = Tomb.Toss.Start(
					cframe :: CFrame,
					aim.y * 0.5,
					launches.Take(feet) or thrown,
					probeFloor,
					killerPosition,
					enemyData.Flight ~= nil
				)
			end
		end
		if clipCorpse then
			-- A body on a plain rig (Swap) falls with no flash.
			local highlight = flashHighlights[instanceId]
			if highlight then
				setMarked(highlight, false)
				highlight.FillTransparency = 0
				-- Off through a boss's dive (SetBuried).
				highlight.Enabled = true
			end
			clipCorpse.highlight = highlight
			clipCorpse.flashRemaining = Tune.FLASH_TIME
			if isMelt then
				local potion = flaskFx.PotionAt(at :: Vector3)
				clipCorpse.ashColor = if potion then flaskFx.ColorOf(potion) else Tune.MELT_COLOR
			end
			clipCorpses[#clipCorpses + 1] = clipCorpse
		end
		-- A body the Spatula batted flies whole, however hard the blow was (launches).
		local launch = if killerId
				and killerId ~= 0
				and not clipCorpse
				and isOnScreen
				and not enemyData.IsBoss
				and not stiffYaws[instanceId]
			then launches.Take((cframe :: CFrame).Position) or (if breaks then nil else thrown)
			else nil
		if launch then
			isOverkill = false
			isShattered = false
		end
		-- A body the Grasp of the Grave's palm killed is pulled under whole, as it stood (sinks).
		local isPulled = killerId ~= nil
			and killerId ~= 0
			and not clipCorpse
			and not launch
			and isOnScreen
			and not enemyData.IsBoss
			and sinks.Near((cframe :: CFrame).Position)
		if isPulled then isOverkill = false end
		-- A body that dies in a Death's Head's jaws is drawn into them whole (swallows).
		local mouth = if killerId ~= nil
				and killerId ~= 0
				and not clipCorpse
				and not launch
				and not isPulled
				and isOnScreen
				and not enemyData.IsBoss
			then swallows.Near((cframe :: CFrame).Position)
			else nil
		if mouth then isOverkill = false end
		local corpse = if isSomeones
				and not clipCorpse
				and not isOverkill
				and isOnScreen
				and not breaks
				and #corpses < Tune.MAX_CORPSES
			then startRagdoll(model, enemyData, killerPosition, cframe :: CFrame, launch)
			else nil
		if corpse and launch then launches.Fly(launch, corpse.body) end
		if
			not corpse
			and not clipCorpse
			and not breaks
			and isSomeones
			and not isOverkill
			and isOnScreen
			and isReusable(enemyData)
		then
			clipCorpse = Tomb.Topple(model, enemyData, cframe :: CFrame, killerPosition)
			if clipCorpse then
				local highlight = flashHighlights[instanceId]
				if highlight then
					setMarked(highlight, false)
					highlight.FillTransparency = 0
				end
				clipCorpse.highlight = highlight
				clipCorpse.flashRemaining = Tune.FLASH_TIME
				clipCorpses[#clipCorpses + 1] = clipCorpse
			end
		end
		if corpse and mouth then
			corpse.swallow = mouth
			corpse.swallowAge = 0
		end
		if corpse and isPulled then
			-- No fall: it goes down into the floor in the pose it died in.
			corpse.restingFrame = Ragdoll.TorsoFrame(corpse.body)
			corpse.sinkDelay = sinks.DELAY
			corpse.sinkDepth = Ragdoll.TopY(corpse.body) - corpse.body.floorY + Tune.SINK_MARGIN * corpse.rig.scale
			corpse.sinkSpeed = sinks.SPEED
		end
		if corpse then
			-- Every killing blow flashes (a kill that does not flash reads as a miss). The flash is
			-- spent by duration, so it is a corpse's Highlight that gives way when the budget is full.
			local highlight = flashHighlights[instanceId]
			if highlight then
				setMarked(highlight, false)
				highlight.FillTransparency = 0
			end
			corpse.highlight = highlight
			corpse.flashRemaining = Tune.FLASH_TIME
			if isMelt then
				local potion = flaskFx.PotionAt(at :: Vector3)
				corpse.ashColor = if potion then flaskFx.ColorOf(potion) else Tune.MELT_COLOR
			end
			corpses[#corpses + 1] = corpse
		elseif not clipCorpse then
			retireRig(model, (flashHighlights[instanceId] :: Highlight?) ~= nil)
		end

		-- The killing blow shows a hit's light with more of the body knocked off, and a body that goes on the spot a
		-- puff to hide that it popped. An overkill's burst stands in for both.
		if killerId and isOnScreen then
			local aim = EnemiesCore.AimShape(enemyData)
			local chest = (at :: Vector3) + Vector3.new(0, aim.x, 0)
			if isShattered and isOverkill then freezeFx.Shatter(instanceId) end
			if isOverkill then
				EnemyImpacts.EmitOverkill(enemyData, chest, aim, killerPosition, model.Name)
			elseif
				not (isEaten and corpse)
				and not launches.HoldBurst(
					breaks,
					EnemyImpacts.EmitKill,
					enemyData,
					chest,
					aim,
					killerPosition,
					model.Name
				)
			then
				EnemyImpacts.EmitKill(enemyData, chest, aim, killerPosition, model.Name)
				if not corpse and not clipCorpse then EnemyImpacts.EmitVanish(enemyData, chest, aim) end
				if isMelt then flaskFx.Melt(at :: Vector3) end
			end
		end
	end

	-- Before its state goes, so its kind can still ask where it was.
	if enemyData and enemyData.IsCreature then
		EnemiesController.Creatures.Removed:FireSync(instanceId, enemyData, at, killerId)
	end
	forgetId(instanceId)
	if not EnemyWorld:has(entity, Tags.Scenery) then
		EnemiesController.Count -= 1
	end
	EnemyWorldRef:Nuke(instanceId, entity)
	return at
end

-- Outlines every living rig but a boss's, or takes the outline off them all. A boss is never lost: it has its bar,
-- its size and its intro, and an outline round a giant reads over its effects.
local function markLast(isMarked: boolean)
	if isMarked == isMarkingLast then return end
	isMarkingLast = isMarked
	for instanceId, highlight in flashHighlights do
		if not EnemiesController.Bosses[instanceId] and not alwaysMarked[instanceId] then
			setMarked(highlight, isMarked)
		end
	end
end

-- The last few outlined while a round's wave or a scripted run's is down to them. The server shows a round's last few to
-- everyone (RoundService), so every body held then is one of them.
local function remark()
	local remaining = MatchController.Remaining
	local isRoundLast = MatchController.IsRunning
		and not MatchController.IsPreparing
		and remaining > 0
		and remaining <= RoundCore.LAST_SHOWN
	markLast(isScriptedLast or isRoundLast)
end

-- A scripted run's wave, counted by the run and not the rounds (the tutorial's: TutorialController), down to its last
-- few or not: outlined as a round's are.
function EnemiesController.MarkLast(isMarked: boolean)
	isScriptedLast = isMarked
	remark()
end

-- `from` is the fill it is struck at: 0 white, a boss's blow far fainter.
local function flash(instanceId: number, from: number)
	local highlight = flashHighlights[instanceId]
	if not highlight then return end
	highlight.FillTransparency = from
	flashTarget[instanceId] = highlight
	flashEndsAt[instanceId] = os.clock() + Tune.FLASH_TIME
	flashFrom[instanceId] = from
end

-- A full white flash, for a boss's moment (a quarter of its health gone, BossController) over its faint blows.
function EnemiesController.Flash(instanceId: number)
	flash(instanceId, 0)
end

-- Where a hit lands: the chest of a drawn body, with its aim shape (EnemiesCore.AimShape), its ground CFrame and its
-- data; the last packet's feet and none of the others for one that is parked out of view.
local function hitPosition(instanceId: number): (Vector3?, vector?, CFrame?, TData.TEnemy?)
	local entity = EnemyWorldRef:Search(instanceId)
	local cframe = if entity then EnemyWorld:get(entity, Components.CFrame) else nil
	local enemyData = if entity then EnemyWorld:get(entity, Components.Data) else nil
	if not cframe or not enemyData or cframe.Position.X == FAR_AWAY_X then
		return positions[instanceId], nil, nil, nil
	end
	local aim = EnemiesCore.AimShape(enemyData)
	return cframe.Position + Vector3.new(0, aim.x, 0), aim, cframe, enemyData
end

-- A body told of under a held match, which streams no packet: it stands (a walk would sit frozen in mid stride) facing the
-- nearest player as the server has it (EnemiesService's yawToNearest), so the first packet does not snap it round.
function Tomb.StandHeld(instanceId: number, position: Vector3)
	local nearest, nearestSq = nil, math.huge
	for _, root in World:query(Components.HumanoidRootPart):with(Tags.Character) do
		local away = (root.Position - position) * Vector3.new(1, 0, 1)
		local awaySq = away:Dot(away)
		if awaySq < nearestSq then
			nearest, nearestSq = away, awaySq
		end
	end

	moving[instanceId] = false
	if nearest then yaws[instanceId] = math.atan2(nearest.X, nearest.Z) end
end

local function addEnemy(instanceId: number, dataId: number, position: Vector3, isArriving: boolean, form: number)
	local enemyData = ENEMIES[dataId]
	if not enemyData then return end
	if EnemyWorldRef:Search(instanceId) then removeEnemy(instanceId, nil) end

	-- Pre-filled so the first frame targets the right place before a packet arrives.
	positions[instanceId] = position
	lastUpdate[instanceId] = TimeCore.EnemyClock
	-- A boss stands for its intro, and the held match streams no packet to say so: walking, its Walk would sit
	-- frozen under the Intro clip and show through it as a stride held still once the clip fades.
	-- A body climbing out of the floor stands for it (EnemiesService.Spawn holds it).
	moving[instanceId] = not enemyData.IsBoss and not (isArriving and enemyData.RiseSeconds)
	local isOfMap = enemyData.IsScenery or enemyData.IsProp
	if TimeCore.IsPaused and not isArriving and not enemyData.IsBoss and not isOfMap then
		Tomb.StandHeld(instanceId, position)
	end
	-- A boss comes on through its intro, a body with a Spawn clip climbs out of the floor in it; the rest come with
	-- what brings them (a sac's hatch, a boss's spit). Never faded in: a Transparency write on a rendering skinned mesh
	-- rebuilds its whole cluster (performance/06, 17).
	if isArriving and not enemyData.IsBoss and enemyData.RiseSeconds then
		Tomb.RisingFrom[instanceId] = TimeCore.EnemyClock
		Tomb.RiseCues.Start(instanceId, enemyData.AnimationSet, position, TimeCore.EnemyClock)
	end

	viewSpheresById[enemyData.Id] = EnemiesCore.ViewSphere(enemyData)
	local entity = EnemyWorldRef:EntityRef(instanceId)
	if not enemyData.IsScenery then
		EnemiesController.Count += 1
	end
	if enemyData.Boss then EnemiesController.Bosses[instanceId] = enemyData end
	jecs.bulk_insert(EnemyWorld, entity, {
		Components.CFrame,
		Components.InstanceId,
		Components.Data,
		Components.AimShape,
		Tags.Enemy,
	}, {
		CFrame.new(position),
		instanceId,
		enemyData,
		EnemiesCore.AimShape(enemyData),
	})
	if enemyData.AimPieces then EnemyWorld:set(entity, Components.AimPieces, enemyData.AimPieces) end
	if enemyData.IsScenery then EnemyWorld:add(entity, Tags.Scenery) end
	-- A creature's form is its state (EnemiesService.SetState), never a standard.
	if enemyData.IsCreature then
		EnemiesController.Creatures.Added:Fire(instanceId, enemyData, position, form, isArriving)
	elseif enemyData.Boss and (enemyData.Boss.Armor or enemyData.Boss.Giant) then
		EnemiesController.BossStates[instanceId] = form
	elseif Tomb.IsGiantPart(dataId) then
		EnemiesController.BossStates[instanceId] = form
		EnemiesController.GiantParts[instanceId] = dataId
	else
		Tomb.Banners.Add(instanceId, enemyData, form)
	end
	Tomb.Feet.Add(instanceId, enemyData)

	rigQueueTail += 1
	rigQueue[rigQueueTail] = instanceId
end

local function enemyDataOf(instanceId: number): TData.TEnemy?
	local entity = EnemyWorldRef:Search(instanceId)
	return if entity then EnemyWorld:get(entity, Components.Data) else nil
end

local function flinch(instanceId: number, at: Vector3, facing: CFrame, attackerPosition: Vector3?)
	local now = os.clock()
	local startedAt = flinchStartedAt[instanceId]
	if startedAt and now - startedAt < Tune.FLINCH_RETRIGGER then return end
	flinchStartedAt[instanceId] = now
	flinchAway[instanceId] = knockDirection(attackerPosition, at, facing)
end

-- Flashes every hit, and bursts and jolts every one in view; the sound is the caller's, so a volley can play one for
-- all of it.
-- Whether `from` is in front of body `instanceId` standing at `at`, as its server takes a guarded front
-- (EnemiesCore.FRONT_GUARD_COS).
function Tomb.IsFromFront(instanceId: number, at: Vector3, from: Vector3): boolean
	local yaw = yaws[instanceId]
	if not yaw then return false end
	local dx, dz = from.X - at.X, from.Z - at.Z
	local length = math.sqrt(dx * dx + dz * dz)
	return length > 1e-3 and (math.sin(yaw) * dx + math.cos(yaw) * dz) / length >= EnemiesCore.FRONT_GUARD_COS
end

local function onDamaged(
	attackerId: number,
	attackerPosition: Vector3?,
	instanceId: number,
	damage: number,
	isCrit: boolean,
	isPoison: boolean
): Vector3?
	local isBoss = EnemiesController.Bosses[instanceId] ~= nil
	flash(
		instanceId,
		if isBoss then Tune.BOSS_FLASH_TRANSPARENCY elseif isPoison then Tune.POISON_FLASH_TRANSPARENCY else 0
	)
	local at, aim, cframe, enemyData = hitPosition(instanceId)
	if not at then return nil end
	EnemiesController.OnEnemyDamaged:FireSync(instanceId, attackerId, damage, at, if aim then aim.z else nil, isCrit)

	-- The poison eats at it where it stands: it sizzles, and is not knocked about.
	if isPoison then
		if cframe then flaskFx.Sizzle(cframe.Position) end
		return at
	end

	-- A boss's blow is drawn where its bullet lands (EnemyImpacts.EmitBossHit), and it stands its ground.
	if not aim or not cframe or not enemyData or isBoss then return at end
	-- A blow from in front glances off a guard's lid (TEnemy.FrontGuard): sparks off its face, and it is not rocked.
	if
		enemyData.FrontGuard
		and attackerPosition
		and Tomb.IsFromFront(instanceId, cframe.Position, attackerPosition)
	then
		local yaw = yaws[instanceId] or 0
		local face = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		mummyFx.Glance(at + face * Tune.GUARD_LID_AHEAD, attackerPosition)
		return at
	end
	local hurt = EnemiesController.Creatures.Hurt
	if enemyData.IsCreature and hurt and hurt(instanceId, enemyData, at, attackerPosition, damage) then
		-- Its kind drew the blow as one it shrugged off (steel, not flesh): the full white flash would say it hurt.
		flash(instanceId, Tune.POISON_FLASH_TRANSPARENCY)
		return at
	end
	if isCrit then
		EnemyImpacts.EmitCrit(enemyData, at, aim, attackerPosition)
	else
		local isQuiet = launches.IsQuiet
		if not isQuiet or not attackerId or not isQuiet(instanceId, attackerId) then
			EnemyImpacts.EmitHit(enemyData, at, aim, attackerPosition)
		end
	end
	flinch(instanceId, at, cframe, attackerPosition)
	return at
end

-- Where a blow's impact is heard from: the camera for the player's own, so it is as loud on a far body as on a near
-- one, and the body for anybody else's, which fades with distance.
local function heardFrom(attackerId: number, at: Vector3): Vector3
	if not selfEntity or WorldRef:Search(attackerId) ~= selfEntity then return at end

	return Workspace.CurrentCamera.CFrame.Position
end

local function blowVolume(attackerId: number): number
	if selfEntity and WorldRef:Search(attackerId) == selfEntity then return 1 end

	return Tune.OTHERS_BLOW_VOLUME
end

local function stampOwnKill(killerId: number)
	if not selfEntity or WorldRef:Search(killerId) ~= selfEntity then return end
	EnemiesController.OwnKillAt = os.clock()
end

local function playHitSound(instanceId: number, at: Vector3, from: Vector3, volume: number)
	-- A boss's blows are heard as their bullets land, each one (EnemyImpacts.EmitBossHit).
	if EnemiesController.Bosses[instanceId] then return end
	local now = os.clock()
	local last = hitSoundAt[instanceId]
	if last and now - last < Tune.HIT_SOUND_DEBOUNCE then return end
	hitSoundAt[instanceId] = now
	EnemyImpacts.PlayHit(enemyDataOf(instanceId), at, from, volume)
end

-- A volley plays its one sound at the body nearest the camera: beginVolley, then isNearestInVolley for each body.
local function beginVolley()
	volleyCameraPosition = Workspace.CurrentCamera.CFrame.Position
	volleyNearestDistSq = math.huge
end

local function isNearestInVolley(at: Vector3): boolean
	local offset = at - volleyCameraPosition
	local distSq = offset:Dot(offset)
	if distSq >= volleyNearestDistSq then return false end
	volleyNearestDistSq = distSq
	return true
end

-- The killing blow's hit and the death cry play on the kill, ragdoll or not: a last hit that lands silently reads as
-- a miss.
local function playKillSounds(
	enemyData: TData.TEnemy?,
	at: Vector3,
	from: Vector3,
	count: number,
	isOverkill: boolean,
	volume: number
)
	EnemyImpacts.PlayHit(enemyData, at, from, volume)
	EnemyImpacts.PlayDeath(enemyData, at, from, isOverkill, volume)
	EnemyImpacts.AddKills(count, from)
end

local function onKilled(
	killerId: number,
	killerPosition: Vector3?,
	instanceId: number,
	damage: number,
	isOverkill: boolean,
	isCrit: boolean,
	isMelt: boolean
): (Vector3?, TData.TEnemy?)
	-- Read before the row goes.
	local enemyData = enemyDataOf(instanceId)
	local chest, aim = hitPosition(instanceId)
	local isTaken = Tomb.Taken[instanceId] == true
	launches.KillDamage = damage
	-- Whom it is that falls, for a fire that knows its dead by who they are (blasts.OfBody), its bricks burnt with it.
	blasts.Dying = instanceId
	EnemyImpacts.Charred = if chest then blasts.BrickOf(instanceId, chest) else nil
	local at = removeEnemy(instanceId, killerId, isOverkill, killerPosition, isMelt)
	blasts.Dying, EnemyImpacts.Charred = nil, nil
	if at then
		-- Straight through its dozen listeners (none waits): a thread for each was half of what a kill cost a phone.
		EnemiesController.OnEnemyKilled:FireSync(
			instanceId,
			killerId,
			damage,
			isOverkill,
			chest or at,
			if aim then aim.z else nil,
			isCrit
		)
	end
	-- Killed while a scene had its place, its end is already told: no kill's sound.
	if isTaken then return nil, enemyData end
	return at, enemyData
end

-- ============================== Render ==============================
-- Any of the body's view sphere on screen within `maxDistanceSq`, the same test as the server's (AOIService's isInView
-- has the why).
local function isVisible(position: Vector3, view: vector, maxDistanceSq: number): boolean
	local radius = view.y
	local vx = position.X - cameraX
	local vy = position.Y + view.x - cameraY
	local vz = position.Z - cameraZ
	local distSq = vx * vx + vy * vy + vz * vz
	if distSq > maxDistanceSq then return false end
	if distSq < radius * radius then return true end
	local shift = radius * apexShiftPerRadius
	vx += lookX * shift
	vy += lookY * shift
	vz += lookZ * shift
	local dot = vx * lookX + vy * lookY + vz * lookZ
	if dot <= 0 then return false end
	return dot * dot > thresholdSq * (vx * vx + vy * vy + vz * vz)
end

-- The rigs' facing convention: forward is the NEGATED (sin, 0, cos) of the yaw, and goes into fromMatrix negated again.
-- Unnegated, every body walks backwards.
local function buildTarget(position: Vector3, yaw: number): CFrame
	local forward = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local right = forward:Cross(V3_YAXIS).Unit
	return CFrame.fromMatrix(position, right, V3_YAXIS, -forward)
end

-- A reeling body as drawn: leaned away from the shooter on its feet and shaken sideways. The lean outlasts the shake,
-- so its end is the flinch's.
local function flinched(instanceId: number, cf: CFrame, elapsed: number, weight: number): CFrame
	local phase = elapsed * Tune.FLINCH_SPEED
	if phase >= TAU then
		flinchStartedAt[instanceId] = nil
		flinchAway[instanceId] = nil
		return cf
	end

	local lean = math.sin(phase) * math.exp(-phase * Tune.FLINCH_DAMPER) * weight
	local shake = if elapsed < Tune.FLINCH_SHAKE_TIME
		then math.sin(elapsed * Tune.FLINCH_SHAKE_SPEED)
			* (1 - elapsed / Tune.FLINCH_SHAKE_TIME)
			* Tune.FLINCH_SHAKE_STUDS
			* weight
		else 0
	local away = flinchAway[instanceId]
	-- The axis that tips the top toward `away`, and also the sideways the shake runs along.
	local side = V3_YAXIS:Cross(away)
	return CFrame.new(cf.Position + away * (lean * Tune.FLINCH_PUSH) + side * shake)
		* CFrame.fromAxisAngle(side, lean * Tune.FLINCH_ANGLE)
		* cf.Rotation
end

-- Whether a type comes only in the Spider Cave, whose floor is rock where the tomb's family throws up sand.
function Tomb.IsOfCave(enemyData: TData.TEnemy): boolean
	local maps = enemyData.Maps
	return maps ~= nil and #maps == 1 and maps[1] == "SpiderCave"
end

-- A body climbing out of the floor as it is first shown, `age` seconds into its rise (TEnemy.RiseSeconds): its Spawn
-- clip from there if it animates (the clip climbs it out from under the floor on its own: Sink leaves it alone, and the
-- sand its hands and feet throw up as they break the floor or land on it is timed to it), and the sand it heaves up if
-- it is still coming out.
function Tomb.Rise(
	entity: jecs.Entity<any>,
	instanceId: number,
	enemyData: TData.TEnemy,
	clips: EnemiesCore.TClips,
	feet: Vector3,
	age: number,
	isAnimating: boolean
)
	local seconds = enemyData.RiseSeconds or 0
	if age >= seconds then return end
	local isOfCave = Tomb.IsOfCave(enemyData)
	if age < 0.25 then mummyFx.Rise(feet, EnemiesCore.AimShape(enemyData).y, isOfCave) end
	local spawn = clips.Named.Spawn
	local model = EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel?
	if not isAnimating or not spawn or not model then return end
	local track = getTrack(model, spawn, ATTACK_PRIORITY, false)
	play(track, 0)
	Tomb.Climbing[instanceId] = track
	Tomb.ClimbedOn[instanceId] = renderFrame
	mummyFx.RiseBeats(enemyData.AnimationSet, buildTarget(feet, yaws[instanceId] or 0), age, isOfCave)
	local length = track.Length
	if length > 0 then
		track.TimePosition = math.min(age, length)
	elseif age > 0 then
		-- A clip still loading has no length yet: how far into its rise the body is, owed until it has (Loops.Step).
		Loops.Owed[track] = age / seconds
	end
	blendOut(track, clips)
end

-- A stowed body's rig far away with its clips stopped, once: nothing of it is written again until it is let out. Its CFrame
-- stays where its driver has it, which is where its hits are told.
function Tomb.PutAway(entity: jecs.Entity<any>, instanceId: number, bone: Bone)
	Tomb.Stowed[instanceId] = "Away"
	stopAll(EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel)
	isShown[instanceId] = nil
	isAnimated[instanceId] = nil
	isWalking[instanceId] = nil
	bone.Transform = FAR_AWAY_CFRAME
	local driver = drivers[instanceId]
	local at = if driver then driver(TimeCore.EnemyClock) else nil
	if at then EnemyWorld:set(entity, Components.CFrame, at) end
end

-- A body's rig, nil while it has none (bannerShow rides a bearer's).
function Tomb.ModelOf(instanceId: number): Model?
	local entity = EnemyWorldRef:Search(instanceId)
	return if entity then EnemyWorld:get(entity, Components.Model) :: any else nil
end

-- Where body `instanceId` is in its Walk clip (0 to 1), nil while it plays none (hordeFeet).
function Tomb.StrideOf(instanceId: number): number?
	-- A flier's Walk clip runs on under its dive.
	if not isWalking[instanceId] or mummyMoves.IsDiving(instanceId) then return nil end
	local model = Tomb.ModelOf(instanceId) :: TData.TEnemyModel?
	local enemyData = enemyDataOf(instanceId)
	local clips = if enemyData then clipsById[enemyData.Id] else nil
	if not model or not clips or not clips.Walk then return nil end
	local track = getTrack(model, clips.Walk, WALK_PRIORITY, true)

	return if track.Length > 0 then track.TimePosition / track.Length else nil
end

-- A body let go while its Spawn clip still settles into its Idle (the server starts its walk or a blow over that
-- settle: EnemiesService's RISE_WALKS_EARLY): the climb blended out into what takes over. Call it before playing that.
function Tomb.Release(instanceId: number)
	local track = Tomb.Climbing[instanceId]
	if not track then return end
	Tomb.Climbing[instanceId] = nil
	-- One that ran out was cut by its blend's watch, which leaves `stop` thinking it plays.
	if track.IsPlaying then stop(track, Tune.LOCOMOTION_FADE) end
end

-- A body of a type that climbs out of the floor that comes on another way (a hatchling thrown out of its egg): no climb.
function EnemiesController.Creatures.SkipRise(instanceId: number)
	Tomb.Release(instanceId)
	Tomb.RisingFrom[instanceId] = nil
	Tomb.ClimbedOn[instanceId] = nil
	Tomb.RiseCues.Stop(instanceId)
end

-- A body stuck behind the crowd going back under the floor where it stands (EnemiesService.Burrow), to come up
-- elsewhere as a new arrival: the sand heaves, and one that animates plays its set's Burrow clip if it has one, which
-- takes it under on its own (Sink). The rest sink straight down.
function Tomb.Burrow(instanceId: number)
	local entity = EnemyWorldRef:Search(instanceId)
	if not entity then return end
	local enemyData = EnemyWorld:get(entity, Components.Data)
	if not enemyData then return end
	Tomb.BurrowingFrom[instanceId] = TimeCore.EnemyClock
	Tomb.Release(instanceId)
	moving[instanceId] = false
	local feet = positions[instanceId]
	if feet then mummyFx.Rise(feet, EnemiesCore.AimShape(enemyData).y, Tomb.IsOfCave(enemyData)) end

	local clips = clipsById[enemyData.Id]
	local clip = if clips then clips.Named.Burrow else nil
	local model = EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel?
	if not clip or not model or not isAnimated[instanceId] then return end
	local track = getTrack(model, clip, ATTACK_PRIORITY, false)
	play(track, Tune.LOCOMOTION_FADE)
	Tomb.Diving[instanceId] = track
end

-- How far under the floor a body of a leaving crowd is drawn (HideCrowd), `age` seconds into it: slow to start, as one that burrows.
function Tomb.LeaveSink(
	leaving: { From: number, Seconds: number, At: Vector3 },
	age: number,
	feet: Vector3,
	height: number
): number
	local x, z = feet.X - leaving.At.X, feet.Z - leaving.At.Z
	local far = math.min(math.sqrt(x * x + z * z) / Tune.LEAVES_REACH, 1)
	local own = leaving.Seconds * Tune.LEAVES_IN
	local down = math.clamp((age - far * (leaving.Seconds - own)) / own, 0, 1)
	return height * Tune.RISE_DEPTH * down * down
end

-- How far under the floor a body climbing out of it is drawn, `height` its rig's: its whole height and more as it
-- arrives, nothing once out; nothing while its Spawn clip plays (but the frame it starts), which starts it under the
-- floor and climbs it out itself (a lift on top of it reads as the floor spitting the body out). Its rise is let go once through. A body going
-- back under (Burrow) sinks the other way, slow to start, all of it under by BURROW_UNDER_SHARE of its time; one whose
-- Burrow clip takes it under is left to the clip and held under once the clip is through.
function Tomb.Sink(instanceId: number, enemyData: TData.TEnemy, height: number, enemyClock: number): number
	local burrowedAt = Tomb.BurrowingFrom[instanceId]
	if burrowedAt then
		local diving = Tomb.Diving[instanceId]
		if diving and diving.IsPlaying and diving.Length > 0 then return 0 end
		local depth = height * Tune.RISE_DEPTH
		if diving then return depth end
		local seconds = enemyData.BurrowSeconds or EnemiesCore.BURROW_SECONDS
		local down = math.clamp((enemyClock - burrowedAt) / (seconds * Tune.BURROW_UNDER_SHARE), 0, 1)
		return depth * down * down
	end

	local risenAt = Tomb.RisingFrom[instanceId]
	if not risenAt then return 0 end
	local seconds = enemyData.RiseSeconds or 0
	local age = enemyClock - risenAt
	if age >= seconds then
		Tomb.RisingFrom[instanceId] = nil
		Tomb.Climbing[instanceId] = nil
		return 0
	end
	local climbing = Tomb.Climbing[instanceId]
	if climbing and climbing.IsPlaying and climbing.Length > 0 then
		-- Not posed by its clip yet: drawn as it stands, it pops up whole on the spot for a frame (ClimbedOn).
		return if Tomb.ClimbedOn[instanceId] == renderFrame then height * Tune.RISE_DEPTH else 0
	end

	local left = 1 - math.clamp(age / (seconds * Tune.RISE_OUT_SHARE), 0, 1)

	return height * Tune.RISE_DEPTH * left * left
end

-- Kept small (performance/optimization-2026-10-22/RESULTS.md): a target is rebuilt only when a packet moved or turned
-- the body, and walk / idle is tracked here rather than by asking a track IsPlaying.
local function update(dt: number)
	renderFrame += 1
	local camera = Workspace.CurrentCamera
	local cameraCFrame = camera.CFrame
	local cameraPosition = cameraCFrame.Position
	local look = cameraCFrame.LookVector
	cameraX, cameraY, cameraZ = cameraPosition.X, cameraPosition.Y, cameraPosition.Z
	lookX, lookY, lookZ = look.X, look.Y, look.Z
	local halfFov = rad(camera.DiagonalFieldOfView) / 2
	local threshold = math.cos(halfFov)
	thresholdSq = threshold * threshold
	apexShiftPerRadius = 1 / math.sin(halfFov)

	local lerpAlpha = 1 - math.exp(-TimeCore.GetEnemyDeltaTime(TimeCore.RENDER_DT) * dt)
	local enemyClock = TimeCore.EnemyClock
	local staleBefore = enemyClock - STALE_TIME
	local wantsIdleGroan = enemyClock >= nextIdleGroan
	local animatedCount = 0

	-- Fade every live hit flash. Driven off the fraction LEFT, not the live value: easing from the current reading
	-- compounds into a framerate-dependent decay. A Highlight leaves this table in the call that retires or ragdolls
	-- its body (forgetId), so its Parent is never asked here.
	local now = os.clock()
	for instanceId, highlight in flashTarget do
		local remaining = flashEndsAt[instanceId] - now
		local tint = tints[instanceId]
		local rest = if stiffYaws[instanceId]
			then Tune.STIFF_TRANSPARENCY
			elseif glowing[instanceId] then BossesCore.GLOW_TRANSPARENCY
			elseif tint then tint.Transparency
			else 1
		if remaining <= 0 then
			highlight.FillTransparency = rest
			flashTarget[instanceId] = nil
			flashEndsAt[instanceId] = nil
			flashFrom[instanceId] = nil
		else
			local from = flashFrom[instanceId] or 0
			highlight.FillTransparency = from + (rest - from) * (1 - remaining / Tune.FLASH_TIME)
		end
	end

	-- Corpses: falling, then lying still, then sinking, in ash (stepCorpseHighlight). The fall runs on game time, so a
	-- pause holds it; an enemy freeze does not, since the body is no longer an enemy.
	local gameDt = TimeCore.GetDeltaTime(dt)
	local timeScale = TimeCore.TimeScale
	local gravity = TimeCore.GRAVITY * Tune.RAGDOLL_GRAVITY_SCALE
	-- The match is held as a crowd leaves: they fall on by the real clock, and go under with the rest.
	local leaving = Tomb.Leaving
	if leaving then
		gameDt, timeScale = dt, 1
	end

	for i = #clipCorpses, 1, -1 do
		local corpse = clipCorpses[i]
		stepCorpseHighlight(corpse, dt)
		if corpse.flight then
			if Tomb.StepLaunch(corpse, gameDt) then
				clipCorpses[i] = clipCorpses[#clipCorpses]
				clipCorpses[#clipCorpses] = nil
			end
			continue
		end

		local toss = corpse.toss
		if toss and gameDt > 0 then
			local thrown, hasLanded = Tomb.Toss.Step(toss, gameDt)
			corpse.frame = if corpse.stiffPose then thrown else groundLifts[rigKeys[corpse.model]] * thrown
			if hasLanded then corpse.toss = nil end
		end
		-- Once more after the Animator's last step, which may have let the bones go.
		local pose = corpse.stiffPose
		if pose and next(pose) ~= nil then
			for bone, transform in pose do
				bone.Transform = transform
			end
			table.clear(pose)
		end
		-- Every frame: the clip keys Root too (at rest), and its write lands before this one.
		corpse.root.Transform = CFrame.new(0, -corpse.sunk, 0) * corpse.frame + shiftOf(corpse.root)
		-- On the game clock, as its fall's thud is: a clip left running through a pause plays off its end and stands
		-- the body back up.
		local track = corpse.track
		if not corpse.isHeld and corpse.rate ~= timeScale then
			corpse.rate = timeScale
			track:AdjustSpeed(timeScale)
		end
		if gameDt <= 0 then continue end
		if leaving then
			corpse.lingers = 0
			corpse.sinkSpeed = math.max(corpse.sinkSpeed or Tune.SINK_SPEED, 2 * corpse.sinkDepth / leaving.Seconds)
		elseif corpse.began and not corpse.isHeld and track.Length > 0 then
			local at = math.min(TimeCore.GameClock - corpse.began, track.Length - Tune.DEATH_HOLD_MARGIN)
			if math.abs(track.TimePosition - at) > Tune.DEATH_DRIFT then track.TimePosition = at end
		end
		if not corpse.isHeld then
			if track.Length > 0 and track.TimePosition >= track.Length - Tune.DEATH_HOLD_MARGIN then
				track:AdjustSpeed(0)
				trackSpeeds[track] = 0
				corpse.isHeld = true
			end
		elseif corpse.lingers > 0 or corpse.toss then
			corpse.lingers -= gameDt
		else
			corpse.sunk = math.min(corpse.sinkDepth, corpse.sunk + (corpse.sinkSpeed or Tune.SINK_SPEED) * gameDt)
			if corpse.sunk < corpse.sinkDepth then continue end
			retireRig(corpse.model, corpse.highlight ~= nil)
			clipCorpses[i] = clipCorpses[#clipCorpses]
			clipCorpses[#clipCorpses] = nil
		end
	end

	-- Hoisted: a call into another module costs its lookup every time in a loop.
	local ragdollStep, poseBones = Ragdoll.Step, Ragdoll.PoseBones
	for i = #corpses, 1, -1 do
		local corpse = corpses[i]
		stepCorpseHighlight(corpse, dt)

		if gameDt <= 0 then continue end

		local rig = corpse.rig
		local body = corpse.body
		local isGone = false
		if corpse.sinkDepth < 0 then
			local mouth = corpse.swallow
			local isSwallowed = false
			if mouth then
				local age = (corpse.swallowAge or 0) + gameDt
				corpse.swallowAge = age
				local isLoose
				isSwallowed, isLoose = swallows.Pull(body, mouth, gameDt, age)
				if isLoose then corpse.swallow = nil end
			end
			ragdollStep(body, gameDt, corpse.gravity or gravity)
			local center = body.center
			local moved = center - corpse.probedAt
			if moved.X * moved.X + moved.Z * moved.Z > Tune.FLOOR_REPROBE_DISTANCE * Tune.FLOOR_REPROBE_DISTANCE then
				corpse.probedAt = center
				Ragdoll.SetFloor(body, probeFloor(center, body.floorY))
			end

			local torsoFrame = poseBones(rig, corpse.root, corpse.limbs, body, shiftOf(corpse.root))

			if isSwallowed then
				isGone = true
			elseif body.isSettled then
				-- Fell into nothing (off the map, into the void): gone now rather than sinking under no floor.
				isGone = not body.hasLanded
				corpse.restingFrame = torsoFrame
				corpse.sinkDelay = Tune.SINK_DELAY
				corpse.sinkDepth = Ragdoll.TopY(body) - body.floorY + Tune.SINK_MARGIN * rig.scale
			end
		elseif corpse.sinkDelay > 0 and not leaving then
			corpse.sinkDelay -= gameDt
		else
			-- Limbs are posed relative to the torso, so sinking the whole body is Root's write alone.
			if leaving then
				corpse.sinkSpeed = math.max(corpse.sinkSpeed or Tune.SINK_SPEED, 2 * corpse.sinkDepth / leaving.Seconds)
			end
			corpse.sunk = math.min(corpse.sinkDepth, corpse.sunk + (corpse.sinkSpeed or Tune.SINK_SPEED) * gameDt)
			local sunkFrame = CFrame.new(0, -corpse.sunk, 0) * corpse.restingFrame
			corpse.root.Transform = rig.rootRestInverse * sunkFrame * rig.rootRest + shiftOf(corpse.root)
			isGone = corpse.sunk >= corpse.sinkDepth
		end

		if not isGone then continue end

		retireRig(corpse.model, corpse.highlight ~= nil)
		corpses[i] = corpses[#corpses]
		corpses[#corpses] = nil
	end

	local enemyDt = TimeCore.GetEnemyDeltaTime(dt)
	local hiddenIds = EnemiesController.Hidden
	local isCrowdHidden = Tomb.IsCrowdHidden
	local leaveAge = if leaving then os.clock() - leaving.From else 0
	local gaits = Tomb.Gaits
	local creatures = EnemiesController.Creatures
	for entity, cf, bone, instanceId, enemyData in RiggedQuery do
		local targetPos = positions[instanceId]
		if not targetPos then continue end
		local stowed = Tomb.Stowed[instanceId]
		if stowed == "Away" then continue end
		if stowed == "Leaving" then
			Tomb.PutAway(entity, instanceId, bone)
			continue
		end
		local cfPos = cf.Position
		local isFar = cfPos.X == FAR_AWAY_X
		local updatedAt = lastUpdate[instanceId]
		-- A driven body is where its driver says, packets or none (a boss under the floor streams none).
		local driver = drivers[instanceId]
		local driven: CFrame?, posed: CFrame? = nil, nil
		if driver then
			driven, posed = driver(enemyClock)
		end
		if driver and not driven then drivers[instanceId] = nil end
		if driven then
			targetPos = driven.Position
			updatedAt = enemyClock
		end
		-- Shown and not animated is past the clip distance (a boss or treasure body always animates); a flinch is a
		-- move of its own, stepped every frame.
		local isHeldStill = not driven and isShown[instanceId] and not isAnimated[instanceId]
		-- Parked out of view: whether it is back in it is asked by turns too (a boss's every frame).
		if isFar and not driven and not enemyData.IsBoss and (instanceId + renderFrame) % Swap.UnseenStride ~= 0 then
			continue
		end
		-- An entrance drives the boss himself: he is the one body its scene shows.
		local hidden = if isCrowdHidden and not driven then true else hiddenIds[instanceId]
		-- A boss's own (a giant's hands), brought in for the scene: out of it from its first frame, as ever.
		if leaving and not driven and (enemyData.IsBoss or enemyData.Boss or Tomb.IsGiantPart(enemyData.Id)) then
			hidden = true
		end
		if
			isHeldStill
			and (instanceId + renderFrame) % Tune.FAR_STRIDE ~= 0
			and not flinchStartedAt[instanceId]
			and hidden == nil
			and not leaving
		then
			continue
		end

		-- Never parked while driven: parking stops its clips, and a driven body is mid-move (an intro, a run).
		local isStale = updatedAt == nil or updatedAt < staleBefore
		-- A boss, and a treasure body (the one body worth chasing, its outline the way to find it), is seen from as far
		-- as the server streams it, whatever this device's render distance, and always plays its clips.
		local isSeenFar = enemyData.IsBoss == true or enemyData.Boss ~= nil or enemyData.Treasure ~= nil
		local maxDistanceSq = if isSeenFar then MAX_RENDER_DISTANCE_SQ else renderDistanceSq
		if not driven and (isStale or not isVisible(targetPos, viewSpheresById[enemyData.Id], maxDistanceSq)) then
			if isFar then continue end

			-- Stop everything BEFORE parking: a playing Animator rewrites the root each frame and would walk the
			-- hidden body back to the origin, in plain sight. Written once; next frame the isFar check skips it.
			stopAll(EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel)
			isShown[instanceId] = nil
			isAnimated[instanceId] = nil
			isWalking[instanceId] = nil
			bone.Transform = FAR_AWAY_CFRAME
			EnemyWorld:set(entity, Components.CFrame, FAR_AWAY_CFRAME)
			continue
		end

		-- targetPos, not cf: a body coming back into view still has the parking spot as its CFrame this frame.
		if wantsIdleGroan and not hushed[instanceId] then
			local sounds = enemyData.Sounds
			if sounds and sounds.Idle then
				SoundsCore.PlayWorldNamed(sounds.Group, sounds.Idle, targetPos)
				wantsIdleGroan = false
				nextIdleGroan = enemyClock
					+ Tune.IDLE_GROAN_MIN
					+ random() * (Tune.IDLE_GROAN_MAX - Tune.IDLE_GROAN_MIN)
			end
		end

		local model: TData.TEnemyModel? = nil
		-- A read from this module's own map: GetClips is a cross-module call, and this runs per body per frame.
		local clips = clipsById[enemyData.Id]
		local gait = gaits[instanceId]
		local idleClip = if gait then gait.Idle or clips.Idle else clips.Idle
		-- Its clips play only inside the animated radius (Tune.ANIMATION_DISTANCE); one seen far or driven always.
		local toX, toY, toZ = targetPos.X - cameraX, targetPos.Y - cameraY, targetPos.Z - cameraZ
		local cameraDistSq = toX * toX + toY * toY + toZ * toZ
		local isAlwaysAnimated = isSeenFar or driven ~= nil or creatures.Kept[instanceId] == true
		local shouldAnimate = isAlwaysAnimated or cameraDistSq <= animatedRadiusSq
		if shouldAnimate and not isAlwaysAnimated then
			animatedCount += 1
		end
		if not isShown[instanceId] then
			-- Before its clips start, or it would keep a plain rig for as long as it plays them.
			if
				Swap.ShownLeft > 0
				and not flashHighlights[instanceId]
				and cameraDistSq <= Swap.RadiusSq
				and Swap.Rig(instanceId, true)
			then
				Swap.ShownLeft -= 1
				bone = EnemyWorld:get(entity, Components.Bone) :: Bone
			end
			isShown[instanceId] = true
			isAnimated[instanceId] = shouldAnimate
			if shouldAnimate and idleClip then
				model = EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel
				local idleTrack = getTrack(model :: TData.TEnemyModel, idleClip, IDLE_PRIORITY, true)
				Loops.Play(idleTrack, instanceId, 0)
				if stiffYaws[instanceId] then idleTrack:AdjustSpeed(0) end
			end
			local risenAt = Tomb.RisingFrom[instanceId]
			if risenAt then
				Tomb.Rise(entity, instanceId, enemyData, clips, targetPos, enemyClock - risenAt, shouldAnimate)
			end
			if shouldAnimate and enemyData.IsCreature then creatures.Posed:Fire(instanceId, enemyData) end
		elseif shouldAnimate ~= isAnimated[instanceId] then
			isAnimated[instanceId] = shouldAnimate
			isWalking[instanceId] = nil
			model = EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel
			if not shouldAnimate then
				holdStill(model :: TData.TEnemyModel)
			elseif idleClip then
				-- Blended in from its rest pose; the walk below starts too if it is moving.
				local idleTrack = getTrack(model :: TData.TEnemyModel, idleClip, IDLE_PRIORITY, true)
				Loops.Play(idleTrack, instanceId, Tune.LOCOMOTION_FADE)
				if stiffYaws[instanceId] then idleTrack:AdjustSpeed(0) end
				if enemyData.IsCreature then creatures.Posed:Fire(instanceId, enemyData) end
			end
		end

		-- Walk over idle, switched only on the frame the packet's answer changes. A crowd body's walk starts at its own
		-- point and pace (Loops.Play) so a round that arrived together does not march in step; a boss's is its own.
		local stiffYaw = stiffYaws[instanceId]
		local isMoving = moving[instanceId] == true
		-- Climbing out, its walk held on the server until RISE_WALKS_EARLY before its rise is through: a shove from the
		-- crowd is no walk, and a walk let in here cut its Spawn clip with it half in the floor.
		local risingFrom = Tomb.RisingFrom[instanceId]
		if
			isMoving
			and risingFrom
			and enemyClock - risingFrom < (enemyData.RiseSeconds or 0) - EnemiesCore.RISE_WALKS_EARLY
		then
			isMoving = false
		end
		local walkClip = if gait then gait.Walk or clips.Walk else clips.Walk
		if isAnimated[instanceId] and isMoving ~= isWalking[instanceId] and walkClip and not stiffYaw then
			isWalking[instanceId] = isMoving
			model = model or EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel
			local walkTrack = getTrack(model :: TData.TEnemyModel, walkClip, WALK_PRIORITY, true)
			if isMoving then
				Tomb.Release(instanceId)
				local boss = enemyData.Boss
				if boss then
					play(walkTrack, Tune.LOCOMOTION_FADE, bossWalkSpeed(instanceId, enemyData, boss))
				else
					Loops.Play(walkTrack, instanceId, Tune.LOCOMOTION_FADE, Loops.PaceOf(instanceId, enemyData))
				end
			else
				stop(walkTrack, Tune.LOCOMOTION_FADE)
			end
		end

		-- Rebuilt only when a packet moved or turned it: an exact compare against what it was built from.
		-- A new body comes at facing 0 (Enemies.Added carries none), built as -huge until a packet faces it: its first
		-- facing is taken at once below instead of turned to from 0, while it is under the floor or just in.
		local packetYaw = yaws[instanceId]
		local yaw = stiffYaw or packetYaw or 0
		local builtAs = if stiffYaw or packetYaw then yaw else -math.huge
		local builtYaw = targetBuiltYaw[instanceId]
		local isFirstFacing = (builtYaw == nil or builtYaw == -math.huge) and builtAs ~= builtYaw
		local target = targetCFrames[instanceId]
		if not target or targetBuiltFrom[instanceId] ~= targetPos or builtYaw ~= builtAs then
			target = buildTarget(targetPos, yaw)
			targetCFrames[instanceId] = target
			targetBuiltFrom[instanceId] = targetPos
			targetBuiltYaw[instanceId] = builtAs
		end

		-- Held still past the distance: drawn on each packet's spot and left alone between packets, since no clip
		-- rewrites its root.
		local isHeldFar = not isAnimated[instanceId] and cameraDistSq > animationDistanceSq
		local isRising = Tomb.RisingFrom[instanceId] ~= nil or Tomb.BurrowingFrom[instanceId] ~= nil
		if
			isHeldFar
			and cf == target
			and not flinchStartedAt[instanceId]
			and not isRising
			and hidden == nil
			and not leaving
		then
			continue
		end

		if driven then
			cf = driven
		elseif isFar or isHeldFar or isFirstFacing then
			cf = target
		else
			local dx = targetPos.X - cfPos.X
			local dy = targetPos.Y - cfPos.Y
			local dz = targetPos.Z - cfPos.Z
			cf = if dx * dx + dy * dy + dz * dz > SNAP_DISTANCE_SQ then target else cf:Lerp(target, lerpAlpha)
		end

		EnemyWorld:set(entity, Components.CFrame, cf)
		-- The CFrame stays the ground one, a flinch only moves what is drawn: hits and effects aim at where the server
		-- has the body.
		local flinchedAt = flinchStartedAt[instanceId]
		local isCreature = enemyData.IsCreature
		local drawn = cf
		if flinchedAt then
			local short = if isCreature then math.min(Tune.FLINCH_TALL / EnemiesCore.AimShape(enemyData).y, 1) else 1
			drawn = flinched(instanceId, cf, now - flinchedAt, short * short)
		end
		if enemyData.Flight then drawn = mummyMoves.Tilt(instanceId, drawn, enemyDt) end
		if posed then drawn = posed end
		local lift = groundLifts[rigKeyOf(enemyData, instanceId)]
		if isRising then
			local sink = Tomb.Sink(instanceId, enemyData, lift.Y * 2, enemyClock)
			if sink > 0 then
				drawn -= Vector3.new(0, sink, 0)
			end
		end
		if leaving and not driven then
			drawn -= Vector3.new(0, Tomb.LeaveSink(leaving, leaveAge, cf.Position, lift.Y * 2), 0)
		end
		-- Hidden: written every frame, as a playing clip writes Root's too.
		if hidden then
			bone.Transform = FAR_AWAY_CFRAME
			continue
		end
		if hidden == false then hiddenIds[instanceId] = nil end
		-- A creature leans about its feet, wherever its mesh's middle is over them.
		bone.Transform = (if isCreature and not posed then lift * drawn else drawn * lift) + shiftOf(bone)
	end

	-- All of them under: out of the picture as a cut has them, till the scene lets go.
	if leaving and leaveAge >= leaving.Seconds then EnemiesController.HideCrowd(true) end

	-- Nothing visible had a groan to give: held shut a beat, or every visible body would test for one every frame.
	if wantsIdleGroan then nextIdleGroan = enemyClock + Tune.IDLE_GROAN_MIN end

	-- The count grows with the radius squared, so one rescale lands near the cap. Growing back is slow and stops short
	-- of the cap, so bodies at the edge do not start and stop every frame.
	Tomb.Banners.Step(enemyClock, Tomb.ModelOf)

	if animatedCount > maxAnimated then
		animatedRadiusSq *= maxAnimated / animatedCount
	elseif animatedCount < maxAnimated * Tune.ANIMATED_REGROW then
		animatedRadiusSq = math.min(animatedRadiusSq * Tune.ANIMATED_GROWTH, animationDistanceSq)
	end
end

ServerNetworkEnemies.Added.On(
	function(instanceId: number, dataId: number, position: Vector3, isArriving: boolean, form: number)
		addEnemy(instanceId, dataId, position, isArriving, form)
	end
)

ServerNetworkEnemies.Removed.On(function(instanceId: number)
	removeEnemy(instanceId, nil)
end)

ServerNetworkEnemies.Acted.On(
	function(instanceId: number, act: number, at: Vector3, to: Vector3, seconds: number, other: number)
		if act == Tomb.BURROW_ACT then
			Tomb.Burrow(instanceId)
			return
		end
		if act == Tomb.STATE_ACT and EnemiesController.BossStates[instanceId] then
			EnemiesController.BossStates[instanceId] = other
			return
		end
		EnemiesController.Creatures.Acted:FireSync(instanceId, act, at, to, seconds, other)
	end
)

ServerNetworkEnemies.Killed.On(function(killerId: number, instanceId: number, damage: number, isOverkill: boolean)
	local at, enemyData = onKilled(killerId, characterPosition(killerId), instanceId, damage, isOverkill, false, false)
	if not at then return end
	playKillSounds(enemyData, at, heardFrom(killerId, at), 1, isOverkill, blowVolume(killerId))
	stampOwnKill(killerId)
end)

-- One hit and one death cry for the whole volley, at the body nearest the camera: a wipe is one sound, not a dozen
-- stacked on a frame. The whole count still feeds the wipe layer.
ServerNetworkEnemies.KilledMultiple.On(
	function(killerId: number, instanceIds: { number }, damage: number, isOverkill: boolean, isCrit: boolean)
		beginVolley()
		local killerPosition = characterPosition(killerId)
		local spell = spellOf(killerId)
		local isMelt = spell == "Flask"
		local nearestAt: Vector3? = nil
		local nearestData: TData.TEnemy? = nil

		for _, instanceId in instanceIds do
			local at, enemyData = onKilled(killerId, killerPosition, instanceId, damage, isOverkill, isCrit, isMelt)
			if at and isNearestInVolley(at) then
				nearestAt = at
				nearestData = enemyData
			end
		end

		if not nearestAt then return end
		local from = heardFrom(killerId, nearestAt)
		local volume = blowVolume(killerId)
		playKillSounds(nearestData, nearestAt, from, #instanceIds, isOverkill, volume)
		stampOwnKill(killerId)
		-- A melt is heard over the kill, once a volley, where the body goes down.
		if isMelt then SoundsCore.PlayWorldNamed(Tune.POISON_SOUND_GROUP, "Melt", nearestAt) end
		-- A Fireball's kills are thrown out of its burst burning: heard over the kill, once a volley.
		if spell == "Fireball" then SoundsCore.PlayWorldNamed(Tune.FIREBALL_SOUND_GROUP, "Thrown", nearestAt) end
		if isCrit then EnemyImpacts.PlayCrit(from, volume) end
	end
)

ServerNetworkEnemies.Damaged.On(function(attackerId: number, instanceId: number, damage: number)
	local at = onDamaged(attackerId, characterPosition(attackerId), instanceId, damage, false, false)
	if at then playHitSound(instanceId, at, heardFrom(attackerId, at), blowVolume(attackerId)) end
end)

ServerNetworkEnemies.DamagedMultiple.On(
	function(attackerId: number, instanceIds: { number }, damage: number, isCrit: boolean)
		beginVolley()
		local attackerPosition = characterPosition(attackerId)
		local isPoison = spellOf(attackerId) == "Flask"
		local nearestId = 0
		local nearestAt: Vector3? = nil

		for _, instanceId in instanceIds do
			local at = onDamaged(attackerId, attackerPosition, instanceId, damage, isCrit, isPoison)
			-- A boss is heard as its bullets land (playHitSound), so the volley's one sound goes to the nearest other body.
			if at and not EnemiesController.Bosses[instanceId] and isNearestInVolley(at) then
				nearestId = instanceId
				nearestAt = at
			end
		end

		if not nearestAt then return end
		-- The poison is never a hit: a tick stirs the smog round the nearest body, once a volley.
		if isPoison then
			SoundsCore.PlayWorldNamed(Tune.POISON_SOUND_GROUP, "Stir", nearestAt)
			return
		end
		local from = heardFrom(attackerId, nearestAt)
		local volume = blowVolume(attackerId)
		playHitSound(nearestId, nearestAt, from, volume)
		if isCrit then EnemyImpacts.PlayCrit(from, volume) end
	end
)

-- The linen an Embalmer standing at `at` facing `yaw` winds out to the corpses of the bodies its `attack` raises (TEnemyAttack.Raises)
-- within its reach: the graves the server found, as near as this client's corpses show them.
function Tomb.StripsToGraves(at: Vector3, yaw: number, attack: TData.TEnemyAttack)
	local raises = attack.Raises
	if not raises then return end
	local hands = at
		+ Vector3.new(math.sin(yaw), 0, math.cos(yaw)) * Tune.WRAP_HANDS_AHEAD
		+ Vector3.yAxis * Tune.WRAP_HANDS_UP
	local reachSq = attack.Range * attack.Range
	local left = attack.Count or 1
	for _, corpse in corpses do
		local corpseData = rigData[corpse.model]
		if not corpseData or not table.find(raises, corpseData.Id) then continue end
		local grave = Ragdoll.Center(corpse.body)
		local offset = grave - at
		if offset.X * offset.X + offset.Z * offset.Z > reachSq then continue end
		mummyFx.Strip(hands, grave, attack.Delay)
		left -= 1
		if left <= 0 then return end
	end
end

-- Each Wrap clip let go as its wind-up ends, and the mummies' effects stepped on the enemy clock.
function Tomb.Step(dt: number)
	local now = TimeCore.EnemyClock
	for track, endsAt in Tomb.Wrapping do
		if now < endsAt and track.IsPlaying then continue end
		Tomb.Wrapping[track] = nil
		stop(track, Tune.ATTACK_FADE)
	end
	local enemyDt = TimeCore.GetEnemyDeltaTime(dt)
	if Tomb.Live.IsOn then
		mummyFx.Step(dt, 1)
	else
		mummyFx.Step(enemyDt, TimeCore.TimeScale * TimeCore.EnemyTimeScale)
	end
	mummyMoves.Step(enemyDt)
	debug.profilebegin("Enemies.sounds")
	Tomb.RiseCues.Step(dt, enemyDt)
	Tomb.BodyCues.Step(Tomb.Cues, dt, enemyDt)
	Tomb.Feet.Step(dt, enemyDt, positions, moving, Tomb.StrideOf)
	debug.profileend()
end

-- Body `instanceId` makes its type's sound `name` (TEnemySounds.Group) from `at`, in place of the one it is making.
function Tomb.Say(instanceId: number, name: string, at: Vector3)
	local enemyData = enemyDataOf(instanceId)
	local sounds = if enemyData then enemyData.Sounds else nil
	if not sounds then return end
	local _, sound = SoundsCore.PlayWorldNamed(sounds.Group, name, at)
	if sound then Tomb.BodyCues.Start(Tomb.Cues, instanceId, sound) end
end

-- Bone `name` of body `instanceId`'s rig as posed this frame, nil while its clips do not play (far, parked).
function EnemiesController.BoneOf(instanceId: number, name: string): CFrame?
	return Tomb.Hooks.BoneOf(instanceId, name)
end

-- Every bone of that rig by its name, nil as BoneOf's: for one that reads several in a frame (their TransformedWorldCFrame).
-- Good for this frame only: a body may be handed another rig.
function EnemiesController.BonesOf(instanceId: number): { [string]: Bone }?
	return Tomb.Hooks.BonesOf(instanceId)
end

-- Body `instanceId` makes its type's sound `name` from `at`, in place of the one it is making.
EnemiesController.Say = Tomb.Say

-- What mummyMoves reads off a body and plays on it.
Tomb.Hooks = {
	CFrameOf = function(instanceId: number): CFrame?
		local entity = EnemyWorldRef:Search(instanceId)
		local cf = if entity and isShown[instanceId] then EnemyWorld:get(entity, Components.CFrame) else nil
		return if cf and cf.Position.X ~= FAR_AWAY_X then cf else nil
	end,
	BonesOf = function(instanceId: number): { [string]: Bone }?
		if not isAnimated[instanceId] then return nil end
		local entity = EnemyWorldRef:Search(instanceId)
		local model = if entity then EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel? else nil
		if not model then return nil end
		-- Asked every frame of a cast: each rig's bones are found once (rigs are parked and reused, never rebuilt).
		local bones = Tomb.Bones[model]
		if not bones then
			bones = {}
			for _, bone in model.PrimaryPart:GetDescendants() do
				if bone:IsA("Bone") then bones[bone.Name] = bone end
			end
			Tomb.Bones[model] = bones
		end
		return bones
	end,
	BoneOf = function(instanceId: number, name: string): CFrame?
		local bones = Tomb.Hooks.BonesOf(instanceId)
		local bone = if bones then bones[name] else nil
		return if bone then bone.TransformedWorldCFrame else nil
	end,
	PlayClip = function(instanceId: number, name: string, isLooped: boolean)
		if not isAnimated[instanceId] then return end
		EnemiesController.PlayClip(instanceId, name, { IsLooped = isLooped, Fade = Tune.ATTACK_FADE })
	end,
	StopClip = function(instanceId: number, name: string)
		EnemiesController.StopClip(instanceId, name, Tune.ATTACK_FADE)
	end,
	Say = Tomb.Say,
}
mummyMoves.Bind(Tomb.Hooks)

-- A body's warning shown: what a mummy throws, dives or runs down onto it.
TelegraphController.OnShown:Connect(
	function(
		casterId: number,
		kind: number,
		center: Vector3,
		yaw: number,
		size: number,
		_: number,
		seconds: number,
		warningId: number
	)
		local entity = EnemyWorldRef:Search(casterId)
		local enemyData = if entity then EnemyWorld:get(entity, Components.Data) else nil
		-- A boss's moves are BossController's.
		if not enemyData or enemyData.IsBoss then return end
		local attack = mummyMoves.AttackOf(enemyData, kind, size)
		if attack and attack.BlowSound then Tomb.SetBlow(warningId, attack.BlowSound) end
		if attack and isShown[casterId] then mummyMoves.Shown(casterId, attack, kind, center, yaw, size, seconds) end
	end
)

ServerNetworkEnemies.AttackStarted.On(function(instanceId: number, attackIndex: number)
	local entity = EnemyWorldRef:Search(instanceId)
	if not entity or not isShown[instanceId] then return end
	local enemyData = EnemyWorld:get(entity, Components.Data)
	local attack = if enemyData then enemyData.Attacks[attackIndex] else nil

	if enemyData and attack then mummyMoves.AttackStarted(instanceId, enemyData, attack) end
	if enemyData and attack and enemyData.IsCreature then
		EnemiesController.Creatures.AttackStarted:FireSync(instanceId, enemyData, attackIndex, attack)
	end

	-- On the wind-up, not the blow, while it can still be answered.
	local at = positions[instanceId]
	if enemyData and attack and at then
		local sounds = enemyData.Sounds
		local cue = attack.Sound or (if sounds then sounds.Attack else nil)
		-- A crowd's swings and leaps are thinned out; a bigger blow (a fuse, a charge, a flier's dive) never waits.
		local isSmall = attack.Kind == "Melee" or (attack.Kind == "Pounce" and not enemyData.Flight)
		local now = os.clock()
		if cue and (now >= nextAttackSnarl or not isSmall) then
			nextAttackSnarl = now + Tune.ATTACK_SNARL_GAP
			Tomb.Say(instanceId, cue, at)
		end
	end

	-- A melee swing pressed up against a chest's ward lights its edge where the punch lands.
	if attack and attack.Kind == "Melee" and at and enemyData and Tomb.Ward.IsAny() then
		Tomb.Ward.Strike(at, enemyData.CollisionSize.Z * 0.5 + attack.Range + 2.5, attack.Delay)
	end

	-- A melee swing pressed up against a dome ripples its outer wall as the punch lands.
	if attack and attack.Kind == "Melee" and at and enemyData and domes.IsAny() then
		local reach = enemyData.CollisionSize.Z * 0.5 + attack.Range + 2.5
		local dome = domes.NearOutside(at :: any, reach, 5)
		local yaw = yaws[instanceId]
		if dome and dome.Part and yaw then
			local toX, toZ = dome.Center.x - at.X, dome.Center.z - at.Z
			local flatLen = math.sqrt(toX * toX + toZ * toZ)
			if flatLen > 1e-3 and math.sin(yaw) * toX + math.cos(yaw) * toZ > -0.25 * flatLen then
				local fistY = at.Y + enemyData.CollisionSize.Y * 0.6
				local dir = Vector3.new(at.X - dome.Center.x, fistY - dome.Center.y, at.Z - dome.Center.z)
				if dir.Magnitude > 1e-3 then
					local unit = dir.Unit
					local center = Vector3.new(dome.Center.x, dome.Center.y, dome.Center.z)
					local strength = if enemyData.CollisionSize.Y >= 5.8 then 1 else 0.75
					domeFx.StrikePart(dome.Part, center + unit * dome.Radius, unit, strength, attack.Delay)
				end
			end
		end
	end

	-- Its clip only where clips play (Tune.ANIMATION_DISTANCE): the snarl above is heard from anywhere.
	if not isAnimated[instanceId] then return end
	local model = EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel?
	local clips = if enemyData then EnemiesCore.GetClips(enemyData) else nil
	local animation = if clips then clips.Attacks[attackIndex] else nil
	if not model or not attack or not clips or not animation then return end
	Tomb.Release(instanceId)

	-- A Wrap loops its clip for the whole wind-up, the strips out to the graves it winds.
	if attack.Kind == "Wrap" then
		local track = getTrack(model, animation, ATTACK_PRIORITY, true)
		play(track, Tune.ATTACK_FADE)
		Tomb.Wrapping[track] = TimeCore.EnemyClock + attack.Delay
		if at then Tomb.StripsToGraves(at, yaws[instanceId] or 0, attack) end
		return
	end

	-- Stretched so its blow lands as the server's wind-up ends, or a thrown thing's as it is let go (TEnemyAttack.Thrown).
	local blowAt = if attack.Thrown then attack.Delay * (attack.ThrowShare or 0.5) else attack.Delay
	local speed = (attack.ClipImpact or EnemiesCore.ATTACK_CLIP_IMPACT) / math.max(blowAt, 0.05)
	local track = getTrack(model, animation, ATTACK_PRIORITY, false)
	play(track, Tune.ATTACK_FADE, speed)
	blendOut(track, clips)
end)

ServerNetworkEnemies.Positions.On(function(packet: buffer)
	EnemyPacker.UnpackInto(packet, netBase, positions, yaws, moving, lastUpdate, TimeCore.EnemyClock)
end)

-- `enemyData`'s templates (each look's, and its plain rig's: Swap) owed, one a frame (OnStart).
function Swap.Owe(enemyData: TData.TEnemy)
	if enemyData.IsBoss or enemyData.IsProp then return end
	for look = 1, if enemyData.Looks then #enemyData.Looks else 1 do
		local key = enemyData.Id + (look - 1) * Tune.LOOK_KEY_STEP
		if templates[key] then continue end
		table.insert(unbuiltRigs, { Data = enemyData, Key = key })
		-- Its plain rig too (Swap), built off the first: the list is taken from its end.
		table.insert(unbuiltRigs, 1, { Data = enemyData, Key = -key })
	end
end

-- The match's types, its map's own among them (TEnemy.Maps): their templates owed and what they are made of fetched
-- during preparation, before the first round.
ServerNetworkEnemies.TypesForMatch.On(function(dataIds: { number })
	local ahead: { Animation } = {}
	for _, dataId in dataIds do
		local enemyData = ENEMIES[dataId]
		if not enemyData then continue end
		if not enemyData.IsProp and EnemiesCore.HasModel(enemyData) then
			local timed = EnemiesCore.GetTimedClips(enemyData)
			table.move(timed, 1, #timed, #ahead + 1, ahead)
		end
		if enemyData.IsBoss then
			getTemplate(enemyData, enemyData.Id, true)
		elseif enemyData.Maps then
			Swap.Owe(enemyData)
		end
	end
	Tomb.WarmClips(ahead)
	Tomb.WarmEnemies(dataIds)
end)

MatchController.OnChanged:Connect(remark)

-- Every clip at the rate of the match's clock times the enemies': a freeze or a pause stops them where they stand, a
-- slow motion slows them, and a thaw lets them go again. A body held stiff stays stopped. An ease fires the clock's
-- change every frame, so the clips follow it in steps (each step is an AdjustSpeed a playing clip), landing on 0 and
-- 1 exactly.
local function rescaleClips()
	local scale = TimeCore.TimeScale * TimeCore.EnemyTimeScale
	if scale == clipScale then return end
	if scale ~= 0 and scale ~= 1 and math.abs(scale - clipScale) < Tune.CLIP_RESCALE_STEP then return end
	clipScale = scale

	for _, instanceId, model in ModelQuery do
		local tracks = modelTracks[model :: any]
		if not tracks then continue end
		local trackScale = if stiffYaws[instanceId] then 0 else scale
		for _, track in tracks do
			if playingTracks[track] and not unscaledTracks[track] then
				track:AdjustSpeed(trackScale * (trackSpeeds[track] or 1))
			end
		end
	end
end

TimeCore.OnEnemyTimeScaleChange:Connect(rescaleClips)
TimeCore.OnTimeScaleChange:Connect(rescaleClips)

-- After the Animator and the renderer's own writes: each blend reads the pose just made and writes over it.
local function stepBlends(dt: number)
	for blend in steppingBlends do
		blend:Step(dt, if unscaledBlends[blend] then 1 else clipScale)
		if not blend:IsActive() then steppingBlends[blend] = nil end
	end
end

-- Every spider body's legs (Utils/spiderLegs), last of all: on the IK while its Idle is all it plays (and any clip
-- that leaves them: PlayClip's LeavesLegs), handed to its clips for every other move (each starts and ends in the IK's stance), eased between over LEG_HANDOVER. A one-shot
-- a blend cut stays in playingTracks, so the engine is asked whether it still plays.
local function stepLegs(dt: number)
	local clipDt = dt * clipScale
	for instanceId, legs in legRigs do
		local entity = EnemyWorldRef:Search(instanceId)
		local model = if entity then EnemyWorld:get(entity, Components.Model) :: TData.TEnemyModel? else nil
		local enemyData = if entity then EnemyWorld:get(entity, Components.Data) else nil
		if not model or not enemyData or not isAnimated[instanceId] then
			if legs.IsPlanted then spiderLegs.Release(legs) end
			continue
		end

		local clips = clipsById[enemyData.Id]
		local idle = if clips then clips.Idle else nil
		local isOwn = true
		local tracks = modelTracks[model]
		if tracks then
			for animation, track in tracks do
				if animation == idle or leglessTracks[track] then continue end
				if not playingTracks[track] or not track.IsPlaying then continue end
				isOwn = false
				break
			end
		end

		local step = dt / Tune.LEG_HANDOVER
		local weight = math.clamp(legs.Weight + (if isOwn then step else -step), 0, 1)
		spiderLegs.Step(legs, if stiffYaws[instanceId] then 0 else clipDt, weight)
	end
end

local function applyGraphicsScale()
	local scale = GraphicsQualityController.Scale()
	local distance = BASE_ANIMATION_DISTANCE * scale
	animationDistanceSq = distance * distance
	maxAnimated = math.max(1, math.round(BASE_MAX_ANIMATED * scale))
	animatedRadiusSq = animationDistanceSq
	local render = math.clamp(Tune.RENDER_DISTANCE * scale, Tune.MIN_RENDER_DISTANCE, Tune.MAX_RENDER_DISTANCE)
	renderDistanceSq = render * render
	local reach = Tune.FLASH_REACH[GraphicsQualityController.Tier()] or Tune.MAX_RENDER_DISTANCE
	Swap.MostSq = reach * reach
	Swap.UnseenStride = Tune.UNSEEN_STRIDES[GraphicsQualityController.Tier()] or 1
end

EnemiesController.OnStart = function()
	EquipmentTricksController.SetBodyTaker(function(feet: Vector3)
		return EnemiesController.HoldCorpse(feet, Tune.CORPSE_TAKE_REACH)
	end)
	EquipmentTricksController.SetBodyFinder(EnemiesController.GetCFrame)
	EquipmentTricksController.SetBodiesNear(EnemiesController.IdsNear)
	-- The bodies the abilities set and carry are these.
	Bodies.GetCFrame = EnemiesController.GetCFrame
	Bodies.SetStiff = EnemiesController.SetStiff
	Bodies.SetTint = EnemiesController.SetTint
	Bodies.Drive = EnemiesController.Drive
	Bodies.Fly = EnemiesController.Drive
	Bodies.IdsNear = EnemiesController.IdsNear
	Bodies.HueOf = function(instanceId: number): Color3?
		local entity = EnemyWorldRef:Search(instanceId)
		local enemyData = if entity then EnemyWorld:get(entity, Components.Data) else nil
		local pieces = if enemyData then enemyData.Pieces else nil
		return if pieces then pieces.Hero else nil
	end
	Bodies.Swallow = function(instanceId: number, isSwallowed: boolean)
		Tomb.Taken[instanceId] = if isSwallowed then true else nil
	end
	Bodies.Stow = function(instanceId: number, how: ("Away" | "Ready")?)
		if how == "Away" and Tomb.Stowed[instanceId] == "Away" then return end
		Tomb.Stowed[instanceId] = if how == "Away" then "Leaving" else how
	end
	Bodies.Shape = function(instanceId: number): (vector?, boolean)
		local enemyData = enemyDataOf(instanceId)
		if not enemyData then return nil, false end
		return EnemiesCore.AimShape(enemyData), enemyData.Boss ~= nil
	end
	EnemiesController.OnEnemyKilled:Connect(function(instanceId: number, _, _, _, at: Vector3)
		Bodies.Killed:FireSync(instanceId, at)
	end)
	applyGraphicsScale()
	GraphicsQualityController.OnChanged:Connect(applyGraphicsScale)
	-- A map's own monsters wait for the match to say which map it is (TypesForMatch).
	for _, enemyData in DataCore.Enemies.All do
		if not enemyData.Maps then Swap.Owe(enemyData) end
	end
	-- Each part timed apart, so that a benchmark on a phone says which of them the crowd costs.
	local stepRigs = frameLabel("Enemies.rigs", function()
		Swap.StepDoomed()
		local budget = drainRigQueue(Tune.MAX_CLONES_PER_FRAME)
		local unbuilt = if budget > 0 then table.remove(unbuiltRigs) else nil
		if unbuilt then
			getTemplate(unbuilt.Data, unbuilt.Key, true)
			budget -= 1
		end
		refillReserves(budget)
	end)
	local stepSwaps = frameLabel("Enemies.swaps", Swap.Step)
	local stepBodies = frameLabel("EnemiesRender", update)
	local fadeBlends = frameLabel("Enemies.blends", stepBlends)
	local walkLegs = frameLabel("Enemies.legs", stepLegs)
	-- PreSimulation runs after the Animator has posed the rigs for the frame, so these root writes land last.
	RunService.PreSimulation:Connect(frameLabel("EnemiesController", function(dt: number)
		EnemyImpacts.BeginFrame()
		stepRigs()
		stepSwaps()
		stepBodies(dt)
		fadeBlends(dt)
		walkLegs(dt)
		Tomb.Step(dt)
		if next(Loops.Owed) then Loops.Step() end
		Tomb.SetFighting(EnemiesController.Count > 0)
	end))
end

EnemiesController.OnSelfCharacterAdded = function(_, characterEntity: any)
	selfEntity = characterEntity
end

EnemiesController.OnSelfCharacterRemoving = function()
	selfEntity = nil
end

return Ignis.Register(EnemiesController)
