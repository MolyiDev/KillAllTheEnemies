-- The Boulder Run's own look (boulderRunShow draws with it), in the house look (VFX.md 30, 51, 68): dust rolling off
-- under it and chips of the floor kicked up behind it as it rolls, harder the faster it goes, smoke gathering close
-- round its front and sides with its speed, embers trailing off its molten core at speed and smoke as it cracks; a
-- spray of dust and grit off its outer side as it skids round a turn;
-- a puff, grit and a hot pop where it flattens monsters; rock pulled in round it as it grows a step; a crash of grit,
-- sparks and chunks where it strikes a wall or a player; a slam into a wall (the floor at its foot broken, the wall's
-- stone thrown back), golden pixels circling over it while it is stunned, the dust it spins up waking and the kick as
-- it launches; the floor breaking open as it heaves up out of it, and its burst. Stud bricks of stone are thrown off it by thrownPieces. Built in code from the house sprites, no place
-- instance.
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local boulderRunPieces = require(script.Parent.boulderRunPieces)

local boulderRunFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
	PUFF = "rbxassetid://137289777881204",
})

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local DUST = Color3.fromRGB(176, 166, 150)
local Stone = table.freeze({
	Light = Color3.fromRGB(150, 142, 132),
	Hue = Color3.fromRGB(110, 104, 98),
	Deep = Color3.fromRGB(66, 62, 60),
})
local Fire = table.freeze({
	Pale = Color3.fromRGB(255, 240, 196),
	Hue = Color3.fromRGB(255, 160, 50),
	Deep = Color3.fromRGB(190, 56, 18),
})
local Smoke = table.freeze({
	Soot = Color3.fromRGB(40, 36, 36),
	Grey = Color3.fromRGB(96, 92, 92),
})
-- What it flattens goes to dry crumbs, whatever it was.
local Crumbs = table.freeze({
	Pale = Color3.fromRGB(246, 232, 204),
	Hue = Color3.fromRGB(176, 154, 120),
})
-- Its eyes' gold (boulderRunPieces' lit eyes): what circles over it stunned.
local DIZZY_GOLD = Color3.fromRGB(255, 214, 96)

local Tune = table.freeze({
	-- At full speed, a second: dust rolling off under it, chips kicked up behind, embers off it; smoke as it cracks.
	DUST_RATE = 26,
	CHIPS_RATE = 34,
	EMBER_RATE = 22,
	SMOKE_RATE = 24,
	-- Stud bricks of stone kicked up behind it: one every RUBBLE_EVERY studs it rolls at full speed (none under
	-- RUBBLE_FROM of it), thrown back at RUBBLE_BACK and up at RUBBLE_LIFT studs a second.
	RUBBLE_PIECES = 40,
	RUBBLE_FROM = 0.45,
	RUBBLE_BACK = NumberRange.new(6, 14),
	RUBBLE_LIFT = NumberRange.new(14, 26),
	RUBBLE_HEARD = 0.25,
	-- The smoke it gathers with speed: puffs off SKIRT_SPOTS spots round its front and sides out to SKIRT_TURN rad
	-- either side of its way, riding with it and swept back along it, SKIRT_RATE a second a spot for each stud it is
	-- thick. Its thickness and the radius it stands off are drawn in steps.
	SKIRT_SPOTS = 10,
	SKIRT_TURN = 1.75,
	SKIRT_RATE = 13,
	SKIRT_STEP = 0.25,
	SKIRT_RADIUS_STEP = 0.5,
	-- Its moments' layers (counts), each times its size where it says so.
	SKID = table.freeze({ Dust = 5, Grit = 6 }),
	SQUASH = table.freeze({ Puff = 3, Grit = 4, Pop = 1, Splat = 5 }),
	GROW = table.freeze({ Gather = 26, Glints = 12, Dust = 10 }),
	-- Its growth's rock comes in from this many of its radii out.
	GATHER_FROM = 2.4,
	HIT = table.freeze({ Flash = 1, Grit = 16, Sparks = 14, Dust = 10, Chunks = 10 }),
	BUMP = table.freeze({ Grit = 12, Sparks = 10, Dust = 6, Chunks = 6, Flash = 1 }),
	LAND = table.freeze({ Dust = 12, Grit = 10 }),
	RISE = table.freeze({ Dust = 20, Grit = 24, DirtRing = 1, Chunks = 18 }),
	RUMBLE = table.freeze({ Dust = 3, Grit = 3 }),
	BURST = table.freeze({ Flash = 1, Embers = 40, Chunks = 26, Grit = 30, Dust = 18, Smoke = 14, Sparks = 24 }),
	-- A slam into a wall (times 0.6 to 1 by how hard): a crash off the wall's face, a ring of dust on the floor under
	-- it, SLAM_BRICKS of the wall's stone thrown back, and the floor at its foot broken out to SLAM_CRATER of its radius
	-- (the wall's side left whole).
	SLAM = table.freeze({ Flash = 2, Grit = 30, Sparks = 26, Dust = 16, Chunks = 22, Embers = 12 }),
	SLAM_BRICKS = 16,
	SLAM_CRATER = 1.4,
	-- Stunned: DIZZY_PIXELS golden pixels DIZZY_SIZE studs wide circling over it, a small hot block left hanging off
	-- one every DIZZY_GLINT seconds; scattered with glints and sparks as it shakes them off.
	DIZZY_PIXELS = 5,
	DIZZY_SIZE = 0.55,
	DIZZY_GLINT = 0.08,
	DIZZY_GONE = table.freeze({ Glints = 10, Sparks = 6 }),
	-- Waking: dust and grit spun up behind it (a beat of it), and the kick as it launches.
	REV = table.freeze({ Dust = 3, Grit = 5 }),
	LAUNCH = table.freeze({ Dust = 14, Grit = 14, Chunks = 6, DirtRing = 1 }),
	LAUNCH_BRICKS = 5,
	-- Its mark (boulderRunMark): flung from its mouth trailing sparks that hang; slammed down over its prey; a molten
	-- drop off its point on every beat; broken apart as the hunt ends (no ring: a small hit).
	MARK_TRAIL = 2,
	MARK_LAND = table.freeze({ Flash = 1, Sparks = 12, Glints = 8, MarkTrail = 10 }),
	MARK_BREAK = table.freeze({ Flash = 1, Sparks = 10, Embers = 12, Smoke = 3 }),
	-- Stud bricks thrown as it heaves up and as it bursts; the floor broken open round where it heaves up, out to
	-- CRATER_SHARE of its radius, standing CRATER_HOLD seconds (at most CRATER_SLABS out at once).
	RISE_BRICKS = 14,
	CRATER_SHARE = 2.2,
	CRATER_HOLD = 6,
	CRATER_SLABS = 48,
	BURST_BRICKS = 24,
})

type TKit = { Anchor: Attachment, Bursts: { [string]: ParticleEmitter } }

-- What circles over it stunned: golden pixels on Welds round one hub, the hub the only part placed (each frame it
-- shows), each pixel sized through its mesh (never its Size), written only when its step changes.
export type TDizzy = {
	Hub: Part,
	Welds: { Weld },
	Meshes: { SpecialMesh },
	Offsets: { Vector3 },
	Turns: { CFrame },
	Shown: number,
	Ring: number,
	GlintAt: number,
}

-- What runs on it: a flat part at its foot (dust and chips off the floor) and one at its middle (embers, smoke), each
-- placed when it moves.
export type TRunner = {
	Foot: Part,
	Body: Part,
	Dust: ParticleEmitter,
	Chips: ParticleEmitter,
	Embers: ParticleEmitter,
	Smoke: ParticleEmitter,
	-- Studs rolled toward its next brick of rubble.
	Rubble: number,
	-- Its smoke: a part at its foot turned to its way, the spots on it and their emitters, and the thickness and
	-- radius they were last laid for.
	Skirt: Part,
	Spots: { Attachment },
	Puffs: { ParticleEmitter },
	Thick: number,
	Round: number,
	-- Each spot's rate as last written.
	PuffRate: number,
}

local kit: TKit? = nil
local particles = scaledEmitters.New()
local rubble = thrownPieces.NewPool("BoulderRubble", Tune.RUBBLE_PIECES)
local rubbleTemplates: { BasePart } = {}
local rubbleHeardAt = -math.huge
local slabs = brokenFloor.NewPool("BoulderRunSlabs", Tune.CRATER_SLABS, nil)
local random = Random.new()
local RUBBLE_COLORS = { Stone.Light, Stone.Light, Stone.Hue, Stone.Deep }

-- A brick is heard where it first comes down, but not one after another: it throws all the time.
rubble.Landed = function(position: Vector3, bounces: number)
	if bounces ~= 1 then return end
	local now = os.clock()
	if now - rubbleHeardAt < Tune.RUBBLE_HEARD then return end
	rubbleHeardAt = now
	thrownPieces.BrickLanded(position, bounces)
end

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

local function colors(...: Color3): ColorSequence
	local list = { ... }
	local keys = table.create(#list)
	for i, color in list do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), color)
	end
	return ColorSequence.new(keys)
end

local function newEmitter(name: string, texture: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == Sprites.BLOCK then voxels.Dress(emitter) end
	if texture == Sprites.PUFF then houseFire.Sheet(emitter) end
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0)
	emitter.SpreadAngle = Vector2.new(180, 180)
	scaledEmitters.Add(particles, emitter)
	emitter.Parent = parent
	return emitter
end

local function newPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- Dust off the floor: thrown flat and fast into drag, neutral, half solid at most.
local function dustEmitter(name: string, parent: Instance): ParticleEmitter
	local dust = newEmitter(name, Sprites.PUFF, parent)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.SpreadAngle = Vector2.new(80, 80)
	dust.Lifetime = NumberRange.new(0.6, 1.1)
	dust.Speed = NumberRange.new(6, 16)
	dust.Drag = 4
	dust.Acceleration = Vector3.new(0, 1, 0)
	dust.Size = numbers({ 0, 1.6, 0.4, 3.6, 1, 4.8 })
	dust.Transparency = numbers({ 0, 0.35, 0.5, 0.55, 1, 1 })
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-50, 50)
	dust.Color = ColorSequence.new(DUST)
	dust.LightInfluence = 1
	return dust
end

-- Grit: small stone blocks thrown out and falling.
local function gritEmitter(name: string, parent: Instance): ParticleEmitter
	local grit = newEmitter(name, Sprites.BLOCK, parent)
	grit.EmissionDirection = Enum.NormalId.Top
	grit.SpreadAngle = Vector2.new(60, 60)
	grit.Lifetime = NumberRange.new(0.4, 0.7)
	grit.Speed = NumberRange.new(10, 22)
	grit.Acceleration = Vector3.new(0, -50, 0)
	grit.Size = numbers({ 0, 0.4, 1, 0.3 })
	grit.Color = colors(Stone.Light, Stone.Deep)
	grit.LightInfluence = 1
	return grit
end

local function smokeEmitter(name: string, parent: Instance): ParticleEmitter
	local smoke = newEmitter(name, Sprites.PUFF, parent)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.SpreadAngle = Vector2.new(25, 25)
	smoke.Lifetime = NumberRange.new(1.2, 2)
	smoke.Speed = NumberRange.new(3, 7)
	smoke.Drag = 1
	smoke.Acceleration = Vector3.new(0, 3, 0)
	smoke.Size = numbers({ 0, 1.4, 0.3, 3, 1, 5.5 })
	smoke.Transparency = numbers({ 0, 0.15, 0.5, 0.4, 1, 1 })
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-30, 30)
	smoke.Color = colors(Smoke.Soot, Smoke.Grey)
	smoke.LightInfluence = 0.6
	return smoke
end

-- Embers off its molten core: hot blocks hanging in drag, rising a little, ending dark (VFX.md 68).
local function emberEmitter(name: string, parent: Instance): ParticleEmitter
	local embers = newEmitter(name, Sprites.BLOCK, parent)
	embers.Lifetime = NumberRange.new(0.5, 1)
	embers.Speed = NumberRange.new(4, 12)
	embers.Drag = 3
	embers.Acceleration = Vector3.new(0, 6, 0)
	embers.Size = numbers({ 0, 0.5, 0.5, 0.35, 1, 0 })
	embers.Color = colors(Fire.Pale, Fire.Hue, Fire.Deep)
	embers.LightEmission = 1
	embers.Brightness = 1.6
	return embers
end

-- A square frame laid along the floor, thrown open and gone.
local function ringEmitter(name: string, parent: Instance, color: ColorSequence, across: number): ParticleEmitter
	local ring = newEmitter(name, Sprites.FATFRAME, parent)
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Top
	ring.SpreadAngle = Vector2.zero
	ring.Speed = NumberRange.new(0.01)
	ring.Lifetime = NumberRange.new(0.4, 0.45)
	ring.Size = numbers({ 0, across * 0.3, 0.3, across, 1, across * 1.25 })
	ring.Transparency = numbers({ 0, 0.3, 0.6, 0.65, 1, 1 })
	ring.Color = color
	return ring
end

local function buildBursts(anchor: Attachment, bursts: { [string]: ParticleEmitter })
	bursts.Dust = dustEmitter("Dust", anchor)
	bursts.Grit = gritEmitter("Grit", anchor)

	local chunks = gritEmitter("Chunks", anchor)
	chunks.SpreadAngle = Vector2.new(55, 55)
	chunks.Lifetime = NumberRange.new(0.6, 1)
	chunks.Speed = NumberRange.new(18, 34)
	chunks.Drag = 0.6
	chunks.Acceleration = Vector3.new(0, -70, 0)
	chunks.Size = numbers({ 0, 0.9, 1, 0.6 })
	bursts.Chunks = chunks

	bursts.DirtRing = ringEmitter("DirtRing", anchor, colors(Stone.Light, Stone.Hue, Stone.Deep), 16)
	bursts.DirtRing.Transparency = numbers({ 0, 0.45, 0.6, 0.75, 1, 1 })
	bursts.DirtRing.LightInfluence = 1

	-- A flattening: a squat puff, dry crumbs thrown out flat, and a small hot pop (no ring: a small hit).
	local puff = dustEmitter("Puff", anchor)
	puff.SpreadAngle = Vector2.new(90, 90)
	puff.Lifetime = NumberRange.new(0.35, 0.6)
	puff.Speed = NumberRange.new(10, 18)
	puff.Drag = 6
	puff.Size = numbers({ 0, 1.2, 0.4, 2.4, 1, 3 })
	bursts.Puff = puff

	local splat = newEmitter("Splat", Sprites.BLOCK, anchor)
	splat.EmissionDirection = Enum.NormalId.Top
	splat.SpreadAngle = Vector2.new(70, 70)
	splat.Lifetime = NumberRange.new(0.35, 0.6)
	splat.Speed = NumberRange.new(12, 24)
	splat.Drag = 2
	splat.Acceleration = Vector3.new(0, -60, 0)
	splat.Size = numbers({ 0, 0.55, 1, 0.25 })
	splat.Color = colors(Crumbs.Pale, Crumbs.Hue)
	splat.LightInfluence = 1
	bursts.Splat = splat

	local pop = newEmitter("Pop", Sprites.SOFT, anchor)
	pop.Lifetime = NumberRange.new(0.08, 0.1)
	pop.Speed = NumberRange.new(0)
	pop.Size = numbers({ 0, 3.2, 1, 1 })
	pop.Color = colors(WHITE, Fire.Pale)
	pop.LightEmission = 1
	pop.Brightness = 1.4
	bursts.Pop = pop

	local flash = newEmitter("Flash", Sprites.BLOCK, anchor)
	flash.Lifetime = NumberRange.new(0.08, 0.1)
	flash.Speed = NumberRange.new(0)
	flash.Size = numbers({ 0, 6, 1, 0 })
	flash.Color = colors(WHITE, Fire.Pale, Fire.Hue)
	flash.LightEmission = 1
	flash.Brightness = 2
	bursts.Flash = flash

	-- Sparks: stone on stone, out fast into drag, hanging, falling.
	local sparks = newEmitter("Sparks", Sprites.BLOCK, anchor)
	sparks.Lifetime = NumberRange.new(0.25, 0.5)
	sparks.Speed = NumberRange.new(16, 30)
	sparks.Drag = 8
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Size = numbers({ 0, 0.45, 1, 0.12 })
	sparks.Color = colors(WHITE, Fire.Hue, Fire.Deep)
	sparks.LightEmission = 1
	sparks.Brightness = 1.6
	bursts.Sparks = sparks

	-- Growing a step: rock pulled in from round it to its skin (emitted inward off a shell: its own part, whose size
	-- is the shell's), glints and a ring.
	local shell = newPart("BoulderGatherShell")
	shell.Shape = Enum.PartType.Ball
	shell.Parent = boulderRunPieces.Folder()
	local gather = newEmitter("Gather", Sprites.BLOCK, shell)
	gather.Shape = Enum.ParticleEmitterShape.Sphere
	gather.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	gather.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	gather.Lifetime = NumberRange.new(0.28, 0.36)
	gather.Speed = NumberRange.new(26, 34)
	gather.Size = numbers({ 0, 0.5, 0.7, 0.9, 1, 0.2 })
	gather.Color = colors(Stone.Deep, Stone.Light)
	gather.LightInfluence = 1
	bursts.Gather = gather

	local glints = newEmitter("Glints", Sprites.SOFT, anchor)
	glints.Lifetime = NumberRange.new(0.5, 0.9)
	glints.Speed = NumberRange.new(8, 18)
	glints.Drag = 3
	glints.Acceleration = Vector3.new(0, 4, 0)
	glints.Size = numbers({ 0, 1.2, 0.5, 0.8, 1, 0 })
	glints.Color = colors(WHITE, Fire.Pale, Fire.Hue)
	glints.LightEmission = 1
	glints.Brightness = 1.4
	bursts.Glints = glints

	bursts.Embers = emberEmitter("Embers", anchor)
	bursts.Embers.Speed = NumberRange.new(14, 32)
	bursts.Smoke = smokeEmitter("Smoke", anchor)

	-- Its mark's trail: small hot blocks left hanging where it flew, cooling to dark.
	local trail = emberEmitter("MarkTrail", anchor)
	trail.Lifetime = NumberRange.new(0.25, 0.5)
	trail.Speed = NumberRange.new(1, 4)
	trail.Drag = 5
	trail.Acceleration = Vector3.new(0, -4, 0)
	trail.Size = numbers({ 0, 0.42, 0.4, 0.3, 1, 0 })
	bursts.MarkTrail = trail

	-- A molten drop off its mark's point, falling at whoever it marks.
	local drip = newEmitter("MarkDrip", Sprites.BLOCK, anchor)
	drip.EmissionDirection = Enum.NormalId.Top
	drip.SpreadAngle = Vector2.new(6, 6)
	drip.Lifetime = NumberRange.new(0.32, 0.4)
	drip.Speed = NumberRange.new(2, 3)
	drip.Acceleration = Vector3.new(0, -50, 0)
	drip.Size = numbers({ 0, 0.36, 0.7, 0.3, 1, 0 })
	drip.Color = colors(Fire.Pale, Fire.Hue, Fire.Deep)
	drip.LightEmission = 1
	drip.Brightness = 1.8
	bursts.MarkDrip = drip
end

local function kitOf(): TKit
	local found = kit
	if found then return found end
	local anchor = burstHost.New("BoulderRunBursts")
	local bursts: { [string]: ParticleEmitter } = {}
	buildBursts(anchor, bursts)
	local made = { Anchor = anchor, Bursts = bursts }
	kit = made
	return made
end

-- `count` of `name` at `at`, its Top along `up` (the world's up by default).
local function emit(name: string, count: number, at: Vector3, up: Vector3?)
	local made = kitOf()
	local emitter = made.Bursts[name]
	if not emitter or count <= 0 then return end
	local way = up or UP
	burstHost.Place(
		made.Anchor,
		if way.Y > 0.99 then CFrame.new(at) else CFrame.lookAt(at, at + way) * CFrame.Angles(-math.pi / 2, 0, 0)
	)
	fxBudget.Emit(emitter, math.max(math.round(count), 1), at)
end

local function emitAll(layers: { [string]: number }, at: Vector3, times: number?, up: Vector3?)
	local scale = times or 1
	for name, count in layers do
		emit(name, count * scale, at, up)
	end
end

-- ============================== What runs on it

-- Its smoke off one spot: puffs of the floor's dust that ride with it (a puff left in the world is run through by the
-- rock before it opens), streaming back along it.
local function skirtEmitter(parent: Instance): ParticleEmitter
	local puff = dustEmitter("Skirt", parent)
	puff.LockedToPart = true
	puff.SpreadAngle = Vector2.new(12, 12)
	puff.Lifetime = NumberRange.new(0.26, 0.46)
	puff.Drag = 1
	puff.Acceleration = Vector3.new(0, 4, 0)
	puff.Transparency = numbers({ 0, 0.6, 0.12, 0.2, 0.5, 0.45, 1, 1 })
	puff.Color = colors(Color3.fromRGB(222, 214, 200), DUST, Stone.Hue)
	return puff
end

-- Lays its smoke's spots for a rock `radius` round and smoke `thick` studs: off the rock's skin, each sending its puffs
-- back round the rock's side (slow and short at the front, a fast stream at the sides), each puff about as wide as the
-- smoke is thick.
local function laySkirt(runner: TRunner, radius: number, thick: number)
	runner.Round, runner.Thick = radius, thick
	local grown = 0.65 + radius * 0.06
	local count = #runner.Spots // 2
	for i, spot in runner.Spots do
		local row = (i + 1) // 2
		local side = if i % 2 == 0 then 1 else -1
		local turn = Tune.SKIRT_TURN * (row - 0.5) / count
		local s, c = math.sin(turn), math.cos(turn)
		local away = Vector3.new(s * side, 0, -c)
		-- Round the rock at its front, straight back past its side.
		local back = Vector3.new(math.max(c, 0) * side, 0, s)
		local up = (back + UP * (if row % 2 == 0 then 0.12 else 0.3)).Unit
		local lift = if row % 2 == 0 then 0.28 else 0.1
		spot.CFrame = CFrame.fromMatrix(away * radius * 0.97 + UP * (0.4 + radius * lift), up:Cross(away).Unit, up)

		local puff = runner.Puffs[i]
		local speed = radius * (1 + 2.6 * s * s)
		puff.Speed = NumberRange.new(speed * 0.7, speed * 1.2)
		puff.Size = numbers({
			0,
			(0.7 + thick * 0.3) * grown,
			0.35,
			(1 + thick * 0.7) * grown,
			1,
			(1.2 + thick * 0.95) * grown,
		})
	end
end

function boulderRunFx.NewRunner(): TRunner
	local foot = newPart("BoulderFoot")
	foot.Size = Vector3.new(4, 0.2, 4)
	local body = newPart("BoulderBody")
	body.Size = Vector3.new(4, 4, 4)
	local chips = gritEmitter("Chips", foot)
	chips.Lifetime = NumberRange.new(0.3, 0.55)
	chips.Speed = NumberRange.new(8, 16)
	local skirt = newPart("BoulderSkirt")
	local spots, puffs = table.create(Tune.SKIRT_SPOTS), table.create(Tune.SKIRT_SPOTS)
	for i = 1, Tune.SKIRT_SPOTS do
		local spot = Instance.new("Attachment")
		spot.Name = `Spot{i}`
		spot.Parent = skirt
		spots[i] = spot
		puffs[i] = skirtEmitter(spot)
	end
	local runner: TRunner = {
		Foot = foot,
		Body = body,
		Dust = dustEmitter("Dust", foot),
		Chips = chips,
		Embers = emberEmitter("Embers", body),
		Smoke = smokeEmitter("Smoke", body),
		Rubble = 0,
		Skirt = skirt,
		Spots = spots,
		Puffs = puffs,
		Thick = 0,
		Round = 0,
		PuffRate = 0,
	}
	local folder = boulderRunPieces.Folder()
	foot.Parent = folder
	body.Parent = folder
	skirt.Parent = folder
	return runner
end

local function setRate(emitter: ParticleEmitter, rate: number)
	local rounded = math.round(rate)
	if emitter.Rate == rounded then return end
	emitter.Rate = rounded
	emitter.Enabled = rounded > 0
end

-- Stud bricks of stone, built once, narrowest first (thrownPieces' templates).
local function rubbleBricks(): { BasePart }
	if #rubbleTemplates > 0 then return rubbleTemplates end
	for i, size in { Vector3.new(1, 0.7, 1), Vector3.new(1.6, 0.9, 1.2), Vector3.new(2.2, 1.1, 1.6) } do
		local brick = Instance.new("Part")
		brick.Name = `Rubble{i}`
		brick.Size = size
		brick.Material = Enum.Material.SmoothPlastic
		brick.TopSurface = Enum.SurfaceType.Studs
		brick.BottomSurface = Enum.SurfaceType.Inlet
		brick.Anchored = true
		brick.CanCollide = false
		brick.CanQuery = false
		brick.CanTouch = false
		brick.CastShadow = false
		rubbleTemplates[i] = brick
	end
	return rubbleTemplates
end

-- `count` bricks of stone thrown from `from` along `way` (flat, unit; nil all round) over a floor at `floorY`, out at
-- `out` studs a second and up at `lift`.
local function throwBricks(from: Vector3, way: Vector3?, count: number, out: NumberRange, lift: NumberRange)
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - from).Magnitude else 0
	local templates = rubbleBricks()
	for _ = 1, thrownPieces.Allowed(rubble, count, distance) do
		local turn = random:NextNumber(-math.pi, math.pi)
		local around = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local along = if way then (way + around * 0.45).Unit else around
		thrownPieces.Throw(
			rubble,
			templates[random:NextInteger(1, #templates)],
			RUBBLE_COLORS[random:NextInteger(1, #RUBBLE_COLORS)],
			from + UP * 0.6,
			along * random:NextNumber(out.Min, out.Max) + UP * random:NextNumber(lift.Min, lift.Max),
			from.Y
		)
	end
end

-- Its runner at its foot `foot`, its middle `middle` and its radius, rolling along `way` (flat unit) at `share` of its
-- top speed, `heat` (0 to 1) hot and smoking `smoke` (0 to 1), having rolled `rolled` studs this frame. Each Rate
-- written only when it changes, each part placed only when it moved.
function boulderRunFx.Run(
	runner: TRunner,
	foot: Vector3,
	middle: Vector3,
	radius: number,
	way: Vector3,
	share: number,
	heat: number,
	smoke: number,
	rolled: number
)
	-- Behind it, where its weight leaves the floor.
	local behind = foot - way * radius * 0.5
	if runner.Foot.Position ~= behind then runner.Foot.CFrame = CFrame.new(behind) end
	if runner.Body.Position ~= middle then runner.Body.CFrame = CFrame.new(middle) end
	local scale = fxBudget.Scale()
	local rolling = math.clamp(share, 0, 1)
	setRate(runner.Dust, Tune.DUST_RATE * rolling * scale)
	setRate(runner.Chips, Tune.CHIPS_RATE * rolling * rolling * scale)
	setRate(runner.Embers, Tune.EMBER_RATE * math.max(heat - 0.45, 0) / 0.55 * scale)
	setRate(runner.Smoke, Tune.SMOKE_RATE * smoke * scale)

	if share < Tune.RUBBLE_FROM then
		runner.Rubble = 0
		return
	end
	runner.Rubble += rolled * share / radius
	if runner.Rubble < 1 then return end
	runner.Rubble -= 1
	throwBricks(behind, -way, 1, Tune.RUBBLE_BACK, Tune.RUBBLE_LIFT)
end

-- The smoke it gathers with speed, `thick` studs of it past a rock `radius` round standing at `foot` and rolling along
-- `way` (flat unit): what it flattens past itself, drawn close round its front and sides.
function boulderRunFx.Skirt(runner: TRunner, foot: Vector3, radius: number, way: Vector3, thick: number)
	local stepped = math.round(thick / Tune.SKIRT_STEP) * Tune.SKIRT_STEP
	local round = math.round(radius / Tune.SKIRT_RADIUS_STEP) * Tune.SKIRT_RADIUS_STEP
	if stepped > 0 then
		runner.Skirt.CFrame = CFrame.lookAt(foot, foot + way)
		if stepped ~= runner.Thick or round ~= runner.Round then laySkirt(runner, round, stepped) end
	end
	local rate = math.round(Tune.SKIRT_RATE * stepped * fxBudget.Scale())
	if rate == runner.PuffRate then return end
	runner.PuffRate = rate
	for _, puff in runner.Puffs do
		setRate(puff, rate)
	end
end

function boulderRunFx.FreeRunner(runner: TRunner)
	runner.Foot:Destroy()
	runner.Body:Destroy()
	runner.Skirt:Destroy()
end

-- ============================== Its moments

-- It skids round a turn at `foot`, its outer side `out` (flat unit): dust and grit thrown off it, `strength` (0 to 1).
function boulderRunFx.Skid(foot: Vector3, out: Vector3, strength: number)
	emitAll(Tune.SKID, foot + UP * 0.4, strength, (out + UP * 0.5).Unit)
end

-- It rolls over `count` monsters, standing at `foot`: a puff, grit, a splat and a pop at its `front` (more the more it
-- flattened at once) and dust under it.
function boulderRunFx.Squash(foot: Vector3, front: Vector3, count: number)
	local times = math.min(1 + (count - 1) * 0.35, 3)
	emitAll(Tune.SQUASH, front + UP * 1.2, times)
	emit("Dust", 2 * times, foot)
end

-- It grows a step round its middle `middle`, now `radius` round: rock pulled in to its skin from GATHER_FROM of it,
-- glints and dust (no ring: a square on the floor that wide reads as a warning).
function boulderRunFx.Grow(middle: Vector3, foot: Vector3, radius: number)
	local gather = kitOf().Bursts.Gather
	local shell = gather.Parent :: Part
	local across = math.round(radius * Tune.GATHER_FROM * 2)
	if shell.Size.X ~= across then shell.Size = Vector3.one * across end
	shell.CFrame = CFrame.new(middle)
	-- Over its lifetime it reaches the rock's skin.
	local speed = radius * (Tune.GATHER_FROM - 1) / 0.32
	gather.Speed = NumberRange.new(speed * 0.9, speed * 1.1)
	fxBudget.Emit(gather, Tune.GROW.Gather, middle)
	emit("Glints", Tune.GROW.Glints, middle)
	emit("Dust", Tune.GROW.Dust, foot + UP * 0.3)
end

-- It runs a player over at `at`.
function boulderRunFx.Hit(at: Vector3)
	emitAll(Tune.HIT, at + UP * 1.5)
end

-- It strikes a wall at `at` going `strength` (0 to 1) of its top speed.
function boulderRunFx.Bump(at: Vector3, strength: number)
	emitAll(Tune.BUMP, at, 0.4 + 0.6 * strength)
end

-- It comes down off a ledge at `foot`.
function boulderRunFx.Land(foot: Vector3)
	emitAll(Tune.LAND, foot + UP * 0.3)
end

-- The floor at `foot` trembling as it heaves up out of it (a beat of it).
function boulderRunFx.Rumble(foot: Vector3, radius: number)
	local turn = random:NextNumber(0, 2 * math.pi)
	emitAll(Tune.RUMBLE, foot + Vector3.new(math.cos(turn), 0, math.sin(turn)) * radius * 0.8 + UP * 0.2)
end

-- The floor broken open round `foot` as it starts heaving up, `radius` its own: slabs of it pushed up in rings.
function boulderRunFx.Crater(foot: Vector3, radius: number)
	brokenFloor.Crater(slabs, rubbleBricks(), foot, Stone.Hue, radius * Tune.CRATER_SHARE, Tune.CRATER_HOLD)
end

-- It breaks out of the floor at `foot`: a ring of rock, chunks, dust and bricks thrown out.
function boulderRunFx.Rise(foot: Vector3)
	emitAll(Tune.RISE, foot + UP * 0.3)
	throwBricks(foot, nil, Tune.RISE_BRICKS, NumberRange.new(8, 16), NumberRange.new(22, 34))
end

-- It bursts at `middle` over `foot`: a flash, a ring, embers, sparks, smoke and its rock thrown out.
function boulderRunFx.Burst(middle: Vector3, foot: Vector3)
	emitAll(Tune.BURST, middle)
	throwBricks(foot, nil, Tune.BURST_BRICKS, NumberRange.new(12, 24), NumberRange.new(24, 40))
end

-- Its mark flies through `at`: a few sparks left hanging there (once a frame).
function boulderRunFx.MarkTrail(at: Vector3)
	emit("MarkTrail", Tune.MARK_TRAIL, at)
end

-- Its mark slams down over its prey at `at`.
function boulderRunFx.MarkLand(at: Vector3)
	emitAll(Tune.MARK_LAND, at)
end

-- A molten drop off its mark's point at `at`, falling.
function boulderRunFx.MarkDrip(at: Vector3)
	emit("MarkDrip", 1, at, -UP)
end

-- Its mark breaks apart at `at`.
function boulderRunFx.MarkBreak(at: Vector3)
	emitAll(Tune.MARK_BREAK, at)
end

-- ============================== A slam and its stun

-- It slams into a wall at `at`, whose face looks `out` (flat unit), standing at `foot`, `radius` round, `strength` (0
-- to 1) of its top speed into it: a crash off the wall, dust on the floor, the wall's stone thrown back and the floor
-- at its foot broken open (not into the wall).
function boulderRunFx.Slam(at: Vector3, out: Vector3, foot: Vector3, radius: number, strength: number)
	local times = 0.6 + 0.4 * strength
	emitAll(Tune.SLAM, at + out * 0.4, times, (out + UP * 0.35).Unit)
	local base = Vector3.new(at.X, foot.Y, at.Z)
	emit("DirtRing", 1, base + out * radius * 0.5 + UP * 0.2)
	throwBricks(
		base + out * 0.6,
		out,
		math.round(Tune.SLAM_BRICKS * times),
		NumberRange.new(10, 22),
		NumberRange.new(16, 30)
	)
	local reach = radius * Tune.SLAM_CRATER
	brokenFloor.Crater(slabs, rubbleBricks(), foot, Stone.Hue, reach, Tune.CRATER_HOLD, {
		-- A circle far into the wall, as wide as it is deep, stands for the wall's flat face.
		OpenAt = base - out * reach * 3,
		OpenRadius = reach * 3 + 0.5,
	})
end

function boulderRunFx.NewDizzy(): TDizzy
	local hub = newPart("BoulderDizzy")
	local welds, meshes, offsets, turns = {}, {}, {}, {}
	for i = 1, Tune.DIZZY_PIXELS do
		local a = (i - 1) / Tune.DIZZY_PIXELS * 2 * math.pi
		local offset = Vector3.new(math.cos(a), 0, math.sin(a))
		local pixel = Instance.new("Part")
		pixel.Name = `Pixel{i}`
		pixel.Size = Vector3.one
		pixel.Material = Enum.Material.Neon
		pixel.Color = DIZZY_GOLD
		pixel.Anchored = false
		pixel.Massless = true
		pixel.CanCollide = false
		pixel.CanQuery = false
		pixel.CanTouch = false
		pixel.CastShadow = false
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Brick
		mesh.Scale = Vector3.zero
		mesh.Parent = pixel
		-- Tipped a little each, so the ring reads as pixels turning, not a flat plate.
		local turn = CFrame.Angles(0, a, math.rad(18))
		local weld = Instance.new("Weld")
		weld.Part0 = hub
		weld.Part1 = pixel
		weld.C0 = CFrame.new(offset) * turn
		weld.Parent = pixel
		pixel.Parent = hub
		welds[i] = weld
		meshes[i] = mesh
		offsets[i] = offset
		turns[i] = turn
	end
	hub.Parent = boulderRunPieces.Folder()
	return {
		Hub = hub,
		Welds = welds,
		Meshes = meshes,
		Offsets = offsets,
		Turns = turns,
		Shown = 0,
		Ring = 1,
		GlintAt = -math.huge,
	}
end

-- Its stun's pixels circling `ring` studs round the hub at `frame` (its spin and tip in it), each `size` (0: gone,
-- the hub left where it is), a glint left hanging off one now and then (`clock`, the boulder's own).
function boulderRunFx.Dizzy(dizzy: TDizzy, frame: CFrame, ring: number, size: number, clock: number)
	local shown = math.round(math.max(size, 0) * 20) / 20
	if shown ~= dizzy.Shown then
		dizzy.Shown = shown
		local scale = Vector3.one * shown * Tune.DIZZY_SIZE
		for _, mesh in dizzy.Meshes do
			mesh.Scale = scale
		end
	end
	if shown <= 0 then return end
	-- The ring's width is in the welds' C0 (free to write), in tenths: it changes only as the boulder grows.
	local width = math.round(ring * 10) / 10
	if width ~= dizzy.Ring then
		dizzy.Ring = width
		for i, weld in dizzy.Welds do
			weld.C0 = CFrame.new(dizzy.Offsets[i] * width) * dizzy.Turns[i]
		end
	end
	dizzy.Hub.CFrame = frame
	if clock - dizzy.GlintAt < Tune.DIZZY_GLINT then return end
	dizzy.GlintAt = clock
	local pick = dizzy.Offsets[random:NextInteger(1, #dizzy.Offsets)]
	emit("MarkTrail", 1, frame:PointToWorldSpace(pick * dizzy.Ring))
end

-- Its stun's pixels scattered at `at`, its head, as it shakes them off.
function boulderRunFx.DizzyGone(at: Vector3)
	emitAll(Tune.DIZZY_GONE, at)
end

function boulderRunFx.FreeDizzy(dizzy: TDizzy)
	dizzy.Hub:Destroy()
end

-- Waking, it spins in place at `foot`, dust and grit thrown `back` (flat unit) off its heel, `strength` (0 to 1).
function boulderRunFx.Rev(foot: Vector3, back: Vector3, strength: number)
	emitAll(Tune.REV, foot + UP * 0.4, strength, (back + UP * 0.5).Unit)
end

-- It launches from `foot`, its heel kicking `back` (flat unit): dust, grit, a ring, a few bricks thrown back.
function boulderRunFx.Launch(foot: Vector3, back: Vector3)
	emitAll(Tune.LAUNCH, foot + UP * 0.3)
	throwBricks(foot, back, Tune.LAUNCH_BRICKS, NumberRange.new(8, 16), NumberRange.new(10, 20))
end

-- Once a frame, at `scale` (the match's clock).
function boulderRunFx.Step(scale: number)
	scaledEmitters.Set(particles, scale)
	thrownPieces.Step(rubble, scale)
	brokenFloor.Step(slabs, scale)
end

return boulderRunFx
