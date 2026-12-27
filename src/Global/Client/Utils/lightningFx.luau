-- The Lightning Staff as it is seen, in the house look (VFX.md 30: glowing pixels, square rings) with its lightning
-- DRAWN (VFX.md 13: a picture of a jagged bolt swapped many times a second, never Beams joined in code), in the
-- reference pack's own lightning and as it plays it (SamusDev's Awakened Mage, its thunder strike: the user pointed at
-- it, VFX.md 54): each bolt flashes white, goes dark violet for a beat, flashes again lilac, then breaks up into runs
-- and dissolves into a dust of pixels. A cast throws a flash and sparks off the crystal's tip and short forks off it;
-- the bolt strikes where the shot stops, flinging sparks and forks; every body struck crackles a moment; each jump of
-- the chain (TGun.Chain, Weapons.Chained) arcs body to body on the server's beats, its ends following the bodies. A
-- thunder strike (TGun.Strike) is marked on the floor as it is called, the crystals gather it, and it comes down from
-- the sky in three bolts a beat apart, a flash, a square ring out to its reach, rubble and dust thrown up. At rest the
-- held staff crackles among its crystals, faster as the strike charges and without stop once it is due. First person
-- draws what leaves the staff at a quarter of its size (VFX.md 46's CLOSE_SCALE).
-- Every line of lightning is a strand: four Beams (the bolt as light, its glow, the dark beat's bolt, and a bolt's
-- violet outline) on two attachments, pooled, one whole drawn bolt stretched over each and bowed by the Beams' curve. The look is on templates at ReplicatedStorage.Effects.LightningStaffFx, a place instance, not
-- Rojo, made by Assets/effects/lightning (its README.md); without them nothing is drawn, so this ships before they
-- are pasted. Purely presentation: hits are the server's. Step is the owner's to call once a frame (WeaponController).
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local heldFx = require(script.Parent.heldFx)
local kitLayers = require(script.Parent.kitLayers)
local burstLayers = require(script.Parent.burstLayers)
local thrownPieces = require(script.Parent.thrownPieces)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local lightningFx = {}

-- Where a body is now (its chest), or nil once it is gone: a strand's end follows it while it lives.
export type TPointOf = () -> Vector3?

-- Told of every thunder strike landing (where, its reach, the sound it was called with): the owner shakes the view by
-- how near it is and plays it. This module plays no sound, so its previews run offline.
lightningFx.OnStrike = nil :: ((at: Vector3, radius: number, sound: string?) -> ())?
-- Told of every jump of a chain as it is drawn (the body it reaches, the sound the chain was given).
lightningFx.OnHop = nil :: ((at: Vector3, sound: string?) -> ())?

local KIT = "LightningStaffFx"
local emit = burstLayers.Emit
local roll = burstLayers.Roll
local between = burstLayers.Between

-- The pack's colours (make_lightning_effects_rbxmx.py): the white flash, lilac, the pale lilac the bolt fades through.
local FLASH = ColorSequence.new(Color3.fromRGB(255, 253, 255))
local LILAC = ColorSequence.new(Color3.fromRGB(226, 201, 255))
local PALE = ColorSequence.new(Color3.fromRGB(191, 172, 255))

local Tune = table.freeze({
	-- The shapes the pictures are drawn in, by how many times longer than wide (make_lightning_sprites.py's CLASSES):
	-- a strand takes the nearest, so its pixels are never stretched more than about 1.5 times.
	SHAPES = { { Name = "Short", Aspect = 3 }, { Name = "Mid", Aspect = 7 }, { Name = "Long", Aspect = 15 } },
	-- How far a strand bows: each end leaves its line leaning this much (tan of the angle) toward one side, the far
	-- end the same side (a bow) or the other (an S), so a long bolt is never a straight band.
	BOW = NumberRange.new(0.12, 0.32),
	-- A crackle's picture is swapped for another this often; a bolt's holds through each of its beats and is
	-- another bolt at the next (the pack's strike: each flash a new shape).
	FRAME_SECONDS = 1 / 30,
	-- The pack's beats, as shares of a bolt's life: flashing white, dark violet, flashing again lilac, broken into
	-- runs, then dust. A crackle (forks, arcs on the staff and on bodies) has no dark beat: whole, broken, dust.
	BEAT_DARK = 0.14,
	BEAT_AGAIN = 0.26,
	BEAT_BROKEN = 0.5,
	BEAT_DUST = 0.72,
	CRACKLE_BROKEN = 0.45,
	CRACKLE_DUST = 0.7,
	-- The bolt: this wide and long-lived; a second, thinner strand of another picture braided with it.
	BOLT_WIDTH = 3,
	BOLT_SECONDS = 0.36,
	BRAID_WIDTH = 0.55,
	BRAID_SECONDS = 0.24,
	-- In first person the bolt leaves the crystal this wide, widening to its own width at its far end: a hand from the
	-- eye, its full width filled the screen.
	CLOSE_START_WIDTH = 0.1,
	CLOSE_SCALE = 0.25,
	-- A jump of the chain, body to body.
	ARC_WIDTH = 2.4,
	ARC_SECONDS = 0.34,
	-- Short forks flung off a strike and off the crystal on a cast.
	FORK_WIDTH = 1,
	FORK_SECONDS = 0.16,
	FORKS = NumberRange.new(2, 3),
	FORK_LENGTH = NumberRange.new(1.6, 3.2),
	CAST_FORKS = NumberRange.new(2, 3),
	CAST_FORK_LENGTH = NumberRange.new(0.9, 1.8),
	-- A struck body crackles this long: a short arc across its chest every BUZZ_EVERY, within BUZZ_REACH of it.
	BUZZ_SECONDS = 0.45,
	BUZZ_EVERY = 0.06,
	BUZZ_REACH = 1.1,
	BUZZ_WIDTH = 0.6,
	BUZZ_ARC_SECONDS = 0.12,
	MAX_BUZZING = 12,
	-- The held staff: an arc among its crystals every IDLE_EVERY seconds at rest, as often as CHARGED_EVERY with the
	-- strike charged full (in between by the charge), and for HOT_SECONDS after a cast as often too. The crystals
	-- stand IDLE_BACK studs back from the tip and IDLE_ACROSS either side of its line (the model's, scaled with it). A
	-- pixel drifts off them with each arc, three while the strike is due.
	IDLE_EVERY = NumberRange.new(0.15, 0.4),
	CHARGED_EVERY = NumberRange.new(0.04, 0.09),
	HOT_SECONDS = 0.55,
	IDLE_BACK = 1.3,
	IDLE_ACROSS = 0.8,
	IDLE_WIDTH = 0.7,
	IDLE_ARC_SECONDS = 0.14,
	-- The thunder strike: three bolts from SKY_HEIGHT studs over where it lands (their tops wandering SKY_WANDER off
	-- it), SKY_BEATS seconds apart (the pack's strike summons three a tick apart), SKY_WIDTHS wide, each lit
	-- SKY_SECONDS; SKY_FORKS forks run off along the floor; a light SKY_LIGHT times a strike's.
	SKY_HEIGHT = 55,
	SKY_WANDER = 5,
	SKY_BEATS = { 0, 0.05, 0.1 },
	SKY_WIDTHS = { 7, 4.5, 4 },
	SKY_SECONDS = 0.55,
	SKY_FORKS = NumberRange.new(5, 7),
	SKY_FORK_LENGTH = NumberRange.new(3, 7),
	SKY_FORK_WIDTH = 1.8,
	SKY_LIGHT = 1.7,
	SKY_LIGHT_RANGE = 30,
	-- The strike's burst is drawn for this reach (make_lightning_effects_rbxmx.py's REACH) and grown to the gun's.
	THUNDER_DRAWN = 10,
	-- Stud bricks the strike throws up off the floor, in the floor's colour.
	BRICKS = NumberRange.new(8, 12),
	BRICK_OUT = NumberRange.new(6, 16),
	BRICK_UP = NumberRange.new(22, 40),
	PIECE_PARTS = 40,
	-- The gathering as the staff is raised: pixels drawn in to the head and arcs from round it into the crystals.
	GATHER_ARCS = 5,
	GATHER_REACH = 2.2,
	-- A blink of light where a strike lands and at the crystal, near the camera only.
	LIGHT_COLOR = Color3.fromRGB(190, 150, 255),
	LIGHT_RANGE = 12,
	LIGHT_BRIGHTNESS = 0.28,
	LIGHT_SECONDS = 0.07,
	LIGHT_NEAR = 120,
	LIGHTS = 6,
	-- Strands drawn at once at most: past it the oldest is cut short.
	MAX_STRANDS = 72,
	-- Nothing is drawn this far from the camera.
	FAR = 300,
	-- A body that jumped this far between two frames was parked out of view: its arc keeps its last point.
	JUMP_LIMIT = 60,
	-- Counts a burst throws, by template and layer (a NumberRange each, so no two match).
	CAST = {
		Wash = NumberRange.new(1, 1),
		Core = NumberRange.new(1, 1),
		Pixels = NumberRange.new(6, 9),
		Sparks = NumberRange.new(4, 6),
	},
	STRIKE = {
		Wash = NumberRange.new(1, 1),
		Core = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Pixels = NumberRange.new(5, 8),
		Shade = NumberRange.new(2, 3),
		Sparks = NumberRange.new(5, 8),
	},
	BUZZ = { Pixels = NumberRange.new(1, 2) },
	MARK = { Close = NumberRange.new(1, 1), Pool = NumberRange.new(1, 1), Rise = NumberRange.new(10, 14) },
	THUNDER = {
		Wash = NumberRange.new(1, 1),
		Under = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
		Core = NumberRange.new(1, 1),
		Slit = NumberRange.new(4, 6),
		DarkSlit = NumberRange.new(2, 3),
		Afterglow = NumberRange.new(1, 1),
		Rays = NumberRange.new(12, 16),
		Streaks = NumberRange.new(12, 16),
		Pops = NumberRange.new(4, 6),
		Glints = NumberRange.new(8, 11),
		Pixels = NumberRange.new(9, 12),
		Shell = NumberRange.new(10, 14),
		ShellShade = NumberRange.new(4, 6),
		Jump = NumberRange.new(8, 11),
		Scorch = NumberRange.new(1, 1),
		Puffs = NumberRange.new(4, 6),
	},
	-- The floor's dust thrown flat round the strike: this many puffs, each along its own way (an emitter's spread is
	-- a cone, never a disc).
	DUST_FLAT = { Dust = NumberRange.new(1, 1) },
	DUST_THROWS = 9,
	GATHER = { Pixels = NumberRange.new(10, 14) },
	-- A strand's width and brightness are written when they have moved this much (a write re-renders the Beam).
	WRITE_STEP = 0.02,
})

-- A strand's stage: the picture set it shows (1 whole, 2 broken, 3 dust).
type TStage = number

-- One line of lightning: its Beams on its two attachments under a host (Workspace.Terrain for one in the world, where
-- an attachment's CFrame is its world CFrame; the staff's part for one riding it). Its ends follow FromPoint and
-- ToPoint while they answer, else stay at From and To. Lit for Life seconds from Born, through the pack's beats when
-- `IsBolt`, a crackle's stages else.
type TStrand = {
	Core: Beam,
	Glow: Beam,
	Shade: Beam,
	Halo: Beam,
	-- The four, for what is written to all alike.
	Beams: { Beam },
	A0: Attachment,
	A1: Attachment,
	FromPoint: TPointOf?,
	ToPoint: TPointOf?,
	From: Vector3,
	To: Vector3,
	-- The side it bows to (across its line) and how far each end leans that way (Tune.BOW; the far end's sign makes
	-- it a bow or an S).
	BowSide: Vector3,
	Bow0: number,
	Bow1: number,
	-- The way it leaves its start in place of its line's (a bolt bent onto where it goes while the shooter's aim still
	-- swings there: Bolt), nil for straight off it.
	Leave: Vector3?,
	-- The pictures of the shape nearest its own, and the beat a bolt is in (a new picture each).
	Pictures: TPictures,
	Beat: number,
	Born: number,
	Life: number,
	Width: number,
	StartWidth: number,
	IsBolt: boolean,
	NextFrameAt: number,
	Frame: number,
	Stage: TStage,
	-- What was written last, so a frame writes only what changed.
	ColorKey: ColorSequence?,
	IsDark: boolean,
	IsEdged: boolean,
	Thin: number,
	Light: number,
}

-- A chain's arcs still to draw: each body's point (the first the body the bolt stopped in), the last place each was
-- seen, and when the first jump is due (the jump after it CHAIN_HOP_SECONDS later, the server's beats).
type TChain = {
	Points: { TPointOf },
	Seen: { Vector3? },
	StartAt: number,
	Next: number,
	HopSeconds: number,
	Sound: string?,
}

type TBuzz = { Point: TPointOf, Until: number, NextAt: number }

-- A thunder strike called: where it lands, how far it reaches, when, and its next bolt from the sky.
type TSky = { At: Vector3, Radius: number, LandAt: number, Next: number, Sound: string? }

-- One shape's pictures: the core's and the glow's by stage (1 whole, 2 broken, 3 dust), each a list of frames, and
-- the whole stage's outline.
type TPictures = { Core: { { string } }, Glow: { { string } }, Edge: { string } }

local kit = heldFx.Kit(kitLayers.New({
	Wash = true,
	Frame = true,
	Echo = true,
	Close = true,
	Pool = true,
	Under = true,
	Scorch = true,
}))
local pictures: { TPictures } = {}
for index in Tune.SHAPES do
	pictures[index] = { Core = { {}, {}, {} }, Glow = { {}, {}, {} }, Edge = {} }
end
local strands: { TStrand } = {}
-- Strands done with, by the instance their attachments are under: a strand is never moved to another host (ror's
-- playback lost a bolt whose attachments had ridden the staff before).
local spareStrands: { [Instance]: { TStrand } } = {}
local chains: { TChain } = {}
local buzzing: { TBuzz } = {}
local skies: { TSky } = {}
local castRigs: { [Attachment]: burstLayers.TLayers } = {}
-- The pixels drifting off each held staff's crystals, and the gathering drawn in to them, riding it.
local crackles: { [Attachment]: burstLayers.TLayers } = {}
local gathers: { [Attachment]: burstLayers.TLayers } = {}
local lights: { { Light: PointLight, OffAt: number } } = {}
local nextLight = 1
local pieces = thrownPieces.NewPool("LightningFxBits", Tune.PIECE_PARTS)
local bricks: { BasePart } = {}
-- The staff held now (Hold), when its next idle arc is due, until when it crackles hot after a cast, and its strike's
-- charge (SetCharge).
local heldMuzzle: Attachment? = nil
local nextIdleAt = 0
local hotUntil = 0
local charge, isChargeFull = 0, false
local random = Random.new()

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	if not folder then return nil end

	for index, shape in Tune.SHAPES do
		local set = pictures[index]
		local edges = folder:FindFirstChild(`{shape.Name}Edge`)
		if not edges then return nil end
		table.clear(set.Edge)
		for stage, suffix in { "Frames", "Broken", "Dust" } do
			local cores = folder:FindFirstChild(`{shape.Name}Core{suffix}`)
			local glows = folder:FindFirstChild(`{shape.Name}Glow{suffix}`)
			if not cores or not glows then return nil end
			table.clear(set.Core[stage])
			table.clear(set.Glow[stage])
			for frame = 1, #cores:GetChildren() do
				local core = cores:FindFirstChild(tostring(frame))
				local glow = glows:FindFirstChild(tostring(frame))
				if not core or not glow or not core:IsA("Decal") or not glow:IsA("Decal") then break end
				set.Core[stage][frame] = core.Texture
				set.Glow[stage][frame] = glow.Texture
			end
		end
		if #set.Core[1] == 0 then return nil end
		for frame = 1, #set.Core[1] do
			local edge = edges:FindFirstChild(tostring(frame))
			if not edge or not edge:IsA("Decal") then return nil end
			set.Edge[frame] = edge.Texture
		end
	end
	table.clear(bricks)
	local debris = folder:FindFirstChild("Debris")
	if debris then
		for _, brick in debris:GetChildren() do
			if brick:IsA("BasePart") then bricks[#bricks + 1] = brick end
		end
	end
	kit.Templates = folder
	return folder
end

local function isNear(at: Vector3, range: number): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - at).Magnitude <= range
end

local function flashLight(at: Vector3, brightness: number, range: number, now: number, seconds: number?)
	if not isNear(at, Tune.LIGHT_NEAR) then return end
	local slot = lights[nextLight]
	if not slot then
		local holder = Instance.new("Attachment")
		holder.Name = "LightningLight"
		holder.Parent = Workspace.Terrain
		local light = Instance.new("PointLight")
		light.Color = Tune.LIGHT_COLOR
		light.Shadows = false
		light.Enabled = false
		light.Parent = holder
		slot = { Light = light, OffAt = 0 }
		lights[nextLight] = slot
	end
	nextLight = nextLight % Tune.LIGHTS + 1
	local light = slot.Light;
	(light.Parent :: Attachment).CFrame = CFrame.new(at)
	light.Brightness = brightness
	light.Range = range
	light.Enabled = true
	slot.OffAt = now + (seconds or Tune.LIGHT_SECONDS)
end

-- A burst of template `name` at `at` (+Y along `up`), grown to `size`.
local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- A copy of template `name` riding `muzzle`'s part at `offset` off it, made once a muzzle.
local function riding(
	cache: { [Attachment]: burstLayers.TLayers },
	name: string,
	muzzle: Attachment,
	offset: CFrame
): burstLayers.TLayers?
	local found = cache[muzzle]
	if found then return found end
	local folder = templates()
	local template = if folder then folder:FindFirstChild(name) else nil
	local host = muzzle.Parent
	if not template or not host then return nil end
	local copy = template:Clone() :: Attachment
	copy.CFrame = muzzle.CFrame * offset
	copy.Parent = host
	local emitters = {}
	for _, child in copy:GetChildren() do
		if child:IsA("ParticleEmitter") then emitters[child.Name] = child end
	end
	local made = { Attachment = copy, Emitters = emitters }
	cache[muzzle] = made
	muzzle.Destroying:Once(function()
		cache[muzzle] = nil
	end)
	return made
end

-- ================================================================ Strands

local function randomUnit(): Vector3
	local unit = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
	return if unit.Magnitude > 1e-3 then unit.Unit else Vector3.yAxis
end

local function newStrand(folder: Instance, host: Instance): TStrand?
	local beams = {}
	for index, name in { "BoltCore", "BoltGlow", "BoltShade", "BoltHalo" } do
		local template = folder:FindFirstChild(name)
		if not template or not template:IsA("Beam") then return nil end
		beams[index] = template
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent = host
	a1.Parent = host
	local copies = table.create(4)
	for index, template in beams do
		local beam = template:Clone()
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Enabled = false
		beam.Parent = Workspace.Terrain
		copies[index] = beam
	end
	return {
		Core = copies[1],
		Glow = copies[2],
		Shade = copies[3],
		Halo = copies[4],
		Beams = copies,
		A0 = a0,
		A1 = a1,
		FromPoint = nil,
		ToPoint = nil,
		From = Vector3.zero,
		To = Vector3.zero,
		BowSide = Vector3.xAxis,
		Bow0 = 0,
		Bow1 = 0,
		Leave = nil,
		Pictures = pictures[1],
		Beat = 1,
		Born = 0,
		Life = 0,
		Width = 1,
		StartWidth = 1,
		IsBolt = false,
		NextFrameAt = 0,
		Frame = 1,
		Stage = 1,
		ColorKey = nil,
		IsDark = false,
		IsEdged = false,
		Thin = 1,
		Light = 1,
	}
end

local function destroyStrand(strand: TStrand)
	for _, beam in strand.Beams do
		beam:Destroy()
	end
end

local function release(strand: TStrand)
	for _, beam in strand.Beams do
		beam.Enabled = false
	end
	strand.FromPoint = nil
	strand.ToPoint = nil
	-- A host gone (a staff put away) took its attachments with it: the strand goes too.
	local host = strand.A0.Parent
	if not host then
		destroyStrand(strand)
		return
	end
	local spare = spareStrands[host]
	if not spare then
		local made: { TStrand } = {}
		spare = made
		spareStrands[host] = made
		-- A staff's pool goes with it, or its Beams would stay under Terrain for good.
		if host ~= Workspace.Terrain then
			host.Destroying:Once(function()
				spareStrands[host] = nil
				for _, each in made do
					destroyStrand(each)
				end
			end)
		end
	end
	spare[#spare + 1] = strand
end

local function setFrame(strand: TStrand, stage: TStage, frame: number)
	strand.Stage = stage
	strand.Frame = frame
	local set = strand.Pictures
	local texture = set.Core[stage][frame]
	strand.Core.Texture = texture
	strand.Shade.Texture = texture
	strand.Glow.Texture = set.Glow[stage][frame]
	if stage == 1 then strand.Halo.Texture = set.Edge[frame] end
end

-- Another frame than `frame` of `count`.
local function otherFrame(frame: number, count: number): number
	if count < 2 then return 1 end
	return (frame + random:NextInteger(0, count - 2)) % count + 1
end

-- Its ends at From and To, each leaning toward its bow side so the Beams' curve bows the strand out and back.
local function placeEnds(strand: TStrand)
	local from, to = strand.From, strand.To
	local span = to - from
	local length = span.Magnitude
	if length < 1e-3 then
		strand.A0.CFrame = CFrame.new(from)
		strand.A1.CFrame = CFrame.new(to)
		return
	end
	local way = span / length
	-- The side kept across the line as its ends move: a body walking round would turn it along the line.
	local side = strand.BowSide - way * strand.BowSide:Dot(way)
	side = if side.Magnitude > 1e-3 then side.Unit else way:Cross(Vector3.yAxis)
	if side.Magnitude < 1e-3 then side = Vector3.xAxis end
	strand.BowSide = side
	-- A Beam leaves Attachment0 along its X axis and comes in to Attachment1 along its X axis.
	local up = way:Cross(side)
	local out = ((strand.Leave or way) + side * strand.Bow0).Unit
	strand.A0.CFrame = CFrame.fromMatrix(from, out, (up - out * up:Dot(out)).Unit)
	strand.A1.CFrame = CFrame.fromMatrix(to, (way - side * strand.Bow1).Unit, up)
	local curve = length / 3
	for _, beam in strand.Beams do
		beam.CurveSize0 = curve
		beam.CurveSize1 = curve
	end
end

local function setColor(strand: TStrand, color: ColorSequence)
	if strand.ColorKey == color then return end
	strand.ColorKey = color
	strand.Core.Color = color
end

-- The pictures drawn nearest a strand's shape, by ratio of length over width (halfway between 3 and 7 is 4.6).
local function picturesFor(length: number, width: number): TPictures
	local aspect = length / math.max(width, 1e-3)
	local best, nearest = pictures[1], math.huge
	for index, shape in Tune.SHAPES do
		local off = math.abs(math.log(aspect / shape.Aspect))
		if off < nearest then
			best, nearest = pictures[index], off
		end
	end
	return best
end

-- The core's and the glow's authored brightness, read once.
local coreBright, glowBright = 2, 1.3
local brightRead = false

-- A strand from `from` to `to` (in `host`'s space: the world's under Terrain), `width` wide (`startWidth` at its
-- `from` end), lit `life` seconds through the pack's beats when `isBolt`; nil while the place lacks the kit.
local function drawStrand(
	host: Instance,
	from: Vector3,
	to: Vector3,
	width: number,
	life: number,
	isBolt: boolean,
	startWidth: number?
): TStrand?
	local folder = templates()
	if not folder then return nil end
	if #strands >= Tune.MAX_STRANDS then release(table.remove(strands, 1) :: TStrand) end
	local spare = spareStrands[host]
	local taken = if spare then table.remove(spare) else nil
	if not taken then taken = newStrand(folder, host) end
	if not taken then return nil end
	if not brightRead then
		brightRead = true
		coreBright, glowBright = taken.Core.Brightness, taken.Glow.Brightness
	end

	local now = heldFx.Now()
	taken.Pictures = picturesFor((to - from).Magnitude, width)
	taken.Beat = 1
	taken.From = from
	taken.To = to
	taken.BowSide = randomUnit()
	taken.Bow0 = between(Tune.BOW)
	taken.Bow1 = between(Tune.BOW) * (random:NextInteger(0, 1) * 2 - 1)
	taken.Leave = nil
	placeEnds(taken)
	taken.Born = now
	taken.Life = life
	taken.Width = width
	taken.StartWidth = startWidth or width
	taken.IsBolt = isBolt
	taken.NextFrameAt = now + Tune.FRAME_SECONDS
	taken.IsDark = false
	taken.IsEdged = isBolt
	taken.Thin = 1
	taken.Light = 1
	for _, beam in taken.Beams do
		beam.Width0 = taken.StartWidth
		beam.Width1 = width
	end
	taken.Core.Brightness = coreBright
	taken.Glow.Brightness = glowBright
	taken.Core.Enabled = true
	taken.Glow.Enabled = true
	taken.Shade.Enabled = false
	taken.Halo.Enabled = isBolt
	setColor(taken, if isBolt then FLASH else LILAC)
	setFrame(taken, 1, random:NextInteger(1, #taken.Pictures.Core[1]))
	strands[#strands + 1] = taken
	return taken
end

-- Where a strand is in its life: its beat (a bolt's 1 flash, 2 dark, 3 the flash again to its end; a crackle's
-- always 1), its stage, its colour and how lit (0 to 1).
local function beatOf(strand: TStrand, share: number): (number, TStage, ColorSequence, number)
	if not strand.IsBolt then
		if share < Tune.CRACKLE_BROKEN then return 1, 1, LILAC, 1 end
		if share < Tune.CRACKLE_DUST then return 1, 2, LILAC, 0.85 end
		return 1, 3, PALE, 0.7 * (1 - (share - Tune.CRACKLE_DUST) / (1 - Tune.CRACKLE_DUST))
	end
	if share < Tune.BEAT_DARK then return 1, 1, FLASH, 1 end
	if share < Tune.BEAT_AGAIN then return 2, 1, LILAC, 0 end
	if share < Tune.BEAT_BROKEN then return 3, 1, LILAC, 0.9 end
	if share < Tune.BEAT_DUST then return 3, 2, LILAC, 0.75 end
	return 3, 3, PALE, 0.65 * (1 - (share - Tune.BEAT_DUST) / (1 - Tune.BEAT_DUST))
end

-- Where a followed end is now: its point's answer, or `last` while the body is gone or jumped out of view.
local function follow(point: TPointOf?, last: Vector3): Vector3
	local at = if point then point() else nil
	if not at or (at - last).Magnitude >= Tune.JUMP_LIMIT then return last end
	return at
end

local function stepStrand(strand: TStrand, now: number): boolean
	local age = now - strand.Born
	if age >= strand.Life then return false end

	local share = age / strand.Life
	local beat, stage, color, light = beatOf(strand, share)
	local isDark = beat == 2
	if isDark ~= strand.IsDark then
		strand.IsDark = isDark
		strand.Shade.Enabled = isDark
		strand.Core.Enabled = not isDark
		strand.Glow.Enabled = not isDark
	end
	-- A bolt's violet edge goes with it through its bright and dark beats, and is gone as it breaks up: paint cannot
	-- fade by its Brightness.
	local isEdged = strand.IsBolt and stage == 1
	if isEdged ~= strand.IsEdged then
		strand.IsEdged = isEdged
		strand.Halo.Enabled = isEdged
	end
	setColor(strand, color)
	if math.abs(light - strand.Light) >= Tune.WRITE_STEP then
		strand.Light = light
		strand.Core.Brightness = coreBright * light
		strand.Glow.Brightness = glowBright * light
	end
	local thin = 1 - 0.35 * share
	if strand.Thin - thin >= Tune.WRITE_STEP then
		strand.Thin = thin
		local startWidth, width = strand.StartWidth * thin, strand.Width * thin
		for _, beam in strand.Beams do
			beam.Width0 = startWidth
			beam.Width1 = width
		end
	end

	local count = #strand.Pictures.Core[stage]
	if beat ~= strand.Beat then
		strand.Beat = beat
		setFrame(strand, stage, otherFrame(strand.Frame, count))
	elseif stage ~= strand.Stage then
		setFrame(strand, stage, math.min(strand.Frame, count))
	elseif not strand.IsBolt and now >= strand.NextFrameAt then
		strand.NextFrameAt = now + Tune.FRAME_SECONDS
		setFrame(strand, stage, otherFrame(strand.Frame, count))
	end

	local from, to = follow(strand.FromPoint, strand.From), follow(strand.ToPoint, strand.To)
	if from ~= strand.From or to ~= strand.To then
		strand.From, strand.To = from, to
		placeEnds(strand)
	end
	return true
end

-- Forks flung off `at` in the world, away from where the lightning came from (`back` points to it).
local function forks(at: Vector3, back: Vector3, count: number)
	local away = if back.Magnitude > 1e-3 then -back.Unit else Vector3.zero
	for _ = 1, count do
		local way = (randomUnit() + away * 0.6).Unit
		local reach = between(Tune.FORK_LENGTH)
		drawStrand(Workspace.Terrain, at, at + way * reach, Tune.FORK_WIDTH, Tune.FORK_SECONDS, false)
	end
end

-- Where a line of lightning lands: the strike's flash and its forks, a blink of light.
local function strike(at: Vector3, back: Vector3, now: number)
	burst("Strike", Tune.STRIKE, at, back)
	forks(at, back, roll(Tune.FORKS))
	flashLight(at, Tune.LIGHT_BRIGHTNESS, Tune.LIGHT_RANGE, now)
end

local function startBuzz(point: TPointOf, now: number)
	for _, entry in buzzing do
		if entry.Point == point then
			entry.Until = now + Tune.BUZZ_SECONDS
			return
		end
	end
	if #buzzing >= Tune.MAX_BUZZING then table.remove(buzzing, 1) end
	buzzing[#buzzing + 1] = { Point = point, Until = now + Tune.BUZZ_SECONDS, NextAt = now }
end

-- ================================================================ What the game calls

-- A cast off the staff whose crystal's tip is `muzzle`: a flash and sparks puffed down the shot, forks off the
-- crystal riding the staff, a blink of light; it crackles quickly for a moment after.
function lightningFx.Cast(muzzle: Attachment, isClose: boolean)
	local folder = templates()
	if not folder then return end
	local now = heldFx.Now()
	local holder = muzzle:FindFirstAncestorWhichIsA("Model")
	-- A first-person copy is the staff scaled down: the crystals' offsets are in its own studs.
	local gunScale = if holder then holder:GetScale() else 1
	local rig = castRigs[muzzle]
	local template = folder:FindFirstChild("Cast")
	if not rig and template then
		local copy = template:Clone() :: Attachment
		local scale = if isClose then Tune.CLOSE_SCALE else 1
		copy.CFrame = muzzle.CFrame * copy.CFrame
		local emitters = {}
		for _, child in copy:GetChildren() do
			if not child:IsA("ParticleEmitter") then continue end
			emitters[child.Name] = child
			if scale == 1 then continue end
			local keys = {}
			for i, key in child.Size.Keypoints do
				keys[i] = NumberSequenceKeypoint.new(key.Time, key.Value * scale, key.Envelope * scale)
			end
			child.Size = NumberSequence.new(keys)
			child.Speed = NumberRange.new(child.Speed.Min * scale, child.Speed.Max * scale)
		end
		copy.Parent = muzzle.Parent
		local made = { Attachment = copy, Emitters = emitters }
		rig = made
		castRigs[muzzle] = made
		muzzle.Destroying:Once(function()
			castRigs[muzzle] = nil
		end)
	end
	if rig then
		for layer, range in Tune.CAST do
			emit(rig, layer, roll(range))
		end
	end

	-- No forks off the crystal in first person: they ran up out of the head to the top of the screen.
	local host = muzzle.Parent
	if host and not isClose then
		local tip = muzzle.CFrame
		local scale = gunScale * (if isClose then Tune.CLOSE_SCALE * 2 else 1)
		for _ = 1, roll(Tune.CAST_FORKS) do
			-- Forward and out, never back: in first person a fork toward the eye filled the bottom of the screen.
			local way = (tip:VectorToWorldSpace(Vector3.new(0, 0, -1.4)) + randomUnit() * 0.8).Unit
			local reach = between(Tune.CAST_FORK_LENGTH) * scale
			local fork = tip.Position + way * reach
			drawStrand(host, tip.Position, fork, Tune.FORK_WIDTH * scale, Tune.FORK_SECONDS, false)
		end
	end
	flashLight(muzzle.WorldPosition, Tune.LIGHT_BRIGHTNESS * (if isClose then 0.4 else 1), Tune.LIGHT_RANGE, now)
	if muzzle == heldMuzzle then hotUntil = now + Tune.HOT_SECONDS end
end

-- The bolt from `from` (the crystal's tip) to `to`, where the shot stops: on a body when `struck` says where that body
-- is (it crackles a moment), on the arena when `isWall`, else in the air at the end of its reach. `leave`, when
-- given, is the way it leaves the tip (the shooter's aim still swinging onto `to`), and it bends from there onto `to`.
function lightningFx.Bolt(
	from: Vector3,
	to: Vector3,
	isClose: boolean,
	struck: TPointOf?,
	isWall: boolean,
	leave: Vector3?
)
	if not isNear(from, Tune.FAR) and not isNear(to, Tune.FAR) then return end
	local now = heldFx.Now()
	local startWidth = if isClose then Tune.CLOSE_START_WIDTH else Tune.BOLT_WIDTH
	local bolt = drawStrand(Workspace.Terrain, from, to, Tune.BOLT_WIDTH, Tune.BOLT_SECONDS, true, startWidth)
	local braid = Tune.BOLT_WIDTH * Tune.BRAID_WIDTH
	local braided =
		drawStrand(Workspace.Terrain, from, to, braid, Tune.BRAID_SECONDS, false, startWidth * Tune.BRAID_WIDTH)
	if leave and bolt then
		bolt.Leave = leave
		placeEnds(bolt)
	end
	if leave and braided then
		braided.Leave = leave
		placeEnds(braided)
	end
	if not struck and not isWall then return end

	strike(to, from - to, now)
	if struck then startBuzz(struck, now) end
end

-- The chain's jumps (Weapons.Chained): `points[1]` is the body the bolt stopped in, each after it the next body
-- struck, `hopSeconds` apart from the first, which is due one hop from now. A body this client does not draw (nil
-- from the start) ends the arcs there. `sound` goes to OnHop with each jump.
function lightningFx.Chain(points: { TPointOf }, hopSeconds: number, sound: string?)
	if #points < 2 then return end
	chains[#chains + 1] = {
		Points = points,
		Seen = table.create(#points),
		StartAt = heldFx.Now(),
		Next = 1,
		HopSeconds = hopSeconds,
		Sound = sound,
	}
end

-- A thunder strike called down on the floor at `at` (TGun.Strike): marked there now, landing in `delay` seconds,
-- reaching `radius` studs. `sound` goes to OnStrike as it lands.
function lightningFx.Strike(at: Vector3, delay: number, radius: number, sound: string?)
	if not isNear(at, Tune.FAR) then return end
	local drawn = radius / Tune.THUNDER_DRAWN
	burst("Mark", Tune.MARK, at + Vector3.yAxis * 0.1, Vector3.yAxis, drawn)
	skies[#skies + 1] = { At = at, Radius = radius, LandAt = heldFx.Now() + delay, Next = 1, Sound = sound }
end

-- The staff whose crystal's tip is `muzzle` is raised to call a strike: pixels and arcs drawn in to its crystals.
function lightningFx.Raise(muzzle: Attachment, isClose: boolean)
	local folder = templates()
	if not folder then return end
	local gather = riding(gathers, "Gather", muzzle, CFrame.new(0, 0, Tune.IDLE_BACK * 0.4))
	if gather then emit(gather, "Pixels", roll(Tune.GATHER.Pixels)) end
	local host = muzzle.Parent
	if not host then return end
	local holder = muzzle:FindFirstAncestorWhichIsA("Model")
	-- A third of it in first person: a hand from the eye, its arcs ran off the top of the screen.
	local scale = (if holder then holder:GetScale() else 1) * (if isClose then 0.3 else 1)
	local tip = muzzle.CFrame
	for _ = 1, Tune.GATHER_ARCS do
		local out = tip.Position + randomUnit() * Tune.GATHER_REACH * scale
		drawStrand(host, out, tip.Position, Tune.IDLE_WIDTH * 1.4 * scale, Tune.FORK_SECONDS * 1.5, false)
	end
end

-- The staff held by this client's player, its crystal's tip at `muzzle` (the first-person copy's in first person; nil
-- when none is held): it crackles at rest. Called every frame.
function lightningFx.Hold(muzzle: Attachment?)
	if muzzle == heldMuzzle then return end
	heldMuzzle = muzzle
	nextIdleAt = heldFx.Now() + between(Tune.IDLE_EVERY)
end

-- The held staff's strike charge: `share` of the way (0 to 1), and whether the next cast calls it. Its crackle runs
-- faster as it charges, without stop once it is due.
function lightningFx.SetCharge(share: number, isFull: boolean)
	charge, isChargeFull = share, isFull
end

-- ================================================================ Each frame

local function stepChain(chain: TChain, now: number): boolean
	local points, seen = chain.Points, chain.Seen
	while chain.Next < #points do
		local hop = chain.Next
		if now < chain.StartAt + hop * chain.HopSeconds then return true end
		chain.Next += 1
		local fromPoint, toPoint = points[hop], points[hop + 1]
		local from = fromPoint() or seen[hop]
		local to = toPoint()
		if not from or not to then return false end
		seen[hop] = from
		seen[hop + 1] = to
		local arc = drawStrand(Workspace.Terrain, from, to, Tune.ARC_WIDTH, Tune.ARC_SECONDS, true)
		if arc then
			arc.FromPoint = fromPoint
			arc.ToPoint = toPoint
		end
		strike(to, from - to, now)
		startBuzz(toPoint, now)
		local onHop = lightningFx.OnHop
		if onHop then onHop(to, chain.Sound) end
	end
	return false
end

local function stepBuzz(entry: TBuzz, now: number): boolean
	if now >= entry.Until then return false end
	if now < entry.NextAt then return true end
	entry.NextAt = now + Tune.BUZZ_EVERY
	local at = entry.Point()
	if not at then return false end
	local from = at + randomUnit() * Tune.BUZZ_REACH
	local to = at + randomUnit() * Tune.BUZZ_REACH
	drawStrand(Workspace.Terrain, from, to, Tune.BUZZ_WIDTH, Tune.BUZZ_ARC_SECONDS, false)
	burst("Buzz", Tune.BUZZ, at)
	return true
end

-- The floor's colour under `at`, for its bricks.
local function floorColor(at: Vector3): Color3?
	local hit = sightCast(at + Vector3.yAxis, -Vector3.yAxis * 3)
	if not hit then return nil end
	local part = hit.Instance
	if part:IsA("Terrain") then return part:GetMaterialColor(hit.Material) end
	return if part:IsA("BasePart") then part.Color else nil
end

-- The stud bricks a strike throws up off the floor at `at`, in its colour.
local function throwBricks(at: Vector3)
	local color = floorColor(at)
	local camera = Workspace.CurrentCamera
	if #bricks == 0 or not color or not camera then return end
	local allowed = thrownPieces.Allowed(pieces, roll(Tune.BRICKS), (camera.CFrame.Position - at).Magnitude)
	for _ = 1, allowed do
		local angle = random:NextNumber(0, 2 * math.pi)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local velocity = out * between(Tune.BRICK_OUT) + Vector3.yAxis * between(Tune.BRICK_UP)
		thrownPieces.Throw(pieces, bricks[random:NextInteger(1, #bricks)], color, at + out * 1.5, velocity, at.Y)
	end
end

-- The strike lands: its bolts from the sky a beat apart, and with the first the burst, the forks along the floor, the
-- bricks thrown up, a big light, the owner's shake.
local function stepSky(sky: TSky, now: number): boolean
	while sky.Next <= #Tune.SKY_BEATS do
		local beat = sky.Next
		if now < sky.LandAt + Tune.SKY_BEATS[beat] then return true end
		sky.Next += 1
		local at = sky.At
		local wander = Tune.SKY_WANDER
		local top = at
			+ Vector3.new(random:NextNumber(-wander, wander), Tune.SKY_HEIGHT, random:NextNumber(-wander, wander))
		drawStrand(Workspace.Terrain, top, at, Tune.SKY_WIDTHS[beat], Tune.SKY_SECONDS, true)
		if beat > 1 then continue end

		local drawn = sky.Radius / Tune.THUNDER_DRAWN
		burst("Thunder", Tune.THUNDER, at + Vector3.yAxis * 0.15, Vector3.yAxis, drawn)
		local turn = random:NextNumber(0, 2 * math.pi)
		for index = 1, Tune.DUST_THROWS do
			local angle = turn + index / Tune.DUST_THROWS * 2 * math.pi
			burst(
				"DustFlat",
				Tune.DUST_FLAT,
				at + Vector3.yAxis * 0.4,
				Vector3.new(math.cos(angle), 0, math.sin(angle)),
				drawn
			)
		end
		local from = at + Vector3.yAxis * 0.4
		for _ = 1, roll(Tune.SKY_FORKS) do
			local angle = random:NextNumber(0, 2 * math.pi)
			local way = Vector3.new(math.cos(angle), random:NextNumber(0.05, 0.3), math.sin(angle)).Unit
			local reach = between(Tune.SKY_FORK_LENGTH) * drawn
			drawStrand(Workspace.Terrain, from, from + way * reach, Tune.SKY_FORK_WIDTH, Tune.FORK_SECONDS * 1.6, false)
		end
		local light = Tune.LIGHT_BRIGHTNESS * Tune.SKY_LIGHT
		flashLight(at + Vector3.yAxis * 3, light, Tune.SKY_LIGHT_RANGE, now, Tune.LIGHT_SECONDS * 2.5)
		throwBricks(at)
		local onStrike = lightningFx.OnStrike
		if onStrike then onStrike(at, sky.Radius, sky.Sound) end
	end
	return false
end

-- A point among the crystals behind the tip `tip` (in its part's space), the staff drawn at `scale`.
local function crystalPoint(tip: CFrame, scale: number): Vector3
	local back = random:NextNumber(0.1, Tune.IDLE_BACK)
	local across = Tune.IDLE_ACROSS * (1 - back / Tune.IDLE_BACK * 0.3)
	local side = Vector3.new(random:NextNumber(-across, across), random:NextNumber(-across, across), back)
	return tip * (side * scale)
end

-- The held staff's arcs among its crystals, and pixels off them: at rest now and then, quicker as the strike charges,
-- without stop once it is due or just after a cast.
local function stepHeld(muzzle: Attachment, now: number)
	if now < nextIdleAt then return end
	local isHot = now < hotUntil or isChargeFull
	local every = if isHot
		then between(Tune.CHARGED_EVERY)
		else between(Tune.IDLE_EVERY) * (1 - charge) + between(Tune.CHARGED_EVERY) * charge
	nextIdleAt = now + every
	local host = muzzle.Parent
	if not host or not isNear(muzzle.WorldPosition, Tune.FAR) then return end

	local holder = muzzle:FindFirstAncestorWhichIsA("Model")
	local scale = if holder then holder:GetScale() else 1
	local tip = muzzle.CFrame
	local from, to = crystalPoint(tip, scale), crystalPoint(tip, scale)
	drawStrand(host, from, to, Tune.IDLE_WIDTH * scale, Tune.IDLE_ARC_SECONDS, false)

	local crackle = riding(crackles, "Crackle", muzzle, CFrame.new(0, 0, Tune.IDLE_BACK * 0.5 * scale))
	if crackle then emit(crackle, "Pixels", if isChargeFull then 3 else 2) end
end

function lightningFx.Step()
	local now = heldFx.Now()
	for index = #chains, 1, -1 do
		if stepChain(chains[index], now) then continue end
		table.remove(chains, index)
	end
	for index = #skies, 1, -1 do
		if stepSky(skies[index], now) then continue end
		table.remove(skies, index)
	end
	for index = #buzzing, 1, -1 do
		if stepBuzz(buzzing[index], now) then continue end
		table.remove(buzzing, index)
	end
	local muzzle = heldMuzzle
	if muzzle and muzzle.Parent then stepHeld(muzzle, now) end
	for index = #strands, 1, -1 do
		local each = strands[index]
		if stepStrand(each, now) then continue end
		table.remove(strands, index)
		release(each)
	end
	for _, slot in lights do
		if slot.Light.Enabled and now >= slot.OffAt then slot.Light.Enabled = false end
	end
	thrownPieces.Step(pieces, heldFx.Scale())
	kitLayers.EndFrame(kit)
end

return lightningFx
