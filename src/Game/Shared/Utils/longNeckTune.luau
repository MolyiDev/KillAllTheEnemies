-- The Long Neck's timings and what a gun hits of it, the same on both sides: the server times its blows by its clips
-- (Assets/models/Enemies/Dino/clips/LongNeck.json: change the two together) and the client draws on the same beats.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local longNeckTune = {}

-- Its state while its head is stuck in the floor (EnemiesService.SetState).
longNeckTune.STUCK_STATE = 1

-- Its Attacks, by index.
longNeckTune.NECK_SLAM = 1
longNeckTune.TAIL_SPIN = 2
longNeckTune.BOULDER = 3

-- Its neck comes down at BLOW and its snout is torn out of the floor at LOOSE; each clip holds it where it stands to
-- its LENGTH.
longNeckTune.SLAM = table.freeze({ BLOW = 1.3, LOOSE = 2.2, LENGTH = 3 })
longNeckTune.SPIN = table.freeze({ BLOW = 1.1, LENGTH = 2.3 })
-- Its jaws go into the floor at BITE, heave once at TUG, tear the rock out at FREE and let it go at RELEASE.
longNeckTune.ROCK = table.freeze({ BITE = 0.55, TUG = 0.82, FREE = 1.05, RELEASE = 1.75, LENGTH = 3 })
-- The rock flies this fast over the floor (studs a second), its flight kept between these seconds: slower, it would
-- seem to brake as it leaves the jaws.
longNeckTune.ROCK_SPEED = 60
longNeckTune.FLIGHT_MIN = 0.4
longNeckTune.FLIGHT_MAX = 0.6

-- How long a rock let go flies to land `distance` studs off.
function longNeckTune.FlightOf(distance: number): number
	return math.clamp(distance / longNeckTune.ROCK_SPEED, longNeckTune.FLIGHT_MIN, longNeckTune.FLIGHT_MAX)
end

-- What a gun hits of it with its head in the floor (standing, its data's AimPieces): the barrel, the neck laid along the
-- floor and the skull at its end.
longNeckTune.STUCK = table.freeze({
	table.freeze({ Ahead = 0.6, Bottom = 0, Height = 8.2, Radius = 3 }),
	table.freeze({ Ahead = -6, Bottom = 2.2, Height = 5.5, Radius = 2 }),
	table.freeze({ Ahead = 6, Bottom = 0, Height = 6, Radius = 1.8 }),
	table.freeze({ Ahead = 11.4, Bottom = 0, Height = 5, Radius = 2.4 }),
}) :: { TData.TEnemyAimPiece }

return table.freeze(longNeckTune)
