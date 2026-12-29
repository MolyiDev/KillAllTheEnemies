-- The tutorial's intro on this client alone (PlanTutorial.md section 2): the dig on the map itself (Dig: shots 1 and 2,
-- where the tutorial's own run gives it Bravo's places, SetDig), then the station (Room, Screens,
-- Punch), the space outside its windows (Space) and the place lit as it is (Look), stood far from any map while it plays;
-- its scene (Scene) with the player's own avatar as the commander, then the fall at the planet under the meteors (Fall,
-- Planet, Rain) and the landing on the map (Landing), on one clock, with its captions, name card and title (Overlay) and
-- its sounds (Cues). The tutorial's run plays it as it starts (TutorialService: its body waits off the map, and is told
-- when the pod comes down, hits and opens); the console's `station play` plays it alone, `station look` flies round the
-- station.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local CutsceneController = require(script.Parent.CutsceneController)
local DialogueController = require(script.Parent.DialogueController)
local MatchController = require(script.Parent.MatchController)
local PodController = require(script.Parent.PodController)
local Clips = require(script.Clips)
local Commander = require(script.Commander)
local Cues = require(script.Cues)
local Dig = require(script.Dig)
local Fall = require(script.Fall)
local Fly = require(script.Fly)
local Ghosts = require(script.Ghosts)
local Headset = require(script.Headset)
local Landing = require(script.Landing)
local Boarding = require(script.Boarding)
local Escape = require(script.Escape)
local Eyes = require(script.Eyes)
local Look = require(script.Look)
local Moments = require(script.Moments)
local Overlay = require(script.Overlay)
local Planet = require(script.Planet)
local Room = require(script.Room)
local Scene = require(script.Scene)
local Scenes = require(script.Scenes)
local Screens = require(script.Screens)
local Shots = require(script.Shots)
local Space = require(script.Space)
-- Through PlayerScripts, the copies that run.
local AbilityController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local dropPodLaunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodLaunch)
local hudLocks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local bravoSquad = require(script.Parent.Parent.Utils.bravoSquad)
local parentInTurns = require(script.Parent.Parent.Utils.parentInTurns)
local fossilHeap = require(script.Parent.Parent.Utils.fossilHeap)
local storyRun = require(script.Parent.Parent.Utils.storyRun)
local tutorialPrompt = require(script.Parent.Parent.Utils.tutorialPrompt)
local fingerHands = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fingerHands)
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local uiSounds = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.uiSounds)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local ServerNetworkCutscenes = Network.Server.Cutscenes
local ClientNetworkCutscenes = Network.Client.Cutscenes
local ServerNetworkTutorial = NetworkMeta.Server.Tutorial
local SCENES = TutorialCore.SCENES
local args = Conch.args

local StationController = {}

-- The dig's beats for what the tutorial draws itself: "Grow" (the field's crystals shoot up round the meteor, from
-- (Vector3?, nil: at once) and whether they are Bravo's own four) and "Raise" (the field's crystals within a reach of
-- a point raise their dead: the point, the reach and how long they charge; each one's shard into its body is the
-- server's, TutorialShard).
StationController.OnDigBeat = Signal.new() :: Signal.Signal<string, Vector3?, any, number?>

-- Far over any map, so nothing of one is in its windows.
local AT = CFrame.new(0, 6000, 0)
-- The planet under it (its model's frame: +Y toward the station), the dig right under the last pod's hatch.
local PLANET = CFrame.new(AT.Position + Vector3.new(0, -1582, 58))
-- The whole intro's length on its clock, and where each part of it starts.
local FALL_FROM: number = Scene.LENGTH :: any
local LANDING_FROM: number = FALL_FROM + Fall.LENGTH
local LENGTH: number = LANDING_FROM + Landing.LENGTH

-- SteppedAt: os.clock() as the camera last asked for a frame of it.
type TStation = {
	-- What the next cuts need, made a few pieces a frame ahead of them (ahead): each job until it is done.
	Ahead: { [string]: (() -> ()) | false },
	Room: any,
	Space: Space.TSpace,
	Pod: any,
	Clock: number,
	SteppedAt: number,
	-- When the server was last told it still plays (os.clock()).
	ToldAt: number,
	Scene: Scene.TScene?,
	-- The scene's stage while its sounds come in, and since when (os.clock()).
	Pending: Scene.TStage?,
	PendingSince: number,
	-- Whether the planet's pictures are in at full size (streamed under the dig, or in the black before the station).
	IsPlanetWarm: boolean,
	Overlay: Overlay.TOverlay?,
	Cues: Cues.TCues?,
	-- The fall and the landing after the station's scene, what they are drawn with and where the pod lands.
	Drop: Fall.TDrop?,
	Fall: Fall.TFall?,
	Landing: Landing.TLanding?,
	Planet: Planet.TPlanet?,
	Folder: Folder,
	LandingAt: CFrame?,
	-- The tutorial's run plays it: the server is told its beats.
	IsTutorial: boolean,
	-- The Decoy's prompt while the landing waits for it, and whether it has been asked for.
	Prompt: tutorialPrompt.TPrompt?,
	IsDecoyAsked: boolean,
	-- The dig before the station (shots 1 and 2), its stage, and how long it is on the intro's clock (0 with none).
	Dig: Dig.TDig?,
	-- What the station shows, streaming in unseen under the dig.
	Ghosts: Ghosts.TGhosts?,
	DigStage: Dig.TStage?,
	DigLength: number,
	-- The dig's next wait (DIG_WAITS), how long it has been waited for, and how fast the dig's clock runs meanwhile (0
	-- to 1).
	NextWait: number,
	WaitedFor: number,
	Pace: number,
	-- The station's scene, made once the dig is over.
	SceneStage: Scene.TStage?,
	-- Whether the scene holds the ability presses (the Decoy's slot is its until the hand back: the card casts on the
	-- key's lift too, and a lift let through threw a second doll), and the gate it held them over (the story's).
	IsGated: boolean,
	WasGate: ((slot: number) -> boolean)?,
	-- `tutorial scene <n>`'s scene, the intro run on to its start once it is loaded; whether it is being run on now (its
	-- lines unsaid).
	Jump: number?,
	IsSkipping: boolean,
	-- HOLD TO SKIP is up over it until its clock gets here, where a skip cuts to: the Decoy's scene, shut in the dark pod
	-- (its throw is the player's own). Nil with no plate up.
	SkipTo: number?,
	-- When it was held to skip (os.clock()): going black, it is then run on to there.
	SkippedAt: number?,
}
local station: TStation? = nil
-- With no frame asked for in this long, another scene has the camera: the station goes, or the match stays lit as it is.
-- Longer than any hitch (a phone loading, a screenshot): at half a second one ended a new player's intro mid-landing.
local LOST_SECONDS = 3
-- A moment on the dig gives up its camera after as long with no frame, or its beats would go unsaid.
local MOMENT_LOST_SECONDS = 3
-- How often a scene is looked at for that. Counted in looks, never on the clock: a client that froze whole (a phone put
-- in the background, a long load) is on the clock seconds late as it comes back, and lost its intro for it.
local LOST_LOOK = 0.2
-- The intro is stepped at most this much a frame: a freeze holds it where it was, and nobody comes back to a scene that
-- went by without them. (The Cannon's and the escape's follow the server's clock, and catch up instead.)
local MOST_STEP = 0.25
-- The pod's doll dances these in turn through its life (the user's, 2026-12-20): 67 last, its hands a blur as it pops.
local DECOY_DANCES = table.freeze({ "Gangnam", "SixSeven" })
-- The scene waits in the black this long at most for its sounds and the planet's pictures: a cue first played before
-- its audio is here starts late or not at all (the first radio lines and beeps, in the first playtest), and the
-- planet's map streamed in on screen in stripes.
local LOAD_SECONDS = 8
-- Opening on the map (the dig, or the landing for somebody back in it) it waits for that scene's own sounds and people alone,
-- this long at most: they were fetched under the loading screen, which waits for them HOLD_SECONDS at most (Tutorial.Coming).
-- The planet, a minute away, streams in under the dig instead: waited for, it was 4 s of black after the loading
-- screen on every join (the user's, 2026-12-22).
local OPENING_SECONDS = 1.5
-- Opening on the landing, whose sounds come behind the dig's.
local LANDING_SECONDS = 4
-- The loading screen waits this long at most for what the intro opens on (warmAssets' groups: the dig's, squad Bravo's
-- paint and hands, the T-Rex's heap): at 20, new players sat 21 and 23 s on it (2026-12-26). It can be skipped
-- meanwhile.
local HOLD_SECONDS = 8
-- How long after it the stand is looked for, for the log alone.
local STAND_SECONDS = 30
local OPENING_GROUPS = table.freeze({ "Place Dig", "Set BravoSquad", "Set DigHeap", "Set DigHands" })
-- What the dig cannot go on without, and the moment of it (seconds) it waits at while that is not here: the evening
-- before the meteor, then his eyes alight before the first of the dead. The scene lives on meanwhile (they breathe, the
-- heap beats), its clock eased to a stop and off again over WAIT_EASE. After WAIT_SECONDS at one it goes on with what
-- it has: assets that never come end no tutorial.
local DIG_WAITS = table.freeze({
	table.freeze({ At = Dig.T.SEEN - 0.05, Groups = table.freeze({ "Place Dig", "Set DigHeap", "Place Crystals" }) }),
	table.freeze({ At = Dig.T.CUT_HAND - 0.05, Groups = table.freeze({ "Place Stand" }) }),
})
local WAIT_SECONDS = 12
local WAIT_EASE = 0.5
-- The rest behind the intro as it plays, in the order it is wanted: each scene's, then what a player just out of the pod
-- holds and fights, then the story's end on the dig (the Cannon, the photo).
-- The stand first: the first of the dead is 10.6 s into the dig and the T-Rex 18.4, and waited for with the rest, none of it
-- was in when the hold gave up on a phone.
local FETCH_ORDER = table.freeze({
	"Place Crystals",
	"Place Stand",
	"Clips",
	"Boss ",
	"Place Deck",
	"Place Drop",
	"Place Landing",
	"Class ",
	"Gun ",
	"Enemies",
	"Place Game",
	"Place Tutorial",
	"Set TutorialWreck",
})
local INTRO_PLACES = table.freeze({ "Dig", "Crystals", "Stand", "Deck", "Drop", "Landing" })
-- A skip stays black this long at most for the landing's sounds.
local SKIP_WAIT_SECONDS = 1.5
-- Where the lens waits for them, from Bravo's middle: the map round them streams in under the black.
local OPENING_EYE = Vector3.new(0, 14, 40)
-- And this long at most under the loading screen, were it never to lift.
local COVER_SECONDS = 40
-- And this long at least past the planet's pictures being fetched, it drawn whole under the black (Planet.Warm): its
-- shells stream in sharp over a few seconds of being drawn, and the fall shows a new one every 0.3 s.
local WARM_SECONDS = 3
-- The station starts coming back into the world this long before the dig cuts to it, and the drop is started this long
-- before the pod falls: each in one frame held a phone 60 to 90 ms on its cut.
local ROOM_AHEAD = 3
local FALL_AHEAD = 3
-- A body handed back is shown once posed (BodyPoseController.TakenOver), or after this long whatever.
local HAND_WAIT = 0.3
-- `station play` alone lands the pod this far in front of the player.
local PLAY_AHEAD = 22
-- The player's own body, copied as the commander.
local selfCharacter: Model? = nil
-- Whether the player's own body is kept out of view, a copy of it standing in (hideSelf).
local isSelfHidden = false
-- `station play <seconds>`: the intro held still once its clock gets there, to look at a moment of it.
local holdAt: number? = nil
-- A probe's: every moment's and the escape's clock stopped where it is, to look at a frame of it.
local isFrozen = false
-- Where the tutorial's dig is played (SetDig): Bravo's four places, their middle and the first hand's spot.
local digPlaces: { Stands: { CFrame }, Bravo: Vector3, Hand: Vector3 }? = nil
-- `tutorial scene <n>`: the scene the tutorial starts at (Jump), taken by the first of its scenes to play.
local jumpScene: number? = nil
-- A scene run on to where it starts is stepped this many seconds at a time (each step's beats in order).
local SKIP_STEP = 0.25
-- The landing's pod lifting off behind the commander after the hand back (leave): stops it now, all of it gone.
local stopLeaving: (() -> ())? = nil
-- The numbered scene playing, in the screen's corner (Scenes): on in Studio, `station scenes` flips it.
local isSceneTagOn = RunService:IsStudio()
local sceneTag: Scenes.TTag? = nil

-- The last scene the server was told is on, and the one on now (0 for none).
local toldScene = 0
local sceneOn = 0

-- The server is told each of the tutorial's scenes as it starts (it says how far a new player gets), and the corner tag
-- shows `scene` (nil hides it).
local function tagScene(scene: Scenes.TScene?, into: number?)
	sceneOn = if scene then scene.Number else 0
	if scene and scene.Number ~= toldScene then
		toldScene = scene.Number
		ClientNetworkCutscenes.TutorialBeat.Fire(TutorialCore.EBeats.Scene, scene.Number)
	end
	if not isSceneTagOn then scene = nil end
	local tag = sceneTag
	if not tag then
		if not scene then return end
		tag = Scenes.NewTag()
		sceneTag = tag
	end
	Scenes.Write(tag :: Scenes.TTag, scene, into or 0)
end

-- Everything the intro draws and plays fetched, each once.
local function fetchIntro()
	for _, name in INTRO_PLACES do
		warmAssets.Place(name)
	end
end

-- Brings the station in, lit; nil where the place has no model of it.
local function open(): TStation?
	if station then return station end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local source = if models then models:FindFirstChild("Station") else nil
	local pieces = if models then models:FindFirstChild("SkyPieces") else nil
	if not source or not pieces then return nil end
	local model = source:Clone()
	local folder = Instance.new("Folder")
	folder.Name = "StationDrop"
	folder.Parent = Workspace
	local made: TStation = {
		Ahead = {},
		Room = Room.New(model, AT),
		Space = Space.New(pieces, AT),
		Pod = dropPodRig.New(),
		Clock = 0,
		SteppedAt = os.clock(),
		ToldAt = 0,
		Scene = nil,
		Pending = nil,
		PendingSince = 0,
		IsPlanetWarm = false,
		Overlay = nil,
		Cues = nil,
		Drop = nil,
		Fall = nil,
		Landing = nil,
		Planet = nil,
		Folder = folder,
		LandingAt = nil,
		IsTutorial = false,
		Prompt = nil,
		IsDecoyAsked = false,
		IsGated = false,
		Jump = nil,
		IsSkipping = false,
		SkipTo = nil,
		SkippedAt = nil,
		WasGate = nil,
		Dig = nil,
		Ghosts = nil,
		DigStage = nil,
		DigLength = 0,
		NextWait = 1,
		WaitedFor = 0,
		Pace = 1,
		SceneStage = nil,
	}
	local pod = made.Pod
	if pod then
		dropPodRig.Place(pod, AT * CFrame.new(Room.LAST))
		dropPodRig.Legs(pod, 0)
		dropPodRig.Visor(pod, 1)
		dropPodRig.Ramp(pod, 1)
		pod.Model.Parent = model
	end
	model.Parent = Workspace
	made.Space.Folder.Parent = Workspace
	Look.On()
	station = made
	return made
end

-- The tutorial's server told how far the intro is: it moves its body and its dead on each beat.
local function beat(made: TStation, number: number)
	if made.IsTutorial then ClientNetworkCutscenes.TutorialBeat.Fire(number) end
end

-- The player's own body out of view until showSelf. Asked again every frame (OnStart): a mount or a piece worn late is
-- on it only later.
local function hideSelf()
	isSelfHidden = true
	if selfCharacter then hiddenBodies.Hide(selfCharacter) end
end

local function showSelf()
	if not isSelfHidden then return end
	isSelfHidden = false
	if selfCharacter then hiddenBodies.Show(selfCharacter) end
end

-- The ability presses go back to whatever held them before the scene (the story's gate), once.
local function ungate(made: TStation)
	if not made.IsGated then return end
	made.IsGated = false
	AbilityController.Gate = made.WasGate
	made.WasGate = nil
	AbilityController.SetAimAt(nil)
	AbilityController.SetDances(nil)
end

-- HOLD TO SKIP taken off the intro: skipped, come to the Decoy's scene, or over.
local function endSkip(made: TStation)
	if not made.SkipTo then return end
	made.SkipTo = nil
	CutsceneController.End()
end

local function dropGhosts(made: TStation)
	if made.Ghosts then Ghosts.Destroy(made.Ghosts) end
	made.Ghosts = nil
end

-- What is made ahead of its cut, with its pauses.
local AHEAD: { [string]: (made: TStation) -> () } = {
	Room = function(made: TStation)
		parentInTurns(made.Room.Model, Workspace, coroutine.yield)
	end,
	Fall = function(made: TStation)
		made.Fall = Fall.New(made.Drop :: Fall.TDrop, coroutine.yield)
	end,
}

-- A frame of the job `name`: started by the first call, nothing more once it is done.
local function stepAhead(made: TStation, name: string)
	if made.Ahead[name] == nil then
		made.Ahead[name] = coroutine.wrap(function()
			AHEAD[name](made)
			made.Ahead[name] = false
		end)
	end
	local step = made.Ahead[name]
	if step then step() end
end

-- All that is left of it at once: its cut is here.
local function finishAhead(made: TStation, name: string)
	repeat
		stepAhead(made, name)
	until made.Ahead[name] == false
end

-- Everything of the intro gone. `isLost`: another scene has the camera and the HUD, and gives them back itself.
local function close(isLost: boolean)
	local made = station
	if not made then return end
	station = nil
	endSkip(made)
	tagScene(nil)
	if not isLost then
		CameraController.Script(nil)
		UiFade.SetHidden(false)
	end
	-- Cut short: the tutorial's server stands the body out of the pod and goes on.
	beat(made, 3)
	if made.Prompt then made.Prompt.Destroy() end
	made.Prompt = nil
	UiFade.SetKept(false)
	ungate(made)
	AbilityController.SetThrowFrom(nil)
	showSelf()
	if made.Cues then Cues.StopAll(made.Cues) end
	if made.Overlay then
		made.Overlay.Destroy()
		DialogueController.End(true)
	end
	if made.Dig then
		Dig.Destroy(made.Dig)
		made.Dig = nil
	end
	dropGhosts(made)
	-- Whatever was being made ahead is whole before it goes, none of it left behind.
	for name in made.Ahead do
		finishAhead(made, name)
	end
	if made.Fall then Fall.Clear(made.Fall) end
	if made.Landing then
		Landing.Destroy(made.Landing)
	elseif made.Fall then
		dropPodRig.Destroy(made.Fall.Cabin)
	end
	if made.Planet then Planet.Destroy(made.Planet) end
	made.Room.Model:Destroy()
	made.Folder:Destroy()
	Space.Destroy(made.Space)
	Look.Off()
end

-- The player's avatar as it stands, copied to be posed (Commander.Copy).
local function commanderBody(): Model?
	local character = selfCharacter
	return if character then Commander.Copy(character) else nil
end

-- The room and what is outside it, seen from `frame`.
local function draw(made: TStation, dt: number, frame: CFrame)
	Room.Step(made.Room, made.Clock, dt)
	Space.Step(made.Space, dt, frame.Position)
	-- The particle budget thins by distance from here.
	Workspace.CurrentCamera.Focus = frame * CFrame.new(0, 0, -12)
end

-- Where `station play` lands the pod with no tutorial to say: on the floor in front of the player, its door toward them.
local function landingAhead(): CFrame?
	local character = selfCharacter
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then return nil end
	local ahead = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if ahead.Magnitude < 1e-3 then ahead = -Vector3.zAxis end
	local at = root.Position + ahead.Unit * PLAY_AHEAD - Vector3.yAxis * PodCore.ROOT_HEIGHT
	return CFrame.lookAt(at, at - ahead.Unit)
end

-- The scene with the player as the commander: its pieces made and handed to Scene as its stage, and to the fall and the
-- landing as theirs.
local function begin(made: TStation, landing: CFrame): string?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local clips = if models then models:FindFirstChild("StationClips") else nil
	local template = if models then models:FindFirstChild("StationHeadset") else nil
	if not clips or not template then return "This place has no Models.StationClips or no Models.StationHeadset." end
	local model = commanderBody()
	if not model then return "No avatar to play the commander with." end
	model.Parent = made.Room.Model
	-- Copied first: the copy is drawn, the body is not.
	hideSelf()
	local overlay = Overlay.New(true)
	local cues = Cues.New()
	made.Overlay, made.Cues = overlay, cues
	made.PendingSince = os.clock()
	made.LandingAt = landing
	-- Where the pod is to land right under it.
	made.Planet = Planet.New(PLANET * Planet.Topped(landing.Position))
	local body = Commander.New(model, Clips.From(clips))
	local function cue(name: string, volume: number?)
		Cues.Play(cues, name, volume)
	end
	-- The lines go in the letterbox's bottom bar (DialogueController); a hush is a voice cut off mid-word.
	DialogueController.Begin(Overlay.Bar)
	-- A line on the way to where `tutorial scene` starts it is never said.
	local function say(text: string, hold: number?, mood: string?)
		if made.IsSkipping then return end
		DialogueController.Goober(text, mood :: any, hold)
	end
	local function hush()
		if made.IsSkipping then return end
		DialogueController.Cut()
	end
	local function flash(strength: number, rate: number?, color: Color3?)
		Overlay.Flash(overlay, strength, rate, color)
	end
	local function black(target: number, rate: number?)
		Overlay.Black(overlay, target, rate)
	end
	made.Pending = {
		At = AT,
		Room = made.Room,
		Pod = made.Pod,
		Body = body,
		Headset = Headset.New(template :: Model, made.Room.Model),
		Rig = dropPodRig,
		Launch = dropPodLaunch,
		Name = Players.LocalPlayer.DisplayName,
		Cue = cue,
		Stop = function(name: string, fade: number?)
			Cues.Stop(cues, name, fade)
		end,
		Say = say,
		Radio = function(text: string, hold: number, who: number, mood: string)
			if made.IsSkipping then return end
			local trooper = Room.SQUAD[who]
			DialogueController.Bravo(text, who, trooper.Name, trooper.Mark, mood, hold)
		end,
		Hush = hush,
		Card = function(name: string?)
			Overlay.Card(overlay, name)
		end,
		Flash = flash,
		Black = black,
		Impact = Look.Impact,
	}
	local places = digPlaces
	if made.IsTutorial and places and #places.Stands == 4 then
		made.DigStage = {
			Stands = places.Stands,
			Bravo = places.Bravo,
			Hand = places.Hand,
			Folder = made.Folder,
			Radio = function(text: string, hold: number, who: number, mood: string)
				if made.IsSkipping then return end
				local trooper = Room.SQUAD[who]
				DialogueController.Bravo(text, who, trooper.Name, trooper.Mark, mood, hold)
			end,
			Hush = hush,
			Flash = flash,
			Black = black,
			Beat = function(number: number)
				beat(made, number)
			end,
			Grow = function(from: Vector3?, isBravo: boolean)
				-- Stopped for a new run (stopAll): its crystals are the new field's, grown by the new dig.
				if not made.IsTutorial then return end
				StationController.OnDigBeat:Fire("Grow", from, isBravo)
			end,
			Raise = function(from: Vector3, reach: number, seconds: number)
				if not made.IsTutorial then return end
				StationController.OnDigBeat:Fire("Raise", from, reach, seconds)
			end,
		}
	end
	made.Drop = {
		At = AT,
		Room = made.Room,
		Space = made.Space,
		Pod = made.Pod,
		Launch = function(): dropPodLaunch.TLaunch?
			local scene = made.Scene
			return if scene then scene.Launch else nil
		end,
		Body = body,
		Planet = made.Planet,
		Folder = made.Folder,
		Landing = landing,
		Name = Players.LocalPlayer.DisplayName,
		Cue = cue,
		Stop = function(name: string, fade: number?)
			Cues.Stop(cues, name, fade)
		end,
		Say = say,
		Hush = hush,
		Flash = flash,
		Black = black,
		Impact = Look.Impact,
		Title = function(isShown: boolean)
			Overlay.Title(overlay, isShown)
		end,
		Wave = function()
			if not made.IsTutorial or not TutorialCore.COUNTS_WAVES then return end
			-- The plate alone stays up over the scene, from here to the hand back.
			UiFade.SetKept(true)
			if storyRun.SetWave(1) then uiSounds.Play("Stamp") end
		end,
		Beat = function(number: number)
			beat(made, number)
		end,
		Look = Look.Shot,
		-- Out of the station: it and the sky round it go, the commander and their pod come with the fall.
		Leave = function()
			model.Parent = made.Folder
			made.Room.Model.Parent = nil
			made.Space.Folder.Parent = nil
			if made.Planet then made.Planet.Model.Parent = nil end
			local scene = made.Scene
			if scene and scene.Launch then dropPodLaunch.Stop(scene.Launch) end
		end,
	}
	return nil
end

-- The folder of the station's sounds, or of one part of it.
local function soundsOf(part: string?): Instance?
	local sounds = ReplicatedStorage:FindFirstChild("Sounds")
	local folder = if sounds then sounds:FindFirstChild("Station") else nil
	return if folder and part then folder:FindFirstChild(part) else folder
end

-- The part whose sounds the intro opens on when it opens on the map: the dig's, or the landing's for somebody back in
-- a tutorial they left; nil where it opens in space.
local function openingOf(made: TStation): string?
	if not made.DigStage then return nil end
	local jump = made.Jump or 0
	if jump >= SCENES.LANDING then return "Intro" end

	return if jump < SCENES.STATION then "Dig" else nil
end

-- Whether every one of the scene's sounds (or of one part of it) has its audio.
local function soundsIn(part: string?): boolean
	local folder = soundsOf(part)
	if not folder then return true end
	for _, sound in folder:GetDescendants() do
		if sound:IsA("Sound") and not sound.IsLoaded then return false end
	end
	return true
end

-- What the player's own camera looks at as the intro hands back to it: the Decoy and the crowd on it, off to the side
-- of the door (straight out from the ramp, the camera behind them stood inside the pod they had just left).
local function ownLookAt(made: TStation): Vector3?
	local landing = made.LandingAt
	if not landing then return nil end
	return (landing * CFrame.new(TutorialCore.DECOY_AT)).Position + Vector3.yAxis * 3
end

-- After the hand back: the commander's copy gives way to the body once that is posed, and the pod shuts and lifts off
-- behind them. Runs until the pod is gone.
local function leave(made: TStation, landing: Landing.TLanding)
	local since = os.clock()
	local body = selfCharacter
	local copy = (made.Drop :: Fall.TDrop).Body.Model
	if body then BodyPoseController.TakeOver(body) end
	if stopLeaving then stopLeaving() end
	local connection: RBXScriptConnection
	-- Once: a later scene may have hidden the body again by the time the pod is gone.
	local isCopyUp = true
	local function handOver()
		if not isCopyUp then return end
		isCopyUp = false
		showSelf()
		copy:Destroy()
	end
	local function finish()
		connection:Disconnect()
		if stopLeaving == finish then stopLeaving = nil end
		handOver()
		Landing.Destroy(landing)
		made.Folder:Destroy()
	end
	stopLeaving = finish
	connection = RunService.Heartbeat:Connect(frameLabel("StationLeave", function(dt: number)
		local waited = os.clock() - since
		if not body or BodyPoseController.TakenOver(body) or waited >= HAND_WAIT then handOver() end
		if Landing.Leave(landing, Landing.LENGTH + waited, dt) then finish() end
	end))
end

-- The intro's end: the camera handed back on the player's own view, the HUD back, the station and its light gone, and
-- the landing left to leave (leave).
local function handBack(made: TStation)
	-- Asked for by every frame past the end until this ran.
	if station ~= made then return end
	station = nil
	endSkip(made)
	tagScene(nil)
	ungate(made)
	AbilityController.SetThrowFrom(nil)
	CameraController.Script(nil, ownLookAt(made))
	UiFade.SetHidden(false)
	UiFade.SetKept(false)
	if made.Cues then Cues.StopAll(made.Cues) end
	if made.Overlay then
		-- Its bars slide away over the player's view as the HUD comes back, never cut.
		Overlay.Leave(made.Overlay)
		DialogueController.End(true)
	end
	if made.Planet then Planet.Destroy(made.Planet) end
	made.Room.Model:Destroy()
	Space.Destroy(made.Space)
	Look.Off()
	local landing = made.Landing
	if landing then
		leave(made, landing)
	else
		showSelf()
		made.Folder:Destroy()
	end
end

-- The Decoy taken (its press goes on to cast it as every press does): the landing goes on, GOOBER's line falls out,
-- and the light lets go of its card, which stays up with its cooldown running.
local function pressDecoy(made: TStation, landing: Landing.TLanding)
	if landing.IsPressed then return end
	Landing.Press(landing)
	-- Every slot stays the scene's until the hand back: the press's own lift would throw a second doll.
	AbilityController.Gate = function(_: number): boolean
		return true
	end
	DialogueController.End()
	local prompt = made.Prompt
	made.Prompt = nil
	if prompt then
		prompt.Done()
		-- Spotlight goes once its iris is out.
		prompt.Destroy()
	end
end

-- The Decoy pressed for them (its prompt up too long) or on its call: the same press as the key's, down the same path
-- (the gate below).
local function pressFor(made: TStation, landing: Landing.TLanding)
	AbilityController.Cast(1)
	-- No slot to press (the class not named yet): the scene goes on all the same, and the server throws it as the door
	-- opens (TutorialService's Decoy beat).
	pressDecoy(made, landing)
end

-- Shut in the dark pod (the tutorial's only): the Decoy's slot is the one way out. Its press is the scene's (the gate),
-- and with none for long enough it is thrown for them (tutorialPrompt), its card drawn or not.
local function waitForDecoy(made: TStation, landing: Landing.TLanding, t: number, dt: number)
	if not made.IsTutorial or not Landing.IsWaiting(landing, t) then return end
	if not made.IsDecoyAsked then
		made.IsDecoyAsked = true
		-- The HUD's own card, where it always is, kept up over the dark (the rest of the HUD comes back at the hand back):
		-- the press is seen on it, and its cooldown after.
		hudLocks.Open("Ability1", UiClock.Now())
		UiFade.SetKept(true)
		-- Up until the Decoy is thrown (pressDecoy lets it fall out).
		DialogueController.Goober(
			Translate.Mark("They're at the door. Give them something to hold."),
			"Worried",
			math.huge
		)
		made.IsGated, made.WasGate = true, AbilityController.Gate
		-- The slot is the scene's: its first press goes on down the path every press takes (the card's punch and its
		-- cooldown, the throw's sound and kick, the server's cast and the doll), every other waits for the hand back.
		AbilityController.Gate = function(slot: number): boolean
			if slot ~= 1 or landing.IsPressed then return true end
			pressDecoy(made, landing)
			return false
		end
		-- The doll leaves through the doorway (the body it is thrown by sits hidden behind the door) far out over the
		-- crowd to where the walk out looks (no crosshair is on the arena in the dark), dancing.
		AbilityController.SetThrowFrom(function(): Vector3?
			return Landing.DoorAt(landing)
		end)
		AbilityController.SetAimAt(function(): Vector3?
			local at = made.LandingAt
			return if at then (at * CFrame.new(TutorialCore.DECOY_AT)).Position else nil
		end)
		AbilityController.SetDances(DECOY_DANCES)
		local prompt = tutorialPrompt.Show({
			Card = "Ability1",
			IsSlow = true,
			Action = AbilityController.ACTIONS[1],
			Accent = Color3.fromRGB(255, 120, 196),
			Word = Translate.Mark("THROW THE DECOY"),
			Press = function()
				pressFor(made, landing)
			end,
		})
		prompt.SetLineFrom(DialogueController.GooberFrame())
		made.Prompt = prompt
		return
	end
	local prompt = made.Prompt
	if prompt and prompt.Step(dt) then pressFor(made, landing) end
end

-- Held to skip (this client's own: the intro plays on it alone): it goes black, its line gone (show cuts it).
local function skip(made: TStation)
	made.SkippedAt = os.clock()
	warmAssets.SkipTo("Place Landing")
	beat(made, TutorialCore.EBeats.Skipped)
	endSkip(made)
	DialogueController.End(true)
	Overlay.Black(made.Overlay :: Overlay.TOverlay, 1, 1 / PodCore.SKIP_FADE_SECONDS)
end

-- The intro run on to scene `scene` in one frame (`tutorial scene <n>` on its first, a skip once it is black), `step`
-- (show) at a time, its lines unsaid, then what the steps set off settled (Scenes.Settle), with `isSilent` what sounded
-- before them too. Whether it still plays.
local function skipIntro(made: TStation, scene: number, isSilent: boolean, step: (dt: number) -> any): boolean
	local target = Scenes.IntroAt(scene, made.DigLength) or 0
	if target <= made.Clock then return true end
	made.IsSkipping = true
	local sounding = if isSilent then {} else Scenes.Sounding()
	while station == made and made.Clock < target - 1e-3 do
		step(math.min(SKIP_STEP, target - made.Clock))
	end
	made.IsSkipping = false
	Scenes.Settle(sounding)

	return station == made
end

-- How much of `dt` the dig's clock goes on by: all of it, but where it waits for what is still coming (DIG_WAITS).
local function digPace(made: TStation, dt: number): number
	if made.IsSkipping then return dt end
	local wait = DIG_WAITS[made.NextWait]
	if wait and made.Clock >= wait.At then
		made.NextWait += 1
		made.WaitedFor = 0
		wait = DIG_WAITS[made.NextWait]
	end

	local missing: { string }? = nil
	-- From half its easing before it: the clock covers that much as it slows.
	if wait and made.Clock >= wait.At - WAIT_EASE / 2 and made.WaitedFor < WAIT_SECONDS then
		for _, group in wait.Groups do
			if warmAssets.IsDrawn(group) then continue end
			local list = missing or {}
			table.insert(list, group)
			missing = list
		end
	end
	if missing then
		made.WaitedFor += dt
		if made.WaitedFor >= WAIT_SECONDS then
			warn(`[StationController] the dig went on without {table.concat(missing, ", ")}`)
		end
	end
	made.Pace = math.clamp(made.Pace + (if missing then -dt else dt) / WAIT_EASE, 0, 1)
	local on = dt * made.Pace
	return if wait and missing then math.min(on, math.max(wait.At - 1e-3 - made.Clock, 0)) else on
end

-- A frame of the intro; gives back the camera's.
local function show(dt: number): (CFrame, number)
	local made = station
	if not made then
		-- Closed as lost (a long hitch, or a scene that took the camera and gave it back) while the camera still asks
		-- this for frames: it is handed back here, or it errors every frame.
		local camera = Workspace.CurrentCamera
		CameraController.Script(nil)
		UiFade.SetHidden(false)
		return camera.CFrame, camera.FieldOfView
	end
	made.SteppedAt = os.clock()
	if made.SteppedAt - made.ToldAt >= TutorialCore.INTRO_TOLD_EVERY then
		made.ToldAt = made.SteppedAt
		beat(made, TutorialCore.EBeats.Playing)
	end
	dt = math.min(dt, MOST_STEP)
	local pending = made.Pending
	if pending then
		-- In the black until what it opens on is here: in space its sounds and the planet's pictures, the planet
		-- filling the lens under it.
		local planet = made.Planet
		local now = os.clock()
		local loadedAt = if planet then planet.LoadedAt else nil
		local isWarm = not planet or (loadedAt ~= nil and now - loadedAt >= WARM_SECONDS)
		local waited = now - made.PendingSince
		-- Nothing of it plays under the loading screen of a client slower than the server waited for.
		local isCovered = not LoadingGate.IsLifted and waited < COVER_SECONDS
		local opening = openingOf(made)
		local most = if opening == "Intro" then LANDING_SECONDS elseif opening then OPENING_SECONDS else LOAD_SECONDS
		local isPainted = opening ~= "Dig" or bravoSquad.IsDrawn()
		if isCovered or (waited < most and not ((opening or isWarm) and isPainted and soundsIn(opening))) then
			local digStage = made.DigStage
			if opening and digStage then return CFrame.lookAt(digStage.Bravo + OPENING_EYE, digStage.Bravo), 60 end
			if planet then
				if not planet.Model.Parent then
					Planet.Warm(planet, true)
					planet.Model.Parent = made.Folder
				end
				return Planet.WarmView(planet)
			end
			local eye, look, fov = Shots.Opening(0)
			return CFrame.lookAt(AT * eye, AT * look), fov
		end
		if planet then
			-- Out again until the hatch opens on it.
			made.IsPlanetWarm = opening == nil
			Planet.EndWarm(planet)
		end
		made.Pending = nil
		local stage = made.DigStage
		if stage then
			-- On the dig first: the station and its sky out of the world, the place lit as the tutorial's dusk.
			made.SceneStage = pending
			made.DigLength = Dig.LENGTH
			made.Room.Model.Parent = nil
			made.Space.Folder.Parent = nil
			Look.Off()
			made.Dig = Dig.New(stage)
			-- And the T-Rex, drawn before he bursts up: behind the lens (warmAssets) his paint is here, but not at its
			-- size.
			local kept: { Instance } = { EnemiesCore.GetModel(DataCore.Enemies.ById[EEnemiesIds.TRex]) :: any }
			made.Ghosts = Ghosts.New({ Screens.DIG_MAP }, made.Folder, kept)
		else
			made.Scene = Scene.New(pending)
		end
		made.SkipTo = Scenes.IntroAt(SCENES.DECOY, made.DigLength)
		CutsceneController.Begin(Overlay.Bar, function()
			skip(made)
		end)
	end
	local skippedAt = made.SkippedAt
	local darkFor = if skippedAt then os.clock() - skippedAt - PodCore.SKIP_FADE_SECONDS else -1
	local isDark = darkFor >= SKIP_WAIT_SECONDS or (darkFor >= 0 and soundsIn("Intro"))
	local jump = if isDark then SCENES.DECOY else made.Jump
	if jump then
		made.Jump, made.SkippedAt = nil, nil
		-- A line begun under the skip's fade.
		if isDark then DialogueController.End(true) end
		if not skipIntro(made, jump, isDark, show) then
			local camera = Workspace.CurrentCamera
			return camera.CFrame, camera.FieldOfView
		end
		if isDark then
			local overlay = made.Overlay :: Overlay.TOverlay
			Overlay.Black(overlay, 1)
			Overlay.Black(overlay, 0, 1 / PodCore.SKIP_FADE_SECONDS)
		end
	end
	if holdAt then dt = math.clamp(holdAt - made.Clock, 0, dt) end
	if isFrozen then dt = 0 end
	made.Clock += if made.Dig and dt > 0 then digPace(made, dt) else dt
	local skipTo = made.SkipTo
	if skipTo and made.Clock >= skipTo then endSkip(made) end
	local dig = made.Dig
	if dig and made.Clock < made.DigLength then
		local digFrame, digFov = Dig.Step(dig, made.Clock, dt)
		tagScene(Scenes.Of("Dig", made.Clock))
		Overlay.Step(made.Overlay :: Overlay.TOverlay, dt)
		Cues.Step(made.Cues :: Cues.TCues, dt)
		-- The particle budget thins by distance from what the shot is of (the pit is 60 studs from the lens).
		Workspace.CurrentCamera.Focus = CFrame.new(dig.Focus)
		local planet = made.Planet
		if planet and not made.IsPlanetWarm then
			made.IsPlanetWarm = Planet.WarmUnder(planet, digFrame, WARM_SECONDS, made.Folder)
		end
		if made.Ghosts then Ghosts.Step(made.Ghosts, digFrame) end
		if made.Clock >= made.DigLength - ROOM_AHEAD then stepAhead(made, "Room") end
		return digFrame, digFov
	end
	if dig then
		-- The hard cut to the station on the roar.
		Dig.Destroy(dig)
		made.Dig = nil
		dropGhosts(made)
		if made.Planet then Planet.EndWarm(made.Planet) end
		finishAhead(made, "Room")
		made.Space.Folder.Parent = Workspace
		Look.On()
		made.Scene = Scene.New(made.SceneStage :: Scene.TStage)
	end
	local t = made.Clock - made.DigLength
	local frame, fov
	if t < FALL_FROM then
		if t >= FALL_FROM - FALL_AHEAD then stepAhead(made, "Fall") end
		frame, fov = Scene.Step(made.Scene :: Scene.TScene, t, dt)
		tagScene(Scenes.Of("Station", t))
		-- The planet under the hatch as it opens.
		local planet = made.Planet
		if planet and t >= (Scene.T.LAUNCH :: number) and not planet.Model.Parent then
			planet.Model.Parent = made.Folder
		end
		Space.Step(made.Space, dt, frame.Position)
	elseif t < LANDING_FROM then
		finishAhead(made, "Fall")
		frame, fov = Fall.Step(made.Fall :: Fall.TFall, t - FALL_FROM, dt)
		tagScene(Scenes.Of("Fall", t - FALL_FROM))
	else
		local landing = made.Landing
		if not landing then
			local fall = made.Fall :: Fall.TFall
			Fall.Clear(fall)
			landing = Landing.New(made.Drop :: Fall.TDrop, fall.Cabin, fall.CabinLight, function(): (CFrame?, number)
				local pose, home = CameraController.ReturnPose(ownLookAt(made))
				return pose, home
			end, selfCharacter)
			made.Landing = landing
		end
		local landingAt = math.min(t - LANDING_FROM, Landing.LENGTH + Landing.Held(landing :: Landing.TLanding))
		frame, fov = Landing.Step(landing :: Landing.TLanding, landingAt, dt)
		-- On the landing's beats: the Decoy's wait is held out of its clock.
		tagScene(Scenes.Of("Landing", landingAt - Landing.Held(landing :: Landing.TLanding)))
		waitForDecoy(made, landing :: Landing.TLanding, t - LANDING_FROM, dt)
	end
	if made.Planet then Planet.Fit(made.Planet, frame.Position) end
	Overlay.Step(made.Overlay :: Overlay.TOverlay, dt)
	Cues.Step(made.Cues :: Cues.TCues, dt)
	-- The particle budget thins by distance from here.
	Workspace.CurrentCamera.Focus = frame * CFrame.new(0, 0, -12)
	local landed = made.Landing
	local held = if landed then Landing.Held(landed) else 0
	if t >= LENGTH + held then task.defer(handBack, made) end
	return frame, fov
end

-- `onLost` once no frame has been asked of a scene for `seconds` of the client running: `steppedAt` answers when the
-- last was (nil once the scene is over).
local function watchLost(seconds: number, steppedAt: () -> number?, onLost: () -> ())
	task.spawn(function()
		local last, looks = steppedAt(), 0
		while last do
			task.wait(LOST_LOOK)
			local at = steppedAt()
			looks = if at == last then looks + 1 else 0
			last = at
			if at and looks * LOST_LOOK > seconds then
				onLost()
				return
			end
		end
	end)
end

-- Brings it in and gives its camera to `step`; why not, or nil. `landing`: where the pod lands, for the intro.
local function enter(step: (dt: number) -> (CFrame, number), landing: CFrame?, isTutorial: boolean): string?
	-- The tutorial's intro is the run's start (a restart from the results, a body still down): it takes the camera from
	-- whatever had it, as the pods' arrival does.
	if CameraController.IsScripted() and not isTutorial then
		return "Another scene has the camera: try again when it is over."
	end
	local made = open()
	if not made then return "This place has no Models.Station or no Models.SkyPieces." end
	made.IsTutorial = isTutorial
	if landing then
		local refused = begin(made, landing)
		if refused then
			close(true)
			return refused
		end
	end
	UiFade.SetHidden(true)
	CameraController.Script(step, nil, true)
	watchLost(LOST_SECONDS, function(): number?
		return if station == made then made.SteppedAt else nil
	end, function()
		close(true)
	end)
	return nil
end

-- One of the commander's moments on the dig (Moments), the player's own body hidden and held still under a copy that
-- plays it, the camera the moment's until it hands back on their own view where the copy ended. False when it cannot
-- play (another scene has the camera, no body).
local moment: Moments.TMoment? = nil
local momentAt = 0
-- How fast its lens goes, for what goes on from it to start at (handOver).
local momentSpeed = Vector3.zero
local escape: Escape.TEscape? = nil
-- The run to the one pod before the escape (StationController.Board), until the escape takes it over.
local boarding: Boarding.TRun? = nil
-- When the story was held to skip after the Cannon's press (os.clock): what plays goes on under the black until the
-- server has the escape open on its results. Kept to the escape's end.
local storySkippedAt: number? = nil

-- The story held to skip (this client's own, as the intro's): it goes black, its line gone, and once it is the server is
-- asked for its end (TutorialService's skipToResults).
local function skipStory()
	local at = os.clock()
	storySkippedAt = at
	CutsceneController.End()
	DialogueController.End(true)
	local overlay = if moment then moment.Overlay elseif boarding then boarding.Overlay else nil
	if overlay then Overlay.Black(overlay, 1, 1 / PodCore.SKIP_FADE_SECONDS) end
	task.delay(PodCore.SKIP_FADE_SECONDS, function()
		-- Not one of a run started over meanwhile.
		if storySkippedAt == at then ClientNetworkCutscenes.TutorialBeat.Fire(TutorialCore.EBeats.Skipped) end
	end)
end

local function endMoment(made: Moments.TMoment)
	if moment ~= made then return end
	moment = nil
	CutsceneController.End()
	tagScene(nil)
	local character = selfCharacter
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		-- Where the copy ended (it walked to the crystal): the body takes its place.
		local at = made.Body.Frame
		root.CFrame = CFrame.lookAt(at.Position, at.Position + at.LookVector)
		root.Anchored = false
	end
	Moments.Destroy(made)
	showSelf()
	UiFade.SetHidden(false)
	-- Its bar is going: a line still up falls out with it.
	DialogueController.End()
	CameraController.Script(nil, (made.Body.Frame * CFrame.new(0, 1.5, -20)).Position)
end

-- The moment gone on from by the way to the one pod, nothing let go of between the two: the commander it plays, still
-- drawn, its letterbox and how fast its lens goes. The player's own body stays hidden and held where it is.
local function handOver(made: Moments.TMoment): Boarding.THeld
	moment = nil
	tagScene(nil)
	Moments.Release(made)
	return { Model = made.Model, Body = made.Body, Overlay = made.Overlay, EyeSpeed = momentSpeed, Shard = made.Shard }
end

-- `body`, the player's own that a moment hid and held still, let go of and shown.
local function freeSelf(body: Model?)
	local root = if body and body.Parent then body:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then root.Anchored = false end
	showSelf()
end

-- A moment gone where it is, its beats unsaid (another scene took the camera, or a new run started): `body` (the one it
-- hid) let go and shown.
local function dropMoment(made: Moments.TMoment, body: Model?)
	if moment ~= made then return end
	moment = nil
	CutsceneController.End()
	tagScene(nil)
	Moments.Destroy(made)
	freeSelf(body)
	UiFade.SetHidden(false)
	DialogueController.End()
end

-- Whether the station's scene (the intro, or the console's look at the station) has the camera.
function StationController.IsPlaying(): boolean
	return station ~= nil
end

-- The numbered scene on now (Scenes), 0 for none: the benchmark's.
function StationController.SceneOn(): number
	return sceneOn
end

-- What is left of the intro dropped, the player's own view and HUD back at once: the server went on without it (this
-- client was away too long).
function StationController.CutIntro()
	close(false)
end

-- Where the tutorial's intro plays its dig (shots 1 and 2): Bravo's four places in their crystals (facing out), their
-- middle and the first hand's spot (TutorialCore.DigHand); nil plays the intro from the station.
function StationController.SetDig(places: { Stands: { CFrame }, Bravo: Vector3, Hand: Vector3 }?)
	digPlaces = places
end

-- `tutorial scene <n>` (TutorialService): the tutorial starts at scene `scene` (Scenes' number; nil from the start). The
-- first of its scenes to play takes it: the intro and the escape are run on to the scene's start, a moment starts there.
function StationController.Jump(scene: number?)
	jumpScene = scene
end

-- For looking at a frame of a scene (a probe's, the console's `station hold`): the intro's clock held once it gets
-- `seconds` in (nil lets it run on), and every scene's stopped where it is while `isStopped`.
function StationController.Hold(seconds: number?, isStopped: boolean?)
	holdAt = seconds
	isFrozen = isStopped == true
end

-- Whether one of its scenes has the camera now (the intro, a moment, the run to the pod, the escape): a line said then
-- sits in its letterbox.
function StationController.IsSceneUp(): boolean
	return station ~= nil or moment ~= nil or escape ~= nil or boarding ~= nil
end

function StationController.Moment(kind: Moments.TKind, spec: Moments.TArgs): boolean
	if moment or station or CameraController.IsScripted() then return false end
	local character = selfCharacter
	if not character then return false end
	local made = Moments.New(kind, character, spec)
	if not made then return false end
	jumpScene = nil
	moment = made
	momentAt = os.clock()
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = true
	end
	hideSelf()
	UiFade.SetHidden(true)
	CameraController.Script(function(dt: number): (CFrame, number)
		local camera = Workspace.CurrentCamera
		if moment ~= made then return camera.CFrame, camera.FieldOfView end
		momentAt = os.clock()
		local frame, fov, isOver = Moments.Step(made, if isFrozen then 0 else dt)
		if dt > 0 then
			local went = (frame.Position - camera.CFrame.Position) / dt
			momentSpeed = if went.Magnitude > 60 then Vector3.zero else momentSpeed:Lerp(went, 1 - math.exp(-8 * dt))
		end
		local cannon = made.Cannon
		if cannon then
			tagScene(Scenes.OfCannon(cannon))
		else
			tagScene(Scenes.Of(made.Kind, made.Clock))
		end
		-- Skipped, it holds its black until the escape opens.
		if isOver and not storySkippedAt then task.defer(endMoment, made) end
		return frame, fov
	end, nil, true)
	-- Another scene took the camera (a boss's intro): the moment ends where it is, its beats unsaid.
	watchLost(MOMENT_LOST_SECONDS, function(): number?
		return if moment == made then momentAt else nil
	end, function()
		dropMoment(made, character)
	end)
	return true
end

-- The Cannon is called (the player's press, or for them): the moment waiting for it goes on, and from here to the
-- escape's results a hold skips the story (`onSkip` as it is done). Never before: the press is theirs. False with no
-- moment up.
function StationController.PressMoment(onSkip: () -> ()): boolean
	local made = moment
	if not made then return false end
	Moments.Press(made)
	CutsceneController.Begin(Overlay.Bar, function()
		skipStory()
		onSkip()
	end)
	return true
end

-- The shard thrown out of the T-Rex's armor flies to the commander over `flight` seconds: the Cannon's scene, if it is
-- up, has their hand go up and take it. Gives back where it is to sit in that hand while the scene is up (nil once it
-- is not).
function StationController.ShardMoment(flight: number): () -> CFrame?
	local made = moment
	local hand = if made then Moments.Shard(made, flight) else nil
	return function(): CFrame?
		return if hand and moment == made then hand() else nil
	end
end

-- It got there: `model` is the scene's from now on, in that hand and then the other to the end of the escape. False
-- with no scene to hold it.
function StationController.HoldShard(model: Model): boolean
	local made = moment
	if not made then return false end
	Moments.Caught(made, model)
	return true
end

-- The commander flips the shard into the hand it is carried in, while the Cannon's scene holds on them.
function StationController.FlipShard()
	if moment then Moments.Flip(moment) end
end

-- The copy of the player that gets into the one pod made ahead of the run to it, while it falls: made as the run starts,
-- it held up that very frame. With it, the map's scenery its cameras are planned round (Eyes).
local rider: Boarding.TRider? = nil
local riderOf: Model? = nil
function StationController.WarmBoard()
	local character = selfCharacter
	if rider or not character then return end
	Eyes.Warm()
	-- The escape's sounds, fetched as the field was laid, minutes ago.
	warmAssets.Next("Place Tutorial")
	-- Copied as it is drawn: under the Cannon's scene the body is hidden, what it wears switched off.
	local isHidden = isSelfHidden
	if isHidden then showSelf() end
	rider, riderOf = Boarding.Rider(character), character
	if isHidden then hideSelf() end
end

-- The one made ready for `character`, if it is still theirs; it is the caller's from here.
local function takeRider(character: Model?): Boarding.TRider?
	local made, of = rider, riderOf
	rider, riderOf = nil, nil
	if made and of ~= character then
		Boarding.DropRider(made)
		return nil
	end
	return made
end

-- The run to the one pod (between scenes 10 and 11, no prompt: the user's, 2026-12-20): from the moment its place is
-- settled at `pod`, landing `landsIn` seconds from now and drawn at `where()` until then, the player's own body is run
-- to its door (Boarding), the camera coming round behind them onto the escape's first shot, and `onIn` once the escape
-- is to take over, a few strides out. It takes the camera and the letterbox from it. Out of the Cannon's scene it is
-- that scene's own commander who goes, never cut from: they flip the shard into the other hand and turn to the pod as
-- the lens comes round behind them (the user's, 2026-12-23: cut to the live body there, it snapped round with the
-- minigun in its hands). False when it cannot play (another scene has the camera, no body): `onIn` is called once the
-- pod is down.
function StationController.Board(pod: CFrame, landsIn: number, where: () -> Vector3, onIn: () -> ()): boolean
	local character = selfCharacter
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if boarding or escape or station or not character or not root or not root:IsA("BasePart") then
		task.delay(math.max(landsIn, 0) + 0.2, onIn)
		return false
	end
	local held = if moment then handOver(moment) else nil
	local camera = Workspace.CurrentCamera
	local made = Boarding.New(
		pod,
		character,
		root,
		camera.CFrame,
		camera.FieldOfView,
		landsIn,
		where,
		takeRider(character),
		held
	)
	boarding = made
	local body = if held then held.Body.Root else root
	UiFade.SetHidden(true)
	DialogueController.Begin(Overlay.Bar)
	local isTold = false
	CameraController.Script(function(dt: number): (CFrame, number)
		if boarding ~= made then return camera.CFrame, camera.FieldOfView end
		local frame, fov, isIn = Boarding.Step(made, body, if isFrozen then 0 else dt)
		if isIn and not isTold then
			isTold = true
			task.defer(onIn)
		end
		return frame, fov
	end, nil, true)
	return true
end

-- The run to the pod let go of with no escape after it: the body, the camera and the HUD given back.
local function endBoarding()
	local made = boarding
	if not made then return end
	boarding = nil
	CutsceneController.End()
	Boarding.End(made, true)
	if made.Held then freeSelf(selfCharacter) end
	DialogueController.End()
	CameraController.Script(nil)
	UiFade.SetHidden(false)
end

local function endEscape(made: Escape.TEscape)
	if escape ~= made then return end
	escape = nil
	storySkippedAt = nil
	tagScene(nil)
	Escape.Destroy(made)
	CutsceneController.End()
	DialogueController.End(true)
	CameraController.Script(nil)
	UiFade.SetHidden(false)
	local character = selfCharacter
	if character then
		-- Held off its ride or its glide since the pod's blast (Boarding).
		BodyPoseController.Hold(character, false)
	end
	showSelf()
end

-- The tutorial's escape (Escape) from the pod at `pod`, held as a scene (the server's cutscene: hold to skip cuts it to
-- its results; the story skipped before it, skipStory, opens it on them). `say` says its line (GOOBER's, with its face),
-- `onBeat` hears its beats (Lift, Clear, Results); `dome`, the pod's dome standing since it landed, and `stood`, the pod
-- as it stands (on os.clock), are the scene's from then (each made with none). Its results stay up on the black until the
-- player has left or a new run starts.
function StationController.Escape(
	pod: CFrame,
	say: (text: string, hold: number?) -> (),
	onBeat: (name: string) -> (),
	dome: Escape.TDome?,
	stood: Escape.TPod?
): boolean
	if escape or station then return false end
	-- From the run to its door: the scene goes on from its camera and letterbox.
	local run = boarding
	boarding = nil
	local character = selfCharacter
	-- With the story skipped, no scene hands back to the player's view: only its black goes on.
	if moment and storySkippedAt then
		dropMoment(moment, character)
	elseif moment then
		endMoment(moment)
	end
	-- The server holds it on the pod's seat from here.
	if run and run.Held then freeSelf(character) end
	-- `tutorial scene <n>` past its start: run on to the scene's on its first frame, its line unsaid on the way.
	local skipTo = if jumpScene then Scenes.EscapeAt(jumpScene) else nil
	jumpScene = nil
	local isSkipping = false
	local made = Escape.New(character, {
		Pod = pod,
		Run = run,
		Name = Players.LocalPlayer.DisplayName,
		Say = function(text: string, hold: number?)
			if not isSkipping then say(text, hold) end
		end,
		OnBeat = onBeat,
		Dome = dome,
		Show = stood,
	})
	escape = made
	hideSelf()
	UiFade.SetHidden(true)
	DialogueController.Begin(Overlay.Bar)
	if storySkippedAt then
		Escape.Skip(made, storySkippedAt)
	else
		CutsceneController.Begin(Overlay.Bar)
	end
	CameraController.Script(function(dt: number): (CFrame, number)
		local camera = Workspace.CurrentCamera
		if escape ~= made then return camera.CFrame, camera.FieldOfView end
		local target = skipTo
		if target and target > 0 then
			skipTo = nil
			isSkipping = true
			local sounding = Scenes.Sounding()
			while escape == made and made.Clock < target - 1e-3 do
				Escape.Step(made, math.min(SKIP_STEP, target - made.Clock))
			end
			isSkipping = false
			Scenes.Settle(sounding)
		end
		if Escape.IsDark(made) then
			-- Before the cut: its results come up with sounds of their own.
			DialogueController.End(true)
			Scenes.Settle({})
			Escape.Cut(made)
		end
		-- Held on its last frame, all black, never handed back here: the teleport's cover comes a moment after the server
		-- ends the run, and on a phone the dig was seen round the results meanwhile. A new run ends it (stopAll).
		local frame, fov = Escape.Step(made, if isFrozen or made.Clock >= Escape.LENGTH then 0 else dt)
		-- Its own black is in: nothing is left to skip.
		if made.Clock >= Escape.T.BLACK then CutsceneController.End() end
		-- Cut to its results by a skip, its last scenes are not told as seen.
		if made.IsCut then
			tagScene(nil)
		else
			tagScene(Scenes.Of("Escape", made.Clock))
		end
		return frame, fov
	end, nil, true)
	return true
end

-- A new run (the match started over, or the tutorial's intro sent again): every scene of the last one stopped where it
-- is, as a scene starts only once the last has stopped, so none plays on into the new run. It tells the server
-- nothing: the intro's "cut short" beat would stand the new run's body out of a pod and start its story behind the new
-- intro.
local function stopAll()
	local made = station
	if made then
		made.IsTutorial = false
		close(false)
	end
	if stopLeaving then stopLeaving() end
	local held = moment
	if held then
		dropMoment(held, selfCharacter)
		CameraController.Script(nil)
	end
	local running = escape
	if running then endEscape(running) end
	storySkippedAt = nil
	endBoarding()
	takeRider(nil)
end

StationController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfCharacter = character
end :: TCharacterEvents.OnCharacterAdded

StationController.OnSelfCharacterRemoving = function()
	-- Let go of here; the next body is hidden in its turn while a scene still wants it so.
	if isSelfHidden and selfCharacter then hiddenBodies.Show(selfCharacter) end
	selfCharacter = nil
end

-- Whether the T-Rex's heap can be shown whole, asked for as soon as the map has it. A map in with none has nothing to
-- wait for.
local isHeapAsked = false
local function isHeapDrawn(): boolean
	if isHeapAsked then return warmAssets.IsDrawn("Set DigHeap") end
	local heap = BossesCore.FindHeap()
	if not heap then return LoadingGate.IsReady end
	isHeapAsked = true
	local drawn: { Instance } = { heap }
	warmAssets.Set("DigHeap", drawn, {}, warmAssets.PaintsOf(drawn))
	return false
end

-- The same for the hands Kane and Doc play with, whose meshes are made one by one.
local areHandsAsked = false
local function areHandsDrawn(): boolean
	if areHandsAsked then return warmAssets.IsDrawn("Set DigHands") end
	local pieces = fingerHands.Pieces()
	if not pieces then return false end
	areHandsAsked = true
	warmAssets.Set("DigHands", pieces, {}, {})
	return false
end

-- This run is the tutorial's: what its intro opens on is fetched first, and the loading screen stays up for it, so it lifts
-- onto that whole; everything after comes in behind the intro, a scene at a time.
ServerNetworkTutorial.Coming.On(function()
	warmAssets.InOrder(OPENING_GROUPS, FETCH_ORDER)
	LoadingGate.NeedsImages = false
	local isCovered = not LoadingGate.IsLifted
	LoadingGate.IsHeld = isCovered
	LoadingGate.CanSkipHold = isCovered
	-- He lies in his heap from here on: hidden as in every other run, it would not be drawn, and so not be ready.
	fossilHeap.Hold(true)
	bravoSquad.Warm()
	fingerHands.Warm()
	fetchIntro()
	-- Ahead of an ordinary run's arrival, which was asked for before this was known to be the tutorial.
	warmAssets.Next("Place Dig")
	local waited, heldFor = 0, 0
	-- What the screen is held for, and when each was in: which one a slow join waited for is in its log.
	local owed: { [string]: () -> boolean } = {
		Dig = function()
			return warmAssets.IsIn("Place Dig") and warmAssets.IsDrawn("Place Dig")
		end,
		Bravo = bravoSquad.IsDrawn,
		Heap = isHeapDrawn,
		Hands = areHandsDrawn,
	}
	local came: { string } = {}
	-- Looked for past the screen's own wait: the heap and the hands are asked for only once they are there.
	while waited < STAND_SECONDS and next(owed) do
		waited += task.wait()
		if waited >= HOLD_SECONDS or LoadingGate.IsLifted then LoadingGate.IsHeld = false end
		if LoadingGate.IsHeld then heldFor = waited end
		for name, isIn in owed do
			if not isIn() then continue end
			owed[name] = nil
			table.insert(came, `{name} {string.format("%.1f", waited)} s`)
		end
	end
	for name in owed do
		table.insert(came, `{name} not in`)
	end
	print(`[StationController] held {string.format("%.1f", heldFor)} s: {table.concat(came, ", ")}`)
	LoadingGate.IsHeld = false
	if not isCovered then return end
	while waited < heldFor + STAND_SECONDS and not warmAssets.IsIn("Place Stand") do
		waited += task.wait()
	end
	print(`[StationController] the stand came {string.format("%.1f", waited - heldFor)} s behind it`)
end)

-- The tutorial's run starts on the intro, its pod landing at `pod`.
ServerNetworkCutscenes.TutorialIntro.On(function(pod)
	stopAll()
	holdAt = nil
	fetchIntro()
	toldScene = 0
	local refused = enter(show, PodCore.Frame(pod.At, pod.Yaw), true)
	PodController.EndHold()
	if not refused then
		-- The scene it starts at, told just before it (the field's).
		local made = station
		if made then made.Jump = jumpScene end
		if (jumpScene or 0) >= SCENES.LANDING then warmAssets.SkipTo("Place Landing") end
		jumpScene = nil
		return
	end
	warn(`[StationController] the tutorial's intro did not play: {refused}`)
	-- Nobody is left parked: the server stands the body out and goes on.
	ClientNetworkCutscenes.TutorialBeat.Fire(3)
end)

-- A run started over: nothing of the last plays on, and a scene it was to start at is forgotten.
MatchController.OnMatchStarted:Connect(function()
	jumpScene = nil
	stopAll()
end)

-- Held to skip (the escape is the server's cutscene): it goes black, and is cut to its results.
CutsceneController.OnSkipped:Connect(function()
	local made = escape
	if not made or not Escape.Skip(made) then return end
	CutsceneController.End()
	DialogueController.End(true)
end)

StationController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("StationController", function()
		if isSelfHidden and selfCharacter then hiddenBodies.Hide(selfCharacter) end
	end))
	Conch.register("station", {
		permissions = {},
		description = "Play the tutorial's intro on your client alone, or fly round its station; again to leave.",
		arguments = function()
			return args.overload({
				{
					description = "Play it with you as the commander: the station, the fall, the landing in front of you",
					arguments = {
						args.literal("play"),
						args.optional(
							CommandTypes.seconds(
								"seconds",
								"Hold it still this many seconds in; again with a later one while held, on to that"
							)
						),
					},
				},
				{
					description = "Fly round the station (WASD, Q, E, right mouse); again to leave",
					arguments = { args.literal("look") },
				},
				{
					description = "Show or hide the tutorial's scene number in the corner while it plays (on in Studio)",
					arguments = { args.literal("scenes") },
				},
			})
		end,
		callback = function(word: string, seconds: number?)
			if word == "scenes" then
				isSceneTagOn = not isSceneTagOn
				if not isSceneTagOn then tagScene(nil) end
				Conch.log("normal", if isSceneTagOn then "Scene numbers shown." else "Scene numbers hidden.")
				return
			end
			-- Held still: on to the next moment asked for.
			if station and holdAt and seconds then
				holdAt = seconds
				return
			end
			holdAt = seconds
			if station then
				close(false)
				return
			end
			fetchIntro()
			if word == "play" then
				local landing = landingAhead()
				if not landing then
					Conch.log("error", "No body to land in front of.")
					return
				end
				local refused = enter(show, landing, false)
				if refused then Conch.log("error", refused) end
				return
			end
			local fly = Fly.New(AT * Vector3.new(-5, 8.5, -9), AT * Vector3.new(2, 1, 60))
			local refused = enter(function(dt: number): (CFrame, number)
				local made = (station :: any) :: TStation
				made.Clock += dt
				made.SteppedAt = os.clock()
				local frame = Fly.Step(fly, dt)
				draw(made, dt, frame)
				return frame, 66
			end, nil, false)
			if refused then Conch.log("error", refused) end
		end,
	})
end

return Ignis.Register(StationController)
