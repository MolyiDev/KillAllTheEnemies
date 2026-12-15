-- The black market's cave as both sides place things in it (PlanBlackMarket.md section 5): where the Spider Queen
-- stands, where her six cocoons hang, the door her mist hangs in and the zone that opens her shop. The cave and its
-- mouth are built into the place by tools/lobby/black_market.py from the same numbers: change them together.
-- Everything is written in the lobby's coordinates; the AFK world's cave is the same thing moved to its own mouth
-- (PLACE). The lobby streams, so nothing here is found by a part.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local AfkCore = require(script.Parent.AfkCore)

local LairCore = {}

-- How far the AFK world's copy is moved (0.4 up: it stands on the lawn). Not built yet: see IS_BUILT.
local PLACE = if AfkCore.IsAfkWorld() then Vector3.new(-121.1, 0.4, 21.17) else Vector3.zero

-- The front stands across the plaza's corner, from LEADERBOARDS' pier to the range's: its outer face's two ends on the floor,
-- the opening's half width and height, the front's thickness.
local MOUTH_A = Vector3.new(-34.497, 0, -59.997)
local MOUTH_B = Vector3.new(-21.203, 0, -46.703)
local OPEN_HALF = 7.5
local OPEN_HIGH = 18
local FRONT = 2
-- The cavern: a corridor straight in from the front (its half width), to a round dome (how far its middle is in from
-- the front's outer face, its radius, its top), she in its middle facing the door.
local FLOOR = 1
local CORRIDOR_HALF = 9.8
local REACH_TO_MIDDLE = 44
local RADIUS = 28
local WALL_HIGH = 14
local DOME_HIGH = 38
-- She stands this far behind the dome's middle: the open floor is in front of her.
local QUEEN_BACK = 10
-- The cocoons hang on an arc in front of her, the first on the left as a body facing her sees it (cocoon order: tiers
-- 1 to 4, then the two of any tier), each turned to the door.
local COCOON_RADIUS = 16
local COCOON_ANGLES = table.freeze({ 55, 33, 11, -11, -33, -55 })
-- She and her cocoons are drawn for a body this near the cave (studs past its walls): before its mist can clear.
local NEAR = 45
-- Her shop opens once a body is this far in past the front's inner side, and shuts when it is back within this.
local ZONE_IN = 4
local ZONE_OUT = 1
-- The mist clears for a body this close in front of the door (and anywhere inside), and closes once it is this far.
local MIST_CLEAR = 3.5
local MIST_CLOSE = 11

local middle = (MOUTH_A + MOUTH_B) / 2
local along = (MOUTH_B - MOUTH_A).Unit
-- Out of the cave, level.
local out = Vector3.new(-along.Z, 0, along.X)
-- The front's frame in the lobby's coordinates: its middle on the outer face at the floor, looking out.
local front = CFrame.lookAt(middle, middle + out)

-- The dome's middle on the floor, where she stands.
local CENTER = middle - out * REACH_TO_MIDDLE
local QUEEN_AT = CENTER - out * QUEEN_BACK + Vector3.new(0, FLOOR + 0.5, 0)
local DOOR_IN = middle + Vector3.new(0, FLOOR + 0.5, 0)

local function drawn(point: Vector3): Vector3
	return point - PLACE
end

-- Whether this place has the cavern: the AFK world's is still to be laid out (its walls bound another shape), so
-- nothing of the market is drawn there.
LairCore.IS_BUILT = not AfkCore.IsAfkWorld()
LairCore.FLOOR = FLOOR
-- A cocoon's middle over the floor: its weapon at an avatar's eyes.
LairCore.COCOON_HEIGHT = 7.5
-- Her feet on her dais, facing the door.
LairCore.QUEEN = CFrame.lookAt(QUEEN_AT + PLACE, DOOR_IN + PLACE)
-- The opening's middle, in the front's thickness, looking out of the cave, and its width, height and depth.
LairCore.DOOR = front * CFrame.new(0, FLOOR + OPEN_HIGH / 2, FRONT / 2) + PLACE
LairCore.DOOR_SIZE = Vector3.new(OPEN_HALF * 2, OPEN_HIGH, FRONT)

local toDoor = (DOOR_IN - QUEEN_AT).Unit
local base = math.atan2(toDoor.Z, toDoor.X)
local cocoons = table.create(BlackMarketCore.COCOONS)
local ties = table.create(BlackMarketCore.COCOONS)
for index, angle in COCOON_ANGLES do
	local turn = base + math.rad(angle)
	local at = QUEEN_AT
		+ PLACE
		+ Vector3.new(math.cos(turn) * COCOON_RADIUS, LairCore.COCOON_HEIGHT - 0.5, math.sin(turn) * COCOON_RADIUS)
	cocoons[index] = CFrame.lookAt(at, at + toDoor)
	-- The dome's underside over it (the generator's `ceiling`), and a little into its rock.
	local away = math.min(Vector3.new(at.X - PLACE.X - CENTER.X, 0, at.Z - PLACE.Z - CENTER.Z).Magnitude / RADIUS, 1)
	ties[index] = WALL_HIGH + (DOME_HIGH - WALL_HIGH) * math.sqrt(1 - away * away) + 0.5 + PLACE.Y
end
-- Each cocoon's middle, facing the door.
LairCore.COCOONS = table.freeze(cocoons) :: { CFrame }
-- How high each cocoon's thread is tied: the rock of the dome over it.
LairCore.TIES = table.freeze(ties) :: { number }

-- A point's place before the front: how far out of its outer face (negative: behind it) and how far aside of its
-- middle.
local function before(at: Vector3): (number, number)
	local offset = front:PointToObjectSpace(at)
	return -offset.Z, math.abs(offset.X)
end

-- How far a point is into the cavern past the front's inner side; nil outside it.
local function depthIn(at: Vector3): number?
	if at.Y < FLOOR - 4 or at.Y > DOME_HIGH then return nil end
	local ahead, aside = before(at)
	local away = Vector3.new(at.X - CENTER.X, 0, at.Z - CENTER.Z).Magnitude
	local isInCorridor = aside < CORRIDOR_HALF and ahead < -FRONT and ahead > -REACH_TO_MIDDLE
	if away > RADIUS and not isInCorridor then return nil end
	return -FRONT - ahead
end

-- Whether a point is in the cavern: head tags make way there, as on a screen.
function LairCore.IsInside(point: Vector3): boolean
	return depthIn(drawn(point)) ~= nil
end

-- Whether a point is near enough the cave for the Queen and her cocoons to be drawn.
function LairCore.IsNear(point: Vector3): boolean
	local at = drawn(point)
	return (at - CENTER).Magnitude < RADIUS + REACH_TO_MIDDLE + NEAR
end

-- Whether the door's mist is clear for a body at `point`: in the cave, or walking in at the door. `wasClear`: it was a
-- moment ago, so it stays clear until the body is well away.
function LairCore.IsMistClear(point: Vector3, wasClear: boolean): boolean
	local at = drawn(point)
	if depthIn(at) then return true end
	local ahead, aside = before(at)
	if wasClear then return ahead > -FRONT and ahead < MIST_CLOSE and aside < OPEN_HALF + MIST_CLOSE end
	return ahead > -FRONT and ahead < MIST_CLEAR and aside < OPEN_HALF
end

-- Whether a point is in the zone that opens her shop: in the cave, past its door. `wasIn`: it was a moment ago, so it
-- stays in a little further out (a body on the zone's edge never flickers the shop).
function LairCore.IsInZone(point: Vector3, wasIn: boolean): boolean
	local depth = depthIn(drawn(point))
	return depth ~= nil and depth > (if wasIn then ZONE_OUT else ZONE_IN)
end

return table.freeze(LairCore)
