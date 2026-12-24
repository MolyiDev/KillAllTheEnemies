-- The Crystal Heart's crystals in the world, and what is thrown round them, in the Crystal T-Rex's own green (VFX.md
-- 130): one bursts out of the floor where a body fell and stands there; pulled, they crack loose, rise shaking with
-- their points turned to their wearer, and all fly home at once, a ribbon behind each, on the server's own curve
-- (TricksCore.PullEase); each goes into the heart with a burst, the last with the biggest. The stones are the heart's
-- own (Models.Equipment.HeartCrystals, made by Assets/models/Equipment/blocky/make_variant_goods.py), pooled, moved
-- together once a frame and only while they move, on the match's own time: a pause holds them where they are.
-- EquipmentTricksController's CrystalPull says when.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local codeKit = require(script.Parent.codeKit)
local fxBudget = require(script.Parent.fxBudget)
local fxPaint = require(script.Parent.fxPaint)
local kitLayers = require(script.Parent.kitLayers)
local lookPaint = require(script.Parent.lookPaint)
local looseParts = require(script.Parent.looseParts)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local PULL = TricksCore.TRICKS.CrystalPull
local MODEL = "HeartCrystals"
local KINDS = table.freeze({ "Spear", "Twins", "Clump" })
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local range = NumberRange.new
local SPRITES = codeKit.Sprites
local numbers, ramp = codeKit.Numbers, codeKit.Ramp

local HOT = Color3.fromRGB(246, 255, 216)
local GREEN = Color3.fromRGB(120, 236, 94)
local DEEP = Color3.fromRGB(36, 174, 76)
local DARK = Color3.fromRGB(14, 66, 58)
local DUST = Color3.fromRGB(196, 184, 160)
local DUST_DEEP = Color3.fromRGB(120, 108, 92)
-- What a painted heart's colour takes the place of.
local KEY = Color3.fromRGB(75, 208, 106)

local Tune = table.freeze({
	-- Out of the floor: up over RISE, OVER of its height too far, and settled SETTLE later; leaning up to LEAN.
	RISE = 0.11,
	OVER = 0.16,
	SETTLE = 0.22,
	LEAN = math.rad(9),
	-- Sinking: this long, this far down (studs).
	SINK = 0.4,
	SINK_DOWN = 3.2,
	-- Torn out: jerked up POP studs over POP_SECONDS, then risen to HIGH and turned on its wearer by the end of the
	-- wind-up, shaking up to SHAKE studs; a ribbon behind it in the air, SPIN turns a second.
	POP_SECONDS = 0.09,
	POP = 0.55,
	HIGH = 1.9,
	SHAKE = 0.09,
	SPIN = 2.2,
	TRAIL_LIFE = 0.22,
	-- Splinters shed every SHED studs of its way.
	SHED = 7,
	-- The glow of a stone (its mask's strength): standing, as it comes up, shaking loose at the end of the wind-up, in
	-- the air. Written in steps, which standing is one of.
	GLOW = 1.6,
	GLOW_BORN = 7,
	GLOW_TORN = 6,
	GLOW_FLY = 4.5,
	GLOW_COOLS = 0.5,
	GLOW_STEP = 0.4,
	-- Its middle over its foot, of its height.
	MIDDLE = 0.5,
	-- A painted stone's texture is drawn this many times its size (lookPaint).
	PAINT_SCALE = 2,
	-- The breath in is drawn from this far (its speed by its life).
	GATHER = 2.9,
	-- In first person what goes into the heart is thrown this small, or it hides the screen.
	CLOSE = 0.35,
	-- The most of them standing at once, everybody's: a full squad's forty and a few going.
	MOST = 48,
})

-- What each burst throws, by layer.
local STAND = table.freeze({ Core = range(1), Pixels = range(4, 6), Splinters = range(4, 6), Dust = range(2, 3) })
local TORN = table.freeze({ Core = range(1), Pixels = range(2, 3), Splinters = range(3, 4), Dust = range(2, 3) })
local SHED = table.freeze({ Splinters = range(2, 3) })
local GATHER = table.freeze({ Pixels = range(1) })
local ARRIVE = table.freeze({ Core = range(1), Bars = range(2, 3), Pixels = range(3, 5) })
local HOME = table.freeze({
	Core = range(1),
	Glow = range(1),
	Bars = range(13, 17),
	Chunks = range(11, 15),
	Shade = range(5, 7),
	Embers = range(8, 11),
})

local kit = codeKit.New("HeartCrystalFx", {
	-- One coming up: a hot heart, splinters thrown up and falling, a little of the floor.
	Stand = function(layer)
		layer("Core", SPRITES.BLOCK, function(emitter)
			emitter.Lifetime = NumberRange.new(0.07, 0.09)
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers({ 0, 2.6, 1, 0.3 })
			emitter.Color = ramp(HOT, GREEN)
			emitter.LightEmission = 1
			emitter.Brightness = 1.6
			emitter.ZOffset = 1
		end)
		layer("Pixels", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(50, 50)
			emitter.Lifetime = NumberRange.new(0.28, 0.5)
			emitter.Speed = NumberRange.new(10, 22)
			emitter.Drag = 5
			emitter.Acceleration = Vector3.new(0, 4, 0)
			emitter.Size = numbers({ 0, 0.4, 0.25, 0.85, 0.7, 0.65, 1, 0 })
			emitter.Color = ramp(HOT, GREEN, DEEP, DARK)
			emitter.LightEmission = 0.45
			emitter.Brightness = 1.4
		end)
		layer("Splinters", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(38, 38)
			emitter.Lifetime = NumberRange.new(0.5, 0.75)
			emitter.Speed = NumberRange.new(16, 30)
			emitter.Acceleration = Vector3.new(0, -74, 0)
			emitter.Size = numbers({ 0, 0.42, 0.8, 0.32, 1, 0 })
			emitter.Color = ramp(HOT, GREEN, DEEP)
			emitter.LightEmission = 0.3
			emitter.Brightness = 1.3
		end)
		layer("Dust", SPRITES.PUFF, function(emitter)
			emitter.SpreadAngle = Vector2.new(75, 75)
			emitter.Lifetime = NumberRange.new(0.4, 0.65)
			emitter.Speed = NumberRange.new(4, 9)
			emitter.Drag = 5
			emitter.Size = numbers({ 0, 0.6, 0.3, 1.3, 1, 1.9 })
			emitter.Transparency = numbers({ 0, 0.2, 0.6, 0.5, 1, 1 })
			emitter.Color = ramp(DUST, DUST_DEEP)
			emitter.LightEmission = 0
		end)
	end,
	-- A splinter shed on its way home.
	Shed = function(layer)
		layer("Splinters", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(70, 70)
			emitter.Lifetime = NumberRange.new(0.3, 0.55)
			emitter.Speed = NumberRange.new(4, 13)
			emitter.Acceleration = Vector3.new(0, -40, 0)
			emitter.Size = numbers({ 0, 0.6, 0.7, 0.45, 1, 0 })
			emitter.Color = ramp(HOT, GREEN, DEEP, DARK)
			emitter.LightEmission = 0.45
			emitter.Brightness = 1.4
		end)
	end,
	-- The wearer's breath in as they shake loose: light drawn to the heart, thrown at it from round it (Gather).
	Gather = function(layer)
		layer("Pixels", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(4, 4)
			emitter.Lifetime = NumberRange.new(0.26, 0.3)
			emitter.Speed = NumberRange.new(10, 11)
			emitter.Size = numbers({ 0, 0, 0.3, 0.5, 1, 0.1 })
			emitter.Color = ramp(DEEP, GREEN, HOT)
			emitter.LightEmission = 0.5
			emitter.Brightness = 1.4
		end)
	end,
	-- One gone into the heart.
	Arrive = function(layer)
		layer("Core", SPRITES.BLOCK, function(emitter)
			emitter.Lifetime = NumberRange.new(0.06, 0.08)
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers({ 0, 2.4, 1, 0.3 })
			emitter.Color = ramp(HOT, GREEN)
			emitter.LightEmission = 1
			emitter.Brightness = 1.6
			emitter.ZOffset = 1
		end)
		layer("Bars", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(80, 80)
			emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
			emitter.Squash = numbers({ 0, -3, 1, -1.4 })
			emitter.Lifetime = NumberRange.new(0.1, 0.15)
			emitter.Speed = NumberRange.new(34, 60)
			emitter.Drag = 6
			emitter.Size = numbers({ 0, 0.7, 1, 0.2 })
			emitter.Color = ramp(HOT, GREEN, DEEP)
			emitter.LightEmission = 1
			emitter.Brightness = 1.7
		end)
		layer("Pixels", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(85, 85)
			emitter.Lifetime = NumberRange.new(0.25, 0.45)
			emitter.Speed = NumberRange.new(12, 26)
			emitter.Drag = 5
			emitter.Size = numbers({ 0, 0.45, 0.25, 0.9, 0.7, 0.7, 1, 0 })
			emitter.Color = ramp(HOT, GREEN, DEEP, DARK)
			emitter.LightEmission = 0.45
			emitter.Brightness = 1.4
		end)
	end,
	-- The last of them home: the whole heart answers. On the body, never on the floor: it hurts nobody.
	Home = function(layer)
		layer("Core", SPRITES.BLOCK, function(emitter)
			emitter.Lifetime = NumberRange.new(0.09, 0.12)
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers({ 0, 6, 0.4, 3.4, 1, 0.5 })
			emitter.Color = ramp(HOT, GREEN)
			emitter.LightEmission = 1
			emitter.Brightness = 1.6
			emitter.ZOffset = 1.5
		end)
		layer("Glow", SPRITES.SOFT, function(emitter)
			emitter.Lifetime = NumberRange.new(0.35, 0.45)
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers({ 0, 8, 0.4, 11, 1, 12 })
			emitter.Transparency = numbers({ 0, 0.5, 0.5, 0.75, 1, 1 })
			emitter.Color = ramp(GREEN, DEEP)
			emitter.LightEmission = 1
			emitter.ZOffset = -0.5
		end)
		layer("Bars", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(85, 85)
			emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
			emitter.Squash = numbers({ 0, -3.2, 1, -1.4 })
			emitter.Lifetime = NumberRange.new(0.14, 0.22)
			emitter.Speed = NumberRange.new(60, 95)
			emitter.Drag = 6
			emitter.Size = numbers({ 0, 1.05, 1, 0.3 })
			emitter.Color = ramp(HOT, GREEN, DEEP)
			emitter.LightEmission = 1
			emitter.Brightness = 1.8
		end)
		layer("Chunks", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(80, 80)
			emitter.Lifetime = NumberRange.new(0.45, 0.75)
			emitter.Speed = NumberRange.new(14, 34)
			emitter.Drag = 4.5
			emitter.Acceleration = Vector3.new(0, 4, 0)
			emitter.Size = numbers({ 0, 0.7, 0.2, 1.6, 0.65, 1.3, 1, 0 })
			emitter.Color = ramp(HOT, GREEN, DEEP, DARK)
			emitter.LightEmission = 0.4
			emitter.Brightness = 1.35
		end)
		layer("Shade", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(80, 80)
			emitter.Lifetime = NumberRange.new(0.5, 0.8)
			emitter.Speed = NumberRange.new(10, 26)
			emitter.Drag = 4.5
			emitter.Size = numbers({ 0, 0.5, 0.25, 1.1, 0.75, 0.9, 1, 0 })
			emitter.Color = ramp(DEEP, DARK)
			emitter.LightEmission = 0
		end)
		layer("Embers", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(70, 70)
			emitter.Lifetime = NumberRange.new(0.8, 1.4)
			emitter.Speed = NumberRange.new(4, 12)
			emitter.Drag = 2.5
			emitter.Acceleration = Vector3.new(0, 5, 0)
			emitter.Size = numbers({ 0, 0.36, 0.7, 0.28, 1, 0 })
			emitter.Color = ramp(HOT, GREEN, DEEP)
			emitter.LightEmission = 0.7
		end)
	end,
})

type TKind = "Rise" | "Stand" | "Sink" | "Loose" | "Fly"
type TStone = {
	Name: string,
	Part: MeshPart,
	Trail: Trail,
	-- Takes a frame of its foot on the floor to its part's own.
	Offset: CFrame,
	High: number,
	Glow: number,
	Owner: any,
	Kind: TKind,
	-- The clock this kind began.
	At: number,
	-- Its foot as it stands in the floor, turned and leaning.
	Foot: CFrame,
	Phase: number,
	Paint: fxPaint.TPaint?,
	-- Pulled: where it flies to (nil: the body gone, and it goes on to where that last was), when and in how long, how
	-- far it had flown when it last shed, and what is told as it gets there.
	Home: () -> Vector3?,
	LastHome: Vector3,
	LeavesAt: number,
	Seconds: number,
	Shed: number,
	Arrived: (at: Vector3) -> (),
}

local heartCrystalFx = {}

local free: { [string]: { TStone } } = {}
local stones: { TStone } = {}
local built = 0
local lastKind = 0
local clock = 0
local random = Random.new()
local batch = looseParts.NewBatch()

-- The match's time as these run on it.
function heartCrystalFx.Clock(): number
	return clock
end

-- What one leaves behind it in the air: a ribbon going dark along its life.
local function newTrail(part: BasePart): Trail
	local left, right = Instance.new("Attachment"), Instance.new("Attachment")
	left.Position = Vector3.new(-0.42, 0, 0)
	right.Position = Vector3.new(0.42, 0, 0)
	left.Parent = part
	right.Parent = part
	local trail = Instance.new("Trail")
	trail.Attachment0 = left
	trail.Attachment1 = right
	trail.Lifetime = Tune.TRAIL_LIFE
	trail.MinLength = 0.3
	trail.FaceCamera = true
	trail.LightInfluence = 0
	trail.LightEmission = 0.45
	trail.Brightness = 1.3
	trail.Color = ramp(Color3.fromRGB(190, 255, 150), GREEN, DEEP, DARK)
	trail.Transparency = numbers({ 0, 0.15, 0.6, 0.45, 1, 1 })
	trail.WidthScale = NumberSequence.new(1, 0.1)
	trail.Enabled = false
	trail.Parent = part
	return trail
end

local function nowhere(): Vector3?
	return nil
end

local function build(name: string): TStone?
	if built >= Tune.MOST then return nil end
	local part, offset = looseParts.Copy(MODEL, name)
	if not part then return nil end
	built += 1
	return {
		Name = name,
		Part = part,
		Trail = newTrail(part),
		Offset = offset,
		High = part.Size.Y,
		Glow = -1,
		Owner = nil,
		Kind = "Stand",
		At = 0,
		Foot = CFrame.identity,
		Phase = 0,
		Paint = nil,
		Home = nowhere,
		LastHome = Vector3.zero,
		LeavesAt = 0,
		Seconds = 0,
		Shed = 0,
		Arrived = nowhere :: any,
	}
end

local function take(): TStone?
	-- Never two alike one after the other.
	lastKind = (lastKind + random:NextInteger(0, #KINDS - 2)) % #KINDS + 1
	local name = KINDS[lastKind]
	local list = free[name]
	return if list and #list > 0 then table.remove(list) else build(name)
end

local function give(stone: TStone)
	stone.Trail.Enabled = false
	stone.Owner = nil
	looseParts.Move(batch, stone.Part, looseParts.PARK)
	local list = free[stone.Name]
	if not list then
		list = {}
		free[stone.Name] = list
	end
	list[#list + 1] = stone
end

-- `foot`: where its foot is, its +Y up its length.
local function place(stone: TStone, foot: CFrame)
	looseParts.Move(batch, stone.Part, foot * stone.Offset)
end

local function setGlow(stone: TStone, level: number)
	local stepped = math.round(level / Tune.GLOW_STEP)
	if stepped == stone.Glow then return end
	stone.Glow = stepped
	-- Asked for each time: a painted stone wears another appearance.
	local surface = stone.Part:FindFirstChildOfClass("SurfaceAppearance")
	if surface then surface.EmissiveStrength = stepped * Tune.GLOW_STEP end
end

local function begin(stone: TStone, kind: TKind)
	stone.Kind = kind
	stone.At = clock
end

local function burstPainted(stone: TStone, name: string, counts: codeKit.TCounts, at: Vector3)
	kitLayers.Painted(kit, stone.Paint, function()
		codeKit.Burst(kit, name, counts, at)
	end)
end

-- Runs `run` (this kit's calls for one wearer) in `color`'s family instead of the heart's green (nil: its own).
function heartCrystalFx.Painted(color: Color3?, run: () -> ())
	codeKit.Painted(kit, KEY, color, run)
end

-- A crystal bursts out of the floor at `at`, `owner`'s, wearing `paints` (its heart's colour slots, nil for its own).
function heartCrystalFx.Stand(owner: any, at: Vector3, paints: { ColorsCore.TPaint }?)
	local stone = take()
	if not stone then return end
	begin(stone, "Rise")
	stone.Owner = owner
	stone.Foot = CFrame.new(at)
		* CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)
		* CFrame.Angles(random:NextNumber(-Tune.LEAN, Tune.LEAN), 0, random:NextNumber(-Tune.LEAN, Tune.LEAN))
	stone.Phase = random:NextNumber(0, 2 * math.pi)
	stone.Paint = kit.Paint
	fxPaint.Apply(stone.Trail, kit.Paint)
	if lookPaint.CanPaint(MODEL) then
		lookPaint.Paint({ stone.Part }, MODEL, paints or {}, Tune.PAINT_SCALE)
		-- Another appearance, at a glow of its own.
		stone.Glow = -1
	end
	stones[#stones + 1] = stone
	codeKit.Burst(kit, "Stand", STAND, at + UP * 0.5)
end

-- The one of `owner`'s standing nearest `at` sinks back.
function heartCrystalFx.Sink(owner: any, at: Vector3)
	local best, found = math.huge, nil
	for _, stone in stones do
		if stone.Owner ~= owner or (stone.Kind ~= "Stand" and stone.Kind ~= "Rise") then continue end
		local away = (stone.Foot.Position - at).Magnitude
		if away < best then
			best, found = away, stone
		end
	end
	if found then begin(found, "Sink") end
end

-- Every one of `owner`'s sinks where it is; one torn out already is simply gone.
function heartCrystalFx.SinkAll(owner: any)
	for index = #stones, 1, -1 do
		local stone = stones[index]
		if stone.Owner ~= owner or stone.Kind == "Sink" then continue end
		if stone.Kind == "Fly" or stone.Kind == "Loose" then
			table.remove(stones, index)
			give(stone)
		else
			begin(stone, "Sink")
		end
	end
end

-- Every one of `owner`'s is torn out and flies to `home`, `arrived` told of each with how many are still to come.
-- Returns when the last of them is home, on Clock; nil with none.
function heartCrystalFx.Pull(owner: any, home: () -> Vector3?, arrived: (at: Vector3, left: number) -> ()): number?
	local target = home()
	local left = 0
	local homeAt: number? = nil
	local function landed(at: Vector3)
		left -= 1
		arrived(at, left)
	end
	for _, stone in stones do
		if stone.Owner ~= owner or stone.Kind == "Sink" then continue end
		local foot = stone.Foot.Position
		begin(stone, "Loose")
		stone.Home = home
		stone.LastHome = target or foot
		stone.LeavesAt = clock + PULL.WINDUP + left * PULL.STAGGER
		stone.Seconds = TricksCore.PullSeconds(((stone.LastHome - foot) * FLAT).Magnitude)
		homeAt = math.max(homeAt or 0, stone.LeavesAt + stone.Seconds)
		stone.Shed = 0
		stone.Arrived = landed
		left += 1
		burstPainted(stone, "Stand", TORN, foot + UP * 0.4)
	end

	return homeAt
end

-- A grain of light drawn into the heart at `at` from somewhere round it.
function heartCrystalFx.Gather(at: Vector3)
	local out = random:NextUnitVector()
	codeKit.Burst(kit, "Gather", GATHER, at + out * Tune.GATHER, -out)
end

-- One goes into the heart at `at`, or the last one does (`isLast`).
function heartCrystalFx.Arrive(at: Vector3, isLast: boolean, isClose: boolean)
	local size = if isClose then Tune.CLOSE else 1
	if isLast then
		codeKit.Burst(kit, "Home", HOME, at, nil, size)
	else
		codeKit.Burst(kit, "Arrive", ARRIVE, at, nil, size)
	end
end

local function smooth(u: number): number
	local x = math.clamp(u, 0, 1)
	return x * x * (3 - 2 * x)
end

-- How far out of the floor one is `age` seconds after it broke through (0 under it, 1 standing).
local function risen(age: number): number
	if age < Tune.RISE then
		local u = age / Tune.RISE
		return (1 + Tune.OVER) * (1 - (1 - u) * (1 - u))
	end
	local u = math.min((age - Tune.RISE) / Tune.SETTLE, 1)
	return 1 + Tune.OVER * (1 - u) * (1 - u) * math.cos(u * 2.2 * math.pi)
end

-- `stone` with its middle at `at` and its point along `way`, turned `spin` about it.
local function aim(stone: TStone, at: Vector3, way: Vector3, spin: number)
	local side = way:Cross(if math.abs(way.Y) > 0.95 then Vector3.xAxis else UP).Unit
	place(
		stone,
		CFrame.fromMatrix(at, side, way) * CFrame.Angles(0, spin, 0) * CFrame.new(0, -stone.High * Tune.MIDDLE, 0)
	)
end

-- Where its middle is as it stands: what turns and flies.
local function middleOf(stone: TStone): Vector3
	return stone.Foot * Vector3.new(0, stone.High * Tune.MIDDLE, 0)
end

local function stepRise(stone: TStone, age: number)
	place(stone, stone.Foot * CFrame.new(0, (risen(age) - 1) * stone.High, 0))
	setGlow(stone, Tune.GLOW_BORN + (Tune.GLOW - Tune.GLOW_BORN) * smooth(age / Tune.GLOW_COOLS))
	-- Settled and cooled, nothing of it is written until it is pulled or sinks.
	if age >= math.max(Tune.RISE + Tune.SETTLE, Tune.GLOW_COOLS) then stone.Kind = "Stand" end
end

local function stepLoose(stone: TStone, age: number, home: Vector3)
	local u = math.min(age / PULL.WINDUP, 1)
	local popped = Tune.POP * math.sin(math.min(age / Tune.POP_SECONDS, 1) * math.pi / 2)
	local lift = popped + (Tune.HIGH - Tune.POP) * smooth((u - 0.1) / 0.9)
	local shake = Vector3.new(
		math.sin(clock * 71 + stone.Phase),
		math.sin(clock * 83 + stone.Phase * 2),
		math.cos(clock * 77 + stone.Phase)
	) * (Tune.SHAKE * (0.35 + 0.65 * u))
	local at = middleOf(stone) + UP * lift + shake
	local toward = home - at
	local way = if toward.Magnitude > 0.1 then toward.Unit else UP
	local pointing = stone.Foot.UpVector:Lerp(way, smooth((u - 0.2) / 0.75))
	aim(stone, at, if pointing.Magnitude > 0.05 then pointing.Unit else way, stone.Phase)
	setGlow(stone, Tune.GLOW + (Tune.GLOW_TORN - Tune.GLOW) * u * u)
	if clock < stone.LeavesAt then return end

	stone.Kind = "Fly"
	stone.Trail:Clear()
	stone.Trail.Enabled = fxBudget.Share() > 0.4
end

-- True once it is home.
local function stepFly(stone: TStone, home: Vector3): boolean
	local flying = clock - stone.LeavesAt
	local u = math.min(flying / stone.Seconds, 1)
	local eased = TricksCore.PullEase(u)
	local from = middleOf(stone) + UP * Tune.HIGH
	local at = from:Lerp(home, eased)
	local left = home - at
	aim(
		stone,
		at,
		if left.Magnitude > 0.2 then left.Unit else (home - from + UP * 0.01).Unit,
		stone.Phase + flying * Tune.SPIN * 2 * math.pi
	)
	setGlow(stone, Tune.GLOW_FLY)

	local flown = eased * (home - from).Magnitude
	if flown - stone.Shed >= Tune.SHED then
		stone.Shed = flown
		burstPainted(stone, "Shed", SHED, at)
	end
	if u < 1 then return false end

	kitLayers.Painted(kit, stone.Paint, function()
		stone.Arrived(home)
	end)
	return true
end

-- One frame of a stone; true once it is done with.
local function step(stone: TStone): boolean
	if stone.Kind == "Stand" then return false end
	local age = clock - stone.At
	if stone.Kind == "Rise" then
		stepRise(stone, age)
		return false
	elseif stone.Kind == "Sink" then
		local u = math.min(age / Tune.SINK, 1)
		place(stone, stone.Foot * CFrame.new(0, -Tune.SINK_DOWN * u * u, 0))
		return u >= 1
	end

	local home = stone.Home() or stone.LastHome
	stone.LastHome = home
	if stone.Kind == "Loose" then stepLoose(stone, age, home) end
	return stone.Kind == "Fly" and stepFly(stone, home)
end

-- Once a frame.
function heartCrystalFx.Step(dt: number)
	clock += dt * TimeCore.TimeScale
	kitLayers.SetTimeScale(kit, TimeCore.TimeScale)
	for index = #stones, 1, -1 do
		local stone = stones[index]
		if not step(stone) then continue end
		table.remove(stones, index)
		give(stone)
	end
	looseParts.Flush(batch)
	kitLayers.EndFrame(kit)
end

return heartCrystalFx
