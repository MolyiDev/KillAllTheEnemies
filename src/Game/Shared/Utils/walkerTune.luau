-- The Nest Walker's shape and timings, the same on both sides: how far its clips drop its body (what a gun hits of it goes
-- down with it), the egg it throws, and the flight of a hatchling. Off its rig and clips
-- (Assets/models/Enemies/Infested/clips/NestWalker.json): change them together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local walkerTune = {}

-- Its Attacks, by index, and how long each one's clip holds its legs.
walkerTune.STOMP = 1
walkerTune.CRUSH = 2
walkerTune.CLIP_LENGTHS = table.freeze({ 1.9, 2.2 })
-- Its Brood clip throws an egg off its back: how long it is, when in it the egg leaves, how high over its feet from, how long
-- the egg flies, and how long it lies shaking before it opens.
walkerTune.BROOD_LENGTH = 1.6
walkerTune.EGG_LEAVES_AT = 0.5
walkerTune.EGG_UP = 13
walkerTune.EGG_SECONDS = 0.7
walkerTune.EGG_LIES = 0.7
-- What is in it comes out this high over the floor it lies on.
walkerTune.YOUNG_UP = 1.4
-- A hatchling is this long in the air, this high over the line from its egg to where it lands.
walkerTune.FLIGHT_SECONDS = 0.8
walkerTune.FLIGHT_HEIGHT = 7
-- Its belly this far under its stance, what a gun hits of it is down with it (DOWN).
walkerTune.DOWN_FROM = -2.5
-- What a gun hits of it with its belly on the floor (standing, its data's AimPieces).
walkerTune.DOWN = table.freeze({
	table.freeze({ Ahead = 0, Bottom = 1.6, Height = 5, Radius = 4.2 }),
	table.freeze({ Ahead = 6, Bottom = 1.8, Height = 4.2, Radius = 2 }),
}) :: { TData.TEnemyAimPiece }

-- How far over its stance each attack's clip has its body, by seconds into it: { at, studs, at, studs, ... }.
local LIFTS: { { number } } = {
	{ 0, 0, 0.3, 0, 0.6, 1.9, 1, 2.5, 1.1, -1.1, 1.2, -3.3, 1.4, -2.5, 1.6, -0.3, 1.7, 0 },
	{ 0, 0, 0.2, -1.5, 0.5, 0, 0.8, 1.9, 1.1, 2.6, 1.2, 1.4, 1.3, -4.1, 1.4, -4.7, 1.7, -3.9, 1.8, -2.2, 2.1, 0 },
}

-- How far over its stance its body is `t` seconds into the clip of attack `index`.
function walkerTune.Lift(index: number, t: number): number
	local keys = LIFTS[index]
	if not keys or t <= 0 then return 0 end
	for i = 3, #keys, 2 do
		if t > keys[i] then continue end
		local from, to = keys[i - 2], keys[i]
		return keys[i - 1] + (keys[i + 1] - keys[i - 1]) * (t - from) / (to - from)
	end

	return 0
end

-- Where a hatchling thrown from `from` to land at `to` is, `share` of the way in time.
function walkerTune.FlightPoint(from: vector, to: vector, share: number): vector
	local lift = walkerTune.FLIGHT_HEIGHT * 4 * share * (1 - share)
	return from + (to - from) * share + vector.create(0, lift, 0)
end

return table.freeze(walkerTune)
