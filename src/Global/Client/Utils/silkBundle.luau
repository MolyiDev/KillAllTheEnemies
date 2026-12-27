-- A body spun in silk for a worn piece's trick: a ball of silk, the thread wound round it, and the cord it hangs by.
-- The engine carries thread and cord with the ball (Beams between its attachments), so neither is written while it
-- hangs.
local motorParts = require(script.Parent.motorParts)

local Tune = table.freeze({
	-- Bundles at once: twice a full squad's.
	MOST = 8,
	-- The thread: half turns round the ball, over this share of its height up to its top, this far out of it, this
	-- wide; laid again once the ball has changed by SLACK.
	HALF_TURNS = 6,
	THREAD_TALL = 0.95,
	THREAD_OUT = 1.05,
	THREAD_WIDE = 0.16,
	THREAD_SEGMENTS = 8,
	THREAD_SLACK = 0.05,
	CORD_WIDE = 0.14,
})

export type TBundle = {
	Mover: motorParts.TMover,
	-- The thread's points on the ball, from its foot up, and the half turn from each to the next.
	Points: { Attachment },
	HalfTurns: { Beam },
	-- From the ball's middle up to what it hangs by.
	Cord: Beam,
	-- How many half turns are wound, and the ball's size (studs) they were laid on.
	WoundCount: number,
	LaidSize: Vector3,
}

local silkBundle = {}

local pool = motorParts.NewPool("SilkBundles", Tune.MOST)
local template: BasePart? = nil
local bundles: { [motorParts.TMover]: TBundle } = {}

local function newTemplate(ball: BasePart, color: Color3): BasePart
	local made = ball:Clone()
	local function beam(name: string, from: Attachment?, to: Attachment?, wide: number, segments: number)
		local one = Instance.new("Beam")
		one.Name = name
		one.Attachment0 = from
		one.Attachment1 = to
		one.FaceCamera = true
		one.Segments = segments
		one.Width0 = wide
		one.Width1 = wide
		one.Color = ColorSequence.new(color)
		one.Transparency = NumberSequence.new(0)
		one.LightInfluence = 1
		one.Enabled = false
		one.Parent = made
	end
	local function point(name: string): Attachment
		local one = Instance.new("Attachment")
		one.Name = name
		one.Parent = made
		return one
	end

	local last = point("P0")
	for index = 1, Tune.HALF_TURNS do
		local next = point(`P{index}`)
		beam(`HalfTurn{index}`, last, next, Tune.THREAD_WIDE, Tune.THREAD_SEGMENTS)
		last = next
	end

	beam("Cord", point("Middle"), nil, Tune.CORD_WIDE, 1)
	return made
end

local function bundleOf(mover: motorParts.TMover): TBundle
	local known = bundles[mover]
	if known then return known end
	local part = mover.Part :: any
	local points, halfTurns = { part.P0 }, {}
	for index = 1, Tune.HALF_TURNS do
		points[index + 1] = part[`P{index}`]
		halfTurns[index] = part[`HalfTurn{index}`]
	end

	local made: TBundle = {
		Mover = mover,
		Points = points,
		HalfTurns = halfTurns,
		Cord = part.Cord,
		WoundCount = 0,
		LaidSize = Vector3.zero,
	}
	bundles[mover] = made
	return made
end

-- Builds ahead, one thing a call: the template, bundles until there are `count`, then the table each is written
-- through. True once all of it is.
function silkBundle.Warm(ball: BasePart, color: Color3, count: number): boolean
	local made = template
	if not made then
		template = newTemplate(ball, color)
		return false
	end
	local had = pool.Count
	if not motorParts.Warm(pool, made, count, 1) or pool.Count > had then return false end

	local free: { motorParts.TMover } = pool.Free[made] or {}
	for _, mover in free do
		if bundles[mover] then continue end
		bundleOf(mover)
		return false
	end

	return true
end

-- A bundle of `ball` in thread of `color`, none of it wound yet; nil with all of them out.
function silkBundle.Take(ball: BasePart, color: Color3): TBundle?
	local made = template or newTemplate(ball, color)
	template = made
	local mover = motorParts.Take(pool, made)
	return if mover then bundleOf(mover) else nil
end

-- Hangs `bundle` by its cord from `point`.
function silkBundle.Hang(bundle: TBundle, point: Attachment)
	bundle.Cord.Attachment1 = point
	bundle.Cord.Enabled = true
end

-- Its thread torn off the ball, and its cord cut.
function silkBundle.Tear(bundle: TBundle)
	for index = 1, bundle.WoundCount do
		bundle.HalfTurns[index].Enabled = false
	end
	bundle.WoundCount = 0
	bundle.LaidSize = Vector3.zero
	bundle.Cord.Enabled = false
	bundle.Cord.Attachment1 = nil
end

function silkBundle.Free(bundle: TBundle)
	silkBundle.Tear(bundle)
	motorParts.Release(pool, bundle.Mover)
end

-- `share` (0 to 1, never less than the last) of the thread wound round the ball at `size` (studs). It is laid only as a
-- half turn is added or the ball has changed by THREAD_SLACK.
function silkBundle.Wind(bundle: TBundle, share: number, size: Vector3)
	local had = bundle.WoundCount
	local count = math.ceil(math.clamp(share, 0, 1) * Tune.HALF_TURNS)
	local laid = bundle.LaidSize
	local isSameSize = math.abs(size.Y - laid.Y) < size.Y * Tune.THREAD_SLACK
		and math.abs(size.X - laid.X) < size.X * Tune.THREAD_SLACK
	if isSameSize and count <= had then return end

	-- New half turns go on at the size the rest are at, or they would not meet.
	if isSameSize then
		size = laid
	else
		bundle.LaidSize = size
	end
	local rise = Tune.THREAD_TALL / Tune.HALF_TURNS
	-- A Beam bends as a curve with a handle at each end: a third of the way up it, and 4/3 of how far a half ellipse
	-- bulges.
	local handleUp = size.Y * rise * Tune.THREAD_OUT / 3
	local handleOut = size.Z * Tune.THREAD_OUT * 4 / 3
	for index = if isSameSize then had + 1 else 0, count do
		-- The points stand on two sides of the ball in turn. Heights and radii are shares of its size, from its middle.
		local side = if index % 2 == 0 then 1 else -1
		local height = 0.5 - Tune.THREAD_TALL + index * rise
		local radius = math.sqrt(math.max(0.25 - height * height, 0))
		-- A Beam leaves its point along its X: round the ball and up it.
		bundle.Points[index + 1].CFrame = CFrame.fromMatrix(
			Vector3.new(side * size.X * radius, height * size.Y, 0) * Tune.THREAD_OUT,
			Vector3.new(0, handleUp, side * math.max(radius * handleOut, handleUp)).Unit,
			Vector3.xAxis
		)
		if index == 0 then continue end
		local middle = height - rise / 2
		local curve = math.sqrt(math.max(0.25 - middle * middle, 0)) * handleOut
		local halfTurn = bundle.HalfTurns[index]
		halfTurn.CurveSize0 = curve
		halfTurn.CurveSize1 = curve
		if index > had then halfTurn.Enabled = true end
	end
	bundle.WoundCount = count
end

return silkBundle
