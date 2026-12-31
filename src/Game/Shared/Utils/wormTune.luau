-- The Rock Worm's timings and what a gun hits of it, the same on both sides: the server times its blows by its clips
-- (Assets/models/Enemies/Infested/clips/RockWorm.json: change the two together) and the client draws on the same beats.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local wormTune = {}

-- Its state while it is under the floor (EnemiesService.SetState).
wormTune.UNDER = 1

-- Its Attacks, by index.
wormTune.BURST = 1
wormTune.STRIKE = 2
wormTune.LUNGE = 3
wormTune.THROW = 4

-- Its Spawn clip breaks the floor this long after it starts.
wormTune.BREAKS_AT = 0.5
-- Its Strike holds its jaws in the floor from its Delay until this, then tears them out.
wormTune.TEARS_AT = 1.7
-- Its Burrow clip, and when in it its crown goes through the floor.
wormTune.SINK_LENGTH = 1
wormTune.CROWN_UNDER = 0.66
-- A leg of its trail is sent this often; a dart to where it comes up takes this long.
wormTune.LEG_SECONDS = 0.3
wormTune.DART_SECONDS = 0.28
-- Where its jaws are in the floor in its Strike, ahead of its foot.
wormTune.BITE_AHEAD = 10

-- What a gun hits of it stuck (standing, its data's AimPieces): the arch of its neck and its head on the floor.
wormTune.STUCK = table.freeze({
	table.freeze({ Ahead = 1.6, Bottom = 0, Height = 7.6, Radius = 2.8 }),
	table.freeze({ Ahead = 6, Bottom = 0, Height = 7, Radius = 2.6 }),
	table.freeze({ Ahead = 9.4, Bottom = 0, Height = 4.6, Radius = 2.2 }),
}) :: { TData.TEnemyAimPiece }

return table.freeze(wormTune)
