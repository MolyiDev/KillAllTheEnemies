-- A blade's stroke as ONE Beam a layer, laid along a row of places (VFX.md 146). Built of Beams end to end each joint
-- showed as a line and a step: every Beam turns to the camera by itself, and is drawn over or under its neighbour whole.
-- So the stroke's outline (its thin tail, where it is thickest, its point) is painted in its picture
-- (Assets/effects/melee/strokes/make_sprites.py), a Beam's own two curves are fitted to the places, and how it cools runs
-- along it as a ColorSequence.
-- Behind a swung tip: Trace its points as it cuts, Follow them every frame. Laid by hand: Fit the places, Put each layer
-- on what it says. A strip's front is where its places end.
local Workspace = game:GetService("Workspace")
local keptPictures = require(script.Parent.keptPictures)

local meleeStroke = {}

-- A preview names its own files first.
meleeStroke.PICTURES = {
	-- The swords': thickest a quarter of it, a third, behind its point; the second as a soft light too.
	Stroke = "rbxassetid://71832219987966",
	Slash = "rbxassetid://114861713889803",
	SlashGlow = "rbxassetid://125141835976489",
	-- The Spear's lance: straight to its widest at 0.67 of it, and down again.
	Lance = "rbxassetid://90478450935756",
}

-- The pictures leave this much of their breadth empty at the widest.
local FILL = 0.96
local SEGMENTS = 40
-- How often the places' own shares of the curve are looked for again, and what keeps it still where few places say little.
local PASSES = 3
local STILL = 1e-3
-- A stroke's ages are told apart this finely (a share of the oldest), and its colour is said at this many places along it.
local GRAINS = 16
local KEYS = 11

export type TStrip = {
	Beam: Beam,
	Tail: Attachment,
	Front: Attachment,
	Fill: number,
	IsShown: boolean,
	Color: ColorSequence?,
}
-- Where a tip has been: the way it pointed there, and when.
export type TPoint = { At: Vector3, Out: Vector3, BornAt: number }
-- A stroke left behind a tip: how long a place of it lives, how far it flies on out and how fast, the share of the way from
-- the eye it is drawn at (its breadth with it), and its colours by the ages of its tail, middle and front (Cooling's).
export type TLook = {
	Life: number,
	Fly: number,
	FlyRate: number,
	Pull: number,
	Width: number,
	Cooled: (tail: number, middle: number, front: number) -> ColorSequence,
}

-- A strip in the looks of the kit's Beam `source`, its outline `picture` (of PICTURES); with none it is straight and plain.
function meleeStroke.New(source: Beam, picture: string?, name: string): TStrip
	local tail, front = Instance.new("Attachment"), Instance.new("Attachment")
	tail.Name, front.Name = name, name
	tail.Parent, front.Parent = Workspace.Terrain, Workspace.Terrain
	local beam = source:Clone()
	if picture then
		beam.Texture = picture
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		-- A Beam runs its picture down itself unless it is told not to, and this one has a beginning.
		beam.TextureSpeed = 0
		beam:SetTextureOffset(0)
		beam.Segments = SEGMENTS
		task.spawn(keptPictures.Keep, { picture })
	end
	beam.Enabled = false
	beam.Attachment0, beam.Attachment1 = tail, front
	beam.Parent = Workspace.Terrain
	return {
		Beam = beam,
		Tail = tail,
		Front = front,
		Fill = if picture then FILL else 1,
		IsShown = false,
		Color = nil,
	}
end

function meleeStroke.Drop(strip: TStrip)
	strip.Beam:Destroy()
	strip.Tail:Destroy()
	strip.Front:Destroy()
end

function meleeStroke.Show(strip: TStrip, isShown: boolean)
	if strip.IsShown == isShown then return end
	strip.IsShown = isShown
	strip.Beam.Enabled = isShown
end

-- Written when it is another one than its last: paint with sequences that are kept (Cooling's).
function meleeStroke.Paint(strip: TStrip, color: ColorSequence)
	if strip.Color == color then return end
	strip.Color = color
	strip.Beam.Color = color
end

local shares = table.create(16, 0)

-- The one cubic nearest the first `count` of `places`, by least squares: its start, its two handles and its end.
function meleeStroke.Fit(places: { Vector3 }, count: number): (Vector3, Vector3, Vector3, Vector3)
	local a, d = places[1], places[count]
	local straightB, straightC = a:Lerp(d, 1 / 3), a:Lerp(d, 2 / 3)
	if count < 3 then return a, straightB, straightC, d end
	local long = 0
	shares[1] = 0
	for index = 2, count do
		long += (places[index] - places[index - 1]).Magnitude
		shares[index] = long
	end
	if long < 1e-3 then return a, straightB, straightC, d end
	for index = 2, count do
		shares[index] /= long
	end
	local b, c = straightB, straightC
	for pass = 1, PASSES do
		local bb, bc, cc = STILL, 0, STILL
		local toB, toC = Vector3.zero, Vector3.zero
		for index = 2, count - 1 do
			local t = shares[index]
			local s = 1 - t
			local onB, onC = 3 * s * s * t, 3 * s * t * t
			-- What is left to the handles, over the straight way.
			local off = places[index] - a * (s * s * s) - straightB * onB - straightC * onC - d * (t * t * t)
			bb += onB * onB
			bc += onB * onC
			cc += onC * onC
			toB += off * onB
			toC += off * onC
		end
		local whole = bb * cc - bc * bc
		b, c = straightB + (toB * cc - toC * bc) / whole, straightC + (toC * bb - toB * bc) / whole
		if pass == PASSES then break end
		-- Each place's own share again: where the curve passes nearest it (one step of Newton's).
		for index = 2, count - 1 do
			local t = shares[index]
			local s = 1 - t
			local miss = a * (s * s * s) + b * (3 * s * s * t) + c * (3 * s * t * t) + d * (t * t * t) - places[index]
			local way = (b - a) * (3 * s * s) + (c - b) * (6 * s * t) + (d - c) * (3 * t * t)
			local bend = (c - b * 2 + a) * (6 * s) + (d - c * 2 + b) * (6 * t)
			local steep = way:Dot(way) + miss:Dot(bend)
			if steep > 1e-4 then shares[index] = math.clamp(t - miss:Dot(way) / steep, 0, 1) end
		end
	end
	return a, b, c, d
end

-- A strip turns to the camera: only its X, the way it goes there, is seen.
local function frameAt(at: Vector3, way: Vector3): CFrame
	if way.Magnitude < 1e-4 then return CFrame.new(at) end
	local x = way.Unit
	local up = if math.abs(x.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	return CFrame.fromMatrix(at, x, (up - x * up:Dot(x)).Unit)
end

-- `strip` on Fit's curve and shown, its picture's full breadth so many studs at each end.
function meleeStroke.Put(
	strip: TStrip,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	wideTail: number,
	wideFront: number
)
	local beam = strip.Beam
	strip.Tail.CFrame, strip.Front.CFrame = frameAt(a, b - a), frameAt(d, d - c)
	beam.CurveSize0, beam.CurveSize1 = (b - a).Magnitude, (d - c).Magnitude
	beam.Width0, beam.Width1 = wideTail / strip.Fill, wideFront / strip.Fill
	meleeStroke.Show(strip, true)
end

-- A breadth said at both ends and in the middle, as the two ends a strip has: the middle, where it is thickest, is kept.
function meleeStroke.Ends(tail: number, middle: number, front: number): (number, number)
	local more = middle - (tail + front) / 2
	return math.max(tail + more, 0), math.max(front + more, 0)
end

-- The colours along a strip whose tail, middle and front are so old, from what one place's is at an age (`most` the
-- oldest there is). Each is made once.
function meleeStroke.Cooling(
	most: number,
	look: (age: number) -> Color3
): (tail: number, middle: number, front: number) -> ColorSequence
	local made: { [number]: ColorSequence } = {}
	local function grain(age: number): number
		return math.round(math.clamp(age / most, 0, 1) * GRAINS)
	end
	return function(tail: number, middle: number, front: number): ColorSequence
		local a, b, c = grain(tail), grain(middle), grain(front)
		local key = (a * (GRAINS + 1) + b) * (GRAINS + 1) + c
		local own = made[key]
		if own then return own end
		local keys = table.create(KEYS)
		for index = 1, KEYS do
			local u = (index - 1) / (KEYS - 1)
			local age = if u < 0.5 then a + (b - a) * u * 2 else b + (c - b) * (u * 2 - 1)
			keys[index] = ColorSequenceKeypoint.new(u, look(age / GRAINS * most))
		end
		own = ColorSequence.new(keys)
		made[key] = own
		return own
	end
end

-- Adds to `points` (newest last, `most` of them) where a tip `reach` along the weapon went between two frames: `from` at `was`
-- to `held` at `now`. A cut is a few frames long, so the arc between is filled in along the turn, a point every `apart`.
function meleeStroke.Trace(
	points: { TPoint },
	from: CFrame,
	held: CFrame,
	reach: number,
	apart: number,
	most: number,
	was: number,
	now: number
)
	local moved = held.Position + held.LookVector * reach - from.Position - from.LookVector * reach
	local count = math.clamp(math.ceil(moved.Magnitude / apart), 1, most)
	for step = 1, count do
		local u = step / count
		local between = from:Lerp(held, u)
		local way = between.LookVector
		local point = { At = between.Position + way * reach, Out = way, BornAt = was + (now - was) * u }
		local size = #points
		local last, before = points[size], points[size - 1]
		-- The newest rides the tip until it is a whole step from the one before it.
		if last and before and (last.At - before.At).Magnitude <= apart * 0.8 then
			points[size] = point
			continue
		end
		if size >= most then table.remove(points, 1) end
		table.insert(points, point)
	end
end

-- How much of its breadth a place still has, `share` of its life gone.
local function leftOf(share: number): number
	return math.sqrt(math.clamp(1 - share, 0, 1))
end

local followed = table.create(16, Vector3.zero)

-- `strip` through `points` as they are at `now`: flown out, thinned and cooled by `look`; hidden once all of them are gone.
function meleeStroke.Follow(strip: TStrip, points: { TPoint }, now: number, look: TLook)
	local count, life = #points, look.Life
	if count < 2 or now - points[count].BornAt >= life then
		meleeStroke.Show(strip, false)
		return
	end
	-- Its tail goes out first: the stroke begins where a place is just gone.
	local first = 1
	while first < count - 1 and now - points[first + 1].BornAt >= life do
		first += 1
	end
	local eye = Workspace.CurrentCamera.CFrame.Position
	local fly, flyRate, pull = look.Fly, look.FlyRate, look.Pull
	local laid = 0
	for index = first, count do
		local point = points[index]
		laid += 1
		followed[laid] = eye:Lerp(point.At + point.Out * fly * (1 - math.exp(-flyRate * (now - point.BornAt))), pull)
	end
	local tail, front = now - points[first].BornAt, now - points[count].BornAt
	if tail > life then
		local after = now - points[first + 1].BornAt
		followed[1] = followed[1]:Lerp(followed[2], (tail - life) / math.max(tail - after, 1e-3))
		tail = life
	end
	local middle = now - points[(first + count) // 2].BornAt
	local a, b, c, d = meleeStroke.Fit(followed, laid)
	local wideTail, wideFront = meleeStroke.Ends(leftOf(tail / life), leftOf(middle / life), leftOf(front / life))
	local width = look.Width * pull
	meleeStroke.Put(strip, a, b, c, d, width * wideTail, width * wideFront)
	meleeStroke.Paint(strip, look.Cooled(tail, middle, front))
end

return meleeStroke
