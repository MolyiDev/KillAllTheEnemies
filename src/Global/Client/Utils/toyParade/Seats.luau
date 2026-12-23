-- Where the toy parade's six ride their player in a fight. Each toy tries its places in order and takes the first that
-- holds it: ON whatever is worn there (a plate, a helmet, a pack, a vest's back), through nothing (the body, the face,
-- the arms' aiming pose, the gun, another worn thing, another toy) and off the aim's side over the right shoulder.
-- Worked out from the boxes of what is worn, never from a list of items: a new piece needs no line here. In studs on a
-- body of an avatar's own size, off the Torso's middle, -Z ahead. Swept over every set by tools/lune/toyseats.luau.
local Shapes = require(script.Parent.Shapes)

local Seats = {}

-- A box worn on the body.
export type TBox = { Low: Vector3, High: Vector3 }
-- Where a toy sits: on the Head or the Torso (`At` off that limb's middle): its feet, or a hung one's top. IsBack:
-- stood against the back, which it never tips into.
export type TSeat = { IsOnHead: boolean, At: CFrame, IsHung: boolean, IsBack: boolean }
export type TSeats = { [string]: TSeat }

-- How a place holds a toy: stood on the top of what is under it; pressed to the outside of what is behind, before or
-- beside it, stood or hung there; or the T-Rex clinging up the back, his feet to it.
type TWay = "Top" | "Back" | "HangBack" | "HangFront" | "HangSide" | "Cling"
-- X, and Z for a Top or a HangSide, Y (its middle's) for the rest; Yaw its turn; Most: the highest foot a Top may have.
type TPlace = { Way: TWay, X: number, Y: number, Z: number, Yaw: number, Most: number }

local HEAD_MIDDLE = 1.5
local PI = math.pi
-- What two boxes may share before they count as in each other.
local TOUCH = 0.05
-- A worn mesh is the one Shapes measured when their sizes are this near.
local SAME_SIZE = 0.05
-- The T-Rex's box is mostly air at its ends: the tip of a thin tail, a snout, the width of his feet alone.
local REX_SOLID = Vector3.new(0.85, 1, 0.88)
-- Pressed to nothing further out than this behind or before the torso: past it a box is a wing's or a brim's air.
local PRESS_MOST = 1.6

local function place(way: TWay, x: number, y: number, z: number, yaw: number, most: number?): TPlace
	return { Way = way, X = x, Y = y, Z = z, Yaw = yaw, Most = most or 0 }
end

-- The highest foot on a shoulder and on the head: past it a toy stands silly high.
local SHOULDER_MOST, CROWN_MOST, TALLEST = 1.85, 3.7, 6

-- The T-Rex: a shoulder before anything, turned outward as far as there is room for his snout; then the crown; then the
-- back.
local REX = {
	place("Top", -1.6, 0, 0, 0.75, SHOULDER_MOST),
	place("Top", -1.6, 0, -0.15, 0.45, SHOULDER_MOST),
	place("Top", -1.75, 0, -0.3, 0.45, SHOULDER_MOST),
	place("Top", -1.85, 0, -0.35, 0.6, SHOULDER_MOST),
	place("Top", -1.62, 0, -0.45, 0.08, SHOULDER_MOST),
	place("Top", -1.62, 0, -0.65, 0.08, SHOULDER_MOST),
	place("Top", -1.76, 0, -0.45, 0, SHOULDER_MOST),
	place("Top", -1.76, 0, -0.65, 0, SHOULDER_MOST),
	place("Top", -1.75, 0, -0.55, 0.75, SHOULDER_MOST),
	-- Broadside on, before wings or a high collar.
	place("Top", -1.85, 0, -0.35, 1.1, SHOULDER_MOST),
	place("Top", -2.05, 0, -0.35, 1.15, SHOULDER_MOST),
	place("Top", -2.1, 0, -0.3, 1.5, SHOULDER_MOST),
	place("Top", 0, 0, 0.1, 0.5, CROWN_MOST),
	place("Top", 0, 0, 0, 0, CROWN_MOST),
	place("Top", 0, 0, -0.45, 0, CROWN_MOST),
	place("Cling", 0, -0.12, 0, 0),
	-- However tall the hat: he always has a seat.
	place("Top", 0, 0, 0, 0, TALLEST),
}
local CROWN = {
	place("Top", 0, 0, 0, -0.3, 2.6),
	-- Aside of an aerial or a crest, before he stands on the tip of one.
	place("Top", -0.22, 0, 0, -0.3, 2.6),
	place("Top", 0.22, 0, 0, -0.3, 2.6),
	place("Top", 0, 0, 0.3, 0, 2.6),
	place("Top", 0, 0, -0.25, 0, 2.6),
	place("Top", 0, 0, 0, -0.3, CROWN_MOST),
	place("Top", 0, 0, 0.3, 0, CROWN_MOST),
}

-- The small ones' places, `s` the side a toy likes (-1 left).
local function backs(s: number): { TPlace }
	return {
		place("Back", 0.8 * s, 0.46, 0, PI - 0.35 * s),
		place("Back", 0.55 * s, 0.46, 0, PI),
		place("Back", 0.42 * s, 0.4, 0, PI),
		place("Back", 0.92 * s, 0.46, 0, PI - 0.35 * s),
	}
end
local function belts(s: number): { TPlace }
	return {
		place("HangBack", 0.6 * s, -0.7, 0, PI),
		place("HangBack", 0.45 * s, -0.62, 0, PI),
		place("HangBack", 0.92 * s, -0.7, 0, PI),
		place("HangFront", 0.6 * s, -0.8, 0, 0),
		place("HangSide", s, -1.55, 0, -PI / 2 * s),
		place("HangSide", s, -1.55, 0.45, -PI / 2 * s),
		place("HangSide", s, -1.55, -0.45, -PI / 2 * s),
	}
end
-- Where a small one goes when its own places are taken: along what sticks out behind (a queen's abdomen, a tail), the
-- middle of the back, the other side.
local REST = {
	place("Top", 0, 0, 1.85, PI, 1.2),
	place("Top", 0, 0, 2.6, PI, 1.2),
	place("Top", 0, 0, 0.9, PI, 1.2),
	place("Back", 0, 0.4, 0, PI),
	-- On top of a pack.
	place("Top", -0.42, 0, 1, PI, 1.2),
	place("Top", 0.42, 0, 1, PI, 1.2),
	place("HangBack", 0, -0.7, 0, PI),
}

local function joined(...: { TPlace }): { TPlace }
	local all = {}
	for _, list in { ... } do
		for _, one in list do
			table.insert(all, one)
		end
	end
	return all
end

-- In the order they choose: he first, and the rest give way.
local ORDER = {
	{ Name = "TRex", Places = REX },
	{ Name = "Zombie", Places = joined(CROWN, backs(-1), backs(1), belts(-1), belts(1), REST) },
	{ Name = "Idol", Places = joined(backs(-1), backs(1), belts(-1), belts(1), REST) },
	{ Name = "Skull", Places = joined(backs(1), backs(-1), belts(1), belts(-1), REST) },
	{ Name = "HotPotato", Places = joined(belts(-1), belts(1), backs(-1), backs(1), REST) },
	{ Name = "Potion", Places = joined(belts(1), belts(-1), backs(1), backs(-1), REST) },
}

local function box(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number): TBox
	return { Low = Vector3.new(x0, y0, z0), High = Vector3.new(x1, y1, z1) }
end

-- The body bare, its limbs at rest: what is stood on and pressed to where nothing is worn.
local BODY = {
	box(-1, 1, -1, 1, -0.5, 0.5),
	box(-0.6, 0.6, 0.9, 2.1, -0.6, 0.6),
	box(-2, -1, -1, 1, -0.5, 0.5),
	box(1, 2, -1, 1, -0.5, 0.5),
	box(-1, 1, -3, -1, -0.5, 0.5),
}
-- What stays clear besides: the face, the arms held out to aim and what they hold, and over the right shoulder, where
-- the player looks past their own body.
local CLEAR = {
	box(-0.6, 0.6, 0.9, 2, -3, -0.6),
	box(-2, 2, 0, 0.98, -2.6, -0.5),
	box(0.3, 1.6, -0.1, 1.4, -6, -0.6),
	box(0.62, 4, 1.05, 6, -6, 2),
}

-- And of a body that sits: all below its shoulders.
local SAT = box(-4, 4, -4, 0.98, -4, 4)

-- Whether a toy of `half` size, its middle at `at` and turned `yaw`, is in `other` by more than TOUCH.
local function isIn(at: Vector3, half: Vector3, yaw: number, other: TBox): boolean
	local low, high = other.Low, other.High
	if at.Y + half.Y <= low.Y + TOUCH or at.Y - half.Y >= high.Y - TOUCH then return false end
	local cos, sin = math.cos(yaw), math.sin(yaw)
	local aCos, aSin = math.abs(cos), math.abs(sin)
	local dx, dz = (low.X + high.X) / 2 - at.X, (low.Z + high.Z) / 2 - at.Z
	local ox, oz = (high.X - low.X) / 2 - TOUCH, (high.Z - low.Z) / 2 - TOUCH
	if ox <= 0 or oz <= 0 then return false end
	-- Apart along the box's own axes, or along the toy's.
	if math.abs(dx) >= ox + half.X * aCos + half.Z * aSin then return false end
	if math.abs(dz) >= oz + half.X * aSin + half.Z * aCos then return false end
	if math.abs(dx * cos - dz * sin) >= half.X + ox * aCos + oz * aSin then return false end
	return math.abs(dx * sin + dz * cos) < half.Z + ox * aSin + oz * aCos
end

type TSat = { At: Vector3, Half: Vector3, Yaw: number, Foot: Vector3 }

-- Where `spot` holds a toy of `size`, off the torso's middle, or nil where nothing does.
local function sit(spot: TPlace, size: Vector3, solids: { TBox }): TSat?
	local half = size / 2
	local way, x, yaw = spot.Way, spot.X, spot.Yaw
	if way == "Top" then
		-- On the highest thing under the middle of it.
		local reachX, reachZ = 0.2, 0.2
		local top = -math.huge
		for _, solid in solids do
			local low, high = solid.Low, solid.High
			if low.X > x + reachX or high.X < x - reachX or low.Z > spot.Z + reachZ or high.Z < spot.Z - reachZ then
				continue
			end
			top = math.max(top, high.Y)
		end
		if top > spot.Most or top < 0.4 then return nil end
		local foot = Vector3.new(x, top, spot.Z)
		return { At = foot + Vector3.new(0, half.Y, 0), Half = half, Yaw = yaw, Foot = foot }
	end
	if way == "HangSide" then
		local out = 0
		for _, solid in solids do
			local low, high = solid.Low, solid.High
			if
				low.Y > spot.Y + half.Y
				or high.Y < spot.Y - half.Y
				or low.Z > spot.Z + half.X
				or high.Z < spot.Z - half.X
			then
				continue
			end
			out = math.max(out, if x < 0 then -low.X else high.X)
		end
		local at = Vector3.new(x * (out + half.Z), spot.Y, spot.Z)
		return { At = at, Half = half, Yaw = yaw, Foot = at + Vector3.new(0, half.Y, 0) }
	end

	-- Pressed to the furthest thing out behind or before it. Clinging, he lies up the back: his length is his height.
	local isCling, isFront = way == "Cling", way == "HangFront"
	local lying = if isCling then Vector3.new(half.X, half.Z, half.Y) else half
	local reachX, reachY = lying.X * 0.95, lying.Y * 0.95
	local out = 0
	for _, solid in solids do
		local low, high = solid.Low, solid.High
		if low.X > x + reachX or high.X < x - reachX or low.Y > spot.Y + reachY or high.Y < spot.Y - reachY then
			continue
		end
		out = math.max(out, if isFront then -low.Z else high.Z)
	end
	if out > PRESS_MOST then return nil end
	local z = if isFront then -out - lying.Z else out + lying.Z
	local at = Vector3.new(x, spot.Y, z)
	local foot = if isCling
		then Vector3.new(x, spot.Y, out)
		else at + Vector3.new(0, if way == "Back" then -half.Y else half.Y, 0)
	return { At = at, Half = lying, Yaw = if isCling then 0 else yaw, Foot = foot }
end

-- The furthest a toy may stand out from the body.
local FURTHEST = box(-3.2, 3.2, -2.2, 7.5, -2.6, 3.4)

local function holds(sat: TSat, solids: { TBox }, taken: { TSat }, isSat: boolean): boolean
	local at, half, yaw = sat.At, sat.Half, sat.Yaw
	local low, high = at - half, at + half
	if low.Y < FURTHEST.Low.Y or high.Y > FURTHEST.High.Y or high.Z > FURTHEST.High.Z then return false end
	if math.abs(at.X) > FURTHEST.High.X then return false end
	for _, solid in solids do
		if isIn(at, half, yaw, solid) then return false end
	end
	for _, clear in CLEAR do
		if isIn(at, half, yaw, clear) then return false end
	end
	if isSat and isIn(at, half, yaw, SAT) then return false end
	for _, other in taken do
		-- The other as the box round it: a little more than it is, so two never touch.
		local cos, sin = math.abs(math.cos(other.Yaw)), math.abs(math.sin(other.Yaw))
		local reach =
			Vector3.new(other.Half.X * cos + other.Half.Z * sin, other.Half.Y, other.Half.X * sin + other.Half.Z * cos)
		if isIn(at, half, yaw, { Low = other.At - reach, High = other.At + reach }) then return false end
	end
	return true
end

local function boxOf(frame: CFrame, half: Vector3, scale: number): TBox
	local x, y, z = frame.XVector, frame.YVector, frame.ZVector
	local reach = Vector3.new(
		math.abs(x.X) * half.X + math.abs(y.X) * half.Y + math.abs(z.X) * half.Z,
		math.abs(x.Y) * half.X + math.abs(y.Y) * half.Y + math.abs(z.Y) * half.Z,
		math.abs(x.Z) * half.X + math.abs(y.Z) * half.Y + math.abs(z.Z) * half.Z
	)
	return { Low = (frame.Position - reach) / scale, High = (frame.Position + reach) / scale }
end

-- Adds to `into` what the worn part `name` of `size`, stood at `frame` off the torso's middle, fills on a body `scale`
-- times an avatar's size: its boxes (Shapes), or the one box of a part not measured there.
function Seats.AddBoxes(into: { TBox }, name: string, frame: CFrame, size: Vector3, scale: number)
	local own = size / scale
	local shape = nil
	for _, one in Shapes[name] or {} do
		if (one.Size - own).Magnitude < SAME_SIZE then
			shape = one.Boxes
			break
		end
	end
	if not shape then
		table.insert(into, boxOf(frame, size / 2, scale))
		return
	end
	for index = 1, #shape, 2 do
		local low, high = shape[index], shape[index + 1]
		local at = frame * CFrame.new((low + high) / 2 * scale)
		table.insert(into, boxOf(at, (high - low) / 2 * scale, scale))
	end
end

-- The seat of each toy of `sizes` (its pocket size, by name) on a body wearing `boxes`; one with no place is left out.
-- `isSat`: the body sits, its back and its belt against the seat and its lap taken.
function Seats.Of(boxes: { TBox }, sizes: { [string]: Vector3 }, isSat: boolean): TSeats
	local solids = table.clone(BODY)
	table.move(boxes, 1, #boxes, #solids + 1, solids)
	local seats: TSeats = {}
	local taken: { TSat } = {}
	for _, chooser in ORDER do
		local size = sizes[chooser.Name]
		if not size then continue end
		for _, spot in chooser.Places do
			local sat = sit(spot, size, solids)
			if sat and chooser.Name == "TRex" then
				local half = sat.Half
				sat.Half = if spot.Way == "Cling"
					then half * Vector3.new(REX_SOLID.X, REX_SOLID.Z, 1)
					else half * REX_SOLID
			end
			if not sat or not holds(sat, solids, taken, isSat) then continue end
			table.insert(taken, sat)
			local way = spot.Way
			local isOnHead = way == "Top" and spot.Most > SHOULDER_MOST
			local foot = if isOnHead then sat.Foot - Vector3.new(0, HEAD_MIDDLE, 0) else sat.Foot
			seats[chooser.Name] = {
				IsOnHead = isOnHead,
				At = if way == "Cling"
					then CFrame.fromMatrix(foot, Vector3.xAxis, Vector3.zAxis, -Vector3.yAxis)
					else CFrame.new(foot) * CFrame.Angles(0, spot.Yaw, 0),
				IsHung = way == "HangBack" or way == "HangFront" or way == "HangSide",
				IsBack = way == "Back" or way == "Cling",
			}
			break
		end
	end

	return seats
end

-- `seat`'s place off its limb's middle on a body `scale` times an avatar's size.
function Seats.PerchOf(seat: TSeat, scale: number): CFrame
	return seat.At.Rotation + seat.At.Position * scale
end

-- Whether two seats are one to who sits there: no hop from one to the other for a hair's difference.
function Seats.IsSame(a: TSeat?, b: TSeat?): boolean
	if a == b then return true end
	if not a or not b or a.IsOnHead ~= b.IsOnHead or a.IsHung ~= b.IsHung then return false end
	return (a.At.Position - b.At.Position).Magnitude < 0.12 and a.At.LookVector:Dot(b.At.LookVector) > 0.98
end

return table.freeze(Seats)
