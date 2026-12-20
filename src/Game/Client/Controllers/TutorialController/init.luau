-- The tutorial's story after the landing on this client (PlanTutorial.md section 3): what the server tells it, step by
-- step (TutorialService, TutorialCore.ESteps), drawn and said. The crystal field (Field) stood over the dig from the
-- start, struck by shots and never broken; ECHO's lines (DialogueController, under its name, never a narrator); the goal
-- under the top bar (Screens.Goal); the commander's moments (StationController.Moment: the scan, the one pod, and the
-- Cannon from the T-Rex's charge, waiting on its prompt and its ladder for the press); the green shard
-- thrown out of his armor straight into the commander's hand; the one pod falling and its EXTRACT; the escape
-- (StationController.Escape) and the results (Screens.Results). The commander's ultimate is held back until its
-- moment: a press before it is answered by ECHO.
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
local MatchController = require(script.Parent.MatchController)
local StationController = require(script.Parent.StationController)
local Dusk = require(script.Dusk)
local Field = require(script.Field)
local Scan = require(script.Scan)
local Screens = require(script.Screens)
local dropPodShow = require(script.Parent.Parent.Utils.dropPodShow)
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
local upgradePodFx = require(script.Parent.Parent.Utils.upgradePodFx)
-- Through PlayerScripts, the copies that run.
local AbilityController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController)
local PromptController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PromptController)
local EchoFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.EchoFace)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.uiSounds)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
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
	-- The scan: the commander's moment starts so that its wave rings out on the server's throw (its SCAN_WAVE); the
	-- wave runs out this far (past the field and up the canyon's walls) over this long, at one speed.
	SCAN_MOMENT = 3.6,
	SCAN_REACH = 260,
	SCAN_SECONDS = 2.6,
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
	-- The one pod: ECHO's line before it falls (TutorialService's ONE_POD_LINES).
	ONE_POD_LINES = 3.5,
	-- Reyes's knocks from inside the crystal, as the commander reaches it.
	KNOCKS = table.freeze({ 0.8, 1.25, 1.7 }),
	-- The first weapon's card grows louder after this long unbought (the server buys it for them at its BUY_MOST).
	BUY_LOUDER = 6,
	-- The card is lit this long after it comes in (Upgrades' Arrive spring settling), never before it is seen.
	BUY_ARRIVE = 0.45,
	-- The Decoy's pop out of the pod's door: the rings it throws over the dig and their colour (its card's pink).
	CLEAR_REACH = 80,
	CLEAR_SECONDS = 0.9,
	DECOY_PINK = Color3.fromRGB(255, 120, 196),
	BUY_GREEN = Color3.fromRGB(96, 226, 120),
	CANNON_RED = Color3.fromRGB(255, 70, 70),
})

local SHOULDERS = table.freeze({
	[Enum.KeyCode.ButtonL1] = true,
	[Enum.KeyCode.ButtonR1] = true,
	[Enum.KeyCode.ButtonL2] = true,
	[Enum.KeyCode.ButtonR2] = true,
})

local Marks = table.freeze({ Bravo = "TutorialBravo", Pod = "TutorialPod" })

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
	-- The first weapon's card lit (or wanted lit while the HUD is not drawing it yet), and since when (os.clock()).
	-- Shown (BuyShownAt, os.clock()) only once the landing's scene has handed back and the HUD is up again.
	BuyPrompt: tutorialPrompt.TPrompt?,
	IsBuyWanted: boolean,
	BuyShownAt: number?,
	BuySince: number,
	PromptSince: number,
	IsCalled: boolean,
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
	-- The one pod: its show, its frame and its prompt's anchor.
	Pod: dropPodShow.TPod?,
	PodFrame: CFrame?,
	PodAnchor: Part?,
	CloseResults: (() -> ())?,
	-- The scan's wave while it runs out.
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

local function feet(): Vector3?
	local root = selfRoot
	return if root then root.Position - Vector3.yAxis * PodCore.ROOT_HEIGHT else nil
end

-- ECHO says `text` (rich text: a word lit in <font color='#FFC13B'>, source words written Translate.Mark: the line
-- translates them whole) with its face in `mood` (it feels, the commander acts), held `hold` seconds once typed.
local function say(text: string, hold: number?, mood: EchoFace.TMood?)
	-- In a scene the line sits in its letterbox; out of one, lifted bare over the HUD.
	local isScene = StationController.IsSceneUp()
	DialogueController.Begin(function(): number
		return Tune.SCENE_BAR
	end, not isScene)
	DialogueController.Echo(text, mood, hold)
	uiSounds.Play("Radio")
end

-- `run` in `seconds` of game time (the server's beats are on it too).
local function later(run: TStory, seconds: number, fn: () -> ())
	table.insert(run.Later, { At = TimeCore.GameClock + seconds, Run = fn })
end

local function ultimateSlot(): number
	return AbilitiesCore.UltimateSlot(AbilityController.Class)
end

-- The Cannon called under the charge (the press, a shoulder on a pad, or the ladder's top): the scene goes on to the
-- hands and the server casts it (TutorialService's Cannon beat), once.
local function pressCannon(run: TStory)
	if run.IsCalled then return end
	run.IsCalled = true
	local prompt = run.Prompt
	if prompt then prompt.Done() end
	StationController.PressMoment()
	ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Cannon)
end

-- The commander's ultimate is the story's: under the charge the press is the scene's (the server casts it); before,
-- ECHO says not yet.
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

-- The commander's moment, or what it would have set off if it cannot play (another scene has the camera).
local function moment(kind: any, target: Vector3, size: number?, onBeat: (string) -> (), fallback: { string })
	local isPlayed = StationController.Moment(kind, { Target = target, Size = size, OnBeat = onBeat })
	if isPlayed then return end
	for _, beat in fallback do
		onBeat(beat)
	end
end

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

-- The weapon card comes in where it always is, with the goal and ECHO's line, once the HUD can be seen.
local function showBuy(run: TStory)
	if run.BuyShownAt or not isHudUp() then return end
	run.BuyShownAt = os.clock()
	hudLocks.Open("Weapon", UiClock.Now())
	run.Goal.Set(Translate.Mark("BUY A WEAPON"))
	say(
		Translate.Mark("You came down with nothing, Commander. <font color='#FFC13B'>Buy a gun.</font>"),
		2.4,
		"Determined"
	)
end

-- Lights the weapon card once it has come in.
local function lightBuy(run: TStory)
	local shownAt = run.BuyShownAt
	if run.BuyPrompt or not run.IsBuyWanted or not shownAt or os.clock() - shownAt < Tune.BUY_ARRIVE then return end
	local target = hudButton("Hud", "Weapon")
	if not target or target.AbsoluteSize.X <= 0 then return end
	run.BuySince = os.clock()
	local word = if run.Step == ESteps.Upgrade
		then Translate.Mark("BUY THE DOUBLE BARREL")
		else Translate.Mark("BUY YOUR FIRST WEAPON")
	local prompt = tutorialPrompt.Show({ Target = target, Accent = Tune.BUY_GREEN, Word = word })
	prompt.SetLineFrom(DialogueController.EchoFrame())
	run.BuyPrompt = prompt
end

-- Out of the pod: the first weapon (the user's, 2026-12-18: SAMM's first prompt), its card shown in its place and lit
-- once the HUD is back (stepBuy).
local function onBuy(run: TStory)
	run.IsBuyWanted = true
	showBuy(run)
end

local function clearBuy(run: TStory)
	run.IsBuyWanted = false
	local prompt = run.BuyPrompt
	run.BuyPrompt = nil
	if not prompt then return end
	prompt.Done()
	task.delay(0.4, prompt.Destroy)
end

-- Bought: a few of the dead come at them (TutorialCount counts them on the goal), and the Foam Cannon is theirs, in its
-- slot under the Decoy's (untaught: it is pressed to be found out). Bought for them before the HUD was back, the card
-- comes in now.
local function onWave(run: TStory)
	if not run.BuyShownAt then
		run.BuyShownAt = os.clock()
		hudLocks.Open("Weapon", UiClock.Now())
	end
	clearBuy(run)
	hudLocks.Open("Ability2", UiClock.Now())
	uiSounds.Unlock()
	run.Goal.Set(Translate.F("CLEAR THE WAVE {dead}/{total}", { dead = 0, total = TutorialCore.WAVE }))
	say(Translate.Mark("Here they come. <font color='#FFC13B'>Clear them out.</font>"), 2, "Alarmed")
end

-- The few down: their Gold buys the Double Barrel from the same card, lit as the first was.
local function onUpgrade(run: TStory)
	run.Goal.Set(Translate.Mark("BUY THE DOUBLE BARREL"))
	say(Translate.Mark("That's enough Gold for the <font color='#FFC13B'>Double Barrel.</font>"), 2.2, "Glad")
	run.IsBuyWanted = true
end

-- The Double Barrel bought: more of them, to try it on.
local function onMore(run: TStory)
	clearBuy(run)
	run.Goal.Set(Translate.F("CLEAR THE WAVE {dead}/{total}", { dead = 0, total = TutorialCore.MORE }))
	say(Translate.Mark("More of them. <font color='#FFC13B'>Try it out.</font>"), 1.8, "Determined")
end

-- The caller rings out: a burst of the crystals' light off it, the wave thrown out over the field, its boom.
local function pulse(run: TStory, at: Vector3)
	if run.Scan then Scan.Destroy(run.Scan) end
	run.Scan = Scan.New(at, Tune.SCAN_REACH, Tune.SCAN_SECONDS, TutorialCore.VIOLET)
	meteorFx.Burst(at, at + Vector3.yAxis * 4, 10)
	-- The Crystal Siege's wave stands in until the scan's own sound is made (Sounds.md 8).
	SoundsCore.PlayFlatNamed("Events", "SiegeWave")
end

local function onScan(run: TStory, bravo: Vector3, reyes: Vector3)
	run.Bravo, run.Reyes = bravo, reyes
	run.Goal.Set(nil)
	say(Translate.Mark("Something's in the crystals. <font color='#FFC13B'>Scanning.</font>"), 1.8, "Scanning")
	later(run, Tune.SCAN_MOMENT - 1.25, function()
		moment("Scan", bravo, nil, function(beat: string)
			local field = run.Field
			local at = feet()
			if beat ~= "Pulse" or not at then return end
			pulse(run, at)
			if field then Field.Scan(field, at, Tune.SCAN_REACH, Tune.SCAN_SECONDS) end
		end, { "Pulse" })
	end)
	later(run, Tune.SCAN_MOMENT + 2.4, function()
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
	run.StandUntil = TimeCore.GameClock + TutorialCore.STAND
	run.StandShown = -1
	say(
		Translate.Mark("They're coming for them! <font color='#FFC13B'>Hold them off</font> while the Cannon charges."),
		2.6,
		"Alarmed"
	)
end

-- The Cannon's prompt: the ULT card where the HUD keeps it, or drawn at its place while a scene has the HUD down.
local function showCannonPrompt(run: TStory)
	if run.Prompt or run.IsCalled then return end
	run.PromptSince = os.clock()
	local target = if StationController.IsSceneUp() then nil else hudButton("HudUltimate", "Ultimate")
	local prompt = tutorialPrompt.Show({
		Target = target,
		Slot = 3,
		Picture = EIcons.AbilityOrbitalCannon,
		Action = EKeybinds.Ultimate,
		Name = "ULT",
		Accent = Tune.CANNON_RED,
		Word = Translate.Mark("CALL THE ORBITAL CANNON"),
	})
	prompt.SetLineFrom(DialogueController.EchoFrame())
	run.Prompt = prompt
end

-- The Cannon's scene: from the T-Rex's charge in slow motion to the beam on him (StationController/Cannon), waiting on
-- the press; with no scene to be had, the prompt on the HUD's card.
local function cannonScene(run: TStory, rex: Vector3): boolean
	return StationController.Moment("Cannon", {
		Target = rex,
		OnBeat = function(beat: string)
			if beat == "Prompt" then showCannonPrompt(run) end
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
	local prompt = run.Prompt
	if prompt then prompt.Done() end
	clearPrompt(run)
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
	-- His armor bursts where the beam found him.
	meteorFx.Burst(from - Vector3.yAxis * 6, from, 8)
	siegeFx.Chips(from, 20, TutorialCore.GREEN)
	SoundsCore.PlayFlatNamed("Bosses.TRex", "ShieldBreak")
	SoundsCore.PlayFlatNamed("Bosses.TRex", "Shatter")
end

-- In their hand (the server's beat, as its flight ends).
local function onShard(run: TStory)
	uiSounds.Play("GemBurst")
	run.Goal.Set(nil)
	later(run, 0.9, function()
		say(Translate.Mark("It <font color='#FFC13B'>broke!</font> If that breaks, theirs can."), 2.6, "Glad")
	end)
end

local function onOnePod(run: TStory, at: Vector3, door: Vector3)
	local frame = CFrame.lookAt(at, Vector3.new(door.X, at.Y, door.Z))
	run.PodFrame = frame
	-- Said while they fight on (the user's, 2026-12-20: no scene, the dead are on them).
	say(Translate.Mark("They can't come with you yet. <font color='#FFC13B'>One pod</font>, coming down."), 2.6, "Sad")
	later(run, Tune.ONE_POD_LINES, function()
		local pod = dropPodShow.New(frame, os.clock() + TutorialCore.POD_FALL, LocalPlayer.DisplayName)
		run.Pod = pod
		run.Goal.Set(Translate.Mark("GET TO THE POD"))
		EdgeMarkController.Add(Marks.Pod, {
			Picture = EIcons.GemChest,
			Accent = Color3.fromRGB(51, 217, 128),
			Where = function(): Vector3?
				return (frame * CFrame.new(0, 7.6, -4.4)).Position
			end,
			ShowFrom = 0,
			Height = 7.6,
		})
	end)
	later(run, Tune.ONE_POD_LINES + TutorialCore.POD_FALL, function()
		local pod = run.Pod
		if pod then dropPodShow.Open(pod, os.clock()) end
		-- EXTRACT at its door: the held prompt every real run's extraction uses.
		local anchor = Instance.new("Part")
		anchor.Name = "TutorialPodPrompt"
		anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
		anchor.Transparency = 1
		anchor.Size = Vector3.one
		anchor.CFrame = frame * CFrame.new(dropPodRig.Points.DoorPrompt)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "TutorialExtract"
		prompt.ActionText = Translate.Mark("EXTRACT")
		prompt.ObjectText = ""
		prompt.HoldDuration = 0.6
		prompt.MaxActivationDistance = TutorialCore.POD_REACH
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.Triggered:Connect(function()
			ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Extract)
		end)
		prompt.Parent = anchor
		anchor.Parent = Workspace
		run.PodAnchor = anchor
	end)
end

local function onEscape(run: TStory, at: Vector3, door: Vector3)
	run.Goal.Set(nil)
	EdgeMarkController.End(Marks.Pod, "Done")
	if run.PodAnchor then run.PodAnchor:Destroy() end
	run.PodAnchor = nil
	if run.Pod then dropPodShow.Destroy(run.Pod) end
	run.Pod = nil
	-- No one pod seen fall (`tutorial scene` at the escape): its door toward the point the server gives.
	local frame = run.PodFrame
		or if door.Magnitude > 0 then CFrame.lookAt(at, Vector3.new(door.X, at.Y, door.Z)) else CFrame.new(at)
	StationController.Escape(frame, run.Reyes, function(text: string, hold: number?)
		say(text, hold, "Tender")
	end, function(beat: string)
		local field = run.Field
		if beat == "Knock" and field then
			Field.Knock(field, 1)
		elseif beat == "Lift" then
			-- Its boosters' blast flattens the ring round it (the server's kills): a wave out over them.
			ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Lift)
			siegeFx.Wave(frame.Position, 45, 0.5, Color3.fromRGB(255, 196, 120), 3, true)
		elseif beat == "Clear" then
			ClientNetworkCutscenes.TutorialBeat.Fire(EBeats.Clear)
		elseif beat == "Results" then
			run.CloseResults = Screens.Results()
		end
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
local function stepStand(run: TStory)
	local untilAt = run.StandUntil
	if not untilAt then return end
	local left = math.max(math.ceil(untilAt - TimeCore.GameClock), 0)
	if left == run.StandShown then return end
	run.StandShown = left
	run.Goal.Note(
		if left > 0
			then Translate.F("ORBITAL CANNON CHARGING  {time}", { time = `0:{string.format("%02d", left)}` })
			else Translate.T("ORBITAL CANNON READY")
	)
end

local function stepBuy(run: TStory)
	if not run.IsBuyWanted then return end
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
	stepShard(run)
	stepStand(run)
	stepPrompt(run)
	stepBuy(run)
	local pod = run.Pod
	if pod then dropPodShow.Step(pod, os.clock(), dt) end
	if run.Shard or pod then
		upgradePodFx.Step(TimeCore.TimeScale)
		meteorFx.Step(TimeCore.TimeScale)
	end
end

local function stop()
	local run = story
	if not run then return end
	story = nil
	isDuskWanted = false
	hudLocks.Release()
	clearBuy(run)
	if run.Field then Field.Destroy(run.Field) end
	run.Goal.Destroy()
	clearPrompt(run)
	if run.Shard then run.Shard:Destroy() end
	if run.Pod then dropPodShow.Destroy(run.Pod) end
	if run.PodAnchor then run.PodAnchor:Destroy() end
	if run.CloseResults then run.CloseResults() end
	if run.Scan then Scan.Destroy(run.Scan) end
	for _, key in Marks do
		EdgeMarkController.End(key, "Gone")
	end
	if AbilityController.Gate == gate then AbilityController.Gate = nil end
	WeaponController.OnWall = nil
	storyRun.IsOn(false)
end

-- A shot drawn landing on one of the field's crystals: it sparks and jolts. Bravo's, once they are known: ECHO.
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
		Pod = nil,
		PodFrame = nil,
		PodAnchor = nil,
		CloseResults = nil,
		Scan = nil,
		BuyPrompt = nil,
		IsBuyWanted = false,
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
	elseif name == "Link" and run.Field and from then
		Field.Link(run.Field, from)
	end
end)

ServerNetworkCutscenes.TutorialStep.On(function(number: number, at: Vector3, to: Vector3)
	local run = story
	if not run then return end
	-- The intro cut short (or never played): no crystal is left under the sand.
	grow(run, nil, false)
	grow(run, nil, true)
	run.Step = number
	if number == ESteps.Scan then
		onScan(run, at, to)
	elseif number == ESteps.Alive then
		onAlive(run)
	elseif number == ESteps.Stand then
		onStand(run)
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
	elseif number == ESteps.Buy then
		onBuy(run)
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
end)

TutorialController.OnStart = function()
	PromptController.Draw("TutorialExtract", EIcons.GemChest)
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
