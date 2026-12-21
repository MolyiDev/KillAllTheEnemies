-- The tutorial run (PlanTutorial.md), on while `IsOn` (the console's `tutorial on`): a run told as one story, with no
-- waves. It opens on the intro in place of the pods' arrival: each body waits hidden in Bravo's ring, in god mode, while
-- its client plays the dig (the dead it raises close on Bravo there, and Bravo's guns drop them), then parked off the
-- map through the station, the fall and the landing (StationController), and the server does what is real in it (the
-- dead raised round the landing, the ring the hit kills, paid to the commander, the body sat in the pod and stood out of
-- it). Then the story (section 3), on the server's clock, every beat ended by a timer if the player does not end it:
-- the Decoy out of the pod's door, a few of the dead at the gun the commander landed with, the Double Barrel (the one buy
-- taught) bought with their Gold and a bigger wave to try it on, the caller's scan
-- finding Bravo shut in crystal, the stand with the minigun while the Cannon charges, the T-Rex out of the floor
-- before them in slow motion, the Cannon, the shard out of his armor into their hand, one pod home, the escape. No upgrade pod, no event.
-- Its kills pay run Gold alone: nothing of it is kept but the tutorial being done (unsavedRun, on while `IsOn`).
-- The client draws it (TutorialController), told each step (TutorialCore.ESteps). The commander cannot die: a blow
-- leaves them 1 health at the least.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local AOIService = require(script.Parent.AOIService)
local BossIntroService = require(script.Parent.BossIntroService)
local BossService = require(script.Parent.BossService)
local CharacterService = require(script.Parent.CharacterService)
local CutsceneService = require(script.Parent.CutsceneService)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local PodService = require(script.Parent.PodService)
local RoundService = require(script.Parent.RoundService)
local TimeService = require(script.Parent.TimeService)
local WeaponService = require(script.Parent.WeaponService)
local Shockwave = require(script.Parent.EventsService.Shockwave)
local UpgradePod = require(script.Parent.UpgradesService.Pod)
local Field = require(script.Field)
local Foot = require(ServerScriptService.Server.Utils.navFoot)
local mapRoom = require(ServerScriptService.Server.Utils.mapRoom)
local unsavedRun = require(ServerScriptService.Server.Utils.unsavedRun)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkCutscenes = Network.Server.Cutscenes
local ClientNetworkCutscenes = Network.Client.Cutscenes
local EBeats = TutorialCore.EBeats
local ESteps = TutorialCore.ESteps
local SCENES = TutorialCore.SCENES
local EnemyBodies = EnemyWorld:query(Components.Position):with(Tags.Enemy):cached()

local TutorialService = {}

-- Whether the next run's start plays the tutorial (SetOn).
TutorialService.IsOn = false
-- The tutorial's story is over (the escape played): the run ends and the squad goes home (MatchService).
TutorialService.OnFinished = Signal.new()

local Tune = table.freeze({
	-- Far off any map and under nothing: the body waits here while the station plays on its client.
	PARK = CFrame.new(0, 2600, 14000),
	-- The dead raised round the landing as the pod comes down: they climb out and close on where it will hit.
	RING = 30,
	RING_NEAR = 15,
	RING_FAR = 32,
	-- Every body this near the pod as it hits dies in its blast, paid to its rider.
	BLAST = 16,
	BLAST_DAMAGE = 1e6,
	-- A pod standing on the map crushes every body this far past its shell (a cell's diagonal: its walled floor's
	-- reach) as it comes to rest.
	CRUSH_PAST = 3,
	-- Game seconds from the door opening (the Open beat) to the landing's pod off the floor: the commander walks out and
	-- watches the doll, and it lifts off behind them.
	LANDING_LIFTS = 4,
	-- More climb out further off as it lands, and walk in on it with the ring's last: near enough to be at its hull as
	-- the landing cuts inside (StationController/Landing's CUT_INSIDE, 5.6 s after the hit).
	MORE = 34,
	MORE_NEAR = 20,
	MORE_FAR = 36,
	-- Of every 10 raised: how many of each.
	MIX = table.freeze({
		{ Id = EEnemiesIds.Basic, Share = 7 },
		{ Id = EEnemiesIds.Fast, Share = 2 },
		{ Id = EEnemiesIds.Heavy, Share = 1 },
	}),
	-- The intro is over by now, whatever its client says (a client that never sends a beat leaves nobody parked).
	INTRO_SECONDS = 190,
	-- The intro's dig: the dead climbing out round Bravo (this many, this near and far) and kept coming to the cut, this
	-- many up, a few more a step; Bravo's guns dropping the nearest within reach of their middle one at a time, this
	-- often (game seconds: all of them at once emptied the dig before the T-Rex came up); as the T-Rex bursts out of
	-- his heap, every one this near it is thrown down.
	DIG_RISE = 30,
	DIG_NEAR = 18,
	DIG_FAR = 48,
	DIG_KEEP = 24,
	DIG_KEEP_BATCH = 2,
	DIG_KEEP_EVERY = 0.4,
	DIG_REACH = 14,
	DIG_EVERY = 0.3,
	-- None reaches the four: one this near drops at once.
	DIG_CLOSE = 6.5,
	-- The first hand comes up at TutorialCore.DigHand, or this many studs on toward Bravo where that is walled.
	DIG_HAND_STEPS = table.freeze({ 0, 2, 4, 6, 8 }),
	-- The dead climb out this far off a crystal's foot, on a side of it within this of facing Bravo (radians).
	DIG_OFF_FOOT = NumberRange.new(3, 6),
	DIG_BESIDE = math.rad(75),
	-- Each one comes up on the next bearing round Bravo (the golden angle on from the last, so every side fills, the
	-- user's, 2026-12-20: "it should feel full in all directions"), by the field's crystal nearest it within DIG_SECTOR
	-- either side, or on the open floor there with none.
	DIG_STEP = math.pi * (3 - math.sqrt(5)),
	DIG_SECTOR = math.rad(40),
	-- Each one is woken by a shard out of its crystal (TutorialShard), climbing out only as it lands: it flies this
	-- long and this much more a stud it crosses, at most this long; a crowd's shards leave their crystals over this many
	-- seconds (a rain of them, thickest at its start), and the few that keep the dig full within this of each other.
	DIG_SHARD_SECONDS = 0.42,
	DIG_SHARD_PER_STUD = 0.018,
	DIG_SHARD_MOST = 0.85,
	DIG_SHARD_SPREAD = 1.1,
	DIG_SHARD_KEEP_SPREAD = 0.3,
	DIG_REX = 26,
	-- His crack at Bravo throws down every body over a lane this wide either side of it as it passes, and as he
	-- bursts up at its end every one this near him.
	DIG_REX_WIDE = 7,
	DIG_REX_UP = 10,
	-- The Decoy is thrown out of the pod's door (TutorialCore.DECOY_AT) and set off as its life ends (its flight, then
	-- TutorialCore.DECOY_LIFE: the commander has had their body back a moment by then), taking every monster on the
	-- dig with it.
	DECOY_FLIGHT = 0.5,
	DECOY_EARLY = 0.1,
	-- The crowd kept up round the commander through each beat: this many alive, raised between NEAR and FAR studs off,
	-- at most this many a step, a step this often (game seconds).
	KEEP = table.freeze({
		Out = 0,
		Wave = 0,
		Upgrade = 0,
		More = 0,
		Stretch = 0,
		Scan = 0,
		-- Nothing comes but out of a crystal (the user's, 2026-12-20: bodies after the scan that came from none).
		Alive = 0,
		-- Poured out of the crystals instead (POUR).
		Stand = 0,
		Rex = 0,
		RexUp = 0,
		Charge = 0,
		Cannon = 0,
		-- The beam's blast clears the field (rexDown) and nothing is kept after it: the dead only stir out of the
		-- crystals far off as the pod comes (STIR), never a fight (the user's, 2026-12-20).
		Down = 0,
		Shard = 0,
		OnePod = 0,
	}),
	KEEP_NEAR = 24,
	KEEP_FAR = 44,
	KEEP_BATCH = 3,
	KEEP_EVERY = 0.35,
	-- The stand's dead pour out of the crystals nearest the commander, wherever they stand (the user's, 2026-12-20: never
	-- by Bravo's in the middle), one crystal after another so they come from every side and surround them as a run's
	-- crowd does: Total bodies over the stand, a crystal's charge (TutorialCore.POUR_CHARGE) starting First into it and
	-- every Every after, each pouring its share over Seconds (the first to the last pour), the last ones the biggest
	-- (Ramp: the last pour's share is 1 + Ramp times the first's), all of it out by the stand's end. A crystal is one
	-- of the Choices nearest the commander at least Near off them (any nearest with none within Far), never one of the
	-- Rest poured last, on the bearing nearest the golden angle on from the last pour's (DIG_STEP). Its dead climb out
	-- Out off its foot on its side toward the commander, give or take Beside (radians); a pour that has not placed its
	-- last GiveUp after its end drops the rest. Health: every one's times its own, the minigun's at its top level (66 a
	-- bullet) taking a short burst a body: a Basic three bullets, a Fast two, a Heavy thirteen (0.65 s), and the
	-- pierce through the press; at 30 to 40 hits a second a third to a half of them are still up round the commander as
	-- the stand ends (the user's, 2026-12-20: at 0.3 one bullet pulverized a whole line and nothing pressed them).
	POUR = table.freeze({
		Total = 240,
		First = 0.6,
		Every = 1.1,
		Seconds = table.freeze({ 1.3, 2.6 }),
		Ramp = 1.8,
		Choices = 7,
		Near = 16,
		Far = 90,
		Rest = 4,
		Out = NumberRange.new(2.5, 6.5),
		Beside = math.rad(80),
		GiveUp = 1.5,
		Health = 5,
	}),
	-- The beats (game seconds): the first wave this long after the Decoy's pop; a breath after the first wave
	-- before the scan (the user's, 2026-12-19: the wave cleared, it scans); the scan's ray lands TutorialCore.SCAN_LANDS
	-- into it and its shockwave throws the dead round it, the knock this long into it (wherever the commander stands:
	-- the user's, 2026-12-20, nobody has to walk to Bravo); the stand (TutorialCore.STAND).
	OUT = 1.8,
	-- With no Decoy thrown (the intro cut short), the first wave comes this long after the walk out.
	OUT_MOST = 12,
	-- The Double Barrel, the one buy taught (the commander lands armed: the user's, 2026-12-20): its Gold made up if the
	-- kills left them short, bought for them if not bought by then.
	BUY_MOST = 24,
	-- The waves (TutorialCore.WAVE, then MORE) come out of the crystals nearest the commander as the stand's do (the
	-- user's, 2026-12-20: "the waves enemies should also come out of the crystals"), smaller: this many crystals a wave
	-- (by its phase), a crystal's charge (TutorialCore.POUR_CHARGE) starting First into it and every Every after, each
	-- pouring its share over Seconds; picked and climbing out as the stand's are (pickPour, POUR's Out and Beside), at
	-- their full health.
	WAVE_POUR = table.freeze({ Wave = 1, More = 2, First = 0.3, Every = 1.2, Seconds = 1.5 }),
	-- The show never waits: what is left of the wave falls this long in, paid to them.
	WAVE_MOST = 60,
	STRETCH = 1.4,
	SCAN = 8.7,
	-- Where the scan's ray lands: this far out ahead of the commander's body (where they look, so it is seen coming),
	-- tried this many steps of this angle either way round, on floor within SCAN_RISE of theirs and clear of every
	-- crystal's foot by SCAN_CLEAR; at their feet with none.
	SCAN_OUT = 16,
	SCAN_TRIES = 6,
	SCAN_TURN = math.rad(30),
	SCAN_RISE = 3,
	SCAN_CLEAR = 4,
	ALIVE = 7,
	-- As each of the commander's moments starts, the dead round them take a step back (PlanTutorial.md section 3:
	-- "the monsters round them taking one step back"), so the moment has room; and when, into each phase.
	SHOVE = table.freeze({
		Reach = 15,
		Past = 5,
		Step = 4,
		Tries = 3,
		Up = 9,
		Seconds = 0.45,
		Daze = 0.15,
		DazeSeconds = 4.5,
	}),
	-- The T-Rex's (RexUp): before the slow motion, under which a shove would crawl.
	SHOVE_AT = table.freeze({ Alive = 0, RexUp = 0, OnePod = 1.9 }),
	-- The scan's shockwave: the dead round where its ray lands thrown flat and out.
	SCAN_THROW = table.freeze({
		Reach = 42,
		Past = 12,
		Step = 4,
		Tries = 4,
		Up = 36,
		Seconds = 0.6,
		Daze = 0.3,
		DazeSeconds = 3,
	}),
	-- The T-Rex: stood at this share of a boss's health (it never comes down to it: unhurtable until the beam). Once
	-- his intro is over he goes under the floor and bursts out of it REX_STOP from the commander, facing them, his
	-- snout over them (the user's, 2026-12-20, twice: "really close, like the mockup"; the films' T-Rex is 1.8 times
	-- this one's size, so the same frame needs him that much nearer. His charge, forced, ran wide or stopped at the
	-- pit's edge 40 studs off: BossService.DiveTo puts him where the scene is laid out). The slow motion takes him
	-- SLOW_AFTER into that burst; with no dive to be had by SLOW_MOST, it starts wherever he is.
	REX_HEALTH = 1,
	REX_STOP = 27,
	-- Where he comes up is looked for round the commander from where they look, this many steps of this angle either
	-- way: at least REX_AWAY from where he went down (looked for from his own side, a spot REX_STOP out on it was where
	-- he stood, and he came up where he dove: the user's, 2026-12-20), on floor open REX_ROOM round (never a crystal
	-- or a wall under his body), or 2 round with none.
	REX_TRIES = 11,
	REX_TURN = math.rad(15),
	REX_AWAY = 18,
	REX_ROOM = 7,
	-- As the slow motion starts, every body this near the commander, or this near the line from the T-Rex to them, is
	-- down.
	CLEAR_ROUND = 30,
	CLEAR_LANE = 10,
	SLOW_AFTER = 0.5,
	SLOW_MOST = 18,
	-- The monsters' clock under the slow motion's while the prompt waits (he hangs in his burst, never stopped), and
	-- from the call (he is up and over them as the beam lands).
	CRAWL = 0.1,
	CRAWL_CALLED = 1,
	SLOW_IN = 0.35,
	SLOW_HOLD = 90,
	-- The Cannon is called for them this long (real seconds) into the charge, if their client never said: past the
	-- client's own call for them (its prompt's ladder, then the thumb on the button in its scene, which is when it says).
	CANNON_MOST = 20,
	-- After the beam lands (its TargetSeconds of game time from the call), the T-Rex falls.
	BEAM_LANDS = 0.04,
	-- One pod: asked for this long after the shard is taken (once GOOBER's "It broke!" is said); it lands POD_OUTS off
	-- the commander TutorialCore.ONE_POD_WAIT after, a run's worth away (the first, its door's foot about 1.2 s at their
	-- own run; further out only where his remains or the crystals leave no room nearer: podFrame), on floor clear of
	-- the crystals for its dome and on a lane they can run straight (sampled every POD_LANE_STEP studs, POD_LANE wide);
	-- the escape plays for whoever's run never reaches its door this long after it lands.
	ONE_POD_AFTER = 3.4,
	POD_OUTS = table.freeze({ 34, 46, 58 }),
	POD_LANE = 1.5,
	POD_LANE_STEP = 2.5,
	RUN_MOST = 7,
	-- As the shard is taken the dead stir again far off (the user's, 2026-12-20: after the Cannon no fight, the way
	-- out): Crystals of the field's, each Near to Far from the commander and spread round them, shine one after another
	-- First into the Shard phase and Every after (TutorialCore.POUR_CHARGE each), each letting Count go over Seconds,
	-- climbing out on its side toward them; they reach the pod's dome as the door shuts.
	STIR = table.freeze({ Crystals = 3, First = 1, Every = 1.5, Count = 3, Seconds = 0.8, Near = 45, Far = 90 }),
})

-- One crystal's pour in the stand: when it starts shining (game clock), how long it pours after its charge and how many
-- climb out of it; the crystal (its index in the field) picked as it starts, and how many are out.
type TPour = {
	StartAt: number,
	Seconds: number,
	Count: number,
	Crystal: number?,
	Raised: number,
}

type TStory = {
	Player: Player,
	Phase: string,
	-- The game clock and os.clock() as the phase began.
	Since: number,
	SinceReal: number,
	Field: Field.TField,
	Raised: { any },
	KeepAt: number,
	Flung: { Shockwave.TFlung },
	-- The last throw: how it throws and when (game clock), carried by the frame step.
	Throw: Shockwave.TThrow,
	ThrowAt: number,
	HasThrown: boolean,
	-- Where the scan's ray lands (scanSpot), told to the client as the scan starts.
	ScanAt: vector?,
	-- The commander's moments shoved for (each moment's room cleared once).
	Shoved: { [string]: boolean },
	Rex: any?,
	-- The T-Rex's way to the commander (Wait: to be sent under; Sink; Under; Up: out of the floor before them), and
	-- the game clock the slow motion takes him at once he is up.
	RexStage: string,
	SlowAt: number,
	CastAt: number,
	-- His feet where the beam killed him (rexDown): his remains lie there for the rest of the story (the client lays
	-- the fossil heap there, TutorialController's layRemains).
	RexFell: vector?,
	-- The game clock the landing's door opened on (the pod's floor is freed LANDING_LIFTS after).
	OpenedAt: number,
	PodFrame: CFrame?,
	PodLandsAt: number,
	-- The ladder's step before the Double Barrel's buy; the wave's bodies raised, its shards still in the air (their
	-- bodies on their way) and how many of it are dead.
	BuyFrom: number,
	Wave: { any },
	WaveRaised: number,
	WaveFlying: number,
	WaveDead: number,
	-- `tutorial scene <n>`'s scene it was started at (0 from the start): at CANNON the Cannon is called as its prompt is up.
	JumpTo: number,
	-- The stand's pours (planPours), each crystal's in turn; the bearing from the commander of the last one picked, and
	-- the crystals picked last (newest first).
	Pours: { TPour },
	PourBearing: number?,
	Poured: { number },
	-- The dead stirring far off as the one pod comes (planStir), each crystal's in turn.
	Stirs: { TPour },
}

-- Who is playing the intro, and the last beat each has reached.
local beats: { [Player]: number } = {}
local landing: CFrame? = nil
local ring: { any } = {}
local hasRing = false
local hasHit = false
local endThread: thread? = nil
-- Whom the intro made unhurtable, for its end to give back.
local madeGod: { [Player]: boolean } = {}
-- Whose intro is on its dig (shots 1 and 2), when Bravo's guns next drop one and when more next climb out (game clock).
local digFor: Player? = nil
local digKillAt = 0
local digKeepAt = 0
-- The bearing round Bravo the last of the dig's dead came up on (Tune.DIG_STEP).
local digBearing = 0
-- The T-Rex's crack under the sand at Bravo while it runs (DigCharge): the game clock it set out, its way
-- (TutorialCore.DigCrack) and how long it is across the floor.
local digCrack: { At: number, Points: { vector }, Length: number }? = nil
-- The dig's dead on their way, each a shard in the air out of its crystal's foot `From` into the sand at `At`: told to
-- its player as it leaves (Fly) and raised as it lands (Land), both game clock; told what was raised (nil: nothing could
-- climb out there) if it asked.
local digShards: {
	{
		Player: Player,
		Id: number,
		From: vector,
		At: vector,
		Fly: number,
		Land: number,
		IsFlown: boolean,
		Health: number?,
		OnRaised: ((entity: any?) -> ())?,
	}
} =
	{}
-- Who has thrown the Decoy out of their pod, the game clock it was thrown and where it landed; once set off, gone.
local thrown: { [Player]: { At: number, Feet: Vector3, IsOff: boolean } } = {}
local random = Random.new()
-- The story after the landing, nil while none is told.
local story: TStory? = nil
local field: Field.TField? = nil
-- The floor walled under each pod standing on the map (the landing's, the one pod's): the crowd walks round a pod,
-- never in through its shell.
local podFloors: { [string]: { number } } = {}
-- The one pod's dome (podDome): its key in `domes` and in podFloors.
local POD_DOME = "TutorialPodDome"
-- `tutorial scene <n>`: the scene the next tutorial starts at (Begin takes it), nil from the start.
local jumpTo: number? = nil

-- Starts the next run as the tutorial or as an ordinary one: the tutorial is always played as the Human, whose
-- Decoy and Orbital Cannon it teaches. `scene` (`tutorial scene <n>`, StationController/Scenes' number): the tutorial
-- starts there.
function TutorialService.SetOn(isOn: boolean, scene: number?)
	TutorialService.IsOn = isOn
	unsavedRun.IsOn = isOn
	CutsceneService.IsSkippable = not isOn
	jumpTo = if isOn then scene else nil
	AbilityService.RunClass = if isOn then EClassesIds.Human else nil
end

-- Whether `player`'s intro is playing.
function TutorialService.IsPlaying(player: Player): boolean
	return beats[player] ~= nil
end

local function rootOf(player: Player): BasePart?
	local entity = getCharacterEntityFromPlayer(player)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end

local function feetOf(player: Player): vector?
	local root = rootOf(player)
	if not root then return nil end
	local at = root.Position - Vector3.yAxis * PodCore.ROOT_HEIGHT
	return vector.create(at.X, at.Y, at.Z)
end

local function flat(a: vector, b: vector): number
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

local function toVector3(at: vector): Vector3
	return Vector3.new(at.x, at.y, at.z)
end

local function toVector(at: Vector3): vector
	return vector.create(at.X, at.Y, at.Z)
end

-- Holds `player`'s root at `at`, still, or lets it go there.
local function hold(player: Player, at: CFrame, isHeld: boolean)
	local root = rootOf(player)
	if not root then return end
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = at
	root.Anchored = isHeld
end

local function pickMix(i: number): number
	local mixed = 0
	for _, part in Tune.MIX do
		mixed += part.Share
	end
	local pick = (i - 1) % mixed
	for _, part in Tune.MIX do
		if pick < part.Share then return part.Id end
		pick -= part.Share
	end
	return EEnemiesIds.Basic
end

-- One of the dead climbing out at (x, z) near `y` on open floor (never in a crystal), at `healthScale` of its health
-- (nil: all of it), or nil.
local function raiseAt(id: number, x: number, z: number, y: number, isShown: boolean, healthScale: number?): any?
	local floorY = ArenaCore.GetFloorY(x, z, y + 6)
	if not floorY then return nil end
	local at = vector.create(x, floorY, z)
	-- Never inside a pod or a crystal: a body there walks out through its shell.
	if not Foot.IsOpen(at, 1) then return nil end
	local instanceId, entity = EnemiesService.Spawn(id, at, healthScale)
	if not instanceId or not entity then return nil end
	-- Climbing out for everybody, wherever their camera was as it came up (a scene cuts to them after).
	if isShown then EnemiesService.ShowArrivalToEveryone(instanceId) end
	return entity
end

-- Where one of the dig's dead climbs out: just past the foot of the field's crystal (never Bravo's four) between `near`
-- and `far` studs from Bravo's middle whose bearing from them is nearest `bearing`, within DIG_SECTOR of it, on a side
-- of it facing them give or take DIG_BESIDE (the dead are woken by the crystals: the user's, 2026-12-20). Nil when no
-- crystal stands there; the crystal too.
local function besideCrystal(
	laid: Field.TField,
	near: number,
	far: number,
	bearing: number
): (number?, number?, Field.TCrystal?)
	local bravo = laid.Bravo
	local crystal, off = nil, Tune.DIG_SECTOR
	for i, each in laid.Crystals do
		if i <= 4 then continue end
		local away = flat(each.At, bravo)
		if away < near or away > far then continue end
		local turn = math.atan2(each.At.z - bravo.z, each.At.x - bravo.x) - bearing
		local apart = math.abs((turn + math.pi) % (2 * math.pi) - math.pi)
		if apart <= off then
			crystal, off = each, apart
		end
	end
	if not crystal then return nil, nil end
	local toward = math.atan2(bravo.z - crystal.At.z, bravo.x - crystal.At.x)
	local angle = toward + random:NextNumber(-Tune.DIG_BESIDE, Tune.DIG_BESIDE)
	local out = TutorialCore.CRYSTAL_FOOT * crystal.Size
		+ random:NextNumber(Tune.DIG_OFF_FOOT.Min, Tune.DIG_OFF_FOOT.Max)
	return crystal.At.x + math.cos(angle) * out, crystal.At.z + math.sin(angle) * out, crystal
end

-- Open floor at (x, z) near `y` for one of the dead to climb out on (never in a pod or a crystal, as raiseAt), or nil.
local function openAt(x: number, z: number, y: number): vector?
	local floorY = ArenaCore.GetFloorY(x, z, y + 6)
	if not floorY then return nil end
	local at = vector.create(x, floorY, z)
	return if Foot.IsOpen(at, 1) then at else nil
end

-- The field's crystal nearest `at` (never Bravo's four), or nil with none.
local function nearestCrystal(laid: Field.TField, at: vector): Field.TCrystal?
	local nearest, nearestAt = nil, math.huge
	for i, each in laid.Crystals do
		if i <= 4 then continue end
		local away = flat(each.At, at)
		if away < nearestAt then
			nearest, nearestAt = each, away
		end
	end
	return nearest
end

-- One of the dig's dead woken at `at` (open floor) by a shard out of `crystal` (nil: the nearest), leaving it `after`
-- seconds from now: told to `player` as it leaves, raised where it lands (stepShards) at `healthScale` of its health
-- (nil: all of it), `onRaised` told what was raised. Raised at once with no crystal.
local function shardDig(
	player: Player,
	laid: Field.TField,
	id: number,
	at: vector,
	crystal: Field.TCrystal?,
	after: number,
	healthScale: number?,
	onRaised: ((entity: any?) -> ())?
)
	local from = crystal or nearestCrystal(laid, at)
	if not from then
		local entity = raiseAt(id, at.x, at.z, at.y, true, healthScale)
		if onRaised then onRaised(entity) end
		return
	end
	local seconds = math.min(Tune.DIG_SHARD_SECONDS + flat(from.At, at) * Tune.DIG_SHARD_PER_STUD, Tune.DIG_SHARD_MOST)
	local fly = TimeCore.GameClock + after
	table.insert(digShards, {
		Player = player,
		Id = id,
		From = from.At,
		At = at,
		Fly = fly,
		Land = fly + seconds,
		IsFlown = false,
		Health = healthScale,
		OnRaised = onRaised,
	})
end

-- The dig's shards in the air: each told to its player as it leaves its crystal, its body raised as it lands.
local function stepShards(now: number)
	for i = #digShards, 1, -1 do
		local shard = digShards[i]
		if not shard.IsFlown and now >= shard.Fly and shard.Player.Parent then
			shard.IsFlown = true
			-- A vector is a Vector3 on the wire.
			ServerNetworkCutscenes.TutorialShard.Fire(
				shard.Player,
				shard.From :: any,
				shard.At :: any,
				shard.Land - shard.Fly
			)
		end
		if now < shard.Land then continue end
		local entity = raiseAt(shard.Id, shard.At.x, shard.At.z, shard.At.y, true, shard.Health)
		digShards[i] = digShards[#digShards]
		digShards[#digShards] = nil
		if shard.OnRaised then shard.OnRaised(entity) end
	end
end

-- One of the dig's dead woken on the next bearing round Bravo for `player`, its shard leaving `after` seconds from now
-- (shardDig): beside its crystal (besideCrystal), or out on the open floor that way with none there (or none of its
-- spots open).
local function raiseDig(laid: Field.TField, player: Player, id: number, near: number, far: number, after: number)
	local bravo = laid.Bravo
	digBearing = (digBearing + Tune.DIG_STEP) % (2 * math.pi)
	for _ = 1, 3 do
		local x, z, crystal = besideCrystal(laid, near, far, digBearing)
		if not x or not z then break end
		local at = openAt(x, z, bravo.y)
		if at then
			shardDig(player, laid, id, at, crystal, after)
			return
		end
	end
	for _ = 1, 4 do
		local angle = digBearing + random:NextNumber(-Tune.DIG_SECTOR, Tune.DIG_SECTOR) / 2
		local out = random:NextNumber(near, far)
		local at = openAt(bravo.x + math.cos(angle) * out, bravo.z + math.sin(angle) * out, bravo.y)
		if at then
			shardDig(player, laid, id, at, nil, after)
			return
		end
	end
end

-- `count` of the run's first dead climbing out between `near` and `far` studs from the landing, each shown to every
-- client at once (their camera is in the sky over it as they come up).
local function raise(count: number, near: number, far: number)
	local at = (landing :: CFrame).Position
	for i = 1, count do
		local angle = (i / count + random:NextNumber(-0.3, 0.3) / count) * math.pi * 2
		local reach = random:NextNumber(near, far)
		local entity = raiseAt(pickMix(i), at.X + math.cos(angle) * reach, at.Z + math.sin(angle) * reach, at.Y, true)
		if entity then table.insert(ring, entity) end
	end
end

-- The pod at `frame` stands on the map as `key`: whoever it came down on is crushed (paid to `player`), and its floor
-- is walled and held, so nothing else lands on it either.
local function standPod(key: string, frame: CFrame, player: Player)
	if podFloors[key] then return end
	local at = vector.create(frame.X, frame.Y, frame.Z)
	local crushed = {}
	for entity, position in EnemyBodies do
		if vector.magnitude(position - at) <= PodCore.RADIUS + Tune.CRUSH_PAST then table.insert(crushed, entity) end
	end
	if #crushed > 0 then
		EnemiesService.KillMultiple(getCharacterEntityFromPlayer(player), crushed, Tune.BLAST_DAMAGE)
	end
	podFloors[key] = Foot.Wall(at, PodCore.RADIUS)
	mapRoom.Hold(key, at, PodCore.RADIUS)
end

local function freePod(key: string)
	local nodes = podFloors[key]
	if not nodes then return end
	podFloors[key] = nil
	Foot.Free(nodes)
	mapRoom.Free(key)
end

local function freePods()
	for key in table.clone(podFloors) do
		freePod(key)
	end
	domes.Clear(POD_DOME)
end

-- The one pod's dome up round it at `frame` (the upgrade pod's own: sealed, its floor walled, the crowd under it thrown
-- out past its wall), or with `isUp` false burst (the crowd pressed on it shoved off by the lift-off) and its floor and
-- the pod's let go.
local function podDome(frame: CFrame, isUp: boolean)
	local at = vector.create(frame.X, frame.Y, frame.Z)
	local radius = TutorialCore.POD_DOME_RADIUS
	if isUp then
		if podFloors[POD_DOME] then return end
		podFloors[POD_DOME] = Foot.Wall(at, radius)
		domes.Set(POD_DOME, at, radius)
		UpgradePod.RaiseDome(at, radius)
		return
	end
	if not podFloors[POD_DOME] then return end
	freePod(POD_DOME)
	freePod("TutorialOnePod")
	domes.Clear(POD_DOME)
	UpgradePod.BurstDome(at, radius)
end

-- The pod is coming down: its rider is sat in it where it will land, and the dead climb out round it.
local function coming(player: Player)
	if digFor == player then
		digFor, digCrack = nil, nil
		table.clear(digShards)
		EnemiesService.ClearAll()
	end
	if field then Field.WallBravo(field) end
	hold(player, PodCore.SeatRoot(landing :: CFrame), true)
	if hasRing then return end
	hasRing = true
	raise(Tune.RING, Tune.RING_NEAR, Tune.RING_FAR)
end

-- It hits: every body near enough dies, paid to `player`, and more climb out further off.
local function hit(player: Player)
	if hasHit then return end
	hasHit = true
	local spot = (landing :: CFrame).Position
	local at = vector.create(spot.X, spot.Y, spot.Z)
	local killed = {}
	for _, entity in ring do
		if not EnemyWorld:contains(entity) then continue end
		local position = EnemyWorld:get(entity, Components.Position)
		if position and vector.magnitude(position - at) <= Tune.BLAST then table.insert(killed, entity) end
	end
	-- The run is on before the kills: they pay, and their coins fly, only in one. It is scripted: no wave starts.
	RoundService.IsScripted = true
	RoundService.Begin()
	RoundService.HoldWaves(math.huge)
	if #killed > 0 then EnemiesService.KillMultiple(getCharacterEntityFromPlayer(player), killed, Tune.BLAST_DAMAGE) end
	-- After its blast, which leaves nobody standing on it.
	standPod("TutorialLanding", landing :: CFrame, player)
	table.clear(ring)
	raise(Tune.MORE, Tune.MORE_NEAR, Tune.MORE_FAR)
end

local function tell(player: Player, step: number, at: vector?, to: vector?)
	-- A vector is a Vector3 on the wire.
	ServerNetworkCutscenes.TutorialStep.Fire(player, step, (at or vector.zero) :: any, (to or vector.zero) :: any)
end

local function phaseTo(run: TStory, phase: string)
	run.Phase = phase
	run.Since = TimeCore.GameClock
	run.SinceReal = os.clock()
end

-- The dead round `at` thrown by `throw` (a scan's wave, a moment's shove), carried out by the frame step.
local function throwFrom(run: TStory, at: vector, throw: Shockwave.TThrow)
	Shockwave.Step(run.Flung, run.Throw, 0, true)
	run.Throw, run.ThrowAt = throw, TimeCore.GameClock
	Shockwave.Throw(at, throw, run.Flung)
end

-- The pod is down: the Decoy's press in it is cast as every press is (its client's Abilities.Cast, paid for), so its
-- next doll is kept for the scene (its life, and a reach taking every one of the dead round the pod) and what Gold the
-- landing's kills left short of its price is made up.
local function armDecoy(player: Player)
	if thrown[player] or not landing then return end
	AbilityService.Keep(player, 1, TutorialCore.DECOY_LIFE, TutorialCore.DECOY_REACH)
	local ability = AbilitiesCore.AbilityAt(AbilityService.GetClass(player), 1)
	local price = if ability then AbilitiesCore.CastCost(ability, 0) else 0
	local gold = EconomyService.GetGold(player)
	if gold < price then EconomyService.AddGold(player, price - gold, EEconomySources.Tutorial) end
end

-- The Decoy out of the pod's door for them, into the crowd round it: their own press never came through (refused, or
-- lost with the intro cut short) by the time the door was open.
local function throwDecoy(player: Player)
	local frame = landing
	if not frame then return end
	local aim = (frame * CFrame.new(TutorialCore.DECOY_AT)).Position
	thrown[player] = { At = TimeCore.GameClock, Feet = aim, IsOff = false }
	AbilityService.Keep(player, 1, TutorialCore.DECOY_LIFE, TutorialCore.DECOY_REACH)
	AbilityService.CastFor(player, 1, aim)
end

-- The Decoy pops in their faces and takes every monster on the dig with it (the user's, 2026-12-18), paid to its
-- thrower: the dig is theirs as they step out.
local function setOff(player: Player)
	local throw = thrown[player]
	if not throw or throw.IsOff then return end
	throw.IsOff = true
	AbilityService.Detonate(player, 1)
	local killed = {}
	for entity in EnemyBodies do
		table.insert(killed, entity)
	end
	if #killed > 0 then EnemiesService.KillMultiple(getCharacterEntityFromPlayer(player), killed, Tune.BLAST_DAMAGE) end
	local feet = throw.Feet
	tell(player, ESteps.Cleared, vector.create(feet.X, feet.Y, feet.Z))
	-- Nothing touched them while it stood (the user's, 2026-12-20: they watch it draw the crowd): hurtable from here.
	if madeGod[player] and not beats[player] then
		madeGod[player] = nil
		CharacterService.SetGod(player, false)
	end
	-- The first wave follows the pop.
	local run = story
	if run and run.Player == player and run.Phase == "Out" then phaseTo(run, "Out") end
end

-- Its door is open: `player` stands at its ramp's foot and is let go, hurtable again (to 1 health: the guard), and the
-- story starts, the ladder's first gun in their hands since the run began (a commander lands armed: the user's,
-- 2026-12-20).
local function open(player: Player)
	hold(player, PodCore.FootRoot(landing :: CFrame), false)
	beats[player] = nil
	-- Unhurtable still while their Decoy stands (setOff gives it back).
	local throw = thrown[player]
	if madeGod[player] and (not throw or throw.IsOff) then
		madeGod[player] = nil
		CharacterService.SetGod(player, false)
	end
	if endThread and coroutine.running() ~= endThread then task.cancel(endThread) end
	endThread = nil
	local laid = field
	if story or not laid then return end
	story = {
		Player = player,
		Phase = "Out",
		Since = TimeCore.GameClock,
		SinceReal = os.clock(),
		Field = laid,
		Raised = {},
		KeepAt = 0,
		Flung = {},
		Throw = Tune.SCAN_THROW,
		ThrowAt = 0,
		HasThrown = false,
		ScanAt = nil,
		Shoved = {},
		Rex = nil,
		RexStage = "Wait",
		SlowAt = 0,
		CastAt = 0,
		RexFell = nil,
		OpenedAt = TimeCore.GameClock,
		PodFrame = nil,
		PodLandsAt = 0,
		BuyFrom = 1,
		Wave = {},
		WaveRaised = 0,
		WaveFlying = 0,
		WaveDead = -1,
		JumpTo = 0,
		Pours = {},
		Stirs = {},
		PourBearing = nil,
		Poured = {},
	}
end

local function reach(player: Player, beat: number)
	local was = beats[player]
	if not was or beat <= was or not landing then return end
	beats[player] = beat
	if was < EBeats.Coming and beat >= EBeats.Coming then coming(player) end
	if was < EBeats.Hit and beat >= EBeats.Hit then hit(player) end
	if beat >= EBeats.Open then open(player) end
end

-- Keeps `count` of the story's dead alive round `centre`, raising a few a step out of sight-ish range.
local function keep(run: TStory, count: number, centre: vector, near: number, far: number, batch: number?)
	local now = TimeCore.GameClock
	if now < run.KeepAt then return end
	run.KeepAt = now + Tune.KEEP_EVERY
	local alive = 0
	local raised = run.Raised
	for i = #raised, 1, -1 do
		if EnemyWorld:contains(raised[i]) then
			alive += 1
		else
			table.remove(raised, i)
		end
	end
	local missing = math.min(count - alive, batch or Tune.KEEP_BATCH)
	for i = 1, missing do
		local angle = random:NextNumber(0, math.pi * 2)
		local out = random:NextNumber(near, far)
		local entity = raiseAt(
			pickMix(alive + i),
			centre.x + math.cos(angle) * out,
			centre.z + math.sin(angle) * out,
			centre.y,
			false
		)
		if entity then table.insert(raised, entity) end
	end
end

-- The next gun on the card is theirs to buy: what their Gold is short of its price is made up (a Decoy bought, a kill
-- missed), and the step they buy from kept.
local function offerNext(run: TStory, step: number, phase: string)
	local player = run.Player
	local price = WeaponService.NextPrice(player) or 0
	local gold = EconomyService.GetGold(player)
	if gold < price then EconomyService.AddGold(player, price - gold, EEconomySources.Tutorial) end
	run.BuyFrom = WeaponService.StepOf(player)
	tell(player, step)
	phaseTo(run, phase)
end

-- The stand's pours, planned as it starts (POUR): each one's start, length and share of Total, the last ones the
-- biggest, every shard landed by the stand's end (TutorialCore.STAND). Which crystal pours is picked as each starts, from
-- where the commander stands then.
local function planPours(run: TStory)
	local pour = Tune.POUR
	local seconds = pour.Seconds
	local now = TimeCore.GameClock
	table.clear(run.Pours)
	table.clear(run.Poured)
	run.PourBearing = nil
	local last = TutorialCore.STAND - TutorialCore.POUR_CHARGE - seconds[2] - Tune.DIG_SHARD_MOST
	local count = math.max(math.floor((last - pour.First) / pour.Every) + 1, 1)
	local weights = table.create(count)
	local sum = 0
	for i = 1, count do
		local u = if count > 1 then (i - 1) / (count - 1) else 1
		weights[i] = 1 + pour.Ramp * u
		sum += weights[i]
	end

	for i, weight in weights do
		local u = if count > 1 then (i - 1) / (count - 1) else 1
		run.Pours[i] = {
			StartAt = now + pour.First + (i - 1) * pour.Every,
			Seconds = seconds[1] + (seconds[2] - seconds[1]) * u,
			Count = math.round(pour.Total * weight / sum),
			Crystal = nil,
			Raised = 0,
		}
	end
end

-- The crystal the next pour comes out of, from the commander at `feet` (POUR): of the Choices nearest them past Near
-- (within Far, or the nearest anyway; never Bravo's four), not one of the Rest poured last, the one whose bearing from
-- them is nearest the golden angle on from the last pour's (the nearest of all for the first), so the pours go round
-- them. Nil with none but Bravo's.
local function pickPour(run: TStory, feet: vector): number?
	local pour = Tune.POUR
	local crystals = run.Field.Crystals
	local nearest: { number } = {}
	local away: { [number]: number } = {}
	for i, crystal in crystals do
		if i <= 4 then continue end
		local distance = flat(crystal.At, feet)
		if distance < pour.Near then continue end
		away[i] = distance
		table.insert(nearest, i)
	end
	table.sort(nearest, function(a: number, b: number): boolean
		return away[a] < away[b]
	end)

	local choices: { number } = {}
	for _, i in nearest do
		if #choices >= pour.Choices or (#choices > 0 and away[i] > pour.Far) then break end
		table.insert(choices, i)
	end

	local bearing = run.PourBearing
	local wanted = if bearing then bearing + Tune.DIG_STEP else nil
	local best, bestOff, bestBearing = nil, math.huge, 0
	for _, i in choices do
		if #choices > pour.Rest and table.find(run.Poured, i) then continue end
		local at = crystals[i].At
		local each = math.atan2(at.z - feet.z, at.x - feet.x)
		local off = if wanted then math.abs((each - wanted + math.pi) % (2 * math.pi) - math.pi) else 0
		if off < bestOff then
			best, bestOff, bestBearing = i, off, each
		end
	end
	if not best then return nil end
	run.PourBearing = bestBearing
	table.insert(run.Poured, 1, best)
	if #run.Poured > pour.Rest then table.remove(run.Poured) end

	return best
end

-- The stand's pours, a step: each crystal shines as its pour starts (told to the client), then lets go of its shards
-- over its seconds, each into the sand on its side toward the commander at `feet` (shardDig), a body climbing out
-- where each lands as a run's spawns do; from there they hunt them as a run's crowd does (EnemiesService, the
-- flowfields), never walked.
local function stepPours(run: TStory, feet: vector?, now: number)
	local pour = Tune.POUR
	for i, each in run.Pours do
		if each.Raised >= each.Count or now < each.StartAt then continue end
		if not each.Crystal and feet then
			local picked = pickPour(run, feet)
			each.Crystal = picked
			if picked then
				tell(run.Player, ESteps.Pour, run.Field.Crystals[picked].At)
			else
				each.Count = 0
			end
		end
		local index = each.Crystal
		if not index then continue end
		local pourAt = each.StartAt + TutorialCore.POUR_CHARGE
		if now < pourAt then continue end
		local crystal = run.Field.Crystals[index]
		local at = crystal.At
		local toward = if feet then math.atan2(feet.z - at.z, feet.x - at.x) else random:NextNumber(0, 2 * math.pi)
		local foot = TutorialCore.CRYSTAL_FOOT * crystal.Size
		local due = math.ceil(each.Count * math.min((now - pourAt) / each.Seconds, 1))
		-- A spot walled or off the floor is tried again on the next step, somewhere else beside it.
		while each.Raised < due do
			local angle = toward + random:NextNumber(-pour.Beside, pour.Beside)
			local out = foot + random:NextNumber(pour.Out.Min, pour.Out.Max)
			local spot = openAt(at.x + math.cos(angle) * out, at.z + math.sin(angle) * out, at.y)
			if not spot then break end
			shardDig(run.Player, run.Field, pickMix(each.Raised + i), spot, crystal, 0, pour.Health)
			each.Raised += 1
		end
		if now > pourAt + each.Seconds + pour.GiveUp then each.Raised = each.Count end
	end
end

-- A wave's pours, planned as it starts (WAVE_POUR): each crystal's start and share of `total`, the shares as even as
-- whole bodies go. Which crystal pours is picked as each starts (pickPour, the stand's way), from where the commander
-- stands then.
local function planWave(run: TStory, total: number, crystals: number)
	local pour = Tune.WAVE_POUR
	local now = TimeCore.GameClock
	table.clear(run.Pours)
	table.clear(run.Poured)
	run.PourBearing = nil
	for i = 1, crystals do
		run.Pours[i] = {
			StartAt = now + pour.First + (i - 1) * pour.Every,
			Seconds = pour.Seconds,
			Count = math.floor(total * i / crystals) - math.floor(total * (i - 1) / crystals),
			Crystal = nil,
			Raised = 0,
		}
	end
end

-- A wave comes at them (`step` told, the phase `phase`), counted from nothing, out of its crystals (planWave).
local function startWave(run: TStory, step: number, phase: string)
	local total = if phase == "Wave" then TutorialCore.WAVE else TutorialCore.MORE
	table.clear(run.Wave)
	run.WaveRaised, run.WaveFlying, run.WaveDead = 0, 0, -1
	planWave(run, total, Tune.WAVE_POUR[phase])
	tell(run.Player, step)
	phaseTo(run, phase)
end

-- Open floor beside `crystal` on its side toward the commander at `feet` where one of its dead climbs out (POUR's Out
-- and Beside, as the stand's), or nil where that spot is walled or off the floor.
local function pourSpot(crystal: Field.TCrystal, feet: vector): vector?
	local pour = Tune.POUR
	local at = crystal.At
	local angle = math.atan2(feet.z - at.z, feet.x - at.x) + random:NextNumber(-pour.Beside, pour.Beside)
	local out = TutorialCore.CRYSTAL_FOOT * crystal.Size + random:NextNumber(pour.Out.Min, pour.Out.Max)
	return openAt(at.x + math.cos(angle) * out, at.z + math.sin(angle) * out, at.y)
end

-- A wave's pours, a step: each crystal shines as its pour starts (ESteps.Pour, drawn as the stand's), then lets go of
-- its share over its seconds, a shard a body (shardDig), each climbing out where its shard lands and counted into the
-- wave then. A spot walled is tried again on the next step, and a shard whose body could not climb out is poured again.
local function stepWavePours(run: TStory, feet: vector, now: number)
	for _, each in run.Pours do
		if each.Raised >= each.Count or now < each.StartAt then continue end
		if not each.Crystal then
			local picked = pickPour(run, feet)
			if not picked then
				each.Count = 0
				continue
			end
			each.Crystal = picked
			tell(run.Player, ESteps.Pour, run.Field.Crystals[picked].At)
		end
		local pourAt = each.StartAt + TutorialCore.POUR_CHARGE
		if now < pourAt then continue end
		local crystal = run.Field.Crystals[each.Crystal :: number]
		local due = math.ceil(each.Count * math.min((now - pourAt) / each.Seconds, 1))
		while each.Raised < due do
			local spot = pourSpot(crystal, feet)
			if not spot then break end
			each.Raised += 1
			run.WaveFlying += 1
			local id = pickMix(run.WaveRaised + run.WaveFlying)
			shardDig(run.Player, run.Field, id, spot, crystal, 0, nil, function(entity: any?)
				run.WaveFlying -= 1
				if entity then
					run.WaveRaised += 1
					table.insert(run.Wave, entity)
				else
					each.Raised -= 1
				end
			end)
		end
	end
end

-- A wave of `total`, a step: its pours, its dead counted and sent as they change, its last few shown to the commander
-- wherever they are as a round's are (RoundService), so the outline their client draws (TutorialCore.LAST_MARKED) leads
-- to them. True once every pour is out and every body of it is dead.
local function stepWave(run: TStory, feet: vector, total: number): boolean
	stepWavePours(run, feet, TimeCore.GameClock)
	local alive = 0
	for _, entity in run.Wave do
		if EnemyWorld:contains(entity) then
			alive += 1
		end
	end
	local dead = run.WaveRaised - alive
	if dead ~= run.WaveDead then
		run.WaveDead = dead
		ServerNetworkCutscenes.TutorialCount.Fire(run.Player, dead, total)
	end
	local left = total - dead
	if left > 0 and left <= TutorialCore.LAST_MARKED then EnemiesService.ShowToEveryone() end
	if alive > 0 or run.WaveFlying > 0 then return false end
	for _, each in run.Pours do
		if each.Raised < each.Count then return false end
	end

	return true
end

-- The show never waits: once a wave has run WAVE_MOST, no more of it pours and what is up falls, paid to them.
local function finishWave(run: TStory, since: number)
	if since < Tune.WAVE_MOST then return end
	for _, each in run.Pours do
		each.Raised = each.Count
	end
	local left = {}
	for _, entity in run.Wave do
		if EnemyWorld:contains(entity) then table.insert(left, entity) end
	end
	if #left > 0 then EnemiesService.KillMultiple(getCharacterEntityFromPlayer(run.Player), left, Tune.BLAST_DAMAGE) end
end

-- The dead stirring far off as the one pod comes (STIR), planned as the shard is taken: each crystal's start, picked
-- as it starts.
local function planStir(run: TStory)
	local stir = Tune.STIR
	local now = TimeCore.GameClock
	table.clear(run.Stirs)
	for i = 1, stir.Crystals do
		run.Stirs[i] = {
			StartAt = now + stir.First + (i - 1) * stir.Every,
			Seconds = stir.Seconds,
			Count = stir.Count,
			Raised = 0,
		}
	end
end

-- The crystal the next stir comes out of: Near to Far from the commander at `feet` (never Bravo's four, nor one stirred
-- already), the farthest round from the ones before it (the first: the nearest past Near), so they come from apart.
local function pickStir(run: TStory, feet: vector): number?
	local stir = Tune.STIR
	local crystals = run.Field.Crystals
	local best, bestScore = nil, -math.huge
	for i, crystal in crystals do
		if i <= 4 then continue end
		local away = flat(crystal.At, feet)
		if away < stir.Near or away > stir.Far then continue end
		local bearing = math.atan2(crystal.At.z - feet.z, crystal.At.x - feet.x)
		local score = -away
		local isTaken = false
		for _, each in run.Stirs do
			local index = each.Crystal
			if not index then continue end
			if index == i then
				isTaken = true
				break
			end
			local at = crystals[index].At
			local apart =
				math.abs((bearing - math.atan2(at.z - feet.z, at.x - feet.x) + math.pi) % (2 * math.pi) - math.pi)
			score += apart * 100
		end
		if not isTaken and score > bestScore then
			best, bestScore = i, score
		end
	end
	return best
end

-- The stir, a step: each crystal shines as it starts (told as a stand's pour is: ESteps.Pour) and lets its few go
-- over its seconds, each a shard into the sand on its side toward the commander at `feet`, a body climbing out where it
-- lands (shardDig); from there they hunt as a run's crowd does.
local function stepStir(run: TStory, feet: vector?, now: number)
	for i, each in run.Stirs do
		if each.Raised >= each.Count or now < each.StartAt then continue end
		if not each.Crystal and feet then
			local picked = pickStir(run, feet)
			each.Crystal = picked
			if not picked then
				each.Count = 0
				continue
			end
			tell(run.Player, ESteps.Pour, run.Field.Crystals[picked].At)
		end
		local index = each.Crystal
		local pourAt = each.StartAt + TutorialCore.POUR_CHARGE
		if not index or not feet or now < pourAt then continue end
		local crystal = run.Field.Crystals[index]
		local due = math.ceil(each.Count * math.min((now - pourAt) / each.Seconds, 1))
		-- A spot walled or off the floor is tried again on the next step.
		while each.Raised < due do
			local spot = pourSpot(crystal, feet)
			if not spot then break end
			shardDig(run.Player, run.Field, pickMix(each.Raised + i), spot, crystal, 0)
			each.Raised += 1
		end
		if now > pourAt + each.Seconds + Tune.POUR.GiveUp then each.Raised = each.Count end
	end
end

local function rexAt(run: TStory): vector?
	local rex = run.Rex
	if not rex or not EnemyWorld:contains(rex) then return nil end
	return EnemyWorld:get(rex, Components.Position)
end

-- The commander's own ground as the minigun left it, and the T-Rex's way to them: every body this near them or in his
-- lane goes down (paid to them), so the Cannon's scene is the two of them (its cameras stand on that ground: a body
-- left there filled the lens).
local function clearGround(run: TStory)
	local feet = feetOf(run.Player)
	if not feet then return end
	local rex = run.Rex
	local from = rexAt(run) or feet
	local along = vector.create(feet.x - from.x, 0, feet.z - from.z)
	local length = vector.magnitude(along)
	along = if length > 1e-3 then along / length else vector.create(0, 0, 1)
	local cleared = {}
	for entity, position in EnemyBodies do
		if entity == rex then continue end
		local away = vector.create(position.x - from.x, 0, position.z - from.z)
		local ahead = vector.dot(away, along)
		local isInLane = ahead >= 0 and ahead <= length and vector.magnitude(away - along * ahead) <= Tune.CLEAR_LANE
		if isInLane or flat(position, feet) <= Tune.CLEAR_ROUND then table.insert(cleared, entity) end
	end
	if #cleared > 0 then
		EnemiesService.KillMultiple(getCharacterEntityFromPlayer(run.Player), cleared, Tune.BLAST_DAMAGE)
	end
end

-- The T-Rex's charge in slow motion: the world at a crawl and the Cannon's prompt up.
local function charge(run: TStory)
	clearGround(run)
	TimeService.SlowMotion({
		At = 0,
		Scale = TutorialCore.SLOW_SCALE,
		In = Tune.SLOW_IN,
		Hold = Tune.SLOW_HOLD,
		Out = TutorialCore.CANNON_OUT,
	})
	TimeService.SetEnemyCrawl(Tune.CRAWL)
	tell(run.Player, ESteps.Charge, rexAt(run))
	phaseTo(run, "Charge")
end

-- Where the T-Rex comes up: REX_STOP from the commander on open floor at their level, where they look first (their
-- camera's way, their body's before it), so he bursts up before them, never back where he went down nor in a crystal.
local function rexSpot(run: TStory): (vector?, number)
	local feet = feetOf(run.Player)
	local root = rootOf(run.Player)
	local at = rexAt(run)
	if not feet or not root or not at then return nil, 0 end
	local look = AOIService.GetCameraLook(run.Player) or root.CFrame.LookVector
	local start = if math.abs(look.X) + math.abs(look.Z) > 1e-3
		then math.atan2(look.X, look.Z)
		else math.atan2(feet.x - at.x, feet.z - at.z)
	for _, room in { Tune.REX_ROOM, 2 } do
		for i = 0, Tune.REX_TRIES * 2 do
			local angle = start + (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * Tune.REX_TURN
			local x, z = feet.x + math.sin(angle) * Tune.REX_STOP, feet.z + math.cos(angle) * Tune.REX_STOP
			local floorY = ArenaCore.GetFloorY(x, z, feet.y + 6)
			if not floorY or math.abs(floorY - feet.y) > 3 then continue end
			local spot = vector.create(x, floorY, z)
			if flat(spot, at) < Tune.REX_AWAY or not Foot.IsOpen(spot, room) then continue end
			local isClear = true
			for _, crystal in run.Field.Crystals do
				if flat(spot, crystal.At) < TutorialCore.CRYSTAL_FOOT * crystal.Size + room then
					isClear = false
					break
				end
			end
			if isClear then return spot, math.atan2(feet.x - x, feet.z - z) end
		end
	end
	return nil, 0
end

-- The Cannon called (by the thumb on the button in its scene, or for them): its scene plays on, and time comes back as
-- it ends.
local function cannonCalled(run: TStory, aim: Vector3)
	if run.Phase ~= "Charge" then return end
	run.CastAt = TimeCore.GameClock
	local feet = feetOf(run.Player)
	if feet then throwFrom(run, feet, Tune.SHOVE) end
	-- He is up out of the floor and over them as the beam lands (the slow motion lets go then).
	TimeService.SetEnemyCrawl(Tune.CRAWL_CALLED)
	TimeService.EndSlowMotion(TutorialCore.CANNON_SECONDS - TutorialCore.CANNON_OUT, TutorialCore.CANNON_OUT)
	tell(run.Player, ESteps.Cannon, vector.create(aim.X, aim.Y, aim.Z))
	phaseTo(run, "Cannon")
end

-- The beam is on him: his armor shatters and he falls (his death scene), the world at its own speed again, and the
-- shard thrown out of it straight to the commander's hand. Its blast clears the field: every one of the dead left from
-- the stand drops with him (the user's, 2026-12-20: no fight after the Cannon, only the way out).
local function rexDown(run: TStory)
	TimeService.SetEnemyCrawl(1)
	local rex = run.Rex
	local at = rexAt(run)
	local playerFeet = feetOf(run.Player) or at or vector.zero
	local killer = getCharacterEntityFromPlayer(run.Player)
	if rex and at then
		EnemyWorld:remove(rex, Components.Immunity)
		EnemiesService.Kill(killer, rex, math.huge)
	end
	table.clear(digShards)
	local left = {}
	for entity in EnemyBodies do
		if entity ~= rex then table.insert(left, entity) end
	end
	if #left > 0 then EnemiesService.KillMultiple(killer, left, Tune.BLAST_DAMAGE) end
	run.RexFell = at
	tell(run.Player, ESteps.Down, (at or playerFeet) + vector.create(0, 9, 0), playerFeet)
	phaseTo(run, "Down")
end

-- Whether the floor from `feet` to the one pod at `spot` is open all the way to its door's foot (POD_LANE wide): a lane
-- run straight, never into a crystal.
local function isLaneOpen(feet: vector, spot: vector): boolean
	local away = flat(feet, spot)
	if away < 1e-3 then return true end
	local toward = (spot - feet) / away
	for along = Tune.POD_LANE_STEP, away - math.abs(PodCore.FOOT.Z), Tune.POD_LANE_STEP do
		local at = feet + toward * along
		if not Foot.IsOpen(vector.create(at.x, feet.y, at.z), Tune.POD_LANE) then return false end
	end
	return true
end

-- Where one pod lands: POD_OUTS off the commander (the nearest first), its door toward them, tried round them from the
-- side away from his remains (or from the pit with none) and never within TutorialCore.REMAINS_CLEAR of them (the
-- user's, 2026-12-20: it came down on them): first where its dome stands clear of every crystal with a lane they run
-- straight to its door, then where the pod alone is clear, then on any floor at their height; with none of those, the
-- floor at their height farthest from the remains.
local function podFrame(run: TStory): CFrame?
	local feet = feetOf(run.Player)
	if not feet then return nil end
	local fell = run.RexFell
	local away = if fell then feet - fell else feet - run.Field.Pit
	local start = math.atan2(away.z, away.x)
	local farthest, farthestAway = nil, -1
	for pass = 1, 3 do
		for _, out in Tune.POD_OUTS do
			for i = 0, 11 do
				local angle = start + (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * math.pi / 6
				local x, z = feet.x + math.cos(angle) * out, feet.z + math.sin(angle) * out
				local floorY = ArenaCore.GetFloorY(x, z, feet.y + 6)
				if not floorY or math.abs(floorY - feet.y) > 3 then continue end
				local spot = vector.create(x, floorY, z)
				local fromRemains = if fell then flat(spot, fell) else math.huge
				if pass == 1 and fromRemains > farthestAway then
					farthest, farthestAway = spot, fromRemains
				end
				if fromRemains < TutorialCore.REMAINS_CLEAR then continue end
				if pass < 3 and not Foot.IsOpen(spot, PodCore.RADIUS + 1) then continue end
				if
					pass == 1
					and (not Foot.IsOpen(spot, TutorialCore.POD_DOME_RADIUS) or not isLaneOpen(feet, spot))
				then
					continue
				end
				return CFrame.lookAt(toVector3(spot), Vector3.new(feet.x, floorY, feet.z))
			end
		end
	end
	if not farthest then return nil end

	return CFrame.lookAt(toVector3(farthest), Vector3.new(feet.x, farthest.y, feet.z))
end

-- Where the scan's ray lands: open floor SCAN_OUT ahead of the commander's body (where they look), turned either way
-- round until it is clear of every crystal; at their feet with none.
local function scanSpot(run: TStory): vector?
	local feet = feetOf(run.Player)
	local root = rootOf(run.Player)
	if not feet or not root then return feet end
	local look = root.CFrame.LookVector
	local start = math.atan2(look.Z, look.X)
	for i = 0, Tune.SCAN_TRIES * 2 do
		local angle = start + (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * Tune.SCAN_TURN
		local x, z = feet.x + math.cos(angle) * Tune.SCAN_OUT, feet.z + math.sin(angle) * Tune.SCAN_OUT
		local floorY = ArenaCore.GetFloorY(x, z, feet.y + 6)
		if not floorY or math.abs(floorY - feet.y) > Tune.SCAN_RISE then continue end
		local at = vector.create(x, floorY, z)
		local isClear = true
		for _, crystal in run.Field.Crystals do
			if flat(at, crystal.At) < TutorialCore.CRYSTAL_FOOT * crystal.Size + Tune.SCAN_CLEAR then
				isClear = false
				break
			end
		end
		if isClear then return at end
	end
	return feet
end

-- In the pod: the escape plays as a held scene, and the story is over once it has.
local function board(run: TStory)
	local frame = run.PodFrame
	if not frame then return end
	-- Stood with its dome up since it landed; at once with no landing seen (`tutorial scene` at the escape).
	standPod("TutorialOnePod", frame, run.Player)
	podDome(frame, true)
	hold(run.Player, PodCore.SeatRoot(frame), true)
	CharacterService.SetGod(run.Player, true)
	madeGod[run.Player] = true
	-- Played before the phase is the escape's: a scene still playing ends as this one starts, and its end must not be
	-- taken for the escape's.
	-- Live: the crowd claws at the pod's dome and its fire burns under it (a held match froze both).
	CutsceneService.Play(TutorialCore.ESCAPE_SECONDS, nil, true)
	-- With the door's way: a client that never saw the pod fall (`tutorial scene`) faces it by that.
	local door = (frame * CFrame.new(0, 0, -10)).Position
	tell(run.Player, ESteps.Escape, vector.create(frame.X, frame.Y, frame.Z), vector.create(door.X, door.Y, door.Z))
	phaseTo(run, "Escape")
end

-- The story's step on the game clock: what the phase keeps up, and when it moves on.
local function stepStory(run: TStory)
	local player = run.Player
	local now = TimeCore.GameClock
	local since = now - run.Since
	local feet = feetOf(player)
	local phase = run.Phase
	local laid = run.Field
	local count = Tune.KEEP[phase]
	if count and count > 0 and feet then keep(run, count, feet, Tune.KEEP_NEAR, Tune.KEEP_FAR) end

	if #run.Flung > 0 then Shockwave.Step(run.Flung, run.Throw, now - run.ThrowAt, false) end
	local shoveAt = Tune.SHOVE_AT[phase]
	if shoveAt and since >= shoveAt and not run.Shoved[phase] and feet then
		run.Shoved[phase] = true
		throwFrom(run, feet, Tune.SHOVE)
	end

	-- The landing's pod lifts off behind them once the door scene hands back (StationController/Landing's LIFT).
	if podFloors.TutorialLanding and now - run.OpenedAt >= Tune.LANDING_LIFTS then freePod("TutorialLanding") end

	if phase == "Out" then
		-- The first wave, at the gun in their hands: after the Decoy's pop (setOff starts the wait again), or with none
		-- thrown.
		local throw = thrown[player]
		local isPopped = throw ~= nil and throw.IsOff
		if (isPopped and since >= Tune.OUT) or (not throw and since >= Tune.OUT_MOST) then
			startWave(run, ESteps.Wave, "Wave")
		end
	elseif phase == "Upgrade" then
		if WeaponService.StepOf(player) > run.BuyFrom then
			startWave(run, ESteps.More, "More")
		elseif since >= Tune.BUY_MOST then
			WeaponService.Upgrade(player)
		end
	elseif phase == "Wave" or phase == "More" then
		local total = if phase == "Wave" then TutorialCore.WAVE else TutorialCore.MORE
		finishWave(run, since)
		if feet and stepWave(run, feet, total) then
			if phase == "Wave" then
				offerNext(run, ESteps.Upgrade, "Upgrade")
			else
				phaseTo(run, "Stretch")
			end
		end
	elseif phase == "Stretch" then
		if since >= Tune.STRETCH then
			run.ScanAt = scanSpot(run) or laid.Bravo
			tell(player, ESteps.Scan, run.ScanAt, laid.Reyes)
			phaseTo(run, "Scan")
		end
	elseif phase == "Scan" then
		local scanAt = run.ScanAt
		if not run.HasThrown and since >= TutorialCore.SCAN_LANDS and scanAt then
			run.HasThrown = true
			throwFrom(run, scanAt, Tune.SCAN_THROW)
		end
		if since >= Tune.SCAN then
			tell(player, ESteps.Alive, laid.Reyes)
			phaseTo(run, "Alive")
		end
	elseif phase == "Alive" then
		if since >= Tune.ALIVE then
			tell(player, ESteps.Stand, laid.Bravo)
			WeaponService.GiveForRun(player, DataCore.Weapons.ById[EWeaponsIds.StarterSmg])
			phaseTo(run, "Stand")
			planPours(run)
		end
	elseif phase == "Stand" then
		stepPours(run, feet, now)
		if since >= TutorialCore.STAND then
			AbilityService.FillUltimate(player, true)
			-- Up since the dig and drawn by the fight: he walks in (his Intro), never out of his heap again.
			local rex = BossIntroService.Arrive(EEnemiesIds.TRex, Tune.REX_HEALTH, nil, true)
			run.Rex = rex
			if rex then
				EnemyWorld:set(rex, Components.Immunity, math.huge)
				RoundService.HoldForBoss(rex)
			end
			phaseTo(run, "Rex")
		end
	elseif phase == "Rex" then
		-- His intro holds the match; once it lets go, his charge.
		if CutsceneService.IsPlaying() then return end
		local rex = run.Rex
		if rex and EnemyWorld:contains(rex) then EnemyWorld:set(rex, Components.Immunity, math.huge) end
		phaseTo(run, "RexUp")
	elseif phase == "RexUp" then
		-- Under the floor and up before the commander (asked until he is free to go); the slow motion SLOW_AFTER into
		-- his burst out of it.
		local rex = run.Rex
		if not rex or not EnemyWorld:contains(rex) then
			charge(run)
			return
		end
		local isUnder = EnemyWorld:has(rex, Tags.Submerged)
		if run.RexStage == "Wait" then
			local spot, yaw = rexSpot(run)
			if spot and BossService.DiveTo(rex, spot, yaw) then run.RexStage = "Sink" end
		elseif run.RexStage == "Sink" then
			if isUnder then run.RexStage = "Under" end
		elseif run.RexStage == "Under" then
			if not isUnder then
				run.RexStage = "Up"
				run.SlowAt = now + Tune.SLOW_AFTER
			end
		elseif now >= run.SlowAt then
			charge(run)
			return
		end
		if since >= Tune.SLOW_MOST then charge(run) end
	elseif phase == "Charge" then
		-- `tutorial scene` at the Cannon: its client calls it as the prompt comes up (the cast is heard on the thumb).
		if os.clock() - run.SinceReal >= Tune.CANNON_MOST then
			local at = rexAt(run) or feet or vector.zero
			AbilityService.CastFor(player, AbilitiesCore.UltimateSlot(AbilityService.GetClass(player)), toVector3(at))
			-- Refused (no meter, no body): the scene plays all the same.
			if run.Phase == "Charge" then cannonCalled(run, toVector3(at)) end
		end
	elseif phase == "Cannon" then
		local ability = AbilitiesCore.AbilityAt(AbilityService.GetClass(player), 3)
		local lands = if ability and ability.TargetSeconds then ability.TargetSeconds else 1
		if now >= run.CastAt + lands + Tune.BEAM_LANDS then rexDown(run) end
	elseif phase == "Down" then
		if since >= TutorialCore.SHARD_FLIGHT then
			tell(player, ESteps.Shard, feet)
			phaseTo(run, "Shard")
			planStir(run)
		end
	elseif phase == "Shard" then
		stepStir(run, feet, now)
		if since >= Tune.ONE_POD_AFTER then
			local frame = podFrame(run)
			if not frame then return end
			run.PodFrame = frame
			run.PodLandsAt = now + TutorialCore.ONE_POD_WAIT
			local door = (frame * CFrame.new(0, 0, -10)).Position
			tell(player, ESteps.OnePod, vector.create(frame.X, frame.Y, frame.Z), vector.create(door.X, door.Y, door.Z))
			phaseTo(run, "OnePod")
		end
	elseif phase == "OnePod" then
		-- Down: it stands, and its dome goes up round it at once (the user's, 2026-12-20), so they run into it.
		local frame = run.PodFrame
		if frame and now >= run.PodLandsAt then
			standPod("TutorialOnePod", frame, player)
			podDome(frame, true)
		end
		stepStir(run, feet, now)
		if since >= TutorialCore.ONE_POD_WAIT + Tune.RUN_MOST then board(run) end
	end
end

-- The story is over: the tutorial marked done (its run paid nothing to keep: unsavedRun), and the run ended.
local function finish(run: TStory)
	story = nil
	local player = run.Player
	if player.Parent then
		DatabaseService.Update(player, function(profile)
			profile.Tutorial.Step = math.max(profile.Tutorial.Step, 1)
			return true
		end)
	end
	TutorialService.SetOn(false)
	TutorialService.OnFinished:Fire()
end

-- `tutorial scene <n>` past the intro: the landing taken as played (the run on, everybody stood out where its pod would
-- be, hurtable), the story set up as it stands by that scene (the Double Barrel bought over the pistol, the minigun) and
-- moved on to its step: the scan; the stand's end, so the T-Rex comes; or the one pod's door, so the escape plays.
local function jumpStory(players: { Player }, scene: number)
	RoundService.IsScripted = true
	RoundService.Begin()
	RoundService.HoldWaves(math.huge)
	for _, player in players do
		open(player)
	end
	local run = story
	if not run then return end
	local player = run.Player
	run.JumpTo = scene
	local price = WeaponService.NextPrice(player) or 0
	if price > 0 then EconomyService.AddGold(player, price, EEconomySources.Tutorial) end
	WeaponService.Upgrade(player)
	if scene >= SCENES.ESCAPE then
		run.PodFrame = podFrame(run)
		board(run)
		return
	end
	if scene >= SCENES.CHARGE then
		WeaponService.GiveForRun(player, DataCore.Weapons.ById[EWeaponsIds.StarterSmg])
		phaseTo(run, "Stand")
		run.Since -= TutorialCore.STAND
		return
	end
	phaseTo(run, "Stretch")
	run.Since -= Tune.STRETCH
end

-- The intro starts for `players` in place of the arrival (MatchService): their bodies parked off the map in god mode,
-- one landing for them all, the crystal field laid round it. False with no landing on this map: the arrival plays
-- instead.
function TutorialService.Begin(players: { Player }): boolean
	local roots: { BasePart } = {}
	for _, player in players do
		local root = rootOf(player)
		if root then table.insert(roots, root) end
	end
	local frame = PodService.LandingFor(roots)
	if not frame then return false end
	-- `tutorial scene <n>`'s scene, once: 0 from the start.
	local scene = jumpTo or 0
	jumpTo = nil
	-- A fresh story: nothing of the run before it left standing (the console's `tutorial on` mid-run).
	EnemiesService.ClearAll()
	freePods()
	landing = frame
	table.clear(ring)
	hasRing, hasHit = false, false
	if field then Field.Clear(field) end
	field = Field.Build(frame)
	local crystals = {}
	if field then
		for i, crystal in field.Crystals do
			crystals[i] = { At = crystal.At, Yaw = crystal.Yaw, Size = crystal.Size, Look = crystal.Look }
		end
	else
		warn("[TutorialService] no room for the crystal field on this map: the story after the landing will not play")
	end
	-- Past the intro the story starts at once (scenes 1 to 7 are the intro's, run on to on its client); with no field
	-- there is no story to start in, and the intro plays.
	local isPastIntro = scene >= SCENES.SCAN and field ~= nil
	-- In Bravo's ring for the dig (the dead it raises close on them), off the map with no field to stand in.
	local waitAt = if field then CFrame.new(toVector3(field.Bravo) + Vector3.yAxis * PodCore.ROOT_HEIGHT) else Tune.PARK
	for _, player in players do
		if not CharacterService.IsGod(player) then madeGod[player] = true end
		CharacterService.SetGod(player, true)
		hold(player, waitAt, true)
		beats[player] = 0
		ServerNetworkCutscenes.TutorialField.Fire(player, crystals :: any, scene)
		if not isPastIntro then
			ServerNetworkCutscenes.TutorialIntro.Fire(player, { At = frame.Position, Yaw = PodCore.YawOf(frame) })
		end
	end
	if isPastIntro then
		jumpStory(players, scene)
		return true
	end
	if endThread then task.cancel(endThread) end
	endThread = task.delay(Tune.INTRO_SECONDS, function()
		endThread = nil
		for _, player in table.clone(players) do
			if beats[player] then reach(player, EBeats.Open) end
		end
	end)
	return true
end

-- The tutorial stops where it is (the console's `tutorial off`, a run restarted): nobody is held any more, the field
-- comes off the map and the run is an ordinary one's again.
function TutorialService.Stop()
	if endThread then task.cancel(endThread) end
	endThread = nil
	digFor, digCrack = nil, nil
	table.clear(digShards)
	for player in beats do
		local root = rootOf(player)
		if root then root.Anchored = false end
	end
	if story then
		local root = rootOf(story.Player)
		if root then root.Anchored = false end
		Shockwave.Step(story.Flung, story.Throw, 0, true)
	end
	for player in madeGod do
		CharacterService.SetGod(player, false)
	end
	table.clear(madeGod)
	table.clear(thrown)
	table.clear(beats)
	table.clear(ring)
	landing = nil
	story = nil
	freePods()
	if field then Field.Clear(field) end
	field = nil
	RoundService.IsScripted = false
	TimeService.SetEnemyCrawl(1)
end

-- The intro's dig, on its client's beats (only while its intro has not reached the pod): the first hand, the dead all
-- round Bravo, the T-Rex out of his heap, the cut to the station.
local function digBeat(player: Player, beat: number)
	local laid = field
	if beats[player] ~= 0 or not laid then return end
	local bravo = laid.Bravo
	if beat == EBeats.DigHand then
		-- Out from its crystal toward them until the floor is open: the nav grid walls a crystal past its drawn foot.
		local hand = TutorialCore.DigHand(toVector3(bravo), toVector3(laid.Crystals[3].At), laid.Crystals :: any)
		local toward = Vector3.new(bravo.x - hand.X, 0, bravo.z - hand.Z)
		toward = if toward.Magnitude > 1e-3 then toward.Unit else Vector3.zero
		for _, step in Tune.DIG_HAND_STEPS do
			local at = hand + toward * step
			local floor = openAt(at.X, at.Z, bravo.y)
			if floor then
				shardDig(player, laid, EEnemiesIds.Basic, floor, nil, 0)
				break
			end
		end
	elseif beat == EBeats.DigRise then
		digFor, digKillAt, digKeepAt = player, TimeCore.GameClock + 1.4, TimeCore.GameClock + 2.5
		-- Their shards rain down thickest at first.
		for i = 1, Tune.DIG_RISE do
			local after = Tune.DIG_SHARD_SPREAD * ((i - 1) / math.max(Tune.DIG_RISE - 1, 1)) ^ 1.3
			raiseDig(laid, player, pickMix(i), Tune.DIG_NEAR, Tune.DIG_FAR, after)
		end
	elseif beat == EBeats.DigRex then
		local near = {}
		for entity, position in EnemyBodies do
			if flat(position, laid.Pit) <= Tune.DIG_REX then table.insert(near, entity) end
		end
		if #near > 0 then EnemiesService.KillMultiple(nil, near, Tune.BLAST_DAMAGE) end
	elseif beat == EBeats.DigCharge then
		-- His crack under the sand at them (TutorialCore.DigCrack and DIG_TUNNEL_SECONDS: the client draws it on the same
		-- clock): every body over it goes down as it passes (stepDig).
		local points = table.create(#laid.Crack)
		local length = 0
		for i, point in laid.Crack do
			points[i] = toVector(point)
			if i > 1 then
				length += flat(points[i], points[i - 1])
			end
		end
		digCrack = { At = TimeCore.GameClock, Points = points, Length = length }
	elseif beat == EBeats.DigOver then
		digFor, digCrack = nil, nil
		table.clear(digShards)
		EnemiesService.ClearAll()
		Field.WallBravo(laid)
		hold(player, Tune.PARK, true)
	end
end

-- The T-Rex's crack at Bravo, a step: every body it has passed under goes down, and as it reaches its end (he bursts
-- up there) every one near him.
local function stepCrack(now: number)
	local crack = digCrack
	if not crack then return end
	local points = crack.Points
	local share = math.min((now - crack.At) / TutorialCore.DIG_TUNNEL_SECONDS, 1)
	local passed = crack.Length * share
	local last = points[#points]
	local trampled = {}
	for entity, position in EnemyBodies do
		-- How far off the crack this body stands, and how far along it the point of it nearest the body is.
		local along, nearest, nearestAt = 0, math.huge, 0
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			local ab = vector.create(b.x - a.x, 0, b.z - a.z)
			local length = vector.magnitude(ab)
			if length < 1e-3 then continue end
			local ap = vector.create(position.x - a.x, 0, position.z - a.z)
			local run = math.clamp(vector.dot(ap, ab) / length, 0, length)
			local off = vector.magnitude(ap - ab * (run / length))
			if off < nearest then
				nearest, nearestAt = off, along + run
			end
			along += length
		end
		local isOver = nearest <= Tune.DIG_REX_WIDE and nearestAt <= passed
		if isOver or (share >= 1 and flat(position, last) <= Tune.DIG_REX_UP) then table.insert(trampled, entity) end
	end
	if #trampled > 0 then EnemiesService.KillMultiple(nil, trampled, Tune.BLAST_DAMAGE) end
	if share >= 1 then digCrack = nil end
end

-- Bravo's guns on the dig: the nearest of the dead within reach of their middle drops, one at a time; and more climb
-- out further off as they fall, until the cut.
local function stepDig()
	local laid = field
	local now = TimeCore.GameClock
	-- The first hand's shard flies before the dig is on (DigRise).
	if #digShards > 0 then stepShards(now) end
	if not digFor or not laid then return end
	stepCrack(now)
	local bravo = laid.Bravo
	if now >= digKeepAt then
		digKeepAt = now + Tune.DIG_KEEP_EVERY
		-- The shards still in the air count: their bodies are on their way.
		local alive = #digShards
		for _ in EnemyBodies do
			alive += 1
		end
		for i = 1, math.min(Tune.DIG_KEEP - alive, Tune.DIG_KEEP_BATCH) do
			local after = random:NextNumber(0, Tune.DIG_SHARD_KEEP_SPREAD)
			raiseDig(laid, digFor, pickMix(alive + i), Tune.DIG_NEAR + 10, Tune.DIG_FAR + 8, after)
		end
	end
	local isDue = now >= digKillAt
	local nearest, nearestAt = nil, Tune.DIG_REACH
	local close = {}
	for entity, position in EnemyBodies do
		local away = flat(position, bravo)
		if away < Tune.DIG_CLOSE then
			table.insert(close, entity)
		elseif away < nearestAt then
			nearest, nearestAt = entity, away
		end
	end
	if isDue and nearest then
		digKillAt = now + Tune.DIG_EVERY
		table.insert(close, nearest)
	end
	if #close > 0 then EnemiesService.KillMultiple(nil, close, Tune.BLAST_DAMAGE) end
end

ClientNetworkCutscenes.TutorialBeat.On(function(player: Player, beat: number)
	-- The intro's beats: only the intro playing for this player moves, and only forward.
	if beat <= EBeats.Open then
		local was = beats[player]
		reach(player, beat)
		if not was then return end
		if was < EBeats.Hit and beat >= EBeats.Hit and beat < EBeats.Open then armDecoy(player) end
		-- Out of the pod with no Decoy thrown (the intro cut short): their next one is an ordinary doll.
		if beat >= EBeats.Open and not thrown[player] then AbilityService.Keep(player, 1, nil) end
		return
	end
	if beat >= EBeats.DigHand and beat <= EBeats.DigCharge then
		digBeat(player, beat)
		return
	end
	-- The Decoy from the pod, as its door opens: thrown for them if their press was not (OnCast below), once.
	if beat == EBeats.Decoy then
		local was = beats[player]
		if not was or was < EBeats.Hit or thrown[player] then return end
		throwDecoy(player)
		return
	end
	local run = story
	if not run or run.Player ~= player then return end
	-- The Cannon called on their client (the thumb on the button in its scene, after their press or its prompt's
	-- ladder): cast now, so its call is heard on the button.
	if beat == EBeats.Cannon then
		if run.Phase ~= "Charge" then return end
		local at = rexAt(run) or feetOf(player) or vector.zero
		AbilityService.CastFor(player, AbilitiesCore.UltimateSlot(AbilityService.GetClass(player)), toVector3(at))
		if run.Phase == "Charge" then cannonCalled(run, toVector3(at)) end
		return
	end
	-- The escape: the pod's dome stands since it landed (a Dome beat asks for nothing new); its lift-off bursts it,
	-- throwing off the crowd clawing at it; its cut inside empties the dig. Once each.
	if beat == EBeats.Dome or beat == EBeats.Lift or beat == EBeats.Clear then
		if run.Phase ~= "Escape" or run.Shoved[`Escape{beat}`] then return end
		run.Shoved[`Escape{beat}`] = true
		local frame = run.PodFrame
		if beat == EBeats.Clear or not frame then
			if frame then podDome(frame, false) end
			EnemiesService.ClearAll()
			return
		end
		podDome(frame, beat == EBeats.Dome)
		return
	end
	-- In at the one pod's door (its client's run reached it, or gave up on it and plays the escape all the same): it is
	-- down, and they are boarded. Not checked for reach: the claim only ends the story's last steps sooner, it pays
	-- nothing, and its client is already playing the escape, whose beats this phase must hear.
	if beat == EBeats.Extract then
		if run.Phase ~= "OnePod" or not run.PodFrame or TimeCore.GameClock < run.PodLandsAt then return end
		board(run)
	end
end)

-- The Decoy pressed in the dark pod, cast as every press is: the scene's doll, set off as its life ends (Heartbeat).
AbilityService.OnCast:Connect(function(player: Player, ability, isUltimate: boolean)
	local frame = landing
	local was = beats[player]
	if isUltimate or ability.Kind ~= "Decoy" or thrown[player] or not frame or not was or was < EBeats.Hit then
		return
	end
	thrown[player] =
		{ At = TimeCore.GameClock, Feet = (frame * CFrame.new(TutorialCore.DECOY_AT)).Position, IsOff = false }
end)

-- The Cannon called by the player's own press in the T-Rex's charge.
AbilityService.OnCast:Connect(function(player: Player, _, isUltimate: boolean, root: BasePart)
	local run = story
	if not run or run.Player ~= player or not isUltimate then return end
	local at = rexAt(run)
	cannonCalled(run, if at then toVector3(at) else root.Position)
end)

-- The escape's scene is over, played out or skipped.
CutsceneService.OnEnded:Connect(function()
	local run = story
	if not run or run.Phase ~= "Escape" then return end
	finish(run)
end)

RunService.Heartbeat:Connect(function()
	stepDig()
	-- Each Decoy thrown from a landing pod is set off once the crowd is piled on it.
	for player, throw in thrown do
		local popAt = throw.At + Tune.DECOY_FLIGHT + TutorialCore.DECOY_LIFE - Tune.DECOY_EARLY
		if not throw.IsOff and TimeCore.GameClock >= popAt then setOff(player) end
	end
	local run = story
	if not run or TimeCore.IsPaused then return end
	if not run.Player.Parent then
		story = nil
		return
	end
	stepStory(run)
end)

TutorialService.OnStart = function()
	-- The commander cannot die in the tutorial: a blow that would leaves them 1 health.
	CharacterService.AddGuard(function(characterEntity, player: Player, amount: number): number
		local run = story
		if not run or run.Player ~= player then return amount end
		local health = World:get(characterEntity, Components.CurrentHealth) or 0
		return math.max(math.min(amount, health - 1), 0)
	end)
end

TutorialService.OnPlayerDisconnected = function(player: Player)
	madeGod[player] = nil
	thrown[player] = nil
	beats[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(TutorialService)
