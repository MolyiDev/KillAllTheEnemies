-- The black market's cave as both sides place things in it (PlanBlackMarket.md sections 5 and 12): where the Spider
-- Queen stands, where her six cocoons hang, the door her mist hangs in, the strip before it where she takes a player,
-- and where that player is held and set down again. The cave and its mouth are built into the place by
-- tools/lobby/black_market.py from the same numbers: change them together.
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
-- The cocoons hang in a bowl before her, so that the shop's shot (EYE) sees each over its own card with the held player
-- between the middle two: the first on the left as a body facing her sees it. Their middles (x to her right, up from
-- her feet, ahead of her); her clips take them by their lines there (Assets/models/Bosses/Spider/anim/held_clips.py's
-- COCOONS: change both together).
local COCOONS = table.freeze({
	Vector3.new(13.4, 7.6, 12.8),
	Vector3.new(9.2, 5.9, 14.2),
	Vector3.new(4.9, 4.6, 15.2),
	Vector3.new(-4.9, 4.6, 15.2),
	Vector3.new(-9.2, 5.9, 14.2),
	Vector3.new(-13.4, 7.6, 12.8),
})
-- She and her cocoons are drawn for a body this near the cave (studs past its walls): before anybody is taken.
local NEAR = 45
-- A walking body is hers once its root is this far past the mist's sheet (the front's inner side): its client sees it
-- gone into the dark by then. The server, whose copy of the body runs behind, takes the claim from this far out of the
-- front's outer face (a run's worth of its lag), in the door's width.
local PAST_MIST = 1.5
local CLAIM_OUT = 8
-- The plaza's floor is this much under her feet.
local PLAZA_DOWN = 0.6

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
-- Her feet on her dais, facing the door.
LairCore.QUEEN = CFrame.lookAt(QUEEN_AT + PLACE, DOOR_IN + PLACE)
-- The opening's middle, in the front's thickness, looking out of the cave, and its width, height and depth.
LairCore.DOOR = front * CFrame.new(0, FLOOR + OPEN_HIGH / 2, FRONT / 2) + PLACE
LairCore.DOOR_SIZE = Vector3.new(OPEN_HALF * 2, OPEN_HIGH, FRONT)

-- A spot in the show's own terms (the clips' and the films'): x to her right, up from her feet, ahead of her.
function LairCore.At(x: number, up: number, ahead: number): Vector3
	return LairCore.QUEEN * Vector3.new(x, up, -ahead)
end

-- The shop's shot: the cocoons first, she and the body she holds behind them, over the cards.
LairCore.EYE = LairCore.At(0, 8, 42)
LairCore.LOOK = LairCore.At(0, 2.9, 12)
LairCore.FOV = 60
-- The shot of the door from the plaza, and where its eye stands for a ride down the line (its other side).
LairCore.DOOR_EYE = LairCore.At(3, 8.6, 75)
LairCore.DOOR_EYE_LINE = LairCore.At(-4.5, 8.6, 75)
LairCore.DOOR_LOOK = LairCore.At(0, 5.2, 56)
-- The way in: the camera goes through the door's middle, its fog round it; called in from anywhere (the weapons
-- screen), it opens just inside the mist, looking in.
LairCore.DIVE_DOOR = LairCore.At(0, 7.5, 53)
LairCore.CALLED_EYE = CFrame.lookAt(LairCore.At(0, 7.8, 50.5), LairCore.LOOK)

-- `frame` facing the plaza, as a body stands before the door.
local function facingOut(at: Vector3): CFrame
	return CFrame.lookAlong(at, LairCore.QUEEN.LookVector)
end

-- Where the real body waits behind the mist while its copy is shown, and where each way out sets it down.
LairCore.PARK = facingOut(LairCore.At(0, 3, 30))
LairCore.FLUNG = facingOut(LairCore.At(0, 3 - PLAZA_DOWN, 60.2))
LairCore.SLID = facingOut(LairCore.At(-0.1, 3 - PLAZA_DOWN, 56.5))
LairCore.PLAZA_DOWN = PLAZA_DOWN

local toDoor = LairCore.QUEEN.LookVector
local cocoons = table.create(BlackMarketCore.COCOONS)
local ties = table.create(BlackMarketCore.COCOONS)
for index, spot in COCOONS do
	local at = LairCore.At(spot.X, spot.Y, spot.Z)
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

-- Whether this client's own walking body has gone into the mist far enough to be hers: nobody sees it past there.
function LairCore.IsPastMist(point: Vector3): boolean
	local depth = depthIn(drawn(point))
	return depth ~= nil and depth >= PAST_MIST
end

-- Whether the server may believe a client that says its body went into the mist: in the cavern, or in the door's width
-- not far out of it (the server's copy of a walking body is behind where its client has it).
function LairCore.IsAtDoor(point: Vector3): boolean
	local at = drawn(point)
	if depthIn(at) then return true end
	if at.Y < FLOOR - 4 or at.Y > OPEN_HIGH then return false end
	local ahead, aside = before(at)
	return ahead > -FRONT and ahead < CLAIM_OUT and aside < OPEN_HALF + 1
end

return table.freeze(LairCore)
