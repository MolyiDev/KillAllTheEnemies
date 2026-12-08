-- The extraction aircraft's scenes (HeliCore, HeliService), played for everyone while the server holds the match:
--
--   Arrival     as a run starts: it flies in, tilts its nacelles up, sets down on its treads and lowers its ramp; the
--               squad, crouched in its cabin, gets up, runs down the ramp and pulls up on a line, and draws as the real
--               bodies take over; the camera settles behind each player and hands back, and the aircraft leaves.
--   Extraction  after a boss's rest: it comes down for whoever picked EXTRACT, they run up its ramp, turn and wave,
--               the ramp seals, its rotors spool up, it lifts off and flies away. Those it took get the EXTRACTED card
--               with what the run paid them; everybody else is handed back as it goes.
--
-- Drawn with copies of the squad's bodies, the bodies themselves hidden on this client meanwhile: the server already
-- stood each where its walk ends. Everything runs off the scene's own clock (real seconds since it began), so the
-- camera, the aircraft and the squad agree, and a skip (CutsceneController) cuts to black and to the scene's end. The
-- clock's beats and the aircraft's motion are Timeline's, the squad Squad's, the shots Shots': the offline preview
-- (Assets/models/Heli/preview/film.sh) plays those same three.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CutsceneController = require(script.Parent.CutsceneController)
local MatchController = require(script.Parent.MatchController)
-- Through PlayerScripts, the copy that runs (see HudController).
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local copyCharacter = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.copyCharacter)
-- By the PlayerScripts path: fxBudget and BodyPoseController read the same copy's hidden bodies.
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local Shots = require(script.Shots)
local Squad = require(script.Squad)
local Timeline = require(script.Timeline)
local heliRig = require(script.Parent.Parent.Utils.heliRig)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local HeliCore = require(ReplicatedStorage.Shared.Core.HeliCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local ServerNetworkCutscenes = Network.Server.Cutscenes

local LocalPlayer = Players.LocalPlayer
local create = vide.create
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local ARRIVAL = Timeline.ARRIVAL
local EXTRACTION = Timeline.EXTRACTION
local ease = Timeline.Ease
local span = Timeline.Span

local Tune = table.freeze({
	-- The black at a scene's start lifts over this long; a skip goes to black this fast, and the end's black lifts off
	-- the handed-back view over this long.
	FADE_IN = 1,
	SKIP_FADE = 0.3,
	FADE_BACK = 0.8,
	BARS = 0.11,
	BARS_SECONDS = 0.6,
	-- Jolts: each beat sets it at least this high, it decays this much a second, a jolt of 1 kicks the view this much.
	JOLT_TOUCH = 1,
	JOLT_RAMP = 0.35,
	JOLT_SEAL = 0.7,
	JOLT_DECAY = 1.8,
	JOLT_FOV = 6,
	HANDHELD_DEGREES = 0.5,
	-- The rotor's buzz on the view while it lifts.
	LIFT_SHAKE = 0.6,
	PUFF_TOUCH = 60,
	PUFF_RAMP = 20,
	PUFF_LIFT = 45,
	-- The grade over a scene.
	SATURATION = 0.1,
	CONTRAST = 0.12,
	TINT = Color3.fromRGB(255, 244, 230),
	FOCUS_RADIUS = 14,
	NEAR_BLUR = 0.2,
	FAR_BLUR = 0.3,
	-- A pilot's line types out at this many letters a second and stays this long.
	TYPE_RATE = 45,
	LINE_HOLD = 2.6,
	-- The black held over the world from the loading screen's lift until the arrival begins, at most this long.
	HOLD_SECONDS = 12,
	-- The EXTRACTED card: its title's punch, the Gems counting up after it.
	CARD_IN = 0.6,
	COUNT_AFTER = 0.7,
	COUNT_SECONDS = 1.4,
	COUNT_TICKS = 12,
})

type TScene = {
	Kind: string,
	Rig: heliRig.TRig?,
	Landing: CFrame,
	StartedAt: number,
	Length: number,
	Clock: number,
	Actors: { Squad.TActor },
	Done: { [string]: boolean },
	Jolt: number,
	Grade: ColorCorrectionEffect,
	Focus: DepthOfFieldEffect,
	SkippedAt: number?,
	IsEnding: boolean,
	IsMine: boolean,
	-- The shot the hand back blends from.
	LastView: CFrame,
	LastFov: number,
}

local HeliController = {}

-- A scene is on screen.
HeliController.IsPlaying = source(false)

local playing: TScene? = nil
-- The aircraft leaving after the arrival, and when it began to.
local departing: heliRig.TRig? = nil
local departedAt = 0
-- What the overlay draws: the bars (0 to 1), the black (0 to 1), the pilot's line and when it began, and the card.
local bars = source(0)
local black = source(0)
local lineSpeaker = source("")
local lineText = source("")
local lineAt = source(-math.huge)
local isOverlayUp = source(false)
local endedAt = -math.huge
-- Black over the world as the loading screen lifts, until the arrival takes it (or the hold runs out).
local isHeld = source(false)
local heldUntil = math.huge
local isCardUp = source(false)
local cardAt = source(-math.huge)
local cardRunGems = source(0)
local cardBonus = source(0)
local cardShare = source(0)
local now = source(0)
-- The Gems the run pays this player for extracting, sent as the scene starts.
local paid = { RunGems = 0, Bonus = 0, Share = 0 }

-- ============================== The aircraft ==============================

local function due(scene: TScene, name: string, at: number): boolean
	if scene.Done[name] or scene.Clock < at then return false end
	scene.Done[name] = true
	return true
end

local function jolt(scene: TScene, size: number)
	scene.Jolt = math.max(scene.Jolt, size)
end

local function say(speaker: string, text: string)
	lineSpeaker(speaker)
	lineText(text)
	lineAt(os.clock())
end

local function lines(scene: TScene, list: { { any } })
	for i, line in list do
		if due(scene, `Line{i}`, line[1]) then say(line[2], line[3]) end
	end
end

-- The real body takes over where its copy stands, facing as it does, and draws its gun: the hand back shows the body
-- the player will move, not a swap on its last frame.
local function handOver(actor: Squad.TActor)
	actor.IsHandedOver = true
	-- This client moves its own body: facing exactly as its copy did, so nothing turns it when the view is handed
	-- back (a body respawned by PLAY AGAIN stood a few degrees off). Another player's is theirs to face.
	local root = actor.Body:FindFirstChild("HumanoidRootPart")
	if actor.Player == LocalPlayer and root and root:IsA("BasePart") then
		root.CFrame = CFrame.new(root.Position) * actor.Root.CFrame.Rotation
	end
	actor.Puppet.Parent = nil
	hiddenBodies.Show(actor.Body)
	BodyPoseController.Draw(actor.Body)
end

-- The arrival at its clock: the aircraft in and down, its beats, and the squad riding it and running off.
local function stepArrival(scene: TScene, rig: heliRig.TRig, dt: number)
	local clock = scene.Clock
	Timeline.Arrival(rig, clock)
	heliRig.Pose(rig, dt)

	local isTouch = due(scene, "Touch", ARRIVAL.TOUCH)
	if isTouch then
		jolt(scene, Tune.JOLT_TOUCH)
		heliRig.Puff(rig, Tune.PUFF_TOUCH, scene.Landing.Position)
	end
	if due(scene, "Hydraulics", ARRIVAL.RAMP_DOWN) then heliRig.Hydraulics(rig) end
	-- Its end meets the pad as the extension comes out.
	if due(scene, "RampDown", ARRIVAL.RAMP_DOWN + ARRIVAL.RAMP_SWING + ARRIVAL.RAMP_SLIDE) then
		jolt(scene, Tune.JOLT_RAMP)
		heliRig.Puff(rig, Tune.PUFF_RAMP, heliRig.RampEnd(rig))
	end
	lines(scene, ARRIVAL.LINES)

	local beats: Squad.TBeats = { Touch = isTouch, Draw = due(scene, "Draw", ARRIVAL.DRAW) }
	for i, actor in scene.Actors do
		if actor.IsHandedOver then continue end
		if Squad.Arrival(actor, i, clock, dt, rig.Pivot, beats) then handOver(actor) end
	end
end

-- The extraction at its clock: the aircraft down, its beats, the squad aboard, and up and away.
local function stepExtraction(scene: TScene, rig: heliRig.TRig, dt: number)
	local clock = scene.Clock
	local landing = scene.Landing
	Timeline.Extraction(rig, clock)
	heliRig.Pose(rig, dt)

	if due(scene, "Touch", EXTRACTION.TOUCH) then
		jolt(scene, Tune.JOLT_TOUCH)
		heliRig.Puff(rig, Tune.PUFF_TOUCH, landing.Position)
	end
	if due(scene, "Hydraulics", EXTRACTION.RAMP_DOWN) then heliRig.Hydraulics(rig) end
	if due(scene, "RampDown", EXTRACTION.RAMP_DOWN + EXTRACTION.RAMP_SWING + EXTRACTION.RAMP_SLIDE) then
		jolt(scene, Tune.JOLT_RAMP)
		heliRig.Puff(rig, Tune.PUFF_RAMP, heliRig.RampEnd(rig))
	end
	if due(scene, "Seal", EXTRACTION.RAMP_IN) then heliRig.Hydraulics(rig) end
	local isSealed = due(scene, "Sealed", EXTRACTION.SEALED)
	if isSealed then jolt(scene, Tune.JOLT_SEAL) end
	local isLift = due(scene, "Lift", EXTRACTION.LIFT)
	if isLift then heliRig.Puff(rig, Tune.PUFF_LIFT, landing.Position) end
	lines(scene, EXTRACTION.LINES)

	local beats: Squad.TBeats = { Sealed = isSealed, Lift = isLift }
	for i, actor in scene.Actors do
		Squad.Extraction(actor, i, clock, dt, landing, rig.Pivot, beats)
	end
end

-- ============================== The scene ==============================

local function finish(scene: TScene)
	playing = nil
	Squad.Hide(scene.Actors, false)
	for _, actor in scene.Actors do
		Squad.Destroy(actor)
	end
	scene.Grade:Destroy()
	scene.Focus:Destroy()
	CutsceneController.End()
	HeliController.IsPlaying(false)
	lineAt(-math.huge)

	local rig = scene.Rig
	if rig and scene.Kind == "Arrival" then
		-- It leaves on its own while the run begins.
		if departing then heliRig.Destroy(departing) end
		departing = rig
		departedAt = os.clock()
	elseif rig then
		heliRig.Destroy(rig)
	end

	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local lookAt = if root and root:IsA("BasePart")
		then root.Position + scene.Landing:VectorToWorldSpace(Vector3.zAxis) * 10
		else nil
	CameraController.Script(nil, lookAt)
	UiFade.SetHidden(false)

	if scene.Kind == "Extraction" and scene.IsMine then
		-- The card stays over the black until this player is sent to the lobby.
		cardRunGems(paid.RunGems)
		cardBonus(paid.Bonus)
		cardShare(paid.Share)
		cardAt(os.clock())
		isCardUp(true)
		black(1)
		bars(0)
		return
	end

	endedAt = os.clock()
	isOverlayUp(true)
end

local function cameraStep(dt: number): (CFrame, number)
	local scene = playing
	local camera = Workspace.CurrentCamera
	if not scene then return camera.CFrame, camera.FieldOfView end
	local elapsed = os.clock() - scene.StartedAt
	scene.Clock = elapsed
	local rig = scene.Rig

	-- Seen and heard as much as the black lets through (last frame's): its rotors never cut out at the end or a skip.
	if rig then rig.Fade = 1 - black() end
	if rig and scene.Kind == "Arrival" then
		stepArrival(scene, rig, dt)
	elseif rig then
		stepExtraction(scene, rig, dt)
	end
	Squad.Hide(scene.Actors, true)
	scene.Jolt = math.max(scene.Jolt - dt * Tune.JOLT_DECAY, 0)

	-- The black: lifting at the start, down for the extraction's end or a skip.
	local fade = 1 - math.clamp(elapsed / Tune.FADE_IN, 0, 1)
	if scene.Kind == "Extraction" then
		fade = math.max(fade, span(elapsed, EXTRACTION.FADE_OUT, scene.Length - EXTRACTION.FADE_OUT))
	end
	local skippedAt = scene.SkippedAt
	if skippedAt then fade = math.max(fade, math.clamp((os.clock() - skippedAt) / Tune.SKIP_FADE, 0, 1)) end
	black(fade)
	local barsIn = math.min(elapsed / Tune.BARS_SECONDS, 1)

	local eye, look, fov
	if scene.Kind == "Arrival" then
		eye, look, fov = Shots.Arrival(scene)
	else
		eye, look, fov = Shots.Extraction(scene)
	end
	scene.Focus.FocusDistance = (look - eye).Magnitude

	local n = os.clock()
	local wander = math.rad(Tune.HANDHELD_DEGREES)
	local drift = CFrame.Angles(math.noise(n * 0.7, 1.3) * wander, math.noise(n * 0.6, 7.1) * wander, 0)
	local shake = scene.Jolt * scene.Jolt
	if scene.Kind == "Extraction" and scene.Clock >= EXTRACTION.SHOT_GROUND and scene.Clock < EXTRACTION.AWAY then
		shake = math.max(shake, Tune.LIFT_SHAKE * 0.3)
	end
	local kick = CFrame.new((math.random() - 0.5) * shake * 0.4, (math.random() - 0.5) * shake * 0.4, 0)
		* CFrame.Angles((math.random() - 0.5) * shake * 0.04, (math.random() - 0.5) * shake * 0.04, 0)
	local view = CFrame.lookAt(eye, look) * drift * kick
	local viewFov = fov + scene.Jolt * Tune.JOLT_FOV

	-- The arrival settles behind this player: from its last shot to where their own camera will take over.
	if scene.Kind == "Arrival" and scene.Clock >= ARRIVAL.HAND_BACK then
		local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		local lookAt = if root and root:IsA("BasePart")
			then root.Position + scene.Landing:VectorToWorldSpace(Vector3.zAxis) * 10
			else nil
		local pose, poseFov = CameraController.ReturnPose(lookAt)
		local u = ease(span(scene.Clock, ARRIVAL.HAND_BACK, scene.Length - ARRIVAL.HAND_BACK))
		barsIn = math.min(barsIn, 1 - u)
		if pose then
			view = scene.LastView:Lerp(pose, u)
			viewFov = scene.LastFov + (poseFov - scene.LastFov) * u
		end
	else
		scene.LastView = view
		scene.LastFov = viewFov
	end
	bars(barsIn)

	local isOver = elapsed >= scene.Length or (skippedAt ~= nil and fade >= 1)
	if isOver and not scene.IsEnding then
		scene.IsEnding = true
		task.defer(finish, scene)
	end
	return view, viewFov
end

local function begin(kind: string, players: { Player })
	local landing = HeliCore.FindLanding(Workspace:FindFirstChild("Arena"))
	if not landing then return end
	if playing then finish(playing) end
	if departing then
		heliRig.Destroy(departing)
		departing = nil
	end
	isCardUp(false)

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "HeliGrade"
	grade.Saturation = Tune.SATURATION
	grade.Contrast = Tune.CONTRAST
	grade.TintColor = Tune.TINT
	grade.Parent = Lighting
	local focus = Instance.new("DepthOfFieldEffect")
	focus.Name = "HeliFocus"
	focus.InFocusRadius = Tune.FOCUS_RADIUS
	focus.NearIntensity = Tune.NEAR_BLUR
	focus.FarIntensity = Tune.FAR_BLUR
	focus.Parent = Lighting

	local isArrival = kind == "Arrival"
	local actors = {}
	for i, player in players do
		local path = if isArrival then HeliCore.ArrivalPath(i, #players) else HeliCore.ExtractionPath(i, #players)
		local walkAt = (if isArrival then ARRIVAL.WALK else EXTRACTION.WALK) + (i - 1) * Squad.Tune.STAGGER
		local speed = if isArrival then Squad.Tune.ARRIVAL_SPEED else Squad.Tune.EXTRACTION_SPEED
		local character = player.Character
		local puppet = if character then copyCharacter(character) else nil
		local actor = if character and puppet
			then Squad.Build(player, character, puppet, path, walkAt, speed, i)
			else nil
		if actor then table.insert(actors, actor) end
	end

	local scene: TScene = {
		Kind = kind,
		Rig = heliRig.new(landing),
		Landing = landing,
		StartedAt = os.clock(),
		Length = if isArrival then HeliCore.ARRIVAL_SECONDS else HeliCore.EXTRACTION_SECONDS,
		Clock = 0,
		Actors = actors,
		Done = {},
		Jolt = 0,
		Grade = grade,
		Focus = focus,
		SkippedAt = nil,
		IsEnding = false,
		IsMine = table.find(players, LocalPlayer) ~= nil,
		LastView = Workspace.CurrentCamera.CFrame,
		LastFov = Workspace.CurrentCamera.FieldOfView,
	}
	playing = scene
	black(1)
	isHeld(false)
	isOverlayUp(false)
	HeliController.IsPlaying(true)
	CutsceneController.Begin()
	UiFade.SetHidden(true)
	CameraController.Script(cameraStep)
end

-- After the arrival: the aircraft closes up, lifts off and leaves while the run begins.
local function stepDeparture(dt: number)
	local rig = departing
	if not rig then return end
	local t = os.clock() - departedAt
	local timing = Timeline.Tune
	if t >= timing.DEPART_SECONDS then
		heliRig.Destroy(rig)
		departing = nil
		return
	end

	Timeline.Departure(rig, t)
	-- Coming back with the view after a skip's black.
	rig.Fade = math.min(1 - span(t, timing.DEPART_SECONDS - timing.DEPART_FADE, timing.DEPART_FADE), 1 - black())
	heliRig.Pose(rig, dt)
	if t - dt < 1.2 and t >= 1.2 then heliRig.Puff(rig, Tune.PUFF_LIFT, rig.Landing.Position) end
end

-- The hold over with no arrival (a map without a helipad, a scene that never came): the black lifts as after a scene.
local function release()
	if not isHeld() then return end
	isHeld(false)
	if playing then return end
	endedAt = os.clock()
	isOverlayUp(true)
	UiFade.SetHidden(false)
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

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		props,
	})
end

-- The pilot's line under the picture: the speaker's tag and the words typing out.
local function subtitle()
	local age = function(): number
		return now() - lineAt()
	end
	local shown = function(): number
		local a = age()
		if a < 0 then return 0 end
		local typed = string.len(lineText()) / Tune.TYPE_RATE
		return math.clamp(a / 0.2, 0, 1) * (1 - math.clamp((a - typed - Tune.LINE_HOLD) / 0.4, 0, 1))
	end

	return create("Frame")({
		Name = "Line",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -40),
		Size = UDim2.fromOffset(1100, 56),
		BackgroundTransparency = 1,
		ZIndex = 9,
		Visible = function()
			return shown() > 0
		end,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 14),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Components.Slab({ Kind = "Steel" }, {
			Name = "Speaker",
			LayoutOrder = 1,
			Size = UDim2.fromOffset(110, 40),
			label({
				Size = UDim2.fromScale(1, 1),
				TextSize = 22,
				TextColor3 = Palette.Ink,
				Text = lineSpeaker,
				TextTransparency = function()
					return 1 - shown()
				end,
				ZIndex = 5,
			}),
		}),
		label({
			Name = "Words",
			LayoutOrder = 2,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 40),
			FontFace = Font.Bold,
			TextSize = 30,
			Text = lineText,
			MaxVisibleGraphemes = function()
				return math.max(math.floor(age() * Tune.TYPE_RATE), 0)
			end,
			TextTransparency = function()
				return 1 - shown()
			end,
			ZIndex = 9,
			create("UIStroke")({
				Color = Palette.Ink,
				Thickness = 2,
				Transparency = function()
					return 1 - shown()
				end,
			}),
		}),
	})
end

-- EXTRACTED: the title punching down, then the run's Gems and the bonus counting up into what was paid.
local function card()
	local age = function(): number
		return now() - cardAt()
	end
	local titleIn = function(): number
		return Motion.Progress(now(), cardAt(), Tune.CARD_IN)
	end
	local counted = function(): number
		return Motion.Out(Motion.Progress(now(), cardAt() + Tune.COUNT_AFTER, Tune.COUNT_SECONDS))
	end

	local function row(order: number, text: () -> string, color: Color3, size: number, delay: number)
		return label({
			Name = `Row{order}`,
			LayoutOrder = order,
			Size = UDim2.fromOffset(900, size + 8),
			TextSize = size,
			TextColor3 = color,
			Text = text,
			TextTransparency = function()
				return 1 - Motion.Progress(now(), cardAt() + delay, 0.35)
			end,
			create("UIStroke")({ Color = Palette.Ink, Thickness = 3 }),
		})
	end

	return create("Frame")({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(900, 420),
		BackgroundTransparency = 1,
		ZIndex = 11,
		Visible = isCardUp,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		label({
			Name = "Title",
			LayoutOrder = 1,
			Size = UDim2.fromOffset(900, 120),
			TextSize = 104,
			Text = "EXTRACTED",
			TextTransparency = function()
				return 1 - titleIn()
			end,
			create("UIScale")({
				Scale = function()
					return 1.35 - 0.35 * Motion.Out(titleIn())
				end,
			}),
			create("UIStroke")({ Color = Palette.GoBottom, Thickness = 4 }),
			create("UIGradient")({
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Palette.Green),
					ColorSequenceKeypoint.new(0.5, Palette.Green:Lerp(Palette.White, 0.85)),
					ColorSequenceKeypoint.new(1, Palette.Green),
				}),
				Offset = function()
					return Vector2.new(-1 + 2 * Motion.Out(math.clamp(age() / 2.2, 0, 1)), 0)
				end,
			}),
		}),
		create("Frame")({
			Name = "Total",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(900, 80),
			BackgroundTransparency = 1,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 12),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Components.Picture(EIcons.GemHeap, {
				LayoutOrder = 1,
				Size = Components.PictureBox(76),
				ImageTransparency = function()
					return 1 - Motion.Progress(now(), cardAt() + Tune.COUNT_AFTER, 0.3)
				end,
			}),
			label({
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 80),
				TextSize = 72,
				TextColor3 = Theme.Color.Gem,
				Text = function()
					local total = cardRunGems() + cardBonus()
					return `+{Components.Commas(math.floor(total * counted() + 0.5))}`
				end,
				TextTransparency = function()
					return 1 - Motion.Progress(now(), cardAt() + Tune.COUNT_AFTER, 0.3)
				end,
				create("UIStroke")({ Color = Palette.Ink, Thickness = 3 }),
			}),
		}),
		row(3, function()
			return `RUN GEMS  {Components.Commas(cardRunGems())}`
		end, Palette.White, 30, Tune.COUNT_AFTER + 0.2),
		row(4, function()
			return `EXTRACTION BONUS +{math.floor(cardShare() * 100 + 0.5)}%  +{Components.Commas(cardBonus())}`
		end, Palette.Gold, 30, Tune.COUNT_AFTER + 0.45),
	})
end

local function overlay()
	local function bar(isTop: boolean)
		return create("Frame")({
			Name = if isTop then "Top" else "Bottom",
			AnchorPoint = Vector2.new(0, if isTop then 0 else 1),
			Position = UDim2.fromScale(0, if isTop then 0 else 1),
			Size = function()
				local u = bars()
				return UDim2.fromScale(1, Tune.BARS * (1 - (1 - u) ^ 3))
			end,
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			ZIndex = 8,
		})
	end

	-- Laid out at 1080 and scaled to the screen about its middle.
	local scale = create("UIScale")({ Scale = 1 })
	local scaled = create("Frame")({
		Name = "Scaled",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 9,
		scale,
		subtitle(),
		card(),
	})
	local function fit()
		local s = Theme.HudScale(Workspace.CurrentCamera.ViewportSize.Y)
		scale.Scale = s
		scaled.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	fit()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	return create("ScreenGui")({
		Name = "HeliScene",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = 50,
		Enabled = function()
			return HeliController.IsPlaying() or isOverlayUp() or isCardUp() or isHeld()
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

-- The card's Gems tick up as they count.
local lastTick = -1
local function stepCard()
	if not isCardUp() then return end
	local u = Motion.Progress(os.clock(), cardAt() + Tune.COUNT_AFTER, Tune.COUNT_SECONDS)
	local tick = math.floor(u * Tune.COUNT_TICKS)
	if tick ~= lastTick and tick > 0 and tick <= Tune.COUNT_TICKS and u < 1 then
		SoundsCore.PlayUINamed("UI.UpgradePick", "Tick", 1 + 0.05 * tick)
	end
	lastTick = tick
end

ServerNetworkCutscenes.Arrival.On(function(players: { Player })
	begin("Arrival", players)
end)

ServerNetworkCutscenes.Extraction.On(function(players: { Player })
	begin("Extraction", players)
end)

ServerNetworkCutscenes.Extracted.On(function(runGems: number, bonus: number, share: number)
	paid.RunGems = runGems
	paid.Bonus = bonus
	paid.Share = share
end)

-- A new run (Studio's loop after everybody extracted) takes the card down.
MatchController.OnMatchStarted:Connect(function()
	isCardUp(false)
	if not isHeld() then black(0) end
end)

CutsceneController.OnSkipped:Connect(function()
	local scene = playing
	if not scene or scene.SkippedAt then return end
	scene.SkippedAt = os.clock()
	lineAt(-math.huge)
end)

HeliController.OnStart = function()
	-- Under the loading screen, so it lifts onto black and the arrival fades in from it.
	isHeld(true)
	black(1)
	UiFade.SetHidden(true)
	LoadingGate.OnLifted(function()
		if not HeliCore.FindLanding(Workspace:FindFirstChild("Arena")) then
			release()
			return
		end
		heldUntil = os.clock() + Tune.HOLD_SECONDS
	end)
	vide.mount(overlay, LocalPlayer:WaitForChild("PlayerGui"))
	RunService.PreRender:Connect(function(dt: number)
		-- os.clock, as the scenes' own: they run while the match's clocks are held.
		now(os.clock())
		if isHeld() and os.clock() >= heldUntil then release() end
		stepDeparture(dt)
		stepAfter()
		stepCard()
	end)
end

return Ignis.Register(HeliController)
