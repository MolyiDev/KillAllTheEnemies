-- The shape of every data table in src/Global/Data.

-- ============================== Enemies ==============================

-- An enemy's rig, the zombie contract (Models.md section 7): ONE skinned MeshPart shaped like R6,
-- its bones `Root` > `Torso` > `Head`, `ArmLeft`, `ArmRight`, `LegLeft`, `LegRight` (clips key them by name), front +Z,
-- feet at the bottom of Root's pivot. The renderer reads:
--   * PrimaryPart: the skinned MeshPart, with the Bone `Root` directly under it;
--   * AnimationController.Animator, so clips play locally with zero Luau cost per body.
-- The rig is never moved through its parts: Root.Transform carries the world CFrame, so nothing may raycast or
-- overlap-query an enemy (every MeshPart sits at the origin). Ask EnemiesCore's hash instead.
export type TEnemyModel = Model & {
	PrimaryPart: MeshPart & { Root: Bone },
	AnimationController: AnimationController & { Animator: Animator },
}

-- What an attack does when its wind-up ends (TEnemyAttack.Kind).
--   Melee      hits what stands in the body's swing then (the oriented box plus Reach).
--   Explode    the body blows up: everything within Radius of it, and it dies. Killing it during the fuse cancels.
--   Slam       a circle of Radius, at the body or at where its target stood when the charge began (AtTarget).
--   Shockwave  a ring expanding from the body at Speed out to Radius; it hits whoever it passes who is on the ground.
-- Every kind but Melee shows its area on the ground for the whole wind-up (Enemies.Telegraph), and the area shown is
-- exactly the area that hurts: the floor it was cast on and what that floor steps onto (TelegraphCore).
-- A boss's own (BossService runs them; enemiesUpdate never starts one):
--   Charge  a Line of Width from the body Radius long: after the wind-up the body runs it at Speed, hitting whoever it
--           passes, and skids to a stop. A wall or a ledge on the line ends it early.
--   Dive    sinks into the floor (nothing can hit it), runs under it, steering after its target, and bursts up
--           under them in a circle of Radius.
--   Summon  roars (a ring of Radius at Speed to jump) and raises Count bodies of Summons, shielded until they fall.
--   Pounce  crouches and leaps onto where its target is going, landing in a circle of Radius (Speed: its flight's
--           studs a second over the floor).
--   Brood   hauls itself up out of reach on a web line and hangs there while Count bodies of Summons lie round the
--           arena; any still standing after ShieldSeconds hatch Hatch bodies of HatchType each, then it drops back down
--           onto its belly in a circle of Radius.
-- A crowd body's own besides:
--   Pounce  (a crowd body's) leaps from where it stands onto the circle of Radius round where its target stood, landing
--           as the wind-up ends: the flight is carried by the server from LeaveShare of Delay on (EnemyMovementService).
--           A flier's dives from the air onto it and lies there StunSeconds.
--   Charge  (a crowd body's) runs down its warning's line (Radius long at most, cut short by a wall) at Speed once its
--           Delay is up, throwing whoever in the line it runs into and shoving the crowd out of its lane, then skids
--           and stands HoldSeconds with its back turned (EnemyMovementService).
--   Wrap    never started by its target: standing near the graves of fallen bodies of Raises (within Range of it), it
--           stops and winds them back up for Delay, and up to Count of them rise again, paying nothing
--           (EnemyAttacksService). Killed before the end, none rise.
export type TEnemyAttackKind =
	"Melee"
	| "Explode"
	| "Slam"
	| "Shockwave"
	| "Charge"
	| "Dive"
	| "Summon"
	| "Pounce"
	| "Brood"
	| "Wrap"
	-- A creature's own move: started by its Range as any, then its kind's in CreaturesService to warn of and to land. A
	-- boss's is its own module's (Server/Utils/crystalRex).
	| "Own"

-- Where a boss's close attack reaches round its body; it is taken only on a target it would catch (BossService).
--   Front   whoever is in the front arc (BossesCore's arcs), its head turned onto them.
--   Behind  its Cone or Line turned to point back.
--   Beside  anywhere its circle reaches round the body (a stamp), front and back included.
export type TEnemyAttackFacing = "Front" | "Behind" | "Beside"

-- A Slam's area (TEnemyAttack.Shape). A Cone or a Line starts at the body and points where it faces (at its target),
-- whatever AtTarget says.
--   Circle  Radius around its centre.
--   Cone    Radius long, Angle degrees wide (one of TelegraphCore.CONE_ANGLES).
--   Line    Radius long, Width wide.
export type TEnemyAttackShape = "Circle" | "Cone" | "Line"

export type TEnemyAttack = {
	Kind: TEnemyAttackKind,
	-- Starts when a target is this close (flat studs, to its surface for Melee).
	Range: number,
	-- The wind-up, the telegraph, and the window to get out.
	Delay: number,
	-- Recovery after it resolves, before the next attack can start.
	Cooldown: number,
	-- Multiplies the body's Damage.
	DamageScale: number,
	Radius: number?,
	AtTarget: boolean?,
	Speed: number?,
	-- A Slam's area, "Circle" when nil.
	Shape: TEnemyAttackShape?,
	Angle: number?,
	Width: number?,
	-- The clip played on the wind-up (TEnemy.AnimationSet), "Attack" when nil. Every attack clip of the shared set
	-- lands its blow at EnemiesCore.ATTACK_CLIP_IMPACT and is played faster or slower to meet Delay; a boss's are
	-- authored at their real timing and play at its pace (TEnemyBoss.TempoStart, BossController).
	AnimationName: string?,
	-- Its wind-up's sound under Sounds[TEnemySounds.Group], in place of the type's Attack.
	Sound: string?,
	-- Its blow's sound as its warning lands, under Sounds.Enemies.Attacks, in place of its shape's.
	BlowSound: string?,
	-- A creature's own move whose warning lands as an explosion does, drawn and heard (the Burst Tick's): its kind takes
	-- the body with it.
	IsBlast: boolean?,

	-- A boss's (BossService), each nil for none:
	-- Where its target must stand, and how far at least (flat studs). MinRange holds for a crowd body's too.
	Facing: TEnemyAttackFacing?,
	MinRange: number?,
	-- Taken only while the boss's health share is under / over these.
	HealthBelow: number?,
	HealthAbove: number?,
	-- Taken only with at least and at most this many of its armor's pieces off (TEnemyArmor).
	Broken: { number }?,
	-- Seconds from its start until the body moves again: its clip's length.
	Length: number?,
	-- A sequence: seconds into the clip each blow lands, the first being Delay. Each is the attack's shape again.
	Beats: { number }?,
	-- A Slam lands one circle on each player in Range at once (and at every beat) instead of on its one target. Each
	-- is thrown at its beat and flies Flight seconds; its circle shows Delay before it lands, on where the player was.
	IsVolley: boolean?,
	Flight: number?,
	-- The last beat also rolls a ring out to this radius at FinisherSpeed.
	FinisherRadius: number?,
	FinisherSpeed: number?,
	-- A Volley: how many spines each player in Range takes, drawn between these two (fewest, most) and split over
	-- the Beats, a few at once, so one salvo covers where they run and where they would cut to. nil: one a beat.
	SpineCount: { number }?,
	-- Aimed this share of the way to where its target would be when it lands, if they kept running (a Volley's
	-- spines, a Charge's line, where a Dive comes up). nil: at where they stand.
	Lead: number?,
	-- Charge: how many more charges it chains after the first (a skid, a turn, and off again).
	Chains: number?,
	-- Summon: the type raised (an EEnemiesIds value), how many, and the longest the shield holds without them dead.
	Summons: number?,
	-- How many stand once it has roared: those of the type already about (a wave's) are counted in, and hold no shield.
	Count: number?,
	-- What those raised have of the type's own health, damage and Gold (they drop no shards): the same body is a miniboss
	-- in a wave and one of four here. nil: all of it.
	Raised: { Health: number, Damage: number, Gold: number }?,
	ShieldSeconds: number?,
	-- Summon, Brood or an Own that changes the goal: made each time its health share falls under one of these (a blow past two is one). nil: once.
	HealthLines: { number }?,
	-- A crowd body's attack clip: seconds into it the blow lands, when not EnemiesCore.ATTACK_CLIP_IMPACT (a clip made
	-- for a boss, played by a small one). It is played faster or slower to land it on Delay.
	ClipImpact: number?,
	-- A Slam made of several shapes round the body instead of one (a blade's line each, a stab's circle each), each
	-- landing at its own clip second and shown Delay before it. Spots are in the body's frame, studs: +X its left,
	-- +Z ahead. Its Shape and Width are each strike's.
	Strikes: { TEnemyStrike }?,
	-- Strikes thrown at their target's distance (a spray): they are authored round `At` studs from Root, and each is
	-- moved along its own bearing by how far the nearest target stands from that as its warning shows, between Min
	-- and Max (BossesCore.ReachedSpot). Every client is told each one as it is shown (EBossMoves.Spine).
	Reach: { At: number, Min: number, Max: number }?,
	-- A Volley's glob leaves a web patch this wide for this long where it lands, slowing whoever walks in it.
	PatchRadius: number?,
	PatchSeconds: number?,
	-- Brood: how many bodies of HatchType each sac still standing at the end lets out.
	Hatch: number?,
	HatchType: number?,
	-- Brood: the webs it throws at the players while it hangs; nil for none.
	Web: TEnemyWeb?,
	-- A crowd body's Pounce: the share of Delay it is still on its feet before it leaves the floor (its clip's take-off
	-- over its blow).
	LeaveShare: number?,
	-- A crowd body's Pounce that leaves the floor: how high its feet are at the top of a leap as long as its Range, less
	-- on a shorter one (Shared/Utils/leapArc). It is really up there, so a shot finds it in the air, and killed before
	-- it lands it takes its warning with it. nil: it goes along the floor (a flier's dive has its own height).
	LeapHeight: number?,
	-- Wrap: the types whose fallen bodies it winds back up (EEnemiesIds values).
	Raises: { number }?,
	-- A flier's Pounce (TEnemy.Flight): seconds it lies stunned on the floor where it slammed down, before it flies up.
	StunSeconds: number?,
	-- Whoever its warning catches is thrown up at this many studs a second, and out from its middle at half that.
	KnockUp: number?,
	-- With KnockUp, a Line's: thrown down the line at this many studs a second, not out from its middle.
	KnockAlong: number?,
	-- A player its warning catches loses this share of their whole health, before their armour, in place of the body's Damage: a
	-- giant's blow is worth the same to anybody (GiantCore.BLOW).
	HealthShare: number?,
	-- A crowd body's Charge: seconds it stands where its skid left it after the run, facing the way it ran, its back
	-- to whoever it missed.
	HoldSeconds: number?,
	-- What flies from its caster onto its warning, drawn by the client (EnemiesController, mummyFx): "Orb", a cursed
	-- orb from a staff; "Rock", the Stone Colossus's boulder, hauled out of the floor on its fist and thrown
	-- (colossusThrow); "Own", drawn by its creature's kind. It leaves at ThrowShare of Delay, when its clip's blow (ClipImpact) lands, and lands at Delay.
	Thrown: ("Orb" | "Rock" | "Own")?,
	ThrowShare: number?,
}

-- A crowd body that flies (TEnemy.Flight): it walks the ground's paths with its feet this high over the floor, every
-- body a little higher or lower by its id (Spread), climbs back up at Climb studs a second after a landing, rises Rear
-- studs more as it winds up its Pounce (diving from there onto its warning), and circles its target at Orbit studs
-- rather than hovering over them.
export type TEnemyFlight = {
	Height: number,
	Spread: number,
	Climb: number,
	Rear: number,
	Orbit: number,
}

-- A crowd body that comes by the calendar and never by the draw (TEnemy.Visits, RoundService): from round From, every
-- Every rounds, one (two from TwoFrom) in the place of that many of the wave's bodies, while fewer than Most are alive and
-- no boss is on its way or up. One held back comes as soon as nothing holds it.
export type TEnemyVisits = {
	From: number,
	Every: number,
	TwoFrom: number,
	Most: number,
}

-- A crowd body that keeps its distance (TEnemy.StandOff): it comes no nearer its target than Hold flat studs when
-- nothing is in the way, and walks back from one nearer than Back.
export type TEnemyStandOff = {
	Hold: number,
	Back: number,
}

-- A crowd body that comes at its target from the side of its crowd (TEnemy.Flank): within From studs of it with an open
-- way, and less than Degrees round it from the middle of the crowd, its way is bent by Bend (0 none, 1 all the way
-- round) toward the side it is on. Standing off (TEnemy.StandOff) it goes on round at Pace of its speed until it is
-- there.
export type TEnemyFlank = {
	Degrees: number,
	From: number,
	Bend: number,
	Pace: number,
}

-- What a Brood throws from its line: one web at one standing player in turn, every Every seconds from First after its
-- sacs are laid. Its circle (Radius, worth DamageScale of the body's Damage) shows Delay before it lands, Lead of
-- the way to where its target is running. Whoever stands in its middle (StunRadius) as it lands is held where they
-- are for StunSeconds, and its young go for them (BossService's sendYoung). It leaves the attack's patch.
-- With Speed the web flies that many studs a second over the floor, so a target nearer the boss has a shorter warning
-- (BossesCore.WebDelay): never under MinDelay, and Delay at most.
export type TEnemyWeb = {
	Radius: number,
	StunRadius: number,
	StunSeconds: number,
	Delay: number,
	Speed: number?,
	MinDelay: number?,
	First: number,
	Every: number,
	DamageScale: number,
	Lead: number,
}

-- One shape of a Slam's Strikes: a Line from From to To, or a Circle round From.
export type TEnemyStrike = {
	At: number,
	From: Vector3,
	To: Vector3?,
}

export type TEnemy = {
	Id: number,
	Name: string,
	-- false keeps it from players (DataCore's All); the console and what already holds it still reach it.
	Enabled: boolean,
	-- One or two plain sentences for the lobby's index: what it is and what it does, never how to beat it. Three lines
	-- of the index's panel at most (about 110 letters).
	Description: string,
	-- The index's words for what it does, in place of its attacks' kinds (IndexController Parts.AttackWords): for a
	-- boss whose moves share one kind that names none of them.
	IndexTags: { string }?,
	-- Rig under ReplicatedStorage.Models.Enemies. A name rather than the instance, so the data loads before the
	-- model has been put in the place (EnemiesCore.GetModel resolves it).
	ModelName: string,
	-- The type's looks (PlanEnemies.md 2): rigs under the same folder, one drawn for each body by its instance id (id mod
	-- the count, so every player sees the same one and nothing more is sent). ModelName is the first, and what is
	-- measured (aim, view) and shown in the Index. nil: ModelName alone.
	Looks: { string }?,

	-- The collision box the movement update is tuned against. The aim point is measured off the rig instead
	-- (EnemiesCore.AimShape), because a hand-typed box drifts from the model it describes.
	CollisionSize: Vector3,
	Mass: number,

	BaseMaxHealth: number,
	BaseDamage: number,
	BaseMovementSpeed: number,

	-- In pattern order; a body walks while recovering and stands still through a wind-up.
	Attacks: { TEnemyAttack },
	-- Seconds a surviving hit holds the next attack off. nil only cancels the pending one; a boss is never staggered.
	HitStunTime: number?,
	-- Never staggered, shoved, carried or thrown, as a boss is not (the Stone Colossus): every blow only takes health.
	IsUnstoppable: boolean?,
	-- The share of a blow it takes when it comes from in front of it (EnemiesCore.FRONT_GUARD_COS): a shield held out
	-- ahead (the Sarcophagus Guard). nil: all of it from everywhere.
	FrontGuard: number?,
	-- It flies (the Pterodactyl): its Position is in the air, so shots, aim and drawing all find it there.
	Flight: TEnemyFlight?,
	-- It keeps its distance (the Cursed Priest, the Embalmer).
	StandOff: TEnemyStandOff?,
	-- It comes round the crowd at its target (the Bent Miner).
	Flank: TEnemyFlank?,
	-- It hangs over the crowd's heads on the floor's paths (the Web Spinner): bodies and players walk under it, neither
	-- pushing it nor pushed by it.
	IsOverhead: boolean?,
	-- A creature with moves of its own past its attacks (the Spider Queen's cave family): its kind in CreaturesService
	-- decides them and its kind in CreaturesController draws them. Its rig need not be R6 (no ragdoll: its set's Death).
	IsCreature: boolean?,
	-- The ground speed its Walk clip is made for (studs a second): the clip is played faster to match its speed, so its
	-- feet do not slide. nil: at its own rate.
	WalkClipSpeed: number?,
	-- It comes on in a zigzag: up to Degrees either side of its way, a full swing every Seconds, each body on its own
	-- beat, straight once within Straight studs of its target.
	Weave: { Degrees: number, Seconds: number, Straight: number }?,
	-- It climbs out of the floor as it arrives: its set's Spawn clip plays, this long, and it stands unstaggered until
	-- the clip's settle into its Idle, where its walk or a blow takes over (EnemiesService.Spawn). nil: it drops in.
	RiseSeconds: number?,
	-- How long it takes to go back under the floor when a body stuck behind the crowd is taken round it to climb out
	-- again on the thin side (RoundService, crowdFlow): its set's Burrow clip, which ends with it under the floor; with
	-- none it sinks straight down. nil: EnemiesCore.BURROW_SECONDS. Only a body RiseSeconds brings out goes under.
	BurrowSeconds: number?,

	-- Rounds (RoundCore): first round it can appear in and how often it is drawn against the others. A boss is never
	-- drawn: RoundCore adds it to every BOSS_EVERY-th round.
	IntroRound: number,
	SpawnWeight: number,
	-- The most of it a draw leaves standing at once (EnemiesService.Room): past it the draw's commonest type comes in its
	-- place. For a big body whose move takes the whole of a player's eye, or whose drawing a phone feels in numbers.
	MostAlive: number?,
	IsBoss: boolean?,
	-- The type (an EEnemiesIds) it is another version of, for a boss a mission changes (the Broken and the Crystal T-Rex):
	-- the orders, the drops and the titles go by that one (DataCore.KindOf); its card on the index and its kills there are
	-- its own (IndexCore). nil: a type of its own.
	VersionOf: number?,
	-- It comes on set rounds (SpawnWeight 0); nil for one the waves draw.
	Visits: TEnemyVisits?,
	-- What a gun hits instead of the one AimShape cylinder: a long body whose head and tail are far from its feet.
	-- Studs at the size it is played, in its own frame. nil: the AimShape.
	AimPieces: { TEnemyAimPiece }?,
	-- The maps it comes on (MapsCore names), for the draw and the lobby's index; nil for every map.
	Maps: { string }?,
	-- The boss (an EEnemiesIds) whose fight is the only place it comes in: the lobby's index asks for it once that boss
	-- can be met (IndexCore). Nil for one waves are drawn from.
	ComesWith: number?,

	-- Gold its killer earns (GDD 17), before the round's scaling.
	GoldDrop: number,
	-- The shards its kills drop (the Mutation Lab's brews, the black market's prices); nil for none.
	Shard: TEnemyShard?,

	-- Clips under ReplicatedStorage.Animations.Enemies.<AnimationSet>: Idle, Walk, and each attack's AnimationName
	-- ("Attack" when it has none). A set rather than a clip per enemy: every R6 zombie shares one (tools/rig), since
	-- its clips key rotations only and play on any size. A kill ragdolls (EnemiesController), unless the set has a
	-- Death clip: then the body plays it and stays where it fell until it sinks.
	AnimationSet: string,
	-- The clip of its set it stands in, in place of `Idle`: a second body on another's set that holds itself its own way.
	IdleName: string?,
	-- A boss's fight past its attacks (BossService, BossController); nil for an ordinary body.
	Boss: TEnemyBoss?,
	-- Its legs are stood and walked by the game's IK (Client/Utils/spiderLegs) wherever its Idle is all it plays: no
	-- walk clip, each foot steps onto the floor where it is.
	HasLegIK: boolean?,
	-- Its own Highlight lit in this colour while it lives (a guard's glow), at BossesCore.GLOW_TRANSPARENCY. Never a
	-- Highlight of its own (EnemiesCore.MAX_ALIVE).
	Glow: Color3?,
	-- Its picture on the Index as IndexController/Picture draws it standing at rest, rendered (Assets/ui/rendered/live),
	-- and its silhouette there in white (tinted while unknown); EIcons names. Every enemy the Index shows has both.
	IndexIcon: string?,
	IndexSilhouette: string?,
	-- Its own voice, on top of the impact palette every enemy shares (Client/Utils/enemyImpacts). nil: the palette
	-- alone.
	Sounds: TEnemySounds?,
	-- What it is made of, for what a blow knocks off it (Client/Utils/enemyImpacts). Repaint the model and these change
	-- with it. nil: grey stone.
	Pieces: TEnemyPieces?,
	-- A body full of treasure an event brings on (EventsService): it runs from the players instead of fighting, spills
	-- its loot as it is hurt and splits the rest by damage when killed, unless it digs out first. Never drawn into a
	-- wave.
	Treasure: TEnemyTreasure?,
	-- An event's thing rather than a monster (the Cursed Totem, EventsService): drawn by its event's own controller from
	-- a plain model, never as a rig (so no Highlight of its own), never moved, never in the lobby's index (its kill is
	-- never counted, so the index could never be completed). Never drawn into a wave.
	IsProp: boolean?,
	-- Part of the map from the start (a map's crystals, MapCrystalsService), not of the fight: a blow aimed at it or landing
	-- on it hurts it as any body, and nothing that picks a target for itself (the aim assist, a homing shot, a chain, a
	-- statue) picks it. Out of EnemiesService.GetCount and its cap (Tags.Scenery).
	IsScenery: boolean?,
	-- It stands where it is put (a giant in his pool, a hand of his on its edge): the crowd's code never moves it, not even down.
	IsFixed: boolean?,
	-- Only a player standing within this many studs of it (flat) can hurt it (the treasure hunt's mounds,
	-- EventsService/Kinds/Hunt): a blow from farther, or from nobody, is refused and EnemiesService.OnOutOfReach told.
	HitReach: number?,
	-- A straight shot aimed on it or near it goes into it round anything in its way, ahead of every monster, while it
	-- can be hurt (no Components.Immunity): the Crusher's button, high over a crowd and behind its own press. Its first
	-- aim piece is what is aimed at. The client pulls the aim to it only while its event says so
	-- (WeaponController.Magnets); the server takes a shot as one into it when the aim lands in that piece
	-- (GunsCore.InPiece, MAGNET_SLACK).
	IsAimMagnet: boolean?,
}

-- What a treasure body carries and how long it runs (TEnemy.Treasure). Its loot is worked out for the wave
-- (RoundCore.GetTreasurePot).
export type TEnemyTreasure = {
	Currency: "Gold" | "Gems",
	-- Seconds it runs before it starts to dig out, then seconds the dig takes: it can still be killed in the hole.
	RunSeconds: number,
	DigSeconds: number,
	-- Its glow, outline, glints and the light of its payout.
	Color: Color3,
	-- The banner's words as it comes on, and the name the HUD and the overhead readout use.
	Title: string,
}

-- One upright cylinder of a long body's aim (TEnemy.AimPieces): its centre this far ahead of the feet (negative
-- behind), from Bottom to Bottom + Height above them.
export type TEnemyAimPiece = {
	Ahead: number,
	-- Studs to its left; nil: none.
	Left: number?,
	Bottom: number,
	Height: number,
	Radius: number,
}

-- A boss's fight past its attacks. Every time is seconds into its own clips (the kit's anim/clips.json), which the
-- server times its blows by (its attacks' stretched by its Tempo) and the client plays to match.
export type TEnemyBoss = {
	-- The intro's title card.
	Title: string,
	Subtitle: string,
	-- Its picture on the boss bar and wherever a boss is shown (an EIcons name).
	Icon: string,
	-- Its pace by its health: every wind-up, clip, cooldown and rest takes TempoStart times as long at full health and
	-- TempoEnd times at none, straight in between (BossesCore.Tempo), so it opens slow to read and ends fast.
	TempoStart: number,
	TempoEnd: number,
	-- Its wind-ups and clips never go faster than this (BossesCore.WindupTempo): a warning shorter than a reaction
	-- and the run out of it is no longer a dodge. Cooldowns and rests still go down to TempoEnd, so the end of the
	-- fight is harder by coming more often, not by coming faster than anyone can answer.
	WindupTempoMin: number,
	-- Seconds after it comes on (the intro over) before its first attack: room to see it and spread out.
	OpeningSeconds: number,
	-- Degrees a second it turns while it walks, slowing until it faces the way it goes: a body this long cannot spin
	-- on the spot, so a player can get round to its tail.
	TurnRate: number,
	-- Its body round Root, for what it runs into: the snout this far ahead, the flanks this far either side.
	BodyFront: number,
	BodyHalfWidth: number,
	-- Seconds without reaching anyone (its target farther than its closest attack) before a Charge needs no MinRange.
	ChaseSeconds: number,
	-- Seconds its target has stood where it cannot walk before it Dives.
	StrandedSeconds: number,
	-- The arcs Facing reads, in degrees off its nose (Front inside FrontArc, Behind outside 180 - RearArc), and the
	-- distance under which a target counts as under the body whatever its angle.
	FrontArc: number,
	RearArc: number,
	UnderRadius: number,
	-- Charge: the wind-up's clip length is the attack's Delay; the skid bleeds the run's speed off over SkidStop and
	-- the body stands in it until SkidLength; a chained charge turns round over TurnLength.
	SkidStop: number,
	SkidLength: number,
	TurnLength: number,
	-- Dive: under the floor from DiveUnder into DiveSink's clip (DiveSinkLength long); it runs under at about DiveSpeed;
	-- DiveRise's clip bursts through the floor at DiveRiseImpact and lasts DiveRiseLength; then ReassembleLength.
	DiveUnder: number,
	DiveSinkLength: number,
	DiveSpeed: number,
	DiveRiseImpact: number,
	DiveRiseLength: number,
	ReassembleLength: number,
	-- The walk's and the Charge loop's ground speeds in their clips (studs a second): each is played at the body's
	-- speed over it (BaseMovementSpeed, the Charge attack's Speed), so the planted feet hold.
	WalkSpeed: number,
	ChargeSpeed: number,
	-- Seconds into the Walk clip each foot lands (left, right), for its steps' weight.
	WalkSteps: { number },
	-- The Charge loop's.
	ChargeSteps: { number },
	-- The Death clip: on the floor at DeathDown, and lasting DeathLength (then held on its last frame).
	DeathDown: number,
	DeathLength: number,
	-- A Pounce's clips: PounceCrouch leaves the floor at PounceLeave; PounceAir is the whole flight in
	-- PounceFlightLength, played over the leap's own seconds; PounceLand lasts PounceLandLength from the landing.
	PounceLeave: number?,
	PounceFlightLength: number?,
	PounceLandLength: number?,
	-- A Brood's clips: BroodRise shoots its line up at BroodShoot and is out of reach from BroodUp, lasting
	-- BroodRiseLength; BroodDrop lands at BroodLand and lasts BroodDropLength. Its line hangs from BroodThread over
	-- Root (its own frame, studs).
	BroodShoot: number?,
	BroodUp: number?,
	BroodRiseLength: number?,
	BroodLand: number?,
	BroodDropLength: number?,
	-- Its BroodWeb clip throws the web it winds this long in, as the web's warning shows.
	BroodWebThrow: number?,
	BroodThread: Vector3?,
	-- What a gun hits of it while it hangs shielded on its line (its own frame, studs, as TEnemy.AimPieces): there the
	-- shot lands on the shield. nil: nothing reaches it up there.
	BroodAimPieces: { TEnemyAimPiece }?,
	-- Its spinnerets, in the Tail bone's frame (studs): where its line and its globs come out.
	Spinnerets: Vector3?,
	-- It walks in darts and holds rather than at one pace (BossService's stepWalk); nil for a plain walk. Only for a
	-- body on leg IK: a walk clip cannot go sideways.
	Skitter: TEnemySkitter?,
	-- With no health left it walks this many times as fast and its web patches last this many times as long, each
	-- growing evenly from 1 at full health. nil: 1. LateWalkScale is for a body on leg IK: no walk clip is sped by it.
	LateWalkScale: number?,
	LatePatchScale: number?,
	-- How it finishes a player killed while it is up; nil for a boss with no such scene.
	Execution: TEnemyExecution?,
	-- The intro (its Intro clip): how long the match is held for it, and its beats.
	Intro: TEnemyBossIntro,
	-- Played instead of the intro where the map holds its fossil heap (BossesCore.FindHeap): its Rebuild clip, which
	-- starts on the heap's pose so the body stands in for the prop with nothing moving. Its beats are
	-- BossIntroController's REBUILD.
	Rebuild: TEnemyBossIntro?,
	-- Its story scenes (EStoryScenes): played as it arrives in place of its Intro, and as it falls in place of its Death
	-- clip. nil: the Intro and the Death.
	EntranceScene: number?,
	EndingScene: number?,
	-- Armor that breaks off it piece by piece, then a bare heart (the Crystal T-Rex); nil for a boss with none.
	Armor: TEnemyArmor?,
	-- Its show at each health line of its goal-changer, its eggs thrown and its swings on a thread, and its Haul (the Red
	-- Queen); nil for a boss with neither.
	Swings: TEnemySwings?,
	-- Which giant of the great pool he is (Server/Utils/coreGiant/Kinds): he never leaves it, and nothing of any other boss's
	-- fight is his. nil for every other.
	Giant: ("Crystal" | "Molten" | "Shattered" | "Core")?,
}

-- A boss's armor: its pieces break in this order as its health passes each line, and with the last one off its heart is
-- bare. A piece is its place in BossesCore.ARMOR.
export type TEnemyArmor = {
	-- The health share each piece breaks at, in that order.
	Lines: { number },
	-- A break's stagger clips' length, and from when to when it lies open.
	StaggerLength: number,
	StaggerDown: number,
	StaggerUp: number,
	-- Its speed and its rests with 0, 1, 2 and 3 pieces off, as shares of its own.
	Speed: { number },
	Rest: { number },
	-- The studs a second its armored and its bare walk clips are made for, and seconds into each its feet land.
	HeavyWalkSpeed: number,
	HeartWalkSpeed: number,
	-- An ambush's clips: when its body is through the floor and when its club lands, coming; when it is gone, going.
	BurstOut: number,
	BurstSlam: number,
	BurstLength: number,
	UnderAt: number,
	UnderLength: number,
}

-- The Red Queen's show (Server/Utils/redQueen), a value a quarter where there are three: seconds, off her clips
-- (Assets/models/Bosses/Spider/story/fight/clips.json).
export type TEnemySwings = {
	-- When each of a quarter's eggs bursts (BossesCore.RED_EGGS) in its EggBurst clip, how long that is, and how many times
	-- as long as authored it is played.
	Bursts: { { number } },
	BurstLength: number,
	BurstTempo: { number },
	-- Up her thread, seconds in all, and the share of them her feet are still on the floor. How long a pass is after it goes
	-- by its lane (BossesCore.SwingSeconds).
	ThreadUp: { number },
	ThreadLeaves: number,
	-- Down off her thread: how long she lies dazed once she is at rest, and her GetUp clip.
	Daze: number,
	GetUp: number,
	-- How long the burst eggs take to swell back.
	EggsGrow: number,
	-- Her rests and cooldowns with 0, 1, 2 and 3 quarters gone, as shares of her own.
	Rest: { number },
	-- Her Haul clip: her first heave, and her threads letting go of what they dragged in.
	Pull: number,
	LetGo: number,
}

-- A walk in darts: Dart times its speed for DartSeconds (fewest, most), then Hold times it for HoldSeconds, facing
-- its target. With its target within Range studs on its level a dart goes round them, Circle degrees off the straight
-- line (now and then Lunge degrees, to close), and BackOff degrees off it when they are nearer than Near.
export type TEnemySkitter = {
	Dart: number,
	DartSeconds: { number },
	Hold: number,
	HoldSeconds: { number },
	Range: number,
	Near: number,
	Circle: number,
	Lunge: number,
	BackOff: number,
}

-- A boss finishing a player killed while it is up (BossService's executions, PlanBosses.md). Its two endings are a
-- clip each, ExecuteKill and ExecuteEscape, the same frame for frame up to Trigger, so the one playing is swapped
-- for the other anywhere before it. Seconds are the clips'. A frame is an R6 Torso's CFrame against the boss's Root
-- (+X its left, +Z ahead): the clips carry the body on the rig's `Victim` bone.
export type TEnemyExecution = {
	Trigger: number,
	-- The server settles the ending this long before Trigger: no client can know it, so it has to reach them first.
	Lock: number,
	KillLength: number,
	EscapeLength: number,
	-- The body as it lies waiting, which is the clips' first frame.
	Lie: CFrame,
	-- The kill: the boss gets Heal of its max health back at HealAt, and the body's pile lies on Land from LandAt.
	Heal: number,
	HealAt: number,
	LandAt: number,
	Land: CFrame,
	-- A body eaten (the T-Rex): it is gone down the throat at Gone, and its bricks are hacked back out of the mouth
	-- at Spit, onto Land.
	Gone: number?,
	Spit: number?,
	-- The escape: the player's feet are down at Landing and they stand on Stand from StandAt.
	Landing: number,
	StandAt: number,
	Stand: CFrame,
	-- An escape with the player's gun (the Spider Queen): out at Draw, fired at each of Shots, the blades open at Free.
	Draw: number?,
	Shots: { number }?,
	Free: number?,
	-- Inside its mouth, in its Head bone's frame: where the shots go in, or the bricks come out.
	Mouth: Vector3,
	-- The body crawls on into the scene until the first of these (the scene's clock) and is the rig's `Victim`
	-- bone's from the second; nil: 0.35 and 0.75.
	Take: { number }?,
	-- It does not go to the body: it brings the body to where it stands.
	Snare: TEnemySnare?,
	-- A blow of its fight landed in the scene, so players near the body still have something to dodge: the attack
	-- whose clip is Attack, its warning shown as the scene starts and landing At seconds in, on Spot (the boss's frame).
	Stamp: { At: number, Spot: Vector3, Attack: string }?,
}

-- A body brought to the boss on a line (the Spider Queen): a net thrown from its spinnerets (its ExecuteWeb clip,
-- let go at Spit, in the air by its distance as its Brood's web is), then a line spat onto it and hauled in. The
-- scene starts Haul seconds after the net lands. It throws from Reach studs off the body when it has to move, and
-- from where it stands when the body will be between Near and Far studs ahead on a clear level line.
export type TEnemySnare = {
	Spit: number,
	Haul: number,
	Near: number,
	Reach: number,
	Far: number,
}

export type TEnemyBossIntro = {
	-- The clip's length, and how far ahead of where it ends (Root) the frame of its camera keys stands
	-- (BossesCore.INTRO_SHOTS: the delivered RootPart's ground point, in studs at the size it is played).
	Length: number,
	ShotsAhead: number,
	-- Seconds the clip holds its first frame before it runs, the scene opening on it (BossesCore.IntroClock: the
	-- clock is negative until then); nil: none.
	Still: number?,
	-- The T-Rex's beats (BossIntroController's own for any other): feet landing in the walk-in (seconds into the clip,
	-- the side "l" or "r"), the stomp, the roar, the chomp.
	Steps: { { Time: number, Side: string } }?,
	-- When the neck's hunt starts: its sound (Sounds.Bosses.TRex.Hunt) is one file played from there.
	Hunt: number?,
	Stomp: number?,
	StompSide: string?,
	-- The clip slows to BossesCore.ROAR_SPEED here (BossesCore.IntroClock); nil: never.
	Roar: number?,
	Chomp: number?,
	-- The clip ends settled into the Idle: its last frame is the Idle clip's frame at this time, where the Idle takes
	-- over with nothing left to blend.
	IdleAt: number,
	-- His entrance is one of the giants' scenes (the Game place's giantScenes, by its name): its lens, light, slow motion and length, in place of
	-- INTRO_SHOTS, Roar and End.
	Scene: string?,
	-- The cutscene's clock when the view is handed back: clip seconds, running on past Length while the body idles.
	-- BossesCore.IntroSeconds turns it into real time (the roar's slow motion included).
	End: number,
}

-- The shards an enemy's kills drop: their type (Data/Shards: what it does in a horde, never who it is, so a new enemy
-- takes a type that is there), and the chance one kill drops one for its killer (a boss's drops for everybody in the
-- match, each on their own roll).
export type TEnemyShard = {
	Type: number,
	Chance: number,
}

-- A type of shards (PotionsCore): the run upgrades a brew of it adds, how many one brew takes, and its colour
-- wherever it is drawn. `Name` is its save key (TMutation.Energy) and its word on every screen.
export type TShard = {
	Id: number,
	Name: string,
	-- false keeps it from players (DataCore's All).
	Enabled: boolean,
	Upgrades: { number },
	Cost: number,
	Color: Color3,
	-- Its own picture (an EIcons value), rendered from the model a kill throws (ReplicatedStorage.Models.Shards).
	Icon: string,
}

-- What a monster is made of. **It breaks as a toy of a dry material, never as a body**: nothing red comes off one, no limb and
-- no head (the game's age rating rests on it).
export type TEnemyPieces = {
	-- What its voxels and dust are of (enemyImpacts' MATERIALS), and their hue where it has one of its own.
	Of: "Bone" | "Ember" | "Stone" | "Linen" | "Cloth" | "Metal" | "Crystal" | "Silk" | "Clay" | "Earth",
	Hue: Color3?,
	-- Its stud bricks' colours, each one a player sees on it, from its feet up: a body that bursts throws each from its own height.
	Bricks: { Color3 },
	-- The colour it is known by, which the one big brick an overkill throws is in; by look (TEnemy.Looks) where one differs.
	Hero: Color3,
	LookHeroes: { [string]: Color3 }?,
}

-- Names under ReplicatedStorage.Sounds.<Group>, each one clip or a folder of takes to roll. Each is optional and a
-- missing one is silence (or the palette, for Hit), so a type can be wired before its clips exist.
export type TEnemySounds = {
	Group: string,
	-- The crowd's groan, from one visible body at a time on a shared timer, never a timer per body.
	Idle: string?,
	-- The wind-up (Enemies.AttackStarted), so it warns while the blow can still be answered.
	Attack: string?,
	Hit: string?,
	Death: string?,
	-- Not a body (a dirt mound): its kill plays no palette, only its own Hit and Death.
	IsBloodless: boolean?,
}

-- The one rarity ladder of guns, classes, equipment, potions and run upgrade cards, lowest first: ERarities's keys.
export type TRarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic"

-- How the arms hold it, first and third person (ViewmodelController, BodyPoseController).
-- "Book": a grimoire, floating over the right palm, the left hand casting (Client/Utils/eyeBookMotion), never a gun's hold.
-- "Melee": swung in the right hand, posed by its own code (Client/Utils/spatulaMotion); its Handle carries a `Tip`,
-- never a Muzzle, so no gun hold takes it.
-- "Throw": thrown from the right hand, posed by its own code (Client/Utils/flaskMotion); a `Tip` as "Melee".
-- "Cast": a ball floating over the open right palm, pushed out of it, posed by its own code
-- (Client/Utils/fireballMotion); a `Tip` as "Melee".
-- "Cannon": a fat cannon on the right shoulder, its back beside the head (the Laser Cannon): the Launcher's carry with
-- the barrel's line further out and higher, and the body turned further off the aim, so its pack clears the head.
-- "Shark": the Shark Launcher on the right shoulder, carried as "Cannon" in third person; first person it is drawn
-- smaller, lower and further right, so the shark's fin stands clear under the crosshair and its cylinder is cut by the
-- corner.
-- "Frog": the Frog Launcher on the right shoulder, carried as "Cannon" in third person, tipped up the way its toad
-- leaps; first person it is drawn lower, further right and tipped up, so the toad sitting in its dish shows under the
-- crosshair.
-- "Staff": held upright in the right hand, cast from its head, posed by its own code (Client/Utils/staffMotion); a
-- `Tip` as "Melee", where its bolts leave.
-- "Cup": a dice cup held mouth up in the right hand, shaken and slammed forward, posed by its own code
-- (Client/Utils/diceMotion); a `Tip` as "Melee", at its mouth.
-- "Shoulder": a box carried on the right shoulder in one hand under it, posed by its own code
-- (Client/Utils/boomboxMotion); a `Tip` as "Melee".
-- "Guitar": slung across the body, the left hand on the neck and the right strumming, posed by its own code
-- (Client/Utils/guitarMotion); a `Tip` as "Melee", on the strings under the strumming hand.
-- "Whip": a bullwhip carried coiled in the right hand and cracked down the aim, its lash's bones turned by its own code
-- (Client/Utils/whipMotion); a `Tip` as "Melee", where the lash leaves the handle.
-- "Axe": a great axe carried at the ready in both hands and chopped across the front, posed by its own code
-- (Client/Utils/axeMotion); a `Tip` as "Melee", at its spike.
-- "Skull": a long staff carried upright in one hand and planted by its foot, its skull's jaws at the crowd, posed by its
-- own code (Client/Utils/skullStaffMotion); a `Tip` as "Melee", between its fangs.
-- "Swing": a plain melee weapon (TGun.Swing: the Knight Sword, the Mace, the Spear) in one hand or both, swung by its own
-- keys (Client/Utils/meleeKinds on Client/Utils/meleeMotion); a `Tip` as "Melee".
-- "Special": a melee weapon with a way of its own (TGun.Spell "Special": the Yo-Yo, the Boxing Gloves, the Frying Pan, the
-- Katana, the Vacuum, the Lawn Mower, the Jackhammer, the Scythe, the Dragon Claw), posed by its own motion (SpecialMeleeController,
-- Client/Utils/meleeKinds); a `Tip` as "Melee".
-- "Puppet": a heart floating over the open right palm while the free left hand pulls a giant's strings (the Giant Hands), posed
-- by its own code (Client/Utils/giantHandsMotion); a `Tip` as "Melee".
-- "Rock": a rock floating over the open right palm raised beside the body, heaved down the aim, posed by its own code
-- (Client/Utils/boulderMotion), the rock drawn by its own effects (Client/Utils/boulderFx); a `Tip` as "Melee".
export type TGunHold =
	"Rifle"
	| "Pistol"
	| "Heavy"
	| "Launcher"
	| "Cannon"
	| "Shark"
	| "Frog"
	| "Rock"
	| "Book"
	| "Melee"
	| "Throw"
	| "Cast"
	| "Staff"
	| "Shoulder"
	| "Cup"
	| "Guitar"
	| "Whip"
	| "Axe"
	| "Skull"
	| "Swing"
	| "Special"
	| "Pair"
	| "Puppet"

-- Another look for a gun: its own model, with its own grips and effect kit; every number stays the gun's. A player
-- picks one of those owned per gun on the weapons screen (TProfile.Loadout.Skins, SkinsOwned) and holds the gun's
-- own record in that look (GunsCore.Look).
export type TGunSkin = {
	-- Shown on the gun, and the key saved in the profile: changing it renames it in every save.
	Name: string,
	-- In the gun's own rarity folder.
	ModelName: string,
	-- Its model rendered (TGun.Icon's).
	Icon: string,
	IsPixelArt: boolean?,
	Hands: { Right: Vector2, Left: Vector2 },
	Barrel: number,
	-- Its model's own, as the gun's (TGun's).
	FlashOffset: Vector3?,
	CasingPort: Vector3?,
	-- The donors' gold, which every gun has as its last skin (DataCore adds it, no data file writes it): the gun's own
	-- model in gold maps (GunsCore.GetModel), so its kit and its sounds stay the gun's.
	IsGold: boolean?,
}

-- How a lobbed shot (TGun.Lob) flies: studs/s² it falls, seconds it hangs in the air on top of its time over the
-- ground (a short lob still arcs), the share of its speed into a surface it keeps off it on the bounce and the share
-- along it, and seconds from the bounce to the blast at most. A Bounce of 0 never bounces: it stops on the first
-- surface it meets (a flask breaking).
export type TGunLob = {
	Gravity: number,
	Hang: number,
	Bounce: number,
	Slide: number,
	Fuse: number,
}

-- A gun that shoots no bullet: its shots are dealt by WeaponService/Spells/<name>.
export type TGunSpell =
	"Eye"
	| "Smack"
	| "Flask"
	| "Fireball"
	| "Dice"
	| "Beat"
	| "Strum"
	| "Drum"
	| "Crack"
	| "Chop"
	| "Harpoon"
	| "Skulls"
	| "Shark"
	| "Boulder"
	| "Frog"
	| "Blob"
	| "Hands"
	| "Swing"
	-- Dealt by its own rule (Core/MeleeRules/<ModelName>), the same one in the match, the range and the tools.
	| "Special"

-- A plain melee weapon's swing (TGun.Spell "Swing", MeleeCore): "Arc" cuts everything Reach studs out within Width degrees
-- either side of the aim, "Circle" falls on a circle Width studs wide (its radius) Reach studs ahead, "Line" stabs through
-- everything Reach studs down the aim within Width studs of it. HitAfter seconds after the press, where its motion has it.
export type TGunSwing = {
	Shape: "Arc" | "Circle" | "Line",
	Reach: number,
	Width: number,
	HitAfter: number,
}

-- What a weapon's damage is (TGun.Kinds): a piece can favour a kind (its damage passive, PassivesCore.KIND_DAMAGE) and
-- lay a debuff on that kind's hits (TEquipmentMark).
export type TDamageKind =
	"Bullet"
	| "Blast"
	| "Fire"
	| "Poison"
	| "Lightning"
	| "Sound"
	| "Melee"
	| "Beam"
	| "Arcane"
	| "Ice"

-- One stat a player's match reads, summed from every source (the run cards, potions, equipment and sets: PassivesCore,
-- the server's Utils/passives). A share is a fraction (0.1 is +10%); MaxHealth and Regeneration are health points,
-- Lifesteal health a kill, Pierce, Pellets and Charge whole counts.
export type TPassive =
	"MaxHealth"
	| "Armor"
	| "Regeneration"
	| "Lifesteal"
	| "WalkSpeed"
	| "Damage"
	| "FireRate"
	| "CritChance"
	| "CritDamage"
	| "BossDamage"
	| "BulletDamage"
	| "BlastDamage"
	| "FireDamage"
	| "PoisonDamage"
	| "LightningDamage"
	| "SoundDamage"
	| "MeleeDamage"
	| "BeamDamage"
	| "ArcaneDamage"
	| "IceDamage"
	| "Area"
	| "Pierce"
	| "Pellets"
	| "Shove"
	| "ShotSpeed"
	| "Duration"
	| "Charge"
	| "Haste"
	| "UltimateCharge"
	| "Discount"
	| "KillGold"
	| "Gems"
	| "JackpotChance"
	| "DropLuck"
	| "DefenseHealth"
	| "FreshDamage"
	| "PoisonRamp"

-- What a hit can leave on a body (DebuffsCore, DebuffsService). No debuff holds a body still (PlanWeapons.md section 2).
--   Burn     Strength of the blow that lit it, every second, for Seconds; a new hit keeps the hotter fire.
--   Poison   a stack a hit up to DebuffsCore's cap, each Strength of the body's max health a second, for Seconds.
--   Chill    each hit Strength of the way to chilled through, the body slower the more; through, it is Brittle.
--   Shock    each hit Strength of the way to full; full, a strike branches from it to the bodies round it.
--   Curse    Strength stacks a hit, each 5% more damage taken from everybody, for Seconds.
--   Execute  a body left under Strength of its max health by a hit dies at once (never a boss).
export type TDebuff = "Burn" | "Poison" | "Chill" | "Shock" | "Curse" | "Execute"

export type TDebuffMark = {
	Debuff: TDebuff,
	Strength: number,
	-- How long it lasts with no hit to keep it up: DebuffsCore's own when nil.
	Seconds: number?,
	-- A Burn that travels (the Flare Gun's), in studs between feet, its fire always the same fire with the time it has
	-- left, so it ends when the first one would: it catches every body this close to a burning one on each tick
	-- (`Catch`), and a body that dies burning, or to the blow that lit it, passes it to the nearest body this close that
	-- is not burning (`Spread`).
	Catch: number?,
	Spread: number?,
}

-- A thunder strike called down from the sky (TGun.Strike) every `Every`-th shot, where the shot stops (on the floor
-- under it): `Delay` seconds after the shot (the staff raised), everything within `Radius` studs of it across the floor
-- takes `Share` of the shot's damage (a crit's included) and is shoved `Knockback` studs out of it. Its sounds are bags
-- under Sounds.Guns: `Sound` where it lands, `CallSound` on the holder as the staff is raised (built to peak as it
-- lands), `ReadySound` on the holder once the next shot is the strike.
export type TGunStrike = {
	Every: number,
	Delay: number,
	Radius: number,
	Share: number,
	Knockback: number,
	Sound: string?,
	CallSound: string?,
	ReadySound: string?,
}

-- A bolt's jumps (TGun.Chain): how many bodies it goes on to after the one it stops in, how far (studs) each may be
-- from the last, and the share of the shot's damage each takes (a crit's included). `Sound` (a bag under Sounds.Guns)
-- plays on each jump.
export type TGunChain = {
	Jumps: number,
	Radius: number,
	Share: number,
	Sound: string?,
}

-- A bolt that sticks where it stops and blows a moment later (TGun.Stick, the Hand Crossbow's, CrossbowCore): the
-- body it goes into takes the shot's Damage at once, then `Fuse` seconds after the FIRST of a shooter's bolts went into
-- that body every one of them in it blows as one: the body takes `Damage` a bolt, everything else within the blow's
-- radius GunsCore's SPLASH_SHARE of it, and each survivor is shoved `Knockback` studs out of it. The radius is
-- `Radius` for one bolt, `RadiusPerBolt` more for each after it, counted up to `MaxBolts`. A bolt in a wall or the
-- floor blows alone where it is; a body killed meanwhile blows where it fell.
export type TGunStick = {
	Fuse: number,
	Damage: number,
	Radius: number,
	RadiusPerBolt: number,
	MaxBolts: number,
	Knockback: number,
}

-- What a thrown flask leaves where it breaks (TGun.Spell "Flask", FlaskCore): a puddle Radius studs across the floor
-- for Seconds, and each FlaskCore TICK every body standing in it takes Damage. A body in two puddles takes one.
export type TGunPuddle = {
	Radius: number,
	Seconds: number,
	Damage: number,
}

-- A harpoon that carries what it skewers (TGun.Spell "Harpoon", the Harpoon Gun's, HarpoonCore): every body on its line
-- takes the shot's Damage as the harpoon reaches it, and the first `Most` that live ride the shaft to where it stops (the
-- first wall or floor on its line, a boss, or its Range). There it slams: every body within `Radius` studs of the stop,
-- `RadiusPerBody` more for each it carried, takes `Slam` times Damage and `PerBody` more for each it carried, and each
-- survivor is shoved `Knockback` studs out of it (TGun.Knockback). It flies `Speed` studs a second until it meets a body,
-- then drags its load at HarpoonCore's DRAG_SPEED. One is out at a time: the next shot waits for it to be reeled home
-- (HarpoonCore.HomeAfter), the gun's FireInterval being the least between two.
-- A shark launched at the aim (TGun.Spell "Shark", the Shark Launcher's, SharkCore): it leaves at `Speed` studs a second,
-- slowing, and arcs down nose first into the ground where it was aimed, biting every body it flies through for
-- `PassShare` of Damage, and its dive bites everything within SplashRadius for Damage, tossing the survivors out of it by Knockback (TGun.Knockback). Every
-- SharkCore GIANT_EVERY-th shot is the giant shark.
export type TGunShark = {
	Speed: number,
	PassShare: number,
}

export type TGunHarpoon = {
	Speed: number,
	Most: number,
	Slam: number,
	PerBody: number,
	Radius: number,
	RadiusPerBody: number,
}

-- A pair (Hold "Pair"). IsSplit: the right hand shoots what is aimed at, the left the body next nearest to the aim. WindUp: seconds the
-- trigger is held before the first round leaves barrels that were still. SweepDeg, SweepSeconds: the two streams open that far either side of the aim and
-- close on it again, over and over (on a boss they stay closed).
export type TGunPair = {
	IsSplit: boolean?,
	WindUp: number?,
	SweepDeg: number?,
	SweepSeconds: number?,
}

export type TGun = {
	Id: number,
	-- What players read: plain words a kid knows (CLAUDE.md, "Data"). Also the key saved in the profile
	-- (TProfile.Loadout) and what ShopCore and DailyRewardsCore name a gun by: a rename changes them too.
	Name: string,
	-- false keeps it from players (DataCore's All); the console and what already holds it still reach it.
	Enabled: boolean,
	-- ReplicatedStorage.Models.Guns.<rarity folder>.<ModelName> (GunsCore.GetModel).
	ModelName: string,
	-- Its model as GunPicture draws it level in a square box, rendered (Assets/ui/rendered/live): every still picture of
	-- it (GunPicture.Gun, which sizes and turns it as a lean and a box would); an EIcons name.
	Icon: string,
	Rarity: TRarity,
	-- Its loadout slot, 1-4.
	Tier: number,
	Price: number,
	-- What its damage is: the first kind the whole shot's, a second one the part PartScale says.
	Kinds: { TDamageKind },
	-- Debuffs its hits leave on what they hit (DebuffsService); a worn piece adds its own by kind (PassivesCore.Shape).
	Marks: { TDebuffMark }?,
	-- The shop bundle (ShopCore) that is the only way to get it: never sold for Gems, a day's prize or featured.
	Bundle: string?,
	-- A daily reward's prize (DailyRewardsCore) and the only way to get it: never sold for Gems, featured or in a bundle.
	IsDailyPrize: boolean?,
	-- Free to Roblox Plus members, who claim it on the weapons screen (Loadout.Claim) and keep it: the only way to get
	-- it, never sold for Gems, a day's prize, featured or in a bundle. Its Price is only its worth (its levels' costs).
	IsPlus: boolean?,
	-- The free rewards' prize for doing every step (FreeRewardsCore) and the only way to get it: never sold for Gems, a
	-- day's prize, featured or in a bundle. Its Price is only its worth (its levels' costs).
	IsFreeReward: boolean?,
	-- Sold only at the black market (BlackMarketCore), for shards in a cocoon or for Robux any time: never sold for
	-- Gems, a day's prize, featured or in a bundle. Its Price is only its worth (its shards' and its levels' costs).
	IsBlackMarket: boolean?,
	-- The achievement (AchievementsCore's Name) that gives it. Without IsBlackMarket it is the only way to get it: never
	-- sold for Gems or shards, a day's prize, featured or in a bundle, and its Price only its worth (its levels' costs, the
	-- Gems it pays whoever has it already).
	Achievement: string?,
	-- A shot's damage, split between its pellets.
	Damage: number,
	FireInterval: number,
	-- Seconds a shot charges before it fires (the Freeze Ray's): the trigger held begins it, let go before it ends it
	-- fizzles, and the client fires as it ends (WeaponController). Inside FireInterval: held, a charge begins that long
	-- before the next shot is allowed, so the shots stay FireInterval apart.
	Charge: number?,
	Pellets: number,
	SpreadDeg: number,
	-- Degrees between neighbouring pellets laid in a flat row across the view (GunsCore.PelletDirections), each
	-- then thrown off its place in the SpreadDeg cone: a gun of fanned barrels.
	FanDeg: number?,
	Range: number,
	-- Added to every enemy's aim shape for this gun's bullets: a fat rocket hits what a sniper round misses.
	HitRadius: number,
	-- The model is scaled to this length (studs) and turned muzzle-forward when the tool is built (buildGunTool).
	Length: number,
	-- The model's long axis points backwards: turn it around.
	IsFlipped: boolean?,
	-- Roll about the barrel, for a model built on its side.
	PitchDeg: number?,
	-- Its picture on a card or the hotbar (GunPicture) seen from this far round its model's own +Z and this far over
	-- it, in degrees (GunPicture.FromModel), instead of side on along its barrel: a book shows its cover. RollDeg
	-- first turns the model's up this far about its +Z, for a model built lying down that is seen standing (the flask).
	PictureView: { YawDeg: number, PitchDeg: number, RollDeg: number? }?,
	-- Its pictures turned this many degrees more in their own plane, the barrel climbing: a long tool reads diagonal.
	PictureTiltDeg: number?,
	-- The model's texture is pixel art uploaded one pixel a texel: each texel is drawn as a crisp square
	-- (GunsCore.GetModel). Without it a small texture is filtered into a blur.
	IsPixelArt: boolean?,
	-- Blast radius where a bullet stops; everything in it takes GunsCore's share of the damage.
	SplashRadius: number?,
	-- Studs a second its shot flies, for a gun whose shot is a thing you watch go (a rocket): the server deals where
	-- it stops when it gets there (WeaponService's projectiles), so the blast the clients draw and its damage land
	-- together. The body it stopped in takes the shot's damage if it is still in the blast; with a SplashRadius and
	-- a Knockback, every survivor in the blast is shoved away from it. Without, a shot lands the moment it is fired.
	ProjectileSpeed: number?,
	-- A shot lobbed on an arc onto the aim (GunsCore.Lob) instead of flying straight: ProjectileSpeed is then its
	-- speed over the ground. It blows where it meets a body; the arena bounces it once, and it blows where it next
	-- meets anything or Fuse seconds after the bounce.
	Lob: TGunLob?,
	-- Bodies a bullet goes on through after the first it hits, each hurt in full, unless PierceKeep says less.
	Pierce: number?,
	-- The share of its damage a shot keeps past each body it goes through (nil: all of it): a beam that burns every
	-- body on its line, the nearest hardest.
	PierceKeep: number?,
	-- A bolt that jumps on from the body it stops in to the bodies near it (WeaponService's chains, the Lightning
	-- Staff's): GunsCore.ChainOrder picks them, each struck GunsCore.Tune.CHAIN_HOP_SECONDS after the one before.
	Chain: TGunChain?,
	-- A thunder strike every few shots (TGunStrike): GunsCore.IsStrike says which.
	Strike: TGunStrike?,
	-- A shot that flies (ProjectileSpeed) and sticks where it stops, blowing a moment later with every other of the
	-- shooter's bolts in the same body (TGunStick): dealt by WeaponService's stuck bolts, drawn by Client/Utils/boltFx.
	Stick: TGunStick?,
	-- A shot drawn as one beam held from the muzzle while its shots keep coming (Client/Utils/laserFx), never a
	-- bullet a shot: a stream of short FireInterval ticks, each dealt as a plain shot down the whole line (Pierce),
	-- that every client joins into one beam (the Laser Cannon's).
	IsBeam: boolean?,
	-- Studs a whole shot shoves a body of Mass 1 that survives it, along the shot (EnemyMovementService.Push); a body
	-- hit by part of the shot is shoved by that part.
	Knockback: number?,
	Hold: TGunHold,
	-- Where each hand closes on the model, first and third person (Utils/gunGrips), as shares of the built gun's box:
	-- X of its length from its back, Y of its height from its bottom. Picked and checked on the gun's side view
	-- (tools/ree/gunsheet.sh).
	Hands: { Right: Vector2, Left: Vector2 },
	-- The moving piece (Client/Utils/gunAction) the left hand holds and goes with: a pump, a break-action's barrels.
	LeftHandOn: string?,
	-- Share of that box's height, from its bottom, where the barrel's axis runs: first person puts every gun's barrel
	-- on the same line under the crosshair, whatever hangs under it or stands on top (a magazine, a scope).
	Barrel: number,
	-- Sound bank nodes under ReplicatedStorage.Sounds.Guns: the shot, and the pump / bolt after it. A gun with no
	-- Sound yet fires silently until its sound round.
	Sound: string?,
	CycleSound: string?,
	-- Seconds from the shot to its CycleSound, for a gun whose piece lands its far end at another time than the pump's
	-- (WeaponController's Tune.CYCLE_DELAY).
	CycleDelay: number?,
	-- A shot that flies (ProjectileSpeed): the sound riding it until it lands, and its blast's sound where it lands
	-- (Client/Utils/gunFx).
	FlightSound: string?,
	BlastSound: string?,
	-- A lobbed shot's (Lob) bounce, played where it bounces over the surface's own impact sound.
	BounceSound: string?,
	-- The last shot's ring when a stream of shots stops: for a gun whose shot takes are cut short so a fast stream
	-- stays a run of hits, the release continuing where they fade (WeaponController's Tune.RELEASE_DELAY).
	ReleaseSound: string?,
	-- Seconds from the last shot to its ring, for a gun whose shots are cut longer than Tune.RELEASE_DELAY (it must
	-- pass the gun's FireInterval, or a held stream rings between shots).
	ReleaseDelay: number?,
	-- A gun with a spinning piece (Client/Utils/gunSpin): a folder holding the barrels' Start, Loop and Stop as they
	-- are driven and let go.
	SpinSound: string?,
	-- Where its flash sits off the muzzle, in the muzzle's space (+Y up), for a model firing from one barrel of a
	-- cluster, which flashes from the cluster's middle; and where its casing leaves (+Z back along the barrel), for a
	-- model with no `Port` attachment. Its look is worked out from the rest (Client/Utils/gunFx's KitFor).
	FlashOffset: Vector3?,
	CasingPort: Vector3?,
	-- false for a gun that keeps its spent cases (a revolver): its kit throws none.
	HasCasing: boolean?,
	-- Camera kick in degrees, when not worked out from Damage (GunsCore.KickDeg).
	RecoilDeg: number?,
	-- How hard the arms jolt, when not worked out from the kick.
	PoseKick: number?,
	-- Camera shake a shot (CameraController.Shake magnitude), when not worked out from the kick; 0 for none.
	Shake: number?,
	-- A spell instead of a bullet (PlanWeapons.md): "Eye" is the Eye Book's (EyeBookCore), a small eye that flies to
	-- the aim, gathers the bodies round it and bursts on them for Damage, every EyeBookCore HOLE_EVERY-th shot the hole,
	-- bursting for HoleDamage. Dealt by its module in WeaponService/Spells on EyeBookCore's beats, drawn by
	-- EyeBookController; no bullet, muzzle flash or tracer. "Smack" is the Spatula's swing (SpatulaCore): what is in
	-- the sector in front takes Damage (a crit as a gun's), the dead are batted away to bowl over the crowd, and every
	-- FLIP_EVERY-th swing is the flip; drawn by SpatulaController. "Flask" is the Potion Flask's (FlaskCore): thrown on
	-- its Lob, it breaks on what it meets, everything within SplashRadius takes Damage (a crit as a gun's) and its
	-- potion's debuff, and it leaves its Puddle, which lays it too; every 8th the big potion; drawn by FlaskController. "Fireball" is the Fireball's (FireballCore): pushed out of the palm, it
	-- flies straight at ProjectileSpeed and bursts in the first body or surface on its line, the body taking Damage
	-- and everything else within SplashRadius the splash's share, the survivors shoved out by Knockback; drawn by
	-- FireballController. "Dice" is the Dice Cup's (DiceCore): two dice tossed out of the cup roll along the floor,
	-- hitting what they roll through, and each blows where it stops by the face it shows; doubles fuse into one giant
	-- die that drops on the spot; drawn by DiceController. "Harpoon" is the Harpoon Gun's (HarpoonCore, TGunHarpoon):
	-- a harpoon that carries what it skewers to where it stops and slams it there; drawn by HarpoonController. "Shark" is
	-- the Shark Launcher's (SharkCore, TGunShark): a shark launched level that bites what it flies through and dives into
	-- the ground at the aim in a bite; drawn by SharkController. "Boulder" is the Boulder's (BoulderCore): a rock bigger
	-- every throw up to the 8th, which goes through its first few bodies and bursts in the next; a press timed as the rock
	-- forms throws it at once, bigger; drawn by BoulderController. "Frog" is the Frog Launcher's (FrogCore): a toad that
	-- leaps onto a body near the aim and hops on from body to body, each landing a squash and a splash round it; every
	-- 6th the giant bullfrog; drawn by FrogController. "Blob" is the Slime Blaster's (SlimeBlasterCore): a blob that flies
	-- over the crowd onto a body and sticks, a body full of them popping onto those round it (SplashRadius), who pop in turn;
	-- drawn by SlimeBlasterController. "Drum" is the Drum Sticks' (DrumCore): each shot strikes the next drum of an unseen kit and a
	-- wave leaves it down the aim, the 7th the skull's ring all round, then a beat of rest; drawn by DrumController.
	-- "Hands" is the Giant Hands' (GiantHandsCore): each shot a giant's hand bursts out of the floor under the aim and slams
	-- down or shuts on what is there, every 6th two that clap (SplashRadius is only how wide the aim looks for a crowd);
	-- drawn by GiantHandsController.
	Spell: TGunSpell?,
	-- A weapon in each hand (Hold "Pair") that does more than shoot by turns.
	Pair: TGunPair?,
	-- A plain melee weapon's swing (Spell "Swing").
	Swing: TGunSwing?,
	Puddle: TGunPuddle?,
	-- "Harpoon"'s numbers (TGunHarpoon).
	Harpoon: TGunHarpoon?,
	-- "Shark"'s numbers (TGunShark).
	Shark: TGunShark?,
	HoleDamage: number?,
	-- Its other looks, and on a record GunsCore.Look hands out, the Name of the one it is in.
	Skins: { TGunSkin }?,
	Skin: string?,
	IsGold: boolean?,
	-- Only on a record PassivesCore.Shape hands out, its holder's passives laid on: what the spells' own numbers
	-- (their Cores' reaches, shoves and slows) are multiplied by, the shots a big move comes sooner, the crit chance and
	-- crit damage added to GunsCore's, and what a second kind's part (the Fireball's splash, the Electric Guitar's pyro)
	-- is multiplied by past the whole shot's.
	AreaScale: number?,
	ShoveScale: number?,
	DurationScale: number?,
	ChargeShots: number?,
	MoreCritChance: number?,
	MoreCritDamage: number?,
	PartScale: number?,
}

-- ============================== Classes ==============================

-- What an ability does, which picks the code that casts it (AbilityService/Kinds) and draws it
-- (AbilityController/Kinds): one module a kind on each side, named as here.
--   Decoy          a doll thrown to a spot: every enemy within Radius of it goes for it until it pops, and the pop
--                  blasts what is round it.
--   FoamCannon     a cone of foam: what it catches is held where it stands and takes more damage.
--   OrbitalCannon  a beam from the sky, called on a spot, then going after a boss or the thickest crowd on its own.
-- Designed, not built yet (PlanAbilities.md): no module on either side, so only the classes screen shows them.
--   BullRush, GhostAxe, Frenzy           the Minotaur's.
--   CorpseLance, GraveGrasp, Doomsday    the Lich's.
--   PotionToss, Cauldron, MidnightRide   the Witch's.
--   StoneWard, Shatter, Awakening        the Gargoyle's: statues dropped as walls, their shards, and their waking.
--   BigBite, SpitterPod, Overgrowth      the Mandrake's: a giant mouth out of the floor, turret plants, a jungle.
export type TAbilityKind =
	"Decoy"
	| "FoamCannon"
	| "OrbitalCannon"
	| "BullRush"
	| "GhostAxe"
	| "Frenzy"
	| "CorpseLance"
	| "GraveGrasp"
	| "Doomsday"
	| "PotionToss"
	| "Cauldron"
	| "MidnightRide"
	| "StoneWard"
	| "Shatter"
	| "Awakening"
	| "BigBite"
	| "SpitterPod"
	| "Overgrowth"
	| "SlimeBall"
	| "BouncePad"
	| "GiantSlime"
	| "FireBreath"
	| "FireTornado"
	| "DragonForm"

-- The fields of TAbility a level can raise.
export type TAbilityStat =
	"Cooldown"
	| "ChargeKills"
	| "Range"
	| "Radius"
	| "Duration"
	| "Blows"
	| "Damage"
	| "BlastRadius"
	| "AngleDeg"
	| "DamageTaken"
	| "BossShare"
	| "Heal"
	| "Health"
	| "Shards"

-- One stat a level sets: its new value, and what the classes screen calls it.
export type TAbilityLevelStat = {
	Stat: TAbilityStat,
	Label: string,
	Value: number,
}

-- One file a record in Data/Abilities; a class lists the ones it plays.
export type TAbility = {
	Id: number,
	Kind: TAbilityKind,
	Name: string,
	-- What it does, in a line, for the lobby's classes screen.
	Description: string?,
	-- Its card's picture rendered (Assets/ui/rendered/live): the match's ability column draws it, and a card drawn
	-- live does when its kind has no model (AbilityPicture); an EIcons name.
	Icon: string,
	-- Run Gold the first cast of a run costs. An ultimate has none: it is paid for in kills (ChargeKills).
	Cost: number?,
	-- What each cast adds to the next one's price, and what each cast adds to that step (AbilitiesCore.CastCost).
	CostStep: number?,
	CostStepGrowth: number?,
	-- Seconds between two casts. An ultimate has none: it fills from kills (ChargeKills).
	Cooldown: number?,
	-- The kills by abilities, in the first ten waves, that fill an ultimate: any other kill charges less, and every kill
	-- less in later waves (RoundCore.GetUltimateCharge).
	ChargeKills: number?,
	-- How far from the caster it reaches (flat studs): the throw, the cone's length, the beam's leash.
	Range: number,
	-- Decoy: how far it draws enemies from. OrbitalCannon: the beam's reach round its middle.
	Radius: number,
	-- Seconds it lasts once it is out: the doll standing, the foam set, the beam burning.
	Duration: number,

	-- Decoy: the blows it takes before it pops, and how long it is in the air. CorpseLance: how many bodies its ring
	-- spears.
	Blows: number?,
	FlightSeconds: number?,
	-- Decoy: the pop's blow on every body within BlastRadius of it (flat studs). CorpseLance: its ring's reach.
	Damage: number?,
	BlastRadius: number?,

	-- FoamCannon: the cone's full width, and what a foamed body's damage is multiplied by.
	AngleDeg: number?,
	DamageTaken: number?,

	-- OrbitalCannon: seconds the mark shows before the beam lands, how fast the beam moves (studs a second),
	-- seconds between its blows, and the share of a boss's max health each blow takes (anything else it overkills).
	TargetSeconds: number?,
	Speed: number?,
	TickSeconds: number?,
	BossShare: number?,

	-- BullRush: Speed is the charge's (studs a second), Duration how long it runs, Radius the heap's half width,
	-- Damage what each body dumped takes before the heap's size is laid on. Range is Speed x Duration at level 1.
	-- GhostAxe: Duration is how long the axe grows, Range and Radius the rectangle's length and half width at full
	-- size, Damage its blow at full size.
	-- Frenzy: Range is how far the leap goes, FlightSeconds how long it is in the air, Radius and Damage the
	-- landing's, Duration how long the frenzy lasts after it. Its caster grows to Size times their own body, gains
	-- BonusHealth of their max health, takes BlowsTaken of every blow, and casts each of their abilities free every
	-- EmpoweredCooldown seconds. BonusDamage and BonusArea are added to their Damage and Area passives meanwhile, so
	-- every weapon grows by them the way it does by a run card's or a worn piece's (PassivesCore.Shape).
	Size: number?,
	BonusHealth: number?,
	BlowsTaken: number?,
	BonusDamage: number?,
	BonusArea: number?,
	EmpoweredCooldown: number?,

	-- CorpseLance: Range is how far round its caster, and round each pile of bones it takes from (any on the field),
	-- its spikes hunt; Damage each spike's, its ring's too (BlastRadius, Blows). It has no Radius.
	-- GraveGrasp: Radius is the palm's reach (the hand is drawn Radius / LichCore.Grasp.HAND_RADIUS times its model),
	-- Speed how fast it slides, Duration how long it slides at the most, Range how far from its caster it looks for
	-- what to come down on, Damage the palm's blow.
	-- Doomsday: Range and Radius are the ray's length and half width, Damage its blow, Duration how long the guards
	-- strike, GuardDamage a guard's swing (a slam is more: LichCore.BLOWS), EmpoweredCooldown how soon Corpse Lance
	-- comes back meanwhile.
	GuardDamage: number?,

	-- PotionToss: Range is how far from the Witch a teammate or monster is reached, Radius how near the crosshair one
	-- must stand to be picked over the most hurt (a teammate before a monster), Heal what a bottle gives back, Damage its splash on every monster within
	-- BlastRadius of the teammate, EmpoweredCooldown how soon it comes back while a
	-- Midnight Ride empowers it (two bottles a throw meanwhile).
	-- Cauldron: Range is how far it is planted, Radius its ring, Duration how long it boils, Heal what it gives back
	-- each second to every teammate in the ring, Damage its boil on each monster in the ring a pulse (each spat back
	-- out past it) and BlastRadius its landing's reach (the landing hits half again as hard).
	-- MidnightRide: Speed is the broom's (studs a second), Duration the ride, Radius the reach of the sparks it rains
	-- (Heal each second to every teammate under them), EmpoweredCooldown Potion Toss's meanwhile. Its first pass heals
	-- every teammate to full.
	Heal: number?,

	-- StoneWard: a statue dropped where it is aimed (Range), its landing hurting and shoving out every body within
	-- BlastRadius by Damage; it then stands as a wall of Health that monsters bite (GargoyleCore.LIMIT a player),
	-- dropping in FlightSeconds (EmpoweredDrop while Awakening empowers it).
	-- Shatter: every statue of its caster's (or, with none, the caster) throws Shards shards at the bodies within
	-- Range of it, Damage each.
	-- Awakening: every statue of its caster's wakes for Duration, swooping onto the thickest crowds within Range of
	-- where it stood, each landing hurting every body within Radius by Damage; Stone Ward is free meanwhile and back
	-- every EmpoweredCooldown.
	Health: number?,
	Shards: number?,
	EmpoweredDrop: number?,

	-- BigBite: roots drag every body within Radius of where it is aimed (Range) into a knot that a giant mouth bites
	-- for Damage (a boss is bitten for BossShare of its health instead), chews and spits out slowed, leaving a pool
	-- that slows for Duration.
	-- SpitterPod: a seed thrown where it is aimed (Range) that sprouts in FlightSeconds (EmpoweredDrop while Overgrowth
	-- empowers it) into a plant of Health that monsters bite and that spits thorns of Damage at the bodies within
	-- Radius of it (BogCore.Pod: more of them, quicker and harder as it is fed Gold); aimed at one of its own, the cast
	-- feeds it a level instead.
	-- Overgrowth: the jungle round its caster, every Spitter Pod of theirs mended and spitting twice as fast for
	-- Duration, Spitter Pod free and back every EmpoweredCooldown meanwhile.

	-- DragonForm: Range is how far the pass burns the floor, Radius how far to either side of its foot the flame and its
	-- road reach, Damage the leap's blow and the landing's (the rest are shares of it: DragonFormCore.Tune) and
	-- BlastRadius the landing's reach, Duration how long it is a dragon on its feet after it, with BonusHealth of its
	-- caster's max health, taking BlowsTaken of every blow; EmpoweredCooldown is between two of its breaths.

	-- Bought with Gems in the lobby (AbilitiesCore.MAX_LEVEL - 1 entries): entry n is what level n + 1 sets, and holds
	-- for every level above it.
	Levels: { { TAbilityLevelStat } },
}

export type TPassiveKind = "Horns" | "Doom" | "StoneHeart" | "Wildfire"

-- A class's passive (PlanAbilities.md: a class above Rare has one): always on, never cast, bought or levelled. Shown on
-- the classes screen's stage, its Description one short line.
export type TClassPassive = {
	Name: string,
	Description: string,
	-- Its picture: an EIcons name.
	Icon: string,
	-- For a kind drawn as a scene of its class's own models (AbilityPicture.HasScene): that scene rendered
	-- (Assets/ui/rendered/live), which its card draws filling its box; an EIcons name.
	Scene: string?,
	-- The code behind it, once it is built (AbilityService/Passives, AbilityController/Passives).
	Kind: TPassiveKind?,
}

-- Two abilities and an ultimate (PlanAbilities.md). A slot is an index into Abilities, the ultimate the one after.
export type TClass = {
	Id: number,
	Name: string,
	-- false keeps it from players (DataCore's All); the console and what already holds it still reach it.
	Enabled: boolean,
	-- Its tag and colour on the classes screen.
	Rarity: TRarity,
	-- Its emblem on the classes screen and the head tag: an EIcons name.
	Icon: string,
	Abilities: { TAbility },
	Ultimate: TAbility,
	Passive: TClassPassive?,
	-- Its Gems price on the classes screen (ClassesService.Buy, through AbilitiesCore.GemsPrice): nil for one everybody
	-- has. Its bundle gives it too.
	Price: number?,
	-- The level whose free reward gives it (LevelRewardsCore): a prize, never sold for Gems. Its Price is then only its
	-- worth: what its abilities' levels are priced by, and what that reward pays whoever owns it already.
	LevelPrize: number?,
	-- How big its players' bodies are, times any avatar's (the Minotaur a little bigger): nil for 1.
	BodySize: number?,
	-- The looks it comes with (Data/Cosmetics Names: its own parts, its bundle's movement and aura): each put on as a
	-- player who owns it picks the class, into an empty slot of its place, and taken off as they pick another while it
	-- is still on (EquipmentService.ChangeClass). Its own parts are owned with the class (TCosmetic.Class), the rest
	-- with its bundle.
	Looks: { string }?,
}

-- A run upgrade, picked one of three after a cleared wave (UpgradesService). It lasts the run and is never saved.
export type TUpgrade = {
	Id: number,
	Name: string,
	-- false keeps it from players (DataCore's All); the console and what already holds it still reach it.
	Enabled: boolean,
	-- Its picture: an EIcons name.
	Icon: string,
	-- The stat's step: a Common card adds UpgradesCore.PICK_SCALE (2.5) times it, a rarer one UpgradesCore.MULTIPLIERS
	-- times that (UpgradesCore.Amount); a Common potion adds it as it is.
	Value: number,
	-- What a Common potion adds instead, where it differs from Value (PotionsCore.Value).
	PotionValue: number?,
	-- How many times it can be picked in a run.
	MaxLevel: number,
	-- The card's line, with {n} where the card's own amount goes (UpgradesCore.Amount, times PercentScale): a gap a
	-- translation can move (UI/Translate).
	Description: string,
	-- 100 where the stat is a share shown as a percentage, 1 where it is shown as it is.
	PercentScale: number,
}

-- ============================== Relics ==============================

-- What a relic's kind module does (Game/Server/Services/RelicsService/Kinds): one module a name. A relic with only
-- Stats has none.
export type TRelicKind =
	"Proc"
	| "Shell"
	| "Arc"
	| "Bomb"
	| "Fleas"
	| "Thorns"
	| "Purse"
	| "Lantern"
	| "BlastRounds"
	| "Tally"
	| "Hoard"
	| "Brimstone"
	| "Tusk"
	| "Club"
	| "Candle"
	| "Keg"
	| "Idol"

-- A passive a relic adds to: `Value` with one copy, `PerCopy` more for each copy after it, never past `Most`.
export type TRelicStat = {
	Stat: TPassive,
	Value: number,
	PerCopy: number,
	Most: number?,
}

-- A run's relic (PlanRelics.md): picked up in a run (a chest), kept for the run, its copies stacking. Its Stats add into
-- its holder's passives (the server's Utils/passives); its Kind does the rest. Never saved but as found (the Index).
export type TRelic = {
	Id: number,
	Name: string,
	-- false keeps it from players (DataCore's All); the console and what already holds it still reach it.
	Enabled: boolean,
	-- ERarities: Common, Rare, Epic or Legendary.
	Rarity: number,
	-- Its line, with {n} where the number its copies make goes (RelicsCore.Describe: its first stat's, or its kind's
	-- `Numbers.Value` and `PerCopy`), a gap a translation can move (UI/Translate).
	Description: string,
	-- 100 where the {n} is a share shown as a percentage, 1 where it is shown as it is.
	PercentScale: number,
	-- Its picture, wherever it is shown: its model rendered at the angle relics.py gives it
	-- (Assets/models/Relics/icons.py), an EIcons name.
	Icon: string,
	-- Its model: ReplicatedStorage.Models.Relics.<ModelName>.
	ModelName: string,
	Stats: { TRelicStat }?,
	Kind: TRelicKind?,
	-- The kind's own numbers, by name (each kind module says which it reads).
	Numbers: { [string]: number }?,
	-- The debuff a Proc lays.
	Debuff: TDebuff?,
	-- Its deed's size (Relics.Proc) is the seconds before it can act again (a Turtle Shell): its card shades for them.
	Recharges: boolean?,
	-- "Ammo": one Ammo relic held at a time; another kind of it takes its place.
	Slot: "Ammo"?,
}

-- ============================== Potions ==============================

-- A Mutation Lab recipe (PotionsCore): the two types of shards it is brewed from (EShardsIds, either order), each
-- adding its own run upgrade for a whole match. Found the first time it is brewed, and then shown in the index.
export type TPotion = {
	Id: number,
	Name: string,
	-- false keeps it from players (DataCore's All); the console and what already holds it still reach it.
	Enabled: boolean,
	Shards: { number },
	-- Its picture, rendered from its own model (Assets/models/Relics/icons.py Potions), an EIcons name.
	Icon: string,
	-- One line for the index: what it is like to drink.
	Description: string,
}

-- ============================== Events ==============================

-- One of a run's events (EventsService) as the lobby's index shows it: met the first time it comes in a run this
-- player is in (TProfile.Events), then shown on the EVENTS page by its mark.
-- One model in an event's picture on the index (IndexController/EventPicture): the model at its path under
-- ReplicatedStorage.Models.Events ("CrystalSiege/SiegeTurret"), moved by At from where it is saved, posed by Pose (one
-- of EventPicture's: the chest open, a meteor crystal's cluster, a meteor), and its glows lit as a run lights them:
-- by a Lua pattern matching a part's whole name, its appearance's EmissiveStrength (its Color then white, a light on).
export type TEventPiece = {
	Model: string,
	At: CFrame?,
	Pose: string?,
	Glows: { [string]: number }?,
}

-- An event's picture: its pieces, seen from YawDeg round them from their front (-Z) and PitchDeg over them.
export type TEventPicture = {
	Pieces: { TEventPiece },
	YawDeg: number,
	PitchDeg: number,
}

export type TEvent = {
	Id: number,
	-- Also its key in TProfile.Events: a rename is a migration.
	Name: string,
	-- false keeps it from players (DataCore's All); the console and what already holds it still reach it.
	Enabled: boolean,
	-- What it is and does, for the index (never a tip on beating it).
	Description: string,
	-- Its tags on the index, in the player's words.
	IndexTags: { string },
	-- Its mark (an EIcons name), the one its banners wear.
	Icon: string,
	-- Its own models on the index's card and stage. Without it (or in a place without them) the index draws its mark:
	-- a treasure body may be any enemy, so no one body is its picture.
	Picture: TEventPicture?,
	-- Its colour on the index: its card, its stage and its name.
	Accent: Color3,
	-- What it pays, for the index's PAYS, first what its icon and colour show: Gold, Gems, Relics.
	Pays: { "Gold" | "Gems" | "Relics" },
	-- How often it comes, of the run's events, for the index's bar: Common, Uncommon or Rare.
	Rarity: TRarity,
	-- Its own sounds on the index's stage: a clip or bag under Sounds[Group] for a click and for its reveal.
	Sounds: { Group: string, Poke: string, Reveal: string },
	-- true keeps it off a map with a rock roof (Workspace.Arena's Ceiling): it needs the sky, or an open field's room.
	NeedsSky: boolean?,
}

-- ============================== Missions ==============================

-- What a run can be for (PlanMissions.md): a goal done in stages on later waves, and the pods home only once it is done.
export type TMission = {
	Id: number,
	-- Also its word in the pad's token (TJoinData) and the console: never renamed.
	Name: string,
	-- false keeps it from players: it stands on the planet locked, coming soon. The console still starts it.
	Enabled: boolean,
	-- What the player reads: its name in two lines and in one short word (its pin's), its goal in one line (the
	-- party's card over the pods), and what its count counts. The map it is played on is named from MapName, never
	-- written here.
	Title: { string },
	Short: string,
	Goal: string,
	CountLabel: string,
	-- Its picture on the mission map (512 px, clear round it), and where its middle stands off the panel's top right
	-- and how big (px at 1080).
	Picture: string,
	Hero: { X: number, Y: number, Size: number },
	Accent: Color3,
	-- The map it is played on (MapsCore.MAPS), and its place on the planet: the turn (degrees) that brings it to face
	-- the lens (MissionMapController/Turn). Two places stand 25 degrees or more apart, and none past 60 of yaw: the
	-- planet's picture pinches at its poles.
	MapName: string,
	At: { Yaw: number, Pitch: number },
	-- What it pays each player taken home with it done, on Normal (MissionsCore.PrizeOf): Gems, and percents of a level.
	Gems: number,
	Xp: number,
	-- How many of them in all, and the wave each stage comes on at the earliest.
	Count: number,
	StageRounds: { number },
	-- Its bosses in order, round and round (EEnemiesIds), in place of its map's (MapsCore). nil: the map's.
	Bosses: { number }?,
	-- The story scene (EStoryScenes) played as the squad lands. nil: none.
	OpeningScene: number?,
	-- The sun goes down as the way to its boss fills (Client/Utils/missionDusk), and this much of the way down is where it
	-- is once he is gone: 0 brings the day back for the rest of the run. nil: it stays day.
	Sunset: number?,
	-- The player level its host needs. Whoever they invite comes along.
	Level: number,
	-- Its chapter of the story (PlanMissions.md, "The story through the missions"): a few sentences on its page on the
	-- planet, and what GOOBER says over the HUD as the run takes it on (Brief) and as it is done (Debrief). One still
	-- to come may have only its Story.
	Story: string,
	Brief: TMissionLine?,
	Debrief: TMissionLine?,
}

-- A line GOOBER says, voiced (UI/Radio/Voices finds its file by these words): rich text, a word lit in
-- `<font color='#FFC13B'>`, and its face's mood (GooberFace.TMood's words).
export type TMissionLine = {
	Text: string,
	Mood: string,
}

-- ============================== Equipment ==============================

-- Where a piece of equipment is worn: one of each at a time (EquipmentCore.SLOTS). The Accessory is worn on the neck,
-- the back or the waist, never the head, and counts for no set (EquipmentCore.SET_SLOTS).
export type TEquipmentSlot = "Head" | "Torso" | "Legs" | "Accessory"

-- Where on the body a look is worn: the cosmetics locker's rail (EquipmentCore.LOOK_SLOTS: HEAD and EXTRAS three slots
-- each, the others one). A piece's look is worn in its slot's place, the Accessory's in an Extra. A Movement is how the
-- body moves (TMovement); none is the plain walk.
export type TLookPlace = "Head" | "Torso" | "Legs" | "Extra" | "Aura" | "Movement"

-- How a body moves, a Movement cosmetic's (TCosmetic.Movement): the Lich's glide, the Gargoyle's flight on its wings,
-- the Witch's broom, the Minotaur's bull run, the Mandrake's toad (BodyPoseController, rideFx, toadRide), the Dragon's flight on its own
-- wings and its young dragon (dragonFlight, dragonRide), the Animal Box's fox, turtle and
-- snake, and the Mine Cart (animalBox). Any class moves any way it owns.
export type TMovement =
	"Glide"
	| "WingFlight"
	| "BroomRide"
	| "Stampede"
	| "ToadRide"
	| "DragonFlight"
	| "DragonRide"
	| "GhostFox"
	| "TurtleSurf"
	| "SnakeBody"
	| "MineCart"

-- The aura an aura cosmetic (TCosmetic.Aura) draws on its wearer: the Lich's soul fire (doomFx) or a champion's, by its
-- board (championAura), the Collector's toys (toyParade), or the Animal Box's bats (animalBox).
export type TAuraKind = "Lich" | "Kills" | "Wave" | "Both" | "Donations" | "Collector" | "Bats"

-- What gives an emote: everybody has it, a level reached, a mission's goal done, or an achievement, which pays it as a
-- prize (PrizesCore.Emote).
export type TEmoteSource = {
	Kind: "Everybody" | "Level" | "Mission" | "Achievement",
	Level: number?,
	-- The mission's Name, the achievement's.
	Mission: string?,
	Achievement: string?,
}

-- An emote (EmotesCore; EmotesService says who plays what, EmotesController shows it), picked on the wheel.
export type TEmote = {
	Id: number,
	-- The key saved in the profile: changing it renames it in every save.
	Name: string,
	-- false keeps it from players (DataCore's All).
	Enabled: boolean,
	-- What the wheel and its card call it.
	Title: string,
	Rarity: TRarity,
	-- An EIcons id.
	Icon: string,
	-- Solo: played alone. Pair: its player waits with a hand out (EmotesCore.OFFER_SECONDS) for anybody near to answer,
	-- whether they own it or not.
	Kind: "Solo" | "Pair",
	-- A dance or a pose of the Decoy's (a decoyPose name). One with no end is done over and over till its player walks off:
	-- its Seconds are only the most.
	Dance: string?,
	-- Of one others near may join by the plate a hand held out has (COPY ME): the Id of what they play, from where its player
	-- is in it to its end. That one is Enabled = false: never owned, never on a wheel.
	Joins: number?,
	-- Played (or its hand held out) on the move in the lobby; one without it ends as its player walks off, as all do in a run.
	CanWalk: boolean,
	-- How long it plays: a solo's whole length, a pair's from the hands meeting.
	Seconds: number,
	From: TEmoteSource,
	-- What to do for it, as the locker's button says of a locked one.
	Goal: string,
	-- What the wheel says under it while it is pointed at, with {key} where the key held is said (UI/KeyWords).
	LetGo: string,
}

-- What a piece adds in a match: a passive (PassivesCore.PASSIVES says what each is and how it is written).
export type TEquipmentStat = TPassive

export type TEquipmentBonus = {
	Stat: TEquipmentStat,
	Value: number,
}

-- A debuff a piece makes its wearer's hits of one kind leave (TGun.Marks on the weapons of that kind).
export type TEquipmentMark = {
	Kind: TDamageKind,
	Debuff: TDebuffMark,
}

-- Where a piece comes from when it is not everybody's: a boss that drops it, and the chance each player in the squad
-- has of getting it when that boss dies.
export type TEquipmentDrop = {
	Enemy: number,
	Chance: number,
}

-- What a worn look is mostly made of, heard as it goes on (uiSounds.Equip): stone and horn are Bone, vines Leather.
export type TWornMaterial = "Metal" | "Bone" | "Leather" | "Cloth"

-- A look that is no piece of equipment: drawn in a slot of its place, adding nothing. A player owns it for good
-- (TProfile.Equipment.CosmeticsOwned) and wears it from the cosmetics locker (EquipmentCore's looks, beside every owned
-- piece's own).
export type TCosmetic = {
	Id: number,
	-- Shown on its card, and the key saved in the profile: changing it renames it in every save. Never a piece's Name.
	Name: string,
	-- false keeps it from players (DataCore's All); the console and what already holds it still reach it.
	Enabled: boolean,
	Place: TLookPlace,
	Rarity: TRarity,
	Description: string,
	-- Its accessories under ReplicatedStorage.Models.Equipment, as a piece's. Nil for an aura, which has no model.
	ModelName: string?,
	-- An Animal Box look's own name, drawn and moved by GlobalClient/Utils/animalBox off ReplicatedStorage.Models.AnimalBox, in place of a
	-- ModelName. Its card draws its Picture.
	Animal: string?,
	-- Nil for a look with no model.
	Material: TWornMaterial?,
	-- An aura's (Place "Aura"): what it draws on its wearer.
	Aura: TAuraKind?,
	-- A movement's (Place "Movement"): how its wearer moves, and the look it brings while no slot wears it (a cosmetic
	-- Name: Gargoyle Flight's wings; the broom is the ride's own, rideFx).
	Movement: TMovement?,
	Brings: string?,
	-- Wings a movement flies on as they are (the Dragon's): what it would bring is not drawn over them.
	HasWings: boolean?,
	-- Its model's render (an EIcons id), what its cards draw (Assets/ui/rendered/live/capture.py), or a movement's
	-- prop's (the Broom Ride's broom). Nil for an aura and a movement with neither (Picture stands in).
	Icon: string?,
	-- Its card's picture (an EIcons id) in its model's place: an aura's or a movement's, which have no model of their own.
	Picture: string?,
	-- A paintable aura's picture in white (an EIcons id), drawn tinted with the swatch its first colour slot is painted
	-- in place of Picture (whose colours are its own).
	PaintPicture: string?,
	-- A champion's prize (LeaderboardService, LeaderboardsCore.TCrown), its crown or its aura: owned only by whoever is
	-- #1 on a board of this stat ("Both": on a board of each at once), and for LeaderboardsCore.CROWN_HOLD_SECONDS after
	-- a lobby last saw them there, then taken back.
	Leaderboard: ("Kills" | "Wave" | "Both" | "Donations")?,
	-- An achievement's prize (AchievementsCore's `Cosmetic`), what to do for it as the locker's foot says it: owned for
	-- good once it is done, and got no other way.
	ForDoing: string?,
	-- A donor's (the Donor Shades): owned for good by everybody who has donated anything (DonationsCore), given with the
	-- first donation and to an earlier donor as they load (LeaderboardService).
	IsDonor: boolean?,
	-- A day's prize of the daily rewards (DailyRewardsCore) and the only way to get it.
	IsDailyPrize: boolean?,
	-- A class's own part (the class's Name): owned with the class, given as it is (EquipmentCore.ClassLooks). A class's
	-- movement is its bundle's, never its own: what is seen the most is what the bundle sells.
	Class: string?,
	-- A head closed all round but for its screen (GOOBER's Head): its wearer's own head is drawn this many studs up, their face
	-- in it, and every other look of the head is hidden (EquipmentCore.SeenOf). Nil for any other look.
	HeadLift: number?,
	-- Worn as part of the body, over the avatar's own hats, hair and back accessories, hiding none of them
	-- (EquipmentCore.Covers): horns, a tail, wings, a floating crown. Nil for a look that covers what it is worn over (a
	-- hat over hats).
	OverAccessories: boolean?,
	-- Its colour slots for the COLORS pass (ColorsCore), what each is called on the screen, in its paint map's order
	-- (GlobalClient/Utils/paintMaps/<ModelName>, generated with its upload). Nil for one that cannot be repainted. A
	-- slot's place is its saved key's: never reorder them.
	Colors: { string }?,
	-- The colour slot its glow is (one of Colors): painted, the effects it throws are drawn in that colour (the Lich
	-- Crown's fire, the Stone Wings' motes: EquipmentCore.GlowOf).
	Glow: string?,
}

-- One thing a cosmetic box can give (BoxesCore draws it by its rarity). Looks: the cosmetics it is (Data/Cosmetics Names), all
-- given at once; with IsOneLook, one of them a win, one its player has not got yet (the cat's four coats).
export type TBoxPrize = {
	Name: string,
	Rarity: TRarity,
	Looks: { string },
	IsOneLook: boolean?,
	-- Under its name on the screen. Picture: an EIcons id, for a prize of several looks (nil: its first look's).
	Line: string,
	Picture: string?,
}

-- A cosmetic box (PlanCosmeticBoxes.md): opened for Price Gems or for Snacks BOX SNACKS. Its odds, its promises and what
-- a prize already owned pays are every box's alike (BoxesCore).
export type TBox = {
	Id: number,
	-- The key its counts are saved under (TProfile.Boxes): changing it renames it in every save.
	Name: string,
	Enabled: boolean,
	Price: number,
	Snacks: number,
	Prizes: { TBoxPrize },
}

-- What a piece does on its own in a match, past its stats (TricksCore.TRICKS has each one's numbers and words): the
-- code behind each is a kind module on each side (EquipmentTricksService/Tricks, EquipmentTricksController/Tricks).
export type TEquipmentTrick =
	"Roar"
	| "BoneShield"
	| "Stomp"
	| "Impale"
	| "Bite"
	| "SilkTrail"
	| "SoulJar"
	| "Trophies"
	| "Service"
	| "CrystalPull"
	| "Hatch"
	| "WarCall"
	| "Hoard"

-- A piece of equipment, kept for good once got (TProfile.Equipment) and worn on the avatar while it is in its slot.
export type TEquipment = {
	Id: number,
	Name: string,
	-- false keeps it from players (DataCore's All); the console and what already holds it still reach it.
	Enabled: boolean,
	Slot: TEquipmentSlot,
	Rarity: TRarity,
	Description: string,
	Stats: { TEquipmentBonus },
	Marks: { TEquipmentMark }?,
	Trick: TEquipmentTrick?,
	-- Its accessories under ReplicatedStorage.Models.Equipment (a Folder of Accessories, one per body attachment).
	ModelName: string,
	Material: TWornMaterial,
	-- Its model's render (an EIcons id), what its cards draw (Assets/ui/rendered/live/capture.py).
	Icon: string,
	-- Everybody owns it from their first visit, so the profile never needs to hold it.
	EarlyUnlock: boolean?,
	Drop: TEquipmentDrop?,
	-- The chance a completed mission, whichever it is, gives it to each player a pod takes home (one roll a
	-- mission, so one piece at most: EquipmentCore.MissionPieceAt).
	MissionChance: number?,
	-- A day's prize of the daily rewards (DailyRewardsCore) and the only way to get it.
	IsDailyPrize: boolean?,
	-- Worn over the avatar's own hats and hair, hiding none of them (EquipmentCore.Covers), as TCosmetic's.
	OverAccessories: boolean?,
	-- The boss's set it belongs to, by name: a collection and a look, with no bonus of its own.
	Set: string?,
	-- Its own look's colour slots for the COLORS pass, as TCosmetic.Colors: the names, in its paint map's order, main
	-- first. Saved by the piece's Name (its look's), so a slot's place is its saved key: never reorder them.
	Colors: { string }?,
	-- The colour slot its glow is (one of Colors): painted, its trick's effects are thrown in that colour instead of
	-- the boss's (EquipmentWearController.GlowOf).
	Glow: string?,
}

return nil
