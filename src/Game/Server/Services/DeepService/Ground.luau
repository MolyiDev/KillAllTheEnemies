-- What the ground after wave 20 takes from the map and lays on it, on the server: the field file's `Hide` rows marked for it
-- (rock that sinks, and the unseen walls round it), its `Shelf` and its `Bed`, solid, what `Toppled` lies where it fell, the
-- feet of the living crystal's `Arches`, the pieces left of a block that was split (`Cut`), the floor broken into `Plates`, and
-- the stones that come up out of a flood (`Shade`). What is drawn of it is every client's
-- own (coreLava), found by where the map's parts stand, so nothing the clients look for is moved or destroyed: a part taken
-- away is only let through. All of it can be given back (Clear). It keeps nothing itself: its state is the caller's.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local coreTide = require(ReplicatedStorage.Shared.Utils.coreTide)

-- A row's part is found by its middle within this.
local NEAR = 0.02
-- The folder what is laid stands in, in the arena, where the grid's bake reads.
local FOLDER = "Deep"
local SHADE = "Shade"
local COURSE = "Course"
local PLATE = "Plate"
-- A plate jars, then comes up: this long after its `at` it is first at its rest (coreField.PlateMove). Each client carries its own
-- body on it; who is still in it so long after was not.
local PLATE_UP = 1.1
local PLATE_CARRIES = 0.6
-- Whatever height a body is at over ground that goes.
local ANY_HEIGHT = 500
-- Their boxes are read by the bake wherever they are, solid or not: taken out of the arena whole. No client looks for one.
local READ_WHOLE: { [string]: true } = { Ledges = true, Posts = true }

-- Something heavy comes down here, or the ground itself leaves: whoever is there must be off it by `At`. `Reach` is half its box, `Frame` its middle.
export type TFall = { At: number, Frame: CFrame, Reach: Vector3 }

type TDropped = { Part: BasePart, Parent: Instance?, CanCollide: boolean, CanQuery: boolean }
type TStep = { At: number, Do: () -> () }
export type TGround = {
	Dropped: { [string]: TDropped },
	Boxes: { [string]: BasePart },
	-- What this stage throws down.
	Falls: { TFall },
	-- Its plates as they stand up out of the floor: whoever is in one is stood on it.
	Rises: { TFall },
	-- What is still to happen, the soonest last.
	Steps: { TStep },
	Folder: Folder?,
}

local Ground = {}

function Ground.New(): TGround
	return { Dropped = {}, Boxes = {}, Falls = {}, Rises = {}, Steps = {}, Folder = nil }
end

local function rowKey(row: coreField.TRow): string
	return `{row.folder}/{row.parent}/{row.name}/{row.at[1]}/{row.at[2]}/{row.at[3]}`
end

local function boxKey(row: coreField.TRow): string
	return `{row.x}/{row.z}/{row.w}/{row.d}/{row.y}/{row.h}`
end

-- The arena's parts of `rows`, by the rows' keys. Read once a stage: the whole of the map's folders that rows name.
local function partsOf(arena: Instance, rows: { coreField.TRow }): { [string]: BasePart }
	local wanted: { [string]: { [string]: { coreField.TRow } } } = {}
	for _, row in rows do
		local byName = wanted[row.folder] or {}
		wanted[row.folder] = byName
		local name = `{row.parent}/{row.name}`
		byName[name] = byName[name] or {}
		table.insert(byName[name], row)
	end

	local found: { [string]: BasePart } = {}
	for folderName, byName in wanted do
		local folder = arena:FindFirstChild(folderName)
		if not folder then continue end
		for _, part in folder:GetDescendants() do
			if not part:IsA("BasePart") then continue end
			local parent = part.Parent
			local list = if parent then byName[`{parent.Name}/{part.Name}`] else nil
			if not list then continue end
			local at = part.CFrame.Position
			for _, row in list do
				local off = math.max(math.abs(row.at[1] - at.X), math.abs(row.at[2] - at.Y), math.abs(row.at[3] - at.Z))
				if off > NEAR then continue end
				found[rowKey(row)] = part
				break
			end
		end
	end
	return found
end

local function drop(ground: TGround, key: string, part: BasePart, folderName: string)
	if ground.Dropped[key] then return end
	ground.Dropped[key] = {
		Part = part,
		Parent = part.Parent,
		CanCollide = part.CanCollide,
		CanQuery = part.CanQuery,
	}
	if READ_WHOLE[folderName] then
		part.Parent = nil
		return
	end
	part.CanCollide = false
	part.CanQuery = false
end

local function giveBack(ground: TGround, key: string)
	local dropped = ground.Dropped[key]
	if not dropped then return end
	ground.Dropped[key] = nil
	local part = dropped.Part
	part.CanCollide = dropped.CanCollide
	part.CanQuery = dropped.CanQuery
	if part.Parent ~= dropped.Parent then part.Parent = dropped.Parent end
end

-- `box` stands from here on under `key`, unseen: what is seen there is the clients' own. In the map's `folderName`, or in
-- ours: the bake reads floor from ours and never from the roof's.
local function stand(ground: TGround, arena: Instance, key: string, box: BasePart, folderName: string?)
	local folder: Instance? = if folderName then arena:FindFirstChild(folderName) else ground.Folder
	if not folder then
		local made = Instance.new("Folder")
		made.Name = FOLDER
		made.Parent = arena
		ground.Folder = made
		folder = made
	end
	box.Anchored = true
	box.Transparency = 1
	box.CanTouch = false
	box.CastShadow = false
	box.Parent = folder
	ground.Boxes[key] = box
end

local function newBox(size: Vector3, frame: CFrame): Part
	local box = Instance.new("Part")
	box.Name = "Ground"
	box.Size = size
	box.CFrame = frame
	box.TopSurface = Enum.SurfaceType.Smooth
	box.BottomSurface = Enum.SurfaceType.Smooth
	return box
end

local function frameOf(numbers: { number }): CFrame
	return CFrame.new(table.unpack(numbers, 1, 12))
end

local function sizeOf(numbers: { number }): Vector3
	return Vector3.new(numbers[1], numbers[2], numbers[3])
end

-- When `key`'s moment of a later stage's `row` is on its clock (only later stages have what topples and what is split).
local function timeOf(row: coreField.TRow, key: string): number
	return if row.old then 0 else (row[key] or 0) + coreField.LATER
end

-- Makes `ground` what `raw` says (`field`: the same read), each thing at its own second of the stage's clock (Step), or all
-- of it at the first with `isAtOnce`. What an earlier stage took or laid and this one does not is put back at once.
-- `keepsStones`: it is the same ground again, whoever stands on a stone of it is let be.
-- Returns how many of the file's rows the map does not have: an older map than the file's.
function Ground.Plan(
	ground: TGround,
	raw: coreField.TRow,
	field: coreField.TField,
	isAtOnce: boolean,
	keepsStones: boolean?
): number
	table.clear(ground.Steps)
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return 0 end
	local steps = ground.Steps
	local function plan(at: number, act: () -> ())
		table.insert(steps, { At = if isAtOnce then 0 else at, Do = act })
	end

	local goneAt: { [string]: number } = {}
	for _, sunk in field.Sunk do
		goneAt[sunk.thing] = sunk.gone
	end
	local rows: { coreField.TRow } = {}
	local kept: { [string]: true } = {}
	for _, row in raw.Hide do
		if not row.server then continue end
		local key = rowKey(row)
		kept[key] = true
		if not ground.Dropped[key] then table.insert(rows, row) end
	end
	-- What topples or is lifted off is let through where it stood from the moment it goes.
	local toppled = raw.Toppled or {}
	local leaves: { [coreField.TRow]: number } = {}
	local goes = table.clone(toppled)
	for _, thing in raw.Lifted or {} do
		if not thing.stays then table.insert(goes, thing) end
	end
	for _, thing in goes do
		for _, row in thing.parts do
			local key = rowKey(row)
			if not kept[key] and not ground.Dropped[key] then
				leaves[row] = timeOf(thing, "at")
				table.insert(rows, row)
			end
			kept[key] = true
		end
	end
	for key in ground.Dropped do
		if not kept[key] then giveBack(ground, key) end
	end
	local missing = 0
	local parts = partsOf(arena, rows)
	for _, row in rows do
		local key = rowKey(row)
		local part = parts[key]
		if not part then
			missing += 1
			continue
		end
		plan(leaves[row] or (if row.old then 0 else goneAt[row.thing or ""] or 0), function()
			drop(ground, key, part, row.folder)
		end)
	end

	table.clear(kept)
	local function planBoxes(list: { coreField.TRow }, read: { coreField.TShelf })
		for i, row in list do
			local key = boxKey(row)
			kept[key] = true
			if ground.Boxes[key] then continue end
			plan(if row.old then 0 else read[i].At, function()
				local size = Vector3.new(row.w, row.h, row.d)
				stand(ground, arena, key, newBox(size, CFrame.new(row.x, row.y - row.h / 2, row.z)))
			end)
		end
	end
	planBoxes(raw.Shelf or {}, field.Shelf)
	planBoxes(raw.Bed or {}, field.Bed)

	-- A solid of `row` at `frame`, up at `at`.
	local function planSolid(key: string, at: number, size: Vector3, frame: CFrame, folderName: string?)
		kept[key] = true
		if ground.Boxes[key] then return end
		plan(at, function()
			stand(ground, arena, key, newBox(size, frame), folderName)
		end)
	end
	for i, row in raw.Cut or {} do
		-- Drawn alone: nothing walks or stands there.
		if row.solid == false then continue end
		planSolid(`Cut{i}/{row.at[1]}/{row.at[2]}/{row.at[3]}`, 0, sizeOf(row.size), frameOf(row.at), row.folder)
	end
	for i, row in raw.Arches or {} do
		for foot, solid in row.solid or {} do
			planSolid(
				`Arch{i}/{foot}/{solid.at[1]}/{solid.at[3]}`,
				timeOf(row, "at"),
				sizeOf(solid.size),
				frameOf(solid.at)
			)
		end
	end
	table.clear(ground.Rises)
	for i, row in raw.Plates or {} do
		local at, frame, size = timeOf(row, "at"), frameOf(row.rest), sizeOf(row.size)
		planSolid(`{PLATE}{i}/{row.rest[1]}/{row.rest[3]}`, if row.old then at else at + PLATE_UP, size, frame)
		if row.old or isAtOnce then continue end
		table.insert(ground.Rises, { At = at + PLATE_UP + PLATE_CARRIES, Frame = frame, Reach = size / 2 })
	end
	table.clear(ground.Falls)
	for _, row in raw.Clear or {} do
		if row.old then continue end
		table.insert(ground.Falls, {
			At = timeOf(row, "by"),
			Frame = CFrame.new(row.x, 0, row.z),
			Reach = Vector3.new(row.w / 2, ANY_HEIGHT, row.d / 2),
		})
	end
	for _, thing in toppled do
		local lands = timeOf(thing, "lands")
		local function fall(key: string, size: Vector3, frame: CFrame)
			planSolid(key, lands, size, frame)
			if not thing.old then table.insert(ground.Falls, { At = lands, Frame = frame, Reach = size / 2 }) end
		end
		if not thing.own then
			for i, solid in thing.solid do
				fall(`{thing.thing}/{i}`, sizeOf(solid.size), frameOf(solid.at))
			end
			continue
		end
		local rest = frameOf(thing.rest)
		for i, block in thing.blocks do
			fall(`{thing.thing}/{i}`, sizeOf(block.size), rest * frameOf(block.at))
		end
		for _, row in thing.parts do
			local key = `{thing.thing}/{rowKey(row)}`
			kept[key] = true
			local part = parts[rowKey(row)]
			if ground.Boxes[key] or not part then continue end
			-- Its own shape, where it came to rest: the map's own part stays for the clients to find.
			local frame = rest * part.CFrame
			if not thing.old then table.insert(ground.Falls, { At = lands, Frame = frame, Reach = part.Size / 2 }) end
			plan(lands, function()
				local copy = part:Clone()
				copy:ClearAllChildren()
				copy.Name = "Ground"
				copy.CanCollide = true
				copy.CanQuery = true
				copy.CFrame = frame
				stand(ground, arena, key, copy)
			end)
		end
	end
	for key, box in ground.Boxes do
		if kept[key] or (keepsStones and string.sub(key, 1, #COURSE) == COURSE) then continue end
		ground.Boxes[key] = nil
		box:Destroy()
	end

	table.sort(steps, function(a, b)
		return a.At > b.At
	end)
	return missing
end

-- The stones of the flood's `level` (`Shade`: `y` their foot, `yaw` in degrees) stand from now on: something to be behind.
-- They are up as long as the flood is (Sink), and never on the crowd's grid.
function Ground.Raise(ground: TGround, raw: coreField.TRow, level: number)
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return end
	for i, row in raw.Shade or {} do
		local key = `{SHADE}{i}`
		if row.level ~= level or ground.Boxes[key] then continue end
		local frame = CFrame.new(row.x, row.y + row.tall / 2, row.z) * CFrame.Angles(0, math.rad(row.yaw or 0), 0)
		stand(ground, arena, key, newBox(Vector3.new(row.wide, row.tall, row.thick), frame))
	end
end

function Ground.Sink(ground: TGround)
	for key, box in table.clone(ground.Boxes) do
		if string.sub(key, 1, #SHADE) ~= SHADE then continue end
		ground.Boxes[key] = nil
		box:Destroy()
	end
end

-- The platforms of a giant's fight, by their solids: up, and let through. One let through stays where it is, to come up again.
local function slabKey(slab: coreTide.TSlab): string
	local at = slab.Frame.Position
	return `{COURSE}{slab.Number}/{at.X}/{at.Z}`
end

function Ground.StandSlabs(ground: TGround, slabs: { coreTide.TSlab })
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return end
	for _, slab in slabs do
		local key = slabKey(slab)
		local box = ground.Boxes[key]
		if not box then
			box = newBox(slab.Size, slab.Frame)
			stand(ground, arena, key, box)
		end
		box.CanCollide = true
		box.CanQuery = true
	end
end

function Ground.DropSlabs(ground: TGround, slabs: { coreTide.TSlab })
	for _, slab in slabs do
		local box = ground.Boxes[slabKey(slab)]
		if not box then continue end
		box.CanCollide = false
		box.CanQuery = false
	end
end

-- The great plates are let through as a giant's lava takes the map, which is drawn over them, and stand again as its front has run
-- `far` from `center` (nil: down, all of them). The floor under them stays all the while. Those that came up are its `Rises`, for
-- whoever is in one.
function Ground.MovePlates(ground: TGround, center: Vector3, far: number?)
	for key, box in ground.Boxes do
		if string.sub(key, 1, #PLATE) ~= PLATE then continue end
		local half = box.Size / 2
		local out = ((box.CFrame.Position - center) * Vector3.new(1, 0, 1)).Magnitude + math.max(half.X, half.Z)
		local isUp = far ~= nil and out <= far
		if box.CanCollide == isUp or (far and not isUp) then continue end
		box.CanCollide = isUp
		box.CanQuery = isUp
		if isUp then table.insert(ground.Rises, { At = 0, Frame = box.CFrame, Reach = half }) end
	end
end

-- Whether (x, z) is over a plate that is let through.
function Ground.IsPlateDown(ground: TGround, x: number, z: number): boolean
	for key, box in ground.Boxes do
		if box.CanCollide or string.sub(key, 1, #PLATE) ~= PLATE then continue end
		local off = box.CFrame:PointToObjectSpace(Vector3.new(x, box.CFrame.Position.Y, z))
		if math.abs(off.X) <= box.Size.X / 2 and math.abs(off.Z) <= box.Size.Z / 2 then return true end
	end
	return false
end

-- What is due by `clock`.
function Ground.Step(ground: TGround, clock: number)
	local steps = ground.Steps
	while #steps > 0 and steps[#steps].At <= clock do
		local step = table.remove(steps) :: TStep
		step.Do()
	end
end

-- The map as it was. Whether there was anything to give back.
function Ground.Clear(ground: TGround): boolean
	table.clear(ground.Steps)
	table.clear(ground.Falls)
	table.clear(ground.Rises)
	local hadAny = next(ground.Dropped) ~= nil or next(ground.Boxes) ~= nil
	for key in table.clone(ground.Dropped) do
		giveBack(ground, key)
	end
	for _, box in ground.Boxes do
		box:Destroy()
	end
	table.clear(ground.Boxes)
	local folder = ground.Folder
	ground.Folder = nil
	if folder then folder:Destroy() end
	return hadAny
end

return table.freeze(Ground)
