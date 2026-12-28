-- Where the results are shown: the station's recovery bay (ReplicatedStorage.Models.RecoveryBay, made by
-- Assets/models/Lobby/RecoveryBay/bay.luau in the tutorial station's pieces), cloned once on this client and put in the
-- Workspace from Begin to End at PLACE. The squad's pods come back up through its floor's hatches one after another in
-- Squad.Arrange's order (the MVP last), each locking in its arrival with a kick of the camera; their ramps drop and each
-- steps out and walks to their square (Arrival). Out of the windows, the planet they came from and the burning giant.
--
-- The camera is taken while it shows (written after CameraController, which only lays offsets on what it finds) and
-- dollies in, and every frame each head is projected to the screen for its tag (TMember.HeadAt).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local classAvatar = require(script.Parent.Parent.Parent.Utils.classAvatar)
local Arrival = require(script.Parent.Arrival)
local Types = require(script.Parent.Types)

local Tune = table.freeze({
	-- The camera, in the bay's frame: where it rests and looks (to the left of the room's middle, so the squad stands left
	-- of the match stats), where its dolly starts and how long it takes; a pod locking in kicks it down, on a spring.
	EYE = Vector3.new(1, 5.6, 17),
	TARGET = Vector3.new(1, 4.4, 0),
	EYE_FROM = Vector3.new(3, 8.8, 25),
	DOLLY = 1.3,
	FOV = 70,
	LAND_KICK = 2.6,
	MVP_KICK = 5.4,
	KICK_STIFF = 260,
	KICK_DAMP = 22,
	-- A pod's way in: its hatch's leaves swing down, it comes up its chute (a cubic out), sinks a little as it takes the
	-- weight, its door opens and its rider gets out; its hull cools from the trip and its strip goes amber to green.
	OPEN = 0.35,
	RISE = 1.25,
	LEAF_TURN = math.rad(100),
	SETTLE = 0.15,
	SETTLE_RATE = 9,
	SETTLE_WAVE = 30,
	SETTLE_SECONDS = 0.8,
	DOOR_AT = 0.3,
	DOOR = 0.65,
	OUT_AT = 0.55,
	HEAT = 0.8,
	COOL = 3.5,
	-- The rim round a hatch blinks this many times a second while its pod is coming, from this long before.
	BLINK = 4,
	BLINK_BEFORE = 0.6,
	-- The chute's light as a pod comes up it, and how fast it goes out once it is in.
	GLOW = 1.2,
	GLOW_OUT = 2,
	-- How far the tag floats over the top of the head (studs), and over the feet before the avatar has loaded.
	TAG_OVER = 0.7,
	DEFAULT_HEAD = 5.2,
	-- The worlds out of the windows are hung inside this many studs of the eye on every graphics level: the lowest
	-- draws nothing past 500 (GraphicsQualityController.DrawnStuds), so they are nearer and smaller, the same picture.
	REACH = 470,
	-- The planet they came from, low in the back left windows: as designed 2,549 studs off and 984 round.
	PLANET_AWAY = Vector3.new(-500, -855, -2349),
	PLANET_RADIUS = 984,
	PLANET_TURN = CFrame.Angles(math.rad(70), 0, math.rad(-10)),
	-- The burning giant in its ring of stones (SkyController's), far off through the right window, smaller than the
	-- lobby hangs it: its way, its width at BODY_AT, and its pieces' shares of their meshes, the ring's tip and turn.
	GIANT_TOWARD = Vector3.new(15, 8.5, -43),
	GIANT_BALL = 66,
	BODY_AT = 800,
	GIANT_SHARE = 0.8956,
	RING_SHARE = 0.5209,
	RING_TIP = CFrame.Angles(0, 0, math.rad(21)) * CFrame.Angles(math.rad(17), 0, 0),
	RING_SPIN = 1.6,
	-- A few rocks drifting across the right windows: how many, how far, where across and up (shares of how far: inside
	-- the right windows' view), their size and speed (studs a second).
	ROCKS = 7,
	ROCK_NEAR = 140,
	ROCK_FAR = 330,
	ROCK_ACROSS = Vector2.new(0.12, 0.42),
	ROCK_UP = Vector2.new(-0.06, 0.25),
	ROCK_SMALL = 3,
	ROCK_BIG = 17,
	ROCK_SPEED = 2.2,
	SEED = 7,
})

-- Where the bay stands: high over the station's middle (Workspace.Planet's Globe + SkyController's MIDDLE), above the
-- lobby's ring of drifting rocks, and turned 35 degrees so the lobby's own giant and moon (SkyController, hung from the
-- eye) are behind its walls: its own are in its windows.
local PLACE = CFrame.new(-100, 620, -13) * CFrame.Angles(0, math.rad(35), 0)
-- The bay's numbers (bay.luau's): its hatches along x, their row, how deep their chutes go, where each slot stands and
-- which hatch its pod comes up through.
local HATCHES = table.freeze({ -28, -14, 0, 14 })
local HATCH_HALF, HATCH_Z, CHUTE = 6, -13, 15
local SPOTS = table.freeze({
	Vector3.new(0, 0, 0),
	Vector3.new(-8, 0, -2.5),
	Vector3.new(8, 0, -2.5),
	Vector3.new(-12.5, 0, 1),
})
local SLOT_HATCH = table.freeze({ 3, 2, 4, 1 })
-- The colours a hatch's rim says: waiting, a pod coming (blinking with waiting), a pod in.
local RIM_WAIT = Color3.fromHex("5978ce")
local RIM_COMING = Color3.fromHex("ffa733")
local RIM_IN = Color3.fromHex("6db665")
local SOUNDS = "Events"
-- The door faces the camera: the pod model's door is toward its -Z.
local DOOR_OUT = CFrame.Angles(0, math.pi, 0)

type THatch = {
	Leaves: { { Part: BasePart, Rest: CFrame, Side: number } },
	Rims: { BasePart },
	Lift: BasePart,
	LiftRest: CFrame,
	Glow: PointLight?,
	X: number,
	-- What was last written, so nothing is written twice.
	Open: number,
	Up: number,
	Color: Color3,
	Shine: number,
}
-- One of the squad's arrivals: its pod, its hatch, when it locks in (fixed once its hatch opens) and its body once the
-- avatar is in.
type TArrive = {
	Pod: dropPodRig.TRig,
	Hatch: THatch,
	Slot: number,
	Arrive: number?,
	HasDocked: boolean,
	HasOpened: boolean,
	HasDoor: boolean,
	IsLit: boolean,
	Model: Model?,
	Body: Arrival.TBody?,
}

local Stage = {}

-- How long before its turn a pod's hatch opens: Squad's first turn comes no sooner.
Stage.LEAD_SECONDS = Tune.OPEN + Tune.RISE

local bay: Model? = nil
local origin = PLACE
local folder: Folder? = nil
local hatches: { THatch } = {}
local arrivals: { [Types.TMember]: TArrive } = {}
local saved: { Type: Enum.CameraType, Fov: number }? = nil
local kick, kickSpeed = 0, 0
local clock = 0
-- Seconds since the screen went up, run on through its close: the screen's own clock starts again as it shuts, and
-- read that way every pod would drop back down its chute on the press.
local showSince = 0
local ring: BasePart? = nil
local ringAt = CFrame.identity
-- Where the camera is sent instead of the bay (Look).
local lookAt: { Lens: CFrame, Fov: number }? = nil
local rocks: { { Part: BasePart, From: Vector3, Axis: Vector3, Tumble: number, Speed: number } } = {}
local handing: { { Body: Arrival.TBody, Spot: Vector3 } } = {}
local handOver: RBXScriptConnection? = nil

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- The worlds out of the windows, hung once about where the camera rests: the place's planet copied small, the sky's
-- giant and its ring, and the rocks.
local function hangWorlds(parent: Instance)
	local eye = origin * Tune.EYE
	local planet = Workspace:FindFirstChild("Planet")
	if planet then
		local away = origin:VectorToWorldSpace(Tune.PLANET_AWAY)
		local share = Tune.REACH / (away.Magnitude + Tune.PLANET_RADIUS)
		local at = CFrame.new(eye + away * share) * origin.Rotation * Tune.PLANET_TURN
		for _, piece in planet:GetChildren() do
			if not piece:IsA("BasePart") then continue end
			local copy = piece:Clone()
			still(copy)
			copy.Size = piece.Size * share
			copy.CFrame = at
			copy.Parent = parent
		end
	end

	local models = ReplicatedStorage:FindFirstChild("Models")
	local pieces = if models then models:FindFirstChild("SkyPieces") else nil
	if not pieces then return end
	local toward = origin:VectorToWorldSpace(Tune.GIANT_TOWARD).Unit
	-- Its ring is its farthest piece: everything is brought in as far as that needs.
	local share = math.min(Tune.REACH / (Tune.BODY_AT + Tune.GIANT_BALL / Tune.RING_SHARE / 2), 1)
	local ball = Tune.GIANT_BALL * share
	local at = CFrame.lookAlong(eye + toward * Tune.BODY_AT * share, toward)
	local function hang(name: string, size: Vector3): BasePart?
		local source = pieces:FindFirstChild(name)
		if not source or not source:IsA("BasePart") then return nil end
		local copy = source:Clone()
		still(copy)
		copy.Size = size
		copy.CFrame = at
		copy.Parent = parent
		return copy
	end
	hang("Giant", Vector3.one * ball / Tune.GIANT_SHARE)
	hang("GiantGlow", Vector3.new(ball * 2, ball * 2, 0.2))
	ring = hang("GiantRing", Vector3.one * ball / Tune.RING_SHARE)
	ringAt = at * Tune.RING_TIP

	local random = Random.new(Tune.SEED)
	for index = 1, Tune.ROCKS do
		local source = pieces:FindFirstChild(`Rock{(index - 1) % 3 + 1}`)
		if not source or not source:IsA("BasePart") then continue end
		local copy = source:Clone()
		still(copy)
		local size = Tune.ROCK_SMALL + (Tune.ROCK_BIG - Tune.ROCK_SMALL) * random:NextNumber() ^ 2
		copy.Size *= size / math.max(copy.Size.X, copy.Size.Z)
		copy.Parent = parent
		local depth = random:NextNumber(Tune.ROCK_NEAR, Tune.ROCK_FAR)
		table.insert(rocks, {
			Part = copy,
			From = Vector3.new(
				random:NextNumber(Tune.ROCK_ACROSS.X, Tune.ROCK_ACROSS.Y) * depth,
				random:NextNumber(Tune.ROCK_UP.X, Tune.ROCK_UP.Y) * depth,
				-depth
			),
			Axis = random:NextUnitVector(),
			Tumble = random:NextNumber(0.2, 0.6),
			Speed = Tune.ROCK_SPEED * random:NextNumber(0.7, 1.4),
		})
	end
end

local function gatherHatches(model: Model)
	table.clear(hatches)
	local group = model:FindFirstChild("Hatches")
	for index, x in HATCHES do
		local found = if group then group:FindFirstChild(`Hatch{index}`) else nil
		local lift = if found then found:FindFirstChild("Lift") else nil
		if not found or not lift or not lift:IsA("BasePart") then continue end
		local well = found:FindFirstChild("WellLight")
		local glow = if well then well:FindFirstChildOfClass("PointLight") else nil
		local hatch: THatch = {
			Leaves = {},
			Rims = {},
			Lift = lift,
			LiftRest = lift.CFrame,
			Glow = glow,
			X = x,
			Open = 0,
			Up = 0,
			Color = RIM_WAIT,
			Shine = 0,
		}
		for _, part in found:GetChildren() do
			if not part:IsA("BasePart") then continue end
			if part.Name == "LeafLeft" or part.Name == "LeafRight" then
				table.insert(
					hatch.Leaves,
					{ Part = part, Rest = part.CFrame, Side = if part.Name == "LeafLeft" then -1 else 1 }
				)
			elseif part.Name == "Rim" then
				table.insert(hatch.Rims, part)
			end
		end
		hatches[index] = hatch
	end
end

-- The hatch's leaves `open` of the way down (each about its outer edge), its lift `up` of the way up its chute: written
-- only when they move.
local function moveHatch(hatch: THatch, open: number, up: number)
	if open ~= hatch.Open then
		hatch.Open = open
		local angle = Tune.LEAF_TURN * open
		for _, leaf in hatch.Leaves do
			local hinge = origin * CFrame.new(hatch.X + leaf.Side * HATCH_HALF, -0.15, HATCH_Z)
			leaf.Part.CFrame = hinge * CFrame.Angles(0, 0, leaf.Side * angle) * hinge:Inverse() * leaf.Rest
		end
	end
	if up ~= hatch.Up then
		hatch.Up = up
		hatch.Lift.CFrame = hatch.LiftRest + origin.UpVector * (CHUTE * up)
	end
end

local function lightHatch(hatch: THatch, color: Color3, shine: number)
	if color ~= hatch.Color then
		hatch.Color = color
		for _, rim in hatch.Rims do
			rim.Color = color
		end
	end
	local stepped = math.round(shine * 20) / 20
	if hatch.Glow and stepped ~= hatch.Shine then
		hatch.Shine = stepped
		hatch.Glow.Brightness = stepped
	end
end

-- Every hatch shut and dark again, for the next show.
local function settleHatches()
	for _, hatch in hatches do
		moveHatch(hatch, 0, 0)
		lightHatch(hatch, RIM_WAIT, 0)
	end
end

local function arrivalOf(member: Types.TMember): TArrive?
	local found = arrivals[member]
	if found then return found end
	local hatch = hatches[SLOT_HATCH[member.Slot] or 1]
	local rig = dropPodRig.New()
	if not hatch or not rig or not folder then return nil end
	dropPodRig.Name(rig, member.Name)
	dropPodRig.Legs(rig, 0)
	rig.Model.Parent = folder
	found = {
		Pod = rig,
		Hatch = hatch,
		Slot = member.Slot,
		Arrive = nil,
		HasDocked = false,
		HasOpened = false,
		HasDoor = false,
		IsLit = false,
		Model = nil,
		Body = nil,
	}
	arrivals[member] = found
	return found
end

local function play(name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(SOUNDS, name, at)
end

local function spotOf(arrive: TArrive, body: Arrival.TBody): Vector3
	return (origin * CFrame.new(SPOTS[arrive.Slot] or SPOTS[#SPOTS])).Position + origin.UpVector * body.Lift
end

-- The avatar in, once it has loaded: in its aura, in the seat, or (late for its ride) walking from the ramp's foot.
local function takeBody(arrive: TArrive, member: Types.TMember, model: Model, since: number)
	arrive.Model = model
	-- In the seat before it is in the world, its root held: nothing drops it for a frame.
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
		model:PivotTo(arrive.Pod.Frame * podClips.SEAT_ROOT)
	end
	model.Parent = folder
	EquipmentWearController.StageAura(model, classAvatar.AuraOf(member.Dress))
	local body = Arrival.Take(model, member.Dress, member.IsMvp)
	arrive.Body = body
	local dock = arrive.Arrive
	if not body or not dock or since < dock + Tune.OUT_AT then return end
	local rampFoot = arrive.Pod.Frame * CFrame.new(0, 0, -6.4)
	Arrival.WalkFrom(body, rampFoot, spotOf(arrive, body), origin * Tune.EYE, origin.Position.Y)
end

-- Its hatch and its pod for this moment (`since` the screen went up, its lock `dock`): the leaves swung down, the pod up
-- its chute and settling as it takes the weight, its hull cooling, its strip amber to green, its door open, each with
-- its own sound and a kick of the camera on the lock.
local function stepPod(arrive: TArrive, isMvp: boolean, since: number, dock: number)
	local hatch, rig = arrive.Hatch, arrive.Pod
	local hatchAt = dock - Stage.LEAD_SECONDS
	local open = math.clamp((since - hatchAt) / Tune.OPEN, 0, 1)
	local rise = math.clamp((since - hatchAt - Tune.OPEN) / Tune.RISE, 0, 1)
	local settled = since - dock
	-- The sink dies away and then is none, so nothing is written again once it is still.
	local sink = if settled > 0 and settled < Tune.SETTLE_SECONDS
		then Tune.SETTLE * math.exp(-settled * Tune.SETTLE_RATE) * math.sin(settled * Tune.SETTLE_WAVE)
		else 0
	local lift = 1 - (1 - rise) ^ 3 - sink / CHUTE
	moveHatch(hatch, open * open * (3 - 2 * open), lift)
	dropPodRig.Place(rig, origin * CFrame.new(hatch.X, -CHUTE * (1 - lift), HATCH_Z) * DOOR_OUT)

	local isDocked = settled >= 0
	local rim = RIM_WAIT
	if isDocked then
		rim = RIM_IN
	elseif since >= hatchAt - Tune.BLINK_BEFORE and math.floor(since * Tune.BLINK) % 2 == 0 then
		rim = RIM_COMING
	end
	lightHatch(hatch, rim, if isDocked then math.max(0, Tune.GLOW - settled * Tune.GLOW_OUT) else Tune.GLOW * open)
	-- The rig writes its heat and door only as they change.
	dropPodRig.Heat(rig, if isDocked then Tune.HEAT * math.max(0, 1 - settled / Tune.COOL) else Tune.HEAT)
	local door = math.clamp((settled - Tune.DOOR_AT) / Tune.DOOR, 0, 1)
	local eased = door * door * (3 - 2 * door)
	dropPodRig.Visor(rig, eased)
	dropPodRig.Ramp(rig, eased)

	if not arrive.IsLit then
		arrive.IsLit = true
		dropPodRig.Lights(rig, dropPodRig.LIGHTS)
		dropPodRig.Slit(rig, dropPodRig.Colors.Leaving)
		dropPodRig.Cabin(rig, 1)
		dropPodRig.Lamp(rig, 1)
		dropPodRig.Beacon(rig, 1, 0)
	end
	if open > 0 and not arrive.HasOpened then
		arrive.HasOpened = true
		play("PodUnlatch", (origin * CFrame.new(hatch.X, 0, HATCH_Z)).Position)
	end
	if isDocked and not arrive.HasDocked then
		arrive.HasDocked = true
		kickSpeed -= if isMvp then Tune.MVP_KICK else Tune.LAND_KICK
		dropPodRig.Slit(rig, dropPodRig.Colors.Boarded)
		play("DropPodSettle", (origin * CFrame.new(hatch.X, 0, HATCH_Z)).Position)
	end
	if door > 0 and not arrive.HasDoor then
		arrive.HasDoor = true
		play("DropPodVisor", (origin * CFrame.new(hatch.X, 4, HATCH_Z)).Position)
	end
end

-- Its rider for this moment: sat, getting out (handed to the walk after the Animator, handOverBodies), walking, standing.
local function stepBody(arrive: TArrive, body: Arrival.TBody, since: number, dock: number, dt: number)
	local seat = arrive.Pod.Frame * podClips.SEAT_ROOT
	if body.Stage == "Seat" then
		Arrival.Sit(body, seat)
		if since >= dock + Tune.OUT_AT then Arrival.GetOut(body) end
	elseif body.Stage == "Out" then
		if Arrival.StepOut(body, seat, dt) then table.insert(handing, { Body = body, Spot = spotOf(arrive, body) }) end
	elseif body.Stage == "Hand" then
		Arrival.Sit(body, seat)
	else
		Arrival.StepWalk(body, dt, clock)
	end
end

-- One member's arrival for this moment: their hatch, their pod and their body. Gives where their tag goes (over the
-- head, or over their square before the avatar is in).
local function stepArrival(member: Types.TMember, since: number, dt: number, arriveAt: number): Vector3
	local head = origin * (SPOTS[member.Slot] or SPOTS[#SPOTS]) + origin.UpVector * (Tune.DEFAULT_HEAD + Tune.TAG_OVER)
	local arrive = arrivalOf(member)
	if not arrive then return head end
	-- Its lock is fixed once its hatch opens: an avatar arriving later does not move a ride already begun.
	if not arrive.Arrive and since >= arriveAt - Stage.LEAD_SECONDS then arrive.Arrive = arriveAt end
	local dock = arrive.Arrive or arriveAt
	stepPod(arrive, member.IsMvp, since, dock)

	local model = member.Avatar()
	if model and arrive.Model ~= model then takeBody(arrive, member, model, since) end
	if arrive.Body then stepBody(arrive, arrive.Body, since, dock, dt) end

	local headPart = if model then model:FindFirstChild("Head") else nil
	if headPart and headPart:IsA("BasePart") then
		head = headPart.Position + origin.UpVector * (headPart.Size.Y / 2 + Tune.TAG_OVER)
	end
	return head
end

-- After the Animator: each body StepOut handed over this frame takes its walk (Arrival.HandOver).
local function handOverBodies()
	if #handing == 0 then return end
	local eye = origin * Tune.EYE
	for _, entry in handing do
		Arrival.HandOver(entry.Body, entry.Spot, eye, origin.Position.Y)
	end
	table.clear(handing)
end

-- Brings the bay in and takes the camera into it. False when the place has no bay.
function Stage.Begin(): boolean
	Stage.End()
	if not bay then
		local models = ReplicatedStorage:FindFirstChild("Models")
		local source = if models then models:FindFirstChild("RecoveryBay") else nil
		if not source or not source:IsA("Model") then
			warn("[LobbyEnteringController] no Models.RecoveryBay in ReplicatedStorage: the squad has nowhere to stand")
			return false
		end
		-- Placed and filled once, out of the world, where nothing it does rebuilds anything.
		local made = source:Clone()
		made:PivotTo(PLACE)
		origin = PLACE
		gatherHatches(made)
		local worlds = Instance.new("Folder")
		worlds.Name = "Worlds"
		worlds.Parent = made
		hangWorlds(worlds)
		bay = made
	end
	local model = bay :: Model
	settleHatches()
	clock = 0
	showSince = 0
	kick, kickSpeed = 0, 0

	local squad = Instance.new("Folder")
	squad.Name = "Squad"
	squad.Parent = model
	folder = squad
	model.Parent = Workspace
	handOver = RunService.PreSimulation:Connect(frameLabel("LobbyEnteringHandOver", handOverBodies))

	local camera = Workspace.CurrentCamera
	saved = { Type = camera.CameraType, Fov = camera.FieldOfView }
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = Tune.FOV
	return true
end

-- The kick's spring, solved over `dt` rather than stepped through it: stepped, frames slower than about 12 a second
-- threw the camera billions of studs off, and a phone just past its loading screen showed empty space (2026-12-21).
local function stepKick(dt: number)
	local decay = Tune.KICK_DAMP / 2
	local rate = math.sqrt(Tune.KICK_STIFF - decay * decay)
	local fall = math.exp(-decay * dt)
	local cos, sin = math.cos(rate * dt), math.sin(rate * dt) / rate
	local from, speed = kick, kickSpeed
	kick = fall * (from * cos + (speed + decay * from) * sin)
	kickSpeed = fall * (speed * cos - (decay * speed + Tune.KICK_STIFF * from) * sin)
end

-- One frame of the scene: the worlds, the camera, the pods and the bodies. Writes each member's HeadAt.
function Stage.Step(state: Types.TState, times: Types.TClock, dt: number, arriveAt: (Types.TMember) -> number)
	if not bay then return end
	clock += dt
	if ring then ring.CFrame = ringAt * CFrame.Angles(0, math.rad(clock * Tune.RING_SPIN % 360), 0) end
	local eye = origin * Tune.EYE
	for _, rock in rocks do
		local at = rock.From + Vector3.new(-rock.Speed * clock, 0, 0)
		rock.Part.CFrame = CFrame.new(eye + origin:VectorToWorldSpace(at))
			* CFrame.fromAxisAngle(rock.Axis, rock.Tumble * clock)
	end

	showSince = if state.IsOpen() then times.Elapsed() else showSince + dt

	stepKick(dt)
	local camera = Workspace.CurrentCamera
	local dolly = 1 - (1 - math.clamp(showSince / Tune.DOLLY, 0, 1)) ^ 3
	local from = Tune.EYE_FROM:Lerp(Tune.EYE, dolly) + Vector3.new(0, kick, 0)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = Tune.FOV
	camera.CFrame = CFrame.lookAt(origin * from, origin * (Tune.TARGET + Vector3.new(0, kick * 0.6, 0)))

	local since = showSince
	local scale = state.Scale()
	for _, member in state.Members() do
		local head = stepArrival(member, since, dt, arriveAt(member))
		local point = camera:WorldToViewportPoint(head)
		member.HeadAt(Vector3.new(point.X / scale, point.Y / scale, point.Z))
	end
	-- Last, so the tags stay where the bay has them.
	if lookAt then
		camera.CFrame = lookAt.Lens
		camera.FieldOfView = lookAt.Fov
	end
end

-- Holds the camera at `lens` while the bay goes on; with nil it is back in the bay from the next frame.
function Stage.Look(lens: CFrame?, fov: number?)
	lookAt = if lens then { Lens = lens, Fov = fov or Tune.FOV } else nil
end

-- Gives the camera back, shuts the bay and takes it out of the world (it is kept for the next show).
function Stage.End()
	if handOver then handOver:Disconnect() end
	handOver = nil
	table.clear(handing)
	for _, arrive in arrivals do
		if arrive.Body then Arrival.Release(arrive.Body) end
		dropPodRig.Destroy(arrive.Pod)
	end
	table.clear(arrivals)
	if folder then folder:Destroy() end
	folder = nil
	lookAt = nil
	if bay then
		settleHatches()
		bay.Parent = nil
	end

	if saved then
		local camera = Workspace.CurrentCamera
		camera.CameraType = if saved.Type == Enum.CameraType.Scriptable then Enum.CameraType.Custom else saved.Type
		camera.FieldOfView = saved.Fov
		saved = nil
	end
end

return Stage
