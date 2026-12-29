-- A boss's fight (PlanBosses.md): which of its attacks it makes and when, and the ones that are more than a ground
-- warning: a charge's run and skid, a dive under the floor, the guards it raises and the shield they hold up, a pounce's
-- leap, a brood's hang out of reach over the egg sacs it lays and the webs it throws from there, a walk in darts, and
-- the execution of a player killed while it is up. Also what players' gadgets do to it: slowed by foam, baited by a
-- decoy, each once in a while (canControl).
--
-- enemiesUpdate walks a boss between attacks and never starts one; while busy here its AttackWindup is positive (the
-- body held where it stands, keeping its yaw), and through a run or a dive this moves it. Every warning goes through
-- EnemyAttacksService.Telegraph, so what is drawn is what hurts. Clients are told each move (Bosses.Move) to play its
-- clip and drive the body exactly where it goes here. Everything runs on TimeCore.EnemyClock, so a freeze, a pause
-- or an intro holds the fight where it stands.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local CharacterService = require(script.Parent.CharacterService)
local DefenseService = require(script.Parent.DefenseService)
local EnemiesService = require(script.Parent.EnemiesService)
local EnemyAttacksService = require(script.Parent.EnemyAttacksService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local NavService = require(script.Parent.NavService)
local TimeService = require(script.Parent.TimeService)
local coreGiant = require(script.Parent.Parent.Utils.coreGiant)
local crystalRex = require(script.Parent.Parent.Utils.crystalRex)
local newcomers = require(script.Parent.Parent.Utils.newcomers)
local redQueen = require(script.Parent.Parent.Utils.redQueen)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TelegraphCore = require(ReplicatedStorage.Shared.Core.TelegraphCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EExecutionStages = require(ReplicatedStorage.Types.Enums.EExecutionStages)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkBosses = Network.Server.Bosses

local ENEMIES = DataCore.Enemies.ById
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local NO_NODE = ArenaCore.NO_NODE

local BossQuery =
	EnemyWorld
		:query(Components.Position, Components.Yaw, Components.CurrentHealth, Components.MaxHealth, Components.Data)
		:with(Tags.Boss)
		:cached()
-- Who a boss goes for: standing.
local CharactersQuery = World:query(Components.HumanoidRootPart, Components.Humanoid, Components.InstanceId)
	:with(Tags.Character, Tags.Alive)
	:cached()

local Tune = table.freeze({
	-- Seconds a boss walks after one attack before it may start the next: room to turn and come on.
	REST = 0.35,
	-- How often a free boss looks for its next move.
	THINK_SECONDS = 0.1,
	-- Of the moves that would land, each is drawn by weight: 1, plus up to FRESH_WEIGHT as FRESH_SECONDS pass since
	-- it was last made, and the move it just made at REPEAT_SHARE of that. Moves it has not shown in a while come up.
	FRESH_WEIGHT = 2,
	FRESH_SECONDS = 20,
	REPEAT_SHARE = 0.25,
	-- A charge leads its target at most this many degrees off the straight line to them: wide enough that a runner
	-- who keeps running meets it, since its wind-up and run give them seconds to cross a narrower lead.
	CHARGE_LEAD_ARC = 45,
	-- A chained charge turns onto its target only within this many degrees of straight back; farther round, it stops.
	CHAIN_ARC = 45,
	-- A target this much higher or lower than the boss counts this many studs farther when picking whom to go for.
	LEVEL_GAP = 6,
	LEVEL_PENALTY = 25,
	-- A boss that moved less than this in STUCK_SECONDS while its target is beyond its reach is stuck.
	STUCK_STUDS = 3,
	STUCK_SECONDS = 3,
	-- Its health is held this share of a line it has yet to answer (updateStop): under it, so it counts as crossed.
	STOP_SHARE = 0.999,
	-- A charge shorter than this, a wall in the way, is not worth making.
	MIN_CHARGE = 15,
	-- The charge's line is traced this finely, and a floor this much lower than the last ends it (a ledge).
	TRACE_STEP = 1,
	LEDGE_DROP = 1,
	-- Where the body's flanks are traced from as well as its feet and snout, as shares of (BodyFront, BodyHalfWidth):
	-- a run or a skid stops before any of them meets a wall.
	FLANK_PROBES = table.freeze({
		table.freeze({ 0.45, 1 }),
		table.freeze({ 0.45, -1 }),
		table.freeze({ 0, 1 }),
		table.freeze({ 0, -1 }),
	}),
	-- A chained charge turns round only with room for its head (this share of BodyFront) and its tail (this share
	-- behind) all the way round, checked this many times along the turn.
	TURN_HEAD = 0.9,
	TURN_TAIL = 0.7,
	TURN_PROBES = 6,
	-- A turn within TURN_EITHER degrees of straight back goes either way round, by room and then at random; one
	-- whose short way meets a wall goes the long way when that is at most TURN_LONG_MOST degrees.
	TURN_EITHER = 45,
	TURN_LONG_MOST = 240,
	-- Walking, a way this many degrees or more off its face is stepped round onto on its turn clips (BossesCore.TURNS)
	-- rather than walked round, at most once every TURN_REST seconds; under it the walk turns it at its TurnRate.
	TURN_FROM = 50,
	TURN_REST = 1,
	-- A charge's run is this many times as fast as authored: its tempo to this power, so it opens slower and ends
	-- faster without its clip's feet sliding far.
	RUN_TEMPO_POWER = 0.5,
	-- How far a lead can carry a spine or a dive past where its target stands (a charge's is held by
	-- CHARGE_LEAD_ARC instead), and the speed under which a target is standing still (studs a second): its spines then
	-- land round it on every side.
	LEAD_MAX = 30,
	STILL_SPEED = 4,
	-- A volley's salvo: the leading spine where its target is running, the next on the side it would cut to, then
	-- one where it stands, the other side, and the rest scattered this far round the leading one. A salvo's spines
	-- leave a beat apart this short, a spray rather than a line.
	SPINE_FLICK = 10,
	SPINE_SCATTER = table.freeze({ 6, 13 }),
	SPINE_STAGGER = 0.08,
	-- The run hits what its front meets: this far ahead of Root, the line's width across, this high above its floor.
	-- Its warning is drawn that long and wide (showLine): the warning is the hitbox.
	RAM_REACH = 15,
	RAM_HEIGHT = 10,
	-- Who it runs over is thrown along the run, up, and out to the side they stood on (studs a second).
	KNOCK_ALONG = 55,
	KNOCK_UP = 38,
	KNOCK_SIDE = 22,
	-- A dive runs under the floor for at least this long, and lands on its target's floor or this close to it.
	MIN_UNDER = 0.6,
	-- Under the floor it steers after its target, turning at most DIVE_TURN degrees a second: a target who keeps
	-- running is followed, one who cuts hard at the last moment makes it overshoot and come round. It leaves the hole
	-- at DIVE_LAUNCH of its speed, up to full over DIVE_RAMP seconds, and lunges at DIVE_LUNGE times it over the last
	-- DIVE_LUNGE_STUDS. It comes up once its head is DIVE_CATCH from them, or wherever it is after MAX_UNDER.
	DIVE_TURN = 130,
	DIVE_LAUNCH = 0.45,
	DIVE_RAMP = 0.5,
	DIVE_LUNGE = 1.35,
	DIVE_LUNGE_STUDS = 22,
	DIVE_CATCH = 4,
	MAX_UNDER = 6,
	-- A story's dive: up wherever it is asked for after this long under, its circle this long (it is a scene's, nobody
	-- has to dodge it), so little is left for its place to go wrong in.
	STORY_UNDER = 2,
	STORY_WARNING = 0.6,
	-- Caught up, it darts on under the floor to where it comes up (TEnemyAttack.Lead ahead of its target) in this
	-- long: the crack shoots out ahead of them as their circle shows.
	DIVE_DART_SECONDS = 0.2,
	-- Its crack is told to clients a leg at a time, this often: it is not known ahead.
	CRACK_LEG_SECONDS = 0.1,
	-- Guards rise this far from the boss, and closer when there is no floor out there.
	GUARD_RADIUS = 28,
	GUARD_RADIUS_NEAR = 16,
	GUARD_FLOOR_REACH = 10,
	-- A body under the floor is out of reach for as long as this; let go as it bursts up.
	UNDER_IMMUNITY = 1e9,
	RISE_IMMUNITY = 0.05,
	-- A kind of control from players' abilities takes on a boss once, then it shrugs that kind off for this long, whoever
	-- casts it: a party takes turns with its gadgets rather than chaining one.
	WISE_SECONDS = 15,
	-- Slowed, it walks at this share of its speed and each move it starts takes 1 / this as long.
	SLOW_PACE = 0.6,
	-- A pounce's flight: its distance at the attack's Speed, held between these (seconds), on BossesCore.LeapPoint's
	-- arc. A chained one goes this long after it lands, at a target at least CHAIN_POUNCE_MIN away.
	POUNCE_FLIGHT = table.freeze({ 0.55, 1.4 }),
	CHAIN_POUNCE_AFTER = 0.9,
	CHAIN_POUNCE_MIN = 14,
	-- What it looks for somebody from and at, over its feet and theirs (hasInSight).
	SIGHT_UP = 6,
	SIGHT_AT = 3,
	-- A spray (stepSpray) sweeps this far either side of its front (radians), and is given up once nobody has been in
	-- it, nor within SPRAY_PAST studs past its reach, for this long.
	SPRAY_ARC = math.rad(62),
	SPRAY_PAST = 8,
	SPRAY_LOST = 0.45,
	-- A front strike turns at most this far off the straight line to lay a blade on its target (radians).
	STRIKE_TURN = 0.55,
	-- A brood: its sacs are laid this long after it starts (up its line by then).
	BROOD_LAY = 1.4,
	-- Down at a line of its shield, it takes at most this share of the next quarter before the shield is up
	-- (updateStop).
	RAISING_SHARE = 0.5,
	-- A pounce that lands with its line crossed is seen to land before it goes on (stepLine).
	LANDING_HELD = 0.35,
	-- Its young hatch this far round where their sac stood.
	HATCH_SPREAD = 2.5,
	-- A web thrown from its line (TEnemyWeb) is not aimed at a player one still holds, nor for this long after.
	WEB_GRACE = 4,
	-- Whoever a web holds, its young go for: the ones within WEB_YOUNG_REACH studs of them and not within
	-- WEB_YOUNG_BUSY of somebody else, at WEB_RUSH times their speed until the hold lets go. None free, the sac
	-- nearest them hatches for it.
	WEB_YOUNG_REACH = 40,
	WEB_YOUNG_BUSY = 8,
	WEB_RUSH = 1.45,
	-- A walk in darts (TEnemySkitter): how often a dart round its target changes side, and how often it closes in
	-- instead of going round.
	SKITTER_SWITCH = 0.3,
	SKITTER_LUNGE = 0.3,
	-- A player wading in one of its web patches is pounced on from this near, whatever the pounce's MinRange, and
	-- that pounce weighs this many times as much in the draw. A patch counts under feet this far above or below it.
	SNARED_MIN = 14,
	SNARED_WEIGHT = 3,
	PATCH_HEIGHT = 3,
	-- An execution (TEnemyExecution). Where it stands for it: before the body the way it came at it, else round it by
	-- these degrees in turn, on a floor within EXECUTION_LEVEL of the body's with the escape's landing on it too. A
	-- body killed in the air lies on the floor up to EXECUTION_DROP under it.
	EXECUTION_BEARINGS = table.freeze({ 0, 30, -30, 60, -60, 90, -90, 135, -135, 180 }),
	EXECUTION_LEVEL = 1,
	EXECUTION_DROP = 12,
	-- A side is clear when the arena stands in no more than this share of the scene's shots (BossesCore.ShotsBlocked:
	-- one key in twenty walled, or a few with something a client fades).
	EXECUTION_CLEAR = 0.05,
	-- It walks to its spot at this many times its speed when that is a clear line at most EXECUTION_WALK_MAX long,
	-- turning onto the body at EXECUTION_TURN radians a second, and pounces there otherwise (one that cannot leap
	-- walks a clear line of any length, and dives under a wall in the way). A spot not reached
	-- within EXECUTION_SECONDS of setting off is given up: the body bursts as any other.
	EXECUTION_WALK = 1.6,
	EXECUTION_WALK_MAX = 34,
	EXECUTION_TURN = 5,
	-- Walking there it slows to this share of its speed while it faces away from its way, and steers at a point this
	-- share of the way off its spot (at most EXECUTION_LEAD_MAX studs) back down the scene's line, until it is
	-- EXECUTION_CLOSE off it.
	EXECUTION_CRAWL = 0.25,
	EXECUTION_LEAD = 0.4,
	EXECUTION_LEAD_MAX = 10,
	EXECUTION_CLOSE = 4,
	EXECUTION_SECONDS = 9,
	-- The ending is settled no sooner than this after it is free of the move the kill found it in (what is left of
	-- that is not time it spends over the body). It is what buying the escape takes from going down: REVIVE is up
	-- 3.3 s in (HudController's Down), then the purchase dialog, its hold on the pay button, the payment and the
	-- save. So the scene starts no sooner than this less its clip's time to the lock, and a boss with time in hand
	-- walks slower to stand there as it may start, or waits on its spot.
	EXECUTION_BUY_SECONDS = 11,
	-- With somebody else standing it fights on, and sets off for the body this long before the scene may start: a
	-- walk of EXECUTION_WALK_MAX at 0.7 of its speed, or all but the last of a pounce's landing (a boss that dives
	-- there instead: its dive's own length, diveSeconds). Meanwhile it starts no move that would not be over by then;
	-- one of no set length (a leap, a run) counts as EXECUTION_MOVE_SECONDS.
	EXECUTION_APPROACH = 3.5,
	EXECUTION_MOVE_SECONDS = 4,
	-- A dive to the body's spot: about this long under the floor on top of its sink, warning and rise.
	EXECUTION_DIVE_UNDER = 1,
	-- A body whose legs are a walk clip goes to its spot at one pace, never under this share of its own speed: with
	-- more time in hand than that walk takes it waits where it is first. Slower, the clip crawled; unpaced, the feet
	-- slid (the T-Rex stepping on the spot for 7 s over a walk of 0.1 studs a second, read back in a playtest).
	EXECUTION_PACE_MIN = 0.45,
	-- An escaped player's new body is let go this long after the clip stands them up: every client has swapped the
	-- scene's body for it by then.
	EXECUTION_STAND_MARGIN = 0.25,
	-- A killed player counts as down for good this long after their view of the kill ends (BossesCore.KillViewEnd):
	-- their client's clock runs a ping behind, and a match ended first stops it short of the view's end.
	EXECUTION_VIEW_MARGIN = 0.25,
	-- An R6 root's centre over its feet.
	ROOT_HEIGHT = 3,
	-- The body awake (BossesCore.CRAWL). The boss's own blow throws it clear when it falls within THROW_NEAR of the
	-- boss: onto the first of THROW_CLEAR studs off that is level floor the boss can walk a straight line to, the
	-- body's way there clear of walls, tried the way the blow sent it and round to THROW_SIDE degrees either side.
	-- It then crawls at most CRAWL_MOST studs, stopping CRAWL_HEAD short of a wall or a ledge; a way with less than
	-- CRAWL_ROOM to crawl costs a side up to CRAWL_COST of a walled shot. CRAWL_LIKELY: how far it has gone by a
	-- scene that starts on time.
	THROW_NEAR = 20,
	THROW_CLEAR = table.freeze({ 26, 21, 16 }),
	THROW_SIDE = 90,
	CRAWL_MOST = 18,
	CRAWL_HEAD = 4,
	CRAWL_ROOM = 8,
	CRAWL_COST = 0.5,
	CRAWL_LIKELY = 15,
	-- A snare (TEnemySnare) is thrown no sooner than this after it is planned: the boss turns onto the body first.
	SNARE_TURN = 0.5,
	-- Hauled in, the body is on its way from SNARE_START of the haul's seconds (the line spat, tight and taken).
	SNARE_START = 0.25,
})

-- What players can do to a boss (canControl): slow it (foam), or bait its next move (a decoy).
type TControl = "Slow" | "Lure"

-- A decoy it goes for: the lure's id (EnemyMovementService.SetLure) and where it stands.
type TBait = { Id: number, Feet: vector }

-- A turn on the spot on its turn clips (beginSpotTurn): from yaw From by Delta radians (+ to its left), clip Angle of Set
-- (BossesCore.TURNS).
-- WasBusy: it was held by a move already (an execution's walk), which keeps it once the turn is done.
type TSpotTurn = {
	Set: string,
	From: number,
	Delta: number,
	Angle: number,
	StartedAt: number,
	Length: number,
	WasBusy: boolean,
}

type TRun = {
	Index: number,
	Attack: TData.TEnemyAttack,
	-- Studs a second, set by its tempo when it began (runSpeed), and that wind-up tempo.
	Speed: number,
	Tempo: number,
	-- Turning onto its first line, which it winds up for once round (beginCharge).
	IsOpening: boolean,
	Phase: "Run" | "Skid" | "Turn",
	PhaseAt: number,
	From: vector,
	Direction: vector,
	Length: number,
	Traveled: number,
	-- The skid's own line: where it starts and how far it can slide before a wall.
	SkidFrom: vector,
	SkidRoom: number,
	TurnFrom: number,
	TurnTo: number,
	ChainsLeft: number,
	Hit: { [any]: boolean },
	HitDefenses: { [number]: boolean },
}

-- A dive's tunnel under the floor (stepBurrow): its head and heading (a yaw), whom it is after and where they stood
-- last, and the leg of its crack not yet sent.
type TBurrow = {
	Index: number,
	Attack: TData.TEnemyAttack,
	-- Its circle's seconds once it comes up.
	Warning: number,
	StartedAt: number,
	Head: vector,
	Heading: number,
	Target: any,
	TargetFeet: vector,
	LegFrom: vector,
	LegAt: number,
	-- A dive to a body it is to finish: up exactly on Spot, facing Face, after nobody.
	Spot: vector?,
	Face: number?,
	-- A story's dive (DiveTo): where it comes up, asked until it breaks the floor (`untilUp` seconds on).
	Aim: TDiveAim?,
}

-- Where a story has a boss come up, `untilUp` seconds from now, and the way it faces; nil keeps the last answer.
export type TDiveAim = (untilUp: number) -> (vector?, number?)

-- A pounce in the air (stepLeap): from where it left to where it lands, over Flight seconds from LeftAt.
type TLeap = {
	Index: number,
	Attack: TData.TEnemyAttack,
	From: vector,
	To: vector,
	LeftAt: number,
	Flight: number,
	Tempo: number,
	ChainsLeft: number,
}

-- A spray under way (TEnemyAttack.Reach), swept across its front from From to EndsAt: thrown from where it stands
-- facing Yaw, at nobody since LostAt. StartedAt is its clip's first second. IsOver: given up, and coming down.
-- IsLineOwed: down at a line of its shield, whose move starts once it is down (stepLine).
type TSpray = {
	Index: number,
	Attack: TData.TEnemyAttack,
	Yaw: number,
	Tempo: number,
	From: number,
	EndsAt: number,
	LostAt: number?,
	StartedAt: number,
	IsOver: boolean,
	IsLineOwed: boolean,
}

-- A brood under way: up its line until EndsAt (or every sac popped), then down.
type TBrood = {
	Index: number,
	Attack: TData.TEnemyAttack,
	EndsAt: number,
	IsLaid: boolean,
	-- The enemy clock its next web is thrown at, and how many it has thrown: each goes at the next player in turn.
	NextWebAt: number,
	WebsThrown: number,
	-- Where each sac laid stands: one popped is gone from the world, and its young still come out there.
	Spots: { [any]: vector },
}

-- A web patch one of its globs left: slowing whoever wades in it from From until Until (the enemy clock).
type TPatch = { Center: vector, Radius: number, From: number, Until: number }

-- A player killed while it is up, being finished (TEnemyExecution): waiting for the move it is in to end (fighting
-- on until SetOffAt while somebody else stands), going to where it stands for the scene (on its legs, or leaping or
-- diving there whatever its cooldown when it cannot walk it), then the scene from StartedAt. A revive asked for
-- before the ending is locked makes it the escape; one asked for after, on a kill, is given once the scene is over. A
-- kill's clip over, the boss is back in its fight while the player's view of it runs out (View): only they are still
-- held.
type TExecution = {
	Player: Player,
	Kit: TData.TEnemyExecution,
	-- Where the boss stands for the scene and the yaw it faces. A boss that goes to the body follows the crawl with
	-- it; one that brings the body in (TEnemySnare) picks it once it is free.
	Stand: vector,
	Yaw: number,
	-- Snare: its web is thrown and the body is on its way in (TEnemySnare).
	Phase: "Wait" | "Walk" | "Snare" | "Scene" | "View",
	ClaimedAt: number,
	-- The body awake: its middle on the floor at Lain, crawling the way CrawlYaw faces from CrawlAt (the enemy clock
	-- its crawl's own clock starts at) for at most CrawlRoom studs.
	Lain: vector,
	CrawlYaw: number,
	CrawlAt: number,
	CrawlRoom: number,
	-- A snare: the enemy clock its web's clip may start at, the one its net lands at and where the body is then.
	WebAt: number,
	HitAt: number,
	Caught: vector,
	-- The enemy clock the scene may start at (Tune.EXECUTION_BUY_SECONDS), and the one it leaves its fight for the
	-- body at: math.huge until the move the kill found it in is over (clockExecution).
	StartAt: number,
	SetOffAt: number,
	-- On its way on its legs, or waiting on its spot: clients have been told (EExecutionStages.Approach).
	IsStalking: boolean,
	StartedAt: number,
	HasPounced: boolean,
	-- The share of its own speed it walks to its spot at when its legs are a walk clip, as clients were told
	-- (EBossMoves.Pace); nil before it sets off, and for legs on IK.
	Pace: number?,
	IsLocked: boolean,
	IsEscape: boolean,
	ReviveAfter: boolean,
	-- Killed while the boss was finishing somebody else: it waited its turn down, so its time to buy the escape is
	-- counted from its death (clockExecution).
	IsQueued: boolean,
}

-- IsScene: an execution's, which goes on whatever its boss is broken off (cancel).
type TStep = { At: number, Run: () -> (), IsScene: boolean? }

type TBoss = {
	Entity: any,
	InstanceId: number,
	Data: TData.TEnemy,
	Kit: TData.TEnemyBoss,
	Steps: { TStep },
	IsBusy: boolean,
	BusyUntil: number,
	ReadyAt: { [number]: number },
	ReachedAt: number,
	StrandedSince: number?,
	MovedFrom: vector,
	MovedAt: number,
	-- How many of its Summon's health lines it has roared at (summonsDue).
	Summoned: number,
	-- The enemy clock each attack was last made at, and the last one made: what the draw weighs (weightOf).
	UsedAt: { [number]: number },
	LastIndex: number,
	Guards: { [any]: number },
	GuardTotal: number,
	ShieldEndsAt: number,
	-- In the move that raises its shield, before the shield is up (updateStop).
	IsRaising: boolean,
	-- The enemy clock the end of a move that nothing cuts short is over at: a landing, a rise, lying dazed (stepLine).
	HeldUntil: number,
	-- How far through its phases it was when its HealthStop was last written (updateStop).
	StopAt: number,
	Run: TRun?,
	Turn: TSpotTurn?,
	TurnedAt: number,
	Burrow: TBurrow?,
	Leap: TLeap?,
	Brood: TBrood?,
	Spray: TSpray?,
	NextThinkAt: number,
	-- The console's next move for it (ForceNext): an attack's clip name or kind, any range or cooldown.
	Forced: string?,
	-- Its own walk speed, and the enemy clock its slow ends at (0: not slowed).
	WalkSpeed: number,
	-- What WalkSpeed is of its Data's speed, which is what a Pace is told in (EBossMoves): 1 but for a boss whose armor
	-- holds it back (crystalRex).
	Stride: number,
	SlowUntil: number,
	-- The enemy clock each kind of control takes on it again from (canControl).
	WiseUntil: { [TControl]: number },
	-- The decoy it is going for, and the one its charge is running down.
	Bait: TBait?,
	Crushing: TBait?,
	-- Its young still alive, by the walk speed each hatched with, and the enemy clock each rushes a held player
	-- until (sendYoung).
	Young: { [any]: number },
	Rushing: { [any]: number },
	-- The web patches its globs have left (layPatch).
	Patches: { TPatch },
	-- Its walk in darts (stepWalk): in a dart or holding, until when, at what share of its speed, round which side
	-- of its target (1 or -1), and the walk speed last written.
	IsDarting: boolean,
	SkitterUntil: number,
	SkitterPace: number,
	SkitterSide: number,
	WalkWritten: number,
	-- The player it is finishing, the ones killed meanwhile that it finishes next in turn (oldest first), and everyone
	-- it has: once per player per arrival.
	Execution: TExecution?,
	Queue: { TExecution },
	Executed: { [Player]: boolean },
	-- The Crystal T-Rex's armor, heart and ambush (crystalRex); nil for every other.
	Rex: crystalRex.TRex?,
	-- The Red Queen's eggs and swings (redQueen); nil for every other.
	Queen: redQueen.TQueen?,
	-- The great pool's giants (coreGiant), stepped there and by nothing else here; nil for every other.
	Giant: coreGiant.TGiant?,
	-- Handed to its ending's scene (LetGo): nothing here moves it any more.
	IsLetGo: boolean,
}

local BossService = {}

local bosses: { [any]: TBoss } = {}
-- What a boss attack lands besides itself, built once per attack: a Quake's last ring, a Summon's roar.
local finishers: { [TData.TEnemyAttack]: TData.TEnemyAttack } = {}
local reusableDefenses: { number } = {}
local reusableFootprint: { [number]: boolean } = {}
-- The enemy clock each character caught in a brood's web is held until (catchInWeb).
local webbedUntil: { [any]: number } = {}
-- A brood's web as the two warnings it shows, built once per attack (webShapesOf).
local webShapes: { [TData.TEnemyAttack]: { Circle: TData.TEnemyAttack, Middle: TData.TEnemyAttack } } = {}

-- ============================== Helpers ==============================

local function fireMove(
	boss: TBoss,
	move: number,
	index: number,
	from: vector,
	to: vector,
	value: number,
	tempo: number?
)
	ServerNetworkBosses.Move.FireAll(boss.InstanceId, move, index, from :: any, to :: any, value, tempo or 1)
end

local function schedule(boss: TBoss, time: number, run: () -> ())
	table.insert(boss.Steps, { At = time, Run = run })
	table.sort(boss.Steps, function(a, b)
		return a.At < b.At
	end)
end

local function scheduleScene(boss: TBoss, time: number, run: () -> ())
	table.insert(boss.Steps, { At = time, Run = run, IsScene = true })
	table.sort(boss.Steps, function(a, b)
		return a.At < b.At
	end)
end

-- Held where it stands until `untilTime` (math.huge until a move lets it go itself), on attack `index` so the
-- movement update holds it rather than walking it.
local function setBusy(boss: TBoss, index: number, untilTime: number)
	boss.IsBusy = true
	boss.BusyUntil = untilTime
	EnemyWorld:set(boss.Entity, Components.AttackIndex, index)
	EnemyWorld:set(boss.Entity, Components.AttackWindup, 1)
end

local function setFree(boss: TBoss)
	boss.IsBusy = false
	EnemyWorld:set(boss.Entity, Components.AttackWindup, 0)
end

local function markUsed(boss: TBoss, index: number, now: number)
	boss.UsedAt[index] = now
	boss.LastIndex = index
end

-- `tempo` made 1 / SLOW_PACE as long while it is slowed.
local function paced(boss: TBoss, tempo: number): number
	return if TimeCore.EnemyClock < boss.SlowUntil then tempo / Tune.SLOW_PACE else tempo
end

-- Its rests' and cooldowns' tempo now (BossesCore.Tempo).
local function tempoOf(boss: TBoss, share: number): number
	local queen = boss.Queen
	local rest = if queen then redQueen.Rest(queen) else crystalRex.Rest(boss.Rex)
	return paced(boss, BossesCore.Tempo(boss.Kit, share)) * rest
end

-- Its wind-ups' and clips' tempo now (BossesCore.WindupTempo).
local function windupTempoOf(boss: TBoss, share: number): number
	return paced(boss, BossesCore.WindupTempo(boss.Kit, share))
end

-- A charge's run at `tempo`: slower than authored at a slow pace, faster at a fast one.
local function runSpeed(attack: TData.TEnemyAttack, tempo: number): number
	return (attack.Speed or 50) / tempo ^ Tune.RUN_TEMPO_POWER
end

local function flatDirection(from: vector, to: vector): vector?
	local flat = vector.create(to.x - from.x, 0, to.z - from.z)
	local length = vector.magnitude(flat)
	if length < 1e-3 then return nil end
	return flat / length
end

local function yawOf(direction: vector): number
	return math.atan2(direction.x, direction.z)
end

-- The nearest standing character: (feet, character entity, its id, flat distance), a level apart counting farther.
local function nearestTarget(from: vector): (vector?, any, number, number)
	local bestFeet: vector? = nil
	local bestEntity, bestId, bestScore, bestDistance = nil, 0, math.huge, math.huge
	for characterEntity, rootPart, humanoid, characterId in CharactersQuery do
		local feet = getCharacterFeet(rootPart, humanoid, 0)
		local dx, dz = feet.x - from.x, feet.z - from.z
		local distance = math.sqrt(dx * dx + dz * dz)
		local score = distance + if math.abs(feet.y - from.y) > Tune.LEVEL_GAP then Tune.LEVEL_PENALTY else 0
		if score >= bestScore then continue end
		bestScore = score
		bestFeet, bestEntity, bestId, bestDistance = feet, characterEntity, characterId, distance
	end

	return bestFeet, bestEntity, bestId, bestDistance
end

-- How far a body can run from `from` along `direction` (at most `limit`) before a wall, a ledge or the map's edge.
-- Over drops (`isOverDrops`: a snout or a flank, high off the floor) only a wall ends it.
local function traceLine(from: vector, direction: vector, limit: number, isOverDrops: boolean?): (number, number)
	local nav = ArenaCore.Nav
	if not nav then return limit, from.y end
	local y = from.y
	local length = 0
	while length + Tune.TRACE_STEP <= limit do
		local point = from + direction * (length + Tune.TRACE_STEP)
		local cx = math.floor((point.x - nav.OriginX) / nav.CellSize + 0.5)
		local cz = math.floor((point.z - nav.OriginZ) / nav.CellSize + 0.5)
		local node = ArenaCore.StepTarget(nav, cx, cz, y)
		if node == NO_NODE or NavService.Blocked and buffer.readu8(NavService.Blocked, node) ~= 0 then break end
		local height = ArenaCore.NodeHeight(nav, node)
		if height < y - Tune.LEDGE_DROP and not isOverDrops then break end
		y = height
		length += Tune.TRACE_STEP
	end

	return length, y
end

-- Whether the line from `from` to `from + offset` is clear of walls: a point of the body standing at `from` is not
-- already in one. Its floor's height there when it is.
local function reaches(from: vector, offset: vector): (boolean, number)
	local length = vector.magnitude(offset)
	if length < 1e-3 then return true, from.y end
	local reached, y = traceLine(from, offset / length, length, true)
	return reached + Tune.TRACE_STEP > length, y
end

-- How far the whole body standing at `from` can run along `direction` (at most `limit`): its feet's line, which a
-- ledge ends too, and its snout's and flanks', which a wall ends. A flank already against a wall is left to the rest.
local function traceBody(kit: TData.TEnemyBoss, from: vector, direction: vector, limit: number): number
	-- The snout in a wall already: nowhere to go this way.
	local snout = direction * kit.BodyFront
	local isSnoutClear, snoutY = reaches(from, snout)
	if not isSnoutClear then return 0 end
	local length = math.min(
		traceLine(from, direction, limit),
		(traceLine(vector.create(from.x + snout.x, snoutY, from.z + snout.z), direction, limit, true))
	)

	local side = vector.create(direction.z, 0, -direction.x)
	for _, probe in Tune.FLANK_PROBES do
		if length <= 0 then break end
		local offset = direction * (kit.BodyFront * probe[1]) + side * (kit.BodyHalfWidth * probe[2])
		local isClear, y = reaches(from, offset)
		if not isClear then continue end
		length = math.min(
			length,
			(traceLine(vector.create(from.x + offset.x, y, from.z + offset.z), direction, length, true))
		)
	end

	return length
end

-- Whether a body at `from` can turn `delta` radians round from `fromYaw` (+ to its left) without its head or tail
-- meeting a wall on the way.
local function hasRoomToTurn(kit: TData.TEnemyBoss, from: vector, fromYaw: number, delta: number): boolean
	for i = 1, Tune.TURN_PROBES do
		local yaw = fromYaw + delta * i / Tune.TURN_PROBES
		local forward = vector.create(math.sin(yaw), 0, math.cos(yaw))
		if not reaches(from, forward * (kit.BodyFront * Tune.TURN_HEAD)) then return false end
		if not reaches(from, forward * (-kit.BodyFront * Tune.TURN_TAIL)) then return false end
	end

	return true
end

-- The short way round from `fromYaw` onto `toYaw` (radians, + to its left).
local function shortWay(fromYaw: number, toYaw: number): number
	return math.atan2(math.sin(toYaw - fromYaw), math.cos(toYaw - fromYaw))
end

-- The way round from `fromYaw` onto `toYaw` it turns (radians, + to its left), with room for its head and tail: the
-- short way; near straight back either way, at random when both are clear; the long way when only it is clear and
-- not too far round. nil when no way is clear.
local function turnWay(kit: TData.TEnemyBoss, from: vector, fromYaw: number, toYaw: number): number?
	local short = shortWay(fromYaw, toYaw)
	local long = short - (if short >= 0 then 2 * math.pi else -2 * math.pi)
	local isEither = math.abs(short) >= math.pi - math.rad(Tune.TURN_EITHER)
	local hasShort = hasRoomToTurn(kit, from, fromYaw, short)
	local canLong = isEither or (not hasShort and math.abs(long) <= math.rad(Tune.TURN_LONG_MOST))
	local hasLong = canLong and hasRoomToTurn(kit, from, fromYaw, long)
	if hasShort and hasLong and isEither then return if math.random() < 0.5 then short else long end
	if hasShort then return short end
	if hasLong then return long end
	return nil
end

-- Whether a line along `direction` lies beyond the front arc of a body facing `yaw`: a charge down it turns round onto
-- it first (beginCharge).
local function isOffFront(kit: TData.TEnemyBoss, yaw: number, direction: vector): boolean
	return math.abs(shortWay(yaw, yawOf(direction))) > math.rad(kit.FrontArc)
end

-- Whether a charge along `direction` can be made from `from` facing `yaw`: ahead, or with room to turn onto it.
local function canFaceLine(kit: TData.TEnemyBoss, from: vector, yaw: number, direction: vector): boolean
	return not isOffFront(kit, yaw, direction) or turnWay(kit, from, yaw, yawOf(direction)) ~= nil
end

-- How far a character's run takes them in `seconds`, along their arc as the crowd leads them
-- (EnemyMovementService.AheadOf): a player circling a boss is met on their circle. Zero for nobody (a decoy).
local function runOf(characterEntity: any?, seconds: number): vector
	local characterId = if characterEntity then World:get(characterEntity, Components.InstanceId) else nil
	if not characterId then return vector.zero end
	return EnemyMovementService.AheadOf(characterId, vector.zero, seconds)
end

-- `direction` turned back toward `base` until it is at most `maxAngle` radians off it (both flat and of length 1).
local function clampTurn(base: vector, direction: vector, maxAngle: number): vector
	local baseYaw = yawOf(base)
	local diff = yawOf(direction) - baseYaw
	local yaw = baseYaw + math.clamp(math.atan2(math.sin(diff), math.cos(diff)), -maxAngle, maxAngle)
	return vector.create(math.sin(yaw), 0, math.cos(yaw))
end

-- Where a target at `feet` is `share` of the way along their `run` (runOf): at most `maxLead` off (LEAD_MAX when nil).
local function leadPoint(feet: vector, run: vector, share: number, maxLead: number?): vector
	local offset = run * share
	local length = vector.magnitude(offset)
	local limit = maxLead or Tune.LEAD_MAX
	if length > limit then
		offset *= limit / length
	end

	return feet + offset
end

-- The floor a body moving on it stands on at (x, z), stepping from `y`; `y` itself where there is no grid.
local function floorAt(x: number, z: number, y: number): number
	local nav = ArenaCore.Nav
	if not nav then return y end
	local node = ArenaCore.NodeAt(nav, x, y, z, ArenaCore.MAX_STEP)
	return if node ~= NO_NODE then ArenaCore.NodeHeight(nav, node) else y
end

local function place(boss: TBoss, position: vector, yaw: number?)
	EnemyWorld:set(boss.Entity, Components.Position, position)
	if yaw then EnemyWorld:set(boss.Entity, Components.Yaw, yaw) end
	if not EnemyWorld:has(boss.Entity, Tags.Submerged) then EnemiesSpatialHash:Update(boss.Entity, position) end
end

-- Steps round on the spot from `yaw` onto `toYaw` on its turn clips (BossesCore.TURNS), held where it stands for the
-- clip and yawed along its curve: a body this heavy spun on idle feet reads as a slide. The way round is turnWay's,
-- else the short way. False when the turn is too small for a clip, or it has none: checked before turnWay's traces,
-- which a body turning a little on the spot would otherwise pay every frame.
local function beginSpotTurn(boss: TBoss, now: number, position: vector, yaw: number, toYaw: number): boolean
	local animationSet = BossesCore.TurnSet(boss.Data, EnemiesService.GetState(boss.Entity))
	local short = shortWay(yaw, toYaw)
	if not BossesCore.TURNS[animationSet] or math.abs(short) < BossesCore.TURN_CLIP_MIN then return false end
	local way = turnWay(boss.Kit, position, yaw, toYaw) or short
	local angle = BossesCore.TurnClip(animationSet, way)
	if not angle then return false end

	boss.Turn = {
		Set = animationSet,
		From = yaw,
		Delta = way,
		Angle = angle,
		StartedAt = now,
		Length = BossesCore.TURNS[animationSet][angle].Length,
		WasBusy = boss.IsBusy,
	}
	if not boss.IsBusy then setBusy(boss, math.max(boss.LastIndex, 1), math.huge) end
	EnemyWorld:set(boss.Entity, Components.Velocity, vector.zero)
	local endYaw = yaw + way
	fireMove(boss, EBossMoves.Turn, 0, position, position + vector.create(math.sin(endYaw), 0, math.cos(endYaw)), way)
	return true
end

-- Held through the clip's settle too: let go at its last footfall, it would walk on under a clip holding its feet.
local function stepSpotTurn(boss: TBoss, turning: TSpotTurn, now: number, position: vector)
	local elapsed = now - turning.StartedAt
	local share = BossesCore.TurnShare(turning.Set, turning.Angle, elapsed)
	place(boss, position, turning.From + turning.Delta * share)
	if elapsed < turning.Length then return end

	boss.Turn = nil
	boss.TurnedAt = now
	if turning.WasBusy then return end
	setFree(boss)
	boss.BusyUntil = now
end

-- Whether a body at `position` has whoever stands at `feet` in sight: past what a player's own shots are stopped by.
local function hasInSight(position: vector, feet: vector): boolean
	local from = position + vector.create(0, Tune.SIGHT_UP, 0)
	local way = feet + vector.create(0, Tune.SIGHT_AT, 0) - from
	local _, seen = sightCast(from :: any, way :: any)
	return seen >= vector.magnitude(way) - 1
end

-- Whether feet at `feet` are in `attack`'s shape made from `position` turned to `yaw`, on the floor its warning
-- floods (EnemyAttacksService's own test, so no wall, ledge or deck between).
local function isInArea(
	attack: TData.TEnemyAttack,
	position: vector,
	yaw: number,
	feet: vector,
	sizeOverride: number?
): boolean
	local nav = ArenaCore.Nav
	local kind, shapeSize, width = TelegraphCore.ShapeOf(attack)
	local size = sizeOverride or shapeSize
	local shapeYaw = if kind == ETelegraphs.Cone or kind == ETelegraphs.Line then yaw else 0
	-- The shape alone first: the flood is the costly part, and only someone inside the shape needs it.
	local x, z = TelegraphCore.ToLocal(position, shapeYaw, feet)
	if TelegraphCore.Distance(kind, size, width, x, z) > 0 then return false end
	table.clear(reusableFootprint)
	local floorY = TelegraphCore.Footprint(nav, kind, position, shapeYaw, size, width, reusableFootprint)
	local footprint = if floorY then reusableFootprint else nil
	return TelegraphCore.IsInside(nav, footprint, kind, position, shapeYaw, size, width, feet)
end

-- How many times its full-health value something of its has grown at health share `share`: 1 at full health, `late`
-- at none (TEnemyBoss.LateWalkScale, LatePatchScale).
local function lateScale(late: number?, share: number): number
	return if late then 1 + (late - 1) * (1 - math.clamp(share, 0, 1)) else 1
end

-- The web patch a glob of `attack` leaves at `center` once it lands (`landsAt`), lasting `scale` times the attack's
-- PatchSeconds: the client draws it and wades in it, this is what its pounce reads (snaredTarget). The ones run out
-- are dropped here, so the list stays as short as what lies on the floor.
local function layPatch(boss: TBoss, attack: TData.TEnemyAttack, center: vector, landsAt: number, scale: number)
	local radius, seconds = attack.PatchRadius, attack.PatchSeconds
	if not radius or not seconds then return end
	local patches = boss.Patches
	local now = TimeCore.EnemyClock
	for i = #patches, 1, -1 do
		if now >= patches[i].Until then table.remove(patches, i) end
	end

	table.insert(patches, { Center = center, Radius = radius, From = landsAt, Until = landsAt + seconds * scale })
end

-- ============================== Attacks ==============================

local function finisherOf(attack: TData.TEnemyAttack): TData.TEnemyAttack
	local cached = finishers[attack]
	if cached then return cached end
	local ring: TData.TEnemyAttack = table.freeze({
		Kind = "Shockwave",
		Radius = if attack.Kind == "Summon" then attack.Radius else attack.FinisherRadius,
		Speed = if attack.Kind == "Summon" then attack.Speed else attack.FinisherSpeed,
		Range = 0,
		Delay = 0,
		Cooldown = 0,
		DamageScale = attack.DamageScale,
	})
	finishers[attack] = ring
	return ring
end

-- A spot in a body's frame (+X its left, +Z ahead) in the world, for the body at `position` facing `yaw`.
local function strikePoint(position: vector, yaw: number, spot: Vector3): vector
	local c, s = math.cos(yaw), math.sin(yaw)
	local x, z = spot.X, spot.Z
	return vector.create(position.x + x * c + z * s, position.y, position.z - x * s + z * c)
end

-- A strike's warning for the body at `position` facing `yaw`, thrown at a target `distance` away (TEnemyAttack.Reach):
-- (centre, yaw, length). A circle's yaw is 0 and its length nil (the attack's Radius).
local function strikeShape(
	attack: TData.TEnemyAttack,
	position: vector,
	yaw: number,
	strike: TData.TEnemyStrike,
	distance: number
): (vector, number, number?)
	local from = strikePoint(position, yaw, BossesCore.ReachedSpot(attack, strike.From, distance))
	local spot = strike.To
	if not spot then return from, 0, nil end
	local to = strikePoint(position, yaw, spot)
	local flat = vector.create(to.x - from.x, 0, to.z - from.z)
	local length = vector.magnitude(flat)
	if length < 1e-3 then return from, yaw, 1 end
	return from, math.atan2(flat.x, flat.z), length
end

-- A Slam round, in front of or behind the body: once, or once a beat with its last ring, or as its Strikes. Every
-- time is `tempo` times as long as authored.
local function startSlam(
	boss: TBoss,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	yaw: number,
	tempo: number
)
	local shapeYaw = if attack.Facing == "Behind" then yaw + math.pi else yaw
	local strikes = attack.Strikes
	if strikes then
		local spray: TSpray? = nil
		if attack.Reach then
			local first, last = strikes[1].At * tempo, strikes[#strikes].At * tempo
			spray = {
				Index = index,
				Attack = attack,
				Yaw = yaw,
				Tempo = tempo,
				From = now + first,
				-- Never after its clip's last heave: given up later, the clip would go back to it (endSpray).
				EndsAt = now + math.min(last, BossesCore.STORM_OVER * tempo),
				StartedAt = now,
				IsOver = false,
				IsLineOwed = false,
			}
			boss.Spray = spray
		end
		-- Each strike shown Delay before it lands: a sequence reads one shape at a time.
		for _, strike in strikes do
			local landsAt = strike.At * tempo
			local shownAt = math.max(landsAt - attack.Delay * tempo, 0)
			schedule(boss, now + shownAt, function()
				if not EnemyWorld:contains(boss.Entity) or spray and (spray.IsOver or boss.Spray ~= spray) then
					return
				end
				-- A spray follows its target's distance as it goes; a client cannot know where, so it is told.
				local distance = if attack.Reach then select(4, nearestTarget(position)) else 0
				local center, strikeYaw, length = strikeShape(attack, position, yaw, strike, distance)
				EnemyAttacksService.Telegraph(boss.Entity, attack, center, strikeYaw, landsAt - shownAt, length)
				if attack.Reach then fireMove(boss, EBossMoves.Spine, index, position, center, landsAt - shownAt) end
			end)
		end
		return
	end

	local beats = attack.Beats
	if not beats then
		EnemyAttacksService.Telegraph(boss.Entity, attack, position, shapeYaw, attack.Delay * tempo)
		return
	end

	-- Each beat's circle shows from the blow before it, so the next one is always on the ground as one lands.
	for i, beat in beats do
		local shownAt = (if i == 1 then 0 else beats[i - 1]) * tempo
		local landsAt = beat * tempo
		local isLast = i == #beats
		schedule(boss, now + shownAt, function()
			if not EnemyWorld:contains(boss.Entity) then return end
			local here = EnemyWorld:get(boss.Entity, Components.Position) or position
			EnemyAttacksService.Telegraph(boss.Entity, attack, here, shapeYaw, landsAt - shownAt)
			if isLast and attack.FinisherRadius then
				EnemyAttacksService.Telegraph(boss.Entity, finisherOf(attack), here, 0, landsAt - shownAt)
			end
		end)
	end
end

-- It gives its spray up: no more of it is aimed, what is thrown lands, and its clip goes on from the last heave, down
-- off its hind legs.
local function endSpray(boss: TBoss, spray: TSpray, now: number, position: vector)
	spray.IsOver = true
	spray.StartedAt = now - BossesCore.STORM_OVER * spray.Tempo
	fireMove(boss, EBossMoves.SprayOver, spray.Index, position, position, spray.Yaw, spray.Tempo)
	boss.BusyUntil = spray.StartedAt + (spray.Attack.Length or 0) * spray.Tempo
end

-- A spray goes on for as long as anybody is before it: with nobody in its sweep nor in sight for SPRAY_LOST seconds it
-- gives it up, instead of soaking a wall while they stand behind it.
local function stepSpray(boss: TBoss, spray: TSpray, now: number, position: vector)
	if now >= spray.StartedAt + (spray.Attack.Length or 0) * spray.Tempo then
		boss.Spray = nil
		return
	end
	if spray.IsOver or now < spray.From or now >= spray.EndsAt then return end

	local range = ((spray.Attack.Reach :: any).Max :: number) + Tune.SPRAY_PAST
	for _, rootPart, humanoid in CharactersQuery do
		local feet = getCharacterFeet(rootPart, humanoid, 0)
		local direction = flatDirection(position, feet)
		if not direction or math.abs(shortWay(spray.Yaw, yawOf(direction))) > Tune.SPRAY_ARC then continue end
		if vector.magnitude(vector.create(feet.x - position.x, 0, feet.z - position.z)) > range then continue end
		if not hasInSight(position, feet) then continue end
		spray.LostAt = nil
		return
	end

	local lostAt = spray.LostAt or now
	spray.LostAt = lostAt
	if now - lostAt >= Tune.SPRAY_LOST then endSpray(boss, spray, now, position) end
end

-- How many of `total` spines each of `count` beats throws: as even as it goes, the odd ones on random beats.
local function splitOverBeats(total: number, count: number): { number }
	local split = table.create(count, total // count)
	local beats = table.create(count)
	for i = 1, count do
		beats[i] = i
	end
	for i = 1, total % count do
		local pick = math.random(i, count)
		beats[i], beats[pick] = beats[pick], beats[i]
		split[beats[i]] += 1
	end

	return split
end

-- Where a salvo's `count` spines land on a target at `feet` whose `run` (runOf) is the `warning` its circles show for:
-- the first where they are running to, the second on the side they would cut to on seeing it, then where they stand
-- (stopping is no answer), the other side, and the rest round the first. Standing still: round them on three sides.
local function salvoSpots(attack: TData.TEnemyAttack, feet: vector, run: vector, warning: number, count: number)
	local distance = vector.magnitude(run)
	local ahead = leadPoint(feet, run, attack.Lead or 0)
	local isRunning = distance > Tune.STILL_SPEED * warning
	local angle = math.random() * 2 * math.pi
	local across = if isRunning
		then vector.create(run.z / distance, 0, -run.x / distance)
		else vector.create(math.cos(angle), 0, math.sin(angle))
	if math.random() < 0.5 then across = -across end
	local flick = across * Tune.SPINE_FLICK
	local pattern = {
		ahead,
		ahead + flick,
		if isRunning then feet else ahead - flick,
		if isRunning then ahead - flick else ahead + vector.create(flick.z, 0, -flick.x),
	}
	local scatterFrom, scatterTo = Tune.SPINE_SCATTER[1], Tune.SPINE_SCATTER[2]

	local spots = table.create(count)
	for i = 1, count do
		local spot = pattern[i]
		if not spot then
			local turn = math.random() * 2 * math.pi
			local reach = scatterFrom + math.random() * (scatterTo - scatterFrom)
			spot = ahead + vector.create(math.cos(turn), 0, math.sin(turn)) * reach
		end
		spots[i] = spot
	end

	return spots
end

-- Spines rained on every standing player in Range: SpineCount each, a salvo a beat, each spine its own circle, aimed
-- where its player is going (TEnemyAttack.Lead) when it is thrown. A glob's patch lasts `patchScale` times as long.
local function startVolley(
	boss: TBoss,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	tempo: number,
	patchScale: number
)
	local flight = attack.Flight or 0.8
	local range = attack.Range
	local warning = attack.Delay * tempo
	local beats = attack.Beats or { attack.Delay }
	local counts = attack.SpineCount
	local shares: { [any]: { number } } = {}
	for characterEntity in CharactersQuery do
		local total = if counts then math.random(counts[1], counts[2]) else #beats
		shares[characterEntity] = splitOverBeats(total, #beats)
	end

	for i, beat in beats do
		-- Thrown as the clip shakes them loose, landing as their circles resolve.
		local thrownAt = now + math.max(beat * tempo + flight - warning, 0)
		schedule(boss, thrownAt, function()
			if not EnemyWorld:contains(boss.Entity) then return end
			for characterEntity, rootPart, humanoid in CharactersQuery do
				local share = shares[characterEntity]
				if not share or share[i] <= 0 then continue end
				local feet = getCharacterFeet(rootPart, humanoid, 0)
				local dx, dz = feet.x - position.x, feet.z - position.z
				if dx * dx + dz * dz > range * range then continue end
				local spots = salvoSpots(attack, feet, runOf(characterEntity, warning), warning, share[i])
				-- The first is due now, so runSteps throws it in this same pass.
				for n, spot in spots do
					schedule(boss, TimeCore.EnemyClock + (n - 1) * Tune.SPINE_STAGGER, function()
						if not EnemyWorld:contains(boss.Entity) then return end
						local landing = vector.create(spot.x, floorAt(spot.x, spot.z, feet.y), spot.z)
						EnemyAttacksService.Telegraph(boss.Entity, attack, landing, 0, warning)
						fireMove(boss, EBossMoves.Spine, index, position, landing, warning, patchScale)
						layPatch(boss, attack, landing, TimeCore.EnemyClock + warning, patchScale)
					end)
				end
			end
		end)
	end
end

-- How far `feet` stands off the run's front as it swept `length` studs from `from` along `along`, flat; nil when
-- it is ahead of that or behind, or this far above or below its floor at `to`.
local function offTheRam(feet: vector, from: vector, to: vector, along: vector, length: number): vector?
	if math.abs(feet.y - to.y) > Tune.RAM_HEIGHT then return nil end
	local offset = vector.create(feet.x - from.x, 0, feet.z - from.z)
	local t = vector.dot(offset, along)
	if t < 0 or t > length then return nil end
	return offset - along * t
end

-- Everything in the run's front from `from` to `to`: once per run, thrown along it. A decoy it runs down pops.
local function ram(boss: TBoss, run: TRun, from: vector, to: vector)
	local direction = run.Direction
	local front = to + direction * Tune.RAM_REACH
	local segment = front - from
	local length = vector.magnitude(segment)
	if length < 1e-3 then return end
	local along = segment / length
	local side = (run.Attack.Width or 8) / 2
	local damage = (EnemyWorld:get(boss.Entity, Components.Damage) or 0) * run.Attack.DamageScale

	local crushing = boss.Crushing
	local offDoll = if crushing then offTheRam(crushing.Feet, from, to, along, length) else nil
	if crushing and offDoll and vector.magnitude(offDoll) <= side then
		boss.Crushing = nil
		EnemyMovementService.CrushLure(crushing.Id, boss.Entity)
	end

	for characterEntity, rootPart, humanoid in CharactersQuery do
		if run.Hit[characterEntity] then continue end
		local across = offTheRam(getCharacterFeet(rootPart, humanoid, 0), from, to, along, length)
		if not across or vector.magnitude(across) > side then continue end
		run.Hit[characterEntity] = true
		CharacterService.Damage(characterEntity, damage, boss.Entity)

		local player = getPlayerFromCharacterEntity(characterEntity)
		if not player then continue end
		local away = if vector.magnitude(across) > 1e-3 then vector.normalize(across) else vector.zero
		local knock = direction * Tune.KNOCK_ALONG + away * Tune.KNOCK_SIDE + vector.create(0, Tune.KNOCK_UP, 0)
		ServerNetworkBosses.Knocked.Fire(player, knock :: any)
	end

	-- Statues and pods in its path are run down too.
	table.clear(reusableDefenses)
	for _, id in DefenseService.GetInRadius(to, Tune.RAM_REACH + side, reusableDefenses) do
		if run.HitDefenses[id] then continue end
		run.HitDefenses[id] = true
		DefenseService.Damage(id, damage)
	end
end

local function beginRun(boss: TBoss, run: TRun, now: number, from: vector)
	run.Phase = "Run"
	run.PhaseAt = now
	run.From = from
	run.Traveled = 0
	fireMove(boss, EBossMoves.ChargeRun, run.Index, from, from + run.Direction * run.Length, run.Speed)
	crystalRex.OnRun(boss, run.Index, from, run.Direction, run.Length, run.Speed)
end

-- Faced along its line: the wind-up's clip, then the run.
local function windUp(boss: TBoss, run: TRun, now: number, position: vector)
	local yaw = yawOf(run.Direction)
	EnemyWorld:set(boss.Entity, Components.Yaw, yaw)
	fireMove(boss, EBossMoves.Attack, run.Index, position, position, yaw, run.Tempo)
	schedule(boss, now + run.Attack.Delay * run.Tempo, function()
		if not EnemyWorld:contains(boss.Entity) then return end
		boss.Run = run
		beginRun(boss, run, TimeCore.EnemyClock, EnemyWorld:get(boss.Entity, Components.Position) or position)
	end)
end

-- A charge's line from where it stands, as far as its front reaches: the run, the skid's slide (stepRun rams through
-- it) and RAM_REACH ahead of Root. Shown for `lead` seconds plus the run and the skid, so it is on the ground until
-- the body has stopped.
local function showLine(boss: TBoss, run: TRun, from: vector, lead: number)
	local kit = boss.Kit
	local direction = run.Direction
	local endFlat = from + direction * run.Length
	local runEnd = vector.create(endFlat.x, floorAt(endFlat.x, endFlat.z, from.y), endFlat.z)
	local slide = BossesCore.SkidDistance(run.Speed, kit.SkidStop, kit.SkidStop)
	local reach = run.Length + traceBody(kit, runEnd, direction, slide) + Tune.RAM_REACH
	EnemyAttacksService.Telegraph(
		boss.Entity,
		run.Attack,
		from,
		yawOf(direction),
		lead + run.Length / run.Speed + kit.SkidStop,
		math.max(reach, 1)
	)
end

local function beginSkid(boss: TBoss, run: TRun, now: number, from: vector)
	run.Phase = "Skid"
	run.PhaseAt = now
	run.SkidFrom = from
	local slide = BossesCore.SkidDistance(run.Speed, boss.Kit.SkidStop, boss.Kit.SkidStop)
	run.SkidRoom = traceBody(boss.Kit, from, run.Direction, slide)
	fireMove(boss, EBossMoves.Skid, run.Index, from, from + run.Direction * run.SkidRoom, run.Speed)
end

-- The way back a chained charge turns onto and how far it runs: straight at its target, when they
-- stand on its level within CHAIN_ARC of straight back and the run would reach them before a wall. nil otherwise: a
-- chain aimed off them, or into a wall, would only run at nobody.
local function chainLine(kit: TData.TEnemyBoss, run: TRun, from: vector): (number?, number)
	local feet = nearestTarget(from)
	local toTarget = if feet then flatDirection(from, feet) else nil
	if not feet or not toTarget or math.abs(feet.y - from.y) > ArenaCore.MAX_STEP + 1 then return nil, 0 end
	local back = yawOf(run.Direction) + math.pi
	local diff = shortWay(back, yawOf(toTarget))
	if math.abs(diff) > math.rad(Tune.CHAIN_ARC) then return nil, 0 end

	local length = traceBody(kit, from, toTarget, run.Attack.Radius or 70)
	local distance = vector.magnitude(vector.create(feet.x - from.x, 0, feet.z - from.z))
	if length < Tune.MIN_CHARGE or length + Tune.RAM_REACH < distance then return nil, 0 end
	return back + diff, length
end

-- Turns `way` radians round (+ to its left) and shows the next line, `length` long.
local function beginTurn(boss: TBoss, run: TRun, now: number, from: vector, way: number, length: number)
	run.Phase = "Turn"
	run.PhaseAt = now
	run.ChainsLeft -= 1
	run.TurnFrom = yawOf(run.Direction)
	run.TurnTo = run.TurnFrom + way
	run.Direction = vector.create(math.sin(run.TurnTo), 0, math.cos(run.TurnTo))
	run.Length = length
	run.Hit = {}
	run.HitDefenses = {}
	showLine(boss, run, from, boss.Kit.TurnLength)
	fireMove(boss, EBossMoves.ChargeTurn, run.Index, from, from + run.Direction, way)
end

local function endRun(boss: TBoss, run: TRun, share: number)
	boss.Run = nil
	boss.Crushing = nil
	local untilTime = run.PhaseAt + boss.Kit.SkidLength
	boss.BusyUntil = untilTime
	-- Every charge it has waits: one in another health phase, open at once, would set off again straight away with
	-- its target behind it.
	local readyAt = untilTime + run.Attack.Cooldown * tempoOf(boss, share)
	for index, attack in boss.Data.Attacks do
		if attack.Kind == "Charge" then boss.ReadyAt[index] = math.max(boss.ReadyAt[index] or 0, readyAt) end
	end
end

local function stepRun(boss: TBoss, run: TRun, now: number, dt: number, position: vector, share: number)
	local speed = run.Speed
	if run.Phase == "Run" then
		local before = run.From + run.Direction * run.Traveled
		run.Traveled = math.min(run.Traveled + speed * dt, run.Length)
		local flat = run.From + run.Direction * run.Traveled
		local to = vector.create(flat.x, floorAt(flat.x, flat.z, position.y), flat.z)
		place(boss, to)
		ram(boss, run, before, to)
		if run.Traveled >= run.Length then beginSkid(boss, run, now, to) end
		return
	end

	local elapsed = now - run.PhaseAt
	if run.Phase == "Skid" then
		local kit = boss.Kit
		local slid = math.min(BossesCore.SkidDistance(speed, kit.SkidStop, elapsed), run.SkidRoom)
		local flat = run.SkidFrom + run.Direction * slid
		local to = vector.create(flat.x, floorAt(flat.x, flat.z, position.y), flat.z)
		local before = position
		place(boss, to)
		-- Still plowing while it slides.
		if elapsed < kit.SkidStop then ram(boss, run, before, to) end
		if elapsed < kit.SkidStop then return end
		-- Chained, unless its head or tail would meet a wall on the way round.
		if run.ChainsLeft > 0 then
			local turnTo, length = chainLine(kit, run, to)
			local way = if turnTo then turnWay(kit, to, yawOf(run.Direction), turnTo) else nil
			if way then
				beginTurn(boss, run, now, to, way, length)
				return
			end
		end
		endRun(boss, run, share)
		return
	end

	-- The turn: yawed at an even rate, the body braced on the spot, then straight off along the new line, or into the
	-- wind-up when it turned onto its first.
	local u = math.min(elapsed / boss.Kit.TurnLength, 1)
	place(boss, position, run.TurnFrom + (run.TurnTo - run.TurnFrom) * u)
	if u < 1 then return end
	if run.IsOpening then
		run.IsOpening = false
		boss.Run = nil
		windUp(boss, run, now, position)
		return
	end
	beginRun(boss, run, now, position)
end

-- A line beyond its front arc is turned onto first (its ChargeTurn, the line already on the ground), then wound up
-- for: a body this long never spins round under its wind-up.
local function beginCharge(
	boss: TBoss,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	direction: vector,
	length: number,
	tempo: number
)
	boss.ReachedAt = now
	markUsed(boss, index, now)

	local kit = boss.Kit
	local yaw = EnemyWorld:get(boss.Entity, Components.Yaw) or 0
	local chargeYaw = yawOf(direction)
	local isOpening = isOffFront(kit, yaw, direction)
	local way = if isOpening then turnWay(kit, position, yaw, chargeYaw) or shortWay(yaw, chargeYaw) else 0
	local run: TRun = {
		Index = index,
		Attack = attack,
		Speed = runSpeed(attack, tempo),
		Tempo = tempo,
		IsOpening = isOpening,
		Phase = if isOpening then "Turn" else "Run",
		PhaseAt = now,
		From = position,
		Direction = direction,
		Length = length,
		Traveled = 0,
		SkidFrom = position,
		SkidRoom = 0,
		TurnFrom = yaw,
		TurnTo = yaw + way,
		ChainsLeft = attack.Chains or 0,
		Hit = {},
		HitDefenses = {},
	}

	local windup = attack.Delay * tempo
	setBusy(boss, index, math.huge)
	showLine(boss, run, position, if isOpening then kit.TurnLength + windup else windup)
	if not isOpening then
		windUp(boss, run, now, position)
		return
	end

	boss.Run = run
	fireMove(boss, EBossMoves.ChargeTurn, index, position, position + direction, way)
end

-- Down through the floor where it stands, its circle shown for its Delay once it comes up, at any tempo: the sink and
-- the run under already give its target seconds to see it coming. Under the floor stepBurrow steers it after them, or
-- to `spot` (a body's scene, faced at `face`) after nobody.
local function startDive(
	boss: TBoss,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	targetFeet: vector,
	spot: vector?,
	face: number?,
	aim: TDiveAim?
)
	setBusy(boss, index, math.huge)
	-- Half into the floor: it goes on down, and until it is up again.
	boss.HeldUntil = math.huge
	schedule(boss, now + boss.Kit.DiveUnder, function()
		local entity = boss.Entity
		if not EnemyWorld:contains(entity) then return end
		local from = EnemyWorld:get(entity, Components.Position) :: vector
		EnemyWorld:set(entity, Components.Immunity, Tune.UNDER_IMMUNITY)
		EnemyWorld:add(entity, Tags.Submerged)
		EnemiesSpatialHash:Remove(entity)

		-- Off the way it went down, curving onto whoever is nearest now.
		local feet, characterEntity = nil, nil
		if not spot then
			feet, characterEntity = nearestTarget(from)
		end
		local yaw = EnemyWorld:get(entity, Components.Yaw) or 0
		local clock = TimeCore.EnemyClock
		boss.Burrow = {
			Index = index,
			Attack = attack,
			Warning = if aim then Tune.STORY_WARNING else attack.Delay,
			StartedAt = clock,
			Head = from,
			Heading = yaw,
			Target = characterEntity,
			TargetFeet = spot or feet or targetFeet,
			LegFrom = from,
			LegAt = clock,
			Spot = spot,
			Face = face,
			Aim = aim,
		}
	end)
end

-- Where a character a dive is after stands, while they are still a target (CharactersQuery's terms).
local function feetOf(characterEntity: any): vector?
	if not characterEntity or not World:contains(characterEntity) then return nil end
	if not World:has(characterEntity, Tags.Alive) then return nil end
	local rootPart = World:get(characterEntity, Components.HumanoidRootPart)
	local humanoid = World:get(characterEntity, Components.Humanoid)
	if not rootPart or not humanoid then return nil end
	return getCharacterFeet(rootPart, humanoid, 0)
end

local function sendLeg(boss: TBoss, burrow: TBurrow, now: number)
	fireMove(boss, EBossMoves.Crack, burrow.Index, burrow.LegFrom, burrow.Head, now - burrow.LegAt)
	burrow.LegFrom = burrow.Head
	burrow.LegAt = now
end

-- Where a dive that caught its target comes up: Lead of the way to where they would be as its circle resolves if they
-- kept running, along their floor up to a wall or a ledge; under their feet when they stand still. A runner who never
-- looks down runs into it; one who stops or cuts away gets out.
local function diveAim(burrow: TBurrow): vector
	local feet = burrow.TargetFeet
	local aim = leadPoint(feet, runOf(burrow.Target, burrow.Warning), burrow.Attack.Lead or 0)
	local direction = flatDirection(feet, aim)
	if not direction then return feet end
	-- From the floor under them: an R6 body's feet are read 2 studs over it, and a way from there ends at once, on a ledge.
	local floor = vector.create(feet.x, floorAt(feet.x, feet.z, feet.y), feet.z)
	local length, y = traceLine(floor, direction, vector.magnitude(aim - feet))
	return vector.create(feet.x + direction.x * length, y, feet.z + direction.z * length)
end

-- The floor of the nav grid at `at`, looked for from its height; where there is none, `target`'s own.
local function landingAt(at: vector, target: vector): vector
	local nav = ArenaCore.Nav
	if not nav then return at end
	local node = ArenaCore.NodeAt(nav, at.x, at.y, at.z, ArenaCore.MAX_STEP)
	return if node ~= NO_NODE
		then vector.create(at.x, ArenaCore.NodeHeight(nav, node), at.z)
		else vector.create(target.x, floorAt(target.x, target.z, target.y + 0.75), target.z)
end

-- A story's dive asked where it comes up now, `untilUp` seconds before it does.
local function askAim(burrow: TBurrow, untilUp: number)
	local aim = burrow.Aim
	if not aim then return end
	local spot, face = aim(untilUp)
	if not spot then return end
	burrow.Spot, burrow.TargetFeet, burrow.Face = spot, spot, face or burrow.Face
end

-- Its head stops: caught up, it darts on to its aim (diveAim) on its target's floor; given up, it stays where it is
-- (theirs off the grid). Its circle is shown there, and up through it as the circle resolves.
local function surface(boss: TBoss, burrow: TBurrow, now: number, isCaught: boolean)
	local entity = boss.Entity
	local kit = boss.Kit
	local index, attack, warning = burrow.Index, burrow.Attack, burrow.Warning
	local head, target = burrow.Head, burrow.TargetFeet
	boss.Burrow = nil

	local spot = if isCaught then burrow.Spot or diveAim(burrow) else head
	local fromY = if isCaught then spot.y + 0.75 else head.y
	local landing = landingAt(vector.create(spot.x, fromY, spot.z), target)

	-- Caught: the crack's last leg to its head, then the dart on; given up, its last leg to where it comes up.
	if not isCaught then burrow.Head = landing end
	sendLeg(boss, burrow, now)
	if isCaught then fireMove(boss, EBossMoves.Dart, index, head, landing, Tune.DIVE_DART_SECONDS) end
	fireMove(boss, EBossMoves.Surface, index, landing, landing, warning)
	EnemyAttacksService.Telegraph(entity, attack, landing, 0, warning)
	-- A body's scene or a story's has nobody to dodge a star round it.
	if not burrow.Spot then crystalRex.OnSurface(boss, index, landing, warning) end

	local riseAt = now + warning - kit.DiveRiseImpact
	schedule(boss, riseAt, function()
		if not EnemyWorld:contains(entity) then return end
		-- A story's: its place settled only as it breaks the floor.
		if burrow.Aim then
			askAim(burrow, 0)
			local up = burrow.Spot or landing
			landing = landingAt(vector.create(up.x, up.y + 0.75, up.z), burrow.TargetFeet)
		end
		local toward = nearestTarget(landing)
		local direction = if toward then flatDirection(landing, toward) else nil
		local yaw = burrow.Face or if direction then yawOf(direction) else burrow.Heading
		EnemyWorld:remove(entity, Tags.Submerged)
		local halfExtents = EnemyWorld:get(entity, Components.HalfExtents) :: vector
		EnemiesSpatialHash:AddAABB(entity, landing, halfExtents)
		place(boss, landing, yaw)
		EnemyWorld:set(entity, Components.Velocity, vector.zero)
		fireMove(boss, EBossMoves.DiveRise, index, landing, landing, yaw)
		boss.BusyUntil = riseAt + kit.DiveRiseLength + kit.ReassembleLength
		boss.HeldUntil = riseAt + kit.DiveRiseLength
	end)

	schedule(boss, riseAt + kit.DiveRiseImpact, function()
		if EnemyWorld:contains(entity) then EnemyWorld:set(entity, Components.Immunity, Tune.RISE_IMMUNITY) end
	end)
end

-- A frame of the tunnel: turned toward its target as far as its turn allows, then on along its heading.
local function stepBurrow(boss: TBoss, burrow: TBurrow, now: number, dt: number)
	-- Whom it went down for while they stand, then whoever is nearest its head; a spot stays where it is, a story's
	-- where the story has it now.
	askAim(burrow, burrow.Warning - boss.Kit.DiveRiseImpact)
	if not burrow.Spot then
		local feet = feetOf(burrow.Target)
		if not feet then
			feet, burrow.Target = nearestTarget(burrow.Head)
		end
		if feet then burrow.TargetFeet = feet end
	end

	local head, target = burrow.Head, burrow.TargetFeet
	local toTarget = vector.create(target.x - head.x, 0, target.z - head.z)
	local distance = vector.magnitude(toTarget)
	local under = now - burrow.StartedAt
	if distance <= Tune.DIVE_CATCH and under >= Tune.MIN_UNDER then
		surface(boss, burrow, now, true)
		return
	end
	if under >= (if burrow.Aim then Tune.STORY_UNDER else Tune.MAX_UNDER) then
		surface(boss, burrow, now, burrow.Aim ~= nil)
		return
	end

	local heading = burrow.Heading
	if distance > 1e-3 then
		local wanted = yawOf(toTarget)
		local diff = math.atan2(math.sin(wanted - heading), math.cos(wanted - heading))
		local turn = math.rad(Tune.DIVE_TURN) * dt
		heading += math.clamp(diff, -turn, turn)
		burrow.Heading = heading
	end

	local launch = Tune.DIVE_LAUNCH + (1 - Tune.DIVE_LAUNCH) * math.min(under / Tune.DIVE_RAMP, 1)
	local lunge = if distance < Tune.DIVE_LUNGE_STUDS then Tune.DIVE_LUNGE else 1
	local speed = boss.Kit.DiveSpeed * launch * lunge
	local flat = head + vector.create(math.sin(heading), 0, math.cos(heading)) * (speed * dt)
	burrow.Head = vector.create(flat.x, floorAt(flat.x, flat.z, head.y), flat.z)
	if now - burrow.LegAt >= Tune.CRACK_LEG_SECONDS then sendLeg(boss, burrow, now) end
end

-- The health scale its summons and young take (Components.SummonScale), else its own: a console boss's.
local function summonScale(boss: TBoss): number
	local scale = EnemyWorld:get(boss.Entity, Components.SummonScale)
	if scale then return scale end
	local health = EnemyWorld:get(boss.Entity, Components.MaxHealth) or boss.Data.BaseMaxHealth
	return health / boss.Data.BaseMaxHealth
end

-- The type a boss's move brings (its guards, its sacs, their young): nil for none or one switched off, which the move
-- then does without: a roar with no guard puts up no shield, and a brood with no sac comes straight back down.
local function minionOf(dataId: number?): TData.TEnemy?
	local enemyData = if dataId then ENEMIES[dataId] else nil
	return if enemyData and SwitchesCore.IsEnemyOn(enemyData) then enemyData else nil
end

-- `guardData` as a Summon raises it (TEnemyAttack.Raised): worth less Gold, and no shard.
local raisedData: { [TData.TEnemy]: TData.TEnemy } = {}
local function raisedOf(guardData: TData.TEnemy, raised: { Health: number, Damage: number, Gold: number }): TData.TEnemy
	local kept = raisedData[guardData]
	if kept then return kept end
	local made = table.clone(guardData)
	made.GoldDrop = math.max(math.floor(guardData.GoldDrop * raised.Gold + 0.5), 1)
	made.Shard = nil
	table.freeze(made)
	raisedData[guardData] = made
	return made
end

local function guardSpot(center: vector, yaw: number, i: number, count: number): vector?
	for _, radius in { Tune.GUARD_RADIUS, Tune.GUARD_RADIUS_NEAR } do
		local angle = yaw + (i - 0.5) / count * 2 * math.pi
		local x, z = center.x + math.sin(angle) * radius, center.z + math.cos(angle) * radius
		local y = ArenaCore.GetFloorY(x, z, center.y + Tune.GUARD_FLOOR_REACH)
		if y and math.abs(y - center.y) <= Tune.GUARD_FLOOR_REACH then return vector.create(x, y, z) end
	end

	return nil
end

local function sendShield(boss: TBoss)
	local ids = {}
	for _, instanceId in boss.Guards do
		ids[#ids + 1] = instanceId
	end

	ServerNetworkBosses.Shield.FireAll(boss.InstanceId, ids, boss.GuardTotal)
end

-- The shield comes down: what guards are left crumble with it.
local function dropShield(boss: TBoss)
	boss.IsRaising = false
	EnemyWorld:remove(boss.Entity, Tags.Shielded)
	local guards = boss.Guards
	boss.Guards = {}
	for guard in guards do
		if EnemyWorld:contains(guard) then EnemiesService.Kill(nil, guard, 0) end
	end

	sendShield(boss)
end

-- Its shield up with nothing left to kill for it: itself for its only guard, of a total of none (BossController).
local function sendBareShield(boss: TBoss)
	ServerNetworkBosses.Shield.FireAll(boss.InstanceId, { boss.InstanceId }, 0)
end

-- How many of a Summon's health lines (TEnemyAttack.HealthLines) health share `share` is under; without lines, the one
-- its phase opens.
local function linesPassed(attack: TData.TEnemyAttack, share: number): number
	local lines = attack.HealthLines
	if not lines then return 1 end
	local count = 0
	for _, line in lines do
		if share < line then
			count += 1
		end
	end

	return count
end

-- The roar: a ring to jump, then its guards rise round the arena and its shield goes up until they are dead.
local function startSummon(
	boss: TBoss,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	yaw: number,
	share: number
)
	-- A blow past two lines at once is one roar.
	boss.Summoned = math.max(boss.Summoned, linesPassed(attack, share))
	EnemyAttacksService.Telegraph(boss.Entity, finisherOf(attack), position, 0, attack.Delay)
	schedule(boss, now + attack.Delay, function()
		local entity = boss.Entity
		if not EnemyWorld:contains(entity) then return end
		boss.IsRaising = false
		local guardData = minionOf(attack.Summons)
		if not guardData then return end

		local damage = EnemyWorld:get(entity, Components.Damage) or boss.Data.BaseDamage
		local raised = attack.Raised
		local healthScale = summonScale(boss) * (if raised then raised.Health else 1)
		local damageScale = damage / boss.Data.BaseDamage * (if raised then raised.Damage else 1)
		-- One at least, so his roar always puts the shield up.
		local count = math.max((attack.Count or 4) - EnemiesService.CountOf(guardData.Id), 1)
		for i = 1, count do
			local spot = guardSpot(position, yaw, i, count) or position
			local instanceId, guard = EnemiesService.Spawn(guardData.Id, spot, healthScale, damageScale)
			if not instanceId or not guard then continue end
			if raised then EnemyWorld:set(guard, Components.Data, raisedOf(guardData, raised)) end
			boss.Guards[guard] = instanceId
			EnemiesService.ShowBodyToEveryone(instanceId)
		end

		boss.GuardTotal = count
		if next(boss.Guards) == nil then
			dropShield(boss)
			return
		end
		EnemyWorld:add(entity, Tags.Shielded)
		boss.ShieldEndsAt = TimeCore.EnemyClock + (attack.ShieldSeconds or 25)
		sendShield(boss)
	end)
end

-- ============================== Pounce ==============================

-- Where a pounce at a target at `feet` lands, their `run` (runOf) being what they cover until then: Lead of the way
-- along it, on floor enemies stand on (the nav grid's), else under their feet. nil: no floor there at all.
local function pounceSpot(attack: TData.TEnemyAttack, feet: vector, run: vector): vector?
	local nav = ArenaCore.Nav
	if not nav then return feet end
	local aim = leadPoint(feet, run, attack.Lead or 0)
	for _, spot in { aim, feet } do
		local node = ArenaCore.NodeAt(nav, spot.x, feet.y + 0.75, spot.z, ArenaCore.MAX_STEP)
		if node ~= NO_NODE then return vector.create(spot.x, ArenaCore.NodeHeight(nav, node), spot.z) end
	end

	return nil
end

-- Whether feet at `feet` stand in one of its web patches now.
local function isSnared(boss: TBoss, feet: vector, now: number): boolean
	for _, patch in boss.Patches do
		local center = patch.Center
		if now < patch.From or now >= patch.Until then continue end
		if math.abs(feet.y - center.y) > Tune.PATCH_HEIGHT then continue end
		local dx, dz = feet.x - center.x, feet.z - center.z
		if dx * dx + dz * dz <= patch.Radius * patch.Radius then return true end
	end

	return false
end

-- The nearest standing character wading in one of its web patches, from SNARED_MIN to `range` studs off: (feet,
-- character entity), nil with none.
local function snaredTarget(boss: TBoss, position: vector, range: number, now: number): (vector?, any)
	if #boss.Patches == 0 then return nil, nil end
	local bestFeet: vector? = nil
	local bestEntity, bestSq = nil, range * range
	for characterEntity, rootPart, humanoid in CharactersQuery do
		local feet = getCharacterFeet(rootPart, humanoid, 0)
		local dx, dz = feet.x - position.x, feet.z - position.z
		local sq = dx * dx + dz * dz
		if sq < Tune.SNARED_MIN * Tune.SNARED_MIN or sq > bestSq then continue end
		if not isSnared(boss, feet, now) then continue end
		bestFeet, bestEntity, bestSq = feet, characterEntity, sq
	end

	return bestFeet, bestEntity
end

-- A pounce's seconds in the air from `from` to `to`: its distance at the attack's Speed, within POUNCE_FLIGHT.
local function flightOf(attack: TData.TEnemyAttack, from: vector, to: vector): number
	local distance = vector.magnitude(vector.create(to.x - from.x, 0, to.z - from.z))
	return math.clamp(distance / (attack.Speed or 45), Tune.POUNCE_FLIGHT[1], Tune.POUNCE_FLIGHT[2])
end

local function healthShare(entity: any): number
	local health = EnemyWorld:get(entity, Components.CurrentHealth) or 1
	local maxHealth = EnemyWorld:get(entity, Components.MaxHealth) or 1
	return if maxHealth > 0 then health / maxHealth else 1
end

-- Crouched where it stands until its clip's PounceLeave, then off the floor onto `land` (stepLeap); the circle where
-- it lands is on the ground from the start. `chains`: how many more it makes after this one.
local function launchPounce(
	boss: TBoss,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	land: vector,
	share: number,
	chains: number
)
	local kit = boss.Kit
	local tempo = windupTempoOf(boss, share)
	local leave = (kit.PounceLeave or 0.8) * tempo
	local flight = flightOf(attack, position, land)
	local toLand = flatDirection(position, land)
	local yaw = if toLand then yawOf(toLand) else EnemyWorld:get(boss.Entity, Components.Yaw) or 0

	EnemyWorld:set(boss.Entity, Components.Yaw, yaw)
	fireMove(boss, EBossMoves.Attack, index, position, position, yaw, tempo)
	boss.ReachedAt = now
	boss.StrandedSince = nil
	markUsed(boss, index, now)
	local landLength = (kit.PounceLandLength or 1.7) * tempo
	boss.ReadyAt[index] = now + leave + flight + landLength + attack.Cooldown * tempoOf(boss, share)
	setBusy(boss, index, math.huge)
	EnemyAttacksService.Telegraph(boss.Entity, attack, land, 0, leave + flight)

	schedule(boss, now + leave, function()
		local entity = boss.Entity
		if not EnemyWorld:contains(entity) then return end
		local from = EnemyWorld:get(entity, Components.Position) or position
		-- Out of the hash while it flies: nothing may hit the floor it left, or a body its packets are not showing.
		EnemyWorld:add(entity, Tags.Submerged)
		EnemiesSpatialHash:Remove(entity)
		boss.Leap = {
			Index = index,
			Attack = attack,
			From = from,
			To = land,
			LeftAt = TimeCore.EnemyClock,
			Flight = flight,
			Tempo = tempo,
			ChainsLeft = chains,
		}
		fireMove(boss, EBossMoves.Leap, index, from, land, flight)
	end)
end

-- A pounce at a target at `feet`: onto where they will be as it lands (pounceSpot). False when there is no floor to
-- land on near them.
local function beginPounce(
	boss: TBoss,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	feet: vector,
	characterEntity: any,
	share: number,
	chains: number
): boolean
	local leave = (boss.Kit.PounceLeave or 0.8) * windupTempoOf(boss, share)
	local land = pounceSpot(attack, feet, runOf(characterEntity, leave + flightOf(attack, position, feet)))
	if not land then return false end
	launchPounce(boss, index, attack, now, position, land, share, chains)
	return true
end

-- A frame of the leap: along its arc, and down on its landing (the circle resolves there on its own timer). A chained
-- one goes again at the nearest target once it has found its feet.
local function stepLeap(boss: TBoss, leap: TLeap, now: number)
	local u = math.min((now - leap.LeftAt) / leap.Flight, 1)
	place(boss, BossesCore.LeapPoint(leap.From, leap.To, u))
	if u < 1 then return end

	boss.Leap = nil
	local entity = boss.Entity
	EnemyWorld:remove(entity, Tags.Submerged)
	EnemiesSpatialHash:AddAABB(entity, leap.To, EnemyWorld:get(entity, Components.HalfExtents) :: vector)
	place(boss, leap.To)
	EnemyWorld:set(entity, Components.Velocity, vector.zero)
	boss.BusyUntil = now + (boss.Kit.PounceLandLength or 1.7) * leap.Tempo
	boss.HeldUntil = now + Tune.LANDING_HELD
	if leap.ChainsLeft <= 0 then return end

	schedule(boss, now + Tune.CHAIN_POUNCE_AFTER * leap.Tempo, function()
		if not EnemyWorld:contains(entity) or boss.Leap or boss.Brood or boss.Execution then return end
		local here = EnemyWorld:get(entity, Components.Position) or leap.To
		local feet, characterEntity, _, distance = nearestTarget(here)
		if not feet or distance < Tune.CHAIN_POUNCE_MIN then return end
		local share = healthShare(entity)
		beginPounce(
			boss,
			leap.Index,
			leap.Attack,
			TimeCore.EnemyClock,
			here,
			feet,
			characterEntity,
			share,
			leap.ChainsLeft - 1
		)
	end)
end

-- ============================== Brood ==============================

-- Up its line and out of reach (its clip hauls it up from BroodUp), its sacs laid round the arena once it hangs there,
-- shielded while they stand.
-- stepBrood brings it down when they are all popped or its time is up.
local function startBrood(
	boss: TBoss,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	yaw: number,
	share: number
)
	boss.Summoned = math.max(boss.Summoned, linesPassed(attack, share))
	setBusy(boss, index, math.huge)
	boss.Brood = {
		Index = index,
		Attack = attack,
		EndsAt = math.huge,
		IsLaid = false,
		NextWebAt = math.huge,
		WebsThrown = 0,
		Spots = {},
	}

	schedule(boss, now + (boss.Kit.BroodUp or 1.1), function()
		local entity = boss.Entity
		if not EnemyWorld:contains(entity) then return end
		EnemyWorld:set(entity, Components.Immunity, Tune.UNDER_IMMUNITY)
		EnemyWorld:add(entity, Tags.Submerged)
		EnemiesSpatialHash:Remove(entity)
	end)

	schedule(boss, now + Tune.BROOD_LAY, function()
		local entity = boss.Entity
		local brood = boss.Brood
		if not EnemyWorld:contains(entity) or not brood then return end
		brood.IsLaid = true
		boss.IsRaising = false
		brood.EndsAt = TimeCore.EnemyClock + (attack.ShieldSeconds or 16)
		if attack.Web then brood.NextWebAt = TimeCore.EnemyClock + attack.Web.First end
		local sacData = minionOf(attack.Summons)
		if not sacData then return end

		local healthScale = summonScale(boss)
		local count = attack.Count or 4
		for i = 1, count do
			local spot = guardSpot(position, yaw, i, count) or position
			local instanceId, sac = EnemiesService.Spawn(sacData.Id, spot, healthScale, 1)
			if not instanceId or not sac then continue end
			boss.Guards[sac] = instanceId
			brood.Spots[sac] = spot
			EnemiesService.ShowBodyToEveryone(instanceId)
		end
		boss.GuardTotal = count
		-- Shielded while they stand, as a Summon's guards hold one up: a gun on its hanging body
		-- (TEnemyBoss.BroodAimPieces) lands on the shield instead of passing through.
		if next(boss.Guards) ~= nil then
			EnemyWorld:remove(entity, Components.Immunity)
			EnemyWorld:add(entity, Tags.Shielded)
		end
		sendShield(boss)
	end)
end

-- A sac's young come out round `at`, where it stood: burst on its own, or popped by the players (`isPopped`, which
-- clients show as the pop's burst spilling them). Returns them.
local function spawnYoung(boss: TBoss, attack: TData.TEnemyAttack, at: vector, isPopped: boolean): { any }
	local hatched = {}
	local young = minionOf(attack.HatchType)
	if not young then return hatched end

	fireMove(boss, EBossMoves.Hatch, 0, at, at, if isPopped then 1 else 0)
	local damage = EnemyWorld:get(boss.Entity, Components.Damage) or boss.Data.BaseDamage
	local healthScale = summonScale(boss)
	local damageScale = damage / boss.Data.BaseDamage
	local count = attack.Hatch or 3
	for i = 1, count do
		local angle = i / count * 2 * math.pi
		local spot = at + vector.create(math.cos(angle), 0, math.sin(angle)) * Tune.HATCH_SPREAD
		local _, hatchling = EnemiesService.Spawn(young.Id, spot, healthScale, damageScale)
		if not hatchling then continue end
		boss.Young[hatchling] = EnemyWorld:get(hatchling, Components.MovementSpeed) or young.BaseMovementSpeed
		table.insert(hatched, hatchling)
	end

	return hatched
end

-- A sac still whole bursts: it goes, and its young come out round where it stood. Returns them.
local function hatch(boss: TBoss, attack: TData.TEnemyAttack, sac: any): { any }
	local at = EnemyWorld:get(sac, Components.Position)
	-- Hatched here, so stepBrood does not hatch it again as a pop.
	local brood = boss.Brood
	if brood then brood.Spots[sac] = nil end
	EnemiesService.Kill(nil, sac, 0)
	if not at then return {} end

	return spawnYoung(boss, attack, at, false)
end

-- A brood's web as the two warnings it shows: its whole circle, which hurts, and its middle, which holds.
local function webShapesOf(attack: TData.TEnemyAttack, web: TData.TEnemyWeb): (TData.TEnemyAttack, TData.TEnemyAttack)
	local cached = webShapes[attack]
	if cached then return cached.Circle, cached.Middle end
	local circle: TData.TEnemyAttack = table.freeze({
		Kind = "Slam",
		Radius = web.Radius,
		Range = 0,
		Delay = web.Delay,
		Cooldown = 0,
		DamageScale = web.DamageScale,
	})
	local middle: TData.TEnemyAttack = table.freeze({
		Kind = "Slam",
		Radius = web.StunRadius,
		Range = 0,
		Delay = web.Delay,
		Cooldown = 0,
		DamageScale = 0,
	})
	webShapes[attack] = { Circle = circle, Middle = middle }
	return circle, middle
end

-- One of its young told to every client running at `pace` times its own speed, so its Walk clip keeps up.
local function rushPace(boss: TBoss, young: any, pace: number)
	local id = EnemyWorld:get(young, Components.InstanceId)
	if not id then return end
	fireMove(boss, EBossMoves.YoungPace, 0, vector.zero, vector.zero, pace, id)
end

-- Lets one of its young go back to its own target at its own speed.
local function calm(boss: TBoss, young: any)
	boss.Rushing[young] = nil
	EnemyMovementService.SetFocus(young, nil)
	local speed = boss.Young[young]
	if not speed or not EnemyWorld:contains(young) then return end
	EnemyWorld:set(young, Components.MovementSpeed, speed)
	rushPace(boss, young, 1)
end

-- Whether one of its young can be sent at the character held at `feet`: near enough, and not at somebody else.
local function isYoungFree(young: any, feet: vector, heldEntity: any): boolean
	local at = EnemyWorld:get(young, Components.Position)
	if not at then return false end
	local dx, dz = at.x - feet.x, at.z - feet.z
	if dx * dx + dz * dz > Tune.WEB_YOUNG_REACH * Tune.WEB_YOUNG_REACH then return false end
	for characterEntity, rootPart, humanoid in CharactersQuery do
		if characterEntity == heldEntity then continue end
		local other = getCharacterFeet(rootPart, humanoid, 0)
		local ox, oz = at.x - other.x, at.z - other.z
		if ox * ox + oz * oz <= Tune.WEB_YOUNG_BUSY * Tune.WEB_YOUNG_BUSY then return false end
	end

	return true
end

-- Its sac still whole nearest `feet`, nil with none left.
local function nearestSac(boss: TBoss, feet: vector): any
	local best, bestSq = nil, math.huge
	for sac in boss.Guards do
		local at = if EnemyWorld:contains(sac) then EnemyWorld:get(sac, Components.Position) else nil
		if not at then continue end
		local dx, dz = at.x - feet.x, at.z - feet.z
		local sq = dx * dx + dz * dz
		if sq >= bestSq then continue end
		best, bestSq = sac, sq
	end

	return best
end

-- Its young go for the character a web holds at `feet` until `untilTime`: the free ones near them (isYoungFree),
-- else the sac nearest them hatches for it, else nobody. They rush (WEB_RUSH), and go back to their own targets
-- when the hold lets go.
local function sendYoung(
	boss: TBoss,
	attack: TData.TEnemyAttack,
	heldEntity: any,
	heldId: number,
	feet: vector,
	untilTime: number
)
	local sent = {}
	for young in boss.Young do
		if not EnemyWorld:contains(young) then
			boss.Young[young] = nil
			boss.Rushing[young] = nil
		elseif isYoungFree(young, feet, heldEntity) then
			table.insert(sent, young)
		end
	end
	if #sent == 0 then
		local sac = nearestSac(boss, feet)
		if sac then sent = hatch(boss, attack, sac) end
	end
	if #sent == 0 then return end

	for _, young in sent do
		boss.Rushing[young] = untilTime
		EnemyMovementService.SetFocus(young, heldId)
		EnemyWorld:set(young, Components.MovementSpeed, boss.Young[young] * Tune.WEB_RUSH)
		rushPace(boss, young, Tune.WEB_RUSH)
	end
	schedule(boss, untilTime, function()
		for _, young in sent do
			-- Sent again since, at somebody held later: that hold lets it go.
			if boss.Rushing[young] == untilTime then calm(boss, young) end
		end
	end)
end

-- A web lands on `landing`: whoever stands in its middle is held where they are (their own client's, Bosses.Webbed)
-- and its young go for them. The circle round it hurts on its own (EnemyAttacksService).
local function catchInWeb(
	boss: TBoss,
	attack: TData.TEnemyAttack,
	web: TData.TEnemyWeb,
	middle: TData.TEnemyAttack,
	landing: vector
)
	if not EnemyWorld:contains(boss.Entity) then return end
	local untilTime = TimeCore.EnemyClock + web.StunSeconds
	-- Gathered first: sending its young reads the characters again, and a query is not walked inside itself.
	local held = {}
	for characterEntity, rootPart, humanoid, characterId in CharactersQuery do
		local feet = getCharacterFeet(rootPart, humanoid, 0)
		if not isInArea(middle, landing, 0, feet) then continue end
		table.insert(held, { Entity = characterEntity, Id = characterId, Feet = feet })
	end

	for _, caught in held do
		webbedUntil[caught.Entity] = untilTime
		local player = getPlayerFromCharacterEntity(caught.Entity)
		if player then ServerNetworkBosses.Webbed.Fire(player, web.StunSeconds) end
		-- To everybody, who draw the silk on the held body.
		fireMove(boss, EBossMoves.Webbed, 0, caught.Feet, caught.Feet, web.StunSeconds, caught.Id)
		sendYoung(boss, attack, caught.Entity, caught.Id, caught.Feet, untilTime)
	end
end

-- One web off its line at the next standing player in turn (never one a web holds, or has just let go): its circle
-- and its middle shown where they are running to, the glob flying there, its patch left behind.
-- Who a web may be thrown at `at`: standing, and not held by one or let go under WEB_GRACE before.
local function webTargets(at: number): { any }
	for characterEntity in webbedUntil do
		if not World:contains(characterEntity) then webbedUntil[characterEntity] = nil end
	end

	local targets = {}
	for characterEntity in CharactersQuery do
		if at >= (webbedUntil[characterEntity] or -math.huge) + Tune.WEB_GRACE then
			table.insert(targets, characterEntity)
		end
	end

	return targets
end

local function throwWeb(boss: TBoss, brood: TBrood, web: TData.TEnemyWeb, now: number, share: number)
	local targets = webTargets(now)
	if #targets == 0 then return end

	brood.WebsThrown += 1
	local target = targets[(brood.WebsThrown - 1) % #targets + 1]
	local rootPart = World:get(target, Components.HumanoidRootPart)
	local humanoid = World:get(target, Components.Humanoid)
	if not rootPart or not humanoid then return end
	local feet = getCharacterFeet(rootPart, humanoid, 0)
	local position = EnemyWorld:get(boss.Entity, Components.Position) or feet
	-- In the air by how far off its target stands: near it, there is next to no warning.
	local delay = BossesCore.WebDelay(web, vector.magnitude(vector.create(feet.x - position.x, 0, feet.z - position.z)))
	local aim = leadPoint(feet, runOf(target, delay), web.Lead)
	local landing = vector.create(aim.x, floorAt(aim.x, aim.z, feet.y), aim.z)
	local attack = brood.Attack
	local circle, middle = webShapesOf(attack, web)
	local patchScale = lateScale(boss.Kit.LatePatchScale, share)

	EnemyAttacksService.Telegraph(boss.Entity, circle, landing, 0, delay)
	EnemyAttacksService.Telegraph(boss.Entity, middle, landing, 0, delay)
	fireMove(boss, EBossMoves.Spine, brood.Index, position, landing, delay, patchScale)
	layPatch(boss, attack, landing, now + delay, patchScale)
	schedule(boss, now + delay, function()
		catchInWeb(boss, attack, web, middle, landing)
	end)
end

-- Down off its line: what sacs are left hatch, the circle under it shows for the attack's Delay, and it lands on its
-- belly through it, dazed for a while (BossesCore.BROOD_DAZE past its clip).
local function endBrood(boss: TBoss, brood: TBrood, now: number)
	local entity = boss.Entity
	local attack = brood.Attack
	local kit = boss.Kit
	boss.Brood = nil
	local sacs = boss.Guards
	boss.Guards = {}
	for sac in sacs do
		if EnemyWorld:contains(sac) then hatch(boss, attack, sac) end
	end
	-- The shield breaks; still out of reach on the way down.
	EnemyWorld:remove(entity, Tags.Shielded)
	EnemyWorld:set(entity, Components.Immunity, Tune.UNDER_IMMUNITY)
	sendShield(boss)

	local position = EnemyWorld:get(entity, Components.Position) :: vector
	local warning = attack.Delay
	local landsAt = now + warning
	EnemyAttacksService.Telegraph(entity, attack, position, 0, warning)
	fireMove(boss, EBossMoves.Drop, brood.Index, position, position, warning)
	boss.BusyUntil = landsAt + ((kit.BroodDropLength or 2.8) - (kit.BroodLand or 0.66)) + BossesCore.BROOD_DAZE
	-- Down on its belly and back up onto its feet; what is left of the daze it stands through.
	boss.HeldUntil = landsAt + (kit.BroodDropLength or 2.8) - (kit.BroodLand or 0.66)
	schedule(boss, landsAt, function()
		if not EnemyWorld:contains(entity) then return end
		EnemyWorld:remove(entity, Tags.Submerged)
		EnemiesSpatialHash:AddAABB(entity, position, EnemyWorld:get(entity, Components.HalfExtents) :: vector)
		EnemyWorld:set(entity, Components.Immunity, Tune.RISE_IMMUNITY)
	end)
end

-- Its sacs counted each frame once laid: the boss bar's marks follow them, and it comes down when they are all popped
-- or its time is up. Meanwhile it throws its webs, the last one landing before its time is up.
local function stepBrood(boss: TBoss, brood: TBrood, now: number, share: number)
	if not brood.IsLaid then return end
	local web = brood.Attack.Web
	-- Each web is wound on its line first (EBossMoves.WebWind) and thrown at its own time, so the warning and its
	-- dodge are where they were: the wind-up only comes before them.
	local wind = boss.Kit.BroodWebThrow or 0
	local throwAt = brood.NextWebAt
	if web and now >= throwAt - wind and next(boss.Guards) ~= nil and brood.EndsAt - throwAt > web.Delay then
		brood.NextWebAt = throwAt + web.Every
		-- Nobody it could throw at by then (held, or let go too lately): no web wound for nothing.
		if #webTargets(throwAt) > 0 then
			local position = EnemyWorld:get(boss.Entity, Components.Position) :: vector
			if wind > 0 then
				fireMove(boss, EBossMoves.WebWind, brood.Index, position, position, math.max(throwAt - now, 0))
			end
			schedule(boss, throwAt, function()
				if boss.Brood ~= brood or next(boss.Guards) == nil then return end
				throwWeb(boss, brood, web, math.max(throwAt, TimeCore.EnemyClock), share)
			end)
		end
	end

	local isChanged = false
	for sac in boss.Guards do
		if EnemyWorld:contains(sac) then continue end
		boss.Guards[sac] = nil
		isChanged = true
		-- Popped: its young spill out of it all the same.
		local spot = brood.Spots[sac]
		brood.Spots[sac] = nil
		if spot then spawnYoung(boss, brood.Attack, spot, true) end
	end

	if next(boss.Guards) == nil or now >= brood.EndsAt then
		endBrood(boss, brood, now)
	elseif isChanged then
		sendShield(boss)
	end
end

-- ============================== Execution ==============================

local function sendExecution(boss: TBoss, execution: TExecution, stage: number, spot: vector, value: number)
	ServerNetworkBosses.Execution.FireAll(boss.InstanceId, execution.Player, stage, spot :: any, value)
end

-- The floor at `spot` when it is within EXECUTION_LEVEL of `y`: somewhere a body stands, on that level.
local function levelFloor(spot: vector, y: number): vector?
	local nav = ArenaCore.Nav
	if not nav then return vector.create(spot.x, y, spot.z) end
	local node = ArenaCore.NodeAt(nav, spot.x, y + 0.75, spot.z, ArenaCore.MAX_STEP)
	if node == NO_NODE then return nil end
	local height = ArenaCore.NodeHeight(nav, node)
	return if math.abs(height - y) <= Tune.EXECUTION_LEVEL then vector.create(spot.x, height, spot.z) else nil
end

-- Whether the straight line from `from` to `to` is floor a body walks, with no wall or ledge on it, ending on the level
-- it started on.
local function isLevelLine(from: vector, to: vector): boolean
	local direction = flatDirection(from, to)
	if not direction then return true end
	local length = vector.magnitude(vector.create(to.x - from.x, 0, to.z - from.z))
	local reached, y = traceLine(from, direction, length)
	return reached + Tune.TRACE_STEP >= length and math.abs(y - from.y) <= Tune.EXECUTION_LEVEL
end

-- Where a body killed at `body` (its feet) lands when the blow of a boss at `position` throws it clear along
-- `forward`: the farthest of THROW_CLEAR that is level floor the boss can reach on foot in a straight line, with
-- the body's own way there clear of walls. Nil with none farther off than it already is.
local function thrownTo(position: vector, body: vector, forward: vector): vector?
	local near = vector.magnitude(vector.create(body.x - position.x, 0, body.z - position.z))
	for _, clear in Tune.THROW_CLEAR do
		if clear < near + BossesCore.CRAWL.SKID then break end
		local spot = levelFloor(position + forward * clear, body.y)
		if not spot or not isLevelLine(position, spot) then continue end
		if reaches(body, vector.create(spot.x - body.x, 0, spot.z - body.z)) then return spot end
	end

	return nil
end

-- How a claimed body is laid out: its middle on the floor at Lain, the way the scene faces (Yaw), which is the way
-- it crawls, for at most Room studs, and where the boss stands for a body lying at Lain.
type TLayout = { Lain: vector, Yaw: number, Room: number, Stand: vector, IsThrown: boolean }

-- Lays out a body killed at `body` (its feet, on its floor) for the boss at `position` facing `yaw`. Thrown clear
-- first when the blow was the boss's own (`isOwnBlow`) at arm's length, else going down where it stood. The scene
-- faces away from the boss when that way is good, else round by EXECUTION_BEARINGS in turn: with room to crawl, and
-- for a boss that goes to the body (no TEnemySnare) with floor to stand on before where the crawl ends and floor for
-- the escape's landing, and the scene's `shots` (BossesCore.EXECUTION_SHOTS, nil for none; they are in the boss's
-- own frame) clear of the arena. The first way that costs nothing, else the cheapest; nil with none.
local function layOut(
	kit: TData.TEnemyExecution,
	shots: { Kill: { { BossesCore.TShotKey } }, Escape: { { BossesCore.TShotKey } } }?,
	position: vector,
	yaw: number,
	body: vector,
	isOwnBlow: boolean
): TLayout?
	local toward = flatDirection(position, body)
	local base = if toward then yawOf(toward) else yaw
	local near = vector.magnitude(vector.create(body.x - position.x, 0, body.z - position.z))
	local lie = kit.Lie.Position
	local best: TLayout? = nil
	local bestCost = math.huge

	for pass = 1, 2 do
		local isThrown = pass == 1
		if isThrown and not (isOwnBlow and near < Tune.THROW_NEAR) then continue end
		for _, degrees in Tune.EXECUTION_BEARINGS do
			if isThrown and math.abs(degrees) > Tune.THROW_SIDE then continue end
			local facing = base + math.rad(degrees)
			local forward = vector.create(math.sin(facing), 0, math.cos(facing))
			local lain = if isThrown
				then thrownTo(position, body, forward)
				else levelFloor(body + forward * BossesCore.CRAWL.REACH, body.y)
			if not lain then continue end
			local free = traceLine(lain, forward, Tune.CRAWL_MOST + Tune.CRAWL_HEAD) - Tune.CRAWL_HEAD
			local room = math.clamp(free, 0, Tune.CRAWL_MOST)
			local cost = Tune.CRAWL_COST * math.max(1 - room / Tune.CRAWL_ROOM, 0)
			if not kit.Snare then
				local ended = lain + forward * math.min(room, Tune.CRAWL_LIKELY)
				local last = levelFloor(ended - strikePoint(vector.zero, facing, lie), body.y)
				if not last or not levelFloor(strikePoint(last, facing, kit.Stand.Position), body.y) then continue end
				if shots then
					local frame = CFrame.new(last.x, last.y, last.z) * CFrame.Angles(0, facing, 0)
					local kill = BossesCore.ShotsBlocked(shots.Kill, frame, 1)
					cost += (kill + BossesCore.ShotsBlocked(shots.Escape, frame, 1)) / 2
				end
			end
			if cost < bestCost then
				bestCost = cost
				best = {
					Lain = lain,
					Yaw = facing,
					Room = room,
					Stand = lain - strikePoint(vector.zero, facing, lie),
					IsThrown = isThrown,
				}
			end
			if cost <= Tune.EXECUTION_CLEAR then return best end
		end
		-- Thrown clear any way at all beats lying under the boss.
		if best then return best end
	end

	return best
end

-- Where the claimed body's middle is at enemy clock `at`: on its crawl, or where its crawl was stopped.
local function crawledTo(execution: TExecution, at: number): vector
	local yaw = execution.CrawlYaw
	local gone = math.min(BossesCore.CrawlDistance(at - execution.CrawlAt), execution.CrawlRoom)
	return execution.Lain + vector.create(math.sin(yaw), 0, math.cos(yaw)) * gone
end

-- Where a snare's body is at enemy clock `at`: crawling until the net lands, then where it was caught, then on its
-- way in to where the scene picks it up.
local function snaredAt(execution: TExecution, at: number): vector
	local snare = execution.Kit.Snare
	if not snare or at <= execution.HitAt then return crawledTo(execution, at) end
	local caught = execution.Caught
	local lie = strikePoint(execution.Stand, execution.Yaw, execution.Kit.Lie.Position)
	local hauled = ((at - execution.HitAt) / snare.Haul - Tune.SNARE_START) / (1 - Tune.SNARE_START)
	return caught + (vector.create(lie.x, caught.y, lie.z) - caught) * math.clamp(hauled, 0, 1)
end

-- A snare planned as the boss is free of its move: where it stands to throw and the yaw it faces, the body where
-- its net will find it, and when its web's clip may start for the scene to start on time. It throws from where it
-- is when the body will be at a good distance on a clear level line; else from Reach off it, the first way round
-- from its own side that has such a line (it walks or leaps there first). False with nowhere to throw from.
local function planSnare(boss: TBoss, execution: TExecution, snare: TData.TEnemySnare, now: number): boolean
	local position = EnemyWorld:get(boss.Entity, Components.Position)
	if not position then return false end
	local hitAt = math.max(execution.StartAt - snare.Haul, now + Tune.SNARE_TURN + snare.Spit)
	local caught = crawledTo(execution, hitAt)
	local far = vector.magnitude(vector.create(caught.x - position.x, 0, caught.z - position.z))
	local stand: vector? = nil
	if far >= snare.Near and far <= snare.Far and isLevelLine(position, caught) then
		stand = position
	else
		local back = flatDirection(caught, position)
		local base = if back then yawOf(back) else execution.CrawlYaw + math.pi
		for _, degrees in Tune.EXECUTION_BEARINGS do
			local facing = base + math.rad(degrees)
			local out = vector.create(math.sin(facing), 0, math.cos(facing))
			local spot = levelFloor(caught + out * snare.Reach, caught.y)
			if not spot or not isLevelLine(spot, caught) then continue end
			stand = spot
			far = snare.Reach
			break
		end
	end
	if not stand then return false end

	local onto = flatDirection(stand, caught)
	execution.Stand = stand
	execution.Yaw = if onto then yawOf(onto) else execution.CrawlYaw
	execution.Caught = caught
	execution.WebAt = hitAt - BossesCore.NetFlight(boss.Data, far) - snare.Spit
	return true
end

-- Its walk to the body over: its walk clip back at the pace it had.
local function endPace(boss: TBoss, execution: TExecution)
	if not execution.Pace then return end
	execution.Pace = nil
	local position = EnemyWorld:get(boss.Entity, Components.Position)
	if not position then return end
	local pace = if boss.SlowUntil > 0 then Tune.SLOW_PACE else 1
	fireMove(boss, EBossMoves.Pace, 0, position, position, pace * boss.Stride)
end

-- The scene over, played out or not (`isAborted`: every client bursts the body where it is), or a body still waiting
-- its turn let go: the boss is let go, and so is its hold on the player's revives. One asked for that the scene did
-- not answer is given now. The next body waiting is the boss's to go for.
local function endExecution(boss: TBoss, execution: TExecution, isAborted: boolean)
	if boss.Execution == execution then
		boss.Execution = nil
	else
		local index = table.find(boss.Queue, execution)
		if not index then return end
		table.remove(boss.Queue, index)
	end
	local player = execution.Player
	if isAborted then
		sendExecution(boss, execution, EExecutionStages.Abort, execution.Stand, 0)
		-- Cut short before the scene had it, the body's pile is where it crawled or was hauled to.
		if execution.Phase ~= "Scene" and execution.Phase ~= "View" then
			local lies = snaredAt(execution, TimeCore.EnemyClock)
			CharacterService.SetFell(player, CFrame.new(lies.x, lies.y + Tune.ROOT_HEIGHT, lies.z))
		end
	end
	if EnemyWorld:contains(boss.Entity) then endPace(boss, execution) end
	-- Waiting on its own move, or already back in its fight (View), it is not this scene's to let go.
	local isHeld = execution.Phase == "Walk" or execution.Phase == "Snare" or execution.Phase == "Scene"
	if isHeld and EnemyWorld:contains(boss.Entity) then
		boss.BusyUntil = TimeCore.EnemyClock
		setFree(boss)
	end

	local isEscaped = execution.IsLocked and execution.IsEscape
	if isEscaped then CharacterService.LetGo(player) end
	local isOwed = execution.ReviveAfter or (execution.IsEscape and not execution.IsLocked)
	CharacterService.Unclaim(player, isEscaped or isOwed)
	if isOwed and player.Parent then task.spawn(CharacterService.Revive, player) end
	if not boss.Execution and EnemyWorld:contains(boss.Entity) then boss.Execution = table.remove(boss.Queue, 1) end
end

-- A revive of the player it is finishing: before the ending is locked it makes it the escape; after, on a kill, it
-- waits for the scene to end, and is given at once when only the player's view of it is still running.
local function reviveExecuted(boss: TBoss, execution: TExecution)
	-- Still waiting its turn: up from where it crawled to, as a revive of a body nobody has.
	if boss.Execution ~= execution then
		execution.ReviveAfter = true
		endExecution(boss, execution, true)
		return
	end
	if not execution.IsLocked then
		execution.IsEscape = true
	elseif not execution.IsEscape then
		execution.ReviveAfter = true
		if execution.Phase == "View" then endExecution(boss, execution, false) end
	end
end

-- `part` of the scene's beats of slow motion for the whole match (BossesCore.EXECUTION_SLOW), each asked on its
-- second of the scene's clock while the scene is still this one.
local function slowBeats(boss: TBoss, execution: TExecution, part: string)
	local beats = BossesCore.EXECUTION_SLOW[boss.Data.AnimationSet]
	local list = if beats then beats[part] else nil
	if not list then return end
	for _, beat in list do
		scheduleScene(boss, execution.StartedAt + beat.At, function()
			if boss.Execution == execution then TimeService.SlowMotion(beat) end
		end)
	end
end

-- The ending settled, a little before the clip's trigger so every client has it by then. An escape: the player's new
-- body is loaded on its landing spot, held, and let go as the clip stands them up. A kill: the boss is healed, and
-- the body's pile lies where the clip throws it.
local function lockExecution(boss: TBoss, execution: TExecution)
	if boss.Execution ~= execution then return end
	execution.IsLocked = true
	local kit = execution.Kit
	local player = execution.Player
	local stand, yaw, started = execution.Stand, execution.Yaw, execution.StartedAt
	local entity = boss.Entity
	slowBeats(boss, execution, if execution.IsEscape then "Escape" else "Kill")
	if execution.IsEscape then
		local spot = strikePoint(stand, yaw, kit.Stand.Position)
		local height = Vector3.yAxis * Tune.ROOT_HEIGHT
		local feet = Vector3.new(spot.x, stand.y, spot.z)
		sendExecution(boss, execution, EExecutionStages.Escape, spot, 0)
		task.spawn(
			CharacterService.StandAt,
			player,
			CFrame.lookAt(feet + height, Vector3.new(stand.x, stand.y, stand.z) + height)
		)
		scheduleScene(boss, started + kit.StandAt + Tune.EXECUTION_STAND_MARGIN, function()
			if boss.Execution == execution then CharacterService.LetGo(player) end
		end)
		scheduleScene(boss, started + kit.EscapeLength, function()
			endExecution(boss, execution, false)
		end)
		return
	end

	sendExecution(boss, execution, EExecutionStages.Kill, stand, 0)
	scheduleScene(boss, started + kit.HealAt, function()
		if boss.Execution ~= execution or not EnemyWorld:contains(entity) then return end
		EnemiesService.Heal(entity, (EnemyWorld:get(entity, Components.MaxHealth) or 0) * kit.Heal)
	end)
	scheduleScene(boss, started + kit.LandAt, function()
		if boss.Execution ~= execution then return end
		-- The pile is where the body was thrown, when that is floor a body can stand on; else where it fell.
		local pile = levelFloor(strikePoint(stand, yaw, kit.Land.Position), stand.y)
		if pile then CharacterService.SetFell(player, CFrame.new(pile.x, pile.y + Tune.ROOT_HEIGHT, pile.z)) end
	end)
	-- Its clip over, it goes back to its fight, but the player it finished is still watching: their view of the kill
	-- runs on, and they are not down for good until it has ended on their screen. The last one standing, they would
	-- have the match end (the clock stopped, the results up) over the scene's last shot.
	scheduleScene(boss, started + kit.KillLength, function()
		if boss.Execution ~= execution then return end
		execution.Phase = "View"
		boss.BusyUntil = TimeCore.EnemyClock
		setFree(boss)
		-- A revive asked for since the ending was settled waited only for the clip.
		if execution.ReviveAfter then endExecution(boss, execution, false) end
	end)
	local viewEnd = BossesCore.KillViewEnd(boss.Data.AnimationSet, kit)
	scheduleScene(boss, started + viewEnd + Tune.EXECUTION_VIEW_MARGIN, function()
		endExecution(boss, execution, false)
	end)
end

-- In place: the scene's clip starts, and the player has had their one execution by this boss.
local function startExecution(boss: TBoss, execution: TExecution, now: number)
	place(boss, execution.Stand, execution.Yaw)
	EnemyWorld:set(boss.Entity, Components.Velocity, vector.zero)
	endPace(boss, execution)
	execution.Phase = "Scene"
	execution.StartedAt = now
	boss.Executed[execution.Player] = true
	sendExecution(boss, execution, EExecutionStages.Start, execution.Stand, execution.Yaw)
	scheduleScene(boss, now + execution.Kit.Trigger - execution.Kit.Lock, function()
		lockExecution(boss, execution)
	end)
	slowBeats(boss, execution, "Open")

	local stamp = execution.Kit.Stamp
	if not stamp then return end
	-- The Crystal T-Rex plays the T-Rex's scene, whose stamp is no attack of his own.
	for _, attack in ENEMIES[DataCore.KindOf(boss.Data.Id)].Attacks do
		if attack.AnimationName ~= stamp.Attack then continue end
		local at = strikePoint(execution.Stand, execution.Yaw, stamp.Spot)
		EnemyAttacksService.Telegraph(boss.Entity, attack, at, 0, stamp.At)
		return
	end
end

-- Its web thrown at the body from where it stands (TEnemySnare): the net lands where the body will have crawled to,
-- which is as far as that body goes, and the scene starts once it is hauled in. Every client stages the web, the
-- line and the haul off this one word.
local function startSnare(boss: TBoss, execution: TExecution, snare: TData.TEnemySnare, now: number)
	local stand = execution.Stand
	local caught = execution.Caught
	local hitAt = now
	-- The net's time in the air is by how far off the body is as it lands, which is by how long it has crawled.
	for _ = 1, 2 do
		local far = vector.magnitude(vector.create(caught.x - stand.x, 0, caught.z - stand.z))
		hitAt = now + snare.Spit + BossesCore.NetFlight(boss.Data, far)
		caught = crawledTo(execution, hitAt)
	end

	local onto = flatDirection(stand, caught)
	if onto then execution.Yaw = yawOf(onto) end
	execution.Phase = "Snare"
	execution.HitAt = hitAt
	execution.Caught = caught
	execution.CrawlRoom = math.min(execution.CrawlRoom, BossesCore.CrawlDistance(hitAt - execution.CrawlAt))
	place(boss, stand, execution.Yaw)
	EnemyWorld:set(boss.Entity, Components.Velocity, vector.zero)
	endPace(boss, execution)
	sendExecution(boss, execution, EExecutionStages.Snare, stand, execution.Yaw)
	scheduleScene(boss, hitAt + snare.Haul, function()
		if boss.Execution ~= execution or execution.Phase ~= "Snare" then return end
		startExecution(boss, execution, TimeCore.EnemyClock)
	end)
end

-- How it gets to a body it cannot walk to (a leap, else a dive): its index and attack, whatever their cooldowns.
local function travelOf(boss: TBoss): (number?, TData.TEnemyAttack?)
	local diveIndex, dive = nil, nil
	for index, attack in boss.Data.Attacks do
		if attack.Kind == "Pounce" then return index, attack end
		if attack.Kind == "Dive" and not dive then
			diveIndex, dive = index, attack
		end
	end

	return diveIndex, dive
end

-- Under the floor from `position` to `spot` whatever its cooldown, up there facing `face`: a body's scene it cannot
-- walk to.
local function diveToBody(
	boss: TBoss,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	spot: vector,
	face: number,
	aim: TDiveAim?
)
	local toward = flatDirection(position, spot)
	local yaw = if toward then yawOf(toward) else face
	boss.StrandedSince = nil
	EnemyWorld:set(boss.Entity, Components.Yaw, yaw)
	fireMove(boss, EBossMoves.Attack, index, position, position, yaw)
	startDive(boss, index, attack, now, spot, spot, face, aim)
end

-- About how long a dive to a body takes, from its sink to its feet found again.
local function diveSeconds(boss: TBoss, attack: TData.TEnemyAttack): number
	local kit = boss.Kit
	return kit.DiveUnder + Tune.EXECUTION_DIVE_UNDER + attack.Delay + kit.DiveRiseLength + kit.ReassembleLength
end

-- Free of the move the kill found it in: its time over the body is counted from here. A boss that brings the body
-- to it has the whole wait for that, so it plans its throw now; false when it has nowhere to throw from.
local function clockExecution(boss: TBoss, execution: TExecution, now: number): boolean
	local kit = execution.Kit
	local from = if execution.IsQueued then execution.ClaimedAt else now
	execution.StartAt = math.max(from + math.max(Tune.EXECUTION_BUY_SECONDS - (kit.Trigger - kit.Lock), 0), now)
	local snare = kit.Snare
	if not snare then
		local _, travel = travelOf(boss)
		local approach = if travel and travel.Kind == "Dive" then diveSeconds(boss, travel) else 0
		execution.SetOffAt = execution.StartAt - math.max(Tune.EXECUTION_APPROACH, approach)
		return true
	end
	execution.SetOffAt = now
	return planSnare(boss, execution, snare, now)
end

-- On its legs to the body, or waiting over it: every client is told once, for how it carries itself meanwhile.
local function stalk(boss: TBoss, execution: TExecution)
	if execution.IsStalking then return end
	execution.IsStalking = true
	sendExecution(boss, execution, EExecutionStages.Approach, execution.Stand, execution.Yaw)
end

-- A frame of it going to the body: held until the move it is in ends, then straight to its spot on its legs when
-- that is a short clear line, else in one pounce onto it, and the scene once it stands there and may start.
local function stepExecution(
	boss: TBoss,
	execution: TExecution,
	now: number,
	dt: number,
	position: vector,
	yaw: number,
	share: number
)
	if execution.Phase == "Scene" or execution.Phase == "Snare" then return end
	if execution.Phase == "Wait" then
		if boss.IsBusy then return end
		execution.Phase = "Walk"
		execution.ClaimedAt = now
		setBusy(boss, math.max(boss.LastIndex, 1), math.huge)
	end
	local kit = execution.Kit
	local snare = kit.Snare
	if not snare then
		-- The body crawls on, into its scene too (TEnemyExecution.Take): it stands for where the body will be as the
		-- scene takes it.
		local taken = math.max(now, execution.StartAt) + (if kit.Take then kit.Take[1] else 0)
		local before = crawledTo(execution, taken) - strikePoint(vector.zero, execution.Yaw, kit.Lie.Position)
		execution.Stand = levelFloor(before, execution.Lain.y) or execution.Stand
	end
	-- Counted from when the scene may start, when that is later: taking its time is not failing to reach the body.
	if now - math.max(execution.ClaimedAt, execution.StartAt) > Tune.EXECUTION_SECONDS then
		endExecution(boss, execution, true)
		return
	end

	local stand = execution.Stand
	local offset = vector.create(stand.x - position.x, 0, stand.z - position.z)
	local distance = vector.magnitude(offset)
	-- What it is on time for: its scene, or the web that brings the body in for it.
	local early = (if snare then execution.WebAt else execution.StartAt) - now
	local speed = boss.WalkSpeed * Tune.EXECUTION_WALK
	local turn = shortWay(yaw, execution.Yaw)
	-- A body with turn clips steps round onto a big turn on them (beginSpotTurn) and makes a small one at its own
	-- TurnRate: spun faster on the spot, its feet slide.
	local hasTurnClips = BossesCore.TURNS[boss.Data.AnimationSet] ~= nil
	local spin = (if hasTurnClips then math.rad(boss.Kit.TurnRate) else Tune.EXECUTION_TURN) * dt
	local turned = yaw + math.clamp(turn, -spin, spin)
	local isFarOff = math.abs(turn) >= math.rad(Tune.TURN_FROM)
	if distance <= speed * dt then
		-- On its spot early (it killed from there, or pounced onto it): it turns onto the body and waits. A web is
		-- thrown only once it faces the body: the net leaves its tail the way it faces.
		if early > 0 or (snare and math.abs(turn) > spin) then
			stalk(boss, execution)
			if beginSpotTurn(boss, now, position, yaw, execution.Yaw) then return end
			place(boss, position, turned)
		elseif snare then
			startSnare(boss, execution, snare, now)
		else
			startExecution(boss, execution, now)
		end
		return
	end

	local direction = offset / distance
	if not execution.HasPounced then
		execution.HasPounced = true
		local isClear = traceBody(boss.Kit, position, direction, distance) >= distance - 1
		if not isClear or distance > Tune.EXECUTION_WALK_MAX then
			-- Leapt there whatever its cooldown, or dived under a wall in the way (a clear line it walks however
			-- long: the T-Rex stands 40 studs and more off after his intro).
			local index, attack = travelOf(boss)
			local isLeap = attack ~= nil and attack.Kind == "Pounce"
			if index and attack and (isLeap or not isClear) then
				execution.Phase = "Wait"
				if isLeap then
					launchPounce(boss, index, attack, now, position, stand, share, 0)
				else
					diveToBody(boss, index, attack, now, position, stand, execution.Yaw)
				end
				return
			end
			-- Nothing to leap or dive with: a clear line is walked however long, and with no way on foot the body
			-- is left.
			if not isClear then
				endExecution(boss, execution, true)
				return
			end
		end
	end

	stalk(boss, execution)
	-- With time in hand it walks slower, paced to stand on its spot as the scene may start.
	if early > 0 then speed = math.min(speed, distance / early) end
	if not boss.Data.HasLegIK then
		-- Legs on a walk clip hold their feet only at a pace the clip is played at too: one pace for the whole way,
		-- and never a crawl. With more time than that it waits where it is first, turned onto the body.
		local pace = execution.Pace
		if not pace then
			if speed < boss.WalkSpeed * Tune.EXECUTION_PACE_MIN then
				if isFarOff and beginSpotTurn(boss, now, position, yaw, execution.Yaw) then return end
				place(boss, position, turned)
				return
			end
			pace = speed / boss.WalkSpeed
			execution.Pace = pace
			fireMove(boss, EBossMoves.Pace, 0, position, position, pace * boss.Stride)
		end
		speed = boss.WalkSpeed * pace
	end
	-- The last few studs straight at its spot: steered round onto it from there, it circles it.
	if distance <= Tune.EXECUTION_CLOSE then
		if isFarOff and beginSpotTurn(boss, now, position, yaw, execution.Yaw) then return end
		local stepped = position + direction * (speed * dt)
		place(boss, vector.create(stepped.x, floorAt(stepped.x, stepped.z, position.y), stepped.z), turned)
		return
	end
	-- It goes the way it faces, turning onto its way as its chase does: walked down the line with its face turning
	-- onto the scene's, it slid sideways off its walk. Steered at a point short of its spot on the scene's line, so it
	-- comes in along it and has little left to turn on the spot.
	local lead = math.min(distance * Tune.EXECUTION_LEAD, Tune.EXECUTION_LEAD_MAX)
	local aim = stand - vector.create(math.sin(execution.Yaw), 0, math.cos(execution.Yaw)) * lead
	local way = yawOf(flatDirection(position, aim) or direction)
	local off = shortWay(yaw, way)
	-- Setting off with its way far round: it steps round onto it first, then walks.
	if math.abs(off) >= math.rad(Tune.TURN_FROM) and beginSpotTurn(boss, now, position, yaw, way) then return end
	local facing = yaw + math.clamp(off, -Tune.EXECUTION_TURN * dt, Tune.EXECUTION_TURN * dt)
	local ahead = vector.create(math.sin(facing), 0, math.cos(facing))
	local stepped = position + ahead * (speed * dt * math.max(math.cos(way - facing), Tune.EXECUTION_CRAWL))
	place(boss, vector.create(stepped.x, floorAt(stepped.x, stepped.z, position.y), stepped.z), facing)
end

-- The boss that finishes `player`, killed at `body` by enemy `source`'s blow: `source` itself when it is a boss free
-- to, else the nearest that is (the crowd's kill, a guard's or its young's is its meal too). Busy finishing somebody
-- else is free to: the body waits its turn.
local function executioner(player: Player, source: any, body: vector): TBoss?
	if not SwitchesCore.IsSystemOn(ESystems.Executions) then return nil end
	local best, bestDistance = nil, math.huge
	for entity, boss in bosses do
		-- No scene, or this player has had theirs this arrival.
		if not boss.Kit.Execution or boss.Executed[player] then continue end
		if boss.IsLetGo or crystalRex.IsAmbush(boss.Rex) then continue end
		-- Up its line, under the floor (but on its way to a body) or behind its shield. One finishing somebody else
		-- takes it in turn.
		if boss.Brood or (boss.Burrow and not boss.Execution) or EnemyWorld:has(entity, Tags.Shielded) then continue end
		if entity == source then return boss end
		local position = EnemyWorld:get(entity, Components.Position)
		local distance = if position then vector.magnitude(position - body) else math.huge
		if distance < bestDistance then
			best, bestDistance = boss, distance
		end
	end

	return best
end

-- Makes the first boss up finish `player` as its own blow would: the console's, to see its execution. False with
-- no boss up or no body standing.
function BossService.Execute(player: Player): boolean
	local characterEntity = getCharacterEntityFromPlayer(player)
	local entity = next(bosses)
	if not characterEntity or not entity then return false end
	CharacterService.Kill(characterEntity, entity)
	return true
end

-- Kills every boss up as a last hit of `player`'s would, its ending with it: the console's, for the giants, which no nuke
-- kills. False with none up.
function BossService.Fell(player: Player): boolean
	local up: { any } = {}
	for entity in bosses do
		table.insert(up, entity)
	end
	local characterEntity = getCharacterEntityFromPlayer(player)
	for _, entity in up do
		EnemiesService.Kill(characterEntity, entity, EnemyWorld:get(entity, Components.MaxHealth) or 0)
	end

	return #up > 0
end

-- ============================== Control ==============================

-- Not behind its shield nor under the floor: players' gadgets can reach it.
local function isExposed(boss: TBoss): boolean
	return not EnemyWorld:has(boss.Entity, Tags.Shielded) and not EnemyWorld:has(boss.Entity, Tags.Submerged)
end

-- Whether players' `kind` of control takes on it now: exposed, and not yet wise to that kind (WISE_SECONDS).
local function canControl(boss: TBoss, kind: TControl, now: number): boolean
	return now >= (boss.WiseUntil[kind] or 0) and isExposed(boss)
end

-- Walks it at `pace` times its own speed, its walk clip with it on every client.
local function setPace(boss: TBoss, pace: number)
	-- A walk in darts takes it from here (stepWalk).
	boss.WalkWritten = boss.WalkSpeed * pace
	EnemyWorld:set(boss.Entity, Components.MovementSpeed, boss.WalkWritten)
	local position = EnemyWorld:get(boss.Entity, Components.Position) :: vector
	fireMove(boss, EBossMoves.Pace, 0, position, position, pace * boss.Stride)
end

-- Slows boss `entity` for `seconds` (foam): it walks at SLOW_PACE, and each move it starts meanwhile takes 1 /
-- SLOW_PACE as long. A move already under way keeps its time: its warning is on the ground. False when it shrugs it
-- off (canControl).
function BossService.Slow(entity: any, seconds: number): boolean
	local boss = bosses[entity]
	local now = TimeCore.EnemyClock
	if not boss or boss.Giant or not canControl(boss, "Slow", now) then return false end
	boss.WiseUntil.Slow = now + Tune.WISE_SECONDS
	boss.SlowUntil = now + seconds
	setPace(boss, Tune.SLOW_PACE)
	return true
end

local function stepSlow(boss: TBoss, now: number)
	if boss.SlowUntil == 0 or now < boss.SlowUntil then return end
	boss.SlowUntil = 0
	setPace(boss, 1)
end

local function dropBait(boss: TBoss)
	boss.Bait = nil
	EnemyWorld:remove(boss.Entity, Tags.Baited)
end

-- The decoy it goes for: the one it took while it still stands, else one standing in its reach when decoys take on it.
-- Taking one makes it wise to them, so it walks to a doll for that doll's life at most.
local function baitOf(boss: TBoss, now: number, position: vector): TBait?
	local bait = boss.Bait
	if bait and EnemyMovementService.HasLure(bait.Id) and isExposed(boss) then return bait end
	if bait then dropBait(boss) end
	if not canControl(boss, "Lure", now) then return nil end
	local id, feet = EnemyMovementService.LureReaching(position)
	if not id or not feet then return nil end

	boss.WiseUntil.Lure = now + Tune.WISE_SECONDS
	local taken: TBait = { Id = id, Feet = feet }
	boss.Bait = taken
	EnemyWorld:add(boss.Entity, Tags.Baited)
	return taken
end

-- Every boss within `radius` flat studs of a decoy at `feet` that goes on ignoring it for the `seconds` it stands, into
-- `out` (cleared), which is returned: behind its shield, or wise to them for longer than that. One that has a decoy
-- already, or is under the floor, is not among them.
function BossService.Unfooled(feet: vector, radius: number, seconds: number, out: { any }): { any }
	table.clear(out)
	local now = TimeCore.EnemyClock
	for entity, boss in bosses do
		if boss.Bait or EnemyWorld:has(entity, Tags.Submerged) then continue end
		local isWise = (boss.WiseUntil.Lure or 0) >= now + seconds
		if not isWise and not EnemyWorld:has(entity, Tags.Shielded) then continue end
		local position = EnemyWorld:get(entity, Components.Position)
		if not position then continue end
		local dx, dz = feet.x - position.x, feet.z - position.z
		if dx * dx + dz * dz <= radius * radius then out[#out + 1] = entity end
	end

	return out
end

-- ============================== Choosing ==============================

-- Makes every boss up take `name` (an attack's clip name or kind, any case) as its next move, out of range or
-- cooling down as it may be: the console's, to see and tune each move. Returns how many bosses took it: one that has no
-- such move does not.
function BossService.ForceNext(name: string): number
	local count = 0
	local wanted = string.lower(name)
	for _, boss in bosses do
		for _, attack in boss.Data.Attacks do
			if string.lower(attack.AnimationName or "") ~= wanted and string.lower(attack.Kind) ~= wanted then
				continue
			end
			boss.Forced = wanted
			count += 1
			break
		end
	end

	return count
end

-- A story has boss `entity` go under the floor where it stands and come up where `aim` answers, whatever its dive's
-- cooldown (the tutorial's T-Rex, out of the ground right before the commander): asked now, all the way under and as it
-- breaks the floor, so it is right before somebody who ran on meanwhile. False while it is in a move or under already,
-- with no answer, or for a boss with no dive: ask again.
function BossService.DiveTo(entity: any, aim: TDiveAim): boolean
	local boss = bosses[entity]
	if not boss or boss.IsBusy or boss.Burrow then return false end
	local index, attack = travelOf(boss)
	if not index or not attack or attack.Kind ~= "Dive" then return false end
	local position = EnemyWorld:get(entity, Components.Position)
	local spot, yaw = aim(boss.Kit.DiveUnder)
	if not position or not spot then return false end
	diveToBody(boss, index, attack, TimeCore.EnemyClock, position, spot, yaw or 0, aim)
	return true
end

-- Whether `attack` changes the fight's goal: its shield goes up and something else is to be killed. It comes at its health
-- lines, once each.
local function isGoalChanger(attack: TData.TEnemyAttack): boolean
	return attack.HealthLines ~= nil or attack.Kind == "Summon" or attack.Kind == "Brood"
end

local function isInPhase(boss: TBoss, attack: TData.TEnemyAttack, share: number): boolean
	if not crystalRex.IsOpen(boss.Rex, attack) then return false end
	if attack.HealthBelow and share >= attack.HealthBelow then return false end
	if attack.HealthAbove and share < attack.HealthAbove then return false end
	return true
end

local function isOpen(boss: TBoss, index: number, attack: TData.TEnemyAttack, share: number, now: number): boolean
	if now < (boss.ReadyAt[index] or 0) then return false end
	-- Fighting on with a body waiting for it: only a move that is over by the time it sets off, and never the one
	-- that takes it out of the fight (its line crossed meanwhile, that comes once the scene is over).
	local execution = boss.Execution
	if execution and execution.Phase == "Wait" then
		if isGoalChanger(attack) then return false end
		local length = (attack.Length or Tune.EXECUTION_MOVE_SECONDS) * windupTempoOf(boss, share)
		if now + length > execution.SetOffAt then return false end
	end
	return isInPhase(boss, attack, share)
end

-- Whether its target is somewhere it cannot walk to, for StrandedSeconds or more: off its flowfield, or the boss
-- stuck short of them.
local function updateStranded(boss: TBoss, now: number, position: vector, targetId: number, distance: number): boolean
	local nav = ArenaCore.Nav
	local field = NavService.CharacterFields[targetId]
	local isOff = false
	if nav and field and field.IsReady then
		local node = ArenaCore.NodeAt(nav, position.x, position.y, position.z, ArenaCore.MAX_STEP)
		isOff = node == NO_NODE or buffer.readu32(field.Dist, node * 4) == NavService.INF
	end

	if now - boss.MovedAt >= Tune.STUCK_SECONDS then
		local isStuck = not boss.IsBusy
			and distance > 25
			and vector.magnitude(position - boss.MovedFrom) < Tune.STUCK_STUDS
		isOff = isOff or isStuck
		boss.MovedFrom = position
		boss.MovedAt = now
	end

	if not isOff then
		boss.StrandedSince = nil
		return false
	end
	boss.StrandedSince = boss.StrandedSince or now
	return now - (boss.StrandedSince :: number) >= boss.Kit.StrandedSeconds
end

-- Whether anyone stands at least `minRange` and at most `range` away.
local function isAnyoneBetween(position: vector, minRange: number, range: number): boolean
	for _, rootPart, humanoid in CharactersQuery do
		local feet = getCharacterFeet(rootPart, humanoid, 0)
		local dx, dz = feet.x - position.x, feet.z - position.z
		local sq = dx * dx + dz * dz
		if sq >= minRange * minRange and sq <= range * range then return true end
	end

	return false
end

local function start(boss: TBoss, index: number, now: number, position: vector, yaw: number, share: number)
	local attack = boss.Data.Attacks[index]
	local kind = attack.Kind
	local bossTempo = tempoOf(boss, share)
	-- What comes once, at its lines, is played as authored.
	local tempo = if isGoalChanger(attack) then 1 else windupTempoOf(boss, share)
	local length = (attack.Length or attack.Delay) * tempo
	if isGoalChanger(attack) then
		boss.IsRaising = true
		-- Never cut short for the next one: guards all killed at once would have it roar three times over itself.
		boss.HeldUntil = now + length
	end
	EnemyWorld:set(boss.Entity, Components.Yaw, yaw)
	local queen = boss.Queen
	if queen and attack.HealthLines then
		-- One quarter after another, whatever a blow or the console (ForceNext) skipped: each has eggs of its own.
		boss.Summoned = math.min(boss.Summoned + 1, #attack.HealthLines)
		markUsed(boss, index, now)
		redQueen.Start(boss, index, attack, now, position, yaw, tempo, boss.Summoned)
		return
	end
	fireMove(boss, EBossMoves.Attack, index, position, position, yaw, tempo)
	boss.ReadyAt[index] = now + length + crystalRex.Cooldown(boss.Rex, attack) * bossTempo
	markUsed(boss, index, now)
	if kind == "Brood" then
		startBrood(boss, index, attack, now, position, yaw, share)
		return
	end
	if kind == "Summon" then
		startSummon(boss, attack, now, position, yaw, share)
	elseif kind == "Own" then
		if queen then
			redQueen.Start(boss, index, attack, now, position, yaw, tempo, boss.Summoned)
		else
			crystalRex.Start(boss, index, attack, now, position, yaw, tempo)
		end
	elseif attack.IsVolley then
		startVolley(boss, index, attack, now, position, tempo, lateScale(boss.Kit.LatePatchScale, share))
	else
		startSlam(boss, index, attack, now, position, yaw, tempo)
	end
	setBusy(boss, index, now + length)
end

-- A charge at its target, aimed where they are running (TEnemyAttack.Lead) but never more than CHARGE_LEAD_ARC off
-- them: the way it goes, how far it can, and whether its front gets as far as them before a wall or a ledge stops it.
local function chargeLine(
	boss: TBoss,
	attack: TData.TEnemyAttack,
	position: vector,
	feet: vector,
	characterEntity: any,
	tempo: number
): (vector?, number, boolean)
	local toFeet = flatDirection(position, feet)
	if not toFeet then return nil, 0, false end
	local arrives = attack.Delay * tempo + vector.magnitude(feet - position) / runSpeed(attack, tempo)
	local aim = leadPoint(feet, runOf(characterEntity, arrives), attack.Lead or 0, math.huge)
	local direction = clampTurn(toFeet, flatDirection(position, aim) or toFeet, math.rad(Tune.CHARGE_LEAD_ARC))
	local length = traceBody(boss.Kit, position, direction, attack.Radius or 70)
	local along = vector.dot(vector.create(feet.x - position.x, 0, feet.z - position.z), direction)
	return direction, length, length + Tune.RAM_REACH >= along
end

local function beginDive(
	boss: TBoss,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	yaw: number,
	feet: vector,
	share: number
)
	local tempo = tempoOf(boss, share)
	boss.StrandedSince = nil
	fireMove(boss, EBossMoves.Attack, index, position, position, yaw)
	boss.ReadyAt[index] = now + attack.Cooldown * tempo
	markUsed(boss, index, now)
	startDive(boss, index, attack, now, feet)
end

-- The yaw a close slam on a target at `feet` would be made at: a bite turns its head onto them while they are in its
-- front arc (nil when they are not), everything else is made the way it faces.
local function slamYaw(
	kit: TData.TEnemyBoss,
	attack: TData.TEnemyAttack,
	position: vector,
	yaw: number,
	feet: vector
): number?
	if attack.Facing ~= "Front" then return yaw end
	if BossesCore.Facing(kit, position, yaw, feet) ~= "Front" then return nil end
	local toTarget = flatDirection(position, feet)
	return if toTarget then yawOf(toTarget) else yaw
end

-- Whether a close slam made at `yaw` (slamYaw) would catch feet at `feet` where they stand now: in its shape (turned
-- back for the tail) or in the ring its last beat rolls out. A move that would land on nothing is not made.
local function wouldHit(attack: TData.TEnemyAttack, position: vector, yaw: number, feet: vector): boolean
	local strikes = attack.Strikes
	if strikes then
		local distance = vector.magnitude(vector.create(feet.x - position.x, 0, feet.z - position.z))
		for _, strike in strikes do
			local center, strikeYaw, length = strikeShape(attack, position, yaw, strike, distance)
			if isInArea(attack, center, strikeYaw, feet, length) then return true end
		end
		return false
	end

	local shapeYaw = if attack.Facing == "Behind" then yaw + math.pi else yaw
	if isInArea(attack, position, shapeYaw, feet) then return true end
	return attack.FinisherRadius ~= nil and isInArea(finisherOf(attack), position, 0, feet)
end

-- The yaw a close slam on a target at `feet` would be made at to land on them (slamYaw), nil when none would: a front
-- strike's shapes lie off its nose (a chevron's blades), so it is turned up to STRIKE_TURN off the straight line to
-- lay one's middle on them (BossesCore.StrikeTurn): the first in its Strikes that lands, so a sequence (listed in
-- time order) opens on them.
local function aimedYaw(
	kit: TData.TEnemyBoss,
	attack: TData.TEnemyAttack,
	position: vector,
	yaw: number,
	feet: vector
): number?
	local aimYaw = slamYaw(kit, attack, position, yaw, feet)
	if not aimYaw then return nil end
	local strikes = attack.Strikes
	if not strikes or attack.Facing ~= "Front" then
		return if wouldHit(attack, position, aimYaw, feet) then aimYaw else nil
	end

	local distance = vector.magnitude(vector.create(feet.x - position.x, 0, feet.z - position.z))
	local turnMost = Tune.STRIKE_TURN
	for _, strike in strikes do
		local turned = aimYaw + math.clamp(BossesCore.StrikeTurn(strike, distance), -turnMost, turnMost)
		local center, strikeYaw, length = strikeShape(attack, position, turned, strike, distance)
		if isInArea(attack, center, strikeYaw, feet, length) then return turned end
	end

	return nil
end

-- Its weight in a draw (Tune.FRESH_WEIGHT): more the longer since it was made, less if it was the last.
local function weightOf(boss: TBoss, index: number, now: number): number
	local since = now - (boss.UsedAt[index] or -math.huge)
	local weight = 1 + Tune.FRESH_WEIGHT * math.min(since / Tune.FRESH_SECONDS, 1)
	return if index == boss.LastIndex then weight * Tune.REPEAT_SHARE else weight
end

-- Runs one of `options`, drawn by `weights` (same order); nothing when there are none.
local function draw(options: { () -> () }, weights: { number })
	local total = 0
	for _, weight in weights do
		total += weight
	end
	if total <= 0 then return end

	local roll = math.random() * total
	for i, weight in weights do
		roll -= weight
		if roll > 0 then continue end
		options[i]()
		return
	end
end

-- Its next move at the decoy it took (baitOf): a close slam that would catch the doll, cooling down or not, else a
-- charge at it from far enough off; the blow pops the doll, whose blast the boss takes. Neither in reach, it walks on
-- to it (Tags.Baited).
local function goForBait(boss: TBoss, now: number, position: vector, yaw: number, share: number, bait: TBait)
	local feet = bait.Feet
	if math.abs(feet.y - position.y) > ArenaCore.MAX_STEP + 1 then return end
	local distance = vector.magnitude(vector.create(feet.x - position.x, 0, feet.z - position.z))
	local tempo = windupTempoOf(boss, share)
	local attacks = boss.Data.Attacks
	for index, attack in attacks do
		-- A decoy is popped by its first blow: a spray would go on at the empty floor after it.
		if attack.Kind ~= "Slam" or attack.IsVolley or attack.Reach then continue end
		if distance > attack.Range or not isInPhase(boss, attack, share) then continue end
		local aimYaw = aimedYaw(boss.Kit, attack, position, yaw, feet)
		if not aimYaw then continue end
		dropBait(boss)
		start(boss, index, now, position, aimYaw, share)
		local beats = attack.Beats
		schedule(boss, now + (if beats then beats[1] else attack.Delay) * tempo, function()
			if EnemyWorld:contains(boss.Entity) then EnemyMovementService.CrushLure(bait.Id, boss.Entity) end
		end)
		return
	end

	for index, attack in attacks do
		if attack.Kind ~= "Charge" or distance < (attack.MinRange or 0) or distance > attack.Range then continue end
		if not isInPhase(boss, attack, share) then continue end
		local direction, length, isReaching = chargeLine(boss, attack, position, feet, nil, tempo)
		-- A wall short of the doll, or no room to turn onto it: it walks round instead.
		if not direction or length < Tune.MIN_CHARGE or not isReaching then continue end
		if not canFaceLine(boss.Kit, position, yaw, direction) then continue end
		dropBait(boss)
		boss.Crushing = bait
		beginCharge(boss, index, attack, now, position, direction :: vector, length, tempo)
		return
	end
end

-- The console's move (ForceNext), made at its target whatever its range, cooldown or phase.
local function forced(
	boss: TBoss,
	now: number,
	position: vector,
	yaw: number,
	share: number,
	feet: vector,
	characterEntity: any
)
	local name = boss.Forced :: string
	boss.Forced = nil
	for index, attack in boss.Data.Attacks do
		local clip = string.lower(attack.AnimationName or "")
		if clip ~= name and string.lower(attack.Kind) ~= name then continue end
		local toTarget = flatDirection(position, feet)
		local aimYaw = if toTarget then yawOf(toTarget) else yaw
		if attack.Kind == "Charge" then
			local tempo = windupTempoOf(boss, share)
			local direction, length = chargeLine(boss, attack, position, feet, characterEntity, tempo)
			direction = direction or vector.create(math.sin(yaw), 0, math.cos(yaw))
			beginCharge(boss, index, attack, now, position, direction :: vector, length, tempo)
		elseif attack.Kind == "Dive" then
			beginDive(boss, index, attack, now, position, yaw, feet, share)
		elseif attack.Kind == "Pounce" then
			beginPounce(boss, index, attack, now, position, feet, characterEntity, share, attack.Chains or 0)
		else
			start(boss, index, now, position, if attack.Facing == "Front" then aimYaw else yaw, share)
		end
		return
	end
end

-- The move for this moment, by where its target stands (the shield at each health line is stepLine's): a dive at
-- someone it cannot reach, a close slam that would catch them where they stand, then a charge at a runner, a pounce (on
-- whoever wades in its web first) or spines on the far ones.
-- Of the close ones, and of the far ones, any that would land is drawn by weight (weightOf); none, and it walks on.
local function think(boss: TBoss, now: number, position: vector, yaw: number, share: number)
	local feet, characterEntity, targetId, distance = nearestTarget(position)
	if not feet then return end
	if boss.Forced then
		forced(boss, now, position, yaw, share, feet, characterEntity)
		return
	end
	local attacks = boss.Data.Attacks
	local kit = boss.Kit
	if distance <= 20 then boss.ReachedAt = now end
	local isStranded = updateStranded(boss, now, position, targetId, distance)
	local isSameLevel = math.abs(feet.y - position.y) <= ArenaCore.MAX_STEP + 1

	local bait = baitOf(boss, now, position)
	if bait then
		goForBait(boss, now, position, yaw, share, bait)
		return
	end

	-- Somewhere it cannot walk to: under the floor to them, or a leap onto their floor.
	if isStranded then
		for index, attack in attacks do
			if not isOpen(boss, index, attack, share, now) then continue end
			if attack.Kind == "Dive" then
				beginDive(boss, index, attack, now, position, yaw, feet, share)
				return
			end
			if attack.Kind ~= "Pounce" then continue end
			-- False with no floor to land on near them: it looks on.
			if beginPounce(boss, index, attack, now, position, feet, characterEntity, share, attack.Chains or 0) then
				return
			end
		end
	end

	-- Close: the bite turned onto its target in front, the tail behind, a stamp's circle on any side.
	local options: { () -> () } = {}
	local weights: { number } = {}
	if isSameLevel then
		for index, attack in attacks do
			-- One of its own is a close one when it says where its target stands (Facing).
			local isOwn = attack.Kind == "Own" and attack.Facing ~= nil
			if attack.Kind ~= "Slam" and not isOwn then continue end
			if attack.IsVolley or distance > attack.Range then continue end
			if not isOpen(boss, index, attack, share, now) then continue end
			if attack.Reach and not hasInSight(position, feet) then continue end
			local aimYaw = aimedYaw(kit, attack, position, yaw, feet)
			if not aimYaw then continue end
			table.insert(options, function()
				start(boss, index, now, position, aimYaw, share)
			end)
			table.insert(weights, weightOf(boss, index, now))
		end
	end
	if #options > 0 then
		draw(options, weights)
		return
	end

	-- At range: a charge down a clear line that reaches its target, a dive up under them, or spines on everybody far
	-- off.
	local isChasing = now - boss.ReachedAt >= kit.ChaseSeconds
	local tempo = windupTempoOf(boss, share)
	for index, attack in attacks do
		if not isOpen(boss, index, attack, share, now) then continue end
		local move: (() -> ())? = nil
		local weightScale = 1
		if attack.Kind == "Charge" and isSameLevel and distance <= attack.Range then
			if distance < (attack.MinRange or 0) and not isChasing then continue end
			local direction, length, isReaching = chargeLine(boss, attack, position, feet, characterEntity, tempo)
			if not direction or length < Tune.MIN_CHARGE or not isReaching then continue end
			if not canFaceLine(kit, position, yaw, direction) then continue end
			move = function()
				beginCharge(boss, index, attack, now, position, direction :: vector, length, tempo)
			end
		elseif attack.Kind == "Pounce" then
			-- Somebody wading in its web is pounced on ahead of its nearest target, and from nearer.
			local snaredFeet, snaredEntity = snaredTarget(boss, position, attack.Range, now)
			local isTooNear = distance < (attack.MinRange or 0) and not isChasing
			if not snaredFeet and (distance > attack.Range or isTooNear) then continue end
			local aimFeet = snaredFeet or feet
			local aimEntity = if snaredFeet then snaredEntity else characterEntity
			if not pounceSpot(attack, aimFeet, vector.zero) then continue end
			if snaredFeet then weightScale = Tune.SNARED_WEIGHT end
			move = function()
				beginPounce(boss, index, attack, now, position, aimFeet, aimEntity, share, attack.Chains or 0)
			end
		elseif attack.Kind == "Dive" and distance >= (attack.MinRange or math.huge) then
			move = function()
				beginDive(boss, index, attack, now, position, yaw, feet, share)
			end
		elseif attack.Kind == "Own" and isSameLevel then
			local ownYaw, ownWeight = nil, nil
			if boss.Queen then
				ownYaw, ownWeight = redQueen.FarYaw(boss, attack, position, yaw)
			else
				ownYaw = crystalRex.FarYaw(boss, attack, position, yaw, feet)
			end
			if not ownYaw then continue end
			weightScale = ownWeight or 1
			move = function()
				start(boss, index, now, position, ownYaw, share)
			end
		elseif attack.IsVolley and isAnyoneBetween(position, attack.MinRange or 0, attack.Range) then
			local volleyYaw = yaw
			-- Spat ahead of it: at somebody before it and in sight, turned onto them. It walks round to them first.
			if attack.Facing == "Front" then
				local toTarget = flatDirection(position, feet)
				if not toTarget or isOffFront(kit, yaw, toTarget) or not hasInSight(position, feet) then continue end
				volleyYaw = yawOf(toTarget)
			end
			move = function()
				start(boss, index, now, position, volleyYaw, share)
			end
		end
		if not move then continue end
		table.insert(options, move)
		table.insert(weights, weightOf(boss, index, now) * weightScale)
	end
	if #options > 0 then
		draw(options, weights)
		return
	end

	-- Nothing to do but walk: a way far off its face is stepped round onto first.
	local way = EnemyMovementService.TakeWay(boss.Entity)
	if not way or now - boss.TurnedAt < Tune.TURN_REST then return end
	if math.abs(shortWay(yaw, way)) < math.rad(Tune.TURN_FROM) then return end
	beginSpotTurn(boss, now, position, yaw, way)
end

-- ============================== Lifecycle ==============================

local function adopt(entity: any, data: TData.TEnemy, position: vector, ambush: crystalRex.TAmbushOptions?): TBoss?
	local kit = data.Boss
	if not kit then return nil end
	local now = TimeCore.EnemyClock
	local boss: TBoss = {
		Entity = entity,
		InstanceId = EnemyWorld:get(entity, Components.InstanceId) :: number,
		Data = data,
		Kit = kit,
		Steps = {},
		IsBusy = false,
		BusyUntil = 0,
		ReadyAt = {},
		ReachedAt = now,
		StrandedSince = nil,
		MovedFrom = position,
		MovedAt = now,
		Summoned = 0,
		UsedAt = {},
		LastIndex = 0,
		Guards = {},
		GuardTotal = 0,
		ShieldEndsAt = 0,
		IsRaising = false,
		HeldUntil = 0,
		StopAt = -1,
		Run = nil,
		Turn = nil,
		TurnedAt = -math.huge,
		Burrow = nil,
		Leap = nil,
		Brood = nil,
		Spray = nil,
		-- Adopted on the first frame the match runs after its intro.
		NextThinkAt = now + kit.OpeningSeconds,
		Forced = nil,
		WalkSpeed = EnemyWorld:get(entity, Components.MovementSpeed) or data.BaseMovementSpeed,
		Stride = 1,
		SlowUntil = 0,
		WiseUntil = {},
		Bait = nil,
		Crushing = nil,
		Young = {},
		Rushing = {},
		Patches = {},
		IsDarting = false,
		SkitterUntil = 0,
		SkitterPace = 1,
		SkitterSide = if math.random() < 0.5 then 1 else -1,
		WalkWritten = 0,
		Execution = nil,
		Queue = {},
		Executed = {},
		Rex = crystalRex.New(entity, kit, ambush),
		Queen = redQueen.New(kit),
		Giant = coreGiant.New(entity, kit, position),
		IsLetGo = false,
	}
	bosses[entity] = boss
	return boss
end

-- Off whatever it is doing at once: its run, its turn, its warnings and what it had yet to land. A body it is finishing
-- keeps its scene's steps.
local function cancel(boss: TBoss)
	local steps = boss.Steps
	for i = #steps, 1, -1 do
		if not steps[i].IsScene then table.remove(steps, i) end
	end
	boss.Run = nil
	boss.Turn = nil
	boss.Crushing = nil
	boss.Spray = nil
	EnemyAttacksService.Clear(boss.Entity)
	-- A glob still in the air comes to nothing with its warning, and leaves no web.
	local now = TimeCore.EnemyClock
	for i = #boss.Patches, 1, -1 do
		if boss.Patches[i].From > now then table.remove(boss.Patches, i) end
	end
end

-- Whatever it is doing ends here, on every client too: a move called off in the middle, its clip blended into the next.
local function breakOff(boss: TBoss, now: number, position: vector, yaw: number)
	-- (Still in its Steps when it is between moves: a lead that has yet to land.)
	if not boss.IsBusy and #boss.Steps == 0 then return end
	cancel(boss)
	EnemyWorld:set(boss.Entity, Components.Velocity, vector.zero)
	fireMove(boss, EBossMoves.BreakOff, boss.LastIndex, position, position, yaw)
	setFree(boss)
	boss.BusyUntil = now
end

local lent = {
	FireMove = fireMove,
	TellMove = function(
		player: Player,
		boss: TBoss,
		move: number,
		index: number,
		from: vector,
		to: vector,
		value: number,
		tempo: number
	)
		ServerNetworkBosses.Move.Fire(player, boss.InstanceId, move, index, from :: any, to :: any, value, tempo)
	end,
	Schedule = schedule,
	SetBusy = setBusy,
	Place = place,
	Cancel = cancel,
	SetStride = function(boss: TBoss, stride: number)
		boss.WalkSpeed *= stride / boss.Stride
		boss.Stride = stride
		setPace(boss, if TimeCore.EnemyClock < boss.SlowUntil then Tune.SLOW_PACE else 1)
	end,
	TraceBody = traceBody,
	TraceLine = traceLine,
	FloorAt = floorAt,
	RunOf = runOf,
	AheadOf = EnemyMovementService.AheadOf,
	StartSlam = startSlam,
	MinionOf = minionOf,
	SummonScale = summonScale,
	SendShield = sendShield,
	SendBareShield = sendBareShield,
	IsHeld = function(characterEntity: any): boolean
		return TimeCore.EnemyClock < (webbedUntil[characterEntity] or 0)
	end,
}
crystalRex.Bind(lent)
coreGiant.Bind(lent)
redQueen.Bind(lent)

-- Brings the Crystal T-Rex up out of the floor in the middle of a wave for one of his attacks, made over and over until
-- its piece of armor cracks or his time is up; then he goes back under and is gone (crystalRex). He is no round's boss
-- (Tags.Ambush): no bar, nothing held for him, no kill. The body, or nil with no room for one.
function BossService.BeginAmbush(options: crystalRex.TAmbushOptions): any
	local data = ENEMIES[EEnemiesIds.CrystalTRex]
	local healthScale = options.MaxHealth / data.BaseMaxHealth
	local instanceId, entity = EnemiesService.Spawn(data.Id, options.At, healthScale, options.DamageScale)
	if not instanceId or not entity then return nil end
	EnemyWorld:add(entity, Tags.Ambush)
	EnemyWorld:set(entity, Components.CurrentHealth, math.clamp(options.Health, 1, options.MaxHealth))
	EnemiesService.SetState(entity, options.State)
	EnemiesService.ShowBodyToEveryone(instanceId)
	local boss = adopt(entity, data, options.At, options)
	if boss then crystalRex.ComeUp(boss) end
	return entity
end

-- Sends an ambushing boss back under now, OnEnded told as ever.
function BossService.EndAmbush(entity: any)
	local boss = bosses[entity]
	if boss then crystalRex.EndAmbush(boss) end
end

-- Everybody it holds let go and whatever it was doing called off, for the scene of its ending: it stays in the world until
-- it is removed, and nothing here moves it any more.
function BossService.LetGo(entity: any)
	local boss = bosses[entity]
	if not boss or boss.IsLetGo then return end
	boss.IsLetGo = true
	-- The waiting first, so none is made its next as the one it has goes.
	while boss.Queue[1] do
		endExecution(boss, boss.Queue[1], true)
	end
	if boss.Execution then endExecution(boss, boss.Execution, true) end
	cancel(boss)
	table.clear(boss.Steps)
	boss.Burrow = nil
	boss.Leap = nil
	redQueen.LetGo(boss)
	if boss.Giant then coreGiant.Clear(boss, boss.Giant) end
	setBusy(boss, math.max(boss.LastIndex, 1), math.huge)
	EnemyWorld:set(entity, Components.Velocity, vector.zero)
end

local function updateShield(boss: TBoss, now: number)
	if next(boss.Guards) == nil then return end
	local isChanged = false
	for guard in boss.Guards do
		if EnemyWorld:contains(guard) then continue end
		boss.Guards[guard] = nil
		isChanged = true
	end

	if next(boss.Guards) == nil or now >= boss.ShieldEndsAt then
		dropShield(boss)
	elseif isChanged then
		sendShield(boss)
	end
end

-- Its roar or brood (what its HealthLines call), nil for a boss with none.
local function goalChangerOf(boss: TBoss): TData.TEnemyAttack?
	for _, attack in boss.Data.Attacks do
		if attack.HealthLines then return attack end
	end

	return nil
end

-- No blow takes it past a phase it has not begun (Components.HealthStop, which EnemiesService reads): the next line of its
-- roar or brood, a hair under it so the line counts as crossed, or its armor's (crystalRex.StopShare).
local function updateStop(boss: TBoss, maxHealth: number)
	local rex = boss.Rex
	local begun, line = boss.Summoned, nil
	if rex then
		begun, line = crystalRex.StopShare(rex)
	else
		local attack = goalChangerOf(boss)
		local lines = if attack then attack.HealthLines else nil
		line = if lines then lines[begun + 1] else nil
		-- Until its shield is up it goes on taking blows, but not the whole quarter: the next move would be owed before
		-- this one began, and the last quarter's would be killed before anybody saw it.
		if lines and boss.IsRaising and begun > 0 then
			line = lines[begun] - (lines[begun] - (line or 0)) * Tune.RAISING_SHARE
			begun -= 0.5
		elseif lines and line and boss.Spray and boss.Spray.IsLineOwed then
			-- The same while it comes down out of its spray for it.
			line -= (line - (lines[begun + 2] or 0)) * Tune.RAISING_SHARE
			begun += 0.5
		end
	end
	if begun == boss.StopAt then return end
	boss.StopAt = begun
	if line then
		EnemyWorld:set(boss.Entity, Components.HealthStop, line * maxHealth * Tune.STOP_SHARE)
	else
		EnemyWorld:remove(boss.Entity, Components.HealthStop)
	end
end

-- Down to a line of its shield (goalChangerOf): the move that raises it begins there and then, whatever it was in the
-- middle of, and the shield comes up in that move, never before it. What is not cut short is waited for: a body in its
-- jaws or waiting for it, the air, a dive, and coming down or lying dazed (HeldUntil). A run skids to its stop first,
-- and up on its hind legs in a spray it falls back onto its front ones first (endSpray).
-- True when it began one.
local function stepLine(boss: TBoss, now: number, position: vector, yaw: number, share: number): boolean
	if boss.IsRaising or boss.Brood or boss.Leap or boss.Burrow or next(boss.Guards) ~= nil then return false end
	local queen = boss.Queen
	if queen and queen.Show then return false end
	local execution = boss.Execution
	if execution and execution.Phase ~= "View" then return false end
	local attack = goalChangerOf(boss)
	if not attack or linesPassed(attack, share) <= boss.Summoned then return false end
	if queen and redQueen.Wake(boss, queen, now, position) then return false end
	if now < boss.HeldUntil then return false end
	local run = boss.Run
	if run and run.Phase ~= "Turn" then
		run.ChainsLeft = 0
		if run.Phase == "Run" then beginSkid(boss, run, now, position) end
		return false
	end
	local spray = boss.Spray
	if spray then
		local clipAt = (now - spray.StartedAt) / spray.Tempo
		if clipAt >= BossesCore.STORM_REARS and clipAt < BossesCore.STORM_DOWN then
			spray.IsLineOwed = true
			if clipAt < BossesCore.STORM_OVER then endSpray(boss, spray, now, position) end
			return false
		end
	end

	local index = table.find(boss.Data.Attacks, attack) :: number
	breakOff(boss, now, position, yaw)
	start(boss, index, now, position, yaw, share)
	return true
end

-- Its next dart or hold (TEnemySkitter): a dart goes straight for a target far off, on another level, or a decoy,
-- round one within Range (now and then closing in instead), and away from one nearer than Near.
local function nextSkitter(boss: TBoss, skitter: TData.TEnemySkitter, now: number, position: vector)
	boss.IsDarting = not boss.IsDarting
	local seconds = if boss.IsDarting then skitter.DartSeconds else skitter.HoldSeconds
	boss.SkitterUntil = now + seconds[1] + math.random() * (seconds[2] - seconds[1])
	boss.SkitterPace = if boss.IsDarting then skitter.Dart else skitter.Hold
	-- A hold keeps the way of the dart it ends, crawling on.
	if not boss.IsDarting then return end

	local feet, _, _, distance = nearestTarget(position)
	local isRound = feet ~= nil
		and not boss.Bait
		and distance <= skitter.Range
		and math.abs(feet.y - position.y) <= ArenaCore.MAX_STEP + 1
	if not isRound then
		EnemyMovementService.SetVeer(boss.Entity, 0)
		return
	end

	if math.random() < Tune.SKITTER_SWITCH then boss.SkitterSide = -boss.SkitterSide end
	local degrees = if distance < skitter.Near
		then skitter.BackOff
		elseif math.random() < Tune.SKITTER_LUNGE then skitter.Lunge
		else skitter.Circle
	EnemyMovementService.SetVeer(boss.Entity, boss.SkitterSide * math.rad(degrees))
end

-- The speed it walks at now, for a boss whose walk is more than one pace: in a dart or a hold (TEnemySkitter), faster
-- as its health goes (LateWalkScale), slowed by foam. Written when it changes.
local function stepWalk(boss: TBoss, now: number, position: vector, share: number)
	local kit = boss.Kit
	local skitter = kit.Skitter
	if skitter and now >= boss.SkitterUntil then nextSkitter(boss, skitter, now, position) end
	local pace = lateScale(kit.LateWalkScale, share) * (if now < boss.SlowUntil then Tune.SLOW_PACE else 1)
	local speed = boss.WalkSpeed * pace * (if skitter then boss.SkitterPace else 1)
	if speed == boss.WalkWritten then return end
	boss.WalkWritten = speed
	EnemyWorld:set(boss.Entity, Components.MovementSpeed, speed)
end

local function runSteps(boss: TBoss, now: number)
	local steps = boss.Steps
	while steps[1] and steps[1].At <= now do
		local step = table.remove(steps, 1) :: TStep
		step.Run()
	end
end

-- Somebody shown a boss late sees the crystals it has left standing, or the swing it is on.
EnemiesService.OnShownLate:Connect(function(player: Player, entity: any)
	local boss = bosses[entity]
	if boss and boss.Rex then crystalRex.ShowStanding(boss, boss.Rex, player) end
	if boss and boss.Queen then redQueen.ShowStanding(boss, boss.Queen, player) end
	if boss and boss.Giant then coreGiant.Tell(boss, boss.Giant, player, TimeCore.EnemyClock) end
end)

-- A player an enemy's blow killed while a boss is up is that boss's to finish, its own kill or not, once per player
-- per arrival: when it has the scene (TEnemyExecution), is not behind its shield, up its line or under the floor,
-- and there is floor for it to stand on before the body. Killed while it finishes somebody else, the body crawls and
-- waits its turn (TBoss.Queue). Told to every client before the health that downs the body, so it is never burst.
CharacterService.OnCharacterDied:Connect(function(characterEntity: any, player: Player?, source: any)
	if not player or not source or next(bosses) == nil or newcomers.HasChance() then return end
	local rootPart = World:get(characterEntity, Components.HumanoidRootPart)
	local humanoid = World:get(characterEntity, Components.Humanoid)
	local nav = ArenaCore.Nav
	if not rootPart or not humanoid or not nav then return end

	-- Its floor: the body may have been killed in the air.
	local feet = getCharacterFeet(rootPart, humanoid, 0)
	local node = ArenaCore.NodeAt(nav, feet.x, feet.y + 0.75, feet.z, ArenaCore.MAX_STEP)
	local floorY = if node ~= NO_NODE then ArenaCore.NodeHeight(nav, node) else -math.huge
	if feet.y - floorY > Tune.EXECUTION_DROP then return end
	local body = vector.create(feet.x, floorY, feet.z)
	local boss = executioner(player, source, body)
	local kit = if boss then boss.Kit.Execution else nil
	local position = if boss then EnemyWorld:get(boss.Entity, Components.Position) else nil
	if not boss or not kit or not position then return end
	local shots = BossesCore.EXECUTION_SHOTS[boss.Data.AnimationSet]
	local bossYaw = EnemyWorld:get(boss.Entity, Components.Yaw) or 0
	local layout = layOut(kit, shots, position, bossYaw, body, source == boss.Entity)
	if not layout then return end

	-- Thrown clear, its crawl's clock starts so that it is down (CRAWL.FALL) as its skid ends and it has lain dazed.
	local crawl = BossesCore.CRAWL
	local lain, yaw = layout.Lain, layout.Yaw
	local now = TimeCore.EnemyClock
	local delay = 0
	if layout.IsThrown then
		local thrown = vector.magnitude(vector.create(lain.x - body.x, 0, lain.z - body.z))
		delay = BossesCore.ThrowSeconds(thrown) + crawl.SKID_SECONDS + crawl.DAZE - crawl.FALL
	end
	local execution: TExecution = {
		Player = player,
		Kit = kit,
		Stand = layout.Stand,
		Yaw = yaw,
		Phase = "Wait",
		ClaimedAt = now,
		Lain = lain,
		CrawlYaw = yaw,
		CrawlAt = now + delay,
		CrawlRoom = layout.Room,
		WebAt = math.huge,
		HitAt = math.huge,
		Caught = lain,
		StartAt = math.huge,
		SetOffAt = math.huge,
		IsStalking = false,
		StartedAt = 0,
		HasPounced = false,
		Pace = nil,
		IsLocked = false,
		IsEscape = false,
		ReviveAfter = false,
		IsQueued = boss.Execution ~= nil,
	}
	if boss.Execution then
		table.insert(boss.Queue, execution)
	else
		boss.Execution = execution
	end
	CharacterService.Claim(player, function()
		reviveExecuted(boss, execution)
	end)
	sendExecution(boss, execution, EExecutionStages.Claim, layout.Stand, yaw)
	local ends = lain + vector.create(math.sin(yaw), 0, math.cos(yaw)) * layout.Room
	sendExecution(boss, execution, EExecutionStages.Crawl, ends, delay)
end)

-- Gone (killed, cleared): the body it was finishing is dropped, its guards crumble and its shield's marks go with it,
-- and its young are let go.
EnemiesService.OnEnemyRemoving:Connect(function(entity)
	local boss = bosses[entity]
	if not boss then return end
	-- The waiting first, so none is made its next as the one it has goes.
	while boss.Queue[1] do
		endExecution(boss, boss.Queue[1], true)
	end
	if boss.Execution then endExecution(boss, boss.Execution, true) end
	if not boss.IsLetGo then redQueen.LetGo(boss) end
	if not boss.IsLetGo and boss.Giant then coreGiant.Clear(boss, boss.Giant) end
	bosses[entity] = nil
	local guards = boss.Guards
	boss.Guards = {}
	if next(guards) == nil and next(boss.Rushing) == nil then return end
	-- Deferred: this runs inside the boss's own removal.
	task.defer(function()
		-- Its young outlive it: the ones rushing somebody go back to their own pace.
		for young in boss.Rushing do
			calm(boss, young)
		end
		if next(guards) == nil then return end
		for guard in guards do
			if EnemyWorld:contains(guard) then EnemiesService.Kill(nil, guard, 0) end
		end
		ServerNetworkBosses.Shield.FireAll(boss.InstanceId, {}, boss.GuardTotal)
	end)
end)

RunService.Heartbeat:Connect(function(dt: number)
	if TimeCore.IsPaused then return end
	local enemyDt = TimeCore.GetEnemyDeltaTime(dt)
	if enemyDt <= 0 then return end
	local now = TimeCore.EnemyClock

	for entity, position, yaw, health, maxHealth, data in BossQuery do
		local boss = bosses[entity] or adopt(entity, data, position)
		if not boss or boss.IsLetGo then continue end
		local rex = boss.Rex
		-- An ambush's health is its piece's: it fights as he does whole.
		local share = if maxHealth > 0 and not crystalRex.IsAmbush(rex) then health / maxHealth else 1
		runSteps(boss, now)
		if not EnemyWorld:contains(entity) then continue end
		local giant = boss.Giant
		if giant then
			coreGiant.Step(boss, giant, now, enemyDt, share)
			continue
		end
		if rex then crystalRex.Step(boss, rex, now, position, yaw, share) end
		local queen = boss.Queen
		local isCarried = queen ~= nil and redQueen.Step(boss, queen, now, position, yaw)
		updateStop(boss, maxHealth)
		local brood = boss.Brood
		if brood then
			stepBrood(boss, brood, now, share)
		elseif not redQueen.IsShowing(queen) then
			updateShield(boss, now)
		end
		stepSlow(boss, now)
		if isCarried or stepLine(boss, now, position, yaw, share) then continue end

		local spray = boss.Spray
		if spray then stepSpray(boss, spray, now, position) end

		local leap = boss.Leap
		if leap then
			stepLeap(boss, leap, now)
			continue
		end

		local run = boss.Run
		if run then
			stepRun(boss, run, now, enemyDt, EnemyWorld:get(entity, Components.Position) :: vector, share)
			continue
		end
		local burrow = boss.Burrow
		if burrow then
			stepBurrow(boss, burrow, now, enemyDt)
			continue
		end
		local turning = boss.Turn
		if turning then
			stepSpotTurn(boss, turning, now, EnemyWorld:get(entity, Components.Position) :: vector)
			continue
		end

		if boss.IsBusy and now >= boss.BusyUntil then setFree(boss) end
		local execution = boss.Execution
		-- Past its scene (View) it fights on: only the player it finished is still held.
		if execution and execution.Phase ~= "View" then
			if execution.StartAt == math.huge and not boss.IsBusy and not clockExecution(boss, execution, now) then
				endExecution(boss, execution, true)
				continue
			end
			-- With somebody else standing it fights on until it is time to set off for the body.
			local isFighting = execution.Phase == "Wait" and now < execution.SetOffAt and nearestTarget(position) ~= nil
			if not isFighting then
				stepExecution(boss, execution, now, enemyDt, position, yaw, share)
				continue
			end
		end
		if boss.Kit.Skitter or boss.Kit.LateWalkScale then stepWalk(boss, now, position, share) end
		local rest = Tune.REST * tempoOf(boss, share)
		if boss.IsBusy or now < boss.BusyUntil + rest or now < boss.NextThinkAt then continue end
		boss.NextThinkAt = now + Tune.THINK_SECONDS
		think(boss, now, position, yaw, share)
	end
end)

-- The player it was finishing left: the scene is off.
BossService.OnPlayerDisconnected = function(player: Player)
	for _, boss in bosses do
		for _, waiting in boss.Queue do
			if waiting.Player ~= player then continue end
			endExecution(boss, waiting, true)
			break
		end
		local execution = boss.Execution
		if execution and execution.Player == player then endExecution(boss, execution, true) end
		boss.Executed[player] = nil
	end
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(BossService)
