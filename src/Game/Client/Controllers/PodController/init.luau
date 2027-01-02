-- The drop pods of a run on this client (PodCore, PodService):
--
--   Arrival     as a run starts: a pod a player falls out of orbit on fire, they land one after another round one
--               spot, cool, lift their visors and slam their ramps down; the squad, braced in its seats, gets up and
--               strides out, and draws as the real bodies take over; the pods shut and lift off behind it, and the
--               camera, in front of them all until then, turns round to behind each player and hands back.
--   The rest    after a boss a pod falls by each player and stands open, its ring of lights the rest's timer. A
--               player's own is theirs: EXTRACT at its door sits them in it (seen through its window), GET OUT lets
--               them back out, SEND IT BACK on its lever sends it home empty. A pod nobody sits in leaves empty as the
--               rest ends.
--   Lift-off    for whoever sits in one as the rest ends: the pods light their bells and climb out of sight (on a map
--               with a rock roof they drill away through the floor and leave their holes open behind them), and those
--               they took get the EXTRACTED panel with what the run paid them (Utils/extractedPanel). With Bravo's four
--               out (Farewell), they go home with a squad that all goes; or they see off whoever goes, and whoever stays
--               watches that with their own camera.
--
-- The scenes are drawn with copies of the bodies in them (Riders), the bodies themselves hidden on this client
-- meanwhile. A scene runs off its own clock (real seconds since it began), so the camera, the pods and the squad agree,
-- and a skip (CutsceneController) cuts to black and to the scene's end. The beats are Timeline's, the shots Shots', a
-- pod's own moves dropPodShow's.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CutsceneController = require(script.Parent.CutsceneController)
local DialogueController = require(script.Parent.DialogueController)
local EdgeMarkController = require(script.Parent.EdgeMarkController)
local EquipmentDropController = require(script.Parent.EquipmentDropController)
local MatchController = require(script.Parent.MatchController)
local MissionsController = require(script.Parent.MissionsController)
local RestController = require(script.Parent.RestController)
-- Through PlayerScripts, the copy that runs (see HudController).
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local PromptController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PromptController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local Farewell = require(script.Farewell)
local Riders = require(script.Riders)
local Shots = require(script.Shots)
local Timeline = require(script.Timeline)
local WalkIn = require(script.WalkIn)
local bore = require(script.Parent.Parent.Utils.bore)
local boreFx = require(script.Parent.Parent.Utils.boreFx)
local dropPodShow = require(script.Parent.Parent.Utils.dropPodShow)
local escapeWords = require(script.Parent.Parent.Utils.escapeWords)
local extractedPanel = require(script.Parent.Parent.Utils.extractedPanel)
local meteorFx = require(script.Parent.Parent.Utils.meteorFx)
local padPrompt = require(script.Parent.Parent.Utils.padPrompt)
local nearTip = require(script.Parent.Parent.Utils.nearTip)
local navRoute = require(script.Parent.Parent.Utils.navRoute)
local podGuide = require(script.Parent.Parent.Utils.podGuide)
local sceneBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.sceneBar)
local upgradePodFx = require(script.Parent.Parent.Utils.upgradePodFx)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local HudScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HudScreen)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local cameraPath = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.cameraPath)
local dropPodRig = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.dropPodRig)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local podViews = require(ReplicatedStorage.Shared.Utils.podViews)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkCutscenes = Network.Server.Cutscenes
local ServerNetworkRest = Network.Server.Rest
local ClientNetworkRest = Network.Client.Rest

local LocalPlayer = Players.LocalPlayer
local create = vide.create
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local ARRIVAL = Timeline.ARRIVAL
local EChoices = RestCore.EChoices
local ease = Timeline.Ease
local span = Timeline.Span
local Colors = dropPodRig.Colors

local Tune = table.freeze({
	-- The black at a scene's start lifts over this long; a skip goes to black this fast (and the arrival's lifts off its
	-- cut this fast), and the end's black lifts off the handed-back view over this long.
	FADE_IN = 1,
	SKIP_FADE = PodCore.SKIP_FADE_SECONDS,
	FADE_BACK = 0.8,
	-- An arrival skipped within this of its start was never to be seen from there.
	SKIP_AT_ONCE = 0.1,
	-- Pods seen to come down in the scene before are off this long after the black starts to lift.
	SEEN_LIFT = 0.7,
	-- A body is at its pod within this of it; its view is given back after SEEN_WAIT all the same.
	SEEN_NEAR = 14,
	SEEN_WAIT = 1,
	BARS = 0.11,
	BARS_SECONDS = 0.6,
	-- Jolts: a pod's landing sets it this high times its strength, it decays this much a second, a jolt of 1 kicks the
	-- view this much.
	JOLT = 1,
	JOLT_DECAY = 1.8,
	JOLT_FOV = 6,
	HANDHELD_DEGREES = 0.5,
	-- The view's buzz while the pods climb in the lift-off.
	LIFT_SHAKE = 0.5,
	-- The grade over a scene.
	SATURATION = 0.1,
	CONTRAST = 0.12,
	TINT = Color3.fromRGB(255, 244, 230),
	-- How far before a lens of Bravo's what it is on stands, about.
	LENS_FOCUS = 14,
	-- A body taken home stays out of sight this long after it for whoever watched it go.
	GONE_WAIT = 2,
	FOCUS_RADIUS = 14,
	NEAR_BLUR = 0.2,
	FAR_BLUR = 0.3,
	-- The black held over the world from the loading screen's lift until the arrival begins, at most this long.
	HOLD_SECONDS = 12,
	-- The EXTRACTED panel's ScreenGui stands over the black's (PodScene, 50).
	PANEL_ORDER = 55,
	-- A rest's pod: open this long after it lands; its prompts are held this long and reach this far; a landing
	-- shakes the view within SHAKE_REACH of it.
	REST_OPEN_AFTER = 0.9,
	PROMPT_HOLD = 0.35,
	PROMPT_REACH = 8,
	-- A choice's tip stands over the pod, its middle this high over its floor and as far again over that.
	TIP_MIDDLE = 4.5,
	SHAKE = 2,
	SHAKE_SECONDS = 0.6,
	SHAKE_NEAR = 18,
	SHAKE_REACH = 120,
	-- Sat in it, a pod shuts once the body is in its seat; getting out, the body gets up once the ramp is down; sent
	-- back, it leaves this long after the lever.
	SHUT_AFTER_SIT = 0.1,
	LEAVE_AFTER_LEVER = 0.55,
	LEVER_SECONDS = 0.22,
	-- One nobody sits in as the rest ends lifts off this long after it shuts.
	LEAVE_AFTER_SHUT = 0.45,
	-- Out of its seat, another player's copy waits on its last pose for the server to let their body go, at most this
	-- long; handed back, for its copy's draw to end and its body to be posed (BodyPoseController.TakenOver), at most
	-- this long.
	FREE_WAIT = 1.5,
	HAND_WAIT = 1,
	-- The seat's view: round the pod's window from this far.
	SEAT_DISTANCE = 15,
	-- Seconds the view takes from the player to it as they get in.
	SEAT_GLIDE = 1,
	-- How far from a landed pod's middle whoever stood there is put.
	CLEAR_OUT = 9,
	-- Its last lights: the walls' strips go amber and it beeps.
	LAST_LIGHTS = 3,
	-- The marks over a rest's pod, in its frame: over the top of its door and over its lever. The door's counts as on
	-- screen while the floor under it is (EdgeMarkController's Height).
	DOOR_MARK = Vector3.new(0, 7.6, -4.4),
	LEVER_MARK = Vector3.new(-4.6, 5.8, 0),
	-- Half the floor a pod takes, for the arrows to anything else to go round.
	WAY_HALF = 4.5,
	-- Where the way to it pours in: low in its doorway.
	GUIDE_POUR = Vector3.new(0, 2.4, -3.6),
	-- The way's light (podGuide), the EXTRACT card's green and its pale.
	GUIDE_PALE = Color3.fromRGB(196, 255, 222),
})

-- The keys of the two marks over this player's own rest pod (one pod at a time).
local Marks = table.freeze({
	Door = "PodDoor",
	Lever = "PodLever",
})

type TActor = {
	Player: Player,
	Pod: dropPodShow.TPod,
	Rider: Riders.TRider?,
	-- The arrival: when this one touches down, and whether its real body has taken over.
	LandAt: number,
	IsHandedOver: boolean,
}

type TScene = {
	Kind: string,
	Frame: CFrame,
	StartedAt: number,
	Length: number,
	Clock: number,
	Actors: { TActor },
	Done: { [string]: boolean },
	Jolt: number,
	Grade: ColorCorrectionEffect,
	Focus: DepthOfFieldEffect,
	Path: cameraPath.TPath?,
	Follow: cameraPath.TFollow?,
	SkippedAt: number?,
	-- os.clock a skipped arrival cut to its last beat at.
	CutAt: number?,
	IsEnding: boolean,
	IsMine: boolean,
	-- A lift-off's beats.
	Beats: Timeline.TExtraction,
	IsCave: boolean,
	-- Bravo's four in it (nil without them); and whether this player stays, and sees it with their own camera.
	Show: Farewell.TShow?,
	IsWatched: boolean,
}

-- A rest's pod standing in the world.
type TRestPod = {
	Owner: Player,
	Pod: dropPodShow.TPod,
	Rider: Riders.TRider?,
	IsBoarded: boolean,
	-- The body on its way to the ramp; nil once its copy has it (WalkIn).
	Walk: WalkIn.TWalk?,
	-- os.clock the body that last got in is sat at (never, while it walks).
	SitsAt: number,
	-- os.clock a body getting out starts its clip at, and stands free at; nil with nobody getting out.
	OutAt: number?,
	FreeAt: number?,
	-- os.clock its lever was pulled at; nil while it stays.
	SentAt: number?,
	Lit: number,
	Anchor: Part?,
	Lever: Part?,
	ExtractPrompt: ProximityPrompt?,
	OutPrompt: ProximityPrompt?,
	SendPrompt: ProximityPrompt?,
	-- Whether EXTRACT's and SEND IT BACK's prompts are on screen: each mark folds into its own.
	IsExtractShown: boolean,
	IsSendShown: boolean,
	-- The way to it on the floor (this player's own only).
	Guide: podGuide.TGuide?,
}

local PodController = {}

-- A scene is on screen.
PodController.IsPlaying = source(false)
-- (), just before one of its scenes takes the screen: whatever has it lets go (StoryScenesController).
PodController.OnTaking = Signal.new()

local playing: TScene? = nil
-- A landing seen in the scene before it (landSeen), its view not given back yet.
local seen: { LookAt: Vector3, Pod: CFrame?, Until: number }? = nil
-- The pods left behind by the arrival, leaving on their own after the hand back.
local leaving: { dropPodShow.TPod } = {}
local leavingSince = 0
local restPods: { [Player]: TRestPod } = {}
-- Riders handed back, each copy kept until its body is posed to take its place (BodyPoseController.TakenOver), and
-- since when (os.clock).
local handing: { { Rider: Riders.TRider, At: number } } = {}
-- Those a watched lift-off took, their bodies kept out of sight here since (os.clock).
local gone: { { Rider: Riders.TRider, At: number } } = {}
local isSeatHeld = false
local selfRoot: BasePart? = nil
-- What the overlay draws: the bars (0 to 1) and the black (0 to 1), held under the EXTRACTED panel while it is up.
local bars = source(0)
local black = source(0)
local isOverlayUp = source(false)
local endedAt = -math.huge
-- Black over the world as the loading screen lifts, until the arrival takes it (or the hold runs out).
local isHeld = source(false)
local heldUntil = math.huge
local isCardUp = source(false)
local card: extractedPanel.TPanel? = nil
-- The Gems the run pays this player for extracting, sent as the scene starts.
local paid = { RunGems = 0, Bonus = 0, Share = 0, Mission = 0, Snacks = 0, IsMissionLeft = false, PieceId = 0 }

-- ============================== The scenes

local function due(scene: TScene, name: string, at: number): boolean
	if scene.Done[name] or scene.Clock < at then return false end
	scene.Done[name] = true
	return true
end

-- GOOBER says it, its face in `mood` (one of GooberFace.TMood's words, from the timeline).
local function say(mood: string, text: string)
	DialogueController.Goober(text, mood :: any)
	uiSounds.Play("Radio")
end

local function lines(scene: TScene, list: { { any } })
	for i, line in list do
		if due(scene, `Line{i}`, line[1]) then say(line[2], line[3]) end
	end
end

local function nameOf(player: Player): string
	return player.DisplayName
end

-- `rider`'s real body takes over where its copy stands at `pod`'s ramp, facing as it does, its gun up as the copy
-- held it: the hand back shows the body the player will move, not a swap on its last frame.
local function handBack(rider: Riders.TRider, pod: CFrame)
	local body = rider.Body
	-- This client moves its own body: stood at its ramp's foot facing out, as its copy ended (a rest's is still held in
	-- its seat until the server's word comes). Another player's is theirs to place.
	local root = body:FindFirstChild("HumanoidRootPart")
	if rider.Player == LocalPlayer and root and root:IsA("BasePart") then root.CFrame = PodCore.FootRoot(pod) end
	BodyPoseController.TakeOver(body)
	Riders.Return(rider)
	table.insert(handing, { Rider = rider, At = os.clock() })
end

-- Each copy handed back gives way to its body once that is posed, holding its last pose meanwhile.
local function stepHanding()
	local now = os.clock()
	for index = #handing, 1, -1 do
		local entry = handing[index]
		local rider = entry.Rider
		Riders.Step(rider, rider.Seat)
		local isDue = now - entry.At >= Tune.HAND_WAIT
		-- Its copy's gun all the way up first: a body taking over mid-draw would cut it.
		local isReady = not BodyPoseController.IsDrawing(rider.Puppet) and BodyPoseController.TakenOver(rider.Body)
		if not isReady and not isDue then continue end
		Riders.Destroy(rider)
		if rider.Player == LocalPlayer then WalkIn.Hold(nil) end
		table.remove(handing, index)
	end
end

-- Whether `rider`'s real body is out of its seat to take over: this client's own is placed by handBack, another's is
-- once the server lets its root go (by `giveUpAt` at the latest, os.clock), or it would show in the seat a moment.
local function isOutOfSeat(rider: Riders.TRider, giveUpAt: number): boolean
	if rider.Player == LocalPlayer or os.clock() >= giveUpAt then return true end
	local root = rider.Body:FindFirstChild("HumanoidRootPart")
	return not root or not root:IsA("BasePart") or not root.Anchored
end

local function handOver(actor: TActor)
	actor.IsHandedOver = true
	local rider = actor.Rider
	if not rider then return end
	actor.Rider = nil
	handBack(rider, actor.Pod.At)
end

-- The arrival at its clock: each pod down in its turn, open, its rider out; then the draw, and the pods shut and go.
local function stepArrival(scene: TScene, dt: number)
	local clock = scene.Clock
	lines(scene, ARRIVAL.LINES)
	local isDraw = due(scene, "Draw", ARRIVAL.DRAW)
	for _, actor in scene.Actors do
		local pod = actor.Pod
		dropPodShow.Step(pod, clock, dt)
		local rider = actor.Rider
		if not rider or actor.IsHandedOver then continue end

		local sinceLand = clock - actor.LandAt
		Riders.Hide(rider, true)
		if sinceLand < ARRIVAL.OUT_AFTER then
			Riders.ComeDown(rider, sinceLand, pod.Frame, pod.IsShown)
		else
			-- Out of its seat it stands on the floor its pod stands on, whatever the pod does after.
			Riders.Play(rider, "GetOut", sinceLand - ARRIVAL.OUT_AFTER)
			Riders.Step(rider, PodCore.SeatRoot(pod.At))
		end
		if isDraw or clock >= ARRIVAL.HAND_BACK then handOver(actor) end
	end
end

-- The pod the lift-off's window shot rides: this player's, else the first.
local function starOf(scene: TScene): TActor?
	for _, actor in scene.Actors do
		if actor.Player == LocalPlayer then return actor end
	end
	return scene.Actors[1]
end

-- The lift-off at its clock: the bells light, each pod leaves the floor in its turn, its rider braced.
local function stepExtraction(scene: TScene, dt: number)
	local clock = scene.Clock
	local beats = scene.Beats
	lines(scene, beats.LINES)
	-- The window shot is heard from inside the pod it rides as it climbs.
	local star = starOf(scene)
	if star and not scene.IsCave and due(scene, "Ride", beats.SHOT_WINDOW) then
		SoundsCore.PlayNamedOnPart("Events", "DropPodRide", star.Pod.Rig.Heart)
	end
	for _, actor in scene.Actors do
		local pod = actor.Pod
		dropPodShow.Step(pod, clock, dt)
		local rider = actor.Rider
		if not rider then continue end
		Riders.Play(rider, if clock >= beats.BRACE then "Ride" else "Seat")
		Riders.Hide(rider, true)
		Riders.Step(rider, PodCore.SeatRoot(pod.Frame))
	end
end

local function freeScene(scene: TScene)
	for _, actor in scene.Actors do
		if actor.Rider then Riders.Destroy(actor.Rider) end
		actor.Rider = nil
	end
	scene.Grade:Destroy()
	scene.Focus:Destroy()
end

-- The match is held through a scene and a breath past it, and other systems step the pods' shared effects at the
-- held scale: while a scene plays and its pods leave, they run on real time.
local function runFree(isOn: boolean)
	upgradePodFx.RunFree(isOn)
	meteorFx.RunFree(isOn)
	boreFx.RunFree(isOn)
end

-- What this player's own camera looks at as the scene hands back to it: straight out from the pods. Nil with no body.
local function ownLookAt(scene: TScene): Vector3?
	return if selfRoot then selfRoot.Position + scene.Frame.LookVector * 10 else nil
end

-- The panel's PLAY AGAIN count and countdown, as the server last said them.
local function tellCard()
	if not card then return end
	local home = MatchController.Homeward
	if not home then
		card.Set(nil, 0, 0, false)
		return
	end
	card.Set(if home.ReturnAt < math.huge then home.ReturnAt else nil, home.Votes, home.VotesNeeded, home.HasVoted)
end

-- The done mission's roll for a piece of armor, as the panel plays it: what was owned is asked with the piece it gave left
-- out (the server sent it with the rest). Nil with no mission done, or with every piece owned already.
local function armorRolled()
	if paid.Mission <= 0 then return nil end
	local pieces, owned = {}, {}
	local lacking = 0
	local won = nil
	for _, piece in EquipmentCore.MISSION_PIECES do
		local isWon = piece.Id == paid.PieceId
		local isOwned = not isWon and EquipmentDropController.Owned[piece.Id] == true
		if not isOwned and not isWon and not SwitchesCore.IsOn("Equipment", piece.Name) then continue end
		table.insert(pieces, piece)
		if isWon then won = piece end
		if isOwned then owned[piece.Id] = true end
		if not isOwned then
			lacking += 1
		end
	end
	if lacking == 0 then return nil end

	return { Pieces = pieces, Owned = owned, Won = won }
end

-- The EXTRACTED panel up over the black, with what the run paid and what it was, until this player plays again or goes
-- to the lobby. The mouse is theirs for its buttons.
local function showCard()
	if card then card.Close() end
	local score = MatchController.Scores[LocalPlayer]
	isCardUp(true)
	-- The body still hovers, steps and idles behind the black.
	SoundsCore.SetHushed("Extracted", true)
	CameraController.SetMouseFreed("Extracted", true)
	card = extractedPanel.Extracted(
		{
			RunGems = paid.RunGems,
			FriendGems = MatchController.FriendGems,
			Bonus = paid.Bonus,
			Share = paid.Share,
			Mission = paid.Mission,
			Snacks = paid.Snacks,
			IsMissionLeft = paid.IsMissionLeft,
			-- A countdown already open is for the wave after the last one fought.
			Wave = math.max(
				if MatchController.IsPreparing then MatchController.Round - 1 else MatchController.Round,
				0
			),
			Kills = if score then score.Kills else 0,
			Seconds = math.floor(TimeCore.GameClock),
			Bosses = RestController.Bosses(),
			TotalGems = ProfileController.Gems,
			Armor = armorRolled(),
		},
		Tune.PANEL_ORDER,
		{
			PlayAgain = MatchController.VotePlayAgain,
			Lobby = MatchController.LeaveToLobby,
		}
	)
	tellCard()
end

local function hideCard()
	isCardUp(false)
	SoundsCore.SetHushed("Extracted", false)
	if not card then return end
	card.Close()
	card = nil
	CameraController.SetMouseFreed("Extracted", false)
	UiFade.SetHidden(false)
end

-- Bravo's four as the scene leaves them: gone home, or back with the squad from where the server has them stand.
local function endShow(scene: TScene, show: Farewell.TShow)
	if show.IsHome then
		MissionsController.ClearBravo()
	else
		local first = scene.Actors[1].Pod.At
		for who in TutorialCore.BRAVO do
			local _, spot = PodCore.SeeOffSpots(who)
			local stands = first * spot
			local look = stands.LookVector
			MissionsController.StandBravo(who, stands.Position, math.atan2(look.X, look.Z))
		end
		MissionsController.SetBravoHidden(false)
	end
	if scene.IsWatched then
		for _, pod in leaving do
			dropPodShow.Destroy(pod)
		end
		leaving = Farewell.LetPodsGo(show, scene.Clock)
		leavingSince = scene.StartedAt
	end
	Farewell.End(show)
end

-- Over for whoever stayed: nothing of their own was taken, so nothing is given back.
local function finishWatched(scene: TScene, show: Farewell.TShow)
	playing = nil
	-- Whoever went is taken off the map by the server a moment later: never seen sat in the air until then.
	for _, rider in show.Riders do
		table.insert(gone, { Rider = rider, At = os.clock() })
	end
	table.clear(show.Riders)
	endShow(scene, show)
	freeScene(scene)
	CutsceneController.End()
	BodyPoseController.RunThroughHold(false)
	if #leaving == 0 then runFree(false) end
end

local function finish(scene: TScene)
	local show = scene.Show
	if show and scene.IsWatched then
		finishWatched(scene, show)
		return
	end
	playing = nil
	-- Ended before the draw (another scene began): every body takes over where its pod leaves it.
	if scene.Kind == "Arrival" then
		for _, actor in scene.Actors do
			if not actor.IsHandedOver then handOver(actor) end
		end
	end
	freeScene(scene)
	CutsceneController.End()
	PodController.IsPlaying(false)
	BodyPoseController.RunThroughHold(false)
	DialogueController.End()

	if scene.Kind == "Arrival" then
		-- They leave on their own while the run begins, on the scene's clock carried on.
		for _, pod in leaving do
			dropPodShow.Destroy(pod)
		end
		table.clear(leaving)
		leavingSince = scene.StartedAt
		for _, actor in scene.Actors do
			local pod = actor.Pod
			if not pod.ShutAt then dropPodShow.Shut(pod, scene.Clock) end
			if not pod.LiftAt then dropPodShow.Lift(pod, scene.Clock + 0.4) end
			table.insert(leaving, pod)
		end
	elseif show then
		runFree(false)
		endShow(scene, show)
	else
		runFree(false)
		for _, actor in scene.Actors do
			dropPodShow.Destroy(actor.Pod)
		end
	end

	CameraController.Script(nil, ownLookAt(scene))
	if scene.Kind == "Extraction" and scene.IsMine then
		-- The panel stays over the black until this player is sent to the lobby, the HUD (the crosshair over
		-- everything) kept away under it.
		showCard()
		black(1)
		bars(0)
		return
	end

	UiFade.SetHidden(false)
	endedAt = os.clock()
	isOverlayUp(true)
end

-- The pods' middle as they are drawn now.
local function middleOf(scene: TScene): Vector3
	local sum = Vector3.zero
	for _, actor in scene.Actors do
		sum += actor.Pod.Frame.Position
	end
	return if #scene.Actors > 0 then sum / #scene.Actors else scene.Frame.Position
end

-- A skipped arrival cuts, under its black, to its last beat rather than ending: every pod down and shut behind its
-- player, the bodies drawn, the camera in front of the squad as the pods lift off and then turning round to behind this
-- player. Ending at the skip would hand the camera back behind a body at its ramp's foot: inside its pod, still down.
local function cutToEnd(scene: TScene)
	local to = math.max(scene.Clock, ARRIVAL.SKIP_TO)
	scene.StartedAt = os.clock() - to
	scene.SkippedAt = nil
	scene.CutAt = os.clock()
	scene.Jolt = 0
	for i in ARRIVAL.LINES do
		scene.Done[`Line{i}`] = true
	end
	for _, actor in scene.Actors do
		if not actor.Pod.IsLifting then dropPodShow.Stand(actor.Pod, to) end
	end
	CutsceneController.End()
end

-- The match's clocks are held while a scene plays: its fire and dust run on real time.
local function stepEffects()
	upgradePodFx.Step(1)
	meteorFx.Step(1)
	boreFx.Step(1)
end

-- The lift-off with Bravo's four in it, `elapsed` seconds in, for whoever stays: under their own camera.
local function stepWatched()
	for index = #gone, 1, -1 do
		if os.clock() - gone[index].At < Tune.GONE_WAIT then continue end
		Riders.Destroy(gone[index].Rider)
		table.remove(gone, index)
	end
	local scene = playing
	local show = if scene and scene.IsWatched then scene.Show else nil
	if not scene or not show then return end
	local elapsed = os.clock() - scene.StartedAt
	scene.Clock = elapsed
	Farewell.Step(show, elapsed)
	stepEffects()
	local skippedAt = scene.SkippedAt
	if elapsed >= scene.Length or skippedAt and os.clock() - skippedAt >= Tune.SKIP_FADE then finish(scene) end
end

local function cameraStep(dt: number): (CFrame, number)
	local scene = playing
	local camera = Workspace.CurrentCamera
	if not scene then return camera.CFrame, camera.FieldOfView end
	local skippedAt = scene.SkippedAt
	local skipFade = if skippedAt then math.clamp((os.clock() - skippedAt) / Tune.SKIP_FADE, 0, 1) else 0
	-- Gone to black, a skipped arrival cuts to its end rather than ending.
	if skipFade >= 1 and scene.Kind == "Arrival" then
		cutToEnd(scene)
		skipFade = 0
	end
	local elapsed = os.clock() - scene.StartedAt
	scene.Clock = elapsed

	local show = scene.Show
	if scene.Kind == "Arrival" then
		stepArrival(scene, dt)
	elseif show then
		lines(scene, scene.Beats.LINES)
		-- The climb is heard from inside the pod whose window it is seen through.
		local star = starOf(scene)
		if star and due(scene, "Ride", scene.Beats.LIFT + dropPodShow.Tune.LIFT_DELAY) then
			SoundsCore.PlayNamedOnPart("Events", "DropPodRide", star.Pod.Rig.Heart)
		end
		Farewell.Step(show, elapsed)
	else
		stepExtraction(scene, dt)
	end
	stepEffects()
	scene.Jolt = math.max(scene.Jolt - dt * Tune.JOLT_DECAY, 0)

	-- The black: lifting at the start and off a skipped arrival's cut, down for the lift-off's end or a skip.
	local lead = if show and show.IsHome then show.Lead else 0
	local fade = 1 - math.clamp((elapsed - lead) / Tune.FADE_IN, 0, 1)
	if scene.Kind == "Extraction" then
		local out = scene.Beats.FADE_OUT
		fade = math.max(fade, span(elapsed, out, scene.Length - out))
	end
	-- Skipped as it begins (after a mission's opening, which ended black): never a glimpse of the fall.
	if skippedAt and skippedAt - scene.StartedAt < Tune.SKIP_AT_ONCE then fade = 1 end
	fade = math.max(fade, skipFade)
	local cutAt = scene.CutAt
	if cutAt then fade = math.max(fade, 1 - math.clamp((os.clock() - cutAt) / Tune.SKIP_FADE, 0, 1)) end
	black(fade)
	local barsIn = math.min(elapsed / Tune.BARS_SECONDS, 1)

	local eye, look, fov
	local path, follow = scene.Path, scene.Follow
	if path and follow then
		cameraPath.Step(path, follow, elapsed)
		eye, look, fov = follow.Eye, follow.Look, follow.Fov
	else
		local star = starOf(scene)
		-- Down through a cave's floor, the hole it left is what is watched.
		local starFrame = if not star then scene.Frame elseif scene.IsCave then star.Pod.At else star.Pod.Frame
		eye, look, fov =
			Shots.Extraction(scene.Frame, #scene.Actors, middleOf(scene), starFrame, elapsed, scene.Beats, scene.IsCave)
	end
	-- How far the hand back has come: the arrival turns round this player, from the front to where their own camera will
	-- take over, letting go of the hand's drift and the jolts on the way.
	local home = 0
	if path and elapsed >= ARRIVAL.HAND_BACK then
		home = ease(span(elapsed, ARRIVAL.HAND_BACK, scene.Length - ARRIVAL.HAND_BACK))
		barsIn = math.min(barsIn, 1 - home)
		local pose, poseFov = CameraController.ReturnPose(ownLookAt(scene))
		if pose then
			eye, look = podViews.Turn(scene.Frame, eye, look, pose, home)
			fov += (poseFov - fov) * home
		end
	end
	scene.Focus.FocusDistance = (look - eye).Magnitude

	local n = os.clock()
	local wander = math.rad(Tune.HANDHELD_DEGREES)
	local drift = CFrame.Angles(math.noise(n * 0.7, 1.3) * wander, math.noise(n * 0.6, 7.1) * wander, 0)
	local shake = scene.Jolt * scene.Jolt
	if scene.Kind == "Extraction" and elapsed >= scene.Beats.LIFT then
		shake = math.max(shake, Tune.LIFT_SHAKE * 0.3)
	end
	local kick = CFrame.new((math.random() - 0.5) * shake * 0.4, (math.random() - 0.5) * shake * 0.4, 0)
		* CFrame.Angles((math.random() - 0.5) * shake * 0.04, (math.random() - 0.5) * shake * 0.04, 0)
	local view = CFrame.lookAt(eye, look) * (drift * kick):Lerp(CFrame.identity, home)
	local viewFov = fov + scene.Jolt * Tune.JOLT_FOV * (1 - home)
	if show and elapsed < scene.Beats.SHOT_AWAY then
		-- Its own lens, held by nobody's hand: what shakes it is the scene's.
		local lens, lensFov = Farewell.Lens(show)
		if lens then
			view, viewFov = lens, podViews.FovOn(lensFov, camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1))
			-- Where the effects' budget looks from (fxBudget).
			camera.Focus = lens * CFrame.new(0, 0, -Tune.LENS_FOCUS)
		end
	end
	bars(barsIn)

	local isOver = elapsed >= scene.Length or skipFade >= 1
	if isOver and not scene.IsEnding then
		scene.IsEnding = true
		task.defer(finish, scene)
	end
	return view, viewFov
end

-- The letterbox's bars as drawn, each a share of the screen's height (the skip plate rides the bottom one).
local function barShare(): number
	return sceneBar.Share(Tune.BARS) * (1 - (1 - bars()) ^ 3)
end

-- ============================== A rest's pods

-- The view's answer to a pod's landing or lift-off in the world, by how near the camera is.
local function feel(at: Vector3, strength: number)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.CFrame.Position - at).Magnitude
	local share = 1 - math.clamp((distance - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
	if share > 0 then CameraController.Shake(Tune.SHAKE * strength * share, 0.4, Tune.SHAKE_SECONDS) end
end

-- A prompt of the pod's: `text` lettered, `sub` the line under it ("" for none: the plate centres `text`).
local function newPrompt(name: string, text: string, sub: string, parent: Instance): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = text
	prompt.ObjectText = sub
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	-- X and the face buttons are abilities and the jump; the stick's press is free.
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonL3
	prompt.HoldDuration = Tune.PROMPT_HOLD
	prompt.MaxActivationDistance = Tune.PROMPT_REACH
	-- The pod's own parts take no ray (CanQuery off), so they never hide its prompts.
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.Enabled = false
	prompt.Parent = parent
	return prompt
end

local function anchorAt(name: string, at: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CFrame = CFrame.new(at)
	part.Parent = Workspace
	return part
end

-- The tip over the pod while one of its prompts is up (EXTRACT at its door, SEND IT BACK at its lever, which is KEEP
-- GOING): what that choice pays and how many of the squad chose it (RestController.ChoiceTip), the rest's choices
-- said where they are made.
local function tellChoice(rest: TRestPod)
	local choice = if rest.IsExtractShown then EChoices.Extract elseif rest.IsSendShown then EChoices.Continue else nil
	local info = if choice then RestController.ChoiceTip(choice) else nil
	local over = Tune.TIP_MIDDLE
	nearTip.Set(
		"Pod",
		if info then { Info = info, At = rest.Pod.At.Position + Vector3.yAxis * over, Around = over } else nil
	)
end

-- This player's own pod's prompts: EXTRACT and GET OUT at its door, SEND IT BACK on its lever.
local function addPrompts(rest: TRestPod)
	local frame = rest.Pod.At
	local door = anchorAt("PodDoorPrompt", frame * dropPodRig.Points.DoorPrompt)
	local lever = anchorAt("PodLeverPrompt", frame * dropPodRig.Points.LeverPrompt)
	rest.Anchor, rest.Lever = door, lever
	local bonus = math.floor(RestCore.ExtractBonus(RestController.Bosses()) * 100 + 0.5)
	local mission = MissionsController.State
	local prize = if mission.IsDone then mission.Gems else 0
	-- What it pays, on the line under EXTRACT after a Gem; words alone for no pay.
	local gains = {}
	if prize > 0 then table.insert(gains, `+{prize}`) end
	if bonus > 0 then table.insert(gains, `+{bonus}%`) end
	local isPaid = #gains > 0
	local pays = if isPaid then table.concat(gains, "  ") else Translate.Mark("NO BONUS GEMS")
	PromptController.Draw(PodCore.PROMPT_EXTRACT, EIcons.GemChest, {
		Around = 0,
		SubLead = if isPaid then EIcons.Gem else nil,
	})
	local extract = newPrompt(PodCore.PROMPT_EXTRACT, escapeWords.Leave(), pays, door)
	local out = newPrompt(PodCore.PROMPT_GET_OUT, Translate.Mark("GET OUT"), "", door)
	local send = newPrompt(PodCore.PROMPT_SEND_BACK, Translate.Mark("SEND IT BACK"), "", lever)
	rest.ExtractPrompt, rest.OutPrompt, rest.SendPrompt = extract, out, send
	padPrompt.SetPod("RestPod", frame.Position, PodCore.PROMPT_REACH)
	extract.Triggered:Connect(function()
		ClientNetworkRest.Choose.Fire(EChoices.Extract)
	end)
	out.Triggered:Connect(function()
		ClientNetworkRest.Choose.Fire(EChoices.None)
	end)
	send.Triggered:Connect(function()
		ClientNetworkRest.Choose.Fire(EChoices.Continue)
	end)
	extract.PromptShown:Connect(function()
		rest.IsExtractShown = true
		tellChoice(rest)
	end)
	extract.PromptHidden:Connect(function()
		rest.IsExtractShown = false
		tellChoice(rest)
	end)
	send.PromptShown:Connect(function()
		rest.IsSendShown = true
		tellChoice(rest)
	end)
	send.PromptHidden:Connect(function()
		rest.IsSendShown = false
		tellChoice(rest)
	end)
end

local function removePrompts(rest: TRestPod)
	if rest.Anchor then rest.Anchor:Destroy() end
	if rest.Lever then rest.Lever:Destroy() end
	-- Only this player's own pod has prompts.
	if rest.ExtractPrompt then padPrompt.ClearPod("RestPod") end
	rest.Anchor, rest.Lever = nil, nil
	rest.ExtractPrompt, rest.OutPrompt, rest.SendPrompt = nil, nil, nil
	rest.IsExtractShown, rest.IsSendShown = false, false
	tellChoice(rest)
end

-- Whether this player stands free by their open pod with the choice still theirs to make.
local function isChoosing(rest: TRestPod): boolean
	if rest.IsBoarded or rest.SentAt or rest.Rider then return false end
	return RestController.IsUp() and dropPodShow.IsOpenAt(rest.Pod, os.clock())
end

-- A mark over its door (EXTRACT, the card's green and picture) and one over its lever (SEND IT BACK, the KEEP GOING
-- card's pink and picture), so the choices are found where they are made. Each shows while the choice is
-- open and folds into its own prompt as that comes up; only the door's pins to the screen's edge (the lever's would
-- pin on top of it).
local function addMarks(rest: TRestPod)
	local pod = rest.Pod
	EdgeMarkController.Add(Marks.Door, {
		Picture = EIcons.GemChest,
		Accent = Palette.Green,
		Where = function(): Vector3?
			return pod.At * Tune.DOOR_MARK
		end,
		IsWanted = function(): boolean
			return isChoosing(rest) and not rest.IsExtractShown
		end,
		ShowFrom = 0,
		Height = Tune.DOOR_MARK.Y,
	})
	EdgeMarkController.Add(Marks.Lever, {
		Picture = EIcons.WaveFlag,
		Accent = Palette.Pink,
		Where = function(): Vector3?
			return pod.At * Tune.LEVER_MARK
		end,
		IsWanted = function(): boolean
			return isChoosing(rest) and not rest.IsSendShown
		end,
		ShowFrom = 0,
		IsPinnable = false,
	})
end

-- The marks and the way end as the choice went (`chosen` a Marks key; nil: the rest is over): the mark chosen taken
-- (its flash and ring), the other simply gone; sat in, the way pours in at the door and is kept for getting out again.
local function endChoice(rest: TRestPod, chosen: string?)
	if rest.Owner ~= LocalPlayer then return end
	EdgeMarkController.End(Marks.Door, if chosen == Marks.Door then "Done" else "Gone")
	EdgeMarkController.End(Marks.Lever, if chosen == Marks.Lever then "Done" else "Gone")
	local guide = rest.Guide
	if not guide then return end
	if chosen == Marks.Door then
		podGuide.Pour(guide)
		return
	end
	podGuide.Destroy(guide)
	rest.Guide = nil
end

local function selfFeet(): Vector3?
	local root = selfRoot
	return if root then root.Position else nil
end

-- This player's view and gun while they sit in their pod, or given back.
local function holdSeat(rest: TRestPod?)
	local isSeated = rest ~= nil
	if isSeatHeld == isSeated then return end
	isSeatHeld = isSeated
	WeaponController.SetMounted("Pod", isSeated)
	if not rest then
		CameraController.Seat(nil)
		return
	end
	-- From where the view is, at rest, onto the window while the body walks there: a seat's own ease leaves at full
	-- speed.
	local window = rest.Pod.At * dropPodRig.Points.Window
	local camera = Workspace.CurrentCamera.CFrame
	local from = camera.Position + camera.LookVector * Tune.SEAT_DISTANCE
	local since = os.clock()
	CameraController.Seat({
		Focus = function(): Vector3
			local share = math.min((os.clock() - since) / Tune.SEAT_GLIDE, 1)
			return from:Lerp(window, share * share * (3 - 2 * share))
		end,
		Offset = Vector3.zero,
		Distance = Tune.SEAT_DISTANCE,
	})
end

-- The arrows to anything else go round the pods standing (navRoute).
local function blockPods()
	local boxes: { navRoute.TBox } = {}
	for _, rest in restPods do
		table.insert(boxes, { Frame = rest.Pod.At, HalfX = Tune.WAY_HALF, HalfZ = Tune.WAY_HALF })
	end
	navRoute.Block("Pods", if boxes[1] then boxes else nil)
end

local function freeRest(rest: TRestPod, shouldKeepPod: boolean)
	if rest.Owner == LocalPlayer then holdSeat(nil) end
	endChoice(rest, nil)
	removePrompts(rest)
	if rest.Walk then
		WalkIn.Drop(rest.Walk)
	elseif rest.Rider then
		Riders.Destroy(rest.Rider)
		if rest.Owner == LocalPlayer then WalkIn.Hold(nil) end
	end
	rest.Rider, rest.Walk = nil, nil
	if not shouldKeepPod then dropPodShow.Destroy(rest.Pod) end
	restPods[rest.Owner] = nil
	blockPods()
end

local function clearRest()
	for _, rest in restPods do
		freeRest(rest, false)
	end
end

-- `rest`'s copy has the body from here: it goes up the ramp and sits, and the pod shuts on it.
local function sitDown(rest: TRestPod, from: number)
	rest.Walk = nil
	rest.SitsAt = os.clock() + podClips.CLIPS.GetIn.Seconds - from
	dropPodShow.Shut(rest.Pod, rest.SitsAt + Tune.SHUT_AFTER_SIT)
	-- Facing out, as it will get up.
	if rest.Owner == LocalPlayer then WalkIn.Hold(PodCore.FootRoot(rest.Pod.At).LookVector) end
end

-- `rest`'s owner gets in: their body walks to the ramp, and its copy goes on from there.
local function board(rest: TRestPod)
	if rest.IsBoarded then return end
	rest.IsBoarded = true
	rest.OutAt, rest.FreeAt = nil, nil
	rest.SitsAt = math.huge
	local body = rest.Owner.Character
	if body and not rest.Rider then
		rest.Walk = WalkIn.Start(rest.Owner, body, rest.Pod.At, function()
			sitDown(rest, PodCore.GET_IN_FROM)
		end)
		rest.Rider = if rest.Walk then rest.Walk.Rider else nil
	end
	local rider = rest.Rider
	if rider then Riders.Warm(rider, { "Seat", "GetOut", "Ride" }) end
	-- Nobody to see walk in (no body here to copy): it shuts all the same. One still climbing out when it is asked
	-- back in is sat again by its own copy.
	if not rest.Walk then
		if rider then
			rider.Clip = nil
			Riders.Play(rider, "GetIn")
		end
		sitDown(rest, 0)
	end
	if rest.Owner == LocalPlayer then holdSeat(rest) end
	endChoice(rest, Marks.Door)
end

-- `rest`'s owner gets out again: the pod opens, their copy walks out, and their own body takes over at the ramp's foot.
-- Asked for on the way to the ramp, they simply stand where they are; past it, it sits down first (one clip into the
-- next) and the door never shuts.
local function unboard(rest: TRestPod)
	if not rest.IsBoarded then return end
	rest.IsBoarded = false
	local walk = rest.Walk
	-- The server had it at the ramp already: in it goes, and out again as any other.
	if walk and walk.Root.Anchored then WalkIn.Take(walk) end
	walk = rest.Walk
	if walk then
		WalkIn.Drop(walk)
		rest.Walk, rest.Rider = nil, nil
		if rest.Owner == LocalPlayer then
			holdSeat(nil)
			addMarks(rest)
		end
		return
	end
	local clock = os.clock()
	if clock < rest.SitsAt + Tune.SHUT_AFTER_SIT then
		rest.Pod.ShutAt = nil
	else
		dropPodShow.Open(rest.Pod, clock)
	end
	rest.OutAt = math.max(clock + PodCore.GET_OUT_DELAY, rest.SitsAt)
	rest.FreeAt = rest.OutAt + podClips.CLIPS.GetOut.Seconds
	-- Back to choosing: the marks come again once they stand free (isChoosing).
	if rest.Owner == LocalPlayer then addMarks(rest) end
end

-- `rest` is sent back empty: its lever pulled, it shuts and leaves.
local function sendBack(rest: TRestPod)
	if rest.SentAt then return end
	local clock = os.clock()
	rest.SentAt = clock
	dropPodShow.Shut(rest.Pod, clock + Tune.LEVER_SECONDS)
	dropPodShow.Lift(rest.Pod, clock + Tune.LEAVE_AFTER_LEVER)
	SoundsCore.PlayWorldNamed("Events", "DropPodLever", rest.Pod.At * dropPodRig.Points.LeverPrompt)
	removePrompts(rest)
	endChoice(rest, Marks.Lever)
end

-- A pod falls for `owner` at `frame`.
local function addRest(owner: Player, frame: CFrame, landAt: number)
	local old = restPods[owner]
	if old then freeRest(old, false) end
	local pod = dropPodShow.New(frame, landAt, nameOf(owner))
	if not pod then return end
	pod.Feel = feel
	dropPodShow.Open(pod, math.max(landAt, os.clock()) + Tune.REST_OPEN_AFTER)
	local rest: TRestPod = {
		Owner = owner,
		Pod = pod,
		Rider = nil,
		IsBoarded = false,
		Walk = nil,
		SitsAt = 0,
		OutAt = nil,
		FreeAt = nil,
		SentAt = nil,
		Lit = -1,
		Anchor = nil,
		Lever = nil,
		ExtractPrompt = nil,
		OutPrompt = nil,
		SendPrompt = nil,
		IsExtractShown = false,
		IsSendShown = false,
		Guide = nil,
	}
	restPods[owner] = rest
	if owner ~= LocalPlayer then return end

	addPrompts(rest)
	addMarks(rest)
	local guide = podGuide.New(pod.At, pod.At * Tune.GUIDE_POUR, Palette.Green, Tune.GUIDE_PALE, selfFeet)
	-- Never over the arrows to the boss's chest.
	guide.Row = podGuide.Row
	rest.Guide = guide
end

-- Puts this player out from under a pod come down where they stand (a map with places of its own for them drops it there
-- whoever is on it).
local function clearFoot(at: Vector3)
	local root = selfRoot
	if not root or root.Anchored then return end
	local flat = (root.Position - at) * Vector3.new(1, 0, 1)
	if flat.Magnitude >= Tune.CLEAR_OUT or math.abs(root.Position.Y - at.Y) > 10 then return end
	local away = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.xAxis
	root.CFrame += away * (Tune.CLEAR_OUT - flat.Magnitude)
end

-- One frame of a rest's pod: its moves, its lights as the rest's timer, its rider and its prompts.
local function stepRest(rest: TRestPod, clock: number, dt: number)
	local pod = rest.Pod
	local wasLanded = pod.IsLanded
	dropPodShow.Step(pod, clock, dt)
	if pod.IsLanded and not wasLanded then clearFoot(pod.At.Position) end
	if pod.IsGone then
		freeRest(rest, false)
		return
	end

	-- Its ring of lights is the rest's timer; its walls say what it holds.
	local isOpen = pod.IsLanded and pod.OpenAt ~= nil and clock >= pod.OpenAt
	if isOpen and not pod.LiftAt then
		local lit = if RestController.IsUp()
			then PodCore.LightsLit(RestController.SecondsShown(), RestController.TotalSeconds)
			else 0
		local slit = if rest.IsBoarded
			then Colors.Boarded
			elseif lit <= Tune.LAST_LIGHTS then Colors.Leaving
			else Colors.Ready
		dropPodShow.Timer(pod, lit, slit)
		if rest.Lit > lit and rest.Owner == LocalPlayer then
			-- A light goes out: lower each time, as the strips climb coming on.
			SoundsCore.PlayWorldClimb("Events", "PodCharge", pod.At * dropPodRig.Points.Middle, 0.7 + 0.04 * lit)
		end
		rest.Lit = lit
	end
	if rest.SentAt then dropPodRig.Lever(pod.Rig, span(clock, rest.SentAt, Tune.LEVER_SECONDS)) end

	local rider = rest.Rider
	if rider and not rest.Walk then
		if rest.IsBoarded then
			if rider.Clip == "GetIn" and Riders.IsDone(rider) then Riders.Play(rider, "Seat") end
		elseif rest.OutAt and clock >= rest.OutAt then
			Riders.Play(rider, "GetOut")
		end
		-- On the pod's spot: one still climbing out as it leaves stands on the floor, never goes up with it.
		Riders.Step(rider, PodCore.SeatRoot(pod.At))
		-- The real body goes as its copy comes, never a frame before.
		if rider.IsUp then Riders.Hide(rider, true) end
		if rest.FreeAt and clock >= rest.FreeAt and isOutOfSeat(rider, rest.FreeAt + Tune.FREE_WAIT) then
			rest.Rider = nil
			rest.OutAt, rest.FreeAt = nil, nil
			handBack(rider, pod.At)
			if rest.Owner == LocalPlayer then holdSeat(nil) end
		end
	end

	if rest.Owner ~= LocalPlayer or not rest.ExtractPrompt then return end
	local guide = rest.Guide
	if guide then podGuide.SetShown(guide, selfRoot ~= nil and isChoosing(rest)) end
	local canUse = dropPodShow.IsOpenAt(pod, clock) and RestController.IsUp() and not rest.SentAt
	local isOut = not rest.IsBoarded and rest.Rider == nil
	-- Standing at their weapon pad, its prompt comes first (padPrompt).
	local canChoose = canUse and isOut and not padPrompt.IsInReach
	local extract, out, send = rest.ExtractPrompt, rest.OutPrompt, rest.SendPrompt
	if extract and extract.Enabled ~= canChoose then extract.Enabled = canChoose end
	if send and send.Enabled ~= canChoose then send.Enabled = canChoose end
	-- The door's prompt lets them out from their first step in, and no more once the time is up (RestService).
	local canLeave = rest.IsBoarded and RestController.IsUp() and RestController.SecondsShown() > 0 and rider ~= nil
	if out and out.Enabled ~= canLeave then out.Enabled = canLeave end
end

-- ============================== Starting a scene

local function newScene(kind: string, frame: CFrame, length: number, isMine: boolean): TScene
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "PodGrade"
	grade.Saturation = Tune.SATURATION
	grade.Contrast = Tune.CONTRAST
	grade.TintColor = Tune.TINT
	grade.Parent = Lighting
	local focus = Instance.new("DepthOfFieldEffect")
	focus.Name = "PodFocus"
	focus.InFocusRadius = Tune.FOCUS_RADIUS
	focus.NearIntensity = Tune.NEAR_BLUR
	focus.FarIntensity = Tune.FAR_BLUR
	focus.Parent = Lighting

	return {
		Kind = kind,
		Frame = frame,
		StartedAt = os.clock(),
		Length = length,
		Clock = 0,
		Actors = {},
		Done = {},
		Jolt = 0,
		Grade = grade,
		Focus = focus,
		Path = nil,
		Follow = nil,
		SkippedAt = nil,
		CutAt = nil,
		IsEnding = false,
		IsMine = isMine,
		Beats = Timeline.EXTRACTION,
		IsCave = bore.HasRoof(),
		Show = nil,
		IsWatched = false,
	}
end

-- The skip plate stands where a letterbox's bar would have it, for whoever has none.
local function plateShare(): number
	return sceneBar.Share(Tune.BARS)
end

local function start(scene: TScene)
	playing = scene
	runFree(true)
	if scene.IsWatched then
		BodyPoseController.RunThroughHold(true)
		CutsceneController.Begin(plateShare)
		return
	end
	black(1)
	isHeld(false)
	isOverlayUp(false)
	hideCard()
	PodController.IsPlaying(true)
	-- The bodies it hands back move on while it holds the match: drawing their guns, their glides easing in.
	BodyPoseController.RunThroughHold(true)
	CutsceneController.Begin(barShare)
	DialogueController.Begin(barShare)
	UiFade.SetHidden(true)
	CameraController.Script(cameraStep)
end

local function framesOf(pods: { { At: Vector3, Yaw: number } }): { CFrame }
	local frames = table.create(#pods)
	for i, pod in pods do
		frames[i] = PodCore.Frame(pod.At, pod.Yaw)
	end
	return frames
end

-- The squad already stands at pods it saw come down in the scene before (a mission's opening): they stand there, and leave
-- as the black lifts off each player's own view, which looks toward `lookAt` (stepSeen).
local function landSeen(players: { Player }, frames: { CFrame }, lookAt: Vector3)
	leavingSince = os.clock()
	for i, player in players do
		local pod = if frames[i] then dropPodShow.New(frames[i], -math.huge, nameOf(player)) else nil
		if not pod then continue end
		dropPodShow.Stand(pod, 0)
		dropPodShow.Shut(pod, 0)
		dropPodShow.Lift(pod, Tune.SEEN_LIFT + (i - 1) * 0.12)
		table.insert(leaving, pod)
	end
	if #leaving > 0 then runFree(true) end

	local own = table.find(players, LocalPlayer)
	-- This client moves its own body (handBack): the server's word may come after the view is given back, which would then
	-- look from where the body was.
	local root = selfRoot
	if own and frames[own] and root then
		local at = PodCore.FootRoot(frames[own]).Position
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.lookAt(at, Vector3.new(lookAt.X, at.Y, lookAt.Z))
	end
	seen = { LookAt = lookAt, Pod = if own then frames[own] else nil, Until = os.clock() + Tune.SEEN_WAIT }
	-- Under the black: the scene may have given the camera back already, behind a body not stood here yet.
	black(1)
	isHeld(true)
	heldUntil = math.huge
	local camera = Workspace.CurrentCamera
	CameraController.Script(function()
		return camera.CFrame, camera.FieldOfView
	end)
end

-- The view and the HUD given back once this player's body is at its pod here.
local function stepSeen()
	local landing = seen
	if not landing then return end
	local root, pod = selfRoot, landing.Pod
	local isThere = not pod or root and (root.Position - pod.Position).Magnitude < Tune.SEEN_NEAR
	if not isThere and os.clock() < landing.Until then return end

	seen = nil
	local at = landing.LookAt
	CameraController.Script(nil, if root then Vector3.new(at.X, root.Position.Y, at.Z) else at)
	isHeld(false)
	UiFade.SetHidden(false)
	endedAt = os.clock()
	isOverlayUp(true)
end

local function beginArrival(players: { Player }, pods: { { At: Vector3, Yaw: number } }, lookAt: Vector3?)
	if playing then finish(playing) end
	PodController.OnTaking:Fire()
	for _, pod in leaving do
		dropPodShow.Destroy(pod)
	end
	table.clear(leaving)
	clearRest()

	local frames = framesOf(pods)
	if lookAt then
		landSeen(players, frames, lookAt)
		return
	end
	local scene =
		newScene("Arrival", podViews.Frame(frames), PodCore.ARRIVAL_SECONDS, table.find(players, LocalPlayer) ~= nil)
	local jolt = function(_: Vector3, strength: number)
		scene.Jolt = math.max(scene.Jolt, Tune.JOLT * strength)
	end
	for i, player in players do
		local frame = frames[i]
		if not frame then continue end
		local landAt = Timeline.LandAt(i, #players)
		local pod = dropPodShow.New(frame, landAt, nameOf(player))
		if not pod then continue end
		pod.Feel = jolt
		dropPodShow.Open(pod, landAt + ARRIVAL.OPEN_AFTER)
		dropPodShow.Timer(pod, PodCore.LIGHTS, Colors.Ready)
		dropPodShow.Shut(pod, ARRIVAL.SHUT)
		dropPodShow.Lift(pod, ARRIVAL.LIFT + (i - 1) * 0.12)
		local body = player.Character
		local rider = if body then Riders.Build(player, body, PodCore.SeatRoot(frame)) else nil
		if rider then Riders.Warm(rider, { "Ride", "Impact", "Seat", "GetOut" }) end
		table.insert(scene.Actors, {
			Player = player,
			Pod = pod,
			Rider = rider,
			LandAt = landAt,
			IsHandedOver = false,
		})
	end

	local viewport = Workspace.CurrentCamera.ViewportSize
	local path = Shots.Arrival(
		scene.Frame,
		frames,
		viewport.X / math.max(viewport.Y, 1),
		function(i: number, clock: number)
			return dropPodShow.FallAt(frames[i], Timeline.LandAt(i, #players), clock)
		end
	)
	local first = path.Shots[1]
	scene.Path = path
	scene.Follow = cameraPath.From(first.Eye.Values[1], first.Look.Values[1], first.Fov.Values[1], 0)
	start(scene)
end

-- The copy sitting in `player`'s rest pod, the pod itself gone (its scene stands its own there).
local function takeRest(player: Player): Riders.TRider?
	local rest = restPods[player]
	if not rest then return nil end
	-- One still walking to it is given a copy sat in the scene's (nil).
	local rider = if rest.Walk then nil else rest.Rider
	if not rest.Walk then rest.Rider = nil end
	freeRest(rest, false)
	-- Its copy goes on in the scene: the body is given back here, no pod of its own left to do it.
	if rider and player == LocalPlayer then WalkIn.Hold(nil) end
	return rider
end

-- The lift-off with Bravo's four in it: everybody going home (`isHome`), or seen off by them.
local function beginFarewell(players: { Player }, frames: { CFrame }, isHome: boolean)
	local own = table.find(players, LocalPlayer)
	local before = {}
	for _, player in players do
		local rider = takeRest(player)
		if rider then table.insert(before, rider) end
	end
	local length = if isHome then PodCore.HOME_LEAD_SECONDS + PodCore.HOME_SECONDS else PodCore.EXTRACTION_SECONDS
	local scene = newScene("Extraction", podViews.Frame(frames), length, own ~= nil)
	scene.Beats = if isHome then Timeline.HOME else Timeline.SEE_OFF
	scene.IsWatched = not isHome and not own
	-- Its light is the mission's own evening.
	scene.Grade.Enabled, scene.Focus.Enabled = false, false
	local function onShown()
		MissionsController.SetBravoHidden(true)
	end
	if isHome then
		-- Told from the first seat, which is this player's.
		local cast = table.clone(players)
		if own then table.insert(cast, 1, table.remove(cast, own) :: Player) end
		scene.Show = Farewell.Home(cast, before, onShown)
	else
		local show = Farewell.SeeOff(players, frames, before, own ~= nil, MissionsController.BravoBody, onShown)
		scene.Show = show
		for i, player in players do
			local pod = show.Pods[`L{i}`]
			if not pod then continue end
			table.insert(
				scene.Actors,
				{ Player = player, Pod = pod, Rider = nil, LandAt = -math.huge, IsHandedOver = false }
			)
		end
	end
	start(scene)
end

local function beginExtraction(
	players: { Player },
	pods: { { At: Vector3, Yaw: number } },
	bravoPods: { { At: Vector3, Yaw: number } },
	isSeenOff: boolean
)
	if playing then finish(playing) end
	PodController.OnTaking:Fire()
	local frames = framesOf(pods)
	local isHome = #bravoPods > 0
	if (isHome or isSeenOff) and Farewell.CanShow() then
		beginFarewell(players, frames, isHome)
		return
	end
	-- They have gone home all the same.
	if isHome then MissionsController.ClearBravo() end
	local scene = newScene(
		"Extraction",
		podViews.Frame(frames),
		PodCore.EXTRACTION_SECONDS,
		table.find(players, LocalPlayer) ~= nil
	)
	local jolt = function(_: Vector3, strength: number)
		scene.Jolt = math.max(scene.Jolt, Tune.JOLT * strength)
	end
	local beats = Timeline.ExtractionFor(#players, scene.IsCave)
	scene.Beats = beats
	-- A scene's clock starts at 0: a pod that stood in the world is one that has always stood here.
	for i, player in players do
		local frame = frames[i]
		if not frame then continue end
		local rider = takeRest(player)
		local pod = dropPodShow.New(frame, -math.huge, nameOf(player))
		if not pod then
			if rider then Riders.Destroy(rider) end
			continue
		end
		pod.Feel = jolt
		pod.LightsShown = PodCore.LIGHTS
		dropPodShow.Timer(pod, PodCore.LIGHTS, Colors.Boarded)
		dropPodShow.Lift(pod, beats.LIFT + (i - 1) * beats.STAGGER, beats.LIFT_ACCEL, math.huge)
		local body = player.Character
		if not rider and body then rider = Riders.Build(player, body, PodCore.SeatRoot(frame)) end
		table.insert(scene.Actors, {
			Player = player,
			Pod = pod,
			Rider = rider,
			LandAt = -math.huge,
			IsHandedOver = false,
		})
	end
	start(scene)
end

-- After the arrival: the pods shut, lift off and leave while the run begins.
local function stepLeaving(dt: number)
	if #leaving == 0 then return end
	local clock = os.clock() - leavingSince
	for index = #leaving, 1, -1 do
		local pod = leaving[index]
		dropPodShow.Step(pod, clock, dt)
		if pod.IsGone then
			dropPodShow.Destroy(pod)
			table.remove(leaving, index)
		end
	end
	if #leaving == 0 and not playing then runFree(false) end
	upgradePodFx.Step(TimeCore.TimeScale)
	meteorFx.Step(TimeCore.TimeScale)
	boreFx.Step(TimeCore.TimeScale)
end

local function stepRests(dt: number)
	if next(restPods) == nil then return end
	local clock = os.clock()
	for _, rest in table.clone(restPods) do
		stepRest(rest, clock, dt)
	end
	upgradePodFx.Step(TimeCore.TimeScale)
	meteorFx.Step(TimeCore.TimeScale)
	boreFx.Step(TimeCore.TimeScale)
end

-- The hold over with no arrival (a scene that never came): the black lifts as after a scene.
local function release()
	if not isHeld() then return end
	isHeld(false)
	if playing then return end
	endedAt = os.clock()
	isOverlayUp(true)
	UiFade.SetHidden(false)
end

-- The tutorial's intro has the screen in the arrival's place, out of a black of its own: the hold ends unseen. Left to
-- run out, it covered the intro's first seconds and then put the HUD up over it.
function PodController.EndHold()
	if not isHeld() then return end
	isHeld(false)
	if not playing then black(0) end
end

-- The black again, until the arrival begins: a mission's opening is over and the pods come out of it.
function PodController.HoldBlack()
	if playing then return end
	black(1)
	isHeld(true)
	heldUntil = os.clock() + Tune.HOLD_SECONDS
	UiFade.SetHidden(true)
end

-- The run began without this player: the black gives way to their own view, with no arrival to wait for.
local function takeOver()
	if not MatchController.HasNoArrival or not isHeld() or playing then return end
	PodController.OnTaking:Fire()
	release()
end

-- After a scene: the black lifts off the player's own view and the bars slide away.
local function stepAfter()
	if not isOverlayUp() then return end
	local u = (os.clock() - endedAt) / Tune.FADE_BACK
	if u >= 1 then
		black(0)
		bars(0)
		isOverlayUp(false)
		return
	end
	black(math.min(black(), 1 - u))
	bars(math.min(bars(), 1 - u))
end

-- ============================== The overlay ==============================

local function overlay()
	local function bar(isTop: boolean)
		return create("Frame")({
			Name = if isTop then "Top" else "Bottom",
			AnchorPoint = Vector2.new(0, if isTop then 0 else 1),
			Position = UDim2.fromScale(0, if isTop then 0 else 1),
			Size = function()
				return UDim2.fromScale(1, barShare())
			end,
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			ZIndex = 8,
		})
	end

	-- Laid out at 1080 and scaled to the screen about its middle.
	local scaled = create("Frame")({
		Name = "Scaled",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = HudScreen.Fill,
		BackgroundTransparency = 1,
		ZIndex = 9,
		create("UIScale")({ Scale = HudScreen.Scale }),
	})

	return create("ScreenGui")({
		Name = "PodScene",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = 50,
		Enabled = function()
			return PodController.IsPlaying() or isOverlayUp() or isCardUp() or isHeld()
		end,
		bar(true),
		bar(false),
		create("Frame")({
			Name = "Black",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = function()
				return 1 - black()
			end,
			BorderSizePixel = 0,
			ZIndex = 10,
		}),
		scaled,
	})
end

MatchController.OnChanged:Connect(tellCard)

MatchController.OnChanged:Connect(takeOver)

ServerNetworkCutscenes.Arrival.On(beginArrival)

ServerNetworkCutscenes.Extraction.On(beginExtraction)

ServerNetworkCutscenes.Extracted.On(
	function(runGems: number, bonus: number, share: number, mission: number, pieceId: number, snacks: number)
		paid.RunGems = runGems
		paid.Bonus = bonus
		paid.Share = share
		paid.Mission = mission
		paid.PieceId = pieceId
		paid.Snacks = snacks
		-- Read as it pays, before a whole squad home ends the run and its mission with it.
		paid.IsMissionLeft = mission <= 0 and MissionsController.IsUndone()
	end
)

ServerNetworkRest.Pods.On(function(players: { Player }, pods: { { At: Vector3, Yaw: number } })
	local landAt = os.clock() + PodCore.REST_FALL_SECONDS
	for i, player in players do
		local pod = pods[i]
		if pod then addRest(player, PodCore.Frame(pod.At, pod.Yaw), landAt) end
	end
	blockPods()
end)

-- The mission done in the rest itself (a crystal shot down in it): EXTRACT's tip drops its warning, KEEP GOING's
-- says what dying loses.
MissionsController.OnDone:Connect(function()
	local own = restPods[LocalPlayer]
	if own then tellChoice(own) end
end)

RestController.OnChoice:Connect(function(player: Player, choice: number)
	-- The squad's count on this player's own choice's tip.
	local own = restPods[LocalPlayer]
	if own then tellChoice(own) end
	local rest = restPods[player]
	if not rest then return end
	if choice == EChoices.Extract then
		board(rest)
	elseif choice == EChoices.None then
		unboard(rest)
	elseif choice == EChoices.Continue then
		sendBack(rest)
	end
end)

-- The rest is over: a pod nobody sits in shuts and leaves empty. The full ones wait for the lift-off's scene.
RestController.OnEnded:Connect(function()
	local clock = os.clock()
	for _, rest in restPods do
		removePrompts(rest)
		endChoice(rest, nil)
		if rest.IsBoarded or rest.SentAt then continue end
		rest.SentAt = clock
		-- The server waits for whoever is climbing out, by its own clock: a copy still at it here is waited for too.
		local shutAt = math.max(clock, rest.FreeAt or clock)
		dropPodShow.Shut(rest.Pod, shutAt)
		dropPodShow.Lift(rest.Pod, shutAt + Tune.LEAVE_AFTER_SHUT)
	end
end)

-- A new run (Studio's loop after everybody extracted) takes the panel and every pod down.
MatchController.OnMatchStarted:Connect(function()
	-- A run started over under a scene of the last one's whose camera the new run's own takes (the tutorial's intro):
	-- never stepped again, it stayed "playing", and the body could not walk for the whole run (TimeController).
	if playing then finish(playing) end
	hideCard()
	if not isHeld() then black(0) end
	clearRest()
end)

CutsceneController.OnSkipped:Connect(function()
	local scene = playing
	if not scene or scene.SkippedAt or scene.CutAt then return end
	-- An arrival already at its last beat is what a skip would cut to: it runs on.
	if scene.Kind == "Arrival" and scene.Clock >= ARRIVAL.SKIP_TO then
		CutsceneController.End()
		return
	end
	scene.SkippedAt = os.clock()
	DialogueController.End(true)
end)

PodController.OnPlayerDisconnected = function(player: Player)
	local rest = restPods[player]
	if rest then freeRest(rest, false) end
	-- Gone as the pods land: nobody steps out of theirs. A lift-off's are on their way out of the server.
	local scene = playing
	if not scene or scene.Kind ~= "Arrival" then return end
	for _, actor in scene.Actors do
		if actor.Player ~= player or not actor.Rider then continue end
		Riders.Destroy(actor.Rider)
		actor.Rider = nil
	end
end :: TPlayerEvents.OnPlayerDisconnected

PodController.OnSelfCharacterAdded = function(character)
	selfRoot = character.HumanoidRootPart
end :: TCharacterEvents.OnCharacterAdded

PodController.OnSelfCharacterRemoving = function()
	selfRoot = nil
end

PodController.OnStart = function()
	-- Under the loading screen, so it lifts onto black and the arrival fades in from it.
	isHeld(true)
	black(1)
	UiFade.SetHidden(true)
	-- Its word may have come before this.
	takeOver()
	LoadingGate.OnLifted(function()
		heldUntil = os.clock() + Tune.HOLD_SECONDS
	end)
	PromptController.Draw(PodCore.PROMPT_GET_OUT)
	PromptController.Draw(PodCore.PROMPT_SEND_BACK, EIcons.WaveFlag)
	GamepadController.Screen({
		Name = "Extracted",
		IsOpen = isCardUp,
		First = GamepadController.FirstIn("Extracted", { "PlayAgain", "Lobby" }),
		Root = GamepadController.RootOf("Extracted"),
	})
	vide.mount(overlay, LocalPlayer:WaitForChild("PlayerGui"))
	RunService.PreRender:Connect(frameLabel("PodController", function(dt: number)
		stepSeen()
		if isHeld() and os.clock() >= heldUntil then release() end
		stepLeaving(dt)
		stepHanding()
		stepRests(dt)
		stepWatched()
		Riders.KeepHidden()
		stepAfter()
	end))
end

return Ignis.Register(PodController)
