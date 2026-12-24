-- A square hole cut in the map's own rock wherever something breaks through it, on this client alone (boreHoles puts the
-- hole's model in it): every box of rock over the square is hidden and laid again round it, in its own material, so the
-- rock runs on to the hole's edge. The server's rock, and every ray and body, still meet it whole. A box may be cut by
-- several squares, and is made again as each opens or shuts. The rock must lie square to the world (a cave's roof slabs
-- and a map's ground cells all do); a leaning part is left alone. A cut is worked out by Plan, its strips made a few a frame
-- by Prepare, so that opening it only swaps them in.
local Workspace = game:GetService("Workspace")

local rockCut = {}

-- A strip of rock thinner than this is not laid.
local LEAST = 0.05
-- A box is over the square only past this much of it: two that share an edge do not overlap.
local HAIR = 0.02
-- A face is looked for this near the height asked.
local BESIDE = 4
-- A roof's rock hanging up to this much under the face it is cut into is cut with it: a roof of slabs is all steps.
local LOWER = 9
-- Where the rock round a roof's hole is higher than its face, a wall this thick shuts the gap beside it.
local WALL = 1.2
-- And is looked for this far apart along each side, just past it.
local ALONG = 2
-- However low it hangs, one this thin each way (a vine, a stalactite) is cut away with it.
local THIN = 8
-- A bigger one hanging lower still, this near the middle (of half the square), would hide the hole.
local HIDDEN = 0.35

export type TCut = {
	X: number,
	Z: number,
	Half: number,
	-- What it is cut through, and the face it is cut into (whose look the hole's own rock takes).
	Rock: { BasePart },
	Like: BasePart,
	-- That face's height.
	Face: number,
	IsOpen: boolean,
	-- The strips made for it ahead of its opening, by the box they are for: right only while that box's other cuts are what
	-- they were (its Version).
	Ready: { [BasePart]: { Version: number, Pieces: { BasePart } } },
	-- The gaps beside it up to higher rock, each what shuts it (its middle and size), and the walls while it is open.
	Gaps: { { At: Vector3, Size: Vector3 } },
	Walls: { BasePart },
}

-- A box of rock with squares cut out of it, and what is laid in its place.
type TRock = { Cuts: { TCut }, Pieces: { BasePart }, Version: number }
-- A box square to the world, as the cuts read it.
type TBox = { Part: BasePart, Low: Vector3, High: Vector3 }
-- x from, x to, z from, z to.
type TRect = { number }

local rocks: { [BasePart]: TRock } = {}
-- Each folder's boxes, read once: what a map is built of never moves.
local boxes: { [Instance]: { TBox } } = {}
local folder: Folder? = nil

local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "RockCuts"
	made.Parent = Workspace
	folder = made
	return made
end

-- Half its size along the world's axes, nil for one that leans.
local function halfOf(part: BasePart): Vector3?
	local frame, size = part.CFrame, part.Size
	local right, up, back = frame.XVector, frame.YVector, frame.ZVector
	for _, axis in { right, up, back } do
		if math.max(math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)) < 0.9999 then return nil end
	end
	return Vector3.new(
		math.abs(right.X) * size.X + math.abs(up.X) * size.Y + math.abs(back.X) * size.Z,
		math.abs(right.Y) * size.X + math.abs(up.Y) * size.Y + math.abs(back.Y) * size.Z,
		math.abs(right.Z) * size.X + math.abs(up.Z) * size.Y + math.abs(back.Z) * size.Z
	) / 2
end

local function boxesOf(rockFolder: Instance): { TBox }
	local found = boxes[rockFolder]
	if found then return found end
	-- A map gone by takes its list with it.
	for old in boxes do
		if not old.Parent then boxes[old] = nil end
	end
	local list: { TBox } = {}
	for _, part in rockFolder:GetDescendants() do
		if not part:IsA("BasePart") or part.Transparency >= 1 then continue end
		local half = halfOf(part)
		if half then table.insert(list, { Part = part, Low = part.Position - half, High = part.Position + half }) end
	end
	boxes[rockFolder] = list
	return list
end

-- What the ground of `arena` is made of, for a floor's cut: its own, and what stands in for it over the map's kept shafts.
function rockCut.GroundsOf(arena: Instance): { Instance }
	local grounds: { Instance } = {}
	for _, name in { "Island", "Bores" } do
		local ground = arena:FindFirstChild(name)
		if ground then table.insert(grounds, ground) end
	end
	return grounds
end

local function isOver(box: TBox, x: number, z: number, reach: number): boolean
	local low, high = box.Low, box.High
	return low.X < x + reach - HAIR
		and high.X > x - reach + HAIR
		and low.Z < z + reach - HAIR
		and high.Z > z - reach + HAIR
end

-- `rect` less `cut`'s square, added to `out`.
local function subtract(rect: TRect, cut: TCut, out: { TRect })
	local x0, x1, z0, z1 = rect[1], rect[2], rect[3], rect[4]
	local a0, a1 = math.max(x0, cut.X - cut.Half), math.min(x1, cut.X + cut.Half)
	local b0, b1 = math.max(z0, cut.Z - cut.Half), math.min(z1, cut.Z + cut.Half)
	if a1 - a0 <= HAIR or b1 - b0 <= HAIR then
		table.insert(out, rect)
		return
	end
	if a0 - x0 > LEAST then table.insert(out, { x0, a0, z0, z1 }) end
	if x1 - a1 > LEAST then table.insert(out, { a1, x1, z0, z1 }) end
	if b0 - z0 > LEAST then table.insert(out, { a0, a1, z0, b0 }) end
	if z1 - b1 > LEAST then table.insert(out, { a0, a1, b1, z1 }) end
end

-- A copy of the map's rock as this client's own: seen, and in nothing's way.
local function dress(piece: BasePart)
	piece.LocalTransparencyModifier = 0
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
end

-- What is left of `part` with `cuts` out of it, not in the world yet.
local function stripsOf(part: BasePart, half: Vector3, cuts: { TCut }): { BasePart }
	local at = part.Position
	local rects: { TRect } = { { at.X - half.X, at.X + half.X, at.Z - half.Z, at.Z + half.Z } }
	for _, cut in cuts do
		local left: { TRect } = {}
		for _, rect in rects do
			subtract(rect, cut, left)
		end
		rects = left
	end
	local turn = part.CFrame.Rotation
	local pieces: { BasePart } = table.create(#rects)
	for index, rect in rects do
		-- Its own axes kept, which its material's studs lie along.
		local own = turn:VectorToObjectSpace(Vector3.new(rect[2] - rect[1], half.Y * 2, rect[4] - rect[3]))
		local piece = part:Clone()
		piece.Size = Vector3.new(math.abs(own.X), math.abs(own.Y), math.abs(own.Z))
		piece.CFrame = CFrame.new((rect[1] + rect[2]) / 2, at.Y, (rect[3] + rect[4]) / 2) * turn
		dress(piece)
		pieces[index] = piece
	end
	return pieces
end

local function drop(pieces: { BasePart })
	for _, piece in pieces do
		piece:Destroy()
	end
	table.clear(pieces)
end

-- `part` laid again as its cuts leave it, with `made` where that was made ahead: whole with none.
local function lay(part: BasePart, rock: TRock, made: { BasePart }?)
	drop(rock.Pieces)
	rock.Version += 1
	local half = halfOf(part)
	if #rock.Cuts == 0 or not half then
		part.LocalTransparencyModifier = 0
		return
	end

	rock.Pieces = made or stripsOf(part, half, rock.Cuts)
	for _, piece in rock.Pieces do
		piece.Parent = folderOf()
	end
	part.LocalTransparencyModifier = 1
end

local function rockOf(part: BasePart): TRock
	local rock = rocks[part]
	if not rock then
		rock = { Cuts = {}, Pieces = {}, Version = 0 }
		rocks[part] = rock
	end
	return rock
end

-- Whether `box` hangs so far under a roof's `face` that it is left whole.
local function isLeft(box: TBox, face: number): boolean
	if box.Low.Y >= face - LOWER then return false end
	return box.High.X - box.Low.X > THIN or box.High.Z - box.Low.Z > THIN
end

-- The gaps round a roof's square at `face`, where the rock just past a side is higher: `near` is what is over or beside it.
local function gapsOf(near: { TBox }, at: Vector3, half: number, face: number): { { At: Vector3, Size: Vector3 } }
	local gaps = {}
	for side = 0, 3 do
		local isX, sign = side % 2 == 0, if side < 2 then 1 else -1
		local top = face
		for along = -half, half, ALONG do
			local past = (half + 0.1) * sign
			local x, z = at.X + (if isX then past else along), at.Z + (if isX then along else past)
			local lowest = math.huge
			for _, box in near do
				if isOver(box, x, z, 0.05) then lowest = math.min(lowest, box.Low.Y) end
			end
			if lowest < math.huge then top = math.max(top, lowest) end
		end
		if top - face <= LEAST then continue end
		-- A little up into the rock over it, and a hair over the face: it is hidden wherever the rock beside it is as low.
		local high = top - face + 0.5
		local out = (half + WALL / 2) * sign
		local long = half * 2 + WALL * 2
		table.insert(gaps, {
			At = Vector3.new(at.X + (if isX then out else 0), face + HAIR + high / 2, at.Z + (if isX then 0 else out)),
			Size = if isX then Vector3.new(WALL, high, long) else Vector3.new(long, high, WALL),
		})
	end
	return gaps
end

-- The cut `half` studs each way of `at` into the rock of `folders`, `deep` studs into its face: a roof's (from under it)
-- or a floor's. `at` is on that face, or near it. A roof's steps are cut through and walled up beside it; rock that hangs
-- much lower still is left whole, and the hole is cut in behind it: nil where that would hide most of it, or where there is no
-- rock at `at`. Nothing is cut until Open.
function rockCut.Plan(folders: { Instance }, at: Vector3, half: number, deep: number, isRoof: boolean): TCut?
	local over: { TBox }, near: { TBox } = {}, {}
	local face, like = if isRoof then math.huge else -math.huge, nil :: BasePart?
	for _, rockFolder in folders do
		for _, box in boxesOf(rockFolder) do
			if not isOver(box, at.X, at.Z, half + 1) then continue end
			table.insert(near, box)
			if not isOver(box, at.X, at.Z, half) then continue end
			table.insert(over, box)
			-- The face over (or under) its middle.
			if not isOver(box, at.X, at.Z, 0.05) then continue end
			local height = if isRoof then box.Low.Y else box.High.Y
			if math.abs(height - at.Y) > BESIDE then continue end
			if (isRoof and height < face) or (not isRoof and height > face) then
				face, like = height, box.Part
			end
		end
	end
	if not like then return nil end
	if isRoof then
		for _, box in over do
			if isLeft(box, face) and isOver(box, at.X, at.Z, half * HIDDEN) then return nil end
		end
	end

	-- Whatever stands in the shaft, and what hangs (or lies) a little past its face over a part of the square.
	local from, to = if isRoof then -math.huge else face - deep, if isRoof then face + deep else face + 0.5
	local rock: { BasePart } = {}
	for _, box in over do
		if isRoof and isLeft(box, face) then continue end
		if box.High.Y > from + HAIR and box.Low.Y < to - HAIR then table.insert(rock, box.Part) end
	end
	return {
		X = at.X,
		Z = at.Z,
		Half = half,
		Rock = rock,
		Like = like,
		Face = face,
		IsOpen = false,
		Ready = {},
		Gaps = if isRoof then gapsOf(near, at, half, face) else {},
		Walls = {},
	}
end

-- Makes the strips of up to `most` boxes of an unopened cut. Whether all of them are made.
function rockCut.Prepare(cut: TCut, most: number): boolean
	if cut.IsOpen then return true end
	for _, part in cut.Rock do
		local rock = rockOf(part)
		local ready = cut.Ready[part]
		if ready and ready.Version == rock.Version then continue end
		if most <= 0 then return false end
		most -= 1
		if ready then drop(ready.Pieces) end
		local half = halfOf(part)
		local cuts = table.clone(rock.Cuts)
		table.insert(cuts, cut)
		cut.Ready[part] = { Version = rock.Version, Pieces = if half then stripsOf(part, half, cuts) else {} }
	end
	return true
end

function rockCut.Open(cut: TCut)
	if cut.IsOpen then return end
	cut.IsOpen = true
	for _, part in cut.Rock do
		local rock = rockOf(part)
		local ready = cut.Ready[part]
		local made = nil
		if ready and ready.Version == rock.Version then
			made = ready.Pieces
		elseif ready then
			drop(ready.Pieces)
		end
		table.insert(rock.Cuts, cut)
		lay(part, rock, made)
	end
	table.clear(cut.Ready)
	for index, gap in cut.Gaps do
		local wall = cut.Like:Clone()
		wall.Name = "CutWall"
		wall.Size = gap.Size
		wall.CFrame = CFrame.new(gap.At)
		dress(wall)
		wall.Parent = folderOf()
		cut.Walls[index] = wall
	end
end

-- The rock whole again there, and what was made ahead for it gone.
function rockCut.Shut(cut: TCut)
	for _, ready in cut.Ready do
		drop(ready.Pieces)
	end
	table.clear(cut.Ready)
	if not cut.IsOpen then return end
	cut.IsOpen = false
	drop(cut.Walls)
	for _, part in cut.Rock do
		local rock = rockOf(part)
		local index = table.find(rock.Cuts, cut)
		if not index then continue end
		table.remove(rock.Cuts, index)
		lay(part, rock)
	end
end

return rockCut
