-- Fetches what a class's abilities and a gun draw and play (models, clips, effect kits, sounds) in the background as it
-- becomes someone's, each once: a mesh, a clip or a sound asked for the first time comes down late (a Big Bite's head
-- rose with no clip, a pod's level-up drew nothing for 0.2 s, 2026-12-09; a boss's intro cues a second late,
-- 2026-12-11). Fed every player's class and worn pieces (EquipmentWearController), the class asked for
-- (LobbyController), the lobby's guns (WeaponsController, RangeController), the run's guns each player holds and climbs
-- to next (WeaponRunController), the run's events in play (EventsController), its next boss (BossIntroController) and
-- what each place plays whoever is in it (MatchController, LobbyController). Only what comes next, never all of a
-- kind: a staged copy holds its meshes and textures for good and Refresh fetches a held sound again every countdown
-- (performance/load-2026-12-13). The lobby's screens are the exception: any gun or look may be the next one picked, so
-- all of them are fetched behind the player's back (Shown), their models alone. Each warm is a group a run lets go of
-- once it is past (a gun climbed past, an event over, a boss fallen).
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local GargoyleCore = require(ReplicatedStorage.GlobalShared.Core.GargoyleCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)
local builtAhead = require(script.Parent.builtAhead)
local frameLabel = require(script.Parent.frameLabel)
local TData = require(ReplicatedStorage.Types.TData)

-- What one class's abilities share: kits under ReplicatedStorage.Effects, models under Models (a folder's children
-- each, or a model of its own), uploaded clips (name -> id) and the sounds under Sounds.Abilities whose names start
-- with one of `Sounds`. A cast of any of its kinds can reach the whole set (the Spitter Pod's level-up throws bogFx's
-- kit, the Giant Pod's clips are BogCore's). Every model a kind's effects clone goes here: one left out is fetched by
-- its first cast, which draws nothing until it comes (the Decoy flew and stood invisible, 2026-12-15).
type TFamily = {
	Effects: { string },
	Models: { string },
	Clips: { [string]: number }?,
	Sounds: { string },
}

-- A gun's own pieces past what its data names: the models its spell flies (in its rarity's folder), its kit when not
-- `<ModelName>Fx`, and the sound folders under Sounds.Guns not named after its ModelName.
type TGunExtra = {
	Models: { string }?,
	Effects: { string }?,
	Sounds: { string }?,
}

local warmAssets = {}

local FAMILIES = table.freeze({
	Human = { Effects = { "HumanFx" }, Models = { "Decoy" }, Sounds = { "Decoy", "Foam", "Orbital" } },
	Minotaur = {
		Effects = { "MinotaurFx" },
		Models = {},
		Sounds = { "BullRush", "GhostAxe", "Frenzy", "Horns" },
	},
	Lich = {
		Effects = { "LichFx" },
		Models = { "Lich" },
		Clips = LichCore.GUARD_CLIPS,
		Sounds = { "Lance", "Grasp", "Doom", "Guard" },
	},
	Witch = { Effects = { "WitchFx" }, Models = { "Witch" }, Sounds = { "Potion", "Cauldron", "Broom", "Ride" } },
	Gargoyle = {
		Effects = { "GargoyleFx" },
		Models = { "Gargoyle" },
		Clips = GargoyleCore.CLIPS,
		Sounds = { "Statue", "StoneWard", "Shatter", "Shard", "Awakening", "Plinth" },
	},
	Slime = { Effects = { "SlimeFx" }, Models = { "Slime" }, Sounds = { "SlimeBall", "BouncePad" } },
	GiantSlime = { Effects = { "GiantSlimeFx" }, Models = { "Slime" }, Sounds = { "GiantSlime" } },
	DragonFire = {
		Effects = { "DragonFireFx" },
		Models = {},
		Sounds = { "FireBreath", "FireFloor", "FireTornado", "Wildfire" },
	},
	-- (its flame, its tornado and the floor's fires come with the class's own DragonFire)
	DragonForm = {
		Effects = { "DragonFormFx", "DragonFireFx" },
		Models = { "Dragon" },
		Sounds = { "DragonForm", "DragonFlame", "DragonBreath", "DragonLand", "DragonStep", "DragonWing" },
	},
	Bog = {
		Effects = { "BogFx" },
		Models = { "Bog" },
		Clips = BogCore.CLIPS,
		Sounds = { "Pod", "Spitter", "Bite", "Giant", "Overgrowth" },
	},
} :: { [string]: TFamily })

-- Every ability kind and class passive kind (TAbility.Kind, TClassPassive.Kind), by the family it draws with. A kind
-- missing here fetches nothing ahead (said once).
local KIND_FAMILIES = table.freeze({
	Decoy = "Human",
	FoamCannon = "Human",
	OrbitalCannon = "Human",
	BullRush = "Minotaur",
	GhostAxe = "Minotaur",
	Frenzy = "Minotaur",
	Horns = "Minotaur",
	CorpseLance = "Lich",
	GraveGrasp = "Lich",
	Doomsday = "Lich",
	Doom = "Lich",
	PotionToss = "Witch",
	Cauldron = "Witch",
	MidnightRide = "Witch",
	StoneWard = "Gargoyle",
	Shatter = "Gargoyle",
	Awakening = "Gargoyle",
	StoneHeart = "Gargoyle",
	SlimeBall = "Slime",
	BouncePad = "Slime",
	GiantSlime = "GiantSlime",
	FireBreath = "DragonFire",
	FireTornado = "DragonFire",
	Wildfire = "DragonFire",
	DragonForm = "DragonForm",
	SpitterPod = "Bog",
	BigBite = "Bog",
	Overgrowth = "Bog",
} :: { [string]: string })

-- gunFx's plain families, which every gun without a kit of its own is drawn in.
local PLAIN_KITS = table.freeze({ "PistolFx", "RifleFx", "SniperFx", "ShotgunFx" })

-- By ModelName.
local GUN_EXTRAS = table.freeze({
	Boulder = { Models = { "BoulderSmall" }, Effects = { "GargoyleFx" } },
	DiceCup = { Effects = { "DiceFx" } },
	DoubleAxe = { Effects = { "AxeFx" } },
	ElectricGuitar = { Effects = { "GuitarFx" }, Sounds = { "Guitar" } },
	FlareGun = { Sounds = { "Flare" } },
	FreezeRay = { Sounds = { "Freeze" } },
	FrogLauncher = { Models = { "LeapFrog", "LeapFrogBull" }, Effects = { "FrogFx" }, Sounds = { "Frog" } },
	HarpoonGun = { Effects = { "HarpoonFx" } },
	KnightSword = { Effects = { "KnightSwordFx" } },
	Mace = { Effects = { "MaceFx" } },
	PoisonFlask = { Effects = { "FlaskFx" } },
	SharkLauncher = { Models = { "SwimShark", "SwimSharkBlack" }, Effects = { "SharkFx" }, Sounds = { "Shark" } },
	SkullStaff = { Models = { "FlamingSkull" }, Effects = { "SkullFx" } },
	SlimeBlaster = { Models = { "SlimeBlobs" }, Effects = { "SlimeBlasterFx", "SlimeFx" } },
	Spear = { Effects = { "SpearFx" } },
	YoYo = { Effects = { "YoYoFx" } },
	BoxingGloves = { Effects = { "BoxingGlovesFx" } },
	FryingPan = { Effects = { "FryingPanFx" } },
	DrumSticks = { Models = { "LitDrums" }, Effects = { "DrumFx" } },
	Katana = { Effects = { "KatanaFx" } },
	Vacuum = { Effects = { "VacuumFx" } },
	LawnMower = { Effects = { "LawnMowerFx" } },
	Jackhammer = { Effects = { "JackhammerFx" } },
	Scythe = { Effects = { "ScytheFx" } },
	DragonClaw = { Effects = { "DragonClawFx" } },
	GiantHands = { Models = { "GiantHand", "GiantArm", "GiantArmClose" }, Effects = { "GiantHandsFx" } },
} :: { [string]: TGunExtra })

-- Sounds fetched ahead (hearOnce): this many asked for a frame (about 70 us each on a PC) and this many in flight,
-- by graphics tier (GraphicsQualityController's LOW, MEDIUM, HIGH: a phone decodes each several times slower, so it
-- takes them fewer at a time), each given up on past this many seconds.
local HEAR = table.freeze({
	PER_FRAME = table.freeze({ 2, 4, 10 }),
	IN_FLIGHT = table.freeze({ 6, 12, 24 }),
	GIVE_UP_SECONDS = 8,
	-- While monsters are about (SetFighting) all but what is in a player's hands come one at a time, this far apart: each
	-- load holds up the sound step, which a phone's frame waits for: at full pace 15 ms of a fight's 95
	-- (performance/bench/LOOP.md, turns/). Not what is asked for by name (Next: a scene asks every few seconds), nor
	-- anything for RUSH_SECONDS after a boss's or a scene's start (Refresh).
	FIGHT_GAP_SECONDS = table.freeze({ 1, 0, 0 }),
	RUSH_SECONDS = 10,
	-- A client that has let go of more than this share of what it was given, once it was given KEEP_FROM, keeps nothing
	-- for later (a phone held 30 to 200 of 1,650): Refresh asks it for nothing ahead of time.
	LOST_SHARE = 0.5,
	KEEP_FROM = 60,
})

-- What a place plays whoever is in it and whatever they carry: folders under Sounds and kits under Effects, the
-- children of a folder whose names start with one of its prefixes, folders fetched whole (paths from ReplicatedStorage:
-- bodies and clips textured without a SurfaceAppearance), models staged (paths from ReplicatedStorage; a folder's
-- children each) and uploaded clips (content ids) played on a body made for them.
type TPicked = { Folder: { string }, Prefixes: { string } }
type TPlace = {
	Sounds: { string },
	Effects: { string },
	Picked: { TPicked },
	Fetched: { { string } },
	Drawn: { { string } },
	Clips: { string }?,
	-- A scene waits for its models to be drawn whole (IsDrawn): their paint is fetched and waited for too.
	IsPainted: boolean?,
}
local PLACES = table.freeze({
	Game = {
		Sounds = {
			"Enemies",
			"Coin",
			"Gem",
			"Impacts",
			"Casings",
			"Debris",
			"Footsteps",
			"Horde",
			"Equip",
			"Revive",
			"Squad",
			"Items",
			"Upgrades",
			"Executions",
		},
		Effects = {
			"EnemyFx",
			"TelegraphFx",
			"StepFx",
			"ClawFx",
			"GoldFx",
			"NukeFx",
			"HealFx",
			"HealthUpFx",
			"ReviveFx",
			"UpgradeFx",
			"LeaderboardFx",
			"ToadRideFx",
			-- (The Dragon's movements are any class's: their dust, embers and lick of fire.)
			"DragonFireFx",
		},
		-- An event's own cues and models come with it (EVENTS). These come whatever event runs: the upgrade pod's, the
		-- chests' (for sale and a boss's, which rise and sink as the hunt's chest does), a relic's reveal.
		Picked = {
			{
				Folder = { "Sounds", "Events" },
				Prefixes = {
					"Pod",
					"DropPod",
					"Chest",
					"HuntChest",
					"HuntTooFar",
					"HuntRattle",
					"HuntReveal",
					-- A weapon pad's (WeaponPadController): a better weapon landing on it, and a buy.
					"SiegePrize",
					"CrusherPay",
				},
			},
			-- A vase opening (vaseOpen): the upgrade pod's, before any stall has come.
			{ Folder = { "Sounds", "Stall" }, Prefixes = { "Vase" } },
			-- What happens on any screen (uiSounds), but for the lab's, the locker's, the reels' and last run's.
			{
				Folder = { "Sounds", "UI", "Shared" },
				Prefixes = {
					"Back",
					"Count",
					"Deal",
					"Gem",
					"GunReady",
					"Heart",
					"OpenResults",
					"Radio",
					"ReelStart",
					"Reveal",
					"Reward",
					"Stamp",
					"UltReady",
				},
			},
		},
		-- The pod's dome plays the T-Rex's shield cues, whichever boss is next. Every enemy's clips come now, its Spawn
		-- with them: a body climbing out of the floor on a clip still loading stands up straight, then drops under.
		Fetched = {
			{ "Animations", "Enemies" },
			-- The body a boss finishes: its crawl and its end (BossController/Execution).
			{ "Animations", "Executions" },
			{ "Sounds", "Bosses", "TRex", "ShieldUp" },
			{ "Sounds", "Bosses", "TRex", "ShieldHit" },
			{ "Sounds", "Bosses", "TRex", "ShieldBreak" },
			-- The match's screens' own cues. The loading screen wakes all of UI, but a match lets go of its earliest
			-- fetches (hearOnce), and these come late, from a boss's bar to a tutorial's spotlight.
			{ "Sounds", "UI", "ClickHud" },
			{ "Sounds", "UI", "HoverHud" },
			{ "Sounds", "UI", "BossBar" },
			{ "Sounds", "UI", "CountdownTick" },
			{ "Sounds", "UI", "WaveDone" },
			{ "Sounds", "UI", "Hurt" },
			{ "Sounds", "UI", "HealthUpgrade" },
			{ "Sounds", "UI", "WeaponUpgrade" },
			{ "Sounds", "UI", "Mutation" },
			{ "Sounds", "UI", "Order" },
			{ "Sounds", "UI", "Achievements" },
			{ "Sounds", "UI", "Shared", "Open" },
			-- The match's own music: a whole track, so well before the wave that brings it up.
			{ "Sounds", "Music", "Tension" },
			-- GOOBER's lines as every run's pods drop and lift (PodController's Timeline).
			{ "Sounds", "Voices", "Goober", "PodsAway" },
			{ "Sounds", "Voices", "Goober", "DoorsOpen" },
			{ "Sounds", "Voices", "Goober", "PodsSealed" },
			{ "Sounds", "Voices", "Goober", "CleanLift" },
			-- And as a run takes its mission on (TMission.Brief), said in the frame the client first hears which it is.
			{ "Sounds", "Voices", "Goober", "CaveBrief" },
			{ "Sounds", "Voices", "Goober", "DrillBrief" },
			{ "Sounds", "Voices", "Goober", "RexBrief" },
		},
		-- Every enemy's body staged (each is textured by a SurfaceAppearance, which PreloadAsync skips): the first of a
		-- type would otherwise come in untextured and its paint snap on. So is whatever any run shows, event or none:
		-- the arrival's drop pods, the coins, Gems and shards of the first kill, the weapon pads, the relics chests give.
		Drawn = {
			{ "Models", "Enemies" },
			{ "Models", "Events", "DropPod" },
			{ "Models", "Events", "WeaponPad" },
			{ "Models", "Coin" },
			{ "Models", "Gem" },
			{ "Models", "Shards" },
			{ "Models", "Relics" },
			{ "Models", "Events", "UpgradePod" },
			-- The vases the pod holds its upgrades out in (the trader's stall's own).
			{ "Models", "StallGoods" },
			{ "Models", "Events", "Dome" },
			{ "Models", "Events", "WoodenChest" },
			{ "Models", "Events", "RareChest" },
			{ "Models", "Events", "EpicChest" },
			{ "Models", "Events", "LegendaryChest" },
			{ "Models", "RideToad" },
		},
		-- The drop pods' player clips (PodController's riders): a rider is a copy made as it boards, and a clip its
		-- Animator loads cold plays nothing for ~0.4 s (GetIn, first played at the rest after a boss, stood the copy in
		-- the seat, then jumped out to the ramp).
		Clips = {
			podClips.CLIPS.Ride.Id,
			podClips.CLIPS.Impact.Id,
			podClips.CLIPS.Seat.Id,
			podClips.CLIPS.GetOut.Id,
			podClips.CLIPS.GetIn.Id,
		},
	},
	-- What every run's pods play and draw as they bring the squad down, by itself or at the end of a mission's opening:
	-- fetched before all the rest of the Game's (MatchController). The run waits for it, so only what a landing plays: by "Pod" it
	-- took the upgrade pod's vases too, 105 sounds that a phone loads six at a time. The Game's brings the rest.
	Arrival = {
		Sounds = {},
		Effects = {},
		Picked = {
			{
				Folder = { "Sounds", "Events" },
				Prefixes = {
					"DropPodBrake",
					"DropPodHum",
					"DropPodLegs",
					"DropPodRide",
					"DropPodSettle",
					"DropPodVisor",
					"PodCool",
					"PodDoorSlam",
					"PodFall",
					"PodLand",
					"PodUnlatch",
				},
			},
		},
		Fetched = {
			{ "Sounds", "Voices", "Goober", "PodsAway" },
			{ "Sounds", "Voices", "Goober", "DoorsOpen" },
		},
		Drawn = { { "Models", "Events", "DropPod" } },
		Clips = {
			podClips.CLIPS.Ride.Id,
			podClips.CLIPS.Impact.Id,
			podClips.CLIPS.Seat.Id,
			podClips.CLIPS.GetOut.Id,
		},
	},
	-- A map with a rock roof on top of the Game's (MapCrystalsController, as the map comes in): what drills the squad through
	-- it, which the run waits for (the pods' Bore cues and the one with a drill), and RockRoof, all the rest of it.
	Cave = {
		Sounds = {},
		Effects = {},
		Picked = {
			{
				Folder = { "Sounds", "Events" },
				Prefixes = { "Bore", "BoulderBurst", "BoulderCrack" },
			},
		},
		Fetched = {},
		Drawn = {
			{ "Models", "Events", "DropPodCave" },
			{ "Models", "Events", "BoreHolePod" },
		},
	},
	RockRoof = {
		Sounds = {},
		Effects = {},
		Picked = { { Folder = { "Sounds", "Events" }, Prefixes = { "Crystal", "MapCrystal", "Rain" } } },
		Fetched = {},
		Drawn = {
			{ "Models", "Events", "UpgradePodCave" },
			{ "Models", "Events", "BoreHoleUpgrade" },
			{ "Models", "Events", "BoreHoleRobot" },
			{ "Models", "Events", "BoreHoleSocket" },
			{ "Models", "Events", "MeteorCrystal" },
		},
	},
	-- The tutorial's intro, a set for each stretch of it in the order it plays (StationController, FETCH_ORDER). Its dig,
	-- which the loading screen waits for: the cues, what is said in it, the meteor (it came down white, 2026-12-26), its
	-- blow and the green shard it carries. Of Bravo's 31 lines most are their rescue's: a new player waited for all of them.
	Dig = {
		Sounds = {},
		Effects = { "TRexFx" },
		Picked = {
			{
				Folder = { "Sounds", "Voices", "Bravo" },
				Prefixes = { "Reyes_Quiet", "Reyes_Command", "Reyes_Contact" },
			},
		},
		Fetched = { { "Sounds", "Station", "Dig" } },
		Drawn = {
			{ "Models", "Events", "Meteor", "green" },
			{ "Models", "Events", "MeteorCrystal", "green" },
			{ "Models", "Shards", "TRex" },
		},
		IsPainted = true,
	},
	-- The crystals that burst up out of the sand as it hits.
	Crystals = {
		Sounds = {},
		Effects = {},
		Picked = {},
		Fetched = {},
		Drawn = {
			{ "Models", "Events", "MeteorCrystal", "violet" },
			{ "Models", "Events", "MeteorCrystal", "pink" },
			{ "Models", "Events", "MeteorCrystal", "cyan" },
		},
		IsPainted = true,
	},
	-- Their stand: the dead climbing out and the T-Rex bursting up.
	Stand = {
		Sounds = {},
		Effects = { "EnemyFx", "TRexFx" },
		-- Only what he plays there (Dig): the rest of his bank is the boss's.
		Picked = {
			{ Folder = { "Sounds", "Bosses", "TRex" }, Prefixes = { "Crack", "Rebuild", "Rise", "Roar", "Sink" } },
		},
		Fetched = {
			{ "Animations", "Enemies", "Mummy" },
			{ "Animations", "Enemies", "MummyCat" },
			{ "Animations", "Enemies", "TRex" },
		},
		Drawn = {
			{ "Models", "Enemies", "Mummy" },
			{ "Models", "Enemies", "Mummy2" },
			{ "Models", "Enemies", "Mummy3" },
			{ "Models", "Enemies", "Mummy4" },
			{ "Models", "Enemies", "Mummy5" },
			{ "Models", "Enemies", "MummyCat" },
			{ "Models", "Enemies", "TRex" },
		},
		IsPainted = true,
	},
	-- The station: its room (its meshes and its studs), its cues, the commander's footsteps and headset, what hangs in its
	-- windows (and in the photo's), and the pod they sit in.
	Deck = {
		Sounds = {},
		Effects = {},
		-- Bravo's last words, over the radio.
		Picked = {
			{
				Folder = { "Sounds", "Voices", "Bravo" },
				Prefixes = { "Kane_FallBack", "Doc_KaneDown", "Mira_No", "Reyes_Anyone" },
			},
		},
		Fetched = {
			{ "Sounds", "Station", "Deck" },
			{ "Sounds", "Station", "Voice" },
			{ "Sounds", "Station", "Events" },
			{ "Sounds", "Station", "Intro" },
			{ "Sounds", "Footsteps", "Stone" },
			{ "Sounds", "Footsteps", "Hoof", "Stomp" },
			{ "Sounds", "Voices", "Goober" },
			{ "Models", "Station" },
		},
		Drawn = {
			{ "Models", "StationHeadset" },
			{ "Models", "SkyPieces" },
			{ "Models", "Events", "DropPod" },
		},
	},
	-- The drop: the planet it falls at and the meteors coming down on it.
	Drop = {
		Sounds = {},
		Effects = {},
		Picked = {},
		Fetched = { { "Sounds", "Events", "PodFall" } },
		Drawn = {
			{ "Models", "Events", "Meteor" },
			{ "Models", "Planet" },
			{ "Models", "PlanetSpread" },
		},
		IsPainted = true,
	},
	-- The landing and the dark pod (dropPodShow's Events cues). A skip cuts straight to it, past the Deck's: what both play
	-- is in both.
	Landing = {
		Sounds = {},
		Effects = {},
		Picked = {},
		Fetched = {
			{ "Sounds", "Station", "Intro" },
			{ "Sounds", "Events", "PodLand" },
			{ "Sounds", "Events", "DropPodSettle" },
			{ "Sounds", "Events", "DropPodLegs" },
			{ "Sounds", "Events", "DropPodBrake" },
			{ "Sounds", "Voices", "Goober" },
		},
		Drawn = { { "Models", "Events", "DropPod" } },
	},
	-- The tutorial's story on the dig (TutorialController, StationController's Cannon): the caller and the satellite,
	-- the ray's kit (Lich's, recoloured on the client) and the Cannon's beam, the sounds the Cannon's scene layers, and
	-- GOOBER for the photo.
	-- Fetched as the field is laid, minutes before they are wanted: drawn only as needed, the satellite came in late.
	Tutorial = {
		-- Fetched again on the field: GOOBER's lines there come minutes after the station's fetch.
		Sounds = { "Voices" },
		Effects = { "LichFx", "HumanFx" },
		Picked = {},
		Fetched = {
			{ "Sounds", "Station", "Field" },
			{ "Sounds", "Station", "Cannon" },
			{ "Sounds", "Station", "Space" },
			{ "Sounds", "Station", "Photo" },
		},
		Drawn = {
			{ "Models", "Satellite" },
			{ "Models", "OrbitalCaller" },
			{ "Models", "Stall", "TraderRobot" },
		},
		IsPainted = true,
	},
	-- The AFK world is the lobby's code.
	Lobby = {
		Sounds = { "Footsteps", "Equip", "Build", "Weapons", "Impacts", "Casings", "Debris" },
		Effects = { "StepFx", "EnemyFx", "LeaderboardFx", "ToadRideFx", "DragonFireFx" },
		-- The drop bays' pods (DropBayController): their doors, the launch's charge, hatch, fall and ride.
		Picked = {
			-- The blows, and the voices of the bodies the lobby has: the range's stand-ins (RangeCore) and the shows'
			-- crowd (their KINDS). The rest of the horde's comes down with the Game place.
			{
				Folder = { "Sounds", "Enemies" },
				Prefixes = {
					"Hit",
					"Crit",
					"Kills",
					"Mummy",
					"TombCat",
					"ExplodingStatue",
					"CrocBrute",
					"StoneColossus",
				},
			},
			{
				Folder = { "Sounds", "Events" },
				Prefixes = {
					"PodDoorClose",
					"PodUnlatch",
					"PodCharge",
					"PodDoorSlam",
					"PodFall",
					"DropPodChargeUp",
					"DropPodRide",
					-- The disco's first second, which plays as the event is heard of (Disco/Music).
					"DiscoFall",
				},
			},
			-- The Web of Fortune's (BlackMarketController): her cues as she takes, holds, sells and sends a player off,
			-- and the screen's. Its first visit is a walk into her mist, and every cue of it played late.
			{
				Folder = { "Sounds", "Bosses", "SpiderQueen" },
				Prefixes = {
					"Bind",
					"BladeHit",
					"Click",
					"FeetLand",
					"Flop",
					"Grip",
					"Haul",
					"Look",
					"Rear",
					"Reel",
					"Spit",
					"Taut",
					"Tear",
					"Whoosh",
				},
			},
		},
		-- The range's dummies and the shows' monsters: their clips, and their bodies staged as the Game place's. The
		-- market's held body plays clips of its own.
		Fetched = {
			{ "Animations", "Enemies" },
			{ "Animations", "MarketHeld" },
			{ "Sounds", "UI", "Shared" },
			{ "Sounds", "UI", "Mutation", "Soul" },
			{ "Sounds", "UI", "ClickHud" },
			{ "Sounds", "UI", "HoverHud" },
			{ "Sounds", "UI", "InviteGift" },
			{ "Sounds", "Lobby", "MonsterBox" },
			{ "Sounds", "UI", "StarterPack" },
			{ "Sounds", "UI", "Bundles" },
			{ "Sounds", "UI", "WeaponUpgrade" },
			{ "Sounds", "UI", "Order" },
		},
		Drawn = { { "Models", "Enemies" }, { "Models", "RideToad" } },
	},
} :: { [string]: TPlace })

-- What each of the run's events plays and draws past what the Game place does, by its kind's Name (EventsService's
-- Kinds): its cues under Sounds.Events by the prefixes of their names (the cues it borrows from another event's too),
-- folders fetched whole (paths from ReplicatedStorage), and its models under Models.Events, staged (a folder's
-- children each). Its bodies are enemies, which come with the place.
type TEvent = { Cues: { string }, Fetched: { { string } }?, Drawn: { string } }
local EVENTS = table.freeze({
	Treasure = { Cues = { "GoldArrive", "GemArrive" }, Fetched = { { "Sounds", "Treasure" } }, Drawn = {} },
	Totem = { Cues = { "Totem" }, Drawn = { "CursedTotem" } },
	Hunt = { Cues = { "Hunt", "Mound" }, Drawn = {} },
	Meteor = { Cues = { "Meteor", "Crystal" }, Drawn = { "Meteor", "MeteorCrystal" } },
	Drill = { Cues = { "Drill", "CrystalMined" }, Drawn = { "GemDrill" } },
	Potato = { Cues = { "Potato", "CrystalBurst", "CrystalTick" }, Drawn = { "HotPotato" } },
	Crusher = { Cues = { "Crusher" }, Drawn = { "Crusher" } },
	Boulder = { Cues = { "Boulder", "DrillLand", "DrillWreck" }, Drawn = { "BoulderRun", "BoulderMark" } },
	-- Its turrets' gun is no player's, so no ladder fetches its sounds.
	Siege = {
		Cues = { "Siege", "CrystalHit", "CrystalMined" },
		Fetched = { { "Sounds", "Guns", "SiegeShot" }, { "Sounds", "Guns", "SiegeRelease" } },
		Drawn = { "CrystalSiege" },
	},
} :: { [string]: TEvent })

-- The same for what each mission's stages play and draw, by its data's Name (MissionsController), its models by their
-- paths under ReplicatedStorage.Models; Voice is GOOBER's line as it is done (TMission.Debrief); Banks, whole folders
-- or single Sounds under Sounds.
type TMission = { Cues: { string }, Voice: string, Drawn: { { string } }, Banks: { { string } }? }
local MISSIONS = table.freeze({
	-- Drawn from the meteor shower's pieces; in a cave they come up out of the floor (rootCrystalShow's Root cues).
	Crystals = {
		Cues = { "Meteor", "Crystal", "Root" },
		Voice = "CaveDone",
		Drawn = { { "Events", "Meteor" }, { "Events", "MeteorCrystal" }, { "Events", "BoreHoleRoot" } },
	},
	-- Its own cues, the Gem Drill's it shares and a soul's.
	Drill = {
		Cues = { "Mega", "Drill", "SiegeSoul" },
		Voice = "DrillDone",
		Drawn = { { "Missions", "MegaDrill" }, { "Events", "BoreHoleMega" } },
	},
	-- An opening's cues are its own, the rest the other machines' (breakerShow's CUES).
	Bravo = {
		Cues = {
			"Breaker",
			"CrystalTick",
			"MegaLand",
			"DrillFall",
			"DrillLeg",
			"MoundHit",
			"RootRumble",
			"RootBurst",
			"SiegeSoul",
		},
		Voice = "BravoDone",
		Drawn = { { "Missions", "Breaker" }, { "Events", "MeteorCrystal" } },
		-- The four's own scenes (bravoHome), what they say in them, and the hug's music, whose swell lands on one of its hits.
		Banks = { { "BravoHome" }, { "Voices", "Bravo" }, { "Music", "HugMusic" } },
	},
	-- All else of his ambushes is the boss's own, who is the next boss from the run's start (Boss).
	TRex = { Cues = {}, Voice = "RexDone", Drawn = {} },
} :: { [string]: TMission })

-- A boss's own pieces past its sound bank, by ModelName: the kits it throws (the Spider Queen's beats are thrown in
-- the T-Rex's kit too), models under Models staged, and sounds it borrows from another bank (spiderSounds.STAND_INS),
-- paths from ReplicatedStorage. `Loose`: the ones of a folder of Models he throws and wears, out of all it holds (the
-- rest is his story scenes', which fetch their own).
type TBossExtra = {
	Effects: { string },
	Drawn: { string }?,
	Loose: { Folder: string, Names: { string } }?,
	Sounds: { { string } }?,
}
-- The Spider Queen's, in her shell or out of it.
local QUEEN: TBossExtra = {
	Effects = { "SpiderFx", "TRexFx" },
	Sounds = {
		{ "Sounds", "Bosses", "TRex", "Collapse" },
		{ "Sounds", "Bosses", "TRex", "Fall" },
		{ "Sounds", "Bosses", "QueenStory" },
	},
}
local BOSS_EXTRAS = table.freeze({
	TRex = {
		Effects = { "TRexFx" },
		Drawn = { "Dynamite" },
		-- His name's hit in the tutorial's intro: here and not in PLACES, whose banks Refresh never fetches again.
		Sounds = { { "Sounds", "Station", "Intro", "CardHit" } },
	},
	BrokenTRex = { Effects = { "TRexFx" }, Drawn = { "Dynamite" } },
	-- His moves throw the T-Rex's kit and one built in code (Client/Utils/crystalRexFx).
	CrystalTRex = {
		Effects = { "TRexFx" },
		Drawn = { "Dynamite" },
		Loose = {
			Folder = "TRexStory",
			Names = {
				"Heart",
				"HeartDark",
				"Spear",
				"Twins",
				"Slab",
				"Clump",
				"Needle",
				"Sliver",
				"Chip",
				"Dart",
				"Fork",
				"Row1",
				"Row2",
				"Row3",
				"Shards",
			},
		},
		Sounds = { { "Sounds", "Bosses", "CrystalTRex" }, { "Sounds", "Bosses", "TRexStory" } },
	},
	SpiderQueen = QUEEN,
	-- Out of it she throws her own eggs (Client/Utils/redQueenEggs).
	RedQueen = {
		Effects = QUEEN.Effects,
		Loose = { Folder = "QueenStory", Names = { "RedEggs" } },
		Sounds = {
			{ "Sounds", "Bosses", "RedQueen" },
			{ "Sounds", "Bosses", "TRex", "Collapse" },
			{ "Sounds", "Bosses", "TRex", "Fall" },
			{ "Sounds", "Bosses", "QueenStory" },
		},
	},
	-- What he throws is built in code (Client/Utils/coreGiantFx).
	CrystalGiant = { Effects = {}, Sounds = { { "Sounds", "Bosses", "CrystalGiant" } } },
	MoltenGiant = { Effects = {}, Sounds = { { "Sounds", "Bosses", "MoltenGiant" } } },
	ShatteredGiant = { Effects = {}, Sounds = { { "Sounds", "Bosses", "ShatteredGiant" } } },
	TheCore = { Effects = {}, Sounds = { { "Sounds", "Bosses", "TheCore" } } },
} :: { [string]: TBossExtra })

-- What a worn piece's trick plays, by TEquipment.Trick: its folder under Sounds.Equipment, the kits it throws and the
-- folder of models it clones (Models.Equipment's).
type TTrickExtra = { Sounds: string, Effects: { string }, Drawn: string? }
local TYRANT: TTrickExtra = { Sounds = "Tyrant", Effects = { "TRexFx" } }
local BROOD: TTrickExtra = { Sounds = "Brood", Effects = { "SpiderFx", "TRexFx" } }
local TRICK_EXTRAS = table.freeze({
	Roar = TYRANT,
	BoneShield = TYRANT,
	Stomp = TYRANT,
	Bite = BROOD,
	SilkTrail = BROOD,
	Impale = BROOD,
	SoulJar = { Sounds = "Lich", Effects = { "SoulFx" } },
	Trophies = { Sounds = "Minotaur", Effects = { "TrophyFx" } },
	Service = { Sounds = "Goober", Effects = { "GooberFx" }, Drawn = "MiniGooberGoods" },
	CrystalPull = { Sounds = "CrystalHeart", Effects = {}, Drawn = "HeartCrystals" },
	Hatch = { Sounds = "EggSac", Effects = {}, Drawn = "Hatchling" },
	WarCall = { Sounds = "WarHorn", Effects = { "WarHornFx" } },
	Hoard = { Sounds = "DragonHoard", Effects = { "DragonFireFx" } },
} :: { [string]: TTrickExtra })

-- PreloadAsync alone does not ready a model: it skips SurfaceAppearance (every model of ours is textured by one), and
-- what it fetches for an instance outside the scene may be dropped from memory (ContentProvider's reference). So each
-- model also gets a copy in the scene: held just behind the camera while the engine loads it (out of the picture, near
-- enough that a mesh's finest level of detail is the one asked for), then parked far under the world for good, which
-- keeps its mesh and textures loaded as the pools' parked rigs keep theirs. BEHIND is to the copy's nearest point,
-- never its middle: a boss is 41 studs long, and held by its middle its front half stood in the picture.
local STAGE = table.freeze({
	BEHIND = 8,
	SECONDS = 3,
	-- Once the world is in view, copies stop for the frame past this many instances: the engine takes in what is put in
	-- the scene after our turn is over (32 ms of it in one frame on a PC, in the middle of a fight).
	INSTANCES = 40,
	PARKED = CFrame.new(0, -4400, 0),
})

-- What a warm fetched, held under its name (`Class 3`, `Gun 12 0`, `Event Drill`, `Boss 40`, `Place Game`, `Trick
-- Roar`) from its warm until it is let go (forget), so a second word for the same class or gun (every Worn, every Sync)
-- costs nothing: its Sounds (Refresh fetches a held group's again), the sources it staged copies of and those copies.
type TGroup = {
	Name: string,
	Sounds: { Sound },
	Heard: { [Sound]: boolean },
	Staged: { Instance },
	Holders: { Model },
	IsHeld: boolean,
	-- A place's or a Set's, too big to fetch again every countdown (Refresh) and behind every other group's in the
	-- queue.
	IsBank: boolean,
	-- How its Sounds wait: "Now" for what a player holds or does (HANDS), which no fight keeps waiting.
	Wait: "Now" | "Later",
	-- Every Sound of it has been asked for (hearOnce): with none still waiting, all of it is here.
	IsAsked: boolean,
	-- Everything of it but its Sounds has been fetched, and its copies staged; and when (os.clock).
	IsIn: boolean,
	InAt: number,
	-- The loading screen waits for it (InOrder's at-once): its copies stand before the lens under that cover.
	IsOpening: boolean,
}
local groups: { [string]: TGroup } = {}
-- Instances already sent to PreloadAsync, for good (families and kits are shared between classes and guns), and the
-- sources a held group has a staged copy of.
local sent: { [Instance]: boolean } = {}
local staged: { [Instance]: boolean } = {}
local clips: { [string]: Animation } = {}
local warnedKinds: { [string]: boolean } = {}
-- Each Set fetched in full, and the calls waiting on each one still coming.
local setsReady: { [string]: boolean } = {}
local setWaiters: { [string]: { () -> () } } = {}
-- The copies still held behind the camera, each in a Model of its own (an equipment look is a Folder), and the folder
-- every copy stands in.
local warming: { Model } = {}
-- How far each staged copy reaches from its pivot (half its box's diagonal).
local reach: { [Model]: number } = {}
-- The copies of what the loading screen waits for: before the lens under it, not behind (placeStaged).
local opening: { [Model]: true } = {}
local stage: Folder? = nil
-- When each leaves the camera (os.clock): on its own, or a place's hundreds were all moved every frame until the last.
local stagedUntil: { [Model]: number } = {}
local stageStep: RBXScriptConnection? = nil
-- The Sounds waiting or loading, and how each waits: "Now" whatever goes on, "Later" slowly while monsters are about; the
-- ones waiting, in order from `hearNext`; the ones still loading and when each started; every one that has come in.
type TWait = "Now" | "Later"
local queued: { [Sound]: TWait } = {}
local came: { [Sound]: boolean } = {}
-- Of those loading, the ones left to come by themselves (stepHear).
local unasked: { [Sound]: boolean } = {}
local hearQueue: { Sound } = {}
local hearNext = 1
local hearing: { Sound } = {}
local hearingSince: { number } = {}
local hearStep: RBXScriptConnection? = nil
local isFighting = false
local lastHeardAt = -math.huge
local rushUntil = -math.huge
-- The groups of what players hold and do, by the first word of their names.
local HANDS = table.freeze({ Gun = true, Class = true, Trick = true })
-- Everything fetched and staged once the world is in view takes turns: this many seconds of a frame for all of it
-- together. The stall's four classes at once were a frame of 281 ms on a phone.
local TURN_SECONDS = 0.003
local turns: { thread } = {}
local turnEndsAt = 0
local turnStep: RBXScriptConnection? = nil
-- The fetches gone about one after another (InOrder), nil with none: the first words of the groups fetched at once and of the
-- rest in their order, the ones waiting, and the one going on. All at once they share the line, and what is wanted
-- first comes in last.
type TOrdered = {
	AtOnce: { string },
	Order: { string },
	Waiting: { { Group: TGroup, Run: () -> () } },
	Current: TGroup?,
	IsRunning: boolean,
}
local ordered: TOrdered? = nil
-- The next goes on after this long whatever is still missing: one picture that never comes holds up nothing.
local ORDER_SECONDS = 10
-- A staged copy counts as painted this long after it was put by the lens, its images here.
local PAINT_SECONDS = 0.6
-- The instances staged in this frame's turns, and who waits for the next one's.
local stagedNow = 0
local waitingNext: { thread } = {}

local function stepTurns()
	turnEndsAt = os.clock() + TURN_SECONDS
	stagedNow = 0
	table.move(waitingNext, 1, #waitingNext, #turns + 1, turns)
	table.clear(waitingNext)
	repeat
		local waiting = table.remove(turns, 1)
		if waiting then task.spawn(waiting) end
	until not waiting or os.clock() >= turnEndsAt
	turnEndsAt = 0
	if turns[1] or waitingNext[1] then return end
	local step = turnStep
	if step then step:Disconnect() end
	turnStep = nil
end

-- Yields in `list` (turns, or waitingNext) until stepTurns comes to it.
local function waitIn(list: { thread })
	table.insert(list, coroutine.running())
	if not turnStep then turnStep = RunService.Heartbeat:Connect(frameLabel("WarmAssetsTurns", stepTurns)) end
	coroutine.yield()
end

-- Yields until there is time left for a piece of work in this frame's turns. At once under the loading screen, which
-- hides a long frame and is waited on.
local function takeTurn()
	if not LoadingGate.IsLifted or os.clock() < turnEndsAt then return end
	waitIn(turns)
end

-- Yields to the next frame's turns once this one's have staged enough (STAGE.INSTANCES).
local function takeStageTurn()
	takeTurn()
	if LoadingGate.IsLifted and stagedNow >= STAGE.INSTANCES then waitIn(waitingNext) end
end

local function folderAt(path: { string }): Instance?
	local at: Instance? = ReplicatedStorage
	for _, name in path do
		at = if at then at:FindFirstChild(name) else nil
	end
	return at
end

-- A new group named `name` (`isBank`: TGroup's IsBank), nil when one is held already.
local function newGroup(name: string, isBank: boolean?): TGroup?
	if groups[name] then return nil end
	local group: TGroup = {
		Name = name,
		Sounds = {},
		Heard = {},
		Staged = {},
		Holders = {},
		IsHeld = true,
		IsBank = isBank == true,
		Wait = if HANDS[string.match(name, "^%a+") or ""] then "Now" else "Later",
		IsAsked = false,
		IsIn = false,
		InAt = math.huge,
		IsOpening = false,
	}
	groups[name] = group
	return group
end

-- Lets go of group `name`: Refresh no longer fetches its sounds again and its staged copies go, so the engine may drop
-- what they loaded when it needs the room. Warmed again, it is fetched again.
local function forget(name: string)
	local group = groups[name]
	if not group then return end
	groups[name] = nil
	group.IsHeld = false
	for _, source in group.Staged do
		staged[source] = nil
	end
	for _, holder in group.Holders do
		local index = table.find(warming, holder)
		if index then table.remove(warming, index) end
		reach[holder] = nil
		opening[holder] = nil
		stagedUntil[holder] = nil
		holder:Destroy()
	end
end

-- Lets go of every group whose name starts with `prefix`, but `keep`.
local function forgetAll(prefix: string, keep: { string }?)
	for name in groups do
		if string.sub(name, 1, #prefix) == prefix and not (keep and table.find(keep, name)) then forget(name) end
	end
end

-- Every warm lists what it needs whole, already sent or not: a group's sounds are its own (Refresh), PreloadAsync
-- skips what was sent (fetch).
local function addOnce(instance: Instance?, into: { Instance })
	if not instance or table.find(into, instance) then return end
	table.insert(into, instance)
end

-- A model fetched and staged: `copies` are the instances a copy of each is staged for (a family folder's children).
local function addDrawn(instance: Instance?, into: { Instance }, drawn: { Instance }, copies: { Instance }?)
	if not instance or table.find(into, instance) then return end
	addOnce(instance, into)
	for _, copied in copies or { instance } do
		table.insert(drawn, copied)
	end
end

-- Every child of `folder` whose name starts with one of `prefixes`.
local function addPrefixed(folder: Instance, prefixes: { string }, into: { Instance })
	for _, child in folder:GetChildren() do
		local name = child.Name
		for _, prefix in prefixes do
			if string.sub(name, 1, #prefix) ~= prefix then continue end
			addOnce(child, into)
			break
		end
	end
end

-- The bags a gun's data names (Sound, CycleSound, FlightSound, ..., a Strike's Sound one table down).
local function addSoundFields(record: { [string]: any }, sounds: Instance, into: { Instance })
	for key, value in record do
		if type(key) ~= "string" then continue end
		if type(value) == "string" and string.sub(key, -5) == "Sound" then
			addOnce(sounds:FindFirstChild(value), into)
		elseif type(value) == "table" and key ~= "Skins" then
			for innerKey, innerValue in value do
				if
					type(innerKey) == "string"
					and type(innerValue) == "string"
					and string.sub(innerKey, -5) == "Sound"
				then
					addOnce(sounds:FindFirstChild(innerValue), into)
				end
			end
		end
	end
end

local function addEquipment(modelName: string, into: { Instance }, drawn: { Instance })
	if modelName == "" then return end
	local equipment = folderAt({ "Models", "Equipment" })
	addDrawn(if equipment then equipment:FindFirstChild(modelName) else nil, into, drawn)
end

-- The clip `id` (a content id) among `into`, once: the Animation is kept, as what PreloadAsync fetched may be dropped
-- with its instance.
local function addClip(id: string, into: { Instance })
	if clips[id] then return end
	local clip = Instance.new("Animation")
	clip.AnimationId = id
	clips[id] = clip
	table.insert(into, clip)
end

local function addFamily(family: TFamily, into: { Instance }, drawn: { Instance })
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	for _, name in family.Effects do
		local kit = if effects then effects:FindFirstChild(name) else nil
		addOnce(kit, into)
		builtAhead.Want(name)
		-- Its painted shapes (paintedShapes) are models like any other: one first drawn by its cast is not there for it.
		local shapes = if kit then kit:FindFirstChild("Shapes") else nil
		if shapes then addDrawn(shapes, into, drawn, shapes:GetChildren()) end
	end
	local models = ReplicatedStorage:FindFirstChild("Models")
	for _, name in family.Models do
		local found = if models then models:FindFirstChild(name) else nil
		if not found then continue end
		local copies = if found:IsA("Folder") then found:GetChildren() else nil
		addDrawn(found, into, drawn, copies)
	end
	for _, id in family.Clips or {} do
		if id ~= 0 then addClip(`rbxassetid://{id}`, into) end
	end
	local sounds = folderAt({ "Sounds", "Abilities" })
	if sounds then addPrefixed(sounds, family.Sounds, into) end
end

-- A copy nothing touches, hears or sees lit: anchored, out of every query, no shadow, its emitters and lights off.
local function quiet(copy: Instance)
	local all = copy:GetDescendants()
	table.insert(all, copy)
	for _, descendant in all do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.CastShadow = false
		elseif
			descendant:IsA("ParticleEmitter")
			or descendant:IsA("Light")
			or descendant:IsA("Beam")
			or descendant:IsA("Trail")
		then
			(descendant :: any).Enabled = false
		elseif descendant:IsA("Sound") then
			descendant.Volume = 0
		end
	end
end

local function stageFolder(): Folder
	local found = stage
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "WarmAssets"
	made.Parent = Workspace
	stage = made
	return made
end

-- `holder` behind the camera at `view`, parked with none. What the loading screen waits for stands before the lens while
-- that covers it: a texture is only sure to be ready once it is drawn, and only there does nobody see it.
local function placeStaged(holder: Model, view: CFrame?)
	local away = STAGE.BEHIND + (reach[holder] or 0)
	if opening[holder] and not LoadingGate.IsLifted then away = -away end
	holder:PivotTo(if view then view * CFrame.new(0, 0, away) else STAGE.PARKED)
end

local function stepStage()
	local camera = Workspace.CurrentCamera
	local now = os.clock()
	-- In the order they came, so the first still held ends what is over.
	while warming[1] and (not camera or now >= stagedUntil[warming[1]]) do
		local holder = table.remove(warming, 1) :: Model
		stagedUntil[holder] = nil
		placeStaged(holder, nil)
	end
	for _, holder in warming do
		placeStaged(holder, (camera :: Camera).CFrame)
	end

	if warming[1] then return end
	local step = stageStep
	if step then step:Disconnect() end
	stageStep = nil
end

-- A copy of each of `drawn` that has none put in the scene for `group`, each on its turn (takeTurn: it yields) until the
-- group is let go, held behind the camera for STAGE.SECONDS, then parked. Placed as it is made, so none
-- is ever seen where its source stands.
local function stageCopies(drawn: { Instance }, group: TGroup)
	for _, source in drawn do
		takeStageTurn()
		if not group.IsHeld then return end
		if staged[source] then continue end
		staged[source] = true
		table.insert(group.Staged, source)
		local holder = Instance.new("Model")
		holder.Name = source.Name
		local copy = source:Clone()
		quiet(copy)
		stagedNow += #copy:GetDescendants() + 1
		copy.Parent = holder
		local middle, size = holder:GetBoundingBox()
		holder.WorldPivot = middle
		reach[holder] = size.Magnitude / 2
		if group.IsOpening then opening[holder] = true end
		local camera = Workspace.CurrentCamera
		placeStaged(holder, if camera then camera.CFrame else nil)
		holder.Parent = stageFolder()
		table.insert(warming, holder)
		table.insert(group.Holders, holder)

		stagedUntil[holder] = os.clock() + STAGE.SECONDS
		if not stageStep then stageStep = RunService.PreRender:Connect(frameLabel("WarmAssetsStage", stepStage)) end
	end
end

-- Whether monsters about slow what is fetched (HEAR.FIGHT_GAP_SECONDS): off for the benchmark's `turns/` alone.
warmAssets.IsHeldBack = true

-- Gives `sound` its id again, which fetches it as the first time did, where it stands. Never by a start and a stop: **a
-- stop while it loads holds the engine's sound step until it is in** (two frames of 800 ms at a phone's join; in a match,
-- 420 to 560 ms after 7 of 17 lots of 15, against none this way; all of both came back, 2026-12-26). One playing is
-- loading already.
local function fetchAgain(sound: Sound)
	if sound.Playing then return end
	local id = sound.SoundId
	sound.SoundId = ""
	sound.SoundId = id
end

-- Lets go of the Sounds that have loaded (or been given up on), then has a few more fetched. One given its id just now
-- fetches itself, and so does one still loading from elsewhere. One that had come and been let go of is given its id again,
-- and so is one that has not come by itself in GIVE_UP_SECONDS.
local function stepHear()
	local now = os.clock()
	for i = #hearing, 1, -1 do
		local sound = hearing[i]
		local isIn = sound.IsLoaded
		if not isIn and now - hearingSince[i] < HEAR.GIVE_UP_SECONDS then continue end
		if not isIn and sound.Parent and unasked[sound] then
			unasked[sound] = nil
			hearingSince[i] = now
			fetchAgain(sound)
			continue
		end
		unasked[sound] = nil
		queued[sound] = nil
		if isIn then came[sound] = true end
		local last = #hearing
		hearing[i] = hearing[last]
		hearingSince[i] = hearingSince[last]
		hearing[last] = nil
		hearingSince[last] = nil
	end

	local tier = GraphicsQualityController.Tier()
	local perFrame, inFlight = HEAR.PER_FRAME[tier], HEAR.IN_FLIGHT[tier]
	local gap = if isFighting and warmAssets.IsHeldBack and now >= rushUntil then HEAR.FIGHT_GAP_SECONDS[tier] else 0
	local started = 0
	while started < perFrame and #hearing < inFlight and hearNext <= #hearQueue do
		local sound = hearQueue[hearNext]
		if gap > 0 and queued[sound] == "Later" and (#hearing > 0 or now - lastHeardAt < gap) then break end
		hearNext += 1
		SoundsCore.Wake(sound)
		if sound.IsLoaded or not sound.Parent or sound.SoundId == "" then
			queued[sound] = nil
			continue
		end
		if came[sound] then
			fetchAgain(sound)
		else
			unasked[sound] = true
		end
		started += 1
		lastHeardAt = now
		table.insert(hearing, sound)
		table.insert(hearingSince, now)
	end

	if #hearing > 0 or hearNext <= #hearQueue then return end
	table.clear(hearQueue)
	hearNext = 1
	local step = hearStep
	if step then step:Disconnect() end
	hearStep = nil
end

-- Queues `sound` for stepHear unless it is loaded or already waiting: ahead of all that waits, but a bank's behind it (a
-- phone takes minutes over a place's sounds, and the held gun's waited for them), and never one that a fight keeps
-- waiting ahead of one it does not.
local function queueHear(sound: Sound, wait: TWait, isFirst: boolean)
	if queued[sound] or sound.IsLoaded then return end
	queued[sound] = wait
	local place = if isFirst then hearNext else #hearQueue + 1
	while wait == "Later" and place <= #hearQueue and queued[hearQueue[place]] == "Now" do
		place += 1
	end
	table.insert(hearQueue, place, sound)
	if not hearStep then hearStep = RunService.Heartbeat:Connect(frameLabel("WarmAssetsHear", stepHear)) end
end

-- Every Sound in or under `assets`, woken on its turn (stepHear: the tree's come with no SoundId, and one fetches its
-- audio from the moment it has one). PreloadAsync fails on an audio asset this client has not played yet (13 of 13 takes a
-- bag, even one at a time, 2026-12-11). The engine lets go of hundreds
-- again as it needs the room, and only a start, or its id given again (fetchAgain), brings one back. What a Sound loads is
-- kept only while a loaded Sound holds it (a muted copy started and destroyed had lost it 45 s later, the source
-- started where it stands had not), and even then not for good: a match's earliest fetches were unloaded again a
-- minute in (the boss bank, 20 gun takes), so what a held group has lost is fetched again (hearAgain). It yields
-- (takeTurn).
local function hearOnce(assets: { Instance }, group: TGroup)
	for _, asset in assets do
		local all = asset:GetDescendants()
		table.insert(all, asset)
		for _, sound in all do
			if not sound:IsA("Sound") or group.Heard[sound] then continue end
			takeTurn()
			if not group.IsHeld then return end
			group.Heard[sound] = true
			table.insert(group.Sounds, sound)
			queueHear(sound, group.Wait, not group.IsBank)
		end
	end
	group.IsAsked = true
end

-- Fetches again every sound of `group` that has been unloaded since it was fetched.
local function hearAgain(group: TGroup)
	for _, sound in group.Sounds do
		if sound.Parent then queueHear(sound, group.Wait, not group.IsBank) end
	end
end

-- PreloadAsync on each of `asked` on a turn of its own (it walks all of one before it first yields), all of them
-- loading at once. Yields until the last is in or has failed.
local function preload(asked: { any })
	local left = #asked
	if left == 0 then return end
	local waiting: thread? = nil
	for _, one in asked do
		takeTurn()
		task.spawn(function()
			pcall(ContentProvider.PreloadAsync, ContentProvider, { one })
			left -= 1
			if left == 0 and waiting then task.spawn(waiting) end
		end)
	end
	if left == 0 then return end
	waiting = coroutine.running()
	coroutine.yield()
end

-- Whether every Sound of `group` is here, but for what the client gave up on (HEAR.GIVE_UP_SECONDS).
local function isHeard(group: TGroup): boolean
	if not group.IsAsked then return false end
	for _, sound in group.Sounds do
		if queued[sound] and not sound.IsLoaded then return false end
	end

	return true
end

-- Where group `name` comes in `names` (their first words), nil where it does not.
local function placeIn(names: { string }, name: string): number?
	for index, first in names do
		if string.sub(name, 1, #first) == first then return index end
	end
	return nil
end

-- Goes about the fetches of `list` one after another, the first in its order next, whatever has been asked for
-- meanwhile. Behind the loading screen's hold: what is fetched at once is what that waits for. The next goes once the
-- models of the one before it are in, its sounds one group behind: waiting for those too, the models came so late that
-- they were staged through the pod's drop. No further ahead, or a skip's sounds would wait behind them all (SkipTo).
local function runOrdered(list: TOrdered)
	list.IsRunning = true
	local before: TGroup? = nil
	while true do
		LoadingGate.WaitHeld()
		local best, bestAt = 0, math.huge
		for index, waiting in list.Waiting do
			local at = placeIn(list.Order, waiting.Group.Name) or #list.Order + 1
			if at < bestAt then
				best, bestAt = index, at
			end
		end
		if best == 0 then break end

		local nextUp = table.remove(list.Waiting, best) :: { Group: TGroup, Run: () -> () }
		local group = nextUp.Group
		list.Current = group
		task.spawn(nextUp.Run)
		local since = os.clock()
		while
			list.Current == group
			and group.IsHeld
			and not (group.IsIn and (not before or isHeard(before)))
			and os.clock() - since < ORDER_SECONDS
		do
			task.wait()
		end
		before = group
	end
	list.Current = nil
	list.IsRunning = false
	-- All of it is in: whatever is asked for from here on is fetched as it always is.
	if ordered == list then ordered = nil end
end

-- `run` (it yields) fetches all of `group`: now, or on its turn while there is an order.
local function start(group: TGroup, run: () -> ())
	local function whole()
		if group.IsHeld then run() end
		group.IsIn = true
		group.InAt = os.clock()
	end
	local list = ordered
	group.IsOpening = list ~= nil and placeIn(list.AtOnce, group.Name) ~= nil
	if not list or group.IsOpening then
		task.spawn(whole)
		return
	end
	table.insert(list.Waiting, { Group = group, Run = whole })
	if not list.IsRunning then task.spawn(runOrdered, list) end
end

-- The pictures the models under `drawn` are painted with, each once: PreloadAsync passes a SurfaceAppearance over, and
-- nothing says when one has come, but as a picture it is fetched and waited for like any other. `hasGlows`: the masks
-- of what glows on them too.
function warmAssets.PaintsOf(drawn: { Instance }, hasGlows: boolean?): { string }
	local pictures: { string } = {}
	local seen: { [string]: true } = {}
	local function add(picture: string?)
		if not picture or seen[picture] then return end
		seen[picture] = true
		table.insert(pictures, picture)
	end
	for _, model in drawn do
		for _, paint in model:GetDescendants() do
			if not paint:IsA("SurfaceAppearance") then continue end
			-- Not ColorMap: a game's script may not read that one.
			add(paint.ColorMapContent.Uri)
			if hasGlows then add(paint.EmissiveMaskContent.Uri) end
		end
	end
	return pictures
end

-- `pictures` (content ids) added to `asked` for preload.
local function addPictures(pictures: { string }, asked: { any })
	for _, picture in pictures do
		if picture == "" then continue end
		-- Never as a bare id: PreloadAsync fails those (preloadAssets).
		local label = Instance.new("ImageLabel")
		label.Image = picture
		table.insert(asked, label)
	end
end

-- Every sound among `assets` is fetched by hearOnce. PreloadAsync walks the rest's descendants for their content (a
-- model's meshes, a kit's particle textures) unless they were sent before, then the models in `drawn` (all among
-- `assets`) are staged for `group`, unless it was let go meanwhile. It yields, so it runs on its own thread, a piece a
-- turn (takeTurn); a failed fetch is only fetched again on first use. `isPainted`: something waits for it to be drawn
-- (IsDrawn), so it is in only once its paint is, and what another group has asked for already is waited for too.
local function fetch(assets: { Instance }, drawn: { Instance }, group: TGroup, isPainted: boolean?)
	start(group, function()
		-- On its turn: what a group far back in an order had marked as sent, an earlier one would have gone without.
		local sounds = ReplicatedStorage:FindFirstChild("Sounds")
		local rest: { Instance } = {}
		for _, asset in assets do
			if asset:IsA("Sound") or (sounds and asset:IsDescendantOf(sounds)) then continue end
			if sent[asset] and not isPainted then continue end
			sent[asset] = true
			table.insert(rest, asset)
		end
		if isPainted then addPictures(warmAssets.PaintsOf(drawn), rest) end

		hearOnce(assets, group)
		preload(rest)
		stageCopies(drawn, group)
	end)
end

-- The group of gun `gunId` in look `look` (nil: every look).
local function gunGroup(gunId: number, look: number?): string
	return `Gun {gunId} {look or "every"}`
end

-- The families (FAMILIES) class `class`'s abilities, ultimate and passive draw with.
local function familiesOf(class: TData.TClass): { [string]: boolean }
	local families: { [string]: boolean } = {}
	local kinds = table.create(4)
	for _, ability in class.Abilities do
		table.insert(kinds, ability.Kind)
	end
	if class.Ultimate then table.insert(kinds, class.Ultimate.Kind) end
	if class.Passive and class.Passive.Kind then table.insert(kinds, class.Passive.Kind) end
	for _, kind in kinds do
		local family = KIND_FAMILIES[kind]
		if family then
			families[family] = true
		elseif not warnedKinds[kind] then
			warnedKinds[kind] = true
			warn(`[warmAssets] no family for the kind {kind}: its assets come down on first use`)
		end
	end
	return families
end

-- The bags gun `gun` plays under Sounds.Guns: those named after its ModelName or its extra prefixes, and those its data
-- names.
local function addGunSounds(gun: TData.TGun, into: { Instance })
	local sounds = folderAt({ "Sounds", "Guns" })
	if not sounds then return end
	local extra = GUN_EXTRAS[gun.ModelName]
	local prefixes = { gun.ModelName }
	for _, prefix in (if extra then extra.Sounds else nil) or {} do
		table.insert(prefixes, prefix)
	end
	addPrefixed(sounds, prefixes, into)
	addSoundFields(gun :: any, sounds, into)
end

-- Fetches the assets of class `classId` (an EClassesIds; an unknown one does nothing).
function warmAssets.Class(classId: number)
	local class = DataCore.Classes.ById[classId]
	if not class then return end
	local group = newGroup(`Class {classId}`)
	if not group then return end

	local assets: { Instance } = {}
	local drawn: { Instance } = {}
	for name in familiesOf(class) do
		addFamily(FAMILIES[name], assets, drawn)
	end

	-- Its own parts, what they are heard with (the Slime Hat) and what its movement brings (the Stone Wings), which a cast
	-- lends to a body wearing none.
	for _, lookName in class.Looks or {} do
		local look = EquipmentCore.LookByName[lookName]
		if not look then continue end
		addEquipment(look.ModelName, assets, drawn)
		addOnce(folderAt({ "Sounds", "Cosmetics", look.ModelName }), assets)
		local brings = if look.Cosmetic then look.Cosmetic.Brings else nil
		local brought = if brings then EquipmentCore.LookByName[brings] else nil
		if brought then addEquipment(brought.ModelName, assets, drawn) end
	end

	fetch(assets, drawn, group)
end

-- Fetches the assets of gun `gunId` in look `look` (GunsCore.Look), or in every look it has when nil (the lobby's
-- screens show them all); an unknown gun does nothing.
function warmAssets.Gun(gunId: number, look: number?)
	local gun = DataCore.Weapons.ById[gunId]
	if not gun then return end
	local group = newGroup(gunGroup(gunId, look))
	if not group then return end

	local assets: { Instance } = {}
	local drawn: { Instance } = {}
	local extra = GUN_EXTRAS[gun.ModelName]
	if look then
		addDrawn(GunsCore.GetModel(GunsCore.Look(gun, look)), assets, drawn)
	else
		addDrawn(GunsCore.GetModel(gun), assets, drawn)
		for each, skin in gun.Skins or {} do
			-- The gold is the gun's own meshes in small maps: nothing to wait for, and a second copy of every gun.
			if skin.IsGold then continue end
			addDrawn(GunsCore.GetModel(GunsCore.Look(gun, each)), assets, drawn)
		end
	end
	local guns = folderAt({ "Models", "Guns", gun.Rarity })
	if guns and extra and extra.Models then
		local golds = if look and GunsCore.Look(gun, look).IsGold then folderAt({ "Models", "GoldGuns" }) else nil
		for _, name in extra.Models do
			addDrawn((if golds then golds:FindFirstChild(name) else nil) or guns:FindFirstChild(name), assets, drawn)
		end
	end

	local effects = ReplicatedStorage:FindFirstChild("Effects")
	if effects then
		-- gunFx draws a gun in one of the plain families or in a kit of its own (gunFx.FamilyOf).
		for _, name in PLAIN_KITS do
			addOnce(effects:FindFirstChild(name), assets)
		end
		addOnce(effects:FindFirstChild(`{gun.ModelName}Fx`), assets)
		for _, name in (if extra then extra.Effects else nil) or {} do
			addOnce(effects:FindFirstChild(name), assets)
		end
	end

	addGunSounds(gun, assets)

	fetch(assets, drawn, group)

	-- One in play, not every gun of the lobby's screens (no look).
	if not look then return end
	builtAhead.Want(`{gun.ModelName}Fx`)
	for _, name in (if extra then extra.Effects else nil) or {} do
		builtAhead.Want(name)
	end
end

-- Lets go of gun `gunId` in look `look` (nil: every look), as warmAssets.Gun was given them.
function warmAssets.ForgetGun(gunId: number, look: number?)
	forget(gunGroup(gunId, look))
end

-- How many of Shown's models are fetched at once: the line is shared with the place's own.
local SHOWN_AT_ONCE = 4

-- Fetches the model of everything the lobby's screens put on show, once, a few at a time: every gun in the order the
-- weapons screen deals them, then every look of the locker's, then the guns' golds. Fetched only as it was picked, a gun
-- left its plinth empty for a second or more (a player's report, 2026-12-27). No sounds, no kits: what is held, worn or
-- tried brings its own (Gun, Class). A copy of each stands in the scene, which draws a texture pack no script can ask for
-- (SurfaceAppearance.TexturePack), and is held; on Low, where a phone is short of memory, and of the golds, only until its
-- files are down.
function warmAssets.Shown()
	local group = newGroup("Shown", true)
	if not group then return end

	local models: { Instance } = {}
	local golds: { Instance } = {}
	for _, guns in LoadoutCore.ByTier do
		for _, gun in guns do
			addOnce(GunsCore.GetModel(gun), models)
			for each, skin in gun.Skins or {} do
				addOnce(GunsCore.GetModel(GunsCore.Look(gun, each)), if skin.IsGold then golds else models)
			end
		end
	end
	local equipment = folderAt({ "Models", "Equipment" })
	local animals = folderAt({ "Models", "AnimalBox" })
	for _, look in EquipmentCore.Looks do
		local animal = EquipmentCore.AnimalOf(look)
		if animal then
			addOnce(if animals then animals:FindFirstChild(animal) else nil, models)
		elseif look.ModelName ~= "" then
			addOnce(if equipment then equipment:FindFirstChild(look.ModelName) else nil, models)
		end
	end
	local heldTo = #models
	table.move(golds, 1, #golds, heldTo + 1, models)

	local nextUp = 1
	local function work()
		while nextUp <= #models do
			local index = nextUp
			nextUp += 1
			local model = models[index]
			sent[model] = true
			local asked: { any } = { model }
			addPictures(warmAssets.PaintsOf({ model }, true), asked)
			preload(asked)
			-- Asked each time: an Automatic client may drop to Low on the way.
			local isHeld = index <= heldTo and GraphicsQualityController.Tier() > GraphicsQualityController.LOW
			local passing = if isHeld then nil else newGroup(`Shown {index}`, true)
			stageCopies({ model }, passing or group)
			if passing then task.delay(STAGE.SECONDS, forget, passing.Name) end
		end
	end
	for _ = 1, SHOWN_AT_ONCE do
		task.spawn(work)
	end
end

-- Only the sounds of a show that draws its own models (the SHOP's theatre), as group `Show <name>`: class `classId`'s
-- abilities' and the guns `gunIds`'. Class and Gun would also stage every model each show has, held for good.
function warmAssets.ShowSounds(name: string, classId: number?, gunIds: { number })
	local group = newGroup(`Show {name}`)
	if not group then return end

	local assets: { Instance } = {}
	local class = if classId then DataCore.Classes.ById[classId] else nil
	local abilities = folderAt({ "Sounds", "Abilities" })
	if class and abilities then
		for family in familiesOf(class) do
			addPrefixed(abilities, FAMILIES[family].Sounds, assets)
		end
	end
	for _, gunId in gunIds do
		local gun = DataCore.Weapons.ById[gunId]
		if gun then addGunSounds(gun, assets) end
	end
	fetch(assets, {}, group)
end

-- Fetches what boss `enemyId` plays: its sound bank (its data's Sounds.Group) and BOSS_EXTRAS, and lets go of every
-- other boss's: the next boss is named only once the last has fallen (Rounds.BossWay). Its body and clips come with
-- the Game place's (PLACES).
function warmAssets.Boss(enemyId: number)
	local enemy = DataCore.Enemies.ById[enemyId]
	if not enemy then return end
	local name = `Boss {enemyId}`
	forgetAll("Boss ", { name })
	local group = newGroup(name)
	if not group then return end

	local assets: { Instance } = {}
	local drawn: { Instance } = {}
	local bank = if enemy.Sounds then enemy.Sounds.Group else nil
	if bank then addOnce(folderAt(string.split(`Sounds.{bank}`, ".")), assets) end
	-- Whoever it finishes (BossController/Execution). In the Game place's bank too, which Refresh leaves out.
	addOnce(folderAt({ "Sounds", "Executions" }), assets)
	-- Every boss's fall throws its Gems with the Gem Zombie's jackpot (CoinsController).
	addOnce(folderAt({ "Sounds", "Treasure", "GemJackpot" }), assets)

	local extra = BOSS_EXTRAS[enemy.ModelName]
	if extra then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		for _, kit in extra.Effects do
			addOnce(if effects then effects:FindFirstChild(kit) else nil, assets)
		end
		local models = ReplicatedStorage:FindFirstChild("Models")
		for _, modelName in extra.Drawn or {} do
			addDrawn(if models then models:FindFirstChild(modelName) else nil, assets, drawn)
		end
		local loose = extra.Loose
		local folder = if loose and models then models:FindFirstChild(loose.Folder) else nil
		if loose and folder then
			for _, looseName in loose.Names do
				addOnce(folder:FindFirstChild(looseName), assets)
			end
		end
		for _, path in extra.Sounds or {} do
			addOnce(folderAt(path), assets)
		end
	end

	fetch(assets, drawn, group)
end

-- What the ground says as it changes after wave 20 (coreLava), for the rest of the run.
function warmAssets.Ground()
	local group = newGroup("Ground")
	if not group then return end
	local assets: { Instance } = {}
	addOnce(folderAt({ "Sounds", "Deep" }), assets)
	-- Lava thrown up and gone dark: the first giant's, lent to the ground and to the last two.
	addOnce(folderAt({ "Sounds", "Bosses", "CrystalGiant", "Well" }), assets)
	addOnce(folderAt({ "Sounds", "Bosses", "CrystalGiant", "LavaCools" }), assets)
	fetch(assets, {}, group)
end

-- Holds exactly the run's events named `names` (EventsService's kinds' Names, EVENTS): fetches each not held yet and
-- lets go of every other event's.
function warmAssets.Events(names: { string })
	local groupNames = table.create(#names)
	for index, name in names do
		groupNames[index] = `Event {name}`
	end
	forgetAll("Event ", groupNames)

	local cues = folderAt({ "Sounds", "Events" })
	local models = folderAt({ "Models", "Events" })
	for index, name in names do
		local event = EVENTS[name]
		if not event then
			if not warnedKinds[name] then
				warnedKinds[name] = true
				warn(`[warmAssets] no assets listed for the event {name}`)
			end
			continue
		end
		local group = newGroup(groupNames[index])
		if not group then continue end

		local assets: { Instance } = {}
		local drawn: { Instance } = {}
		if cues then addPrefixed(cues, event.Cues, assets) end
		for _, path in event.Fetched or {} do
			addOnce(folderAt(path), assets)
		end
		for _, modelName in event.Drawn do
			local model = if models then models:FindFirstChild(modelName) else nil
			local copies = if model and model:IsA("Folder") then model:GetChildren() else nil
			addDrawn(model, assets, drawn, copies)
		end
		fetch(assets, drawn, group)
	end
end

-- Fetches what the admin abuse named `name` (AbuseCore) plays: its cues under Sounds.Events and its music, both named after
-- it.
function warmAssets.Abuse(name: string)
	local group = newGroup(`Abuse {name}`)
	if not group then return end
	local assets: { Instance } = {}
	local cues = folderAt({ "Sounds", "Events" })
	if cues then addPrefixed(cues, { name }, assets) end
	addOnce(folderAt({ "Sounds", "Music", name }), assets)
	fetch(assets, {}, group)
end

-- Lets go of what warmAssets.Abuse fetched for `name`.
function warmAssets.ForgetAbuse(name: string)
	forget(`Abuse {name}`)
end

-- Holds exactly the run's mission named `name` (its data's Name, MISSIONS), nil for none.
function warmAssets.Mission(name: string?)
	local groupName = `Mission {name or ""}`
	forgetAll("Mission ", { groupName })
	local mission = if name then MISSIONS[name] else nil
	if not mission then return end
	local group = newGroup(groupName)
	if not group then return end

	local assets: { Instance } = {}
	local drawn: { Instance } = {}
	local cues = folderAt({ "Sounds", "Events" })
	if cues then addPrefixed(cues, mission.Cues, assets) end
	addOnce(folderAt({ "Sounds", "Voices", "Goober", mission.Voice }), assets)
	for _, path in mission.Banks or {} do
		addOnce(folderAt({ "Sounds", table.unpack(path) }), assets)
	end
	for _, path in mission.Drawn do
		addDrawn(folderAt({ "Models", path[1], path[2] }), assets, drawn)
	end
	fetch(assets, drawn, group)
end

-- Fetches a set a place's own controller names (the trader robot's stall: its models, its clips, its face, its sounds)
-- as group `Set <name>`, held for the run: each of `drawn` staged as a boss's models are, `clipIds` and `pictures`
-- (content ids) fetched, every Sound under `sounds` heard. `done` is called once all of it is in (at once when it already
-- is), so what shows it can wait for it. Asked for again (each rest, the stall), it fetches the sounds it has lost.
function warmAssets.Set(
	name: string,
	drawn: { Instance },
	clipIds: { string },
	pictures: { string },
	done: (() -> ())?,
	sounds: { Instance }?
)
	local key = `Set {name}`
	if setsReady[key] then
		hearAgain(groups[key])
		if done then done() end
		return
	end
	local waiters = setWaiters[key]
	if waiters then
		if done then table.insert(waiters, done) end
		return
	end
	local group = newGroup(key, true)
	if not group then return end
	local list: { () -> () } = {}
	if done then table.insert(list, done) end
	setWaiters[key] = list

	local assets: { Instance } = {}
	local shown: { Instance } = {}
	for _, model in drawn do
		addDrawn(model, assets, shown)
	end
	for _, id in clipIds do
		addClip(id, assets)
	end
	start(group, function()
		task.spawn(hearOnce, sounds or {}, group)
		local asked: { any } = table.clone(assets)
		addPictures(pictures, asked)
		preload(asked)
		stageCopies(shown, group)
		setsReady[key] = true
		setWaiters[key] = nil
		for _, call in list do
			task.spawn(call)
		end
	end)
end

-- Group `name` ("Place Tutorial", "Set <its Set's name>") is about to be heard: the sounds of it that the client has let
-- go of, or not come to yet, are fetched before all else that waits, in their own order. For a bank, which Refresh leaves
-- out.
function warmAssets.Next(name: string)
	local group = groups[name]
	if not group then return end
	-- Each goes in before the one after it.
	for index = #group.Sounds, 1, -1 do
		local sound = group.Sounds[index]
		if not sound.Parent or sound.IsLoaded then continue end
		-- Waiting further back; none when it is loading now.
		local place = if queued[sound] then table.find(hearQueue, sound, hearNext) else nil
		if place then
			table.remove(hearQueue, place)
			queued[sound] = nil
		end
		queueHear(sound, "Now", true)
	end
end

-- Whether every sound of group `name` is here, but for what the client gave up on (HEAR.GIVE_UP_SECONDS).
function warmAssets.IsHeard(name: string): boolean
	local group = groups[name]
	return group ~= nil and isHeard(group)
end

-- Whether all of group `name` is here, its Sounds too.
function warmAssets.IsIn(name: string): boolean
	local group = groups[name]
	return group ~= nil and group.IsIn and isHeard(group)
end

-- Whether the models of group `name` can be shown whole: here, and their copies drawn long enough to be painted
-- (PAINT_SECONDS). Its Sounds are not counted.
function warmAssets.IsDrawn(name: string): boolean
	local group = groups[name]
	return group ~= nil and os.clock() - group.InAt >= PAINT_SECONDS
end

-- From now until all of it is in, what is fetched comes one group after another: those whose names start with one of
-- `atOnce` as they are asked for, the rest once the loading screen is held for nothing, in the order of `order`, then
-- whatever else as it was asked for.
function warmAssets.InOrder(atOnce: { string }, order: { string })
	local list = ordered
	if list then
		list.AtOnce, list.Order = atOnce, order
		return
	end
	ordered = { AtOnce = atOnce, Order = order, Waiting = {}, Current = nil, IsRunning = false }
end

-- The order goes on from `name`, one of its own: what it had before that waits behind all of the order, and the next
-- starts beside the one going on. Nothing with no order.
function warmAssets.SkipTo(name: string)
	local list = ordered
	local from = if list then table.find(list.Order, name) else nil
	if not list or not from then return end
	local order = table.create(#list.Order)
	table.move(list.Order, from, #list.Order, 1, order)
	table.move(list.Order, 1, from - 1, #order + 1, order)
	list.Order = order
	list.Current = nil
end

-- Whether monsters are about: a phone fetches little meanwhile (HEAR). Told every frame, whatever the round is at.
function warmAssets.SetFighting(isOn: boolean)
	isFighting = isOn
end

-- Whether what is fetched now is likely still here when it is wanted.
local function keepsSounds(): boolean
	local given, lost = 0, 0
	for sound in came do
		given += 1
		lost += if sound.IsLoaded then 0 else 1
	end
	return given < HEAR.KEEP_FROM or lost / given <= HEAR.LOST_SHARE
end

-- Fetches again the lost sounds of what comes next (the guns, classes and tricks in play, the next boss, the event, the
-- mission): a few hundred property reads when none is lost. Called each time a wave's countdown starts
-- (MatchController), so what was fetched long ago is ready again before the fighting. Never the banks': with them a run
-- holds 1,163 Sounds, more than a phone keeps loaded, and it was still loading 20-40 s into every wave, 2-5 ms a frame
-- (performance/phone, round 16).
-- `isAhead`: long before they are wanted, which is of no use to a client that would let go of them again (HEAR).
function warmAssets.Refresh(isAhead: boolean?)
	if isAhead then
		if not keepsSounds() then return end
	else
		rushUntil = os.clock() + HEAR.RUSH_SECONDS
	end
	for _, group in groups do
		if not group.IsBank then hearAgain(group) end
	end
end

-- What `enemy` alone is made of and plays: its rigs, its clips, its sounds.
local function ownOf(enemy: TData.TEnemy, into: { [Instance]: true })
	local rigs = folderAt({ "Models", "Enemies" })
	for _, look in enemy.Looks or { enemy.ModelName } do
		local rig = if rigs then rigs:FindFirstChild(look) else nil
		if rig then into[rig] = true end
	end
	local set = folderAt({ "Animations", "Enemies", enemy.AnimationSet })
	if set then into[set] = true end
	local cues = if enemy.Sounds
		then folderAt({ "Sounds", table.unpack(string.split(enemy.Sounds.Group, ".")) })
		else nil
	if cues then into[cues] = true end
end

-- What only the monsters of some map are made of and play (TEnemy.Maps), nobody else: left out of the Game's own warming
-- until the match says which map it is on (Enemies).
local function mapBound(): { [Instance]: true }
	local bound: { [Instance]: true } = {}
	local shared: { [Instance]: true } = {}
	for _, enemy in DataCore.Enemies.All do
		ownOf(enemy, if enemy.Maps then bound else shared)
	end
	for instance in shared do
		bound[instance] = nil
	end
	return bound
end

-- Fetches `timed`, the clips of the match's types, once: as soon as the loading screen is held for nothing, beside whatever else
-- comes, or in their turn where the order names them ("Clips"). In front of what the screen waits for they held it 8 s on a
-- phone; behind everything, all that waits for them was staged in the landing and the first wave instead of the opening.
function warmAssets.Clips(timed: { Animation })
	local group = newGroup("Clips", true)
	if not group then return end
	group.IsAsked = true
	local function run()
		local rest: { Instance } = {}
		for _, clip in timed do
			if sent[clip] then continue end
			sent[clip] = true
			table.insert(rest, clip)
		end
		preload(rest)
	end
	local list = ordered
	if list and placeIn(list.Order, "Clips") then
		start(group, run)
		return
	end
	task.spawn(function()
		LoadingGate.WaitHeld()
		run()
		group.IsIn = true
	end)
end

-- Fetches what the map's own monsters among `dataIds` (the match's types) are made of and play, once: a match has one
-- family of them, and both held on a phone are a family for nothing.
function warmAssets.Enemies(dataIds: { number })
	local group = newGroup("Enemies", true)
	if not group then return end

	local bound = mapBound()
	local own: { [Instance]: true } = {}
	for _, dataId in dataIds do
		local enemy = DataCore.Enemies.ById[dataId]
		if enemy and enemy.Maps then ownOf(enemy, own) end
	end
	local rigs = folderAt({ "Models", "Enemies" })
	local assets: { Instance } = {}
	local drawn: { Instance } = {}
	for instance in own do
		if not bound[instance] then continue end
		if instance.Parent == rigs then
			addDrawn(instance, assets, drawn)
		else
			addOnce(instance, assets)
		end
	end
	fetch(assets, drawn, group)
end

-- Fetches what place `name` (a PLACES key) plays whoever is in it, once.
function warmAssets.Place(name: string)
	local place = PLACES[name]
	if not place then return end
	local group = newGroup(`Place {name}`, true)
	if not group then return end

	local assets: { Instance } = {}
	local drawn: { Instance } = {}
	local sounds = ReplicatedStorage:FindFirstChild("Sounds")
	local bound: { [Instance]: true } = if name == "Game" then mapBound() else {}
	-- The enemies' folders are taken a child at a time, without the other maps' monsters.
	local function addChildrenBut(folder: Instance)
		for _, child in folder:GetChildren() do
			if not bound[child] then addOnce(child, assets) end
		end
	end
	for _, folder in place.Sounds do
		local found = if sounds then sounds:FindFirstChild(folder) else nil
		if found and folder == "Enemies" and next(bound) then
			addChildrenBut(found)
		else
			addOnce(found, assets)
		end
	end
	for _, picked in place.Picked do
		local folder = folderAt(picked.Folder)
		if folder then addPrefixed(folder, picked.Prefixes, assets) end
	end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	for _, kit in place.Effects do
		addOnce(if effects then effects:FindFirstChild(kit) else nil, assets)
	end
	for _, path in place.Fetched do
		local at = folderAt(path)
		if at and path[1] == "Animations" and path[2] == "Enemies" and next(bound) then
			addChildrenBut(at)
		else
			addOnce(at, assets)
		end
	end
	for _, path in place.Drawn do
		local at = folderAt(path)
		if not at then continue end
		if path[2] == "Enemies" and next(bound) then
			for _, child in at:GetChildren() do
				if not bound[child] then addDrawn(child, assets, drawn) end
			end
			continue
		end
		local copies = if at:IsA("Folder") then at:GetChildren() else nil
		addDrawn(at, assets, drawn, copies)
	end
	for _, id in place.Clips or {} do
		addClip(id, assets)
	end

	fetch(assets, drawn, group, place.IsPainted)
end

-- Fetches what `pieces` (worn equipment) play as their tricks go off (TRICK_EXTRAS).
function warmAssets.Pieces(pieces: { TData.TEquipment })
	local equipment = folderAt({ "Sounds", "Equipment" })
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	for _, piece in pieces do
		local trick = piece.Trick
		local extra = if trick then TRICK_EXTRAS[trick] else nil
		local group = if extra then newGroup(`Trick {trick}`) else nil
		if not extra or not group then continue end
		local assets: { Instance } = {}
		addOnce(if equipment then equipment:FindFirstChild(extra.Sounds) else nil, assets)
		for _, kit in extra.Effects do
			addOnce(if effects then effects:FindFirstChild(kit) else nil, assets)
		end
		local drawn: { Instance } = {}
		if extra.Drawn then addDrawn(folderAt({ "Models", "Equipment", extra.Drawn }), assets, drawn) end
		fetch(assets, drawn, group)
	end
end

-- Fetches the Animal Box's looks among `looks` (worn by somebody here, or just out of the box): each one's model, its kit and what it is
-- heard with. Put on with nothing of it here, it stood bare until its texture came.
function warmAssets.Animals(looks: { EquipmentCore.TLook })
	for _, look in looks do
		-- The bats are an aura (their one model BatSwarm): every other look has its own name.
		local name = EquipmentCore.AnimalOf(look)
			or if look.Cosmetic and look.Cosmetic.Aura == "Bats" then "BatSwarm" else nil
		local group = if name then newGroup(`Animal {name}`) else nil
		if not name or not group then continue end
		-- The four cats share a kit and their sounds.
		local kind = string.split(name, "_")[1]
		local assets: { Instance } = {}
		local drawn: { Instance } = {}
		addDrawn(folderAt({ "Models", "AnimalBox", name }), assets, drawn)
		if name == "TurtleSurf" then addDrawn(folderAt({ "Models", "AnimalBox", "TurtleWave" }), assets, drawn) end
		addOnce(folderAt({ "Effects", "AnimalBox", kind }), assets)
		addOnce(folderAt({ "Sounds", "Cosmetics", kind }), assets)
		fetch(assets, drawn, group)
	end
end

-- Fetches what the Collector Aura's toys are heard with (toyParade), as somebody here puts one on.
function warmAssets.Collector()
	local group = newGroup("Collector")
	if not group then return end
	local assets: { Instance } = {}
	addOnce(folderAt({ "Sounds", "Equipment", "Collector" }), assets)
	fetch(assets, {}, group)
end

return warmAssets
