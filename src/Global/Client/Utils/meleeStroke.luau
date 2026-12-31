-- A blade's stroke as ONE Beam a layer, laid along a row of places (VFX.md 146). Built of Beams end to end each joint showed as a
-- line and a step: every Beam turns to the camera by itself, and is drawn over or under its neighbour whole. So the stroke's
-- outline (its thin tail, where it is thickest, its point) is painted in its picture (Assets/effects/melee/strokes/make_sprites.py),
-- a Beam's own two curves are fitted to the places, and how it cools runs along it as a ColorSequence.
-- Fit the places, Put each layer on what it says. A strip's front is where its places end.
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
-- A stroke's ages are told apart this finely (of what its look is asked by), and its look is said at this many places along it.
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

-- The colours along a strip whose tail, middle and front are so old, from what one place's is at an age (`most` the oldest there
-- is). Each is made once.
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

return meleeStroke
