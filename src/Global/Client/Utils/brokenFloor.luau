-- The floor broken up by a blow: stud chunks of it pushed up out of the ground, standing a while, then sinking
-- slowly back. Each stands nearly upright, its studded face turned to a point a third of its ring's radius over the
-- blow's middle (so it leans back off it), with a few smaller ones stuck on it. A crater is rings of them opening
-- outward with the blow's shock, the inner ring the biggest; a single slab is a crack's edge or a wave lifting the
-- floor as it passes. Pooled GlobalClient/Utils/motorParts, never simulated: Step writes each joint. An owner makes
-- its own pool, which is its cap, and steps it once a frame on its own clock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local floorGaps = require(script.Parent.floorGaps)
local motorParts = require(script.Parent.motorParts)
local nearView = require(script.Parent.nearView)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local brokenFloor = {}

local Tune = table.freeze({
	-- Up out of the floor this fast, past where it rests and back (a back-out ease, this much overshoot).
	RISE = 0.25,
	OVERSHOOT = 1.7,
	-- Back down into it this slowly, eased both ways. At rest its middle stands this share of its height over the
	-- floor, less BURY and LEAN_SINK of its depth (leaning back lifts its front foot by about that): most of it shows,
	-- its foot in the ground.
	SINK = 1.4,
	SHOW = 0.3,
	BURY = 0.3,
	LEAN_SINK = 0.2,
	-- A crater's rings open outward at this many studs a second, about as fast as its shock ring grows.
	RIPPLE = 70,
	-- Its rings: one every this many studs of its radius, at most RINGS_MAX, each this much smaller than the last.
	RING_EVERY = 7,
	RINGS_MAX = 3,
	RING_SHRINK = 0.15,
	-- How big its slabs are for its radius, and how many a ring for its radius. At a size of 1 each is WIDTH across,
	-- DEPTH deep and HEIGHT tall, each drawn on its own: many come out as deep as they are wide, which is what makes
	-- a ring read as thick rock and not a fence of plates.
	SIZE_RADIUS = 14,
	SIZE_MIN = 0.4,
	SIZE_MAX = 1.1,
	WIDTH = NumberRange.new(4, 8),
	DEPTH = NumberRange.new(3, 6),
	HEIGHT = NumberRange.new(3, 6),
	ROCKS_BASE = 6,
	ROCKS_PER_STUD = 0.85,
	-- Each slab's spot is jittered this many studs (times its size). Up to SUB_ROCKS smaller ones (SUB_* sized) are
	-- stuck on it, each off its middle by -1, 0 or 1 plus SUB_SHIFT studs (times its size) along each world axis,
	-- turned with it and rising and sinking with it: a clump, not a slab.
	IRREGULAR = 1,
	SUB_ROCKS = 3,
	SUB_WIDTH = NumberRange.new(3, 5),
	SUB_DEPTH = NumberRange.new(2, 4),
	SUB_HEIGHT = NumberRange.new(2, 3),
	SUB_SHIFT = 0.2,
	-- Turned this much off its face (degrees), and standing up to HOLD_JITTER seconds longer than asked.
	TURN_JITTER = 8,
	HOLD_JITTER = 0.8,
	-- Each slab's floor is looked for from this far over its spot to this far under it.
	FLOOR_LOOK_UP = 4,
	FLOOR_SEARCH = 14,
	STEP_MAX = 1 / 20,
	-- With no copy of the slab wanted to spare, one off it by up to this share of its size stands in for it (pick).
	STAND_IN = 0.45,
	-- With the pool full and nothing near enough to spare, a crater has this many rebuilt for it; the rest of what it
	-- lacks is not drawn.
	REBUILT_MOST = 4,
	-- What is built ahead: this share of it the smaller pieces of a clump, and the size it is drawn for leaning this
	-- much to the small ones (most craters are a step's or a spine's, few a stomp's).
	WARM_SUBS = 0.55,
	WARM_SMALL = 2.2,
	-- How far a slab's face is off its middle, as a share of its length, for how near the eye it stands (nearView).
	FACE = 0.3,
})

type TSlab = {
	Mover: motorParts.TMover,
	-- Where it rests, and the way down out of sight from there (the floor's normal times its depth).
	Rest: CFrame,
	Down: Vector3,
	StartsAt: number,
	SinksAt: number,
	IsSettled: boolean,
	-- Where it rests, how near the eye it starts to fade there, how far its face is off its middle, and how see-through
	-- it was last written (nearView).
	Spot: Vector3,
	Reach: number,
	Face: number,
	Faded: number,
}

export type TPool = {
	Parts: motorParts.TPool,
	Slabs: { TSlab },
	Limit: number,
	LastStep: number,
	-- The pool's own clock: real seconds, run at the scale each Step is given.
	Clock: number,
	-- What its slabs stand on (sightCast's params): nil, the arena.
	Params: RaycastParams?,
	-- A flat floor at this height instead, looked for nowhere (a pool in another world: TPlace).
	FlatFloor: number?,
}

-- Another world a pool's pieces are drawn in (a ViewportFrame's WorldModel) and the height of its flat floor, which
-- nothing has to look for there.
export type TPlace = { Parent: Instance, Floor: number }

export type TCraterShape = { OpenAt: Vector3?, OpenRadius: number?, Size: number? }

-- Every pool made, for Standing.
local pools: { TPool } = {}
local random = Random.new()
local isWhole = false
-- Each template's size, read once: a property read is an engine call, and a crater asks for every slab.
local sizes: { [BasePart]: Vector3 } = {}
-- What each pooled slab was last dressed as: a property read back is an engine call, and most floors are one material.
type TDress = { Material: Enum.Material, Variant: string }
local dressed: { [BasePart]: TDress } = setmetatable({}, { __mode = "k" }) :: any
-- A clump's stuck-on pieces while it is laid out, reused.
local clumpTemplates: { BasePart } = {}
local clumpShifts: { Vector3 } = {}

-- A pool of at most `limit` slabs, their parts under a Folder `name` in Workspace, standing on what `params` finds
-- (sightCast's: nil for the arena); or in `place`, standing on its flat floor, and not among what a scene's camera
-- sees past (Standing).
function brokenFloor.NewPool(name: string, limit: number, params: RaycastParams?, place: TPlace?): TPool
	local pool = {
		Parts = motorParts.NewPool(name, limit, if place then place.Parent else nil),
		Slabs = {},
		Limit = limit,
		LastStep = os.clock(),
		Clock = 0,
		Params = params,
		FlatFloor = if place then place.Floor else nil,
	}
	if not place then table.insert(pools, pool) end
	return pool
end

-- A slab back to its pool, solid for whoever takes it next.
local function release(pool: TPool, slab: TSlab)
	if slab.Faded > 0 then nearView.Write(slab.Mover.Part, 0) end
	motorParts.Release(pool.Parts, slab.Mover)
end

-- Every slab in every pool of the arena back under the floor at once (a run starting over: TimeController).
function brokenFloor.ClearAll()
	for _, pool in pools do
		for _, slab in pool.Slabs do
			release(pool, slab)
		end
		table.clear(pool.Slabs)
	end
end

-- Every slab out of the floor, in every pool, written into `parts`, `spots` (where each rests) and `reaches` (half
-- its longest side); returns how many. Nothing can query a slab, so what has to see past them (a scene's camera) asks
-- here, and fades them itself: each is handed over solid, or Step would make one solid again after it was faded.
function brokenFloor.Standing(parts: { BasePart }, spots: { Vector3 }, reaches: { number }): number
	local count = 0
	for _, pool in pools do
		local now = pool.Clock
		for _, slab in pool.Slabs do
			if now < slab.StartsAt then continue end
			local mover = slab.Mover
			local size = mover.Size
			if slab.Faded > 0 then
				slab.Faded = 0
				nearView.Write(mover.Part, 0)
			end
			count += 1
			parts[count] = mover.Part
			spots[count] = slab.Rest.Position
			reaches[count] = math.max(size.X, size.Y, size.Z) * 0.5
		end
	end

	return count
end

-- The floor under `at` in `pool`'s world: where, its normal and the part it is, or nil.
local function floorAt(pool: TPool, at: Vector3): (Vector3?, Vector3, BasePart?)
	local flat = pool.FlatFloor
	if flat then return Vector3.new(at.X, flat, at.Z), Vector3.yAxis, nil end
	-- Nothing is pushed up out of an open hole.
	if floorGaps.IsOver(at) then return nil, Vector3.yAxis, nil end
	local params = pool.Params
	local result = sightCast(
		at + Vector3.yAxis * Tune.FLOOR_LOOK_UP,
		-Vector3.yAxis * (Tune.FLOOR_LOOK_UP + Tune.FLOOR_SEARCH),
		params
	)
	if not result then return nil, Vector3.yAxis, nil end
	return result.Position, result.Normal, result.Instance :: BasePart
end

-- `part` in the material of the floor it breaks out of: a map whose floor has a material of its own (the Fossil Dig's
-- studs are a MaterialVariant) shows a slab in plain plastic as another stone. On any other floor, its template's own.
local function dress(part: BasePart, template: BasePart, floor: BasePart?)
	local variant = if floor and not floor:IsA("Terrain") then floor.MaterialVariant else ""
	local material = if floor and variant ~= "" then floor.Material else template.Material
	local worn = dressed[part]
	if worn and worn.Material == material and worn.Variant == variant then return end
	if not worn and variant == "" then return end
	dressed[part] = { Material = material, Variant = variant }
	part.Material = material
	part.MaterialVariant = variant
	-- The variant draws studs of its own: the old ones on top of them would be drawn twice.
	part.TopSurface = if variant ~= "" then Enum.SurfaceType.Smooth else template.TopSurface
	part.BottomSurface = if variant ~= "" then Enum.SurfaceType.Smooth else template.BottomSurface
end

local function sizeOf(template: BasePart): Vector3
	local size = sizes[template]
	if size then return size end
	size = template.Size
	sizes[template] = size
	return size
end

-- Where a piece of `size` rests on `pool`'s floor under `at`, its studded top (+Y) turned to `facing` and its Z
-- standing up, the floor's normal and its part; nil over no floor.
local function restOn(pool: TPool, at: Vector3, facing: Vector3, size: Vector3): (CFrame?, Vector3, BasePart?)
	local floor, normal, part = floorAt(pool, at)
	if not floor or (facing - floor).Magnitude < 1e-3 then return nil, normal, nil end
	local jitter = math.rad(Tune.TURN_JITTER)
	local turned = CFrame.lookAt(floor, facing)
		* CFrame.Angles(-math.pi / 2, 0, 0)
		* CFrame.Angles(
			random:NextNumber(-jitter, jitter),
			random:NextNumber(-jitter, jitter),
			random:NextNumber(-jitter, jitter)
		)

	return turned + normal * (size.Z * Tune.SHOW - size.Y * Tune.LEAN_SINK - Tune.BURY), normal, part
end

-- How far a piece of `size` sinks from its rest to be out of sight.
local function depthOf(size: Vector3): number
	return math.max(size.X, size.Y, size.Z) * (0.6 + Tune.SHOW) + Tune.BURY
end

-- A copy of `template` (in `color`) standing at `rest` from `startsAt` to `sinksAt` on the pool's clock, sinking
-- along `down`, in the material of `floor`; false with no copy of it to spare.
local function stand(
	pool: TPool,
	template: BasePart,
	color: Color3,
	rest: CFrame,
	down: Vector3,
	startsAt: number,
	sinksAt: number,
	floor: BasePart?
): boolean
	local mover = motorParts.Take(pool.Parts, template)
	if not mover then return false end
	mover.Part.Color = color
	dress(mover.Part, template, floor)

	local slabs = pool.Slabs
	if #slabs == 0 then pool.LastStep = os.clock() end
	local extent = mover.Size.Magnitude
	slabs[#slabs + 1] = {
		Mover = mover,
		Rest = rest,
		Down = down,
		StartsAt = startsAt,
		SinksAt = sinksAt,
		IsSettled = false,
		Spot = rest.Position,
		Reach = nearView.Reach(extent),
		Face = extent * Tune.FACE,
		Faded = 0,
	}
	return true
end

-- Whether taking a copy of `template` has another destroyed for it.
local function isRebuilt(pool: TPool, template: BasePart): boolean
	local parts = pool.Parts
	if parts.Count < parts.Limit then return false end
	local parked = parts.Free[template]
	return not parked or not parked[1]
end

-- `template`, or with the pool full and none of it to spare, the nearest to its size there is of `pool`'s (pick's rule).
local function spareOf(pool: TPool, template: BasePart): BasePart
	if not isRebuilt(pool, template) then return template end
	local want = sizeOf(template)
	local spare, spareOff = template, want.Magnitude * Tune.STAND_IN
	for other, parked in pool.Parts.Free do
		if not parked[1] then continue end
		local off = (sizeOf(other) - want).Magnitude
		if off < spareOff then
			spare, spareOff = other, off
		end
	end
	return spare
end

-- Pushes a copy of `template` (in `color`) up out of the floor under `at` after `delay` seconds, its studded top (+Y)
-- turned to `facing` and its Z standing up, standing `hold` seconds. Nothing over no floor or with the pool out.
function brokenFloor.Push(
	pool: TPool,
	template: BasePart,
	color: Color3,
	at: Vector3,
	facing: Vector3,
	delay: number,
	hold: number
)
	local chosen = spareOf(pool, template)
	local size = sizeOf(chosen)
	local rest, normal, floor = restOn(pool, at, facing, size)
	if not rest then return end

	local startsAt = pool.Clock + delay
	stand(pool, chosen, color, rest, normal * depthOf(size), startsAt, startsAt + Tune.RISE + hold, floor)
end

-- The one of `templates` nearest `want` in size (X across, Y deep, Z tall): of `pool`'s to spare, when one of those is
-- near enough. Every template has the same few copies or none, and a crater asks for a few of them: building what it
-- lacked, and destroying others to make room once the pool was full, was up to 52 of each in the frame of a boss's blow
-- (5.8 ms on a PC, 85 to 100 on a phone; 0.2 for one that is all there).
local function pick(pool: TPool, templates: { BasePart }, want: Vector3): BasePart
	local free = pool.Parts.Free
	local best, bestOff = templates[1], math.huge
	local spare: BasePart?, spareOff = nil, math.huge
	for _, template in templates do
		local off = (sizeOf(template) - want).Magnitude
		if off < bestOff then
			best, bestOff = template, off
		end
		if off >= spareOff then continue end
		local parked = free[template]
		if parked and parked[1] then
			spare, spareOff = template, off
		end
	end
	if spare and spareOff <= bestOff + want.Magnitude * Tune.STAND_IN then return spare end
	return best
end

-- A size drawn from `width`, `depth` and `height` (each on its own), times `scale`.
local function drawSize(width: NumberRange, depth: NumberRange, height: NumberRange, scale: number): Vector3
	return Vector3.new(
		random:NextNumber(width.Min, width.Max),
		random:NextNumber(depth.Min, depth.Max),
		random:NextNumber(height.Min, height.Max)
	) * scale
end

-- The one of `templates` a crater of some size asks for next, small ones the most.
local function likely(templates: { BasePart }): BasePart
	local scale = Tune.SIZE_MIN + (Tune.SIZE_MAX - Tune.SIZE_MIN) * random:NextNumber() ^ Tune.WARM_SMALL
	local want = if random:NextNumber() < Tune.WARM_SUBS
		then drawSize(Tune.SUB_WIDTH, Tune.SUB_DEPTH, Tune.SUB_HEIGHT, scale)
		else drawSize(Tune.WIDTH, Tune.DEPTH, Tune.HEIGHT, scale)
	local best, bestOff = templates[1], math.huge
	for _, template in templates do
		local off = (sizeOf(template) - want).Magnitude
		if off < bestOff then
			best, bestOff = template, off
		end
	end
	return best
end

-- Parked slabs built ahead of a fight, `most` a call, of `templates` as craters ask for them, until `pool` holds
-- `target` in all: true once it does. A crater's sixty built as it opens are a long frame in the middle of its blow
-- (motorParts.Warm).
function brokenFloor.Warm(pool: TPool, templates: { BasePart }, target: number, most: number): boolean
	if #templates == 0 then return false end
	for _ = 1, most do
		if motorParts.Warm(pool.Parts, likely(templates), target, 1) then return true end
	end
	return false
end

-- While `isOn` no blow leaves a crater (a story scene's lens on the floor, behind where its slabs would stand).
function brokenFloor.KeepWhole(isOn: boolean)
	isWhole = isOn
end

-- A crater of rings of `templates` (narrowest first) round `center`, out to `radius`, in `color`, each ring rising as
-- the blow's shock passes it and standing about `hold` seconds. `shape` changes it: with `OpenAt`, no slab stands
-- within `OpenRadius` of that point (a crater left open on one side, where the blow went on: a point past the rim on
-- that side, a radius a little over its distance from the middle); `Size` is how big its slabs are (else by its
-- radius: a small crater of big rock).
function brokenFloor.Crater(
	pool: TPool,
	templates: { BasePart },
	center: Vector3,
	color: Color3,
	radius: number,
	hold: number,
	shape: TCraterShape?
)
	if #templates == 0 or isWhole then return end
	local rings = math.clamp(math.round(radius / Tune.RING_EVERY), 1, Tune.RINGS_MAX)
	local size = if shape and shape.Size
		then shape.Size
		else math.clamp(radius / Tune.SIZE_RADIUS, Tune.SIZE_MIN, Tune.SIZE_MAX)
	local openAt = if shape then shape.OpenAt else nil
	local openRadius = if shape then shape.OpenRadius else nil
	local rebuilt = 0

	for ring = 1, rings do
		local ringRadius = radius * ring / rings
		local ringSize = size * (1 - Tune.RING_SHRINK * (ring - 1))
		local count = math.round(Tune.ROCKS_BASE + Tune.ROCKS_PER_STUD * ringRadius)
		local step = 2 * math.pi / count
		local offset = random:NextNumber(0, step)
		local facing = center + Vector3.yAxis * (ringRadius / 3)
		local delay = ringRadius / Tune.RIPPLE
		local irregular = Tune.IRREGULAR * ringSize
		for i = 1, count do
			if #pool.Slabs >= pool.Limit then return end
			local turn = offset + i * step
			local spot = center + Vector3.new(math.cos(turn), 0, math.sin(turn)) * ringRadius
			if openAt and openRadius and (spot - openAt).Magnitude < openRadius then continue end
			local at = spot
				+ Vector3.new(random:NextNumber(-irregular, irregular), 0, random:NextNumber(-irregular, irregular))
			local template = pick(pool, templates, drawSize(Tune.WIDTH, Tune.DEPTH, Tune.HEIGHT, ringSize))
			local templateSize = sizeOf(template)
			local rest, normal, floor = restOn(pool, at, facing, templateSize)
			if not rest then continue end
			local depth = depthOf(templateSize)

			-- The clump sinks as one, so it sinks as deep as its highest piece needs.
			local pieces = random:NextInteger(0, Tune.SUB_ROCKS)
			for k = 1, pieces do
				local piece = pick(pool, templates, drawSize(Tune.SUB_WIDTH, Tune.SUB_DEPTH, Tune.SUB_HEIGHT, ringSize))
				local shift = Vector3.new(
					random:NextInteger(-1, 1) + Tune.SUB_SHIFT,
					random:NextInteger(-1, 1) + Tune.SUB_SHIFT,
					random:NextInteger(-1, 1) + Tune.SUB_SHIFT
				) * ringSize
				clumpTemplates[k] = piece
				clumpShifts[k] = shift
				depth = math.max(depth, depthOf(sizeOf(piece)) + math.max(0, shift:Dot(normal)))
			end

			local down = normal * depth
			local startsAt = pool.Clock + delay
			local sinksAt = startsAt + Tune.RISE + hold + random:NextNumber(0, Tune.HOLD_JITTER)
			if isRebuilt(pool, template) then
				if rebuilt >= Tune.REBUILT_MOST then continue end
				rebuilt += 1
			end
			-- A part pool caps its parts, not each template's: one template can be out while others are free.
			if not stand(pool, template, color, rest, down, startsAt, sinksAt, floor) then continue end
			for k = 1, pieces do
				if isRebuilt(pool, clumpTemplates[k]) then
					if rebuilt >= Tune.REBUILT_MOST then continue end
					rebuilt += 1
				end
				stand(pool, clumpTemplates[k], color, rest + clumpShifts[k], down, startsAt, sinksAt, floor)
			end
		end
	end
end

-- Every slab of `pool` resting within `reach` studs of `center` (across the floor) sinks `delay` seconds from now, if
-- it was to stand longer: what a long crater stood for is gone.
function brokenFloor.SinkNear(pool: TPool, center: Vector3, reach: number, delay: number)
	local sinksAt = pool.Clock + delay
	for _, slab in pool.Slabs do
		local off = slab.Rest.Position - center
		if off.X * off.X + off.Z * off.Z > reach * reach then continue end
		if slab.SinksAt > sinksAt then slab.SinksAt = sinksAt end
	end
end

local function overshoot(u: number): number
	local t = u - 1
	return 1 + (Tune.OVERSHOOT + 1) * t * t * t + Tune.OVERSHOOT * t * t
end

-- `timeScale` runs the slabs slower (a match's clock: 0 holds them where they are); nil is real time.
function brokenFloor.Step(pool: TPool, timeScale: number?)
	-- An empty pool's clock stands: Push starts it.
	local slabs = pool.Slabs
	if #slabs == 0 then return end
	local realNow = os.clock()
	local dt = math.min(realNow - pool.LastStep, Tune.STEP_MAX) * (timeScale or 1)
	pool.LastStep = realNow
	pool.Clock += dt
	local now = pool.Clock

	-- A pool in another world is not what the player's camera looks at.
	local eye = if pool.FlatFloor then nearView.NOWHERE else nearView.Eye()

	for index = #slabs, 1, -1 do
		local slab = slabs[index]
		local age = now - slab.StartsAt
		if age < 0 then continue end
		-- One standing by the lens fills the view with the fight behind it. A settled one too: the camera moves.
		local toEye = slab.Spot - eye
		local face = slab.Face
		local within = slab.Reach + face
		local away = toEye:Dot(toEye)
		if away < within * within or slab.Faded > 0 then
			slab.Faded = nearView.Fade(slab.Mover.Part, slab.Faded, math.sqrt(away) - face, slab.Reach)
		end
		local drop
		if age < Tune.RISE then
			drop = 1 - overshoot(age / Tune.RISE)
		elseif now < slab.SinksAt then
			if slab.IsSettled then continue end
			slab.IsSettled = true
			drop = 0
		else
			local u = (now - slab.SinksAt) / Tune.SINK
			if u >= 1 then
				release(pool, slab)
				slabs[index] = slabs[#slabs]
				slabs[#slabs] = nil
				continue
			end
			drop = (1 - math.cos(math.pi * u)) / 2
		end
		slab.Mover.Joint.Transform = slab.Rest - slab.Down * drop
	end
end

return brokenFloor
