-- Where the rim of a sign lies on platforms (coreTide's slabs): round all that blocks which touch have in common, as one, within a shape. Whoever asks lays the
-- strips (coreSafe the safe ground's, coreLava's Platforms the warning of one that goes under).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local coreTide = require(ReplicatedStorage.Shared.Utils.coreTide)
local floorSign = require(script.Parent.floorSign)

local floorRims = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- A strip is so wide, its line as wide as a pod's (0.35); it lies INSET in from the ground's end, OUTER of it further out.
floorRims.WIDE = 1.05
local INSET, OUTER = 0.25, 0.32
-- Two blocks of one platform this near are one floor.
floorRims.SEAM = 0.42
-- More than all of a map.
local ALL =
	{ Vector3.new(-900, 0, -900), Vector3.new(900, 0, -900), Vector3.new(900, 0, 900), Vector3.new(-900, 0, 900) }
floorRims.ALL = ALL

-- From `a` to `b` on the floor `top` high, the ground on `inner`'s side.
export type TLay = (a: Vector3, b: Vector3, inner: Vector3, top: number) -> ()

-- A strip of `host`'s along `a` to `b`, `lift` over the floor.
function floorRims.Strip(
	host: BasePart,
	name: string,
	a: Vector3,
	b: Vector3,
	inner: Vector3,
	top: number,
	lift: number
): floorSign.TStrip
	local middle = Vector3.new((a.X + b.X) / 2, top + lift, (a.Z + b.Z) / 2)
	local strip = floorSign.New(host, true, name)
	floorSign.Lay(
		strip,
		middle - inner * (OUTER - INSET),
		middle + inner * (floorRims.WIDE - OUTER + INSET),
		UP,
		((b - a) * FLAT).Magnitude
	)
	return strip
end

type TSpan = { From: number, To: number }

-- Of `from` to `to` (0 to 1 along a line) what lies between is taken off every span.
local function cut(spans: { TSpan }, from: number, to: number)
	for index = #spans, 1, -1 do
		local span = spans[index]
		if to <= span.From or from >= span.To then continue end
		table.remove(spans, index)
		if from > span.From then table.insert(spans, { From = span.From, To = from }) end
		if to < span.To then table.insert(spans, { From = to, To = span.To }) end
	end
end

-- Where on the way from `a` to `b` one is within the convex `corners`, grown by `past`: nil where nowhere.
local function within(a: Vector3, b: Vector3, corners: { Vector3 }, past: number): (number?, number?)
	local middle = Vector3.zero
	for _, corner in corners do
		middle += corner / #corners
	end
	local from, to = 0, 1
	for index, p in corners do
		local q = corners[index % #corners + 1]
		local inner = Vector3.new(q.Z - p.Z, 0, p.X - q.X)
		if inner.Magnitude < 1e-4 then continue end
		inner = inner.Unit
		if inner:Dot((middle - p) * FLAT) < 0 then inner = -inner end
		local at0, at1 = inner:Dot((a - p) * FLAT) + past, inner:Dot((b - p) * FLAT) + past
		if at0 < 0 and at1 < 0 then return nil, nil end
		if at0 < 0 then
			from = math.max(from, at0 / (at0 - at1))
		elseif at1 < 0 then
			to = math.min(to, at0 / (at0 - at1))
		end
	end
	if to - from <= 1e-4 then return nil, nil end
	return from, to
end

function floorRims.TopsOf(slab: coreTide.TSlab): { Vector3 }
	local x, y, z = slab.HalfX, slab.HalfY, slab.HalfZ
	return {
		slab.Frame * Vector3.new(x, y, z),
		slab.Frame * Vector3.new(x, y, -z),
		slab.Frame * Vector3.new(-x, y, -z),
		slab.Frame * Vector3.new(-x, y, z),
	}
end

-- A strip on the edge `p` to `q`, no longer than its inner side has ground: at a sharp corner its end would stand out past the other edge.
local function layTrimmed(
	lay: TLay,
	near: { { Vector3 } },
	outline: { Vector3 },
	p: Vector3,
	q: Vector3,
	inner: Vector3,
	top: number
)
	local off = inner * floorRims.WIDE
	local from, to = within(p + off, q + off, outline, 0.05)
	if not from or not to then return end
	local first, last = 1, 0
	for _, corners in near do
		local i0, i1 = within(p + off, q + off, corners, floorRims.SEAM / 2)
		if i0 and i1 then
			first, last = math.min(first, i0), math.max(last, i1)
		end
	end
	from, to = math.max(from, first), math.min(to, last)
	if to > from then lay(p:Lerp(q, from), p:Lerp(q, to), inner, top) end
end

-- The rim round all of the platforms' ground within `outline` (the shape's corners in the world): where their blocks end, and where the shape does.
function floorRims.Around(slabs: { coreTide.TSlab }, outline: { Vector3 }, lay: TLay)
	local middle, reach = Vector3.zero, 0
	for _, corner in outline do
		middle += corner / #outline
	end
	for _, corner in outline do
		reach = math.max(reach, ((corner - middle) * FLAT).Magnitude)
	end
	local near: { { Vector3 } } = {}
	for _, slab in slabs do
		if ((Vector3.new(slab.X, 0, slab.Z) - middle) * FLAT).Magnitude < reach + slab.Reach then
			table.insert(near, floorRims.TopsOf(slab))
		end
	end
	for number, corners in near do
		local center = (corners[1] + corners[3]) / 2
		for index, a in corners do
			local b = corners[index % 4 + 1]
			local way = ((b - a) * FLAT).Unit
			local inner = Vector3.new(way.Z, 0, -way.X)
			if inner:Dot(center - a) < 0 then inner = -inner end
			local from, to = within(a, b, outline, 0)
			if not from or not to then continue end
			local spans = { { From = from, To = to } }
			for other, others in near do
				if other == number then continue end
				-- No end of the floor where another block goes on, nor twice where two lie over each other.
				local off = inner * -(floorRims.SEAM + 0.05)
				local i0, i1 = within(a + off, b + off, others, 0.02)
				if i0 and i1 then cut(spans, i0, i1) end
				if other < number then
					i0, i1 = within(a, b, others, 0.02)
					if i0 and i1 then cut(spans, i0, i1) end
				end
			end
			for _, span in spans do
				local p, q = a:Lerp(b, span.From), a:Lerp(b, span.To)
				layTrimmed(lay, near, outline, p, q, inner, math.max(p.Y, q.Y))
			end
		end
	end
	for index, a in outline do
		local b = outline[index % #outline + 1]
		local way = ((b - a) * FLAT).Unit
		local inner = Vector3.new(way.Z, 0, -way.X)
		if inner:Dot((middle - a) * FLAT) < 0 then inner = -inner end
		local left = { { From = 0, To = 1 } }
		for _, corners in near do
			local i0, i1 = within(a, b, corners, floorRims.SEAM / 2)
			if not i0 or not i1 then continue end
			local top = math.max(corners[1].Y, corners[2].Y, corners[3].Y, corners[4].Y)
			for _, span in left do
				local from, to = math.max(span.From, i0), math.min(span.To, i1)
				if to > from then layTrimmed(lay, near, outline, a:Lerp(b, from), a:Lerp(b, to), inner, top) end
			end
			cut(left, i0, i1)
		end
	end
end

return floorRims
