-- The Mythic Chest's hell (VFX.md 108): its hole at the trader robot's stall (StallController's Pieces) and the fire
-- the chest carries (its ChestShow), in the ability pictures' style (VFX.md 105): painted shapes on the Minotaur's meshes
-- in the hole's own pictures (Assets/effects/chesthole: make_shapes.py, upload.py, its films), the house fire's studded
-- embers and soot. One hole at a time.
local Workspace = game:GetService("Workspace")
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local fxLater = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxLater)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local paintedShapes = require(script.Parent.Parent.Parent.GlobalClient.Utils.paintedShapes)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)

local chestHoleFx = {}

local Sprites = table.freeze({
	BLOCK = voxels.BLOCK,
	PUFF = "rbxassetid://137289777881204",
})

-- The painted shapes: each the Minotaur's mesh (already uploaded) and a picture of the hole's (make_shapes.py, its ids
-- from Assets/effects/chesthole/upload.py), its height as made. A film names its own files before the first draw.
export type TShape = { Mesh: string, Picture: string, Tall: number }
chestHoleFx.SHAPES = {
	HellSpike1 = { Mesh = "rbxassetid://94652672941465", Picture = "rbxassetid://80103544490757", Tall = 12 },
	HellSpike2 = { Mesh = "rbxassetid://79766187249546", Picture = "rbxassetid://118311557447015", Tall = 9 },
	HellSpike3 = { Mesh = "rbxassetid://134851245661985", Picture = "rbxassetid://78099624465454", Tall = 6.5 },
	HellSpike4 = { Mesh = "rbxassetid://86698192568056", Picture = "rbxassetid://76366281917159", Tall = 4 },
	HellFire1 = { Mesh = "rbxassetid://117700348557617", Picture = "rbxassetid://124874639809500", Tall = 10 },
	HellFire2 = { Mesh = "rbxassetid://91323770301852", Picture = "rbxassetid://126762891029955", Tall = 8 },
	HellFire3 = { Mesh = "rbxassetid://82018379704084", Picture = "rbxassetid://84241971207065", Tall = 6 },
	Deep1 = { Mesh = "rbxassetid://117700348557617", Picture = "rbxassetid://137215535419394", Tall = 10 },
	Deep2 = { Mesh = "rbxassetid://91323770301852", Picture = "rbxassetid://70753386258406", Tall = 8 },
	Deep3 = { Mesh = "rbxassetid://82018379704084", Picture = "rbxassetid://90461301153671", Tall = 6 },
} :: { [string]: TShape }

local Flame = houseFire.Flame
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- The hole (Assets/models/TraderRobot/ChestHole/hole.py): its mouth's reach, how deep its lava lies, the shaft's
	-- half width (the lid's seams), how far the floor is heaved up round it, and how many gaps are in that where nobody says.
	MOUTH = 6.5,
	LAVA_DEEP = 4.4,
	SEAM = 8,
	RIM_REACH = 10,
	GAPS = 9,
	-- Its light (VFX.md 86: a glow that stays peaks at 0.35, a flash at 0.8, never under 12 studs). It wakes to
	-- RUMBLE_LIGHT over the rumble standing RUMBLE_UP over the floor (in the shaft it lit nothing seen), flashes to
	-- BURST_LIGHT at the burst and eases down to OPEN_LIGHT over FLASH_SECONDS from down in the pit, breathing OPEN_BREATH
	-- at BREATH_HZ while open; the chest clearing the mouth flares it to WHOOSH_LIGHT; closing, it goes out over
	-- OUT_SECONDS.
	LIGHT_RANGE = 24,
	RUMBLE_UP = 1.5,
	RUMBLE_LIGHT = 0.22,
	BURST_LIGHT = 0.7,
	OPEN_LIGHT = 0.27,
	OPEN_BREATH = 0.06,
	BREATH_HZ = 0.7,
	WHOOSH_LIGHT = 0.5,
	FLASH_SECONDS = 0.6,
	OUT_SECONDS = 0.45,
	-- The rumble: embers seeping up the lid's four seams, SEAM_RATE a second at its height; its dust hopping, HOP_RATE
	-- puffs a second.
	SEAM_RATE = 60,
	HOP_RATE = 26,
	-- The burst's spikes, one up through each gap between two plates of the floor from GAP_FROM to GAP_TO out, GAP_TALL tall,
	-- leaning GAP_LEAN degrees out, standing GAP_HOLD and drawn back over GAP_SINK; a second, shorter one in each gap
	-- further out. A spike's narrow foot is SPIKE_BURY of it under the floor (VFX.md 105).
	GAP_FROM = 6.7,
	GAP_TO = 7.8,
	GAP_TALL = NumberRange.new(5.5, 8.5),
	GAP_OUTER = NumberRange.new(2.6, 4),
	GAP_LEAN = 24,
	GAP_HOLD = 0.75,
	GAP_SINK = 0.35,
	SPIKE_BURY = 0.2,
	-- The burst's fire: GEYSER tongues up out of the pit, rooted GEYSER_ROOT under the floor, GEYSER_TALL tall.
	GEYSER = 6,
	GEYSER_ROOT = 3.2,
	GEYSER_TALL = NumberRange.new(11, 15),
	GEYSER_HOLD = 0.35,
	-- While open: a tongue licking up out of the lava every FLAME_EVERY seconds (slower on lower graphics), FLAME_TALL
	-- tall from the lava, its tip over the rim, under the chest; and embers rising.
	FLAME_EVERY = 0.15,
	FLAME_TALL = NumberRange.new(8.5, 11.5),
	FLAME_HOLD = NumberRange.new(0.22, 0.42),
	FLAME_REACH = 2.6,
	EMBER_RATE = 10,
	-- The chest clearing the mouth: WHOOSH tongues up after it.
	WHOOSH = 4,
	WHOOSH_TALL = NumberRange.new(9, 12),
	-- The chest's breath: tongues out of its mouth within BREATH_LEAN degrees of its way, held BREATH_HOLD; its embers and
	-- the soot after it BREATH_SOOT_AFTER later. A lid's slam: SLAM_SOOT puffs and SLAM_EMBERS out of the seam. Its
	-- wings: SHED embers off each fire stone a stroke.
	BREATH_LEAN = 22,
	BREATH_HOLD = NumberRange.new(0.22, 0.38),
	BREATH_EMBERS = 16,
	BREATH_SOOT = 4,
	BREATH_SOOT_AFTER = 0.12,
	SLAM_SOOT = 3,
	SLAM_EMBERS = 5,
	SHED = 5,
	-- Its lock smoulders: SMOULDER embers a second drifting up off it while it is up, left behind as it flies.
	SMOULDER = 9,
	-- The burst's and the close's loose bits: the floor's bricks, dust over the rim, soot once, a few studded embers.
	BRICKS = 16,
	BRICK_OUT = NumberRange.new(10, 24),
	BRICK_LIFT = NumberRange.new(18, 36),
	BURST_DUST = 16,
	BURST_SOOT = 7,
	BURST_EMBERS = 14,
	CLOSE_DUST = 16,
	CLOSE_SOOT = 6,
	-- A plate of the floor slamming back down.
	KNOCK_DUST = 3,
	PIECES = 40,
	SHAPES = 64,
})

type TKit = {
	Anchor: Attachment,
	Dust: ParticleEmitter,
	Soot: ParticleEmitter,
	Embers: ParticleEmitter,
	-- The lid's four seams, and the pit the open hole's embers rise out of.
	SeamEmitters: { ParticleEmitter },
	Seams: { BasePart },
	Pit: BasePart,
	Rising: ParticleEmitter,
	-- Its light, on a part moved from over the floor (the rumble) into the pit (open).
	Lamp: BasePart,
	Light: PointLight,
	Shapes: { [string]: BasePart },
	-- The chest's wings' embers, one emitter a wing (one emitter moved and fired twice in a frame draws one burst).
	Wings: { ParticleEmitter },
	WingAnchors: { Attachment },
}

-- What one hole is doing: where its mouth is and its beats (times on the kit's clock).
type THole = {
	Mouth: CFrame,
	RumbleAt: number?,
	RumbleSeconds: number,
	OpenAt: number?,
	FlareAt: number?,
	ClosedAt: number?,
	NextFlame: number,
}

local kit: TKit? = nil
local shapeTemplates: { [string]: BasePart } = {}
local hole: THole? = nil
local folder: Folder? = nil
local shapes = paintedShapes.NewPool("ChestHoleShapes", Tune.SHAPES)
local pieces = thrownPieces.NewPool("ChestHolePieces", Tune.PIECES)
pieces.Landed = thrownPieces.BrickLanded
local brickTemplates: { BasePart } = {}
local later: fxLater.TCalls = {}
local random = Random.new()
-- Its own clock (seconds at the match's scale, Step) and every emitter it made, run at that scale.
local clock = 0
local particles = scaledEmitters.New()
-- The light and the emitters' rates last written (kept numbers: each property write is an engine call).
local lightWritten = -1
local seepWritten = -1
local risingWritten = -1

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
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

local function newPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- Where its parts live: outside Workspace.Arena (nothing aims at or lands on them).
local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "ChestHoleFx"
	made.Parent = Workspace
	folder = made
	return made
end

-- A painted shape's template, as the Minotaur's kit makes them: a Part under its mesh, its paint drawn bright.
local function shapeTemplate(name: string, spec: TShape): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	local mesh = Instance.new("SpecialMesh")
	mesh.Name = "Mesh"
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = spec.Mesh
	mesh.TextureId = spec.Picture
	mesh.VertexColor = Vector3.one * 1.5
	mesh.Parent = part
	return part
end

-- Its shapes' templates by name, built once.
local function templatesOf(): { [string]: BasePart }
	if next(shapeTemplates) then return shapeTemplates end
	for name, spec in chestHoleFx.SHAPES do
		shapeTemplates[name] = shapeTemplate(name, spec)
	end
	return shapeTemplates
end

-- Every shape's template, for whoever fetches their meshes and pictures before the hole first bursts (an asset id
-- asked for as a picture is refused when it is a mesh).
function chestHoleFx.Shapes(): { BasePart }
	local list = {}
	for _, template in templatesOf() do
		table.insert(list, template)
	end
	return list
end

local function buildKit(): TKit
	local made = folderOf()
	local anchor = Instance.new("Attachment")
	anchor.Name = "ChestHoleBursts"
	anchor.Parent = Workspace.Terrain

	-- The floor's dust thrown out low over it (tinted the floor's colour each time).
	local dust = newEmitter("Dust", Sprites.PUFF, anchor)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.SpreadAngle = Vector2.new(70, 70)
	dust.Lifetime = NumberRange.new(0.6, 0.95)
	dust.Speed = NumberRange.new(9, 16)
	dust.Drag = 4
	dust.Acceleration = Vector3.new(0, 1.5, 0)
	dust.Size = numbers({ 0, 1.2, 1, 3.6 })
	dust.Transparency = numbers({ 0, 0.25, 0.6, 0.45, 1, 1 })
	dust.LightEmission = 0

	-- Soot rolling up out of it once.
	local soot = houseFire.Soot(newEmitter("Soot", Sprites.PUFF, anchor), 7)
	soot.Speed = NumberRange.new(7, 12)

	-- A few studded embers thrown up and hanging.
	local embers = newEmitter("Embers", Sprites.BLOCK, anchor)
	houseFire.Tongue(embers, {
		Size = 0.6,
		Life = NumberRange.new(0.8, 1.3),
		Speed = NumberRange.new(14, 30),
		Spread = 50,
		Rise = 3,
		Drag = 2.5,
		Colors = houseFire.LATE_RAMP,
	})

	-- The lid's seams: heat seeping up through the floor's cut, a few embers drifting up off each edge.
	local seams: { BasePart }, seamEmitters: { ParticleEmitter } = {}, {}
	for k = 1, 4 do
		local seam = newPart(`Seam{k}`, Vector3.new(2 * Tune.SEAM, 0.1, 0.2))
		local seep = newEmitter("Seep", Sprites.BLOCK, seam)
		houseFire.Tongue(seep, {
			Size = 0.55,
			Life = NumberRange.new(0.4, 0.75),
			Speed = NumberRange.new(3, 7),
			Spread = 14,
			Rise = 6,
			Drag = 1.5,
			Colors = houseFire.LATE_RAMP,
		})
		seep.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		seam.Parent = made
		seams[k] = seam
		seamEmitters[k] = seep
	end

	-- The pit: a box over the lava the open hole's embers rise out of.
	local pit = newPart("Pit", Vector3.new(7, 0.4, 7))
	local rising = newEmitter("Rising", Sprites.BLOCK, pit)
	houseFire.Tongue(rising, {
		Size = 0.5,
		Life = NumberRange.new(1.3, 2.1),
		Speed = NumberRange.new(7, 13),
		Spread = 14,
		Rise = 3,
		Drag = 0.9,
		Colors = houseFire.LATE_RAMP,
	})
	rising.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	pit.Parent = made

	local lamp = newPart("Lamp", Vector3.one * 0.2)
	local light = Instance.new("PointLight")
	light.Range = Tune.LIGHT_RANGE
	light.Brightness = 0
	light.Color = Flame.Orange
	light.Shadows = false
	light.Enabled = false
	light.Parent = lamp
	lamp.Parent = made

	-- Cinders shed off the chest's wings: small, drifting out and falling as they cool.
	local wings: { ParticleEmitter }, wingAnchors: { Attachment } = {}, {}
	for k = 1, 2 do
		local wingAnchor = Instance.new("Attachment")
		wingAnchor.Name = `ChestWing{k}`
		wingAnchor.Parent = Workspace.Terrain
		local cinders = newEmitter("Cinders", Sprites.BLOCK, wingAnchor)
		houseFire.Tongue(cinders, {
			Size = 0.55,
			Life = NumberRange.new(0.7, 1.2),
			Speed = NumberRange.new(4, 9),
			Spread = 80,
			Rise = -4,
			Drag = 2,
			Colors = houseFire.LATE_RAMP,
		})
		wings[k], wingAnchors[k] = cinders, wingAnchor
	end

	return {
		Anchor = anchor,
		Dust = dust,
		Soot = soot,
		Embers = embers,
		SeamEmitters = seamEmitters,
		Seams = seams,
		Pit = pit,
		Rising = rising,
		Lamp = lamp,
		Light = light,
		Shapes = templatesOf(),
		Wings = wings,
		WingAnchors = wingAnchors,
	}
end

local function kitOf(): TKit
	local found = kit
	if found then return found end
	local made = buildKit()
	kit = made
	return made
end

local function emitAt(emitter: ParticleEmitter, count: number, at: Vector3)
	if count <= 0 then return end
	kitOf().Anchor.WorldPosition = at
	fxBudget.Emit(emitter, count, at)
end

-- The share of the shapes to stand at this graphics tier (never under half: they are the effect's body).
local function shapeShare(): number
	return math.max(fxBudget.Share(), 0.5)
end

-- One of `names` stood out of `at` along `up`, `tall` studs, its foot SPIKE_BURY of it under where it comes out of.
local function stand(names: { string }, at: Vector3, up: Vector3, tall: number, how: paintedShapes.TStand)
	local made = kitOf()
	local name = names[random:NextInteger(1, #names)]
	local spec = chestHoleFx.SHAPES[name]
	local foot = paintedShapes.Along(at - up * (Tune.SPIKE_BURY * tall), up, random:NextNumber(0, 6))
	paintedShapes.Stand(shapes, made.Shapes[name], foot, Vector3.one * (tall / spec.Tall), how)
end

local SPIKES_TALL = { "HellSpike2", "HellSpike3" }
local SPIKES_SHORT = { "HellSpike3", "HellSpike4" }
local FIRE = { "HellFire1", "HellFire2", "HellFire3" }
local FIRE_ALL = { "HellFire1", "HellFire2", "HellFire3", "Deep1", "Deep2", "Deep3" }

-- Evenly round, where no hole's own gaps are given.
local function evenGaps(): { Vector3 }
	local gaps = table.create(Tune.GAPS)
	for k = 1, Tune.GAPS do
		local turn = 2 * math.pi * k / Tune.GAPS
		gaps[k] = Vector3.new(math.sin(turn), 0, math.cos(turn))
	end
	return gaps
end

-- A spike up through each of `gaps` (the ways between the floor's plates: brokenRim.Gaps), and a shorter one further out in it.
local function crackSpikes(mouth: CFrame, gaps: { Vector3 })
	local share = shapeShare()
	for _, out in gaps do
		if random:NextNumber() > share then continue end
		local lean = math.rad(Tune.GAP_LEAN + random:NextNumber(-6, 8))
		local reach = random:NextNumber(Tune.GAP_FROM, Tune.GAP_TO)
		local delay = random:NextNumber(0, 0.06)
		stand(
			SPIKES_TALL,
			mouth.Position + out * reach,
			UP * math.cos(lean) + out * math.sin(lean),
			random:NextNumber(Tune.GAP_TALL.Min, Tune.GAP_TALL.Max),
			{ Delay = delay, Hold = Tune.GAP_HOLD + random:NextNumber(0, 0.25), Sink = Tune.GAP_SINK }
		)
		local far = math.rad(Tune.GAP_LEAN + 12)
		stand(
			SPIKES_SHORT,
			mouth.Position + out * (reach + random:NextNumber(1.6, 2.4)),
			UP * math.cos(far) + out * math.sin(far),
			random:NextNumber(Tune.GAP_OUTER.Min, Tune.GAP_OUTER.Max),
			{ Delay = delay + 0.05, Hold = Tune.GAP_HOLD * 0.7, Sink = Tune.GAP_SINK }
		)
	end
end

-- `count` tongues of fire up out of the pit, rooted `root` under the floor within `reach` of the middle.
local function tongues(
	mouth: CFrame,
	count: number,
	root: number,
	reach: number,
	tall: NumberRange,
	hold: NumberRange,
	names: { string }
)
	for _ = 1, count do
		local turn = random:NextNumber(0, 2 * math.pi)
		local side = mouth:VectorToWorldSpace(Vector3.new(math.cos(turn), 0, math.sin(turn)))
		local at = mouth.Position + side * random:NextNumber(0, reach) - UP * root
		local lean = math.rad(random:NextNumber(0, 9))
		stand(names, at, UP * math.cos(lean) + side * math.sin(lean), random:NextNumber(tall.Min, tall.Max), {
			Delay = random:NextNumber(0, 0.05),
			Hold = random:NextNumber(hold.Min, hold.Max),
			Rise = 0.14,
			Sink = 0.28,
			Overshoot = 1.2,
		})
	end
end

local function bricks(): { BasePart }
	if #brickTemplates > 0 then return brickTemplates end
	for i, size in { Vector3.new(1, 0.4, 1), Vector3.new(1, 1.2, 1), Vector3.new(2, 0.6, 1) } do
		local brick = Instance.new("Part")
		brick.Name = `Brick{i}`
		brick.Size = size
		brick.Material = Enum.Material.Plastic
		brick.TopSurface = Enum.SurfaceType.Studs
		brick.BottomSurface = Enum.SurfaceType.Inlet
		brick.Anchored = true
		brick.CanCollide = false
		brick.CanQuery = false
		brick.CanTouch = false
		brick.CastShadow = false
		brickTemplates[i] = brick
	end
	return brickTemplates
end

-- The floor under it thrown out of the mouth: its sand and the earth under it, stud bricks bouncing away.
local function throwBricks(mouth: CFrame, floor: Color3, count: number)
	local templates = bricks()
	local earth = floor:Lerp(Color3.fromRGB(112, 90, 75), 0.75)
	local wanted = thrownPieces.Allowed(pieces, count, 0)
	for k = 1, wanted do
		local turn = 2 * math.pi * (k + random:NextNumber(-0.35, 0.35)) / wanted
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local from = mouth.Position + out * random:NextNumber(1, Tune.MOUTH - 0.5) + UP * 0.3
		local velocity = out * random:NextNumber(Tune.BRICK_OUT.Min, Tune.BRICK_OUT.Max)
			+ UP * random:NextNumber(Tune.BRICK_LIFT.Min, Tune.BRICK_LIFT.Max)
		local template = templates[random:NextInteger(1, #templates)]
		thrownPieces.Throw(pieces, template, if k % 3 == 0 then earth else floor, from, velocity, mouth.Position.Y)
	end
end

local function dustAt(mouth: CFrame, count: number, reach: number)
	local made = kitOf()
	for _ = 1, count do
		local turn = random:NextNumber(0, 2 * math.pi)
		emitAt(made.Dust, 1, mouth.Position + Vector3.new(math.cos(turn), 0, math.sin(turn)) * reach + UP * 0.4)
	end
end

local function placeKit(mouth: CFrame)
	local made = kitOf()
	for k, seam in made.Seams do
		seam.CFrame = mouth * CFrame.Angles(0, (k - 1) * math.pi / 2, 0) * CFrame.new(0, 0.05, Tune.SEAM)
	end
	made.Pit.CFrame = mouth * CFrame.new(0, -Tune.LAVA_DEEP + 0.4, 0)
end

-- The floor at `mouth` begins to give: heat seeps up its seams and its dust hops, for `seconds` before it bursts.
-- `floor` is its colour (the map's lid's).
function chestHoleFx.Rumble(mouth: CFrame, floor: Color3, seconds: number)
	placeKit(mouth)
	hole = {
		Mouth = mouth,
		RumbleAt = clock,
		RumbleSeconds = math.max(seconds, 0.05),
		OpenAt = nil,
		FlareAt = nil,
		ClosedAt = nil,
		NextFlame = 0,
	}
	local made = kitOf()
	-- its dust is the floor's own, a little paler
	made.Dust.Color = ColorSequence.new(floor, floor:Lerp(Flame.SootPale, 0.35))
	made.Lamp.CFrame = mouth * CFrame.new(0, Tune.RUMBLE_UP, 0)
	made.Light.Enabled = true
	for _, seep in made.SeamEmitters do
		seep.Enabled = true
	end
end

-- The floor bursts open: its plates heave up, spikes come up through the `gaps` between them and fire bursts out of the pit.
function chestHoleFx.Burst(mouth: CFrame, floor: Color3, gaps: { Vector3 }?)
	local current = hole
	if not current or current.Mouth ~= mouth then
		chestHoleFx.Rumble(mouth, floor, 0.05)
		current = hole
	end
	if not current then return end
	current.OpenAt = clock
	current.RumbleAt = nil
	current.NextFlame = clock + 0.45
	local made = kitOf()
	for _, seep in made.SeamEmitters do
		seep.Enabled = false
	end
	made.Lamp.CFrame = mouth * CFrame.new(0, -Tune.LAVA_DEEP + 1.2, 0)

	crackSpikes(mouth, gaps or evenGaps())
	tongues(
		mouth,
		math.ceil(Tune.GEYSER * shapeShare()),
		Tune.GEYSER_ROOT,
		Tune.MOUTH * 0.45,
		Tune.GEYSER_TALL,
		NumberRange.new(Tune.GEYSER_HOLD, Tune.GEYSER_HOLD + 0.15),
		FIRE
	)
	throwBricks(mouth, floor, Tune.BRICKS)
	emitAt(made.Embers, Tune.BURST_EMBERS, mouth.Position)
	fxLater.Add(later, clock + 0.08, function()
		emitAt(made.Soot, Tune.BURST_SOOT, mouth.Position + UP * 2)
		dustAt(mouth, Tune.BURST_DUST, Tune.RIM_REACH)
	end)
	made.Rising.Enabled = true
end

-- The chest clears the mouth on its way up: fire rushes up after it.
function chestHoleFx.Whoosh(mouth: CFrame)
	local current = hole
	if not current or not current.OpenAt then return end
	current.FlareAt = clock
	tongues(
		mouth,
		Tune.WHOOSH,
		Tune.LAVA_DEEP - 0.5,
		Tune.MOUTH * 0.4,
		Tune.WHOOSH_TALL,
		NumberRange.new(0.2, 0.32),
		FIRE
	)
	emitAt(kitOf().Embers, 6, mouth.Position)
end

-- A plate of the floor slams back down at `at`: dust out from under it.
function chestHoleFx.Knock(at: Vector3)
	emitAt(kitOf().Dust, Tune.KNOCK_DUST, at + UP * 0.4)
end

-- The plates fall back and the floor closes over it: its fire sinks, dust out round the rim, a last breath of soot.
function chestHoleFx.Close(mouth: CFrame)
	local current = hole
	if not current or current.ClosedAt then return end
	current.ClosedAt = clock
	local made = kitOf()
	made.Rising.Enabled = false
	for _, seep in made.SeamEmitters do
		seep.Enabled = false
	end
	dustAt(mouth, Tune.CLOSE_DUST, Tune.RIM_REACH - 1.5)
	emitAt(made.Soot, Tune.CLOSE_SOOT, mouth.Position + UP * 0.5)
end

-- The chest breathes fire out of its mouth at `at` along `up`: `count` tongues `tall` studs, its embers, and its soot
-- rolling up after them.
function chestHoleFx.Breath(at: Vector3, up: Vector3, count: number, tall: NumberRange)
	local made = kitOf()
	local way = up.Unit
	for _ = 1, math.ceil(count * shapeShare()) do
		local turn = random:NextNumber(0, 2 * math.pi)
		local side = paintedShapes.Along(at, way):VectorToWorldSpace(Vector3.new(math.cos(turn), 0, math.sin(turn)))
		local lean = math.rad(random:NextNumber(0, Tune.BREATH_LEAN))
		stand(FIRE, at, way * math.cos(lean) + side * math.sin(lean), random:NextNumber(tall.Min, tall.Max), {
			Delay = random:NextNumber(0, 0.05),
			Hold = random:NextNumber(Tune.BREATH_HOLD.Min, Tune.BREATH_HOLD.Max),
			Rise = 0.1,
			Sink = 0.25,
			Overshoot = 1.2,
		})
	end
	emitAt(made.Embers, Tune.BREATH_EMBERS, at)
	fxLater.Add(later, clock + Tune.BREATH_SOOT_AFTER, function()
		emitAt(made.Soot, Tune.BREATH_SOOT, at + way * 2)
	end)
end

-- The chest's ember lock smouldering on `part` (`offset` in its frame), off until switched on: its embers drift up off
-- it and stay where they were shed, so a flying chest leaves a trail of them. Let go with the part.
function chestHoleFx.Smoulder(part: BasePart, offset: Vector3): ParticleEmitter
	local anchor = Instance.new("Attachment")
	anchor.Name = "Smoulder"
	anchor.Position = offset
	anchor.Parent = part
	local embers = newEmitter("Smoulder", Sprites.BLOCK, anchor)
	houseFire.Tongue(embers, {
		Size = 0.5,
		Life = NumberRange.new(0.9, 1.5),
		Speed = NumberRange.new(2, 5),
		Spread = 60,
		Rise = 4,
		Drag = 1.2,
		Colors = houseFire.LATE_RAMP,
	})
	embers.Rate = Tune.SMOULDER * fxBudget.Share()
	part.Destroying:Once(function()
		scaledEmitters.Remove(particles, embers)
	end)
	return embers
end

-- The chest's lid slams at `at` (its seam): soot and a few embers squeezed out of it.
function chestHoleFx.Slam(at: Vector3)
	local made = kitOf()
	emitAt(made.Soot, Tune.SLAM_SOOT, at)
	emitAt(made.Embers, Tune.SLAM_EMBERS, at)
end

-- A stroke of the chest's wings: cinders shed off each fire stone (`left`, `right`).
function chestHoleFx.Shed(left: Vector3, right: Vector3)
	local made = kitOf()
	for k, at in { left, right } do
		made.WingAnchors[k].WorldPosition = at
		fxBudget.Emit(made.Wings[k], Tune.SHED, at)
	end
end

-- Everything it keeps going let go at once, with no last dust (the stall is gone, or packed up before it burst).
function chestHoleFx.Stop()
	hole = nil
	local made = kit
	if not made then return end
	made.Rising.Enabled = false
	for _, seep in made.SeamEmitters do
		seep.Enabled = false
	end
	lightWritten = 0
	made.Light.Brightness = 0
	made.Light.Enabled = false
end

-- Its light at the kit's clock: 0 when nothing is happening.
local function lightNow(current: THole): number
	if current.ClosedAt then
		local t = (clock - current.ClosedAt) / Tune.OUT_SECONDS
		return Tune.OPEN_LIGHT * math.max(0, 1 - t)
	end
	if current.OpenAt then
		local since = clock - current.OpenAt
		local flash = math.max(0, 1 - since / Tune.FLASH_SECONDS)
		local base = Tune.OPEN_LIGHT + Tune.OPEN_BREATH * math.sin(clock * 2 * math.pi * Tune.BREATH_HZ)
		local value = base + (Tune.BURST_LIGHT - base) * flash * flash
		if current.FlareAt then
			local flare = math.max(0, 1 - (clock - current.FlareAt) / Tune.FLASH_SECONDS)
			value = math.max(value, base + (Tune.WHOOSH_LIGHT - base) * flare * flare)
		end
		return value
	end
	if current.RumbleAt then
		local t = math.clamp((clock - current.RumbleAt) / current.RumbleSeconds, 0, 1)
		return Tune.RUMBLE_LIGHT * t * t
	end
	return 0
end

-- Each frame, `dt` on the match's clock (`scale` its time scale, for what runs on its own clock): its clock, its light,
-- the rumble building, the fire licking, its shapes and bricks.
function chestHoleFx.Step(dt: number, scale: number?)
	local rate = scale or 1
	clock += dt
	scaledEmitters.Set(particles, rate)
	fxLater.Step(later, clock)
	thrownPieces.Step(pieces, rate)
	paintedShapes.Step(shapes, rate)

	local current = hole
	local made = kit
	if not current or not made then return end
	local share = fxBudget.Share()
	if current.RumbleAt then
		local t = math.clamp((clock - current.RumbleAt) / current.RumbleSeconds, 0, 1)
		local seep = math.round(Tune.SEAM_RATE * (0.25 + 0.75 * t) * share / 4)
		if seep ~= seepWritten then
			seepWritten = seep
			for _, emitter in made.SeamEmitters do
				emitter.Rate = seep
			end
		end
		-- the lid's dust hopping, more as it builds
		if random:NextNumber() < Tune.HOP_RATE * t * share * dt * rate then
			local turn = random:NextNumber(0, 2 * math.pi)
			local reach = random:NextNumber(0, Tune.SEAM)
			emitAt(
				made.Dust,
				1,
				current.Mouth.Position + Vector3.new(math.cos(turn), 0, math.sin(turn)) * reach + UP * 0.2
			)
		end
	elseif current.OpenAt and not current.ClosedAt then
		local rising = Tune.EMBER_RATE * share
		if rising ~= risingWritten then
			risingWritten = rising
			made.Rising.Rate = rising
		end
		-- fire licking up out of the lava, a tongue at a time
		if clock >= current.NextFlame then
			current.NextFlame = clock + Tune.FLAME_EVERY / shapeShare()
			tongues(
				current.Mouth,
				1,
				Tune.LAVA_DEEP - 0.3,
				Tune.FLAME_REACH,
				Tune.FLAME_TALL,
				Tune.FLAME_HOLD,
				FIRE_ALL
			)
		end
	end

	local value = math.round(lightNow(current) * 100) / 100
	if value ~= lightWritten then
		lightWritten = value
		made.Light.Brightness = value
		made.Light.Enabled = value > 0
	end
	if current.ClosedAt and clock - current.ClosedAt > Tune.OUT_SECONDS then hole = nil end
end

return chestHoleFx
