-- The tutorial's story after the landing on this client (PlanTutorial.md section 3): what the server tells it, step by
-- step (TutorialService, TutorialCore.ESteps), drawn and said. It owns the story (TStory) and what its modules stand:
-- the crystal field (Field), the scan (Ray, Scan), what points at the crystal to shoot (Shoot), the T-Rex broken by the
-- beam (Wreck) and his remains (Remains), the goal and the results (Screens); its scenes are StationController's. The lines are GOOBER's, under its
-- name, never a narrator's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local DialogueController = require(script.Parent.DialogueController)
local EdgeMarkController = require(script.Parent.EdgeMarkController)
local EnemiesController = require(script.Parent.EnemiesController)
local MatchController = require(script.Parent.MatchController)
local StationController = require(script.Parent.StationController)
local Curve = require(script.Parent.StationController.Curve)
local TweensController = require(script.Parent.TweensController)
local WeaponRunController = require(script.Parent.WeaponRunController)
local Dusk = require(script.Dusk)
local Field = require(script.Field)
local Ray = require(script.Ray)
local Remains = require(script.Remains)
local Scan = require(script.Scan)
local Screens = require(script.Screens)
local Shoot = require(script.Shoot)
local Unrest = require(script.Unrest)
local Wreck = require(script.Wreck)
local dropPodShow = require(script.Parent.Parent.Utils.dropPodShow)
local fossilHeap = require(script.Parent.Parent.Utils.fossilHeap)
local greenShard = require(script.Parent.Parent.Utils.greenShard)
local meteorFx = require(script.Parent.Parent.Utils.meteorFx)
local siegeFx = require(script.Parent.Parent.Utils.siegeFx)
local bravoSquad = require(script.Parent.Parent.Utils.bravoSquad)
local sceneBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.sceneBar)
local raiseShard = require(script.Parent.Parent.Utils.raiseShard)
local storyRun = require(script.Parent.Parent.Utils.storyRun)
local tutorialPrompt = require(script.Parent.Parent.Utils.tutorialPrompt)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local hudLocks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks)
local fingerHands = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fingerHands)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local domeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.domeFx)
local upgradePodFx = require(script.Parent.Parent.Utils.upgradePodFx)
-- Through PlayerScripts, the copies that run.
local BossController = require(script.Parent.BossController)
local BossIntroController = require(script.Parent.BossIntroController)
local AbilityController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController)
local Cues = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController.Cues)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local KeybindsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.KeybindsController)
local MusicController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.MusicController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local thrownPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.thrownPieces)
local uiSounds = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.uiSounds)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local ServerNetworkCutscenes = Network.Server.Cutscenes
local ClientNetworkCutscenes = Network.Client.Cutscenes
local ESteps = TutorialCore.ESteps
local SCENES = TutorialCore.SCENES
local EBeats = TutorialCore.EBeats
local LocalPlayer = Players.LocalPlayer
local FIRE_KEY = KeybindsController.Key(EKeybinds.Fire, EKeybindsPlatform.PC)
local FIRE_PAD_KEY = KeybindsController.Key(EKeybinds.Fire, EKeybindsPlatform.Gamepad)

local TutorialController = {}

local Tune = table.freeze({
	-- The lines' bottom bar in a scene (its letterbox's share); out of one the line stands over the HUD's Gold counter.
	SCENE_BAR = 0.1,
	-- The scan, played in the player's own view (the user's, 2026-12-20: no scene): a ray from the sky lands as the
	-- server throws the dead round it (TutorialCore.SCAN_LANDS) and its wave runs out from it (Field lights each crystal
	-- as the wave reaches it); GOOBER's word on Bravo SCAN_LINE after it lands. Its landing shakes every view within
	-- SHAKE_REACH, hardest within SHAKE_NEAR. The wave runs out this far (past the field and up the canyon's walls)
	-- over this long, at one speed.
	SCAN_LINE = 1.1,
	SCAN_REACH = 260,
	SCAN_SECONDS = 2.6,
	SCAN_SHAKE = 4.5,
	SCAN_SHAKE_SECONDS = 0.6,
	SHAKE_ROUGHNESS = 0.35,
	SHAKE_NEAR = 25,
	SHAKE_REACH = 220,
	-- A press of the ultimate before its moment is answered, at most this often.
	NOT_YET_EVERY = 3,
	-- The shard: how high its arc goes, how fast it spins, how often it leaves a glint behind it, and how long it is
	-- held up once caught with no scene to hold it in.
	SHARD_ARC = 7,
	SHARD_SPIN = 9,
	SHARD_TRAIL = 0.035,
	SHARD_SHOWN = 0.9,
	-- The beam's blast as he falls: a wave this far out over this long, at one speed.
	BLAST_REACH = 110,
	BLAST_SECONDS = 0.9,
	-- The one pod: its dome goes up this long after it lands (on its slam), and it opens this long after.
	DOME_AFTER = 0.08,
	POD_OPENS = 0.15,
	-- Its landing shakes the view (its doors a share of it), and its place on the floor is warned of this wide from when
	-- it is seen falling, moving with it.
	POD_SHAKE = 2.4,
	POD_SHAKE_ROUGHNESS = 0.4,
	POD_SHAKE_SECONDS = 0.6,
	POD_MARK = 8,
	POD_COOLS = 0.9,
	-- The copy of them that gets in is made this long after the shard is theirs, while they hold it up: made as the pod
	-- is called, it held up the flip.
	POD_WARM = 0.95,
	-- As GOOBER says to take it home, the commander flips the shard into the other hand: done as the way to the pod
	-- starts.
	FLIP_AFTER = 0.12,
	-- The rocks of its crater this near its ramp's foot sink as the ramp comes down.
	POD_WAY = 4,
	-- A goal done is held green this long before the next comes in, a wave's longer (its slow beat, its green edge and
	-- its last coins are seen first); GOOBER's line and the lit card after a wave wait as long. The view is drawn out this
	-- much on a wave's last kill.
	DONE = 0.55,
	CLEARED = 0.95,
	CLEARED_FOV = 5,
	-- The music, the run's own track lifted beat by beat as a run's waves lift it (MatchController's 0.15 to 0.95; a
	-- scripted run starts no round, so the tutorial played in silence): from the first wave, up for the second, at its
	-- peak for the stand, down under the pod's fall, gone in the escape.
	MUSIC = table.freeze({ Wave = 0.35, More = 0.55, Shoot = 0.25, Stand = 0.95, OnePod = 0.3 }),
	MUSIC_FADE = 1.2,
	-- The stand swells this far in (between GOOBER's lines, the crowd at its thickest from here): the anger again, out of
	-- the crystal nearest them.
	SWELL_AFTER = 9,
	-- With the waves counted (TutorialCore.COUNTS_WAVES) it swells at these instead, 10 and 15 of them, and each of the
	-- stand's (STAND_WAVE to the boss's) is felt a little more than the last: a nudge of the view and a shake, the light
	-- so much further from the dusk to the crystals' violet (Dusk.Deepen), the music up. The one before the boss's draws
	-- the music down for his steps, and his is struck hardest.
	SWELLS = table.freeze({ [10] = true, [15] = true }),
	COUNT_FOV = table.freeze({ 0.8, 2.4 }),
	COUNT_FOV_SECONDS = 0.35,
	COUNT_SHAKE = table.freeze({ 0.25, 1 }),
	COUNT_SHAKE_SECONDS = 0.25,
	COUNT_MUSIC = table.freeze({ 0.6, 1 }),
	COUNT_MUSIC_FADE = 0.5,
	COUNT_HUSH = 0.4,
	COUNT_HUSH_FADE = 1,
	BOSS_WAVE_FOV = 6,
	BOSS_WAVE_SHAKE = 3.4,
	BOSS_WAVE_SECONDS = 0.7,
	-- The third wave's number comes in once the second is seen won (CLEARED), and its music.
	THIRD_MUSIC = 0.65,
	-- Counted, GOOBER's last lines on the dig, from the one pod's call: why they go, and that nobody stays.
	WORSE_LINE = 2.9,
	CALM_LINE = 5.6,
	-- The ground gives way (Unrest) in three breaths: as the pod's place is settled, as it lands, as its door shuts. Each
	-- shakes the view harder.
	UNREST_SHAKE = table.freeze({ 0.8, 1.4, 2 }),
	UNREST_SHAKE_SECONDS = 1.3,
	SWELL_SHAKE = 2.2,
	STAND_NEAR = 0.7,
	-- A countdown's last seconds are struck, each a tick higher.
	HOT_SECONDS = 3,
	HOT_TICK = 0.12,
	-- The shots at the crystal (ESteps.Shoot): a shot's pellets are one blow, a blow at most this often, each with its
	-- word over it (WORDS), the view shaken harder by each.
	STRIKE_EVERY = 0.12,
	STRIKE_SHAKE = table.freeze({ 0.3, 1.1 }),
	STRIKE_SHAKE_SECONDS = 0.25,
	-- The field answers no sooner than this after the crystal is asked for: GOOBER's line on it is said first.
	SHOOT_SAID = 2.7,
	-- Shot sooner, the crystal quickens until the field answers, with at least this long to do it in.
	RILE_FROM = 0.5,
	-- The field's answer: the view's shake as the stand starts, and GOOBER's second line of it after the first is said.
	ANGER_SHAKE = 3,
	ANGER_SHAKE_SECONDS = 0.6,
	ANGER_LINE = 3.7,
	-- The card is lit this long after it comes in (Upgrades' Arrive spring settling), never before it is seen.
	BUY_ARRIVE = 0.45,
	-- The Decoy's pop out of the pod's door: the rings it throws over the dig and their colour (its card's pink).
	CLEAR_REACH = 80,
	CLEAR_SECONDS = 0.9,
	DECOY_PINK = Color3.fromRGB(255, 120, 196),
	-- A wave ended for a commander who is not ending it (ESteps.Help): the ray's wave out over them.
	HELP_REACH = 90,
	HELP_SECONDS = 0.8,
	-- With no shot fired this long into the first wave, how to is written under the goal until one is.
	HINT_AFTER = 4,
	BUY_GREEN = Color3.fromRGB(96, 226, 120),
	CANNON_RED = Color3.fromRGB(255, 70, 70),
	-- The stand's pours (ESteps.Pour): each crystal shines (Field.Raise) and lets go with a burst this big, its shards
	-- then flown into the sand one a body (TutorialShard, Field.Shard).
	POUR_BURST = 8,
	-- The T-Rex drawn by the fight (the user's, 2026-12-20: up since the dig, the noise brings him): his steps heard and
	-- felt over the stand's last REX_STEPS seconds, the first to the last REX_STEP_EVERY apart, from REX_FAR to
	-- REX_NEAR studs off toward the pit, REX_VOLUME loud and shaking the view REX_SHAKE over REX_SHAKE_SECONDS;
	-- GOOBER's line on the first.
	REX_STEPS = 4.6,
	REX_STEP_EVERY = table.freeze({ 1.05, 0.6 }),
	REX_FAR = 170,
	REX_NEAR = 70,
	REX_VOLUME = table.freeze({ 0.45, 1 }),
	REX_SHAKE = table.freeze({ 0.12, 0.5 }),
	REX_SHAKE_SECONDS = 0.35,
})

-- What a shot at a crystal says over it in a damage number's place, in turn.
local WORDS = table.freeze({
	Translate.Mark("NO DAMAGE"),
	Translate.Mark("TOO STRONG"),
	Translate.Mark("UNBREAKABLE"),
})

local Marks = table.freeze({ Bravo = "TutorialBravo" })
-- The one pod's dome in the domes the client keeps (the escape's own key: it takes the dome over).
local DOME_KEY = "TutorialPodDome"
-- Told inside the step it serves (a wave's or the stand's pours, the scan, the pod's place), never one of its own.
local INSIDE = table.freeze({
	[ESteps.Pour] = true,
	[ESteps.Scan] = true,
	[ESteps.PodAim] = true,
	[ESteps.PodLock] = true,
	[ESteps.Help] = true,
})

-- The steps that are a wave counted on the goal.
local WAVES = table.freeze({ [ESteps.Wave] = true, [ESteps.More] = true, [ESteps.Third] = true })

type TLater = { At: number, Run: () -> () }

-- The story as this client has it: nil while no tutorial runs.
type TStory = {
	Field: Field.TField?,
	Goal: Screens.TGoal,
	Step: number,
	Later: { TLater },
	Rex: Vector3,
	-- The Cannon's prompt under the charge.
	Prompt: tutorialPrompt.TPrompt?,
	-- The weapon card lit for the Double Barrel (or wanted lit while the HUD is not drawing it yet), and since when.
	-- Shown (BuyShownAt, os.clock()) only once no scene is up and the HUD is drawn.
	BuyPrompt: tutorialPrompt.TPrompt?,
	IsBuyWanted: boolean,
	-- The os.clock() it is asked for at: the wave before it is seen won first.
	BuyFromAt: number,
	-- Whether GOOBER is ending this wave for them (ESteps.Help).
	IsHelped: boolean,
	-- Whether GOOBER's line over the Double Barrel is meant up (until it is bought).
	IsBuySaid: boolean,
	BuyShownAt: number?,
	-- The buy last asked for (WeaponRunController.UpgradeAskedAt) as the prompt answered it.
	BuyAskedAt: number,
	-- Whether the Cannon is called.
	IsCalled: boolean,
	-- Whether the call has gone to the server (on the thumb on the button in the Cannon's scene: its cast is heard
	-- there, never before), and whether GOOBER's line over the prompt is still up.
	IsCast: boolean,
	IsReadySaid: boolean,
	-- Held to skip after the Cannon's press: nothing more of the story is shown but the escape's results.
	IsSkipped: boolean,
	-- `tutorial scene <n>`'s scene the story started at (0 from the start): at the Cannon's, it is called as its prompt
	-- comes up.
	JumpTo: number,
	-- The T-Rex's body frame while he is up under the charge: his remains are laid on it where he falls (Remains).
	RexFrame: CFrame?,
	-- What the beam makes of him, ready since his charge, until his remains are laid (nil: the wreck is not in the place).
	Wreck: Wreck.TWreck?,
	NotYetAt: number,
	-- The game clock the crystal was asked for at (ESteps.Shoot), the blows it has taken and when the last was.
	ShootAt: number,
	Strikes: number,
	StruckAt: number,
	-- What points at the crystal to shoot until the field answers, which one was struck last, a shot landed on one and
	-- not yet counted, when the hands last did something with no shot drawn (os.clock()), and whether GOOBER has called again.
	Shoot: Shoot.TShoot?,
	StruckIndex: number?,
	Hit: { Index: number, At: Vector3 }?,
	HandsAt: number,
	IsCalledAgain: boolean,
	-- The shard: its model, where its flight began and when (os.clock()), the hand it flies to while the Cannon's scene
	-- is up (nil answered once it is not: the body's own), when it was caught, and when its trail last glinted.
	Shard: Model?,
	ShardFrom: Vector3,
	ShardSince: number,
	ShardHand: (() -> CFrame?)?,
	ShardCaughtAt: number?,
	ShardTrailAt: number,
	-- The stand: the game clock the Cannon is charged at (the goal counts down to it), and the seconds last written.
	StandUntil: number?,
	StandShown: number,
	-- The stand: the T-Rex's next step heard (nil once he is up).
	RexStepAt: number?,
	-- The one pod: its show, its frame, the game clock it lands at (the goal counts down to it) and the seconds last
	-- written.
	Pod: dropPodShow.TPod?,
	PodFrame: CFrame?,
	-- Its landing's warning on the floor, under its place.
	PodMark: upgradePodFx.TWarning?,
	PodUntil: number?,
	PodShown: number,
	-- Its dome, up from its landing until the escape takes it over.
	PodDome: domeFx.TDome?,
	-- The ground giving way from the pod's call until they are gone.
	Unrest: Unrest.TUnrest?,
	CloseResults: (() -> ())?,
	-- The ray from the sky until it is gone (the scan's, or GOOBER's ending a wave) and what its landing does, and the
	-- scan's wave while it runs out.
	Ray: Ray.TRay?,
	RayLands: (at: Vector3) -> (),
	Scan: Scan.TScan?,
	-- Whether the field's crystals and Bravo's four have grown out of the sand (the intro's dig grows them).
	IsGrown: boolean,
	IsBravoGrown: boolean,
	-- Seconds of the first wave with no shot fired yet (nil once one is, or out of it), since when (os.clock()), and
	-- whether how to shoot is written under the goal.
	UnshotFor: number?,
	UnshotSince: number,
	IsHinted: boolean,
}

local story: TStory? = nil
local selfRoot: BasePart? = nil
local selfHead: BasePart? = nil
-- The dig's dusk: wanted while a story is told, and what takes it off while it is laid. Laid and taken off only with no
-- scene up: a scene's own light (StationController's Look) puts back whatever was under it as it ends.
local isDuskWanted = false
local duskUndo: { () -> () }? = nil

-- GOOBER says `text` (rich text: a word lit in <font color='#FFC13B'>, source words written Translate.Mark: the line
-- translates them whole) with its face in `mood` (it feels, the commander acts), held `hold` seconds once typed.
local function say(text: string, hold: number?, mood: GooberFace.TMood?)
	-- In a scene the line sits in its letterbox; out of one, lifted bare over the HUD.
	local isScene = StationController.IsSceneUp()
	DialogueController.Begin(function(): number
		return sceneBar.Share(Tune.SCENE_BAR)
	end, not isScene)
	DialogueController.Goober(text, mood, hold)
	uiSounds.Play("Radio")
end

-- `run` in `seconds` of game time (the server's beats are on it too).
local function later(run: TStory, seconds: number, fn: () -> ())
	table.insert(run.Later, { At = TimeCore.GameClock + seconds, Run = fn })
end

-- The run's music at a beat's level (Tune.MUSIC), or gone.
local function music(level: number?, fade: number?)
	MusicController.SetLevel("Tension", level or 0, fade or Tune.MUSIC_FADE)
end

-- A countdown's seconds under the goal, its last HOT_SECONDS struck and, with `isHeard`, ticking up.
local function countDown(run: TStory, words: string, left: number, isHeard: boolean)
	local isHot = left > 0 and left <= Tune.HOT_SECONDS
	run.Goal.Note(words, isHot)
	if isHot and isHeard then uiSounds.Tick(1 + Tune.HOT_TICK * (Tune.HOT_SECONDS - left)) end
end

local function between(range: { number }, u: number): number
	return range[1] + (range[2] - range[1]) * u
end

local function ultimateSlot(): number
	return AbilitiesCore.UltimateSlot(AbilityController.Class)
end

-- GOOBER's line over the Cannon's prompt falls out with the press.
local function quietReady(run: TStory)
	if not run.IsReadySaid then return end
	run.IsReadySaid = false
	DialogueController.End()
end

-- The server casts the Cannon (TutorialService's Cannon beat), once: its call, mark and beam are the real cast's.
local function castCannon(run: TStory)
	if run.IsCast then return end
	run.IsCast = true
	-- The scene lands the beam with a sound of its own (Cannon's Land), never the cast's over it.
	Cues.Hushed.OrbitalFire = StationController.IsSceneUp()
	ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Cannon)
end

-- The Cannon's scene goes on from its press, to be skipped from there. False with no scene up.
local function pressMoment(run: TStory): boolean
	return StationController.PressMoment(function()
		run.IsSkipped = true
		table.clear(run.Later)
	end)
end

-- The Cannon called under the charge (the press, or for them in the end): the scene goes on to the
-- hands and is cast as the thumb comes down on the button (its "Press" beat), so nothing of it is heard before; with no
-- scene up, cast at once.
local function pressCannon(run: TStory)
	if run.IsCalled then return end
	run.IsCalled = true
	local prompt = run.Prompt
	if prompt then prompt.Done() end
	quietReady(run)
	-- The real ULT card's press (its flash, pop and swing: the HUD mirrors the slot's UsedAt). The cast itself is not
	-- let down the ability's own path: that sends it at once and plays its call ahead (CastAhead), before the thumb.
	local slot = AbilityController.Slots[ultimateSlot()]
	if slot then slot.UsedAt = os.clock() end
	if not pressMoment(run) then castCannon(run) end
end

-- The commander's ultimate is the story's: under the charge the press is the scene's (the server casts it); before,
-- GOOBER says not yet.
local function gate(slot: number): boolean
	local run = story
	if not run or slot ~= ultimateSlot() then return false end
	if run.Step == ESteps.Charge then
		pressCannon(run)
		return true
	end
	-- Called already: a second press in the same rush says nothing ("not yet" under the beam would contradict it).
	if run.IsCalled then return true end
	if TimeCore.GameClock - run.NotYetAt >= Tune.NOT_YET_EVERY then
		run.NotYetAt = TimeCore.GameClock
		say(Translate.Mark("Not yet, Commander. <font color='#FFC13B'>Save it.</font>"), 1.6, "Thinking")
	end
	return true
end

local function clearPrompt(run: TStory)
	local prompt = run.Prompt
	run.Prompt = nil
	if prompt then task.delay(0.4, prompt.Destroy) end
end

-- ============================== The steps

-- The Decoy popped and every monster on the dig with it: rings of its pink thrown out over the floor, its card the
-- HUD's from now on.
local function onCleared(run: TStory, at: Vector3)
	siegeFx.Wave(at, Tune.CLEAR_REACH, Tune.CLEAR_SECONDS, Tune.DECOY_PINK, 7)
	siegeFx.Wave(at, Tune.CLEAR_REACH * 0.55, Tune.CLEAR_SECONDS * 0.7, Color3.new(1, 1, 1), 3)
	hudLocks.Open("Ability1", UiClock.Now())
	say(Translate.Mark("...<font color='#FFC13B'>Not one of them left.</font>"), 1.6, "Wow")
	run.Goal.Set(nil)
end

-- Whether the HUD is back and wholly drawn: no scene up, the cutscene fade over.
local function isHudUp(): boolean
	return not StationController.IsSceneUp() and not UiFade.IsHidden() and UiFade.Shown() >= 1
end

-- The weapon card comes in where it always is: first for the Double Barrel, the one buy taught (the commander lands
-- armed: the user's, 2026-12-20).
local function showWeaponCard(run: TStory)
	if run.BuyShownAt then return end
	run.BuyShownAt = os.clock()
	hudLocks.Open("Weapon", UiClock.Now())
end

-- Lights the weapon card once it has come in.
local function lightBuy(run: TStory)
	local shownAt = run.BuyShownAt
	if run.BuyPrompt or not run.IsBuyWanted or not shownAt or os.clock() - shownAt < Tune.BUY_ARRIVE then return end
	if not tutorialPrompt.HudCard("Weapon") then return end
	run.BuyAskedAt = WeaponRunController.UpgradeAskedAt
	local prompt = tutorialPrompt.Show({
		Card = "Weapon",
		IsSlow = true,
		Action = WeaponRunController.UPGRADE_ACTION,
		Accent = Tune.BUY_GREEN,
		Word = Translate.Mark("BUY THE DOUBLE BARREL"),
		Press = WeaponRunController.Upgrade,
	})
	prompt.SetLineFrom(DialogueController.GooberFrame())
	run.BuyPrompt = prompt
end

local function clearBuy(run: TStory)
	run.IsBuyWanted = false
	if run.IsBuySaid then
		run.IsBuySaid = false
		DialogueController.End()
	end
	local prompt = run.BuyPrompt
	run.BuyPrompt = nil
	if not prompt then return end
	prompt.Done()
	task.delay(0.4, prompt.Destroy)
end

-- Wave `number` of the story on the HUD's plate (TutorialCore.COUNTS_WAVES), told by its stamp. False where none are
-- counted or it is up already.
local function countWave(number: number): boolean
	if not TutorialCore.COUNTS_WAVES or not storyRun.SetWave(number) then return false end
	if number < TutorialCore.STAND_WAVE or number == TutorialCore.WAVES then uiSounds.Play("Stamp") end
	return true
end

-- Out of the pod, the gun they landed with in hand: a few of the dead come at them (TutorialCount counts them on the
-- goal), and the Foam Cannon is theirs, in its slot under the Decoy's (untaught: it is pressed to be found out).
local function onWave(run: TStory)
	hudLocks.Open("Ability2", UiClock.Now())
	uiSounds.Unlock()
	music(Tune.MUSIC.Wave)
	-- Up since the landing (StationController's Wave), unless that was cut short.
	countWave(1)
	run.Goal.Set(Translate.F("CLEAR THE WAVE {dead}/{total}", { dead = 0, total = TutorialCore.WAVE }))
	run.Goal.Fill(0, TutorialCore.WAVE)
	say(
		if TutorialCore.COUNTS_WAVES
			then Translate.Mark("Wave 1 of 20. <font color='#FFC13B'>Clear them out.</font>")
			else Translate.Mark("Here they come. <font color='#FFC13B'>Clear them out.</font>"),
		2,
		"Alarmed"
	)
	run.UnshotFor, run.UnshotSince = 0, os.clock()
end

-- How to shoot, by what is in their hands: a key or a pad's button is drawn in its place (Screens.Goal).
local function shootWords(): string
	local key = if Pad.IsActive() then FIRE_PAD_KEY() else FIRE_KEY()
	if Pad.IsTouch() or not key then return Translate.T("HOLD THE FIRE BUTTON TO SHOOT") end
	if key == Enum.KeyCode.MouseLeftButton then return Translate.T("HOLD LEFT CLICK TO SHOOT") end
	return Translate.T("HOLD {key} TO SHOOT")
end

-- The first wave with no shot fired: how to, under the goal, until one is (a new player is never told otherwise).
local function stepHint(run: TStory, dt: number)
	local unshot = run.UnshotFor
	if not unshot then return end
	if WeaponController.FiredAt > run.UnshotSince or run.Step ~= ESteps.Wave then
		run.UnshotFor = nil
		if run.IsHinted then
			run.IsHinted = false
			run.Goal.Note(nil)
		end
		return
	end
	if TimeCore.IsPaused then return end
	run.UnshotFor = unshot + dt
	if unshot + dt < Tune.HINT_AFTER then return end
	run.IsHinted = true
	run.Goal.Note(shootWords())
end

-- A ray from the sky onto `at`, landing SCAN_LANDS from now as `lands` answers (its burst is its own), its build-up and
-- its slam one baked sound from the line's first frame.
local function callRay(run: TStory, at: Vector3, lands: (ground: Vector3) -> ())
	if run.Ray then Ray.Destroy(run.Ray) end
	run.Ray = Ray.New(at, TimeCore.GameClock + TutorialCore.SCAN_LANDS)
	run.RayLands = lands
	later(run, TutorialCore.SCAN_LANDS - Ray.BUILD, function()
		SoundsCore.PlayFlatNamed("Station.Field", "ScanRay")
	end)
end

-- A wave nobody is ending: GOOBER ends it, a ray out of the sky onto the nearest of them at `at` and all of it falling
-- as its wave goes out (the server's kills land with it).
local function onHelp(run: TStory, at: Vector3)
	-- A favour, never a way to win: what they are to do is in it.
	say(
		if run.Step == ESteps.Wave
			then Translate.Mark("I'll cover you this once. <font color='#FFC13B'>Shoot them, Commander!</font>")
			elseif run.Step == ESteps.Third then Translate.Mark(
				"Okay, one more. <font color='#FFC13B'>But I need you shooting!</font>"
			)
			else Translate.Mark("That was my last shot! <font color='#FFC13B'>Keep shooting, Commander!</font>"),
		2.2,
		"Worried"
	)
	callRay(run, at, function(ground: Vector3)
		siegeFx.Wave(ground, Tune.HELP_REACH, Tune.HELP_SECONDS, TutorialCore.VIOLET, 5, true)
		CameraController.Shake(Tune.SCAN_SHAKE, Tune.SHAKE_ROUGHNESS, Tune.SCAN_SHAKE_SECONDS)
	end)
end

-- GOOBER's line over the Double Barrel, up until it is bought (as the Decoy's is until its throw): clearBuy takes it
-- down.
local function sayBuy(run: TStory)
	run.IsBuySaid = true
	say(Translate.Mark("That's enough Gold for the <font color='#FFC13B'>Double Barrel.</font>"), math.huge, "Glad")
end

-- The few down: their Gold buys the Double Barrel from the weapon card, coming in and lit once the HUD is up (stepBuy).
local function onUpgrade(run: TStory)
	-- After the wave is seen won (its last kill holds the goal: Goal.Done).
	run.Goal.Set(Translate.Mark("BUY THE DOUBLE BARREL"))
	run.BuyFromAt = os.clock() + Tune.CLEARED
	run.IsBuyWanted = true
end

-- The Double Barrel bought: more of them, to try it on.
local function onMore(run: TStory)
	local wasAsked = run.IsBuySaid
	clearBuy(run)
	-- Bought on its key before its card was ever taught: the card comes in all the same.
	showWeaponCard(run)
	music(Tune.MUSIC.More)
	if wasAsked then run.Goal.Done(nil, Tune.DONE, true) end
	run.Goal.Set(Translate.F("CLEAR THE WAVE {dead}/{total}", { dead = 0, total = TutorialCore.MORE }))
	run.Goal.Fill(0, TutorialCore.MORE)
	say(Translate.Mark("More of them. <font color='#FFC13B'>Try it out.</font>"), 1.8, "Determined")
	countWave(2)
end

-- The last slow wave, at once on the second's end (COUNTS_WAVES): its number once that is seen won. GOOBER's words in it
-- are the scan's, called under it.
local function onThird(run: TStory)
	music(Tune.THIRD_MUSIC)
	run.Goal.Set(Translate.F("CLEAR THE WAVE {dead}/{total}", { dead = 0, total = TutorialCore.THIRD }))
	run.Goal.Fill(0, TutorialCore.THIRD)
	later(run, Tune.CLEARED, function()
		countWave(TutorialCore.STAND_WAVE - 1)
	end)
end

-- The scan's ray has landed at `at` (its burst is the ray's): the wave thrown out over the field from it, lighting
-- each crystal as it reaches it, the view shaken by how near it is, its boom.
local function pulse(run: TStory, at: Vector3)
	if run.Scan then Scan.Destroy(run.Scan) end
	run.Scan = Scan.New(at, Tune.SCAN_REACH, Tune.SCAN_SECONDS, TutorialCore.VIOLET)
	local field = run.Field
	if field then Field.Scan(field, at, Tune.SCAN_REACH, Tune.SCAN_SECONDS) end
	local away = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - Curve.Span(away, Tune.SHAKE_NEAR, Tune.SHAKE_REACH)
	if share > 0 then CameraController.Shake(Tune.SCAN_SHAKE * share, Tune.SHAKE_ROUGHNESS, Tune.SCAN_SHAKE_SECONDS) end
	SoundsCore.PlayFlatNamed("Station.Field", "ScanWave")
end

-- The scan (the user's, 2026-12-20: no scene, the player plays on; 2026-12-21: under the second wave, never a wait of
-- its own): a ray from the sky onto `at`, landing as the server throws the dead round it, its wave out over the field
-- from there; then GOOBER's word on Bravo, who stay still in their crystals (the user's, 2026-12-22).
local function onScan(run: TStory, at: Vector3, reyes: Vector3)
	say(Translate.Mark("Something's in the crystals. <font color='#FFC13B'>Scanning.</font>"), 1.8, "Scanning")
	domeFx.Ready(Tune.SCAN_REACH, TutorialCore.SCAN_LANDS)
	callRay(run, at, function(ground: Vector3)
		pulse(run, ground)
	end)
	later(run, TutorialCore.SCAN_LANDS + Tune.SCAN_LINE, function()
		say(Translate.Mark("It's Bravo... <font color='#FFC13B'>inside?</font>"), 2.2, "Surprised")
		EdgeMarkController.Add(Marks.Bravo, {
			Picture = EIcons.MeteorCrystal,
			Accent = TutorialCore.VIOLET,
			Where = function(): Vector3?
				return reyes + Vector3.yAxis * 12
			end,
			ShowFrom = 0,
			Height = 12,
		})
	end)
end

-- The wave down and Bravo found: the commander shoots a crystal to see whether it breaks (the user's, 2026-12-21). Which
-- one is asked for follows what they see (Shoot); any counts. onWall counts the blows.
local function onShoot(run: TStory)
	run.ShootAt = TimeCore.GameClock
	music(Tune.MUSIC.Shoot)
	run.Goal.Set(Translate.Mark("SHOOT THE CRYSTAL"))
	EdgeMarkController.End(Marks.Bravo, "Done")
	local field = run.Field
	if field then
		run.Shoot = Shoot.New(field, function(): (Vector3?, Vector3?)
			local root, head = selfRoot, selfHead
			if not root or not head then return nil, nil end
			return root.Position, head.Position
		end)
	end
	run.HandsAt = os.clock()
	say(
		Translate.Mark("They're alive! <font color='#FFC13B'>Shoot a crystal.</font> Let's see if it breaks."),
		math.huge,
		"Glad"
	)
end

-- A blow counted on crystal `index` at `at` (ESteps.Shoot): it says it did nothing in its damage's place, stings the
-- crystals round it harder, and the last sets the field off, the arrows poured into it, once GOOBER's line on it is
-- said: it quickens until then (Field.Raise). The server hears of each, for where its anger starts.
local function blow(run: TStory, shoot: Shoot.TShoot, index: number, at: Vector3)
	local field = shoot.Field
	local now = TimeCore.GameClock
	run.StruckAt = now
	run.Strikes += 1
	if not shoot.IsOver then run.StruckIndex = index end
	local share = math.min(run.Strikes / TutorialCore.STRIKES, 1)
	DamageNumbersController.ShowWord(at, WORDS[(run.Strikes - 1) % #WORDS + 1])
	Shoot.Struck(shoot, index)
	Field.Sting(field, at, share)
	SoundsCore.PlayFlatNamed("Station.Field", `Refused{math.min(run.Strikes, TutorialCore.STRIKES)}`)
	CameraController.Shake(between(Tune.STRIKE_SHAKE, share), Tune.SHAKE_ROUGHNESS, Tune.STRIKE_SHAKE_SECONDS)
	if run.Strikes < TutorialCore.STRIKES then ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Struck, index) end
	if run.Strikes ~= TutorialCore.STRIKES then return end
	Shoot.Finish(shoot, index)
	local left = math.max(run.ShootAt + Tune.SHOOT_SAID - now, 0)
	if left > Tune.RILE_FROM then Field.Raise(field, field.Crystals[index].Spec.At, 1, left) end
	later(run, left, function()
		ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Answered, run.StruckIndex or index)
	end)
end

-- What the hands did that no shot is drawn landing for (a spell, a swing, a lob; the foam): a blow all the same on the
-- crystal under the crosshair within its reach.
local function stepHands(run: TStory, shoot: Shoot.TShoot)
	local since = run.HandsAt
	local reach: number? = nil
	local gun = WeaponController.Gun
	if gun and (gun.Spell or gun.Lob) and WeaponController.FiredAt > since then reach = gun.Range end
	for _, slot in AbilityController.Slots do
		if slot.Ability.Kind == "FoamCannon" and slot.UsedAt > since then reach = slot.Ability.Range end
	end
	if not reach then return end
	run.HandsAt = os.clock()
	local root = selfRoot
	if not root or TimeCore.GameClock - run.StruckAt < Tune.STRIKE_EVERY then return end
	local from, way = WeaponController.PointerRay()
	local index, at = Field.Under(shoot.Field, from, way, root.Position, reach)
	if not index or not at then return end
	Field.Blow(shoot.Field, index, at, root.Position)
	blow(run, shoot, index, at)
end

-- The crystal asked for as they turn and walk, and the call again with nobody shooting.
local function stepShoot(run: TStory)
	local shoot = run.Shoot
	if not shoot then return end
	if Shoot.Step(shoot) and not run.IsCalledAgain then
		run.IsCalledAgain = true
		say(
			Translate.Mark("Any crystal, Commander. <font color='#FFC13B'>Just shoot it!</font>"),
			math.huge,
			"Thinking"
		)
	end
	stepHands(run, shoot)
	local hit = run.Hit
	run.Hit = nil
	if hit then blow(run, shoot, hit.Index, hit.At) end
end

-- The stand's second breath: the anger out over the field again, from the crystal nearest the commander (`from` with
-- none), as its pours grow (POUR's Ramp): something new half way through the longest beat with nothing else in it.
local function swell(run: TStory, from: Vector3)
	local field = run.Field
	local root = selfRoot
	if not field then return end
	Field.Anger(field, if root then Field.NearestTo(field, root.Position) or from else from)
	CameraController.Shake(Tune.SWELL_SHAKE, Tune.SHAKE_ROUGHNESS, Tune.ANGER_SHAKE_SECONDS)
	SoundsCore.PlayFlatNamed("Station.Field", "Anger")
end

-- One of the stand's waves starts: the count up, felt harder the nearer the boss's, whose own comes a moment before he
-- does. `from` as swell's.
local function onStandWave(run: TStory, number: number, from: Vector3)
	if not countWave(number) then return end
	local first, last = TutorialCore.STAND_WAVE, TutorialCore.WAVES
	local u = (number - first) / (last - first)
	if not StationController.IsSceneUp() then Dusk.Deepen(u) end
	if number == last then
		music(Tune.COUNT_MUSIC[2], Tune.COUNT_MUSIC_FADE)
		swell(run, from)
		TweensController.PunchFov(Tune.BOSS_WAVE_FOV, Tune.BOSS_WAVE_SECONDS)
		CameraController.Shake(Tune.BOSS_WAVE_SHAKE, Tune.SHAKE_ROUGHNESS, Tune.BOSS_WAVE_SECONDS)
		return
	end
	if number == last - 1 then
		music(Tune.COUNT_HUSH, Tune.COUNT_HUSH_FADE)
	else
		music(between(Tune.COUNT_MUSIC, u), Tune.COUNT_MUSIC_FADE)
	end
	uiSounds.Count(number - first, last - first)
	-- The first has the field's whole anger with it.
	if number == first then return end
	TweensController.PunchFov(between(Tune.COUNT_FOV, u), Tune.COUNT_FOV_SECONDS)
	CameraController.Shake(between(Tune.COUNT_SHAKE, u), Tune.SHAKE_ROUGHNESS, Tune.COUNT_SHAKE_SECONDS)
	if Tune.SWELLS[number] then swell(run, from) end
end

-- Not a scratch on it, and the crystals answer: the anger of the one they shot (`from`) runs out over the field, the
-- minigun is theirs, and GOOBER says what it needs and why they hold (the user's, 2026-12-21): a sample only the Cannon
-- can break off, and the time it takes to charge, counted under the goal. The ULT card stays out of sight until the
-- T-Rex's charge (the user's, 2026-12-19: no Cannon before its moment).
local function onStand(run: TStory, from: Vector3)
	local isShot = run.Strikes > 0
	music(Tune.MUSIC.Stand, 0.6)
	if isShot then run.Goal.Done(nil, Tune.DONE) end
	run.Goal.Set(Translate.Mark("HOLD THEM OFF"))
	run.Goal.Fill(0, TutorialCore.STAND)
	local shoot = run.Shoot
	run.Shoot = nil
	if shoot then Shoot.Finish(shoot, run.StruckIndex) end
	local field = run.Field
	if field then Field.Anger(field, from) end
	CameraController.Shake(Tune.ANGER_SHAKE, Tune.SHAKE_ROUGHNESS, Tune.ANGER_SHAKE_SECONDS)
	SoundsCore.PlayFlatNamed("Station.Field", "Anger")
	-- The T-Rex's sounds came with the match and the client lets go of them in a minute or two; a run fetches them again at
	-- each countdown, and the tutorial has none: his bite was heard after his scene. The Cannon's and the voices are the
	-- tutorial's own.
	warmAssets.Refresh()
	warmAssets.Next("Place Tutorial")
	local untilAt = TimeCore.GameClock + TutorialCore.STAND
	run.StandUntil = untilAt
	run.StandShown = -1
	run.RexStepAt = untilAt - Tune.REX_STEPS
	if TutorialCore.COUNTS_WAVES then
		onStandWave(run, TutorialCore.STAND_WAVE, from)
		-- Every wave between is its crystal's to start (onPour); the boss's is the story's.
		later(run, TutorialCore.StandWaves[TutorialCore.WAVES], function()
			if run.Step == ESteps.Stand then onStandWave(run, TutorialCore.WAVES, from) end
		end)
		-- What the ground is heard with as they leave, long before it is.
		local quake = SoundsCore.FindNamed("Station.Dig", "Quake")
		if quake then warmAssets.Set("TutorialUnrest", {}, {}, {}, nil, { quake :: Instance }) end
	else
		later(run, Tune.SWELL_AFTER, function()
			if run.Step == ESteps.Stand then swell(run, from) end
		end)
	end
	later(run, TutorialCore.STAND - Tune.REX_STEPS, function()
		say(Translate.Mark("All this noise... <font color='#FFC13B'>something big</font> heard it."), 2.4, "Worried")
	end)
	-- With no shot at it there was no scratch to look for.
	say(
		if isShot
			then Translate.Mark(
				"Not a scratch! We need our <font color='#FFC13B'>strongest weapon</font> to get a sample."
			)
			else Translate.Mark(
				"No time! We need our <font color='#FFC13B'>strongest weapon</font> to get a sample."
			),
		1.6,
		"Worried"
	)
	later(run, Tune.ANGER_LINE, function()
		say(
			Translate.Mark(
				"The crystals are angry! <font color='#FFC13B'>Hold on</font> while I charge the Orbital Cannon!"
			),
			2.6,
			"Alarmed"
		)
	end)
end

-- A crystal near the commander pours its dead (a wave, the stand): it shines quicker and whiter for POUR_CHARGE (Field.Raise),
-- then lets go with a burst, its shards flying into the sand beside it (TutorialShard) as the dead climb out there.
-- `wave`: the stand's wave its burst starts (0 for none).
local function onPour(run: TStory, at: Vector3, wave: number)
	local field = run.Field
	if not field then return end
	Field.Raise(field, at, 1, TutorialCore.POUR_CHARGE)
	local middle = (at + (Field.TopAt(field, at) or at)) / 2
	later(run, TutorialCore.POUR_CHARGE, function()
		meteorFx.Burst(at, middle, Tune.POUR_BURST)
		if wave > TutorialCore.STAND_WAVE and run.Step == ESteps.Stand then onStandWave(run, wave, at) end
	end)
end

-- The Cannon's prompt: the ULT card where the HUD keeps it, or drawn at its place while a scene has the HUD down, the
-- card coming ready as it does in a match (its pop, its swing, its breath) and GOOBER saying so, its squares from its
-- face to the card until the press. `tutorial scene` at the Cannon calls it at once.
local function showCannonPrompt(run: TStory)
	if run.Prompt or run.IsCalled then return end
	if run.JumpTo == SCENES.CANNON then
		pressCannon(run)
		return
	end
	AbilityController.ChargedAt = os.clock()
	local prompt = tutorialPrompt.Show({
		Card = "Ultimate",
		IsKept = StationController.IsSceneUp(),
		Action = AbilityController.ULTIMATE_ACTION,
		Accent = Tune.CANNON_RED,
		Word = Translate.Mark("CALL THE ORBITAL CANNON"),
		Press = function()
			AbilityController.Cast(ultimateSlot())
		end,
	})
	run.Prompt = prompt
	run.IsReadySaid = true
	-- Up until the press, as the Decoy's and the Double Barrel's are (quietReady takes it down).
	say(
		Translate.Mark("The Orbital Cannon is <font color='#FFC13B'>ready!</font> Call it in, Commander!"),
		math.huge,
		"Determined"
	)
	uiSounds.Unlock()
	prompt.SetLineFrom(DialogueController.GooberFrame())
end

-- The Cannon's scene: from the T-Rex's charge in slow motion to the beam on him (StationController/Cannon), waiting on
-- the press and casting it on the thumb; with no scene to be had, the prompt on the HUD's card.
local function cannonScene(run: TStory, rex: Vector3): boolean
	return StationController.Moment("Cannon", {
		Target = rex,
		OnBeat = function(beat: string)
			if beat == "Prompt" then
				showCannonPrompt(run)
			elseif beat == "Press" then
				castCannon(run)
			elseif beat == "Land" and run.Wreck then
				-- Under the flash's first frame, all white.
				Wreck.Break(run.Wreck)
			end
		end,
	})
end

-- What the beam makes of him, made while he comes: its rig and clip are in by then.
local function readyWreck(run: TStory)
	if not run.Wreck then run.Wreck = Wreck.New() end
end

local function dropWreck(run: TStory)
	local wreck = run.Wreck
	run.Wreck = nil
	if wreck then Wreck.Destroy(wreck) end
end

-- The T-Rex charges: the world slows to a crawl, the ULT card is theirs from now on, and the scene waits on its press.
local function onCharge(run: TStory, rex: Vector3)
	run.Rex = rex
	readyWreck(run)
	-- Up already, but where the stand never was (`tutorial scene`) or its last second was a freeze.
	if TutorialCore.COUNTS_WAVES then storyRun.SetWave(TutorialCore.WAVES) end
	run.Goal.Set(nil)
	run.StandUntil = nil
	run.Goal.Note(nil)
	EdgeMarkController.End(Marks.Bravo, "Done")
	hudLocks.Open("Ultimate", UiClock.Now())
	if not cannonScene(run, rex) then
		showCannonPrompt(run)
		return
	end
	-- Behind the cut: a corpse still falling would hang in the slow motion before the lens.
	EnemiesController.ClearCorpses()
end

-- Called (by the press, or by the server for them): the scene goes on, or plays from the press if it never could.
local function onCannon(run: TStory, at: Vector3)
	run.IsCalled = true
	readyWreck(run)
	-- Cast on the server already: nothing more to send from the thumb.
	run.IsCast = true
	local prompt = run.Prompt
	if prompt then prompt.Done() end
	clearPrompt(run)
	quietReady(run)
	if pressMoment(run) then return end
	if cannonScene(run, if run.Rex.Magnitude > 0 then run.Rex else at) then pressMoment(run) end
end

-- The shard thrown out of his armor on an arc, spinning, straight to the commander: into the hand the Cannon's scene
-- puts up for it, or to the body with no scene.
local function onDown(run: TStory, from: Vector3)
	local shard = greenShard.New(greenShard.HELD)
	local part = shard.PrimaryPart :: BasePart
	part.Anchored = true
	local light = Instance.new("PointLight")
	light.Color = TutorialCore.GREEN
	light.Range = 12
	light.Brightness = 0.35
	light.Shadows = false
	light.Parent = part
	-- Out of the hollow it leaves in him.
	local wreck = run.Wreck
	local hollow = (if wreck then Wreck.Hollow(wreck) else nil) or from
	part.CFrame = CFrame.new(hollow)
	shard.Parent = Workspace
	run.Shard, run.ShardFrom, run.ShardSince = shard, hollow, os.clock()
	run.ShardCaughtAt, run.ShardTrailAt = nil, 0
	run.ShardHand = StationController.ShardMoment(TutorialCore.SHARD_FLIGHT)
	-- His remains stay where he fell, his heap laid there once his body lies still.
	local fell = (if wreck then wreck.Frame else nil) or run.RexFrame
	later(run, Remains.AFTER, function()
		if fell then Remains.Lay(fell) end
		dropWreck(run)
	end)
	-- His armor bursts where the beam found him.
	meteorFx.Burst(from - Vector3.yAxis * 6, from, 8)
	siegeFx.Chips(hollow, 20, TutorialCore.GREEN)
	SoundsCore.PlayFlatNamed("Bosses.TRex", "ShieldBreak")
	SoundsCore.PlayFlatNamed("Bosses.TRex", "Shatter")
	-- Its flight and the hand closing on it (SHARD_FLIGHT) in one.
	SoundsCore.PlayFlatNamed("Station.Cannon", "ShardCaught")
	-- The beam's blast over the whole field, every one of the dead left dropping with him (the server's rexDown).
	siegeFx.Wave(from - Vector3.yAxis * 9, Tune.BLAST_REACH, Tune.BLAST_SECONDS, Tune.CANNON_RED, 4, true)
end

-- In their hand (the server's beat, as its flight ends).
local function onShard(run: TStory)
	run.Goal.Set(nil)
	later(run, Tune.POD_WARM, StationController.WarmBoard)
	later(run, 0.4, function()
		say(
			if TutorialCore.COUNTS_WAVES
				then Translate.Mark("It <font color='#FFC13B'>broke!</font> The lab can free Bravo with it.")
				else Translate.Mark("It <font color='#FFC13B'>broke!</font> That's the sample we need."),
			2,
			"Glad"
		)
	end)
end

local function dropPod(run: TStory)
	if run.Pod then dropPodShow.Destroy(run.Pod) end
	run.Pod = nil
	if run.PodMark then upgradePodFx.FreeWarning(run.PodMark) end
	run.PodMark = nil
end

-- One breath of the ground giving way (Unrest), 1 to 3.
local function breathe(run: TStory, number: number)
	local unrest = run.Unrest
	if not unrest then return end
	local root = selfRoot
	Unrest.Breathe(unrest, number, if root then root.Position else nil)
	CameraController.Shake(Tune.UNREST_SHAKE[number], Tune.SHAKE_ROUGHNESS, Tune.UNREST_SHAKE_SECONDS)
	-- The rock's own quake, and as the pod lands the crystals' anger with it.
	SoundsCore.PlayFlatNamed("Station.Dig", "Quake")
	if number ~= 2 then return end
	Field.Anger(unrest.Field, unrest.Crystals[1] or unrest.Pod)
	SoundsCore.PlayFlatNamed("Station.Field", "Anger")
end

-- The pod's place settled at `at`: the ground begins to give round it, more as it lands and as its door shuts (onEscape),
-- and goes quiet as they are gone.
local function startUnrest(run: TStory, at: Vector3, landsIn: number)
	local field = run.Field
	if not TutorialCore.COUNTS_WAVES or run.Unrest or not field then return end
	local rex = run.RexFrame
	run.Unrest = Unrest.New(field, at, if rex then rex.Position else nil)
	breathe(run, 1)
	later(run, landsIn, function()
		breathe(run, 2)
	end)
end

-- The escape (StationController.Escape) from the one pod at `at`, its door toward `door`: told by the server as it
-- boards them, and played at once by this client as its run reaches the door (no wait on the server between the last
-- stride and the climb in); the second of the two finds it playing and does nothing.
local function onEscape(run: TStory, at: Vector3, door: Vector3)
	music(nil)
	run.PodUntil = nil
	run.Goal.Note(nil)
	run.Goal.Set(nil)
	-- The pod as it stands, still hot from its fall, is the scene's from here, on the scene's clock.
	local pod = run.Pod
	run.Pod = nil
	dropPod(run)
	-- No one pod seen fall (`tutorial scene` at the escape): its door toward the point the server gives.
	local frame = run.PodFrame
		or if door.Magnitude > 0 then CFrame.lookAt(at, Vector3.new(door.X, at.Y, door.Z)) else CFrame.new(at)
	-- No T-Rex killed (`tutorial scene` at the escape): his remains laid by the pod all the same, so its last scene has
	-- them to look at.
	if not run.IsSkipped and not fossilHeap.Laid() then fossilHeap.Lay(Remains.Beside(frame)) end
	local isPlaying = StationController.Escape(frame, function(text: string, hold: number?)
		say(text, hold, "Tender")
	end, function(beat: string)
		if beat == "Lift" then
			-- Its fire bursts the dome and throws off the crowd clawing at it (the server's shove): a wave out over them.
			ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Lift)
			siegeFx.Wave(frame.Position, 45, 0.5, Color3.fromRGB(255, 196, 120), 3, true)
		elseif beat == "Shut" then
			breathe(run, 3)
		elseif beat == "Clear" then
			ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Clear)
			-- They left, so it calms down: out by the time the dig is seen again, and the dusk its own.
			if run.Unrest then Unrest.Calm(run.Unrest) end
		elseif beat == "Dig" then
			Dusk.Deepen(0)
		elseif beat == "Results" then
			run.CloseResults = Screens.Results()
		end
	end, run.PodDome, pod)
	if run.IsSkipped then
		if run.Unrest then Unrest.Calm(run.Unrest) end
		-- Neither his fall, his bones landing nor any shard still in the air plays on under the results.
		BossController.Hush()
		thrownPieces.ClearAll()
		raiseShard.Clear()
		if run.Shard then run.Shard:Destroy() end
		run.Shard = nil
	end
	-- The pod's dome is the escape's from here (it bursts it on the lift-off).
	if isPlaying then
		run.PodDome = nil
	elseif pod then
		dropPodShow.Destroy(pod)
	end
end

-- Where the server's point and the way its door faces stand the pod.
local function podAt(at: Vector3, door: Vector3): CFrame
	return CFrame.lookAt(at, Vector3.new(door.X, at.Y, door.Z))
end

-- One pod (the user's, 2026-12-20: after the Cannon no fight, the way out): GOOBER calls it as the field lies cleared,
-- the shard held up in the Cannon's scene, which goes on until the run to the pod takes it over (the user's, 2026-12-23;
-- with that scene lost, the seconds to its landing are counted under a goal). It comes down
-- by the commander wherever they are (onPodAim, settled before it is in sight: the user's, 2026-12-21), with no mark on any
-- edge or map: it lands before them. Its dome goes up the moment it lands (the upgrade pod's own, a little bigger than
-- it was) and it opens.
local function onOnePod(run: TStory, at: Vector3, door: Vector3)
	local frame = podAt(at, door)
	local wait = TutorialCore.ONE_POD_WAIT
	run.PodFrame = frame
	run.PodUntil = TimeCore.GameClock + wait
	run.PodShown = -1
	if TutorialCore.COUNTS_WAVES then
		say(
			Translate.Mark("The crystals are getting angry. <font color='#FFC13B'>Your pod is coming!</font>"),
			1.4,
			"Alarmed"
		)
		later(run, Tune.WORSE_LINE, function()
			say(
				Translate.Mark("If we stay, it gets <font color='#FFC13B'>a lot worse</font> for your squad."),
				1.3,
				"Worried"
			)
		end)
		later(run, Tune.CALM_LINE, function()
			say(
				Translate.Mark("Let them calm down. <font color='#FFC13B'>Nobody stays past wave 20.</font>"),
				2.4,
				"Determined"
			)
		end)
	else
		say(
			Translate.Mark(
				"Take it home, so the lab can free Bravo. <font color='#FFC13B'>Your pod</font> is coming down!"
			),
			3,
			"Determined"
		)
	end
	music(Tune.MUSIC.OnePod)
	if not StationController.IsSceneUp() then run.Goal.Set(Translate.Mark("YOUR POD IS COMING")) end
	local pod = dropPodShow.New(frame, os.clock() + wait, LocalPlayer.DisplayName)
	run.Pod = pod
	if pod then
		-- Cold by its door's slam: its steam would hide them sitting down.
		pod.CoolSeconds = Tune.POD_COOLS
		pod.Feel = function(_, strength: number)
			CameraController.Shake(Tune.POD_SHAKE * strength, Tune.POD_SHAKE_ROUGHNESS, Tune.POD_SHAKE_SECONDS)
		end
	end
	domeFx.Ready(TutorialCore.POD_DOME_RADIUS, wait + Tune.DOME_AFTER)
	later(run, Tune.FLIP_AFTER, StationController.FlipShard)
	later(run, wait + Tune.DOME_AFTER, function()
		local now = run.PodFrame
		if run.PodDome or not run.Pod or not now then return end
		run.PodDome = domeFx.New({ Key = DOME_KEY, At = now.Position, Radius = TutorialCore.POD_DOME_RADIUS })
	end)
	later(run, wait + Tune.POD_OPENS, function()
		local mine = run.Pod
		if mine then dropPodShow.Open(mine, os.clock()) end
	end)
	-- Its ramp comes down on its crater's rocks: the way up it is clear.
	later(run, wait + Tune.POD_OPENS + dropPodShow.Tune.RAMP_AFTER, function()
		local now = run.PodFrame
		if now then meteorFx.ClearRocks((now * CFrame.new(PodCore.FOOT)).Position, Tune.POD_WAY) end
	end)
end

-- Where it is coming down now, and with `isLocked` where it will: from then the commander's body
-- is run for them, no prompt (StationController.Board): turned to it as it lands, and in at its door, where the escape
-- takes over.
local function onPodAim(run: TStory, at: Vector3, door: Vector3, isLocked: boolean)
	local pod = run.Pod
	local untilAt = run.PodUntil
	if not untilAt then return end
	local frame = podAt(at, door)
	run.PodFrame = frame
	if pod then dropPodShow.Steer(pod, frame) end
	if not isLocked then return end
	local landsIn = math.max(untilAt - TimeCore.GameClock, 0)
	run.PodUntil = nil
	run.Goal.Note(nil)
	run.Goal.Set(nil)
	startUnrest(run, frame.Position, landsIn)
	StationController.Board(frame, landsIn, function(): Vector3
		local mine = run.Pod
		return if mine then mine.Frame.Position else frame.Position
	end, function()
		ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Extract)
		if story == run then onEscape(run, frame.Position, (frame * CFrame.new(0, 0, -10)).Position) end
	end)
end

-- ============================== Each frame

local function stepShard(run: TStory)
	local shard = run.Shard
	if not shard then return end
	local part = shard.PrimaryPart :: BasePart
	local clock = os.clock()
	local root = selfRoot
	local held = if run.ShardHand then run.ShardHand() else nil
	-- With no scene to hold it, it goes into the body.
	local target = held or CFrame.new((if root then root.Position else run.ShardFrom) + Vector3.yAxis * 1.5)
	local caughtAt = run.ShardCaughtAt
	if caughtAt then
		if clock - caughtAt >= Tune.SHARD_SHOWN then
			siegeFx.Glints(part.Position, 12, TutorialCore.GREEN)
			shard:Destroy()
			run.Shard = nil
			return
		end
		part.CFrame = target
		return
	end
	local u = math.clamp((clock - run.ShardSince) / TutorialCore.SHARD_FLIGHT, 0, 1)
	if u < 1 then
		-- Out and up, then in fast: it comes at them, its turns run out as it gets there, so it lands in the fist as it
		-- is held.
		local at = run.ShardFrom:Lerp(target.Position, Curve.Ease(u))
			+ Vector3.yAxis * (Tune.SHARD_ARC * 4 * u * (1 - u))
		local left = Tune.SHARD_SPIN * TutorialCore.SHARD_FLIGHT * (1 - u)
		part.CFrame = CFrame.new(at) * target.Rotation * CFrame.Angles(left, left * 0.7, 0)
		if clock >= run.ShardTrailAt then
			run.ShardTrailAt = clock + Tune.SHARD_TRAIL
			siegeFx.Glints(at, 2, TutorialCore.GREEN)
		end
		return
	end
	run.ShardCaughtAt = clock
	part.CFrame = target
	-- The scene's from here: in this hand, then the other, to the end of the escape, with bursts of its own sized for its
	-- lens (these flew past it as big as the frame).
	if StationController.HoldShard(shard) then
		run.Shard = nil
		return
	end
	siegeFx.Glints(target.Position, 26, TutorialCore.GREEN)
	siegeFx.Chips(target.Position, 8, TutorialCore.GREEN)
	meteorFx.Hit(target.Position, target.Position + Vector3.yAxis)
end

-- The T-Rex's steps over the stand's last seconds, nearer and harder each, from the pit (or ahead of the view with
-- none).
local function stepRex(run: TStory, untilAt: number, now: number)
	local stepAt = run.RexStepAt
	if not stepAt or now < stepAt then return end
	if now >= untilAt then
		run.RexStepAt = nil
		return
	end
	local u = math.clamp(1 - (untilAt - now) / Tune.REX_STEPS, 0, 1)
	local root = selfRoot
	local camera = Workspace.CurrentCamera.CFrame
	local from = if root then root.Position else camera.Position
	local heap = BossesCore.FindHeap()
	local toward = if heap then (heap.PrimaryPart :: BasePart).Position - from else camera.LookVector
	toward = Vector3.new(toward.X, 0, toward.Z)
	toward = if toward.Magnitude > 1e-3 then toward.Unit else Vector3.zAxis
	SoundsCore.PlayWorldNamed(
		"Bosses.TRex",
		"Step",
		from + toward * (Tune.REX_FAR + (Tune.REX_NEAR - Tune.REX_FAR) * u),
		between(Tune.REX_VOLUME, u)
	)
	CameraController.Shake(between(Tune.REX_SHAKE, u), Tune.REX_SHAKE_SECONDS / 3, Tune.REX_SHAKE_SECONDS)
	run.RexStepAt = now + between(Tune.REX_STEP_EVERY, u)
end

-- The one pod's countdown under the goal: the seconds until it lands, written as they change.
local function stepPod(run: TStory)
	local untilAt = run.PodUntil
	-- Under a scene the goal is out of sight: its ticks would count nothing.
	if not untilAt or StationController.IsSceneUp() then return end
	local left = math.max(0, math.ceil(untilAt - TimeCore.GameClock))
	if left == run.PodShown then return end
	run.PodShown = left
	if left > 0 then
		local time = `0:{string.format("%02d", left)}`
		countDown(run, Translate.F("POD LANDING  {time}", { time = time }), left, true)
	else
		run.Goal.Note(Translate.T("POD DOWN"))
	end
end

-- The pod's landing warned of on the floor under it while it is seen coming.
local function stepPodMark(run: TStory, pod: dropPodShow.TPod, dt: number)
	local left = pod.LandAt - os.clock()
	local mark = run.PodMark
	if not mark then
		if pod.IsLanded or left > dropPodShow.Tune.FALL_SHOWN then return end
		mark = upgradePodFx.NewWarning(Tune.POD_MARK)
		run.PodMark = mark
	end
	local warning = mark :: upgradePodFx.TWarning
	if pod.IsLanded and not warning.LandedAt then upgradePodFx.WarningLanded(warning) end
	local share = 1 - math.clamp(left / dropPodShow.Tune.FALL_SHOWN, 0, 1)
	upgradePodFx.DrawWarning(warning, pod.At.Position, Tune.POD_MARK, share, math.max(left, 0), dt)
end

-- The stand's countdown under the goal: the seconds until the Cannon is charged, written as they change.
local function stepStand(run: TStory)
	local untilAt = run.StandUntil
	if not untilAt then return end
	local now = TimeCore.GameClock
	stepRex(run, untilAt, now)
	-- The Cannon's charge fills under the goal, in tenths of a second (the bar's own spring runs between them).
	local held = math.clamp(TutorialCore.STAND - (untilAt - now), 0, TutorialCore.STAND)
	run.Goal.Fill(math.floor(held * 10) / 10, TutorialCore.STAND)
	local left = math.max(0, math.ceil(untilAt - now))
	-- The T-Rex's intro stops the match a hair before this clock is there: it is held then, not once he is done.
	if TimeCore.IsPaused and untilAt - now < Tune.STAND_NEAR then left = 0 end
	if left == run.StandShown then return end
	run.StandShown = left
	if left > 0 then
		local time = `0:{string.format("%02d", left)}`
		-- Its last seconds are the T-Rex's steps to be heard in (stepRex).
		countDown(run, Translate.F("ORBITAL CANNON CHARGING  {time}", { time = time }), left, false)
		return
	end
	-- Held. Charged, but its press opens only with the T-Rex's charge (onCharge): until then a press is GOOBER's "not
	-- yet", which a READY here would contradict.
	run.StandUntil = nil
	run.Goal.Note(Translate.T("THE T-REX IS COMING"))
	run.Goal.Done(nil, Tune.CLEARED)
	run.Goal.Set(nil)
end

local function stepBuy(run: TStory, dt: number)
	if not run.IsBuyWanted then return end
	-- Another line said over it (a scene's end letting it fall, GOOBER's "not yet") and gone: it comes back.
	if os.clock() < run.BuyFromAt then return end
	local face = DialogueController.GooberFrame()
	if not run.IsBuySaid or not (face and face.Parent) then sayBuy(run) end
	if isHudUp() then showWeaponCard(run) end
	lightBuy(run)
	local prompt = run.BuyPrompt
	if not prompt then return end
	-- Its key goes down on the press; the light lets go once the server has sold it (onMore).
	if WeaponRunController.UpgradeAskedAt ~= run.BuyAskedAt then
		run.BuyAskedAt = WeaponRunController.UpgradeAskedAt
		prompt.Press()
	end
	-- Down the card's own path, as their press (the server buys it all the same if this is refused: BUY_MOST).
	if prompt.Step(dt) then WeaponRunController.Upgrade() end
end

local function stepPrompt(run: TStory, dt: number)
	local prompt = run.Prompt
	if not prompt or run.IsCalled or not prompt.Step(dt) then return end
	pressCannon(run)
	clearPrompt(run)
end

local function stepDusk()
	if StationController.IsSceneUp() then return end
	local undo = duskUndo
	if isDuskWanted and not undo then
		duskUndo = Dusk.On()
	elseif undo and not isDuskWanted then
		duskUndo = nil
		Dusk.Off(undo)
	end
end

local function step(dt: number)
	stepDusk()
	local run = story
	if not run then return end
	local field = run.Field
	if field then Field.Step(field, dt, StationController.IsSceneUp()) end
	local ray = run.Ray
	if ray then
		local isAlive, isLanded = Ray.Step(ray, TimeCore.GameClock, dt * TimeCore.TimeScale, TimeCore.TimeScale)
		if isLanded then run.RayLands(ray.Ground) end
		if not isAlive then
			run.Ray = nil
			Ray.Destroy(ray)
		end
	end
	local wave = run.Scan
	if wave and not Scan.Step(wave, dt) then
		run.Scan = nil
		Scan.Destroy(wave)
	end
	local now = TimeCore.GameClock
	local waiting = run.Later
	for i = #waiting, 1, -1 do
		local item = waiting[i]
		if now >= item.At then
			table.remove(waiting, i)
			item.Run()
		end
	end
	-- Where the T-Rex stands until he falls (the Down step comes as he is killed).
	if run.Step == ESteps.Charge or run.Step == ESteps.Cannon then run.RexFrame = Remains.RexFrame() or run.RexFrame end
	if run.Wreck then Wreck.Step(run.Wreck, dt) end
	Wreck.StepPieces()
	stepShard(run)
	stepStand(run)
	stepPod(run)
	stepPrompt(run, dt)
	stepBuy(run, dt)
	stepHint(run, dt)
	stepShoot(run)
	local pod = run.Pod
	if pod then
		dropPodShow.Step(pod, os.clock(), dt)
		stepPodMark(run, pod, dt)
	end
	if run.Shard or run.ShardCaughtAt or pod then
		upgradePodFx.Step(TimeCore.TimeScale)
		meteorFx.Step(TimeCore.TimeScale)
	end
	if run.PodDome then domeFx.Step(TimeCore.TimeScale) end
	if run.Unrest then
		Unrest.Step(run.Unrest, dt)
	elseif TutorialCore.COUNTS_WAVES and run.Step == ESteps.OnePod then
		Unrest.Warm()
	end
end

local function stop()
	local run = story
	if not run then return end
	story = nil
	Cues.Hushed.OrbitalFire = nil
	music(nil)
	isDuskWanted = false
	fossilHeap.Hold(false)
	Remains.Clear()
	dropWreck(run)
	hudLocks.Release()
	clearBuy(run)
	quietReady(run)
	if run.Shoot then Shoot.Destroy(run.Shoot) end
	if run.Field then Field.Destroy(run.Field) end
	run.Goal.Destroy()
	clearPrompt(run)
	if run.Shard then run.Shard:Destroy() end
	dropPod(run)
	if run.PodDome then domeFx.Drop(run.PodDome) end
	if run.CloseResults then run.CloseResults() end
	if run.Ray then Ray.Destroy(run.Ray) end
	if run.Scan then Scan.Destroy(run.Scan) end
	if run.Unrest then Unrest.Destroy(run.Unrest) end
	storyRun.SetWave(0)
	for _, key in Marks do
		EdgeMarkController.End(key, "Gone")
	end
	if AbilityController.Gate == gate then AbilityController.Gate = nil end
	WeaponController.OnWall = nil
	storyRun.IsOn(false)
	EnemiesController.MarkLast(false)
end

-- A shot drawn landing on one of the field's crystals: it sparks and jolts, and asked to shoot one (ESteps.Shoot), it is
-- a blow: a shot's pellets one.
local function onWall(part: BasePart, at: Vector3, from: Vector3)
	local run = story
	local field = if run then run.Field else nil
	if not run or not field then return end
	local index = Field.Strike(field, part, at, from)
	local shoot = run.Shoot
	if not index or not shoot or TimeCore.GameClock - run.StruckAt < Tune.STRIKE_EVERY then return end
	-- Counted on the next step, once every pellet has landed: one shot over two crystals is the asked one's.
	if not run.Hit or index == shoot.Index then run.Hit = { Index = index, At = at } end
end

-- ============================== Wiring

-- The step the story is on (TutorialCore.ESteps; 0 before the first), nil with no tutorial on: the benchmark's.
function TutorialController.StepOn(): number?
	local run = story
	return if run then run.Step else nil
end

TutorialController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfRoot = character.HumanoidRootPart
	selfHead = character.Head
end :: TCharacterEvents.OnCharacterAdded

TutorialController.OnSelfCharacterRemoving = function()
	selfRoot, selfHead = nil, nil
end

-- A tutorial run starts: its field stands from the first frame (the landing comes down among it).
ServerNetworkCutscenes.TutorialField.On(function(crystals, scene: number)
	stop()
	local specs: { Field.TSpec } = {}
	for i, crystal in crystals do
		specs[i] = { At = crystal.At, Yaw = crystal.Yaw, Size = crystal.Size, Look = crystal.Look }
	end
	story = {
		Field = if #specs > 0 then Field.New(specs) else nil,
		Goal = Screens.Goal(FIRE_KEY, FIRE_PAD_KEY),
		Step = 0,
		Later = {},
		Rex = Vector3.zero,
		Prompt = nil,
		IsCalled = false,
		IsCast = false,
		IsReadySaid = false,
		IsSkipped = false,
		JumpTo = scene,
		RexFrame = nil,
		Wreck = nil,
		NotYetAt = -math.huge,
		ShootAt = 0,
		Strikes = 0,
		StruckAt = -math.huge,
		Shoot = nil,
		StruckIndex = nil,
		Hit = nil,
		HandsAt = 0,
		IsCalledAgain = false,
		Shard = nil,
		ShardFrom = Vector3.zero,
		ShardSince = 0,
		ShardHand = nil,
		ShardCaughtAt = nil,
		ShardTrailAt = 0,
		StandUntil = nil,
		StandShown = -1,
		RexStepAt = nil,
		Pod = nil,
		PodFrame = nil,
		PodMark = nil,
		PodUntil = nil,
		PodShown = -1,
		PodDome = nil,
		Unrest = nil,
		CloseResults = nil,
		Ray = nil,
		RayLands = function() end,
		Scan = nil,
		BuyPrompt = nil,
		IsBuyWanted = false,
		BuyFromAt = 0,
		IsHelped = false,
		IsBuySaid = false,
		BuyShownAt = nil,
		BuyAskedAt = -math.huge,
		IsGrown = false,
		IsBravoGrown = false,
		UnshotFor = nil,
		UnshotSince = 0,
		IsHinted = false,
	}
	local run = story :: TStory
	local field = run.Field
	if field then
		-- Under the sand until the intro's meteor (Field.Grow), and its dig played where Bravo stand.
		Field.Bury(field)
		local stands = Field.Stands(field)
		local bravo = Vector3.zero
		for i = 1, 4 do
			bravo += specs[i].At / 4
		end
		StationController.SetDig({ Stands = stands, Bravo = bravo, Hand = TutorialCore.DigHand(specs) })
		-- Started past the intro (`tutorial scene`): the crystals stand from the first frame, and past the scan Bravo's
		-- four are lit in theirs.
		if scene >= SCENES.SCAN then
			run.IsGrown, run.IsBravoGrown = true, true
			Field.Grow(field, nil, false)
			Field.Grow(field, nil, true)
			if scene >= SCENES.CHARGE then Field.Reveal(field, bravo) end
		end
	else
		StationController.SetDig(nil)
	end
	-- What its scenes draw, fetched now (the satellite came in late, at the moment it was needed).
	warmAssets.Place("Tutorial")
	warmAssets.Set("TutorialWreck", Wreck.Drawn(), {}, {})
	-- He comes as the stand ends, no next boss of the run's.
	BossIntroController.ReadyCard(EEnemiesIds.TRex)
	-- Squad Bravo's bodies, for the intro's dig and their crystals (their avatar is fetched).
	bravoSquad.Warm()
	-- And their fingers, in hand from the first frame.
	fingerHands.Warm()
	-- Each button out of sight until it is taught (Ballarc's way), the paid ones for the whole story.
	hudLocks.LockAll()
	StationController.Jump(if scene > 0 then scene else nil)
	-- Started past the waves: the buttons they taught are out already.
	if scene >= SCENES.SCAN then
		local now = UiClock.Now()
		hudLocks.Open("Weapon", now)
		hudLocks.Open("Ability1", now)
		hudLocks.Open("Ability2", now)
	end
	AbilityController.Gate = gate
	WeaponController.OnWall = onWall
	storyRun.IsOn(true)
	-- The T-Rex lies in his heap until the dig's rise, and is up from there on: it stays gone for the rest of the story,
	-- wherever he is.
	fossilHeap.Hold(true)
	if scene >= SCENES.SCAN then fossilHeap.Gone() end
	if TutorialCore.COUNTS_WAVES and scene >= SCENES.SCAN then
		storyRun.SetWave(if scene >= SCENES.CHARGE then TutorialCore.WAVES else TutorialCore.STAND_WAVE - 1)
	end
	-- Now, before the intro's station (sent next) lays its own light over it, so the landing comes down at dusk.
	isDuskWanted = true
	stepDusk()
end)

-- The field grown out of the sand: on the dig's beat, or at once whatever was left under it.
local function grow(run: TStory, from: Vector3?, isBravo: boolean)
	local field = run.Field
	if not field or (if isBravo then run.IsBravoGrown else run.IsGrown) then return end
	if isBravo then
		run.IsBravoGrown = true
	else
		run.IsGrown = true
	end
	Field.Grow(field, from, isBravo)
end

-- `detail`: a Grow's whether it is Bravo's four, a Raise's reach (StationController.OnDigBeat).
StationController.OnDigBeat:Connect(function(name: string, from: Vector3?, detail: any, seconds: number?)
	local run = story
	if not run then return end
	if name == "Grow" then
		grow(run, from, detail == true)
	elseif name == "Raise" and run.Field and from and seconds then
		Field.Raise(run.Field, from, detail, seconds)
	end
end)

-- One of the dig's dead woken by its crystal: its shard flies now, and the body climbs out as it lands (the server
-- raises it then).
ServerNetworkCutscenes.TutorialShard.On(function(from: Vector3, at: Vector3, seconds: number)
	local run = story
	if not run or not run.Field or run.IsSkipped then return end
	Field.Shard(run.Field, from, at, seconds)
end)

ServerNetworkCutscenes.TutorialStep.On(function(number: number, at: Vector3, to: Vector3)
	local run = story
	if not run then return end
	-- Told before the server heard of the skip.
	if run.IsSkipped and number ~= ESteps.Escape then return end
	-- The intro cut short (or never played): no crystal is left under the sand, and the T-Rex is out of his heap.
	grow(run, nil, false)
	grow(run, nil, true)
	fossilHeap.Gone()
	-- A crystal's pour (a wave's, the stand's) and the scan (the second wave's) are told inside a step, never one of
	-- their own.
	if not INSIDE[number] then
		run.Step = number
		run.IsHelped = false
		if not WAVES[number] then EnemiesController.MarkLast(false) end
	end
	if number == ESteps.Help then run.IsHelped = true end
	-- The story has gone on without this client's intro (it was away a while): what is left of it is not waited for.
	if number == ESteps.Wave and StationController.IsPlaying() then StationController.CutIntro() end
	if number == ESteps.Scan then
		onScan(run, at, to)
	elseif number == ESteps.Shoot then
		onShoot(run)
	elseif number == ESteps.Stand then
		onStand(run, at)
	elseif number == ESteps.Pour then
		onPour(run, at, to.X)
	elseif number == ESteps.Charge then
		onCharge(run, at)
	elseif number == ESteps.Cannon then
		onCannon(run, at)
	elseif number == ESteps.Down then
		onDown(run, at)
	elseif number == ESteps.Shard then
		onShard(run)
	elseif number == ESteps.OnePod then
		onOnePod(run, at, to)
	elseif number == ESteps.PodAim or number == ESteps.PodLock then
		onPodAim(run, at, to, number == ESteps.PodLock)
	elseif number == ESteps.Escape then
		onEscape(run, at, to)
	elseif number == ESteps.Help then
		onHelp(run, at)
	elseif number == ESteps.Cleared then
		onCleared(run, at)
	elseif number == ESteps.Wave then
		onWave(run)
	elseif number == ESteps.Upgrade then
		onUpgrade(run)
	elseif number == ESteps.More then
		onMore(run)
	elseif number == ESteps.Third then
		onThird(run)
	end
end)

-- The beam's kill: the wreck falls in his place.
EnemiesController.OnEnemyKilled:Connect(function(instanceId: number)
	local wreck = if story then story.Wreck else nil
	if wreck then Wreck.Down(wreck, instanceId) end
end)

ServerNetworkCutscenes.TutorialCount.On(function(dead: number, total: number)
	local run = story
	if not run or not WAVES[run.Step] then return end
	if dead >= total then
		-- The house's answer to a clear field (the green edge, its cue), the goal stamped done over it, the view drawn out
		-- through the server's slow beat on the last of them.
		-- A wave GOOBER ended is only over.
		if not run.IsHelped then
			MatchController.GreetClear()
			TweensController.PunchFov(Tune.CLEARED_FOV, Tune.CLEARED)
		end
		run.Goal.Done(Translate.Mark("WAVE CLEARED"), Tune.CLEARED, not run.IsHelped)
		run.Goal.Set(nil)
	elseif dead > 0 then
		run.Goal.Set(Translate.F("CLEAR THE WAVE {dead}/{total}", { dead = dead, total = total }), true)
		run.Goal.Fill(dead, total)
		uiSounds.Count(dead - 1, total)
	end
	-- Its last few outlined as a round's are, with no ENEMIES LEFT words (MatchController.Remaining stays 0: the rounds
	-- count none of it).
	EnemiesController.MarkLast(dead < total and total - dead <= TutorialCore.LAST_MARKED)
end)

TutorialController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("TutorialController", step))
end

-- A run starts (the tutorial's own sends its field after this): whatever was left of a story goes.
MatchController.OnMatchStarted:Connect(stop)

return Ignis.Register(TutorialController)
