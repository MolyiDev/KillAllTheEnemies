-- A scene camera kept out of the ground and the rock, on ground nobody chose (the tutorial's one pod lands by the
-- player, wherever that is: the user saw its scene from under the floor, 2026-12-21). An eye is lifted off the floor
-- under it and brought in before what stands between it and what it looks at; a whole move is planned before it is
-- played (Plan): the side it is flown on the one with the least in its way, and its corrections smoothed over it, so the
-- lens never jumps at a rock it passes. The map's scenery no ray meets (CanQuery off: the bones, the dead trees, the
-- cactus) stood before a lens unseen by any of it: its boxes are read once and met by hand, never made queryable.
-- A plain module: Escape's shots ask it.
local Workspace = game:GetService("Workspace")

local Eyes = {}

local Tune = table.freeze({
	-- Studs of air under an eye, and between it and the rock it is brought in before.
	FLOOR = 1.3,
	ROCK = 1.2,
	-- An eye is never brought nearer what it looks at than this, and looks past what stands this near that.
	NEAREST = 5,
	NEAR_LOOK = 2.5,
	-- The floor under an eye is looked for from this far over the higher of it and what it looks at, this far down.
	UP = 3,
	DOWN = 60,
	-- A ray goes on through up to this many parts nobody sees (or that the scene is about).
	PASSES = 14,
	-- What a point hidden from the lens at one of a move's moments counts, against a stud of correction, and each line
	-- of the frame's middle met near the lens (Crowd).
	HIDDEN = 1.5,
	CROWD = 1.2,
	-- A point this near a part's box is in it (IsBuried).
	BURIED = 0.4,
	-- Near the lens: this share of the way to what it looks at, this far at most.
	NEAR_SHARE = 0.4,
	NEAR_MOST = 9,
	-- The scenery: parts no longer than this (past it they are bands of the ground and the T-Rex's heap), kept by the
	-- squares of the floor they stand over, this wide.
	LONGEST = 10,
	SQUARE = 8,
	-- The moments of a move it is planned on.
	SAMPLES = 16,
})

-- Lines through the middle of a lens' frame, a stud out.
local FRAME: { Vector3 } = {}
for _, y in { 0.28, -0.05 } do
	for x = -0.5, 0.5, 0.25 do
		table.insert(FRAME, Vector3.new(x, y, -1))
	end
end
-- What stands in the arena and is no scenery: the walls and posts nobody sees, the tutorial's crystals (rays meet them).
local NO_SCENERY = table.freeze({ Blockers = true, Caps = true, Posts = true, TutorialField = true })
-- A square's place in the scenery: its X times this and its Z.
local ROW = 4096
-- A square with nothing on it: no table made for each one a line crosses.
local NOTHING: { any } = table.freeze({})

-- `Except`: what a scene is about, looked at and never in its own way.
-- `Boxes`: what no ray meets and still fills a lens (the T-Rex's remains).
export type TBox = { Frame: CFrame, Size: Vector3 }
-- A piece of scenery, `Reach` from its middle to a corner; and all of it, by square.
type TPiece = { Frame: CFrame, Size: Vector3, Reach: number }
export type TScenery = { [number]: { TPiece } }
export type TWorld = {
	World: WorldRoot,
	Params: RaycastParams,
	-- The same map for what a point is in.
	Room: OverlapParams,
	Except: Instance?,
	Boxes: { TBox },
	-- Nil for a look that goes through it.
	Scenery: TScenery?,
}
export type TShot = (u: number, side: number) -> (Vector3, Vector3)
-- A move planned: the side it is flown on, each sampled moment's correction of its eye, and how much was in its way.
export type TPlan = { Side: number, Offsets: { Vector3 }, Cost: number }

-- The scenery of the last map asked for: read once.
local sceneryOf: Instance? = nil
local sceneryRead: TScenery = {}

-- The scenery of `map` by square.
local function readScenery(map: Instance): TScenery
	if sceneryOf == map then return sceneryRead end
	local scenery: TScenery = {}
	for _, child in map:GetChildren() do
		if NO_SCENERY[child.Name] then continue end
		for _, part in child:GetDescendants() do
			if not part:IsA("BasePart") or part.CanQuery or part.Transparency >= 1 then continue end
			local size = part.Size
			if math.max(size.X, size.Y, size.Z) > Tune.LONGEST then continue end
			local reach = size.Magnitude / 2
			local piece = { Frame = part.CFrame, Size = size, Reach = reach }
			local at = piece.Frame.Position
			for x = (at.X - reach) // Tune.SQUARE, (at.X + reach) // Tune.SQUARE do
				for z = (at.Z - reach) // Tune.SQUARE, (at.Z + reach) // Tune.SQUARE do
					local key = x * ROW + z
					local square = scenery[key]
					if not square then
						square = {}
						scenery[key] = square
					end
					table.insert(square, piece)
				end
			end
		end
	end
	sceneryOf, sceneryRead = map, scenery

	return scenery
end

-- The map's scenery read ahead of the scene that asks for it.
function Eyes.Warm()
	local map = Workspace:FindFirstChild("Arena")
	if map then readScenery(map) end
end

-- The map `arena` of `world` (the match's own when not given), `except` seen through, `boxes` in the way.
function Eyes.On(world: WorldRoot?, arena: Instance?, except: Instance?, boxes: { TBox }?): TWorld
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local map = arena or Workspace:FindFirstChild("Arena")
	params.FilterDescendantsInstances = if map then { map } else {}
	local room = OverlapParams.new()
	room.FilterType = Enum.RaycastFilterType.Include
	room.FilterDescendantsInstances = params.FilterDescendantsInstances
	return {
		World = world or Workspace,
		Params = params,
		Room = room,
		Except = except,
		Boxes = boxes or {},
		Scenery = if map then readScenery(map) else nil,
	}
end

-- How far along `way` (its whole length `reach`, a unit vector) from `from` a box is entered, nil if it is not; from in
-- it already, nil, or 0 with `isSolid`.
local function intoBox(
	frame: CFrame,
	size: Vector3,
	from: Vector3,
	unit: Vector3,
	reach: number,
	isSolid: boolean
): number?
	local at, way, half = frame:PointToObjectSpace(from), frame:VectorToObjectSpace(unit), size / 2
	-- A line along a face is never divided by 0.
	way = Vector3.new(
		if math.abs(way.X) < 1e-6 then 1e-6 else way.X,
		if math.abs(way.Y) < 1e-6 then 1e-6 else way.Y,
		if math.abs(way.Z) < 1e-6 then 1e-6 else way.Z
	)
	local one, other = (-half - at) / way, (half - at) / way
	local near, far = one:Min(other), one:Max(other)
	local enter, leave = math.max(near.X, near.Y, near.Z), math.min(far.X, far.Y, far.Z)
	if isSolid and leave >= 0 then enter = math.max(enter, 0) end
	return if enter <= leave and enter >= 0 and enter <= reach then enter else nil
end

-- How far from `from` along `unit` the first piece of the scenery is met within `reach`, nil with none.
local function intoScenery(scenery: TScenery, from: Vector3, unit: Vector3, reach: number): number?
	-- From square to square under the line.
	local wide = Tune.SQUARE
	local x, z = from.X // wide, from.Z // wide
	local stepX, stepZ = if unit.X > 0 then 1 else -1, if unit.Z > 0 then 1 else -1
	local isAlongX, isAlongZ = math.abs(unit.X) > 1e-6, math.abs(unit.Z) > 1e-6
	local nextX = if isAlongX then ((x + math.max(stepX, 0)) * wide - from.X) / unit.X else math.huge
	local nextZ = if isAlongZ then ((z + math.max(stepZ, 0)) * wide - from.Z) / unit.Z else math.huge
	local found: number? = nil
	local gone = 0
	while gone <= reach do
		for _, piece in scenery[x * ROW + z] or NOTHING do
			-- Its ball first: most are nowhere near the line.
			local to = piece.Frame.Position - from
			local off = to - unit * math.clamp(to:Dot(unit), 0, reach)
			if off:Dot(off) > piece.Reach * piece.Reach then continue end
			local into = intoBox(piece.Frame, piece.Size, from, unit, reach, true)
			if into then
				reach, found = into, into
			end
		end
		if nextX < nextZ then
			gone = nextX
			nextX += wide / math.abs(unit.X)
			x += stepX
		else
			gone = nextZ
			nextZ += if isAlongZ then wide / math.abs(unit.Z) else 0
			z += stepZ
		end
	end

	return found
end

-- Where the first thing that can be seen from `from` along `way` (its whole length) stands: the ground, the rock and the
-- crystals, the boxes, and the scenery unless `isGround`.
local function seen(on: TWorld, from: Vector3, way: Vector3, isGround: boolean?): Vector3?
	local unit = way.Unit
	local length = way.Magnitude
	local gone = 0
	local found: number? = nil
	for _ = 1, Tune.PASSES do
		if gone >= length then break end
		local hit = on.World:Raycast(from + unit * gone, unit * (length - gone), on.Params)
		if not hit then break end
		gone += hit.Distance
		local thing = hit.Instance
		if thing.Transparency < 1 and not (on.Except and thing:IsDescendantOf(on.Except)) then
			found = gone
			break
		end
		gone += 0.02
	end
	for _, box in on.Boxes do
		local into = intoBox(box.Frame, box.Size, from, unit, found or length, false)
		if into then found = into end
	end
	local scenery = on.Scenery
	if scenery and not isGround then found = intoScenery(scenery, from, unit, found or length) or found end
	return if found then from + unit * found else nil
end

-- Whether `eye` is in one of its boxes.
function Eyes.IsIn(on: TWorld, eye: Vector3): boolean
	for _, box in on.Boxes do
		local at, half = box.Frame:PointToObjectSpace(eye), box.Size / 2
		if math.abs(at.X) <= half.X and math.abs(at.Y) <= half.Y and math.abs(at.Z) <= half.Z then return true end
	end
	return false
end

-- Whether `at` is in the rock or a crystal (a line from in one never meets it).
function Eyes.IsBuried(on: TWorld, at: Vector3): boolean
	for _, part in on.World:GetPartBoundsInRadius(at, Tune.BURIED, on.Room) do
		if part.Transparency < 1 and not (on.Except and part:IsDescendantOf(on.Except)) then return true end
	end
	return false
end

-- Whether something stands between `eye` and `at`.
function Eyes.IsBlocked(on: TWorld, eye: Vector3, at: Vector3): boolean
	return (at - eye).Magnitude > 1e-3 and seen(on, eye, at - eye) ~= nil
end

-- How many lines through the middle of the frame of a lens at `eye` looking at `look` are met right before it.
function Eyes.Crowd(on: TWorld, eye: Vector3, look: Vector3): number
	local lens = CFrame.lookAt(eye, look)
	local near = math.min((look - eye).Magnitude * Tune.NEAR_SHARE, Tune.NEAR_MOST)
	local count = 0
	for _, line in FRAME do
		if Eyes.IsBlocked(on, eye, lens * (line * near)) then
			count += 1
		end
	end
	return count
end

-- The height of the ground under `from`, nil with nothing.
function Eyes.Floor(on: TWorld, from: Vector3): number?
	local hit = seen(on, from, Vector3.new(0, -Tune.DOWN, 0), true)
	return if hit then hit.Y else nil
end

-- `eye` lifted off the floor under it, looked for from `from` when that is higher: an eye under the floor finds none
-- beneath it.
function Eyes.Lift(on: TWorld, eye: Vector3, from: number): Vector3
	local top = math.max(eye.Y, from) + Tune.UP
	local floor = seen(on, Vector3.new(eye.X, top, eye.Z), Vector3.new(0, -Tune.DOWN, 0), true)
	if not floor or eye.Y >= floor.Y + Tune.FLOOR then return eye end
	return Vector3.new(eye.X, floor.Y + Tune.FLOOR, eye.Z)
end

-- `eye` looking at `look`, brought out of the ground and in before what stands between them, no nearer than `nearest`
-- (NEAREST when not given).
function Eyes.Clear(on: TWorld, eye: Vector3, look: Vector3, nearest: number?): Vector3
	local least = nearest or Tune.NEAREST
	local from = math.min(Tune.NEAR_LOOK, least / 2)
	-- From the subject out: whatever is met first, the eye stands before it.
	local way = eye - look
	local length = way.Magnitude
	if length > least then
		local unit = way / length
		local hit = seen(on, look + unit * from, unit * (length - from + Tune.ROCK))
		if hit then
			local reach = math.max((hit - look).Magnitude - Tune.ROCK, least)
			eye = look + unit * math.min(reach, length)
		end
	end
	return Eyes.Lift(on, eye, look.Y)
end

-- The move `shot` (its eye and look at `u`, 0 to 1, flown on a side) planned over the ground: the first of `sides` with
-- nothing in its way, else the one with the least. `points`: more of what it is of (a door's corners, who goes in):
-- each hidden from the lens counts against a side, as does what fills its frame from right before it. `pause` is called
-- between two moments, for a plan made over several frames.
function Eyes.Plan(on: TWorld, shot: TShot, sides: { number }, points: { Vector3 }?, pause: (() -> ())?): TPlan
	local best: TPlan? = nil
	local count = Tune.SAMPLES
	for _, side in sides do
		local offsets = table.create(count + 1)
		local cost = 0
		for i = 0, count do
			if pause then pause() end
			local eye, look = shot(i / count, side)
			local clear = Eyes.Clear(on, eye, look)
			offsets[i + 1] = clear - eye
			cost += (clear - eye).Magnitude
			for _, point in points or NOTHING do
				if Eyes.IsBlocked(on, clear, point) then
					cost += Tune.HIDDEN
				end
			end
			-- Every other moment: a frame fills over several.
			if i % 2 == 0 then
				cost += Eyes.Crowd(on, clear, look) * Tune.CROWD
			end
		end
		if not best or cost < best.Cost - 1e-3 then best = { Side = side, Offsets = offsets, Cost = cost } end
		if cost < 0.5 then break end
	end
	local plan = best :: TPlan
	if plan.Cost <= 0 then return plan end
	-- Smoothed over the move, each moment's neighbours' share taken in, and what that put back in the rock taken out.
	local offsets = plan.Offsets
	for _ = 1, 3 do
		local was = table.clone(offsets)
		for i = 1, count + 1 do
			if pause then pause() end
			local mean = (was[math.max(i - 1, 1)] + was[i] * 2 + was[math.min(i + 1, count + 1)]) / 4
			local eye, look = shot((i - 1) / count, plan.Side)
			offsets[i] = Eyes.Clear(on, eye + mean, look) - eye
		end
	end
	return plan
end

-- `shot` as planned at `u`: its eye and what it looks at.
function Eyes.At(plan: TPlan, shot: TShot, u: number): (Vector3, Vector3)
	local eye, look = shot(u, plan.Side)
	local at = math.clamp(u, 0, 1) * Tune.SAMPLES
	local i = math.min(math.floor(at), Tune.SAMPLES - 1)
	eye += plan.Offsets[i + 1]:Lerp(plan.Offsets[i + 2], at - i)
	return eye, look
end

return Eyes
