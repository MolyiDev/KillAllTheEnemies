-- The drop bays behind the queue pads, on this client: at each pad a bay (Bay, built into the place) with a drop pod a
-- place (dropPodRig) standing on its hatch, its legs folded for the fall. A place the party offers stands open, its
-- lamp on and its walls lit; a member's (sat in it by the server, posed by podClips) wears their name; the pod's ring
-- of lights is the pad's countdown. As the party leaves (PadsCore.EPhase.Teleporting, PadsCore.LAUNCH_SECONDS) every
-- pod with a member in it shuts, shakes as it charges, and falls on its fire (Launch) as its hatch swings open under
-- it, out of the station toward the planet below (Workspace.Planet, the place's), its body with it; a player in one
-- rides the camera down after them toward their mission's place, turned under them and lit (Target), into white, until
-- the teleport takes them. A party that could not leave (Studio, a
-- failed teleport) is back in its bay as the pad opens again.
--
-- LobbyController owns what the server says of each pad (PadView); this draws by it and decides nothing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local LobbyController = require(script.Parent.LobbyController)
local MissionMapController = require(script.Parent.MissionMapController)
-- Through PlayerScripts, the copy that runs.
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local TeleportCoverController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.TeleportCoverController)
local Bay = require(script.Bay)
local Target = require(script.Target)
local dropPodLaunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodLaunch)
local dropPodRig = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.dropPodRig)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local LocalPlayer = Players.LocalPlayer
local EPhase = PadsCore.EPhase
local Colors = dropPodRig.Colors
local UP = Vector3.yAxis
local SOUNDS = "Events"

local Tune = table.freeze({
	-- A pod's doors ease open and shut at this rate (a second), its ramp a beat behind its visor.
	DOOR_RATE = 5,
	-- A root this near a seat (studs, flat) sits in it.
	ON_SEAT = 1.5,
	-- The launch, seconds from the countdown's end: the doors are shut by SHUT, the pod charges from CHARGE (its
	-- walls beating faster, its bells warming, the whole of it shaking up to SHAKE_STUDS), its hatch swings open at
	-- HATCH (a spring: SWING its rate, RING its bounce) and it falls from DROP_AT (LobbyService's LAUNCH_DROP_AT),
	-- each STAGGER after the one before, at FALL studs a second squared; a pod is gone FALL_SECONDS after it drops.
	SHUT = 0.3,
	CHARGE = 0.3,
	SHAKE_STUDS = 0.07,
	HATCH = 0.9,
	SWING = 13,
	RING = 21,
	DROP_AT = 1,
	STAGGER = 0.07,
	FALL = 85,
	FALL_SECONDS = 3.4,
	-- Back in the bay after a launch that went nowhere: up through the hatch over this long.
	RETURN_SECONDS = 0.7,
	RETURN_DEPTH = 16,
	-- The rider's view: it pushes in on the bay until the drop, tips down after the pods, then cuts under the station
	-- (CUT) and falls after them, slower at first (CHASE of their speed) so they go past it, then faster by CHASE_MORE:
	-- kept close behind them it looked level at the pods and the planet never came into it. It turns down from them
	-- toward their place (AIM of the way), the lens opening as they burst out by FOV_OPEN and closing on the planet by
	-- FOV_CLOSE, into white from WHITE over WHITE_SECONDS.
	PUSH = 0.07,
	CUT = 1.32,
	CHASE = 0.3,
	CHASE_MORE = 0.28,
	AIM = 0.62,
	UNDER = Vector3.new(0, -14, 15),
	FOV_UNDER = 78,
	FOV_OPEN = 14,
	FOV_CLOSE = 36,
	WHITE = 3.3,
	WHITE_SECONDS = 0.5,
	SHAKE = 0.22,
	-- The planet's clouds drift: radians a second about the part's own X (its poles lie on the horizon).
	CLOUDS_TURN = math.rad(0.3),
})

type TPlace = {
	Rig: dropPodRig.TRig?,
	Spot: Bay.TPlace,
	Seat: Vector3,
	-- The member sat in it: their body, root and name; nil for none.
	Body: Model?,
	Root: BasePart?,
	Name: string,
	-- Its doors, eased (0 shut to 1 open), and whether they were last asked open.
	Door: number,
	IsOpen: boolean,
	-- Its launch's fire and steam, made the first time it leaves.
	Launch: dropPodLaunch.TLaunch?,
	-- The launch: whether it falls.
	IsFalling: boolean,
}

type TBay = {
	Index: number,
	Pad: BasePart,
	Art: Bay.TBay,
	Places: { TPlace },
	-- os.clock the party's launch began at, and a launch that went nowhere ended at; nil for none.
	LaunchedAt: number?,
	ReturnedAt: number?,
	Done: { [string]: boolean },
}

local DropBayController = {}

local bays: { TBay } = {}
local roots: { [Model]: BasePart } = {}
-- The names of those in it that are no player's (AddBody).
local names: { [Model]: string } = {}
-- The bodies sat in a pod, held in the pose the server plays on them (BodyPoseController.Hold), and the set found this
-- frame.
local heldBodies: { [Model]: true } = {}
local sitting: { [Model]: true } = {}
local selfRoot: BasePart? = nil
local folder: Folder? = nil
-- The launch this player rides: its bay, the view it started from, and the white over the screen.
local riding: TBay? = nil
local rideFrom: CFrame = CFrame.identity
local rideFov = 70
local white: Frame? = nil
-- Where this player's launch falls.
local aimed: Target.TAimed? = nil
-- The planet's cloud shell and where it stood, once found.
local clouds: BasePart? = nil
local cloudsRest = CFrame.identity

local function ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function span(clock: number, from: number, seconds: number): number
	return math.clamp((clock - from) / seconds, 0, 1)
end

-- Nothing of the bays is heard while the mission map has the view: they are not seen then (a party size picked on it opens
-- and shuts pods).
local function play(name: string, at: Vector3)
	if MissionMapController.IsOpen() then return end
	SoundsCore.PlayWorldNamed(SOUNDS, name, at)
end

local function folderOf(): Folder
	local made = folder
	if made and made.Parent then return made end
	made = Instance.new("Folder")
	made.Name = "DropBays"
	made.Parent = Workspace
	folder = made
	return made
end

local function build(index: number, pad: BasePart): TBay
	local holder = folderOf()
	local art = Bay.Find(pad, holder)
	local places = table.create(#PadsCore.PODS)
	for spot in PadsCore.PODS do
		local rig = dropPodRig.New()
		local home = PadsCore.PodAt(pad, spot)
		if rig then
			dropPodRig.Legs(rig, 0)
			dropPodRig.Place(rig, home)
			dropPodRig.Cabin(rig, 0.3)
			rig.Model.Parent = holder
		end
		places[spot] = {
			Rig = rig,
			Spot = art.Places[spot],
			Seat = PadsCore.SeatAt(pad, spot).Position,
			Body = nil,
			Root = nil,
			Name = "",
			Door = 0,
			IsOpen = false,
			Launch = nil,
			IsFalling = false,
		}
	end
	return { Index = index, Pad = pad, Art = art, Places = places, LaunchedAt = nil, ReturnedAt = nil, Done = {} }
end

-- Who sits in each of `bay`'s seats, from the bodies in the place. Never during a launch: the bodies fall then.
local function findMembers(bay: TBay)
	local nearSquared = Tune.ON_SEAT * Tune.ON_SEAT
	for _, spot in bay.Places do
		spot.Body, spot.Root = nil, nil
	end
	for model, root in roots do
		local position = root.Position
		for _, spot in bay.Places do
			local offset = position - spot.Seat
			if offset.X * offset.X + offset.Z * offset.Z > nearSquared or math.abs(offset.Y) > 4 then continue end
			spot.Body, spot.Root = model, root
			local player = Players:GetPlayerFromCharacter(model)
			spot.Name = if player then player.DisplayName else names[model] or ""
			break
		end
	end
end

-- A pod's doors at `door` (0 to 1): the visor first, the ramp a beat behind.
local function doors(rig: dropPodRig.TRig, door: number)
	dropPodRig.Visor(rig, ease(door / 0.75))
	dropPodRig.Ramp(rig, ease((door - 0.25) / 0.75))
end

-- A bay at rest: each place's pod open or shut, lit and named by what the pad says and who sits in it.
local function stepRest(bay: TBay, dt: number)
	local view = LobbyController.PadView(bay.Index)
	local phase = if view then view.Phase() else EPhase.Empty
	local places = if view then view.MaxPlayers() else 0
	local seconds = if view then view.Seconds() else -1
	local total = if view then view.Total() else 1
	local isOffered = phase == EPhase.Choosing or phase == EPhase.Open
	local lit = if phase == EPhase.Open and seconds >= 0
		then math.clamp(math.ceil(dropPodRig.LIGHTS * seconds / math.max(total, 1)), 0, dropPodRig.LIGHTS)
		else dropPodRig.LIGHTS
	findMembers(bay)

	for index, spot in bay.Places do
		local rig = spot.Rig
		if not rig then continue end
		local isTaken = spot.Root ~= nil
		local isOpen = isTaken or (isOffered and index <= places)
		if isOpen ~= spot.IsOpen then
			spot.IsOpen = isOpen
			play(if isOpen then "PodUnlatch" else "PodDoorClose", spot.Spot.Home * dropPodRig.Points.Window)
		end
		local goal = if isOpen then 1 else 0
		if spot.Door ~= goal then
			local door = spot.Door + (goal - spot.Door) * (1 - math.exp(-Tune.DOOR_RATE * dt))
			spot.Door = if math.abs(goal - door) < 1e-3 then goal else door
			doors(rig, spot.Door)
		end
		dropPodRig.Slit(rig, if isTaken then Colors.Boarded elseif isOpen then Colors.Ready else nil)
		dropPodRig.Lights(rig, if isOpen then lit else 0)
		dropPodRig.Lamp(rig, if isOpen then 1 else 0)
		dropPodRig.Cabin(rig, if isOpen then 1 else 0.3)
		dropPodRig.Beacon(rig, if isOpen then 1 else 0)
		dropPodRig.Name(rig, if isTaken then spot.Name else "")
	end
end

local function once(bay: TBay, name: string, isDue: boolean): boolean
	if not isDue or bay.Done[name] then return false end
	bay.Done[name] = true
	return true
end

-- A launch `t` seconds in: every pod with a member in it shuts, is let go and falls, its body with it.
local function stepLaunch(bay: TBay, t: number, dt: number)
	local middle = bay.Pad.CFrame * Vector3.new(0, 4, PadsCore.PODS[1].Position.Z)
	if once(bay, "Shut", true) then play("PodDoorClose", middle) end
	if once(bay, "Charge", t >= Tune.CHARGE) then play("DropPodChargeUp", middle) end
	local isHatchDue = once(bay, "Hatch", t >= Tune.HATCH)
	if isHatchDue then
		play("PodUnlatch", middle - UP * 3)
		play("PodDoorSlam", middle - UP * 3)
	end
	if once(bay, "Fall", t >= Tune.DROP_AT) then
		play("PodFall", middle - UP * 30)
		-- The rider's own pod is heard from inside as the view falls after it.
		local root = selfRoot
		if riding == bay and root then
			for _, spot in bay.Places do
				local rig = spot.Rig
				if rig and spot.Root == root then SoundsCore.PlayNamedOnPart(SOUNDS, "DropPodRide", rig.Heart) end
			end
		end
	end
	-- The leaves swing down on a spring: through their stop and back to it.
	local swung = t - Tune.HATCH
	local hatch = if swung > 0 then 1 - math.exp(-Tune.SWING * swung) * math.cos(Tune.RING * swung) else 0
	local charge = span(t, Tune.CHARGE, Tune.DROP_AT - Tune.CHARGE)

	local order = 0
	for _, spot in bay.Places do
		local rig = spot.Rig
		local root = spot.Root
		if not rig or not root then continue end
		order += 1
		spot.IsFalling = true
		local launch = spot.Launch
		if not launch then
			launch = dropPodLaunch.New(rig, spot.Spot.Puff, folderOf())
			spot.Launch = launch
		end
		spot.Door = math.max(spot.Door - dt / Tune.SHUT, 0)
		doors(rig, spot.Door)
		spot.IsOpen = false
		-- Its walls beat faster as it charges, and its lights run up its fins.
		local isBeat = t < Tune.DROP_AT and math.floor(t * (6 + 10 * charge)) % 2 == 0
		dropPodRig.Slit(rig, if isBeat then Colors.Leaving else Colors.Boarded)
		dropPodRig.Lights(rig, if t < Tune.DROP_AT then math.ceil(dropPodRig.LIGHTS * charge) else dropPodRig.LIGHTS)
		Bay.Hatch(spot.Spot, hatch)
		if isHatchDue then dropPodLaunch.Hatch(launch) end

		local fallen = t - Tune.DROP_AT - (order - 1) * Tune.STAGGER
		local frame = spot.Spot.Home
		if fallen > 0 then
			frame *= CFrame.new(0, -0.5 * Tune.FALL * fallen * fallen, 0)
			if fallen >= dropPodLaunch.Tune.BURN_AFTER then dropPodRig.Thrust(rig, 1) end
			dropPodRig.Heat(rig, span(fallen, 0.4, 1.4))
		elseif charge > 0 then
			-- Charging, it shakes on its hatch, harder toward the drop, its bells warming.
			local shake = Tune.SHAKE_STUDS * charge * charge
			frame *= CFrame.new((math.random() - 0.5) * shake, 0, (math.random() - 0.5) * shake)
			dropPodRig.Thrust(rig, 0.5 * charge)
		end
		if fallen < Tune.FALL_SECONDS then
			dropPodRig.Place(rig, frame)
			dropPodLaunch.Step(launch, charge, fallen, Tune.FALL * math.max(fallen, 0))
		elseif rig.Model.Parent then
			-- Gone: its fire goes with it; what it left in the chute fades where it is.
			rig.Model.Parent = nil
			dropPodLaunch.Stop(launch)
		end
		-- The server holds the root in its seat; drawn here it falls with its pod (a write of this client's own).
		if root.Parent then root.CFrame = frame * PadsCore.SEAT end
	end
end

-- Back from a launch that went nowhere: each pod that fell comes up through its hatch, which shuts under it, its body
-- in it.
local function stepReturn(bay: TBay, t: number)
	local u = span(t, 0, Tune.RETURN_SECONDS)
	local rise = 1 - (1 - u) ^ 3
	for _, spot in bay.Places do
		local rig = spot.Rig
		if not rig or not spot.IsFalling then continue end
		local frame = spot.Spot.Home * CFrame.new(0, -Tune.RETURN_DEPTH * (1 - rise), 0)
		rig.Model.Parent = folderOf()
		dropPodRig.Place(rig, frame)
		dropPodRig.Thrust(rig, 0)
		dropPodRig.Heat(rig, 0)
		local launch = spot.Launch
		if launch then dropPodLaunch.Stop(launch) end
		Bay.Hatch(spot.Spot, 1 - ease(span(u, 0.7, 0.3)))
		local root = spot.Root
		if root and root.Parent then root.CFrame = frame * PadsCore.SEAT end
		if u >= 1 then spot.IsFalling = false end
	end
	if u >= 1 then bay.ReturnedAt = nil end
end

-- ============================== The rider's view

local function whiteOf(): Frame
	local made = white
	if made then return made end
	local gui = Instance.new("ScreenGui")
	gui.Name = "DropBayWhite"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 60
	made = Instance.new("Frame")
	made.Size = UDim2.fromScale(1, 1)
	made.BackgroundColor3 = Color3.new(1, 1, 1)
	made.BackgroundTransparency = 1
	made.BorderSizePixel = 0
	made.Parent = gui
	gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	white = made
	return made
end

-- The pods this launch drops, as they are drawn now: their middle.
local function fallingMiddle(bay: TBay): Vector3
	local sum, count = Vector3.zero, 0
	for _, spot in bay.Places do
		local rig = spot.Rig
		if not rig or not spot.IsFalling then continue end
		sum += rig.Frame.Position
		count += 1
	end
	return if count > 0 then sum / count else bay.Pad.Position
end

local function rideStep(_: number): (CFrame, number)
	local bay = riding
	local launchedAt = if bay then bay.LaunchedAt else nil
	if not bay or not launchedAt then return rideFrom, rideFov end
	local t = os.clock() - launchedAt
	local middle = fallingMiddle(bay) + UP * 5
	local shake = Tune.SHAKE * span(t, Tune.CHARGE, 0.6)
	local kick = CFrame.new((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, 0)
	whiteOf().BackgroundTransparency = 1 - ease(span(t, Tune.WHITE, Tune.WHITE_SECONDS))

	if t < Tune.CUT then
		-- In on the bay, then down after the pods as the floor takes them.
		local push = ease(t / Tune.DROP_AT) * Tune.PUSH
		local eye = rideFrom.Position:Lerp(middle, push)
		local look = rideFrom.Position + rideFrom.LookVector * (middle - rideFrom.Position).Magnitude
		local down = ease(span(t, Tune.DROP_AT, Tune.CUT - Tune.DROP_AT))
		return CFrame.lookAt(eye, look:Lerp(middle, down)) * kick, rideFov - 6 * down
	end

	-- Under the station: falling after them, never as fast, the planet coming up.
	local since = t - Tune.CUT
	local fallen = math.max(t - Tune.DROP_AT, 0)
	local front = bay.Pad.CFrame.ZVector
	local home = bay.Pad.CFrame * Vector3.new(0, 0, PadsCore.PODS[1].Position.Z)
	local chase = Tune.CHASE + Tune.CHASE_MORE * ease((fallen - 1.1) / 1.3)
	local drop = 0.5 * Tune.FALL * fallen * fallen * chase
	local eye = home + UP * (Tune.UNDER.Y - drop) + front * Tune.UNDER.Z
	local way = (middle - eye).Unit
	local place = aimed
	if place then
		Target.Step(place, t)
		way = way:Lerp((place.Ground.Position - eye).Unit, Tune.AIM * ease((since - 0.35) / 0.9))
	end
	local roll = CFrame.Angles(0, 0, math.rad(8) * math.sin(since * 1.7))
	local fov = Tune.FOV_UNDER + Tune.FOV_OPEN * ease(since / 0.55) - Tune.FOV_CLOSE * ease((since - 0.55) / 1.6)
	return CFrame.lookAt(eye, eye + way, front) * roll * kick, fov
end

-- This player's bay starts or ends its launch: the view rides it down, or is given back.
local function ride(bay: TBay?)
	if riding == bay then return end
	riding = bay
	local last = aimed
	if last then
		aimed = nil
		Target.Clear(last)
	end
	if bay then
		local view = LobbyController.PadView(bay.Index)
		local mission = if view then MissionsCore.Of(view.Mission()) else nil
		local middle = bay.Pad.CFrame * Vector3.new(0, 0, PadsCore.PODS[1].Position.Z)
		if mission then aimed = Target.Aim(mission, middle, bay.Pad.CFrame.ZVector) end
		local camera = Workspace.CurrentCamera
		rideFrom, rideFov = camera.CFrame, camera.FieldOfView
		CameraController.Script(rideStep)
		return
	end
	whiteOf().BackgroundTransparency = 1
	CameraController.Script(nil)
end

local function isMine(bay: TBay): boolean
	local root = selfRoot
	if not root then return false end
	for _, spot in bay.Places do
		if spot.Root == root then return true end
	end
	return false
end

-- ============================== Each frame

-- The planet's clouds drift under the station: one write a frame, on a part the place holds.
local function turnClouds(now: number)
	-- Turned under a launch: it stays as it was turned.
	if aimed then return end
	local shell = clouds
	if not shell then
		local planet = Workspace:FindFirstChild("Planet")
		local found = if planet then planet:FindFirstChild("Clouds") else nil
		if not found or not found:IsA("BasePart") then return end
		shell, clouds, cloudsRest = found, found, found.CFrame
	end
	shell.CFrame = cloudsRest * CFrame.Angles((now * Tune.CLOUDS_TURN) % (2 * math.pi), 0, 0)
end

-- Every body in a pod held in its pose, so no movement look (a glide, the Stampede, a mount) poses it over the clip, and
-- every body out of one let go.
local function holdSitters()
	table.clear(sitting)
	for _, bay in bays do
		for _, spot in bay.Places do
			if spot.Body then sitting[spot.Body] = true end
		end
	end

	for body in sitting do
		if heldBodies[body] then continue end
		heldBodies[body] = true
		BodyPoseController.Hold(body, true)
	end

	for body in heldBodies do
		if sitting[body] then continue end
		heldBodies[body] = nil
		BodyPoseController.Hold(body, false)
	end
end

local function step(dt: number)
	local now = os.clock()
	turnClouds(now)
	for _, bay in bays do
		local view = LobbyController.PadView(bay.Index)
		local isLeaving = view ~= nil and view.Phase() == EPhase.Teleporting
		if isLeaving and not bay.LaunchedAt then
			bay.LaunchedAt = now
			bay.ReturnedAt = nil
			table.clear(bay.Done)
			findMembers(bay)
			if isMine(bay) then
				ride(bay)
				-- The teleport goes out as the pod drops (LobbyService): its cover waits for the fall.
				TeleportCoverController.HoldUntil(now + PadsCore.LAUNCH_SECONDS)
			end
		elseif not isLeaving and bay.LaunchedAt then
			bay.LaunchedAt = nil
			bay.ReturnedAt = now
			if riding == bay then
				ride(nil)
				TeleportCoverController.HoldUntil(0)
			end
		end

		local launchedAt, returnedAt = bay.LaunchedAt, bay.ReturnedAt
		if launchedAt then
			stepLaunch(bay, now - launchedAt, dt)
		elseif returnedAt then
			stepReturn(bay, now - returnedAt)
		else
			stepRest(bay, dt)
		end
	end
	holdSitters()
end

-- A party's bot sits in a pod (PartyBotsController): its door, plate and fall are a member's, until dropped.
function DropBayController.AddBody(model: Model, root: BasePart, name: string)
	roots[model] = root
	names[model] = name
end

function DropBayController.DropBody(model: Model)
	roots[model] = nil
	names[model] = nil
end

DropBayController.OnCharacterAdded = function(character: TCharacter.TCharacter)
	roots[character] = character.HumanoidRootPart
end :: TCharacterEvents.OnCharacterAdded

DropBayController.OnCharacterRemoving = function(character: TCharacter.TCharacter)
	roots[character] = nil
end :: TCharacterEvents.OnCharacterRemoving

DropBayController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfRoot = character.HumanoidRootPart
end :: TCharacterEvents.OnCharacterAdded

DropBayController.OnSelfCharacterRemoving = function()
	selfRoot = nil
end :: TCharacterEvents.OnCharacterRemoving

DropBayController.OnStart = function()
	-- GetPads waits for the place: the bays are built off the first frames.
	task.spawn(function()
		for index, pad in PadsCore.GetPads() do
			bays[index] = build(index, pad)
		end
		RunService.PreRender:Connect(frameLabel("DropBayController", step))
	end)
end

return Ignis.Register(DropBayController)
