-- The lava's answer to a giant (the pool's four): whatever of him goes into it, comes out, moves or lies in it is found here by his drawn bones, frame
-- by frame, with its speed and its way, so no clip and no scene has to tell of it. In fast: a crown thrown up along the way it came, a ring running
-- out, clots that arc and fall back. Out: lava lifted with it, strings of cubes that pour off it, drips. Moving in it: a bow wave and a wake; lying: a
-- slow seam. A loose stone on a platform: bricks and dust instead. Copied from the eruption's own (coreLava's Burst column, Air's drops, the pool's
-- plates) and coreGiantLayers' bursts. Giant steps it once a frame, after his bones are posed. Nothing here is asked of the server.
local Workspace = game:GetService("Workspace")
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)
local coreGiantLava = require(script.Parent.coreGiantLava)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local coreLava = require(script.Parent.coreLava)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local giantSplashes = require(script.Parent.giantSplashes)
local lavaTouchBoxes = require(script.Parent.lavaTouchBoxes)

local lavaTouch = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local AWAY = CFrame.new(0, -500, 0)
local numbers = creatureFx.Numbers

local Tune = table.freeze({
	SEEN = 200,
	-- A bone that goes faster than this was put elsewhere, not moved.
	JUMP = 420,
	-- A box is wider than the stone in it.
	FILLS = 0.78,
	-- In: this share of it under, and coming down at least so fast. Lifted: this fast up.
	WET = 0.06,
	FALLS = 4,
	LIFTS = 12,
	-- Torn free of it with this share still under; nothing counts for faster than FAST.
	TORN = 0.4,
	-- With this share of it under it was in the lava, not at its edge.
	DEEP = 0.3,
	-- What goes on down pushes it aside again every so many studs, this share of a fall's answer.
	SINKS = 7,
	SINKS_SHARE = 0.6,
	FAST = 130,
	-- How high a crown stands: by the speed and the thing's half width; and at most, by that width and at all.
	HIGH = 0.09,
	HIGH_WIDE = 2.4,
	HIGHEST = 15,
	-- A great one is thrown this much higher than it is reckoned: its tips are few, and what is seen of it is its wall.
	TIPS_OVER = 1.45,
	-- (Not a low one: that is kept low for the core's sake.)
	TIPS_FROM = 6,
	-- It goes on pumping so many beats, this far apart, each this much slower.
	BEATS = 2,
	BEAT = 0.065,
	SLOWER = 0.2,
	-- Lower than this it is a splash without a wall.
	WALLS = 2.2,
	-- Slower than this nothing is thrown up at all.
	SPLASHES = 12,
	FALL = 74,
	-- A crown leans out by this (radians): its middle stays open, and he is seen going down in it.
	LEANS = 0.46,
	-- One this near a bigger one, this soon after it, is part of it.
	JOINS = 0.32,
	-- No more crowns than this stand at once, one for so long: past it what comes down is thrown out low, with no wall.
	BIG = 4,
	-- And at a scene's lens, where nobody has to be shot.
	BIG_SEEN = 5,
	STANDS = 0.7,
	-- His bare core is what is shot: this near it nothing stands higher, and all of it is thrown away from it.
	CORE_NEAR = 17,
	CORE_HIGH = 3.4,
	CORE_OWN = 4.6,
	-- No solid piece nearer the eye than this.
	CLEAR = 13,
	-- Nearer than this its cubes are small ones.
	NEAR = 28,
	-- What pours off a thing as it comes out: strings of cubes, so many at once, so many cubes a second from each, and for how long.
	STRANDS = 14,
	STRAND_RATE = 46,
	STRAND_LASTS = 0.95,
	-- The picture is no taller than this there (studs): what is drawn is seen close.
	CLOSE = 60,
	DRIPS = 1.2,
	-- How many things drip at once.
	DRIPPERS = 8,
	-- Slower than this a thing in the lava only lies there.
	WAKES = 5,
	-- The rim of what lies in it boils up so often at one place and another (seconds, for a thing one stud wide), quicker as it moves; how many copies.
	SEAM_EVERY = 1.1,
	SEAM_MOVES = 0.12,
	POPS = 8,
	-- A stone on a platform this fast: bricks.
	KNOCKS = 13,
})

-- A crown by size: how many ways round it is thrown, how big its cubes are, how many a way, how many copies are taken in turn.
local CROWNS = table.freeze({
	table.freeze({ Ways = 5, Cube = 1.5, Count = 2, Copies = 4, Clots = 2 }),
	table.freeze({ Ways = 11, Cube = 3.1, Count = 3, Copies = 4, Clots = 6 }),
})
-- A way's layers, by size, count and share of its speed: great slow ones that are its foot, its wall, and small quick ones over it.
local LAYERS = table.freeze({
	table.freeze({ Name = "Foot", Size = 1.55, Count = 0.8, From = 0.34, To = 0.7, Spread = 1 }),
	table.freeze({ Name = "Wall", Size = 1, Count = 1, From = 0.52, To = 0.94, Spread = 0.8 }),
	table.freeze({ Name = "Tips", Size = 0.58, Count = 1, From = 0.86, To = 1.12, Spread = 0.6 }),
})
-- Its speeds are written in steps of this.
local SPEED_STEP = 4
-- The lava's crust, lifted by it: plates by size.
local PLATES = 24
local CRUST = Color3.fromRGB(58, 48, 58)
type TBox = lavaTouchBoxes.TBox
type TPiece = {
	Box: TBox,
	Side: string?,
	-- Its name for Mute: a hand's with its side.
	Own: string,
	Last: Vector3?,
	Velocity: Vector3,
	-- Where its lowest and highest are, over the lava under it.
	Low: number,
	High: number,
	Wide: number,
	Level: number,
	At: Vector3,
	IsLava: boolean,
	IsIn: boolean,
	IsLifted: boolean,
	HasTorn: boolean,
	-- All of it was under: it comes up through the lava, not only off it.
	WasUnder: boolean,
	Fastest: number,
	Calm: number,
	Went: number,
	Sinks: number,
	Boils: number,
	DripsTill: number,
}
-- `Turn`: how it is turned where it stands.
type TWay = { Host: Attachment, Layers: { ParticleEmitter }, Skin: ParticleEmitter, Out: Vector3, Turn: CFrame }
type TCrown = {
	Part: Part,
	Ways: { TWay },
	Jet: ParticleEmitter,
	Clots: ParticleEmitter,
	-- Low all round, hopping out over the lava; and the warmth in the middle of it.
	Skirt: ParticleEmitter,
	Heat: ParticleEmitter,
}
-- A plate of crust on its way out over the lava.
type TPlate = {
	Part: Part,
	Size: number,
	At: Vector3,
	Velocity: Vector3,
	Way: Vector3,
	Born: number,
	Seconds: number,
	High: number,
}
-- A string of lava off a thing that comes out: cubes poured from a place under it, fewer and fewer.
type TStrand = {
	Host: Attachment,
	Emitter: ParticleEmitter,
	Piece: TPiece?,
	Off: Vector3,
	Born: number,
	Rate: number,
	Lasts: number,
	FreeAt: number,
}
type TDripper = { Part: Part, Emitter: ParticleEmitter, Piece: TPiece?, Rate: number }
-- One place on a rim that boils up: taken in turn.
type TPop = { Host: Attachment, Glow: ParticleEmitter, Bubbles: ParticleEmitter }
type TTold = { At: Vector3, Reach: number, Born: number, High: number, Lasts: number, IsDry: boolean? }

export type THooks = {
	-- How near a scene's lens nothing may be, nil with no scene on. (Handed in: the scenes' own modules ask this one too.)
	Lens: () -> number?,
	-- A light at a blow; what is heard of a touch.
	Flash: (at: Vector3, bright: number, range: number, seconds: number) -> (),
	Sound: ((touch: giantSplashes.TTouch) -> ())?,
}

local bodyBone: ((name: string) -> CFrame?)? = nil
local handBone: ((side: string, name: string) -> CFrame?)? = nil
local hooks: THooks? = nil

-- While a scene has the lens: how near it nothing may be; nil in a fight.
local function lensClear(): number?
	return if hooks then hooks.Lens() else nil
end

local isOn = true
local poolY = 0
local pieces: { TPiece } = {}
-- The core of the two that have one.
local heart: TPiece? = nil
local clock = 0
local random = Random.new()
local crowns: { { TCrown } } = { {}, {} }
local crownTurn = { 0, 0 }
local plates: { TPlate } = {}
local freePlates: { { Part } } = { {}, {}, {} }
local platesMade = 0
local strands: { TStrand } = {}
local drippers: { TDripper } = {}
local pops: { TPop } = {}
local popTurn = 0
local told: { TTold } = {}
local writes = 0
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}
local muted: { [string]: number } = {}
-- What it wrote last frame, for its films' numbers.
lavaTouch.Writes = 0

-- ============================== What it is made of ==============================

-- A cube's size over its life, each its own.
local function sized(from: number, most: number, last: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, from, from * 0.3),
		NumberSequenceKeypoint.new(0.2, most, most * 0.5),
		NumberSequenceKeypoint.new(0.8, last, last * 0.3),
		NumberSequenceKeypoint.new(1, last * 0.3),
	})
end

local function newCrown(size: number): TCrown
	local look = CROWNS[size]
	-- Fewer of them below High, and so bigger.
	local cube = look.Cube * (if fxBudget.Share() < 1 then 1.35 else 1)
	local part = dinoFx.HiddenPart("LavaCrown", Vector3.one * 0.2)
	part.Parent = Workspace.Terrain
	local ways = table.create(look.Ways)
	for index = 1, look.Ways do
		local frame = CFrame.Angles(0, index / look.Ways * 2 * math.pi, 0)
		local host = burstHost.New("LavaCrownWay")
		local layers = table.create(#LAYERS)
		for slot, layer in LAYERS do
			local lava = coreGiantLava.Cubes(layer.Name, host, cube * layer.Size, 9, Tune.FALL)
			lava.SpreadAngle = Vector2.new(180 / look.Ways * layer.Spread, 8)
			layers[slot] = lava
		end
		-- Its cooled skin goes up with it, unlit.
		local skin = creatureFx.NewEmitter("Skin", creatureFx.SPRITES.BLOCK, host)
		skin.EmissionDirection = Enum.NormalId.Top
		skin.SpreadAngle = Vector2.new(180 / look.Ways, 12)
		skin.Acceleration = Vector3.new(0, -Tune.FALL, 0)
		skin.Size = coreGiantLava.Sizes(cube * 0.85)
		skin.Color = creatureFx.Ramp(houseFire.Flame.Burnt, coreGiantLayers.ROCK.Deep)
		skin.LightEmission = 0
		ways[index] = {
			Host = host,
			Layers = layers,
			Skin = skin,
			Out = frame.LookVector,
			Turn = frame * CFrame.Angles(-Tune.LEANS, 0, 0),
		}
	end
	local middle = Instance.new("Attachment")
	middle.Parent = part
	local function loose(name: string, spread: number, big: number): ParticleEmitter
		local emitter = coreGiantLava.Cubes(name, middle, cube * big, spread, Tune.FALL)
		emitter.Color = coreGiantLayers.Ramps.Lava
		emitter.LightEmission = 0.35
		return emitter
	end
	local skirt = loose("Skirt", 84, 0.45)
	skirt.Speed = NumberRange.new(16, if size == 1 then 26 else 40)
	skirt.Lifetime = NumberRange.new(0.4, 0.75)
	return {
		Part = part,
		Ways = ways,
		Jet = loose("Jet", 5, 0.9),
		Clots = loose("Clots", 34, 1.25),
		Skirt = skirt,
		Heat = coreGiantLava.Warmth("Heat", middle, if size == 1 then 9 else 19),
	}
end

local function takeCrown(size: number): TCrown
	local list = crowns[size]
	local index = crownTurn[size] % CROWNS[size].Copies + 1
	crownTurn[size] = index
	local one = list[index] or newCrown(size)
	list[index] = one
	return one
end

local function takePlate(size: number): Part?
	local kept = table.remove(freePlates[size])
	if kept then return kept end
	if platesMade >= PLATES then return nil end
	platesMade += 1
	local part = dinoFx.HiddenPart("LavaPlate", Vector3.new(1.6 + 1.1 * size, 1.2, 1.2 + 0.5 * size))
	part.Transparency = 0
	part.Material, part.MaterialVariant, part.Color = Enum.Material.Plastic, "Studs", CRUST
	part.CFrame = AWAY
	part.Parent = Workspace.Terrain
	return part
end

local function givePlate(plate: TPlate)
	plate.Part.CFrame = AWAY
	table.insert(freePlates[plate.Size], plate.Part)
end

local function newStrand(): TStrand
	local host = burstHost.New("LavaStrand")
	local emitter = coreGiantLava.Cubes("Strand", host, 1.5, 4, Tune.FALL)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Lifetime = NumberRange.new(0.6, 0.85)
	emitter.Speed = NumberRange.new(0, 3)
	return { Host = host, Emitter = emitter, Piece = nil, Off = Vector3.zero, Born = 0, Rate = 0, Lasts = 0, FreeAt = 0 }
end

local function newDripper(): TDripper
	local part = dinoFx.HiddenPart("LavaDrips", Vector3.one * 4)
	part.CFrame = AWAY
	part.Parent = Workspace.Terrain
	local emitter = creatureFx.NewEmitter("Drips", creatureFx.SPRITES.BLOCK, part)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.SpreadAngle = Vector2.new(6, 6)
	emitter.Lifetime = NumberRange.new(0.5, 0.8)
	emitter.Speed = NumberRange.new(0, 3)
	emitter.Acceleration = Vector3.new(0, -66, 0)
	emitter.Size = sized(1.1, 1.8, 1.3)
	emitter.Color = coreGiantLayers.Ramps.Lava
	emitter.LightEmission = 0.4
	emitter.Brightness = 1.5
	return { Part = part, Emitter = emitter, Piece = nil, Rate = 0 }
end

local function newPop(): TPop
	local host = burstHost.New("LavaSeam")
	-- Lying on it, hot under the dark of him.
	local glow = creatureFx.NewEmitter("Seam", creatureFx.SPRITES.SOFT, host)
	glow.EmissionDirection = Enum.NormalId.Top
	glow.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	glow.SpreadAngle = Vector2.zero
	glow.Lifetime = NumberRange.new(0.9, 1.3)
	glow.Speed = NumberRange.new(0.02)
	glow.Size = numbers({ 0, 2.5, 0.4, 5, 1, 6.5 })
	glow.Transparency = numbers({ 0, 1, 0.3, 0.5, 1, 1 })
	glow.Color = creatureFx.Ramp(houseFire.Flame.Yellow, houseFire.Flame.Orange, houseFire.Flame.Red)
	glow.LightEmission = 0.7
	local bubbles = creatureFx.NewEmitter("Bubbles", creatureFx.SPRITES.BLOCK, host)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.SpreadAngle = Vector2.new(26, 26)
	bubbles.Lifetime = NumberRange.new(0.4, 0.7)
	bubbles.Speed = NumberRange.new(8, 18)
	bubbles.Acceleration = Vector3.new(0, -46, 0)
	bubbles.Size = sized(0.9, 1.5, 1)
	bubbles.Color = coreGiantLayers.Ramps.Lava
	bubbles.LightEmission = 0.4
	bubbles.Brightness = 1.5
	return { Host = host, Glow = glow, Bubbles = bubbles }
end

-- ============================== What lies there ==============================

-- Whether something solid of it may stand at `at`: over lava, off the lens.
local function isOpen(at: Vector3, level: number, clear: number): boolean
	local top, isLava = coreLava.Under(at.X, at.Z)
	if not isLava or not top or math.abs(top - level) > 2 then return false end
	local camera = Workspace.CurrentCamera
	return camera == nil or (camera.CFrame.Position - at).Magnitude > clear
end

local function clearOf(): number
	return math.max(Tune.CLEAR, lensClear() or 0)
end

local function push(size: number, from: Vector3, velocity: Vector3, way: Vector3, high: number, seconds: number)
	-- Where it comes to rest has to be lava too: it never slides over a platform.
	if not isOpen(from, from.Y, 8) or not isOpen(from + velocity * seconds * 0.62, from.Y, 8) then return end
	local part = takePlate(size)
	if not part then return end
	table.insert(plates, {
		Part = part,
		Size = size,
		At = from,
		Velocity = velocity,
		Way = way,
		Born = clock,
		Seconds = seconds,
		High = high,
	})
end

local function throwUp(emitter: ParticleEmitter, count: number, slow: number, fast: number, at: Vector3)
	emitter.Speed = NumberRange.new(slow, fast)
	-- Down in the lava again by the end of it: what is under is not seen.
	local lasts = 2 * fast / Tune.FALL
	emitter.Lifetime = NumberRange.new(lasts * 0.8, lasts * 1.05)
	fxBudget.Emit(emitter, count, at)
end

-- How tall the picture is at `at`, in studs.
local function pictureAt(at: Vector3): number
	local camera = Workspace.CurrentCamera
	if not camera then return math.huge end
	return 2 * (camera.CFrame.Position - at).Magnitude * math.tan(math.rad(camera.FieldOfView / 2))
end

-- A wall of lava thrown up round `at`, `reach` out, `high` at most: further and higher on the side `way` (level, 0 to 1 long) it is thrown to.
local function crown(
	at: Vector3,
	reach: number,
	high: number,
	way: Vector3,
	share: number,
	hasJet: boolean?,
	isLow: boolean?
)
	local eye = if lensClear() then Workspace.CurrentCamera.CFrame.Position else nearView.Eye()
	local toEye = (eye - at) * FLAT
	local isNear = (at - eye).Magnitude < Tune.NEAR
	local size = if high < 4 or isNear then 1 else 2
	local look = CROWNS[size]
	local one = takeCrown(size)
	local clear = clearOf()
	local round = math.max(math.round(reach * 2) / 2, 0.5)
	local speed = math.sqrt(2 * Tune.FALL * high * (if high >= Tune.TIPS_FROM then Tune.TIPS_OVER else 1))
	one.Part.CFrame = CFrame.new(at)
	-- Never a near one. (Off his body lava runs down: only a hand that comes up through it throws a great one on its way out.)
	local isBig = size == 2 and not isLow
	local isOver = isOpen(at, at.Y, clear)
	-- Below High every second way alone, and it pumps once: a burst of one or two is never thinned (fxBudget), and this is many of them.
	local every = if fxBudget.Share() < 1 then 2 else 1
	local thrown: { TWay } = {}
	for index, row in one.Ways do
		if index % every ~= 0 then continue end
		if not isOpen(at + row.Out * round, at.Y, clear) then continue end
		-- So near, nothing is thrown between the eye and what came through.
		if isNear and row.Out:Dot(toEye) > 0.4 * toEye.Magnitude then continue end
		local own = speed * (1 + 0.28 * row.Out:Dot(way)) * random:NextNumber(0.78, 1.08)
		own = math.max(math.round(own / SPEED_STEP), 1) * SPEED_STEP
		burstHost.Place(row.Host, row.Turn + at + row.Out * round)
		table.insert(thrown, row)
		for slot, layer in LAYERS do
			if isNear and slot == 1 then continue end
			local count = if isNear
				then 1
				else look.Count * layer.Count * share * (if isBig or size == 1 then 1 else 0.4)
			throwUp(row.Layers[slot], count, own * layer.From, own * layer.To, at)
		end
		if isBig then throwUp(row.Skin, 2, own * 0.4, own, at) end
	end
	-- It goes on pumping for a moment, lower each time: that fills it from the lava to its tips.
	if isBig then
		for beat = 1, if every > 1 then 1 else Tune.BEATS do
			creatureFx.Later(beat * Tune.BEAT, function()
				for _, row in thrown do
					local own = speed * (1 - Tune.SLOWER * beat) * random:NextNumber(0.85, 1.05)
					fxBudget.Emit(row.Layers[1], 1, at)
					throwUp(row.Layers[2], look.Count * 0.67 * share, own * 0.45, own, at)
				end
			end)
		end
	end
	if not isOver then return end
	if not isNear then
		throwUp(one.Clots, look.Clots * share, speed * 0.8, speed * 1.25, at)
		fxBudget.Emit(one.Heat, if isBig then 4 else 2, at)
	end
	fxBudget.Emit(one.Skirt, if isBig then 16 * share else 6, at)
	if not hasJet then return end
	-- What it went through shuts over it, and the lava leaps up out of the middle.
	creatureFx.Later(0.17, function()
		throwUp(one.Jet, look.Count * 1.2, speed * 0.4, speed * 1.15, at)
	end)
end

-- The lava's own skin pushed out over it from `at`.
local function ripple(at: Vector3, reach: number, strength: number)
	local count = math.round(math.clamp(5 + reach * 0.6, 5, 9) * math.max(fxBudget.Share(), 0.4))
	local size = math.clamp(math.round(strength), 1, 3)
	for index = 1, count do
		local angle = (index + random:NextNumber(-0.25, 0.25)) * 2 * math.pi / count
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		push(size, at + out * reach, out * (12 + 6 * strength), out, 0.6 + 0.4 * strength, 0.6 + 0.1 * strength)
	end
end

-- ============================== Its answers ==============================

local function isTold(at: Vector3, reach: number, high: number): boolean
	for index = #told, 1, -1 do
		local one = told[index]
		local age = clock - one.Born
		if age > one.Lasts then table.remove(told, index) end
		if age > (if one.High == math.huge then one.Lasts else Tune.JOINS) then continue end
		if one.High >= high * 0.8 and ((one.At - at) * FLAT).Magnitude < one.Reach + reach * 0.4 then return true end
	end
	return false
end

-- Whether somebody else answers there now (Told).
local function isSpoken(at: Vector3): boolean
	for _, one in told do
		if one.High < math.huge or clock - one.Born > one.Lasts then continue end
		if ((one.At - at) * FLAT).Magnitude < one.Reach then return true end
	end
	return false
end

-- Somebody else answers for what happens within `reach` of `at` now: nothing is thrown there for a moment (`seconds`), what hangs on him and drips goes on.
function lavaTouch.Told(at: Vector3, reach: number, seconds: number?)
	table.insert(told, { At = at, Reach = reach, Born = clock, High = math.huge, Lasts = seconds or Tune.JOINS })
end

local function countBig(): number
	local count = 0
	for _, one in told do
		if not one.IsDry and one.High >= Tune.WALLS and one.High < math.huge and clock - one.Born < Tune.STANDS then
			count += 1
		end
	end
	return count
end

-- A body goes in through one crown, the first that is as wide as it: what of it follows through the same place throws none of its own.
local function isInCrown(at: Vector3, reach: number): boolean
	for _, one in told do
		if one.IsDry or one.High < Tune.WALLS or one.High == math.huge or clock - one.Born > Tune.STANDS then
			continue
		end
		if reach < one.Reach * 1.5 and ((one.At - at) * FLAT).Magnitude < one.Reach * 1.2 + reach * 0.4 then
			return true
		end
	end
	return false
end

-- How high an answer at `at` may stand, and which way it is thrown, for his core that lies bare in the lava.
local function past(at: Vector3, reach: number, high: number, way: Vector3): (number, Vector3)
	if
		high >= Tune.WALLS and (countBig() >= (if lensClear() then Tune.BIG_SEEN else Tune.BIG) or isInCrown(at, reach))
	then
		high = Tune.WALLS * 0.95
	end
	local core = heart
	if not core or not core.Last or core.Low > 3 or lensClear() then return high, way end
	local off = (at - core.At) * FLAT
	if off.Magnitude > Tune.CORE_NEAR then return high, way end
	if off.Magnitude < 1 then return math.min(high, Tune.CORE_OWN), way end
	return math.min(high, Tune.CORE_HIGH), off.Unit * 0.9
end

local function byEye(at: Vector3): boolean
	return not lensClear() and (at - nearView.Eye()).Magnitude < 20
end

local function shake(at: Vector3, high: number)
	if lensClear() or high < 3 then return end
	creatureFx.Shake(at, math.min(high * 0.16, 2.2), 110)
end

local function highOf(speed: number, reach: number): number
	return math.min(speed * reach * Tune.HIGH, reach * Tune.HIGH_WIDE, Tune.HIGHEST)
end

local function tell(
	what: giantSplashes.TWhat,
	at: Vector3,
	high: number,
	reach: number,
	speed: number,
	isBody: boolean,
	isSinking: boolean?,
	isHand: boolean?
)
	local calls = hooks
	if not calls or not calls.Sound then return end
	calls.Sound({
		What = what,
		At = at,
		High = high,
		Reach = reach,
		Speed = speed,
		IsBody = isBody,
		IsSinking = isSinking,
		IsHand = isHand,
	})
end

-- A thing `reach` round went into the lava at `at` (its top) with `velocity`; `share` of the answer (1); `isBody`: whether it is of a body in one
-- piece, and with nil nothing is heard of it. For what no bone of his is, whose move has a cue of its own; his own are found.
function lavaTouch.In(at: Vector3, reach: number, velocity: Vector3, share: number?, isBody: boolean?)
	if not isOn or not creatureFx.IsNear(at, Tune.SEEN) then return end
	local speed = math.min(velocity.Magnitude, Tune.FAST)
	local high = highOf(speed, reach) * (share or 1)
	if high < 0.5 or isTold(at, reach, high) then return end
	-- As heavy as it is, however low its crown is kept.
	if isBody ~= nil then tell("In", at, high, reach, speed, isBody, share == Tune.SINKS_SHARE) end
	if speed < Tune.SPLASHES then high = math.min(high, Tune.WALLS * 0.9) end
	local flat = velocity * FLAT
	local way = if speed > 1 then flat / math.max(speed, 1) else Vector3.zero
	high, way = past(at, reach, high, way)
	table.insert(told, { At = at, Reach = reach, Born = clock, High = high, Lasts = Tune.STANDS })
	local up = at + UP * 0.6
	if byEye(at) then
		coreGiantLayers.Throw(up, UP + way, { { "Splash", 10 }, { "FireChips", 8 } })
		return
	end
	if high >= Tune.WALLS then crown(at, reach * 0.9, high, way, 1, high > 6 and reach < 5) end
	if high > 1 then ripple(at, reach * 1.2, math.clamp(high / 4, 0.6, 3)) end
	local big = high / 6
	coreGiantLayers.Throw(up, UP + way * 0.8, {
		{ "Splash", math.round(4 + 6 * big) },
		{ "FireStreaks", if high > 4 then math.round(5 * big) else 0 },
		{ "FireCore", if high > 6 then 1 else 0 },
		{ "FireGlow", if high > 7 then 1 else 0 },
		{ "Embers", math.round(4 * big) },
	})
	shake(at, high)
	local calls = hooks
	if calls and high > 6 then calls.Flash(at + UP * 4, math.min(0.25 + high * 0.03, 0.6), 34, 0.35) end
end

-- A thing of no bone of his, `size` studs round, strikes at `at` at `speed` straight down: false where there is no lava, and nothing is thrown.
function lavaTouch.Land(at: Vector3, size: number, speed: number): boolean
	local top, isLava = coreLava.Under(at.X, at.Z)
	if not top or not isLava then return false end
	lavaTouch.In(Vector3.new(at.X, top, at.Z), size, -UP * speed)
	return true
end

-- It begins to come up at `at`: the lava swells over it, and pours off it in strings.
local function lift(piece: TPiece, at: Vector3, reach: number, under: number)
	if not creatureFx.IsNear(at, Tune.SEEN) or isSpoken(at) then return end
	ripple(at, reach * 0.9, 1)
	coreGiantLayers.Throw(at + UP * 0.4, UP, { { "Splash", math.round(3 + reach * 0.6) } })
	-- Strands hang only on what lay deep in it: not on a hand that held the rim.
	if byEye(at) or under < Tune.DEEP then return end
	local left = random:NextInteger(2, 4)
	-- So close that one would lie across the picture.
	if pictureAt(at) < Tune.CLOSE * 0.5 then return end
	for slot = 1, math.ceil(Tune.STRANDS * math.max(fxBudget.Share(), 0.4)) do
		if left == 0 then break end
		local strand = strands[slot] or newStrand()
		strands[slot] = strand
		if strand.Piece or clock < strand.FreeAt then continue end
		left -= 1
		local angle = left * 2.4 + random:NextNumber(-0.5, 0.5)
		strand.Piece = piece
		strand.Off = Vector3.new(math.cos(angle), 0, math.sin(angle)) * reach * random:NextNumber(0.35, 0.8)
		strand.Born = clock
		strand.Rate = -1
		strand.Lasts = Tune.STRAND_LASTS * random:NextNumber(0.7, 1.35) * (if reach > 4 then 1.4 else 1)
	end
end

-- Lava thrown up by what tears out of it at `at`.
local function out(piece: TPiece, at: Vector3, reach: number, velocity: Vector3)
	local high = highOf(velocity.Y, reach)
	if high < 0.8 or velocity.Y < Tune.SPLASHES or not creatureFx.IsNear(at, Tune.SEEN) then return end
	if isTold(at, reach, high) then return end
	tell("Out", at, high, reach, velocity.Y, not piece.Box.IsLoose, false, piece.Side ~= nil)
	local way = velocity * FLAT / math.max(velocity.Magnitude, 1)
	high, way = past(at, reach, high, way)
	table.insert(told, { At = at, Reach = reach, Born = clock, High = high, Lasts = Tune.STANDS })
	shake(at, high * 0.7)
	local up = at + UP * 0.6
	if byEye(at) then
		coreGiantLayers.Throw(up, UP, { { "Splash", 10 }, { "FireChips", 8 } })
		return
	end
	if high >= Tune.WALLS then
		crown(at, reach * 0.75, high, way * 0.6, 0.8, false, piece.Side == nil or not piece.WasUnder)
		ripple(at, reach * 1.1, math.clamp(high / 5, 0.5, 2.5))
	end
	coreGiantLayers.Throw(up, UP + way * 0.5, { { "Splash", math.round(5 + 8 * high / 6) } })
end

-- One of his stones came down on a platform or rock.
local function knock(at: Vector3, reach: number, speed: number)
	if not creatureFx.IsNear(at, Tune.SEEN) or isTold(at, reach, speed * 0.1) then return end
	table.insert(told, { At = at, Reach = reach, Born = clock, High = speed * 0.1, Lasts = Tune.STANDS, IsDry = true })
	local size = math.clamp(speed * math.sqrt(reach) / 110, 0.3, 1.2)
	coreGiantLayers.Throw(at + UP * 0.6, UP, {
		{ "Dust", math.round(7 * size) },
		{ "Grit", math.round(16 * size) },
		{ "RockChips", math.round(8 * size) },
	})
	if not byEye(at) then creatureFx.Ring("RingRock", math.round(2 * size), at + UP * 0.6, 1) end
	if not lensClear() then creatureFx.Shake(at, 1.3 * size, 90) end
end

-- ============================== His stones ==============================

local function frameOf(piece: TPiece): CFrame?
	local side = piece.Side
	if side then return if handBone then handBone(side, piece.Box.Bone) else nil end
	return if bodyBone then bodyBone(piece.Box.Bone) else nil
end

local function forget(piece: TPiece)
	piece.Last = nil
	piece.IsIn, piece.IsLifted = false, false
	piece.DripsTill = 0
	piece.Velocity = Vector3.zero
end

local function wake(piece: TPiece, speed: number, flat: Vector3, dt: number)
	piece.Went += speed * dt
	local every = 1.6 + piece.Wide * 0.35
	if piece.Went < every then return end
	piece.Went = 0
	local way = flat.Unit
	local across = Vector3.new(-way.Z, 0, way.X)
	local at = Vector3.new(piece.At.X, piece.Level, piece.At.Z)
	tell("Wades", at, 0, piece.Wide, speed, true)
	local strength = math.clamp(speed / 18, 0.5, 2)
	local size = math.clamp(math.round(piece.Wide / 2.4), 1, 3)
	for _, side in { 1, -1 } do
		push(
			size,
			at + way * piece.Wide * 0.75 + across * side * piece.Wide * 0.6,
			across * side * (6 + speed * 0.35) + way * speed * 0.35,
			(across * side + way * 0.6).Unit,
			0.5 + 0.5 * strength,
			0.7
		)
	end
end

local function stepPiece(piece: TPiece, dt: number)
	local frame = frameOf(piece)
	if not frame then
		forget(piece)
		return
	end
	local box = piece.Box
	local at = frame * box.Middle
	local last = piece.Last
	piece.Last = at
	local half = box.Half
	local x, y, z = frame.XVector * half.X, frame.YVector * half.Y, frame.ZVector * half.Z
	local tall = (math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y)) * Tune.FILLS
	local wide = math.sqrt(
		(math.abs(x.X) + math.abs(y.X) + math.abs(z.X)) * (math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z))
	) * 0.72
	local velocity = if last then (at - last) / dt else Vector3.zero
	if velocity.Magnitude > Tune.JUMP then last = nil end
	-- The fastest of the last moments: what lands is slowed by then.
	local was = piece.Velocity
	piece.Velocity = if velocity.Magnitude > was.Magnitude or last == nil
		then velocity
		else was:Lerp(velocity, math.min(dt * 22, 1))
	local top, isLava = coreLava.Under(at.X, at.Z)
	if not top then
		top, isLava = poolY, false
	end
	local level = top :: number
	local low, high = at.Y - tall - level, at.Y + tall - level
	local wasLow, wasLava = piece.Low, piece.IsLava
	piece.Low, piece.High, piece.Wide, piece.Level, piece.At, piece.IsLava = low, high, wide, level, at, isLava
	local under = math.clamp(-low / (2 * tall), 0, 1)
	if not last then
		-- As it is first seen: whatever it is in, it was in.
		piece.IsIn = isLava and under > Tune.WET
		piece.IsLifted = false
		piece.Velocity = Vector3.zero
		return
	end
	local isMuted = (muted[box.Name] or 0) > clock or (muted[piece.Own] or 0) > clock
	local surface = Vector3.new(at.X, level, at.Z)
	if not isLava then
		if piece.IsIn and wasLava and low > 0 then piece.IsIn = false end
		if
			not isMuted
			and box.IsLoose
			and not wasLava
			and wasLow > 0
			and low <= 0
			and -piece.Velocity.Y > Tune.KNOCKS
		then
			knock(surface, wide, piece.Velocity.Magnitude)
		end
		return
	end
	local speedUp = velocity.Y
	if not piece.IsIn then
		if under > Tune.WET then
			piece.IsIn, piece.IsLifted, piece.Calm, piece.Sinks, piece.WasUnder = true, false, 0, 0, false
			if not isMuted and -piece.Velocity.Y > Tune.FALLS then
				lavaTouch.In(
					surface,
					wide * (0.6 + 0.4 * math.min(under * 2, 1)),
					piece.Velocity,
					box.Share,
					not box.IsLoose
				)
			end
		end
		return
	end
	if under >= 1 then
		piece.IsLifted, piece.WasUnder = false, true
		return
	end
	if speedUp > Tune.LIFTS then
		if not piece.IsLifted then
			-- It gives over it first, and hangs on to it.
			piece.IsLifted, piece.HasTorn, piece.Fastest = true, false, 0
			if not isMuted then lift(piece, surface, wide, under) end
		end
		piece.Calm = 0
		piece.Fastest = math.max(piece.Fastest, speedUp)
		-- And lets go as he tears free: half out, or as fast as he gets.
		if not piece.HasTorn and (under < Tune.TORN or speedUp < piece.Fastest * 0.85) then
			piece.HasTorn = true
			if not isMuted then out(piece, surface, wide, velocity * (math.min(piece.Fastest, Tune.FAST) / speedUp)) end
		end
	elseif piece.IsLifted and speedUp < 1 then
		piece.Calm += dt
		if piece.Calm > 0.25 then piece.IsLifted = false end
	end
	if -speedUp > Tune.SPLASHES * 0.8 then
		piece.Sinks -= speedUp * dt
		if piece.Sinks > Tune.SINKS then
			piece.Sinks = 0
			if not isMuted then lavaTouch.In(surface, wide, piece.Velocity, Tune.SINKS_SHARE, not box.IsLoose) end
		end
	end
	if under <= 0 then
		piece.IsIn = false
		if speedUp > 2 then piece.DripsTill = clock + Tune.DRIPS end
		return
	end
	local flat = velocity * FLAT
	local speed = flat.Magnitude
	if speed > Tune.WAKES and not isMuted then wake(piece, speed, flat, dt) end
end

-- ============================== Each frame ==============================

local function stepPlates()
	for index = #plates, 1, -1 do
		local plate = plates[index]
		local u = (clock - plate.Born) / plate.Seconds
		if u >= 1 then
			givePlate(plate)
			plates[index] = plates[#plates]
			plates[#plates] = nil
			continue
		end
		local gone = 1 - (1 - u) ^ 1.8
		local at = plate.At + plate.Velocity * plate.Seconds * 0.62 * gone
		local top = plate.High * math.min(u * 7, 1) * (1 - u) ^ 0.8
		table.insert(reusableParts, plate.Part)
		table.insert(
			reusableFrames,
			CFrame.lookAlong(at + UP * (top - 0.62), plate.Way) * CFrame.Angles(0.6 * (1 - u), 0, 0)
		)
	end
end

local function setRate(emitter: ParticleEmitter, rate: number)
	emitter.Rate = rate * fxBudget.Share()
	emitter.Enabled = rate > 0
	writes += 2
end

local function endStrand(strand: TStrand)
	strand.Piece = nil
	strand.FreeAt = clock + strand.Emitter.Lifetime.Max
	setRate(strand.Emitter, 0)
end

local function stepStrands()
	for _, strand in strands do
		local piece = strand.Piece
		if not piece then continue end
		local age = clock - strand.Born
		if not piece.Last or age > strand.Lasts then
			endStrand(strand)
			continue
		end
		local at = piece.At
		local low = math.max(piece.Level + piece.Low + 0.8, piece.Level)
		burstHost.PlaceAt(strand.Host, Vector3.new(at.X, low, at.Z) + strand.Off)
		writes += 1
		-- Thick, then thinner, then drop by drop.
		local rate = math.ceil(Tune.STRAND_RATE * (1 - age / strand.Lasts) ^ 1.4 / 8) * 8
		if rate == strand.Rate then continue end
		strand.Rate = rate
		setRate(strand.Emitter, rate)
	end
end

local function stepDrips()
	for _, piece in pieces do
		if piece.DripsTill <= clock then continue end
		local has = false
		for _, dripper in drippers do
			if dripper.Piece == piece then has = true end
		end
		if has then continue end
		for slot = 1, Tune.DRIPPERS do
			local dripper = drippers[slot] or newDripper()
			drippers[slot] = dripper
			if dripper.Piece then continue end
			dripper.Piece = piece
			tell("Runs", piece.At, 0, piece.Wide, 0, true)
			local size = math.round(piece.Wide * 1.3)
			dripper.Part.Size = Vector3.new(size, 0.4, size)
			break
		end
	end
	for _, dripper in drippers do
		local piece = dripper.Piece
		if not piece then continue end
		local left = piece.DripsTill - clock
		if left <= 0 or not piece.Last then
			dripper.Piece = nil
			dripper.Rate = 0
			setRate(dripper.Emitter, 0)
			continue
		end
		dripper.Part.CFrame = CFrame.new(piece.At.X, piece.Level + piece.Low + 0.6, piece.At.Z)
		writes += 1
		local rate = math.ceil(left / Tune.DRIPS * 3) ^ 2 * 4 + math.round(piece.Wide)
		if rate ~= dripper.Rate then
			dripper.Rate = rate
			setRate(dripper.Emitter, rate)
		end
	end
end

-- The rim of what is partly in it: hot, boiling up here and there; before what moves it stands in a bow wave.
local function stepSeam(piece: TPiece, dt: number)
	if not piece.Last or not piece.IsIn or not piece.IsLava or piece.Low >= 0 or piece.High <= 0 then return end
	local flat = piece.Velocity * FLAT
	local speed = flat.Magnitude
	local isMoving = speed > Tune.WAKES
	-- It breathes.
	piece.Boils -= dt * (1 + Tune.SEAM_MOVES * math.min(math.abs(piece.Velocity.Y) + speed, 40)) * (0.75 + 0.5 * math.sin(
		clock * 1.9 + piece.Wide
	))
	if piece.Boils > 0 then return end
	piece.Boils = Tune.SEAM_EVERY / piece.Wide / math.max(fxBudget.Share(), 0.4)
	local angle = random:NextNumber(0, 2 * math.pi)
	local off = Vector3.new(math.cos(angle), 0, math.sin(angle))
	if isMoving then off = (off * 0.75 + flat.Unit).Unit end
	local at = Vector3.new(piece.At.X, piece.Level + 0.15, piece.At.Z)
		+ off * piece.Wide * random:NextNumber(0.85, 1.05)
	if isSpoken(at) or not isOpen(at, piece.Level, 8) or not creatureFx.IsNear(at, Tune.SEEN) then return end
	popTurn = popTurn % Tune.POPS + 1
	local pop = pops[popTurn] or newPop()
	pops[popTurn] = pop
	burstHost.Place(
		pop.Host,
		if isMoving then CFrame.fromMatrix(at, off:Cross(UP), (UP + off * 0.8).Unit) else CFrame.new(at)
	)
	writes += 1
	if not isMoving then fxBudget.Emit(pop.Glow, 1, at) end
	fxBudget.Emit(pop.Bubbles, if isMoving then 3 + math.min(math.round(speed / 7), 5) else 2, at)
end

-- ============================== Public ==============================

-- Whose bones it watches: `name` a giant's (GiantTypes.TKind.Name), `hand` a bone of a loose hand of his, `level` his pool's lava.
function lavaTouch.SetHost(
	name: string,
	bone: (name: string) -> CFrame?,
	hand: ((side: string, name: string) -> CFrame?)?,
	level: number,
	calls: THooks
)
	bodyBone, handBone, poolY, hooks = bone, hand, level, calls
	table.clear(pieces)
	table.clear(muted)
	heart = nil
	local function watch(box: TBox, side: string?)
		table.insert(pieces, {
			Box = box,
			Side = side,
			Own = if side then `{box.Name}{side}` else box.Name,
			Last = nil,
			Velocity = Vector3.zero,
			Low = 0,
			High = 0,
			Wide = 0,
			Level = 0,
			At = Vector3.zero,
			IsLava = false,
			IsIn = false,
			IsLifted = false,
			HasTorn = false,
			WasUnder = false,
			Fastest = 0,
			Calm = 0,
			Went = 0,
			Sinks = 0,
			Boils = random:NextNumber(0, 0.3),
			DripsTill = 0,
		})
	end
	for _, box in lavaTouchBoxes[name] or {} do
		watch(box, nil)
		if box.Name == "Heart" then heart = pieces[#pieces] end
	end
	if not hand then return end
	for _, side in { "L", "R" } do
		for _, box in lavaTouchBoxes.Hand do
			watch(box, side)
		end
	end
end

-- `name` ("Waist", "HeadL", "Palm", "PalmL", "Claws") throws nothing for `seconds`: somebody shows that touch by hand.
function lavaTouch.Mute(name: string, seconds: number)
	muted[name] = clock + seconds
end

-- All of it off, or on again.
function lavaTouch.SetOn(isIt: boolean)
	isOn = isIt
end

-- Built a piece a call ahead of the fight: true once it is.
function lavaTouch.Warm(): boolean
	for size, look in CROWNS do
		if #crowns[size] < look.Copies then
			crowns[size][#crowns[size] + 1] = newCrown(size)
			return false
		end
	end
	if #strands < Tune.STRANDS then
		table.insert(strands, newStrand())
		return false
	end
	if #drippers < Tune.DRIPPERS then
		table.insert(drippers, newDripper())
		return false
	end
	if #pops < Tune.POPS then
		table.insert(pops, newPop())
		return false
	end
	return true
end

-- Nothing of it is left: the match is over, a scene is skipped, he is gone.
function lavaTouch.Clear()
	bodyBone, handBone, hooks = nil, nil, nil
	table.clear(pieces)
	heart = nil
	table.clear(told)
	for _, plate in plates do
		givePlate(plate)
	end
	table.clear(plates)
	for _, strand in strands do
		endStrand(strand)
	end
	for _, dripper in drippers do
		dripper.Piece, dripper.Rate = nil, 0
		dripper.Emitter.Enabled = false
	end
end

-- Once a frame, `dt` of the enemies' time, after his bones are posed.
function lavaTouch.Step(dt: number)
	if dt <= 0 then return end
	clock += dt
	writes = 0
	if isOn then
		for _, piece in pieces do
			stepPiece(piece, dt)
			stepSeam(piece, dt)
		end
	end
	table.clear(reusableParts)
	table.clear(reusableFrames)
	stepPlates()
	stepStrands()
	stepDrips()
	if #reusableParts > 0 then
		Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	lavaTouch.Writes = writes + #reusableParts
end

return lavaTouch
