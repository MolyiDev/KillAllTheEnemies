-- Waves that run out over the floor from the giant's pool, one after the other, each with gaps to run through (Meltdown): the map's own floor breaks up in slabs as the
-- lava passes under it, heaved up and tipped outward one after another, no two alike, hot under them and between them; molten lumps run at its foot,
-- on the very edge of what hurts; the house's fire and drops off its crest, soot after it, and slabs that come down crooked where it has passed. It is
-- the pool's own broken edge (coreLava's Rim) on the move. Between its ends the floor is told safe (coreSafe). Its speed, its reach and its gaps
-- are the server's own (GiantCore.Molten.Rings).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local coreBlocks = require(script.Parent.coreBlocks)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local coreSafe = require(script.Parent.coreSafe)
local creatureFx = require(script.Parent.creatureFx)
local deepRay = require(script.Parent.deepRay)
local dinoFx = require(script.Parent.dinoFx)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)

local deepRings = {}

local UP = Vector3.yAxis
local HIDDEN = CFrame.new(0, -900, 0)
local numbers = creatureFx.Numbers

local RINGS = GiantCore.Molten.Rings
local GAP = math.rad(2 * RINGS.Gap)

local Tune = table.freeze({
	FROM = GiantCore.POOL_RADIUS,
	-- The rows its slabs lie in and how wide one is on the whole, by how much a device draws; how deep and how thick, and how far one reaches over the next.
	ROW = 3.9,
	WIDE = 4.7,
	ROW_LOW = 5,
	WIDE_LOW = 6.4,
	WIDES = NumberRange.new(0.62, 1.42),
	-- At the end of its way they are this much wider: no more of them there than it takes.
	GROWS = 0.5,
	DEEP = NumberRange.new(4.6, 6.4),
	THICK = NumberRange.new(1, 2),
	OVER = 0.98,
	-- So many are up at once at the most, of two waves, and so many lumps.
	SLABS = 190,
	SLABS_LOW = 96,
	-- How far it is tipped outward at its most (radians); a share of them is kicked back instead, and shows how hot it is under it. Turned and canted
	-- each its own.
	TIP = NumberRange.new(0.72, 1.18),
	BACK = 0.24,
	TIP_BACK = NumberRange.new(-0.6, -0.34),
	YAW = 0.36,
	CANT = 0.24,
	-- How high its low edge is off the floor at its most, how far it is pushed out, and how far the whole of it stands less at the end of its way.
	LIFT = NumberRange.new(0.4, 1.4),
	PUSH = -0.5,
	LAST = 0.82,
	-- Studs behind the front (before it: less than 0) at which a slab begins to lift, is up, starts to fall and is down; it lies there crooked for so many
	-- more, and goes under.
	RISES = 0.4,
	UP = 3.2,
	HOLDS = RINGS.Deep + 1.5,
	DOWN = RINGS.Deep + 5,
	LIES = NumberRange.new(0.3, 2.6),
	SINKS_IN = 2.5,
	CROOKED = 0.2,
	-- Scorched: this much of the way to SCORCH.
	RIM = 0.34,
	SCORCHED = NumberRange.new(0, 0.14),
	-- As pale as the platforms round him (coreLava's Platforms), and more: tipped, its top has less of the sun. This much of the way to PALE.
	FRESH = NumberRange.new(0.62, 0.9),
	-- What is darker than this much of the floor is his lava's own crust.
	DARK = 0.75,
	-- The lumps at its foot: one every so many studs, so big, some of them crust.
	LUMP_EVERY = 1.4,
	LUMP_EVERY_LOW = 2.2,
	LUMP = NumberRange.new(1, 1.9),
	CRUSTS = 0.16,
	STUDDED = 0.42,
	-- The light under all of it: how wide it lies on the floor.
	BED = 13,
	-- Its line of light on the floor: how wide, and how much of it lies before the front.
	LINE = 5,
	PIECE = 52,
	SOFT = 0.056,
	-- Up out of the pool in so many seconds.
	SWELLS = 0.2,
	-- The crest's fire: bursts a frame, and how many studs of the front one is for.
	FIRES = 11,
	FIRE_EVERY = 0.034,
	CLEARS = 12,
	-- A brick of the floor thrown off its crest this often, so big.
	LOOSE_EVERY = 0.05,
	LOOSE = NumberRange.new(0.9, 2),
	ASKS = 4,
	-- It is on the nearest platforms this long after it has left the pool: the safe ground is full by then.
	REACHES = 0.35,
	SHAKE_EVERY = 0.4,
	READS = 8,
	DROP_EVERY = 0.09,
	SOOT_EVERY = 0.05,
})
-- How hot a slab still is under it, by how far behind the front it stands.
local HEATS: { { any } } = {
	{ 4.5, Color3.fromRGB(255, 122, 30) },
	{ 8, Color3.fromRGB(246, 98, 20) },
	{ Tune.DOWN, Color3.fromRGB(216, 70, 16) },
	{ math.huge, Color3.fromRGB(104, 32, 16) },
}
local LUMPS = { Color3.fromRGB(255, 132, 36), Color3.fromRGB(244, 92, 18), Color3.fromRGB(232, 82, 16) }
local PALE = Color3.fromRGB(244, 214, 178)
local CRUST, SCORCH = Color3.fromRGB(58, 36, 36), Color3.fromRGB(44, 26, 26)
-- The floor's where none is found.
local FLOOR = Color3.fromRGB(150, 122, 104)

-- When the last of a slab's time is over, and how high the fire is lit on the crest.
local LAST = Tune.DOWN + Tune.LIES.Max + Tune.SINKS_IN
local CREST = 4.6

type TLook = { Color: Color3, Material: Enum.Material, Variant: string, Y: number }
-- One slab's place, and how it goes up and lies: all of it its own, and the same for each wave that comes to it.
type TCell = {
	At: Vector3,
	Out: Vector3,
	Away: number,
	Turn: number,
	Size: Vector3,
	Tip: number,
	Yaw: number,
	Cant: number,
	Lift: number,
	Lies: number,
	Rest: Vector3,
	Look: TLook?,
}
type TSlab = { Cell: TCell, Top: Part, Under: Part, Size: Vector3, Heat: number, Faded: number, IsHot: boolean }
type TLump = { Part: Part, Size: number, Yaw: number, Phase: number, Sunk: number }
type TRing = {
	-- The middle of his pool; on `clock`, when it leaves it; the middles of its gaps (radians, 0 along +Z, growing to +X).
	Middle: Vector3,
	At: number,
	Gaps: { number },
}
type TPiece = { From: number, To: number, Bed: Beam, Line: Beam, Ends: { Attachment } }
type TWave = {
	Ring: TRing,
	Host: BasePart,
	Pieces: { TPiece },
	Fires: { { Host: Attachment, Fire: ParticleEmitter, Shade: ParticleEmitter, Spit: ParticleEmitter } },
	-- The next of the cells it comes to, and those that are up.
	Next: number,
	Slabs: { TSlab },
	Lumps: { TLump },
	Soot: { ParticleEmitter },
	High: number,
	AsksAt: number,
	FiresAt: number,
	LooseAt: number,
	DropsAt: number,
	SootAt: number,
	ShakesAt: number,
	IsOut: boolean,
}

-- By their number: each is told on its own, and its wave built a few frames before it is out.
local rings: { [number]: TRing } = {}
local waves: { [number]: TWave } = {}
-- The cells round his pool, the nearest first, as his rings come to them; and where they were laid out for.
local cells: { TCell } = {}
local laidFor: Vector3? = nil
local laidWide = 0
local clock = 0
local random = Random.new()
local spare: { TSlab } = {}
local spareLumps: { TLump } = {}
-- What the floor round his pool is made of, for where lava lies already.
local floorLook: TLook? = nil
local home: Folder? = nil
local parts: { BasePart }, frames: { CFrame } = {}, {}

local function around(turn: number): Vector3
	return Vector3.new(math.sin(turn), 0, math.cos(turn))
end

local function newPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.CFrame = HIDDEN
	local folder = home
	if not folder or not folder.Parent then
		local made = Instance.new("Folder")
		made.Name = "DeepRings"
		made.Parent = Workspace
		home, folder = made, made
	end
	part.Parent = folder
	return part
end

local function newSlab(): TSlab
	local top, under = newPart("Slab"), newPart("Under")
	under.Material = Enum.Material.Neon
	return { Cell = nil :: any, Top = top, Under = under, Size = Vector3.zero, Heat = 0, Faded = 0, IsHot = false }
end

local function takeSlab(cell: TCell): TSlab
	local slab = table.remove(spare) or newSlab()
	slab.Cell, slab.Heat, slab.IsHot = cell, 0, true
	local look = cell.Look :: TLook
	local top = slab.Top
	top.Color, top.Material, top.MaterialVariant = look.Color, look.Material, look.Variant
	if slab.Size ~= cell.Size then
		slab.Size = cell.Size
		top.Size = cell.Size
		-- It stands out all round: a hot rim along its broken edges, whichever side of it is seen.
		slab.Under.Size = Vector3.new(cell.Size.X + Tune.RIM, 0.45, cell.Size.Z + Tune.RIM)
	end
	return slab
end

local function newLump(): TLump
	local part = newPart("Lump")
	local size = random:NextNumber(Tune.LUMP.Min, Tune.LUMP.Max)
	part.Size = Vector3.new(size * random:NextNumber(0.9, 1.4), size, size)
	local kind = random:NextNumber()
	if kind < Tune.CRUSTS + Tune.STUDDED then
		part.Material, part.MaterialVariant = Enum.Material.Plastic, "Studs"
		part.Color = if kind < Tune.CRUSTS then CRUST else LUMPS[1]
	else
		part.Material, part.Color = Enum.Material.Neon, LUMPS[random:NextInteger(2, #LUMPS)]
	end
	return {
		Part = part,
		Size = size,
		Yaw = random:NextNumber(-0.7, 0.7),
		Phase = random:NextNumber(0, 6),
		Sunk = random:NextNumber(0.1, 0.55),
	}
end

local function put(part: BasePart, frame: CFrame)
	table.insert(parts, part)
	table.insert(frames, frame)
end

local function giveSlab(slab: TSlab)
	put(slab.Top, HIDDEN)
	put(slab.Under, HIDDEN)
	if slab.Faded > 0 then
		nearView.Write(slab.Top, 0)
		nearView.Write(slab.Under, 0)
		slab.Faded = 0
	end
	table.insert(spare, slab)
end

local function between(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

local function lightOf(color: Color3): number
	return math.max(color.R, color.G, color.B)
end

local function grown(reach: number): number
	return 1 + Tune.GROWS * math.clamp((reach - Tune.FROM) / (RINGS.Far - Tune.FROM), 0, 1)
end

-- What the floor round `middle` is made of: the lightest of some places round it (what is dark there is his lava's crust or burnt).
local function readFloor(middle: Vector3)
	floorLook = nil
	local best = 0
	for index = 1, 40 do
		local found = coreBlocks.Read(middle + around(index * 2.4) * (Tune.FROM + index * 1.3))
		if not found or found.At.Y - middle.Y > 3 or lightOf(found.Color) <= best then continue end
		best = lightOf(found.Color)
		floorLook = { Color = found.Color, Material = found.Material, Variant = found.Variant, Y = found.At.Y }
	end
end

-- Every slab his rings break the floor into, the nearest first.
local function layCells(middle: Vector3)
	local isWhole = fxBudget.Share() >= 1
	local wide = if isWhole then Tune.WIDE else Tune.WIDE_LOW
	if laidFor and (laidFor - middle).Magnitude < 0.5 and laidWide == wide then return end
	laidFor, laidWide = middle, wide
	table.clear(cells)
	readFloor(middle)
	for reach = Tune.FROM + 1.5, RINGS.Far, if isWhole then Tune.ROW else Tune.ROW_LOW do
		local turn = random:NextNumber(0, 1)
		local last = turn + 2 * math.pi
		while turn < last - 0.02 do
			local own = math.min(wide * grown(reach) * between(Tune.WIDES) / reach, last - turn)
			local out = around(turn + own / 2)
			local away = reach + random:NextNumber(-0.7, 0.7)
			table.insert(cells, {
				At = middle + out * away,
				Out = out,
				Away = away,
				Turn = turn + own / 2,
				Size = Vector3.new(own * reach * Tune.OVER, between(Tune.THICK), between(Tune.DEEP)),
				Tip = between(if random:NextNumber() < Tune.BACK then Tune.TIP_BACK else Tune.TIP),
				Yaw = random:NextNumber(-Tune.YAW, Tune.YAW),
				Cant = random:NextNumber(-Tune.CANT, Tune.CANT),
				Lift = between(Tune.LIFT),
				Lies = between(Tune.LIES),
				Rest = Vector3.new(
					random:NextNumber(-Tune.CROOKED, Tune.CROOKED),
					random:NextNumber(-0.5, 0.5),
					random:NextNumber(-Tune.CROOKED, Tune.CROOKED)
				),
				Look = nil,
			})
			turn += own
		end
	end
	table.sort(cells, function(a, b)
		return a.Away < b.Away
	end)
end

-- What stands under a slab's place: that floor, scorched; over lava, what it was before.
local function lookOf(cell: TCell, middleY: number): TLook
	local known = cell.Look
	if known then return known end
	local found = coreBlocks.Read(cell.At)
	local like = floorLook
	local isOwn = found ~= nil and (not like or lightOf(found.Color) > lightOf(like.Color) * Tune.DARK)
	local color = if found and isOwn then found.Color elseif like then like.Color else FLOOR
	local y = middleY
	if found and found.At.Y - middleY < 3 then
		y = found.At.Y
	else
		local _, floor = coreGiantGround.At(cell.At + UP * 2)
		if floor and math.abs(floor.Y - middleY) < 3 then y = floor.Y end
	end
	local look = {
		Color = coreBlocks.Toned(color:Lerp(PALE, between(Tune.FRESH)), 0.1):Lerp(SCORCH, between(Tune.SCORCHED)),
		Material = if found and isOwn then found.Material elseif like then like.Material else Enum.Material.Plastic,
		Variant = if found and isOwn then found.Variant elseif like then like.Variant else "Studs",
		Y = y,
	}
	cell.Look = look
	return look
end

-- A strip of light on the floor along an arc.
local function newLine(
	host: BasePart,
	ends: { Attachment },
	wide: number,
	color: Color3,
	bright: number,
	near: number
): Beam
	local line = Instance.new("Beam")
	line.Attachment0, line.Attachment1 = ends[1], ends[2]
	line.FaceCamera = false
	line.Segments = 12
	line.LightInfluence, line.LightEmission, line.Brightness = 0, 1, bright
	line.Texture = deepRay.IMAGES.Strip
	line.TextureMode = Enum.TextureMode.Stretch
	line.Color = ColorSequence.new(color)
	line.Transparency = NumberSequence.new(0)
	line.Width0, line.Width1 = wide, wide
	line.ZOffset = near
	line.Enabled = false
	line.Parent = host
	return line
end

local function newWave(ring: TRing): TWave
	layCells(ring.Middle)
	local host = dinoFx.HiddenPart("DeepWave", Vector3.one * 0.2)
	host.CFrame = CFrame.new(ring.Middle)
	local function spot(): Attachment
		local at = Instance.new("Attachment")
		at.Parent = host
		return at
	end
	-- (On the wave's own part: gone with it.)
	local function thrower(name: string): Attachment
		local at = burstHost.New(name)
		local speck = at.Parent :: BasePart
		speck.Parent = host
		return at
	end
	local gaps = table.clone(ring.Gaps)
	table.sort(gaps)
	local pieces = {}
	for index, gap in gaps do
		local after = gaps[index + 1] or gaps[1] + 2 * math.pi
		local from, to = gap + GAP / 2, after - GAP / 2
		local count = math.max(math.ceil((to - from) / math.rad(Tune.PIECE)), 1)
		for part = 1, count do
			local ends = { spot(), spot() }
			table.insert(pieces, {
				From = from + (to - from) * (part - 1) / count,
				To = from + (to - from) * part / count,
				Bed = newLine(host, ends, Tune.BED, Color3.fromRGB(255, 88, 20), 1.1, 0),
				Line = newLine(host, ends, Tune.LINE, Color3.fromRGB(255, 184, 92), 3, 1.5),
				Ends = ends,
			})
		end
	end
	local fires = {}
	local fire: houseFire.TFire =
		{ Size = 2.1, Life = NumberRange.new(0.35, 0.7), Speed = NumberRange.new(9, 24), Spread = 26, Rise = 16 }
	for index = 1, Tune.FIRES do
		local at = thrower("DeepWaveFire")
		local spit = creatureFx.NewEmitter("Spit", creatureFx.SPRITES.BLOCK, at)
		spit.EmissionDirection = Enum.NormalId.Top
		spit.SpreadAngle = Vector2.new(34, 34)
		spit.Lifetime = NumberRange.new(0.5, 0.95)
		spit.Speed = NumberRange.new(18, 40)
		spit.Acceleration = Vector3.new(0, -72, 0)
		spit.Size = numbers({ 0, 0.6, 0.2, 1.1, 0.75, 0.9, 1, 0 })
		spit.Color = coreGiantLayers.Ramps.Lava
		spit.LightEmission = 0.4
		spit.Brightness = 1.5
		fires[index] = {
			Host = at,
			Fire = houseFire.Tongue(creatureFx.NewEmitter("Fire", creatureFx.SPRITES.BLOCK, at), fire),
			Shade = houseFire.Shade(creatureFx.NewEmitter("Shade", creatureFx.SPRITES.BLOCK, at), fire),
			Spit = spit,
		}
	end
	local soot = {}
	for index = 1, 2 do
		soot[index] =
			houseFire.Soot(creatureFx.NewEmitter("Soot", creatureFx.SPRITES.PUFF, thrower("DeepWaveSoot")), 4.5)
	end
	host.Parent = Workspace.Terrain
	return {
		Ring = ring,
		Host = host,
		Pieces = pieces,
		Fires = fires,
		Next = 1,
		Slabs = {},
		Lumps = {},
		Soot = soot,
		High = 0,
		AsksAt = 0,
		FiresAt = 0,
		LooseAt = 0,
		DropsAt = 0,
		SootAt = 0,
		ShakesAt = 0,
		IsOut = false,
	}
end

local function unlie(number: number, ring: TRing)
	for gap in ring.Gaps do
		coreSafe.Hide(`DeepGap{number}.{gap}`)
	end
end

local function drop(number: number)
	local ring, wave = rings[number], waves[number]
	if ring then unlie(number, ring) end
	if wave then
		for _, slab in wave.Slabs do
			giveSlab(slab)
		end
		for _, lump in wave.Lumps do
			put(lump.Part, HIDDEN)
			table.insert(spareLumps, lump)
		end
		wave.Host:Destroy()
	end
	rings[number], waves[number] = nil, nil
end

local function write()
	if #parts == 0 then return end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(parts)
	table.clear(frames)
end

-- Its slabs and lumps made ahead of the fight, a few a call: true once two waves' worth of them are there.
function deepRings.Warm(): boolean
	local most = if fxBudget.Share() >= 1 then Tune.SLABS else Tune.SLABS_LOW
	for _ = 1, 4 do
		if next(waves) or (#spare >= most and #spareLumps >= most) then return true end
		if #spare < most then table.insert(spare, newSlab()) end
		if #spareLumps < most then table.insert(spareLumps, newLump()) end
	end
	return false
end

function deepRings.Clear()
	for number in rings do
		drop(number)
	end
	write()
	-- The floor may be another by the next one.
	table.clear(cells)
	laidFor = nil
end

-- Ring `number` leaves the pool round `middle` in `seconds` (less than 0: that long ago), its gaps in the middles `gaps`: they lie on the floor from now, as
-- ground to stand on, and those of the ones before it are on their way out.
function deepRings.Tell(number: number, middle: Vector3, gaps: { number }, seconds: number)
	drop(number)
	local runs = (RINGS.Far - Tune.FROM) / RINGS.Speed
	if seconds < -runs then return end
	for before, ring in rings do
		for gap in ring.Gaps do
			coreSafe.Warn(`DeepGap{before}.{gap}`, math.max(ring.At + runs - clock, 0.1))
		end
	end
	local last = rings[number - 1]
	rings[number] = { Middle = middle, At = clock + seconds, Gaps = gaps }
	local wide = 2 * math.tan(GAP / 2)
	for gap, turn in gaps do
		coreSafe.Show(`DeepGap{number}.{gap}`, {
			Kind = "Wedge",
			Long = RINGS.Far - Tune.FROM,
			Near = Tune.FROM * wide,
			Far = RINGS.Far * wide,
			-- The one before still runs over where this one's gaps will be: they come behind it.
			Front = {
				Middle = middle,
				From = Tune.FROM,
				Speed = RINGS.Speed,
				Deep = RINGS.Deep,
				Opens = if last then last.At - clock else nil,
				Closes = seconds,
			},
		}, CFrame.new(middle) * CFrame.Angles(0, turn, 0) * CFrame.new(0, 0, Tune.FROM), nil, seconds + Tune.REACHES)
	end
end

-- Whether a slab stands clear of the ring's gaps.
local function isIn(ring: TRing, cell: TCell): boolean
	for _, gap in ring.Gaps do
		local off = math.abs(math.atan2(math.sin(cell.Turn - gap), math.cos(cell.Turn - gap)))
		if off < GAP / 2 + math.min(cell.Size.X * 0.42 / cell.Away, 0.2) then return false end
	end
	return true
end

-- The line of light along its front, bent round the middle.
local function layLine(wave: TWave, reach: number, high: number)
	for _, piece in wave.Pieces do
		-- Its picture is soft at both ends: it is bright to the very border of a gap, and from piece to piece.
		local soft = (piece.To - piece.From) * Tune.SOFT
		local from, to = piece.From - soft, piece.To + soft
		local bent = 4 / 3 * math.tan((to - from) / 4) * reach
		for index = 1, 2 do
			local out = around(if index == 1 then from else to)
			piece.Ends[index].CFrame = CFrame.fromMatrix(out * reach + UP * high, Vector3.new(out.Z, 0, -out.X), -out)
		end
		piece.Line.CurveSize0, piece.Line.CurveSize1 = bent, bent
		piece.Bed.CurveSize0, piece.Bed.CurveSize1 = bent, bent
		if not piece.Line.Enabled then
			piece.Line.Enabled, piece.Bed.Enabled = true, true
		end
	end
end

-- How high the floor stands under it: the highest of a few places round it, so that no step of it hides its foot.
local function floorUnder(middle: Vector3, reach: number): number
	local highest = 0
	for index = 1, 8 do
		local _, floor = coreGiantGround.At(middle + around(index / 8 * 2 * math.pi) * reach + UP * 2, true)
		if floor and floor.Y - middle.Y < 1.6 then highest = math.max(highest, floor.Y - middle.Y) end
	end
	return highest
end

-- How far up a slab is, `behind` the front: kicked up at once and a little too far, held as far as it hurts, and let fall.
local function profile(behind: number): number
	if behind <= Tune.RISES or behind >= Tune.DOWN then return 0 end
	if behind < Tune.UP then
		local u = (behind - Tune.RISES) / (Tune.UP - Tune.RISES)
		return 1 + 2.2 * (u - 1) ^ 3 + 1.2 * (u - 1) ^ 2
	end
	if behind < Tune.HOLDS then return 1 - 0.12 * (behind - Tune.UP) / (Tune.HOLDS - Tune.UP) end
	local u = (behind - Tune.HOLDS) / (Tune.DOWN - Tune.HOLDS)
	return 0.88 * (1 - u * u)
end

local function standSlab(slab: TSlab, behind: number, tall: number, eye: Vector3)
	local cell = slab.Cell
	local look, size = cell.Look :: TLook, cell.Size
	local up = profile(behind) * tall
	local tip = cell.Tip * up
	-- Down, it lies as it fell, and is taken under at the end.
	local fallen = math.clamp((behind - Tune.HOLDS) / (Tune.DOWN - Tune.HOLDS), 0, 1)
	local under = math.max(behind - Tune.DOWN - cell.Lies, 0) / Tune.SINKS_IN
	local high = cell.Lift * up + math.abs(math.sin(tip)) * size.Z / 2 - (1 - math.cos(tip)) * size.Y / 2
	-- Flat in the floor before it lifts, a hand proud of it once it is down.
	high += (0.25 + 0.5 * math.abs(cell.Rest.X) * size.Z) * fallen - under * (size.Y + 1)
	local ground = CFrame.lookAt(Vector3.zero, cell.Out)
		+ Vector3.new(cell.At.X, look.Y, cell.At.Z)
		+ cell.Out * Tune.PUSH * up
	local frame = ground
		* CFrame.new(0, high - size.Y / 2 + 0.05, 0)
		* CFrame.Angles(0, cell.Yaw * up + cell.Rest.Y * fallen, 0)
		* CFrame.Angles(cell.Rest.X * fallen - tip, 0, cell.Cant * up + cell.Rest.Z * fallen)
	put(slab.Top, frame)
	-- Until it is taken under.
	local isHot = behind > Tune.RISES and under <= 0
	if isHot then
		put(slab.Under, frame * CFrame.new(0, -size.Y / 2 + 0.1, 0))
	elseif slab.IsHot and behind > Tune.RISES then
		put(slab.Under, HIDDEN)
	end
	slab.IsHot = isHot
	local heat = 1
	while behind > HEATS[heat][1] do
		heat += 1
	end
	if heat ~= slab.Heat then
		slab.Heat = heat
		slab.Under.Color = HEATS[heat][2]
	end
	-- One by the lens is seen through, and Neon seen through is a sheet of pure colour over the whole view: there it is only stone.
	local away = (frame.Position - eye).Magnitude
	local reach = nearView.Reach(math.max(size.X, size.Z) * 1.9)
	if away < reach or slab.Faded > 0 then
		local faded = nearView.Fade(slab.Top, slab.Faded, away, reach)
		if (faded > 0) ~= (slab.Faded > 0) then nearView.Write(slab.Under, if faded > 0 then 1 else 0) end
		slab.Faded = faded
	end
end

-- The molten lumps at its foot, rolled along by it: on the front itself, side by side from one end of each arc to the other.
local function layLumps(wave: TWave, reach: number, tall: number)
	local every = (if fxBudget.Share() >= 1 then Tune.LUMP_EVERY else Tune.LUMP_EVERY_LOW) * grown(reach)
	local middle = wave.Ring.Middle
	local used = 0
	for _, piece in wave.Pieces do
		local arc = piece.To - piece.From
		local count = math.max(math.round(arc * reach / every), 1)
		for index = 1, count do
			used += 1
			local lump = wave.Lumps[used]
			if not lump then
				lump = table.remove(spareLumps) or newLump()
				wave.Lumps[used] = lump
			end
			local out = around(piece.From + (index - 0.5) / count * arc)
			local roll = clock * 5 + lump.Phase
			local size = lump.Size
			local away = middle + out * (reach - size * 0.45 + 0.25 * math.sin(roll * 1.7))
			local high = wave.High + size * (0.5 - lump.Sunk) * tall + 0.35 * math.sin(roll)
			put(
				lump.Part,
				(CFrame.lookAt(Vector3.zero, out) + away + UP * high)
					* CFrame.Angles(0, lump.Yaw, 0)
					* CFrame.Angles(0.35 * math.sin(roll * 0.8), 0, 0.2 * math.sin(roll * 1.3))
			)
		end
	end
	for index = #wave.Lumps, used + 1, -1 do
		local lump = wave.Lumps[index]
		put(lump.Part, HIDDEN)
		table.insert(spareLumps, lump)
		wave.Lumps[index] = nil
	end
end

-- A piece of a slab flies off over the front.
local function throwLoose(slab: TSlab, eye: Vector3)
	local cell = slab.Cell
	local look = cell.Look :: TLook
	if (cell.At - eye).Magnitude < Tune.CLEARS then return end
	local size = random:NextNumber(Tune.LOOSE.Min, Tune.LOOSE.Max)
	local floor = Vector3.new(cell.At.X, look.Y, cell.At.Z)
	local block = coreBlocks.Take({
		At = floor,
		Color = look.Color,
		Material = look.Material,
		Variant = look.Variant,
		Skin = nil,
		SkinU = 0,
		SkinV = 0,
	}, Vector3.new(size * 1.3, size * 0.7, size))
	if not block then return end
	coreBlocks.Place(block, CFrame.new(floor + UP * 4))
	coreBlocks.Throw(
		block,
		cell.Out * random:NextNumber(12, 30) + UP * random:NextNumber(18, 38),
		random:NextNumber(4, 12)
	)
end

local function stepWave(wave: TWave): boolean
	local ring = wave.Ring
	local middle = ring.Middle
	local age = clock - ring.At
	local reach = Tune.FROM + RINGS.Speed * age
	-- A few of the cells it is about to come to are looked at a frame.
	local reads = Tune.READS
	for index = wave.Next, #cells do
		local cell = cells[index]
		if reads <= 0 or cell.Away > reach + 12 then break end
		if cell.Look or not isIn(ring, cell) then continue end
		lookOf(cell, middle.Y)
		reads -= 1
	end
	if age < 0 then return true end
	local over = (reach - RINGS.Far) / RINGS.Speed
	if over > (LAST + 1) / RINGS.Speed then return false end
	if not wave.IsOut then
		wave.IsOut = true
		coreGiantFx.Splash(middle, Tune.FROM, 12, 34)
		coreGiantFx.Flash(middle + UP * 6, 0.6, 50, 0.5)
		creatureFx.Shake(middle, 1.4, 120)
	end
	while wave.Next <= #cells and cells[wave.Next].Away <= reach - Tune.RISES do
		local cell = cells[wave.Next]
		wave.Next += 1
		-- Gone by already, for who is told of it late.
		if reach - cell.Away >= LAST or not isIn(ring, cell) then continue end
		lookOf(cell, middle.Y)
		table.insert(wave.Slabs, takeSlab(cell))
	end
	local share = math.clamp((reach - Tune.FROM) / (RINGS.Far - Tune.FROM), 0, 1)
	local tall = (1 + (Tune.LAST - 1) * share) * math.min(0.4 + age / Tune.SWELLS, 1)
	local eye = nearView.Eye()
	for index = #wave.Slabs, 1, -1 do
		local slab = wave.Slabs[index]
		local behind = reach - slab.Cell.Away
		if behind >= Tune.DOWN + slab.Cell.Lies + Tune.SINKS_IN then
			giveSlab(slab)
			wave.Slabs[index] = wave.Slabs[#wave.Slabs]
			wave.Slabs[#wave.Slabs] = nil
			continue
		end
		standSlab(slab, behind, tall, eye)
	end
	if over > 0 then
		for _, piece in wave.Pieces do
			if piece.Line.Enabled then
				piece.Line.Enabled, piece.Bed.Enabled = false, false
			end
		end
		-- Its lumps go under where it ends.
		layLumps(wave, RINGS.Far, 1 - over * RINGS.Speed / 3)
		return true
	end
	if reach >= wave.AsksAt then
		wave.AsksAt = reach + Tune.ASKS
		wave.High = floorUnder(middle, reach)
	end
	layLine(wave, reach + Tune.LINE * 0.2, wave.High + 0.16)
	layLumps(wave, reach, tall)
	if clock >= wave.FiresAt then
		wave.FiresAt = clock + Tune.FIRE_EVERY
		for _, fire in wave.Fires do
			local piece = wave.Pieces[random:NextInteger(1, #wave.Pieces)]
			local out = around(random:NextNumber(piece.From, piece.To))
			-- All over what still stands, down to where it settles.
			local behind = random:NextNumber(0.5, 1) * random:NextNumber(1, Tune.DOWN)
			local at = middle
				+ out * (reach - behind)
				+ UP * (wave.High + CREST * tall * math.max(profile(behind), 0.12))
			burstHost.PlaceAt(fire.Host, at)
			-- By the lens a pixel of it is all there is to see.
			if (at - eye).Magnitude < Tune.CLEARS then continue end
			fxBudget.Emit(fire.Fire, 7, at)
			fxBudget.Emit(fire.Shade, 4, at)
			fxBudget.Emit(fire.Spit, 3, at)
		end
	end
	if clock >= wave.LooseAt and #wave.Slabs > 0 then
		wave.LooseAt = clock + Tune.LOOSE_EVERY / math.max(fxBudget.Share(), 0.3)
		throwLoose(wave.Slabs[random:NextInteger(1, #wave.Slabs)], eye)
	end
	if clock >= wave.DropsAt then
		-- Drops over its crest, and soot where it has passed.
		wave.DropsAt = clock + Tune.DROP_EVERY / math.max(fxBudget.Share(), 0.3)
		local piece = wave.Pieces[random:NextInteger(1, #wave.Pieces)]
		local at = middle + around(random:NextNumber(piece.From, piece.To)) * reach + UP * (wave.High + 3)
		if (at - eye).Magnitude > Tune.CLEARS then coreGiantFx.Gouts(at, 2, 12, 34, 1.5) end
	end
	if clock >= wave.SootAt then
		wave.SootAt = clock + Tune.SOOT_EVERY
		for _, soot in wave.Soot do
			local piece = wave.Pieces[random:NextInteger(1, #wave.Pieces)]
			local at = middle
				+ around(random:NextNumber(piece.From, piece.To)) * (reach - random:NextNumber(5, 9))
				+ UP * (wave.High + 2)
			burstHost.PlaceAt(soot.Parent :: Attachment, at)
			if (at - eye).Magnitude > Tune.CLEARS then fxBudget.Emit(soot, 1, at) end
		end
	end
	if clock >= wave.ShakesAt then
		wave.ShakesAt = clock + Tune.SHAKE_EVERY
		creatureFx.Shake(middle, 0.5, reach + 30)
	end
	return true
end

function deepRings.Step(dt: number)
	if dt <= 0 then return end
	clock += dt
	for number, ring in rings do
		local wave = waves[number]
		if wave then
			if not stepWave(wave) then drop(number) end
		elseif clock >= ring.At - 0.4 then
			waves[number] = newWave(ring)
			break
		end
	end
	write()
end

return deepRings
