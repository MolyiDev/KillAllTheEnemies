--!strict
-- The Giant Slime's eyes seated on its skin. The skin under them hangs on up to four bones a corner (the feet, the sides,
-- the crown, the mouth, the cheeks), so an eye that rides any one of those comes off it, or sinks into it, as the body
-- squashes, turns or opens its mouth. So each frame, once every other bone is known, the skin itself is worked out where the
-- eye is (slimePoses.Skin: the mesh's own corners and their bones) and the eye is laid on it: as deep as it sits at rest,
-- square to it, its upper and lower edge bent after it. giantSlimeMotion says WHERE each eye looks from; this, how it lies
-- there. Space: the model's own (x its left, y up, z its front), at its own size. No engine object.
local slimePoses = require(script.Parent.slimePoses)

local giantSlimeFace = {}

local Skin = slimePoses.Skin
local COLUMNS, ROWS = Skin.Columns, Skin.Rows
local FIRST, STEP = math.rad(Skin.First), math.rad(Skin.Step)

local Tune = table.freeze({
	-- Its face turns round it, so the skin under a place rested somewhere else: looked for this often, on this row.
	LOOKS = 3,
	LOOK_ROW = 5,
	-- How far to each side of its middle the skin's way across is read (radians round it).
	ASIDE = math.rad(8),
	-- Less than this left of the skin's way across and the body's put together (2 where they agree): it is folded there.
	FOLDED = 1.2,
	-- The skin's way up is read over this share of the eye; the slope at an edge, over this share.
	CHORD = 0.8,
	SLOPE = 0.28,
	-- The most an edge is bent after the skin (studs, radians).
	BEND = 1.1,
	TILT = 0.9,
	-- The lowest row of the skin its lower edge may reach, its mouth shut and wide open: over the mouth, never on it.
	FLOOR_SHUT = 3.1,
	FLOOR_WIDE = 4.1,
})

-- Every bone the skin hangs on, a parent before its own.
local NAMES, PARENTS, JOINTS = {} :: { string }, {} :: { number }, {} :: { Vector3 }
local indexOf: { [string]: number } = {}
for index, bone in Skin.Bones do
	NAMES[index], JOINTS[index] = bone.Name, bone.Joint
	PARENTS[index] = if bone.Parent then indexOf[bone.Parent] else 0
	indexOf[bone.Name] = index
end
local TOP, MID = indexOf.Top, indexOf.Mid

-- The skin's corners, a row after another: where each rests, and its bones and their shares laid end to end (FROM[corner]
-- to FROM[corner + 1] - 1).
local POINTS, FROM, BONES, SHARES = {} :: { Vector3 }, {} :: { number }, {} :: { number }, {} :: { number }
for index, each in Skin.Corners do
	POINTS[index], FROM[index] = each.At, #BONES + 1
	for bone, share in each.Bones do
		table.insert(BONES, indexOf[bone])
		table.insert(SHARES, share)
	end
end
FROM[#Skin.Corners + 1] = #BONES + 1

-- This frame: where each bone carries what rests on it, and the corners asked for so far.
local carried: { CFrame } = table.create(#NAMES, CFrame.identity)
local corners: { Vector3 } = table.create(#POINTS, Vector3.zero)
local askedAt: { number } = table.create(#POINTS, 0)
local frame = 0

local function carry(moves: { [string]: Vector3 }, turns: { [string]: Vector3 })
	frame += 1
	for index, name in NAMES do
		local joint, move, turn = JOINTS[index], moves[name] or Vector3.zero, turns[name]
		local angle = if turn then turn.Magnitude else 0
		local own = if angle > 1e-4
			then CFrame.new(joint + move) * CFrame.fromAxisAngle(turn / angle, angle) * CFrame.new(-joint)
			else CFrame.new(move)
		local parent = PARENTS[index]
		carried[index] = if parent > 0 then carried[parent] * own else own
	end
end

local function cornerAt(row: number, column: number): Vector3
	local index = (row - 1) * COLUMNS + column
	if askedAt[index] == frame then return corners[index] end
	local rest, at = POINTS[index], Vector3.zero
	for k = FROM[index], FROM[index + 1] - 1 do
		at += (carried[BONES[k]] * rest) * SHARES[k]
	end
	corners[index], askedAt[index] = at, frame
	return at
end

-- The skin on `row` where it rests `round` it (radians, 0 its front).
local function skinAt(row: number, round: number): Vector3
	local place = math.clamp((round - FIRST) / STEP, 0, COLUMNS - 1.001)
	local column = math.floor(place)
	return cornerAt(row, column + 1):Lerp(cornerAt(row, column + 2), place - column)
end

-- The skin's own line up its height where an eye is, on the mesh's own flats: a place a row, and how far up it each is.
local line: { Vector3 } = table.create(ROWS, Vector3.zero)
local highs: { number } = table.create(ROWS, 0)

local function readLine(round: number)
	for row = 1, ROWS do
		local at = skinAt(row, round)
		line[row] = at
		highs[row] = if row > 1 then highs[row - 1] + math.max((at - line[row - 1]).Magnitude, 1e-3) else 0
	end
end

-- The row under `high` studs up the line, and how far on to the next; past its ends it runs straight on.
local function rowOf(high: number): (number, number)
	local row = 1
	while row < ROWS - 1 and highs[row + 1] <= high do
		row += 1
	end
	return row, (high - highs[row]) / (highs[row + 1] - highs[row])
end

local function along(high: number): Vector3
	local row, share = rowOf(high)
	return line[row]:Lerp(line[row + 1], share)
end

-- How far up the line the place nearest to `want` is.
local function nearestTo(want: Vector3): number
	local best, high = math.huge, 0
	for row = 1, ROWS - 1 do
		local from = line[row]
		local way = line[row + 1] - from
		local share = math.clamp((want - from):Dot(way) / math.max(way:Dot(way), 1e-6), 0, 1)
		local off = (from + way * share - want).Magnitude
		if off < best then
			best, high = off, highs[row] + (highs[row + 1] - highs[row]) * share
		end
	end
	return high
end

-- `far` up the line from a seat's middle: how far the skin there is off the seat's own flat, and how it slopes from it.
local function edgeOf(seat: CFrame, high: number, far: number, half: number): (number, number)
	local span = half * Tune.SLOPE
	local above, below = along(high + far + span) - seat.Position, along(high + far - span) - seat.Position
	local rise, out = seat.UpVector, seat.ZVector
	return (above + below):Dot(out) * 0.5, math.atan2((above - below):Dot(out), (above - below):Dot(rise))
end

-- The seat of an eye wanted at `want` whose lower edge is `low` over its middle and stays over row `floor`: where the skin
-- is nearest to it, X across it, Y up it, Z out of it; and how far up the line that is.
local function seatOf(want: Vector3, half: number, low: number, floor: number): (CFrame, number)
	local axis = carried[MID] * JOINTS[MID]
	local wanted = math.atan2(want.X - axis.X, want.Z - axis.Z)
	local round = wanted
	for _ = 1, Tune.LOOKS do
		local at = skinAt(Tune.LOOK_ROW, round)
		round += math.clamp(wanted - math.atan2(at.X - axis.X, at.Z - axis.Z), -STEP, STEP)
	end
	readLine(round)
	local under = math.floor(floor)
	local least = highs[under] + (highs[under + 1] - highs[under]) * (floor - under) - low
	local high = math.max(nearestTo(want), least)

	local reach = half * Tune.CHORD
	local rise = (along(high + reach) - along(high - reach)).Unit
	-- Half the skin's way across, half the body's: a fold pressed into it never turns an eye over.
	local row = rowOf(high)
	local body = Vector3.new(math.cos(wanted), 0, -math.sin(wanted))
	local across = (skinAt(row, round + Tune.ASIDE) - skinAt(row, round - Tune.ASIDE)).Unit + body
	if across.Magnitude < Tune.FOLDED then across = body end
	across = (across - rise * across:Dot(rise)).Unit
	return CFrame.fromMatrix(along(high), across, rise, across:Cross(rise)), high
end

-- Each eye's seat at rest, what every other is measured from: at rest nothing moves.
type TRest = { Back: CFrame, Up: number, UpTilt: number, Low: number, LowTilt: number }
local RESTS: { TRest } = {}
carry({}, {})
for index, eye in Skin.Eyes do
	local seat, high = seatOf(eye.At, eye.Half, -eye.Half, 1)
	local up, upTilt = edgeOf(seat, high, eye.Half, eye.Half)
	local low, lowTilt = edgeOf(seat, high, -eye.Half, eye.Half)
	RESTS[index] = { Back = seat:Inverse(), Up = up, UpTilt = upTilt, Low = low, LowTilt = lowTilt }
end

-- One edge of an eye: moved `along` the eye as it shuts and `off` it after the skin, turned by `tilt` about its own width
-- where it is (`edge`, at rest), not about its bone's joint.
local function layEdge(
	moves: { [string]: Vector3 },
	turns: { [string]: Vector3 },
	bone: string,
	edge: Vector3,
	across: Vector3,
	move: Vector3,
	tilt: number
)
	local turn = math.clamp(tilt, -Tune.TILT, Tune.TILT)
	local arm = edge - Skin.Joints[bone]
	moves[bone] = move + arm - CFrame.fromAxisAngle(across, turn) * arm
	turns[bone] = across * turn
end

-- Lays both eyes on the skin the rest of the bones make, squeezed this far (0 open, 1 shut), over a mouth `open` this far.
-- Reads and writes the moves and turns giantSlimeMotion keeps: called last.
function giantSlimeFace.Seat(moves: { [string]: Vector3 }, turns: { [string]: Vector3 }, squeeze: number, open: number)
	carry(moves, turns)
	local top = carried[TOP]
	local toTop = top:Inverse()
	local floor = Tune.FLOOR_SHUT + (Tune.FLOOR_WIDE - Tune.FLOOR_SHUT) * math.clamp(open, 0, 1)
	for index, eye in Skin.Eyes do
		local rest, joint = RESTS[index], Skin.Joints[eye.Name]
		local half, upBy, lowBy = eye.Half, -eye.UpBy * squeeze, eye.LowBy * squeeze
		local want = top * (eye.At + (moves[eye.Name] or Vector3.zero))
		local seat, high = seatOf(want, half, lowBy - half, floor)
		local own = CFrame.new(-joint) * toTop * seat * rest.Back * CFrame.new(joint)
		local axis, angle = own:ToAxisAngle()
		moves[eye.Name], turns[eye.Name] = own.Position, axis * angle

		local up, upTilt = edgeOf(seat, high, half + upBy, half)
		local low, lowTilt = edgeOf(seat, high, lowBy - half, half)
		local upMove = eye.High * upBy + eye.Out * math.clamp(up - rest.Up, -Tune.BEND, Tune.BEND)
		local lowMove = eye.High * lowBy + eye.Out * math.clamp(low - rest.Low, -Tune.BEND, Tune.BEND)
		layEdge(moves, turns, eye.Up, eye.At + eye.High * half, eye.Across, upMove, upTilt - rest.UpTilt)
		layEdge(moves, turns, eye.Low, eye.At - eye.High * half, eye.Across, lowMove, lowTilt - rest.LowTilt)
	end
end

return giantSlimeFace
