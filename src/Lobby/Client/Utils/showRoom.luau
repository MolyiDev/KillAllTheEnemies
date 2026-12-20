-- The lobby's show rooms: rooms in the plaza's look that only this client has (ReplicatedStorage.Models.<name>, made by
-- tools/lobby/dressing_room.py), cloned far from the plaza, where a screen's camera goes while it is up: the classes
-- screen's dressing room (dressingRoom) and the weapons screen's armoury (armoury). What stands in a room is theirs;
-- this owns the camera, the cut to and from a room, and each room's lights.
--
-- One room is up at a time. The camera is taken behind a cut (a fade to black) and dollies in while the room's lights
-- come up one after another (the floor's runs from the front, the accent's pieces, the shaft); asked for another room
-- meanwhile, the cut goes to black, gives the first back and takes the second. The accent's pieces and beams are lit in
-- the shown thing's rarity (SetAccent), flashing toward white on a landing or a change, and the camera dips on one
-- (Kick). The camera is written after CameraController (which only lays offsets on what it finds) every frame it is
-- taken, as the results' recovery bay's is, and given back behind the cut out.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local fxPaint = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxPaint)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer
local Progress = Motion.Progress

local Tune = table.freeze({
	-- Far from both lobby maps, where nothing else stands; each room its own spot, as the one leaving and the one
	-- coming are both in the world for a moment.
	PLACES = table.freeze({
		DressingRoom = CFrame.new(0, 250, 4000),
		Armoury = CFrame.new(400, 250, 4000),
	}),
	PLACE = CFrame.new(-400, 250, 4000),
	-- The cut to and from a room: to black this fast, back out this slowly (seconds).
	CUT_IN = 0.13,
	CUT_OUT = 0.4,
	-- The room comes up: the floor's runs one after another from the front, then the accent's pieces (by name; any
	-- other Accent* at AccentRing's moment), then the shaft.
	RUN_AT = 0.06,
	RUN_STEP = 0.07,
	RUN_IN = 0.14,
	ACCENT_AT = table.freeze({
		AccentPool = 0.32,
		AccentBase = 0.4,
		AccentCorner = 0.44,
		AccentTier = 0.48,
		AccentLens = 0.52,
		AccentColumn = 0.56,
		AccentHaze = 0.6,
		AccentRing = 0.58,
	}),
	ACCENT_IN = 0.22,
	SHAFT_AT = 0.62,
	SHAFT_IN = 0.45,
	-- The camera's dip dies this fast and swings this fast (Kick).
	KICK_DECAY = 7,
	KICK_RATE = 22,
	-- A flash dies over FLASH; a new accent eases in over ACCENT_EASE.
	FLASH = 0.45,
	ACCENT_EASE = 0.35,
	-- The motes rising off the stand while the room is up (a second).
	MOTES_RATE = 7,
	-- What everything settles within: past it, a room writes nothing but the camera and what stands in it.
	SETTLE = 1.2,
})

-- The kit's own colour, which the accent moves its ramps off (fxPaint).
local KIT_COLOR = Color3.fromRGB(163, 92, 255)
local WHITE = Color3.new(1, 1, 1)

type TGlow = { Part: BasePart, Transparency: number, At: number }
type TBeamGlow = { Beam: Beam, At: number }

export type TRoom = {
	Name: string,
	Model: Model,
	-- Where the room stands: its Origin, the stand's middle on the floor, the camera up its +Z.
	Origin: CFrame,
	-- What a user stands in the room goes here.
	Stand: Folder,
	Runs: { TGlow },
	Accents: { TGlow },
	AccentBeams: { TBeamGlow },
	Shaft: { Beam },
	Light: SpotLight?,
	LightBrightness: number,
	-- The kit's emitters by template and name, each one's own ramp, and the templates painted in a colour of their own
	-- rather than the accent (Burst's).
	Emitters: { [string]: { [string]: ParticleEmitter } },
	Motes: { ParticleEmitter },
	Ramps: { [ParticleEmitter]: ColorSequence },
	KitOf: { [ParticleEmitter]: string },
	OwnPaint: { [string]: Color3 },
	AccentFrom: Color3,
	AccentTo: Color3,
	AccentAt: number,
}

-- A screen's stay in a room: where the camera rests (Rest) and what it looks at as it dollies in (Look); its lens and
-- the dolly's start; what the screen does as the camera goes in (OnTaken), every frame it is in (OnStep, before the
-- camera is written) and as it comes back out (OnGiven).
export type TVisit = {
	Room: TRoom,
	Rest: () -> CFrame,
	Look: () -> Vector3,
	Fov: number,
	FovFrom: number,
	Dolly: number,
	DollyFrom: Vector3,
	OnTaken: (() -> ())?,
	OnStep: ((now: number) -> ())?,
	OnGiven: (() -> ())?,
}

local showRoom = {}

showRoom.Tune = Tune

local rooms: { [string]: TRoom } = {}
local cut: Frame? = nil
local cutGui: ScreenGui? = nil

-- The visit the screens want and the one the camera is in, how black the cut is (0 to 1) and when the frame was last
-- stepped.
local wanted: TVisit? = nil
local taken: TVisit? = nil
local black = 0
local steppedAt = 0
local isStepping = false
local takenAt = 0
local quietAt = 0
local saved: { Type: Enum.CameraType, Fov: number }? = nil

local flash = 0
local flashAt = -math.huge
local kick = 0
local kickAt = -math.huge

local RENDER_STEP = "ShowRoom"

local function template(name: string): Model?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local found = if models then models:FindFirstChild(name) else nil
	return if found and found:IsA("Model") then found else nil
end

-- Whether this place has room `name`.
function showRoom.IsAvailable(name: string): boolean
	return template(name) ~= nil
end

-- Every glow under `root` named by `named`, kept with its own transparency, in its lighting order.
local function gather(root: Instance, named: (name: string) -> number?): { TGlow }
	local list = {}
	for _, part in root:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local at = named(part.Name)
		if at then table.insert(list, { Part = part, Transparency = part.Transparency, At = at }) end
	end
	return list
end

local function accentAt(name: string): number?
	if string.sub(name, 1, 6) ~= "Accent" then return nil end
	return Tune.ACCENT_AT[name] or Tune.ACCENT_AT[string.match(name, "^Accent%u%l+") or ""] or Tune.ACCENT_AT.AccentRing
end

local function paintKits(room: TRoom)
	local paint = fxPaint.Of(KIT_COLOR, room.AccentTo)
	local own: { [string]: any } = {}
	for kit, color in room.OwnPaint do
		own[kit] = fxPaint.Of(KIT_COLOR, color)
	end
	for emitter, ramp in room.Ramps do
		emitter.Color = fxPaint.Sequence(ramp, own[room.KitOf[emitter]] or paint)
	end
end

-- Room `name`, built the first time it is asked for, or nil when this place has none. It is lit in `accent` (its
-- user's last asked for, if any) until SetAccent says otherwise. `carriers` names the part under
-- the room's Rig each of the kit's templates rides (Feet, the stand's top, by default); the motes always rise off Feet.
function showRoom.Room(name: string, carriers: { [string]: string }?, accent: Color3?): TRoom?
	local built = rooms[name]
	if built then return built end
	local source = template(name)
	if not source then return nil end
	local made = source:Clone()
	-- Placed by its Origin: Rojo's copy of the model keeps no PrimaryPart, and its pivot is then its box's middle.
	local originPart = made:FindFirstChild("Origin")
	if originPart and originPart:IsA("BasePart") then made.PrimaryPart = originPart end
	local origin = Tune.PLACES[name] or Tune.PLACE
	made:PivotTo(origin)

	local folder = Instance.new("Folder")
	folder.Name = "Stand"
	folder.Parent = made
	local room: TRoom = {
		Name = name,
		Model = made,
		Origin = origin,
		Stand = folder,
		Runs = gather(made, function(partName: string): number?
			local index = tonumber(string.match(partName, "^Run(%d+)$"))
			return if index then Tune.RUN_AT + (index - 1) * Tune.RUN_STEP else nil
		end),
		Accents = gather(made, accentAt),
		AccentBeams = {},
		Shaft = {},
		Light = nil,
		LightBrightness = 0,
		Emitters = {},
		Motes = {},
		Ramps = {},
		KitOf = {},
		OwnPaint = {},
		AccentFrom = accent or KIT_COLOR,
		AccentTo = accent or KIT_COLOR,
		AccentAt = -math.huge,
	}

	local rig = made:FindFirstChild("Rig")
	local lamp = if rig then rig:FindFirstChild("Light") else nil
	for _, item in made:GetDescendants() do
		if item:IsA("Beam") then
			local at = accentAt(item.Name)
			if at then
				table.insert(room.AccentBeams, { Beam = item, At = at })
			elseif lamp and item:IsDescendantOf(lamp) then
				table.insert(room.Shaft, item)
			end
		elseif item:IsA("SpotLight") and lamp and item:IsDescendantOf(lamp) then
			room.Light = item
			room.LightBrightness = item.Brightness
		end
	end

	-- The kit's templates ride their carriers; the motes rise off all of the stand's top.
	local fx = made:FindFirstChild("Fx")
	local feet = if rig then rig:FindFirstChild("Feet") else nil
	if fx and rig and feet then
		for _, kit in fx:GetChildren() do
			local list = {}
			for _, emitter in kit:GetChildren() do
				if not emitter:IsA("ParticleEmitter") then continue end
				list[emitter.Name] = emitter
				room.Ramps[emitter] = emitter.Color
				room.KitOf[emitter] = kit.Name
			end
			room.Emitters[kit.Name] = list
			if kit.Name == "Motes" then
				for _, emitter in list do
					emitter.Parent = feet
					emitter.Shape = Enum.ParticleEmitterShape.Disc
					emitter.Rate = Tune.MOTES_RATE
					table.insert(room.Motes, emitter)
				end
				kit:Destroy()
			else
				local carrierName = if carriers then carriers[kit.Name] else nil
				kit.Parent = (if carrierName then rig:FindFirstChild(carrierName) else nil) or feet
			end
		end
		fx:Destroy()
	end

	rooms[name] = room
	paintKits(room)
	return room
end

local function settleLater()
	quietAt = math.max(quietAt, UiClock.Now() + Tune.SETTLE)
end

-- Holds the room's lights awake for a change made outside this module.
function showRoom.Stir()
	settleLater()
end

-- The accent `room` is lit in: the shown thing's rarity. A change eases in with a flash.
function showRoom.SetAccent(room: TRoom, color: Color3)
	if color == room.AccentTo then return end
	local now = UiClock.Now()
	local into = Progress(now, room.AccentAt, Tune.ACCENT_EASE)
	room.AccentFrom = room.AccentFrom:Lerp(room.AccentTo, Motion.Out(into))
	room.AccentTo = color
	room.AccentAt = now
	paintKits(room)
	settleLater()
end

-- The kit's template `kit` thrown in `room`: `counts` particles by emitter name, in `color` when given (until the next
-- burst of it), in the accent otherwise.
function showRoom.Burst(room: TRoom, kit: string, counts: { [string]: number }, color: Color3?)
	local list = room.Emitters[kit]
	if not list then return end
	if color and room.OwnPaint[kit] ~= color then
		room.OwnPaint[kit] = color
		paintKits(room)
	end
	for emitterName, count in counts do
		local emitter = list[emitterName]
		-- Each template is an Attachment on its carrier.
		local holder = if emitter then emitter.Parent else nil
		if emitter and holder and holder:IsA("Attachment") then fxBudget.Emit(emitter, count, holder.WorldPosition) end
	end
end

-- The accent's pieces flash toward white by `amount` (0 to 1), dying over FLASH.
function showRoom.Flash(amount: number)
	local now = UiClock.Now()
	flash = math.max(flash * (1 - Progress(now, flashAt, Tune.FLASH)), amount)
	flashAt = now
	settleLater()
end

-- The camera dips `studs` and comes back on a spring.
function showRoom.Kick(studs: number)
	kick = studs
	kickAt = UiClock.Now()
	settleLater()
end

-- The UiClock time the camera last went into a room.
function showRoom.TakenAt(): number
	return takenAt
end

-- Whether the camera is in `room`.
function showRoom.IsTaken(room: TRoom): boolean
	return taken ~= nil and taken.Room == room
end

local function makeCut()
	if cutGui then return end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ShowRoomCut"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	-- Under the screens (5): their panels come in over the black.
	gui.DisplayOrder = 4
	gui.Enabled = false
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.new()
	frame.BorderSizePixel = 0
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	cutGui = gui
	cut = frame
end

local function take(visit: TVisit)
	local camera = Workspace.CurrentCamera
	local room = visit.Room
	saved = { Type = camera.CameraType, Fov = camera.FieldOfView }
	camera.CameraType = Enum.CameraType.Scriptable
	taken = visit
	takenAt = UiClock.Now()
	settleLater()
	room.AccentFrom = room.AccentTo
	flash = 0
	kick = 0
	room.Model.Parent = Workspace
	for _, glow in room.Runs do
		glow.Part.Transparency = 1
	end
	for _, glow in room.Accents do
		glow.Part.Transparency = 1
	end
	for _, glow in room.AccentBeams do
		glow.Beam.Brightness = 0
	end
	for _, beam in room.Shaft do
		beam.Brightness = 0
	end
	if room.Light then room.Light.Brightness = 0 end
	for _, emitter in room.Motes do
		emitter.Enabled = true
	end
	if visit.OnTaken then visit.OnTaken() end
end

local function giveBack()
	local visit = taken
	taken = nil
	if not visit then return end
	local room = visit.Room
	for _, emitter in room.Motes do
		emitter.Enabled = false
	end
	if not wanted or wanted.Room ~= room then room.Model.Parent = nil end
	local camera = Workspace.CurrentCamera
	if saved then
		camera.CameraType = if saved.Type == Enum.CameraType.Scriptable then Enum.CameraType.Custom else saved.Type
		camera.FieldOfView = saved.Fov
		saved = nil
	end
	if visit.OnGiven then visit.OnGiven() end
end

-- The room's pieces as far up as the time since the camera came in says, in the accent and its flash.
local function lightUp(room: TRoom, now: number)
	local since = now - takenAt
	for _, glow in room.Runs do
		local up = Progress(since, glow.At, Tune.RUN_IN)
		glow.Part.Transparency = 1 - up * (1 - glow.Transparency)
	end

	local into = Motion.Out(Progress(now, room.AccentAt, Tune.ACCENT_EASE))
	local flashed = flash * (1 - Motion.Out(Progress(now, flashAt, Tune.FLASH)))
	local color = room.AccentFrom:Lerp(room.AccentTo, into):Lerp(WHITE, flashed * 0.75)
	for _, glow in room.Accents do
		local up = Motion.Out(Progress(since, glow.At, Tune.ACCENT_IN))
		-- Lit, a piece flares white as it comes up.
		local ignite = (1 - up) * up * 4
		glow.Part.Transparency = 1 - up * (1 - glow.Transparency * (1 - flashed))
		glow.Part.Color = color:Lerp(WHITE, math.min(ignite * 0.6, 1))
	end
	local beamColor = ColorSequence.new(color)
	for _, glow in room.AccentBeams do
		local up = Motion.Out(Progress(since, glow.At, Tune.ACCENT_IN))
		glow.Beam.Brightness = up * (1 + flashed)
		glow.Beam.Color = beamColor
	end

	local shaft = Motion.Out(Progress(since, Tune.SHAFT_AT, Tune.SHAFT_IN))
	for _, beam in room.Shaft do
		beam.Brightness = shaft
	end
	if room.Light then room.Light.Brightness = room.LightBrightness * shaft end
end

-- Whether the camera is in the room the screens want, or out with none wanted.
local function isWhereWanted(): boolean
	if wanted and taken then return wanted.Room == taken.Room end
	return wanted == taken
end

local function step()
	local now = UiClock.Now()
	local dt = math.clamp(now - steppedAt, 0, UiClock.MAX_STEP)
	steppedAt = now

	-- To black whenever the camera is not where the screens want it, and across once it is black; back out after.
	if not isWhereWanted() then
		black = math.min(black + dt / Tune.CUT_IN, 1)
		if black >= 1 then
			giveBack()
			if wanted then take(wanted) end
		end
	else
		black = math.max(black - dt / Tune.CUT_OUT, 0)
	end
	if cut then cut.BackgroundTransparency = 1 - Motion.Out(black) end
	if cutGui then cutGui.Enabled = black > 0 end

	local visit = taken
	if not visit then
		-- Done once the camera is back and the cut has cleared, not while it is still going to black.
		if not wanted and black <= 0 then
			isStepping = false
			RunService:UnbindFromRenderStep(RENDER_STEP)
		end
		return
	end

	if visit.OnStep then visit.OnStep(now) end
	if now < quietAt then lightUp(visit.Room, now) end

	local camera = Workspace.CurrentCamera
	local resting = visit.Rest()
	local target = visit.Look()
	local dolly = Motion.Out(Progress(now, takenAt, visit.Dolly))
	local from = resting * CFrame.new(visit.DollyFrom)
	local looking = CFrame.lookAt(from.Position, target)
	local eye = looking:Lerp(resting, dolly)
	-- Before the first kick `since` is infinite, and its sine NaN: a NaN CFrame is never written.
	local since = now - kickAt
	local dip = if since < 2 then kick * math.exp(-since * Tune.KICK_DECAY) * math.sin(since * Tune.KICK_RATE) else 0
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = visit.FovFrom + (visit.Fov - visit.FovFrom) * dolly
	camera.CFrame = eye - Vector3.new(0, dip, 0)
	camera.Focus = CFrame.new(target)
end

local function startStepping()
	if isStepping then return end
	isStepping = true
	steppedAt = UiClock.Now()
	RunService:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Camera.Value + 2, frameLabel("ShowRoom", step))
end

-- Takes the camera into `visit`'s room behind a cut (from another room's, if it is in one).
function showRoom.Enter(visit: TVisit)
	makeCut()
	-- In the world at once, so what stands in it animates; the camera follows once the cut is black. Asked back into
	-- the room it is still in (on its way out), the camera stays and the new stay carries on from the last.
	visit.Room.Model.Parent = Workspace
	wanted = visit
	if taken and taken.Room == visit.Room then taken = visit end
	startStepping()
end

-- Gives the camera back from `room` behind a cut and takes the room out of the world. Nothing when the screens want
-- another room now.
function showRoom.Leave(room: TRoom)
	if not wanted or wanted.Room ~= room then return end
	wanted = nil
	if taken then
		startStepping()
	else
		-- Left before the camera went in: nothing to cut back from.
		room.Model.Parent = nil
	end
end

return showRoom
