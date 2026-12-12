-- The Boulder Run's mark over the player it hunts (boulderRunShow steps it; VFX.md 92): a copy of
-- ReplicatedStorage.Models.Events.BoulderMark (Models.md 91), spat from the boulder's mouth, flown to its prey, hung
-- over their head beating faster the nearer the boulder is, broken as the hunt ends; its cues Sounds.Events.BoulderMark*
-- (Review/BoulderMark).
--
-- Its stones ride one anchored hub on Motor6Ds (VFX.md "a thing of many parts rides one part"), opened by their
-- Transform a whole pixel at a time; its glows are loose parts' appearances (a write rebuilds nothing), stepped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local boulderRunFx = require(script.Parent.boulderRunFx)
local meteorFx = require(script.Parent.meteorFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local boulderRunMark = {}

local UP = Vector3.yAxis
local LEVEL = Vector3.new(1, 0, 1)
local PARKED = CFrame.new(0, -1000, 0)
local EVENTS = "Events"
local HOT = Color3.fromRGB(255, 120, 40)
local WHITE_HOT = Color3.fromRGB(255, 236, 196)
-- A stone's line out of the heart (the left one's; Models.md 91, mark.py's LINE): out and a little up.
local STONE_LINE = Vector3.new(1, 0.22, 0).Unit

local Tune = table.freeze({
	-- Its heart this far over its prey's root (its point a stud over their head).
	UP = 5.6,
	-- Its flight: this many seconds a stud flown, within FLIGHT; arcing ARC of the way flown higher (at least
	-- ARC_LEAST studs); spinning SPIN_FLYING about its own line a second.
	FLIGHT_EACH = 0.012,
	FLIGHT = NumberRange.new(0.35, 0.7),
	ARC = 0.3,
	ARC_LEAST = 4,
	SPIN_FLYING = 26,
	-- Its whoosh (BoulderMarkFly) rings this long past its loudest moment: started that much more than the flight
	-- before its end, so its loudest lands on the landing and its tail falls under the slam.
	FLY_TAIL = 0.15,
	-- Its stones as it flies and the white heat it lands in, settling at LAND_COOL a second.
	OPEN_FLYING = 0.14,
	LAND_HEAT = 1,
	LAND_COOL = 3,
	-- Its landing: it comes down LAND_DROP studs a second into its spring; its stones thrown LAND_OPEN apart and
	-- slammed shut (LAND_SHUT a second), rebounding.
	LAND_DROP = 34,
	LAND_OPEN = 0.2,
	LAND_SHUT = 16,
	LAND_FREQUENCY = 30,
	-- Over its prey, hung from them: a change of their speed swings it INERTIA of the change the other way, on a spring
	-- (STIFFNESS, DAMPING) back to right over them, never more than TRAIL_MOST studs off level; tipped so its point
	-- stays on their head (HANG studs under it). A move of their root past JUMP_STUDS in a frame (a teleport, a
	-- respawn) swings nothing. Their speed is eased at SPEED_EASE a second (a replicated body's steps are uneven).
	INERTIA = 0.3,
	STIFFNESS = 170,
	DAMPING = 15,
	TRAIL_MOST = 0.8,
	HANG = 3,
	JUMP_STUDS = 12,
	SPEED_EASE = 20,
	-- Its face turned to the camera (it is alike front and back), swaying SWAY rad at SWAY_RATE a second. A landing
	-- whirls it LAND_TWIRL turns and a hit HIT_TWIRL, settling at TWIRL_DECAY.
	SWAY = 0.32,
	SWAY_RATE = 1.7,
	LAND_TWIRL = 2,
	HIT_TWIRL = 1.5,
	TWIRL_DECAY = 4.5,
	-- Its beat: BEAT_FAR times a second with the boulder far, BEAT_NEAR beside its prey (by nearness ^ 1.5); a beat
	-- jabs JAB studs at their head (down in JAB_IN of a second, back over JAB_OUT), its stones breathing BREATH open.
	BEAT_FAR = 1.1,
	BEAT_NEAR = 4.2,
	JAB = 0.4,
	JAB_IN = 0.05,
	JAB_OUT = 0.28,
	BREATH = 0.1,
	-- The boulder's nearness: 1 within NEAR studs of its prey, 0 past FAR.
	NEAR = 10,
	FAR = 60,
	-- Its heat (0 cold to 1 white-hot): HEAT_FAR to HEAT_NEAR by nearness, flaring BEAT_FLARE on a beat.
	HEAT_FAR = 0.4,
	HEAT_NEAR = 0.8,
	BEAT_FLARE = 0.25,
	-- Glow strength at heat 0 and 1: its heart, its stones' seams and eyes; the light it throws on its prey.
	HEART_GLOW = NumberRange.new(0.7, 2.4),
	STONE_GLOW = NumberRange.new(0.5, 1.6),
	-- At heat 1.25 it peaks at 0.35 (VFX.md 86).
	LIGHT = 0.28,
	LIGHT_RANGE = 16,
	-- Its heat in HEAT_STEPS a unit, to HEAT_MOST; its light whitening from WHITE_FROM to HEAT_MOST.
	HEAT_STEPS = 20,
	HEAT_MOST = 1.25,
	WHITE_FROM = 0.8,
	-- A hit on its prey: its stones knocked HIT_OPEN apart (settling at HIT_DECAY), it thrown up HIT_UP studs a second.
	HIT_OPEN = 0.2,
	HIT_UP = 26,
	HIT_DECAY = 5,
	-- Broken: its stones thrown out at BREAK_OUT and up at BREAK_UP studs a second; its floor this far under it.
	BREAK_OUT = 14,
	BREAK_UP = 16,
	BREAK_FLOOR = 8.6,
	-- Grown from 1 at GROW_FROM studs from the camera to GROW_MOST at GROW_TO, in GROW_STEP steps.
	GROW_FROM = 25,
	GROW_TO = 75,
	GROW_MOST = 1.9,
	GROW_STEP = 0.1,
	-- Pixels of its map a stud as built: a stone opens a whole one at a time, at most OPEN studs (past 0.22 the seam
	-- shows daylight where the heart narrows to its point: mark.py's OPEN, which its build checks).
	PIXELS = 8,
	OPEN = 0.2,
})

type TStone = { Part: BasePart, Joint: Motor6D, Line: Vector3, Pixel: number }

type TPhase = "Parked" | "Flying" | "Hunting"

export type TMark = {
	Model: Model,
	Hub: Part,
	Stones: { TStone },
	Hearts: { SurfaceAppearance },
	Glows: { SurfaceAppearance },
	Light: PointLight?,
	Phase: TPhase,
	-- A new prey to fly to, once the boulder can throw it.
	IsDue: boolean,
	-- Its flight: from, when (its clock), how long.
	From: Vector3,
	FlewAt: number,
	FlightSeconds: number,
	-- Where its heart is drawn; how far off its place it hangs and how fast that changes (its spring); its prey's root
	-- as last seen and their speed (eased); its turn about its own line in flight, and the whirl left over a landing
	-- or a hit (radians).
	At: Vector3,
	Offset: Vector3,
	Velocity: Vector3,
	LastRoot: Vector3?,
	RootVelocity: Vector3,
	Spin: number,
	Twirl: number,
	-- Its moments on its clock: landed, the last beat, the last hit; its beat's count so far (a whole one a beat).
	LandedAt: number,
	BeatAt: number,
	HitAt: number,
	Beats: number,
	Heat: number,
	HeatStep: number,
	Scale: number,
	-- Its flight's cue and the attachment it plays on, carried with it.
	FlyHost: Attachment?,
}

local missingTemplate = false

local function templateOf(): Model?
	if missingTemplate then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local found = if events then events:FindFirstChild("BoulderMark") else nil
	if found and found:IsA("Model") and found:FindFirstChild("Heart") then return found end
	-- A film mounts the model file as a folder holding it.
	if found then
		local inner = found:FindFirstChild("BoulderMark", true)
		if inner and inner:IsA("Model") and inner:FindFirstChild("Heart") then return inner end
	end
	missingTemplate = true
	warn("boulderRunMark: no ReplicatedStorage.Models.Events.BoulderMark, the mark is drawn as nothing")
	return nil
end

local function newHub(): Part
	local hub = Instance.new("Part")
	hub.Name = "Hub"
	hub.Size = Vector3.one * 0.2
	hub.Transparency = 1
	hub.Anchored = true
	hub.CanCollide = false
	hub.CanQuery = false
	hub.CanTouch = false
	hub.CastShadow = false
	return hub
end

-- `part` on a Motor6D off `hub`, where it stands now (both at the model's origin): its Transform moves it in the
-- hub's frame.
local function hinge(part: BasePart, hub: BasePart): Motor6D
	local motor = Instance.new("Motor6D")
	motor.Name = part.Name
	motor.Part0 = hub
	motor.Part1 = part
	motor.C0 = CFrame.identity
	motor.C1 = part.CFrame:ToObjectSpace(hub.CFrame)
	motor.Parent = hub
	return motor
end

local function buildFromTemplate(mark: TMark, template: Model)
	for _, source in template:GetChildren() do
		if not source:IsA("BasePart") then continue end
		local part = source:Clone()
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CFrame = source.CFrame
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		local joint = hinge(part, mark.Hub)
		if source.Name == "Heart" then
			if surface then table.insert(mark.Hearts, surface) end
			local light = Instance.new("PointLight")
			light.Color = HOT
			light.Range = Tune.LIGHT_RANGE
			light.Brightness = 0
			light.Shadows = false
			light.Parent = part
			mark.Light = light
		else
			if surface then table.insert(mark.Glows, surface) end
			local side = if source.Position.X > 0 then 1 else -1
			table.insert(mark.Stones, {
				Part = part,
				Joint = joint,
				Line = STONE_LINE * Vector3.new(side, 1, 1),
				Pixel = 0,
			})
		end
		part.Parent = mark.Model
	end
end

-- A new mark in `parent`, parked out of sight.
function boulderRunMark.New(parent: Instance): TMark
	local model = Instance.new("Model")
	model.Name = "BoulderMark"
	local hub = newHub()
	hub.Parent = model
	model.PrimaryPart = hub
	local mark: TMark = {
		Model = model,
		Hub = hub,
		Stones = {},
		Hearts = {},
		Glows = {},
		Light = nil,
		Phase = "Parked",
		IsDue = false,
		From = Vector3.zero,
		FlewAt = -math.huge,
		FlightSeconds = 0.5,
		At = Vector3.zero,
		Offset = Vector3.zero,
		Velocity = Vector3.zero,
		LastRoot = nil,
		RootVelocity = Vector3.zero,
		Spin = 0,
		Twirl = 0,
		LandedAt = -math.huge,
		BeatAt = -math.huge,
		HitAt = -math.huge,
		Beats = 0,
		Heat = 0,
		HeatStep = -1,
		Scale = 1,
		FlyHost = nil,
	}
	local template = templateOf()
	if template then buildFromTemplate(mark, template) end
	hub.CFrame = PARKED
	model.Parent = parent
	return mark
end

function boulderRunMark.Free(mark: TMark)
	mark.Model:Destroy()
end

-- Out of sight, dark, its flight's cue let go (it rings out where it was).
local function park(mark: TMark)
	mark.Phase = "Parked"
	mark.Hub.CFrame = PARKED
	mark.FlyHost = nil
	local light = mark.Light
	if light then light.Brightness = 0 end
end

-- It has a new prey: it flies to them (from where it is, or the boulder's mouth) once the boulder can throw it.
function boulderRunMark.Retarget(mark: TMark)
	mark.IsDue = true
end

-- Its prey was run over: knocked up, spun and its stones knocked loose.
function boulderRunMark.Hit(mark: TMark, clock: number)
	if mark.Phase ~= "Hunting" then return end
	mark.HitAt = clock
	mark.Velocity += UP * Tune.HIT_UP
	mark.Twirl += Tune.HIT_TWIRL * 2 * math.pi
end

-- The hunt is over (its prey gone, or the boulder cracking): its stones thrown apart where it hangs, its heart gone
-- in a burst. Nothing if it is not out.
function boulderRunMark.Break(mark: TMark)
	mark.IsDue = false
	if mark.Phase == "Parked" then return end
	local middle = mark.Hub.Position
	for _, stone in mark.Stones do
		local way = (stone.Part.Position - middle) * LEVEL
		local out = if way.Magnitude > 1e-3 then way.Unit else Vector3.xAxis
		meteorFx.ThrowPlate(
			stone.Part,
			stone.Part.Position,
			out * Tune.BREAK_OUT + UP * Tune.BREAK_UP,
			middle.Y - Tune.BREAK_FLOOR
		)
	end
	boulderRunFx.MarkBreak(middle)
	SoundsCore.PlayWorldNamed(EVENTS, "BoulderMarkBreak", middle)
	park(mark)
end

-- Its stones `out` studs (as built) out along their lines, a whole pixel at a time, never past OPEN.
local function open(mark: TMark, out: number)
	local pixel = math.round(math.clamp(out, 0, Tune.OPEN) * Tune.PIXELS)
	for _, stone in mark.Stones do
		if pixel == stone.Pixel then continue end
		stone.Pixel = pixel
		stone.Joint.Transform = CFrame.new(stone.Line * (pixel / Tune.PIXELS * mark.Scale))
	end
end

-- Its glows and light at `heat` (0 to 1 and past: white-hot), stepped.
local function heat(mark: TMark, value: number)
	local step = math.round(math.clamp(value, 0, Tune.HEAT_MOST) * Tune.HEAT_STEPS)
	if step == mark.HeatStep then return end
	mark.HeatStep = step
	local share = step / Tune.HEAT_STEPS
	local hearts, stones = Tune.HEART_GLOW, Tune.STONE_GLOW
	local heartGlow = hearts.Min + (hearts.Max - hearts.Min) * share
	local stoneGlow = stones.Min + (stones.Max - stones.Min) * share
	for _, surface in mark.Hearts do
		surface.EmissiveStrength = heartGlow
	end
	for _, surface in mark.Glows do
		surface.EmissiveStrength = stoneGlow
	end
	local light = mark.Light
	if not light then return end
	light.Brightness = share * Tune.LIGHT
	local whitening = math.max(share - Tune.WHITE_FROM, 0) / (Tune.HEAT_MOST - Tune.WHITE_FROM)
	light.Color = HOT:Lerp(WHITE_HOT, whitening)
end

-- Grown with its distance from the camera at `eye`, in steps; every stone's joint written again at the new size.
local function grow(mark: TMark, eye: Vector3)
	local distance = (eye - mark.At).Magnitude
	local share = math.clamp((distance - Tune.GROW_FROM) / (Tune.GROW_TO - Tune.GROW_FROM), 0, 1)
	local scale = math.round((1 + (Tune.GROW_MOST - 1) * share) / Tune.GROW_STEP) * Tune.GROW_STEP
	if math.abs(scale - mark.Scale) < 1e-3 then return end
	mark.Scale = scale
	mark.Model:ScaleTo(scale)
	for _, stone in mark.Stones do
		stone.Pixel = -1
	end
end

-- Over `over` (where it hangs over its prey), the flight from where it is or the boulder's `mouth`.
local function launch(mark: TMark, over: Vector3, mouth: Vector3, clock: number)
	-- Out of the boulder's mouth when it is not out yet; from where it hangs to a new prey when it is.
	local isThrown = mark.Phase == "Parked"
	local from = if isThrown then mouth else mark.At
	mark.IsDue = false
	mark.Phase = "Flying"
	-- A new prey's speed is theirs, never the change from the last one's.
	mark.LastRoot = nil
	mark.RootVelocity = Vector3.zero
	mark.From = from
	mark.FlewAt = clock
	mark.FlightSeconds = math.clamp((over - from).Magnitude * Tune.FLIGHT_EACH, Tune.FLIGHT.Min, Tune.FLIGHT.Max)
	mark.At = from
	if isThrown then SoundsCore.PlayWorldNamed(EVENTS, "BoulderMarkThrow", mouth) end
	-- Its whoosh rides it and is cut to end as it lands, however far it flies.
	local _, sound = SoundsCore.PlayWorldNamed(EVENTS, "BoulderMarkFly", from)
	local host = if sound then sound.Parent else nil
	mark.FlyHost = if host and host:IsA("Attachment") then host else nil
	if sound and sound.TimeLength > 0 then
		local played = (mark.FlightSeconds + Tune.FLY_TAIL) / sound.PlaybackSpeed
		sound.TimePosition = math.max(sound.TimeLength - played, 0)
	end
end

-- A frame of its flight to `over`: on an arc, point first, spinning about its line, its stones apart, white-hot,
-- leaving sparks. Returns whether it has landed.
local function stepFlight(mark: TMark, over: Vector3, dt: number, clock: number): boolean
	local t = math.clamp((clock - mark.FlewAt) / mark.FlightSeconds, 0, 1)
	local from = mark.From
	local arc = math.max((over - from).Magnitude * Tune.ARC, Tune.ARC_LEAST)
	-- Eased in: thrown hard out of the mouth, slowing a little at the top, fast into its slam.
	local u = t * t * (3 - 2 * t) * 0.35 + t * 0.65
	local at = from:Lerp(over, u) + UP * (arc * 4 * u * (1 - u))
	local ahead = at - mark.At
	mark.At = at
	mark.Spin += Tune.SPIN_FLYING * (1 - 0.6 * t) * dt
	if t >= 1 then return true end

	-- Its point (-y) leads the way it flies.
	local way = if ahead.Magnitude > 1e-3 then -ahead.Unit else UP
	local side = way:Cross(Vector3.zAxis)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	local frame = CFrame.fromMatrix(at, side, way) * CFrame.Angles(0, mark.Spin, 0)
	mark.Hub.CFrame = frame
	local host = mark.FlyHost
	if host then host.WorldPosition = at end
	open(mark, Tune.OPEN_FLYING)
	heat(mark, 1.1)
	boulderRunFx.MarkTrail(at)
	return false
end

local function land(mark: TMark, clock: number)
	mark.Phase = "Hunting"
	mark.LandedAt = clock
	mark.Offset = Vector3.zero
	mark.BeatAt = clock
	mark.Velocity = -UP * Tune.LAND_DROP
	mark.Twirl = Tune.LAND_TWIRL * 2 * math.pi
	mark.Heat = Tune.LAND_HEAT
	mark.FlyHost = nil
	boulderRunFx.MarkLand(mark.At)
	SoundsCore.PlayNamedOnPart(EVENTS, "BoulderMarkLand", mark.Hub)
end

-- 0 to 1 and back over a beat `since` seconds ago: down fast, back eased.
local function pulse(since: number): number
	if since < 0 then return 0 end
	if since < Tune.JAB_IN then return since / Tune.JAB_IN end
	local back = (since - Tune.JAB_IN) / Tune.JAB_OUT
	if back >= 1 then return 0 end
	return (1 - back) * (1 - back)
end

-- A frame over its prey at `over`, the boulder `nearness` (0 to 1) to them, their speed changed by `kick` since the
-- last frame, the camera at `eye`.
local function stepHunt(
	mark: TMark,
	over: Vector3,
	kick: Vector3,
	nearness: number,
	eye: Vector3,
	dt: number,
	clock: number
)
	-- Its beat, quicker the nearer the boulder: a jab, a breath and a drop off its point each.
	local rate = Tune.BEAT_FAR + (Tune.BEAT_NEAR - Tune.BEAT_FAR) * nearness ^ 1.5
	mark.Beats += rate * dt
	if mark.Beats >= 1 then
		mark.Beats -= math.floor(mark.Beats)
		mark.BeatAt = clock
		boulderRunFx.MarkDrip(mark.At - UP * (2.3 * mark.Scale))
		SoundsCore.PlayNamedOnPart(EVENTS, "BoulderMarkBeat", mark.Hub)
	end
	local beat = pulse(clock - mark.BeatAt)

	-- Hung from its prey: right over them at a steady run, swung by a start, a stop or a turn and sprung back.
	mark.Velocity -= kick * LEVEL * Tune.INERTIA
	local pull = -mark.Offset * Tune.STIFFNESS - mark.Velocity * Tune.DAMPING
	mark.Velocity += pull * dt
	local offset = mark.Offset + mark.Velocity * dt
	local flat = offset * LEVEL
	if flat.Magnitude > Tune.TRAIL_MOST then
		flat = flat.Unit * Tune.TRAIL_MOST
		offset = Vector3.new(flat.X, offset.Y, flat.Z)
	end
	mark.Offset = offset
	mark.At = over + offset - UP * (Tune.JAB * beat)
	-- Its point kept on their head: its top tipped toward where it swung.
	local swung = flat.Magnitude
	local tilt = if swung > 1e-3
		then CFrame.fromAxisAngle(UP:Cross(flat).Unit, math.atan2(swung, Tune.HANG * mark.Scale))
		else CFrame.identity
	-- Its face to the camera, swaying, out of whatever whirl a landing or a hit left.
	mark.Twirl *= math.exp(-Tune.TWIRL_DECAY * dt)
	local toward = (eye - mark.At) * LEVEL
	local yaw = if toward.Magnitude > 1e-3 then math.atan2(toward.X, toward.Z) else 0
	yaw += Tune.SWAY * math.sin(clock * Tune.SWAY_RATE) + mark.Twirl
	mark.Hub.CFrame = CFrame.new(mark.At) * tilt * CFrame.Angles(0, yaw, 0)

	-- Its stones: thrown apart and slammed shut as it lands, knocked loose by a hit, breathing on its beat.
	local landed = clock - mark.LandedAt
	local slam = Tune.LAND_OPEN * math.exp(-Tune.LAND_SHUT * landed) * math.abs(math.cos(Tune.LAND_FREQUENCY * landed))
	local knocked = Tune.HIT_OPEN * math.exp(-Tune.HIT_DECAY * (clock - mark.HitAt))
	open(mark, math.max(slam, knocked) + Tune.BREATH * beat)

	-- Its heat: white as it lands, cooling to its hunt's, hotter the nearer the boulder, flaring on a beat.
	local hunting = Tune.HEAT_FAR + (Tune.HEAT_NEAR - Tune.HEAT_FAR) * nearness
	mark.Heat = hunting + (mark.Heat - hunting) * math.exp(-Tune.LAND_COOL * dt)
	heat(mark, mark.Heat + Tune.BEAT_FLARE * beat)
end

-- A frame (its `clock`, `dt` seconds on): over its prey's `root` (nil: nobody, or down), the boulder's `mouth` and
-- `middle` (where it throws from, and how near it is), `canThrow` once it is up and awake.
function boulderRunMark.Step(
	mark: TMark,
	dt: number,
	clock: number,
	root: BasePart?,
	mouth: Vector3,
	middle: Vector3,
	canThrow: boolean
)
	if not root then
		if mark.Phase ~= "Parked" then park(mark) end
		return
	end
	-- Its prey's speed, and how much it changed since the last frame (nothing for a teleport).
	local position = root.Position
	local last = mark.LastRoot
	mark.LastRoot = position
	local kick = Vector3.zero
	if last and dt > 0 and (position - last).Magnitude < Tune.JUMP_STUDS then
		local speed = mark.RootVelocity:Lerp((position - last) / dt, 1 - math.exp(-Tune.SPEED_EASE * dt))
		kick = speed - mark.RootVelocity
		mark.RootVelocity = speed
	end
	local over = position + UP * (Tune.UP * mark.Scale)
	if mark.IsDue and canThrow then launch(mark, over, mouth, clock) end
	if mark.Phase == "Parked" then return end

	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else mark.At + Vector3.zAxis
	grow(mark, eye)
	if mark.Phase == "Flying" then
		if not stepFlight(mark, over, dt, clock) then return end
		land(mark, clock)
	end
	local gap = ((middle - position) * LEVEL).Magnitude
	local nearness = 1 - math.clamp((gap - Tune.NEAR) / (Tune.FAR - Tune.NEAR), 0, 1)
	stepHunt(mark, over, kick, nearness, eye, dt, clock)
end

return boulderRunMark
