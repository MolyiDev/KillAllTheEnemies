-- Rescue Bravo's group hug on this client (Missions.BravoHug, RestService): the squad and the four together before the
-- rest's pods come down, and GOOBER's photo of them. Utils/bravoHome/Hug is the scene; this is what goes round it: a
-- dip to black over whatever is on screen, the bodies built under it one a frame (the four, a copy of each player
-- there, whoever is watching at Reyes's shoulder, GOOBER, made ahead as the four are whole), the match out of the
-- picture while it plays (the crowd, everybody's own bodies, the mission's pieces, the HUD, the music), and the
-- player's own view given back under black as the pods come. The squad's hold skips it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local CutsceneController = require(script.Parent.CutsceneController)
local DialogueController = require(script.Parent.DialogueController)
local EnemiesController = require(script.Parent.EnemiesController)
local MatchController = require(script.Parent.MatchController)
local MissionsController = require(script.Parent.MissionsController)
local PodController = require(script.Parent.PodController)
local StoryScenesController = require(script.Parent.StoryScenesController)
-- Through PlayerScripts, the copy that runs (see HudController).
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local MusicController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.MusicController)
local Double = require(script.Parent.Parent.Utils.bravoHome.Double)
local Hug = require(script.Parent.Parent.Utils.bravoHome.Hug)
local Robot = require(script.Parent.Parent.Utils.bravoHome.Robot)
local bravoSquad = require(script.Parent.Parent.Utils.bravoSquad)
local clearView = require(script.Parent.Parent.Utils.clearView)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local sceneBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.sceneBar)
local fingerHands = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fingerHands)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local StoryScenesCore = require(ReplicatedStorage.Shared.Core.StoryScenesCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local bravoHug = require(ReplicatedStorage.Shared.Utils.bravoHug)

local ServerNetworkMissions = NetworkMeta.Server.Missions

local LocalPlayer = Players.LocalPlayer
local create = vide.create
local source = vide.source
local AWAY = CFrame.new(0, -600, 0)
-- The bars and the black under the dialogue (55) and the skip plate (60), as every scene's.
local ORDER = 50

local Tune = table.freeze({
	BARS = 0.1,
	-- The black off the scene's first picture, and off the player's own view after it (its bars slide away with it).
	FADE_IN = 0.25,
	FADE_BACK = 0.8,
	-- Frames a body is acted under the black before it is seen: a joint's Transform reaches its part one or two late.
	UNSEEN = 3,
	UNSEEN_STEP = 1 / 240,
	-- Bodies that never come (an avatar not fetched) are waited for this long, and the match given back with no scene.
	GIVE_UP = 3,
	-- The map's own music out from under the hug's, and back as that one rings out.
	MUSIC_DOWN_SECONDS = 0.4,
	MUSIC_UP_SECONDS = 3,
	-- GOOBER is made this long after the four are whole: their own scene is still playing.
	ROBOT_AFTER = 6,
	-- What stands within this of the ring's middle, and of GOOBER behind it, is out of the picture.
	RING_REACH = 15,
	ROBOT_REACH = 9,
	ROBOT_BEHIND = 15,
	-- Its picture has not been asked for in so many frames: another scene has the camera.
	LOST_FRAMES = 10,
	-- The view given back looks this high over where the pods come down.
	LOOK_HEIGHT = 6,
})

type TPhase = "Waiting" | "Closing" | "Building" | "Playing"
type TPlaying = {
	Players: { Player },
	At: Vector3,
	Phase: TPhase,
	-- os.clock its phase began at.
	Since: number,
	Folder: Folder,
	Troopers: { bravoSquad.TTrooper },
	Doubles: { [string]: Double.TDouble },
	-- How many of Players have been copied, or could not be.
	Copied: number,
	You: string?,
	Hug: Hug.THug?,
	-- Frames acted unseen.
	Unseen: number,
	View: clearView.TView,
	Shot: clearView.TShot,
	-- GOOBER's line stands over the print's paper, not in the bar under it.
	IsLineRaised: boolean,
	-- Frames since the camera last asked for its picture.
	Missed: number,
	SkippedAt: number?,
	-- os.clock it ran out at: it goes on under the black.
	OverAt: number?,
}

local ReunionController = {}

local playing: TPlaying? = nil
local isUp = source(false)
local black = source(0)
local bars = source(0)
-- os.clock the black began to lift off the player's own view at; nil with none.
local liftedAt: number? = nil
local robot: Robot.TRobot? = nil
-- os.clock GOOBER is made at, for a hug that will come.
local robotDueAt: number? = nil
-- What is left of the last one: bodies put away one a frame, and its effects run out.
local leftovers: { () -> () } = {}
local settling: Hug.THug? = nil
local screen: ScreenGui? = nil

local function barShare(): number
	return sceneBar.Share(Tune.BARS) * (1 - (1 - bars()) ^ 3)
end

local function dropRobot()
	robotDueAt = nil
	if robot then robot.Destroy() end
	robot = nil
end

-- ============================== The match out of the picture, and back

local function hideBodies()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then hiddenBodies.Hide(character) end
	end
end

local function showBodies()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and hiddenBodies.Is(character) then hiddenBodies.Show(character) end
	end
end

local function setMatchHidden(isHidden: boolean)
	EnemiesController.HideCrowd(isHidden)
	MissionsController.SetHidden(isHidden)
	StoryScenesController.SetBare(isHidden)
	UiFade.Cut(isHidden)
	if isHidden then
		hideBodies()
	else
		showBodies()
	end
end

-- Where the map keeps the pods' places, as the mission has moved them: what the player looks to as the view comes back.
local function podsAt(): Vector3?
	local arena = Workspace:FindFirstChild("Arena")
	local places = if arena then arena:FindFirstChild("Places") else nil
	local sum, count = Vector3.zero, 0
	for _, place in if places then places:GetChildren() else {} do
		if not place:IsA("PVInstance") or string.match(place.Name, "^%a+") ~= "Pod" then continue end
		sum += place:GetPivot().Position
		count += 1
	end
	if count == 0 then return nil end
	return sum / count
		+ (StoryScenesCore.ShopBy(MatchController.MapName) or Vector3.zero)
		+ Vector3.yAxis * Tune.LOOK_HEIGHT
end

-- ============================== Its end

local function putAway(scene: TPlaying)
	local hug = scene.Hug
	if hug then
		Hug.End(hug)
		settling = hug
	end
	for _, trooper in scene.Troopers do
		trooper.Root.CFrame = AWAY
		table.insert(leftovers, function()
			trooper.Model:Destroy()
		end)
	end
	for _, double in scene.Doubles do
		double.Model:PivotTo(AWAY)
		table.insert(leftovers, double.Destroy)
	end
	if robot then robot.Place(AWAY) end
	table.insert(leftovers, dropRobot)
	table.insert(leftovers, function()
		scene.Folder:Destroy()
	end)
end

-- Over here, under black: run out, skipped, never begun, or cut off by another scene.
local function finish(scene: TPlaying)
	if playing ~= scene then return end
	playing = nil
	putAway(scene)
	clearView.Release(scene.View, true)
	-- One that never got to black has taken nothing out.
	if scene.Phase == "Building" or scene.Phase == "Playing" then setMatchHidden(false) end
	MusicController.Duck(1, Tune.MUSIC_UP_SECONDS)
	CutsceneController.End()
	DialogueController.End(true)
	-- Never out of another scene's hands.
	if scene.Hug and scene.Missed < Tune.LOST_FRAMES then CameraController.Script(nil, podsAt()) end
	liftedAt = os.clock()
end

-- ============================== Its way in

-- A body more for it, one a frame; true once all of them are here.
local function build(scene: TPlaying): boolean
	if not robot then
		robot = Robot.New()
		robotDueAt = nil
		return false
	end
	if not bravoSquad.IsReady() then
		bravoSquad.Warm()
		return false
	end
	if #scene.Troopers < #TutorialCore.BRAVO then
		local trooper = bravoSquad.New(#scene.Troopers + 1, scene.Folder, AWAY, true)
		if trooper then table.insert(scene.Troopers, trooper) end
		return false
	end
	local player = scene.Players[scene.Copied + 1]
	if not player then return true end
	scene.Copied += 1
	local character = player.Character
	local double = if character then Double.New(character, scene.Folder) else nil
	if not double then return false end
	local name = `P{scene.Copied}`
	scene.Doubles[name] = double
	if player == LocalPlayer then scene.You = name end
	return false
end

-- Its cast out of the bodies here, whoever is watching first and the others by how tall what they wear on their head
-- is.
local function castOf(scene: TPlaying): (Hug.TCast?, { [string]: Model })
	local bodies: { [string]: Model } = {}
	local shoulders: { [string]: number } = {}
	local others: { string } = {}
	for index = 1, scene.Copied do
		local name = `P{index}`
		local double = scene.Doubles[name]
		if not double then continue end
		bodies[name], shoulders[name] = double.Model, double.Shoulder
		if name ~= scene.You then table.insert(others, name) end
	end
	-- One with no body of their own here sees it as the first of the others does.
	local you = scene.You or table.remove(others, 1)
	if not you then return nil, bodies end
	-- Its places are for a squad of four.
	while #others > 3 do
		table.remove(others)
	end
	table.sort(others, function(a, b)
		local tallA, tallB = scene.Doubles[a].Tall, scene.Doubles[b].Tall
		return if tallA == tallB then a < b else tallA > tallB
	end)
	return { You = you, Others = others, Shoulders = shoulders }, bodies
end

local function cameraStep(dt: number): (CFrame, number)
	local scene = playing
	local hug = if scene then scene.Hug else nil
	local camera = Workspace.CurrentCamera
	if not scene or not hug then return camera.CFrame, camera.FieldOfView end
	scene.Missed = 0
	local isUnseen = scene.Unseen < Tune.UNSEEN
	local frame, fov = Hug.Step(hug, if isUnseen then Tune.UNSEEN_STEP else dt)
	-- What its kits throw is thinned by how far it is from the focus, and the player stands somewhere else.
	camera.Focus = CFrame.new(hug.Stage.Origin * hug.Look)
	local shot = scene.Shot
	shot.Eye = frame.Position
	clearView.Step(scene.View, shot, dt, isUnseen)

	if hug.Snapshot.IsTaken and not scene.IsLineRaised then
		scene.IsLineRaised = true
		DialogueController.Begin(barShare, true)
	end
	if Hug.IsOver(hug) and not scene.OverAt then scene.OverAt = os.clock() end
	return frame, fov
end

local function play(scene: TPlaying, cast: Hug.TCast, bodies: { [string]: Model })
	local hug = Hug.New({
		At = scene.At,
		Folder = scene.Folder,
		Cast = cast,
		Bodies = bodies,
		Troopers = scene.Troopers,
		Robot = robot :: any,
		Screen = screen :: ScreenGui,
		Bar = sceneBar.Share(Tune.BARS),
	})
	scene.Hug = hug
	bars(1)
	DialogueController.Begin(barShare)
	-- It rings on past the scene, over the player's own view: only a skip stops it.
	Hug.Hear(hug, SoundsCore.PlayFlatNamed("Music", "HugMusic"))
	CameraController.Script(cameraStep, nil, true)
end

local function setPhase(scene: TPlaying, phase: TPhase)
	scene.Phase = phase
	scene.Since = os.clock()
end

-- ============================== Each frame

local function stepScene(scene: TPlaying)
	local now = os.clock()
	local gone = now - scene.Since
	local phase = scene.Phase
	if phase == "Waiting" then
		-- The boss's own ending is still on its last black here.
		if StoryScenesController.IsPlaying() or PodController.IsPlaying() then return end
		CutsceneController.Begin(barShare)
		MusicController.Duck(0, Tune.MUSIC_DOWN_SECONDS)
		liftedAt = nil
		isUp(true)
		setPhase(scene, "Closing")
		return
	end

	local skippedAt = scene.SkippedAt
	if phase == "Closing" then
		black(math.clamp(gone / bravoHug.IN, 0, 1))
		if gone < bravoHug.IN then return end
		setMatchHidden(true)
		setPhase(scene, "Building")
		return
	end

	-- A body that loads, or a piece put on, under it.
	hideBodies()
	if phase == "Building" then
		if skippedAt or gone >= Tune.GIVE_UP then
			finish(scene)
			return
		end
		if not build(scene) then return end
		local cast, bodies = castOf(scene)
		if not cast then
			finish(scene)
			return
		end
		setPhase(scene, "Playing")
		play(scene, cast, bodies)
		return
	end

	scene.Missed += 1
	if not scene.Hug or scene.Missed >= Tune.LOST_FRAMES then
		finish(scene)
		return
	end
	-- The black of its start goes with the first picture that may be seen.
	if scene.Unseen < Tune.UNSEEN then
		scene.Unseen += 1
		scene.Since = now
		return
	end
	local dark = 1 - math.clamp(gone / Tune.FADE_IN, 0, 1)
	if scene.OverAt then dark = math.max(dark, math.clamp((now - scene.OverAt) / bravoHug.OUT, 0, 1)) end
	if skippedAt then dark = math.max(dark, math.clamp((now - skippedAt) / PodCore.SKIP_FADE_SECONDS, 0, 1)) end
	black(dark)
	if dark >= 1 and (scene.OverAt or skippedAt) then finish(scene) end
end

local function stepAfter()
	local since = liftedAt
	if since then
		local left = 1 - (os.clock() - since) / Tune.FADE_BACK
		black(math.min(black(), math.max(left, 0)))
		bars(math.min(bars(), math.max(left, 0)))
		if left <= 0 then
			liftedAt = nil
			isUp(false)
		end
	end
	local old = settling
	if old and Hug.Settle(old) then settling = nil end
	local put = table.remove(leftovers, 1)
	if put then put() end
end

local function step()
	local scene = playing
	if scene then
		stepScene(scene)
		return
	end
	stepAfter()
	if robotDueAt and os.clock() >= robotDueAt and #leftovers == 0 then
		robotDueAt = nil
		if not robot then robot = Robot.New() end
	end
end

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
	local made = create("ScreenGui")({
		Name = "BravoHug",
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = ORDER,
		Enabled = isUp,
		bar(true),
		bar(false),
		-- Over the print too (Snapshot's 5 and 10).
		create("Frame")({
			Name = "Black",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = function()
				return 1 - black()
			end,
			BorderSizePixel = 0,
			ZIndex = 20,
		}),
	}) :: ScreenGui
	screen = made
	return made
end

-- ============================== Wiring

ServerNetworkMissions.BravoHug.On(function(players: { Player })
	local at = bravoHug.PLACES[MatchController.MapName]
	-- One still under their loading screen comes into the rest itself.
	if not at or not LoadingGate.IsLifted then return end
	if playing then finish(playing) end
	-- All of the last one's before this one's.
	for _, put in leftovers do
		put()
	end
	table.clear(leftovers)
	local folder = Instance.new("Folder")
	folder.Name = "BravoHug"
	folder.Parent = Workspace
	local behind = at + CFrame.Angles(0, bravoHug.YAW, 0) * Vector3.new(0, 6, -Tune.ROBOT_BEHIND)
	playing = {
		Players = players,
		At = at,
		Phase = "Waiting",
		Since = os.clock(),
		Folder = folder,
		Troopers = {},
		Doubles = {},
		Copied = 0,
		You = nil,
		Hug = nil,
		Unseen = 0,
		View = clearView.new(0, true, true),
		Shot = {
			Eye = at,
			Subjects = { at + Vector3.yAxis * 3, behind },
			Reaches = { Tune.RING_REACH, Tune.ROBOT_REACH },
			FloorY = at.Y,
			KeepsArena = true,
			HasNobody = true,
		},
		IsLineRaised = false,
		Missed = 0,
		SkippedAt = nil,
		OverAt = nil,
	}
end)

CutsceneController.OnSkipped:Connect(function()
	local scene = playing
	if not scene or scene.SkippedAt then return end
	scene.SkippedAt = os.clock()
	if scene.Hug then Hug.Hush(scene.Hug, PodCore.SKIP_FADE_SECONDS) end
	DialogueController.End(true)
end)

PodController.OnTaking:Connect(function()
	if playing then finish(playing) end
end)

-- The four are whole: what the hug needs that takes its time to come.
MissionsController.OnReunited:Connect(function()
	fingerHands.Warm()
	if bravoHug.PLACES[MatchController.MapName] then robotDueAt = os.clock() + Tune.ROBOT_AFTER end
end)

MissionsController.OnChanged:Connect(function()
	if not MissionsController.DataOf() and not playing then dropRobot() end
end)

MatchController.OnMatchStarted:Connect(function()
	if playing then finish(playing) end
	dropRobot()
end)

ReunionController.OnStart = function()
	vide.mount(overlay, LocalPlayer:WaitForChild("PlayerGui"))
	RunService.PreRender:Connect(frameLabel("ReunionController", step))
end

return Ignis.Register(ReunionController)
