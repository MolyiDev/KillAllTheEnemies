-- Where the lava is, for the server: what burns at a point now (the boxes each client draws, on the same clock), and floor
-- near one that never does. Pure: the field is the caller's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)

local Burn = DeepCore.Burn

-- Dry floor is looked for on rings this far apart out to FAR, SIDES a ring, the lava at least MARGIN off it, on floor no
-- more than STEP over or under what is asked for.
local RING, FAR, SIDES = 2, 44, 24
local MARGIN = 3
local STEP = 4
-- Rock on its way down lies this much past its own foot.
local SUNK_PAST = 2
local EVER = math.huge
-- The lava's boxes by the cells of this many studs they touch: a chest's look asks for thousands of points (IsNear).
local CELL = 16
local WIDE = 4096

-- A level of the Core's flood that is under, or about to be: the stage's clock it goes under at.
export type TLevels = { [number]: number }
-- The strips torn out or about to be, by their number.
export type TTorn = { [number]: { From: number, Until: number } }

type TCells = { [number]: { coreField.TBox } }
local cellsOf: { [coreField.TField]: TCells } = setmetatable({}, { __mode = "k" }) :: any

local function newCells(field: coreField.TField): TCells
	local cells: TCells = {}
	for _, box in field.Lava do
		for column = box.X0 // CELL, box.X1 // CELL do
			for row = box.Z0 // CELL, box.Z1 // CELL do
				local key = column * WIDE + row
				local list = cells[key]
				if list then
					table.insert(list, box)
				else
					cells[key] = { box }
				end
			end
		end
	end
	return cells
end

local Lava = {}

-- Whether the crust or the lava itself lies on top at (x, z): dark rock is ground.
local function isCrusted(field: coreField.TField, x: number, z: number, clock: number, lava: number): boolean
	local top = coreField.TopAt(field, x, z, clock)
	return top ~= nil and top > lava + Burn.CRUST
end

-- Whether feet at (x, y, z) are in lava at `clock`: the part of a box its front has crossed, no dark rock over it.
function Lava.IsHot(field: coreField.TField, x: number, y: number, z: number, clock: number): boolean
	-- A table read says no for nearly everybody.
	local lava = coreField.LavaAt(field, x, z, clock)
	if not lava or y > lava + Burn.OVER or y < lava - Burn.UNDER then return false end
	if isCrusted(field, x, z, clock, lava) then return false end
	for _, box in field.Lava do
		if x < box.X0 or x > box.X1 or z < box.Z0 or z > box.Z1 then continue end
		local x0, x1, z0, z1 = coreField.HotRect(box, clock)
		if x >= x0 and x <= x1 and z >= z0 and z <= z1 then return true end
	end
	return false
end

-- The same of the Core's flood, `levels` of it under or coming.
function Lava.IsFlooded(mapName: string, levels: TLevels, x: number, y: number, z: number, clock: number): boolean
	if next(levels) == nil then return false end
	local all = levels[DeepCore.FLOODS + 1]
	if all and clock >= all then
		-- Whatever floor there is, wherever it lies: only a body in the air is out of it.
		local floor = ArenaCore.GetFloorY(x, z, y + Burn.OVER)
		return floor == nil or y <= floor + Burn.OVER
	end
	for _, row in DeepCore.Floods(mapName) do
		local from = levels[row.Level]
		if not from or clock < from + row.At then continue end
		if x < row.X0 or x > row.X1 or z < row.Z0 or z > row.Z1 then continue end
		if y <= row.Y + Burn.OVER and y >= row.Y - Burn.UNDER then return true end
	end
	return false
end

-- The same of the strips torn out, `torn` by their number: from and until when each is lava.
function Lava.IsTorn(mapName: string, torn: TTorn, x: number, y: number, z: number, clock: number): boolean
	if next(torn) == nil then return false end
	local list = DeepCore.Tears(mapName)
	for number, when in torn do
		local tear = list[number]
		if not tear or clock < when.From or clock > when.Until or not DeepCore.IsOnTear(tear, x, z) then continue end
		if math.abs(y - tear.At.Y) <= Burn.UNDER and y <= tear.At.Y + Burn.OVER then return true end
	end
	return false
end

-- Seconds until (x, z) burns, by what lies there, has been told of and is torn: 0 in lava, math.huge for floor nothing takes.
function Lava.DryFor(
	field: coreField.TField,
	mapName: string,
	levels: TLevels,
	torn: TTorn,
	x: number,
	z: number,
	clock: number
): number
	local soonest = EVER
	local lava = coreField.LavaAt(field, x, z, EVER)
	if lava and not isCrusted(field, x, z, EVER, lava) then
		for _, box in field.Lava do
			if x < box.X0 or x > box.X1 or z < box.Z0 or z > box.Z1 then continue end
			soonest = math.min(soonest, coreField.FrontAt(box, x, z) - clock)
		end
	end
	if next(levels) ~= nil then
		local all = levels[DeepCore.FLOODS + 1]
		if all then soonest = math.min(soonest, all - clock) end
		for _, row in DeepCore.Floods(mapName) do
			local from = levels[row.Level]
			if not from or x < row.X0 or x > row.X1 or z < row.Z0 or z > row.Z1 then continue end
			soonest = math.min(soonest, from + row.At - clock)
		end
	end
	for number, when in torn do
		local tear = DeepCore.Tears(mapName)[number]
		if tear and clock <= when.Until and DeepCore.IsOnTear(tear, x, z) then
			soonest = math.min(soonest, when.From - clock)
		end
	end
	return math.max(soonest, 0)
end

-- Whether any lava comes within `radius` of (x, z), ever: what is set down on the map keeps off it from the start.
function Lava.IsNear(field: coreField.TField, x: number, z: number, radius: number): boolean
	local cells = cellsOf[field]
	if not cells then
		cells = newCells(field)
		cellsOf[field] = cells
	end
	for column = (x - radius) // CELL, (x + radius) // CELL do
		for row = (z - radius) // CELL, (z + radius) // CELL do
			local list = cells[column * WIDE + row]
			if not list then continue end
			for _, box in list do
				local dx = math.max(box.X0 - x, x - box.X1, 0)
				local dz = math.max(box.Z0 - z, z - box.Z1, 0)
				if dx * dx + dz * dz < radius * radius then return true end
			end
		end
	end
	return false
end

-- How high the floor at (x, z) is once the stage has come: the shelf's top, or the grid's floor nearest `near`.
function Lava.FloorAt(field: coreField.TField, x: number, z: number, near: number): number?
	local shelf = coreField.ShelfAt(field, x, z)
	if shelf then return shelf.Y end
	return ArenaCore.GetFloorY(x, z, near + STEP)
end

local function isUnderRock(field: coreField.TField, x: number, z: number): boolean
	for _, sunk in field.Sunk do
		if sunk.old then continue end
		local dx, dz = x - sunk.x, z - sunk.z
		local reach = sunk.r + SUNK_PAST
		if dx * dx + dz * dz < reach * reach then return true end
	end
	return false
end

-- The dry floor nearest `at` once the stage has come, and how far it is: nil with none in FAR. Off every other in `taken`
-- by `apart`, and nowhere `isUnder` says something is coming down.
function Lava.Dry(
	field: coreField.TField,
	at: Vector3,
	taken: { Vector3 }?,
	apart: number?,
	isUnder: ((x: number, z: number) -> boolean)?
): (Vector3?, number)
	-- Out of the pit onto its floor; a terrace over it (the cave's) has its own.
	local level = math.max(at.Y, field.Origin.Y)
	for reach = 0, FAR, RING do
		local sides = if reach == 0 then 1 else SIDES
		for side = 1, sides do
			local angle = side / sides * 2 * math.pi
			local x, z = at.X + math.cos(angle) * reach, at.Z + math.sin(angle) * reach
			if Lava.IsNear(field, x, z, MARGIN) or isUnderRock(field, x, z) then continue end
			if isUnder and isUnder(x, z) then continue end
			local y = Lava.FloorAt(field, x, z, level)
			if not y or math.abs(y - level) > STEP * 2 then continue end
			local spot = Vector3.new(x, y, z)
			local isFree = true
			for _, other in taken or {} do
				if (other - spot).Magnitude < (apart or 0) then
					isFree = false
					break
				end
			end
			if isFree then return spot, reach end
		end
	end
	return nil, EVER
end

-- When the lava gets to (x, z), nil where it never does or lay there before this stage.
function Lava.ComesAt(field: coreField.TField, x: number, z: number): number?
	for _, box in field.Lava do
		if x < box.X0 or x > box.X1 or z < box.Z0 or z > box.Z1 then continue end
		return if box.At <= 0 then nil else coreField.FrontAt(box, x, z)
	end
	return nil
end

return table.freeze(Lava)
