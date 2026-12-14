--!nonstrict
-- The Shark Launcher's card (Cards.Shark): the launcher in a ViewportFrame firing on a loop, posed by its own curves
-- (sharkAction.PoseAt: the ram's punch, the next shark coming up out of the water, the jaw and tail alive), each shark
-- flown on the game's own flight (SharkCore.Run, At, Flown, SizeAt: up out of the muzzle, slowing and growing, one arc
-- down) out the way the launcher points and ramming through the card's right side, every GIANT_EVERY-th the giant,
-- black, with the cylinder's windows lit one a shot toward it. The lens stays on the gun. The copies are never in the
-- Workspace, so no weld moves them: every part is placed from its rest. The card hears each beat (the shot, the hit,
-- the rise, the wake) with where it is on the frame, for what it draws over the stage (Cards' splash, flash and shake).
-- sharkAction is required by the PlayerScripts path: it reaches a controller (GraphicsQualityController), and a second
-- copy by the StarterPlayer path registers it twice and stops the client.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local gunAction = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.gunAction)
local sharkAction = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.sharkAction)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local SharkCore = require(ReplicatedStorage.GlobalShared.Core.SharkCore)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local create = vide.create
local cleanup = vide.cleanup
local effect = vide.effect

local Shark = {}

-- Every how many shots the giant comes, as the card's words say it.
Shark.GIANT_EVERY = SharkCore.Tune.GIANT_EVERY

local GUN_NAME = "Shark Launcher"
local SWIM_MODEL = "SwimShark"
local GIANT_MODEL = "SwimSharkBlack"
local SharkTune = SharkCore.Tune
-- The launcher's shark and the pieces riding it, posed every frame.
local SHARK_PIECES = table.freeze({ "Shark", "SharkJaw", "SharkTail" })
-- A window's breath is written only when it has moved this much (sharkAction's CELL_STEP).
local CELL_STEP = 0.06

-- The scene, in studs: the launcher's Frame (its box, the jaws to -X) stands at LAUNCHER, its nose turned YAW_DEG toward
-- the lens and PITCH_DEG up; its run would dive in on the floor (Y 0) REACH studs out the way it points, past the card's
-- side. The lens looks from -Z (so the jaws point right on the card) at LOOK_AT from EYE, FOV degrees tall.
local Scene = table.freeze({
	LAUNCHER = Vector3.new(0, 3.2, 0),
	YAW_DEG = 18,
	PITCH_DEG = 4,
	-- The run along the way the launcher points: long, so the part of it on the card only bends a little down, as the
	-- gun's own do (a short one rose and fell inside a few studs and swung its nose over in a snap).
	REACH = 15,
	EYE = Vector3.new(0.2, 3.5, -16.5),
	LOOK_AT = Vector3.new(-0.9, 3.0, 0),
	FOV = 21,
	-- It rams through the card's right side: the hit is told where its nose crosses this far in from that edge (px).
	EDGE = 60,
	-- How far it has grown at its run's end, as a share of SharkCore's GROW_STUDS: the card's flight is a few studs
	-- long, and a shark that never grew would read as no flight at all.
	GROW_SHARE = 0.7,
	-- The giant grown no bigger than this on the card (it is drawn nearer the lens than the launcher): at its full
	-- growth it hid the card's price and worth.
	GIANT_MOST = 1.95,
	-- Under the hand the launcher turns this much more toward the viewer.
	HOVER_YAW_DEG = 14,
	-- At rest it sways a little on its own clock.
	SWAY_DEG = 4,
	SWAY_PERIOD = 4.2,
	BOB = 0.12,
	BOB_PERIOD = 2.6,
})

-- Seconds. A shot every CYCLE, FIRST_SHOT after the card comes on show; the launcher's own beats at full speed (a punch
-- is a punch), a shark's flight on a clock of its own (FLIGHT_RATE). The launcher kicks back KICK studs and
-- KICK_PITCH_DEG up on a shot, settling as a spring.
local Timing = table.freeze({
	CYCLE = 4.6,
	FIRST_SHOT = 0.9,
	-- The flight's clock against real time, one steady rate the whole way: its only change of speed is the gun's own
	-- push running out (SharkCore's END_SPEED). A ramp (quick out, slow over the top, quick through the card's side) read
	-- as "slow and then fast" (the user, 2026-12-08).
	FLIGHT_RATE = 0.22,
	-- Its turn and size eased off the launcher's own shark over its first BLEND_STUDS (sharkFx's BLEND; never its place:
	-- flyShark); its nose never turns faster than TURN_RATE (radians a second of the flight's clock: sharkFx's).
	BLEND_STUDS = 7,
	TURN_RATE = math.rad(240),
	KICK = 0.55,
	KICK_PITCH_DEG = 7,
	KICK_GIANT = 1.6,
	-- The lens jolts on a shot and harder as a shark hits the card's side (studs), dying away over JOLT_SECONDS; the
	-- giant's twice.
	JOLT_SHOT = 0.05,
	JOLT_HIT = 0.14,
	JOLT_SECONDS = 0.4,
	-- In flight, on the flight's clock, as sharkFx draws it: jaws open JAW_OPEN, slammed shut over the last JAW_CLOSE
	-- before its run's dive; tail beating TAIL_WAG at TAIL_RATE radians a second, faster and wider as it grows; rolling ROLL
	-- at ROLL_RATE.
	JAW_OPEN = math.rad(34),
	JAW_CLOSE = 0.07,
	TAIL_WAG = math.rad(22),
	TAIL_RATE = 24,
	BUILD_BEAT = 0.6,
	BUILD_WAG = 0.8,
	ROLL = math.rad(8),
	ROLL_RATE = 7,
	-- Water shed along its flank every WAKE_EVERY real seconds while it flies (the gun's water ribbon off it).
	WAKE_EVERY = 0.035,
})

-- What the card gives the stage, and the beats it hears back: "Shot" (the ram's punch: at the muzzle), "Hit" (the shark
-- ramming through the card's right side: at its nose there), "Rise" (the next shark up in the channel), "Wake" (water
-- shed along it as it flies, every WAKE_EVERY s); `at` in px on the frame.
export type TBeat = "Shot" | "Hit" | "Rise" | "Wake"
export type TSpec = {
	-- Whether it moves (the card is on screen), how far it has come in (0 to 1), and the hand's light on the card (it
	-- turns the launcher toward the viewer).
	IsActive: () -> boolean,
	Shown: () -> number,
	Light: () -> number,
	Size: Vector2,
	Ambient: Color3?,
	LightColor: Color3?,
	OnBeat: ((beat: TBeat, isGiant: boolean, at: Vector2) -> ())?,
	-- Heard every frame the stage moves, after it is posed: the card's own clock for what it draws over it.
	OnStep: (() -> ())?,
}

-- A part's own size and its stand-in mesh's scale (an offline story swaps MeshParts for Parts with a SpecialMesh,
-- which is drawn at its file's size times Scale), so a copy is grown from them.
type TSized = { Part: BasePart, Size: Vector3, Mesh: SpecialMesh?, Scale: Vector3? }

-- One of the launcher's moving pieces: its body (and its black twin), its rest in the launcher's Frame space, its Pivot,
-- and its travel.
type TPiece = {
	Body: BasePart,
	Twin: BasePart?,
	Rest: CFrame,
	Pivot: CFrame,
	Unpivot: CFrame,
	Slide: Vector3,
	Turn: number,
}

local function sized(part: BasePart): TSized
	local mesh = part:FindFirstChildOfClass("SpecialMesh")
	return { Part = part, Size = part.Size, Mesh = mesh, Scale = if mesh then mesh.Scale else nil }
end

local function grow(entry: TSized, k: number)
	entry.Part.Size = entry.Size * k
	if entry.Mesh then entry.Mesh.Scale = (entry.Scale :: Vector3) * k end
end

-- Every part of `model` anchored and inert, its joints gone.
local function inert(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
		elseif part:IsA("JointInstance") or part:IsA("WeldConstraint") then
			part:Destroy()
		end
	end
end

-- The body of the piece Model `name` (its PrimaryPart, else its first part).
local function bodyOf(model: Model, name: string): BasePart?
	local piece = model:FindFirstChild(name)
	if not piece then return nil end
	if piece:IsA("BasePart") then return piece end
	if piece:IsA("Model") and piece.PrimaryPart then return piece.PrimaryPart end
	return piece:FindFirstChildWhichIsA("BasePart", true)
end

-- The launcher copied into the stage: its pieces measured against its Frame, its fixed parts' rests, its windows.
local function launcherOf(world: WorldModel)
	local data = LoadoutCore.ByName[GUN_NAME]
	local source = if data then GunsCore.GetModel(data) else nil
	if not source then return nil end
	local model = source:Clone()
	inert(model)
	local frame = model:FindFirstChild("Frame")
	local origin = if frame and frame:IsA("BasePart") then frame.CFrame else model:GetPivot()
	if frame and frame:IsA("BasePart") then frame.Transparency = 1 end
	local unorigin = origin:Inverse()

	local pieces: { [string]: TPiece } = {}
	local moving: { [BasePart]: true } = {}
	for _, name in { "Ram", "Shark", "SharkJaw", "SharkTail" } do
		local body = bodyOf(model, name)
		if not body then continue end
		local twin = bodyOf(model, `{name}Black`)
		local pivot, slide, turn = gunAction.Travel(body)
		pieces[name] = {
			Body = body,
			Twin = twin,
			Rest = unorigin * body.CFrame,
			Pivot = pivot,
			Unpivot = pivot:Inverse(),
			Slide = slide,
			Turn = turn,
		}
		moving[body] = true
		if twin then
			moving[twin] = true
			twin.Transparency = 1
		end
	end
	local fixed = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and not moving[part] then fixed[part] = unorigin * part.CFrame end
	end
	local cells = {}
	for index = 1, SharkTune.GIANT_EVERY - 1 do
		local cell = model:FindFirstChild(`Charge{index}`, true)
		if cell and cell:IsA("BasePart") then cells[index] = cell end
	end
	local muzzle = model:FindFirstChild("Muzzle", true)
	model.Parent = world
	return {
		Data = data,
		Pieces = pieces,
		Fixed = fixed,
		Cells = cells,
		Muzzle = if muzzle and muzzle:IsA("Attachment")
			then unorigin * muzzle.WorldCFrame
			else CFrame.new(-2.9, 0.4, 0),
	}
end

-- A flying shark: a copy of the launched model (its Frame the box, nose to -X), each part's rest in that box's space,
-- its jaw and tail on their Pivots, hidden until it flies.
local function swimmerOf(world: WorldModel, isGiant: boolean)
	local models = ReplicatedStorage:FindFirstChild("Models")
	local guns = if models then models:FindFirstChild("Guns") else nil
	local mythic = if guns then guns:FindFirstChild("Mythic") else nil
	local source = if mythic then mythic:FindFirstChild(if isGiant then GIANT_MODEL else SWIM_MODEL) else nil
	if not source then source = if mythic then mythic:FindFirstChild(SWIM_MODEL) else nil end
	if not source then return nil end
	local model = source:Clone()
	inert(model)
	local frame = model:FindFirstChild("Frame")
	local origin = if frame and frame:IsA("BasePart") then frame.CFrame else model:GetPivot()
	local unorigin = origin:Inverse()
	local parts = {}
	local nose = 0
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		if part.Name == "Frame" then
			part.Transparency = 1
			continue
		end
		local kind = 0
		local at: Instance? = part
		while at and at ~= model do
			if string.find(at.Name, "Jaw") then kind = 1 end
			if string.find(at.Name, "Tail") then kind = 2 end
			at = at.Parent
		end
		local rest = unorigin * part.CFrame
		local half = part.Size / 2
		nose = math.max(nose, -(rest.Position.X - half.X))
		local pivot = part:FindFirstChild("Pivot")
		table.insert(parts, {
			Sized = sized(part),
			Rest = rest,
			Kind = kind,
			Hinge = if pivot and pivot:IsA("Attachment") then (rest * pivot.CFrame).Position else rest.Position,
		})
	end
	model.Parent = world
	return { Parts = parts, Nose = nose, Drawn = 1, IsShown = true }
end

local function setShown(swimmer, isShown: boolean)
	if swimmer.IsShown == isShown then return end
	swimmer.IsShown = isShown
	for _, part in swimmer.Parts do
		part.Sized.Part.Transparency = if isShown then 0 else 1
	end
end

-- The swimmer at `frame` (its box's middle, nose to -X), grown `size`, jaw open `jaw` and tail swung `tail` (radians).
-- Its parts are grown only when its size moves on by a step.
local function poseSwimmer(swimmer, frame: CFrame, size: number, jaw: number, tail: number)
	local stepped = math.max(math.round(size / 0.05) * 0.05, 0.05)
	local resize = stepped ~= swimmer.Drawn
	if resize then swimmer.Drawn = stepped end
	for _, part in swimmer.Parts do
		local rest = part.Rest
		local placed = CFrame.new(rest.Position * size) * rest.Rotation
		if part.Kind ~= 0 then
			local hinge = part.Hinge * size
			local turn = if part.Kind == 1 then CFrame.Angles(0, 0, jaw) else CFrame.Angles(0, tail, 0)
			placed = CFrame.new(hinge) * turn * CFrame.new(-hinge) * placed
		end
		part.Sized.Part.CFrame = frame * placed
		if resize then grow(part.Sized, stepped) end
	end
end

-- Where `point` is drawn on a frame `size` px through `camera` (a ViewportFrame's camera has no ViewportSize of the
-- frame's own: worked out from its field of view), and whether it is in front of the lens.
local function project(camera: Camera, size: Vector2, point: Vector3): (Vector2, boolean)
	local local_ = camera.CFrame:PointToObjectSpace(point)
	local depth = -local_.Z
	if depth <= 1e-3 then return Vector2.zero, false end
	local tall = math.tan(math.rad(camera.FieldOfView) / 2)
	local aspect = size.X / size.Y
	local x = local_.X / (depth * tall * aspect)
	local y = local_.Y / (depth * tall)
	return Vector2.new((0.5 + x / 2) * size.X, (0.5 - y / 2) * size.Y), true
end

-- The launcher's recoil `age` seconds after a shot: 0 to 1 at once, then back past its seat and settling. Long after
-- (and before the first shot, an infinite age) it is 0: exp(-inf) * cos(inf) is NaN.
local function kickAt(age: number): number
	if age < 0 or age > 2 then return 0 end
	if age < 0.04 then return age / 0.04 end
	local t = age - 0.04
	return math.exp(-t * 7) * math.cos(t * 13)
end

-- The stage, sized and placed by `props`.
function Shark.Build(spec: TSpec, props: { [any]: any }): ViewportFrame
	local world = create("WorldModel")({})
	local camera = Instance.new("Camera")
	camera.FieldOfView = Scene.FOV
	camera.CFrame = CFrame.lookAt(Scene.EYE, Scene.LOOK_AT)
	local launcher = launcherOf(world)
	local swimmers = { [false] = swimmerOf(world, false), [true] = swimmerOf(world, true) }
	for _, swimmer in swimmers do
		setShown(swimmer, false)
	end

	-- The shots: when the last one went (stage seconds), its number (the giant every GIANT_EVERY-th), its run and the
	-- beats already told.
	local shot = {
		At = -math.huge,
		Count = 0,
		Run = nil,
		HasHit = false,
		HitAt = -math.huge,
		Rose = true,
		StartFrame = nil :: CFrame?,
		-- The flight's own clock (seconds of SharkCore's time since the press) and its nose's heading, eased.
		RunAt = 0,
		Heading = -Vector3.xAxis,
		WokeAt = -math.huge,
	}
	local gun = if launcher then launcher.Data else nil
	local function tell(beat: TBeat, isGiant: boolean, point: Vector3)
		local hear = spec.OnBeat
		if not hear then return end
		local at, isFront = project(camera, spec.Size, point)
		if isFront then hear(beat, isGiant, at) end
	end

	-- Where the launcher's Frame stands now: its place, its turn toward the lens, a sway and bob, and its kick.
	local function frameAt(now: number, age: number, isGiant: boolean): CFrame
		local kick = kickAt(age) * (if isGiant then Timing.KICK_GIANT else 1)
		local yaw = Scene.YAW_DEG
			+ Scene.HOVER_YAW_DEG * spec.Light()
			+ Scene.SWAY_DEG * math.sin(2 * math.pi * now / Scene.SWAY_PERIOD)
		local pitch = Scene.PITCH_DEG + Timing.KICK_PITCH_DEG * math.max(kick, 0)
		local bob = Scene.BOB * math.sin(2 * math.pi * now / Scene.BOB_PERIOD)
		-- The jaws are -X: a turn about Y by -yaw brings them toward the lens (-Z), one about Z by -pitch lifts them.
		return CFrame.new(Scene.LAUNCHER + Vector3.new(0, bob, 0))
			* CFrame.Angles(0, -math.rad(yaw), 0)
			* CFrame.Angles(0, 0, -math.rad(pitch))
			* CFrame.new(Timing.KICK * kick, 0, 0)
	end

	local function poseLauncher(now: number)
		if not launcher then return end
		local age = now - shot.At
		local isGiantShot = SharkCore.IsGiant(shot.Count, gun)
		local base = frameAt(now, age, isGiantShot)
		for part, rest in launcher.Fixed do
			part.CFrame = base * rest
		end
		local pieces = launcher.Pieces
		local ram, body = pieces.Ram, pieces.Shark
		if not (ram and body) then return end
		local ramShare, delta, jaw, wag = sharkAction.PoseAt(age, now, ram.Slide.Magnitude, body.Slide)
		ram.Body.CFrame = base * ram.Rest * ram.Pivot * CFrame.new(ram.Slide * ramShare) * ram.Unpivot

		-- Riding out of a shot the shark is the shot's own (the giant's black), coming up after it the next one's.
		local _, isDueAfter = SharkCore.Charge(shot.Count, gun)
		local isBlack = if age < SharkTune.RELEASE then isGiantShot else isDueAfter
		local isGone = delta == nil
		local shift = CFrame.identity
		if delta then
			local placed = base * body.Rest * body.Pivot * delta * body.Unpivot
			shift = placed * (base * body.Rest):Inverse()
		end
		for _, name in SHARK_PIECES do
			local piece = pieces[name]
			if not piece then continue end
			local move = if name == "Shark"
				then CFrame.identity
				else gunAction.Moved(Vector3.zero, piece.Turn, if name == "SharkJaw" then jaw else wag)
			local at = shift * base * piece.Rest * piece.Pivot * move * piece.Unpivot
			local hasTwin = piece.Twin ~= nil
			local blueFade = if isGone or (isBlack and hasTwin) then 1 else 0
			piece.Body.CFrame = at
			if piece.Body.Transparency ~= blueFade then piece.Body.Transparency = blueFade end
			if piece.Twin then
				piece.Twin.CFrame = at
				local fade = if isGone or not isBlack then 1 else 0
				if piece.Twin.Transparency ~= fade then piece.Twin.Transparency = fade end
			end
		end

		-- The windows: lit to the charge, all breathing with the giant due (a breath's step under CELL_STEP unwritten).
		local charged = SharkCore.Charge(shot.Count, gun)
		local breath = 0.08 + 0.42 * (0.5 + 0.5 * math.sin(2 * math.pi * 3 * now))
		for index, cell in launcher.Cells do
			local fade = if isDueAfter then breath elseif index <= charged then 0 else 1
			local was = cell.Transparency
			if fade == was or (fade ~= 0 and fade ~= 1 and math.abs(fade - was) < CELL_STEP) then continue end
			cell.Transparency = fade
		end

		if not shot.Rose and age >= SharkTune.RELOAD - sharkAction.Tune.RISE_SECONDS then
			shot.Rose = true
			tell("Rise", isDueAfter, (base * body.Rest).Position)
		end
		if age < SharkTune.RELEASE then shot.StartFrame = base * body.Rest end
	end

	local function fire(now: number)
		shot.Count += 1
		shot.At = now
		shot.HasHit = false
		shot.Rose = false
		local body = if launcher then launcher.Pieces.Shark else nil
		if not launcher or not gun or not body then return end
		local base = frameAt(now, 0, false)
		local muzzle = (base * launcher.Muzzle).Position
		-- Out the way the launcher points (its jaws are -X), level.
		local way = -base.XVector
		local flat = Vector3.new(way.X, 0, way.Z)
		flat = if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.xAxis
		-- The run's head stands MUZZLE_AHEAD behind where it leaves, as a holder's does.
		local origin = muzzle - flat * SharkTune.MUZZLE_AHEAD
		shot.Run = SharkCore.Run(gun, origin, origin + flat * Scene.REACH, shot.Count, nil)
		shot.StartFrame = base * body.Rest
		shot.RunAt = 0
		shot.Heading = -shot.StartFrame.XVector
		tell("Shot", SharkCore.IsGiant(shot.Count, gun), muzzle)
	end

	local function flyShark(now: number, dt: number)
		local run = shot.Run
		local age = now - shot.At
		local isGiant = run ~= nil and run.IsGiant
		local swimmer = swimmers[isGiant]
		local other = swimmers[not isGiant]
		if other then setShown(other, false) end
		if not run or not swimmer or not gun or age < SharkTune.RELEASE then
			if swimmer then setShown(swimmer, false) end
			return
		end
		-- The flight's clock: at full speed to the release (the ram's punch), then at its one steady rate.
		local before = shot.RunAt
		if before < SharkTune.RELEASE then
			shot.RunAt = math.min(age, SharkTune.RELEASE)
		else
			shot.RunAt = before + dt * Timing.FLIGHT_RATE
		end
		local t = shot.RunAt
		local runDt = t - before
		if t > run.EndAt then
			setShown(swimmer, false)
			return
		end
		local flown = SharkCore.Flown(run, t, gun)
		local growth = flown / math.max(run.Length, 1e-3)
		local size = SharkCore.SizeAt(isGiant, growth * SharkTune.GROW_STUDS * Scene.GROW_SHARE)
		if isGiant then size = math.min(size, Scene.GIANT_MOST) end
		local noseAt, wanted = SharkCore.At(run, flown)
		-- Its nose follows the curve's heading, never turned faster than the gun's own (sharkFx's TURN_RATE).
		local heading = shot.Heading
		local turn = math.acos(math.clamp(heading:Dot(wanted), -1, 1))
		local allowed = Timing.TURN_RATE * runDt
		heading = if turn > allowed and turn > 1e-4 then heading:Lerp(wanted, allowed / turn) else wanted
		heading = if heading.Magnitude > 1e-3 then heading.Unit else run.Way
		shot.Heading = heading
		if t > run.BiteAt then
			-- Under the ground: on along the way it went in at its last speed.
			local speed = SharkCore.Speed(gun, isGiant) * SharkTune.END_SPEED
			noseAt += heading * speed * (t - run.BiteAt)
		end
		-- It rams through the card's right side: told once, where its nose meets it.
		if not shot.HasHit then
			local at, isFront = project(camera, spec.Size, noseAt)
			local edge = spec.Size.X - Scene.EDGE
			if isFront and at.X >= edge or t > run.BiteAt then
				shot.HasHit = true
				shot.HitAt = now
				local hear = spec.OnBeat
				if hear then hear("Hit", isGiant, Vector2.new(math.min(at.X, edge), at.Y)) end
			end
		end
		-- Its back up, rolling a little about its length.
		local up = Vector3.yAxis - heading * heading.Y
		up = if up.Magnitude > 1e-3 then up.Unit else Vector3.yAxis
		local roll = math.sin(t * Timing.ROLL_RATE) * Timing.ROLL
		up = (up * math.cos(roll) + heading:Cross(up) * math.sin(roll)).Unit
		local blend = math.clamp(flown / Timing.BLEND_STUDS, 0, 1)
		blend = blend * blend * (3 - 2 * blend)
		local drawn = 1 + (size - 1) * blend
		-- Only its turn and size are eased off the launcher's shark: its body travels with its nose from the first frame.
		-- Its place eased too (sharkFx's way, over 0.06 s in a match) started it slow and sped it up, which the card's
		-- slowed clock made a "slow and then fast" (the user, 2026-12-08).
		local center = noseAt - heading * (swimmer.Nose * drawn)
		local onCurve = CFrame.fromMatrix(center, -heading, up)
		local from = shot.StartFrame or onCurve
		local frame = CFrame.new(center) * from.Rotation:Lerp(onCurve.Rotation, blend)
		local build = math.clamp(growth, 0, 1)
		local tail = math.sin(t * Timing.TAIL_RATE * (1 + Timing.BUILD_BEAT * build))
			* Timing.TAIL_WAG
			* (1 + Timing.BUILD_WAG * build)
		local jaw = Timing.JAW_OPEN * math.clamp((run.BiteAt - t) / Timing.JAW_CLOSE, 0, 1)
		setShown(swimmer, true)
		poseSwimmer(swimmer, frame, drawn, jaw, tail)
		-- Water shed along its flank, from behind its jaws to its tail, over its back and belly, until it hits: each beat
		-- somewhere new on it (a fixed hash of the moment, no random state).
		local isShedding = not shot.HasHit and flown > Timing.BLEND_STUDS * 0.5
		if isShedding and now - shot.WokeAt >= Timing.WAKE_EVERY then
			shot.WokeAt = now
			local along = (math.sin(now * 91.7) * 43758.5453) % 1
			local high = (math.sin(now * 57.3) * 24634.6345) % 1
			local length = swimmer.Nose * drawn
			tell("Wake", isGiant, frame * Vector3.new(length * (-0.4 + 1.3 * along), length * 0.22 * (high - 0.4), 0))
		end
	end

	-- The stage's own clock, run on only while it is active: off show the loop waits where it was.
	local clock = 0
	local nextShot = Timing.FIRST_SHOT
	local stepped = 0
	local function step(now: number)
		local dt = math.clamp(now - stepped, 0, 0.1)
		stepped = now
		if now >= nextShot then
			nextShot += Timing.CYCLE
			fire(now)
		end
		poseLauncher(now)
		flyShark(now, dt)

		-- The lens jolts on the shot and the hit, as a blow's shake does: a decaying shiver, never a drift.
		local isGiant = SharkCore.IsGiant(shot.Count, gun)
		local scale = if isGiant then 2 else 1
		local shotJolt = Timing.JOLT_SHOT * math.max(1 - (now - shot.At) / Timing.JOLT_SECONDS, 0)
		local hitJolt = Timing.JOLT_HIT * math.max(1 - (now - shot.HitAt) / Timing.JOLT_SECONDS, 0)
		local jolt = (shotJolt + hitJolt) * scale
		local shiver = Vector3.new(math.sin(now * 97), math.sin(now * 83 + 1.3), 0) * jolt
		-- The lens stays on the gun (a lens chasing the shark was a second thing moving, and read as lag).
		camera.CFrame = CFrame.lookAt(Scene.EYE + shiver, Scene.LOOK_AT + shiver)
		if spec.OnStep then spec.OnStep() end
	end
	step(0)

	local viewport = create("ViewportFrame")({
		Name = "SharkStage",
		BackgroundTransparency = 1,
		CurrentCamera = camera,
		Ambient = spec.Ambient or Color3.fromRGB(200, 200, 200),
		LightColor = spec.LightColor or Color3.fromRGB(196, 188, 172),
		LightDirection = Vector3.new(0.35, -0.75, 0.55),
		ImageTransparency = function()
			return 1 - spec.Shown()
		end,
		camera,
		world,
		props,
	}) :: ViewportFrame

	local connection: RBXScriptConnection? = nil
	effect(function()
		if spec.IsActive() then
			if connection then return end
			local last = UiClock.Now()
			connection = RunService.Heartbeat:Connect(frameLabel("ShopController.Stage.Shark", function()
				local now = UiClock.Now()
				-- A hitch is not played through: a shot is never skipped over.
				clock += math.min(now - last, 0.1)
				last = now
				step(clock)
			end))
		elseif connection then
			connection:Disconnect()
			connection = nil
		end
	end)
	cleanup(function()
		if connection then connection:Disconnect() end
	end)

	return viewport
end

return Shark
