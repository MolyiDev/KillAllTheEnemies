-- The tutorial's intro on this client alone (PlanTutorial.md section 2, shots 3 to 6): the station (Room, Screens,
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
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local DialogueController = require(script.Parent.DialogueController)
local Clips = require(script.Clips)
local Commander = require(script.Commander)
local Cues = require(script.Cues)
local Fall = require(script.Fall)
local Fly = require(script.Fly)
local Headset = require(script.Headset)
local Landing = require(script.Landing)
local Look = require(script.Look)
local Overlay = require(script.Overlay)
local Planet = require(script.Planet)
local Room = require(script.Room)
local Scene = require(script.Scene)
local Shots = require(script.Shots)
local Space = require(script.Space)
-- Through PlayerScripts, the copies that run.
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local dropPodLaunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodLaunch)
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local ServerNetworkCutscenes = Network.Server.Cutscenes
local ClientNetworkCutscenes = Network.Client.Cutscenes
local args = Conch.args

local StationController = {}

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
	Room: any,
	Space: Space.TSpace,
	Pod: any,
	Clock: number,
	SteppedAt: number,
	Scene: Scene.TScene?,
	-- The scene's stage while its sounds come in, and since when (os.clock()).
	Pending: Scene.TStage?,
	PendingSince: number,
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
	-- The player's own body, kept out of view while the commander's copy plays.
	Hidden: Model?,
}
local station: TStation? = nil
-- With no frame asked for in this long, another scene has the camera: the station goes, or the match stays lit as it is.
local LOST_SECONDS = 0.5
-- The scene waits in the black this long at most for its sounds to come in: a cue first played before its audio is
-- here starts late or not at all (the first radio lines and beeps, in the first playtest).
local LOAD_SECONDS = 4
-- A body handed back is shown once posed (BodyPoseController.TakenOver), or after this long whatever.
local HAND_WAIT = 0.3
-- `station play` alone lands the pod this far in front of the player.
local PLAY_AHEAD = 22
-- The player's own body, copied as the commander.
local selfCharacter: Model? = nil
-- `station play <seconds>`: the intro held still once its clock gets there, to look at a moment of it.
local holdAt: number? = nil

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
		Room = Room.New(model, AT),
		Space = Space.New(pieces, AT),
		Pod = dropPodRig.New(),
		Clock = 0,
		SteppedAt = os.clock(),
		Scene = nil,
		Pending = nil,
		PendingSince = 0,
		Overlay = nil,
		Cues = nil,
		Drop = nil,
		Fall = nil,
		Landing = nil,
		Planet = nil,
		Folder = folder,
		LandingAt = nil,
		IsTutorial = false,
		Hidden = nil,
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

-- The player's own body shown again.
local function unhide(made: TStation)
	local body = made.Hidden
	if not body then return end
	made.Hidden = nil
	hiddenBodies.Show(body)
end

-- Everything of the intro gone. `isLost`: another scene has the camera and the HUD, and gives them back itself.
local function close(isLost: boolean)
	local made = station
	if not made then return end
	station = nil
	if not isLost then
		CameraController.Script(nil)
		UiFade.SetHidden(false)
	end
	-- Cut short: the tutorial's server stands the body out of the pod and goes on.
	beat(made, 3)
	unhide(made)
	if made.Cues then Cues.StopAll(made.Cues) end
	if made.Overlay then
		made.Overlay.Destroy()
		DialogueController.End(true)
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

-- The player's avatar as it stands, copied to be posed: nothing in it runs, moves by itself or is touched.
local function commanderBody(): Model?
	local character = selfCharacter
	if not character then return nil end
	local was = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = was
	if not copy then return nil end
	for _, item in copy:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Animator") or item:IsA("Tool") or item:IsA("ForceField") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = false
			item.CanCollide, item.CanQuery, item.CanTouch, item.Massless = false, false, false, true
			item.LocalTransparencyModifier = 0
		end
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.EvaluateStateMachine = false
		humanoid.PlatformStand = true
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	copy.Name = "Commander"
	return copy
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
	local character = selfCharacter
	if character then
		hiddenBodies.Hide(character)
		made.Hidden = character
	end
	local overlay = Overlay.New()
	local cues = Cues.New()
	made.Overlay, made.Cues = overlay, cues
	made.PendingSince = os.clock()
	made.LandingAt = landing
	made.Planet = Planet.New(PLANET)
	local body = Commander.New(model, Clips.From(clips))
	local function cue(name: string, volume: number?)
		Cues.Play(cues, name, volume)
	end
	-- The lines go in the letterbox's bottom bar (DialogueController); a hush is a voice cut off mid-word.
	DialogueController.Begin(function(): number
		return Overlay.BARS
	end)
	local function say(text: string, hold: number?, speaker: string?, color: Color3?)
		DialogueController.Say(text, speaker or Overlay.PILOT_NAME, color or Overlay.PILOT, hold)
	end
	local function hush()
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
		Hush = hush,
		Card = function(name: string?)
			Overlay.Card(overlay, name)
		end,
		Flash = flash,
		Black = black,
		Impact = Look.Impact,
	}
	made.Drop = {
		At = AT,
		Room = made.Room,
		Space = made.Space,
		Pod = made.Pod,
		Body = body,
		Planet = made.Planet,
		Folder = made.Folder,
		Landing = landing,
		Name = Players.LocalPlayer.DisplayName,
		Cue = cue,
		Say = function(text: string, hold: number?)
			say(text, hold)
		end,
		Hush = hush,
		Flash = flash,
		Black = black,
		Impact = Look.Impact,
		Title = function(isShown: boolean)
			Overlay.Title(overlay, isShown)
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

-- Whether every one of the scene's sounds has its audio.
local function soundsIn(): boolean
	local sounds = ReplicatedStorage:FindFirstChild("Sounds")
	local folder = if sounds then sounds:FindFirstChild("Station") else nil
	if not folder then return true end
	for _, sound in folder:GetDescendants() do
		if sound:IsA("Sound") and not sound.IsLoaded then return false end
	end
	return true
end

-- What the player's own camera looks at as the intro hands back to it: straight out from the pod's ramp.
local function ownLookAt(made: TStation): Vector3?
	local landing = made.LandingAt
	if not landing then return nil end
	return PodCore.FootRoot(landing).Position + landing.LookVector * 20
end

-- After the hand back: the commander's copy gives way to the body once that is posed, and the pod shuts and lifts off
-- behind them. Runs until the pod is gone.
local function leave(made: TStation, landing: Landing.TLanding)
	local since = os.clock()
	local body = made.Hidden
	local copy = (made.Drop :: Fall.TDrop).Body.Model
	if body then BodyPoseController.TakeOver(body) end
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(frameLabel("StationLeave", function(dt: number)
		local waited = os.clock() - since
		if copy.Parent and (not body or BodyPoseController.TakenOver(body) or waited >= HAND_WAIT) then
			unhide(made)
			copy:Destroy()
		end
		if not Landing.Leave(landing, Landing.LENGTH + waited, dt) then return end
		connection:Disconnect()
		unhide(made)
		Landing.Destroy(landing)
		made.Folder:Destroy()
	end))
end

-- The intro's end: the camera handed back on the player's own view, the HUD back, the station and its light gone, and
-- the landing left to leave (leave).
local function handBack(made: TStation)
	-- Asked for by every frame past the end until this ran.
	if station ~= made then return end
	station = nil
	CameraController.Script(nil, ownLookAt(made))
	UiFade.SetHidden(false)
	if made.Cues then Cues.StopAll(made.Cues) end
	if made.Overlay then
		made.Overlay.Destroy()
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
		unhide(made)
		made.Folder:Destroy()
	end
end

-- A frame of the intro; gives back the camera's.
local function show(dt: number): (CFrame, number)
	local made = station :: TStation
	made.SteppedAt = os.clock()
	local pending = made.Pending
	if pending then
		-- In the black until its sounds are here.
		if not soundsIn() and os.clock() - made.PendingSince < LOAD_SECONDS then
			local eye, look, fov = Shots.Opening(0)
			return CFrame.lookAt(AT * eye, AT * look), fov
		end
		made.Pending = nil
		made.Scene = Scene.New(pending)
	end
	if holdAt then dt = math.clamp(holdAt - made.Clock, 0, dt) end
	made.Clock += dt
	local t = made.Clock
	local frame, fov
	if t < FALL_FROM then
		frame, fov = Scene.Step(made.Scene :: Scene.TScene, t, dt)
		-- The planet under the hatch as it opens.
		local planet = made.Planet
		if planet and t >= (Scene.T.LAUNCH :: number) and not planet.Model.Parent then
			planet.Model.Parent = made.Folder
		end
		Space.Step(made.Space, dt, frame.Position)
	elseif t < LANDING_FROM then
		local fall = made.Fall
		if not fall then
			fall = Fall.New(made.Drop :: Fall.TDrop)
			made.Fall = fall
		end
		frame, fov = Fall.Step(fall :: Fall.TFall, t - FALL_FROM, dt)
	else
		local landing = made.Landing
		if not landing then
			local fall = made.Fall :: Fall.TFall
			Fall.Clear(fall)
			landing = Landing.New(made.Drop :: Fall.TDrop, fall.Cabin, fall.CabinLight, function(): CFrame?
				return (CameraController.ReturnPose(ownLookAt(made)))
			end)
			made.Landing = landing
		end
		frame, fov = Landing.Step(landing :: Landing.TLanding, math.min(t - LANDING_FROM, Landing.LENGTH), dt)
	end
	Overlay.Step(made.Overlay :: Overlay.TOverlay, dt)
	Cues.Step(made.Cues :: Cues.TCues, dt)
	-- The particle budget thins by distance from here.
	Workspace.CurrentCamera.Focus = frame * CFrame.new(0, 0, -12)
	if t >= LENGTH then task.defer(handBack, made) end
	return frame, fov
end

-- Brings it in and gives its camera to `step`; why not, or nil. `landing`: where the pod lands, for the intro.
local function enter(step: (dt: number) -> (CFrame, number), landing: CFrame?, isTutorial: boolean): string?
	if CameraController.IsScripted() then return "Another scene has the camera: try again when it is over." end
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
	CameraController.Script(step)
	task.spawn(function()
		while station == made do
			if os.clock() - made.SteppedAt > LOST_SECONDS then close(true) end
			task.wait(0.2)
		end
	end)
	return nil
end

StationController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfCharacter = character
end :: TCharacterEvents.OnCharacterAdded

StationController.OnSelfCharacterRemoving = function()
	selfCharacter = nil
end

-- The tutorial's run starts on the intro, its pod landing at `pod`.
ServerNetworkCutscenes.TutorialIntro.On(function(pod)
	if station then close(false) end
	holdAt = nil
	warmAssets.Place("Station")
	local refused = enter(show, PodCore.Frame(pod.At, pod.Yaw), true)
	if not refused then return end
	warn(`[StationController] the tutorial's intro did not play: {refused}`)
	-- Nobody is left parked: the server stands the body out and goes on.
	ClientNetworkCutscenes.TutorialBeat.Fire(3)
end)

StationController.OnStart = function()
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
			})
		end,
		callback = function(word: string, seconds: number?)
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
			warmAssets.Place("Station")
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
