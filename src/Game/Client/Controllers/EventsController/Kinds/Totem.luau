-- The Cursed Totem (EventsService/Kinds/Totem) as this client draws it: the floor's warning and the totem falling out
-- of the sky on its trail, its landing, the light and wisps it stands in, the glow on it beating faster toward each
-- raise and the breath it draws, a raise's pulse and bolts and the bodies it brings up glowing in its curse, its hits
-- and cracks, its breaking or sinking, and what the boss bar (Bar) and the banners (OnFalling, OnEnded) show of it. The
-- look is Utils/totemFx. Its model is ReplicatedStorage.Models.Events.CursedTotem (stood on the bottom of its bounds,
-- facing -Z; Assets/models/Events/CursedTotem, pixel art, its appearances' emissive or its Neon parts the glow it
-- beats, a part `Crystal` and one `Shards` floating), or a plain block until that is in; the server's body is a rig-less enemy (TEnemy.IsProp) that every gun
-- and ability hits as any other.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CoinsController = require(script.Parent.Parent.Parent.CoinsController)
local EdgeMarkController = require(script.Parent.Parent.Parent.EdgeMarkController)
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local roofBreak = require(script.Parent.Parent.Parent.Parent.Utils.roofBreak)
local goalGuide = require(script.Parent.Parent.Parent.Parent.Utils.goalGuide)
local totemFx = require(script.Parent.Parent.Parent.Parent.Utils.totemFx)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local ServerNetworkEvents = Network.Server.Events
local LocalPlayer = Players.LocalPlayer

local TOTEM = DataCore.Enemies.ById[EEnemiesIds.CursedTotem]
local UP = Vector3.yAxis
-- The flat way back up its fall's slant, and the line its lean turns about to put its top that way.
local FALL_SIDE_WAY = Vector3.new(1, 0, 0.4).Unit
local FALL_LEAN_AXIS = UP:Cross(FALL_SIDE_WAY).Unit
-- Its screen mark's key, and how far off the camera's focus it shows while on screen.
local MARK_KEY = "CursedTotem"
local MARK_FROM = 40
-- As what the event asks of this player (goalGuide): arrows on the floor to GOAL_STOP studs off it, its beat out
-- GOAL_RING, until they shoot it.
local GOAL_STOP = 9
local GOAL_RING = 14
local goal = goalGuide.New({ Priority = goalGuide.EPriority.Event, Until = "Struck" })
-- Its cues, each a clip or a bag of takes under ReplicatedStorage.Sounds.Events, silent until it is there.
local SOUND_GROUP = "Events"

local Tune = table.freeze({
	-- It is seen falling for this last part of its warning, from this high and this far off to one side, leaning
	-- this much (degrees) and straightening as it lands.
	FALL_SHOWN = 0.75,
	FALL_HEIGHT = 120,
	FALL_SIDE = 26,
	FALL_LEAN = 16,
	-- Under a rock roof it smashes straight down through it instead (roofBreak): how far it reaches from its
	-- middle and how tall it is, and the first of these holes that can be cut over it. The rock is heard to crack this
	-- long before.
	ROOF_RADIUS = 3.6,
	ROOF_TALL = 18,
	ROOF_KINDS = table.freeze({ "Pod", "Robot" }) :: { string },
	ROOF_CRACK_SECONDS = 1.1,
	-- Landing, it is driven this far into its crater and springs back over this long.
	PLANT_DEPTH = 1.2,
	PLANT_SECONDS = 0.28,
	-- The view's answer to its landing and its breaking, within REACH studs, full within NEAR.
	LAND_PUNCH = 3,
	LAND_PUNCH_SECONDS = 0.35,
	LAND_SHAKE = 1.1,
	LAND_SHAKE_SECONDS = 0.5,
	BREAK_PUNCH = 4,
	BREAK_PUNCH_SECONDS = 0.45,
	BREAK_SHAKE = 1.4,
	BREAK_SHAKE_SECONDS = 0.6,
	SHAKE_NEAR = 20,
	SHAKE_REACH = 110,
	SHAKE_ROUGHNESS = 0.35,
	-- The glow on it (paintGlow's share) holds steady at GLOW_REST (its crimson) and rises smoothly to GLOW_CHARGED as
	-- a raise nears, never beating (a beat read as blinking runes); a raise lifts it by GLOW_RAISE, easing back at
	-- GLOW_RAISE_DECAY a second. It draws its breath over the last GATHER_SECONDS, a puff every GATHER_EVERY.
	GLOW_REST = 0.5,
	GLOW_CHARGED = 0.8,
	GLOW_RAISE = 0.5,
	GLOW_RAISE_DECAY = 3,
	GATHER_SECONDS = 0.8,
	GATHER_EVERY = 0.05,
	-- A blow jolts it this far (studs, the newest's way), easing back with this rate, and heats its glow toward white by
	-- HIT_HEAT (of 1), cooling at HEAT_DECAY: a gun's stream holds it bright instead of strobing it.
	JOLT = 0.16,
	JOLT_MAX = 0.4,
	JOLT_DECAY = 14,
	HIT_HEAT = 0.35,
	HEAT_DECAY = 4,
	HEAT_WHITE = 0.3,
	-- It cracks at each of these shares of its health gone.
	CRACKS = table.freeze({ 0.25, 0.5, 0.75 }),
	-- Sinking: down this far over this long, accelerating, shaking, a puff every SINK_PUFF_EVERY.
	SINK_SECONDS = 1.6,
	SINK_DEPTH = 19,
	SINK_SHAKE = 0.14,
	SINK_PUFF_EVERY = 0.18,
	-- Its standing loop (TotemHum) fades in over HUM_FADE_IN as it lands and out over HUM_FADE_OUT as it breaks (over
	-- the sink as it sinks); toward a raise its Volume swells by HUM_SWELL and its pitch rises by HUM_RISE (of 1, at a
	-- full charge, on the charge squared as its glow).
	HUM_FADE_IN = 0.5,
	HUM_FADE_OUT = 0.25,
	HUM_SWELL = 0.6,
	HUM_RISE = 0.06,
	-- The breath's cue (cut to GATHER_SECONDS, its pull peaking on the raise) is heard only within this long of the
	-- breath's start: one joined late would peak after the raise.
	BREATH_LATE = 0.1,
	-- The warning's call is heard only with this long left before the landing (a player arriving mid-fall sees it
	-- without its call, which the fall would cut short).
	WARN_HEARD = 1.2,
	-- A body it raised stays listed this long after its kill, so every Killed listener still finds it barren.
	BARREN_HOLD = 1,
	-- Its crystal (a part `Crystal`) floats over its skull on this axis (studs over its foot), bobbing this far this
	-- often and turning; its shards (`Shards`) go round it the other way. Degrees a second. Both lengths are the
	-- model's as made, grown with it (TModel.Axis, Bob).
	CRYSTAL_AXIS = Vector3.new(0, 10.7, 0),
	CRYSTAL_BOB = 0.22,
	CRYSTAL_BOB_HZ = 0.55,
	CRYSTAL_TURN = 40,
	SHARDS_TURN = -70,
	-- Glow colours are written in this many steps, never every frame's own: fine enough that a step never shows.
	GLOW_STEPS = 64,
	-- The plain block it is drawn as until its model is in: its size and the band of glow round its head.
	BLOCK_SIZE = Vector3.new(3.5, 12, 3.5),
	BLOCK_COLOR = Color3.fromRGB(70, 56, 92),
	BAND_SIZE = Vector3.new(3.7, 0.8, 3.7),
	BAND_UP = 9.4,
})

-- How it ended (Events.TotemEnded), as EventsService/Kinds/Totem numbers it.
local EOutcome = table.freeze({
	Broken = 0,
	Sank = 1,
	Gone = 2,
})

-- Its model as drawn: the root every piece rides on a weld (only the root is placed), the box players stand against
-- once it is down, its glowing pieces (Neon parts, tinted by colour) and glowing appearances (tinted by their
-- emissive: the pixel model's, the curse and the hollows it lights), its floating crystal and shards (placed off the root each
-- frame, each with where it rests from the root, on an axis over the root bobbing this far, both grown with it), its
-- fall's trail, and the colours its chunks are.
type TModel = {
	Model: Model,
	Root: BasePart,
	Collision: BasePart,
	Glows: { BasePart },
	GlowSurfaces: { SurfaceAppearance },
	Floaters: { { Part: BasePart, Rest: CFrame, Turn: number } },
	Axis: Vector3,
	Bob: number,
	Trail: Trail,
	Colors: { Color3 },
	GlowStep: number,
}

type TState = {
	-- Where it lands (its feet), the way it stands there (facing this client's player as it was let go: it stares at
	-- whoever watches it), the radius the floor warns and the game clock it lands at.
	At: Vector3,
	Turn: CFrame,
	Radius: number,
	LandsAt: number,
	Warning: totemFx.TWarning?,
	-- Its body once down (0 until the server says), and whether it has landed as this client draws it.
	InstanceId: number,
	IsDown: boolean,
	-- Game clock of its next raise and the seconds from the last one to it (its charge's span), and the time on
	-- totemClock its landing was drawn at (its plant).
	RaiseAt: number,
	RaiseSpan: number,
	LandedAt: number,
	NextGatherAt: number,
	-- The raise (its game clock) whose breath was heard, so the breath sounds once for each.
	BreathFor: number,
	-- Its jolt (studs, along a way) and how hot blows have left its glow (0 to 1).
	Jolt: Vector3,
	Heat: number,
	-- A raise's lift of its glow (1, easing to 0).
	Raised: number,
	-- The cracks it has shown.
	Cracks: number,
	-- Sinking: the time on totemClock it started, the next puff; nil while it stands.
	SinkFrom: number?,
	NextPuffAt: number,
	-- Its way through the roof, nil under a sky; and whether the rock was heard to crack over its place.
	Roof: roofBreak.TFall?,
	IsCrackHeard: boolean,
}

local Totem = {}

-- (at) as it is let go: the HUD's banner.
Totem.OnFalling = Signal.new()
-- (outcome (EOutcome), the Gold its break paid this player), as it ends.
Totem.OnEnded = Signal.new()
Totem.EOutcome = EOutcome

-- What the HUD's boss bar draws of it while it stands (never with a boss): its body (0 for none), its health as a
-- share of its max, the two who have taken the most off it (UserId, share of its max health, cut of its prize), this
-- player's own cut, the game clock it sinks at, and once it is over, how (EOutcome; -1 while it stands) and the Gold
-- its break paid this player.
Totem.Bar = {
	InstanceId = 0,
	Health = 1,
	FirstId = 0,
	FirstShare = 0,
	FirstCut = 0,
	SecondId = 0,
	SecondShare = 0,
	SecondCut = 0,
	OwnCut = 0,
	SinksAt = 0,
	Outcome = -1,
	Paid = 0,
}

local bar = Totem.Bar
local state: TState? = nil
local drawn: TModel? = nil
-- Its warning, still flashing out after it landed.
local landedWarning: totemFx.TWarning? = nil
local landedWarningAt = Vector3.zero
local landedWarningRadius = 0
-- Bodies it raised, by id, and where each was told to come up (for its bolt) until it is seen.
local brood: { [number]: true } = {}
-- Barren ids to let go of, each at an os.clock (BARREN_HOLD after its kill).
local releaseAt: { [number]: number } = {}
local lastFrameAt = os.clock()
-- What it draws moves on this: real seconds at the match's scale, so a stopped match holds its plant, sinking, crystal
-- and breath where they are.
local totemClock = 0
-- Its standing loop: the looped Sound PlayWorldNamed put on an Attachment at its middle, its Volume as the bank sets it,
-- the totemClock it started at, once let go when its fade began and how long it takes, and the Volume and speed last
-- written (written only when they change).
type THum = {
	Sound: Sound,
	Volume: number,
	StartedAt: number,
	FadeFrom: number?,
	FadeSeconds: number,
	Written: number,
	Speed: number,
}
local hum: THum? = nil
-- Its charge toward the next raise (0 to 1), as its glow's: the loop swells and rises with it.
local humCharge = 0
local random = Random.new()

local function play(name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(SOUND_GROUP, name, at)
end

-- A looped Sound never fires Ended: its loop's end destroys the Attachment PlayWorldNamed put it on.
local function dropHum()
	local current = hum
	if not current then return end
	hum = nil
	local host: Instance = current.Sound.Parent or current.Sound
	host:Destroy()
end

-- Its loop fading out over `seconds`.
local function stopHum(seconds: number)
	local current = hum
	if not current or current.FadeFrom then return end
	current.FadeFrom = totemClock
	current.FadeSeconds = math.max(seconds, 1e-3)
end

-- Its loop from a random point of it, faded in at its middle (a last one still fading out goes at once).
local function startHum(feet: Vector3)
	dropHum()
	local _, sound = SoundsCore.PlayWorldNamed(SOUND_GROUP, "TotemHum", feet + UP * totemFx.MIDDLE_UP)
	if not sound then return end
	hum = {
		Sound = sound,
		Volume = sound.Volume,
		StartedAt = totemClock,
		FadeFrom = nil,
		FadeSeconds = 0,
		Written = 0,
		Speed = 1,
	}
	sound.Volume = 0
	if sound.TimeLength > 0 then sound.TimePosition = random:NextNumber(0, sound.TimeLength) end
end

local function stepHum()
	local current = hum
	if not current then return end
	local fadeFrom = current.FadeFrom
	local share = if fadeFrom
		then 1 - (totemClock - fadeFrom) / current.FadeSeconds
		else math.min((totemClock - current.StartedAt) / Tune.HUM_FADE_IN, 1)
	-- Only a fade out ends it: fading in, its first frame's share is 0 too.
	if fadeFrom and share <= 0 then
		dropHum()
		return
	end

	local charge = humCharge * humCharge
	local volume = current.Volume * share * (1 + Tune.HUM_SWELL * charge)
	local speed = 1 + Tune.HUM_RISE * charge
	if volume ~= current.Written then
		current.Written = volume
		current.Sound.Volume = volume
	end
	if speed ~= current.Speed then
		current.Speed = speed
		current.Sound.PlaybackSpeed = speed
	end
end

local function shakeBy(at: Vector3, magnitude: number, seconds: number)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.CFrame.Position - at).Magnitude
	local share = 1 - math.clamp((distance - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
	if share <= 0 then return end
	CameraController.Shake(magnitude * share, Tune.SHAKE_ROUGHNESS, seconds)
end

local function punchBy(at: Vector3, degrees: number, seconds: number)
	local camera = Workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - at).Magnitude > Tune.SHAKE_REACH * 0.7 then return end
	fovPunch.Punch(degrees, seconds)
end

-- ============================== Its model

-- The plain block it is drawn as until its model is in: a rectangle with a band of glow round its head.
local function buildBlock(): Model
	local model = Instance.new("Model")
	model.Name = "CursedTotem"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Tune.BLOCK_SIZE
	body.Color = Tune.BLOCK_COLOR
	body.Material = Enum.Material.Slate
	body.CFrame = CFrame.new(0, Tune.BLOCK_SIZE.Y / 2, 0)
	body.Parent = model
	local band = Instance.new("Part")
	band.Name = "Glow"
	band.Size = Tune.BAND_SIZE
	band.Color = totemFx.HUE
	band.Material = Enum.Material.Neon
	band.CFrame = CFrame.new(0, Tune.BAND_UP, 0)
	band.Parent = model
	model.WorldPivot = CFrame.identity
	return model
end

local function template(): Model
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local found = if events then events:FindFirstChild("CursedTotem") else nil
	if found and found:IsA("Model") then return found:Clone() end
	return buildBlock()
end

-- A Weld with its offset written, never a WeldConstraint: that one takes the offset the parts have as it enters the
-- world, and the root has been moved up for the fall by then (the body hung 120 studs under it, out of sight).
local function weldTo(root: BasePart, part: BasePart)
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = root, part
	weld.C0 = root.CFrame:ToObjectSpace(part.CFrame)
	weld.Parent = part
end

-- Its model, made once: every piece welded to one root at its pivot and let go (only the root is placed, VFX rule "a
-- thing of many parts rides one part of it"), none of them hit by a ray or a body but the box players stand against.
local function modelOf(): TModel
	local found = drawn
	if found then return found end
	local model = template()
	-- Grown to its data's height (CollisionSize: the box players aim at and stand against), whatever size it was made.
	local size = if TOTEM then TOTEM.CollisionSize else Tune.BLOCK_SIZE
	local _, madeSize = model:GetBoundingBox()
	local scale = size.Y / madeSize.Y
	if math.abs(scale - 1) > 1e-3 then model:ScaleTo(model:GetScale() * scale) end
	-- Its foot from its bounds, not its pivot: a model put in through an upload comes in pivoted at its middle.
	local center, bounds = model:GetBoundingBox()
	local pivot = center * CFrame.new(0, -bounds.Y / 2, 0)
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = pivot
	root.Parent = model

	local glows: { BasePart } = {}
	local glowSurfaces: { SurfaceAppearance } = {}
	local floaters = {}
	local colorsOf: { Color3 } = {}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part == root then continue end
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		local turn = if part.Name == "Crystal"
			then Tune.CRYSTAL_TURN
			elseif part.Name == "Shards" then Tune.SHARDS_TURN
			else nil
		if turn then
			-- Placed off the root each frame (floatCrystal), anchored on its own.
			part.Anchored = true
			table.insert(floaters, { Part = part, Rest = pivot:ToObjectSpace(part.CFrame), Turn = math.rad(turn) })
		else
			part.Anchored = false
			weldTo(root, part)
		end
		-- Free to write each beat: no Humanoid or skinned mesh here, so an emissive write rebuilds nothing.
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		local mask = if surface then surface.EmissiveMaskContent.Uri else nil
		if surface and mask and mask ~= "" then table.insert(glowSurfaces, surface) end
		if part.Material == Enum.Material.Neon then
			table.insert(glows, part)
		elseif #colorsOf < 6 and not table.find(colorsOf, part.Color) then
			table.insert(colorsOf, part.Color)
		end
	end
	if #colorsOf == 0 then colorsOf[1] = Tune.BLOCK_COLOR end

	local collision = Instance.new("Part")
	collision.Name = "Collision"
	collision.Size = size
	collision.Transparency = 1
	collision.Anchored = false
	collision.CanCollide = false
	collision.CanQuery = false
	collision.CanTouch = false
	collision.Massless = true
	collision.CFrame = pivot * CFrame.new(0, size.Y / 2, 0)
	weldTo(root, collision)
	collision.Parent = model
	model.PrimaryPart = root

	local made: TModel = {
		Model = model,
		Root = root,
		Collision = collision,
		Glows = glows,
		GlowSurfaces = glowSurfaces,
		Floaters = floaters,
		Axis = Tune.CRYSTAL_AXIS * scale,
		Bob = Tune.CRYSTAL_BOB * scale,
		Trail = totemFx.NewTrail(root),
		Colors = colorsOf,
		GlowStep = -1,
	}
	drawn = made
	return made
end

-- Its glow pieces at `share` of the way from the deep tone through crimson (0.5) to pale (2 for white-hot), in
-- GLOW_STEPS steps: written only as the step changes.
local function paintGlow(made: TModel, share: number)
	local step = math.round(math.clamp(share, 0, 2) * Tune.GLOW_STEPS)
	if step == made.GlowStep then return end
	made.GlowStep = step
	local k = step / Tune.GLOW_STEPS
	local color = if k <= 0.5
		then totemFx.DEEP:Lerp(totemFx.HUE, k * 2)
		elseif k <= 1 then totemFx.HUE:Lerp(totemFx.PALE, k * 2 - 1)
		else totemFx.PALE:Lerp(Color3.new(1, 1, 1), k - 1)
	for _, part in made.Glows do
		part.Color = color
	end
	for _, surface in made.GlowSurfaces do
		surface.EmissiveTint = color
	end
end

-- Its crystal and shards where they float over the root now: bobbing on the crystal's axis, each turning its way
-- round it.
local function floatCrystal(made: TModel, clock: number)
	if #made.Floaters == 0 or made.Model.Parent == nil then return end
	local back = CFrame.new(-made.Axis)
	local axis = made.Root.CFrame * CFrame.new(made.Axis)
		+ UP * made.Bob * math.sin(clock * Tune.CRYSTAL_BOB_HZ * 2 * math.pi)
	for _, floater in made.Floaters do
		floater.Part.CFrame = axis * CFrame.Angles(0, floater.Turn * clock, 0) * back * floater.Rest
	end
end

local function hideModel()
	local made = drawn
	if not made then return end
	made.Trail.Enabled = false
	made.Collision.CanCollide = false
	made.Model.Parent = nil
end

-- ============================== Its life

local function freeRoof(current: TState)
	local roof = current.Roof
	if not roof then return end
	current.Roof = nil
	roofBreak.Free(roof)
end

local function freeWarning(current: TState)
	local warning = current.Warning
	if not warning then return end
	current.Warning = nil
	totemFx.FreeWarning(warning)
end

-- Its monsters' barren marks let go a moment after it ends (they crumble with it, keeping their glow to the last, or
-- the run took them), and its own.
local function forgetBrood(totemId: number)
	local now = os.clock()
	for instanceId in brood do
		releaseAt[instanceId] = now + Tune.BARREN_HOLD
	end
	table.clear(brood)
	if totemId ~= 0 then releaseAt[totemId] = now + Tune.BARREN_HOLD end
end

-- Turned so its front (-Z) looks at this client's player from `at`, flat; unturned with none.
local function facing(at: Vector3): CFrame
	local character = LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local camera = Workspace.CurrentCamera
	local toward = if root and root:IsA("BasePart")
		then root.Position
		elseif camera then camera.CFrame.Position
		else at - Vector3.zAxis
	local flat = Vector3.new(toward.X - at.X, 0, toward.Z - at.Z)
	if flat.Magnitude < 1e-3 then return CFrame.identity end
	return CFrame.lookAt(Vector3.zero, flat)
end

-- Its mark on the screen (EdgeMarkController) from its fall: over its top, shown on screen only from MARK_FROM studs
-- (up close it towers over the view), ticking over its last seconds before it sinks.
local function addMark()
	EdgeMarkController.Add(MARK_KEY, {
		Picture = EIcons.CursedTotem,
		Accent = totemFx.HUE,
		ShowFrom = MARK_FROM,
		Height = totemFx.TOP_UP,
		Where = function(): Vector3?
			local current = state
			return if current then current.At + UP * totemFx.TOP_UP else nil
		end,
		Alarm = function(): number?
			if bar.InstanceId == 0 then return nil end
			return bar.SinksAt - TimeCore.GameClock
		end,
	})
end

local function newState(at: Vector3, radius: number, landsAt: number): TState
	local previous = state
	if previous then
		freeWarning(previous)
		freeRoof(previous)
	end
	local made: TState = {
		At = at,
		Turn = facing(at),
		Radius = radius,
		LandsAt = landsAt,
		Warning = nil,
		InstanceId = 0,
		IsDown = false,
		RaiseAt = math.huge,
		RaiseSpan = 1,
		LandedAt = 0,
		NextGatherAt = 0,
		BreathFor = 0,
		Jolt = Vector3.zero,
		Heat = 0,
		Raised = 0,
		Cracks = 0,
		SinkFrom = nil,
		NextPuffAt = 0,
		Roof = nil,
		IsCrackHeard = false,
	}
	state = made
	hideModel()
	bar.InstanceId = 0
	bar.Outcome = -1
	addMark()
	return made
end

-- Down as this client draws it: in its crater, its warning flashing out, the slam and the view's answer.
local function land(current: TState)
	current.IsDown = true
	current.LandedAt = totemClock
	freeRoof(current)
	local made = modelOf()
	made.Trail.Enabled = false
	made.Collision.CanCollide = true
	made.Root.CFrame = CFrame.new(current.At) * current.Turn
	made.Model.Parent = totemFx.Folder()

	local warning = current.Warning
	if warning then
		current.Warning = nil
		totemFx.WarningLanded(warning)
		if landedWarning then totemFx.FreeWarning(landedWarning) end
		landedWarning = warning
		landedWarningAt, landedWarningRadius = current.At, current.Radius
	end
	totemFx.Land(current.At, current.Radius)
	play("TotemLand", current.At)
	startHum(current.At)
	shakeBy(current.At, Tune.LAND_SHAKE, Tune.LAND_SHAKE_SECONDS)
	punchBy(current.At, Tune.LAND_PUNCH, Tune.LAND_PUNCH_SECONDS)
end

-- Where it is drawn as it falls, `left` game seconds before it lands: out of the sky on a slant, faster and faster,
-- leaning and straightening.
local function fallFrame(current: TState, left: number): CFrame
	local u = 1 - math.clamp(left / Tune.FALL_SHOWN, 0, 1)
	local remaining = 1 - u * u
	local side = FALL_SIDE_WAY * Tune.FALL_SIDE * remaining
	-- Its top leaning back up its slant (its trail goes with it).
	local lean = CFrame.fromAxisAngle(FALL_LEAN_AXIS, math.rad(Tune.FALL_LEAN) * remaining)
	return CFrame.new(current.At + UP * Tune.FALL_HEIGHT * remaining + side) * lean * current.Turn
end

-- The same under a rock roof: the rock cracks over its place, it smashes out of it and comes straight down.
local function stepRoof(current: TState, roof: roofBreak.TFall, left: number)
	if not current.IsCrackHeard and left < roof.BreakAt + Tune.ROOF_CRACK_SECONDS then
		current.IsCrackHeard = true
		if left > roof.BreakAt then play("BoulderCrack", roof.Roof) end
	end
	local isBreaking = roofBreak.Step(roof, left)
	if not roof.IsBroken then return end
	local made = modelOf()
	made.Root.CFrame = CFrame.new(current.At + UP * roofBreak.HeightAt(roof, left)) * current.Turn
	if made.Model.Parent == nil then
		made.Model.Parent = totemFx.Folder()
		made.Trail:Clear()
		made.Trail.Enabled = true
	end
	if not isBreaking then return end
	play("BoulderBurst", roof.Roof)
	play("TotemFall", roof.Roof)
	local shake, seconds = roofBreak.Feel(roof)
	if shake > 0 then CameraController.Shake(shake, Tune.SHAKE_ROUGHNESS, seconds) end
end

local function stepFalling(current: TState, now: number, dt: number)
	local left = current.LandsAt - now
	local warning = current.Warning
	if warning then
		local total = math.max(current.LandsAt - (now - dt), 1e-3)
		totemFx.DrawWarning(warning, current.At, current.Radius, 1 - math.clamp(left / total, 0, 1), left, dt)
	end
	if left <= 0 then
		land(current)
		return
	end
	local roof = current.Roof
	if roof then
		stepRoof(current, roof, left)
		return
	end
	if left > Tune.FALL_SHOWN then return end

	local made = modelOf()
	if made.Model.Parent == nil then
		made.Root.CFrame = fallFrame(current, left)
		made.Model.Parent = totemFx.Folder()
		made.Trail:Clear()
		made.Trail.Enabled = true
		play("TotemFall", current.At + UP * Tune.FALL_HEIGHT * 0.5)
	end
	made.Root.CFrame = fallFrame(current, left)
end

-- Standing: planted in its crater after the landing, jolted by blows, its glow brightening toward a raise (lifted at
-- one, heated by blows), its breath drawn before it.
local function stepStanding(current: TState, now: number, clock: number, dt: number)
	local made = modelOf()
	local plant = clock - current.LandedAt
	local depth = if plant < Tune.PLANT_SECONDS
		then Tune.PLANT_DEPTH * math.sin(math.pi * plant / Tune.PLANT_SECONDS)
		else 0
	current.Jolt *= math.exp(-Tune.JOLT_DECAY * dt)
	if current.Jolt.Magnitude < 0.005 then current.Jolt = Vector3.zero end
	if depth > 0 or current.Jolt ~= Vector3.zero or made.Root.Position ~= current.At then
		made.Root.CFrame = CFrame.new(current.At - UP * depth + current.Jolt) * current.Turn
	end

	local toRaise = current.RaiseAt - now
	local charge = if current.RaiseAt == math.huge then 0 else 1 - math.clamp(toRaise / current.RaiseSpan, 0, 1)
	totemFx.Stand(current.At, charge)
	humCharge = charge
	current.Heat *= math.exp(-Tune.HEAT_DECAY * dt)
	current.Raised *= math.exp(-Tune.GLOW_RAISE_DECAY * dt)
	local glow = Tune.GLOW_REST
		+ (Tune.GLOW_CHARGED - Tune.GLOW_REST) * charge * charge
		+ Tune.GLOW_RAISE * current.Raised
	paintGlow(made, glow + (2 - glow) * Tune.HEAT_WHITE * current.Heat)

	if toRaise <= 0 or toRaise > Tune.GATHER_SECONDS then return end
	if clock >= current.NextGatherAt then
		current.NextGatherAt = clock + Tune.GATHER_EVERY
		totemFx.Gather(current.At)
	end
	if current.BreathFor ~= current.RaiseAt and toRaise > Tune.GATHER_SECONDS - Tune.BREATH_LATE then
		current.BreathFor = current.RaiseAt
		play("TotemGather", current.At + UP * totemFx.TOP_UP)
	end
end

-- Sinking back into the floor, curse and all: shaken, faster and faster, under by the end.
local function stepSinking(current: TState, clock: number)
	local from = current.SinkFrom :: number
	local u = math.clamp((clock - from) / Tune.SINK_SECONDS, 0, 1)
	local made = modelOf()
	local wobble = Vector3.new(math.sin(clock * 41) * Tune.SINK_SHAKE, 0, math.cos(clock * 53) * Tune.SINK_SHAKE)
	made.Root.CFrame = CFrame.new(current.At - UP * Tune.SINK_DEPTH * u * u + wobble) * current.Turn
	paintGlow(made, 0.4 * (1 - u))
	if clock >= current.NextPuffAt and u < 0.85 then
		current.NextPuffAt = clock + Tune.SINK_PUFF_EVERY
		totemFx.SinkPuff(current.At)
	end
	if u < 1 then return end
	state = nil
	hideModel()
end

local function finish(outcome: number, at: Vector3)
	local current = state
	totemFx.Stand(nil, 0)
	humCharge = 0
	stopHum(if outcome == EOutcome.Sank then Tune.SINK_SECONDS else Tune.HUM_FADE_OUT)
	forgetBrood(bar.InstanceId)
	bar.Outcome = outcome
	if outcome == EOutcome.Broken then bar.Health = 0 end
	if not current then
		hideModel()
		return
	end
	freeWarning(current)
	freeRoof(current)

	if outcome == EOutcome.Broken then
		state = nil
		hideModel()
		local made = modelOf()
		totemFx.Break(at, made.Colors)
		play("TotemBreak", at)
		shakeBy(at, Tune.BREAK_SHAKE, Tune.BREAK_SHAKE_SECONDS)
		punchBy(at, Tune.BREAK_PUNCH, Tune.BREAK_PUNCH_SECONDS)
	elseif outcome == EOutcome.Sank then
		-- Never seen down (it fell at the cap, or a boss came first): down at once, then under.
		if not current.IsDown then land(current) end
		current.SinkFrom = totemClock
		current.NextPuffAt = 0
		local made = modelOf()
		made.Collision.CanCollide = false
		totemFx.StartSink(at, Tune.SINK_SECONDS)
		play("TotemSink", at)
	else
		state = nil
		hideModel()
	end
end

-- Once a frame from EventsController's step (PreRender).
function Totem.Step()
	local real = os.clock()
	local dt = math.min(real - lastFrameAt, 1 / 15) * TimeCore.TimeScale
	lastFrameAt = real
	totemClock += dt
	local now = TimeCore.GameClock

	local warning = landedWarning
	if warning and not totemFx.DrawWarning(warning, landedWarningAt, landedWarningRadius, 1, 0, dt) then
		landedWarning = nil
		totemFx.FreeWarning(warning)
	end

	local current = state
	if current then
		if current.SinkFrom then
			stepSinking(current, totemClock)
		elseif not current.IsDown then
			stepFalling(current, now, dt)
		else
			stepStanding(current, now, totemClock, dt)
		end
	end

	local made = drawn
	if made then floatCrystal(made, totemClock) end
	stepHum()

	for instanceId, at in releaseAt do
		if real < at then continue end
		releaseAt[instanceId] = nil
		if not brood[instanceId] then targetHits.Barren[instanceId] = nil end
	end

	totemFx.Step(TimeCore.TimeScale, totemFx.Risen)
end

-- ============================== The server's word

-- Its next raise `raiseIn` game seconds off, or none while the server holds it full (a negative): no charge, breath or
-- cue toward a raise that will not come.
local function setRaise(current: TState, raiseIn: number)
	if raiseIn < 0 then
		current.RaiseAt = math.huge
		return
	end
	current.RaiseAt = TimeCore.GameClock + raiseIn
	current.RaiseSpan = math.max(raiseIn, 0.1)
end

-- Come into the run while it stood: drawn down where it stands, no landing.
local function standing(at: Vector3): TState
	local current = newState(at, 0, TimeCore.GameClock)
	current.IsDown = true
	current.LandedAt = totemClock - Tune.PLANT_SECONDS
	local made = modelOf()
	made.Root.CFrame = CFrame.new(at) * current.Turn
	made.Collision.CanCollide = true
	made.Model.Parent = totemFx.Folder()
	startHum(at)
	return current
end

ServerNetworkEvents.TotemFalling.On(function(at: Vector3, radius: number, seconds: number)
	local current = newState(at, radius, TimeCore.GameClock + seconds)
	current.Warning = totemFx.NewWarning(radius)
	goalGuide.Expect(goal, MARK_KEY, at)
	current.Roof = roofBreak.New(at, Tune.ROOF_TALL, Tune.ROOF_RADIUS, Tune.ROOF_KINDS)
	-- Its start's call, heard flat by everybody (not at its crater): with every event's call.
	if seconds >= Tune.WARN_HEARD then SoundsCore.PlayFlatNamed(SOUND_GROUP, "TotemCall") end
	Totem.OnFalling:Fire(at)
end)

ServerNetworkEvents.TotemLanded.On(function(instanceId: number, at: Vector3, raiseIn: number, sinksIn: number)
	local falling = state
	local current = if falling and not falling.SinkFrom then falling else standing(at)
	current.InstanceId = instanceId
	setRaise(current, raiseIn)
	targetHits.Barren[instanceId] = true
	bar.InstanceId = instanceId
	bar.Health = 1
	bar.FirstId, bar.FirstShare, bar.FirstCut = 0, 0, 0
	bar.SecondId, bar.SecondShare, bar.SecondCut = 0, 0, 0
	bar.OwnCut = 0
	bar.SinksAt = TimeCore.GameClock + sinksIn
	bar.Outcome = -1
	bar.Paid = 0
	goalGuide.Stand(goal, MARK_KEY, at, GOAL_STOP, GOAL_RING, at + UP * totemFx.MIDDLE_UP)
end)

ServerNetworkEvents.TotemRaised.On(function(instanceId: number, ids: { number }, raiseIn: number)
	local current = state
	if not current or current.InstanceId ~= instanceId then return end
	setRaise(current, raiseIn)
	-- No bodies: only its next raise's time (it was held full, or nothing could come up).
	if #ids == 0 then return end
	local spots: { Vector3 } = {}
	for _, id in ids do
		brood[id] = true
		releaseAt[id] = nil
		targetHits.Barren[id] = true
		EnemiesController.SetGlow(id, totemFx.HUE)
		-- Where it came on (its rig still queued, its ground frame is its Added's feet); nil when not drawn.
		local frame = EnemiesController.GetCFrame(id)
		if frame then table.insert(spots, frame.Position) end
	end
	current.Raised = 1
	totemFx.Raise(current.At, spots)
	play("TotemRaise", current.At + UP * totemFx.TOP_UP)
end)

ServerNetworkEvents.TotemShares.On(
	function(
		instanceId: number,
		health: number,
		firstId: number,
		firstShare: number,
		firstCut: number,
		secondId: number,
		secondShare: number,
		secondCut: number,
		ownCut: number
	)
		if bar.InstanceId ~= instanceId then return end
		bar.Health = health
		bar.FirstId, bar.FirstShare, bar.FirstCut = firstId, firstShare, firstCut
		bar.SecondId, bar.SecondShare, bar.SecondCut = secondId, secondShare, secondCut
		bar.OwnCut = ownCut
		local current = state
		if not current or not current.IsDown then return end
		local cracks = 0
		for _, share in Tune.CRACKS do
			if 1 - health >= share then
				cracks += 1
			end
		end
		if cracks <= current.Cracks or health <= 0 then return end
		current.Cracks = cracks
		EdgeMarkController.Hit(MARK_KEY)
		totemFx.Crack(current.At, modelOf().Colors)
		play("TotemCrack", current.At + UP * totemFx.MIDDLE_UP)
		shakeBy(current.At, Tune.LAND_SHAKE * 0.4, 0.25)
	end
)

ServerNetworkEvents.TotemEnded.On(function(_, outcome: number, at: Vector3, paid: number)
	bar.Paid = paid
	EdgeMarkController.End(
		MARK_KEY,
		if outcome == EOutcome.Broken then "Done" elseif outcome == EOutcome.Sank then "Lost" else "Gone"
	)
	goalGuide.Drop(goal, MARK_KEY, outcome == EOutcome.Broken)
	finish(outcome, at)
	-- Its prize out of the broken totem, held back from the HUD's Gold until the coins land.
	if outcome == EOutcome.Broken and paid > 0 then
		CoinsController.Throw(at + UP * totemFx.MIDDLE_UP, paid, false, "Fountain", nil)
	end
	Totem.OnEnded:Fire(outcome, paid)
end)

-- A blow on it: jolted along the blow, its glow heated toward white, a twinkle where it landed.
local function struck(bodyId: number, attackerId: number, at: Vector3)
	local current = state
	if not current or current.InstanceId ~= bodyId or not current.IsDown then return end
	goalGuide.Struck(goal, MARK_KEY, attackerId)
	local camera = Workspace.CurrentCamera
	local away = if camera then at - camera.CFrame.Position else Vector3.xAxis
	away = Vector3.new(away.X, 0, away.Z)
	local way = if away.Magnitude > 1e-3 then away.Unit else Vector3.xAxis
	local jolt = current.Jolt + way * Tune.JOLT
	current.Jolt = if jolt.Magnitude > Tune.JOLT_MAX then jolt.Unit * Tune.JOLT_MAX else jolt
	current.Heat = math.min(current.Heat + Tune.HIT_HEAT, 1)
	totemFx.Hit(at)
end

targetHits.Damaged:Connect(function(bodyId: number, attackerId: number, _, chest: Vector3)
	struck(bodyId, attackerId, chest)
end)
-- One of its monsters going (killed, or crumbling with it): the curse let out of it.
targetHits.Killed:Connect(function(bodyId: number, _, _, _, chest: Vector3)
	if not brood[bodyId] then return end
	brood[bodyId] = nil
	releaseAt[bodyId] = os.clock() + Tune.BARREN_HOLD
	totemFx.CursePop(chest)
	play("TotemCursePop", chest)
end)

return Totem
