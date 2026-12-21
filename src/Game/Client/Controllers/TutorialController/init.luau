-- The tutorial's story after the landing on this client (PlanTutorial.md section 3): what the server tells it, step by
-- step (TutorialService, TutorialCore.ESteps), drawn and said. The crystal field (Field) stood over the dig from the
-- start, struck by shots and never broken; GOOBER's lines (DialogueController, under its name, never a narrator); the
-- goal under the top bar (Screens.Goal); the scan's ray from the sky and its wave, in play (Ray, Scan); the stand's
-- crystals shining one after another and pouring the dead, and the T-Rex's steps nearing as it ends; the commander's
-- moment (StationController.Moment: the Cannon from the T-Rex's charge, waiting on its prompt and its ladder for the
-- press); the green shard thrown out of his armor straight into the commander's hand; the one pod falling and its
-- EXTRACT; the escape (StationController.Escape) and the results (Screens.Results). The commander's ultimate is held
-- back until its moment: a press before it is answered by GOOBER.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local DialogueController = require(script.Parent.DialogueController)
local EdgeMarkController = require(script.Parent.EdgeMarkController)
local EnemiesController = require(script.Parent.EnemiesController)
local MatchController = require(script.Parent.MatchController)
local StationController = require(script.Parent.StationController)
local Dusk = require(script.Dusk)
local Field = require(script.Field)
local Ray = require(script.Ray)
local Remains = require(script.Remains)
local Scan = require(script.Scan)
local Screens = require(script.Screens)
local dropPodShow = require(script.Parent.Parent.Utils.dropPodShow)
local fossilHeap = require(script.Parent.Parent.Utils.fossilHeap)
local greenShard = require(script.Parent.Parent.Utils.greenShard)
local meteorFx = require(script.Parent.Parent.Utils.meteorFx)
local siegeFx = require(script.Parent.Parent.Utils.siegeFx)
local bravoSquad = require(script.Parent.Parent.Utils.bravoSquad)
local storyRun = require(script.Parent.Parent.Utils.storyRun)
local tutorialPrompt = require(script.Parent.Parent.Utils.tutorialPrompt)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local hudLocks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local domeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.domeFx)
local upgradePodFx = require(script.Parent.Parent.Utils.upgradePodFx)
-- Through PlayerScripts, the copies that run.
local AbilityController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.uiSounds)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local ServerNetworkCutscenes = Network.Server.Cutscenes
local ClientNetworkCutscenes = Network.Client.Cutscenes
local ESteps = TutorialCore.ESteps
local SCENES = TutorialCore.SCENES
local EBeats = TutorialCore.EBeats
local LocalPlayer = Players.LocalPlayer

local TutorialController = {}

local Tune = table.freeze({
	-- The lines' bottom bar in a scene (its letterbox's share); out of one the line stands over the HUD's Gold counter.
	SCENE_BAR = 0.1,
	-- The scan, played in the player's own view (the user's, 2026-12-20: no scene): a ray from the sky lands as the
	-- server throws the dead round it (TutorialCore.SCAN_LANDS) and its wave runs out from it (Field lights each crystal
	-- as the wave reaches it); GOOBER's word on Bravo SCAN_LINE after it lands. Its landing shakes every view within
	-- SHAKE_REACH, hardest within SHAKE_NEAR. The wave runs out this far (past the field and up the canyon's walls)
	-- over this long, at one speed.
	SCAN_LINE = 2.4,
	SCAN_REACH = 260,
	SCAN_SECONDS = 2.6,
	SCAN_SHAKE = 4.5,
	SCAN_SHAKE_SECONDS = 0.6,
	SCAN_SHAKE_ROUGHNESS = 0.35,
	SHAKE_NEAR = 25,
	SHAKE_REACH = 220,
	-- The Cannon's prompt's ladder (real seconds up): bigger, any shoulder, called for them.
	LADDER = table.freeze({ 4, 8, 12 }),
	-- A press of the ultimate before its moment is answered, at most this often.
	NOT_YET_EVERY = 3,
	-- The shard: how high its arc goes, how fast it spins, its size in the air and in the hand, how often it leaves a
	-- glint behind it, and how long it is held up once caught with no scene to hold it in.
	SHARD_ARC = 7,
	SHARD_SPIN = 9,
	SHARD_SIZE = 1.4,
	SHARD_HELD = 0.75,
	SHARD_TRAIL = 0.035,
	SHARD_SHOWN = 0.9,
	-- The one pod: its dome goes up this long after it lands (on its slam), it opens this long after, and the run to
	-- it starts this long after (its blast and dome seen first).
	DOME_AFTER = 0.08,
	-- The beam's blast as he falls: a wave this far out over this long, at one speed.
	BLAST_REACH = 110,
	BLAST_SECONDS = 0.9,
	RUN_AFTER = 0.45,
	POD_OPENS = 0.15,
	-- With no T-Rex killed (a jump to the escape), his remains are laid this far out before its door: as far off it as
	-- the server keeps a pod off them where he really fell (TutorialCore.REMAINS_CLEAR), and a little more.
	REMAINS_OUT = TutorialCore.REMAINS_CLEAR + 4,
	-- Reyes's knocks from inside the crystal, as the commander reaches it.
	KNOCKS = table.freeze({ 0.8, 1.25, 1.7 }),
	-- The Double Barrel's card grows louder after this long unbought (the server buys it for them at its BUY_MOST).
	BUY_LOUDER = 6,
	-- The card is lit this long after it comes in (Upgrades' Arrive spring settling), never before it is seen.
	BUY_ARRIVE = 0.45,
	-- The Decoy's pop out of the pod's door: the rings it throws over the dig and their colour (its card's pink).
	CLEAR_REACH = 80,
	CLEAR_SECONDS = 0.9,
	DECOY_PINK = Color3.fromRGB(255, 120, 196),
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

local SHOULDERS = table.freeze({
	[Enum.KeyCode.ButtonL1] = true,
	[Enum.KeyCode.ButtonR1] = true,
	[Enum.KeyCode.ButtonL2] = true,
	[Enum.KeyCode.ButtonR2] = true,
})

local Marks = table.freeze({ Bravo = "TutorialBravo", Pod = "TutorialPod" })
-- The one pod's dome in the domes the client keeps (the escape's own key: it takes the dome over).
local DOME_KEY = "TutorialPodDome"

type TLater = { At: number, Run: () -> () }

-- The story as this client has it: nil while no tutorial runs.
type TStory = {
	Field: Field.TField?,
	Goal: Screens.TGoal,
	Step: number,
	Later: { TLater },
	Bravo: Vector3,
	Reyes: Vector3,
	Rex: Vector3,
	-- The Cannon's prompt under the charge, since when (os.clock()), and whether it is called.
	Prompt: tutorialPrompt.TPrompt?,
	-- The weapon card lit for the Double Barrel (or wanted lit while the HUD is not drawing it yet), and since when.
	-- Shown (BuyShownAt, os.clock()) only once no scene is up and the HUD is drawn.
	BuyPrompt: tutorialPrompt.TPrompt?,
	IsBuyWanted: boolean,
	-- Whether GOOBER's line over the Double Barrel is meant up (until it is bought).
	IsBuySaid: boolean,
	BuyShownAt: number?,
	BuySince: number,
	PromptSince: number,
	IsCalled: boolean,
	-- Whether the call has gone to the server (on the thumb on the button in the Cannon's scene: its cast is heard
	-- there, never before), and whether GOOBER's line over the prompt is still up.
	IsCast: boolean,
	IsReadySaid: boolean,
	-- `tutorial scene <n>`'s scene the story started at (0 from the start): at the Cannon's, it is called as its prompt
	-- comes up.
	JumpTo: number,
	-- The T-Rex's body frame while he is up under the charge: his remains are laid on it where he falls (Remains).
	RexFrame: CFrame?,
	NotYetAt: number,
	-- Whether a shot into Bravo's crystals has been answered.
	IsGunsSaid: boolean,
	IsAliveSaid: boolean,
	-- The shard: its model, where its flight began and when (os.clock()), the hand it flies to while the Cannon's scene
	-- is up (nil answered once it is not: the body's own), when it was caught, and when its trail last glinted.
	Shard: Model?,
	ShardFrom: Vector3,
	ShardSince: number,
	ShardHand: (() -> Vector3?)?,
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
	PodUntil: number?,
	PodShown: number,
	-- Its dome, up from its landing until the escape takes it over.
	PodDome: domeFx.TDome?,
	CloseResults: (() -> ())?,
	-- The scan's ray from the sky until it is gone, and its wave while it runs out.
	Ray: Ray.TRay?,
	Scan: Scan.TScan?,
	-- Whether the field's crystals and Bravo's four have grown out of the sand (the intro's dig grows them).
	IsGrown: boolean,
	IsBravoGrown: boolean,
}

local story: TStory? = nil
local selfRoot: BasePart? = nil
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
		return Tune.SCENE_BAR
	end, not isScene)
	DialogueController.Goober(text, mood, hold)
	uiSounds.Play("Radio")
end

-- `run` in `seconds` of game time (the server's beats are on it too).
local function later(run: TStory, seconds: number, fn: () -> ())
	table.insert(run.Later, { At = TimeCore.GameClock + seconds, Run = fn })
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
	ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Cannon)
end

-- The Cannon called under the charge (the press, a shoulder on a pad, or the ladder's top): the scene goes on to the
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
	if not StationController.PressMoment() then castCannon(run) end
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

-- A button the HUD is drawing now, by its root's name and its own (the weapon card, the ULT card): what the spotlight
-- lights, so it is taught where it always is.
local function hudButton(rootName: string, name: string): GuiObject?
	local gui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local root = if gui then gui:FindFirstChild(rootName) else nil
	if not root then return nil end
	for _, item in root:GetDescendants() do
		if item:IsA("GuiButton") and item.Name == name then return item end
	end
	return nil
end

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

-- The weapon card comes in where it always is once the HUD can be seen: first for the Double Barrel, the one buy taught
-- (the commander lands armed: the user's, 2026-12-20).
local function showBuy(run: TStory)
	if run.BuyShownAt or not isHudUp() then return end
	run.BuyShownAt = os.clock()
	hudLocks.Open("Weapon", UiClock.Now())
end

-- Lights the weapon card once it has come in.
local function lightBuy(run: TStory)
	local shownAt = run.BuyShownAt
	if run.BuyPrompt or not run.IsBuyWanted or not shownAt or os.clock() - shownAt < Tune.BUY_ARRIVE then return end
	local target = hudButton("Hud", "Weapon")
	if not target or target.AbsoluteSize.X <= 0 then return end
	run.BuySince = os.clock()
	local prompt = tutorialPrompt.Show({
		Target = target,
		Accent = Tune.BUY_GREEN,
		Word = Translate.Mark("BUY THE DOUBLE BARREL"),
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

-- Out of the pod, the gun they landed with in hand: a few of the dead come at them (TutorialCount counts them on the
-- goal), and the Foam Cannon is theirs, in its slot under the Decoy's (untaught: it is pressed to be found out).
local function onWave(run: TStory)
	hudLocks.Open("Ability2", UiClock.Now())
	uiSounds.Unlock()
	run.Goal.Set(Translate.F("CLEAR THE WAVE {dead}/{total}", { dead = 0, total = TutorialCore.WAVE }))
	say(Translate.Mark("Here they come. <font color='#FFC13B'>Clear them out.</font>"), 2, "Alarmed")
end

-- GOOBER's line over the Double Barrel, up until it is bought (as the Decoy's is until its throw): clearBuy takes it
-- down.
local function sayBuy(run: TStory)
	run.IsBuySaid = true
	say(Translate.Mark("That's enough Gold for the <font color='#FFC13B'>Double Barrel.</font>"), math.huge, "Glad")
end

-- The few down: their Gold buys the Double Barrel from the weapon card, coming in and lit once the HUD is up (stepBuy).
local function onUpgrade(run: TStory)
	run.Goal.Set(Translate.Mark("BUY THE DOUBLE BARREL"))
	sayBuy(run)
	run.IsBuyWanted = true
end

-- The Double Barrel bought: more of them, to try it on.
local function onMore(run: TStory)
	clearBuy(run)
	run.Goal.Set(Translate.F("CLEAR THE WAVE {dead}/{total}", { dead = 0, total = TutorialCore.MORE }))
	say(Translate.Mark("More of them. <font color='#FFC13B'>Try it out.</font>"), 1.8, "Determined")
end

-- The scan's ray has landed at `at` (its burst is the ray's): the wave thrown out over the field from it, lighting
-- each crystal as it reaches it, the view shaken by how near it is, its boom.
local function pulse(run: TStory, at: Vector3)
	if run.Scan then Scan.Destroy(run.Scan) end
	run.Scan = Scan.New(at, Tune.SCAN_REACH, Tune.SCAN_SECONDS, TutorialCore.VIOLET)
	local field = run.Field
	if field then Field.Scan(field, at, Tune.SCAN_REACH, Tune.SCAN_SECONDS) end
	local away = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - math.clamp((away - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
	if share > 0 then
		CameraController.Shake(Tune.SCAN_SHAKE * share, Tune.SCAN_SHAKE_ROUGHNESS, Tune.SCAN_SHAKE_SECONDS)
	end
	-- The Crystal Siege's landing from orbit and its wave stand in until the scan's own sounds are made (Sounds.md 8).
	SoundsCore.PlayWorldNamed("Events", "SiegeLand", at)
	SoundsCore.PlayFlatNamed("Events", "SiegeWave")
end

-- The scan (the user's, 2026-12-20: no scene, the player plays on): a ray from the sky onto `at`, landing as the
-- server throws the dead round it, its wave out over the field from there; then GOOBER's word on Bravo.
local function onScan(run: TStory, at: Vector3, reyes: Vector3)
	run.Reyes = reyes
	run.Goal.Set(nil)
	say(Translate.Mark("Something's in the crystals. <font color='#FFC13B'>Scanning.</font>"), 1.8, "Scanning")
	if run.Ray then Ray.Destroy(run.Ray) end
	run.Ray = Ray.New(at, TimeCore.GameClock + TutorialCore.SCAN_LANDS)
	-- The Orbital Cannon's mark is the build-up's: something up there has found the spot.
	SoundsCore.PlayWorldNamed("Abilities", "OrbitalMark", at)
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

-- The scan has found them: Reyes knocks from inside his crystal, three times, seen from wherever the commander stands
-- (his outline flares through it; nobody has to walk there: the user's, 2026-12-20).
local function onAlive(run: TStory)
	for _, at in Tune.KNOCKS do
		later(run, at, function()
			local field = run.Field
			if field then Field.Knock(field, 1) end
		end)
	end
	later(run, 2.6, function()
		run.IsAliveSaid = true
		say(
			Translate.Mark("They're <font color='#FFC13B'>alive!</font> Nothing gets through that crystal."),
			2.6,
			"Glad"
		)
	end)
end

-- The dead climb out round the four: the minigun, to hold them off. The ULT card stays out of sight until the T-Rex's
-- charge (the user's, 2026-12-19: no Cannon before its moment), and nothing is said of it (2026-12-20).
local function onStand(run: TStory)
	run.Goal.Set(Translate.Mark("HOLD THEM OFF"))
	local untilAt = TimeCore.GameClock + TutorialCore.STAND
	run.StandUntil = untilAt
	run.StandShown = -1
	run.RexStepAt = untilAt - Tune.REX_STEPS
	later(run, TutorialCore.STAND - Tune.REX_STEPS, function()
		say(Translate.Mark("All this noise... <font color='#FFC13B'>something big</font> heard it."), 2.4, "Worried")
	end)
	say(
		Translate.Mark("They're coming for you! <font color='#FFC13B'>Hold them off</font> while the Cannon charges."),
		2.6,
		"Alarmed"
	)
end

-- A crystal near the commander pours its dead (a wave, the stand): it shines quicker and whiter for POUR_CHARGE (Field.Raise),
-- then lets go with a burst, its shards flying into the sand beside it (TutorialShard) as the dead climb out there.
local function onPour(run: TStory, at: Vector3)
	local field = run.Field
	if not field then return end
	Field.Raise(field, at, 1, TutorialCore.POUR_CHARGE)
	local top = at
	for i in field.Crystals do
		local feetAt, topAt = Field.At(field, i)
		if feetAt and topAt and (feetAt - at).Magnitude < 1 then
			top = topAt
			break
		end
	end
	local middle = (at + top) / 2
	later(run, TutorialCore.POUR_CHARGE, function()
		meteorFx.Burst(at, middle, Tune.POUR_BURST)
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
	run.PromptSince = os.clock()
	local target = if StationController.IsSceneUp() then nil else hudButton("HudUltimate", "Ultimate")
	AbilityController.ChargedAt = os.clock()
	local prompt = tutorialPrompt.Show({
		Target = target,
		Slot = 3,
		Accent = Tune.CANNON_RED,
		Word = Translate.Mark("CALL THE ORBITAL CANNON"),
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
			end
		end,
	})
end

-- The T-Rex charges: the world slows to a crawl, the ULT card is theirs from now on, and the scene waits on its press.
local function onCharge(run: TStory, rex: Vector3)
	run.Rex = rex
	run.Goal.Set(nil)
	run.StandUntil = nil
	run.Goal.Note(nil)
	EdgeMarkController.End(Marks.Bravo, "Done")
	hudLocks.Open("Ultimate", UiClock.Now())
	if not cannonScene(run, rex) then showCannonPrompt(run) end
end

-- Called (by the press, or by the server for them): the scene goes on, or plays from the press if it never could.
local function onCannon(run: TStory, at: Vector3)
	run.IsCalled = true
	-- Cast on the server already: nothing more to send from the thumb.
	run.IsCast = true
	local prompt = run.Prompt
	if prompt then prompt.Done() end
	clearPrompt(run)
	quietReady(run)
	if StationController.PressMoment() then return end
	if cannonScene(run, if run.Rex.Magnitude > 0 then run.Rex else at) then StationController.PressMoment() end
end

-- The shard thrown out of his armor on an arc, spinning, straight to the commander: into the hand the Cannon's scene
-- puts up for it, or to the body with no scene.
local function onDown(run: TStory, from: Vector3)
	local shard = greenShard.New(Tune.SHARD_SIZE)
	local part = shard.PrimaryPart :: BasePart
	part.Anchored = true
	local light = Instance.new("PointLight")
	light.Color = TutorialCore.GREEN
	light.Range = 12
	light.Brightness = 0.35
	light.Shadows = false
	light.Parent = part
	part.CFrame = CFrame.new(from)
	shard.Parent = Workspace
	run.Shard, run.ShardFrom, run.ShardSince = shard, from, os.clock()
	run.ShardCaughtAt, run.ShardTrailAt = nil, 0
	run.ShardHand = StationController.ShardMoment(TutorialCore.SHARD_FLIGHT)
	-- His remains stay where he fell, his heap laid there once his body lies still.
	local fell = run.RexFrame
	later(run, Remains.AFTER, function()
		if fell then Remains.Lay(fell) end
	end)
	-- His armor bursts where the beam found him.
	meteorFx.Burst(from - Vector3.yAxis * 6, from, 8)
	siegeFx.Chips(from, 20, TutorialCore.GREEN)
	SoundsCore.PlayFlatNamed("Bosses.TRex", "ShieldBreak")
	SoundsCore.PlayFlatNamed("Bosses.TRex", "Shatter")
	-- The beam's blast over the whole field, every one of the dead left dropping with him (the server's rexDown).
	siegeFx.Wave(from - Vector3.yAxis * 9, Tune.BLAST_REACH, Tune.BLAST_SECONDS, Tune.CANNON_RED, 4, true)
end

-- In their hand (the server's beat, as its flight ends).
local function onShard(run: TStory)
	uiSounds.Play("GemBurst")
	run.Goal.Set(nil)
	later(run, 0.9, function()
		say(Translate.Mark("It <font color='#FFC13B'>broke!</font> If that breaks, theirs can."), 2.6, "Glad")
	end)
end

-- The escape (StationController.Escape) from the one pod at `at`, its door toward `door`: told by the server as it
-- boards them, and played at once by this client as its run reaches the door (no wait on the server between the last
-- stride and the climb in); the second of the two finds it playing and does nothing.
local function onEscape(run: TStory, at: Vector3, door: Vector3)
	run.PodUntil = nil
	run.Goal.Note(nil)
	run.Goal.Set(nil)
	EdgeMarkController.End(Marks.Pod, "Done")
	if run.Pod then dropPodShow.Destroy(run.Pod) end
	run.Pod = nil
	-- No one pod seen fall (`tutorial scene` at the escape): its door toward the point the server gives.
	local frame = run.PodFrame
		or if door.Magnitude > 0 then CFrame.lookAt(at, Vector3.new(door.X, at.Y, door.Z)) else CFrame.new(at)
	-- No T-Rex killed (`tutorial scene` at the escape): his remains laid where the stand would have left him, out
	-- before the pod's door past where the commander stood, so its last scene has them to look at.
	if not fossilHeap.Laid() then
		local spot = frame * Vector3.new(0, 0, -Tune.REMAINS_OUT)
		fossilHeap.Lay(CFrame.lookAt(spot, Vector3.new(frame.X, spot.Y, frame.Z)))
	end
	local isPlaying = StationController.Escape(frame, function(text: string, hold: number?)
		say(text, hold, "Tender")
	end, function(beat: string)
		if beat == "Dome" then
			ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Dome)
		elseif beat == "Lift" then
			-- Its fire bursts the dome and throws off the crowd clawing at it (the server's shove): a wave out over them.
			ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Lift)
			siegeFx.Wave(frame.Position, 45, 0.5, Color3.fromRGB(255, 196, 120), 3, true)
		elseif beat == "Clear" then
			ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Clear)
		elseif beat == "Results" then
			run.CloseResults = Screens.Results()
		end
	end, run.PodDome)
	-- The pod's dome is the escape's from here (it bursts it on the lift-off).
	if isPlaying then run.PodDome = nil end
end

-- One pod (the user's, 2026-12-20: after the Cannon no fight, the way out): GOOBER calls it as the field lies cleared,
-- the seconds to its landing counted under the goal while the dead only stir out of the crystals far off; its dome goes
-- up the moment it lands (the upgrade pod's own, a little bigger than it was), it opens, and the commander runs to it
-- on their own, no prompt (StationController.Board), into the dome and in at its door, where the escape takes over.
local function onOnePod(run: TStory, at: Vector3, door: Vector3)
	local frame = CFrame.lookAt(at, Vector3.new(door.X, at.Y, door.Z))
	local wait = TutorialCore.ONE_POD_WAIT
	run.PodFrame = frame
	run.PodUntil = TimeCore.GameClock + wait
	run.PodShown = -1
	say(
		Translate.Mark(
			"They can't come with you yet. <font color='#FFC13B'>Your pod</font> is coming down, Commander. Get in!"
		),
		3,
		"Sad"
	)
	run.Goal.Set(Translate.Mark("GET TO THE POD"))
	run.Pod = dropPodShow.New(frame, os.clock() + wait, LocalPlayer.DisplayName)
	domeFx.Warm()
	EdgeMarkController.Add(Marks.Pod, {
		Picture = EIcons.GemChest,
		Accent = Color3.fromRGB(51, 217, 128),
		Where = function(): Vector3?
			return (frame * CFrame.new(0, 7.6, -4.4)).Position
		end,
		ShowFrom = 0,
		Height = 7.6,
	})
	later(run, wait + Tune.DOME_AFTER, function()
		if run.PodDome or not run.Pod then return end
		run.PodDome = domeFx.New({ Key = DOME_KEY, At = frame.Position, Radius = TutorialCore.POD_DOME_RADIUS })
	end)
	later(run, wait + Tune.POD_OPENS, function()
		local pod = run.Pod
		if pod then dropPodShow.Open(pod, os.clock()) end
	end)
	later(run, wait + Tune.RUN_AFTER, function()
		if not run.Pod then return end
		run.PodUntil = nil
		run.Goal.Note(nil)
		run.Goal.Set(nil)
		EdgeMarkController.End(Marks.Pod, "Done")
		StationController.Board(frame, function()
			ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Extract)
			if story == run then onEscape(run, frame.Position, (frame * CFrame.new(0, 0, -10)).Position) end
		end)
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
	local target = held or (if root then root.Position else run.ShardFrom)
	local caughtAt = run.ShardCaughtAt
	if caughtAt then
		-- In the hand while the scene holds it up; with no scene (or once it is over) it goes into them.
		if not held and clock - caughtAt >= Tune.SHARD_SHOWN then
			siegeFx.Glints(part.Position, 12, TutorialCore.GREEN)
			shard:Destroy()
			run.Shard = nil
			return
		end
		part.CFrame = CFrame.new(target + Vector3.yAxis * (if held then 0.5 else 1.5))
			* CFrame.Angles(0, clock * 2.2, 0.3)
		return
	end
	local u = math.clamp((clock - run.ShardSince) / TutorialCore.SHARD_FLIGHT, 0, 1)
	if u < 1 then
		-- Out and up, then in fast: it comes at them.
		local along = u * u * (3 - 2 * u)
		local at = run.ShardFrom:Lerp(target, along) + Vector3.yAxis * (Tune.SHARD_ARC * 4 * u * (1 - u))
		part.CFrame = CFrame.new(at) * CFrame.Angles(clock * Tune.SHARD_SPIN, clock * Tune.SHARD_SPIN * 0.7, 0)
		if clock >= run.ShardTrailAt then
			run.ShardTrailAt = clock + Tune.SHARD_TRAIL
			siegeFx.Glints(at, 2, TutorialCore.GREEN)
		end
		return
	end
	run.ShardCaughtAt = clock
	shard:ScaleTo(Tune.SHARD_HELD / Tune.SHARD_SIZE)
	siegeFx.Glints(target, 26, TutorialCore.GREEN)
	siegeFx.Chips(target, 8, TutorialCore.GREEN)
	meteorFx.Hit(target, target + Vector3.yAxis)
	SoundsCore.PlayFlatNamed("Events", "CrystalHit")
end

-- The stand's countdown under the goal: the seconds until the Cannon is charged, written as they change.
local function between(range: { number }, u: number): number
	return range[1] + (range[2] - range[1]) * u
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
	if not untilAt then return end
	local left = math.max(math.ceil(untilAt - TimeCore.GameClock), 0)
	if left == run.PodShown then return end
	run.PodShown = left
	run.Goal.Note(
		if left > 0
			then Translate.F("POD LANDING  {time}", { time = `0:{string.format("%02d", left)}` })
			else Translate.T("POD DOWN")
	)
end

local function stepStand(run: TStory)
	local untilAt = run.StandUntil
	if not untilAt then return end
	local now = TimeCore.GameClock
	stepRex(run, untilAt, now)
	local left = math.max(math.ceil(untilAt - now), 0)
	if left == run.StandShown then return end
	run.StandShown = left
	run.Goal.Note(if left > 0
		then Translate.F("ORBITAL CANNON CHARGING  {time}", { time = `0:{string.format("%02d", left)}` })
		-- Charged, but its press opens only with the T-Rex's charge (onCharge clears this): until then a press is
		-- GOOBER's "not yet", which a READY here would contradict.
		else Translate.T("THE T-REX IS COMING"))
end

local function stepBuy(run: TStory)
	if not run.IsBuyWanted then return end
	-- Another line said over it (a scene's end letting it fall, GOOBER's "not yet") and gone: it comes back.
	local face = DialogueController.GooberFrame()
	if run.IsBuySaid and not (face and face.Parent) then sayBuy(run) end
	showBuy(run)
	lightBuy(run)
	local prompt = run.BuyPrompt
	if prompt and os.clock() - run.BuySince >= Tune.BUY_LOUDER then prompt.SetLevel(2) end
end

local function stepPrompt(run: TStory)
	local prompt = run.Prompt
	if not prompt or run.IsCalled then return end
	local up = os.clock() - run.PromptSince
	if up >= Tune.LADDER[3] then
		pressCannon(run)
		clearPrompt(run)
	elseif up >= Tune.LADDER[2] then
		prompt.SetLevel(3)
	elseif up >= Tune.LADDER[1] then
		prompt.SetLevel(2)
	end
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
	if field then Field.Step(field, dt) end
	local ray = run.Ray
	if ray then
		local isAlive, isLanded = Ray.Step(ray, TimeCore.GameClock, dt * TimeCore.TimeScale, TimeCore.TimeScale)
		if isLanded then pulse(run, ray.Ground) end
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
	stepShard(run)
	stepStand(run)
	stepPod(run)
	stepPrompt(run)
	stepBuy(run)
	local pod = run.Pod
	if pod then dropPodShow.Step(pod, os.clock(), dt) end
	if run.Shard or pod then
		upgradePodFx.Step(TimeCore.TimeScale)
		meteorFx.Step(TimeCore.TimeScale)
	end
	if run.PodDome then domeFx.Step(TimeCore.TimeScale) end
end

local function stop()
	local run = story
	if not run then return end
	story = nil
	isDuskWanted = false
	fossilHeap.Hold(false)
	Remains.Clear()
	hudLocks.Release()
	clearBuy(run)
	quietReady(run)
	if run.Field then Field.Destroy(run.Field) end
	run.Goal.Destroy()
	clearPrompt(run)
	if run.Shard then run.Shard:Destroy() end
	if run.Pod then dropPodShow.Destroy(run.Pod) end
	if run.PodDome then domeFx.Drop(run.PodDome) end
	if run.CloseResults then run.CloseResults() end
	if run.Ray then Ray.Destroy(run.Ray) end
	if run.Scan then Scan.Destroy(run.Scan) end
	for _, key in Marks do
		EdgeMarkController.End(key, "Gone")
	end
	if AbilityController.Gate == gate then AbilityController.Gate = nil end
	WeaponController.OnWall = nil
	storyRun.IsOn(false)
	EnemiesController.MarkLast(false)
end

-- A shot drawn landing on one of the field's crystals: it sparks and jolts. Bravo's, once they are known: GOOBER.
local function onWall(part: BasePart, at: Vector3, from: Vector3)
	local run = story
	local field = if run then run.Field else nil
	if not run or not field then return end
	local isBravo = Field.Strike(field, part, at, from)
	if isBravo and run.IsAliveSaid and not run.IsGunsSaid then
		run.IsGunsSaid = true
		say(Translate.Mark("Guns won't <font color='#FFC13B'>touch</font> it."), 1.6, "Worried")
	end
end

-- ============================== Wiring

TutorialController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfRoot = character.HumanoidRootPart
end :: TCharacterEvents.OnCharacterAdded

TutorialController.OnSelfCharacterRemoving = function()
	selfRoot = nil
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
		Goal = Screens.Goal(),
		Step = 0,
		Later = {},
		Bravo = Vector3.zero,
		Reyes = Vector3.zero,
		Rex = Vector3.zero,
		Prompt = nil,
		PromptSince = 0,
		IsCalled = false,
		IsCast = false,
		IsReadySaid = false,
		JumpTo = scene,
		RexFrame = nil,
		NotYetAt = -math.huge,
		IsGunsSaid = false,
		IsAliveSaid = false,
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
		PodUntil = nil,
		PodShown = -1,
		PodDome = nil,
		CloseResults = nil,
		Ray = nil,
		Scan = nil,
		BuyPrompt = nil,
		IsBuyWanted = false,
		IsBuySaid = false,
		BuyShownAt = nil,
		BuySince = 0,
		IsGrown = false,
		IsBravoGrown = false,
	}
	local run = story :: TStory
	local field = run.Field
	if field then
		-- Under the sand until the intro's meteor (Field.Grow), and its dig played where Bravo stand.
		Field.Bury(field)
		local stands = Field.Stands(field)
		local bravo, mira = Vector3.zero, specs[3].At
		for i = 1, 4 do
			bravo += specs[i].At / 4
		end
		StationController.SetDig({ Stands = stands, Bravo = bravo, Hand = TutorialCore.DigHand(bravo, mira, specs) })
		-- As the scan will say (Reyes is the first of the four): a story started past it has them all the same.
		run.Bravo, run.Reyes = bravo, specs[1].At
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
	-- Squad Bravo's bodies, for the intro's dig and their crystals (their avatar is fetched).
	bravoSquad.Warm()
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
	-- The T-Rex is up from the dig's rise on (it hides the heap): it stays gone for the whole story, wherever he is.
	fossilHeap.Hold(true)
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
	if not run or not run.Field then return end
	Field.Shard(run.Field, from, at, seconds)
end)

ServerNetworkCutscenes.TutorialStep.On(function(number: number, at: Vector3, to: Vector3)
	local run = story
	if not run then return end
	-- The intro cut short (or never played): no crystal is left under the sand, and the T-Rex is out of his heap.
	grow(run, nil, false)
	grow(run, nil, true)
	fossilHeap.Gone()
	-- A crystal's pour is told inside a step (a wave's, the stand's), never one of its own.
	if number ~= ESteps.Pour then
		run.Step = number
		if number ~= ESteps.Wave and number ~= ESteps.More then EnemiesController.MarkLast(false) end
	end
	if number == ESteps.Scan then
		onScan(run, at, to)
	elseif number == ESteps.Alive then
		onAlive(run)
	elseif number == ESteps.Stand then
		onStand(run)
	elseif number == ESteps.Pour then
		onPour(run, at)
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
	elseif number == ESteps.Escape then
		onEscape(run, at, to)
	elseif number == ESteps.Cleared then
		onCleared(run, at)
	elseif number == ESteps.Wave then
		onWave(run)
	elseif number == ESteps.Upgrade then
		onUpgrade(run)
	elseif number == ESteps.More then
		onMore(run)
	end
end)

ServerNetworkCutscenes.TutorialCount.On(function(dead: number, total: number)
	local run = story
	if not run or (run.Step ~= ESteps.Wave and run.Step ~= ESteps.More) then return end
	run.Goal.Set(
		if dead >= total
			then Translate.Mark("WAVE CLEARED")
			else Translate.F("CLEAR THE WAVE {dead}/{total}", { dead = dead, total = total })
	)
	-- Its last few outlined as a round's are, with no ENEMIES LEFT words (MatchController.Remaining stays 0: the rounds
	-- count none of it).
	EnemiesController.MarkLast(dead < total and total - dead <= TutorialCore.LAST_MARKED)
end)

TutorialController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("TutorialController", step))
	-- The Cannon's prompt's second rung: any shoulder or trigger on a pad calls it.
	UserInputService.InputBegan:Connect(function(input: InputObject)
		local run = story
		if not run or not run.Prompt or run.IsCalled or not SHOULDERS[input.KeyCode] then return end
		if os.clock() - run.PromptSince < Tune.LADDER[2] then return end
		pressCannon(run)
	end)
end

-- A run starts (the tutorial's own sends its field after this): whatever was left of a story goes.
MatchController.OnMatchStarted:Connect(stop)

return Ignis.Register(TutorialController)
