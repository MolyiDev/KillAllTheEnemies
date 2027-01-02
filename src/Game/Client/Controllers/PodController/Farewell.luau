-- Bravo's four in the lift-off (PodController): going home with the last players (bravoHome's Home), or seeing off
-- whoever goes while the others play on (SeeOff). Each is a stage of its own (bravoHome's Stage) stepped to the scene's
-- clock, its pods and bodies made a few a frame before its first; the players in it are Riders' copies, acted. A plain
-- module: PodController keeps the show, steps it, and lets it end.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Riders = require(script.Parent.Riders)
local Handover = require(script.Parent.Parent.Parent.Utils.bravoHome.Handover)
local Home = require(script.Parent.Parent.Parent.Utils.bravoHome.Home)
local Pods = require(script.Parent.Parent.Parent.Utils.bravoHome.Pods)
local SeeOff = require(script.Parent.Parent.Parent.Utils.bravoHome.SeeOff)
local Stage = require(script.Parent.Parent.Parent.Utils.bravoHome.Stage)
local bravoFace = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bravoFace)
local bravoSquad = require(script.Parent.Parent.Parent.Utils.bravoSquad)
local dropPodShow = require(script.Parent.Parent.Parent.Utils.dropPodShow)
local dropPodRig = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.dropPodRig)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local bravoOut = require(ReplicatedStorage.Shared.Utils.bravoOut)

local Farewell = {}

local Tune = table.freeze({
	-- Of a frame, for what is made ahead (seconds); what is left of it when the scene must begin is made at once.
	BUILD_SLICE = 0.006,
	-- A joint's Transform reaches its part late: an acted body is shown from this frame of its own, whoever it stands
	-- in for until then.
	SHOWN_FROM = 3,
	-- Seen off, the four run in from where they stand, from no further than this and never through anything.
	RUN_IN = 20,
	CLEAR = 1.5,
	-- How high over the floor their way in is looked along (the stall's counters are 3.5 studs), and the pods they saw
	-- off go on climbing until so long after they lifted.
	KNEE = 2,
	CLIMB_SECONDS = 5.4,
})
local BRAVO = bravoOut.NAMES
local CLIPS = table.freeze({ "GetIn", "Seat", "Ride" })
local AWAY = CFrame.new(0, -600, 0)
local ROOT_UP = Vector3.new(0, PodCore.ROOT_HEIGHT, 0)

export type TShow = {
	IsHome: boolean,
	-- The seconds of the scene before the stage's own 0.
	Lead: number,
	Folder: Folder,
	-- What is still to be made, first to last: the stage itself is the last.
	Builds: { () -> () },
	Stage: any,
	Frames: number,
	Pods: { [string]: dropPodShow.TPod },
	Bodies: { [string]: bravoSquad.TTrooper },
	-- Each player's copy, by its actor; and whoever sat there before it, until it is shown.
	Riders: { [string]: Riders.TRider },
	Before: { Riders.TRider },
	-- (), once the acted bodies are the ones seen.
	OnShown: () -> (),
}

-- Whether this client has what a goodbye is played with; without, the lift-off plays as ever.
function Farewell.CanShow(): boolean
	local models = ReplicatedStorage:FindFirstChild("Models")
	local clips = if models then models:FindFirstChild("StationClips") else nil
	local events = if models then models:FindFirstChild("Events") else nil
	if not clips or not events or not events:FindFirstChild("DropPod") or not bravoSquad.IsReady() then return false end
	for _, name in CLIPS do
		if not clips:FindFirstChild(name) then return false end
	end

	return true
end

local function newShow(isHome: boolean, lead: number, before: { Riders.TRider }, onShown: () -> ()): TShow
	local folder = Instance.new("Folder")
	folder.Name = "BravoFarewell"
	folder.Parent = Workspace

	return {
		IsHome = isHome,
		Lead = lead,
		Folder = folder,
		Builds = {},
		Stage = nil,
		Frames = 0,
		Pods = {},
		Bodies = {},
		Riders = {},
		Before = before,
		OnShown = onShown,
	}
end

-- Bravo's bodies and the players' made for `show`, one a build.
local function buildBodies(show: TShow, players: { [string]: Player }, seats: { [string]: CFrame })
	for index, name in BRAVO do
		table.insert(show.Builds, function()
			show.Bodies[name] = bravoSquad.New(index, show.Folder, AWAY, true) :: bravoSquad.TTrooper
		end)
	end
	for name, player in players do
		table.insert(show.Builds, function()
			local body = player.Character
			show.Riders[name] = if body then Riders.Build(player, body, seats[name], true) else nil :: any
		end)
	end
end

local function bodyOf(show: TShow): (name: string) -> (Model?, bravoSquad.TTrooper?)
	return function(name)
		local trooper = show.Bodies[name]
		if trooper then return trooper.Model, trooper end
		local rider = show.Riders[name]
		return if rider then rider.Puppet else nil, nil
	end
end

-- Everybody goes home: `players`, whoever watches first (the seat the scene is told by), and the copies that sat in the
-- rest's pods (`before`), gone as these are seen.
function Farewell.Home(players: { Player }, before: { Riders.TRider }, onShown: () -> ()): TShow
	local show = newShow(true, PodCore.HOME_LEAD_SECONDS, before, onShown)
	local squad, bravo = PodCore.HomePods(PodCore.HOME_MAP, #players)
	local acting, seats, labels = {}, {}, {}
	local function pod(name: string, frame: CFrame, label: string)
		table.insert(show.Builds, function()
			show.Pods[name] = Pods.Make(frame, label) :: dropPodShow.TPod
		end)
	end
	for i, player in players do
		local name = `P{i}`
		local frame = (squad :: { CFrame })[i]
		acting[name], seats[name], labels[name] = player, PodCore.SeatRoot(frame), player.DisplayName
		pod(name, frame, player.DisplayName)
	end
	for who, frame in bravo :: { CFrame } do
		pod(BRAVO[who], frame, string.upper(BRAVO[who]))
	end
	buildBodies(show, acting, seats)

	table.insert(show.Builds, function()
		show.Stage = Stage.New(Home, {
			Origin = CFrame.new(PodCore.HOME_AT),
			Folder = show.Folder,
			Start = 0,
			IsAlone = true,
			Body = bodyOf(show),
			Extra = { Cast = #players, Labels = labels, Made = show.Pods },
		})
	end)

	return show
end

-- Where a trooper whose root is at `root` runs in from to `at` (both the world's): where they stand, or as near it as
-- is clear and in reach.
local function runsFrom(root: CFrame, at: Vector3): CFrame
	local flat = (root.Position - at) * Vector3.new(1, 0, 1)
	local far = math.min(flat.Magnitude, Tune.RUN_IN)
	if far < 0.05 then return root.Rotation + at end
	local way = flat.Unit
	-- Whatever a body would walk into, seen or not.
	local hit = Workspace:Raycast(at + Vector3.yAxis * Tune.KNEE, way * far)
	if hit then far = math.max(hit.Distance - Tune.CLEAR, 0) end
	return root.Rotation + at + way * far
end

-- `players` go and the others stay: their pods where they stand (`frames`), the four seeing the first of them off.
-- `liveOf(who)`: trooper `who`'s own body, which each is taken from and given back to. `isRiding`: this client's player
-- is one of those going, so its blows are felt whole and its line is the scene's.
function Farewell.SeeOff(
	players: { Player },
	frames: { CFrame },
	before: { Riders.TRider },
	isRiding: boolean,
	liveOf: (who: number) -> Model?,
	onShown: () -> ()
): TShow
	local show = newShow(false, PodCore.SEE_OFF_LEAD_SECONDS, before, onShown)
	local origin = frames[1]
	local acting, seats, leavers = {}, {}, {}
	for i, player in players do
		local frame = frames[i]
		if not frame then continue end
		local name = `L{i}`
		acting[name], seats[name] = player, PodCore.SeatRoot(frame)
		leavers[i] = { Rest = origin:ToObjectSpace(frame), Label = player.DisplayName }
		-- At once: the rest's own went as the scene began.
		show.Pods[name] = Pods.Make(frame, player.DisplayName) :: dropPodShow.TPod
		local pod = show.Pods[name]
		if pod then
			pod.LightsShown = PodCore.LIGHTS
			dropPodShow.Timer(pod, PodCore.LIGHTS, dropPodRig.Colors.Boarded)
			dropPodShow.Step(pod, 0, 0)
		end
	end
	buildBodies(show, acting, seats)

	table.insert(show.Builds, function()
		local from, was, live, grips = {}, {}, {}, {}
		for who, name in BRAVO do
			local model = liveOf(who)
			local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
			if not model or not root or not root:IsA("BasePart") then continue end
			local at = PodCore.SeeOffSpots(who)
			from[name] = origin:ToObjectSpace(runsFrom(root.CFrame, origin * at))
			local grip = Handover.GripOf(model)
			live[name], grips[name] = model, if grip then grip.C0 else nil
			local pose = Handover.PoseOf(model)
			-- One taken from further off than they can run is simply there.
			local isNear = (origin * from[name].Position - root.Position + ROOT_UP).Magnitude < 1
			if pose and isNear then
				pose[1] = origin:ToObjectSpace(root.CFrame * pose[1])
				was[name] = pose
			end
		end
		show.Stage = Stage.New(SeeOff, {
			Origin = origin,
			Folder = show.Folder,
			Start = -show.Lead,
			IsAlone = isRiding,
			Body = bodyOf(show),
			Extra = {
				Leavers = leavers,
				Made = show.Pods,
				From = from,
				Was = was,
				Live = live,
				Grips = grips,
				PoseOf = function(name: string): { CFrame }?
					local model = live[name]
					return if model and model.Parent then Handover.PoseOf(model) else nil
				end,
				GripOf = function(name: string): CFrame?
					local model = live[name]
					local grip = if model and model.Parent then Handover.GripOf(model) else nil
					return if grip then grip.C0 else nil
				end,
			},
		})
	end)

	return show
end

-- The acted bodies are seen from here, and nobody they stand in for.
local function reveal(show: TShow)
	for _, rider in show.Before do
		Riders.Destroy(rider)
	end
	table.clear(show.Before)
	for _, rider in show.Riders do
		-- Again: whoever sat there before let go of the body as their copy went.
		Riders.Keep(rider)
		Riders.Hide(rider, true)
	end
	show.OnShown()
end

-- One frame of it, the scene `elapsed` seconds in: what is still to be made, then the stage up to the scene's clock.
function Farewell.Step(show: TShow, elapsed: number)
	local builds = show.Builds
	local from = os.clock()
	-- The seen off's pods stand there already; the rest of it is on in a few frames.
	local isLate = elapsed >= if show.IsHome then show.Lead * 0.6 else 0.25
	while builds[1] and (isLate or os.clock() - from < Tune.BUILD_SLICE) do
		table.remove(builds, 1)()
	end
	local stage = show.Stage
	if not stage then return end

	-- Still the black before it: the bodies take their first pose.
	stage.Step(math.max(elapsed - show.Lead - stage.Clock, 1e-4))
	bravoFace.Step()
	show.Frames += 1
	if show.Frames < Tune.SHOWN_FROM then
		-- Going home it is all still under the black, and a root may be held on its seat from here on
		-- (Commander.Anchor).
		for _, actor in if show.IsHome then {} else stage.Actors do
			actor.Body.Root.CFrame = AWAY
		end
	elseif show.Frames == Tune.SHOWN_FROM then
		reveal(show)
	end
end

-- The stage's lens in the world and its field of view; nil until there is one.
function Farewell.Lens(show: TShow): (CFrame?, number)
	local stage = show.Stage
	if not stage then return nil, 0 end
	local at, fov = stage.Scene.Lens(stage.Clock)
	return stage.Origin * at, fov
end

-- Its pods, still on their way up, handed over on the scene's own clock, `elapsed` now, for whoever steps them out of
-- sight. One still on the floor (skipped) leaves it now.
function Farewell.LetPodsGo(show: TShow, elapsed: number): { dropPodShow.TPod }
	local list = {}
	for _, pod in show.Pods do
		if pod.IsGone then continue end
		dropPodShow.Rebase(pod, show.Lead)
		local liftAt = pod.LiftAt
		pod.LiftAt = if liftAt then math.min(liftAt, elapsed) else elapsed
		pod.LiftSeconds = Tune.CLIMB_SECONDS
		table.insert(list, pod)
	end
	table.clear(show.Pods)
	if show.Stage then show.Stage.IsLeft = true end

	return list
end

-- All of it gone, the real bodies seen again.
function Farewell.End(show: TShow)
	table.clear(show.Builds)
	if show.Stage then show.Stage.Destroy() end
	for _, rider in show.Before do
		Riders.Destroy(rider)
	end
	for _, rider in show.Riders do
		Riders.Destroy(rider)
	end
	for _, pod in show.Pods do
		if not pod.IsGone then dropPodShow.Destroy(pod) end
	end
	show.Folder:Destroy()
end

return Farewell
