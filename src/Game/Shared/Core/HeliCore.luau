-- The extraction aircraft's two scenes (HeliService, HeliController): it brings the squad in as a run starts and takes
-- whoever extracts out after a boss. Everything here is in the LANDING frame, the aircraft's FlightRoot parked on the
-- map's helipad (its `Landing` attachment): x to the aircraft's right, y up, -z out of its nose, so its ramp opens
-- toward +z and the pad's top is LANDING_HEIGHT under the origin. Both sides read it: the server stands each body where
-- its puppet's walk ends, and holds the match as long as the scene runs.
local HeliCore = {}

-- The FlightRoot sits this far over the ground its treads stand on (their lowest part, measured off the model).
HeliCore.LANDING_HEIGHT = 5.86
-- Real seconds each scene holds the match for: the client's timeline runs exactly this long.
HeliCore.ARRIVAL_SECONDS = 15.5
HeliCore.EXTRACTION_SECONDS = 27
-- A squad is at most this many; a fifth would take the first's slot over again, a step further out.
HeliCore.SLOTS = 4
-- An R6 body's root is this far over its feet.
HeliCore.ROOT_HEIGHT = 3

-- The cargo floor, and the ramp's top as heliRig lays it open (its extension part way out, its end on the pad):
-- where the corridor meets it, the last step on it, and the first off it onto the pad.
local FLOOR = -0.85
local GROUND = -HeliCore.LANDING_HEIGHT
HeliCore.FLOOR_Y = FLOOR
HeliCore.GROUND_Y = GROUND
local HINGE = Vector3.new(0, -0.83, 6.4)
local RAMP_FOOT = Vector3.new(0, -5.44, 17.2)
local OFF_RAMP = Vector3.new(0, GROUND, 19.6)
-- The ramp's end on the pad, where its dust comes off.
HeliCore.RAMP_END = Vector3.new(0, GROUND, 17.8)
-- The two files a squad walks the corridor and ramp in, and the rows they crouch or sit in.
local FILE_X = 1.25
local ROWS_Z = table.freeze({ -2.6, -5.4 })
-- The line the squad stands in off the ramp, and how far apart.
local LINE_Z = 25
local LINE_GAP = 4

-- Slot `index`'s place across a line of `count`, centred.
local function across(index: number, count: number): number
	local shown = math.min(count, HeliCore.SLOTS)
	local slot = (index - 1) % HeliCore.SLOTS + 1
	return (slot - (shown + 1) / 2) * LINE_GAP
end

-- Slot `index`'s file (-1 or 1) and row in the cabin; the first two nearest the ramp, so they go out first.
local function seat(index: number): (number, number)
	local slot = (index - 1) % HeliCore.SLOTS
	local file = if slot % 2 == 0 then -1 else 1
	return file, slot // 2 + 1
end

-- Where slot `index` of `count` crouches in the cabin before the arrival, and sits for the extraction (feet).
function HeliCore.Seat(index: number): Vector3
	local file, row = seat(index)
	return Vector3.new(file * FILE_X, FLOOR, ROWS_Z[row])
end

-- Where slot `index` of `count` stands once off the ramp (feet): the arrival's end, the extraction's start.
function HeliCore.Stand(index: number, count: number): Vector3
	local beyond = (index - 1) // HeliCore.SLOTS
	return Vector3.new(across(index, count), GROUND, LINE_Z + beyond * LINE_GAP)
end

-- The arrival's walk for slot `index` of `count`, feet from the cabin to the line, the first point the seat.
function HeliCore.ArrivalPath(index: number, count: number): { Vector3 }
	local file = seat(index)
	local x = file * FILE_X
	local seatAt = HeliCore.Seat(index)
	local stand = HeliCore.Stand(index, count)
	return {
		seatAt,
		Vector3.new(x, FLOOR, 2.85),
		Vector3.new(x, HINGE.Y, HINGE.Z),
		Vector3.new(x * 0.9, RAMP_FOOT.Y, RAMP_FOOT.Z),
		Vector3.new((x + stand.X) / 2, OFF_RAMP.Y, OFF_RAMP.Z),
		stand,
	}
end

-- The extraction's walk for slot `index` of `count`: the arrival's backwards, from the line to the seat.
function HeliCore.ExtractionPath(index: number, count: number): { Vector3 }
	local path = HeliCore.ArrivalPath(index, count)
	local reversed = table.create(#path)
	for i = #path, 1, -1 do
		reversed[#reversed + 1] = path[i]
	end

	return reversed
end

-- The landing frame on `arena`'s helipad: the Landing attachment's, nil on a map with no pad.
function HeliCore.FindLanding(arena: Instance?): CFrame?
	local helipad = if arena then arena:FindFirstChild("Helipad", true) else nil
	local landing = if helipad then helipad:FindFirstChild("Landing", true) else nil
	if not landing or not landing:IsA("Attachment") then return nil end
	return landing.WorldCFrame
end

-- Where the server stands slot `index` of `count` for the arrival's end (its root, facing out from the ramp), in the
-- world, for a landing frame `landing`.
function HeliCore.StandFrame(landing: CFrame, index: number, count: number): CFrame
	local feet = landing:PointToWorldSpace(HeliCore.Stand(index, count))
	local root = feet + Vector3.yAxis * HeliCore.ROOT_HEIGHT
	local out = landing:VectorToWorldSpace(Vector3.zAxis)
	return CFrame.lookAt(root, root + out * Vector3.new(1, 0, 1))
end

return table.freeze(HeliCore)
