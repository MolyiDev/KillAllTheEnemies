-- A lucky dap's blast (dapFx calls it as the drawn frames end), in both places. A super one is gold: the hands' burst, a
-- burst of light on the floor, a fountain and a front rolling out along the floor. A mega one breaks the floor and goes
-- on: the two of them throw up an arm of fire each, his gold and hers red, that wind round one another and dap again over
-- everybody's heads, and what comes off that is the head of the cloud.
-- The front goes at the speed and for the time the server kills by (EmotesCore, EnemiesService's DapBlast), on the
-- match's clock, and what it reaches is thrown away from the hands (blasts).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local blasts = require(script.Parent.blasts)
local brokenFloor = require(script.Parent.brokenFloor)
local dapKit = require(script.Parent.dapKit)
local dapRays = require(script.Parent.dapRays)
local fxBudget = require(script.Parent.fxBudget)
local fxLater = require(script.Parent.fxLater)
local motorParts = require(script.Parent.motorParts)
local thrownPieces = require(script.Parent.thrownPieces)
local voxels = require(script.Parent.voxels)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local dapBlast = {}

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local BLOCK = voxels.BLOCK
local SOFT = "rbxassetid://131076345923453"
local GOLD, RED = dapKit.GOLD, dapKit.RED
local numbers, ramp = dapKit.Numbers, dapKit.Ramp

-- The pistol kit's thin square ring (Assets/effects/pistol/images.json).
local FRAME = "rbxassetid://95964908646384"

local Tune = table.freeze({
	-- Over the floor, so what lies on it never fights it for depth.
	LIFT = 0.1,
	-- What the blast throws leans this far off straight up, away from the lens: a whole ball of it goes through whoever
	-- looks from inside it.
	LEAN = 0.9,
	SUPER = table.freeze({
		Molten = 9,
		Fire = 26,
		Shade = 13,
		Fountain = 24,
		Streaks = 22,
		Pops = 8,
		Glints = 22,
	}),
	MEGA = table.freeze({
		Molten = 9,
		Fire = 22,
		Shade = 11,
		Streaks = 32,
		Pops = 8,
		Glints = 26,
	}),
	-- The front, a frame: a point every SPACING studs round it, between these two counts at the norm, each looked for on
	-- the floor from this far over the hands' to this far down, none past RANGE of the camera.
	SPACING = 17,
	POINTS = NumberRange.new(8, 16),
	LOOK_UP = 14,
	SEARCH = 44,
	RANGE = 190,
	BRICK_CHANCE = 0.3,
	-- None is torn up nearer the lens than this, nor thrown its way from twice as far: one fills the view.
	BRICK_CLEAR = 16,
	-- Nor anything of the front nearer than this.
	CLEAR = 9,
	LOW_CLEAR = 20,
	-- What the front left in the air is over by this long after it, and all the rest of it.
	FRONT_OVER = 0.85,
	OVER = 2,
	-- The front has no pool of light of its own until it is this far out: a ring of them on one spot is a white floor.
	FLASH_FROM = 24,
	BRICK_OUT = NumberRange.new(5, 15),
	BRICK_LIFT = NumberRange.new(16, 32),
	PIECES = 56,
	-- Its picture is drawn out to here, at the front's own speed; past it the points carry it alone.
	WAVE_STUDS = 62,
	-- What the front kills is thrown from the hands: reviveBlastFx's own numbers.
	THROW_REACH = 2,
	THROW_PAST = 10,
	THROW_LIFT = 1.15,
	THROW_STEP = 6,
	-- The two arms: how long they climb, and to where; a throw of them every ARM_STEP studs of the way.
	CLIMB = 0.6,
	TOP = 28,
	-- They lean off from a lens near them until they meet this far across from it: straight up, whoever threw them never
	-- sees them meet.
	ACROSS = 48,
	-- Each goes up on its own thrower's side, FROM studs out from the hands and WIDE at its widest: a gate the two stand
	-- whole under, and a boss is thrown away through.
	FROM = 6,
	-- How much of the way across they start: never beside the lens.
	BASE = 0.14,
	WIDE = 17,
	ARM_STEP = 2.4,
	ARM_MOST = 4,
	-- The head: this many throws round it.
	CAP = 10,
	-- The floor broken round a mega one, two rings of slabs { studs out, how many, the smallest template }, and for how
	-- long. A few a frame from inside out: laid all at once they are the longest frame of it. Left open to the lens past
	-- this much toward it, so the two of them are seen whole in it.
	CRATER = table.freeze({ table.freeze({ 9.5, 11, 1 }), table.freeze({ 14, 17, 2 }) }),
	CRATER_SECONDS = 5,
	CRATER_OPEN = 0.6,
	SLABS_A_FRAME = 4,
	SLABS = 28,
	-- Kept built: as many of each template.
	SLABS_BUILT = 42,
})

export type TBlast = {
	-- The hands, and the floor under them.
	At: Vector3,
	Floor: Vector3,
	Color: Color3,
	IsMega: boolean,
	-- The two players' own colours, and the way from the one to the other.
	One: Color3,
	Two: Color3,
	Way: Vector3,
	-- A beat for whoever shakes the view and plays the sounds.
	Beat: (name: string, at: Vector3) -> (),
}
type TRolling = TBlast & {
	StartedAt: number,
	Reach: number,
	ThrownTo: number,
	-- Slabs of its broken floor laid.
	Laid: number,
	-- How far the two arms lean off, the way One's goes up from the hands (Two's the other), how far up they are, and
	-- whether they have met.
	Lean: Vector3,
	Side: Vector3,
	Climbed: number,
	HasMet: boolean,
}

local random = Random.new()
local pieces = thrownPieces.NewPool("DapPieces", Tune.PIECES)
pieces.Landed = thrownPieces.BrickLanded
local slabs: brokenFloor.TPool? = nil
local slabTemplates: { BasePart } = {}
local brickTemplates: { BasePart } = {}
local rolling: { TRolling } = {}
-- What each point of the front was last painted in: a colour written is an engine call, and most points keep theirs.
local painted: { [dapKit.TCopy]: any } = {}
local later: fxLater.TCalls = {}
local clock = 0
-- Bricks are still being built for a blast on its way.
local isWarming = false

-- ============================== Its layers ==============================

-- The bursts, their icons' own: white, then gold over orange for a super one; white, gold, fire and blood for a mega.
local SUPER_BURST: { dapRays.TRing } = {
	{ Color = "White", Count = 8, Long = 6, Second = 0.55, Back = -1, Hold = 0.16 },
	{ Color = "Golden", Count = 16, Long = 13, Second = 0.72, Back = 1.2, Hold = 0.2 },
	{ Color = "Deep", Count = 18, Long = 18, Second = 0.84, Back = 2.6, Hold = 0.18, Delay = 0.03 },
}
local MEGA_BURST: { dapRays.TRing } = {
	{ Color = "White", Count = 8, Long = 8, Second = 0.55, Back = -1, Hold = 0.18 },
	{ Color = "Flash", Count = 14, Long = 15, Second = 0.72, Back = 1.2, Hold = 0.22 },
	{ Color = "Fire", Count = 16, Long = 21, Second = 0.72, Back = 2.8, Hold = 0.2, Delay = 0.03 },
	{ Color = "Blood", Count = 18, Long = 28, Second = 0.84, Back = 4.4, Hold = 0.18, Delay = 0.06 },
}
-- The second dap's, over everybody: as many times that.
local SKY_BURST = 1.7

local function heart(size: number, tones: dapKit.TTones)
	return function(make)
		dapKit.Glow(make, 0.6 * size, tones)
	end
end

local function body(size: number, tones: dapKit.TTones, isMega: boolean)
	return function(make)
		dapKit.Details(make, 1.2 * size, tones, 50)
		dapKit.Paint(make, "Molten", {
			Size = 3.4 * size,
			Life = NumberRange.new(0.6, 0.9),
			Speed = NumberRange.new(10 * size, 26 * size),
			Spread = 50,
			Drag = 4.5,
			Rise = 6,
			Tones = tones,
			Z = 1,
		})
		dapKit.Paint(make, "Fire", {
			Size = 1.5 * size,
			Life = NumberRange.new(0.55, 0.95),
			Speed = NumberRange.new(28 * size, 78 * size),
			Spread = 48,
			Drag = 3.5,
			Rise = 4,
			Tones = if isMega then RED else tones,
		})
		dapKit.Paint(make, "Shade", {
			Size = 1.6 * size,
			Life = NumberRange.new(0.6, 1.05),
			Speed = NumberRange.new(26 * size, 72 * size),
			Spread = 50,
			Drag = 3.5,
			Rise = 2,
			Tones = if isMega then RED else tones,
			Shade = true,
		})
		if isMega then return end
		-- Straight up out of the hands and down again round them.
		local fountain = dapKit.Paint(make, "Fountain", {
			Size = 1.25,
			Life = NumberRange.new(1, 1.4),
			Speed = NumberRange.new(26, 42),
			Spread = 24,
			Drag = 0.6,
			Rise = -46,
			Tones = tones,
			Z = 0.6,
		})
		fountain.LightEmission = 0.5
	end
end

local function ground(size: number, tones: dapKit.TTones)
	return function(make)
		-- Out at the front's own speed.
		local seconds = Tune.WAVE_STUDS / EmotesCore.BLAST_SPEED
		local wave = dapKit.Flat(make, "Wave", FRAME, { 0, 2, 1, 2 * Tune.WAVE_STUDS }, seconds, 0.3)
		wave.Color = ramp({ tones.Pale, tones.Hue, tones.Deep }, { 0, 0.15, 1 })
		wave.Transparency = numbers({ 0, 0, 0.45, 0.2, 1, 1 })
		wave.LightEmission, wave.Brightness = 0.25, 1.3
		local wash = dapKit.Flat(make, "Wash", SOFT, { 0, 26 * size, 1, 38 * size }, 0.34, 0.1)
		wash.Color = ColorSequence.new(tones.Hue, tones.Deep)
		wash.Transparency = numbers({ 0, 0.68, 0.3, 0.82, 1, 1 })
		dapKit.Puffs(make, "Puffs", 6 * size, NumberRange.new(0.8, 1.2), NumberRange.new(18, 36), 84)
	end
end

local superHeart, superBody = dapKit.NewPool(1, heart(1, GOLD)), dapKit.NewPool(1, body(1, GOLD, false))
local superGround = dapKit.NewPool(1, ground(1, GOLD))
local megaHeart, megaBody = dapKit.NewPool(1, heart(1.35, GOLD)), dapKit.NewPool(1, body(1.45, GOLD, true))
local megaGround = dapKit.NewPool(1, ground(1.2, GOLD))

-- One point of the front as it passes: seen hundreds of times in a second, so each is small and quick.
local front = dapKit.NewPool(Tune.POINTS.Max, function(make)
	local flash = dapKit.Flat(make, "Flash", SOFT, { 0, 8, 1, 11 }, 0.18, 0.1)
	flash.Transparency = numbers({ 0, 0.66, 0.3, 0.8, 1, 1 })
	for name, isShade in { Fence = false, Shade = true } do
		dapKit.Paint(make, name, {
			Size = 1.7,
			Life = NumberRange.new(0.35, 0.65),
			Speed = NumberRange.new(8, 38),
			Spread = 9,
			Drag = 3.2,
			Rise = 3,
			Tones = GOLD,
			Shade = isShade,
		})
	end
	dapKit.Puffs(make, "Puffs", 3.6, NumberRange.new(0.5, 0.8), NumberRange.new(5, 12), 35)
end)

-- What an arm of fire is thrown from on its way up: his gold, hers red.
local function arm(tones: dapKit.TTones)
	return dapKit.NewPool(Tune.ARM_MOST * 2, function(make)
		dapKit.Paint(make, "Fire", {
			Size = 4.4,
			Life = NumberRange.new(0.6, 1),
			Speed = NumberRange.new(1, 7),
			Spread = 180,
			Drag = 2,
			Rise = 5,
			Tones = tones,
			Z = 0.6,
		})
		dapKit.Paint(make, "Shade", {
			Size = 3.8,
			Life = NumberRange.new(0.8, 1.25),
			Speed = NumberRange.new(2, 9),
			Spread = 180,
			Drag = 2,
			Rise = 4,
			Tones = tones,
			Shade = true,
		})
		local tip = make("Tip", SOFT)
		tip.Lifetime, tip.Speed = NumberRange.new(0.1), NumberRange.new(0)
		tip.Size = numbers({ 0, 8, 1, 5 })
		tip.Color = ColorSequence.new(tones.Hue, tones.Deep)
		tip.Transparency = numbers({ 0, 0.55, 1, 1 })
		tip.LightEmission, tip.ZOffset = 1, 1
	end)
end
local arms = { arm(GOLD), arm(RED) }

-- The second dap, over everybody.
local sky = dapKit.NewPool(1, function(make)
	dapKit.Glow(make, 1.7, GOLD)
	-- What falls out of it, long after.
	local rain = make("Rain", BLOCK)
	rain.SpreadAngle = Vector2.new(100, 100)
	rain.Lifetime, rain.Speed, rain.Drag = NumberRange.new(1.5, 2.5), NumberRange.new(18, 62), 1.8
	rain.Acceleration = Vector3.new(0, -26, 0)
	rain.Size = numbers({ 0, 1.6, 0.7, 1.2, 1, 0 })
	rain.Color = ramp({ GOLD.Hot, GOLD.Hue, RED.Hue, RED.Dusk })
	rain.LightEmission, rain.Brightness = 0.5, 1.6
end)
-- The head of the cloud: a ring of it thrown out flat from there, a throw a side, open in its middle: what is thrown out
-- of the map goes by under it.
local cap = dapKit.NewPool(Tune.CAP, function(make)
	for name, isShade in { Fire = false, Shade = true } do
		dapKit.Paint(make, name, {
			Size = if isShade then 6 else 7,
			Life = NumberRange.new(0.6, 1.1),
			Speed = NumberRange.new(44, 84),
			Spread = 16,
			Drag = 2.6,
			Rise = -1,
			Tones = RED,
			Shade = isShade,
			Z = 0.5,
		})
	end
	local soot = dapKit.Puffs(make, "Soot", 13, NumberRange.new(0.7, 1.1), NumberRange.new(40, 66), 16)
	soot.Color = ColorSequence.new(RED.Dark:Lerp(WHITE, 0.25), RED.Dark:Lerp(WHITE, 0.4))
	soot.Transparency = numbers({ 0, 0.35, 0.45, 0.6, 1, 1 })
end)

local function studBlock(size: Vector3): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.Plastic
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Studs, Enum.SurfaceType.Inlet
	return part
end

local function templates()
	if #brickTemplates > 0 then return end
	pieces.FloorParams = dapKit.FloorParams()
	brickTemplates =
		{ studBlock(Vector3.new(1, 0.4, 1)), studBlock(Vector3.new(2, 0.8, 1)), studBlock(Vector3.new(1.4, 1.2, 1.4)) }
	slabTemplates =
		{ studBlock(Vector3.new(1.4, 1, 2)), studBlock(Vector3.new(2.2, 1.2, 3)), studBlock(Vector3.new(3, 1.6, 4)) }
end

-- ============================== What dapFx calls ==============================

-- Everything of it built ahead, a few pieces a frame, from the answer to a lucky hand on.
function dapBlast.Warm(isMega: boolean)
	templates()
	dapRays.Warm(if isMega then MEGA_BURST else SUPER_BURST)
	isWarming = true
	dapKit.Warm(front)
	if not isMega then
		for _, pool in { superHeart, superBody, superGround } do
			dapKit.Warm(pool)
		end
		return
	end
	for _, pool in { megaHeart, megaBody, megaGround, arms[1], arms[2], sky, cap } do
		dapKit.Warm(pool)
	end
	slabs = slabs or brokenFloor.NewPool("DapFloor", Tune.SLABS_BUILT, dapKit.FloorParams())
end

-- Up, leaning away from the lens.
local function awayFrom(at: Vector3): Vector3
	local camera = Workspace.CurrentCamera
	local off = if camera then (at - camera.CFrame.Position) * FLAT else Vector3.zero
	return if off.Magnitude > 0.5 then UP + off.Unit * Tune.LEAN else UP
end

-- The way to the lens over the floor, a unit (nothing from right over it).
local function toLens(at: Vector3): Vector3
	local off = (Workspace.CurrentCamera.CFrame.Position - at) * FLAT
	return if off.Magnitude > 0.5 then off.Unit else Vector3.zero
end

-- How the two arms stand to this view: how far they lean off, and One's side of it.
local function gateFrom(at: Vector3, way: Vector3): (Vector3, Vector3)
	local off = (at - Workspace.CurrentCamera.CFrame.Position) * FLAT
	local far = off.Magnitude
	if far < 0.5 then return Vector3.zero, -way end
	local ahead = off / far
	local side = ahead:Cross(UP)
	return ahead * math.max(Tune.ACROSS - far, 0), side * (if side:Dot(way) > 0 then -1 else 1)
end

-- Far over or across the play it is the whole server's to see: the budget is asked at the camera's focus.
local function focus(): Vector3
	return Workspace.CurrentCamera.Focus.Position
end

local ONE_EACH = table.freeze({ Bloom = 1, Afterglow = 1 })

-- It goes off at `made.At`, the record this module's from here.
function dapBlast.Go(made: TBlast)
	templates()
	local blast = made :: TRolling
	blast.StartedAt, blast.Reach, blast.ThrownTo, blast.Climbed, blast.HasMet = clock, 0, -math.huge, 0, false
	blast.Laid = 0
	table.insert(rolling, blast)
	local isMega = blast.IsMega
	local at, floor = blast.At, blast.Floor
	blast.Lean, blast.Side = gateFrom(at, blast.Way)
	-- The hero layers first: they are the moment, and the budget thins what comes after.
	dapRays.Burst(at, if isMega then MEGA_BURST else SUPER_BURST, 1)
	dapKit.Throw(dapKit.Take(if isMega then megaHeart else superHeart, at), ONE_EACH, focus())
	local low = dapKit.Take(if isMega then megaGround else superGround, floor + UP * Tune.LIFT)
	low.Layers.Puffs.Color = dapKit.Dust(blast.Color)
	dapKit.Throw(low, { Wave = 1, Wash = 1, Puffs = if isMega then 10 else 7 }, floor)
	dapKit.Throw(
		dapKit.Take(if isMega then megaBody else superBody, at, awayFrom(at)),
		if isMega then Tune.MEGA else Tune.SUPER,
		at
	)
	blasts.Add(at, Tune.THROW_PAST, nil, Tune.THROW_LIFT)
end

-- ============================== Each frame ==============================

-- One frame of the front: points round the ring it crossed since the last one, each on the floor that is really there.
local function stepFront(blast: TRolling): boolean
	local elapsed = clock - blast.StartedAt
	local origin = blast.Floor
	local isOver = elapsed >= EmotesCore.BLAST_SECONDS
	local reach = math.min(elapsed, EmotesCore.BLAST_SECONDS) * EmotesCore.BLAST_SPEED
	if isOver or reach - blast.ThrownTo >= Tune.THROW_STEP then
		blast.ThrownTo = reach
		blasts.Add(blast.At, reach * Tune.THROW_REACH + Tune.THROW_PAST, nil, Tune.THROW_LIFT)
	end
	if isOver then return true end

	local last = blast.Reach
	blast.Reach = reach
	local most = math.max(math.round(Tune.POINTS.Max * math.min(fxBudget.Share() * 1.3, 1)), 6)
	local count = math.clamp(math.round(reach * 2 * math.pi / Tune.SPACING), math.min(Tune.POINTS.Min, most), most)
	local eye = Workspace.CurrentCamera.CFrame.Position
	local tones = if blast.IsMega then RED else GOLD
	local turn = random:NextNumber(0, 2 * math.pi)
	local fence = if blast.IsMega then 2 else 1
	local params = dapKit.FloorParams()
	-- On Low nothing of it stands before the lens at all.
	local clear = if fxBudget.Share() < 0.5 then Tune.LOW_CLEAR else Tune.CLEAR
	for i = 1, count do
		local angle = turn + (i + random:NextNumber(-0.4, 0.4)) / count * 2 * math.pi
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local at = origin + out * random:NextNumber(last, reach)
		local distance = (at - eye).Magnitude
		if distance > Tune.RANGE or distance < clear then continue end
		local found = sightCast(at + UP * Tune.LOOK_UP, -UP * Tune.SEARCH, params)
		if not found then continue end

		local spot = found.Position
		local copy = dapKit.Take(front, spot + UP * Tune.LIFT)
		local layers = copy.Layers
		-- A few in the two players' own colours: it is theirs.
		local own = if i % 16 == 5 then blast.One elseif i % 16 == 12 then blast.Two else nil
		if painted[copy] ~= (own or tones) then
			painted[copy] = own or tones
			layers.Fence.Color = if own
				then ramp({ WHITE, own, own:Lerp(Color3.new(), 0.35) })
				else ramp({ tones.Hot, tones.Pale, tones.Hue, tones.Deep, tones.Dusk })
			layers.Flash.Color = ColorSequence.new(tones.Pale)
		end
		if reach > Tune.FLASH_FROM then fxBudget.Emit(layers.Flash, 1, spot) end
		fxBudget.Emit(layers.Fence, fence + random:NextInteger(0, 1), spot)
		if random:NextNumber() < 0.25 then fxBudget.Emit(layers.Shade, 1, spot) end
		if random:NextNumber() < 0.35 then
			layers.Puffs.Color = dapKit.Dust(found.Instance.Color)
			fxBudget.Emit(layers.Puffs, 1, spot)
		end

		if random:NextNumber() > Tune.BRICK_CHANCE or distance < Tune.BRICK_CLEAR then continue end
		if distance < 2 * Tune.BRICK_CLEAR and out:Dot(eye - spot) > 0 then continue end
		if thrownPieces.Allowed(pieces, 1, distance) == 0 then continue end
		thrownPieces.Throw(
			pieces,
			brickTemplates[random:NextInteger(1, #brickTemplates)],
			found.Instance.Color,
			spot + UP * 0.6,
			out * random:NextNumber(Tune.BRICK_OUT.Min, Tune.BRICK_OUT.Max)
				+ UP * random:NextNumber(Tune.BRICK_LIFT.Min, Tune.BRICK_LIFT.Max),
			spot.Y
		)
	end

	return false
end

-- The next few slabs of the floor it breaks, each leaning off the hands. None on Low.
local function stepCrater(blast: TRolling)
	local pool = slabs
	if not pool or blast.Laid >= Tune.SLABS or fxBudget.Share() < 0.5 then return end
	local lens = toLens(blast.Floor)
	for _ = 1, Tune.SLABS_A_FRAME do
		local index = blast.Laid
		if index >= Tune.SLABS then return end
		blast.Laid += 1
		local inner, outer = Tune.CRATER[1], Tune.CRATER[2]
		local ring = if index < inner[2] then inner else outer
		local k = if ring == inner then index else index - inner[2]
		local angle = (k + random:NextNumber(-0.25, 0.25)) / ring[2] * 2 * math.pi
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		if out:Dot(lens) > Tune.CRATER_OPEN then continue end
		brokenFloor.Push(
			pool,
			slabTemplates[ring[3] + random:NextInteger(0, 1)],
			blast.Color,
			blast.Floor + out * (ring[1] + random:NextNumber(-0.7, 0.7)),
			blast.Floor + UP * ring[1] / 3,
			0,
			Tune.CRATER_SECONDS + random:NextNumber(0, 1)
		)
	end
end

-- Where arm `side` (1 One's, -1 Two's) is, `u` of the way up: out on its own side, up, and over to the other's.
local function armAt(blast: TRolling, side: number, u: number): Vector3
	local out = if u < 0.45
		then Tune.FROM + (Tune.WIDE - Tune.FROM) * math.sin(u / 0.45 * math.pi / 2)
		else Tune.WIDE * math.cos((u - 0.45) / 0.55 * math.pi / 2)
	local height = Tune.TOP * (1 - (1 - u) ^ 1.6) - 2 * (1 - u)
	return blast.At + blast.Lean * (Tune.BASE + (1 - Tune.BASE) * u ^ 1.4) + blast.Side * (side * out) + UP * height
end

local function clap(blast: TRolling)
	local at = blast.At + blast.Lean + UP * Tune.TOP
	local seen = focus()
	dapRays.Burst(at, MEGA_BURST, SKY_BURST)
	dapKit.Throw(dapKit.Take(sky, at), ONE_EACH, seen)
	dapKit.Throw(dapKit.Take(sky, at), { Rain = 24 }, seen)
	local turn = random:NextNumber(0, 2 * math.pi)
	for i = 1, Tune.CAP do
		local angle = turn + i / Tune.CAP * 2 * math.pi
		local out = Vector3.new(math.cos(angle), random:NextNumber(0.05, 0.4), math.sin(angle))
		dapKit.Throw(dapKit.Take(cap, at + out * 8, out), { Fire = 4, Shade = 2, Soot = 1 }, seen)
	end
	blast.Beat("Clap", at)
end

local function stepArms(blast: TRolling)
	if blast.HasMet then return end
	local u = math.min((clock - blast.StartedAt) / Tune.CLIMB, 1)
	local from = blast.Climbed
	blast.Climbed = u
	local seen = focus()
	-- Some 60 studs of way each.
	local steps = math.clamp(math.ceil((u - from) * 60 / Tune.ARM_STEP), 1, Tune.ARM_MOST)
	for index, side in { 1, -1 } do
		for k = 1, steps do
			local copy = dapKit.Take(arms[index], armAt(blast, side, from + (u - from) * k / steps))
			dapKit.Throw(
				copy,
				{ Fire = 2, Shade = if k % 2 == 0 then 1 else 0, Tip = if k == steps then 1 else 0 },
				seen
			)
		end
	end
	if u < 1 then return end
	blast.HasMet = true
	clap(blast)
end

local FRONT = { front }
local REST = { arms[1], arms[2], cap, sky, superBody, megaBody }
local function clear(pools: { dapKit.TPool })
	-- Another one's are not this one's to take.
	if #rolling > 0 then return end
	for _, pool in pools do
		dapKit.Clear(pool)
	end
end

-- Once a frame, `dt` the match's own.
function dapBlast.Step(dt: number)
	clock += dt
	thrownPieces.Step(pieces, TimeCore.TimeScale)
	if isWarming then
		local parts = pieces.Parts
		motorParts.Warm(parts, brickTemplates[parts.Count % #brickTemplates + 1], Tune.PIECES, 2)
		isWarming = parts.Count < Tune.PIECES
	end
	if slabs then
		brokenFloor.Warm(slabs, slabTemplates, Tune.SLABS_BUILT, 2)
		brokenFloor.Step(slabs, TimeCore.TimeScale)
	end
	fxLater.Step(later, clock)
	if dt <= 0 then return end
	for index = #rolling, 1, -1 do
		local blast = rolling[index]
		if blast.IsMega then
			stepCrater(blast)
			stepArms(blast)
		end
		if stepFront(blast) and (blast.HasMet or not blast.IsMega) then
			table.remove(rolling, index)
			fxLater.Add(later, clock + Tune.FRONT_OVER, function()
				clear(FRONT)
			end)
			fxLater.Add(later, clock + Tune.OVER, function()
				clear(REST)
			end)
		end
	end
end

return dapBlast
