-- The pool the crystal giant stands in: the crust that floats on it, knocked and lifted from under as he comes, broken off by him,
-- riding the waves he makes while he stands in it, drawn shut over him as he goes under, lifted and lit from under where he circles below
-- it, and frozen whole once he is dead. The lava itself is the map's (its lava is laid
-- with the eruption); what flies and burns is coreGiantFx's. Nothing of it is solid and nothing here is written while a pool lies still.
local Workspace = game:GetService("Workspace")
local creatureFx = require(script.Parent.creatureFx)
local giantLens = require(script.Parent.giantLens)
local springStep = require(script.Parent.Parent.Parent.GlobalClient.Utils.springStep)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)

local coreGiantPool = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	-- In a scene no plate is thrown by the lens nearer than this.
	LENS_CLEAR = 14,
	-- The crust's plates: cut on a grid of CELL studs out of these sizes (in cells, the big ones first), THICK deep, their tops this far
	-- over the lava. A share of them lies under it: the cracks its light is seen through, which close as it all freezes.
	CELL = 2,
	SIZES = table.freeze({ { 3, 2 }, { 2, 3 }, { 2, 2 }, { 2, 1 }, { 1, 2 }, { 1, 1 } }),
	THICK = 1.5,
	PROUD = NumberRange.new(0.12, 0.5),
	UNDER = 0.35,
	SUNK = 1.25,
	-- Plates are a hair smaller than their cells.
	GAP = 0.18,
	-- The dome they are lifted into: DOME studs at its middle for a lift of 1, nothing at the rim; each its own by OWN of it and turned
	-- out by TILT at most. Its spring (a knock is a push on it).
	DOME = 7,
	OWN = 0.3,
	TILT = 0.5,
	STIFFNESS = 17,
	DAMPING = 0.42,
	KNOCK = 9,
	-- A wave on the lava: its height at strength 1, how far apart its crests are, how fast it runs and how soon it dies.
	WAVE = 1.1,
	WAVE_LENGTH = 9,
	WAVE_SPEED = 24,
	WAVE_DIES = 1.5,
	WAVES = 4,
	-- What he stands through: this share of the pool's round.
	BODY = 0.74,
	THROWN = 16,
	-- A plate no greater than this (studs square) may lie as a chip at his fingertips.
	CHIP = 5,
	THROW_OUT = NumberRange.new(10, 30),
	THROW_UP = NumberRange.new(30, 62),
	-- They come back this long after he has gone, over this spread, each in BACK seconds: soon, his light circles under them.
	BACK_AFTER = 0,
	BACK_SPREAD = 0.24,
	BACK = 0.2,
	-- Frozen: plates rise to one height from the rim in, this spread, each in FREEZE seconds.
	FREEZE = 0.55,
	-- The last beat under it.
	BEAT = 1.1,
	-- Bobbing while he stands in it.
	BOB = 0.14,
	-- Under it, he circles this share of its radius out: his light lifts the crust WIDE of its radius round him by so much, which rises and
	-- sinks at these rates (a wake behind him). He holds still for the last REST of it.
	CIRCLE = 0.6,
	CIRCLE_WIDE = 0.34,
	CIRCLE_LIFT = 3.8,
	CIRCLE_UP = 34,
	CIRCLE_DOWN = 7,
	CIRCLE_REST = 0.26,
	-- Its cracks shut over him at this rate meanwhile, so that his light is read on dark.
	SHUTS = 14,
	-- How a lap quickens (1 is even), and how he sways as he stops: how far (radians), how fast, how soon still.
	CIRCLE_QUICK = 1.7,
	SWAY = 0.28,
	SWAY_RATE = 15,
	SWAY_DIES = 6,
})

export type TLook = { Colors: { Color3 }, Material: Enum.Material, Variant: string }
local LOOK: TLook = {
	Colors = { Color3.fromRGB(66, 56, 60), Color3.fromRGB(54, 46, 52), Color3.fromRGB(44, 38, 46) },
	Material = Enum.Material.Plastic,
	Variant = "Studs",
}

-- coreLava's, fresh.
local DARK = Color3.fromRGB(24, 17, 24)
local BED = Color3.fromRGB(236, 96, 14)
local LIT = Color3.fromRGB(255, 128, 34)
-- His own light under it, the living crystal's.
local HIS = Color3.fromRGB(150, 62, 255)
-- Its heart, right over him: pale, so that it is told from the violet of a warning lying round it.
local PALE = Color3.fromRGB(226, 200, 255)

type TPlate = {
	Color: Color3,
	Part: Part,
	-- Where it lies on the lava's top, how far out that is (0 the middle, 1 the rim), which way is out, its own height.
	Rest: Vector3,
	Far: number,
	Out: Vector3,
	Proud: number,
	Own: number,
	Phase: number,
	Loose: CFrame,
	Tip: Vector3,
	-- One of the cracks: it lies under until the pool freezes.
	IsLow: boolean,
	-- Thrown off by him until this clock (0: lying).
	BackAt: number,
	-- How much his light has it lifted (0 to 1), and the step of it last written as its colour.
	Lit: number,
	LitStage: number,
	-- Lying broken at his fingertips instead, while it is off the pool.
	Chip: CFrame?,
}
type TWave = { At: number, Strength: number }
export type TPool = {
	At: Vector3,
	Radius: number,
	Folder: Folder,
	Plates: { TPlate },
	Parts: { BasePart },
	Frames: { CFrame },
	-- The dome: how high now, how fast, and where it is held.
	Lift: number,
	Speed: number,
	Held: number,
	Waves: { TWave },
	NextWave: number,
	-- He stands in it; it froze at this clock over so many seconds.
	IsUp: boolean,
	FrozeAt: number?,
	FreezeSeconds: number,
	-- What lies under its frozen plates, how bright that was last written, and when it beats a last time.
	Bed: { Part },
	BedStage: number,
	BeatAt: number?,
	Swell: { From: number, Seconds: number, Color: Color3 }?,
	StillAt: number,
	Circle: TCircle?,
	-- How far its cracks are shut over him (0 to 1).
	Shut: number,
}
type TCircle = {
	-- Where he stops, and which way round he goes.
	Last: number,
	Turns: number,
	StartsAt: number,
	Seconds: number,
	OnSpot: (at: Vector3, share: number, isStill: boolean) -> (),
}

local pools: { [TPool]: boolean } = {}
local flying: thrownPieces.TPool? = nil
local clock = 0
local random = Random.new()

local function newPart(name: string, size: Vector3, look: TLook, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.Color = color
	part.Material = look.Material
	part.MaterialVariant = look.Variant
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- The pool's round cut into plates of the sizes above, whole cells only, so no two overlap: { x, z, w, d } in cells from its middle.
local function cut(radius: number): { { number } }
	local half = math.floor(radius / Tune.CELL)
	local taken: { [number]: boolean } = {}
	local function key(x: number, z: number): number
		return x * 1000 + z
	end
	local function isFree(x: number, z: number): boolean
		if taken[key(x, z)] then return false end
		local far = Vector2.new((math.abs(x + 0.5) + 0.5) * Tune.CELL, (math.abs(z + 0.5) + 0.5) * Tune.CELL).Magnitude
		return far <= radius + 0.4
	end
	local function fits(x: number, z: number, w: number, d: number): boolean
		for i = 0, w - 1 do
			for j = 0, d - 1 do
				if not isFree(x + i, z + j) then return false end
			end
		end
		return true
	end
	local cells = {}
	for x = -half, half - 1 do
		for z = -half, half - 1 do
			table.insert(cells, { x, z })
		end
	end
	random:Shuffle(cells)
	local list = {}
	for index, cell in cells do
		-- The big ones get the first of the room, and only some of the rest.
		local first = if index < #cells * 0.3 then 1 else random:NextInteger(3, 4)
		for size = first, #Tune.SIZES do
			local w, d = Tune.SIZES[size][1], Tune.SIZES[size][2]
			if not fits(cell[1], cell[2], w, d) then continue end
			for i = 0, w - 1 do
				for j = 0, d - 1 do
					taken[key(cell[1] + i, cell[2] + j)] = true
				end
			end
			table.insert(list, { cell[1], cell[2], w, d })
			break
		end
	end
	return list
end

-- A pool of `radius` whose lava's top is at `at`, its crust in `look` (nil: basalt).
function coreGiantPool.New(at: Vector3, radius: number, look: TLook?): TPool
	local dress = look or LOOK
	local folder = Instance.new("Folder")
	folder.Name = "CoreGiantPool"
	local plates: { TPlate } = {}
	for _, row in cut(radius) do
		local w, d = row[3] * Tune.CELL, row[4] * Tune.CELL
		local off = Vector3.new(row[1] * Tune.CELL + w / 2, 0, row[2] * Tune.CELL + d / 2)
		local far = off.Magnitude / radius
		local part = newPart(
			"Crust",
			Vector3.new(w - Tune.GAP, Tune.THICK, d - Tune.GAP),
			dress,
			dress.Colors[random:NextInteger(1, #dress.Colors)]
		)
		part.Parent = folder
		local isSmall = row[3] * row[4] <= 2
		local out = if off.Magnitude > 0.1 then off.Unit else Vector3.xAxis
		table.insert(plates, {
			Part = part,
			Color = part.Color,
			Rest = at + off,
			Far = math.min(far, 1),
			Out = out,
			Proud = random:NextNumber(Tune.PROUD.Min, Tune.PROUD.Max),
			Own = random:NextNumber(-1, 1),
			Phase = random:NextNumber(0, 2 * math.pi),
			Loose = CFrame.Angles(
				random:NextNumber(-0.05, 0.05),
				random:NextNumber(-0.05, 0.05),
				random:NextNumber(-0.05, 0.05)
			),
			Tip = UP:Cross(out),
			IsLow = random:NextNumber() < (if isSmall then Tune.UNDER * 1.5 else Tune.UNDER * 0.45),
			BackAt = 0,
			Lit = 0,
			LitStage = 0,
			Chip = nil,
		})
	end
	folder.Parent = Workspace
	local made: TPool = {
		At = at,
		Radius = radius,
		Folder = folder,
		Plates = plates,
		Parts = table.create(#plates),
		Frames = table.create(#plates),
		Lift = 0,
		Speed = 0,
		Held = 0,
		Waves = {},
		NextWave = 1,
		IsUp = false,
		FrozeAt = nil,
		FreezeSeconds = 1,
		Bed = {},
		BedStage = -1,
		BeatAt = nil,
		StillAt = clock + 0.1,
		Circle = nil,
		Shut = 0,
	}
	pools[made] = true
	return made
end

function coreGiantPool.Free(pool: TPool)
	pools[pool] = nil
	pool.Folder:Destroy()
end

local function stir(pool: TPool, seconds: number)
	pool.StillAt = math.max(pool.StillAt, clock + seconds)
end

-- A blow from under it, `hard` 0 to 1, which leaves its crust held `held` of the way up its dome.
function coreGiantPool.Knock(pool: TPool, hard: number, held: number)
	pool.Speed += Tune.KNOCK * hard
	pool.Held = held
	stir(pool, 2)
end

-- Its crust let down to `held` (the breath it draws before he breaks out).
function coreGiantPool.Settle(pool: TPool, held: number)
	pool.Held = held
	stir(pool, 2)
end

-- A wave out from its middle.
function coreGiantPool.Wave(pool: TPool, strength: number)
	pool.Waves[pool.NextWave] = { At = clock, Strength = strength }
	pool.NextWave = pool.NextWave % Tune.WAVES + 1
	stir(pool, 3)
end

local function pieces(): thrownPieces.TPool
	local made = flying or thrownPieces.NewPool("CoreGiantCrust", 48)
	made.Landed = thrownPieces.BrickLanded
	flying = made
	return made
end

-- What is over `at`, `reach` studs round it, broken through and thrown off it, `size` 1 the hardest; the rest set rocking.
function coreGiantPool.Break(pool: TPool, at: Vector3, reach: number, size: number)
	pool.IsUp = true
	coreGiantPool.Wave(pool, size)
	local most = thrownPieces.Allowed(pieces(), math.round(Tune.THROWN * size), creatureFx.DistanceTo(pool.At))
	local thrown = 0
	for _, plate in pool.Plates do
		local off = Vector3.new(plate.Rest.X - at.X, 0, plate.Rest.Z - at.Z)
		local far = off.Magnitude / reach
		if far > 1 or plate.BackAt > clock then continue end
		plate.BackAt = math.huge
		if plate.IsLow or thrown >= most then continue end
		thrown += 1
		local out = if off.Magnitude > 0.1 then off.Unit else plate.Out
		thrownPieces.Throw(
			pieces(),
			plate.Part,
			-- Its own colour: one that glows as it goes would fly as a bare lit slab.
			plate.Color,
			plate.Part.Position + UP,
			giantLens.Past(
				plate.Part.Position,
				out * random:NextNumber(Tune.THROW_OUT.Min, Tune.THROW_OUT.Max)
					+ UP
						* random:NextNumber(Tune.THROW_UP.Min, Tune.THROW_UP.Max)
						* (1.1 - 0.5 * far)
						* math.sqrt(size),
				Tune.LENS_CLEAR
			),
			pool.At.Y
		)
	end
end

-- The chips put away, the pool's own plates again: a warning is laid where they lie, or he has gone under.
function coreGiantPool.Unchip(pool: TPool)
	for _, plate in pool.Plates do
		if not plate.Chip then continue end
		plate.Chip = nil
		plate.Part.Color = plate.Color
	end
end

-- Rock given way at `spots` (his fingertips, `out` the way they point), in `color`: plates he broke off, that would lie unseen under the lava while he
-- stands in it. The small ones, half in the ground, two a finger at most.
function coreGiantPool.Chip(pool: TPool, spots: { Vector3 }, out: Vector3, color: Color3)
	coreGiantPool.Unchip(pool)
	local count = 0
	for _, plate in pool.Plates do
		if plate.BackAt ~= math.huge or plate.Part.Size.X * plate.Part.Size.Z > Tune.CHIP then continue end
		if count >= #spots * 2 then break end
		local spot = spots[count % #spots + 1]
		local side = if count < #spots then 1 else -1
		local across = out:Cross(UP) * side
		count += 1
		local at = spot + out * random:NextNumber(0.1, 0.8) + across * random:NextNumber(0.8, 1.4)
		-- Pushed up on the side the finger went in.
		plate.Chip = CFrame.lookAlong(at - UP * random:NextNumber(0.35, 0.6), out)
			* CFrame.Angles(
				random:NextNumber(0.2, 0.42),
				random:NextNumber(-0.7, 0.7),
				random:NextNumber(0.1, 0.3) * side
			)
		plate.Part.Color = color
	end
end

-- He stands in it: nothing holds its crust up any more.
function coreGiantPool.Let(pool: TPool)
	pool.Circle = nil
	pool.Held = 0
	pool.Lift *= 0.4
end

-- A client that finds him standing in it.
function coreGiantPool.Stand(pool: TPool)
	pool.IsUp = true
	for _, plate in pool.Plates do
		if plate.Far < Tune.BODY then plate.BackAt = math.huge end
	end
	stir(pool, 1)
end

-- He is under: it closes over him, plate by plate, from the rim in.
function coreGiantPool.Close(pool: TPool)
	coreGiantPool.Unchip(pool)
	pool.IsUp = false
	coreGiantPool.Wave(pool, 1)
	for _, plate in pool.Plates do
		if plate.BackAt == math.huge then
			plate.BackAt = clock
				+ Tune.BACK_AFTER
				+ Tune.BACK_SPREAD * (1 - plate.Far) * (0.7 + 0.3 * math.abs(plate.Own))
		end
	end
	stir(pool, Tune.BACK_AFTER + Tune.BACK_SPREAD + Tune.BACK + 0.5)
end

-- He is under it: his light goes round for `seconds`, `turns` times (less than 0 the other way), quicker and quicker, and stops on the side he will
-- face as he comes up (`facing`). `onSpot` is told where it is.
function coreGiantPool.Circle(
	pool: TPool,
	facing: Vector3,
	seconds: number,
	turns: number,
	onSpot: (at: Vector3, share: number, isStill: boolean) -> ()
)
	pool.Circle = {
		Last = math.atan2(facing.X, facing.Z),
		Turns = turns,
		StartsAt = clock,
		Seconds = math.max(seconds, 0.1),
		OnSpot = onSpot,
	}
	stir(pool, seconds + 1)
end

-- Where he is under it now.
local function spotOf(pool: TPool, circle: TCircle): Vector3
	local going = circle.Seconds * (1 - Tune.CIRCLE_REST)
	local age = clock - circle.StartsAt
	local u = math.min(age / going, 1)
	local turn = circle.Last - 2 * math.pi * circle.Turns * (1 - u ^ Tune.CIRCLE_QUICK)
	if u >= 1 then
		-- All that weight does not stop at once: it goes on past and comes back.
		local since = age - going
		turn += math.sign(circle.Turns) * Tune.SWAY * math.exp(-Tune.SWAY_DIES * since) * math.sin(
			Tune.SWAY_RATE * since
		)
	end
	-- Out from the middle, where he went down.
	local out = pool.Radius * Tune.CIRCLE * (1 - (1 - math.min(age / (0.25 * going), 1)) ^ 2)
	local at = pool.At + Vector3.new(math.sin(turn), 0, math.cos(turn)) * out
	circle.OnSpot(at, u, u >= 1)
	return at
end

-- It freezes over, whole, in `seconds`: he is dead under it.
function coreGiantPool.Freeze(pool: TPool, seconds: number)
	coreGiantPool.Unchip(pool)
	pool.IsUp = false
	pool.FrozeAt = clock
	pool.FreezeSeconds = seconds
	pool.BeatAt = nil
	-- What is seen between its plates: the lava still, then dark with them.
	if #pool.Bed == 0 then
		local rows = math.ceil(pool.Radius / Tune.CELL)
		for row = -rows, rows - 1 do
			local z = (row + 0.5) * Tune.CELL
			local half = math.sqrt(math.max(pool.Radius * pool.Radius - z * z, 0)) + 0.6
			local part = newPart("Bed", Vector3.new(half * 2, 1, Tune.CELL), LOOK, BED)
			part.Material = Enum.Material.Neon
			part.CFrame = CFrame.new(pool.At + Vector3.new(0, 0.12 - 0.5 - 2, z))
			part.Parent = pool.Folder
			table.insert(pool.Bed, part)
		end
	end
	pool.BedStage = -1
	pool.Held = 0
	stir(pool, seconds + Tune.FREEZE + 0.5)
end

-- Frozen over, it glows once more from under, and goes out.
-- One slow swell of `color` up through its cracks, over `seconds`: the last of him, far under it.
function coreGiantPool.Swell(pool: TPool, seconds: number, color: Color3)
	pool.Swell = { From = clock, Seconds = seconds, Color = color }
	stir(pool, seconds + 0.2)
end

function coreGiantPool.Beat(pool: TPool)
	pool.BeatAt = clock
	stir(pool, Tune.BEAT + 0.2)
end

local function stepBed(pool: TPool, frozeAt: number)
	-- Not before its plates have met over it: until then the lava itself is what is seen between them.
	local since = clock - frozeAt - pool.FreezeSeconds
	if since < 0 then return end
	local beatAt = pool.BeatAt
	-- The last of the lava between them, dull already: brighter, it is a plate laid over it.
	local glow = 0.2 * (1 - math.min(since / Tune.FREEZE, 1))
	local through = 0
	if beatAt then
		local v = math.clamp((clock - beatAt) / Tune.BEAT, 0, 1)
		glow = math.min(v / 0.12, 1) * (1 - v) ^ 1.5
		through = glow
	end
	local swell = pool.Swell
	local bed, lit, onPlates = BED, LIT, 0.85
	if swell then
		local v = math.clamp((clock - swell.From) / swell.Seconds, 0, 1)
		glow = math.sin(math.pi * v ^ 0.8) ^ 1.6
		through = glow
		-- Through the cracks, and little on what lies between them.
		bed, lit, onPlates = swell.Color, swell.Color, 0.4
	end
	local stage = math.round(glow * 16)
	if stage == pool.BedStage then return end
	local isFirst = pool.BedStage < 0
	pool.BedStage = stage
	for _, part in pool.Bed do
		part.Color = DARK:Lerp(bed, stage / 16)
		if isFirst then
			part.CFrame += UP * 2
		end
	end
	if not beatAt and not swell then return end
	-- It shines up through them, most over where he lies.
	for _, plate in pool.Plates do
		plate.Part.Color = plate.Color:Lerp(lit, onPlates * through * math.max(1 - plate.Far * 1.15, 0))
	end
end

local function eased(u: number): number
	return u * u * (3 - 2 * u)
end

local function stepPool(pool: TPool, dt: number)
	if clock > pool.StillAt and not pool.IsUp then return end
	pool.Lift, pool.Speed = springStep(pool.Lift, pool.Speed, pool.Held, Tune.STIFFNESS, Tune.DAMPING, dt)
	local frozeAt = pool.FrozeAt
	if frozeAt then stepBed(pool, frozeAt) end
	local lift = pool.Lift
	local circle = pool.Circle
	local spot = if circle then spotOf(pool, circle) else nil
	local wide = pool.Radius * Tune.CIRCLE_WIDE
	pool.Shut += ((if circle then 1 else 0) - pool.Shut) * (1 - math.exp(-Tune.SHUTS * dt))
	local rises, sinks = 1 - math.exp(-Tune.CIRCLE_UP * dt), math.exp(-Tune.CIRCLE_DOWN * dt)
	local parts, frames = pool.Parts, pool.Frames
	table.clear(parts)
	table.clear(frames)

	for index, plate in pool.Plates do
		local far = plate.Far
		local high = plate.Proud
		local frozen = 0
		if frozeAt then
			local since = clock - frozeAt - (1 - far) * pool.FreezeSeconds * (0.8 + 0.2 * math.abs(plate.Own))
			frozen = eased(math.clamp(since / Tune.FREEZE, 0, 1))
		end
		if plate.IsLow then high = -Tune.SUNK + (Tune.SUNK + 0.1) * pool.Shut end
		if spot or plate.Lit > 0 then
			local wants = 0
			if spot then
				local near = Vector2.new(plate.Rest.X - spot.X, plate.Rest.Z - spot.Z).Magnitude / wide
				wants = math.exp(-near * near)
			end
			plate.Lit = math.max(plate.Lit * sinks, plate.Lit + (wants - plate.Lit) * rises)
			if plate.Lit < 0.02 then plate.Lit = 0 end
			high += Tune.CIRCLE_LIFT * plate.Lit * (1 + 0.35 * plate.Own)
			local stage = math.round(plate.Lit * 6)
			if stage ~= plate.LitStage then
				-- It burns through where he is; the rest is crust.
				if (stage > 1) ~= (plate.LitStage > 1) then
					plate.Part.Material = if stage > 1 then Enum.Material.Neon else LOOK.Material
				end
				plate.LitStage = stage
				plate.Part.Color = if stage >= 5
					then HIS:Lerp(PALE, 0.42 + 0.2 * plate.Own)
					elseif stage > 1 then DARK:Lerp(HIS, math.clamp(stage / 6 + 0.2 * plate.Own, 0.15, 1))
					else plate.Color
			end
		end
		if pool.IsUp then
			high += Tune.BOB * math.sin(clock * 2.1 + plate.Phase)
		end

		local slope = 0
		local across = far * pool.Radius
		for _, wave in pool.Waves do
			local since = clock - wave.At
			if across > since * Tune.WAVE_SPEED or since > 4 then continue end
			local phase = (across - since * Tune.WAVE_SPEED) / Tune.WAVE_LENGTH * 2 * math.pi
			local size = Tune.WAVE * wave.Strength * math.exp(-Tune.WAVE_DIES * since)
			high -= size * math.sin(phase)
			slope += size * math.cos(phase) * 0.35
		end
		-- Coming back up out of the lava where he stood.
		if plate.BackAt > clock then
			high = -4
			slope = 0
		elseif plate.BackAt > 0 and frozen == 0 then
			local u = eased(math.min((clock - plate.BackAt) / Tune.BACK, 1))
			high = high * u - 1.9 * (1 - u)
		end

		local share = math.cos(far * math.pi / 2) ^ 1.3
		local domed = lift * share
		high += Tune.DOME * domed * (1 + Tune.OWN * plate.Own)
		-- Its plates tremble while they are held up.
		if lift > 0.03 then
			high += 0.09 * math.sin(clock * 47 + plate.Phase) * math.min(share * 3, 1)
		end
		high += (0.32 + 0.12 * plate.Own - high) * frozen

		local tilt = (Tune.TILT * math.clamp(lift, -0.2, 1) * math.sin(far * math.pi) - slope) * (1 - frozen)
		local chip = plate.Chip
		if chip and plate.BackAt < math.huge then
			plate.Chip, chip = nil, nil
			plate.Part.Color = plate.Color
		end
		parts[index] = plate.Part
		if chip then
			frames[index] = chip
			continue
		end
		frames[index] = CFrame.new(plate.Rest + UP * (high - Tune.THICK / 2))
			* CFrame.fromAxisAngle(plate.Tip, tilt)
			* (if frozen < 1 then plate.Loose else CFrame.identity)
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Once a frame, `dt` of the enemies' time.
function coreGiantPool.Step(dt: number)
	clock += dt
	if dt > 0 then
		for pool in pools do
			stepPool(pool, dt)
		end
	end
	if flying then thrownPieces.Step(flying, creatureFx.Pace()) end
end

return coreGiantPool
