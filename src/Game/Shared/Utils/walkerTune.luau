-- The Nest Walker's shape and timings, the same on both sides: where its eggs ride, how far its clips drop its body (the
-- eggs and what a gun hits of it go down with it), and the flight of a hatchling. Off its rig and clips
-- (Assets/models/Enemies/Infested/clips/NestWalker.json): change them together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local walkerTune = {}

walkerTune.EGGS = 4
-- Every egg gone, as its state (a bit an egg: 1, 2, 4, 8).
walkerTune.ALL_GONE = 15
-- Its Attacks, by index, and how long each one's clip holds its legs.
walkerTune.STOMP = 1
walkerTune.CRUSH = 2
walkerTune.CLIP_LENGTHS = table.freeze({ 1.9, 2.2 })
-- A Hatch clip lets its young out this long after it starts.
walkerTune.HATCH_OUT = 1
walkerTune.BROOD_LENGTH = 1.6
walkerTune.GRIEVE_LENGTH = 0.9
-- A hatchling is this long in the air, this high over the line from its egg to where it lands.
walkerTune.FLIGHT_SECONDS = 0.8
walkerTune.FLIGHT_HEIGHT = 7
-- How much faster it walks with every egg gone.
walkerTune.RAGE_PACE = 1.4

-- Where each egg's foot is over the walker's feet, x to its left and z ahead; it is EGG_FOOT under the egg's bone.
walkerTune.EGG_FOOT = 1.5
walkerTune.EGG_SPOTS = table.freeze({
	vector.create(2.9, 11.1, 2),
	vector.create(-2.9, 11.1, 2),
	vector.create(2.9, 11.1, -2),
	vector.create(-2.9, 11.1, -2),
})

-- Its belly this far under its stance, what a gun hits of it is down with it (DOWN).
walkerTune.DOWN_FROM = -2.5
-- What a gun hits of it with its belly on the floor (standing, its data's AimPieces).
walkerTune.DOWN = table.freeze({
	table.freeze({ Ahead = 0, Bottom = 1.6, Height = 5, Radius = 4.2 }),
	table.freeze({ Ahead = 6, Bottom = 1.8, Height = 4.2, Radius = 2 }),
}) :: { TData.TEnemyAimPiece }

-- Egg `number`'s bit of its state.
function walkerTune.BitOf(number: number): number
	return bit32.lshift(1, number - 1)
end

-- Whether egg `number` is gone in `state`.
function walkerTune.IsGone(state: number, number: number): boolean
	return bit32.btest(state, walkerTune.BitOf(number))
end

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
