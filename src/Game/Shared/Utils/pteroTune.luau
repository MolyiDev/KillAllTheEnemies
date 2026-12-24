-- The Pterodactyl's timings and what a gun hits of it, the same on both sides, off its clips
-- (Assets/models/Enemies/Dino/clips/Pterodactyl.json: change the two together).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local pteroTune = {}

-- Seconds into its Stun: its wings slap the floor, each heave tops out, and its beak cracks loose. Killed before LOOSE it
-- dies hanging from its beak (its DeathStuck clip), after it in the air.
pteroTune.SLAP = 0.15
pteroTune.TUGS = table.freeze({ 0.86, 1.15, 1.46 })
pteroTune.LOOSE = 1.47
-- Its three hard beats, seconds into its TakeOff, and the clip's length.
pteroTune.BEATS = table.freeze({ 0.17, 0.52, 0.84 })
pteroTune.TAKE_OFF = 1
-- Shot in the air it is on the floor this long after, whatever its height (its Death clip lands then).
pteroTune.FALL = 0.45

-- What a gun hits of it hanging from its beak (flying, its data's AimPieces): its body up behind the point, and its skull.
pteroTune.STUCK = table.freeze({
	table.freeze({ Ahead = -2.2, Bottom = 1.8, Height = 5.4, Radius = 2.2 }),
	table.freeze({ Ahead = -0.6, Bottom = 0, Height = 4, Radius = 1.6 }),
}) :: { TData.TEnemyAimPiece }

return table.freeze(pteroTune)
