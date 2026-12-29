-- Waves of lava that run out over the floor from the giant's pool, one after the other, each with gaps to run through (Meltdown): a wall of it, white-hot at its
-- lip, the floor glowing behind it as far as it is still hot, and at each side of a gap a post of pale light, which is what is read from across the
-- arena. Its speed, its reach and its gaps are the server's own (GiantCore.Molten.Rings).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local coreSafe = require(script.Parent.coreSafe)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local deepRings = {}

local UP = Vector3.yAxis
local numbers = creatureFx.Numbers

-- Assets/effects/core/moltenfx/textures/make_lead.py.
deepRings.WAVE = "rbxassetid://102836876385296"
deepRings.BURN = "rbxassetid://134866254946455"

local RINGS = GiantCore.Molten.Rings
local GAP = math.rad(2 * RINGS.Gap)

local Tune = table.freeze({
	FROM = GiantCore.POOL_RADIUS,
	-- A wave's arcs are drawn in pieces of this many degrees at most: a Beam bends round no more than that well.
	PIECE = 52,
	-- How high it stands as it leaves and as it gets where it goes, and how far it leans the way it runs.
	TALL = RINGS.High,
	TALL_LAST = 6,
	LEANS = 0.35,
	-- The hot floor behind it.
	SKIRT = RINGS.Deep,
	-- Up out of the pool, and down where it ends, in these many seconds.
	RISES = 0.25,
	SINKS = 0.35,
	-- The posts at a gap's sides.
	POST = 12,
	POST_WIDE = 0.8,
	-- Lava thrown off its lip: a stud's a second.
	SPIT = 0.16,
	-- The step in the floor it still runs over, asked for every so many studs.
	ASKS = 4,
	SHAKE_EVERY = 0.4,
	STEP = 0.1,
})
-- What says "here": pale, and neither his violet nor his lava.
local POST = Color3.fromRGB(190, 255, 236)

type TRing = {
	-- The middle of his pool; on `clock`, when it leaves it; the middles of its gaps (radians, 0 along +Z, growing to +X).
	Middle: Vector3,
	At: number,
	Gaps: { number },
}

type TPiece = { From: number, To: number, Wave: Beam, Skirt: Beam, Ends: { Attachment } }
type TWave = {
	Ring: TRing,
	Folder: BasePart,
	Pieces: { TPiece },
	Posts: { { Beam: Beam, Low: Attachment, High: Attachment, Turn: number } },
	Spit: ParticleEmitter,
	Spitter: Attachment,
	High: number,
	AsksAt: number,
	SpitsAt: number,
	ShakesAt: number,
	IsOut: boolean,
}

-- By their number: each is told on its own, and its wave built a few frames before it is out.
local rings: { [number]: TRing } = {}
local waves: { [number]: TWave } = {}
local clock = 0
local random = Random.new()

local function newBeam(name: string, texture: string, a: Attachment, b: Attachment, parent: Instance): Beam
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera = false
	beam.Segments = 10
	beam.LightInfluence = 0
	beam.Texture = texture
	beam.TextureMode = Enum.TextureMode.Static
	-- A new Beam is half see-through.
	beam.Transparency = NumberSequence.new(0)
	beam.Enabled = false
	beam.Parent = parent
	return beam
end

local function newWave(ring: TRing): TWave
	local host = dinoFx.HiddenPart("DeepWave", Vector3.one * 0.2)
	host.CFrame = CFrame.new(ring.Middle)
	local function spot(): Attachment
		local at = Instance.new("Attachment")
		at.Parent = host
		return at
	end
	local gaps = table.clone(ring.Gaps)
	table.sort(gaps)
	local pieces, posts = {}, {}
	for index, gap in gaps do
		local after = gaps[index + 1] or gaps[1] + 2 * math.pi
		local from, to = gap + GAP / 2, after - GAP / 2
		local count = math.max(math.ceil((to - from) / math.rad(Tune.PIECE)), 1)
		for part = 1, count do
			local a, b, c, d = spot(), spot(), spot(), spot()
			local wave = newBeam("Wave", deepRings.WAVE, a, b, host)
			wave.TextureLength = 21
			wave.TextureSpeed = 0.25
			wave.LightEmission = 0.15
			wave.Brightness = 1.2
			local skirt = newBeam("Skirt", deepRings.BURN, c, d, host)
			skirt.TextureLength = 16
			skirt.TextureSpeed = 0
			skirt.LightEmission = 0.3
			skirt.Brightness = 1.6
			table.insert(pieces, {
				From = from + (to - from) * (part - 1) / count,
				To = from + (to - from) * part / count,
				Wave = wave,
				Skirt = skirt,
				Ends = { a, b, c, d },
			})
		end
		for side = -1, 1, 2 do
			local low, high = spot(), spot()
			local beam = newBeam("Post", "", low, high, host)
			beam.FaceCamera = true
			beam.Segments = 1
			beam.Color = ColorSequence.new(POST)
			beam.Transparency = numbers({ 0, 0, 0.5, 0.3, 1, 1 })
			beam.LightEmission = 0.8
			beam.Brightness = 1.6
			beam.Width0, beam.Width1 = Tune.POST_WIDE, Tune.POST_WIDE * 0.4
			table.insert(posts, { Beam = beam, Low = low, High = high, Turn = gap + side * GAP / 2 })
		end
	end
	local spitter = spot()
	local spit = creatureFx.NewEmitter("Spit", creatureFx.SPRITES.BLOCK, spitter)
	spit.EmissionDirection = Enum.NormalId.Top
	spit.SpreadAngle = Vector2.new(30, 30)
	spit.Lifetime = NumberRange.new(0.5, 0.9)
	spit.Speed = NumberRange.new(14, 30)
	spit.Acceleration = Vector3.new(0, -60, 0)
	spit.Size = numbers({ 0, 0.8, 0.2, 1.7, 0.75, 1.2, 1, 0 })
	spit.Color = coreGiantLayers.Ramps.Lava
	spit.LightEmission = 0.4
	spit.Brightness = 1.5
	host.Parent = Workspace.Terrain
	return {
		Ring = ring,
		Folder = host,
		Pieces = pieces,
		Posts = posts,
		Spit = spit,
		Spitter = spitter,
		High = 0,
		AsksAt = 0,
		SpitsAt = 0,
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
	if wave then wave.Folder:Destroy() end
	rings[number], waves[number] = nil, nil
end

function deepRings.Clear()
	for number in rings do
		drop(number)
	end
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
	rings[number] = { Middle = middle, At = clock + seconds, Gaps = gaps }
	local wide = 2 * math.tan(GAP / 2)
	for gap, turn in gaps do
		coreSafe.Show(`DeepGap{number}.{gap}`, {
			Kind = "Wedge",
			Long = RINGS.Far - Tune.FROM,
			Near = Tune.FROM * wide,
			Far = RINGS.Far * wide,
		}, CFrame.new(middle) * CFrame.Angles(0, turn, 0) * CFrame.new(0, 0, Tune.FROM))
	end
end

local function around(turn: number): Vector3
	return Vector3.new(math.sin(turn), 0, math.cos(turn))
end

-- One edge of a Beam bent round the middle at `reach`, `high` over it: along the ring, as wide as `up` points.
local function bend(a: Attachment, b: Attachment, piece: TPiece, reach: number, high: number, up: (Vector3) -> Vector3)
	for index = 1, 2 do
		local turn = if index == 1 then piece.From else piece.To
		local out = around(turn)
		local along = Vector3.new(out.Z, 0, -out.X)
		local at = if index == 1 then a else b
		at.CFrame = CFrame.fromMatrix(out * reach + UP * high, along, up(out))
	end
end

local function lay(wave: TWave, reach: number, tall: number, high: number)
	for _, piece in wave.Pieces do
		local bent = 4 / 3 * math.tan((piece.To - piece.From) / 4)
		local ends = piece.Ends
		bend(ends[1], ends[2], piece, reach + tall * Tune.LEANS / 2, high + tall / 2 - 0.2, function(out)
			return -(UP + out * Tune.LEANS).Unit
		end)
		piece.Wave.CurveSize0, piece.Wave.CurveSize1 = bent * reach, bent * reach
		piece.Wave.Width0, piece.Wave.Width1 = tall, tall
		local skirt = math.min(Tune.SKIRT, reach - Tune.FROM + 0.5)
		local inner = reach - skirt / 2
		bend(ends[3], ends[4], piece, inner, high + 0.14, function(out)
			return -out
		end)
		piece.Skirt.CurveSize0, piece.Skirt.CurveSize1 = bent * inner, bent * inner
		piece.Skirt.Width0, piece.Skirt.Width1 = skirt, skirt
		if not piece.Wave.Enabled then
			piece.Wave.Enabled, piece.Skirt.Enabled = true, true
		end
	end
	for _, post in wave.Posts do
		local at = around(post.Turn) * reach + UP * high
		post.Low.Position, post.High.Position = at, at + UP * Tune.POST
		if not post.Beam.Enabled then post.Beam.Enabled = true end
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

local function stepWave(wave: TWave): boolean
	local middle = wave.Ring.Middle
	local age = clock - wave.Ring.At
	if age < 0 then return true end
	local reach = Tune.FROM + RINGS.Speed * age
	local over = (reach - RINGS.Far) / RINGS.Speed
	if over > Tune.SINKS then return false end
	reach = math.min(reach, RINGS.Far)
	if not wave.IsOut then
		wave.IsOut = true
		coreGiantFx.Splash(middle, Tune.FROM, 12, 34)
		coreGiantFx.Wall(middle, Tune.FROM - 1, 0.16)
		coreGiantFx.Flash(middle + UP * 6, 0.6, 50, 0.5)
		creatureFx.Shake(middle, 1.4, 120)
	end
	if reach >= wave.AsksAt then
		wave.AsksAt = reach + Tune.ASKS
		wave.High = floorUnder(middle, reach)
	end
	local share = (reach - Tune.FROM) / (RINGS.Far - Tune.FROM)
	local up = math.min(age / Tune.RISES, 1) * (1 - math.clamp(over / Tune.SINKS, 0, 1))
	local tall = (Tune.TALL + (Tune.TALL_LAST - Tune.TALL) * share) * up
	lay(wave, reach, math.max(tall, 0.1), wave.High)
	if clock >= wave.SpitsAt then
		wave.SpitsAt = clock + 0.05
		local piece = wave.Pieces[random:NextInteger(1, #wave.Pieces)]
		local out = around(random:NextNumber(piece.From, piece.To))
		wave.Spitter.Position = out * reach + UP * (wave.High + tall * 0.8)
		fxBudget.Emit(wave.Spit, math.ceil(Tune.SPIT * reach), wave.Spitter.WorldPosition)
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
end

return deepRings
