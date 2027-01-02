-- What the Slime's abilities are drawn with (slimeBallFx, bouncePadFx): its kit's bursts, its jellies (a still model
-- squashed and stretched whole), the fat drops that land, stick and dry, its light, and the floor under it all. Stepped by
-- whoever draws with it, each frame (Begin, End). The look is Assets/effects/slime's (README.md there), the models
-- slimeModels': one the place lacks draws nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.burstLayers)
local floorMap = require(script.Parent.floorMap)
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local fxBudget = require(script.Parent.fxBudget)
local fxLater = require(script.Parent.fxLater)
local heldFx = require(script.Parent.heldFx)
local kitLayers = require(script.Parent.kitLayers)
local motorParts = require(script.Parent.motorParts)
local slimeModels = require(script.Parent.slimeModels)
local springStep = require(script.Parent.springStep)
local worldParams = require(script.Parent.worldParams)

local slimeFx = {}

local UP = Vector3.yAxis
local TAU = 2 * math.pi
local PARK = CFrame.new(0, -420, 0)

export type TCounts = { [string]: NumberRange }

local Tune = table.freeze({
	-- In first person over a pad the burst is round the eye itself: nearer than this only so much of it is thrown (what
	-- lies on the floor whole), and no fat drops, which fill the lens.
	EYE = 8,
	EYE_SHARE = 0.1,
	-- A jelly's Size is written only as it passes another of these steps (a share of its own size).
	SIZE_STEP = 0.035,
	-- Fat drops: thrown pieces of jelly that fall, slap flat, wobble there and dry. How many at the norm, how far from the
	-- camera they are still thrown, how they fall, how flat they lie, how the wobble rings and dies, how long they stick,
	-- how long they take to dry away.
	GLOBS = 44,
	GLOB_RANGE = 130,
	GLOB_FALL = 105,
	GLOB_LIFE = 3,
	GLOB_FLAT = 0.3,
	GLOB_RING = 26,
	GLOB_DAMP = 7,
	GLOB_STICKS = NumberRange.new(0.5, 1),
	GLOB_DRIES = 0.35,
	-- A drop's size is written in steps of this much of a stud.
	GLOB_STEP = 0.05,
	-- The floor is looked for from LOOK_UP over a point, LOOK_DOWN down.
	LOOK_UP = 3,
	LOOK_DOWN = 40,
	-- Shapes out at once at the norm (a tier's share of them), and how far from the camera one still stands.
	SHAPES = 20,
	SHAPE_RANGE = 150,
	-- The crown: up over UP on a spring that goes over, held, then it sinks back into the floor over SINK, wider as it goes.
	CROWN_OMEGA = 26,
	CROWN_DAMP = 0.42,
	CROWN_HOLD = 0.26,
	CROWN_SINK = 0.3,
	CROWN_WIDER = 0.16,
	-- The splash on a head: slapped flat, wobbling on it, and from SLIDES sliding down off it, thinner, gone at LIFE.
	CAP_LIFE = 0.62,
	CAP_SLIDES = 0.3,
	CAP_DOWN = 3.4,
	CAP_OMEGA = 34,
	CAP_DAMP = 0.2,
	-- The puddles on the floor: how many at once by tier, none within NEAR of one younger than FRESH.
	PUDDLES = table.freeze({ 10, 18, 30 }),
	PUDDLE_LIFE = 2.2,
	PUDDLE_NEAR = 2.6,
	PUDDLE_FRESH = 1.1,
	LIGHT = Color3.fromRGB(110, 226, 255),
	LIGHT_PEAK = 0.4,
	LIGHT_RANGE = 22,
	LIGHT_SECONDS = 0.28,
	LIGHT_REACH = 110,
	LIGHT_UP = 2.5,
})

-- What lies flat on the floor: never thinned for the eye.
local LYING = table.freeze({
	Lip = true,
	Puddle1 = true,
	Puddle2 = true,
	Puddle3 = true,
	Puddle4 = true,
})

-- ================================================================ The clock and the kit

local kit = heldFx.Kit(kitLayers.New(LYING))
local laters: fxLater.TCalls = {}
local random = Random.new()
local clock = 0
-- Who draws with this (Join), and how many of them have begun and ended this frame.
local joined, begun, ended = 0, 0, 0

-- The clock every Slime effect is timed on: the match's own, so a pause and a slow motion hold them.
function slimeFx.Now(): number
	return clock
end

function slimeFx.Later(seconds: number, run: () -> ())
	fxLater.Add(laters, clock + seconds, run)
end

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild("SlimeFx") else nil
	kit.Templates = folder
	return folder
end

-- Template `name` thrown at `at` (+Y along `up`), grown `size`, each layer's count `more` times its roll.
function slimeFx.Burst(name: string, counts: TCounts, at: Vector3, up: Vector3?, size: number?, more: number?)
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	local isByEye = slimeFx.Away(at) < Tune.EYE
	for layer, range in counts do
		local count = burstLayers.Roll(range) * (more or 1)
		if isByEye and not LYING[layer] then
			count *= Tune.EYE_SHARE
		end
		-- Rounded by chance, so a share of one is still thrown now and then.
		burstLayers.Emit(layers, layer, math.floor(count + random:NextNumber()))
	end
end

-- A template's own stages, one after another from now.
function slimeFx.Staged(
	name: string,
	stages: { { At: number, Layers: TCounts } },
	at: Vector3,
	up: Vector3?,
	size: number?,
	more: number?
)
	for _, stage in stages do
		if stage.At <= 0 then
			slimeFx.Burst(name, stage.Layers, at, up, size, more)
			continue
		end
		slimeFx.Later(stage.At, function()
			slimeFx.Burst(name, stage.Layers, at, up, size, more)
		end)
	end
end

-- The floor under `at`, or `at` itself over none.
function slimeFx.Floor(at: Vector3): Vector3
	local floor = floorMap.Under(at + UP * Tune.LOOK_UP, Tune.LOOK_UP + Tune.LOOK_DOWN, worldParams())
	return floor or at
end

function slimeFx.Away(at: Vector3): number
	return (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
end

-- ================================================================ The light

local light: PointLight? = nil
local lightHolder: Attachment? = nil
local lightFrom, lightPeak = -math.huge, 0

-- The slime's own light over `at` for a moment.
function slimeFx.Flash(at: Vector3, strength: number)
	if slimeFx.Away(at) > Tune.LIGHT_REACH then return end
	local made, holder = light, lightHolder
	if not made or not holder then
		holder = Instance.new("Attachment")
		holder.Name = "SlimeLight"
		holder.Parent = Workspace.Terrain
		made = Instance.new("PointLight")
		made.Shadows = false
		made.Color = Tune.LIGHT
		made.Parent = holder
		light, lightHolder = made, holder
	end
	holder.WorldPosition = at + UP * Tune.LIGHT_UP
	made.Range = Tune.LIGHT_RANGE * math.max(strength, 0.6)
	made.Brightness = Tune.LIGHT_PEAK * strength
	made.Enabled = true
	lightFrom, lightPeak = clock, Tune.LIGHT_PEAK * strength
end

local function stepLight()
	local made = light
	if not made or lightPeak <= 0 then return end
	local left = 1 - (clock - lightFrom) / Tune.LIGHT_SECONDS
	if left <= 0 then
		lightPeak = 0
		made.Enabled = false
		return
	end
	made.Brightness = lightPeak * left * left
end

-- ================================================================ Jellies

export type TJelly = {
	Name: string,
	Parts: { BasePart },
	-- Each part's place off the jelly's middle and its Size, at the model's own size.
	Offsets: { CFrame },
	Sizes: { Vector3 },
	Frames: { CFrame },
	-- Its height at the model's own size.
	Tall: number,
	Written: Vector3,
}

local spares: { [string]: { TJelly } } = {}
local folder: Folder? = nil

-- Where the jellies stand in the world.
function slimeFx.Folder(): Folder
	local made = folder
	if made and made.Parent then return made end
	local new = Instance.new("Folder")
	new.Name = "SlimeFx"
	new.Parent = Workspace
	folder = new
	return new
end

-- A jelly of model `name`, out of sight until it is posed; nil without the model.
function slimeFx.Take(name: string): TJelly?
	local waiting = spares[name]
	local spare = if waiting then table.remove(waiting) else nil
	if spare then return spare end
	local model = slimeModels.Clone(name)
	if not model then return nil end

	local box, size = model:GetBoundingBox()
	-- About its middle, facing as the model does (-Z).
	local middle = CFrame.new(box.Position) * model:GetPivot().Rotation
	local jelly: TJelly = {
		Name = name,
		Parts = {},
		Offsets = {},
		Sizes = {},
		Frames = {},
		Tall = size.Y,
		Written = Vector3.one,
	}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		table.insert(jelly.Parts, part)
		table.insert(jelly.Offsets, middle:ToObjectSpace(part.CFrame))
		table.insert(jelly.Sizes, part.Size)
		table.insert(jelly.Frames, PARK)
	end
	model:PivotTo(PARK)
	model.Parent = slimeFx.Folder()
	return jelly
end

function slimeFx.Give(jelly: TJelly?)
	if not jelly then return end
	for index in jelly.Parts do
		jelly.Frames[index] = PARK
	end
	Workspace:BulkMoveTo(jelly.Parts, jelly.Frames, Enum.BulkMoveMode.FireCFrameChanged)
	local waiting = spares[jelly.Name]
	if not waiting then
		waiting = {}
		spares[jelly.Name] = waiting
	end
	table.insert(waiting, jelly)
end

local function stepped(value: number): number
	return math.max(math.round(value / Tune.SIZE_STEP) * Tune.SIZE_STEP, Tune.SIZE_STEP)
end

-- `jelly` with its middle at `frame`, `tall` studs tall, stretched by `stretch` along its own axes.
function slimeFx.Pose(jelly: TJelly, frame: CFrame, tall: number, stretch: Vector3)
	local grown = tall / jelly.Tall
	local want = stretch * grown
	local size = Vector3.new(stepped(want.X), stepped(want.Y), stepped(want.Z))
	local isResized = size ~= jelly.Written
	if isResized then jelly.Written = size end
	for index, part in jelly.Parts do
		local offset = jelly.Offsets[index]
		jelly.Frames[index] = frame * CFrame.new(offset.Position * size) * offset.Rotation
		if isResized then part.Size = jelly.Sizes[index] * size end
	end
	Workspace:BulkMoveTo(jelly.Parts, jelly.Frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- A stretch of `amount` along Z that keeps the jelly's bulk (under 1 it is squashed there), and along Y.
function slimeFx.Along(amount: number): Vector3
	local wide = 1 / math.sqrt(amount)
	return Vector3.new(wide, wide, amount)
end

function slimeFx.Upright(amount: number): Vector3
	local wide = 1 / math.sqrt(amount)
	return Vector3.new(wide, amount, wide)
end

-- ================================================================ Fat drops

type TGlob = {
	Mover: motorParts.TMover,
	At: Vector3,
	Velocity: Vector3,
	-- How it is turned about its own up once it lies.
	Turn: CFrame,
	Size: number,
	Floor: number,
	BornAt: number,
	-- When it slapped onto the floor (nil in the air), and how long it sticks there.
	StuckAt: number?,
	Sticks: number,
	Written: Vector3,
}

-- From a drop's foot to its middle, of its height (Assets/effects/slime/shapes/shapes.json: Drop).
local GLOB_FOOT = 0.45

local pool = motorParts.NewPool("SlimeGlobs", Tune.GLOBS * 2)
local globs: { TGlob } = {}
local globTemplates: { BasePart } = {}

local function globParts(): { BasePart }
	if #globTemplates > 0 and globTemplates[1].Parent then return globTemplates end
	table.clear(globTemplates)
	local kitFolder = templates()
	local found = if kitFolder then kitFolder:FindFirstChild("Globs") else nil
	if not found then return globTemplates end
	for _, child in found:GetChildren() do
		if child:IsA("BasePart") then table.insert(globTemplates, child) end
	end
	return globTemplates
end

local function sizeGlob(glob: TGlob, size: Vector3)
	local step = Tune.GLOB_STEP
	local written = Vector3.new(
		math.round(size.X / step),
		math.max(math.round(size.Y / step), 1),
		math.round(size.Z / step)
	) * step
	if written == glob.Written then return end
	glob.Written = written
	local mesh = glob.Mover.Mesh
	if mesh then mesh.Scale = written end
end

-- `count` fat drops of about `size` studs thrown from `at`, out at up to `out` and up at `lift` studs a second, along
-- `way` when it is given; they land on the floor at `floorY` (or as they find it).
function slimeFx.Globs(
	at: Vector3,
	count: number,
	size: number,
	out: number,
	lift: number,
	floorY: number,
	way: Vector3?
)
	local parts = globParts()
	local away = slimeFx.Away(at)
	if #parts == 0 or away < Tune.EYE or away > Tune.GLOB_RANGE * fxBudget.Scale() then return end
	local most = Tune.GLOBS * fxBudget.Share()
	local whole = math.floor(count * fxBudget.Share() + random:NextNumber())
	for _ = 1, whole do
		if #globs >= most then return end
		local mover = motorParts.Take(pool, parts[random:NextInteger(1, #parts)])
		if not mover then return end
		local angle = random:NextNumber(0, TAU)
		local side = Vector3.new(math.cos(angle), 0, math.sin(angle)) * out * random:NextNumber(0.35, 1)
		if way then side = side * 0.5 + way * out * random:NextNumber(0.4, 1) end
		local big = size * random:NextNumber(0.7, 1.2)
		local glob: TGlob = {
			Mover = mover,
			At = at,
			Velocity = side + UP * lift * random:NextNumber(0.7, 1.15),
			Turn = CFrame.Angles(0, random:NextNumber(0, TAU), 0),
			Size = big,
			Floor = floorY,
			BornAt = clock,
			StuckAt = nil,
			Sticks = random:NextNumber(Tune.GLOB_STICKS.Min, Tune.GLOB_STICKS.Max),
			Written = Vector3.zero,
		}
		sizeGlob(glob, Vector3.one * big)
		table.insert(globs, glob)
	end
end

-- One drop a frame on; false once it is dry.
local function stepGlob(glob: TGlob, dt: number): boolean
	local stuckAt = glob.StuckAt
	if not stuckAt then
		glob.Velocity -= UP * Tune.GLOB_FALL * dt
		glob.At += glob.Velocity * dt
		if clock - glob.BornAt > Tune.GLOB_LIFE then return false end
		if glob.At.Y > glob.Floor + glob.Size / 2 or glob.Velocity.Y > 0 then
			-- Drawn out along its way as it flies, its lit end up.
			local fast = math.clamp(glob.Velocity.Magnitude / 60, 0, 0.45)
			sizeGlob(glob, Vector3.new(1 - fast / 2, 1 + fast, 1 - fast / 2) * glob.Size)
			local way = if glob.Velocity.Y < 0 then -glob.Velocity else glob.Velocity
			glob.Mover.Joint.Transform = kitLayers.Aimed(glob.At, way)
			return true
		end
		glob.StuckAt = clock
		stuckAt = clock
	end

	local since = clock - (stuckAt :: number)
	local dry = math.clamp((since - glob.Sticks) / Tune.GLOB_DRIES, 0, 1)
	if dry >= 1 then return false end
	-- Flat at once, up through a little over, and rung down: jelly.
	local ring = math.cos(since * Tune.GLOB_RING) * math.exp(-since * Tune.GLOB_DAMP)
	local flat = Tune.GLOB_FLAT * (1 - 0.75 * ring)
	local wide = 1 / math.sqrt(math.max(flat, 0.08)) * 0.92
	local left = 1 - dry * dry
	sizeGlob(glob, Vector3.new(wide, flat, wide) * glob.Size * left)
	glob.Mover.Joint.Transform = glob.Turn + Vector3.new(glob.At.X, glob.Floor + glob.Written.Y * GLOB_FOOT, glob.At.Z)
	return true
end

local function stepGlobs(dt: number)
	if dt <= 0 then return end
	for index = #globs, 1, -1 do
		local glob = globs[index]
		if stepGlob(glob, dt) then continue end
		motorParts.Release(pool, glob.Mover)
		globs[index] = globs[#globs]
		globs[#globs] = nil
	end
end

-- ================================================================ Shapes of jelly

-- Each as made (Assets/effects/slime/shapes/shapes.json): its foot off its own middle, and what it is drawn for (the
-- crown's reach at its foot and its height, the splash's half width).
local SHAPES = table.freeze({
	Crown = table.freeze({ Foot = Vector3.new(0.45, 4.76, 0.23), Reach = 8, Tall = 10 }),
	Splash = table.freeze({ Foot = Vector3.new(-0.04, 2.9, 0.03), Reach = 3.4, Tall = 6 }),
	Cap = table.freeze({ Foot = Vector3.new(0, -0.13, 0), Reach = 1.6, Tall = 4.2 }),
})

type TShape = {
	Mover: motorParts.TMover,
	Kind: "Crown" | "Splash" | "Cap",
	-- Its foot's frame, or who says where the head it sits on is.
	Foot: CFrame,
	Head: (() -> CFrame?)?,
	Wide: number,
	Tall: number,
	BornAt: number,
	Grown: number,
	Speed: number,
	Written: Vector3,
}

local shapePool = motorParts.NewPool("SlimeShapes", Tune.SHAPES + 4)
local shapes: { TShape } = {}

local function stand(kind: "Crown" | "Splash" | "Cap", foot: CFrame, wide: number, tall: number, head: (() -> CFrame?)?)
	if #shapes >= math.max(math.floor(Tune.SHAPES * fxBudget.Share()), 5) then return end
	local away = slimeFx.Away(foot.Position)
	if away < Tune.EYE or away > Tune.SHAPE_RANGE then return end
	local kitFolder = templates()
	local folderOf = if kitFolder then kitFolder:FindFirstChild("Shapes") else nil
	local template = if folderOf then folderOf:FindFirstChild(kind) else nil
	if not template or not template:IsA("BasePart") then return end
	local mover = motorParts.Take(shapePool, template)
	if not mover then return end
	table.insert(shapes, {
		Mover = mover,
		Kind = kind,
		Foot = foot,
		Head = head,
		Wide = wide,
		Tall = tall,
		BornAt = clock,
		Grown = if kind ~= "Cap" then 0.1 else 0.3,
		Speed = 0,
		Written = Vector3.zero,
	})
end

-- A crown of jelly stands up out of the floor at `at`, its foot `reach` from its middle, `tall` studs, and sinks back: the
-- pad's own, or a body's small splash.
function slimeFx.Crown(kind: "Crown" | "Splash", at: Vector3, reach: number, tall: number)
	local made = SHAPES[kind]
	local turned = CFrame.new(at) * CFrame.Angles(0, random:NextNumber(0, TAU), 0)
	stand(kind, turned, reach / made.Reach, tall / made.Tall)
end

-- A splash of jelly wraps the head `head` says each frame (nil: it stays where it was), `size` times a crowd body's, and
-- slides off it.
function slimeFx.Cap(at: CFrame, size: number, head: () -> CFrame?)
	stand("Cap", at, size, size, head)
end

local function stepShape(shape: TShape, dt: number): boolean
	local since = clock - shape.BornAt
	local made = SHAPES[shape.Kind]
	local wide, tall, down = 1, 1, 0
	if shape.Kind ~= "Cap" then
		local sinks = Tune.CROWN_HOLD + 0.1
		shape.Grown, shape.Speed = springStep(shape.Grown, shape.Speed, 1, Tune.CROWN_OMEGA, Tune.CROWN_DAMP, dt)
		local sunk = math.clamp((since - sinks) / Tune.CROWN_SINK, 0, 1)
		if sunk >= 1 then return false end
		tall = math.max(shape.Grown, 0.05) * (1 - sunk * sunk)
		wide = 0.82 + 0.18 * math.min(shape.Grown, 1.2) + Tune.CROWN_WIDER * sunk
	else
		if since > Tune.CAP_LIFE then return false end
		shape.Grown, shape.Speed = springStep(shape.Grown, shape.Speed, 1, Tune.CAP_OMEGA, Tune.CAP_DAMP, dt)
		local slid = math.clamp((since - Tune.CAP_SLIDES) / (Tune.CAP_LIFE - Tune.CAP_SLIDES), 0, 1)
		local head = if shape.Head then shape.Head() else nil
		if head then shape.Foot = head end
		tall = math.max(shape.Grown, 0.2) * (1 - 0.55 * slid)
		wide = 1 / math.sqrt(math.max(shape.Grown, 0.45)) * (1 + 0.1 * slid) * (1 - 0.7 * slid ^ 4)
		down = Tune.CAP_DOWN * slid * slid * shape.Tall
	end
	local size = Vector3.new(stepped(wide * shape.Wide), stepped(tall * shape.Tall), stepped(wide * shape.Wide))
	local mesh = shape.Mover.Mesh
	if mesh and size ~= shape.Written then
		shape.Written = size
		mesh.Scale = size
	end
	shape.Mover.Joint.Transform = shape.Foot * CFrame.new(made.Foot * size - UP * down)
	return true
end

local function stepShapes(dt: number)
	if dt <= 0 then return end
	for index = #shapes, 1, -1 do
		if stepShape(shapes[index], dt) then continue end
		motorParts.Release(shapePool, shapes[index].Mover)
		table.remove(shapes, index)
	end
end

-- ================================================================ Puddles

local puddles: { { At: Vector3, From: number } } = {}
local PUDDLE: { TCounts } = table.freeze({
	table.freeze({ Puddle1 = NumberRange.new(1, 1) }),
	table.freeze({ Puddle2 = NumberRange.new(1, 1) }),
	table.freeze({ Puddle3 = NumberRange.new(1, 1) }),
	table.freeze({ Puddle4 = NumberRange.new(1, 1) }),
})
-- Which of the four was laid last: the next is another, so two side by side are never one stamp.
local lastPuddle = 0

-- The puddle of template `name` on the floor at `at`: one already wet there is enough, and a floor holds so many.
function slimeFx.Puddle(name: "Wet" | "Crash" | "Ring", at: Vector3, size: number)
	for index = #puddles, 1, -1 do
		local puddle = puddles[index]
		local age = clock - puddle.From
		if age > Tune.PUDDLE_LIFE then
			table.remove(puddles, index)
		elseif age < Tune.PUDDLE_FRESH and (puddle.At - at).Magnitude < Tune.PUDDLE_NEAR * size then
			return
		end
	end
	if #puddles >= Tune.PUDDLES[GraphicsQualityController.Tier()] then return end
	table.insert(puddles, { At = at, From = clock })
	lastPuddle = (lastPuddle + random:NextInteger(1, #PUDDLE - 1) - 1) % #PUDDLE + 1
	slimeFx.Burst(name, PUDDLE[lastPuddle], at + UP * (0.05 + 0.01 * (#puddles % 5)), UP, size)
end

-- Whoever draws with this says so once, as it loads.
function slimeFx.Join()
	joined += 1
end

-- A frame begins, `dt` seconds of the match on: the first to say so steps what is shared.
function slimeFx.Begin(dt: number)
	begun += 1
	if begun > 1 then return end
	clock += dt
	fxLater.Step(laters, clock)
	stepGlobs(dt)
	stepShapes(dt)
	stepLight()
end

-- Its drawer has thrown all it throws this frame: after the last of them every copy is free for the next.
function slimeFx.End()
	ended += 1
	if ended < joined then return end
	begun, ended = 0, 0
	kitLayers.EndFrame(kit)
end

return slimeFx
