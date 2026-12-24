-- The mission map (PlanMissions.md section 3): while the party on this player's pad is being picked, the view goes from
-- the pods to the planet, which is the map. The player turns it by hand or it turns to the mission picked; CREATE takes
-- the view back to the pods. This owns the trip, the globe (Globe) and where each mission's badge stands on the screen
-- (Turn); the screen over it is LobbyController's (Party), which says what is picked.
--
-- There and back are cuts in the dark (viewDark), never a flight: the globe hangs under the station before a lens that
-- stands still looking straight down, so the trip is the same from wherever the player looked. The place's own planet
-- is taken out of this client's world meanwhile, and Space hangs the stars behind the globe. The ears stay by the pods.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local LobbyController = require(script.Parent.LobbyController)
-- Through PlayerScripts, the copy that runs.
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local Globe = require(script.Globe)
local Space = require(script.Space)
local Turn = require(script.Turn)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local viewDark = require(script.Parent.Parent.Utils.viewDark)

local state = LobbyController.State

local Tune = table.freeze({
	-- On the host sat in their pod before the view goes: the shot of the pods has arrived (CameraController's glide).
	-- The screen comes in once the globe is nearly at rest (Party.MAP_SECONDS), and the queue's on the way back
	-- (Party.BACK_SECONDS).
	SIT = 0.8,
	-- Out of the dark the globe draws back to its side of the screen, from this share of the way on (so it is moving
	-- already as it is first seen) and with this much of its turn (radians) to come.
	OUT_FROM = 0.45,
	OUT = 0.95,
	SPIN = 0.5,
	-- CREATE closes on the mission's badge (Party/Pins' Timing, gone by full dark), then the globe comes this far back
	-- up at the view as it goes dark.
	LOCK = 0.5,
	PUSH = 0.22,
	-- The clouds behind the globe follow the difficulty picked at this rate (a share of the way a second).
	HEAT_RATE = 2.4,
	-- Into the dark on the pods the view leans in on them (studs a second), and out of it settles in from behind.
	LEAN = 10,
	BACK = 2.5,
	-- The stars behind the globe: how near they are drawn as the map is over with, and how many fall as a party is made.
	DRAW = 1.3,
	SHOWER = 4,
	-- The lens, this far under the pads' tops. Nothing of the station reaches down to it.
	DEPTH = 70,
	-- A press that moves less than this (page px) is no drag.
	DRAG_FROM = 8,
})

local MissionMapController = {}

-- Every mission on the planet, in MissionsCore.LIST's order.
local places: { Turn.TPlace } = {}
local looks: { Globe.TPlace } = {}
for index, mission in MissionsCore.LIST do
	local place = Turn.Place(mission.At.Yaw, mission.At.Pitch)
	places[index] = place
	looks[index] = { Out = place.Out, Accent = mission.Accent }
end

-- Whether the view is on the map, and whether the cut to or from it has been asked.
local isOpen = false
local isCutting = false
-- How long the party has been being picked with the view still on the pods; and on the map, its clock and when it was
-- over with (nil while it is being picked).
local sat = 0
local clock = 0
local overAt: number? = nil
-- The last mission unlocked on the page that the stars fell for (state.MissionPoppedAt).
local poppedAt = -math.huge
local globe: Globe.TGlobe? = nil
local space: Space.TSpace? = nil
local turn: Turn.TState = Turn.New(places, 1)
local view: Turn.TView? = nil
-- The window the view was worked out for (page px tall), and how far the globe is out of the dark (0 to 1), now and as
-- the map was over with.
local viewTall = 0
local outNow = 0
local outAtEnd = 1
local lens = CFrame.identity
-- The place's planet while it is out of the world.
local hiddenPlanet: Instance? = nil
-- The hand on the globe: its input, where it was and how far it has gone.
local hand: InputObject? = nil
local handAt = Vector2.zero
local handMoved = 0
local handDelta = Vector2.zero

-- Whether this player's view is on the map, and so not on the pods.
function MissionMapController.IsOpen(): boolean
	return isOpen
end

-- The place's own planet goes while the map's globe hangs where it would be seen, and comes back after.
local function showPlanet(isShown: boolean)
	local kept = hiddenPlanet
	if isShown then
		hiddenPlanet = nil
		if kept then kept.Parent = Workspace end
		return
	end
	if kept then return end
	local planet = Workspace:FindFirstChild("Planet")
	if not planet then return end
	hiddenPlanet = planet
	planet.Parent = nil
end

local function missionIndex(id: number): number
	for index, mission in MissionsCore.LIST do
		if mission.Id == id then return index end
	end
	return 1
end

local function levelNow(): number
	return table.find(MapsCore.DIFFICULTIES, state.PickDifficulty()) or 1
end

local function letGoHand()
	if not hand then return end
	hand = nil
	if handMoved >= Tune.DRAG_FROM then
		Turn.Release(turn)
		local nearest = Turn.Nearest(turn, places)
		turn.Goal = nearest
		LobbyController.PickMission(MissionsCore.LIST[nearest].Id)
	else
		turn.IsHeld = false
	end
end

-- The globe and the badges, `out` of the way to at rest.
local function stepGlobe(dt: number, out: number, spin: number)
	local made = globe
	local camera = Workspace.CurrentCamera
	if not made or not camera then return end
	if hand then
		local moved = handDelta / math.max(state.PageScale(), 0.01)
		handDelta = Vector2.zero
		handMoved += moved.Magnitude
		if handMoved >= Tune.DRAG_FROM then
			if not turn.IsHeld then Turn.Grab(turn) end
			Turn.Drag(turn, moved.X, moved.Y, dt)
		end
	end
	outNow = out
	local tall = camera.ViewportSize.Y / math.max(state.PageScale(), 0.01)
	local current = view
	if not current or out < 1 or tall ~= viewTall or not Turn.IsStill(turn, places) then
		Turn.Step(turn, places, dt)
		current = Turn.View(turn, places, out, spin, tall, if view then dt else 0)
		view, viewTall = current, tall
		state.MapPins(current.Pins)
	end
	Globe.Step(made, lens, current, dt)
	if not space then return end
	Space.Heat(space, levelNow(), math.min(dt * Tune.HEAT_RATE, 1))
	Space.Step(space, lens, turn.Yaw - spin, turn.Pitch + spin / 6, tall, dt)
end

-- The view while the map has it (CameraController.Script).
local function look(dt: number): (CFrame, number)
	clock += dt
	local ended = overAt
	if ended then
		-- A party made is locked on before it goes; one left goes at once.
		local u = math.clamp((clock - ended) / viewDark.IN_SECONDS, 0, 1)
		stepGlobe(dt, outAtEnd - Tune.PUSH * u * u, 0)
	else
		local u = math.clamp(clock / Tune.OUT, 0, 1)
		stepGlobe(dt, Tune.OUT_FROM + (1 - Tune.OUT_FROM) * u, Tune.SPIN * (1 - u) ^ 3)
	end
	return lens, Turn.Tune.FOV
end

-- In the dark: onto the planet, unless the pick was over meanwhile.
local function open()
	isCutting = false
	local under = LobbyController.PadView(state.CurrentPad())
	if not under or not state.IsChoosing() then return end
	local made = globe or Globe.New(looks)
	if not made then
		-- A place with no planet: the pick stays over the pods.
		sat = -math.huge
		return
	end
	globe = made
	local frame = under.Part.CFrame
	local at = frame * Vector3.new(PadsCore.PODS[1].Position.X, -Tune.DEPTH, PadsCore.PODS[1].Position.Z)
	lens = CFrame.lookAt(at, at - Vector3.yAxis, -frame.ZVector)
	turn = Turn.New(places, missionIndex(state.PickMission()))
	view = nil
	clock, overAt = 0, nil
	isOpen = true
	showPlanet(false)
	Globe.Open(made, levelNow(), turn.Goal, 0)
	if space then Space.Open(space, levelNow()) end
	CameraController.Script(look)
	local eye, aim = LobbyController.PadShot()
	if eye and aim then SoundService:SetListener(Enum.ListenerType.CFrame, CFrame.lookAt(eye, aim)) end
end

-- In the dark: back on the pods, or on the body of a player who left.
local function shut()
	isCutting = false
	isOpen = false
	sat = 0
	local made = globe
	if made then Globe.Shut(made) end
	if space then Space.Shut(space) end
	showPlanet(true)
	-- The badges go with the globe they stood on.
	state.MapPins({})
	SoundService:SetListener(Enum.ListenerType.Camera)
	if state.CurrentPad() ~= 0 then
		CameraController.CutToShot(Tune.BACK)
	else
		CameraController.Script(nil)
	end
end

local function step(dt: number)
	local isWanted = state.IsChoosing()
	if not isOpen then
		sat = if isWanted then sat + dt else 0
		-- Already going dark (put on the pad from across the place): straight onto the map.
		if isCutting or not isWanted or (sat < Tune.SIT and not viewDark.IsComing()) then return end
		isCutting = true
		CameraController.NudgeShot(Tune.LEAN)
		viewDark.Cut(open)
		return
	end

	if not isWanted and not overAt then
		letGoHand()
		outAtEnd = outNow
		local isMade = state.CurrentPad() ~= 0
		overAt = clock + (if isMade then Tune.LOCK else 0)
		if space then
			Space.Draw(space, Tune.DRAW)
			if isMade then Space.Shower(space, Tune.SHOWER) end
		end
	end
	local ended = overAt
	if ended and clock >= ended and not isCutting then
		isCutting = true
		viewDark.Cut(shut)
	end

	-- A mission unlocked on its page: the stars fall for it.
	if state.MissionPoppedAt() ~= poppedAt then
		poppedAt = state.MissionPoppedAt()
		if space and not overAt then Space.Shower(space, Tune.SHOWER) end
	end

	local made = globe
	if not made then return end
	-- The party made, everybody's globe goes to the mission it was made for.
	local party = LobbyController.PadView(state.CurrentPad())
	local goal = missionIndex(if ended and party then party.Mission() else state.PickMission())
	if goal ~= turn.Goal then Turn.Pick(turn, goal) end
	Globe.Pick(made, goal)
	local shown = view
	if shown then Globe.Heat(made, levelNow(), shown.Turn) end
end

LobbyController.OnMapGrabbed:Connect(function(input: InputObject)
	if hand or not isOpen or overAt then return end
	hand = input
	handAt = Vector2.new(input.Position.X, input.Position.Y)
	handMoved = 0
	handDelta = Vector2.zero
end)

UserInputService.InputChanged:Connect(function(input: InputObject)
	local current = hand
	if not current then return end
	local isMouse = current.UserInputType == Enum.UserInputType.MouseButton1
	if input ~= current and not (isMouse and input.UserInputType == Enum.UserInputType.MouseMovement) then return end
	local at = Vector2.new(input.Position.X, input.Position.Y)
	handDelta += at - handAt
	handAt = at
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	local current = hand
	if not current then return end
	local isMouse = current.UserInputType == Enum.UserInputType.MouseButton1
	if input == current or (isMouse and input.UserInputType == Enum.UserInputType.MouseButton1) then letGoHand() end
end)

MissionMapController.OnStart = function()
	-- Made now and its pictures fetched, so the stars are there the first time the light comes back on the planet.
	local made = Space.New()
	space = made
	task.spawn(ContentProvider.PreloadAsync, ContentProvider, { made.Folder })
	RunService.Heartbeat:Connect(frameLabel("MissionMapController", step))
end

return Ignis.Register(MissionMapController)
